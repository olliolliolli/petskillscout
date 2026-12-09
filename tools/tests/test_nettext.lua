-- Realm network on WoW Forever (3.1.3): channel members from the hidden channel
-- list / join notices; broadcasts go as addon whispers to each member.
local dir = arg[1]
dofile((arg[0]:match("(.*/)") or "") .. "load.lua")
local PSS = PetSkillScout
PetSkillScoutDB = {language = "en"}; PSS:InitializeDB()
MOCK.Fire("ADDON_LOADED", "PetSkillScout")
local S, N = PSS.Sync, PSS.Net
local fails, passes = 0, 0
local function check(name, ok) if ok then passes = passes + 1 else fails = fails + 1; print("FAIL " .. name) end end
PetSkillScoutDB.peers = {}
local nf = N.frame:GetScript("OnEvent")
nf(N.frame, "CHAT_MSG_CHANNEL_LIST", "*Freya Laroux, @Sei Fy, Jack Crow", "", "", "7. PSSNet1", "", "", 0, 7, "PSSNet1")
check("members from channel list", N.members["Freya Laroux"] and N.members["Sei Fy"] and N.members["Jack Crow"])
check("listed members count as online", PetSkillScoutDB.peers["Jack Crow"] ~= nil)
nf(N.frame, "CHAT_MSG_CHANNEL_LIST", "Bob", "", "", "1. General", "", "", 0, 1, "General")
check("other channel lists ignored", N.members["Bob"] == nil)
nf(N.frame, "CHAT_MSG_CHANNEL_LEAVE", "", "Jack Crow", "", "7. PSSNet1", "", "", 0, 7, "PSSNet1")
check("leave removes member", N.members["Jack Crow"] == nil)
local sent = {}
C_ChatInfo = C_ChatInfo or {}
C_ChatInfo.RegisterAddonMessagePrefix = C_ChatInfo.RegisterAddonMessagePrefix or function() return true end
C_ChatInfo.SendAddonMessage = function(p, m, d, t) sent[#sent + 1] = {m, d, t} end
SendChatMessage = function() sent.chat = true end
if C_ChatInfo.SendChatMessage then C_ChatInfo.SendChatMessage = function() sent.chat = true end end
S:Send("H~x", "CHANNEL", 7)
local before = #sent
S:Send("X~1", "CHANNEL", 7)
check("non-hello not sent to unconfirmed", #sent == before)
local targets = {}
for _, x in ipairs(sent) do if x[2] == "WHISPER" and x[1] == "H~x" then targets[x[3]] = true end end
check("broadcast whispers each member", targets["Freya Laroux"] and targets["Sei Fy"])
check("no channel text sent", not sent.chat)
ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."
check("not-found line hidden", N:OnNotFound("No player named 'Sei Fy' is currently playing.") == true)
check("unreachable dropped", N.members["Sei Fy"] == nil)
check("other system lines kept", N:OnNotFound("No player named 'Stranger' is currently playing.") == false)
sent = {}
N:Confirm("Freya Laroux")
S:Send("H~y", "CHANNEL", 7)
local again = {}
for _, x in ipairs(sent) do if x[2] == "WHISPER" then again[x[3]] = true end end
check("unreachable not whispered again", not again["Sei Fy"] and again["Freya Laroux"])
sent = {}
N:NoteWhisper("Wipe Nonmio")
N.members["Wipe Nonmio"] = {target = "Wipe Nonmio", t = 0}
check("odd wording still hidden", N:OnNotFound("Гравця на ім'я «Wipe Nonmio» зараз немає в грі.") == true)
GetNormalizedRealmName = function() return "CAMWOWEU5Realm6PvP" end
N:AddMember("Slu Gnu", "Slu Gnu-CAMWOWEU4Realm8PvP")
check("other realm not added", N.members["Slu Gnu"] == nil)
N:AddMember("Kim Bo", "Kim Bo-CAMWOWEU5Realm6PvP")
check("own realm kept, short target", N.members["Kim Bo"] and N.members["Kim Bo"].target == "Kim Bo")
-- Incoming data is checked (3.7.3).
do
  local N, S = PSS.Net, PSS.Sync
  check("stat limits", N.Stat("5", 10) == 5 and N.Stat("99999", 10) == nil and N.Stat("-1", 10) == nil)
  local old, got = S.handlers.ZZ, nil
  S.handlers.ZZ = function(parts) got = parts[2] end
  S:Receive("ZZ~a|cffff0000b", "PARTY", "Tester-Realm")
  S.handlers.ZZ = old
  check("escape codes stripped", got == nil or not got:find("|", 1, true))
end
-- Inside an instance nothing is sent.
sent = {}
IsInInstance = function() return true, "party" end
S:Send("H~z", "WHISPER", "Kim Bo")
check("no send inside an instance", #sent == 0)
check("SendAll refuses inside an instance", S:SendAll("H~z", true) == false)
IsInInstance = function() return false, "none" end
-- Roster: the member count is the 5th value of GetChannelDisplayInfo (the
-- 4th is the channel number - only 5 members were read).
do
  local oN, oI, oM, oR = GetNumDisplayChannels, GetChannelDisplayInfo, GetNumChannelMembers, C_ChatInfo.GetChannelRosterInfo
  GetNumDisplayChannels = function() return 1 end
  GetChannelDisplayInfo = function() return "PSSNet1", false, false, 5, 37 end
  GetNumChannelMembers = nil
  C_ChatInfo.GetChannelRosterInfo = function(_, i) return "Rosterhunter" .. string.char(96 + i % 26) .. i, false, false, nil end
  check("roster: all 37 members read (" .. tostring(N:ReadRoster(1)) .. ")", N:ReadRoster(1) == 37)
  GetNumDisplayChannels, GetChannelDisplayInfo, GetNumChannelMembers, C_ChatInfo.GetChannelRosterInfo = oN, oI, oM, oR
end
do
  local reg = false
  for _, f in ipairs(MOCK.events.CHAT_MSG_CHANNEL_NOTICE or {}) do if f == N.frame then reg = true end end
  check("channel notices are listened to", reg)
end
-- A refusal of the channel is told (the game drops it itself for a channel in
-- no chat window), once per 5 minutes; joining is quiet; the report shows it.
do
  local np = #MOCK.prints
  -- the game's own strings (1.60.1): one %s, or a channel link
  _G.CHAT_WRONG_PASSWORD_NOTICE = "Wrong password for %s."
  _G.CHAT_TRIAL_RESTRICTED_NOTICE_TRIAL = "|Hchannel:%d|h[%s]|h Free Trial accounts cannot send messages to this channel. |cffffd000|Hstorecategory:gametime|h[Click To Upgrade]|h|r"
  nf(N.frame, "CHAT_MSG_CHANNEL_NOTICE", "WRONG_PASSWORD", "", "", "5. PSSNet1", "", "", 0, 5, "PSSNet1")
  local last = MOCK.prints[#MOCK.prints] or ""
  check("refusal told (" .. last .. ")", #MOCK.prints == np + 1 and last:find("did not let you join", 1, true) ~= nil and last:find("Wrong password", 1, true) ~= nil)
  nf(N.frame, "CHAT_MSG_CHANNEL_NOTICE", "WRONG_PASSWORD", "", "", "5. PSSNet1", "", "", 0, 5, "PSSNet1")
  check("the channel name, not its number", last:find("for PSSNet1.", 1, true) ~= nil and not last:find("for 0", 1, true))
  check("the same refusal not repeated", #MOCK.prints == np + 1)
  nf(N.frame, "CHAT_MSG_CHANNEL_NOTICE", "TRIAL_RESTRICTED", "", "", "5. PSSNet1", "", "", 0, 5, "PSSNet1")
  local tr = MOCK.prints[#MOCK.prints] or ""
  check("a linked text: the name, no dead channel link (" .. tr .. ")", #MOCK.prints == np + 2
    and tr:find("[PSSNet1] Free Trial", 1, true) ~= nil and not tr:find("|Hchannel", 1, true))
  nf(N.frame, "CHAT_MSG_CHANNEL_NOTICE", "MUTED", "", "", "5. PSSNet1", "", "", 0, 5, "PSSNet1")
  check("not a refusal to enter, no join tried: kept only", #MOCK.prints == np + 2 and N.lastNotice.c == "MUTED")
  N.lastNotice = {c = "WRONG_PASSWORD", t = time()}
  PetSkillScoutDB.netEnabled = false
  N.told = {}
  nf(N.frame, "CHAT_MSG_CHANNEL_NOTICE", "BANNED", "", "", "5. PSSNet1", "", "", 0, 5, "PSSNet1")
  check("network off: nothing told", #MOCK.prints == np + 2)
  PetSkillScoutDB.netEnabled = nil
  N.lastNotice = {c = "WRONG_PASSWORD", t = time()}; PetSkillScoutDB.netNotice = "WRONG_PASSWORD"
  check("refusal kept", N.lastNotice and N.lastNotice.c == "WRONG_PASSWORD" and PetSkillScoutDB.netNotice == "WRONG_PASSWORD")
  nf(N.frame, "CHAT_MSG_CHANNEL_NOTICE", "BANNED", "", "", "1. General", "", "", 0, 1, "General")
  check("other channels ignored", N.lastNotice.c == "WRONG_PASSWORD" and #MOCK.prints == np + 2)
  nf(N.frame, "CHAT_MSG_CHANNEL_NOTICE", "YOU_JOINED", "", "", "5. PSSNet1", "", "", 0, 5, "PSSNet1")
  check("joining is quiet (no try: no check)", #MOCK.prints == np + 2 and N.checkIn == nil)
  N.lastNotice = {c = "WRONG_PASSWORD", t = time()}
  local rep = PSS:ReportText()
  local line = rep:match("net:[^\n]*") or "?"
  check("report: network line (" .. line .. ")", line:find("on=111", 1, true) and line:find("ntc=WRONG_PASSWORD", 1, true) and line:find("try=0/3", 1, true) and line:find("n=?", 1, true))
end
-- A tried join with no answer at all: said once.
do
  N.lastNotice = nil
  local oC = GetChannelName
  GetChannelName = function() return 0 end
  local np = #MOCK.prints
  N:JoinTried()
  local tick = N.frame.pssTick or N.frame:GetScript("OnUpdate")
  for _ = 1, 14 do tick(N.frame, 0.5) end
  local last = MOCK.prints[#MOCK.prints] or ""
  check("no answer: told once (" .. last .. ")", #MOCK.prints == np + 1 and last:find("/join PSSNet1", 1, true) ~= nil)
  N:JoinTried()
  for _ = 1, 14 do tick(N.frame, 0.5) end
  check("no answer again: not repeated within 5 minutes", #MOCK.prints == np + 1)
  GetChannelName = oC
end
-- A late answer still confirms the join; a right click (settings) is no join.
do
  N.noneAt = nil
  local oC = GetChannelName
  local inCh = false
  GetChannelName = function() return inCh and 5 or 0 end
  local tick = N.frame.pssTick or N.frame:GetScript("OnUpdate")
  local np = #MOCK.prints
  N:JoinTried()
  for _ = 1, 14 do tick(N.frame, 0.5) end
  inCh = true
  nf(N.frame, "CHAT_MSG_CHANNEL_NOTICE", "YOU_JOINED", "", "", "5. PSSNet1", "", "", 0, 5, "PSSNet1")
  tick(N.frame, 0.5); tick(N.frame, 0.5)
  local last = MOCK.prints[#MOCK.prints] or ""
  check("late answer: joined is said (" .. last .. ")", last == (MOCK.prints[#MOCK.prints]) and last:find(PSS:L("netJoined"), 1, true) ~= nil)
  inCh = false
  N.tryAt, N.noneAt = nil, nil
  local tries = N.joinTries
  local btn = {GetAttribute = function(_, k) if k == "macrotext1" then return "/join PSSNet1" end end}
  N:AfterJoinClick(btn, "RightButton")
  check("right click: no join tried", N.joinTries == tries)
  N:AfterJoinClick({GetAttribute = function() return nil end}, "LeftButton")
  check("no macro on the button: no join tried", N.joinTries == tries)
  N:AfterJoinClick(btn, "LeftButton")
  check("left click with the macro: join tried", N.joinTries == tries + 1)
  N.checkIn, N.tryAt = nil, nil
  GetChannelName = oC
end
-- Sharing with guild and group off: the network cannot work - the chip says why.
do
  PetSkillScoutDB.syncEnabled = false
  check("blocked: sync", N:Blocked() == "sync")
  local t = N:NeedsSyncText()
  check("needs-sync text names the switch", t:find(PSS:L("optSync"), 1, true) ~= nil and t:find(PSS:L("setAlerts"), 1, true) ~= nil)
  PetSkillScoutDB.syncEnabled = nil
  check("not blocked by default", N:Blocked() == nil)
end
-- Sends: the game's answers are counted for the report.
do
  S.results = nil
  C_ChatInfo.SendAddonMessage = function() return 12 end
  S:Send("H~r", "WHISPER", "Kim Bo")
  if MOCK.RunTimers then MOCK.RunTimers() end
  check("send results counted", S.results and S.results["12"] == 1)
end
for _, lang in ipairs({"en", "uk", "pl", "de", "fr", "it", "es", "pt", "ru"}) do
  local Lc = PSS.Locale[lang] or {}
  check("net texts in " .. lang, Lc.netJoinFail and Lc.netJoinNone and Lc.netNeedsSync
    and select(2, Lc.netJoinFail:gsub("%%s", "")) == 1 and select(2, Lc.netJoinNone:gsub("%%s", "")) == 1
    and select(2, Lc.netNeedsSync:gsub("%%s", "")) == 2)
end
print(string.format("passed %d, failed %d", passes, fails))
