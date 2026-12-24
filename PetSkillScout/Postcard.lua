-- Copyright (c) 2025-2026 DarthRev1. All rights reserved. See LICENSE.txt.
-- The Christmas postcard (user 2026-12-23): shown on one of December 25-30
-- (the computer's date), once per account and year - the first login in those
-- days; remembered in the account's saved data (the key holds only the year),
-- so an update of the addon does not show it again. Out of combat, a few
-- seconds after the login with the UI on screen. Esc or the close button hides it.
-- /pss postcard shows it any day and remembers nothing (a preview; not in the help).
local PSS = PetSkillScout
if not PSS then return end
local P = {}
PSS.Postcard = P
local TEX = "Interface\\AddOns\\PetSkillScout\\Textures\\postcard_xmas"
local W, H = 1882, 836   -- (the picture; on a 2048 x 1024 texture, 2048 x 910 at the top)

function P:Show()
  if InCombatLockdown and InCombatLockdown() then return false end
  local f = self.frame
  if not f then
    f = CreateFrame("Frame", "PetSkillScoutPostcard", UIParent)
    self.frame = f
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    -- (a soft shadow around the card)
    local sh = f:CreateTexture(nil, "BACKGROUND")
    sh:SetPoint("TOPLEFT", -10, 10); sh:SetPoint("BOTTOMRIGHT", 10, -10)
    sh:SetColorTexture(0, 0, 0, 0.55)
    -- (a thin gold edge)
    local edge = f:CreateTexture(nil, "BORDER")
    edge:SetPoint("TOPLEFT", -2, 2); edge:SetPoint("BOTTOMRIGHT", 2, -2)
    edge:SetColorTexture(0.85, 0.68, 0.30, 1)
    local pic = f:CreateTexture(nil, "ARTWORK")
    pic:SetAllPoints()
    pic:SetTexture(TEX)
    pic:SetTexCoord(0, 1, 0, 910 / 1024)
    f.pic = pic
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 4, 4)
    close:SetScript("OnClick", function() f:Hide() end)
    if UISpecialFrames then table.insert(UISpecialFrames, "PetSkillScoutPostcard") end
    -- (a quick fade-in)
    if f.CreateAnimationGroup then
      local ag = f:CreateAnimationGroup()
      local a = ag:CreateAnimation("Alpha"); a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.6); a:SetSmoothing("OUT")
      f.fade = ag
    end
  end
  -- (as wide as fits: 1100 px at most, 80 % of the screen; the picture's own proportions)
  local sw = UIParent and UIParent:GetWidth() or 1920
  if type(sw) ~= "number" or sw <= 0 then sw = 1920 end
  local w = math.min(1100, sw * 0.8)
  f:SetSize(w, w * H / W)
  f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  f:Show()
  if f.fade then f.fade:Play() end
  if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN then pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPEN) end
  return true
end

-- December 25-30 by the computer's clock (date("*t") - the player's own days, wherever they are).
function P:IsChristmas()
  local ok, t = pcall(date, "*t")
  local on = ok and type(t) == "table" and t.month == 12 and type(t.day) == "number" and t.day >= 25 and t.day <= 30
  return on and true or false, ok and type(t) == "table" and t.year or nil
end

local tries = 0
function P:Try()
  local xmas, year = self:IsChristmas()
  if not xmas or type(PetSkillScoutDB) ~= "table" then return end
  local key = "postcardXmas" .. tostring(year)
  if PetSkillScoutDB[key] then return end
  -- (the UI on screen: not during the intro cinematic or a loading screen; out of combat - the fight's end else)
  if (UIParent and UIParent.IsShown and not UIParent:IsShown()) or (InCombatLockdown and InCombatLockdown()) then
    tries = tries + 1
    if tries < 60 and C_Timer and C_Timer.After then C_Timer.After(5, function() P:Try() end) end
    return
  end
  if self:Show() then PetSkillScoutDB[key] = true end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_ENTERING_WORLD" then
    ev:UnregisterEvent("PLAYER_ENTERING_WORLD")
    if C_Timer and C_Timer.After then C_Timer.After(6, function() P:Try() end) end
  else
    P:Try()
  end
end)
