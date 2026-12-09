-- Copyright (c) 2025-2026 DarthRev1. All rights reserved. See LICENSE.txt.
local PSS = PetSkillScout
PSS.Map = {}

local function NormalizeCoord(v)
  if type(v) ~= "number" then return nil end
  if math.abs(v) > 1 then return v / 100 end
  return v
end

local function HasCoords(beast)
  return beast and beast.verifiedCoords and type(beast.x) == "number" and type(beast.y) == "number"
end

function PSS.Map:CanSetWaypoint(beast)
  -- Forever's client may expose these globals but reject calls; do not treat presence as support.
  return HasCoords(beast) and beast.mapID and C_Map and type(C_Map.SetUserWaypoint) == "function"
     and UiMapPoint and type(UiMapPoint.CreateFromCoordinates) == "function"
end

function PSS.Map:SetWaypoint(beast)
  if not self:CanSetWaypoint(beast) then return false end
  local nx, ny = NormalizeCoord(beast.x), NormalizeCoord(beast.y)
  if not nx or not ny then return false end
  local okPoint, point = pcall(UiMapPoint.CreateFromCoordinates, beast.mapID, nx, ny)
  if not okPoint or not point then return false end
  local ok = pcall(C_Map.SetUserWaypoint, point)
  if ok and C_SuperTrack and type(C_SuperTrack.SetSuperTrackedUserWaypoint) == "function" then
    pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
  end
  return ok
end

-- Opens the world map on the beast's zone. The selected beast's spawn points are
-- drawn while it stays selected; it is NOT added to the persistent "Track" list,
-- so the checkbox in the results only changes when the user ticks it.
-- Opening / closing game panels from addon code while the gamepad UI is on
-- taints its frame manager: the game then blocks
-- SetPreferredGamepadInteractTarget (ADDON_ACTION_FORBIDDEN) and can freeze.
-- With the gamepad UI on, the map is not touched: pins and the arrow are set
-- and the player opens the map himself.
function PSS:GamepadUI()
  return PSS.Gamepad and PSS.Gamepad.Enabled and PSS.Gamepad:Enabled() or false
end

-- Gamepad mode: opening the map from addon code is forbidden there (the
-- gamepad action bars call SetPreferredGamepadInteractTarget on a tainted
-- path). A secure button laid over our map button clicks the game's own
-- quest log / map micro button instead - your click, the game's code - and
-- our button's own click then runs on the open map (PostClick).
local clicker
-- The clicker anchored to one of our buttons makes our whole window protected
-- (a protected frame's anchors are): the window could then not be shown or
-- hidden in combat ("PetSkillScoutFrame:Show() blocked"). So it is let go -
-- hidden and anchored to the screen - as soon as it is not needed: the mouse
-- or the gamepad leaves the button, after the click, when the window closes,
-- and always when a fight starts (PLAYER_REGEN_DISABLED runs before the lock).
local function Release(b)
  b = b or clicker
  if not b or (InCombatLockdown and InCombatLockdown()) then return end
  b.owner = nil
  pcall(b.Hide, b)
  pcall(b.ClearAllPoints, b)
  pcall(b.SetPoint, b, "CENTER", UIParent, "BOTTOMLEFT", -200, -200)
end
PSS.ReleaseMapClicker = Release
local function GameMapButton()
  return _G.QuestLogMicroButton or _G.WorldMapMicroButton
end
local function Clicker()
  if clicker or not CreateFrame then return clicker end
  local ok, b = pcall(CreateFrame, "Button", "PetSkillScoutMapClicker", UIParent, "SecureActionButtonTemplate")
  if not ok or not b then return nil end
  clicker = b
  b:SetFrameStrata("TOOLTIP")
  b:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
  b:SetAttribute("type", "click")
  b:Hide()
  b:SetScript("OnEnter", function(self)
    local o = self.owner
    local f = o and o.GetScript and o:GetScript("OnEnter")
    if f then pcall(f, o) end
  end)
  b:SetScript("OnLeave", function(self)
    local o = self.owner
    local f = o and o.GetScript and o:GetScript("OnLeave")
    if f then pcall(f, o) end
    Release(self)
  end)
  b:SetScript("PostClick", function(self, button, down)
    if not PSS:ClickRan(down) then return end
    -- Done: it must not stay over the spot once our window steps aside.
    local o = self.owner
    Release(self)
    local f = o and o.GetScript and o:GetScript("OnClick")
    if not f then return end
    -- The map opens with the secure click; our button's work follows on it.
    if C_Timer and C_Timer.After then C_Timer.After(0, function() pcall(f, o, "LeftButton", false) end)
    else pcall(f, o, "LeftButton", false) end
  end)
  return b
end
PSS.MapClicker = Clicker
do
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "PLAYER_REGEN_DISABLED")
  f:SetScript("OnEvent", function() Release() end)
end
-- A button that opens the map: in gamepad mode the secure clicker covers it
-- while the mouse is over it (out of combat only).
function PSS:SecureMapButton(btn)
  if not (btn and btn.HookScript) or btn.pssMapSecure then return end
  btn.pssMapSecure = true
  btn:HookScript("OnEnter", function(self)
    if not PSS:GamepadUI() or (InCombatLockdown and InCombatLockdown()) then return end
    local c, target = Clicker(), GameMapButton()
    if not (c and target) then return end
    if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then return end
    c.owner = self
    c:SetAttribute("clickbutton", target)
    c:ClearAllPoints()
    c:SetAllPoints(self)
    c:Show()
  end)
  btn:HookScript("OnLeave", function(self)
    if clicker and clicker.owner == self and not (clicker.IsMouseOver and clicker:IsMouseOver()) then Release() end
  end)
  btn:HookScript("OnHide", function(self) if clicker and clicker.owner == self then Release() end end)
end

function PSS:OpenWorldMap(mapID)
  self.mapOpens = (self.mapOpens or 0) + 1
  if PSS:GamepadUI() then
    -- Opened by the secure clicker a moment ago: show the zone on it.
    local shown = WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown()
    if not shown then
      PSS:Print(PSS:L("mapOpenYourself"))
      return false
    end
    if mapID and type(WorldMapFrame.SetMapID) == "function" then pcall(WorldMapFrame.SetMapID, WorldMapFrame, mapID) end
  end
  if not WorldMapFrame then return false end
  if PSS:GamepadUI() then
    -- already open (secure click)
  elseif OpenWorldMap and mapID then pcall(OpenWorldMap, mapID)
  else
    if type(ShowUIPanel) == "function" then pcall(ShowUIPanel, WorldMapFrame)
    elseif WorldMapFrame.Show then pcall(WorldMapFrame.Show, WorldMapFrame) end
    if mapID and type(WorldMapFrame.SetMapID) == "function" then pcall(WorldMapFrame.SetMapID, WorldMapFrame, mapID) end
  end
  -- Our window is on the DIALOG strata, the world map lower (its border is
  -- HIGH, Blizzard_WorldMap.xml): opened from our window, the map was hidden
  -- under it. Our window steps aside and comes back when the map closes.
  local own = _G.PetSkillScoutFrame
  local locked = PSS.UI and PSS.UI.Locked and PSS.UI.Locked()
  if own and own.IsShown and own:IsShown() and not locked then
    own:Hide()
    PSS.hiddenForMap = true
    if not PSS.mapCloseHooked and WorldMapFrame.HookScript then
      PSS.mapCloseHooked = true
      WorldMapFrame:HookScript("OnHide", function()
        if not PSS.hiddenForMap then return end
        PSS.hiddenForMap = false
        local f = _G.PetSkillScoutFrame
        if not f then return end
        if PSS.UI and PSS.UI.Locked and PSS.UI.Locked() then
          PSS.UI.afterCombat = PSS.UI.afterCombat or "show"
        else
          f:Show()
          -- (a list worked out while the window was away is drawn now)
          if PSS.UI and PSS.UI.RefreshView then pcall(PSS.UI.RefreshView, PSS.UI) end
        end
      end)
    end
  end
  return true
end

-- The game's own map pin (user waypoint), the way the game sets one
-- (Blizzard_PlunderstormPrematchUI.lua): shown on the world map and the
-- minimap and tracked until you remove it yourself. x / y in percent.
function PSS:SetMapPin(mapID, x, y, label)
  if not (mapID and x and y and C_Map and C_Map.SetUserWaypoint and UiMapPoint) then return false end
  if C_Map.CanSetUserWaypointOnMap then
    local ok, can = pcall(C_Map.CanSetUserWaypointOnMap, mapID)
    if ok and can == false then return false end
  end
  local ok = pcall(function()
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x / 100, y / 100))
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
  end)
  if ok and label then PSS:Print(string.format(PSS:L("mapPinSet"), label)) end
  return ok
end

function PSS.Map:Show(beast)
  if not beast then return end
  PSS.selected = beast
  local hasCoords = HasCoords(beast) and beast.mapID

  PSS:OpenWorldMap(hasCoords and beast.mapID or nil)
  self:RefreshTrackedPins()
end

-- Shared world-map canvas helpers (also used by RareMap.lua).
-- Returns canvas, mapID, width, height, scale, or nil when the map is closed.
function PSS.Map:GetCanvasInfo()
  if not (WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown()) then return nil end
  local canvas
  if WorldMapFrame.GetCanvas then
    local ok, value = pcall(WorldMapFrame.GetCanvas, WorldMapFrame)
    if ok then canvas = value end
  end
  -- Older clients use WorldMapButton/DetailFrame instead of the map canvas API.
  if not canvas then canvas = _G.WorldMapButton or _G.WorldMapDetailFrame end
  if not canvas or not canvas.GetWidth then return nil end
  local mapID
  if type(WorldMapFrame.GetMapID) == "function" then
    local ok, value = pcall(WorldMapFrame.GetMapID, WorldMapFrame)
    if ok then mapID = value end
  end
  local width, height = canvas:GetWidth(), canvas:GetHeight()
  if not width or width <= 0 or not height or height <= 0 then return nil end
  -- The zoomable map scales its canvas; pins counter-scale to keep a fixed size.
  local scale = 1
  if type(WorldMapFrame.GetCanvasScale) == "function" then
    local ok, value = pcall(WorldMapFrame.GetCanvasScale, WorldMapFrame)
    if ok and type(value) == "number" and value > 0 then scale = value end
  end
  return canvas, mapID, width, height, scale
end

-- Pins are drawn one frame strata above the world map with a very high frame
-- level, so map overlays and other addons' pins (HandyNotes, Questie, Leatrix
-- Maps...) can never cover them. Tooltips and menus still stay on top.
local STRATA = {"BACKGROUND","LOW","MEDIUM","HIGH","DIALOG","FULLSCREEN","FULLSCREEN_DIALOG","TOOLTIP"}
function PSS.Map:RaisePin(frame, level)
  local mapStrata = WorldMapFrame and WorldMapFrame.GetFrameStrata and WorldMapFrame:GetFrameStrata() or "HIGH"
  local target = "DIALOG"
  for i, name in ipairs(STRATA) do
    if name == mapStrata then target = STRATA[math.min(i + 1, #STRATA - 1)] break end
  end
  frame:SetFrameStrata(target)
  frame:SetFrameLevel(level or 9000)
  if frame.Raise then frame:Raise() end
end

-- Places a pin at zone percentages x, y. Anchor offsets are measured in the
-- pin's own (counter-scaled) units, so they are divided by the pin scale.
function PSS.Map:Place(pin, canvas, x, y, width, height, scale)
  local k = 1 / math.max(0.2, math.min(5, scale or 1))
  pin:SetScale(k)
  pin:ClearAllPoints()
  pin:SetPoint("CENTER", canvas, "TOPLEFT", (x / 100) * width / k, -(y / 100) * height / k)
end

-- Persistent RareScanner-like pins drawn directly on the world-map canvas.
-- Pins use source spawn points and are shown only on the matching mapID.
local trackedPins, mapRefreshElapsed = {}, 0
local pinsShown = 0
local last = { mapID = false, width = 0, height = 0, scale = 0 }

local function HideTrackedPins()
  if pinsShown == 0 then return end
  for _, pin in ipairs(trackedPins) do pin:Hide() end
  pinsShown = 0
end

local function EnsureTrackedPin(index, canvas)
  local pin = trackedPins[index]
  if not pin then
    pin = CreateFrame("Button", nil, canvas)
    pin:SetSize(20, 20)
    pin.dot = pin:CreateTexture(nil, "ARTWORK")
    pin.dot:SetAllPoints(pin)
    pin.dot:SetTexture("Interface\\Icons\\Ability_Hunter_BeastTaming")
    if pin.dot.SetTexCoord then pin.dot:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    pin.label = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pin.label:SetPoint("LEFT", pin, "RIGHT", 4, 0)
    pin.label:SetTextColor(1, 0.9, 0.25, 1)
    if pin.label.SetFont then
      local font, size = GameFontNormalSmall:GetFont()
      pin.label:SetFont(font, size or 10, "OUTLINE")
    end
    pin.label:Hide()
    pin:SetScript("OnEnter", function(self)
      if self.label then self.label:Show() end
      if GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(PSS:Safe(self.beastName or "PetSkillScout"))
        if self.zone then GameTooltip:AddLine(PSS:Safe(self.zone), 0.7, 0.85, 1) end
        if self.ability then
          GameTooltip:AddLine(PSS:Safe(self.ability .. " " .. PSS:L("rank") .. " " .. tostring(self.rank or "?")), 0.4, 1, 0.5)
        end
        if self.px and self.py then GameTooltip:AddLine(PSS:Safe(string.format("%.1f, %.1f", self.px, self.py)), 1, 1, 1) end
        if self.beastID then GameTooltip:AddLine(PSS:Safe(PSS:L("untrackHint")), 0.6, 0.6, 0.6) end
        GameTooltip:Show()
      end
    end)
    -- Right click: stop tracking this beast (no need to find it in the addon).
    pin:RegisterForClicks("RightButtonUp")
    pin:SetScript("OnClick", function(self, button)
      if button ~= "RightButton" or not self.beastID then return end
      PSS:SetTracked(self.beastID, false)
      if PSS.selected and PSS.selected.id == self.beastID then PSS.selected = nil end
      if GameTooltip then GameTooltip:Hide() end
      self:Hide()
      if PSS.Minimap then PSS.Minimap:Refresh() end
      if PSS.UI and PSS.UI.Refresh then pcall(PSS.UI.Refresh, PSS.UI) end
      PSS:Print(string.format(PSS:L("untrackedPin"), self.beastName or "?"))
    end)
    pin:SetScript("OnLeave", function(self)
      if self.label then self.label:Hide() end
      if GameTooltip then GameTooltip:Hide() end
    end)
    trackedPins[index] = pin
  end
  if pin:GetParent() ~= canvas then pin:SetParent(canvas) end
  PSS.Map:RaisePin(pin, 9000)
  return pin
end

function PSS.Map:RefreshTrackedPins()
  self._trackedPinDirty = true
end

-- Beasts to draw: every tracked one plus the currently selected one.
local function PinSources(mapID)
  local list, seen = {}, {}
  local tracked = PetSkillScoutDB and PetSkillScoutDB.tracked or {}
  local selected = PSS.selected
  local function consider(beast, isSelected)
    if not beast or seen[beast.id] or not HasCoords(beast) then return end
    local legacyMatch = not mapID and isSelected
    if beast.mapID == mapID or legacyMatch then
      seen[beast.id] = true
      table.insert(list, beast)
    end
  end
  for _, beast in ipairs(PSS.Beasts or {}) do
    if tracked[beast.id] then consider(beast, selected and selected.id == beast.id) end
  end
  -- Beasts tracked from the Beasts tab are Atlas records ("atlas-<npc>").
  if PSS.Atlas and next(tracked) then
    PSS.Atlas:Build()
    for _, rec in ipairs(PSS.Atlas.list) do
      if tracked[rec.id] then consider(rec, selected and selected.id == rec.id) end
    end
  end
  -- The selected beast may be a rare-catalogue record that is not in PSS.Beasts.
  -- Rare pets have their own area overlay (RareMap.lua).
  if not (selected and selected.rare) then consider(selected, true) end
  return list
end

local function UpdateTrackedPins()
  local canvas, mapID, width, height, scale = PSS.Map:GetCanvasInfo()
  if not canvas then
    HideTrackedPins()
    last.mapID = false
    return
  end

  -- Only re-lay pins when something actually changed.
  local same = last.mapID == mapID and last.width == width and last.height == height and last.scale == scale
  local now = GetTime and GetTime() or 0
  if same and (not PSS.Map._trackedPinDirty or now - (last.at or 0) < 2) then return end
  last.at = now -- same map: dirty rebuilds at most every 2 s (quest/bag events ask many times a second)
  last.mapID, last.width, last.height, last.scale = mapID, width, height, scale

  local used = 0
  for _, beast in ipairs(PinSources(mapID)) do
    local points = beast.spawnPoints or {{beast.x, beast.y}}
    local abilityName = beast.ability and PSS:NameAbility(beast.ability) or nil
    for _, point in ipairs(points) do
      local x, y = tonumber(point[1]), tonumber(point[2])
      if x and y then
        if math.abs(x) <= 1 then x = x * 100 end
        if math.abs(y) <= 1 then y = y * 100 end
        used = used + 1
        local pin = EnsureTrackedPin(used, canvas)
        pin.beastName, pin.zone, pin.beastID = beast.name, beast.zone, beast.id
        pin.label:SetText(beast.name or "Pet")
        pin.ability, pin.rank = abilityName, beast.rank
        pin.px, pin.py = x, y
        PSS.Map:Place(pin, canvas, x, y, width, height, scale)
        pin:Show()
      end
    end
  end
  for i = used + 1, #trackedPins do trackedPins[i]:Hide() end
  pinsShown = used
  PSS.Map._trackedPinDirty = false
end

local pinDriver = CreateFrame("Frame")
PSS:OnlyWithWorldMap(pinDriver)
PSS.Map._driver = pinDriver
pinDriver:SetScript("OnUpdate", function(_, elapsed)
  mapRefreshElapsed = mapRefreshElapsed + (elapsed or 0)
  if mapRefreshElapsed < 0.25 then return end
  mapRefreshElapsed = 0
  local ok, err = pcall(UpdateTrackedPins)
  if not ok and PSS.Map then PSS.Map._lastPinError = tostring(err) end
end)
pinDriver.pssKey = "Map pins"
PSS:Every(pinDriver, 0.25)

-- Ping: a pulsing gold ring with a label at a point of the world map for a
-- few seconds (e.g. "show the quest giver"), so it is easy to spot.
local ping
local PING_TIME = 8
function PSS.Map:Ping(target)
  if not (target and target.mapID and target.points and target.points[1]) then return end
  if not ping then
    ping = CreateFrame("Frame", nil, UIParent)
    ping:SetSize(40, 40)
    ping:EnableMouse(false)
    ping.ring = ping:CreateTexture(nil, "OVERLAY")
    ping.ring:SetTexture("Interface\\Cooldown\\star4")
    ping.ring:SetBlendMode("ADD")
    ping.ring:SetPoint("CENTER")
    ping.dot = ping:CreateTexture(nil, "OVERLAY")
    ping.dot:SetTexture("Interface\\Minimap\\Ping\\ping5")
    ping.dot:SetBlendMode("ADD")
    ping.dot:SetPoint("CENTER")
    ping.dot:SetSize(26, 26)
    ping.mark = ping:CreateTexture(nil, "OVERLAY")
    ping.mark:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
    ping.mark:SetPoint("CENTER")
    ping.mark:SetSize(18, 18)
    ping.label = ping:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ping.label:SetPoint("BOTTOM", ping, "TOP", 0, 2)
    ping.label:SetTextColor(1, 0.85, 0.2)
    if ping.label.SetFont then
      local font, size = GameFontNormal:GetFont()
      ping.label:SetFont(font, (size or 12) + 1, "OUTLINE")
    end
    ping:SetScript("OnUpdate", function(self, elapsed)
      self.left = (self.left or 0) - (elapsed or 0)
      local canvas, mapID, width, height, scale = PSS.Map:GetCanvasInfo()
      if self.left <= 0 or not canvas then self:Hide(); return end
      if mapID ~= self.target.mapID then self:SetAlpha(0); return end
      if self:GetParent() ~= canvas then self:SetParent(canvas) end
      PSS.Map:RaisePin(self, 9800)
      local p = self.target.points[1]
      PSS.Map:Place(self, canvas, p[1], p[2], width, height, scale)
      -- Pulse: the ring grows and fades once per second; fades out at the end.
      local t = (GetTime and GetTime() or 0) % 1
      self.ring:SetSize(30 + 50 * t, 30 + 50 * t)
      self.ring:SetVertexColor(1, 0.82, 0.2, 1 - t)
      self:SetAlpha(math.min(1, self.left))
    end)
  end
  ping.target = target
  ping.left = PING_TIME
  ping.label:SetText(PSS:Safe(target.name or ""))
  ping:SetAlpha(0)
  ping:Show()
end
