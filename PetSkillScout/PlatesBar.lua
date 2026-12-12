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
-- Slim like the popular nameplate add-ons (Plater 112x12, Kui 100x14,
-- Platynator 125x16): 104x12, the name inside the bar, the game's own
-- debuff row above it.
local W, H = 104, 12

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

-- Is this unit a boss? What the game lets addons know on WoW: Forever:
-- * UnitIsBossMob / classification "worldboss" - the game's own mark (raid
--   bosses like Onyxia, Rend, Drakkisath, world bosses): readable before the
--   pull and in the fight, always a boss.
-- * Dungeon bosses are plain elites to addons: name, GUID and NPC ID are
--   secret on restricted maps (UnitGUID / UnitCreatureID:
--   SecretWhenUnitIdentityRestricted), no boss1..5 unit, UnitHealthMax secret,
--   and a nameplate may not be compared with "boss1" (RequiresComparableUnitTokens).
--   So during an encounter (ENCOUNTER_START before the pull - OneButtonRotation's
--   bossLog) ONE plate is pinned: at the start the only hostile elite of the
--   highest level in view (two of them: the one you target), later (its plate
--   came into view) the only one of the top level already in the fight - none
--   when the game's own boss is in the fight. It stays until its plate goes
--   or the fight ends and only ever moves up a level, never to an add. Before the pull nothing tells a dungeon boss from
--   trash (Stratholme diagnostic, 2026-12-03).
-- * BossDB (NPC IDs from ATT): only where the game shows who a unit is.
-- Lives here and not in BossDB.lua, which tools/att/genbosses.py rewrites.
PSS.inEncounter = false
local ours = setmetatable({}, {__mode = "k"}) -- unit frame -> our bar frame
local unitOf = {}                              -- unit token -> unit frame
local live = {}                                -- plate tokens in view (also with the skin off)
function P:Ours(uf) return ours[uf] end
local function Lvl(unit)
  local v = Plain(Call(UnitLevel, unit))
  return type(v) == "number" and v or nil
end
local function Classif(unit) return Plain(Call(UnitClassification, unit)) end
local function Hostile(u) return Plain(Call(UnitCanAttack, "player", u)) == true end
local function Strong(u)
  if Plain(Call(UnitIsBossMob, u)) == true then return true end
  return Classif(u) == "worldboss"
end
P.Strong = Strong
-- The encounter: its id / name, the pinned plate, and "lost" once that plate
-- went (no new guess: it would be an add).
P.enc = {}
-- late: a look after the start (a plate came into view, a new target): only
-- elites already in the fight, and no pick by your target (you may target an add).
local function Candidate(late)
  P.pinScans = (P.pinScans or 0) + 1
  local top, which, count, targeted = nil, nil, 0, {}
  for u in pairs(live) do
    if Call(UnitExists, u) and Hostile(u) then
      -- The game's own boss is in this fight: no guessing in it at all.
      if Strong(u) then P.enc.strong = true return nil end
      local c = Classif(u)
      if (c == "elite" or c == "rareelite") and (not late or Plain(Call(UnitAffectingCombat, u)) == true) then
        local l = Lvl(u)
        if l and l > 0 then
          if not top or l > top then top, which, count = l, u, 1
          elseif l == top then count = count + 1 end
          if not late and Plain(Call(UnitIsUnit, u, "target")) == true then targeted[l] = u end
        end
      end
    end
  end
  if count == 1 then return which end
  -- At the start, two or more of the top level: the one you target (none: no guess).
  if count > 1 and top and targeted[top] then return targeted[top] end
end
local function PlateOf(u)
  local GP = C_NamePlate and C_NamePlate.GetNamePlateForUnit
  local p = GP and Call(GP, u, issecure and issecure() or false)
  return p and (p.UnitFrame or p) or nil
end
local function SameUnit(a, b)
  if a == b then return true end
  -- (two plate tokens are two units; "target" / "targettarget" / "focus":
  -- their plate frame - a comparison of such tokens with a plate is secret
  -- or not allowed on restricted maps)
  if a:find("^nameplate") and b:find("^nameplate") then return false end
  local pa, pb = PlateOf(a), PlateOf(b)
  if pa and pb then return pa == pb end
  return Plain(Call(UnitIsUnit, a, b)) == true
end
function PSS:IsBoss(unit)
  if not unit then return false end
  if Strong(unit) then return true end
  local S = C_Secrets
  if PSS.BossNPC and S and S.ShouldUnitIdentityBeSecret
      and Plain(Call(S.ShouldUnitIdentityBeSecret, unit)) == false then
    local id = Plain(Call(UnitCreatureID, unit))
    if type(id) == "number" and PSS.BossNPC[id] then return true end
  end
  local pin = self.inEncounter and P.enc.pin
  if pin and Call(UnitExists, pin) then return SameUnit(unit, pin) end
  return false
end
-- Restyles only the given plates (the old and the new boss).
local function Restyle(a, b)
  if not On() then return end
  for _, u in ipairs({a or false, b or false}) do
    local uf = u and unitOf[u]
    if uf then pcall(P.SquareStyle, P, uf, u) end
  end
  P.restyled = (P.restyled or 0) + 1
end
-- late: see Candidate. A late pin may still move up to a higher elite in the
-- fight (the boss is never below its adds: Alexei 60 / 57-59, Kromcrush 61 /
-- 58, Gordok 62 / 60), never down; late looks only in the first 30 s.
P.LATE_WINDOW = 30
function P:PinBoss(late)
  local e = self.enc
  if not PSS.inEncounter or e.lost or e.strong then return end
  local now = GetTime and GetTime() or 0
  if late and e.startT and now - e.startT > self.LATE_WINDOW then return end
  local has = e.pin and Call(UnitExists, e.pin)
  if has and not e.late then return end
  local old = e.pin
  local new = Candidate(late)
  if e.strong then
    if old then e.pin = nil; Restyle(old) end
    return
  end
  if not new or new == old then return end
  if has and (Lvl(new) or 0) <= (Lvl(old) or 0) then return end
  e.pin, e.late = new, late and true or nil
  Restyle(old, new)
  if late and On() then pcall(P.Probe, "late-pin") end
end

-- Temporary (2026-12-10): what the game shows on the plates at a boss pull,
-- to find a better boss sign (step 2). In instances only, the last 40
-- snapshots, kept in the saved variables; nothing is printed.
local function Probe(tag)
  if not PetSkillScoutDB then return end
  local inInst, kind = Call(IsInInstance)
  if not Plain(inInst) then return end
  local list = PetSkillScoutDB.bossProbe or {}
  PetSkillScoutDB.bossProbe = list
  local IsS = PSS.IsSecret or function() return false end
  local function V(v) if IsS(v) then return "S" end return tostring(v) end
  local bosses = {}
  for i = 1, 5 do bosses[#bosses + 1] = Plain(Call(UnitExists, "boss" .. i)) and "1" or "0" end
  local RA, E = C_RestrictedActions, Enum and Enum.AddOnRestrictionType
  local restr = {}
  if RA and RA.IsAddOnRestrictionActive and E then
    for _, k in ipairs({"Combat", "Encounter", "Map", "ChallengeMode", "PvPMatch"}) do
      if E[k] then restr[#restr + 1] = k .. "=" .. V(Call(RA.IsAddOnRestrictionActive, E[k])) end
    end
  end
  local plates = {}
  for u in pairs(live) do
    if #plates >= 40 then break end
    if Call(UnitExists, u) then
      local cmp = C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret and Call(C_Secrets.ShouldUnitIdentityBeSecret, u)
      plates[#plates + 1] = table.concat({u, "l" .. V(Call(UnitLevel, u)), V(Call(UnitClassification, u)),
        "atk" .. V(Call(UnitCanAttack, "player", u)), "cb" .. V(Call(UnitAffectingCombat, u)),
        "th" .. V(Call(UnitThreatSituation, "player", u)), "tgt" .. V(Call(UnitIsUnit, u, "target")),
        "hp" .. (IsS(Call(UnitHealthMax, u)) and "S" or "ok"), "idS" .. V(cmp),
        "cid" .. (IsS(Call(UnitCreatureID, u)) and "S" or "ok"), "bm" .. V(Call(UnitIsBossMob, u)),
        (P.enc.pin == u) and "PIN" or ""}, " ")
    end
  end
  list[#list + 1] = {t = time and time() or 0, tag = tag, id = P.enc.id, name = P.enc.name, kind = Plain(kind),
    combat = Plain(Call(InCombatLockdown)) and true or false, boss = table.concat(bosses), restr = table.concat(restr, " "),
    plates = plates}
  while #list > 40 do table.remove(list, 1) end
end
P.Probe = Probe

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
  -- Health % inside on the right; the name with the level before it above the bar.
  f.pct = f.bar:CreateFontString(nil, "OVERLAY"); f.pct:SetFont(FONT, 8, "OUTLINE"); f.pct:SetPoint("RIGHT", -2, 0)
  -- Inside the bar on the left: the level (its difficulty colour), then the
  -- name; above the bar the game's own debuff row (PlaceAuras).
  f.box = CreateFrame("Frame", nil, f.bar); f.box:SetSize(14, H)
  f.box:SetPoint("LEFT", f, "LEFT", 2, 0)
  f.name = f.bar:CreateFontString(nil, "OVERLAY"); f.name:SetFont(FONT, 9, "OUTLINE")
  f.name:SetPoint("LEFT", f.box, "RIGHT", 1, 0); f.name:SetWidth(W - 44)
  f.name:SetJustifyH("LEFT"); f.name:SetWordWrap(false)
  f.box.edge = f.box:CreateTexture(nil, "BACKGROUND", nil, -2); f.box.edge:SetTexture(FLAT)
  f.box.edge:SetPoint("TOPLEFT", -1, 1); f.box.edge:SetPoint("BOTTOMRIGHT", 1, -1)
  f.box.bg = f.box:CreateTexture(nil, "BACKGROUND", nil, -1); f.box.bg:SetTexture(FLAT); f.box.bg:SetAllPoints()
  f.box.bg:SetVertexColor(0.06, 0.07, 0.06, 0.9)
  f.box.edge:Hide(); f.box.bg:Hide() -- (just text now)
  f.lvl = f.box:CreateFontString(nil, "OVERLAY"); f.lvl:SetFont(FONT, 9, "OUTLINE"); f.lvl:SetPoint("LEFT", 1, 0)
  -- Gold diamonds with a dark core for elite / rare mobs (one is used).
  f.spikes = {}
  local function Spike(size)
    local o = f:CreateTexture(nil, "OVERLAY", nil, 6); o:SetTexture(FLAT); o:SetSize(size, size); o:SetRotation(math.pi / 4)
    local i = f:CreateTexture(nil, "OVERLAY", nil, 7); i:SetTexture(FLAT); i:SetSize(size - 4, size - 4); i:SetRotation(math.pi / 4)
    i:SetPoint("CENTER", o, "CENTER", 0, 0)
    f.spikes[#f.spikes + 1] = {o = o, i = i}
    return o
  end
  -- Elite / rare / boss: one small gold diamond left of the bar (placed by SquareEdge).
  f.diamond = Spike(8)
  f.diamond:SetPoint("CENTER", f, "LEFT", -7, 0)
  -- (bossGlow: kept hidden; the boss look is a red edge and a skull)
  f.bossGlow = f:CreateTexture(nil, "BACKGROUND", nil, -4); f.bossGlow:SetTexture(FLAT)
  f.bossGlow:SetPoint("TOPLEFT", -6, 6); f.bossGlow:SetPoint("BOTTOMRIGHT", 6, -6)
  f.bossGlow:SetVertexColor(0.9, 0.05, 0.02, 0.45); f.bossGlow:Hide()
  f.skull = f:CreateTexture(nil, "OVERLAY", nil, 7)
  -- Boss: a small skull in front of the name, a red edge - nothing bigger.
  f.skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull"); f.skull:SetSize(12, 12)
  f.skull:SetPoint("RIGHT", f, "LEFT", -3, 0); f.skull:Hide()
  f.horns = {}
  -- Quest mob: the game's own quest icon of the target frame (TargetFrame.xml QuestIcon).
  f.quest = f:CreateTexture(nil, "OVERLAY", nil, 7)
  if not pcall(f.quest.SetAtlas, f.quest, "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Quest") then
    f.quest:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
  end
  f.quest:SetSize(12, 12)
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
  -- The game's elite / rare mark (our diamond shows it).
  Hide(rawget(uf, "ClassificationFrame"))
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
  local auras = rawget(uf, "AurasFrame")
  local function hideLevel(fr, depth)
    if depth > 4 or fr == f or fr == auras or rawget(fr, "pssOwn") then return end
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
  -- Your target: the accent colour, a little thicker.
  local sel = unit and Call(UnitIsUnit, unit, "target")
  local isSel = false
  pcall(function() isSel = sel and true or false end)
  if isSel then P.selUF = uf elseif P.selUF == uf then P.selUF = nil end
  -- Elite, rare and boss mobs: a gold frame (thicker when it is your target).
  local cls = unit and Call(UnitClassification, unit)
  local special = false
  pcall(function() special = cls == "elite" or cls == "rareelite" or cls == "rare" or cls == "worldboss" end)
  -- Dungeon and raid bosses (BossDB, from ATT): red-orange, always thick.
  local boss = unit and PSS.IsBoss and PSS:IsBoss(unit)
  if boss then special = true end
  f.pssSpecial, f.pssBoss = special and true or false, boss and true or false
  self:SquareEdge(uf, unit, isSel)
  f:Show()
  self:PlaceRaidIcon(uf)
  self:PlaceCast(uf)
  self:PlaceAuras(uf)
  if not self.aurasOn then self:AllMyAuras(true) end
  if self.FollowBar then pcall(self.FollowBar, self, uf, f) end
  self:SquareHealth(uf, unit)
end

-- Edges in the theme's edge colour (as every theme frame), elite / boss frame,
-- level box and quest icon - all that a target change touches.
function P:SquareEdge(uf, unit, isSel)
  local f = uf and ours[uf]
  if not f then return end
  local special, boss = f.pssSpecial, f.pssBoss
  local c = isSel and Col("accent") or Col("edge")
  local w = isSel and 2 or 1
  if special then
    c = boss and {0.95, 0.08, 0.04, 1} or {1, 0.8, 0.25, 1}
    w = (isSel or boss) and 2 or 1
  end
  -- Boss: the same slim bar - a red edge and a small skull before the name.
  f:SetSize(W, H)
  f.bossGlow:Hide()
  f.skull:SetShown(boss and true or false)
  if boss then pcall(f.name.SetTextColor, f.name, 1, 0.82, 0.7) else pcall(f.name.SetTextColor, f.name, 1, 1, 1) end
  -- Gold points for every elite, rare and boss mob.
  for _, sp in ipairs(f.spikes or {}) do
    sp.o:SetShown(special and true or false); sp.i:SetShown(special and true or false)
    if special then
      sp.o:SetVertexColor(boss and 0.95 or 1, boss and 0.08 or 0.8, boss and 0.04 or 0.25, 1)
      sp.i:SetVertexColor(0.08, 0.06, 0.03, 1)
    end
  end
  f.edge:ClearAllPoints(); f.edge:SetPoint("TOPLEFT", -w, w); f.edge:SetPoint("BOTTOMRIGHT", w, -w)
  -- The level: a small text above the bar, before the name (its width
  -- follows the text: "9", "60", "??").
  -- (plate parts cannot be measured on this client: by the number of characters)
  local lw = 14
  pcall(function() local lt = f.lvl:GetText() or ""; lw = #lt * 6 + 2 end)
  f.box:SetSize(lw, H)
  -- (the health % takes ~26 px on the right)
  pcall(f.name.SetWidth, f.name, W - lw - 30)
  f.box:ClearAllPoints(); f.box:SetPoint("LEFT", f, "LEFT", 2, 0)
  f.edge:SetVertexColor(c[1], c[2], c[3], 1)
  f.box.edge:SetVertexColor(c[1], c[2], c[3], 1)
  local bgc = Col("slot")
  f.bg:SetVertexColor(bgc[1], bgc[2], bgc[3], 0.85); f.box.bg:SetVertexColor(bgc[1], bgc[2], bgc[3], 0.85)
  if not f.lvlColoured then f.lvl:SetTextColor(c[1], c[2], c[3]) end
  if f.diamond then
    f.diamond:ClearAllPoints(); f.diamond:SetPoint("CENTER", f, "LEFT", -(w + 6), 0)
    -- (a boss shows its skull there instead)
    if boss then f.diamond:Hide(); if f.spikes[1] and f.spikes[1].i then f.spikes[1].i:Hide() end end
  end
  f.skull:ClearAllPoints(); f.skull:SetPoint("RIGHT", f, "LEFT", -(w + 1), 0)
  f.rtX = -(w + 16)
  -- Right of the bar: this mob is needed by a quest in your log (the game's
  -- own check, C_QuestLog.UnitIsRelatedToActiveQuest).
  if f.quest then
    local q = unit and C_QuestLog and Plain(Call(C_QuestLog.UnitIsRelatedToActiveQuest, unit)) == true
    f.quest:ClearAllPoints(); f.quest:SetPoint("LEFT", f, "RIGHT", w + 2, 0)
    f.quest:SetShown(q and true or false)
  end
end

-- Every plate again (palette changed, encounter start / end).
function P:SquareAll()
  for u, uf in pairs(unitOf) do pcall(P.SquareStyle, P, uf, u) end
end
-- Quest log changed: only the quest icons.
function P:QuestIcons()
  for u, uf in pairs(unitOf) do
    local f = ours[uf]
    if f and f.quest and f:IsShown() then
      local q = C_QuestLog and Plain(Call(C_QuestLog.UnitIsRelatedToActiveQuest, u)) == true
      f.quest:SetShown(q and true or false)
    end
  end
end
-- The target changed: only the old and the new target's plates.
function P:TargetChanged()
  local old = P.selUF
  local new
  local plate = C_NamePlate and Call(C_NamePlate.GetNamePlateForUnit, "target", issecure and issecure() or false)
  new = plate and (plate.UnitFrame or plate)
  if not (new and ours[new]) then
    new = nil
    for u, uf in pairs(unitOf) do
      local s = Call(UnitIsUnit, u, "target")
      local yes = false
      pcall(function() yes = s and true or false end)
      if yes then new = uf; break end
    end
  end
  P.selUF = new
  local function unitOfFrame(uf) for u, x in pairs(unitOf) do if x == uf then return u end end end
  if old and old ~= new and ours[old] then pcall(P.SquareEdge, P, old, unitOfFrame(old), false) end
  if new and ours[new] then pcall(P.SquareEdge, P, new, unitOfFrame(new), true) end
end

-- The game's cast bar (Blizzard_NamePlateCastingBar.lua ApplyStyleAndAnchoring)
-- spans the whole plate: put under our slim bar, as wide as it, after every
-- time the game lays it out. Only the bar itself (its holder is what the
-- game's health bar hangs on); the classic style is left as the game draws it.
function P:PlaceCast(uf)
  local f = ours[uf]
  local cbc = uf and rawget(uf, "CastBarsContainer")
  local cb = cbc and rawget(cbc, "castBar")
  if not (f and cb and f:IsShown()) or (cb.IsForbidden and cb:IsForbidden()) or rawget(cb, "classicStyleCastBar") then return end
  pcall(function()
    cb:ClearAllPoints()
    cb:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -3)
    cb:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -3)
    cb:SetHeight(7)
    if cb.Icon then cb.Icon:ClearAllPoints(); cb.Icon:SetPoint("RIGHT", cb, "LEFT", -3, 0); cb.Icon:SetSize(11, 11) end
    if cb.Text then cb.Text:ClearAllPoints(); cb.Text:SetPoint("TOP", cb, "BOTTOM", 0, -1) end
  end)
  if not cb.pssCastHooked and cb.ApplyStyleAndAnchoring and hooksecurefunc then
    cb.pssCastHooked = true
    pcall(hooksecurefunc, cb, "ApplyStyleAndAnchoring", function() pcall(P.PlaceCast, P, uf) end)
  end
end

-- The game's own debuff row (your debuffs on this mob): it reads them even
-- when they are secret to addons (in combat on Forever) - put right over our
-- slim bar, again after every UpdateAnchors of the plate.
function P:PlaceAuras(uf)
  local f = ours[uf]
  local af = uf and rawget(uf, "AurasFrame")
  local dl = af and rawget(af, "DebuffListFrame")
  if not (f and dl and f:IsShown()) or (dl.IsForbidden and dl:IsForbidden()) then return end
  -- (its icons are 25 px: smaller, like the slim bar; the offset is in its own scale)
  pcall(function() dl:SetScale(0.6); dl:ClearAllPoints(); dl:SetPoint("BOTTOM", f, "TOP", 0, 5) end)
end

-- The game's row shows only the debuffs flagged for plates
-- (Blizzard_NamePlateAuras.lua: aura.nameplateShowPersonal) unless this CVar
-- is on; our own icons used to show all of yours. On while the theme's bars
-- are used (outside combat), the old value put back when they are off.
local AURA_CVAR = "nameplateShowAllPersonalAuras"
function P:AllMyAuras(on)
  local db = PetSkillScoutDB
  if not db or (InCombatLockdown and InCombatLockdown()) or GetCVar(AURA_CVAR) == nil then return end
  if on then
    if GetCVar(AURA_CVAR) ~= "1" then
      if db.plateAurasSaved == nil then db.plateAurasSaved = GetCVar(AURA_CVAR) end
      pcall(SetCVar, AURA_CVAR, "1")
    end
    self.aurasOn = true
  elseif db.plateAurasSaved ~= nil then
    pcall(SetCVar, AURA_CVAR, db.plateAurasSaved)
    db.plateAurasSaved, self.aurasOn = nil, nil
  end
end

-- Raid target icon (skull, shield...): the game puts it left of its own bar
-- (NamePlateUnitFrameMixin:UpdateAnchors, Blizzard_NamePlateUnitFrame.lua),
-- Moved left of our bar (past the elite diamond) and lifted above our
-- frame; done again after every UpdateAnchors of that plate.
function P:PlaceRaidIcon(uf)
  local f = ours[uf]
  local rt = uf and uf.RaidTargetFrame
  if not (f and rt and f:IsShown()) or (rt.IsForbidden and rt:IsForbidden()) then return end
  pcall(function()
    rt:ClearAllPoints()
    rt:SetPoint("RIGHT", f, "LEFT", f.rtX or -13, 0)
    rt:SetSize(14, 14)
    if rt.SetFrameStrata then rt:SetFrameStrata(f:GetFrameStrata()) end
    rt:SetFrameLevel(f:GetFrameLevel() + 10)
  end)
  if not uf.pssRaidHooked and uf.UpdateAnchors and hooksecurefunc then
    uf.pssRaidHooked = true
    pcall(hooksecurefunc, uf, "UpdateAnchors", function(frame) pcall(P.PlaceRaidIcon, P, frame); pcall(P.PlaceAuras, P, frame) end)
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

-- Encounter start / end: restyle every plate (boss frame on / off).
local encEv = CreateFrame("Frame")
for _, e in ipairs({"ENCOUNTER_START", "ENCOUNTER_END", "PLAYER_ENTERING_WORLD", "QUEST_LOG_UPDATE",
    "PLAYER_REGEN_DISABLED", "INSTANCE_ENCOUNTER_ENGAGE_UNIT"}) do pcall(encEv.RegisterEvent, encEv, e) end
encEv:SetScript("OnEvent", function(_, event, a1, a2)
  -- Quest log changed (objective done, quest taken / handed in): only the
  -- quest icons, a moment later (it comes in bursts).
  if event == "QUEST_LOG_UPDATE" then
    if On() then PSS:Soon("plates-quest", function() pcall(P.QuestIcons, P) end, 0.2) end
    return
  end
  if event == "ENCOUNTER_START" then
    PSS.inEncounter = true
    P.enc = {id = Plain(a1), name = Plain(a2), startT = GetTime and GetTime() or 0}
    pcall(P.PinBoss, P)
    if On() then pcall(Probe, "start") end
    PSS:Soon("plates-boss", function()
      pcall(P.PinBoss, P)
      if On() then pcall(Probe, "start+0.5") end
    end, 0.5)
  elseif event == "ENCOUNTER_END" then
    if On() then pcall(Probe, "end") end
    local old = P.enc.pin
    PSS.inEncounter = false
    P.enc = {}
    Restyle(old)
  elseif event == "PLAYER_REGEN_DISABLED" then
    if PSS.inEncounter then
      pcall(P.PinBoss, P)
      if On() then pcall(Probe, "combat") end
    end
  elseif event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT" then
    if On() then pcall(Probe, "engage") end
  elseif event == "PLAYER_ENTERING_WORLD" then
    -- (a /reload in the middle of a boss fight)
    local IE = C_InstanceEncounter
    PSS.inEncounter = IE and IE.IsEncounterInProgress and Plain(Call(IE.IsEncounterInProgress)) == true or false
    if not PSS.inEncounter then P.enc = {} end
    -- (the boss diagnostic of 3.7.225-3.7.227 is gone: its saved log too)
    if PetSkillScoutDB then PetSkillScoutDB.bossDiag = nil end
    if PSS.inEncounter and a2 == true then
      P.enc = {}
      PSS:Soon("plates-boss-reload", function() pcall(P.PinBoss, P) end, 1)
    elseif PSS.inEncounter then
      -- Back after dying while the fight goes on (no reload): no guess from
      -- the trash at the door.
      P.enc = {lost = true}
    end
  end
end)

-- The theme's bars off (after a load): the aura CVar back as it was.
local auraEv = CreateFrame("Frame")
pcall(auraEv.RegisterEvent, auraEv, "PLAYER_ENTERING_WORLD")
auraEv:SetScript("OnEvent", function()
  PSS:Soon("plates-auras", function() if not On() then pcall(P.AllMyAuras, P, false) end end, 3)
end)

local ev = CreateFrame("Frame")
for _, e in ipairs({"NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED", "UNIT_HEALTH",
    "UNIT_MAXHEALTH", "UNIT_FACTION", "UNIT_LEVEL", "UNIT_CLASSIFICATION_CHANGED"}) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, unit)
  if event == "PLAYER_TARGET_CHANGED" then
    if On() then P:TargetChanged() end
    if PSS.inEncounter and not P.enc.lost then pcall(P.PinBoss, P, true) end
    return
  end
  if type(unit) ~= "string" or not unit:find("^nameplate") then return end
  if event == "NAME_PLATE_UNIT_ADDED" then
    live[unit] = true
    if PSS.inEncounter and not P.enc.lost then
      PSS:Soon("plates-boss-added", function() pcall(P.PinBoss, P, true) end, 0.2)
    end
  end
  if event == "NAME_PLATE_UNIT_REMOVED" then
    live[unit] = nil
    local uf = unitOf[unit]
    if uf and ours[uf] then ours[uf]:Hide() end
    if uf and P.selUF == uf then P.selUF = nil end
    unitOf[unit] = nil
    -- The boss's plate went: no new guess in this fight (it would be an add).
    if P.enc.pin == unit then P.enc.pin, P.enc.lost = nil, true end
    return
  end
  if not On() then return end
  local plate = C_NamePlate and Call(C_NamePlate.GetNamePlateForUnit, unit, issecure and issecure() or false)
  local uf = plate and (plate.UnitFrame or plate)
  if not uf or (uf.IsForbidden and uf:IsForbidden()) then return end
  if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then pcall(P.SquareHealth, P, uf, unit)
  else pcall(P.SquareStyle, P, uf, unit) end
end)
