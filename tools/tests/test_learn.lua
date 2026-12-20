-- Quests learned in game: recording at the NPC, network merge, confirmation, gear lookup.
local dir = arg[1]
dofile((arg[0]:match("(.*/)") or "") .. "load.lua")
local PSS = PetSkillScout
PetSkillScoutDB = {language = "en"}; PSS:InitializeDB()
local QL = PSS.QuestLearn
local pass, fail = 0, 0
local function ok(c, m) if c then pass = pass + 1 else fail = fail + 1; print("FAIL: " .. m) end end
PSS.player = PSS.player or {}
PSS.player.faction = "Alliance"

-- A quest window at an NPC for a quest the database does not know.
local sent = {}
PSS.Sync.SendAll = function(_, msg) sent[#sent + 1] = msg; return true end
local sentTo = {}
PSS.Sync.SendTo = function(_, msg, to) sent[#sent + 1] = msg; sentTo[#sentTo + 1] = to; return true end
local oldGUID, oldName = UnitGUID, UnitName
UnitGUID = function(u) if u == "npc" then return "Creature-0-1-2-3-4242-0000" end end
UnitName = function(u) if u == "npc" then return "Gurf" end return "Tester" end
GetQuestID = function() return 990001 end
GetTitleText = function() return "Gurf's Dignity" end
GetNumQuestChoices = function() return 2 end
GetNumQuestRewards = function() return 0 end
GetQuestItemLink = function(kind, i) return "|cff1eff00|Hitem:" .. (12000 + i) .. "::|h[x]|h|r" end
local oldPos = PSS.Nav.PlayerPos
PSS.Nav.PlayerPos = function() return 1438, 0.556, 0.412 end
ok(PSS.QuestDB[990001] == nil, "test quest is unknown to the database")
MOCK.Fire("QUEST_DETAIL")
local rec = QL:Records()[990001]
ok(rec ~= nil, "unknown quest recorded at the NPC")
ok(rec and rec.g == 4242 and rec.gn == "Gurf", "quest giver NPC and name")
ok(rec and rec.r.Tester and rec.r.Tester.m == 1438 and math.abs(rec.r.Tester.x - 55.6) < 0.01, "position in map percent")
ok(rec and #rec.i == 2 and rec.i[1] == 12001, "reward items")
ok(rec and QL:Confirmed(rec), "own sighting counts as confirmed")
ok(#sent == 1 and sent[1]:find("^O~990001~4242~1438~55.6~41.2~A~12001,12002~Gurf's Dignity") ~= nil, "shared on the network: " .. tostring(sent[1]))

-- A quest the database knows with its giver and rewards is not recorded.
local knownID
for id, r in pairs(PSS.QuestDB) do if r.m and r.x and not r.i then knownID = id; break end end
GetQuestID = function() return knownID end
GetNumQuestChoices = function() return 0 end
local kr = PSS.QuestDB[knownID]
PSS.Nav.PlayerPos = function() return kr.m, kr.x / 100, kr.y / 100 end
MOCK.Fire("QUEST_DETAIL")
ok(QL:Records()[knownID] == nil, "known quest not recorded")
-- The same quest far from the database position is recorded (giver elsewhere).
PSS.Nav.PlayerPos = function() return kr.m, (kr.x > 50 and kr.x - 20 or kr.x + 20) / 100, kr.y / 100 end
MOCK.Fire("QUEST_DETAIL")
ok(QL:Records()[knownID] ~= nil, "known quest at another spot is recorded")
QL:Records()[knownID] = nil
PSS.Nav.PlayerPos = function() return 1438, 0.556, 0.412 end
-- ... but a new reward on it is.
GetNumQuestChoices = function() return 1 end
MOCK.Fire("QUEST_COMPLETE")
ok(QL:Records()[knownID] ~= nil and QL:Records()[knownID].i[1] == 12001, "new reward on a known quest recorded")

-- Network: one report is not confirmed, two reports of the same spot are.
PSS.Sync:Receive("O~990002~77~1438~20~30~A~555~Alien Predators", "CHANNEL", "Bob-Realm")
local r2 = QL:Records()[990002]
ok(r2 and not QL:Confirmed(r2), "one network report is not confirmed")
PSS.Sync:Receive("O~990002~77~1438~21~31~A~555~Alien Predators", "CHANNEL", "Ann-Realm")
ok(QL:Confirmed(r2), "two players at the same spot confirm it")
PSS.Sync:Receive("O~990002~77~1438~80~80~A~~Alien Predators", "CHANNEL", "Eve-Realm")
local p, n = QL:Best(r2)
ok(p and p.x < 30 and n == 2, "a far-off report does not move the agreed spot")
PSS.Sync:Receive("O~990003~77~1438~250~-5~A~~Bad", "CHANNEL", "Bob-Realm")
ok(QL:Records()[990003] and next(QL:Records()[990003].r) == nil, "invalid coordinates are dropped")

-- Gear tab finds learned quests by their title (your faction only).
local G = PSS.Gear
local id, lr = G:QuestFor({src = {{t = "q", n = "Gurf's Dignity"}}})
ok(id == 990001 and lr.learned and lr.m == 1438 and lr.confirmed, "gear: learned quest giver for a quest reward")
local id2, lr2 = G:QuestFor({src = {{t = "q", n = "Alien Predators"}}})
ok(id2 == 990002 and lr2.reporters == 2, "gear: network quest with 2 reporters")
PSS.Sync:Receive("O~990004~78~1411~50~50~H~~Horde Only Thing", "CHANNEL", "Orc-Realm")
ok(G:QuestFor({src = {{t = "q", n = "Horde Only Thing"}}}) == nil, "other faction's learned quest is not offered")

-- Messages stay short and the separator cannot break them.
local m = QL:Message(1, {n = string.rep("x~", 200), i = {}, r = {}})
ok(#m <= 250 and select(2, m:gsub("~", "")) == 8, "message size and separators")

-- Switched off: nothing is recorded.
PetSkillScoutDB.questLearn = false
GetQuestID = function() return 990005 end
MOCK.Fire("QUEST_DETAIL")
ok(QL:Records()[990005] == nil, "off: nothing recorded")
PetSkillScoutDB.questLearn = nil

-- A login request is answered with what we know (after a short random delay).
sent = {}
PSS.Sync:Receive("P", "CHANNEL", "New-Realm")
MOCK.RunTimers()
ok(#sent >= 2, "pull answered with records: " .. #sent)
ok(sentTo[1] == "New-Realm", "the answer goes only to who asked (" .. tostring(sentTo[1]) .. ")")

-- Network tab: online list, live feed, filters, counters.
local F = PSS.NetFeed
F.events = {}
local recv0 = F:Stats().recv or 0
PSS.Sync:Receive("H~2.7.1~120~10~3~5~Guild", "CHANNEL", "Mira-Realm")
local rare = PSS.RarePets.entries and PSS.RarePets.entries[1]
if not rare then PSS.RarePets:Build(); rare = PSS.RarePets.entries[1] end
PSS.Sync:Receive("S~" .. tostring(rare.npcID or 0) .. "~" .. tostring(rare.id) .. "~1429~40~50", "CHANNEL", "Mira-Realm")
-- (the 11th field: the title's language; the same as this client's here)
PSS.Sync:Receive("O~990010~88~1438~10~10~A~~Lost Necklace~~" .. (GetLocale and GetLocale() or "enUS"), "CHANNEL", "Mira-Realm")
ok(#F.events == 2, "feed got rare and new quest, no hello: " .. #F.events)
ok(F.events[1].kind == "quest" and F.events[1].a == "Lost Necklace", "newest first")
ok(#F:List("quest", false) == 1 and #F:List("rare", false) == 1 and #F:List("all", true) == 0, "filters (my events: none yet)")
-- Known quest (in the database with its giver) and repeats are not news.
local knownID
for id, r in pairs(PSS.QuestDB) do if r.m and r.x then knownID = id break end end
PSS.Sync:Receive("O~" .. knownID .. "~88~1438~10~10~A~~Known", "CHANNEL", "Mira-Realm")
PSS.Sync:Receive("O~990010~88~1438~10~10~A~~Lost Necklace", "CHANNEL", "Ann-Realm")
ok(#F.events == 2, "known quest and repeat not shown: " .. #F.events)
ok((F:Stats().recv or 0) - recv0 == 5, "received counter")
local online = F:Online()
local seenMira = false
for _, h in ipairs(online) do if h.name == "Mira" and h.v == "2.7.1" then seenMira = true end end
ok(seenMira, "Mira is online with her version")
-- Own quest records count as sent and show as mine.
local sent0 = F:Stats().sent or 0
PSS.Sync.SendAll = nil  -- back to the real one (no channels in tests: nothing sent)
GetQuestID = function() return 990011 end
GetTitleText = function() return "Mine Quest" end
F:OnSent("O~990011~4242~1438~5~5~A~~Mine Quest")
ok((F:Stats().sent or 0) == sent0 + 1 and not F.events[1].mine, "sending a record counts, but is not a find")
-- Finding it yourself: one "mine" line.
PSS.QuestLearn:Records()[990011] = nil
local rec1 = PSS.QuestLearn:OnDetail()
ok(rec1 and F.events[1].mine and F.events[1].qid == 990011, "a quest you find shows as yours, once")
ok(#F:List("quest", true) == 1 and #F:List("quest", false) == 2, "my events: only mine; all: everything")
-- Relay of someone else's record or of a known quest is not "my find".
local n0 = #F.events
F:OnSent("O~990010~88~1438~10~10~A~~Lost Necklace")
local kid
for id, r in pairs(PSS.QuestDB) do if r.m and r.x then kid = id break end end
F:OnSent("O~" .. kid .. "~88~1438~10~10~A~~Known")
ok(#F.events == n0, "relayed records not shown as mine")
-- Someone else's name for your quest does not replace yours (nor its language).
PSS.Sync:Receive("O~990011~4242~1438~5~5~A~~Journal du marechal", "CHANNEL", "Pierre-Realm")
ok(PSS.QuestLearn:Records()[990011].n == "Mine Quest", "another player cannot rename your quest")
-- The tab draws without errors.
local UI = PSS.UI
UI:Create()
local okDraw, err = pcall(UI.ShowView, UI, "network")
ok(okDraw, "network tab draws: " .. tostring(err))
ok(UI.netFeedRows[1].text:GetText():find("Mine Quest") ~= nil, "feed row text: " .. tostring(UI.netFeedRows[1].text:GetText()))
UnitGUID, UnitName, PSS.Nav.PlayerPos = oldGUID, oldName, oldPos

-- 3.0.0: relay between realms (vendors, rare spots) - answered with quests on "P".
do
  local RL = PSS.Relay
  local got = {}
  PSS.Sync.SendAll = function(_, msg) got[#got + 1] = msg; return true end
  PetSkillScoutDB.ammoVendors = {[3589] = {n = "Keina", m = 1438, x = 59.3, y = 41.1, k = "a"}}
  PetSkillScoutDB.rareSeen = {Nightscreech = {mapID = 1438, x = 51.4, y = 50.1, n = 1}}
  local n = RL:Answer(true)
  local v, x = false, false
  for _, m in ipairs(got) do
    if m:find("^V~3589~1438~59.3~41.1~a~Keina") then v = true end
    if m:find("^X~0~Nightscreech~1438~51.4~50.1") then x = true end
  end
  ok(n >= 2 and v and x, "relay answer has vendors and rare spots: " .. table.concat(got, " | "))
  -- Receiving a spot from another realm's hunter.
  PSS.Sync.handlers.X({"X", "1234", "Ghostfang", "1440", "40.0", "60.0", "3"}, "Mira Stone")
  local spots = PetSkillScoutDB.rareSpots.Ghostfang
  ok(spots and #spots == 1 and spots[1].x == 40 and spots.npc == 1234, "relayed rare spot stored")
  PSS.Sync.handlers.X({"X", "1234", "Ghostfang", "1440", "41.0", "60.5", "1"}, "Ole Brand")
  ok(#spots == 1 and not spots[1].c, "same spot passed on by a second hunter: not duplicated, not confirmed (a copy)")
  -- Two hunters who saw it themselves: confirmed.
  RL:AddSpot("Ghostfang", 1234, 1440, 40.5, 60.2, 1, "Mira Stone", true)
  RL:AddSpot("Ghostfang", 1234, 1440, 40.2, 60.1, 1, "Ole Brand", true)
  ok(spots[1].c, "seen by two hunters themselves: confirmed")
  PSS.Sync.handlers.X({"X", "1234", "Ghostfang", "1440", "140", "60", "1"}, "Ole Brand")
  ok(#spots == 1, "bad coordinates ignored")
  -- Oldest first: a second answer sends other records before repeating.
  for i = 1, 20 do RL:AddSpot("R" .. i, 1, 1438, i, i, 1, "x") end
  got = {}; RL:Answer(true)
  local first = {}; for _, m in ipairs(got) do first[m] = true end
  got = {}; RL:Answer(true)
  local repeated = 0; for _, m in ipairs(got) do if first[m] and m:find("^X") then repeated = repeated + 1 end end
  ok(repeated < 15, "relay rotates records between answers (repeated " .. repeated .. ")")
  -- "P" is answered by both quests and relay.
  got = {}
  local QLp = PSS.Sync.handlers.P
  ok(type(QLp) == "function", "P handler chained")
  PetSkillScoutDB.relay = false
  ok(RL:Answer(true) == 0, "relay can be switched off")
  PetSkillScoutDB.relay = nil
  PSS.Sync.SendAll = nil
end

-- 3.0.1: built-in learned data is merged once and counts as confirmed.
do
  local RL, QL = PSS.Relay, PSS.QuestLearn
  PSS.LearnedData = {quests = {[990777] = {n = "Lost Bow", g = 5, f = "A", m = 1438, x = 10, y = 20, i = {123}}},
    vendors = {[777] = {n = "Ammo Joe", m = 1438, x = 30, y = 40, k = "ab"}},
    rares = {Snarl = {npc = 99, {m = 1438, x = 50, y = 50}}}}
  PetSkillScoutDB.learnedSeed = nil
  local n = RL:Seed()
  ok(n == 3, "seeded quest, vendor and rare spot: " .. n)
  ok(QL:Confirmed(QL:Records()[990777]), "built-in quest counts as confirmed")
  ok(PetSkillScoutDB.ammoVendors[777] and PetSkillScoutDB.ammoVendors[777].from == "data", "built-in vendor")
  ok(PetSkillScoutDB.rareSpots.Snarl[1].c, "built-in rare spot confirmed")
  ok(RL:Seed() == 0, "seeded only once per version")
  PSS.LearnedData = nil
end
-- 3.7.230: network audit fixes.
do
  -- UTF-8 safe cut.
  local cyr = "Сильвана Ветробега"
  local cut = PSS.Cut(cyr, 31)
  ok(#cut <= 31 and cut:byte(#cut) < 192 and cut == PSS.Cut(cut) and PSS.Cut(cyr, 32) == cut, "cut keeps whole letters (" .. cut .. ")")
  ok(PSS.Cut("Ab" .. string.char(208)) == "Ab", "a half letter at the end is dropped")
  -- Old saved data repaired once.
  local d = PetSkillScoutDB
  local broken = "Сильвана Ветробе" .. string.char(208)
  d.peers = d.peers or {}; d.peers[broken] = {t = 1, v = "3.7.228"}
  d.questObs = d.questObs or {}
  local pre = {}
  for i = 1, 40 do pre["P" .. i] = "1,2,3" end
  d.questObs[990778] = {r = {[broken] = {m = 1, x = 1, y = 1}}, i = {}, pre = pre, n = "X"}
  d.rareSpots = d.rareSpots or {}
  d.rareSpots.TestRare = {{m = 1, x = 1, y = 1, c = true, by = "Relayer"}, {m = 1, x = 9, y = 9, c = true, by = "~data"}}
  d.netRepair = nil
  PSS.Relay:Repair()
  ok(d.peers["Сильвана Ветробе"] and not d.peers[broken], "a broken peer name repaired")
  local np = 0
  for _ in pairs(d.questObs[990778].pre) do np = np + 1 end
  ok(np <= 8 and d.questObs[990778].r["Сильвана Ветробе"], "earlier-quests list trimmed to 8, reporter name repaired (" .. np .. ")")
  ok(not d.rareSpots.TestRare[1].c and d.rareSpots.TestRare[2].c, "a spot confirmed only by relay loses it, built-in stays")
  -- "pre": only your own goes out.
  local m2 = PSS.QuestLearn:Message(1, {n = "T", i = {}, r = {}, pre = {Other = "5,6"}})
  ok(not m2:find("5,6", 1, true), "someone else's earlier quests are not sent under your name")
  -- Made-up versions do not nag.
  local U = PSS.Update
  ok(U.Plausible("3.7.240", "3.7.229") and U.Plausible("3.8.0", "3.7.229") and not U.Plausible("3.999", "3.7.229")
    and not U.Plausible("9.0.0", "3.7.229"), "only plausible newer versions count")
  -- Live news goes before bulk data in the queue.
  local S = PSS.Sync
  ok(S.hiQueue ~= nil and S.queue ~= nil, "two send queues")
  -- System lines naming a whispered player are not hidden.
  local N = PSS.Net
  N:NoteWhisper("Bob")
  local hide = N:OnNotFound("Bob rolls 55 (1-100)")
  ok(not hide, "a /roll line is not hidden")
  N.sentTo["Bob"] = time() - 30
  ok(not N:OnNotFound("Bob has joined the party."), "a line long after the whisper is not hidden")
  -- Only hunters who answered count as online.
  d.peers["Silent Guy"] = {t = time()}
  d.peers["Talker"] = {t = time(), v = "3.7.229"}
  local names = {}
  for _, h in ipairs(PSS.NetFeed:Online()) do names[h.name] = true end
  ok(names.Talker and not names["Silent Guy"], "online list: only hunters who answered")
  local cnt = N:OnlineCount()
  d.peers["Silent Guy 2"] = {t = time()}
  ok(N:OnlineCount() == cnt, "online count: a name without an answer does not count")
  -- The same hunter twice is not a confirmation.
  PSS.Relay:AddSpot("SoloRare", 1, 1440, 20, 20, 1, "Mira Stone", true)
  PSS.Relay:AddSpot("SoloRare", 1, 1440, 20.5, 20, 1, "Mira Stone", true)
  ok(not PetSkillScoutDB.rareSpots.SoloRare[1].c, "one hunter twice: not confirmed")
  ok(N.Behind("3.7.229", "3.7.228") == 1 and N.Behind("3.7.229", "3.7.200") == 29 and N.Behind("3.7.229", "3.8.0") == 0, "releases behind")
end
-- A quest title in another language (or none known, an older version): not
-- shown in the feed; a title in your language replaces an unreadable one.
F.events, F.seenNews = {}, {}
PSS.Sync:Receive("O~990021~88~1438~10~10~A~~Verlorene Kette~~deDE", "CHANNEL", "Hans-Realm")
ok(F.events[1] and F.events[1].a == "#990021", "a quest title in another language is not shown (" .. tostring(F.events[1] and F.events[1].a) .. ")")
local QLt = PSS.QuestLearn
ok(QLt:Records()[990021] and QLt:Records()[990021].n == "Verlorene Kette" and not QLt:Readable(QLt:Records()[990021]), "kept, but not readable here")
PSS.Sync:Receive("O~990021~88~1438~10~10~A~~Lost Chain~~enUS", "CHANNEL", "Bob-Realm")
ok(QLt:Records()[990021].n == "Lost Chain" and QLt:Readable(QLt:Records()[990021]), "a title in your language replaces it")
-- Your own record is sent with your language as the 11th field.
local own = {n = "My Quest", me = true, r = {}, i = {}}
local msg = QLt:Message(990022, own)
local fields = {}
for f in (msg .. "~"):gmatch("([^~]*)~") do fields[#fields + 1] = f end
ok(fields[11] == "enUS", "own quest record: language sent (" .. tostring(fields[11]) .. ")")
-- A confirmed learned quest missing from the database: its title only when readable.
QLt:Add(990030, {n = "Verlorene Kette", g = 88, m = 1429, x = 40, y = 40, l = "deDE"}, "Hans")
QLt:Add(990030, {g = 88, m = 1429, x = 40, y = 40, l = "deDE"}, "Uwe")
local wr = PSS.QuestWorth:Record(990030)
ok(wr and wr.n == nil, "map / list title of a German learned quest: not shown (" .. tostring(wr and wr.n) .. ")")
PSS.Sync:Receive("O~990030~88~1429~40~40~A~~Lost Chain~~enUS", "CHANNEL", "Bob-Realm")
wr = PSS.QuestWorth:Record(990030)
ok(wr and wr.n == "Lost Chain", "a readable title shows at once, without a reload (" .. tostring(wr and wr.n) .. ")")
ok(not QLt:Readable({me = true, l = "deDE"}) and QLt:Readable({me = true}), "the language decides first; own records with none stay readable")
-- Seeding again: a shipped record without a language takes the newer one.
local oldL, oldSeed = PSS.LearnedData, PetSkillScoutDB.learnedSeed
QLt:Records()[990040] = {n = "Alt", r = {}, i = {}, b = true}
PSS.LearnedData = {quests = {[990040] = {n = "New Title", l = "enUS"}}, vendors = {}, rares = {}}
PetSkillScoutDB.learnedSeed = nil
pcall(PSS.Relay.Seed, PSS.Relay)
ok(QLt:Records()[990040].n == "New Title" and QLt:Records()[990040].l == "enUS", "seed: a shipped record without a language takes the newer one")
PSS.LearnedData, PetSkillScoutDB.learnedSeed = oldL, oldSeed

print("passed " .. pass .. ", failed " .. fail)
os.exit(fail == 0 and 0 or 1)
