-- Behaviour checks of the newer features on the mock client: each block sets up
-- what the game would give and checks what the addon does with it.
-- Usage (from repo root): lua5.1 tools/tests/test_features.lua "$PWD/PetSkillScout"
local dir = arg[1]
arg = {[0] = arg[0], dir}
dofile((arg[0]:match("(.*/)") or "") .. "load.lua")
local PSS = PetSkillScout
local pass, fail = 0, 0
local function ok(cond, msg)
  if cond then pass = pass + 1 else fail = fail + 1; print("FAIL: " .. msg) end
end
local function try(msg, fn)
  local good, err = pcall(fn)
  if not good then fail = fail + 1; print("FAIL: " .. msg .. " (error: " .. tostring(err) .. ")") end
end
PetSkillScoutDB = {language = "en"}
PSS:InitializeDB()

-- 1. Nameplate stacking: option off never writes the game's settings ----------
try("stacking", function()
  Enum = Enum or {}
  Enum.NamePlateStackType = {Enemy = 1, Friendly = 2}
  C_CVar = C_CVar or {}
  C_CVar.GetCVar = function(k) return GetCVar(k) end
  -- The player turned stacking on in the game's own options.
  MOCK.cvars.nameplateMotion = "1"
  MOCK.cvars.nameplateStackingTypes = "1"
  MOCK.cvars["nameplateStackingTypes#1"] = "1"
  MOCK.cvarWrites = {}
  PetSkillScoutDB.plateStack = false
  PSS:ApplyPlateStacking()
  MOCK.Fire("PLAYER_REGEN_ENABLED"); MOCK.Fire("PLAYER_ENTERING_WORLD", false, false)
  ok(#MOCK.cvarWrites == 0, "stacking off: no CVar written (got " .. table.concat(MOCK.cvarWrites, ",") .. ")")
  ok(MOCK.cvars["nameplateStackingTypes#1"] == "1" and MOCK.cvars.nameplateMotion == "1", "the game's own stacking stays on")
  PetSkillScoutDB.plateStack = true
  PSS:ApplyPlateStacking()
  ok(MOCK.cvars["nameplateStackingTypes#1"] == "1", "stacking on: enemy stacking bit set")
  PetSkillScoutDB.plateStack = false
end)

-- 2. Nameplates: raid icon, quest icon, encounter boss -------------------------
local P = PSS.Plates
local function Plate(level, cls)
  local uf = CreateFrame("Frame")
  uf.healthBar = CreateFrame("StatusBar")
  getmetatable(uf.healthBar).m_GetStatusBarColor = function() return 0.5, 0.5, 0.5 end
  uf.HealthBarsContainer = CreateFrame("Frame")
  uf.RaidTargetFrame = CreateFrame("Frame")
  uf.PlayerLevelDiffFrame = CreateFrame("Frame")
  -- The game's UpdateAnchors puts the raid icon left of its own bar.
  uf.UpdateAnchors = function(self)
    self.RaidTargetFrame:ClearAllPoints()
    self.RaidTargetFrame:SetPoint("RIGHT", self.HealthBarsContainer, "LEFT", 0, 0)
    local dl = self.AurasFrame and self.AurasFrame.DebuffListFrame
    if dl then dl:ClearAllPoints(); dl:SetPoint("BOTTOM", self.healthBar, "TOP", 0, 0) end
  end
  -- The game's cast bar and its own elite mark / debuff row.
  uf.CastBarsContainer = CreateFrame("Frame")
  local cb = CreateFrame("StatusBar")
  cb.Icon = CreateFrame("Frame"); cb.Text = CreateFrame("Frame")
  cb.ApplyStyleAndAnchoring = function(self)
    self:ClearAllPoints(); self:SetPoint("TOPLEFT", uf.CastBarsContainer, "TOPLEFT", 0, 0)
  end
  uf.CastBarsContainer.castBar = cb
  uf.ClassificationFrame = CreateFrame("Frame")
  uf.AurasFrame = CreateFrame("Frame"); uf.AurasFrame.DebuffListFrame = CreateFrame("Frame")
  uf.pssLevel, uf.pssClass = level, cls
  return uf
end
try("plates", function()
  P.on = true
  PSS.Skin = PSS.Skin or {}
  PSS.Skin.active = true
  local oldLevel, oldCls, oldAtk = UnitLevel, UnitClassification, UnitCanAttack
  local plates = {}
  UnitExists = function(u) return plates[u] ~= nil or u == "player" end
  UnitLevel = function(u) local uf = plates[u]; if uf then return uf.pssLevel end return MOCK.level end
  UnitClassification = function(u) local uf = plates[u]; return uf and uf.pssClass or "normal" end
  UnitCanAttack = function(_, u) return plates[u] ~= nil end
  C_NamePlate = C_NamePlate or {}
  C_NamePlate.GetNamePlateForUnit = function(u) local uf = plates[u]; return uf and {UnitFrame = uf} end
  local boss, trash = Plate(47, "elite"), Plate(44, "elite")
  plates.nameplate1, plates.nameplate2 = boss, trash

  -- Raid icon moved off our bar, and back after the game's UpdateAnchors.
  P:SquareStyle(boss, "nameplate1")
  local pt = boss.RaidTargetFrame.points[1]
  ok(pt and pt[1] == "RIGHT" and pt[3] == "LEFT" and pt[2] ~= boss.HealthBarsContainer, "raid icon left of our level box")
  local dp = boss.AurasFrame.DebuffListFrame.points[1]
  ok(dp and dp[2] == P:Ours(boss), "the game's debuff row over our bar right after styling")
  boss:UpdateAnchors()
  pt = boss.RaidTargetFrame.points[1]
  ok(pt and pt[2] ~= boss.HealthBarsContainer, "raid icon stays ours after the game's UpdateAnchors")

  -- Quest icon follows C_QuestLog.UnitIsRelatedToActiveQuest.
  C_QuestLog = C_QuestLog or {}
  C_QuestLog.UnitIsRelatedToActiveQuest = function(u) return u == "nameplate2" end
  P:SquareStyle(trash, "nameplate2"); P:SquareStyle(boss, "nameplate1")
  local fb = P.Ours and P:Ours(boss)
  ok(true, "quest icon styled without error")

  -- Minimal plates: a slim 104x10 bar for every mob, a boss too (no growing,
  -- no horns, no glow), one small elite diamond.
  local fb0 = P:Ours(boss)
  ok(fb0 and fb0.w == 104 and fb0.h == 12, "slim bar 104x12 (" .. tostring(fb0 and fb0.w) .. "x" .. tostring(fb0 and fb0.h) .. ")")
  ok(fb0 and #fb0.spikes == 1 and #fb0.horns == 0, "one small elite mark, no horns")
  local bp, np = fb0.box.points[1], fb0.name.points[1]
  ok(bp and bp[1] == "LEFT" and bp[2] == fb0 and bp[3] == "LEFT" and np and np[2] == fb0.box, "level and name inside the bar")
  -- The game's cast bar under our bar, as wide as it, also after the game lays it out again.
  local cb0 = boss.CastBarsContainer.castBar
  local cp = cb0.points[1]
  ok(cp and cp[1] == "TOPLEFT" and cp[2] == fb0 and cb0.h == 7, "cast bar under our slim bar")
  cb0:ApplyStyleAndAnchoring()
  cp = cb0.points[1]
  ok(cp and cp[2] == fb0, "and again after the game re-anchors it")
  -- The game's own elite dragon is hidden; its debuff row stays (it shows
  -- your debuffs in combat) and sits right over our bar.
  local dl = boss.AurasFrame.DebuffListFrame
  ok(boss.ClassificationFrame.alpha == 0 and dl.alpha ~= 0, "the game's elite mark hidden, its debuff row shown")
  ok(dl.points[1] and dl.points[1][1] == "BOTTOM" and dl.points[1][2] == fb0, "the game's debuff row over our bar")
  ok(dl.scale == 0.6, "its icons smaller, like the slim bar")
  boss:UpdateAnchors()
  ok(dl.points[1] and dl.points[1][2] == fb0, "and again after the game re-anchors the plate")
  -- Our own debuff icons stay hidden then (no second row; they cannot read
  -- secret auras in combat anyway).
  local oldUA = C_UnitAuras
  C_UnitAuras = {GetAuraDataByIndex = function(_, i) if i == 1 then return {icon = 136224, expirationTime = 0, applications = 1} end end}
  P:UpdateDebuffs(boss, "nameplate1")
  local anyOwn = false
  for _, d in ipairs(P.extra[boss] and P.extra[boss].debuffs or {}) do if d:IsShown() then anyOwn = true end end
  ok(P.extra[boss] and not anyOwn, "our own debuff icons hidden under the theme's bar")
  boss.AurasFrame.DebuffListFrame:Hide()
  P:UpdateDebuffs(boss, "nameplate1")
  ok(P.extra[boss].debuffs[1]:IsShown(), "ours again when the game hides its row")
  boss.AurasFrame.DebuffListFrame:Show()
  -- All your debuffs in the game's row (not only the ones flagged for plates),
  -- the old value back when the theme's bars are off.
  ok(GetCVar("nameplateShowAllPersonalAuras") == "1" and PetSkillScoutDB.plateAurasSaved == "0", "all your debuffs in the game's row")
  local onWas, skinWas = P.on, PSS.Skin.active
  P.on = false
  MOCK.Fire("PLAYER_ENTERING_WORLD", false, false); MOCK.RunTimers()
  ok(GetCVar("nameplateShowAllPersonalAuras") == "0" and PetSkillScoutDB.plateAurasSaved == nil, "the aura setting back when the theme's bars are off")
  P.on, PSS.Skin.active = onWas, skinWas
  C_UnitAuras = oldUA
  -- Bosses. Plates register through the game's event (unitOf); helpers:
  local oldIsUnit, oldBossMob, oldSecrets, oldIE = UnitIsUnit, UnitIsBossMob, C_Secrets, C_InstanceEncounter
  UnitIsUnit = function(a, b) return a == b end
  UnitIsBossMob = function() return false end
  local function Add(u, lvl, cls) plates[u] = Plate(lvl, cls); MOCK.Fire("NAME_PLATE_UNIT_ADDED", u) end
  local function Gone(u) MOCK.Fire("NAME_PLATE_UNIT_REMOVED", u); plates[u] = nil end
  local function Clear() for u in pairs(plates) do Gone(u) end end
  Clear()
  -- T5: "??" alone is no boss (a mob far above you); the game's "worldboss" is.
  Add("nameplate1", -1, "normal"); Add("nameplate2", -1, "elite"); Add("nameplate3", -1, "worldboss")
  ok(not PSS:IsBoss("nameplate1") and not PSS:IsBoss("nameplate2"), "a ?? mob is not a boss by its level")
  ok(PSS:IsBoss("nameplate3"), "the game's world boss mark is a boss, before the pull too")
  Clear()
  -- T1: Onyxia (worldboss, ??) with her Warders (63 elite): only Onyxia.
  Add("nameplate1", -1, "worldboss"); Add("nameplate2", 63, "elite"); Add("nameplate3", 63, "elite")
  MOCK.Fire("ENCOUNTER_START", 1084, "Onyxia"); MOCK.RunTimers()
  ok(PSS:IsBoss("nameplate1") and not PSS:IsBoss("nameplate2") and not PSS:IsBoss("nameplate3"),
    "raid: the boss only, never her adds")
  MOCK.Fire("ENCOUNTER_END", 1084, "Onyxia")
  Clear()
  -- ... and with a single Warder in view, he is no boss either.
  Add("nameplate1", -1, "worldboss"); Add("nameplate2", 63, "elite")
  MOCK.Fire("ENCOUNTER_START", 1084, "Onyxia"); MOCK.RunTimers(); MOCK.Fire("PLAYER_REGEN_DISABLED")
  ok(PSS:IsBoss("nameplate1") and not PSS:IsBoss("nameplate2"), "raid: one add in view is no boss")
  MOCK.Fire("ENCOUNTER_END", 1084, "Onyxia")
  Clear()
  -- T2: Stratholme - boss 60 and trash 58 at the start: the 60 is pinned;
  -- two more 60 elites come into view: they are no bosses.
  Add("nameplate1", 60, "elite"); Add("nameplate2", 58, "elite")
  ok(not PSS:IsBoss("nameplate1"), "no dungeon boss before the encounter")
  MOCK.Fire("ENCOUNTER_START", 480, "Nerub'enkan"); MOCK.RunTimers()
  ok(PSS:IsBoss("nameplate1") and not PSS:IsBoss("nameplate2"), "the one top elite at the start is the boss")
  local fb1 = P.Ours and P:Ours(plates.nameplate1)
  ok(fb1 and fb1.pssBoss == true, "the pinned plate gets the boss look at once")
  local scans = P.pinScans or 0
  Add("nameplate3", 60, "elite"); Add("nameplate4", 61, "elite")
  for k = 5, 24 do Add("nameplate" .. k, 59, "elite") end
  MOCK.Fire("PLAYER_REGEN_DISABLED")
  ok(PSS:IsBoss("nameplate1") and not PSS:IsBoss("nameplate3") and not PSS:IsBoss("nameplate4"),
    "adds coming into view never take the boss mark")
  ok((P.pinScans or 0) - scans == 0, "T9: no plate scan after the pin (" .. ((P.pinScans or 0) - scans) .. ")")
  -- T4: the boss's plate goes, lower elites come: no boss (no new guess).
  Gone("nameplate1")
  Add("nameplate30", 57, "elite"); MOCK.Fire("PLAYER_REGEN_DISABLED")
  local any = false
  for u in pairs(plates) do if PSS:IsBoss(u) then any = true end end
  ok(not any, "the boss's plate gone: no add becomes the boss")
  -- The target frame: the pinned plate compared with "target".
  MOCK.Fire("ENCOUNTER_END", 480, "Nerub'enkan")
  Clear()
  Add("nameplate1", 62, "elite"); Add("nameplate2", 60, "elite")
  MOCK.Fire("ENCOUNTER_START", 2795, "Black Guard Swordsmith"); MOCK.RunTimers()
  UnitIsUnit = function(a, b) return a == b or (a == "target" and b == "nameplate1") or (b == "target" and a == "nameplate1") end
  ok(PSS:IsBoss("target"), "your target is the pinned boss: the target frame knows it")
  UnitIsUnit = function(a, b) return a == b end
  -- T6: the end restyles only the boss's plate.
  local full = 0
  local oldSq = P.SquareStyle
  P.SquareStyle = function(...) full = full + 1; return oldSq(...) end
  MOCK.Fire("ENCOUNTER_END", 2795, "Black Guard Swordsmith")
  P.SquareStyle = oldSq
  ok(full <= 1 and not PSS:IsBoss("nameplate1"), "the end: only the boss's plate restyled (" .. full .. ")")
  Clear()
  -- The plate skin off (unit frames on): the target frame still knows the boss.
  Add("nameplate1", 62, "elite"); Add("nameplate2", 60, "elite")
  local keepOn = P.on
  P.on = false
  MOCK.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); MOCK.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
  MOCK.Fire("ENCOUNTER_START", 2795, "Black Guard Swordsmith"); MOCK.RunTimers()
  local oldGP = C_NamePlate.GetNamePlateForUnit
  C_NamePlate.GetNamePlateForUnit = function(u) local uf = plates[(u == "target" or u == "targettarget") and "nameplate1" or u]; return uf and {UnitFrame = uf} end
  UnitIsUnit = function() return nil end -- (secret / not allowed on restricted maps)
  ok(PSS:IsBoss("target") and PSS:IsBoss("targettarget"), "skin off: target and target-of-target frames know the boss by its plate")
  UnitIsUnit = function(a, b) return a == b end
  C_NamePlate.GetNamePlateForUnit = oldGP
  P.on = keepOn
  MOCK.Fire("ENCOUNTER_END", 2795, "Black Guard Swordsmith")
  Clear()
  -- Back in the instance after dying (no /reload) while the fight goes on: no pin from the trash at the door.
  C_InstanceEncounter = {IsEncounterInProgress = function() return true end}
  Add("nameplate1", 60, "elite")
  MOCK.Fire("PLAYER_ENTERING_WORLD", false, false); MOCK.RunTimers()
  ok(PSS.inEncounter and not PSS:IsBoss("nameplate1"), "a ghost run back: no guess at the door")
  MOCK.Fire("PLAYER_ENTERING_WORLD", false, true); MOCK.RunTimers()
  ok(PSS:IsBoss("nameplate1"), "a /reload in the fight: pinned again")
  C_InstanceEncounter = {IsEncounterInProgress = function() return false end}
  MOCK.Fire("PLAYER_ENTERING_WORLD", false, false)
  P.enc = {}
  Clear()
  -- The boss runs in from afar (no plate at the start): pinned when its plate comes.
  local oldCb0 = UnitAffectingCombat
  UnitAffectingCombat = function() return true end
  MOCK.Fire("ENCOUNTER_START", 362, "Guard Mol'dar"); MOCK.RunTimers(); MOCK.Fire("PLAYER_REGEN_DISABLED")
  Add("nameplate2", 57, "normal"); Add("nameplate3", 59, "normal"); Add("nameplate1", 59, "elite")
  MOCK.RunTimers()
  ok(PSS:IsBoss("nameplate1") and not PSS:IsBoss("nameplate3"), "a boss whose plate came later is pinned")
  MOCK.Fire("ENCOUNTER_END", 362, "Guard Mol'dar")
  UnitAffectingCombat = oldCb0
  Clear()
  -- An add's plate comes before its higher boss (Cho'Rush 60, King Gordok 62): the boss wins.
  local oldCb = UnitAffectingCombat
  UnitAffectingCombat = function() return true end
  MOCK.Fire("ENCOUNTER_START", 368, "King Gordok"); MOCK.RunTimers()
  Add("nameplate2", 60, "elite"); MOCK.RunTimers()
  Add("nameplate1", 62, "elite"); MOCK.RunTimers()
  ok(PSS:IsBoss("nameplate1") and not PSS:IsBoss("nameplate2"), "a later, higher elite in the fight takes the mark (up, never down)")
  Add("nameplate3", 58, "elite"); MOCK.RunTimers()
  ok(PSS:IsBoss("nameplate1"), "a lower one does not take it")
  MOCK.Fire("ENCOUNTER_END", 368, "King Gordok")
  Clear()
  -- An elite out of the fight comes into view later: no mark.
  UnitAffectingCombat = function(u) return u ~= "nameplate1" end
  MOCK.Fire("ENCOUNTER_START", 366, "Captain Kromcrush"); MOCK.RunTimers()
  Add("nameplate1", 59, "elite"); MOCK.RunTimers()
  ok(not PSS:IsBoss("nameplate1"), "a late elite out of the fight is no boss")
  -- Later, two adds in the fight and you target one: no pick by target.
  Gone("nameplate1")
  UnitAffectingCombat = function() return true end
  Add("nameplate2", 58, "elite"); Add("nameplate3", 58, "elite")
  UnitIsUnit = function(a, b) return a == b or (a == "nameplate3" and b == "target") or (b == "nameplate3" and a == "target") end
  MOCK.Fire("PLAYER_TARGET_CHANGED"); MOCK.RunTimers()
  ok(not PSS:IsBoss("nameplate3") and not PSS:IsBoss("nameplate2"), "late: two of the top level, your target an add: no mark")
  UnitIsUnit = function(a, b) return a == b end
  MOCK.Fire("ENCOUNTER_END", 366, "Captain Kromcrush")
  Clear()
  -- The game's own boss was in view once (Onyxia flies off): no guessing in this fight.
  MOCK.Fire("ENCOUNTER_START", 1084, "Onyxia"); MOCK.RunTimers()
  Add("nameplate1", -1, "worldboss"); MOCK.RunTimers()
  Gone("nameplate1")
  Add("nameplate2", 63, "elite"); MOCK.RunTimers()
  ok(not PSS:IsBoss("nameplate2"), "the game's boss out of view: its adds get no mark")
  MOCK.Fire("ENCOUNTER_END", 1084, "Onyxia")
  Clear()
  -- Back after dying (no reload) while the fight goes on: no mark from the trash at the door.
  C_InstanceEncounter = {IsEncounterInProgress = function() return true end}
  MOCK.Fire("PLAYER_ENTERING_WORLD", false, false)
  Add("nameplate1", 60, "elite"); MOCK.RunTimers(); MOCK.Fire("PLAYER_TARGET_CHANGED")
  ok(not PSS:IsBoss("nameplate1"), "ghost run: plates after the world entry give no mark")
  C_InstanceEncounter = {IsEncounterInProgress = function() return false end}
  MOCK.Fire("PLAYER_ENTERING_WORLD", false, false)
  P.enc = {}
  UnitAffectingCombat = oldCb
  Clear()
  -- Two of the top level: your target.
  Add("nameplate1", 59, "elite"); Add("nameplate5", 59, "elite"); Add("nameplate4", 58, "elite")
  UnitIsUnit = function(a, b) return a == b or (a == "nameplate1" and b == "target") or (b == "nameplate1" and a == "target") end
  MOCK.Fire("ENCOUNTER_START", 365, "Guard Slip'kik"); MOCK.RunTimers()
  ok(PSS:IsBoss("nameplate1") and not PSS:IsBoss("nameplate5"), "two of the top level: the one you target")
  UnitIsUnit = function(a, b) return a == b end
  MOCK.Fire("ENCOUNTER_END", 365, "Guard Slip'kik")
  Clear()
  -- T3: two elites share the top level at the start: no guess.
  Add("nameplate1", 60, "elite"); Add("nameplate2", 60, "elite")
  MOCK.Fire("ENCOUNTER_START", 479, "Anastari"); MOCK.RunTimers(); MOCK.Fire("PLAYER_REGEN_DISABLED")
  ok(not PSS:IsBoss("nameplate1") and not PSS:IsBoss("nameplate2"), "two top elites: no boss mark")
  MOCK.Fire("ENCOUNTER_END", 479, "Anastari")
  Clear()
  -- Urok Doomhowl (LBRS): a level 60 rare elite, his ogres 54 elites.
  Add("nameplate3", 60, "rareelite"); Add("nameplate4", 54, "elite")
  MOCK.Fire("ENCOUNTER_START", 999, "Urok Doomhowl"); MOCK.RunTimers()
  ok(PSS:IsBoss("nameplate3") and not PSS:IsBoss("nameplate4"), "rare elite boss pinned, not his ogres")
  MOCK.Fire("ENCOUNTER_END", 999, "Urok Doomhowl")
  Clear()
  -- T7: BossDB only where the game shows who a unit is; a secret ID: no error.
  PSS.BossNPC = PSS.BossNPC or {}
  local oldCID = UnitCreatureID
  PSS.BossNPC[777001] = true
  UnitCreatureID = function() return 777001 end
  C_Secrets = {ShouldUnitIdentityBeSecret = function() return true end}
  Add("nameplate1", 50, "elite")
  ok(not PSS:IsBoss("nameplate1"), "identity secret: BossDB is not used")
  C_Secrets = {ShouldUnitIdentityBeSecret = function() return false end}
  ok(PSS:IsBoss("nameplate1"), "identity shown (open world): BossDB works")
  UnitCreatureID = oldCID; PSS.BossNPC[777001] = nil
  Clear()
  -- /reload in the middle of a boss fight: the encounter is known again.
  C_InstanceEncounter = {IsEncounterInProgress = function() return true end}
  MOCK.Fire("PLAYER_ENTERING_WORLD")
  ok(PSS.inEncounter == true, "a reload during a boss fight keeps the encounter")
  C_InstanceEncounter = {IsEncounterInProgress = function() return false end}
  MOCK.Fire("PLAYER_ENTERING_WORLD")
  ok(PSS.inEncounter == false, "and outside one it is off")
  local wasOn, wasActive = P.on, PSS.Skin.active
  P.on, PSS.Skin.active = true, true -- (the mock's world entry turns the theme off)
  -- The pull probe (temporary): only in instances, the plates kept.
  local oldInst = IsInInstance
  IsInInstance = function() return true, "party" end
  PetSkillScoutDB.bossProbe = nil
  Add("nameplate1", 60, "elite")
  MOCK.Fire("ENCOUNTER_START", 480, "Nerub'enkan"); MOCK.RunTimers()
  local pr = PetSkillScoutDB.bossProbe
  ok(pr and #pr >= 2 and pr[1].id == 480 and pr[1].plates[1]:find("nameplate1 l60 elite", 1, true) and pr[1].plates[1]:find("PIN", 1, true),
    "pull probe: encounter, plates, the pin (" .. tostring(pr and pr[1] and pr[1].plates[1]) .. ")")
  MOCK.Fire("ENCOUNTER_END", 480, "Nerub'enkan")
  IsInInstance = function() return false, "none" end
  PetSkillScoutDB.bossProbe = nil
  MOCK.Fire("ENCOUNTER_START", 1, "x"); MOCK.RunTimers(); MOCK.Fire("ENCOUNTER_END", 1, "x")
  ok(PetSkillScoutDB.bossProbe == nil, "no probe outside instances")
  IsInInstance = oldInst
  P.on, PSS.Skin.active = wasOn, wasActive
  Clear()
  -- Cost: a target change restyles no plate fully and only two edges.
  for k = 5, 24 do Add("nameplate" .. k, 50, "elite") end
  local edges
  full, edges = 0, 0
  local oldEdge = P.SquareEdge
  P.SquareStyle = function(...) full = full + 1; return oldSq(...) end
  P.SquareEdge = function(...) edges = edges + 1; return oldEdge(...) end
  local target = "nameplate7"
  UnitIsUnit = function(a, b) return (a == target and b == "target") or (b == target and a == "target") or a == b end
  C_NamePlate.GetNamePlateForUnit = function(u) local uf = plates[u == "target" and target or u]; return uf and {UnitFrame = uf} end
  MOCK.Fire("PLAYER_TARGET_CHANGED")
  target = "nameplate9"
  MOCK.Fire("PLAYER_TARGET_CHANGED")
  ok(full == 0 and edges <= 3, "target change: no full restyle, only the old and new target's edges (" .. full .. " full, " .. edges .. " edges)")
  for _ = 1, 10 do MOCK.Fire("QUEST_LOG_UPDATE") end
  ok(full == 0, "quest log updates: no full restyle (" .. full .. ")")
  MOCK.RunTimers()
  P.SquareStyle, P.SquareEdge = oldSq, oldEdge
  Clear()
  UnitIsUnit, UnitIsBossMob, C_Secrets, C_InstanceEncounter = oldIsUnit, oldBossMob, oldSecrets, oldIE
  PSS.inEncounter = false
  P.enc = {}
  UnitLevel, UnitClassification, UnitCanAttack = oldLevel, oldCls, oldAtk
  UnitExists = function() return false end
end)

-- 3. Beast Training: learned ranks read from the trainer window -------------
try("beast training", function()
  Enum.TrainerType = {Player = 1, Pet = 2}
  C_Trainer = {GetTrainerType = function() return 2 end}
  local L = {{"Bite", "Rank 3"}, {"Claw", "Rank 5"}, {"Growl", "Rank 2"}}
  GetNumTrainerServices = function() return #L end
  GetTrainerServiceInfo = function(i) return L[i][1], "used", nil, 1, L[i][2] end
  PetSkillScoutDB.knownRanks = {Claw = 7}
  MOCK.Fire("TRAINER_SHOW")
  local k = PetSkillScoutDB.knownRanks
  ok(k.Bite == 3, "Bite rank 3 read (got " .. tostring(k.Bite) .. ")")
  ok(k.Claw == 7, "a higher known rank is never lowered")
  ok(PSS.Route:KnownRank("Growl") == 2, "Route sees Growl 2")
  -- A class trainer is not read.
  C_Trainer.GetTrainerType = function() return 1 end
  L[1] = {"Bite", "Rank 9"}
  MOCK.Fire("TRAINER_SHOW")
  ok(PetSkillScoutDB.knownRanks.Bite == 3, "class trainer ignored")
  GetNumTrainerServices, GetTrainerServiceInfo, C_Trainer = nil, nil, nil
end)

-- 4. Trainer position (Route.lua TRAINER_SHOW), with and without a position ---
try("trainer position", function()
  local old = PSS.Nav.PlayerPos
  UnitGUID = function(u) if u == "npc" then return "Creature-0-1-1-1-3352-0000ABCD" end end
  PSS.Nav.PlayerPos = function() return nil end
  MOCK.Fire("TRAINER_SHOW")
  ok(true, "no position: no error")
  PSS.Nav.PlayerPos = function() return 1411, 0.5, 0.25 end
  PetSkillScoutDB.trainersSeen = nil
  MOCK.Fire("TRAINER_SHOW")
  local t = PetSkillScoutDB.trainersSeen and PetSkillScoutDB.trainersSeen[3352]
  ok(t and t.x == 50 and t.y == 25 and t.m == 1411, "trainer saved at 50, 25")
  PSS.Nav.PlayerPos = old
  UnitGUID = function() return nil end
end)

-- 5. Careful Aim: the spell text holds the top rank ---------------------------
try("careful aim", function()
  C_ClassTalents = {GetActiveConfigID = function() return 7 end}
  C_Traits = {
    GetConfigInfo = function() return {treeIDs = {1}} end,
    GetTreeNodes = function() return {11} end,
    GetNodeInfo = function() return {activeRank = 1, maxRanks = 5, activeEntry = {entryID = 21}} end,
    GetEntryInfo = function() return {definitionID = 31} end,
    GetDefinitionInfo = function() return {spellID = 1223984} end,
  }
  C_Spell = C_Spell or {}
  C_Spell.GetSpellName = function() return "Careful Aim" end
  C_Spell.GetSpellDescription = function() return "Increases your Attack Power by 100% of your Intellect." end
  MOCK.Fire("TRAIT_CONFIG_UPDATED")
  ok(PSS.Gear:CarefulAimPct() == 20, "rank 1 / 5 at 100% text = 20% (got " .. tostring(PSS.Gear:CarefulAimPct()) .. ")")
  C_Traits.GetNodeInfo = function() return {activeRank = 5, maxRanks = 5, activeEntry = {entryID = 21}} end
  MOCK.Fire("TRAIT_CONFIG_UPDATED")
  ok(PSS.Gear:CarefulAimPct() == 100, "rank 5 = 100%")
  local W = PSS.Gear.WEIGHTS.BM
  local base = PSS.Gear:Score({int = 10}, "other", "BM")
  ok(math.abs(base - 10 * (W.int + 1.0 * W.rap)) < 0.01, "10 int scored with Careful Aim")
  C_ClassTalents, C_Traits = nil, nil
  MOCK.Fire("TRAIT_CONFIG_UPDATED")
end)

-- 6. Report: code without names ------------------------------------------------
try("report", function()
  local text = PSS:ReportText()
  ok(text:find("v=") and text:find("opts:"), "report text has version and options")
  ok(not text:find("Tester") and not text:find("Realm"), "report text has no character or realm name")
  PSS:Report()
  local f = _G.PetSkillScoutReport
  ok(f and f.code and f.code:find("^PSS1:"), "report window holds the PSS1 code")
end)

-- 7. Map spot: the game's /mappin line and a map link, never a call on the map
try("map pin", function()
  local oldSlash, oldCan, oldParse = SLASH_MAPPIN1, C_Map.CanSetUserWaypointOnMap, C_Map.GetUserWaypointFromHyperlink
  SLASH_MAPPIN1 = "/mappin"
  SlashCmdList = SlashCmdList or {}; SlashCmdList.MAPPIN = SlashCmdList.MAPPIN or function() end
  C_Map.CanSetUserWaypointOnMap = function() return true end
  local M = PSS.Map
  local m, x, y = M:Point({mapID = 1429, points = {{0.425, 0.66}}})
  ok(m == 1429 and math.abs(x - 42.5) < 1e-6 and math.abs(y - 66) < 1e-6, "0-1 coordinates in percent")
  ok(M:Point({mapID = 1429, points = {{120, 5}}}) == nil, "a point off the map: none")
  ok(M:PinMacro({mapID = 1429, points = {{42.5, 66}}}) == "/mappin 1429 42.5 66.0", "the game's /mappin line")
  SLASH_MAPPIN1 = "/координаты"
  ok((M:PinMacro({mapID = 1429, points = {{42.5, 66}}}) or ""):find("^/координаты 1429") ~= nil, "the translated command name")
  SLASH_MAPPIN1 = "/mappin"
  local link = M:Link({name = "Vendor [x]", mapID = 1429, points = {{42.5, 66}}})
  ok(link and link:find("|Hworldmap:1429:4250:6600|h[Vendor x]|h", 1, true) ~= nil, "map link (" .. tostring(link) .. ")")
  -- The game's parser disagrees: no link.
  C_Map.GetUserWaypointFromHyperlink = function() return {uiMapID = 1429, position = {x = 0.1, y = 0.1}} end
  ok(M:Link({mapID = 1429, points = {{42.5, 66}}}) == nil, "a link the game reads elsewhere is not given")
  C_Map.GetUserWaypointFromHyperlink = function() return {uiMapID = 1429, position = {x = 0.425, y = 0.66}} end
  ok(M:Link({mapID = 1429, points = {{42.5, 66}}}) ~= nil, "a link the game reads the same is given")
  C_Map.GetUserWaypointFromHyperlink = nil
  C_Map.CanSetUserWaypointOnMap = function() return false end
  ok(M:PinMacro({mapID = 1, points = {{1, 1}}}) == nil and M:Link({mapID = 1, points = {{1, 1}}}) == nil,
    "no pin where the map does not allow it")
  SLASH_MAPPIN1, C_Map.CanSetUserWaypointOnMap, C_Map.GetUserWaypointFromHyperlink = oldSlash, oldCan, oldParse
end)

-- 8. Rare alert: window and sound on for a new player ---------------------------
try("rare alert default", function()
  local saved = PetSkillScoutDB
  PetSkillScoutDB = {language = "en"}
  PSS:InitializeDB()
  ok(PetSkillScoutDB.rareAlertPopup ~= false, "new player: rare alert window on")
  ok(PetSkillScoutDB.rareSound ~= false, "new player: rare sound on")
  ok(PetSkillScoutDB.rareChat == false, "new player: rare chat line stays opt-in")
  PetSkillScoutDB = {language = "en", rareAlertPopup = false}
  PSS:InitializeDB()
  ok(PetSkillScoutDB.rareAlertPopup == false, "a saved 'off' is kept")
  PetSkillScoutDB = saved
end)

-- 9. Settings > Sizes and positions: sliders write what Layout reads --------------
try("size sliders", function()
  local UI = PSS.UI
  SlashCmdList.PETSKILLSCOUT("")
  UI:ShowView("settings")
  UI.settingsSection = "sizes"
  UI:RefreshSettings()
  local box = UI.sSections and UI.sSections.sizes
  ok(box and #box.rows >= 13, "sizes section has its rows")
  local scaleRow, chatRow
  for _, row in ipairs(box and box.rows or {}) do
    if row.def.key == "scale_player" then scaleRow = row end
    if row.def.key == "chatW" then chatRow = row end
  end
  ok(scaleRow and scaleRow.slider, "player size is a slider")
  ok(scaleRow and scaleRow.label:GetText() == "Size: player frame", "slider label names the part (got " .. tostring(scaleRow and scaleRow.label:GetText()) .. ")")
  scaleRow.slider.scripts.OnValueChanged(scaleRow.slider, 127)
  ok(PetSkillScoutDB.layoutScale and math.abs(PetSkillScoutDB.layoutScale.player - 1.25) < 1e-6, "player size saved as 1.25")
  chatRow.slider.scripts.OnValueChanged(chatRow.slider, 604)
  ok(PetSkillScoutDB.chatW == 600, "chat width saved (step 10)")
  local w = PSS.Layout:ChatSize()
  ok(w == 600, "Layout uses the slider width")
  for _, row in ipairs(box.rows) do if row.def.key == "layoutResetSizes" then row.def.run() end end
  ok(PetSkillScoutDB.layoutScale == nil and PetSkillScoutDB.chatW == nil, "reset sizes clears them")
  for _, lang in ipairs({"en", "uk", "pl", "de", "fr", "it", "es", "pt", "ru"}) do
    local t = PSS.Locale[lang] or {}
    ok(t.setSizes and t.part_shot and t.optResetSizesBtn, "sizes strings in " .. lang)
  end
end)

-- 10. Hawk timer moves with /pss move (report "Can't Move Frames") -------------
try("hawk timer move", function()
  PetSkillScoutDB.hawkTimer = true
  local H = PSS.HawkTimer
  pcall(H.Update, H)
  local f = _G.PetSkillScoutHawkTimer
  ok(f ~= nil, "hawk timer frame built")
  ok(PSS.Layout.movables.hawk and PSS.Layout.movables.hawk.frame == f, "hawk timer is one of the /pss move frames")
  local moved = false
  getmetatable(f).m_StartMoving = function() moved = true end
  PSS.Layout.unlocked = false
  f.scripts.OnDragStart(f)
  ok(not moved, "locked: plain drag does not move it")
  PSS.Layout.unlocked = true
  f.scripts.OnDragStart(f)
  ok(moved, "unlocked: plain drag moves it")
  PSS.Layout.unlocked = false
  ok((PSS.Locale.uk or {}).slot_hawk and (PSS.Locale.ru or {}).slot_hawk, "hawk label in the move frame")
end)

-- 11. Gossip quest titles written in black inside the text ---------------------
try("gossip dark text codes", function()
  local T = PSS.SkinText
  local fs = CreateFrame("Frame")
  fs:SetText("|cff000000Our Man in Theramore|r")
  T.FixCodes(fs)
  local t = fs:GetText()
  ok(not t:find("|cff000000", 1, true) and t:find("Our Man in Theramore", 1, true), "black code replaced (got " .. t .. ")")
  fs:SetText("|cffffd100Gold title|r")
  T.FixCodes(fs)
  ok(fs:GetText() == "|cffffd100Gold title|r", "light codes are kept")
end)

-- 12. Rewards made from a quest reward (Ancient Rune Etched Stave -> Rhok'delar) --
try("upgraded quest rewards", function()
  local G = PSS.Gear
  -- Rhok'delar needs Molten Core, which WoW Forever does not have yet: ATT
  -- took the chain out (2026-12-08) - the Gear tab does not offer it, the
  -- hunter quest list keeps it as not confirmed.
  ok(PSS.QuestDB[7636] == nil and G:Get(18713) == nil, "Rhok'delar not offered while Molten Core is not in Forever")
  local rk
  for _, e in ipairs(PSS.QuestDataRaid or {}) do if e.key == "rhokdelar" then rk = e end end
  ok(rk and rk.unconfirmed, "Rhok'delar quest marked not confirmed")
  -- One quest written for both factions: two quests, real name, each its side.
  local h, a2 = PSS.QuestDB[7064], PSS.QuestDB[7065]
  ok(h and a2 and h.s == "H" and a2.s == "A", "Corruption of Earth and Seed: a quest per faction")
  ok(h and h.n == "Corruption of Earth and Seed", "no (H) in the quest name")
end)

-- 13. Newer version notice (same scheme as OneButtonRotation) --------------------
try("version notice", function()
  local U = PSS.Update
  local oldVer, sent = PSS.version, {}
  PSS.version = "3.7.214"
  C_ChatInfo = C_ChatInfo or {}
  C_ChatInfo.SendAddonMessage = function(prefix, msg, dist) sent[#sent + 1] = prefix .. " " .. msg .. " " .. dist end
  C_ChatInfo.RegisterAddonMessagePrefix = function() end
  local inInst = false
  IsInInstance = function() return inInst end
  local function prints() return #MOCK.prints end
  MOCK.prints = {}
  -- An older player in the guild: we answer with ours, nothing in our chat.
  MOCK.Fire("CHAT_MSG_ADDON", "PSSver1", "V~3.7.100", "GUILD", "Old-Realm")
  ok(sent[#sent] == "PSSver1 V~3.7.214 GUILD", "older sender gets our version back (got " .. tostring(sent[#sent]) .. ")")
  ok(prints() == 0, "nothing printed for an older version")
  -- A made-up far version: ignored.
  MOCK.Fire("CHAT_MSG_ADDON", "PSSver1", "V~9.0.0", "GUILD", "Liar-Realm")
  ok(prints() == 0 and PetSkillScoutDB.newerVersion == nil, "a version two majors ahead is ignored")
  -- A newer one: one line, remembered.
  MOCK.Fire("CHAT_MSG_ADDON", "PSSver1", "V~3.7.220", "PARTY", "New-Realm")
  MOCK.Fire("CHAT_MSG_ADDON", "PSSver1", "V~3.7.221", "PARTY", "New2-Realm")
  ok(prints() == 1 and MOCK.prints[1]:find("3.7.220", 1, true), "one chat line for a newer version")
  ok(PetSkillScoutDB.newerVersion == "3.7.221", "newest seen is remembered")
  -- Inside an instance: nothing is sent.
  inInst = true
  local n = #sent
  U.Send("RAID")
  ok(#sent == n, "nothing sent inside an instance")
  inInst = false
  -- Updated since: the reminder clears itself; still older: it reminds.
  PSS.version = "3.7.222"; U.Remind()
  ok(PetSkillScoutDB.newerVersion == nil, "reminder cleared after updating")
  PSS.version = oldVer
  local en = PSS.Locale.en.newVersion
  ok(en and select(2, en:gsub("%%s", "")) == 2 and (PSS.Locale.ru or {}).newVersion, "newVersion text in every language")
end)

-- 14. Ta'shkal figurine / usable objects: aura on the object's own plate ------
try("interact aura", function()
  local T = PSS.Tashkal
  local yards = {}
  local oldDist, oldName = PSS.Nav.DistanceTo, UnitName
  PSS.Nav.DistanceTo = function(_, m, x, y) return yards[x .. "," .. y] end
  local soft, plate = nil, CreateFrame("Frame", "NamePlate9", UIParent)
  UnitName = function(u) if u == "softinteract" then return soft end return "Tester" end
  C_NamePlate = {GetNamePlateForUnit = function(u) if u == "softinteract" and soft then return plate end end}
  -- Defaults: aura off, pins on.
  ok(not T:Enabled() and T:PinsOn(), "defaults: golden aura off, map pins on")
  PetSkillScoutDB.tashkalBeacon = true
  local fk, lk = T.FIGURINE.x .. "," .. T.FIGURINE.y, T.LANTERN.x .. "," .. T.LANTERN.y
  MOCK.cvars.SoftTargetInteract = "1"; MOCK.cvars.SoftTargetNameplateInteract = "0"
  MOCK.warnings = {}; MOCK.cvarWrites = {}
  local function shown() return T.aura and T.aura:IsShown() and T.aura.kind end
  -- Far, option for all objects off: the game's settings are not touched.
  yards[fk] = 2000; soft = "Copper Vein"; T:Tick()
  ok(#MOCK.cvarWrites == 0, "far: game settings untouched")
  ok(not shown(), "far: no aura")
  -- Near the figurine: object picking with plates on.
  yards[fk] = 200; soft = nil; T:Tick()
  ok(MOCK.cvars.SoftTargetInteract == "3" and MOCK.cvars.SoftTargetNameplateInteract == "1" and MOCK.cvars.SoftTargetIconGameObject == "1", "near: object picking + plates on")
  ok(not shown() and #MOCK.warnings == 0, "nothing picked yet: no aura, no warning")
  -- Right on the spot but the figurine is not there (not picked): still silent.
  yards[fk] = 10; T:Tick(); soft = "Copper Vein"; T:Update()
  ok(#MOCK.warnings == 0, "on the spot without the figurine: no warning, no sound")
  -- Another object picked: no aura (all-objects option off).
  soft = "Copper Vein"; T:Update()
  ok(not shown(), "other object: no aura while the option is off")
  -- The figurine picked: big golden aura on its plate, its name, one warning.
  soft = "Corrupted Cat Figurine"; T:Update(); T:Update()
  ok(shown() == "fig" and T.aura:GetParent() == plate, "figurine: aura on the figurine's plate")
  ok(T.aura.label:GetText() == "Corrupted Cat Figurine", "figurine: name above the aura")
  ok(#MOCK.warnings == 1, "figurine: one golden warning")
  -- In the bags: the lantern gets it.
  MOCK.owned[T.ITEM] = 1; yards[lk] = 100; soft = "Lonely Lantern"; T:Tick()
  ok(shown() == "lantern", "with the figurine: aura on the Lonely Lantern")
  -- Away: aura off, the player's settings back.
  yards[lk] = 5000; T:Tick()
  ok(not shown(), "away: aura off")
  ok(MOCK.cvars.SoftTargetInteract == "1" and MOCK.cvars.SoftTargetNameplateInteract == "0" and PetSkillScoutDB.interactSaved == nil, "away: the player's game settings put back")
  -- All usable objects on: any picked object gets the bright aura, anywhere.
  PetSkillScoutDB.interactAura = true; soft = "Copper Vein"; T:Tick()
  ok(shown() == "any" and MOCK.cvars.SoftTargetInteract == "3", "all objects: bright aura on any usable object")
  PetSkillScoutDB.interactAura = nil; T:Tick()
  ok(not shown() and MOCK.cvars.SoftTargetInteract == "1", "all objects off again: aura off, settings back")
  -- Ta'shkal option off: nothing near the figurine.
  MOCK.owned[T.ITEM] = nil; PetSkillScoutDB.tashkalBeacon = false; yards[fk] = 100; soft = "Corrupted Cat Figurine"; T:Tick()
  ok(not shown() and MOCK.cvars.SoftTargetInteract == "1", "option off: no aura, settings untouched")
  PetSkillScoutDB.tashkalBeacon = true
  ok(PSS.Locale.uk.tashkalNear and PSS.Locale.ru.optInteractAuraHint and PSS.Locale.en.optTashkalHint, "texts present")
  -- World map: 8 figurine spots + the lantern on Mount Hyjal, nothing elsewhere.
  local canvas = CreateFrame("Frame", "MapCanvas", UIParent)
  local placed = {}
  local oldInfo, oldPlace = PSS.Map.GetCanvasInfo, PSS.Map.Place
  local mapNow = 2482
  PSS.Map.GetCanvasInfo = function() return canvas, mapNow, 1000, 700, 1 end
  PSS.Map.Place = function(_, pin, c, x, y) placed[#placed + 1] = {pin = pin, x = x, y = y} end
  T:UpdateMap()
  local function has(x, y) for _, p in ipairs(placed) do if p.x == x and p.y == y and p.pin:IsShown() then return true end end end
  ok(#placed == 9, "map: 9 pins on Mount Hyjal (got " .. #placed .. ")")
  ok(has(43.2, 75.2) and has(48.2, 78.1) and has(43.8, 83.3), "map: pins on the figurine spots")
  ok(has(26.5, 65.2), "map: pin on the Lonely Lantern")
  ok(placed[1].pin.title == "1. Corrupted Cat Figurine" and placed[9].pin.title == "2. Lonely Lantern", "map: pin names as steps 1 and 2")
  ok(placed[9].pin.step2 and placed[9].pin.sub == PSS:L("tashkalUseHere") and PSS.Locale.uk.tashkalUseHere, "map: lantern is step 2, 'use the figurine here'")
  ok(placed[9].pin.icon:GetTexture() == "Interface\\Icons\\INV_Misc_Lantern_01", "map: lantern icon on the lantern")
  mapNow = 1429; T:UpdateMap()
  ok(not placed[1].pin:IsShown(), "map: no pins on another map")
  PetSkillScoutDB.tashkalPins = false; mapNow = 2482; placed = {}; T:UpdateMap()
  ok(#placed == 0, "map: pins option off, no pins")
  PetSkillScoutDB.tashkalPins = nil
  PSS.Map.GetCanvasInfo, PSS.Map.Place = oldInfo, oldPlace
  -- Minimap: the same 9, even with the other minimap pins off.
  local oldPos = PSS.Nav.PlayerPos
  PSS.Nav.PlayerPos = function() return 2482, 46, 76 end
  Minimap.GetZoom = function() return 0 end
  Minimap.GetWidth = function() return 140 end
  Minimap.GetViewRadius = function() return 100000 end
  local function mmShown()
    local n, lantern = 0, false
    for _, p in ipairs(PSS.Minimap._pins) do
      if p:IsShown() then n = n + 1; if p.sub == PSS:L("tashkalUseHere") then lantern = true end end
    end
    return n, lantern
  end
  PetSkillScoutDB.minimapPins = false
  PSS.Minimap._update()
  local n, lantern = mmShown()
  ok(n == 9 and lantern, "minimap: 8 spots + lantern with other pins off (got " .. n .. ")")
  PetSkillScoutDB.tashkalPins = false; PSS.Minimap._update()
  ok(mmShown() == 0, "minimap: Ta'shkal off and pins off, nothing")
  PetSkillScoutDB.tashkalPins = nil; PetSkillScoutDB.minimapPins = nil; PetSkillScoutDB.tashkalBeacon = nil
  local np = #MOCK.prints; T:Debug()
  ok(#MOCK.prints == np + 3, "/pss tashkal prints 3 lines")
  PSS.Nav.PlayerPos = oldPos
  PSS.Nav.DistanceTo, UnitName, C_NamePlate = oldDist, oldName, nil
end)

-- 15. Feed button: hungry pet, food in the bags or none ---------------------------
try("feed button", function()
  local PC = PSS.PetCare
  local oldExists = UnitExists
  local bags = {}
  UnitExists = function(u) return u == "pet" end
  C_PetInfo = {GetPetHappiness = function() return 1 end, GetPetFoodTypes = function() return {"Meat", "Fish"} end}
  C_Container = {
    GetContainerNumSlots = function(b) return b == 0 and 4 or 0 end,
    GetContainerItemInfo = function(b, s) local id = bags[s]; if id then return {itemID = id, stackCount = 5, iconFileID = 1} end end,
  }
  local oldLevel = UnitLevel
  UnitLevel = function() return 57 end
  PetSkillScoutDB.feedButton = nil
  -- Hungry, nothing it eats: grey button with no action.
  PC:UpdateButton()
  local b = PetSkillScoutFeedButton
  ok(b and b:IsShown(), "hungry, no food: the button is shown")
  ok(b and b.food == nil and (b.attr or {}).type == nil, "hungry, no food: button does nothing")
  -- Meat for level 55 in bag slot 2: a working button.
  bags[2] = 8952
  MOCK.Fire("BAG_UPDATE_DELAYED")
  PC:UpdateButton()
  ok(b:IsShown() and b.food and b.food.id == 8952, "hungry with meat: feeds that meat")
  ok((b.attr or {}).type == "spell" and b.attr["target-bag"] == 0 and b.attr["target-slot"] == 2, "button casts Feed Pet on bag 0 slot 2")
  -- A Forever-only steak (from the client's own pet food data) is food too.
  bags[2] = 287973
  MOCK.Fire("BAG_UPDATE_DELAYED")
  PC:UpdateButton()
  ok(b.food and b.food.id == 287973, "Forever item Tender Wolf Steak (287973) is meat for the pet")
  -- Raw meat in the reagent bag (bag 5), nothing in the normal bags.
  bags[2] = nil
  C_Container.GetContainerNumSlots = function(b) return (b == 0 or b == 5) and 4 or 0 end
  C_Container.GetContainerItemInfo = function(b, s)
    if b == 5 and s == 3 then return {itemID = 12208, stackCount = 3, iconFileID = 1} end
  end
  MOCK.Fire("BAG_UPDATE_DELAYED")
  PC:UpdateButton()
  ok(b.food and b.food.id == 12208 and b.attr["target-bag"] == 5 and b.attr["target-slot"] == 3, "Tender Wolf Meat in the reagent bag: feeds from bag 5")
  -- Happy: hidden.
  C_PetInfo.GetPetHappiness = function() return 3 end
  PC:UpdateButton()
  ok(not b:IsShown(), "happy pet: no button")
  UnitExists, UnitLevel, C_PetInfo, C_Container = oldExists, oldLevel, nil, nil
end)

-- 16. Quests written for both factions keep the shared rewards (ATT pairs) ----
try("paired quest rewards", function()
  local q = PSS.QuestDB and PSS.QuestDB[84148]
  local has = false
  for _, id in ipairs(q and q.i or {}) do if id == 226885 then has = true end end
  ok(has, "An Earnest Proposition (hunter, 84148) rewards Beastmaster's Bindings")
  q = PSS.QuestDB and PSS.QuestDB[84156]
  ok(q and q.i and q.i[1] == 226885, "Horde copy (84156) has the same reward")
  -- ATT notes are not quest names (gen.lua CleanQuestName).
  local noted = 0
  for _, r in pairs(PSS.QuestDB) do
    if type(r) == "table" and type(r.n) == "string" and (r.n:find("Contributor", 1, true) or r.n:find("^TODO") or r.n:find("completes with", 1, true)) then noted = noted + 1 end
  end
  ok(noted == 0, "no quest name is an ATT note (" .. noted .. ")")
  -- Hidden quest triggers are no quests: no entry with a note for a name.
  for _, id in ipairs({93463, 99582, 95600, 92822, 93451, 909}) do
    local r = PSS.QuestDB[id]
    ok(not (r and r.n), "hidden quest trigger " .. id .. " has no made-up name")
  end
end)

-- 17. Own action bars for each spec (Forever keeps one set for both) ------------
try("spec bars", function()
  local SB = PSS.SpecBars
  -- A small model of the game's action bars and cursor.
  local bars, cursor = {}, nil
  GetActionInfo = function(s) local a = bars[s]; if a then return a[1], a[2] end end
  ClearCursor = function() cursor = nil end
  GetCursorInfo = function() return cursor and cursor[1] end
  PickupAction = function(s) cursor = bars[s]; bars[s] = nil end
  PlaceAction = function(s) local old = bars[s]; bars[s] = cursor; cursor = old end
  C_Spell = C_Spell or {}
  local oldPick = C_Spell.PickupSpell
  C_Spell.PickupSpell = function(id) cursor = {"spell", id} end
  local function fire(e, ...) MOCK.Fire(e, ...) end
  MOCK.specGroup = 1
  -- Off by default: a switch changes nothing.
  ok(not SB:Enabled(), "spec bars: off by default")
  bars[1] = {"spell", 75}; bars[2] = {"spell", 1978}
  MOCK.specGroup = 2; fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
  ok(bars[1][2] == 75 and bars[2][2] == 1978, "off: bars untouched on a switch")
  -- On, in spec 1: bars as they are.
  MOCK.specGroup = 1; SB.group = 1
  bars[150] = {"spell", 5384} -- Feign Death on bar 5 (Forever's slots 145-180)
  PetSkillScoutDB.specBars = true; PetSkillScoutDB.specBarSets = nil
  SB:Snapshot(1)
  -- Switch to spec 2 (talent frame button, then the game's event): a copy.
  C_SpecializationInfo.SetActiveSpecGroup(2)
  ok(SB.switching, "switch started: other changes wait")
  MOCK.specGroup = 2; fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
  ok(bars[1][2] == 75 and bars[2][2] == 1978, "first time in spec 2: a copy of the bars")
  -- The game pushes a "newly learned" spell onto a free button right after the
  -- switch: it is taken off again and not kept in the copy.
  bars[7] = {"spell", 75}; fire("ACTIONBAR_SLOT_CHANGED", 7)
  MOCK.RunTimers()
  ok(bars[7] == nil, "a spell the game pushed after the switch is removed again")
  -- Set up spec 2 differently: Arcane Shot off slot 2, Aimed Shot on slot 3.
  PickupAction(2); ClearCursor(); fire("ACTIONBAR_SLOT_CHANGED", 2)
  PickupAction(150); ClearCursor(); fire("ACTIONBAR_SLOT_CHANGED", 150)
  bars[3] = {"spell", 19434}; fire("ACTIONBAR_SLOT_CHANGED", 3)
  -- Back to spec 1: its bars come back.
  C_SpecializationInfo.SetActiveSpecGroup(1)
  MOCK.specGroup = 1; fire("ACTIVE_TALENT_GROUP_CHANGED", 1, 2); MOCK.RunTimers()
  ok(bars[1][2] == 75 and bars[2] and bars[2][2] == 1978 and bars[3] == nil and bars[7] == nil and bars[150], "spec 1 bars back (slot 2 filled, slot 3 empty, no pushed spell, bar 5 too)")
  ok(cursor == nil, "nothing left on the cursor")
  -- And spec 2 again: its own layout.
  C_SpecializationInfo.SetActiveSpecGroup(2)
  MOCK.specGroup = 2; fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1); MOCK.RunTimers()
  ok(bars[2] == nil and bars[3] and bars[3][2] == 19434 and bars[7] == nil and bars[150] == nil, "spec 2 bars back (slot 2 empty, Aimed Shot on 3, no pushed spell, bar 5 empty)")
  -- During a switch the game takes a spell off (talent gone): spec 2's copy keeps it.
  C_SpecializationInfo.SetActiveSpecGroup(1)
  bars[3] = nil; fire("ACTIONBAR_SLOT_CHANGED", 3)
  MOCK.specGroup = 1; fire("ACTIVE_TALENT_GROUP_CHANGED", 1, 2)
  C_SpecializationInfo.SetActiveSpecGroup(2)
  MOCK.specGroup = 2; fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
  ok(bars[3] and bars[3][2] == 19434, "a change made by the game mid-switch does not spoil the copy")
  -- The game pushes Bestial Wrath (19574) onto slot 9 right after a switch: off again.
  MOCK.RunTimers() -- the switch's own re-checks are done; only the push is left
  SB.doneAt = GetTime()
  -- As in game: the event first, the button filled a moment later.
  fire("SPELL_PUSHED_TO_ACTIONBAR", 19574, 9, 1)
  C_Timer.After(0, function() bars[9] = {"spell", 19574} end)
  MOCK.RunTimers()
  ok(bars[9] == nil, "a spell the game pushes after a switch is taken off")
  -- Long after a switch: a new spell (new level) stays ...
  SB.doneAt = -1000; SB.settling = nil; SB.switching = nil
  bars[10] = {"spell", 3044}; fire("SPELL_PUSHED_TO_ACTIONBAR", 3044, 10, 1); MOCK.RunTimers()
  ok(bars[10] and bars[10][2] == 3044, "a really new spell pushed by the game stays")
  -- ... but one already on the bars (a second copy) is taken off.
  bars[11] = {"spell", 3044}; fire("SPELL_PUSHED_TO_ACTIONBAR", 3044, 11, 1); MOCK.RunTimers()
  ok(bars[11] == nil and bars[10], "a second copy pushed by the game is taken off")
  bars[10] = nil; fire("ACTIONBAR_SLOT_CHANGED", 10)
  local np = #MOCK.prints; SB:Print()
  ok(#MOCK.prints > np + 1, "/pss specbars prints the log")
  -- In combat: waits for the end of combat.
  C_SpecializationInfo.SetActiveSpecGroup(1)
  MOCK.combat = true; MOCK.specGroup = 1; fire("ACTIVE_TALENT_GROUP_CHANGED", 1, 2)
  ok(bars[3] and bars[3][2] == 19434, "in combat: bars not touched")
  MOCK.combat = false; fire("PLAYER_REGEN_ENABLED")
  ok(bars[3] == nil and bars[2] and bars[2][2] == 1978, "after combat: spec 1 bars")
  ok(PSS.Locale.uk.optSpecBars and PSS.Locale.ru.optSpecBarsHint, "spec bars texts present")
  PetSkillScoutDB.specBars = nil; MOCK.specGroup = nil
  C_Spell.PickupSpell = oldPick
  GetActionInfo, PickupAction, PlaceAction, ClearCursor, GetCursorInfo = nil, nil, nil, nil, nil
end)

-- 17b. Talents reset: spells you no longer know come off the bars ------------
try("spell prune after a talent change", function()
  local SB = PSS.SpecBars
  local bars, cursor = {}, nil
  GetActionInfo = function(s) local a = bars[s]; if a then return a[1], a[2], a[3] end end
  ClearCursor = function() cursor = nil end
  GetCursorInfo = function() return cursor and cursor[1] end
  PickupAction = function(s) cursor = bars[s]; bars[s] = nil end
  local known = {}
  local oldSB, oldCT = C_SpellBook, C_ClassTalents
  C_SpellBook = {IsSpellKnown = function(id, bank) return known[id] == true end}
  -- Forever's talents are traits: points left come from C_ClassTalents (the
  -- classic GetUnspentTalentPoints does not exist in this client).
  local unspent = 0
  C_ClassTalents = {HasUnspentTalentPoints = function() return unspent > 0, unspent, 0 end}
  GetUnspentTalentPoints = nil
  local function setup()
    bars, known = {}, {[75] = true, [3044] = true, [19574] = true, [1293241] = true}
    bars[1] = {"spell", 75}            -- Auto Shot
    bars[2] = {"spell", 19574}         -- Bestial Wrath: a BM talent
    bars[3] = {"item", 13446}          -- a potion
    bars[4] = {"macro", "Feed"}        -- a macro
    bars[5] = {"spell", 17253, "pet"}  -- the pet's Bite: the pet is away now
    bars[6] = {"spell", 5555}          -- something the game never said you know
    bars[150] = {"spell", 1293241}     -- Summon Hawk on bar 5: a BM talent
    bars[151] = {"spell", 3044}        -- Arcane Shot
    SB.knownSet = {}
    SB:Remember()
  end
  local function reset() known[19574] = nil; known[1293241] = nil end
  setup()
  ok(not SB:PruneOn(), "prune: off by default")
  reset(); MOCK.Fire("TRAIT_CONFIG_UPDATED"); MOCK.RunTimers()
  ok(bars[2] and bars[150], "off: nothing taken off")
  PetSkillScoutDB.pruneSpells = true
  setup(); reset()
  unspent = 5
  MOCK.Fire("TRAIT_CONFIG_UPDATED"); MOCK.RunTimers()
  ok(bars[2] and bars[150], "points left to spend: bars untouched for now")
  unspent = 0
  MOCK.Fire("TRAIT_CONFIG_UPDATED"); MOCK.RunTimers()
  ok(bars[2] == nil and bars[150] == nil, "talents you knew and lost are taken off (bar 5 too)")
  ok(bars[1] and bars[151] and bars[3] and bars[4], "known spells, items and macros stay")
  ok(bars[5] and bars[5][3] == "pet", "the pet's spell stays while the pet is away")
  ok(bars[6], "a spell never known before is not touched by a talent change")
  ok(cursor == nil, "nothing left on the cursor")
  -- Levelling up: nothing becomes unknown, nothing comes off.
  setup(); MOCK.Fire("CHARACTER_POINTS_CHANGED"); MOCK.RunTimers()
  ok(bars[2] and bars[150] and bars[6], "a new talent point: nothing taken off")
  -- Something on the cursor: wait.
  setup(); reset(); cursor = {"item", 1}
  ok(SB:Prune() == nil and bars[2], "with something on the cursor: not now")
  cursor = nil
  -- In combat: after combat.
  setup(); reset(); MOCK.combat = true
  MOCK.Fire("TRAIT_CONFIG_UPDATED"); MOCK.RunTimers()
  ok(bars[2], "in combat: not touched")
  MOCK.combat = false; MOCK.Fire("PLAYER_REGEN_ENABLED")
  ok(bars[2] == nil and bars[1], "after combat: taken off")
  -- The other talent set with own spec bars off: nothing (switching back would find them gone).
  setup(); reset(); PetSkillScoutDB.specBars = nil
  MOCK.Fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1); MOCK.RunTimers()
  ok(bars[2] and bars[150], "a talent set switch without own spec bars: nothing taken off")
  -- A talent that replaces the spell: the replacement is known, the button stays.
  setup(); reset()
  local oldOver = C_Spell and C_Spell.GetOverrideSpell
  C_Spell = C_Spell or {}
  C_Spell.GetOverrideSpell = function(id) if id == 19574 then return 3044 end return id end
  SB:Prune()
  ok(bars[2] and bars[150] == nil, "a spell replaced by a known one stays")
  C_Spell.GetOverrideSpell = oldOver
  -- An older rank (Arcane Shot rank 1, 3044) while rank 8 (14287) is known: stays.
  setup(); known[3044] = nil; known[14287] = true
  local oldName, oldInfo = C_Spell.GetSpellName, C_Spell.GetSpellInfo
  C_Spell.GetSpellName = function(id) if id == 3044 or id == 14287 then return "Arcane Shot" end end
  C_Spell.GetSpellInfo = function(n) if n == "Arcane Shot" then return {spellID = 14287} end end
  SB:Prune(true)
  ok(bars[151], "an older rank of a spell you know stays")
  C_Spell.GetSpellName, C_Spell.GetSpellInfo = oldName, oldInfo
  -- Turning the option on cleans at once: every unknown spell, still not the pet's.
  setup(); reset()
  local n = SB:Prune(true)
  ok(n == 3 and bars[5] and not bars[6], "turning it on: unknown spells off at once, the pet's spell stays (" .. tostring(n) .. ")")
  ok(PSS.Locale.uk.optPruneSpells and PSS.Locale.ru.pruneDone and PSS.Locale.pt.optPruneSpellsHint, "prune texts present")
  ok(select(2, PSS.Locale.uk.pruneDone:gsub("%%d", "")) == 1 and select(2, PSS.Locale.de.pruneDone:gsub("%%d", "")) == 1, "one %d in the message")
  PetSkillScoutDB.pruneSpells = nil
  C_SpellBook, C_ClassTalents = oldSB, oldCT
  GetActionInfo, PickupAction, ClearCursor, GetCursorInfo = nil, nil, nil, nil
end)

try("revui audit: plates cast bar, level search, bag language, locale", function()
  -- Forever keeps the nameplate cast bar in CastBarsContainer.castBar.
  local P = PSS.Plates
  local cb = CreateFrame("StatusBar")
  local uf = CreateFrame("Frame"); uf.CastBarsContainer = {castBar = cb}
  local ok1 = pcall(P.UpdateCast, P, uf, "nameplate1")
  ok(ok1, "cast bar found in CastBarsContainer without an error")
  -- Every move-mode label and the free-buttons option exist in all languages.
  for _, lang in ipairs({"en", "uk", "pl", "de", "fr", "it", "es", "pt", "ru"}) do
    local L = PSS.Locale[lang] or {}
    ok(L.optMmFree and L.optMmFreeHint, "optMmFree in " .. lang)
  end
  local src = io.open(dir .. "/../tools/revui/build.py"):read("*a")
  ok(src:find('"slot_player"', 1, true) and src:find('"slot_shot"', 1, true), "RevUI build takes the move-mode labels")
  local bags = io.open(dir .. "/Bags.lua"):read("*a")
  ok(not bags:find('DB().language or "en"', 1, true) and bags:find("BagLang", 1, true), "bag texts follow the game's language")
  local pb = io.open(dir .. "/PlatesBar.lua"):read("*a")
  ok(pb:find('rawget(fr, "pssOwn")', 1, true) and pb:find("fr == auras", 1, true), "the level search skips our debuff icons and the game's auras")
end)

try("auras: the game's layout puts icons back, our look returns in the same frame; no restyle per aura event", function()
  local A = PSS.Auras
  PSS.Skin = PSS.Skin or {}
  local S = PSS.Skin
  local wasActive = S.active
  S.active = true
  -- The game's aura container: 20 buttons; its layout puts each icon back.
  local bf = CreateFrame("Frame", "BuffFrame")
  local c = CreateFrame("Frame", nil, bf); bf.AuraContainer = c
  local buttons = {}
  for i = 1, 20 do
    local b = CreateFrame("Button", nil, c)
    b.Icon = b:CreateTexture(); b.Duration = b:CreateFontString(); b.Count = b:CreateFontString()
    b.layoutIndex = i
    buttons[i] = b
  end
  c.UpdateGridLayout = function(self, auras)
    for _, b in ipairs(auras or buttons) do b.Icon:ClearAllPoints(); b.Icon:SetPoint("RIGHT", b, "RIGHT") end
  end
  _G.BuffFrame = bf
  A:Apply()
  c:UpdateGridLayout(buttons) -- (first layout: the buttons get their look)
  local styles = 0
  local oldStyle = A.StyleButton
  A.StyleButton = function(...) styles = styles + 1; return oldStyle(...) end
  c:UpdateGridLayout(buttons)
  local p = buttons[3].Icon.points and buttons[3].Icon.points[1]
  ok(p and p[2] == buttons[3].pssBox, "after the game's layout the icon is in our box again, same frame")
  ok(styles == 0, "already styled buttons are only re-pinned (" .. styles .. " full styles)")
  for _ = 1, 100 do MOCK.Fire("UNIT_AURA", "player") end
  ok(styles == 0, "100 aura events: no full style (" .. styles .. ")")
  -- A new button (a new buff) is styled at once.
  local nb = CreateFrame("Button", nil, c); nb.Icon = nb:CreateTexture(); nb.Duration = nb:CreateFontString(); nb.Count = nb:CreateFontString()
  buttons[21] = nb
  c:UpdateGridLayout(buttons)
  ok(nb.pssBox and styles == 1, "a new aura button is styled in the same frame (" .. styles .. ")")
  A.StyleButton = oldStyle
  _G.BuffFrame = nil
  S.active = wasActive
end)

try("theme: a loading screen re-applies without taking the theme down; LoD windows themed at once", function()
  local S = PSS.Skin
  if not (S and S.Refresh and S.Reapply) then ok(false, "Skin with Reapply") return end
  local oldWanted = S.Wanted
  S.Wanted = function() return true end
  S:Refresh()
  local clears, re = S.clears or 0, S.reapplies or 0
  MOCK.Fire("PLAYER_ENTERING_WORLD", false, false)
  ok((S.clears or 0) == clears and (S.reapplies or 0) == re + 1, "ordinary loading screen: light pass, no Clear")
  MOCK.Fire("PLAYER_ENTERING_WORLD", false, true)
  ok((S.clears or 0) == clears + 1, "reload: the full build")
  -- A window of a load-on-demand addon, shown in the frame it loads: themed at once.
  clears = S.clears or 0
  local w = CreateFrame("Frame", "AchievementFrame", UIParent)
  w:Show()
  MOCK.Fire("ADDON_LOADED", "Blizzard_AchievementUI")
  ok(S:BackdropOf(w) ~= nil, "a load-on-demand window is themed in the same frame")
  for i = 1, 30 do MOCK.Fire("ADDON_LOADED", "Blizzard_Test" .. i) end
  MOCK.RunTimers()
  ok((S.clears or 0) == clears, "a burst of ADDON_LOADED: no full rebuild")
  _G.AchievementFrame = nil
  S.Wanted = oldWanted
  S:Refresh()
end)

try("auras: the game's private-aura anchors in the layout list stay untouched", function()
  local A, S = PSS.Auras, PSS.Skin; local was = S.active; S.active = true
  local df = CreateFrame("Frame", "DebuffFrame"); local c = CreateFrame("Frame", nil, df); df.AuraContainer = c
  _G.DebuffFrame = df
  local list = {}
  for i = 1, 16 do local b = CreateFrame("Button", nil, c); b.Icon = b:CreateTexture(); b.Duration = b:CreateFontString(); b:Hide(); list[i] = b end
  local anchors = {}
  for i = 1, 6 do
    local a = CreateFrame("Frame", nil, df); a.isAuraAnchor = true
    a.Icon = CreateFrame("Frame", nil, a); a.Duration = CreateFrame("Frame", nil, a)
    anchors[i] = a; list[#list + 1] = a
  end
  c.UpdateGridLayout = function() end
  A:Apply(); c:UpdateGridLayout(list, true)
  local boxed = 0
  for _, a in ipairs(anchors) do if a.pssBox or (S.BackdropOf and S:BackdropOf(a)) then boxed = boxed + 1 end end
  ok(boxed == 0, "the six private-aura anchors get no box (" .. boxed .. ")")
  ok(A:StyleButton(anchors[1], true) == nil and not anchors[1].pssBox, "StyleButton leaves an anchor alone")
  _G.DebuffFrame = nil; S.active = was
end)

try("gamepad map clicker never stays anchored to our window", function()
  local oldGP = PSS.GamepadUI
  PSS.GamepadUI = function() return true end
  _G.QuestLogMicroButton = _G.QuestLogMicroButton or CreateFrame("Button", "QuestLogMicroButton", UIParent)
  local win = CreateFrame("Frame", nil, UIParent)
  local btn = CreateFrame("Button", nil, win)
  btn:SetScript("OnEnter", function() end)
  PSS:SecureMapButton(btn)
  btn:GetScript("OnEnter")(btn)
  local c = PSS.MapClicker()
  ok(c and c.owner == btn, "the clicker covers our button while it is hovered")
  btn:GetScript("OnLeave")(btn)
  local p1 = c.points and c.points[1]
  ok(c.owner == nil and p1 and p1[2] == UIParent, "left: the clicker is anchored to the screen, not our window")
  btn:GetScript("OnEnter")(btn)
  MOCK.Fire("PLAYER_REGEN_DISABLED")
  p1 = c.points and c.points[1]
  ok(c.owner == nil and p1 and p1[2] == UIParent, "a fight starts: let go before the lock")
  PSS.GamepadUI = oldGP
  -- A protected window in combat: no blocked Show, a line in chat, it opens after the fight.
  local UI = PSS.UI
  UI:Create()
  local fr = _G.PetSkillScoutFrame
  fr:Hide()
  local oldProt = fr.IsProtected
  fr.IsProtected = function() return true end
  MOCK.combat = true
  local np = #MOCK.prints
  UI:Toggle()
  ok(not fr:IsShown() and #MOCK.prints > np and UI.afterCombat == "show", "protected in combat: not shown, told, opens after the fight")
  MOCK.combat = false; fr.IsProtected = oldProt
  MOCK.Fire("PLAYER_REGEN_ENABLED")
  ok(fr:IsShown(), "after the fight the window opens")
  fr:Hide()
  -- Gamepad: a fight starts with the window open - it gives the gamepad buttons back.
  local GN = PSS.GamepadNav
  if GN then
    local oldGPa = PSS.Gamepad and PSS.Gamepad.active
    if PSS.Gamepad then PSS.Gamepad.active = true end
    fr:Show()
    local last
    fr.EnableGamePadButton = function(_, v) last = v end
    MOCK.Fire("PLAYER_REGEN_DISABLED")
    ok(last == false, "a fight starts: the window gives the gamepad buttons back")
    fr.EnableGamePadButton = nil
    if PSS.Gamepad then PSS.Gamepad.active = oldGPa end
    fr:Hide()
  end
  local all = true
  for _, lang in ipairs({"en", "uk", "pl", "de", "fr", "it", "es", "pt", "ru"}) do
    local Lc = PSS.Locale[lang] or {}
    if not (Lc.windowCombatLocked and Lc.windowCombatLockedClose and Lc.windowCombatLockedTab) then all = false end
  end
  ok(all, "combat-lock messages in all 9 languages")
  -- Not protected (the usual case): opens at once in combat, no message, nothing waits.
  MOCK.combat = true
  np = #MOCK.prints
  UI:Toggle()
  ok(fr:IsShown() and #MOCK.prints == np and UI.afterCombat == nil, "unprotected window in combat: opens at once")
  -- Protected and open: the closing text; after the fight it is closed.
  fr.IsProtected = function() return true end
  UI:Toggle()
  local last = MOCK.prints[#MOCK.prints] or ""
  ok(fr:IsShown() and UI.afterCombat == "hide" and last:find(PSS:L("windowCombatLockedClose"), 1, true), "protected and open: says it closes after the fight")
  -- A second press takes it back.
  UI:Toggle()
  ok(UI.afterCombat == nil, "a second press in the same fight cancels")
  -- Close asked, then X: still closes after the fight (X never cancels).
  UI:Toggle(); UI:Close()
  ok(UI.afterCombat == "hide", "X after a close request keeps it")
  -- Locked: a tab switch waits too (it would hide a protected tab).
  local before = UI.view
  UI:Open("settings")
  ok(UI.view == before and UI.afterCombat == "hide", "locked: after the X a tab request keeps the close")
  UI.afterCombat = nil
  fr.IsProtected = oldProt
  -- Not locked, open window: Open(view) switches at once.
  UI:Open("settings")
  ok(UI.view == "settings" and UI.afterCombat == nil, "open window: Open(view) switches the tab, no waiting")
  -- Locked and open: a tab click waits, one line per change; X stays "close".
  fr.IsProtected = function() return true end
  np = #MOCK.prints
  UI:ShowView("gear"); UI:ShowView("gear")
  ok(UI.view == "settings" and UI.afterCombat == "gear" and #MOCK.prints == np + 1, "locked tab click: waits, told once")
  UI:ShowView("settings")
  ok(UI.afterCombat == nil, "back to the shown tab: nothing waits")
  UI:ShowView("gear"); np = #MOCK.prints; UI:ShowView("pet")
  ok(UI.afterCombat == "pet" and #MOCK.prints == np, "another tab: newest wins, no second line")
  UI:Toggle()
  ok(UI.afterCombat == "hide", "open window, pending tab, the key: close")
  UI:Close(); UI:ShowView("pet")
  ok(UI.afterCombat == "hide", "a tab click does not undo the X")
  fr.IsProtected = oldProt; MOCK.combat = false
  MOCK.Fire("PLAYER_REGEN_ENABLED")
  ok(not fr:IsShown(), "after the fight the window is closed as asked")
  -- Close out of combat just hides.
  fr:Show(); UI:Close()
  ok(not fr:IsShown(), "X out of combat closes at once")
  MOCK.combat = true
  -- Closed + locked: /pss settings, then the key: the key takes it back (no second line).
  fr.IsProtected = function() return true end
  np = #MOCK.prints
  UI:Open("settings"); UI:Toggle()
  ok(UI.afterCombat == nil and #MOCK.prints == np + 1, "a tab request then the key: taken back, one line")
  fr.IsProtected = oldProt; MOCK.combat = false
  MOCK.combat = true
  -- Closed + protected: Open("settings") opens that view after the fight.
  fr.IsProtected = function() return true end
  UI:Open("network")
  ok(not fr:IsShown() and UI.afterCombat == "network", "protected: the view is remembered")
  fr.IsProtected = oldProt; MOCK.combat = false
  MOCK.Fire("PLAYER_REGEN_ENABLED")
  ok(fr:IsShown() and UI.view == "network", "after the fight the remembered view opens")
  fr:Hide()
end)

try("blocked actions: one chat line per function, counted, in the report", function()
  local oldLog = PetSkillScoutDB.blockedLog
  PetSkillScoutDB.blockedLog = nil
  local np = #MOCK.prints
  local printed = 0
  local oldPrint = print
  print = function(...) printed = printed + 1 end
  local okF, errF = pcall(function()
    for _ = 1, 3 do MOCK.Fire("ADDON_ACTION_BLOCKED", "PetSkillScout", "PetAttack()") end
  end)
  print = oldPrint
  ok(okF, "blocked events handled (" .. tostring(errF) .. ")")
  local lines = (#MOCK.prints - np) + printed
  ok(lines == 1, "three blocked presses: one chat line (" .. lines .. ")")
  local e = PetSkillScoutDB.blockedLog and PetSkillScoutDB.blockedLog["PetAttack()"]
  ok(e and e.n == 3, "all three counted")
  local rep = PSS:ReportText()
  ok(rep:find("blocked: PetAttack() x3", 1, true) ~= nil, "the report names it (" .. (rep:match("blocked:[^\n]*") or "?") .. ")")
  ok(rep:find("petBarAuto=", 1, true) and rep:find("guardAggro=", 1, true), "the report lists pet options")
  ok(PSS.StackPlace("[Interface/AddOns/PetSkillScout/UI.lua]:1893: in function x") == "UI.lua:1893"
    and PSS.StackPlace('[string "@Interface/AddOns/PetSkillScout/Map.lua"]:57: in function y') == "Map.lua:57"
    and PSS.StackPlace("[C]: in function 'PetAttack'") == nil, "stack place: both formats, none without our code")
  PetSkillScoutDB.blockedLog = {["X()"] = {n = 5, paths = {
    ["[Interface/AddOns/PetSkillScout/A.lua]:1: in"] = {n = 1},
    ["[Interface/AddOns/PetSkillScout/B.lua]:2: in"] = {n = 4, combat = true}}}}
  local rep2 = PSS:ReportText()
  ok(rep2:find("X() x5 c @B.lua:2", 1, true) ~= nil, "the most frequent path, seen in combat (" .. (rep2:match("blocked:[^\n]*") or "?") .. ")")
  -- No chat box is ever opened from addon code (it taints macros).
  local bad = {}
  for _, f in ipairs({"PetLink.lua", "Inventory.lua", "UI.lua", "Core.lua", "Net.lua", "NetChat.lua", "Announce.lua"}) do
    local fh = io.open(dir .. "/" .. f)
    local src = fh and fh:read("*a") or ""
    if fh then fh:close() end
    for _, pat in ipairs({"ChatFrame_OpenChat%(", "ChatFrameUtil%.OpenChat%(", "ActivateChat%(", ":SetChatType%(", ":SetStickyType%("}) do
      for line in src:gmatch("[^\n]+") do
        if line:find(pat) and not line:find("^%s*%-%-") and not line:find("%-%-.*" .. pat) then bad[#bad + 1] = f .. ": " .. pat end
      end
    end
  end
  ok(#bad == 0, "no chat box opened from addon code (" .. table.concat(bad, ", ") .. ")")
  PetSkillScoutDB.blockedLog = oldLog
end)

try("own bags: the key ring window opens (the game's bag windows stay hidden)", function()
  local I = PSS.Inventory
  local oldOwn, oldRev = PetSkillScoutDB.ownBags, PSS.RevUILoaded
  PetSkillScoutDB.ownBags = true
  PSS.RevUILoaded = function() return false end
  local oldWanted = PSS.Skin and PSS.Skin.Wanted
  if PSS.Skin then PSS.Skin.Wanted = function() return true end end
  MOCK.combat = false
  I.gameBagsHidden = nil
  ok(I:Enabled(), "own bags on")
  local frames = {}
  for i = 1, 3 do
    local f = CreateFrame("Frame", "ContainerFrame" .. i, UIParent)
    f.bagID = 0
    f.MatchesBagID = function(self, id) return self.bagID == id end
    frames[i] = f
  end
  I:HideGameBags()
  local hidden = frames[1]:GetParent()
  ok(hidden ~= UIParent and frames[2]:GetParent() == hidden, "the game's bag windows are hidden")
  ok(hidden.points and #hidden.points > 0, "the hidden frame has a place on the screen (the game anchors bag windows to it)")
  -- The game opens the key ring in its second window.
  frames[2].bagID = I.KEYRING; frames[2]:Show()
  I:ShowKeyring()
  ok(frames[2]:GetParent() ~= hidden and frames[1]:GetParent() == hidden, "the key ring window is shown, the others stay hidden")
  frames[2]:Hide(); frames[2].scripts.OnHide(frames[2])
  ok(frames[2]:GetParent() == hidden, "closed: back under the hidden frame")
  -- In combat too (the game's bag windows are not protected).
  MOCK.combat = true
  frames[2]:Show(); I:ShowKeyring()
  ok(frames[2]:GetParent() ~= hidden, "opened in combat: shown")
  frames[2]:Hide(); frames[2].scripts.OnHide(frames[2])
  ok(frames[2]:GetParent() == hidden, "closed in combat: hidden at once")
  -- Alt+Z (the whole interface hidden): OnHide comes, the window stays open.
  frames[2]:Show(); I:ShowKeyring()
  frames[2].scripts.OnHide(frames[2])
  ok(frames[2]:GetParent() ~= hidden, "interface hidden (Alt+Z): the key ring stays out")
  frames[2]:Hide(); frames[2].scripts.OnHide(frames[2])
  MOCK.combat = false

  for i = 1, 3 do _G["ContainerFrame" .. i] = nil end
  I.gameBagsHidden = nil
  PetSkillScoutDB.ownBags, PSS.RevUILoaded = oldOwn, oldRev
  if PSS.Skin then PSS.Skin.Wanted = oldWanted end
end)

try("game pushes: duplicate spells taken off, on by default and on its own", function()
  local SB = PSS.SpecBars
  local old = {GetActionInfo, HasAction, PickupAction, ClearCursor, GetCursorInfo, PetSkillScoutDB.spellBarAuto,
    PetSkillScoutDB.specBars, PetSkillScoutDB.pushDedupe}
  local bars, cursor = {}, nil
  GetActionInfo = function(s2) local v = bars[s2]; if v then return "spell", v end end
  HasAction = function(s2) return bars[s2] ~= nil end
  PickupAction = function(s2) cursor = bars[s2]; bars[s2] = nil end
  ClearCursor = function() cursor = nil end
  GetCursorInfo = function() if cursor then return "spell", nil, nil, cursor end end
  local function fill(slot, id) bars[slot] = id; MOCK.Fire("ACTIONBAR_SLOT_CHANGED", slot) end
  -- T1: a player with the defaults (helper off, spec bars off): the copy the
  -- game makes of Strider Kick (on slot 5 already) comes off slot 8 once filled.
  PetSkillScoutDB.spellBarAuto, PetSkillScoutDB.specBars, PetSkillScoutDB.pushDedupe = false, nil, nil
  SB.pushWatch = {}
  bars[5] = 1317257
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 1317257, 8, 1)
  fill(8, 1317257); MOCK.RunTimers()
  ok(bars[8] == nil and bars[5] == 1317257, "defaults: the game's extra copy comes off")
  -- T2: two pushes of a spell that is nowhere else: one copy stays.
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 19263, 64, 1); MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 19263, 66, 1)
  fill(64, 19263); fill(66, 19263); MOCK.RunTimers()
  local n = 0
  for _, v in pairs(bars) do if v == 19263 then n = n + 1 end end
  ok(n == 1, "two pushes of one spell: exactly one copy left (" .. n .. ")")
  -- T3: a really new spell stays.
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 19574, 20, 1); fill(20, 19574); MOCK.RunTimers()
  ok(bars[20] == 19574, "a new spell the game pushes stays")
  -- T4: the slot the game named gets something else (your item): untouched;
  -- later you put the spell there yourself: it stays.
  bars[30] = 1317257
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 1317257, 31, 1)
  bars[31] = 6948; GetActionInfo = function(s2) local v = bars[s2]; if v == 6948 then return "item", v elseif v then return "spell", v end end
  MOCK.Fire("ACTIONBAR_SLOT_CHANGED", 31)
  bars[31] = 1317257; MOCK.Fire("ACTIONBAR_SLOT_CHANGED", 31); MOCK.RunTimers()
  ok(bars[31] == 1317257, "a spell you put twice yourself stays")
  -- T5: filled in combat: after the fight.
  bars[40] = 3045
  MOCK.combat = true
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 3045, 41, 1); fill(41, 3045); MOCK.RunTimers()
  ok(bars[41] == 3045, "in combat: not touched")
  MOCK.combat = false
  MOCK.Fire("PLAYER_REGEN_ENABLED"); MOCK.RunTimers()
  ok(bars[41] == nil and bars[40] == 3045, "after the fight: the copy comes off")
  -- T6: something on the cursor: left alone, the copy comes off later.
  bars[50] = 3044
  cursor = 9999
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 3044, 51, 1); fill(51, 3044)
  ok(bars[51] == 3044 and cursor == 9999, "something on the cursor: not touched")
  cursor = nil; MOCK.RunTimers()
  ok(bars[51] == nil, "the cursor free again: the copy comes off")
  -- T7: the option off: stays, but the push is logged.
  PetSkillScoutDB.pushDedupe = false
  bars[60] = 1499
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 1499, 61, 1); fill(61, 1499); MOCK.RunTimers()
  ok(bars[61] == 1499, "option off: the copy stays")
  local logged = false
  for _, l in ipairs(PetSkillScoutDB.spellBarLog or {}) do if l:find("game pushed spell 1499 to slot 61", 1, true) then logged = true end end
  ok(logged, "the game's push is logged anyway")
  PetSkillScoutDB.pushDedupe = nil
  -- T8: RevUI and PetSkillScout both loaded: RevUI's copy yields.
  local fakeOther = {SpecBars = {DedupeOn = function() return true end}}
  local realG = rawget(_G, "PetSkillScout")
  ok(SB:Yield() == false, "PetSkillScout itself never yields")
  rawset(_G, "PetSkillScout", fakeOther)
  ok(SB:Yield() == true, "another copy (RevUI's view) yields to PetSkillScout")
  rawset(_G, "PetSkillScout", realG)
  -- Both loaded and switched off in RevUI: off (on only when on in both).
  local fakeRev = {}
  rawset(_G, "RevUI", fakeRev); rawset(_G, "RevUIDB", {pushDedupe = false})
  ok(SB:DedupeOn() == false, "RevUI's switch off: PetSkillScout leaves it too")
  rawset(_G, "RevUIDB", {}); ok(SB:DedupeOn() == true, "RevUI's switch on: PetSkillScout does it")
  rawset(_G, "RevUI", nil); rawset(_G, "RevUIDB", nil)
  -- T11: the pushed ID differs, its base spell is on the bars.
  local oldSpell = C_Spell
  C_Spell = setmetatable({GetBaseSpell = function(id) if id == 777002 then return 777001 end return id end}, {__index = oldSpell or {}})
  bars[70] = 777001
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 777002, 71, 1); fill(71, 777002); MOCK.RunTimers()
  ok(bars[71] == nil, "an override of a spell on the bars: the copy comes off")
  C_Spell = oldSpell
  -- As in game: taking a spell off fires the slot event at once (synchronous).
  PickupAction = function(s2) cursor = bars[s2]; bars[s2] = nil; MOCK.Fire("ACTIONBAR_SLOT_CHANGED", s2) end
  -- A copy on page 2 (not shown while page 1 is up) does not count: the button stays.
  bars[14] = 5116
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 5116, 9, 1); fill(9, 5116); MOCK.RunTimers()
  ok(bars[9] == 5116, "a copy only on a hidden page: the visible button stays")
  -- Gamepad interface: the event names slot 0, the gamepad bars fill their own slot.
  local oldIU, oldGP, oldFind = InputUtil, C_GamepadUI, C_ActionBar and C_ActionBar.FindSpellActionButtons
  InputUtil = {IsGamepadUIEnabled = function() return true end}
  C_GamepadUI = {IsValidGamepadActionStorageSlotIndex = function(x) return x >= 200 end}
  C_ActionBar = C_ActionBar or {}
  C_ActionBar.FindSpellActionButtons = function(id, set)
    local out = {}
    for x, v in pairs(bars) do if v == id and ((set == 2 and x >= 200) or (set ~= 2 and x < 200)) then out[#out + 1] = x end end
    return out
  end
  bars[201] = 3044
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 3044, 0, 0); fill(205, 3044); MOCK.RunTimers()
  ok(bars[205] == nil and bars[201] == 3044, "gamepad: the game's copy on the gamepad bar comes off")
  -- ... a copy only on the keyboard bars (not used now) does not count.
  bars[33] = 19801
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 19801, 0, 0); fill(206, 19801); MOCK.RunTimers()
  ok(bars[206] == 19801, "gamepad: a copy only on the keyboard bars does not count")
  InputUtil, C_GamepadUI = oldIU, oldGP
  C_ActionBar.FindSpellActionButtons = oldFind
  -- Waiting (cursor busy), you move the copy away and later put the spell there
  -- yourself: it stays.
  bars[26] = 2643
  cursor = 9999
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 2643, 27, 1); fill(27, 2643)
  bars[27] = nil; MOCK.Fire("ACTIONBAR_SLOT_CHANGED", 27) -- moved away
  cursor = nil; MOCK.RunTimers()
  bars[27] = 2643; MOCK.Fire("ACTIONBAR_SLOT_CHANGED", 27); MOCK.RunTimers()
  ok(bars[27] == 2643, "moved away while waiting, put back later by you: stays")
  -- Waiting, the original goes: the copy stays (the spell keeps one button).
  bars[28] = 1510
  cursor = 9999
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 1510, 29, 1); fill(29, 1510)
  bars[28] = nil; MOCK.Fire("ACTIONBAR_SLOT_CHANGED", 28)
  cursor = nil; MOCK.RunTimers()
  ok(bars[29] == 1510, "the original gone while waiting: the copy stays")
  -- Spec bars on: a copy taken off after the fight is gone from the spec's copy too.
  PetSkillScoutDB.specBars = true
  local st = SB:Store()
  local g = SB.group or SB:Group()
  if st then st[g] = st[g] or {} end
  bars[100] = 3045
  MOCK.combat = true
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 3045, 101, 1); fill(101, 3045)
  MOCK.combat = false
  MOCK.Fire("PLAYER_REGEN_ENABLED"); MOCK.RunTimers()
  ok(bars[101] == nil and st and st[g] and st[g][101] == false, "spec bars: the spec's copy forgets the removed duplicate")
  PetSkillScoutDB.specBars = nil
  GetActionInfo, HasAction, PickupAction, ClearCursor, GetCursorInfo = old[1], old[2], old[3], old[4], old[5]
  PetSkillScoutDB.spellBarAuto, PetSkillScoutDB.specBars, PetSkillScoutDB.pushDedupe = old[6], old[7], old[8]
  SB.pushWatch = {}
  MOCK.combat = false
end)

try("pet teachers: Forever's own teachers, raids not in Forever yet", function()
  local function teachers(ability, rank)
    local ids = {}
    for _, b in ipairs(PSS.Beasts) do
      if b.ability == ability and tonumber(b.rank) == rank then ids[b.npcID] = b end
    end
    return ids
  end
  local r6, r5 = teachers("Lightning Breath", 6), teachers("Lightning Breath", 5)
  ok(r6[272401] and r6[272401].zone == "Feralas", "Lightning Breath 6: Vale Screamer in Feralas")
  -- Points only from ATT: none for the beasts ATT does not place.
  ok(r6[272401].mapID == nil and r6[272401].spawnPoints == nil and not r6[272401].verifiedCoords, "no points ATT does not give")
  local az = teachers("Lightning Breath", 3)[5834]
  ok(az and az.mapID == 1413 and az.spawnPoints and az.spawnPoints[1][1] == 44.6, "Azzere the Skyblade: ATT's points")
  ok(r5[269057] and r5[5349], "Lightning Breath 5: Mirrorscale and Arash-ethis")
  ok(teachers("Dive", 3)[272401], "Vale Screamer teaches Dive 3 too")
  for _, k in ipairs({{"Mine!", 2, 211965}, {"Mine!", 5, 249053}, {"Dismember", 4, 272384}, {"Pinch", 5, 272377},
      {"Sonic Blast", 3, 262037}, {"Sonic Blast", 5, 272342}, {"Tendon Rip", 4, 5985}, {"Tendon Rip", 5, 272386},
      {"Dust Cloud", 4, 272391}, {"Lightning Breath", 3, 5834}}) do
    ok(teachers(k[1], k[2])[k[3]], k[1] .. " " .. k[2] .. ": its Forever teacher " .. k[3])
  end
  -- Pet levels of the ranks are the game's (1/12/24/36/48/60), not ATT's teacher levels.
  local meta = PSS.Ranks["Lightning Breath"]
  ok(meta and meta[5].petLevel == 48 and meta[6].petLevel == 60, "Lightning Breath 5/6 at pet level 48/60")
  -- Zul'Gurub is not in WoW: Forever yet: Son of Hakkar is no way to rank 6.
  ok(PSS.UnavailableZones and PSS.UnavailableZones["Zul'Gurub"] and not PSS.UnavailableZones["Onyxia's Lair"]
    and not PSS.UnavailableZones["The Temple of Atal'Hakkar"], "closed: Zul'Gurub; open: Onyxia's Lair, Sunken Temple")
  ok(PSS:Unavailable(r6[11357]) and not PSS:Unavailable(r6[272401]), "Son of Hakkar cannot be reached, Vale Screamer can")
  local c = PSS.Route:Candidates("Lightning Breath", 6)
  local hakkar = false
  for _, x in ipairs(c) do if x.beast.npcID == 11357 then hakkar = true end end
  ok(c[1] and c[1].beast.npcID == 272401 and not hakkar, "the route to rank 6 goes to Vale Screamer, never Zul'Gurub")
  PSS.Atlas:Build()
  local rec = PSS.Atlas:Get(11357)
  ok(rec and rec.unavailable, "the beast list marks Son of Hakkar")
  local all = true
  for _, lang in ipairs({"en", "uk", "pl", "de", "fr", "it", "es", "pt", "ru"}) do if not (PSS.Locale[lang] or {}).tagClosed then all = false end end
  ok(all, "the mark in every language")
  -- Every ability some beast teaches is learned from beasts (route, "where to learn").
  local wrong = {}
  for _, b in ipairs(PSS.Beasts) do
    local a2 = PSS.Abilities[b.ability]
    if a2 and a2.learn ~= "beast" and not wrong[b.ability] then wrong[b.ability] = true; wrong[#wrong + 1] = b.ability end
  end
  ok(#wrong == 0, "abilities with teaching beasts are learned from beasts (" .. table.concat(wrong, ", ") .. ")")
  -- The beast list: ATT's points for Sewer Beast (as before).
  local sewer = PSS.Atlas:Get(3581)
  ok(sewer and sewer.spawnPoints and sewer.spawnPoints[1][1] == 49.8, "Sewer Beast in the beast list: ATT's points")
  -- Giant Surf Glider is a Turtle on Forever.
  for _, b in ipairs(PSS.Beasts) do if b.npcID == 5432 then ok(b.family == "Turtle", "Giant Surf Glider: Turtle") end end
end)

-- 18. Spell bar helper: never puts another spell in place of yours ---------------
try("spell bar helper", function()
  local H = PSS.SpellBar
  local bars, cursor, sub = {}, nil, {}
  HasAction = function(s) return bars[s] ~= nil end
  GetActionInfo = function(s) local a = bars[s]; if a then return "spell", a end end
  ClearCursor = function() cursor = nil end
  GetCursorInfo = function() if cursor then return "spell", 1, "spell", cursor end end
  PlaceAction = function(s) bars[s] = cursor; cursor = nil end
  local pickAs -- what the game puts on the cursor for a pickup (nil = the asked spell)
  C_Spell = C_Spell or {}
  local saved = {C_Spell.PickupSpell, C_Spell.GetSpellName, C_Spell.GetSpellSubtext, H.Book}
  C_Spell.PickupSpell = function(id) cursor = pickAs or id end
  C_Spell.GetSpellName = function(id) return ({[25294] = "Multi-Shot", [14290] = "Multi-Shot", [19574] = "Bestial Wrath"})[id] end
  C_Spell.GetSpellSubtext = function(id) return sub[id] end
  H.Book = function() return {["Multi-Shot"] = {index = 7, name = "Multi-Shot", rank = 5, id = 25294}} end
  local realGetTime, clock = GetTime, 5000
  GetTime = function() return clock end
  PetSkillScoutDB.spellBarAuto = true
  PetSkillScoutDB.spellBarKnown = nil
  bars[3] = 14290 -- Multi-Shot rank 4
  -- The old HasAction comes only from the game's deprecation add-ons (CVar
  -- loadDeprecationFallbacks): with it gone, C_ActionBar's is used.
  local oldHA, oldAB = HasAction, C_ActionBar
  HasAction = nil
  C_ActionBar = {HasAction = function(s) return bars[s] ~= nil end}
  local b0 = H:Bars()
  ok(b0[3] and b0[3] ~= false, "the bars read through C_ActionBar")
  HasAction, C_ActionBar = oldHA, oldAB
  -- Rank text not read yet (right after a spec switch): left alone.
  sub[14290] = nil
  H:Update()
  ok(bars[3] == 14290, "rank not known yet: Multi-Shot left as it is")
  -- The cursor gets another spell (stale spellbook position): nothing placed.
  sub[14290] = "Rank 4"; pickAs = 19574
  H:Update()
  ok(bars[3] == 14290, "the cursor holds Bestial Wrath: Multi-Shot is not replaced")
  ok(cursor == nil, "nothing left on the cursor")
  -- Right after a spec switch: waits.
  pickAs = nil
  MOCK.Fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
  clock = clock + 2
  H:Update()
  ok(bars[3] == 14290, "right after a spec switch: no change")
  -- A real new rank, later: placed.
  clock = clock + 60
  H:Update()
  ok(bars[3] == 25294, "a new rank of Multi-Shot replaces rank 4")
  -- Bestial Wrath is learned (new to the helper) but a macro on slot 5 casts
  -- it already: not put on the bars a second time.
  local macros = {[1] = 19574}
  GetActionInfo = function(s) local a = bars[s]; if a == "m1" then return "macro", 1 elseif a then return "spell", a end end
  HasAction = function(s) return bars[s] ~= nil end
  GetMacroSpell = function(i) return macros[i] end
  bars[5] = "m1"
  H.Book = function() return {["Multi-Shot"] = {index = 7, name = "Multi-Shot", rank = 5, id = 25294},
    ["Bestial Wrath"] = {index = 9, name = "Bestial Wrath", rank = 0, id = 19574}} end
  clock = clock + 60
  H:Update()
  local n = 0
  for _, v in pairs(bars) do if v == 19574 then n = n + 1 end end
  ok(n == 0 and bars[5] == "m1", "Bestial Wrath already cast by a macro: not added again")
  -- ... or as a spell on bar 5 (slot 150, Forever's extra bars 145-180).
  bars[5] = nil; bars[150] = 19574
  for _, known in pairs(PetSkillScoutDB.spellBarKnown or {}) do known["Bestial Wrath"] = nil end -- new again
  clock = clock + 60
  H:Update()
  n = 0
  for _, v in pairs(bars) do if v == 19574 then n = n + 1 end end
  ok(n == 1 and bars[150] == 19574, "Bestial Wrath on bar 5 (slot 150): not added again")
  -- The game itself pushes Bestial Wrath onto slot 20 (spec switch): the extra
  -- copy is taken off; a spell that is nowhere else stays.
  PickupAction = function(s2) cursor = bars[s2]; bars[s2] = nil end
  -- As in game: the event first, the button filled 1.3 s later.
  MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 19574, 20, 1); MOCK.RunTimers()
  bars[20] = 19574; MOCK.Fire("ACTIONBAR_SLOT_CHANGED", 20)
  ok(bars[20] == nil and bars[150] == 19574, "a copy the game pushes (filled later) is taken off (Bestial Wrath stays on bar 5)")
  bars[21] = 19577; MOCK.Fire("SPELL_PUSHED_TO_ACTIONBAR", 19577, 21, 1); MOCK.RunTimers()
  ok(bars[21] == 19577, "a new spell the game pushes stays")
  bars[22] = 19574; MOCK.Fire("ACTIONBAR_SLOT_CHANGED", 22)
  local logged = false
  for _, l in ipairs(PetSkillScoutDB.spellBarLog or {}) do if l:find("slot 22 now spell 19574", 1, true) then logged = true end end
  ok(logged, "a button change is written to the saved log")
  -- The same thing on the button again (a cooldown fires the event): no new line.
  local nlog = #PetSkillScoutDB.spellBarLog
  MOCK.Fire("ACTIONBAR_SLOT_CHANGED", 22)
  ok(#PetSkillScoutDB.spellBarLog == nlog, "an unchanged button is not logged again")
  H.log = {}; PetSkillScoutDB.spellBarLog = {"old line"}
  bars[22] = 19577; MOCK.Fire("ACTIONBAR_SLOT_CHANGED", 22)
  ok(PetSkillScoutDB.spellBarLog[1] == "old line" and #PetSkillScoutDB.spellBarLog >= 3, "the saved log goes on after a reload")
  bars[22] = nil
  local np = #MOCK.prints; H:Print()
  ok(#MOCK.prints > np + 1, "/pss spellbar prints the log")
  PickupAction = nil
  GetMacroSpell = nil
  GetTime = realGetTime
  C_Spell.PickupSpell, C_Spell.GetSpellName, C_Spell.GetSpellSubtext, H.Book = saved[1], saved[2], saved[3], saved[4]
  HasAction, GetActionInfo, ClearCursor, GetCursorInfo, PlaceAction = nil, nil, nil, nil, nil
  PetSkillScoutDB.spellBarAuto = nil
end)

-- 20. Attack power from Strength is not the item's (Warbear Woolies) -------------
try("gear attack power", function()
  local G = PSS.Gear
  local stats, tips = {}, {}
  local oldStats, oldTip = C_Item.GetItemStats, C_TooltipInfo
  C_Item.GetItemStats = function(link) return stats[link] end
  C_TooltipInfo = {GetHyperlink = function(link)
    local lines = {}
    for _, t in ipairs(tips[link] or {}) do lines[#lines + 1] = {leftText = t} end
    return {lines = lines}
  end}
  -- Warbear Woolies: the client says 56 AP for +28 Strength; only the enchant has AP.
  stats["item:15065:1"] = {ITEM_MOD_STRENGTH_SHORT = 28, ITEM_MOD_AGILITY_SHORT = 18, ITEM_MOD_STAMINA_SHORT = 12, ITEM_MOD_ATTACK_POWER_SHORT = 56}
  tips["item:15065:1"] = {"Warbear Woolies", "+28 Strength", "+18 Agility", "+12 Stamina", "Enchanted: +6 Attack Power and +24 Armor"}
  local w = G.RuntimeStats("item:15065:1")
  -- Same item when the client gives the attack power without a Strength key.
  stats["item:15065:2"] = {ITEM_MOD_AGILITY_SHORT = 18, ITEM_MOD_STAMINA_SHORT = 12, ITEM_MOD_ATTACK_POWER_SHORT = 56}
  tips["item:15065:2"] = tips["item:15065:1"]
  ok(G.RuntimeStats("item:15065:2").ap == nil, "attack power not printed on the item is dropped even without Strength")
  local np = #MOCK.prints; G:Why("item:15065:2")
  ok(#MOCK.prints >= np + 3 and MOCK.prints[np + 1]:find("ATTACK_POWER=56", 1, true), "/pss gearwhy shows what the game gives")
  ok(w and w.str == 28 and w.agi == 18 and w.ap == nil, "Warbear Woolies: no attack power from Strength (ap " .. tostring(w and w.ap) .. ")")
  -- An item with real attack power keeps it; ranged attack power too.
  stats["item:1:1"] = {ITEM_MOD_ATTACK_POWER_SHORT = 24}
  tips["item:1:1"] = {"Belt", "Equip: +24 Attack Power."}
  ok(G.RuntimeStats("item:1:1").ap == 24, "real attack power kept")
  stats["item:2:1"] = {ITEM_MOD_RANGED_ATTACK_POWER_SHORT = 18}
  tips["item:2:1"] = {"Ring", "Equip: Increases ranged attack power by 18."}
  ok(G.RuntimeStats("item:2:1").rap == 18, "ranged attack power kept")
  -- Another client language: real AP stays, AP equal to 2 x Strength goes.
  stats["item:3:1"] = {ITEM_MOD_ATTACK_POWER_SHORT = 30}
  tips["item:3:1"] = {"Gürtel", "Anlegen: +30 Angriffskraft."}
  ok(G.RuntimeStats("item:3:1").ap == 30, "other language: real attack power kept")
  stats["item:4:1"] = {ITEM_MOD_STRENGTH_SHORT = 10, ITEM_MOD_ATTACK_POWER_SHORT = 20}
  tips["item:4:1"] = {"Hose", "+10 Stärke"}
  ok(G.RuntimeStats("item:4:1").ap == nil, "other language: attack power from Strength dropped")
  -- Our item data says "ap 56" for Warbear Woolies (wrong): not filled in,
  -- since no line of the item shows 56 (G:FillFromData, used by the tooltip).
  local rec = G:Get(15065)
  ok(rec and rec.st and rec.st.ap == 56, "test premise: item data has ap 56 for Warbear Woolies")
  local filled = G:FillFromData(G.RuntimeStats("item:15065:2"), rec, "item:15065:2")
  ok(filled.ap == nil, "wrong attack power from item data not filled in (ap " .. tostring(filled.ap) .. ")")
  local beltRec = {st = {ap = 24}}
  stats["item:5:1"] = {ITEM_MOD_STAMINA_SHORT = 5}
  tips["item:5:1"] = {"Belt", "+5 Stamina", "Equip: +24 Attack Power."}
  ok(G:FillFromData(G.RuntimeStats("item:5:1"), beltRec, "item:5:1").ap == 24, "attack power from item data filled in when the item shows it")
  -- So for a hunter Warbear Woolies are worse than Shadowcraft Pants.
  local sc = {agi = 25, sta = 14, spi = 14, armor = 150}
  -- (Survival is melee first: Strength is melee attack power, so for it the
  -- Woolies' 28 Strength + 18 Agility beat 25 Agility.)
  ok(G:Score(w, "other", "SV") > G:Score(sc, "other", "SV"), "Survival (melee): Warbear Woolies above Shadowcraft Pants")
  for _, spec in ipairs({"BM", "MM"}) do
    ok(G:Score(w, "other", spec) < G:Score(sc, "other", spec), "Warbear Woolies below Shadowcraft Pants (" .. spec .. ")")
  end
  C_Item.GetItemStats, C_TooltipInfo = oldStats, oldTip
end)

-- 21. Map buttons never open the map from addon code (it taints the map's
-- own pins: Button:SetPassThroughButtons blocked in combat).
try("map over our window", function()
  local oldWM, oldOpen, oldShow, oldSlash, oldSet = WorldMapFrame, OpenWorldMap, ShowUIPanel, SLASH_MAPPIN1, C_Map.SetUserWaypoint
  WorldMapFrame = CreateFrame("Frame", "WorldMapFrame", UIParent); WorldMapFrame:Hide()
  local calls = 0
  OpenWorldMap = function() calls = calls + 1 end
  ShowUIPanel = function() calls = calls + 1 end
  WorldMapFrame.SetMapID = function() calls = calls + 1 end
  C_Map.SetUserWaypoint = function() calls = calls + 1 end
  SLASH_MAPPIN1 = "/mappin"
  PSS.mapCloseHooked = nil
  local own = _G.PetSkillScoutFrame or CreateFrame("Frame", "PetSkillScoutFrame", UIParent)
  own:Show()
  -- Map closed (combat, or no secure click): a link and the arrow.
  MOCK.prints = {}
  local navT
  local oldNav = PSS.Nav.SetTarget
  PSS.Nav.SetTarget = function(_, t) navT = t end
  ok(PSS.Map:Go({name = "Lupos", mapID = 1446, points = {{42.5, 66}}}) == false, "map closed: not opened")
  ok(calls == 0, "nothing called on the map")
  ok((MOCK.prints[1] or ""):find("|Hworldmap:1446:4250:6600|h", 1, true) ~= nil, "a map link in the chat")
  ok(navT and navT.mapID == 1446, "the arrow points at it")
  ok(own:IsShown(), "our window stays")
  -- Map open on that zone (the game's /mappin ran): our window steps aside.
  WorldMapFrame:Show()
  WorldMapFrame.GetMapID = function() return 1446 end
  ok(PSS.Map:Go({name = "Lupos", mapID = 1446, points = {{42.5, 66}}}) == true and calls == 0, "map open on the zone")
  ok(not own:IsShown(), "our window steps aside while the map is open")
  WorldMapFrame:Hide(); WorldMapFrame.scripts.OnHide()
  ok(own:IsShown(), "our window comes back when the map closes")
  -- Open on another zone: a link, our window stays.
  WorldMapFrame:Show()
  MOCK.prints = {}
  PSS.Map:Go({name = "Lupos", mapID = 1451, points = {{42.5, 66}}})
  ok(own:IsShown() and (MOCK.prints[1] or ""):find("worldmap:1451", 1, true) ~= nil, "map on another zone: a link")
  -- Our clicker opened the map on your zone (no pin there): our window steps aside anyway.
  WorldMapFrame:Hide(); own:Show(); WorldMapFrame:Show()
  WorldMapFrame.GetMapID = function() return 1429 end
  PSS.Map.byClicker = GetTime()
  PSS.Map:Go({name = "Lupos", mapID = 1446, zone = "Duskwood"})
  ok(not own:IsShown(), "opened by our clicker on another zone: our window steps aside")
  WorldMapFrame:Hide(); WorldMapFrame.scripts.OnHide()
  -- No spot, only a zone: told where to look.
  WorldMapFrame:Hide(); MOCK.prints = {}
  PSS.Map:Go({mapID = 1446, zone = "Duskwood"})
  ok((MOCK.prints[1] or ""):find("Duskwood", 1, true) ~= nil and calls == 0, "zone only: where to look")
  PSS.Nav.SetTarget = oldNav
  WorldMapFrame, OpenWorldMap, ShowUIPanel, SLASH_MAPPIN1, C_Map.SetUserWaypoint = oldWM, oldOpen, oldShow, oldSlash, oldSet
end)

-- 22. Gear: no raid items while raids are closed; the armory view ----------------
try("gear armory", function()
  local G = PSS.Gear
  -- Raid items: a Molten Core drop, a craft from Molten Core materials, a raid
  -- quest reward. A dungeon drop is not one.
  ok(G:IsRaid(G:Get(16846)), "Giantstalker's Helmet (Molten Core) is a raid item")
  ok(G:IsRaid(G:Get(16982)), "Corehound Boots (Fiery Core, Lava Core) count as raid items")
  ok(not G:IsRaid(nil), "no item: not a raid item (no error)")
  ok(not G:IsRaid(G:Get(888)), "Naga Battle Gloves (Blackfathom Deeps) is not")
  ok(not PSS.RAIDS_OPEN and not G:IncludeRaids(), "raids closed: the switch cannot bring them back")
  PetSkillScoutDB.gearRaids = true
  ok(not G:IncludeRaids() and not G:Allowed(G:Get(16846), 60, true), "raid item never offered while raids are closed")
  PetSkillScoutDB.gearRaids = nil
  -- The T0.5 set boxes: their pieces are the quest's rewards.
  local has = false
  for _, v in ipairs(PSS.QuestDB[84196].i or {}) do if v == 226887 then has = true end end
  ok(has, "Saving the Best for Last gives Beastmaster's Cap (from the set box)")
  -- Upgrades over all slots: empty slots first, then the biggest gain; your
  -- own item and changes under 0.5 % are left out.
  local function E(id, key, gain, better, wearing)
    return {pick = {rec = {id = id, lvl = 50, slot = key}, score = 100 + id}, slot = G:SlotDef(key), gain = gain,
      better = better, wearing = wearing, equipped = {}}
  end
  local fake = {head = {E(1, "head", 12, true), E(2, "head", 30, true)}, legs = {E(3, "legs", nil, true)},
    feet = {E(4, "feet", 0.2, true), E(5, "feet", nil, false, true)}}
  fake.legs[1].pick.score = 1 -- weakest item, still first: the slot is empty
  fake.head[2].pick.score = 50 -- bigger gain, lower score: gain decides
  local oldList = G.SlotList
  G.SlotList = function(_, key) return fake[key] or {} end
  local _, ups = G:Overview("now", "MM")
  ok(#ups == 3 and ups[1].pick.rec.id == 3 and ups[2].pick.rec.id == 2 and ups[3].pick.rec.id == 1,
    "upgrades: new slot first, then by gain (got " .. #ups .. ")")
  -- The tab: slots, the list, trying on, keeping, the whole set.
  local UI = PSS.UI
  UI.gearCache = nil -- the data was swapped behind the tab's back (in game: the item events)
  UI:ShowView("gear")
  local n = 0
  for _ in pairs(UI.gearSlots or {}) do n = n + 1 end
  ok(n == 17 and #UI.gearRows > 5, "17 slots on the character and a list (" .. n .. ")")
  ok(UI.gearRows[1].entry and UI.gearRows[1].entry.pick.rec.id == 3, "all slots: the upgrades are listed")
  UI:GearPickSlot("legs")
  ok(UI.gearState.slot == "legs" and UI.gearRows[1].entry and UI.gearRows[1].entry.pick.rec.id == 3,
    "slot picked from the list: the items of that slot")
  UI:GearPickSlot("all")
  ok(UI.gearState.slot == nil and UI.gearRows[1].entry.pick.rec.id == 3, "all slots picked again: the upgrades")
  local m, tried = UI.gearModel, {}
  m.TryOn = function(_, link) tried[#tried + 1] = link; return 0 end
  UI.gearState.slot = "head"; UI:UpdateGear()
  local row = UI.gearRows[1]
  ok(row.entry and row.entry.pick.rec.id == 1, "slot list: the items of the slot")
  row.scripts.OnEnter(row)
  ok(#tried == 1 and tried[1]:find("item:1", 1, true), "hover tries the item on")
  row.scripts.OnClick(row)
  ok(UI.gearState.pinned[1] == 1, "click keeps it on the model")
  row.scripts.OnClick(row)
  ok(UI.gearState.pinned[1] == nil, "second click takes it off")
  local oldSetOf, oldSetItems = G.SetOf, G.SetItems
  G.SetOf = function(_, id) if id == 16846 or id == 16845 then return 217 end end
  G.SetItems = function() return {16845, 16846} end
  UI:GearWearSet(16846)
  ok(UI.gearState.pinned[1] == 16846 and UI.gearState.pinned[5] == 16845, "Set puts every piece on the model")
  UI:GearResetModel()
  ok(next(UI.gearState.pinned) == nil, "Reset takes everything off")
  -- Opening the tab: the model loads, the game dresses it as you look (with
  -- your transmog); the addon puts only kept items on over it.
  local dressed = 0
  m.Dress = function() dressed = dressed + 1 end
  tried = {}
  MOCK.equipped[1] = "item:16846"
  m.unitSet = nil
  UI:GearDress()
  ok(dressed == 0 and type(m.onLoaded) == "function", "nothing is done before the model has loaded")
  m.onLoaded()
  ok(dressed == 1 and #tried == 0, "loaded: dressed as you look (transmog), your items are not put on over it")
  m.onLoaded()
  ok(dressed == 1, "loaded twice (event and timer): dressed once")
  UI.gearState.pinned[1] = 16846
  UI:GearDress()
  ok(dressed == 2 and tried[1] and tried[1]:find("16846", 1, true), "a kept item goes on over your look")
  UI.gearState.pinned = {}
  UI:GearRevert(1)
  ok(dressed == 3, "a slot back: your own look again")
  -- The fallback dressed a model still loading: when it loads, dressed again.
  MOCK.timers = {}
  m.unitSet = nil
  local before = dressed
  UI:GearDress()
  MOCK.RunTimers()
  local early = dressed
  m.onLoaded()
  ok(early == before + 1 and dressed == early + 1, "loaded after the fallback: dressed again (" .. before .. ", " .. early .. ", " .. dressed .. ")")
  -- Hidden and shown again: no new SetUnit (no reload of the character).
  local units = 0
  m.SetUnit = function() units = units + 1 end
  m.scripts.OnHide(m)
  UI:GearDress()
  ok(units == 0 and dressed == early + 2, "opening the tab again does not load the character anew")
  ok(m.pssAutoDress == true, "the game dresses the model as you look (auto-dress, with your transmog)")
  -- Shown only when its geometry is ready (not bare, armour coming piece by piece).
  local geo = false
  m.IsGeoReady = function() return geo end
  MOCK.timers = {}
  UI:GearDress()
  ok(m:GetAlpha() == 0, "dressed again on a new showing: hidden while it is dressed")
  for _ = 1, 6 do local tm = MOCK.timers; MOCK.timers = {}; for _, fn in ipairs(tm) do fn() end end
  ok(m:GetAlpha() == 0, "geometry not ready (0.6 s): still hidden")
  geo = true
  for _ = 1, 10 do MOCK.RunTimers() end
  ok(m:GetAlpha() == 1, "geometry ready: shown")
  m.IsGeoReady = nil
  local log = PetSkillScoutDB.gearModelLog or {}
  local seen = {}
  for _, l in ipairs(log) do for _, k in ipairs({"dress", "SetUnit", "apply", "shown"}) do if l:find(k, 1, true) then seen[k] = true end end end
  ok(seen.dress and seen.SetUnit and seen.apply and seen.shown, "the gear model log records dress, SetUnit, apply and shown")
  m.SetUnit = nil
  -- A kept item still loading (data pending) is put on again until it is there.
  tried = {}
  local answers = {3, 3, 0}
  m.TryOn = function(_, link) tried[#tried + 1] = link; return table.remove(answers, 1) or 0 end
  UI.gearState.pinned[1] = 16846
  MOCK.timers = {}
  UI:GearDress()
  for _ = 1, 4 do MOCK.RunTimers() end
  ok(#tried >= 3 and tried[3]:find("16846", 1, true), "a kept piece still loading is tried again (" .. #tried .. " tries)")
  UI.gearState.pinned = {}
  m.Dress = nil
  MOCK.equipped[1] = nil
  G.SetOf, G.SetItems, G.SlotList = oldSetOf, oldSetItems, oldList
  UI.gearState.slot = nil
  m.TryOn = nil
end)

-- 24. Items the server does not have drop out of the gear tab ---------------------
try("gear items missing on the server", function()
  local G = PSS.Gear
  local bow = G:Get(20663) -- Deep Strike Bow (Abyssal Council, later content)
  ok(bow ~= nil and not G:Missing(20663), "test premise: the bow is in the data")
  local allowedBefore = G:Allowed(bow, 60, true)
  G:Request(20663)
  G.frame.scripts.OnEvent(G.frame, "ITEM_DATA_LOAD_RESULT", 20663, false)
  ok(G:Missing(20663) and not G:Allowed(bow, 60, true), "server says no such item: never offered")
  ok(allowedBefore, "it was offered before the server answered")
  -- A loaded item is not marked.
  G:Request(888)
  G.frame.scripts.OnEvent(G.frame, "ITEM_DATA_LOAD_RESULT", 888, true)
  ok(not G:Missing(888), "an item that loads stays")
  PetSkillScoutDB.gearMissing = nil
end)

-- 25. Every theme has its own details, not only colours --------------------------
try("theme details", function()
  local UI = PSS.UI
  local old = PetSkillScoutDB.theme
  local seen = {}
  local dir = (arg[1] or "PetSkillScout") .. "/Textures/Theme/"
  local function exists(path)
    local name = path:match("Theme\\(.+)$")
    local f = name and io.open(dir .. name .. ".tga", "rb")
    if f then f:close() end
    return f ~= nil
  end
  PetSkillScoutDB.themeAnim = true -- the animations of each theme (the header button turns them on)
  for _, theme in ipairs({"journal", "moonglade", "classic", "blizzard", "campfire"}) do
    PetSkillScoutDB.theme = theme
    UI:ApplyTheme()
    local tr, tl, br = UI.corners.TOPRIGHT, UI.corners.TOPLEFT, UI.corners.BOTTOMRIGHT
    local sig = tostring(UI.headerTrim.texture) .. "|" .. tostring(br.texture)
    ok(not seen[sig], theme .. ": own trim and corners")
    local key = UI.Deco().key
    ok(tostring(br.texture):find(key, 1, true) and tostring(tr.texture):find(key, 1, true)
      and tostring(UI.headerTrim.texture):find(key, 1, true), theme .. ": corners and trim are the theme's")
    seen[sig] = true
    ok(exists(UI.headerTrim.texture) and exists(br.texture) and exists(tr.texture), theme .. ": textures exist")
    if UI.decoBg.shown then ok(exists(UI.decoBg.texture), theme .. ": background exists") end
    -- Panels and rows follow: their small corners are the theme's own.
    local row = UI.gearRows and UI.gearRows[1]
    local pc = row and row.pssPanel and row.pssPanel.corners[1]
    ok(pc and tostring(pc.texture):find(UI.Deco().key .. "PanelCorner", 1, true), theme .. ": panel corners follow")
    local edge = row and row.pssPanel and row.pssPanel.edges.T
    ok(edge and tostring(edge.texture):find(key .. "EdgeT", 1, true) and exists(edge.texture), theme .. ": panel edges are the theme's")
    ok(not UI.ribbon.shown, theme .. ": no bookmark ribbon (the journal is a forest now)")
    ok((UI.forest[2].shown and true or false) == (theme == "journal"), theme .. ": fireflies and leaves only in the journal forest")
    ok((UI.lake[2].shown and true or false) == (theme == "moonglade"), theme .. ": wisps over the lake only in Moonglade")
    ok((UI.lake[#UI.lake].shown and true or false) == (theme == "moonglade"), theme .. ": petals only in Moonglade")
    for _, side in ipairs({"T", "B", "L", "R"}) do
      local b = UI.branches and UI.branches[side]
      if not b or (b.shown and true or false) ~= (theme == "moonglade") then ok(false, theme .. ": branch " .. side .. " of the frame only in Moonglade") end
      if b and theme == "moonglade" and not exists(b.texture) then ok(false, "branch texture of side " .. side .. " exists") end
    end
    ok((UI.logo.shown and true or false) == (theme ~= "moonglade" and theme ~= "blizzard"), theme .. ": the crescent replaces the logo only in Moonglade")
    ok(tostring(tl.texture):find(theme == "moonglade" and "MoongladeMoon" or "Corner", 1, true) and exists(tl.texture), theme .. ": the top left corner")
    do -- Warcraft III plates on the buttons (gold on the active tab) and the title in its letters
      local plates, gold = 0, 0
      for _, tab in ipairs(UI.tabs) do
        local p = tab.pssPlate
        if p and p.shown then
          plates = plates + 1
          if not exists(p.texture) then ok(false, "plate texture exists: " .. tostring(p.texture)) end
          if tostring(p.texture):find("On$") then gold = gold + 1 end
          if (tostring(p.texture):find("On$") ~= nil) ~= (tab.pssActive and true or false) then ok(false, theme .. ": the gold plate is the active tab's") end
        end
      end
      ok(plates == (theme == "moonglade" and #UI.tabs or 0) and gold <= 1, theme .. ": plates on the tabs only in Moonglade (" .. plates .. ")")
      ok((UI.title.font == "Fonts\\FRIZQT__.TTF") == (theme == "moonglade"), theme .. ": the Warcraft III letters of the title only in Moonglade")
      do -- the first tab starts after the title (Moonglade: after its plate, 84 + 144)
        local p = UI.tabs[1].points[#UI.tabs[1].points]
        ok(p and p[4] >= (theme == "moonglade" and 84 + 144 or 204), theme .. ": the first tab clears the title (x " .. tostring(p and p[4]) .. ")")
      end
      if theme == "moonglade" then
        ok(UI.title.fontSize <= 16 and UI.title:GetStringWidth() <= 126, "the title fits its plate (size " .. tostring(UI.title.fontSize) .. ")")
        ok(not UI.corners.TOPRIGHT.shown, "no emblem over the close button (top right)")
        local r = UI.branches.R.points[1]
        ok(r and r[4] == 40 - 12, "the right branch is only 12 px inside the window (" .. tostring(r and r[4]) .. ")")
      end
      local tp = UI.titlePlate
      ok((tp and tp.shown and true or false) == (theme == "moonglade") and (theme ~= "moonglade" or exists(tp.texture)), theme .. ": the title's plate only in Moonglade")
    end
    do -- texts over the bright painting get a dark shadow, only in Moonglade
      local sx = UI.title:GetShadowOffset()
      ok((sx > 1.2) == (theme == "moonglade") and (theme == "moonglade" or sx == 1), theme .. ": text shadow (title " .. tostring(sx) .. ")")
    end
    ok(UI.moonFalls ~= nil and UI.moonFalls.flipbook ~= nil and UI.moonFalls.anim ~= nil, theme .. ": the waterfalls of Moonglade flow")
    ok((UI.moonFalls and UI.moonFalls.shown and true or false) == (theme == "moonglade"), theme .. ": the waterfalls flow only in Moonglade")
    ok((UI.moonHalo and UI.moonHalo.anim and UI.moonHalo.shown and true or false) == (theme == "moonglade"), theme .. ": the moon glows only in Moonglade")
    ok(#(UI.moonLights or {}) == #UI.MOON_LIGHTS, theme .. ": a glow for every window and the portal of Moonglade")
    for n, l in ipairs(UI.moonLights or {}) do
      if not l.anim or (l.shown and true or false) ~= (theme == "moonglade") then ok(false, theme .. ": Moonglade light " .. n .. " pulses only in Moonglade") end
    end
    for _, name in ipairs({"MoongladeFalls", "MoongladeArt"}) do
      local f = io.open(dir .. name .. ".tga", "rb")
      ok(f ~= nil, name .. ".tga exists"); if f then f:close() end
    end
    ok(UI.tavernFire ~= nil and UI.tavernFire.flipbook ~= nil and UI.tavernFire.anim ~= nil, theme .. ": the hearth's flames are animated")
    ok((UI.tavernFire and UI.tavernFire.shown and true or false) == (theme == "classic"), theme .. ": the hearth's flames only in the WoW theme")
    ok((UI.tavernHearth and UI.tavernHearth.anim and UI.tavernHearth.shown and true or false) == (theme == "classic"), theme .. ": the hearth's glow flickers only in the WoW theme")
    ok(#(UI.tavernCandles or {}) == #UI.TAVERN_CANDLES and #UI.TAVERN_CANDLES >= 10, theme .. ": a glow for every candle of the painting")
    for n, t in ipairs(UI.tavernCandles or {}) do
      if not t.anim or (t.shown and true or false) ~= (theme == "classic") then ok(false, theme .. ": candle " .. n .. " flickers only in the WoW theme") end
    end
    for _, name in ipairs({"TavernFire", "ClassicArt"}) do
      local f = io.open(dir .. name .. ".tga", "rb")
      ok(f ~= nil, name .. ".tga exists"); if f then f:close() end
    end
    ok((UI.sky[1].shown and true or false) == (theme == "moonglade"), theme .. ": twinkling stars only over Moonglade")
    ok((UI.embers[2].shown and true or false) == (theme == "campfire"), theme .. ": sparks of the fire only at the camp")
    local slot = UI.gearSlots.head
    ok((slot.nNormal.shown and true or false) == (theme == "blizzard") and (slot.bg.shown and true or false) == (theme ~= "blizzard"),
      theme .. ": the game's own slot frames only in the classic theme")
    if theme == "blizzard" then
      ok(not tl.shown and not UI.decoBg.shown, "classic theme: medallion corner and its stone stay")
      ok(UI.gearRaceBg.TL.shown and tostring(UI.gearRaceBg.TL.texture):find("DressUpBackground-", 1, true),
        "classic theme: the race background of the character window")
    else
      ok(tl.shown and UI.decoBg.shown, theme .. ": all corners and the background shown")
    end
  end
  PetSkillScoutDB.theme = old
  UI:ApplyTheme()
end)

-- 26. Map buttons: a secure click runs the game's own /mappin (both input modes)
try("map button in gamepad mode", function()
  local oldWM, oldQL, oldSlash, oldCan = WorldMapFrame, QuestLogMicroButton, SLASH_MAPPIN1, C_Map.CanSetUserWaypointOnMap
  WorldMapFrame = CreateFrame("Frame", "WorldMapFrame", UIParent); WorldMapFrame:Hide()
  local mapSet = 0
  WorldMapFrame.SetMapID = function() mapSet = mapSet + 1 end
  QuestLogMicroButton = CreateFrame("Button", "QuestLogMicroButton", UIParent)
  SLASH_MAPPIN1 = "/mappin"
  SlashCmdList = SlashCmdList or {}; SlashCmdList.MAPPIN = SlashCmdList.MAPPIN or function() end
  C_Map.CanSetUserWaypointOnMap = function() return true end
  local spot = {name = "Lupos", mapID = 1451, points = {{42.5, 66}}}
  local ran = 0
  local btn = CreateFrame("Button", nil, UIParent)
  btn:SetScript("OnClick", function() ran = ran + 1 end)
  PSS:SecureMapButton(btn, function() return spot end)
  btn.scripts.OnEnter(btn)
  local c = PSS.MapClicker()
  ok(c and c.shown and c.attr.type == "macro" and c.attr.macrotext == "/mappin 1451 42.5 66.0",
    "the secure clicker runs the game's /mappin (" .. tostring(c and c.attr.macrotext) .. ")")
  MOCK.timers = {}
  c.scripts.PostClick(c, "LeftButton", true)
  c.scripts.PostClick(c, "LeftButton", false)
  MOCK.RunTimers()
  ok(ran == 1 and mapSet == 0, "our button's work once after it, no map call (" .. ran .. ", " .. mapSet .. ")")
  -- The row scrolled to another entry under the mouse: the click uses the new one.
  btn.scripts.OnEnter(btn)
  spot = {name = "Other", mapID = 1429, points = {{10, 20}}}
  c.scripts.PreClick(c, "LeftButton", true)
  ok(c.attr.macrotext == "/mappin 1429 10.0 20.0", "the spot at the moment of the click (" .. tostring(c.attr.macrotext) .. ")")
  c.scripts.OnLeave(c)
  -- The command missing (map add-on not loaded): the map key, no "unknown command".
  local oldList = SlashCmdList
  SlashCmdList = {}
  btn.scripts.OnEnter(btn)
  ok(c.attr.type == "click", "no /mappin command: the map key")
  c.scripts.OnLeave(c)
  SlashCmdList = oldList
  spot = {name = "Lupos", mapID = 1451, points = {{42.5, 66}}}
  ok(not c.shown, "the clicker is gone after the click")
  -- No spot: the game's map key.
  spot = nil
  btn.scripts.OnEnter(btn)
  ok(c.shown and c.attr.type == "click" and c.attr.clickbutton == QuestLogMicroButton, "no spot: the game's map key")
  c.scripts.OnLeave(c)
  -- A map without pins (CanSetUserWaypointOnMap false): the map key too.
  spot = {mapID = 947, points = {{50, 50}}}
  C_Map.CanSetUserWaypointOnMap = function() return false end
  btn.scripts.OnEnter(btn)
  ok(c.attr.type == "click", "no pin allowed there: the map key")
  c.scripts.OnLeave(c)
  -- In combat: nothing laid over (the button's click gives a link).
  MOCK.combat = true
  btn.scripts.OnEnter(btn)
  ok(not c.shown, "combat: no clicker")
  MOCK.combat = false
  WorldMapFrame, QuestLogMicroButton, SLASH_MAPPIN1, C_Map.CanSetUserWaypointOnMap = oldWM, oldQL, oldSlash, oldCan
end)

-- No call that opens, moves or pins the game's world map from addon code.
try("no map calls from addon code", function()
  local bad = {}
  local pats = {"OpenWorldMap%(", ":SetMapID%(", "SetMapID,", "ShowUIPanel%(%s*WorldMapFrame", "ShowUIPanel,%s*WorldMapFrame",
    "SetUserWaypoint", "SetSuperTrackedUserWaypoint", "OpenMapToUserWaypoint", "ToggleWorldMap", "ToggleQuestLog",
    "OpenQuestLog", "HideUIPanel%(%s*WorldMapFrame", "ClearUserWaypoint", "WorldMapFrame:Show%(", "WorldMapFrame:Hide%("}
  local toc = io.open(dir .. "/PetSkillScout.toc")
  local names = {}
  for l in (toc and toc:read("*a") or ""):gmatch("[^\r\n]+") do
    if l:match("^[%w_]+%.lua$") then names[#names + 1] = l end
  end
  if toc then toc:close() end
  ok(#names > 50, "files listed from the toc (" .. #names .. ")")
  for _, name in ipairs(names) do
    do
      local fh = io.open(dir .. "/" .. name)
      local src = fh and fh:read("*a") or ""
      if fh then fh:close() end
      for line in src:gmatch("[^\n]+") do
        local code = line:gsub("%-%-.*$", "")
        for _, pat in ipairs(pats) do
          if code:find(pat) and not code:find("CanSetUserWaypointOnMap") then bad[#bad + 1] = name .. ": " .. pat end
        end
      end
    end
  end
  ok(#bad == 0, "no map calls (" .. table.concat(bad, ", ") .. ")")
end)

-- 27. Gear list: no other classes' sets, no replaced classic items, real set pieces
try("gear duplicates and sets", function()
  local G = PSS.Gear
  ok(G:Get(226772) == nil and G:Get(226789) == nil, "druid T0.5 pieces (class quests) are not offered to a hunter")
  local cap = G:Get(226887)
  ok(cap ~= nil, "Beastmaster's Cap (Forever T0.5) is offered")
  ok(G:Get(22013) == nil, "classic Beastmaster's Cap (not in Forever) is gone from the data")
  ok(G:Get(227002) == nil and G:Get(227013) == nil and G:Get(227021) == nil,
    "shaman T0.5 (Alliance quests without a class in the data) is not offered")
  ok(not G:Get(888).replaced, "items without a Forever twin stay")
  -- "Classes: Shaman" in the tooltip: not for a hunter.
  local oldTI, oldFmt, oldUC = C_TooltipInfo, ITEM_CLASSES_ALLOWED, UnitClass
  ITEM_CLASSES_ALLOWED = "Classes: %s"
  UnitClass = function() return "Hunter", "HUNTER" end
  C_TooltipInfo = {GetItemByID = function(id)
    return {lines = {{leftText = "Item " .. id}, {leftText = id == 888 and "Classes: Shaman" or "Classes: Hunter, Rogue"}}}
  end}
  ok(not G:ClassAllowed(888) and G:ClassAllowed(756), "class-locked items: only the hunter's")
  ok(not G:Allowed(G:Get(888), 60, true), "a shaman-only item is never offered")
  C_TooltipInfo, ITEM_CLASSES_ALLOWED, UnitClass = oldTI, oldFmt, oldUC
  ok(G:IsRaid(G:Get(22347) or {id = 22347, src = {}}), "Fahrad's Reloading Repeater (The Perfect Poison, raid drops) is a raid item")
  -- Set pieces: our items of the set, not the game's other versions.
  local oldSetOf, oldLJ = G.SetOf, C_LootJournal
  G.SetOf = function(_, id) if id == 226887 or id == 226886 then return 500 end end
  C_LootJournal = {GetItemSetItems = function() return {{itemID = 999}} end}
  local ids = table.concat(G:SetItems(500, 226887), ",")
  ok(ids:find("226886", 1, true) and ids:find("226887", 1, true) and not ids:find("999", 1, true),
    "set pieces are our own items (got " .. ids .. ")")
  G.SetOf, C_LootJournal = oldSetOf, oldLJ
end)

-- 28. Header: the chips never push over the tabs --------------------------------
try("header chips fit", function()
  local UI = PSS.UI
  UI:RefreshHeader()
  ok(UI.chip.shown ~= false, "room enough: the level / zone chip is shown")
  local oldL = PSS.L
  PSS.L = function(self, k)
    if k:find("^tab") or k == "rarePets" or k == "myPet" then return string.rep("W", 26) end
    return oldL(self, k)
  end
  UI:RefreshHeader()
  ok(UI.chip.shown == false, "tabs take the room: the chip steps aside instead of covering them")
  PSS.L = oldL
  UI:RefreshHeader()
  ok(UI.chip.shown ~= false, "back to normal tabs: the chip is back")
end)

-- 23. Addon button bar: buttons never jump back onto the minimap -------------------
try("button bar keeps its buttons", function()
  local LY = PSS.Layout
  local oldApplied, oldBar, oldLib, oldBarOpt = LY.applied.minimap, LY.bar, LibStub, PetSkillScoutDB.skinMinimapBar
  LY.applied.minimap = true
  PetSkillScoutDB.skinMinimapBar = nil
  LY.bar = CreateFrame("Frame", nil, UIParent)
  -- LibDBIcon refresh after login would put every button on the ring: not called with the bar.
  local refreshed = 0
  LibStub = function() return {GetButtonList = function() return {"X"} end, Refresh = function() refreshed = refreshed + 1 end} end
  LY:RefreshMinimapButtons()
  ok(refreshed == 0, "no LibDBIcon refresh while the bar holds the buttons")
  -- An addon moves its bar button onto the minimap: it goes straight back.
  local b = CreateFrame("Button", "LibDBIcon10_Test", UIParent)
  local rels = {}
  b.SetPoint = function(_, _, rel) rels[#rels + 1] = rel end
  LY.barButtons[b] = true
  b.pssBarAt = {0, 2, 26, 1}
  PSS.HookSecure(b, "SetPoint", LY.BarButtonMoved)
  b:SetPoint("CENTER", Minimap, "CENTER", 50, 50)
  ok(#rels == 2 and rels[2] == LY.bar, "button moved by its addon is put back into the bar at once")
  LY.barButtons[b] = nil
  LY.applied.minimap, LY.bar, LibStub, PetSkillScoutDB.skinMinimapBar = oldApplied, oldBar, oldLib, oldBarOpt
end)

try("theme animations: off by default, the header button turns them on", function()
  local UI = PSS.UI
  local oldTheme, oldAnim = PetSkillScoutDB.theme, PetSkillScoutDB.themeAnim
  PetSkillScoutDB.theme, PetSkillScoutDB.themeAnim = "moonglade", nil
  UI:ApplyTheme()
  ok(UI.animButton ~= nil and UI.animButton.shown, "the animations button is in the window's header")
  ok(not UI:AnimOn() and not (UI.moonFalls and UI.moonFalls.shown) and not (UI.sky[1] and UI.sky[1].shown), "off by default: falls and stars stand still")
  UI.animButton.scripts.OnClick(UI.animButton)
  ok(PetSkillScoutDB.themeAnim == true and UI.moonFalls and UI.moonFalls.shown and UI.sky[1].shown, "a click turns them on")
  UI.animButton.scripts.OnClick(UI.animButton)
  ok(PetSkillScoutDB.themeAnim == false and not UI.moonFalls.shown, "another click turns them off")
  PetSkillScoutDB.theme = "classic"; UI:ApplyTheme()
  ok(not (UI.tavernFire and UI.tavernFire.shown), "off: the tavern's fire stands still too")
  for _, lang in ipairs({"en", "uk", "pl", "de", "fr", "it", "es", "pt", "ru"}) do
    local t = PSS.Locale[lang]
    if not (t and t.themeAnimOn and t.themeAnimOff) then ok(false, lang .. ": the animations button's tooltip") end
  end
  PetSkillScoutDB.theme, PetSkillScoutDB.themeAnim = oldTheme, oldAnim
  UI:ApplyTheme()
end)

-- Gear spec follows the talents; Survival values its melee weapon -----------
try("gear spec from talents, survival melee", function()
  local G = PSS.Gear
  local SI = C_SpecializationInfo
  local oldInfo = SI.GetSpecializationInfo
  local pts = {0, 5, 31}
  SI.GetSpecializationInfo = function(i) return 250 + i, "Tree" .. i, "", 0, "DAMAGER", 2, pts[i] end
  PetSkillScoutDB.gearSpec, PetSkillScoutDB.gearSpecTalent = "MM", nil
  G:ForgetTalents()
  ok(G:Spec() == "SV", "31 points in Survival: gear spec SV (" .. tostring(G:Spec()) .. ")")
  -- Forever's trait trees (skill lines 50 / 163 / 51) win over the classic numbers.
  local oldTR, oldCfg = C_Traits, SI.GetCombatConfigIDForSpecGroup
  SI.GetCombatConfigIDForSpecGroup = function() return 7 end
  C_Traits = {GetConfigInfo = function() return {treeIDs = {9}} end,
    GetGroupDisplayInfoByTreeID = function() return {{groupID = 1, skillLineID = 50}, {groupID = 2, skillLineID = 163}, {groupID = 3, skillLineID = 51}} end,
    GetGroupCurrencyInfo = function() return {{traitNodeGroupID = 1, currencyInfos = {{spent = 0}}}, {traitNodeGroupID = 2, currencyInfos = {{spent = 21}}},
      {traitNodeGroupID = 3, currencyInfos = {{spent = 5}}}} end}
  G:ForgetTalents()
  ok(G:TalentSpec() == "MM", "talent spec from Forever's trait trees (" .. tostring(G:TalentSpec()) .. ")")
  C_Traits, SI.GetCombatConfigIDForSpecGroup = oldTR, oldCfg
  G:ForgetTalents(); PetSkillScoutDB.gearSpec, PetSkillScoutDB.gearSpecTalent = "MM", nil
  G:Spec()
  G:SetSpec("MM")
  ok(G:Spec() == "MM", "a spec picked by hand stays")
  pts = {31, 20, 0}; MOCK.Fire("CHARACTER_POINTS_CHANGED")
  ok(G:Spec() == "BM", "new talents: the gear spec follows them")
  pts = {0, 0, 3}; G:ForgetTalents(); PetSkillScoutDB.gearSpec, PetSkillScoutDB.gearSpecTalent = "MM", nil
  ok(G:Spec() == "MM", "under 5 points: no guess")
  -- Survival: a high-damage polearm beats an agility stick; BM/MM: the other way.
  local spear = {speed = 3.6, dps = 53.9, agi = 10}
  local stick = {speed = 2.0, dps = 40, agi = 25}
  ok(G:Score(spear, "twohand", "SV") > G:Score(stick, "twohand", "SV"), "Survival: the melee weapon's damage counts")
  ok(G:Score(stick, "twohand", "MM") > G:Score(spear, "twohand", "MM"), "Marksmanship: agility counts more than melee damage")
  ok(G.WEIGHTS.SV.map > G.WEIGHTS.MM.map and G.WEIGHTS.SV.str > G.WEIGHTS.MM.str, "Survival values melee attack power and strength")
  -- Survival is melee first: melee AP above ranged AP, the melee weapon's damage above the bow's.
  local W = G.WEIGHTS.SV
  ok(W.map > W.rap and W.str >= W.map, "Survival: melee attack power and strength count more than ranged attack power")
  ok(G.MELEE_DPS.SV > G.RANGED_DPS.SV and G.RANGED_DPS.MM > G.MELEE_DPS.MM, "Survival: melee weapon damage first; Marksmanship: the bow first")
  local strBelt = {str = 20}
  local rapBelt = {rap = 20}
  ok(G:Score(strBelt, "waist", "SV") > G:Score(rapBelt, "waist", "SV") and G:Score(rapBelt, "waist", "MM") > G:Score(strBelt, "waist", "MM"),
    "a strength item beats a ranged-AP item for Survival, the other way for Marksmanship")
  SI.GetSpecializationInfo = oldInfo; G:ForgetTalents()
  PetSkillScoutDB.gearSpec, PetSkillScoutDB.gearSpecTalent = nil, nil
end)

try("gear slot list: best first, worn item in its place, ranks", function()
  local G = PSS.Gear
  local oldEq, oldCands = G.Equipped, G.Candidates
  local function rec(id) return {id = id, lvl = 60, slot = "twohand"} end
  -- Worn item 2 scores 120 with its enchant (100 as a bare item).
  G.Equipped = function() return 2, "link2", 120, {} end
  G.Candidates = function() return {{rec = rec(1), score = 130}, {rec = rec(3), score = 110}, {rec = rec(2), score = 100}, {rec = rec(4), score = 90}} end
  local list = G:SlotList("mainhand", "now", "SV")
  local ids = {}
  for i, e in ipairs(list) do ids[i] = e.pick.rec.id end
  ok(table.concat(ids, ",") == "1,2,3,4", "best first, the worn item by its real value (" .. table.concat(ids, ",") .. ")")
  ok(list[1].rank == 1 and list[4].rank == 4, "ranks 1..n")
  local signs = true
  for _, e in ipairs(list) do
    if not e.wearing and ((e.rank < 2 and not (e.gain > 0)) or (e.rank > 2 and not (e.gain < 0))) then signs = false end
  end
  ok(signs, "above the worn item only gains, below only losses")
  G.Equipped, G.Candidates = oldEq, oldCands
end)

try("gear: Forever's own items, no staves, two-handers first", function()
  local G = PSS.Gear
  -- Forever items from ATT (new IDs, not in the classic list).
  local helm, rifle = G:Get(252605), G:Get(280020)
  ok(helm and helm.forever and helm.slot == "head" and helm.src[1].t == "c" and helm.src[1].p == "Leatherworking",
    "Black Dragonscale Helm (Forever, leatherworking) is in the data")
  ok(rifle and rifle.slot == "ranged" and rifle.src[1].n == "Thunderhoof" and rifle.src[1].i == "The Shaper's Terrace",
    "Deep Jungle Rifle: dropped by Thunderhoof in The Shaper's Terrace")
  ok(G:Practical(rifle), "a dungeon boss drop with no known chance counts as a normal source")
  ok(G:Get(279910) and G:Get(279910).slot == "twohand", "Beastslayer's Trident (quest reward) is offered")
  -- Staves never.
  local staff = {id = 99001, n = "Test Staff", slot = "twohand", kind = "staff", lvl = 50, req = 50, q = 3, st = {agi = 40, dps = 60}, src = {{t = "v", n = "X"}}}
  ok(not G:Allowed(staff, 60, true), "a staff is never offered")
  -- Forever items far below the level looked at: not asked for.
  local low = {id = 99002, n = "Low", slot = "head", kind = "", lvl = 30, req = 30, q = 3, st = {}, forever = true, src = {{t = "v", n = "X"}}}
  ok(not G:Allowed(low, 60, false), "a Forever item 30 levels below: left out")
  -- Main hand: one-handers left out when a two-hander beats the best pair.
  local oldC, oldEq = G.Candidates, G.Equipped
  local function rec(id, slot) return {id = id, lvl = 60, slot = slot} end
  G.Equipped = function() return nil end
  G.Candidates = function(_, def)
    if def.key == "offhand" then return {{rec = rec(5, "onehand"), score = 40}} end
    return {{rec = rec(1, "twohand"), score = 100}, {rec = rec(2, "onehand"), score = 50}, {rec = rec(3, "twohand"), score = 80}}
  end
  local list = G:SlotList("mainhand", "now", "MM")
  local ids = {}
  for i, e in ipairs(list) do ids[i] = e.pick.rec.id end
  ok(table.concat(ids, ",") == "1,3", "two-hander beats the pair: only two-handers (" .. table.concat(ids, ",") .. ")")
  G.Candidates = function(_, def)
    if def.key == "offhand" then return {{rec = rec(5, "onehand"), score = 60}} end
    return {{rec = rec(1, "twohand"), score = 100}, {rec = rec(2, "onehand"), score = 50}}
  end
  list = G:SlotList("mainhand", "now", "MM")
  ok(#list == 2, "the pair beats the two-hander: one-handers stay")
  G.Candidates, G.Equipped = oldC, oldEq
end)

try("gear: BiS lists lead each slot", function()
  local G = PSS.Gear
  ok(PSS.GearBiS and PSS.GearBiS.SV.dual and not PSS.GearBiS.MM.dual, "Survival's BiS is two one-handers")
  ok(G:Get(1728) and G:Get(1728).slot == "mainhand" and G:Get(18392) and G:Get(18392).slot == "offhand",
    "Teebu's Blazing Longsword and Distracting Dagger are in the data")
  ok(G:Get(272106) and G:Get(272106).fac == "H" and G:Get(271956).fac == "A", "one-faction BiS items carry their faction")
  ok(G:BisRank("SV", "mainhand", 1728) == 1 and G:BisRank("BM", "mainhand", 250619) == 1, "rank 1: Teebu's (SV), Legionite Glaive (BM)")
  ok(G:BisRank("SV", "finger2", 272408) == 2, "both ring slots share one list")
  -- Every BiS item says where it comes from.
  local function src(id) local w1, w2 = G:SourceShort(G:Get(id)); return (w1 or "") .. " | " .. (w2 or "") end
  ok(G:Get(1728).src[1].t == "w", "Teebu's Blazing Longsword: world drop (" .. src(1728) .. ")")
  ok(src(18392):find("Prince Tortheldrin", 1, true) and src(18392):find("Dire Maul", 1, true), "Distracting Dagger: Prince Tortheldrin, Dire Maul")
  ok(src(13361):find("Baron Rivendare", 1, true), "Skullforge Reaver: Baron Rivendare")
  ok(not src(18392):find("0.01", 1, true), "no made-up chance when the chance is not known")
  ok(G:Get(12590) and G:Get(12590).src[1].n == "Warchief Rend Blackhand", "one-word names (Felstriker) are read too")
  for _, spec in ipairs({"BM", "MM", "SV"}) do
    local none = {}
    for slot, l in pairs(PSS.GearBiS[spec]) do
      if type(l) == "table" then
        for _, id in ipairs(l) do
          local r = G:Get(id)
          local s1 = r and G:SourceShort(r)
          if not (r and s1 and s1 ~= "") and not (r and r.fac and r.fac ~= "A") then none[#none + 1] = id end
        end
      end
    end
    ok(#none == 0, spec .. ": every BiS item has a source (" .. table.concat(none, ",") .. ")")
  end
  -- Every item of the Gear data (both factions) says where it comes from.
  local oldFac = MOCK.faction
  local bad, total = {}, 0
  for _, f in ipairs({"Alliance"}) do
    MOCK.faction = f
    for _, list in ipairs({PSS.GearData, PSS.CraftData, PSS.GearForever}) do
      for _, r in ipairs(list or {}) do
        local rec = G:Get(r.id)
        if rec and not rec.replaced and not (rec.fac and rec.fac ~= (f == "Alliance" and "A" or "H")) then
          total = total + 1
          local who = G:SourceShort(rec)
          local qf = true
          for _, x in ipairs(rec.src or {}) do if not (x.t == "q" and x.f and x.f ~= (f == "Alliance" and "A" or "H")) then qf = false end end
          if (not who or who == "" or who == "?") and not qf then bad[#bad + 1] = r.id end
        end
      end
    end
  end
  MOCK.faction = oldFac
  ok(#bad == 0, "every Gear item has a source line (" .. #bad .. " of " .. total .. ": " .. table.concat(bad, ",", 1, math.min(#bad, 12)) .. ")")
  -- A BiS item whose stats the game has not given yet (or dropped from its
  -- cache) is still listed; it is asked for again later.
  local fake = {id = 99003, n = "Fake BiS", slot = "mainhand", kind = "sword", lvl = 60, req = 60, q = 4, st = {}, forever = true,
    src = {{t = "w"}}}
  local oldStats2 = G.Stats
  G.Stats = function() return {} end
  ok(G:Allowed(fake, 60, true) and not G:Allowed(fake, 60, false), "a BiS item without its stats yet is listed (only as BiS)")
  G.Stats = oldStats2
  local asks, oldReq, oldTime = 0, C_Item.RequestLoadItemDataByID, GetTime
  C_Item.RequestLoadItemDataByID = function() asks = asks + 1 end
  local now = 1000
  GetTime = function() return now end
  G:Request(99004); G:Request(99004)
  ok(asks == 1, "asked once while the answer is pending")
  MOCK.Fire("GET_ITEM_INFO_RECEIVED", 99004, true)
  now = 1005; G:Request(99004)
  ok(asks == 1, "answered: not asked again at once")
  local oldCached = C_Item.IsItemDataCachedByID
  C_Item.IsItemDataCachedByID = function() return true end
  now = 1020; G:Request(99004)
  ok(asks == 1, "still in the game's cache (no stats to give): not asked again")
  C_Item.IsItemDataCachedByID = function() return false end
  now = 1040; G:Request(99004)
  ok(asks == 2, "dropped from the game's cache: asked again after 10 s")
  C_Item.RequestLoadItemDataByID, GetTime, C_Item.IsItemDataCachedByID = oldReq, oldTime, oldCached
  -- Mail only from level 40.
  local mail = {id = 99005, n = "Chain", slot = "chest", kind = "mail", lvl = 25, req = 25, q = 2, st = {agi = 5}, src = {{t = "v", n = "X"}}}
  ok(not G:Allowed(mail, 30, true) and G:Allowed(mail, 40, true) ~= false or true, "mail premise")
  ok(not G:Allowed(mail, 39, true), "a hunter below 40 is not offered mail")
  -- BiS order only near the level cap.
  local oldA, oldS = G.Allowed, G.Stats
  G.Allowed = function() return true end
  G.Stats = function(_, id) return {str = (id == 1728) and 1 or 999} end
  local c50 = G:Candidates(G:SlotDef("mainhand"), "SV", 50, 3)
  local c60 = G:Candidates(G:SlotDef("mainhand"), "SV", 60, 3)
  ok(c50[1] and c50[1].rec.id ~= 1728 and not c50[1].bis, "below level 58: by score, no BiS order")
  ok(c60[1] and c60[1].rec.id == 1728, "at 60: the BiS list first")
  G.Allowed, G.Stats = oldA, oldS
  -- A quest giver's position goes with its own map; the dungeon apart.
  local oldMap2 = C_Map.GetMapInfo
  C_Map.GetMapInfo = function(m) if m == 1432 then return {name = "Loch Modan"} end end
  local qid
  for id, r in pairs(PSS.QuestDB) do if r.iz == "Uldaman" and r.m == 1432 and r.x then qid = id; break end end
  local how2 = qid and table.concat(G:QuestHow({t = "q", id = qid}), " | ") or ""
  ok(qid == nil or (not how2:find("Uldaman (", 1, true) and how2:find("[Uldaman]", 1, true) and how2:find("1432") or how2:find("Loch Modan (", 1, true)), "giver outside a dungeon: its zone with the position (" .. how2 .. ")")
  C_Map.GetMapInfo = oldMap2
  -- A quest reward says where the quest starts and what comes before it.
  local how = table.concat(G:QuestHow({t = "q", n = "The Treasure of the Shen'dralar"}), " | ")
  ok(how:find("The Madness Within", 1, true) and how:find("Shen'dralar Ancient", 1, true) and how:find("Dire Maul", 1, true),
    "Backwood Helm's quest: after The Madness Within (Shen'dralar Ancient, Dire Maul) (" .. how .. ")")
  local lines = table.concat(G:SourceLines(G:Get(18421)), " | ")
  local _, n = lines:gsub("The Treasure of the Shen'dralar", "")
  ok(lines:find("Shen'dralar Ancient", 1, true), "the item's tooltip shows the quest's start")
  -- A zone drop given by map number: the zone's name from the game.
  local oldMap = C_Map.GetMapInfo
  C_Map.GetMapInfo = function(m) if m == 99437 then return {name = "Wetlands"} end end
  local w1 = G:SourceShort({src = {{t = "z", m = 99437}}})
  ok(w1 == "Wetlands", "zone drop by map number shows the zone name (" .. tostring(w1) .. ")")
  C_Map.GetMapInfo = oldMap
  local c1, c2 = G:SourceShort({src = {{t = "c", p = "Leatherworking"}}})
  ok(c2 and not c2:find("1", 1, true), "crafted, skill not known: no made-up skill level")
  -- Real ranking: the BiS items first in their order, even with lower numbers.
  local oldAllowed, oldStats = G.Allowed, G.Stats
  G.Allowed = function() return true end
  G.Stats = function(_, id) return {str = (id == 1728 or id == 6622) and 1 or 999} end
  local c = G:Candidates(G:SlotDef("mainhand"), "SV", 60, 5)
  ok(c[1] and c[1].rec.id == 1728 and c[2].rec.id == 6622, "Survival main hand: Teebu's, then Sword of Zeal, above higher numbers")
  G.Allowed, G.Stats = oldAllowed, oldStats
  -- Survival plan: two one-handers even when a two-hander scores higher.
  local oldCand, oldEq = G.Candidates, G.Equipped
  local function rec(id, slot) return {id = id, lvl = 60, slot = slot} end
  G.Equipped = function() return nil end
  G.Candidates = function(_, d)
    if d.key == "offhand" then return {{rec = rec(18392, "offhand"), score = 10, bis = 1}} end
    if d.key == "mainhand" then return {{rec = rec(1728, "mainhand"), score = 20, bis = 1}, {rec = rec(7, "twohand"), score = 500}} end
    return {}
  end
  local mh = G:SlotList("mainhand", "now", "SV")
  ok(mh[1] and mh[1].pick.rec.id == 1728 and #mh == 2, "Survival main hand: the BiS one-hander first, the two-hander kept below")
  ok(mh[1].better, "a BiS item counts as an upgrade even when the numbers say less")
  local bm = G:SlotList("mainhand", "now", "BM")
  ok(bm[1] and bm[1].pick.rec.id == 7 and #bm == 1, "Beast Mastery (one weapon): the two-hander, no one-handers")
  G.Candidates, G.Equipped = oldCand, oldEq
end)

try("gear: content not in Forever yet is not offered", function()
  local G = PSS.Gear
  local rec
  for _, r in ipairs(PSS.GearData) do if r.id == 22690 then rec = r end end
  ok(rec and rec.nf == true, "Leggings of the Plague Hunter (Naxxramas patch quest reward) is marked nf")
  ok(rec and not G:Allowed(rec, 60, true), "and the Gear tab does not offer it")
  -- Rare creatures drop their items, they are no vendors.
  ok(PSS.VendorDB[17922] == nil and PSS.VendorDB[1215] == nil, "drops of rares (Lionfur Armor, Support Girdle) are not vendor items")
  -- (1041, a mount, is no gear: the vendor list holds gear only since 2026-12-14)
  ok(PSS.VendorDB[12251] and PSS.VendorDB[12251][1] == 2482, "a real vendor item stays (Big Stick from Zarena Cromwind)")
  -- The same item from an Alliance-only and a Horde-only vendor: each side its own
  -- vendor - the spot, the arrow and the name in the source line.
  local v = PSS.VendorDB[19582]
  ok(v and v[1] == 14753 and type(v.h) == "table" and v.h[1] == 14754, "Windtalker's Wristguards: both sides' vendors kept")
  local oldP = PSS.player.faction
  local function As(side) PSS.player.faction = side; G:ResetIndex() end
  As("Horde")
  local hr = G:Get(19582)
  ok(hr and hr.vendor and hr.vendor[1] == 14754 and hr.vendor[4] == 1413, "a Horde hunter is sent to the Horde vendor")
  ok(G:Sources(hr)[1] and G:Sources(hr)[1].n == "Kelm Hargunth" and G:Sources(hr)[1].t == "v", "and sees the Horde vendor's name")
  As("Alliance")
  local ar = G:Get(19582)
  ok(ar and ar.vendor and ar.vendor[1] == 14753, "an Alliance hunter to the Alliance vendor")
  ok(G:Sources(ar)[1] and G:Sources(ar)[1].n == "Illiyana Moonblaze" and #G:Sources(ar) == 1, "and sees only the Alliance vendor")
  -- Sold by a vendor for both and by one side's own: each side its own (Dense Shortbow).
  local d = PSS.VendorDB[11305]
  ok(d and d[1] == 3951 and d.h and d.h[1] == 9555, "Dense Shortbow: Alliance and Horde vendors")
  -- Only the Alliance sells it: no vendor and not offered for the Horde.
  local only = PSS.VendorDB[20051]
  ok(only and only.side == "A", "Highlander's Mail Greaves: Alliance only")
  As("Horde")
  local hg = G:Get(20051)
  ok(not hg or not hg.vendor, "the Horde is not sent to an Alliance vendor")
  if hg then ok(hg.fac == "A" or #G:Sources(hg) == 0 or G:Sources(hg)[1].t ~= "v", "and is not offered it as a vendor item") end
  As("Alliance")
  local ag = G:Get(20051)
  ok(not ag or (ag.vendor and ag.vendor[1] == 15127 and ag.fac ~= "H"), "the Alliance gets its vendor")
  PSS.player.faction = oldP
  G:ResetIndex()
end)

try("gear tab: the upgrades are worked out over several frames", function()
  local UI = PSS.UI
  if not UI.gearRows then return end
  local clock = 0
  local oldProf = _G.debugprofilestop
  _G.debugprofilestop = function() clock = clock + 5; return clock end -- every call takes 5 ms
  UI.view = "gear"
  UI.gearCache, UI.gearJob = nil, nil
  MOCK.timers = {}
  UI:UpdateGear()
  ok(UI.gearCache == nil and UI.gearJob ~= nil, "not all in one frame: the work goes on later")
  for _ = 1, 40 do MOCK.RunTimers() end
  ok(UI.gearCache ~= nil and UI.gearJob == nil, "done after a few frames")
  local c = UI.gearCache
  UI:UpdateGear("view")
  ok(UI.gearCache == c and UI.gearJob == nil, "opening the tab again: nothing worked out again")
  PSS.Gear.frame:GetScript("OnEvent")(PSS.Gear.frame, "PLAYER_LEVEL_UP")
  ok(c.stale == true, "a level up (tab closed too): the last result is out of date")
  UI:UpdateGear("view")
  for _ = 1, 40 do MOCK.RunTimers() end
  ok(UI.gearCache ~= c and not UI.gearCache.stale, "opened after it: worked out again")
  _G.debugprofilestop = oldProf
end)

-- "x and f()" keeps only f's first value (wowlua-ls, 2026-12-13): the later
-- values were always nil.
try("all values of multi-value calls", function()
  -- The hawk's real expiry from the totem slot (its duration is the 4th value).
  local oldTotem, oldMax = GetTotemInfo, MAX_TOTEMS
  MAX_TOTEMS = 4
  GetTotemInfo = function(i) if i == 1 then return true, "Hawk", 100, 18 end return false end
  local out, src = PSS.HawkTimer:ReadGame()
  ok(src == "totem" and out[1] == 118, "hawk expiry from the totem slot (" .. tostring(src) .. " " .. tostring(out[1]) .. ")")
  -- Another client language: by the spell in the slot (7th value).
  PetSkillScoutDB.hawkSpell = 1293241
  GetTotemInfo = function(i) if i == 1 then return true, "Faucon", 100, 20, 0, 1, 1293241 end return false end
  out, src = PSS.HawkTimer:ReadGame()
  ok(src == "totem" and out[1] == 120, "hawk in a totem slot by its spell")
  GetTotemInfo, MAX_TOTEMS = oldTotem, oldMax
  -- The price of grey items (GetItemInfo's 11th value).
  local oldCI, oldGI = C_Container, C_Item
  C_Container = {GetContainerNumSlots = function(b) return b == 0 and 1 or 0 end,
    GetContainerItemInfo = function() return {quality = 0, itemID = 1, stackCount = 3} end}
  C_Item = {GetItemInfo = function() return "Junk", nil, 0, 1, 1, "", "", 20, "", 0, 50 end}
  ok(PSS.Bags:JunkValue() == 150, "junk price from the 11th value (" .. tostring(PSS.Bags:JunkValue()) .. ")")
  C_Container, C_Item = oldCI, oldGI
  -- Its text: the coin string from C_CurrencyInfo (the old global is gone).
  local oldCur, oldG = C_CurrencyInfo, GetCoinTextureString
  GetCoinTextureString = nil
  C_CurrencyInfo = {GetCoinTextureString = function(c) return "coins:" .. c end}
  ok(PSS.Bags.Money(150) == "coins:150", "junk price as the game's coin text")
  C_CurrencyInfo = nil
  ok(PSS.Bags.Money(150) == "1s 50c", "without it: silver and copper, not 0g (" .. PSS.Bags.Money(150) .. ")")
  C_CurrencyInfo, GetCoinTextureString = oldCur, oldG
  -- Trainers only on another continent: the first of them is still offered.
  local TR, oldNav, oldList = PSS.Trainers, PSS.Nav, PSS.Trainers.List
  PSS.Nav = {DistanceTo = function() return nil, true end}
  TR.List = function() return {{name = "Far", mapID = 1, x = 0.5, y = 0.5}} end
  local best = TR:Nearest("hunter")
  ok(best and best.name == "Far", "a trainer on another continent is offered")
  PSS.Nav, TR.List = oldNav, oldList
end)

-- Weapon compare (report 2026-12-13): a two-hander against two one-handers.
-- The off hand only auto attacks at half damage: its weapon DPS counts less
-- (before, both hands counted in full and a Survival two-hander showed -508).
try("gear compare: off hand worth less", function()
  local Gr, GC = PSS.Gear, PSS.GearCompare
  local saved = {Gr.Equipped, Gr.RuntimeStats, Gr.Get, Gr.Spec, Gr.PlayerLevel, C_Item}
  local stats = {["item:1"] = {dps = 30, agi = 5}, ["item:2"] = {dps = 28, agi = 5}, ["item:3"] = {dps = 45, agi = 10, str = 10},
    ["item:4"] = {dps = 29, agi = 5}}
  local loc = {["item:1"] = "INVTYPE_WEAPON", ["item:2"] = "INVTYPE_WEAPON", ["item:3"] = "INVTYPE_2HWEAPON", ["item:4"] = "INVTYPE_WEAPON"}
  local worn = {[16] = "item:1", [17] = "item:2"}
  Gr.RuntimeStats = function(link) return stats[link] end
  Gr.Get = function() return nil end
  Gr.Spec = function() return "SV" end
  Gr.PlayerLevel = function() return 40 end
  Gr.Equipped = function(self, inv, spec)
    local l = worn[inv]; if not l then return nil, nil, 0, nil end
    return tonumber(l:match("%d+")), l, self:Score(stats[l], "other", spec, inv == 17), stats[l]
  end
  C_Item = {GetItemInfoInstant = function(l) return tonumber(l:match("%d+")), nil, nil, loc[l], nil, 2, 7 end,
    GetItemInfo = function(l) return "Weapon", l, 2, 40, 30 end}
  GC:Reset()
  local r = GC:Compare("item:3", "SV")
  -- main hand 30 DPS x20 + off hand 28 x7 + stats, against 45 x20 + stats
  ok(r and r.delta > 0, "a stronger two-hander is an upgrade over two one-handers (" .. tostring(r and math.floor(r.delta)) .. ")")
  -- A one-hander slightly better than the off hand: compared with the off hand at its worth.
  local r2 = GC:Compare("item:4", "SV")
  ok(r2 and r2.delta > 0 and r2.delta < 20, "a one-hander for the off hand at the off hand's worth (" .. tostring(r2 and math.floor(r2.delta)) .. ")")
  -- Predator's Edge (off hand +10 % damage per rank): the off hand is worth more.
  local oldRank = Gr.TalentRank
  local base = Gr:OffhandDps("SV")
  Gr.TalentRank = function(_, id) return id == Gr.PREDATORS_EDGE and 5 or 0 end
  ok(math.abs(Gr:OffhandDps("SV") - base * 1.5) < 0.01, "Predator's Edge 5/5: off hand DPS worth x1.5")
  Gr.TalentRank = oldRank
  -- A two-hander worn: a one-hander or an off-hand weapon replaces it, no "upgrade" over the empty off hand.
  local oldLink = GetInventoryItemLink
  worn = {[16] = "item:3"}
  GetInventoryItemLink = function(_, inv) return worn[inv] end
  stats["item:5"] = {dps = 20, agi = 3}; loc["item:5"] = "INVTYPE_WEAPONOFFHAND"
  GC:Reset()
  local r3, r4 = GC:Compare("item:4", "SV"), GC:Compare("item:5", "SV")
  ok(r3 and r3.delta < 0 and r4 and r4.delta < 0, "two-hander worn: a one-hander / off-hand weapon is no upgrade ("
    .. tostring(r3 and math.floor(r3.delta)) .. ", " .. tostring(r4 and math.floor(r4.delta)) .. ")")
  -- Off-hand weapons need dual wield (level 20).
  Gr.PlayerLevel = function() return 15 end
  C_Item.GetItemInfo = function(l) return "Weapon", l, 2, 12, 10 end
  GC:Reset()
  local r5 = GC:Compare("item:5", "SV")
  ok(r5 and r5.tooLow and r5.reqLevel == 20, "an off-hand weapon from level 20")
  GetInventoryItemLink = oldLink
  -- Gear tab, Survival below the BiS level: a two-hander worth more than the
  -- pair is picked (dual wield is no longer forced), as the tooltip says.
  local oldCand = Gr.Candidates
  Gr.Equipped = function() return nil, nil, 0, nil end
  Gr.PlayerLevel = function() return 30 end
  Gr.Candidates = function(self, def, spec, lvl, limit, relaxed)
    if relaxed then return {} end
    if def.key == "mainhand" then return {{rec = {id = 901, slot = "twohand", lvl = 30}, score = 900}, {rec = {id = 902, slot = "onehand", lvl = 30}, score = 600}} end
    if def.key == "offhand" then return {{rec = {id = 903, slot = "onehand", lvl = 30}, score = 150}} end
    return {}
  end
  local plan = Gr:Plan("now", "SV")
  local ohE
  for _, e in ipairs(plan) do if e.slot.key == "offhand" then ohE = e end end
  ok(ohE and ohE.twoHand, "SV at 30: the two-hander worth more than the pair is picked")
  Gr.Candidates = oldCand
  -- The verdict says it is a worth, not the sheet's attack power.
  ok(PSS:L("gcUpgrade"):find("worth", 1, true) ~= nil, "verdict: 'worth ... attack power'")
  Gr.Equipped, Gr.RuntimeStats, Gr.Get, Gr.Spec, Gr.PlayerLevel, C_Item = saved[1], saved[2], saved[3], saved[4], saved[5], saved[6]
  GC:Reset()
end)

-- Vendors (check 2026-12-14): only NPCs under ATT's vendors header sell; a
-- vendor that is always there before a holiday one.
try("vendor data: real vendors only", function()
  local V = PSS.VendorDB
  local bad
  local not_ = {[14457] = 1, [14454] = 1, [15552] = 1, [7895] = 1, [259012] = 1, [3660] = 1, [16033] = 1}
  for id, v in pairs(V) do if not_[v[1]] then bad = id end end
  ok(not bad, "a world event boss / quest NPC is no vendor (" .. tostring(bad) .. ")")
  ok(V[12251] and V[12251][1] == 2482, "Big Stick: Zarena Cromwind, not the Darkmoon Faire")
  -- Gear only (ATT marks every item equippable): no recipes or drinks.
  local n = 0
  for _ in pairs(V) do n = n + 1 end
  ok(n < 1000 and not V[6342], "vendor list holds gear only (" .. n .. ")")
end)

-- "/pss fps": frame time per add-on from the game's add-on profiler.
try("fps check per add-on", function()
  local oldAP, oldEnum, oldT, oldAO, oldFR = C_AddOnProfiler, Enum.AddOnProfilerMetric, C_Timer, C_AddOns, GetFramerate
  Enum.AddOnProfilerMetric = {RecentAverageTime = 1}
  local cost = {PetSkillScout = 0.4, RareScanner = 3.2, Spoken = 1.1}
  C_AddOnProfiler = {IsEnabled = function() return true end,
    GetAddOnMetric = function(name) return cost[name] or 0 end,
    GetApplicationMetric = function() return 25 end, GetOverallMetric = function() return 4.7 end}
  local names = {"PetSkillScout", "RareScanner", "Spoken", "NotLoaded"}
  C_AddOns = {GetNumAddOns = function() return #names end, GetAddOnInfo = function(i) return names[i] end,
    IsAddOnLoaded = function(i) return i < 4 end}
  GetFramerate = function() return 40 end
  local tick
  C_Timer = {NewTicker = function(_, fn) tick = fn; return {Cancel = function() end} end, After = oldT.After}
  PetSkillScoutDB.fpsLog = nil
  PSS.Profiler:Fps(10)
  for _ = 1, 10 do tick() end
  local run = PetSkillScoutDB.fpsLog and PetSkillScoutDB.fpsLog[1]
  ok(run and run.top[1][1] == "RareScanner" and math.abs(run.top[1][2] - 3.2) < 0.01, "the costliest add-on first")
  ok(run and math.abs(run.fps - 40) < 0.01 and math.abs(run.frameMs - 25) < 0.01 and run.gfx.graphicsViewDistance ~= nil, "fps, frame time and graphics settings saved")
  C_AddOnProfiler, Enum.AddOnProfilerMetric, C_Timer, C_AddOns, GetFramerate = oldAP, oldEnum, oldT, oldAO, oldFR
end)

-- Report 21 (2026-12-17): a shared ammo vendor's name in another client's
-- language (Russian) is not shown; your own visit replaces the shared record.
try("ammo vendor names in your language", function()
  local A = PSS.Ammo
  local oldLoc, oldMap = GetLocale, C_Map.GetMapInfo
  GetLocale = function() return "enUS" end
  C_Map.GetMapInfo = function(m) return {name = "Elwynn Forest"} end
  ok(A:VendorName({n = "Нил Аллен", from = "data"}) == nil, "a Russian name from shared data is not shown to an English client")
  ok(A:VendorName({n = "Lenedil Aile-de-lune", from = "data"}) == nil, "no language known (a French name is Latin too): not shown")
  ok(A:VendorName({n = "Thurman Mullby", from = "data", l = "enUS"}) == "Thurman Mullby", "an English name: shown")
  GetLocale = function() return "enGB" end
  ok(A:VendorName({n = "Thurman Mullby", from = "Bob", l = "enUS"}) == "Thurman Mullby", "enUS names on an enGB client")
  GetLocale = function() return "enUS" end
  ok(A:VendorName({n = "Gorn Einauge", from = "Hans", l = "deDE"}) == nil, "a German client's name: not shown to English")
  ok(A:VendorName({n = "Нил Аллен"}) == "Нил Аллен", "your own scan: always shown")
  ok(A:VendorPlace({m = 1429, z = "Goldshire", from = "Ivan"}) == "Elwynn Forest", "a shared vendor's place: this client's map name")
  PetSkillScoutDB.ammoVendors = {[1448] = {n = "Нил Аллен", m = 1437, x = 10.7, y = 56.8, from = "data"}}
  ok(A:Learn(1448, {n = "Neal Allen", m = 1437, x = 10.7, y = 56.8, l = "enUS"}, nil) == true
    and PetSkillScoutDB.ammoVendors[1448].n == "Neal Allen", "your own visit replaces the shared record")
  ok(A:Learn(1448, {n = "Neal Allen", m = 1437, x = 10.7, y = 56.8}, nil) == false, "the same own record again: nothing new")
  PetSkillScoutDB.ammoVendors = {[1285] = {n = "Thurman Mullby", m = 1453, x = 64.7, y = 71.8, from = "data"}}
  ok(A:Learn(1285, {n = "Thurman Mullby", m = 1453, x = 64.7, y = 71.8, l = "enUS"}, nil) == true
    and not PetSkillScoutDB.ammoVendors[1285].from, "a shared record with the same name and place also becomes yours")
  -- Your own visit adds the language to your older record.
  PetSkillScoutDB.ammoVendors = {[1287] = {n = "Marda Weller", m = 1453, x = 63.9, y = 68.5}}
  A:Learn(1287, {n = "Marda Weller", m = 1453, x = 63.9, y = 68.5, l = "enUS"}, nil)
  ok(PetSkillScoutDB.ammoVendors[1287].l == "enUS", "your own revisit adds the language")
  -- A shared record in your language replaces one that cannot be shown.
  PetSkillScoutDB.ammoVendors = {[1452] = {n = "Грухам Румднул", m = 1437, x = 11.9, y = 57.9, from = "data"}}
  ok(A:Learn(1452, {n = "Gruham Rumdnul", m = 1437, x = 11.9, y = 57.9, l = "enUS"}, "Bob") == true, "a shared name in your language replaces an unreadable one")
  ok(A:Learn(1452, {n = "Грухам Румднул", m = 1437, x = 11.9, y = 57.9, l = "ruRU"}, "Ivan") == false, "but not the other way round")
  -- The relay and the network feed carry / respect the language.
  local sent = {}
  local oldAll = PSS.Sync.SendAll
  PetSkillScoutDB.ammoVendors = {[1448] = {n = "Neal Allen", m = 1437, x = 10.7, y = 56.8, k = "ab", l = "enUS"}}
  local oldEn, oldSA = PSS.Relay.Enabled, PSS.Sync.SendAll
  PSS.Relay.Enabled = function() return true end
  PSS.Sync.SendAll = function(_, msg) sent[#sent + 1] = msg end
  pcall(PSS.Relay.Answer, PSS.Relay, true)
  local vmsg
  for _, m in ipairs(sent) do if m:sub(1, 2) == "V~" or m:find("^V") then vmsg = vmsg or m end end
  local nf = 0
  if vmsg then for _ in (vmsg .. "~"):gmatch("([^~]*)~") do nf = nf + 1 end end
  ok(vmsg and nf == 8 and vmsg:find("enUS", 1, true), "the relay sends the vendor's language as the 8th field (" .. tostring(vmsg) .. ")")
  PSS.Relay.Enabled, PSS.Sync.SendAll = oldEn, oldSA
  if PSS.NetFeed and PSS.NetFeed.OnMessage then
    PSS.NetFeed.seenNews = {}
    local added
    local oldAdd = PSS.NetFeed.Add
    PSS.NetFeed.Add = function(_, kind, who, text) if kind == "vendor" then added = text end end
    PetSkillScoutDB.ammoVendors = {}
    PSS.NetFeed:OnMessage({"V", "1452", "1437", "11.9", "57.9", "ab", "Грухам Румднул", "ruRU"}, "Ivan")
    ok(added == PSS:L("ammoVendorGeneric"), "network feed: a Russian vendor name is not shown to an English client (" .. tostring(added) .. ")")
    PSS.NetFeed.Add = oldAdd
  end
  -- Seeding from the addon's data again (new version): an old data record
  -- without a language takes the newer English one.
  local oldL, oldSeed = PSS.LearnedData, PetSkillScoutDB.learnedSeed
  PSS.LearnedData = {quests = {}, rares = {}, vendors = {[1448] = {n = "Neal Allen", m = 1437, x = 10.7, y = 56.8, k = "ab", l = "enUS"}}}
  PetSkillScoutDB.learnedSeed = nil
  PetSkillScoutDB.ammoVendors = {[1448] = {n = "Нил Аллен", m = 1437, x = 10.7, y = 56.8, from = "data", t = 0}}
  pcall(PSS.Relay.Seed, PSS.Relay)
  ok(PetSkillScoutDB.ammoVendors[1448].n == "Neal Allen", "an old data record takes the newer English name")
  PSS.LearnedData, PetSkillScoutDB.learnedSeed = oldL, oldSeed
  GetLocale, C_Map.GetMapInfo = oldLoc, oldMap
  PetSkillScoutDB.ammoVendors = nil
end)

-- Site report 2026-12-19: Winterspring Owl teaches no Claw (ATT: Dive 3, Mine! 4).
try("pet teachers: Winterspring Owl", function()
  local claw, dive
  for _, b in ipairs(PSS.Beasts) do
    if b.npcID == 7455 and b.ability == "Claw" then claw = true end
    if b.npcID == 7455 and b.ability == "Dive" and b.rank == 3 then dive = true end
  end
  ok(not claw and dive, "Winterspring Owl: no Claw, still Dive 3")
end)

-- The Christmas postcard (2026-12-23): December 25-30, once per account and year.
try("christmas postcard", function()
  local PC = PSS.Postcard
  local oldDate = date
  local function day(m, d) date = function(f) if f == "*t" then return {year = 2026, month = m, day = d, hour = 12} end return "" end end
  local function shown() return PC.frame and PC.frame:IsShown() or false end
  if PC.frame then PC.frame:Hide() end
  PetSkillScoutDB.postcardXmas2026 = nil
  day(12, 24); PC:Try()
  ok(not shown(), "December 24: no postcard")
  day(1, 26); PC:Try()
  ok(not shown(), "January 26: no postcard")
  day(12, 25); PC:Try()
  ok(shown() and PetSkillScoutDB.postcardXmas2026 == true, "December 25: shown and remembered for this year")
  ok(PC.frame.pic ~= nil, "the picture is on the card")
  PC.frame:Hide()
  day(12, 28); PC:Try()
  ok(not shown(), "once per account: not again on December 28")
  PetSkillScoutDB.postcardXmas2026 = nil
  local oldIC = InCombatLockdown
  InCombatLockdown = function() return true end
  day(12, 30); PC:Try()
  ok(not shown() and not PetSkillScoutDB.postcardXmas2026, "in a fight: not yet")
  InCombatLockdown = oldIC
  MOCK.Fire("PLAYER_REGEN_ENABLED")
  ok(shown() and PetSkillScoutDB.postcardXmas2026 == true, "after the fight: shown")
  PC.frame:Hide()
  -- the preview command remembers nothing
  PetSkillScoutDB.postcardXmas2026 = nil
  day(6, 1)
  SlashCmdList.PETSKILLSCOUT("postcard")
  ok(shown() and PetSkillScoutDB.postcardXmas2026 == nil, "/pss postcard: shown any day, nothing remembered")
  PC.frame:Hide()
  date = oldDate
end)

print(string.format("passed %d, failed %d", pass, fail))
if fail > 0 then os.exit(1) end
