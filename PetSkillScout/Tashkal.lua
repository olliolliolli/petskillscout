-- Copyright (c) 2025-2026 DarthRev1. All rights reserved. See LICENSE.txt.
-- Ta'shkal (secret cat, Mount Hyjal): the Corrupted Cat Figurine must not be
-- missed. The game gives addons no way to light up a model in the world, so
-- near the spot we put the game's own world beacon (user waypoint, drawn by
-- SuperTrackedFrame right over that point on screen) and make it a big pulsing
-- golden one with the name above it, plus a golden screen flash, a warning
-- line and a sound once per approach. With the figurine in the bags the beacon
-- moves to the Lonely Lantern. Our waypoint is cleared when you walk away; a
-- waypoint the player set himself is never replaced.
local PSS = PetSkillScout
local T = {}
PSS.Tashkal = T

T.ITEM = 276909
T.FIGURINE = {mapID = 2482, x = 47.0, y = 75.0}
T.LANTERN = {mapID = 2482, x = 26.5, y = 65.2}
T.RANGE = 350   -- yards: beacon on
T.NEAR = 45     -- yards: flash + warning + sound
local GOLD = {1, 0.82, 0.1}

function T:Enabled()
  return not (PetSkillScoutDB and PetSkillScoutDB.tashkalBeacon == false)
end

function T:HasFigurine()
  local count = C_Item and C_Item.GetItemCount and C_Item.GetItemCount(self.ITEM)
  if count == nil and GetItemCount then count = GetItemCount(self.ITEM) end
  return (tonumber(count) or 0) > 0
end

-- Where to go now: the figurine, or the lantern once it is in the bags.
function T:Goal()
  if self:HasFigurine() then return self.LANTERN, true end
  return self.FIGURINE, false
end

function T:ItemName()
  local n = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(self.ITEM)
  if not n and GetItemInfo then n = GetItemInfo(self.ITEM) end
  return n or "Corrupted Cat Figurine"
end

function T:Label(lantern)
  if lantern then return PSS:L("tashkalLantern") end
  return self:ItemName()
end

-- Is the game's user waypoint the one we set at this goal?
local function SameWaypoint(goal)
  if not (C_Map and C_Map.GetUserWaypoint) then return false end
  local ok, p = pcall(C_Map.GetUserWaypoint)
  if not ok or not p then return false end
  local px = p.position and p.position.x or p.x
  local py = p.position and p.position.y or p.y
  return p.uiMapID == goal.mapID and px and py
    and math.abs(px - goal.x / 100) < 0.002 and math.abs(py - goal.y / 100) < 0.002
end

local function HasWaypoint()
  if not (C_Map and C_Map.HasUserWaypoint) then return false end
  local ok, has = pcall(C_Map.HasUserWaypoint)
  return ok and has == true
end

function T:SetBeacon(goal)
  if not (C_Map and C_Map.SetUserWaypoint and UiMapPoint) then return false end
  local ok = pcall(function()
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(goal.mapID, goal.x / 100, goal.y / 100))
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
  end)
  if ok then self.ours = goal end
  return ok
end

function T:ClearBeacon()
  if self.ours and SameWaypoint(self.ours) and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
  self.ours = nil
  if self.glow then self.glow:Hide() end
end

-- Golden decoration over the game's world beacon (follows it every frame).
function T:Glow()
  if self.glow or not CreateFrame then return self.glow end
  local g = CreateFrame("Frame", "PetSkillScoutTashkalGlow", UIParent)
  g:SetSize(150, 150)
  g:SetFrameStrata("LOW")
  g:Hide()
  local function tex(file, size, layer)
    local t = g:CreateTexture(nil, layer or "OVERLAY")
    t:SetTexture(file)
    t:SetSize(size, size)
    t:SetPoint("CENTER")
    t:SetBlendMode("ADD")
    t:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
    return t
  end
  g.star = tex("Interface\\Cooldown\\star4", 150, "ARTWORK")
  g.ring = tex("Interface\\Buttons\\UI-ActionButton-Border", 120)
  g.ring2 = tex("Interface\\Buttons\\UI-ActionButton-Border", 90)
  g.label = g:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
  g.label:SetPoint("BOTTOM", g, "TOP", 0, -20)
  g.label:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
  g.label:SetShadowOffset(2, -2)
  local ag = g:CreateAnimationGroup()
  ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha")
  a:SetFromAlpha(1); a:SetToAlpha(0.35); a:SetDuration(0.6)
  local s = ag:CreateAnimation("Scale")
  if s.SetScaleFrom then s:SetScaleFrom(1, 1); s:SetScaleTo(1.25, 1.25) elseif s.SetScale then s:SetScale(1.25, 1.25) end
  s:SetDuration(0.6)
  g.anim = ag
  self.glow = g
  return g
end

function T:ShowGlow(label)
  local g = self:Glow()
  local nav = _G.SuperTrackedFrame
  if not (g and nav) then return end
  g:ClearAllPoints()
  g:SetPoint("CENTER", nav, "CENTER")
  g.label:SetText(label)
  g:Show()
  if g.anim and not (g.anim.IsPlaying and g.anim:IsPlaying()) then g.anim:Play() end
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

-- One check (every second): beacon on near the goal, off when away.
function T:Tick()
  if not self:Enabled() then if self.ours then self:ClearBeacon() end return end
  local goal, lantern = self:Goal()
  local yards = PSS.Nav and PSS.Nav.DistanceTo and PSS.Nav:DistanceTo(goal.mapID, goal.x, goal.y)
  if not yards or yards > self.RANGE then
    if self.ours then self:ClearBeacon() end
    self.warned = nil
    return
  end
  -- Goal changed (figurine picked up): our old beacon moves to the lantern.
  if self.ours and self.ours ~= goal then self:ClearBeacon(); self.warned = nil end
  if not self.ours and not HasWaypoint() then self:SetBeacon(goal) end
  local label = self:Label(lantern)
  if self.ours and SameWaypoint(goal) then self:ShowGlow(label)
  elseif self.glow then self.glow:Hide() end
  if yards <= self.NEAR and self.warned ~= goal then
    self.warned = goal
    self:Flash(label)
  end
end

-- Golden line in the figurine's tooltip.
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tt, data)
    if data and data.id == T.ITEM and tt and tt.AddLine then
      tt:AddLine(PSS:L("tashkalLantern"), GOLD[1], GOLD[2], GOLD[3], true)
    end
  end)
end

if C_Timer and C_Timer.NewTicker then
  T.ticker = C_Timer.NewTicker(1, function() pcall(T.Tick, T) end)
end
