-- Copyright (c) 2025-2026 DarthRev1. All rights reserved. See LICENSE.txt.
-- Bright aura on objects you can use (the gear cursor), and above all on the
-- Corrupted Cat Figurine for Ta'shkal (secret cat, Mount Hyjal).
-- Addons cannot see world objects, but the game can pick the object in front
-- of you ("soft interact": the gear icon over it) and give it a nameplate,
-- which the game keeps on the object in the world. We switch that on (game
-- settings, old values saved and put back) and hang our aura on that plate:
--  * "Aura on usable objects" (off by default): always, every such object;
--  * Ta'shkal (on by default): only near the figurine, a big golden aura with
--    its name, a golden screen flash and a sound once; with the figurine in the
--    bags the same aura shows on the Lonely Lantern.
local PSS = PetSkillScout
local T = {}
PSS.Tashkal = T

T.ITEM = 276909
T.FIGURINE = {mapID = 2482, x = 47.0, y = 75.0}
T.LANTERN = {mapID = 2482, x = 26.5, y = 65.2}
T.RANGE = 350   -- yards from the spot: game's object picking on
T.NEAR = 45     -- yards: warning if the plate did not show it first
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
    if name == self:ItemName() or name == "Corrupted Cat Figurine" then return "fig", name end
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
  if self.near and yards <= self.NEAR and not self:HasFigurine() then self:Warn(self:ItemName()) end
  self:Update()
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
