-- Copyright (c) 2025-2026 DarthRev1. All rights reserved. See LICENSE.txt.
-- Square theme nameplates. The game's round health bar, its yellow target
-- glow and the level badge are made invisible and our own flat bar is drawn
-- in their place: square, 1 px edge, the theme's accent edge on your target,
-- health in % inside. Values go straight from the game to the bar and text
-- (they may be secret on this client; widgets accept them, Lua does not read
-- them). Display only.
local PSS = PetSkillScout
local P = PSS.Plates
local FLAT = "Interface\\Buttons\\WHITE8X8"
local FONT = "Interface\\AddOns\\PetSkillScout\\Fonts\\NotoSans-Regular.ttf"
local W, H = 128, 14

local function Call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local r = {pcall(fn, ...)}
  if r[1] then return unpack(r, 2, 10) end
end
local function Plain(v)
  if PSS.IsSecret and PSS.IsSecret(v) then return nil end
  return v
end
local function Col(k)
  local S = PSS.Skin
  local c = S and S.Colour and S:Colour(k)
  return c or {0.86, 0.7, 0.35, 1}
end
local function On()
  return P.on and PSS.Skin and PSS.Skin.active and not (PetSkillScoutDB and PetSkillScoutDB.plateExtras == false)
end

-- Is this unit a boss? The game's own flag (UnitIsBossMob, Forever API),
-- world bosses, or a dungeon / raid boss from BossDB by NPC ID. Lives here and
-- not in BossDB.lua, which tools/att/genbosses.py rewrites on every check.
-- In Forever dungeons a boss looks like trash to addons: no boss1..5 unit,
-- name and GUID are secret, UnitClassification "elite", UnitIsBossMob false;
-- only the level is readable (boss 47, trash 43-44; a boss can be a rare elite - Urok Doomhowl). ENCOUNTER_START comes
-- before the pull and ENCOUNTER_END after the fight (OneButtonRotation's
-- bossLog, 2026-11-20). So during an encounter the boss is the hostile elite
-- with the highest level among the plates.
PSS.inEncounter = false
local function Lvl(unit)
  local v = Plain(Call(UnitLevel, unit))
  return type(v) == "number" and v or nil
end
local function Classif(unit) return Plain(Call(UnitClassification, unit)) end
local function EncounterTopLevel()
  local top
  for i = 1, 40 do
    local u = "nameplate" .. i
    local c = Classif(u)
    if Call(UnitExists, u) and Plain(Call(UnitCanAttack, "player", u)) and (c == "elite" or c == "rareelite") then
      local l = Lvl(u)
      if l and l > 0 and (not top or l > top) then top = l end
    end
  end
  return top
end
function PSS:IsBoss(unit)
  if not unit then return false end
  local yes = false
  pcall(function() if UnitIsBossMob and UnitIsBossMob(unit) then yes = true end end)
  if yes then return true end
  local cls = Classif(unit)
  if cls == "worldboss" then return true end
  local lvl = Lvl(unit)
  if lvl == -1 and Plain(Call(UnitCanAttack, "player", unit)) then return true end -- skull
  local id = Call(UnitCreatureID, unit)
  if not id then
    local guid = Call(UnitGUID, unit)
    pcall(function() id = tonumber(select(6, strsplit("-", guid))) end)
  end
  pcall(function() if id and PSS.BossNPC and PSS.BossNPC[id] then yes = true end end)
  if yes then return true end
  -- (rare elites too: Urok Doomhowl, LBRS, is a level 60 rare elite and his ogres 54 elites - the boss frame
  -- went on an ogre, 2026-11-28)
  if self.inEncounter and (cls == "elite" or cls == "rareelite") and lvl and lvl > 0 and Plain(Call(UnitCanAttack, "player", unit)) then
    local top = EncounterTopLevel()
    return top ~= nil and lvl >= top
  end
  return false
end

local ours = setmetatable({}, {__mode = "k"}) -- unit frame -> our bar frame
local unitOf = {}                              -- unit token -> unit frame

local function Hide(region)
  if type(region) ~= "table" or not region.SetAlpha then return end
  pcall(region.SetAlpha, region, 0)
  if not region.pssPlateHidden and hooksecurefunc then
    region.pssPlateHidden = true
    pcall(hooksecurefunc, region, "SetAlpha", function(r, a) if a ~= 0 and On() then r:SetAlpha(0) end end)
  end
end

local function Build(uf)
  local f = ours[uf]
  if f then return f end
  f = CreateFrame("Frame", nil, uf)
  f:SetSize(W, H)
  f:SetFrameLevel((uf:GetFrameLevel() or 1) + 5)
  f.edge = f:CreateTexture(nil, "BACKGROUND", nil, -2); f.edge:SetTexture(FLAT)
  f.edge:SetPoint("TOPLEFT", -1, 1); f.edge:SetPoint("BOTTOMRIGHT", 1, -1)
  f.bg = f:CreateTexture(nil, "BACKGROUND", nil, -1); f.bg:SetTexture(FLAT); f.bg:SetAllPoints()
  f.bg:SetVertexColor(0.06, 0.07, 0.06, 0.9)
  f.bar = CreateFrame("StatusBar", nil, f); f.bar:SetAllPoints(); f.bar:SetStatusBarTexture(FLAT)
  -- Same layout as the theme's unit frames: name inside on the left, health
  -- on the right, the level in its own small square box on the left.
  f.pct = f.bar:CreateFontString(nil, "OVERLAY"); f.pct:SetFont(FONT, 9, "OUTLINE"); f.pct:SetPoint("RIGHT", -3, 0)
  f.name = f.bar:CreateFontString(nil, "OVERLAY"); f.name:SetFont(FONT, 9, "OUTLINE")
  f.name:SetPoint("LEFT", 3, 0); f.name:SetPoint("RIGHT", f.pct, "LEFT", -4, 0)
  f.name:SetJustifyH("LEFT"); f.name:SetWordWrap(false)
  f.box = CreateFrame("Frame", nil, f); f.box:SetSize(H + 4, H)
  f.box:SetPoint("RIGHT", f, "LEFT", -3, 0)
  f.box.edge = f.box:CreateTexture(nil, "BACKGROUND", nil, -2); f.box.edge:SetTexture(FLAT)
  f.box.edge:SetPoint("TOPLEFT", -1, 1); f.box.edge:SetPoint("BOTTOMRIGHT", 1, -1)
  f.box.bg = f.box:CreateTexture(nil, "BACKGROUND", nil, -1); f.box.bg:SetTexture(FLAT); f.box.bg:SetAllPoints()
  f.box.bg:SetVertexColor(0.06, 0.07, 0.06, 0.9)
  f.lvl = f.box:CreateFontString(nil, "OVERLAY"); f.lvl:SetFont(FONT, 9, "OUTLINE"); f.lvl:SetPoint("CENTER", 0, 0)
  -- Sharp gold points for elite / rare mobs: a diamond at each end and one
  -- on top, each with a dark core, like the spikes of an elite frame.
  f.spikes = {}
  local function Spike(size)
    local o = f:CreateTexture(nil, "OVERLAY", nil, 6); o:SetTexture(FLAT); o:SetSize(size, size); o:SetRotation(math.pi / 4)
    local i = f:CreateTexture(nil, "OVERLAY", nil, 7); i:SetTexture(FLAT); i:SetSize(size - 4, size - 4); i:SetRotation(math.pi / 4)
    i:SetPoint("CENTER", o, "CENTER", 0, 0)
    f.spikes[#f.spikes + 1] = {o = o, i = i}
    return o
  end
  Spike(11):SetPoint("CENTER", f, "RIGHT", 4, 0)
  Spike(11):SetPoint("CENTER", f.box, "LEFT", -4, 0)
  Spike(9):SetPoint("CENTER", f, "TOP", 0, 2)
  Spike(9):SetPoint("CENTER", f, "BOTTOM", 0, -2)
  -- Boss look: a blood-red glow around a bigger bar, a skull badge and two
  -- long horns; pulses while the boss lives.
  f.bossGlow = f:CreateTexture(nil, "BACKGROUND", nil, -4); f.bossGlow:SetTexture(FLAT)
  f.bossGlow:SetPoint("TOPLEFT", -6, 6); f.bossGlow:SetPoint("BOTTOMRIGHT", 6, -6)
  f.bossGlow:SetVertexColor(0.9, 0.05, 0.02, 0.45); f.bossGlow:Hide()
  f.skull = f:CreateTexture(nil, "OVERLAY", nil, 7)
  f.skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull"); f.skull:SetSize(22, 22)
  f.skull:SetPoint("BOTTOM", f, "TOP", 0, 6); f.skull:Hide()
  f.horns = {}
  for i, side in ipairs({"LEFT", "RIGHT"}) do
    local h = f:CreateTexture(nil, "OVERLAY", nil, 6); h:SetTexture(FLAT); h:SetSize(18, 5)
    h:SetRotation(i == 1 and -0.6 or 0.6)
    h:SetPoint("CENTER", f, "TOP" .. side, i == 1 and -6 or 6, 6)
    h:SetVertexColor(0.85, 0.05, 0.02, 1); h:Hide(); f.horns[i] = h
  end
  if f.CreateAnimationGroup then
    local ag = f.bossGlow:CreateAnimationGroup(); ag:SetLooping("BOUNCE")
    local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(1); a1:SetToAlpha(0.35); a1:SetDuration(0.7)
    f.bossPulse = ag
  end
  -- Quest mob: the game's own quest icon of the target frame (TargetFrame.xml QuestIcon).
  f.quest = f:CreateTexture(nil, "OVERLAY", nil, 7)
  if not pcall(f.quest.SetAtlas, f.quest, "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Quest") then
    f.quest:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
  end
  f.quest:SetSize(H + 4, H + 4)
  f.quest:Hide()
  ours[uf] = f
  return f
end

function P:SquareHealth(uf, unit)
  local f = ours[uf]
  if not f or not unit then return end
  local hp, max = Call(UnitHealth, unit), Call(UnitHealthMax, unit)
  if max then pcall(f.bar.SetMinMaxValues, f.bar, 0, max) end
  if hp then pcall(f.bar.SetValue, f.bar, hp) end
  -- Percent text: a secret-safe game helper when there is one.
  if UnitHealthPercent then
    local ok = pcall(function() f.pct:SetFormattedText("%d%%", UnitHealthPercent(unit, true, CurveConstants and CurveConstants.ScaleTo100)) end)
    if not ok then f.pct:SetText("") end
  else
    local ok = pcall(function() f.pct:SetFormattedText("%d%%", math.floor(hp / max * 100 + 0.5)) end)
    if not ok then f.pct:SetText("") end
  end
end

function P:SquareStyle(uf, unit)
  if not On() then return end
  local hb = uf.healthBar or uf.HealthBar
  if not hb then return end
  local f = Build(uf)
  -- Objects (furniture, fishing pools, chests...) have plates too, but no
  -- health and no level: the game hides both for them (NamePlateHealthBar
  -- IsGameObject, NameplateLevelFrameMixin:ShouldDisplay). Ours too.
  local obj = unit and UnitIsGameObject and Call(UnitIsGameObject, unit)
  local isObj = false
  pcall(function() isObj = obj and true or false end)
  if isObj then f:Hide(); return end
  f:ClearAllPoints()
  f:SetPoint("CENTER", hb, "CENTER", 0, 0)
  if unit then unitOf[unit] = uf end
  -- The game's own look: bar art, target glow, level badge, name.
  for _, k in ipairs({"barTexture", "background", "bgTexture", "border", "Border"}) do Hide(hb[k]) end
  Hide(hb)
  -- Forever keeps the game's health bar AND its level badge (the yellow ring)
  -- in one container: hidden as a whole, our bar is a separate frame.
  Hide(uf.HealthBarsContainer)
  -- Forever's own level badge (the yellow ring): PlayerLevelDiffFrame.
  Hide(uf.PlayerLevelDiffFrame)
  for _, k in ipairs({"selectionHighlight", "aggroHighlight", "SelectionBorder", "LevelFrame", "levelFrame"}) do Hide(uf[k]) end
  local gn = uf.name or uf.Name
  Hide(gn)
  -- Colour of the game's bar (reaction / tapped), passed on as it is.
  local r, g, b = Call(hb.GetStatusBarColor, hb)
  if r then pcall(f.bar.SetStatusBarColor, f.bar, r, g, b) end
  if gn and gn.GetText then pcall(f.name.SetText, f.name, gn:GetText()) end
  -- Level from the unit itself (the game's badge text was not the mob's
  -- level here: a "60" showed); "??" for skull mobs.
  local lv = unit and Call(UnitLevel, unit)
  local okL = pcall(function()
    if lv == -1 then f.lvl:SetText("??") else f.lvl:SetFormattedText("%d", lv) end
  end)
  if not okL then f.lvl:SetText("") end
  -- The game's own level badge (the yellow "38" box): any child that holds a
  -- level text is hidden, whatever this client calls it.
  -- Found by its content: a text that is just the level number (or "??"),
  -- anywhere under the plate except our own frame; its holder is hidden.
  local function hideLevel(fr, depth)
    if depth > 4 or fr == f then return end
    if rawget(fr, "levelText") or rawget(fr, "LevelText") or rawget(fr, "Level") then Hide(fr) end
    for _, r in ipairs({fr:GetRegions()}) do
      if r.GetObjectType and r:GetObjectType() == "FontString" then
        local isLvl = false
        pcall(function() local t = r:GetText(); isLvl = type(t) == "string" and (t:match("^%d+$") or t == "??") and true or false end)
        if isLvl then
          Hide(r)
          if fr ~= uf and fr ~= hb then Hide(fr) end
        end
      end
    end
    for _, c in ipairs({fr:GetChildren()}) do hideLevel(c, depth + 1) end
  end
  hideLevel(uf, 0)
  -- (No search by position: nameplate parts cannot be measured on this
  -- client, "Can't measure restricted regions".)
  -- Our level coloured like the game's: by how hard the mob is for you.
  f.lvlColoured = false
  -- The standard level colours, worked out here: red 5+ levels above you,
  -- orange 3-4, yellow within 2, green below that, grey when it gives no XP
  -- (the game's grey level for your level). Skull: red.
  pcall(function()
    local me = UnitLevel("player")
    local diff = lv - me
    local r, g, b
    if lv == -1 or diff >= 5 then r, g, b = 1, 0.1, 0.1
    elseif diff >= 3 then r, g, b = 1, 0.5, 0.25
    elseif diff >= -2 then r, g, b = 1, 0.82, 0
    else
      local grey = (GetQuestGreyLevel and GetQuestGreyLevel()) or (me <= 5 and 0 or me <= 39 and me - math.floor(me / 10) - 5 or me <= 59 and me - math.floor(me / 5) - 1 or me - 9)
      if lv <= grey then r, g, b = 0.5, 0.5, 0.5 else r, g, b = 0.25, 0.75, 0.25 end
    end
    f.lvl:SetTextColor(r, g, b)
    f.lvlColoured = true
  end)
  -- The game already colours its own (hidden) level badge by difficulty: the
  -- same colour is taken over as it is (works when the level is secret).
  local diff = uf.PlayerLevelDiffFrame and uf.PlayerLevelDiffFrame.playerLevelDiffText
  -- The difficulty colour sits either on the badge's ring (a texture tinted
  -- by the game) or on its number: the first one that is not plain white.
  local pld = uf.PlayerLevelDiffFrame
  local function useColour(r, g, b)
    local white = false
    pcall(function() white = r > 0.95 and g > 0.95 and b > 0.95 end)
    if white then return false end
    return pcall(f.lvl.SetTextColor, f.lvl, r, g, b)
  end
  if not f.lvlColoured and pld and pld.GetRegions then
    for _, r in ipairs({pld:GetRegions()}) do
      if not f.lvlColoured and r.GetObjectType and r:GetObjectType() == "Texture" and r.GetVertexColor then
        local okV, cr, cg, cb = pcall(r.GetVertexColor, r)
        if okV and cr and useColour(cr, cg, cb) then f.lvlColoured = true end
      end
    end
  end
  if not f.lvlColoured and diff and diff.GetTextColor then
    local okD, cr, cg, cb = pcall(diff.GetTextColor, diff)
    if okD and cr and useColour(cr, cg, cb) then f.lvlColoured = true end
  end
  local okC = f.lvlColoured or pcall(function()
    if lv == -1 then f.lvl:SetTextColor(1, 0.1, 0.1); f.lvlColoured = true; return end
    local dc = GetCreatureDifficultyColor and GetCreatureDifficultyColor(lv) or (GetQuestDifficultyColor and GetQuestDifficultyColor(lv))
    if dc and dc.r then f.lvl:SetTextColor(dc.r, dc.g, dc.b); f.lvlColoured = true end
  end)
  if not okC then f.lvlColoured = false end
  -- Edges in the theme's edge colour (as every theme frame); your target in
  -- the accent colour and a little thicker.
  local sel = unit and Call(UnitIsUnit, unit, "target")
  local isSel = false
  pcall(function() isSel = sel and true or false end)
  local c = isSel and Col("accent") or Col("edge")
  local w = isSel and 2 or 1
  -- Elite, rare and boss mobs: a gold frame (thicker when it is your target).
  local cls = unit and Call(UnitClassification, unit)
  local special = false
  pcall(function() special = cls == "elite" or cls == "rareelite" or cls == "rare" or cls == "worldboss" end)
  -- Dungeon and raid bosses (BossDB, from ATT): red-orange, always thick.
  local boss = unit and PSS.IsBoss and PSS:IsBoss(unit)
  if boss then special = true end
  if special then
    c = boss and {0.95, 0.08, 0.04, 1} or {1, 0.8, 0.25, 1}
    w = (isSel or boss) and 3 or 2
  end
  -- Boss: bigger red-framed bar, skull, horns and a pulsing glow.
  f:SetSize(boss and W * 1.35 or W, boss and H + 6 or H)
  f.bossGlow:SetShown(boss and true or false)
  f.skull:SetShown(boss and true or false)
  for _, h in ipairs(f.horns) do h:SetShown(boss and true or false) end
  if f.bossPulse then if boss then f.bossPulse:Play() else f.bossPulse:Stop() end end
  pcall(f.name.SetFont, f.name, FONT, boss and 11 or 9, "OUTLINE")
  if boss then pcall(f.name.SetTextColor, f.name, 1, 0.82, 0.7) else pcall(f.name.SetTextColor, f.name, 1, 1, 1) end
  -- Gold points for every elite, rare and boss mob.
  local rareOnly = false
  pcall(function() rareOnly = cls == "rare" end)
  for _, sp in ipairs(f.spikes or {}) do
    sp.o:SetShown(special and true or false); sp.i:SetShown(special and true or false)
    if special then
      sp.o:SetVertexColor(boss and 0.95 or 1, boss and 0.08 or 0.8, boss and 0.04 or 0.25, 1)
      sp.i:SetVertexColor(0.08, 0.06, 0.03, 1)
    end
  end
  f.edge:ClearAllPoints(); f.edge:SetPoint("TOPLEFT", -w, w); f.edge:SetPoint("BOTTOMRIGHT", w, -w)
  -- The level box: same height and same edge as the bar.
  f.box:SetSize(H + 6, H)
  f.box:ClearAllPoints(); f.box:SetPoint("RIGHT", f, "LEFT", -(w * 2 + 2), 0)
  f.box.edge:ClearAllPoints(); f.box.edge:SetPoint("TOPLEFT", -w, w); f.box.edge:SetPoint("BOTTOMRIGHT", w, -w)
  f.edge:SetVertexColor(c[1], c[2], c[3], 1)
  f.box.edge:SetVertexColor(c[1], c[2], c[3], 1)
  local bgc = Col("slot")
  f.bg:SetVertexColor(bgc[1], bgc[2], bgc[3], 0.85); f.box.bg:SetVertexColor(bgc[1], bgc[2], bgc[3], 0.85)
  if not f.lvlColoured then f.lvl:SetTextColor(c[1], c[2], c[3]) end
  -- Right of the bar: this mob is needed by a quest in your log (the game's
  -- own check, C_QuestLog.UnitIsRelatedToActiveQuest).
  if f.quest then
    local q = unit and C_QuestLog and Plain(Call(C_QuestLog.UnitIsRelatedToActiveQuest, unit)) == true
    f.quest:ClearAllPoints(); f.quest:SetPoint("LEFT", f, "RIGHT", w * 2 + 3, 0)
    f.quest:SetShown(q and true or false)
  end
  f:Show()
  self:PlaceRaidIcon(uf)
  self:SquareHealth(uf, unit)
end

-- Raid target icon (skull, shield...): the game puts it left of its own bar
-- (NamePlateUnitFrameMixin:UpdateAnchors, Blizzard_NamePlateUnitFrame.lua),
-- which our wider bar covers. Moved left of our level box and lifted above our
-- frame; done again after every UpdateAnchors of that plate.
function P:PlaceRaidIcon(uf)
  local f = ours[uf]
  local rt = uf and uf.RaidTargetFrame
  if not (f and rt and f:IsShown()) or (rt.IsForbidden and rt:IsForbidden()) then return end
  pcall(function()
    rt:ClearAllPoints()
    rt:SetPoint("RIGHT", f.box, "LEFT", -4, 0)
    if rt.SetFrameStrata then rt:SetFrameStrata(f:GetFrameStrata()) end
    rt:SetFrameLevel(f:GetFrameLevel() + 10)
  end)
  if not uf.pssRaidHooked and uf.UpdateAnchors and hooksecurefunc then
    uf.pssRaidHooked = true
    pcall(hooksecurefunc, uf, "UpdateAnchors", function(frame) pcall(P.PlaceRaidIcon, P, frame) end)
  end
end

-- The game recolours its bar itself (tapped by someone else -> grey, on
-- UNIT_FLAGS / threat updates): the colour follows at once onto our bar.
if type(CompactUnitFrame_UpdateHealthColor) == "function" and hooksecurefunc then
  hooksecurefunc("CompactUnitFrame_UpdateHealthColor", function(uf)
    local f = uf and ours[uf]
    local hb = f and f:IsShown() and (uf.healthBar or uf.HealthBar)
    if not hb then return end
    pcall(function()
      local r, g, b = hb:GetStatusBarColor()
      if r then f.bar:SetStatusBarColor(r, g, b) end
    end)
  end)
end

-- Boss diagnostic (temporary, 2026-12-03): in a dungeon, what the game lets an
-- addon read about every enemy plate BEFORE the pull, so a boss can be told
-- from trash without waiting for ENCOUNTER_START. Written to
-- PetSkillScoutDB.bossDiag (max 400 lines); /reload, then the developer reads it.
local diagSeen = {}
local function Flag(fn, unit)
  local v = Call(fn, unit)
  if v == nil then return "-" end
  if PSS.IsSecret and PSS.IsSecret(v) then return "S" end
  return tostring(v)
end
local function DiagLine(text)
  if not PetSkillScoutDB then return end
  local log = PetSkillScoutDB.bossDiag or {}
  PetSkillScoutDB.bossDiag = log
  log[#log + 1] = string.format("%.1f %s", GetTime and GetTime() or 0, text)
  while #log > 400 do table.remove(log, 1) end
end
function P:BossDiag(unit, why)
  local inside = Call(IsInInstance)
  if not (Plain(inside) == true) then return end
  if not (Call(UnitExists, unit) and Plain(Call(UnitCanAttack, "player", unit))) then return end
  local guid = Call(UnitGUID, unit)
  local gs = (guid == nil and "-") or ((PSS.IsSecret and PSS.IsSecret(guid)) and "S") or "ok"
  local id = Plain(Call(UnitCreatureID, unit))
  if not id and gs == "ok" then pcall(function() id = tonumber(select(6, strsplit("-", guid))) end) end
  local key = unit .. "|" .. Flag(UnitLevel, unit) .. "|" .. Flag(UnitClassification, unit) .. "|" .. tostring(id)
  if why == "add" and diagSeen[key] and (GetTime() - diagSeen[key]) < 30 then return end
  diagSeen[key] = GetTime and GetTime() or 0
  local iname = Plain((Call(GetInstanceInfo)))
  DiagLine(string.format("%s %s [%s] lvl=%s eff=%s cls=%s bossMob=%s lieut=%s questBoss=%s guid=%s id=%s db=%s name=%s combat=%s enc=%s boss=%s",
    why, unit, tostring(iname), Flag(UnitLevel, unit), Flag(UnitEffectiveLevel, unit), Flag(UnitClassification, unit),
    Flag(UnitIsBossMob, unit), Flag(UnitIsLieutenant, unit), Flag(UnitIsQuestBoss, unit), gs, tostring(id),
    tostring(id and PSS.BossNPC and PSS.BossNPC[id] and true or false), Flag(UnitName, unit),
    tostring(Call(InCombatLockdown) and true or false), tostring(PSS.inEncounter), tostring(PSS:IsBoss(unit))))
end

-- Encounter start / end: restyle every plate (boss frame on / off).
local encEv = CreateFrame("Frame")
for _, e in ipairs({"ENCOUNTER_START", "ENCOUNTER_END", "PLAYER_ENTERING_WORLD", "QUEST_LOG_UPDATE"}) do pcall(encEv.RegisterEvent, encEv, e) end
encEv:SetScript("OnEvent", function(_, event, enc1, enc2)
  -- Quest log changed (objective done, quest taken / handed in): the quest
  -- icons are checked again.
  if event ~= "QUEST_LOG_UPDATE" then PSS.inEncounter = event == "ENCOUNTER_START" end
  if event == "ENCOUNTER_START" or event == "ENCOUNTER_END" then
    DiagLine(event .. " " .. tostring(Plain(enc1)) .. " " .. tostring(Plain(enc2)))
    for u in pairs(unitOf) do pcall(P.BossDiag, P, u, event == "ENCOUNTER_START" and "start" or "end") end
  end
  if not On() then return end
  for u, uf in pairs(unitOf) do pcall(P.SquareStyle, P, uf, u) end
end)

local ev = CreateFrame("Frame")
for _, e in ipairs({"NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED", "UNIT_HEALTH",
    "UNIT_MAXHEALTH", "UNIT_FACTION", "UNIT_LEVEL", "UNIT_CLASSIFICATION_CHANGED"}) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, unit)
  if event == "PLAYER_TARGET_CHANGED" then
    for u, uf in pairs(unitOf) do pcall(P.SquareStyle, P, uf, u) end
    return
  end
  if type(unit) ~= "string" or not unit:find("^nameplate") then return end
  if event == "NAME_PLATE_UNIT_REMOVED" then
    local uf = unitOf[unit]
    if uf and ours[uf] then ours[uf]:Hide() end
    unitOf[unit] = nil
    return
  end
  if event == "NAME_PLATE_UNIT_ADDED" then pcall(P.BossDiag, P, unit, "add") end
  if not On() then return end
  local plate = C_NamePlate and Call(C_NamePlate.GetNamePlateForUnit, unit, issecure and issecure() or false)
  local uf = plate and (plate.UnitFrame or plate)
  if not uf or (uf.IsForbidden and uf:IsForbidden()) then return end
  if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then pcall(P.SquareHealth, P, uf, unit)
  elseif event == "NAME_PLATE_UNIT_ADDED" and PSS.inEncounter then
    -- A higher-level elite may have come into view: the boss frame can move.
    pcall(P.SquareStyle, P, uf, unit)
    for u, f in pairs(unitOf) do if f ~= uf then pcall(P.SquareStyle, P, f, u) end end
  else pcall(P.SquareStyle, P, uf, unit) end
end)
