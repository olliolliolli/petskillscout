-- Copyright (c) 2025-2026 DarthRev1. All rights reserved. See LICENSE.txt.
-- Bright aura on objects you can use (the gear cursor), and above all on the
-- Corrupted Cat Figurine for Ta'shkal (secret cat, Mount Hyjal).
-- Addons cannot see world objects, but the game can pick the object in front
-- of you ("soft interact": the gear icon over it) and give it a nameplate,
-- which the game keeps on the object in the world. We switch that on (game
-- settings, old values saved and put back) and hang our aura on that plate:
--  * "Aura on usable objects" (off by default): always, every such object;
--  * Ta'shkal (on by default): only near the figurine, a big golden aura with
--    its name, and a golden screen flash + sound once, only when the game has
--    really picked the figurine next to you; with the figurine in the
--    bags the same aura shows on the Lonely Lantern.
local PSS = PetSkillScout
local T = {}
PSS.Tashkal = T

T.ITEM = 276909
T.FIGURINE = {mapID = 2482, x = 47.0, y = 75.0}
T.LANTERN = {mapID = 2482, x = 26.5, y = 65.2}
-- Every known spot of the figurine (three pools of Felblood Scar).
T.SPOTS = {
  {43.2, 75.2}, {43.5, 75.0}, {44.5, 75.4},   -- west pool
  {47.6, 74.2}, {47.6, 77.1}, {48.2, 78.1},   -- east pool
  {44.0, 82.0}, {43.8, 83.3},                 -- south pool
}
T.RANGE = 500   -- yards from 47,75: covers every spot below
T.LANTERN_NAME = "Lonely Lantern"
local GOLD = {1, 0.82, 0.1}
local BRIGHT = {1, 0.95, 0.55}
-- The game's own settings for picking objects and showing them (same names as
-- Accessibility > Interact Key Icons and the gamepad setup use).
T.CVARS = {
  SoftTargetInteract = "3",          -- always, mouse and keyboard too
  SoftTargetInteractArc = "2",       -- either side, not only straight ahead
  SoftTargetInteractRange = "30",
  SoftTargetIconInteract = "1",      -- gear icon over the object
  SoftTargetIconGameObject = "1",
  SoftTargetLowPriorityIcons = "1",
  SoftTargetNameplateInteract = "1", -- a plate on the object: our aura sits on it
}

local function Plain(v)
  if PSS.IsSecret and PSS.IsSecret(v) then return nil end
  return v
end

function T:Enabled() return not (PetSkillScoutDB and PetSkillScoutDB.tashkalBeacon == false) end
function T:AllOn() return PetSkillScoutDB and PetSkillScoutDB.interactAura == true end

function T:HasFigurine()
  local count = C_Item and C_Item.GetItemCount and C_Item.GetItemCount(self.ITEM)
  if count == nil and GetItemCount then count = GetItemCount(self.ITEM) end
  return (tonumber(count) or 0) > 0
end

function T:Goal()
  if self:HasFigurine() then return self.LANTERN, true end
  return self.FIGURINE, false
end

function T:ItemName()
  local n = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(self.ITEM)
  if not n and GetItemInfo then n = GetItemInfo(self.ITEM) end
  return n or "Corrupted Cat Figurine"
end

-- Game settings: ours while wanted, the player's own put back after.
function T:ApplyCVars(on)
  local db = PetSkillScoutDB
  if not (db and GetCVar and SetCVar) then return end
  if on then
    if not db.interactSaved then
      local saved = {}
      for k in pairs(self.CVARS) do saved[k] = GetCVar(k) end
      db.interactSaved = saved
    end
    for k, v in pairs(self.CVARS) do
      if GetCVar(k) ~= v then pcall(SetCVar, k, v) end
    end
  elseif db.interactSaved then
    for k, v in pairs(db.interactSaved) do
      if v ~= nil and GetCVar(k) ~= v then pcall(SetCVar, k, v) end
    end
    db.interactSaved = nil
  end
  self.cvarsOn = on
end

-- The plate the game gave the object you can use now.
function T:SoftPlate()
  if not C_NamePlate then return nil end
  if C_NamePlate.GetNamePlateForUnit then
    local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, "softinteract")
    if ok and p then return p end
  end
  if C_NamePlate.GetNamePlates and UnitIsUnit then
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    for _, p in ipairs(ok and plates or {}) do
      local u = p.namePlateUnitToken or (p.UnitFrame and p.UnitFrame.unit)
      if u then
        local ok2, same = pcall(UnitIsUnit, u, "softinteract")
        if ok2 and Plain(same) == true then return p end
      end
    end
  end
end

-- What the object in front of you is for us: "fig", "lantern", "any" or nil.
function T:Kind()
  local ok, name = pcall(UnitName, "softinteract")
  name = ok and Plain(name) or nil
  if not name then return nil end
  if self:Enabled() then
    if name == self:ItemName() or name:lower():find("cat figurine", 1, true) then return "fig", name end
    if name == self.LANTERN_NAME and self:HasFigurine() then return "lantern", PSS:L("tashkalLantern") end
  end
  if self:AllOn() then return "any", name end
end

function T:Aura()
  if self.aura or not CreateFrame then return self.aura end
  local g = CreateFrame("Frame", "PetSkillScoutInteractAura", UIParent)
  g:SetSize(120, 120)
  g:Hide()
  local function tex(file, layer)
    local t = g:CreateTexture(nil, layer or "OVERLAY")
    t:SetTexture(file)
    t:SetPoint("CENTER")
    t:SetBlendMode("ADD")
    return t
  end
  g.star = tex("Interface\\Cooldown\\star4", "ARTWORK")
  g.ring = tex("Interface\\Buttons\\UI-ActionButton-Border")
  g.ring2 = tex("Interface\\Buttons\\UI-ActionButton-Border")
  g.label = g:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
  g.label:SetPoint("BOTTOM", g, "TOP", 0, -10)
  g.label:SetShadowOffset(2, -2)
  local ag = g:CreateAnimationGroup()
  ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha")
  a:SetFromAlpha(1); a:SetToAlpha(0.4); a:SetDuration(0.6)
  local s = ag:CreateAnimation("Scale")
  if s.SetScaleFrom then s:SetScaleFrom(1, 1); s:SetScaleTo(1.2, 1.2) elseif s.SetScale then s:SetScale(1.2, 1.2) end
  s:SetDuration(0.6)
  g.anim = ag
  self.aura = g
  return g
end

function T:ShowAura(plate, kind, label)
  local g = self:Aura()
  if not g then return end
  local big = kind ~= "any"
  local c = big and GOLD or BRIGHT
  local size = big and 220 or 110
  pcall(g.SetParent, g, plate)
  g:SetFrameStrata("LOW")
  g:ClearAllPoints()
  g:SetPoint("CENTER", plate, "BOTTOM", 0, 0)
  g:SetSize(size, size)
  g.star:SetSize(size, size)
  g.ring:SetSize(size * 0.8, size * 0.8)
  g.ring2:SetSize(size * 0.6, size * 0.6)
  for _, t in ipairs({g.star, g.ring, g.ring2}) do t:SetVertexColor(c[1], c[2], c[3], 1) end
  g.label:SetText(big and label or "")
  g.label:SetTextColor(c[1], c[2], c[3])
  g.kind = kind
  g:Show()
  if g.anim and not (g.anim.IsPlaying and g.anim:IsPlaying()) then g.anim:Play() end
end

function T:HideAura()
  if self.aura then self.aura:Hide(); self.aura.kind = nil; pcall(self.aura.SetParent, self.aura, UIParent) end
end

-- Golden flash round the screen edges, a warning line and a sound.
function T:Flash(label)
  if CreateFrame and not self.flash then
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetAllPoints(UIParent)
    f:SetFrameStrata("FULLSCREEN")
    f:EnableMouse(false)
    local t = f:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints()
    t:SetTexture("Interface\\FullScreenTextures\\LowHealth")
    t:SetBlendMode("ADD")
    t:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
    local ag = f:CreateAnimationGroup()
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(1); a:SetToAlpha(0); a:SetDuration(2.5)
    ag:SetScript("OnFinished", function() f:Hide() end)
    f.anim = ag
    f:Hide()
    self.flash = f
  end
  if self.flash then self.flash:Show(); self.flash.anim:Stop(); self.flash.anim:Play() end
  if RaidNotice_AddMessage and RaidWarningFrame then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, "|cffffd100" .. string.format(PSS:L("tashkalNear"), label) .. "|r",
      ChatTypeInfo and ChatTypeInfo.RAID_WARNING)
  end
  if PlaySound then pcall(PlaySound, 8959, "Master") end
end

function T:Warn(label)
  if self.warned then return end
  self.warned = true
  self:Flash(label)
end

-- Aura on the object in front of you (called on the game's events and each second).
function T:Update()
  local plate = (self.near or self:AllOn()) and self:SoftPlate()
  local kind, label
  if plate then kind, label = self:Kind() end
  if not kind then self:HideAura(); return end
  self:ShowAura(plate, kind, label)
  if kind == "fig" then self:Warn(label) end
end

-- Once a second: are we near the figurine / lantern; game settings to match.
function T:Tick()
  local yards
  if self:Enabled() then
    local goal = self:Goal()
    yards = PSS.Nav and PSS.Nav.DistanceTo and PSS.Nav:DistanceTo(goal.mapID, goal.x, goal.y)
  end
  self.near = yards ~= nil and yards <= self.RANGE
  if not self.near then self.warned = nil end
  local want = self.near or self:AllOn() or false
  if self.cvarsOn == nil then self.cvarsOn = PetSkillScoutDB and PetSkillScoutDB.interactSaved ~= nil or false end
  if want ~= self.cvarsOn or (want and not (PetSkillScoutDB and PetSkillScoutDB.interactSaved)) then self:ApplyCVars(want) end
  self:Update()
end

-- World map: a golden pin on every figurine spot and one on the lantern.
local mapPins = {}
local function PinTooltip(pin)
  if not GameTooltip then return end
  GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
  GameTooltip:AddLine(pin.title, GOLD[1], GOLD[2], GOLD[3])
  GameTooltip:AddLine(pin.sub, 1, 1, 1, true)
  GameTooltip:Show()
end

function T:MapPin(i, canvas)
  local pin = mapPins[i]
  if not pin then
    pin = CreateFrame("Frame", nil, canvas)
    pin.ring = pin:CreateTexture(nil, "BACKGROUND")
    pin.ring:SetPoint("TOPLEFT", -2, 2)
    pin.ring:SetPoint("BOTTOMRIGHT", 2, -2)
    pin.ring:SetTexture("Interface\Buttons\WHITE8X8")
    pin.ring:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetAllPoints(pin)
    pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    pin:EnableMouse(true)
    pin:SetScript("OnEnter", PinTooltip)
    pin:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    mapPins[i] = pin
  end
  if pin:GetParent() ~= canvas then pin:SetParent(canvas) end
  if PSS.Map.RaisePin then PSS.Map:RaisePin(pin, 9400) end
  return pin
end

function T:HideMapPins() for _, p in ipairs(mapPins) do p:Hide() end end

-- The pins for this map: {x, y, icon, title, sub} (nothing off Mount Hyjal).
function T:MapPoints(mapID)
  local out = {}
  if not self:Enabled() or mapID ~= self.FIGURINE.mapID then return out end
  local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(self.ITEM))
    or (GetItemIcon and GetItemIcon(self.ITEM)) or "Interface\Icons\Ability_Druid_CatForm"
  for _, p in ipairs(self.SPOTS) do
    out[#out + 1] = {p[1], p[2], icon, "1. " .. self:ItemName(), PSS:L("tashkalSpot")}
  end
  -- Step 2, like a quest turn-in: the "?" where the figurine is used.
  out[#out + 1] = {self.LANTERN.x, self.LANTERN.y, "Interface\Icons\Spell_Fire_Fire", "2. " .. self.LANTERN_NAME, PSS:L("tashkalUseHere"), "QuestTurnin"}
  return out
end

function T:UpdateMap()
  local canvas, mapID, width, height, scale = PSS.Map:GetCanvasInfo()
  if not canvas then self:HideMapPins(); return end
  local pts = self:MapPoints(mapID)
  for i, p in ipairs(pts) do
    local pin = self:MapPin(i, canvas)
    local atlas = p[6] and pin.icon.SetAtlas and pcall(pin.icon.SetAtlas, pin.icon, p[6])
    if atlas then
      pin.icon:SetTexCoord(0, 1, 0, 1)
      pin.ring:Hide()
      pin:SetSize(24, 24)
    else
      pin.icon:SetTexture(p[3])
      pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      pin.ring:Show()
      pin:SetSize(14, 14)
    end
    pin.step2 = p[6] ~= nil
    pin.title, pin.sub = p[4], p[5]
    PSS.Map:Place(pin, canvas, p[1], p[2], width, height, scale)
    pin:Show()
  end
  for i = #pts + 1, #mapPins do mapPins[i]:Hide() end
end

-- Minimap: the same spots (gold ring) and the lantern as a turn-in "?".
function T:MinimapCandidates(mapID)
  local out = {}
  for _, p in ipairs(self:MapPoints(mapID)) do
    local c = {label = p[4], sub = p[5], target = {name = p[4], mapID = mapID, points = {{p[1], p[2]}}}}
    if p[6] then
      c.obj, c.turnin = true, true
      c.icon = PSS.QuestPins and PSS.QuestPins.TURNIN_ICON or p[3]
    else
      c.icon, c.color = p[3], GOLD
    end
    out[#out + 1] = c
  end
  return out
end

if CreateFrame and PSS.Map and PSS.OnlyWithWorldMap then
  local driver = CreateFrame("Frame")
  PSS:OnlyWithWorldMap(driver)
  driver:SetScript("OnUpdate", function() pcall(T.UpdateMap, T) end)
  driver.pssKey = "TashkalMap"
  PSS:Every(driver, 0.5)
  T._driver = driver
end

-- /pss tashkal: what the game gives us right now.
function T:Debug()
  local goal, lantern = self:Goal()
  local yards = PSS.Nav and PSS.Nav:DistanceTo(goal.mapID, goal.x, goal.y)
  local pm, px, py = PSS.Nav and PSS.Nav:PlayerPos()
  local okN, soft = pcall(UnitName, "softinteract")
  local plate = self:SoftPlate()
  local cv = {}
  for k in pairs(self.CVARS) do cv[#cv + 1] = k:gsub("SoftTarget", "") .. "=" .. tostring(GetCVar and GetCVar(k)) end
  table.sort(cv)
  PSS:Print(string.format("Ta'shkal: on=%s all=%s map=%s %.1f %.1f goal=%s yd=%s near=%s",
    tostring(self:Enabled()), tostring(self:AllOn()), tostring(pm), (px or 0) * 100, (py or 0) * 100,
    lantern and "lantern" or "figurine", yards and string.format("%.0f", yards) or "nil", tostring(self.near)))
  PSS:Print("soft object: " .. tostring(okN and Plain(soft)) .. ", plate: " .. tostring(plate and (plate.GetName and plate:GetName() or "yes"))
    .. ", aura: " .. tostring(self.aura and self.aura:IsShown() and self.aura.kind))
  PSS:Print("game settings: " .. table.concat(cv, " "))
end

-- Golden line in the figurine's tooltip.
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tt, data)
    if data and data.id == T.ITEM and tt and tt.AddLine then
      tt:AddLine(PSS:L("tashkalLantern"), GOLD[1], GOLD[2], GOLD[3], true)
    end
  end)
end

if CreateFrame then
  local ev = CreateFrame("Frame")
  for _, e in ipairs({"PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED"}) do
    pcall(ev.RegisterEvent, ev, e)
  end
  ev:SetScript("OnEvent", function() pcall(T.Update, T) end)
end
if C_Timer and C_Timer.NewTicker then
  T.ticker = C_Timer.NewTicker(1, function() pcall(T.Tick, T) end)
end
