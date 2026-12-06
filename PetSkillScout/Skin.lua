-- Copyright (c) 2025-2026 DarthRev1. All rights reserved. See LICENSE.txt.
-- Game interface skin (optional, off by default), in the spirit of ElvUI:
-- the Blizzard art of windows, tooltips, chat, minimap, unit frames and
-- (separate toggle) action bars is faded out and replaced with flat panels
-- in the addon theme colours: dark fill, 1 px border, cropped icons, flat
-- status bars and a square minimap.
-- Safety: nothing is moved, resized or hidden with Hide(); Blizzard art only
-- gets alpha 0 and new textures are drawn behind. Secure frames (action
-- buttons, unit frames) are only touched out of combat. Every change is
-- remembered and undone when the toggle is turned off or the Classic theme
-- is picked, without /reload.
local PSS = PetSkillScout
PSS.Skin = {}
local S = PSS.Skin

local FLAT = "Interface\\Buttons\\WHITE8X8"
local MINIMAP_MASK = "Textures\\MinimapMask"

-- UI replacement addons that skin everything themselves.
local FULL_UI = {"ElvUI", "Tukui", "KkthnxUI", "NDui", "GW2_UI", "SpartanUI", "SuperVillain", "LUI", "RealUI"}
local BAR_UI = {"Bartender4", "Dominos"}

local hidden = setmetatable({}, {__mode = "k"})   -- region -> original alpha
local hookedAlpha = setmetatable({}, {__mode = "k"})
local hookedShow = setmetatable({}, {__mode = "k"})
local backdrops = setmetatable({}, {__mode = "k"}) -- frame -> {bg, t, b, l, r, kind}
local crops = setmetatable({}, {__mode = "k"})     -- icon texture -> true
local bars = setmetatable({}, {__mode = "k"})      -- statusbar -> original texture
local busy = false
local col = {}
S.active, S.bars = false, false

local function Loaded(name)
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  if not f then return false end
  local ok, r = pcall(f, name)
  return ok and r and true or false
end

function S:Conflict(list)
  for _, n in ipairs(list or FULL_UI) do if Loaded(n) then return n end end
end

-- Field that is a widget table (missing keys and methods are ignored).
local function F(t, k)
  local v = type(t) == "table" and t[k]
  return type(v) == "table" and v or nil
end

local function Theme() return PSS.UI and PSS.UI.ThemeKey and PSS.UI.ThemeKey() or "journal" end

function S:Wanted()
  local db = PetSkillScoutDB
  if PSS.RevUILoaded and PSS:RevUILoaded() then return false end
  return db and db.skinGame == true and Theme() ~= "blizzard" and not self:Conflict() and true or false
end

function S:BarsWanted()
  return self:Wanted() and PetSkillScoutDB.skinBars ~= false and not self:Conflict(BAR_UI) and true or false
end

local function InCombat() return InCombatLockdown and InCombatLockdown() end

local function Protected(f)
  if not (f and f.IsProtected) then return false end
  local ok, p = pcall(f.IsProtected, f)
  return ok and p and true or false
end

local function Mix(a, b, t) return {a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t} end

local function UpdateColours()
  local p = PSS.UI and PSS.UI.Palette and PSS.UI:Palette()
  if not p then return end
  col.window = {p.background[1], p.background[2], p.background[3], 0.94}
  col.inset = {p.surface[1], p.surface[2], p.surface[3], 0.92}
  col.tip = {p.deep[1], p.deep[2], p.deep[3], 0.95}
  col.chat = {p.deep[1], p.deep[2], p.deep[3], 0.55}
  col.panel = {p.deep[1], p.deep[2], p.deep[3], 0.80}
  col.input = {p.surfaceAlt[1], p.surfaceAlt[2], p.surfaceAlt[3], 0.40}
  col.button = {p.surfaceAlt[1], p.surfaceAlt[2], p.surfaceAlt[3], 0.95}
  col.slot = {0, 0, 0, 0.75}
  local edge = Mix(p.border, p.gold, 0.35)
  col.edge = {edge[1], edge[2], edge[3], 1}
  col.accent = {p.gold[1], p.gold[2], p.gold[3], 1}
end
S.colours = col
S.UpdateColours = UpdateColours

-- Fading Blizzard art --------------------------------------------------------
-- Blizzard fades some pieces back in (chat tabs, button art); any alpha set
-- while the skin is on is turned back to 0.
local function OnAlpha(region, a)
  if busy or not S.active or hidden[region] == nil then return end
  if a ~= 0 then busy = true; pcall(region.SetAlpha, region, 0); busy = false end
end

local function Fade(region)
  if type(region) ~= "table" or not region.SetAlpha then return end
  if hidden[region] == nil then
    local a = 1
    if region.GetAlpha then
      local ok, v = pcall(region.GetAlpha, region)
      if ok and type(v) == "number" and not (PSS.IsSecret and PSS.IsSecret(v)) then a = v end
    end
    hidden[region] = a
  end
  if not hookedAlpha[region] and hooksecurefunc then
    hookedAlpha[region] = true
    pcall(PSS.HookSecure, region, "SetAlpha", OnAlpha)
  end
  busy = true; pcall(region.SetAlpha, region, 0); busy = false
end
S.Fade = Fade

local function Unfade()
  busy = true
  for region, a in pairs(hidden) do pcall(region.SetAlpha, region, a) end
  busy = false
  for region in pairs(hidden) do hidden[region] = nil end
end

local function IsTexture(r)
  return type(r) == "table" and r.GetObjectType and r:GetObjectType() == "Texture" or false
end

local function Regions(frame)
  if not (frame and frame.GetRegions) then return {} end
  local out = {pcall(frame.GetRegions, frame)}
  if not table.remove(out, 1) then return {} end
  return out
end

local function Children(frame)
  if not (frame and frame.GetChildren) then return {} end
  local out = {pcall(frame.GetChildren, frame)}
  if not table.remove(out, 1) then return {} end
  return out
end

local function Layer(tex)
  if not tex.GetDrawLayer then return nil end
  local ok, l = pcall(tex.GetDrawLayer, tex)
  return ok and l or nil
end

local function Size(r)
  local ok, w, h = pcall(function() return r:GetWidth(), r:GetHeight() end)
  if ok and type(w) == "number" and type(h) == "number" then return w, h end
  return 0, 0
end

-- Flat panels -------------------------------------------------------------
local function NewTex(frame, layer, sub)
  local t = frame:CreateTexture(nil, layer, nil, sub)
  if t.SetColorTexture then t:SetColorTexture(1, 1, 1, 1) else t:SetTexture(FLAT) end
  return t
end

-- inset = {left, top, right, bottom} offsets from the frame edges (classic
-- art has transparent margins); kind = colour key of the fill.
function S:Backdrop(frame, kind, inset, edgeLayer)
  if type(frame) ~= "table" or not frame.CreateTexture then return end
  local bd = backdrops[frame]
  if not bd then
    bd = {bg = NewTex(frame, "BACKGROUND", -8)}
    local el = edgeLayer or "BORDER"
    bd.t, bd.b, bd.l, bd.r = NewTex(frame, el, 7), NewTex(frame, el, 7), NewTex(frame, el, 7), NewTex(frame, el, 7)
    backdrops[frame] = bd
  end
  bd.kind = kind or "window"
  local L, T, R, B = 0, 0, 0, 0
  if inset then L, T, R, B = inset[1], inset[2], inset[3], inset[4] end
  bd.bg:ClearAllPoints()
  bd.bg:SetPoint("TOPLEFT", frame, "TOPLEFT", L, T)
  bd.bg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", R, B)
  local bg = bd.bg
  bd.t:ClearAllPoints(); bd.t:SetPoint("TOPLEFT", bg, "TOPLEFT"); bd.t:SetPoint("TOPRIGHT", bg, "TOPRIGHT"); bd.t:SetHeight(1)
  bd.b:ClearAllPoints(); bd.b:SetPoint("BOTTOMLEFT", bg, "BOTTOMLEFT"); bd.b:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT"); bd.b:SetHeight(1)
  bd.l:ClearAllPoints(); bd.l:SetPoint("TOPLEFT", bg, "TOPLEFT"); bd.l:SetPoint("BOTTOMLEFT", bg, "BOTTOMLEFT"); bd.l:SetWidth(1)
  bd.r:ClearAllPoints(); bd.r:SetPoint("TOPRIGHT", bg, "TOPRIGHT"); bd.r:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT"); bd.r:SetWidth(1)
  local c, e = col[bd.kind] or col.window, col.edge
  bd.bg:SetVertexColor(c[1], c[2], c[3], c[4])
  for _, k in ipairs({"t", "b", "l", "r"}) do bd[k]:SetVertexColor(e[1], e[2], e[3], e[4]); bd[k]:Show() end
  bd.bg:Show()
  return bd
end

local function HideBackdrops()
  for _, bd in pairs(backdrops) do
    for _, k in ipairs({"bg", "t", "b", "l", "r"}) do pcall(bd[k].Hide, bd[k]) end
  end
end

-- Icon crop (removes the stock icon border, ElvUI style).
local function Crop(icon)
  if not IsTexture(icon) or not icon.SetTexCoord then return end
  crops[icon] = true
  pcall(icon.SetTexCoord, icon, 0.08, 0.92, 0.08, 0.92)
end

local function Uncrop()
  for icon in pairs(crops) do pcall(icon.SetTexCoord, icon, 0, 1, 0, 1); crops[icon] = nil end
end

-- Flat status bar texture.
local function FlatBar(bar)
  if type(bar) ~= "table" or not bar.SetStatusBarTexture then return end
  if bars[bar] == nil then
    local old = false
    local ok, tex = pcall(bar.GetStatusBarTexture, bar)
    if ok and type(tex) == "table" and tex.GetTexture then
      local ok2, file = pcall(tex.GetTexture, tex)
      if ok2 and file then old = file end
    end
    bars[bar] = old
  end
  pcall(bar.SetStatusBarTexture, bar, FLAT)
end

local function UnflatBars()
  for bar, old in pairs(bars) do
    if old then pcall(bar.SetStatusBarTexture, bar, old) end
    bars[bar] = nil
  end
end

-- Windows --------------------------------------------------------------------
local function G(name) local v = _G[name]; return type(v) == "table" and v or nil end

-- Icons stay; portraits are faded like the rest of the art (ElvUI look).
-- Textures the game draws content into (not decoration): the flight map is
-- drawn into the window's inset background (SetTaxiMap(self.InsetBg),
-- TaxiFrame.lua). Never faded.
local CONTENT = {TaxiFrame = {"InsetBg"}}
-- Map windows: the map is a canvas of child frames; only the frame's own art
-- is themed, nothing inside.
local MAPS = {WorldMapFrame = true, FlightMapFrame = true}
S.CONTENT, S.MAPS = CONTENT, MAPS
local function SkipSet(frame)
  local s = {}
  local fname = frame.GetName and frame:GetName()
  for _, k in ipairs(CONTENT[fname] or {}) do
    if type(F(frame, k)) == "table" then s[F(frame, k)] = true end
  end
  for _, k in ipairs({"icon", "Icon", "IconTexture"}) do
    if type(F(frame, k)) == "table" then s[F(frame, k)] = true end
  end
  local name = frame.GetName and frame:GetName()
  if type(name) == "string" and type(_G[name .. "Icon"]) == "table" then s[_G[name .. "Icon"]] = true end
  for _, k in ipairs({"portrait", "Portrait", "PortraitFrame", "PortraitContainer"}) do
    if type(F(frame, k)) == "table" then Fade(F(frame, k)) end
  end
  if type(name) == "string" then
    for _, k in ipairs({"Portrait", "PortraitFrame"}) do
      if type(_G[name .. k]) == "table" then Fade(_G[name .. k]) end
    end
  end
  return s
end

-- Classic 384x512 panels draw their art with transparent margins.
local CLASSIC_INSETS = {
  default = {11, -12, -32, 76},
  ContainerFrame = {8, -4, -4, 2},
  WorldMapFrame = {0, 0, 0, 0},
  LootFrame = {12, -12, -66, 6},
  GameMenuFrame = {0, 0, 0, 0},
  StaticPopup = {0, 0, 0, 0},
}

local function InsetFor(frame, name)
  if F(frame, "NineSlice") then return {0, 0, 0, 0} end
  if type(name) == "string" then
    for prefix, v in pairs(CLASSIC_INSETS) do
      if prefix ~= "default" and name:sub(1, #prefix) == prefix then return v end
    end
  end
  local w, h = Size(frame)
  if w >= 330 and w <= 400 and h >= 420 then return CLASSIC_INSETS.default end
  return {0, 0, 0, 0}
end

-- Buttons made of Left/Middle/Right art (UIPanelButtonTemplate and tabs).
local function SkinTextButton(b)
  if type(b) ~= "table" then return end
  local name = b.GetName and b:GetName()
  local found = false
  for _, k in ipairs({"Left", "Middle", "Right", "Center", "LeftDisabled", "MiddleDisabled", "RightDisabled",
    "LeftActive", "MiddleActive", "RightActive", "LeftHighlight", "MiddleHighlight", "RightHighlight"}) do
    local r = F(b, k) or (name and _G[name .. k])
    if r then Fade(r); found = true end
  end
  -- Newer buttons (game menu, 12.x panels): one atlas per state, no
  -- Left/Middle/Right pieces ("128-RedButton-..."): a text button too.
  if not found and type(b.GetNormalTexture) == "function" and (b.GetFontString and b:GetFontString()) then
    local ok, t = pcall(b.GetNormalTexture, b)
    if ok and IsTexture(t) then
      local okA, atlas = pcall(t.GetAtlas, t)
      local okF, file = pcall(t.GetTexture, t)
      local nm = ((okA and type(atlas) == "string") and atlas or "") .. " " .. ((okF and type(file) == "string") and file or "")
      if nm:lower():find("button", 1, true) then found = true end
    end
  end
  if not found then return end
  -- The red glow on hover: a flat light square instead.
  if type(b.GetHighlightTexture) == "function" then
    local ok, hl = pcall(b.GetHighlightTexture, b)
    if ok and IsTexture(hl) then
      pcall(hl.SetTexture, hl, FLAT)
      pcall(hl.SetVertexColor, hl, 1, 1, 1, 0.12)
      pcall(hl.ClearAllPoints, hl); pcall(hl.SetAllPoints, hl, b)
    end
  end
  for _, get in ipairs({"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture"}) do
    if type(b[get]) == "function" then
      local ok, t = pcall(b[get], b)
      if ok and IsTexture(t) then Fade(t) end
    end
  end
  S:Backdrop(b, "button", {1, -1, -1, 1})
end

local function SkinInset(f)
  if type(f) ~= "table" then return end
  if F(f, "NineSlice") then Fade(F(f, "NineSlice")) end
  for _, k in ipairs({"Bg", "Background"}) do if F(f, k) then Fade(F(f, k)) end end
  S:Backdrop(f, "inset")
end

local function WalkChildren(frame, depth)
  if depth > 4 then return end
  for _, c in ipairs(Children(frame)) do
    local t = c.GetObjectType and c:GetObjectType()
    if t == "Button" then
      SkinTextButton(c)
    elseif t == "Frame" then
      local name = c.GetName and c:GetName()
      if c.NineSlice or (type(name) == "string" and name:find("Inset$")) then SkinInset(c) end
    end
    WalkChildren(c, depth + 1)
  end
end

-- Classic art inside windows (item slots, name plates under items, money
-- boxes, old input borders, parchment pages): found by its file or atlas at
-- any depth, faded; slots and inputs get the theme's own square instead.
-- Found by tools/revui/uisim.lua (every Forever window from the game's XML).
local INNER_ART = {"ui-emptyslot", "ui-questitemnameframe", "ui-merchant-labelslots", "common\\moneyframe",
  "ui-moneyframe-border", "common-input-border", "ui-classtrainer-horizontalbar", "ui-mailframebg",
  "ui-questlog-empty", "tabardframeouterframe", "tabardframecustomizationframe", "dressingroom-sideframe",
  "bluemenu-goldborder", "ui-character-skills-barborder", "ui-achievement-rightddlinset", "spellbook-skilllinetab",
  "ui-guildbankframe-slots", "ui-guildbankframe-emblemborder", "ui-goldborder", "ui-itemsocketingframe-_tile",
  "ui-merchant-botframe", "ui-achievement-statscomparisonbackground", "calendarbackground",
  "guildframe\\guildframe"}
local function InnerArtKind(r)
  local okA, atlas = pcall(r.GetAtlas, r)
  local okT, file = pcall(r.GetTexture, r)
  local n = (((okA and type(atlas) == "string") and atlas or "") .. " " .. ((okT and type(file) == "string") and file or "")):lower()
  for _, k in ipairs(INNER_ART) do
    if n:find(k, 1, true) then return k end
  end
end
local function InnerArt(frame, depth)
  if depth > 5 or type(frame) ~= "table" then return end
  for _, r in ipairs(Regions(frame)) do
    if IsTexture(r) then
      local k = InnerArtKind(r)
      if k then
        Fade(r)
        if k == "ui-emptyslot" then S:Backdrop(frame, "slot")
        elseif k == "common-input-border" then S:Backdrop(frame, "input") end
      end
    end
  end
  for _, c in ipairs(Children(frame)) do InnerArt(c, depth + 1) end
end
S.InnerArt = InnerArt
-- Once per window, again only when it got new child frames (lists filled in).
local innerDone = setmetatable({}, {__mode = "k"})
local function InnerArtOnce(frame)
  local okN, n = pcall(frame.GetNumChildren, frame)
  n = okN and n or 0
  if innerDone[frame] == n then return end
  innerDone[frame] = n
  InnerArt(frame, 1)
end
function S.ResetInnerArt() for f in pairs(innerDone) do innerDone[f] = nil end end

function S:Window(frame)
  if type(frame) ~= "table" or not frame.GetRegions then return end
  if InCombat() and Protected(frame) then return end
  local name = frame.GetName and frame:GetName()
  local skip = SkipSet(frame)
  if F(frame, "NineSlice") then Fade(F(frame, "NineSlice")) end
  if F(frame, "Border") and F(frame, "Border") ~= frame then Fade(F(frame, "Border")) end
  for _, k in ipairs({"Bg", "Background", "TitleBg", "TopTileStreaks", "BackgroundTexture"}) do
    if F(frame, k) and not skip[F(frame, k)] then Fade(F(frame, k)) end
  end
  for _, r in ipairs(Regions(frame)) do
    if IsTexture(r) and not skip[r] then
      local layer = Layer(r)
      if layer == "BACKGROUND" or layer == "BORDER" then Fade(r)
      elseif layer == "ARTWORK" then
        local w, h = Size(r)
        if w >= 96 and h >= 48 then Fade(r) end
      end
    end
  end
  if F(frame, "Inset") then SkinInset(F(frame, "Inset")) end
  if not MAPS[name] then WalkChildren(frame, 1); InnerArtOnce(frame) end
  if type(name) == "string" then
    for i = 1, 8 do SkinTextButton(_G[name .. "Tab" .. i]) end
  end
  S:Backdrop(frame, "window", InsetFor(frame, name))
end

local WINDOWS = {
  "CharacterFrame", "SpellBookFrame", "PlayerSpellsFrame", "PlayerTalentFrame", "TalentFrame",
  "ContainerFrameCombinedBags", "BankFrame", "MerchantFrame", "MailFrame", "OpenMailFrame",
  "QuestFrame", "QuestLogFrame", "QuestLogDetailFrame", "GossipFrame", "FriendsFrame",
  "WorldMapFrame", "PVEFrame", "LFGParentFrame", "TradeFrame", "PetStableFrame",
  "ClassTrainerFrame", "CraftFrame", "TradeSkillFrame", "ProfessionsFrame", "AuctionHouseFrame", "AuctionFrame",
  "GuildFrame", "CommunitiesFrame", "InspectFrame", "DressUpFrame", "GameMenuFrame", "LootFrame",
  "CollectionsJournal", "EncounterJournal", "AchievementFrame", "MacroFrame", "HelpFrame", "BattlefieldFrame",
  "PVPFrame", "ItemTextFrame", "TabardFrame", "GuildRegistrarFrame", "PetitionFrame",
  "ReadyCheckFrame", "RaidParentFrame", "ChannelFrame", "AddonList", "SettingsPanel", "TimeManagerFrame",
  -- Forever windows the theme did not cover yet (tools/revui/uisim.lua).
  "CalendarFrame", "ChatConfigFrame", "TokenFrame", "CurrencyTransferMenu", "DeathRecapFrame", "TaxiFrame",
  "FlightMapFrame", "ProfessionsBookFrame", "ItemSocketingFrame", "QuestLogPopupDetailFrame", "GuildControlUI",
  "CommunitiesGuildLogFrame", "CommunitiesGuildNewsFiltersFrame", "CommunitiesGuildTextEditFrame",
  "PVPMatchResults", "PVPMatchScoreboard", "StackSplitFrame", "ColorPickerFrame", "GuildBankFrame",
  "BlackMarketFrame", "ClickBindingFrame", "PlayerChoiceFrame", "ItemInteractionFrame", "ItemUpgradeFrame",
}
local TOOLTIPS = {"GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "EmbeddedItemTooltip",
  "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2", "WorldMapTooltip", "FriendsTooltip"}

local function HookShow(frame, fn)
  if type(frame) ~= "table" or hookedShow[frame] or not frame.HookScript then return end
  hookedShow[frame] = true
  pcall(PSS.HookScript, frame, "OnShow", function(f) if S.active then pcall(fn, f) end end)
end

-- Quest window pages keep their own parchment (textures of the panels and
-- their scroll frames, not of the window): faded too, so the light text the
-- theme uses stays readable. Only the panels' own textures: reward icons live
-- in buttons and are not touched.
local QUEST_PAGES = {"QuestFrameDetailPanel", "QuestFrameProgressPanel", "QuestFrameRewardPanel",
  "QuestFrameGreetingPanel", "QuestDetailScrollFrame", "QuestProgressScrollFrame", "QuestRewardScrollFrame",
  "QuestGreetingScrollFrame", "QuestDetailScrollChildFrame", "QuestRewardScrollChildFrame",
  "QuestProgressScrollChildFrame", "GossipFrameGreetingPanel", "QuestLogDetailScrollFrame"}
local function QuestPages()
  for _, n in ipairs(QUEST_PAGES) do
    local f = G(n)
    if f then
      for _, k in ipairs({"Bg", "Background", "MaterialTopLeft", "MaterialTopRight", "MaterialBotLeft", "MaterialBotRight", "SealMaterialBG"}) do
        if F(f, k) then Fade(F(f, k)) end
      end
      for _, r in ipairs(Regions(f)) do
        if IsTexture(r) then
          local layer = Layer(r)
          if layer == "BACKGROUND" or layer == "BORDER" then Fade(r) end
        end
      end
    end
  end
end
-- Fallback: any parchment texture deeper in the quest windows (by its atlas
-- or file name), whatever the panel is called on this client.
local PARCH = {"parchment", "questbg", "questbackground", "questdetail", "material"}
local function IsParchment(r)
  local okA, atlas = pcall(r.GetAtlas, r)
  local okT, file = pcall(r.GetTexture, r)
  local name = ((okA and type(atlas) == "string") and atlas or "") .. " " .. ((okT and type(file) == "string") and file or "")
  name = name:lower()
  for _, k in ipairs(PARCH) do if name:find(k, 1, true) then return true end end
  return false
end
local function WalkParchment(f, depth)
  if depth > 6 or type(f) ~= "table" then return end
  for _, r in ipairs(Regions(f)) do
    if IsTexture(r) and IsParchment(r) then Fade(r) end
  end
  for _, c in ipairs(Children(f)) do
    -- Buttons hold reward and item icons: never faded.
    local okT, t = pcall(c.GetObjectType, c)
    if not (okT and (t == "Button" or t == "CheckButton" or t == "ItemButton")) then WalkParchment(c, depth + 1) end
  end
end
local function QuestPagesAll()
  QuestPages()
  for _, n in ipairs({"QuestFrame", "GossipFrame", "QuestLogFrame", "QuestLogDetailFrame"}) do
    local f = G(n)
    if f then WalkParchment(f, 0) end
  end
end
S.QuestPages = QuestPagesAll

-- Books, letters and plaques (ItemTextFrame): the parchment and the stone /
-- marble page art go, the text turns light like the quest pages. The game
-- sets the text colour again for every page (by material), so after each.
local function ItemTextPage()
  local f = G("ItemTextFrame")
  if not f then return end
  WalkParchment(f, 0)
  for _, n in ipairs({"ItemTextFrameBg", "ItemTextScrollFrame", "ItemTextMaterialTopLeft", "ItemTextMaterialTopRight",
      "ItemTextMaterialBotLeft", "ItemTextMaterialBotRight", "ItemTextFramePageBg"}) do
    local t = G(n)
    if t then
      if IsTexture(t) then Fade(t) else
        for _, r in ipairs(Regions(t)) do if IsTexture(r) then Fade(r) end end
      end
    end
  end
  -- (The page art is named: ItemTextFramePageBg "QuestBG-Parchment" and the
  -- four ItemTextMaterial pieces, see /pss book. No size-based fading: it
  -- also took the theme's own window backdrop.)
  local txt = G("ItemTextPageText")
  if txt and txt.SetTextColor then
    for _, tag in ipairs({"P", "H1", "H2", "H3"}) do
      pcall(txt.SetTextColor, txt, tag, tag == "P" and 0.92 or 1, tag == "P" and 0.9 or 0.82, tag == "P" and 0.85 or 0.4)
    end
  end
end
S.ItemTextPage = ItemTextPage

local function WindowNow(f)
  S:Window(f)
  local n = f.GetName and f:GetName()
  if n == "QuestFrame" or n == "GossipFrame" or n == "QuestLogFrame" or n == "QuestLogDetailFrame" then pcall(QuestPagesAll) end
  if n == "ItemTextFrame" then
    pcall(ItemTextPage)
    -- Again once the window is laid out (sizes are known then).
    if C_Timer then C_Timer.After(0.05, function() pcall(ItemTextPage) end); C_Timer.After(0.3, function() pcall(ItemTextPage) end) end
  end
end


-- Character window: square item slots, flat stat headers, plain model backdrop.
local CHAR_SLOTS = {"Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist",
  "Hands", "Waist", "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1",
  "MainHand", "SecondaryHand", "Ranged", "Ammo"}
local function CharacterPanel()
  for _, n in ipairs(CHAR_SLOTS) do
    local b = G("Character" .. n .. "Slot")
    if b then
      Fade(G("Character" .. n .. "SlotFrame"))
      if b.GetNormalTexture then Fade(b:GetNormalTexture()) end
      for _, r in ipairs(Regions(b)) do
        if IsTexture(r) and Layer(r) == "BACKGROUND" then Fade(r) end
      end
      local icon = rawget(b, "icon") or rawget(b, "Icon") or G("Character" .. n .. "SlotIconTexture")
      if IsTexture(icon) then
        pcall(icon.SetTexCoord, icon, 0.08, 0.92, 0.08, 0.92)
        pcall(icon.ClearAllPoints, icon)
        pcall(icon.SetPoint, icon, "TOPLEFT", b, "TOPLEFT", 1, -1)
        pcall(icon.SetPoint, icon, "BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
      end
      S:Backdrop(b, "slot")
    end
  end
  -- Art of the Forever character window (Blizzard UI source, branch
  -- "forever", Camelot/PaperDollFrame.xml and CharacterFrame.xml): every
  -- UI-Character-Info-* atlas (gear slot rings, stat titles, stone and line
  -- backgrounds), inside-frame borders, the rock strip and race backdrop.
  local KEEP = {["ui-character-info-gearslot-arrow"] = true, ["ui-character-info-icon-tick"] = true,
    ["ui-character-info-icon-add"] = true}
  local function art(r)
    local okA, atlas = pcall(r.GetAtlas, r)
    atlas = okA and type(atlas) == "string" and atlas:lower() or ""
    if KEEP[atlas] then return false end
    if atlas:find("^ui%-character%-info%-") or atlas == "common-insideframe" or atlas == "common-framedivider"
      or atlas:find("innertoptile") then return true end
    local okT, tex = pcall(r.GetTexture, r)
    tex = okT and type(tex) == "string" and tex:lower() or ""
    return tex:find("ui%-background%-rock") ~= nil
  end
  local acc = col.accent or {0.86, 0.7, 0.35, 1}
  local function line(f, key, layer)
    local t = rawget(f, key)
    if not t then t = f:CreateTexture(nil, layer or "ARTWORK"); f[key] = t end
    t:SetColorTexture(1, 1, 1, 1)
    return t
  end
  -- Stat section titles: accent text between two accent rules, a faint band.
  local function Category(f)
    local title, bg = rawget(f, "Title"), rawget(f, "Background")
    if not (IsTexture(bg) and type(title) == "table" and title.SetTextColor) then return end
    local okA, atlas = pcall(bg.GetAtlas, bg)
    if not (okA and atlas == "UI-Character-Info-Title") then return end
    pcall(title.SetTextColor, title, acc[1], acc[2], acc[3])
    local band = line(f, "pssBand", "BACKGROUND")
    band:SetVertexColor(acc[1], acc[2], acc[3], 0.08)
    band:ClearAllPoints(); band:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -8); band:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 8)
    local l, r = line(f, "pssRuleL"), line(f, "pssRuleR")
    for _, t in ipairs({l, r}) do t:SetVertexColor(acc[1], acc[2], acc[3], 0.7); t:SetHeight(1) end
    l:ClearAllPoints(); l:SetPoint("LEFT", f, "LEFT", 8, 0); l:SetPoint("RIGHT", title, "LEFT", -8, 0)
    r:ClearAllPoints(); r:SetPoint("LEFT", title, "RIGHT", 8, 0); r:SetPoint("RIGHT", f, "RIGHT", -8, 0)
  end
  -- Stat rows: a faint hairline under each.
  local function Row(f)
    local bg = rawget(f, "Background")
    if not (IsTexture(bg) and rawget(f, "Value")) then return end
    local okA, atlas = pcall(bg.GetAtlas, bg)
    if not (okA and type(atlas) == "string" and atlas:find("^UI%-Character%-Info%-Line")) then return end
    local h = line(f, "pssHair", "BACKGROUND")
    h:SetVertexColor(1, 1, 1, 0.06); h:SetHeight(1)
    h:ClearAllPoints(); h:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 6, 0); h:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 0)
  end
  local function walk(f, depth)
    if type(f) ~= "table" or depth > 10 then return end
    pcall(Category, f); pcall(Row, f)
    for _, r in ipairs(Regions(f)) do
      if IsTexture(r) and art(r) then Fade(r) end
    end
    for _, c in ipairs(Children(f)) do walk(c, depth + 1) end
  end
  walk(G("CharacterFrame"), 0)
  for _, n in ipairs({"CharacterModelFrameBackgroundTopLeft", "CharacterModelFrameBackgroundTopRight",
    "CharacterModelFrameBackgroundBotLeft", "CharacterModelFrameBackgroundBotRight"}) do Fade(G(n)) end
  local ms = G("CharacterModelScene")
  if ms and rawget(ms, "BackgroundOverlay") then Fade(ms.BackgroundOverlay) end
  for _, n in ipairs({"CharacterFrameInset", "CharacterFrameInsetRight"}) do
    if G(n) then SkinInset(G(n)) end
  end
  for _, n in ipairs({"CharacterFrameInset", "CharacterFrameInsetRight"}) do
    if G(n) then S:Backdrop(G(n), "inset") end
  end
  -- Model backdrop corners.
  for _, n in ipairs({"PaperDollInnerBorderTopLeft", "PaperDollInnerBorderTopRight", "PaperDollInnerBorderBottomLeft",
    "PaperDollInnerBorderBottomRight", "PaperDollInnerBorderLeft", "PaperDollInnerBorderRight", "PaperDollInnerBorderTop",
    "PaperDollInnerBorderBottom", "PaperDollInnerBorderBottom2", "PaperDollFrameBg"}) do Fade(G(n)) end
  for i = 1, 4 do
    local t = G("PaperDollSidebarTab" .. i)
    if t then
      for _, r in ipairs(Regions(t)) do
        if IsTexture(r) and r ~= rawget(t, "Icon") and Layer(r) ~= "HIGHLIGHT" then Fade(r) end
      end
      S:Backdrop(t, "button")
    end
  end
end

S.CharacterPanel = function() return CharacterPanel() end

-- Forever progress bars (ColoredProgressBarTemplate, Blizzard_SharedXML/
-- Camelot/ProgressBars): reputation, skills, pet experience. Rounded by the
-- "common-stat-bar-Mask" mask and the "common-stat-bar-BG" track; made square:
-- mask off, track hidden, a theme edge around the fill area.
local squared = setmetatable({}, {__mode = "k"})
local function SquareColoredBar(bar)
  if type(bar) ~= "table" or not S.active then return end
  local fill, mask, area = rawget(bar, "Fill"), rawget(bar, "Mask"), rawget(bar, "FillArea")
  if not (IsTexture(fill) and area) then return end
  if mask and not squared[bar] then pcall(fill.RemoveMaskTexture, fill, mask) end
  squared[bar] = true
  for _, r in ipairs(Regions(bar)) do
    if IsTexture(r) and r ~= fill then
      local okA, atlas = pcall(r.GetAtlas, r)
      if okA and atlas == "common-stat-bar-BG" then Fade(r) end
    end
  end
  local okH, fh = pcall(fill.GetHeight, fill)
  local okB, bh = pcall(bar.GetHeight, bar)
  local pad = (okH and okB and type(fh) == "number" and type(bh) == "number" and bh > fh) and math.floor((bh - fh) / 2) or 7
  S:Backdrop(bar, "slot", {5, -(pad - 1), -5, pad - 1})
end
S.SquareColoredBar = SquareColoredBar
local function SquareAllColoredBars(root, depth)
  if type(root) ~= "table" or depth > 12 then return end
  if rawget(root, "Fill") and rawget(root, "FillArea") then pcall(SquareColoredBar, root) end
  -- Rounded list headers ("common-button-list-collapseExpand": reputation groups).
  for _, r in ipairs(Regions(root)) do
    if IsTexture(r) then
      local okA, atlas = pcall(r.GetAtlas, r)
      if okA and atlas == "common-button-list-collapseExpand" then
        Fade(r)
        S:Backdrop(root, "button")
      end
    end
  end
  for _, c in ipairs(Children(root)) do SquareAllColoredBars(c, depth + 1) end
end
local function HookColoredBars()
  if S.coloredHooked then return end
  local m = _G.ColoredProgressBarMixin
  if type(m) == "table" and m.SetFillPercent then
    S.coloredHooked = true
    pcall(PSS.HookSecure, m, "SetFillPercent", function(bar) if not squared[bar] then pcall(SquareColoredBar, bar) end end)
  end
  local h = _G.ReputationHeaderMixin
  if type(h) == "table" and h.Initialize and not S.repHeadHooked then
    S.repHeadHooked = true
    pcall(PSS.HookSecure, h, "Initialize", function(btn) pcall(SquareAllColoredBars, btn, 10) end)
  end
end

-- Spellbook (Blizzard_PlayerSpells, Forever: Camelot/SpellBook + SpellBook/):
-- parchment pages, divider, round icon frames -> theme. Names from the
-- Forever UI source: BookBGLeft/Right/Halved, TopBar, Bookmark,
-- BookCornerFlipbook; header Border ("spellbook-divider") and Backplate;
-- item Backplate, Button.Border / BorderShadow / IconMask.
-- Spellbook art is driven by alpha animations (page turns), which bypass
-- the SetAlpha hook: also zero the vertex alpha, animations do not touch it.
local tinted = setmetatable({}, {__mode = "k"})   -- textures whose vertex colour we changed
S.tinted = tinted
local function Gone(t)
  if not IsTexture(t) then return end
  Fade(t)
  tinted[t] = true
  pcall(t.SetVertexColor, t, 1, 1, 1, 0)
end
local function SpellBookItem(item)
  if not (S.active and type(item) == "table") then return end
  local b = rawget(item, "Button")
  if type(b) ~= "table" then return end
  for _, k in ipairs({"Border", "BorderShadow", "TrainableShadow", "BorderSheen"}) do
    local t = rawget(b, k)
    if IsTexture(t) then Gone(t) end
  end
  if IsTexture(rawget(item, "Backplate")) then Gone(item.Backplate) end
  local icon, mask = rawget(b, "Icon"), rawget(b, "IconMask")
  if IsTexture(icon) then
    if mask then pcall(icon.RemoveMaskTexture, icon, mask) end
    pcall(icon.SetTexCoord, icon, 0.08, 0.92, 0.08, 0.92)
  end
  S:Backdrop(b, "slot", {-1, 1, 1, -1}, "OVERLAY")
  local name = rawget(rawget(item, "TextContainer") or {}, "Name")
  if name and name.SetTextColor then pcall(name.SetTextColor, name, 0.95, 0.93, 0.88) end
  -- Divider under each spell for readability.
  local hl = rawget(item, "pssHair")
  if not hl then hl = item:CreateTexture(nil, "BACKGROUND"); item.pssHair = hl end
  hl:SetColorTexture(1, 1, 1, 0.07); hl:SetHeight(1)
  hl:ClearAllPoints(); hl:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -8); hl:SetPoint("RIGHT", item, "RIGHT", -10, 0)
  -- "Passive" / "Racial" are drawn in a dark parchment font: make them readable.
  local sub = rawget(rawget(item, "TextContainer") or {}, "SubName")
  if sub and sub.SetTextColor then pcall(sub.SetTextColor, sub, 0.72, 0.70, 0.64) end
  local req = rawget(rawget(item, "TextContainer") or {}, "RequiredLevel")
  if req and req.SetTextColor then pcall(req.SetTextColor, req, 0.72, 0.70, 0.64) end
end
local function SpellBookHeader(h)
  if not (S.active and type(h) == "table") then return end
  if IsTexture(rawget(h, "Border")) then Gone(h.Border) end
  if IsTexture(rawget(h, "Backplate")) then Gone(h.Backplate) end
  local acc = col.accent or {0.86, 0.7, 0.35, 1}
  local t = rawget(h, "Text")
  if t and t.SetTextColor then pcall(t.SetTextColor, t, acc[1], acc[2], acc[3]) end
  local rule = rawget(h, "pssRule")
  if not rule then rule = h:CreateTexture(nil, "ARTWORK"); h.pssRule = rule end
  rule:SetColorTexture(acc[1], acc[2], acc[3], 0.6); rule:SetHeight(1)
  rule:ClearAllPoints(); rule:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 4); rule:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -10, 4)
end
local function SpellBookFrameArt()
  local psf = G("PlayerSpellsFrame")
  local sb = psf and rawget(psf, "SpellBookFrame")
  if not sb then return end
  S:Backdrop(sb, "inset")
  local psv = rawget(sb, "PagedSpellsFrame")
  local v1, v2 = psv and rawget(psv, "View1"), psv and rawget(psv, "View2")
  if v1 and v2 and v2:IsShown() then
    local d = rawget(sb, "pssMid")
    if not d then d = sb:CreateTexture(nil, "ARTWORK"); sb.pssMid = d end
    local acc = col.accent or {0.86, 0.7, 0.35, 1}
    d:SetColorTexture(acc[1], acc[2], acc[3], 0.35); d:SetWidth(1)
    d:ClearAllPoints(); d:SetPoint("TOP", sb, "TOP", 0, -50); d:SetPoint("BOTTOM", sb, "BOTTOM", 0, 50); d:Show()
  elseif rawget(sb, "pssMid") then sb.pssMid:Hide() end
  for _, k in ipairs({"TopBar", "BookBGHalved", "BookBGLeft", "BookBGRight", "BookCornerFlipbook", "Bookmark"}) do
    if IsTexture(rawget(sb, k)) then Gone(sb[k]) end
  end
  local function walk(f, d)
    if type(f) ~= "table" or d > 8 then return end
    if rawget(f, "Button") and rawget(f, "TextContainer") then pcall(SpellBookItem, f) end
    if rawget(f, "Text") and IsTexture(rawget(f, "Border")) and IsTexture(rawget(f, "Backplate")) then pcall(SpellBookHeader, f) end
    for _, c in ipairs(Children(f)) do walk(c, d + 1) end
  end
  walk(sb, 0)
  local pc = rawget(rawget(sb, "PagedSpellsFrame") or {}, "PagingControls")
  local pt = pc and rawget(pc, "PageText")
  if pt and pt.SetTextColor then pcall(pt.SetTextColor, pt, 0.85, 0.83, 0.78) end
end

-- Talents (Forever: Blizzard_PlayerSpells/Camelot/ClassTalents/
-- Blizzard_ClassTalentsFrame.xml/.lua): painted class art, inner frame and
-- dividers -> theme panel; tree headers (MainRing, TextBackground, Divider)
-- -> accent title with a rule; theme dividers between the three trees
-- (trees centred at x 140 + 400*i from BackgroundBorder TOPLEFT).
local function TalentHeader(h)
  if not (S.active and type(h) == "table") then return end
  for _, k in ipairs({"MainRing", "TextBackground", "Divider"}) do Gone(rawget(h, k)) end
  local acc = col.accent or {0.86, 0.7, 0.35, 1}
  local icon = rawget(h, "Icon")
  if IsTexture(icon) and icon.GetMaskTexture then
    for i = 1, 3 do
      local ok, m = pcall(icon.GetMaskTexture, icon, i)
      if ok and m then pcall(icon.RemoveMaskTexture, icon, m) end
    end
    pcall(icon.SetTexCoord, icon, 0.08, 0.92, 0.08, 0.92)
    local edge = rawget(h, "pssEdge")
    if not edge then edge = CreateFrame("Frame", nil, h); h.pssEdge = edge end
    edge:ClearAllPoints(); edge:SetPoint("TOPLEFT", icon, -1, 1); edge:SetPoint("BOTTOMRIGHT", icon, 1, -1)
    S:Backdrop(edge, "slot", nil, "OVERLAY")
  end
  local n = rawget(h, "Name")
  if n and n.SetTextColor then pcall(n.SetTextColor, n, acc[1], acc[2], acc[3]) end
  local t = rawget(h, "Text")
  if t and t.SetTextColor then
    pcall(t.SetTextColor, t, 1, 1, 1)
    -- Points spent: a small badge below the icon instead of over it.
    if IsTexture(icon) then
      pcall(t.ClearAllPoints, t)
      pcall(t.SetPoint, t, "TOP", icon, "BOTTOM", 0, -3)
    end
  end
end
local function TalentsArt()
  local psf = G("PlayerSpellsFrame")
  local tf = psf and rawget(psf, "TalentsFrame")
  if not tf then return end
  for _, k in ipairs({"Background", "Clouds1", "Clouds2", "AirParticlesClose", "AirParticlesFar", "BackgroundBorder",
    "DividerHorizontalLeft", "DividerHorizontalRight", "DividerVerticalLeft", "DividerVerticalRight"}) do Gone(rawget(tf, k)) end
  -- The game's own spec art (one painting per tree, set per class by the
  -- game) stays as the backdrop, dimmed so the talents read well on it.
  local art = rawget(tf, "ClassBackground")
  if IsTexture(art) then
    if hidden[art] ~= nil then hidden[art] = nil; pcall(art.SetAlpha, art, 1) end
    tinted[art] = true
    pcall(art.SetVertexColor, art, 0.75, 0.75, 0.75, 1)
  end
  local cd = rawget(tf, "ClassCurrencyDisplay")
  if cd then Gone(rawget(cd, "Border")) end
  for _, h in ipairs(rawget(tf, "treeHeaders") or {}) do pcall(TalentHeader, h) end
  local art = rawget(tf, "ClassBackground")
  S:Backdrop(tf, "inset")
  local acc = col.accent or {0.86, 0.7, 0.35, 1}
  tf.pssDiv = tf.pssDiv or {}
  local function L(k) local x = tf.pssDiv[k]; if not x then x = tf:CreateTexture(nil, "ARTWORK"); tf.pssDiv[k] = x end; return x end
  -- Vertical dividers on the borders of the three paintings (the spec art is
  -- one texture split in equal thirds).
  local okW, w = pcall(art and art.GetWidth or function() end, art)
  if art and okW and type(w) == "number" and w > 0 then
    for i = 1, 2 do
      local v = L("v" .. i)
      v:SetColorTexture(acc[1], acc[2], acc[3], 0.35); v:SetWidth(1)
      v:ClearAllPoints()
      v:SetPoint("TOP", art, "TOPLEFT", w * i / 3, -60)
      v:SetPoint("BOTTOM", art, "BOTTOMLEFT", w * i / 3, 20)
      v:Show()
    end
  end
  -- A rule under each tree header, centred on the header itself.
  for i, h in ipairs(rawget(tf, "treeHeaders") or {}) do
    local r = L("h" .. i)
    r:SetColorTexture(acc[1], acc[2], acc[3], 0.6); r:SetHeight(1)
    r:ClearAllPoints()
    -- Span this tree's third of the painting (the header frame itself is
    -- not centred on the tree: its icon and name hang off to one side).
    local okL, al = pcall(art.GetLeft, art)
    local okC, hx = pcall(h.GetCenter, h)
    local okS1, s1 = pcall(art.GetEffectiveScale, art)
    local okS2, s2 = pcall(h.GetEffectiveScale, h)
    if okW and type(w) == "number" and w > 0 and okL and type(al) == "number" and okC and type(hx) == "number"
      and okS1 and okS2 and s1 and s2 and s2 > 0 then
      local k = s1 / s2
      local x1 = (al + w * (i - 1) / 3 + 24) * k - hx
      local x2 = (al + w * i / 3 - 24) * k - hx
      r:SetPoint("LEFT", h, "CENTER", x1, -36); r:SetPoint("RIGHT", h, "CENTER", x2, -36)
    else
      r:SetPoint("LEFT", h, "CENTER", -150, -36); r:SetPoint("RIGHT", h, "CENTER", 150, -36)
    end
    r:Show()
  end
  for i = #(rawget(tf, "treeHeaders") or {}) + 1, 4 do if tf.pssDiv["h" .. i] then tf.pssDiv["h" .. i]:Hide() end end
end
local function HookSpellBook()
  -- Theme passes (after loading screens) clear everything first: redo the
  -- spellbook and talents art each pass, not only on the first hook.
  if S.spellBookHooked then pcall(SpellBookFrameArt); pcall(TalentsArt); return true end
  local im, hm = _G.SpellBookItemMixin, _G.SpellBookHeaderMixin
  if type(im) ~= "table" or not G("PlayerSpellsFrame") then return false end
  S.spellBookHooked = true
  pcall(WindowNow, G("PlayerSpellsFrame"))
  HookShow(G("PlayerSpellsFrame"), WindowNow)
  pcall(PSS.HookSecure, im, "UpdateVisuals", function(it) pcall(SpellBookItem, it) end)
  pcall(PSS.HookSecure, im, "ApplyBorderArt", function(it) pcall(SpellBookItem, it) end)
  if type(hm) == "table" then pcall(PSS.HookSecure, hm, "Init", function(h) pcall(SpellBookHeader, h) end) end
  HookShow(rawget(G("PlayerSpellsFrame"), "SpellBookFrame") or G("PlayerSpellsFrame"), function()
    pcall(SpellBookFrameArt)
    if C_Timer then C_Timer.After(0.1, function() pcall(SpellBookFrameArt) end) end
  end)
  local thm = _G.ClassTalentTreeHeaderMixin
  if type(thm) == "table" and thm.Setup then pcall(PSS.HookSecure, thm, "Setup", function(h)
    pcall(TalentHeader, h)
    if C_Timer then C_Timer.After(0, function() if S.active then pcall(TalentsArt) end end) end
  end) end
  local tf = rawget(G("PlayerSpellsFrame"), "TalentsFrame")
  if tf then
    HookShow(tf, function() pcall(TalentsArt) end)
    pcall(TalentsArt)
  end
  pcall(SpellBookFrameArt)
  return true
end

-- Loot window cards (Blizzard_UIPanels_Game/Mainline/LootFrame.xml): each
-- row in LootFrame.ScrollBox has the game's card art (NameFrame
-- "looting_itemcard_bg", BorderFrame "looting_itemcard_stroke_normal"). The
-- cards are made as the list fills, so the list's Update is hooked once and
-- every card shown is themed; the theme refresh calls this again.
local function SkinLootCard(e)
  if type(e) ~= "table" then return end
  for _, k in ipairs({"NameFrame", "BorderFrame"}) do
    local t = rawget(e, k)
    if IsTexture(t) then Fade(t) end
  end
  S:Backdrop(e, "panel", {0, 0, 0, 0})
  local tx = rawget(e, "Text")
  if type(tx) == "table" and tx.SetFont then pcall(tx.SetFont, tx, "Interface/AddOns/PetSkillScout/Fonts/NotoSans-Regular.ttf", 12, "") end
end
local function SkinLoot()
  local lf = G("LootFrame")
  local box = lf and rawget(lf, "ScrollBox")
  if not (box and box.ForEachFrame) then return end
  if not S.lootHooked and box.Update then
    S.lootHooked = true
    PSS.HookSecure(box, "Update", function(b) if S.active then pcall(b.ForEachFrame, b, SkinLootCard) end end)
  end
  pcall(box.ForEachFrame, box, SkinLootCard)
end

-- The game's damage meter (Blizzard_DamageMeter: DamageMeter.xml,
-- DamageMeterSessionWindow.xml, DamageMeterEntry.xml). Each window
-- ("DamageMeterSessionWindow<n>", made in DamageMeter:SetupSessionWindow) has
-- a Header texture ("ui-damagemeters-header-bar") and a ScrollBox of entries;
-- an entry has StatusBar (bar "UI-HUD-CoolDownManager-Bar", shadow
-- BackgroundRegions) and the Name / Value texts. The bar colour stays the
-- game's (class colours). Entries are pooled: the list's Update is hooked.
local DM_FONT = "Interface/AddOns/PetSkillScout/Fonts/NotoSans-Regular.ttf"
local function SkinMeterEntry(e)
  if type(e) ~= "table" or not S.active then return end
  local bar = rawget(e, "StatusBar")
  if type(bar) == "table" and bar.SetStatusBarTexture then
    if not bar.pssFlat then
      bar.pssFlat = true
      local tex = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
      local r, g, b = 1, 1, 1
      if tex and tex.GetVertexColor then r, g, b = tex:GetVertexColor() end
      pcall(bar.SetStatusBarTexture, bar, FLAT)
      tex = bar:GetStatusBarTexture()
      if tex and r then pcall(tex.SetVertexColor, tex, r, g, b) end
    end
    for _, k in ipairs({"Background", "BackgroundEdge"}) do
      local t = rawget(bar, k)
      if IsTexture(t) then Fade(t) end
    end
    S:Backdrop(bar, "panel")
    for _, k in ipairs({"Name", "Value"}) do
      local fs = rawget(bar, k)
      if type(fs) == "table" and fs.SetFont then
        local _, size = fs:GetFont()
        pcall(fs.SetFont, fs, DM_FONT, size or 12, "OUTLINE")
      end
    end
  end
end
local function SkinMeterWindow(w)
  if type(w) ~= "table" or not S.active then return end
  local h = rawget(w, "Header")
  if IsTexture(h) then
    Fade(h)
    if not w.pssHeader then
      w.pssHeader = CreateFrame("Frame", nil, w)
      w.pssHeader:SetFrameLevel(math.max(0, (w:GetFrameLevel() or 1) - 1))
      w.pssHeader:SetAllPoints(h)
      w.pssHeader.line = w.pssHeader:CreateTexture(nil, "ARTWORK")
      w.pssHeader.line:SetTexture(FLAT); w.pssHeader.line:SetHeight(1)
      w.pssHeader.line:SetPoint("BOTTOMLEFT"); w.pssHeader.line:SetPoint("BOTTOMRIGHT")
    end
    S:Backdrop(w.pssHeader, "panel")
    local acc = col.accent or {0.86, 0.7, 0.35, 1}
    w.pssHeader.line:SetVertexColor(acc[1], acc[2], acc[3], 0.8)
  end
  for _, k in ipairs({"SessionTimer"}) do
    local fs = rawget(w, k)
    if type(fs) == "table" and fs.SetFont then pcall(fs.SetFont, fs, DM_FONT, 12, "") end
  end
  local box = rawget(w, "ScrollBox")
  if not box then
    local mc = rawget(w, "MinimizeContainer")
    box = mc and rawget(mc, "ScrollBox")
  end
  if box and box.ForEachFrame then
    if not box.pssHooked and box.Update then
      box.pssHooked = true
      PSS.HookSecure(box, "Update", function(b) if S.active then pcall(b.ForEachFrame, b, SkinMeterEntry) end end)
    end
    pcall(box.ForEachFrame, box, SkinMeterEntry)
  end
  local lp = rawget(w, "LocalPlayerEntry")
  if not lp then local mc = rawget(w, "MinimizeContainer"); lp = mc and rawget(mc, "LocalPlayerEntry") end
  if lp then SkinMeterEntry(lp) end
end
local function SkinMeter()
  local dm = G("DamageMeter")
  if not dm then return end
  if not S.meterHooked and dm.SetupSessionWindow then
    S.meterHooked = true
    PSS.HookSecure(dm, "SetupSessionWindow", function() if S.active then pcall(SkinMeter) end end)
  end
  for i = 1, 10 do
    local w = G("DamageMeterSessionWindow" .. i)
    if w then pcall(SkinMeterWindow, w) end
  end
end

-- The game's swing timers (Blizzard_SwingTimer, Forever only): bar art
-- (ui-swingtimerbar-background / -frame), the pip and the shadow under the
-- label faded; a flat bar on our dark slot with a thin edge, our font.
-- Theme off: the game's look comes back (InitializeBarPresentation, anchors).
local SWING = {{"SwingTimerMainHandFrame", "accent"}, {"SwingTimerOffHandFrame", "offhand"}, {"SwingTimerRangedFrame", "ranged"}}
local SWING_COL = {offhand = {0.55, 0.70, 0.95}, ranged = {0.45, 0.85, 0.55}}
local SWING_FONT = "Interface\\AddOns\\PetSkillScout\\Fonts\\NotoSans-Regular.ttf"
S.swingSkinned = S.swingSkinned or {}
local function SkinSwingTimers()
  for _, def in ipairs(SWING) do
    local f = G(def[1])
    local bar = f and F(f, "StatusBar")
    if bar then
      for _, k in ipairs({"Background", "Border"}) do if F(f, k) then Fade(F(f, k)) end end
      for _, k in ipairs({"Pip", "TypeLabelShadow"}) do if F(bar, k) then Fade(F(bar, k)) end end
      pcall(bar.ClearAllPoints, bar)
      pcall(bar.SetPoint, bar, "TOPLEFT", f, "TOPLEFT", 2, -2)
      pcall(bar.SetPoint, bar, "BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
      pcall(bar.SetStatusBarTexture, bar, FLAT)
      local c = SWING_COL[def[2]] or col.accent or {0.86, 0.7, 0.35}
      pcall(bar.SetStatusBarColor, bar, c[1], c[2], c[3], 1)
      S:Backdrop(f, "slot", {1, -1, -1, 1})
      for _, k in ipairs({"TypeLabel", "TimeLabel"}) do
        local t = F(bar, k)
        if t and t.SetFont then pcall(t.SetFont, t, SWING_FONT, 11, "OUTLINE") end
      end
      S.swingSkinned[f] = true
      -- The game sets its own bar art again on load / edit mode: ours after it.
      if not S.swingHooked and type(f.InitializeBarPresentation) == "function" then
        PSS.HookSecure(f, "InitializeBarPresentation", function(fr)
          if S.active then pcall(SkinSwingTimers) end
        end)
      end
    end
  end
  S.swingHooked = true
end
local function UnskinSwingTimers()
  for f in pairs(S.swingSkinned) do
    local bar = F(f, "StatusBar")
    if bar then
      pcall(bar.ClearAllPoints, bar)
      pcall(bar.SetPoint, bar, "TOPLEFT", f, "TOPLEFT", 5, -4)
      pcall(bar.SetPoint, bar, "BOTTOMRIGHT", f, "BOTTOMRIGHT", -5, 4)
      pcall(bar.SetStatusBarColor, bar, 1, 1, 1, 1)
      for _, k in ipairs({"TypeLabel", "TimeLabel"}) do
        local t = F(bar, k)
        if t and t.SetFontObject and GameFontHighlightSmall then pcall(t.SetFontObject, t, GameFontHighlightSmall) end
      end
    end
    if type(f.InitializeBarPresentation) == "function" then pcall(f.InitializeBarPresentation, f) end
    S.swingSkinned[f] = nil
  end
end

local function SkinWindows(light)
  pcall(SkinSwingTimers)
  pcall(SkinLoot)
  pcall(SkinMeter)
  local list = {}
  for _, n in ipairs(WINDOWS) do list[#list + 1] = G(n) end
  for i = 1, 13 do list[#list + 1] = G("ContainerFrame" .. i) end
  for i = 1, 4 do list[#list + 1] = G("StaticPopup" .. i) end
  for _, f in pairs(list) do
    -- One window failing must not stop the others (it did: windows after it,
    -- the book window among them, were never themed).
    if f then
      if not light or (f.IsShown and f:IsShown()) then
        local ok, err = pcall(WindowNow, f)
        if not ok then S.lastError = tostring(f.GetName and f:GetName()) .. ": " .. tostring(err) end
      end
      HookShow(f, WindowNow)
    end
  end
  -- Book window: its own watcher (the window's OnShow can be hooked by other
  -- parts first, which kept the page art from being faded). Every page.
  if not S.bookWatch then
    local w = CreateFrame("Frame")
    S.bookWatch = w
    for _, e in ipairs({"ITEM_TEXT_BEGIN", "ITEM_TEXT_READY"}) do pcall(w.RegisterEvent, w, e) end
    w:SetScript("OnEvent", function()
      if not (S.active and C_Timer) then return end
      for _, t in ipairs({0, 0.05, 0.3}) do C_Timer.After(t, function() pcall(ItemTextPage) end) end
    end)
  end
  local cf = G("CharacterFrame")
  if cf then
    pcall(CharacterPanel)
    HookShow(G("PaperDollFrame") or cf, function()
      pcall(CharacterPanel)
      if C_Timer then for _, t in ipairs({0.1, 0.5}) do C_Timer.After(t, function() pcall(CharacterPanel) end) end end
    end)
  end
  pcall(HookColoredBars)
  for _, n in ipairs({"CharacterFrame", "PetStableFrame", "StableFrame"}) do
    local f = G(n)
    if f then
      pcall(SquareAllColoredBars, f, 0)
      HookShow(G(n == "CharacterFrame" and "ReputationFrame" or n) or f, function(w)
        pcall(SquareAllColoredBars, f, 0)
        if C_Timer then C_Timer.After(0.1, function() pcall(SquareAllColoredBars, f, 0) end) end
      end)
    end
  end
  if not HookSpellBook() and not S.spellBookWatch then
    local w = CreateFrame("Frame")
    S.spellBookWatch = w
    w:RegisterEvent("ADDON_LOADED")
    w:SetScript("OnEvent", function(_, _, name)
      if name == "Blizzard_PlayerSpells" and S.active then pcall(HookSpellBook) end
    end)
  end
  -- Quest pages switch inside the window (details, progress, reward).
  for _, n in ipairs(QUEST_PAGES) do HookShow(G(n), function() pcall(QuestPagesAll) end) end
end

-- Tooltips -------------------------------------------------------------------
local function SkinTooltip(tip)
  if type(tip) ~= "table" then return end
  if F(tip, "NineSlice") then Fade(F(tip, "NineSlice")) end
  for _, r in ipairs(Regions(tip)) do
    if IsTexture(r) then
      local layer = Layer(r)
      if layer == "BACKGROUND" or layer == "BORDER" then Fade(r) end
    end
  end
  S:Backdrop(tip, "tip")
  local sb = F(tip, "StatusBar") or (tip.GetName and tip:GetName() and _G[tip:GetName() .. "StatusBar"])
  if sb then FlatBar(sb) end
end

local function SkinTooltips()
  for _, n in ipairs(TOOLTIPS) do
    local tip = G(n)
    if tip then SkinTooltip(tip); HookShow(tip, SkinTooltip) end
  end
end

-- Chat -----------------------------------------------------------------------
local CHAT_BG = {"Background", "TopLeftTexture", "TopRightTexture", "BottomLeftTexture", "BottomRightTexture",
  "TopTexture", "BottomTexture", "LeftTexture", "RightTexture"}

local function SkinChat()
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local p = "ChatFrame" .. i
    local cf = G(p)
    if cf then
      for _, k in ipairs(CHAT_BG) do Fade(G(p .. k)) end
      -- With the chat panel layout the panel itself is the backdrop.
      if PetSkillScoutDB.skinChat == false then S:Backdrop(cf, "chat", {-4, 4, 4, -4}) end
      Fade(G(p .. "ButtonFrameBackground"))
      local eb = G(p .. "EditBox")
      if eb then
        for _, k in ipairs({"Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight"}) do
          Fade(G(p .. "EditBox" .. k)); if F(eb, k) then Fade(F(eb, k)) end
        end
        S:Backdrop(eb, "window", {4, -4, -4, 4})
      end
      local tab = G(p .. "Tab")
      if tab then
        for _, r in ipairs(Regions(tab)) do
          if IsTexture(r) then Fade(r) end
        end
        for _, k in ipairs({"Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight",
          "HighlightLeft", "HighlightMiddle", "HighlightRight", "leftSelectedTexture",
          "middleSelectedTexture", "rightSelectedTexture"}) do
          if F(tab, k) then Fade(F(tab, k)) end
        end
      end
    end
  end
end

-- Minimap: square, flat border ----------------------------------------------
local oldShape, shapeSet = nil, false
local function SkinMinimap()
  local mm = G("Minimap")
  if not mm then return end
  for _, n in ipairs({"MinimapBorder", "MinimapBorderTop", "MinimapCompassTexture", "MinimapBackdrop",
    "MiniMapTrackingBorder", "MiniMapMailBorder", "MinimapZoomInButtonBorder", "GameTimeFrameBorder",
    "MiniMapWorldMapButtonBorder", "MinimapNorthTag"}) do
    Fade(G(n))
  end
  local mc = G("MinimapCluster")
  if mc then
    if F(mc, "BorderTop") then Fade(F(mc, "BorderTop")) end
    if F(mc, "Background") then Fade(F(mc, "Background")) end
  end
  if mm.SetMaskTexture then pcall(mm.SetMaskTexture, mm, FLAT) end
  S:Backdrop(mm, "window", {-1, 1, 1, -1}, "BACKGROUND")
  if not shapeSet then oldShape, shapeSet = _G.GetMinimapShape, true end
  _G.GetMinimapShape = function() return "SQUARE" end
end

local function UnskinMinimap()
  local mm = G("Minimap")
  if mm and mm.SetMaskTexture and shapeSet then pcall(mm.SetMaskTexture, mm, MINIMAP_MASK) end
  if shapeSet then _G.GetMinimapShape = oldShape; shapeSet = false; oldShape = nil end
end

-- Unit frames: art faded, flat bars on a dark panel ------------------------
local UNITS = {
  {"PlayerFrame", {"PlayerFrameTexture", "PlayerFrameBackground"}, "PlayerFrameHealthBar", "PlayerFrameManaBar"},
  {"TargetFrame", {"TargetFrameTextureFrameTexture", "TargetFrameBackground"}, "TargetFrameHealthBar", "TargetFrameManaBar"},
  {"PetFrame", {"PetFrameTexture"}, "PetFrameHealthBar", "PetFrameManaBar"},
  {"TargetFrameToT", {"TargetFrameToTTextureFrameTexture", "TargetFrameToTBackground"}, "TargetFrameToTHealthBar", "TargetFrameToTManaBar"},
  {"FocusFrame", {"FocusFrameTextureFrameTexture", "FocusFrameBackground"}, "FocusFrameHealthBar", "FocusFrameManaBar"},
}

-- The game's Cooldown Manager (12.x CooldownViewer): flat square icons with a
-- thin edge, no round masks or gold borders. Placement: Layout.lua puts the
-- bars above the action bars (option), or Edit Mode.
local CD_VIEWERS = {"EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer"}
local cdDone = setmetatable({}, {__mode = "k"})
local TRACK_FONT = "Interface\\AddOns\\PetSkillScout\\Fonts\\NotoSans-Regular.ttf"
S.gen = S.gen or 0
local function CooldownEdge(item)
  if item.pssEdgeGen == S.gen then return end
  item.pssEdgeGen = S.gen
  -- Thin edge in the theme colour, drawn above the icon art (the icon fills
  -- the square, a border under it was hidden). Every pass: the theme hides
  -- all its backdrops when it is re-applied (loading screens, zone change).
  local bd = S:Backdrop(item, "inset", {0, 0, 0, 0}, "OVERLAY")
  if bd then
    local e = col.accent or col.edge or {0.86, 0.7, 0.35, 1}
    for _, k in ipairs({"t", "b", "l", "r"}) do bd[k]:SetVertexColor(e[1], e[2], e[3], 0.85) end
  end
  local bar = rawget(item, "Bar")
  if type(bar) == "table" and bar.SetStatusBarTexture then S:Backdrop(bar, "inset", {-1, 1, 1, -1}) end
end
local function SkinCooldownItem(item)
  pcall(CooldownEdge, item)
  if cdDone[item] then return end
  cdDone[item] = true
  local icon = rawget(item, "Icon")
  if type(icon) == "table" and not IsTexture(icon) then icon = rawget(icon, "Icon") or icon end
  if IsTexture(icon) then
    pcall(icon.SetTexCoord, icon, 0.08, 0.92, 0.08, 0.92)
    if icon.GetMaskTexture then
      for i = 1, 4 do
        local ok, m = pcall(icon.GetMaskTexture, icon, i)
        if ok and m then pcall(icon.RemoveMaskTexture, icon, m) end
      end
    end
  end
  for _, k in ipairs({"Border", "IconBorder", "DebuffBorder", "IconOverlay", "OutOfRange", "CooldownFlash"}) do
    local r = rawget(item, k)
    if IsTexture(r) then Fade(r) end
  end
  for _, r in ipairs(Regions(item)) do
    if IsTexture(r) and r ~= icon then
      local okA, atlas = pcall(r.GetAtlas, r)
      if okA and type(atlas) == "string" and (atlas:lower():find("border") or atlas:lower():find("overlay")) then Fade(r) end
    end
  end
  -- Icon 1 px inside the edge; theme font for the timer, charges and stacks;
  -- a plain dark swipe; buff bars flat in the accent colour.
  if IsTexture(icon) and icon.GetParent and icon:GetParent() == item then
    pcall(icon.ClearAllPoints, icon)
    pcall(icon.SetPoint, icon, "TOPLEFT", item, "TOPLEFT", 1, -1)
    pcall(icon.SetPoint, icon, "BOTTOMRIGHT", item, "BOTTOMRIGHT", -1, 1)
  end
  local function fonts(fr, depth)
    if depth > 3 then return end
    for _, r in ipairs(Regions(fr)) do
      local okT, t = pcall(r.GetObjectType, r)
      if okT and t == "FontString" then
        local okF, _, size = pcall(r.GetFont, r)
        pcall(r.SetFont, r, TRACK_FONT, (okF and type(size) == "number" and size > 6) and size or 12, "OUTLINE")
      end
    end
    for _, c in ipairs(Children(fr)) do fonts(c, depth + 1) end
  end
  fonts(item, 0)
  local cd = rawget(item, "Cooldown")
  if type(cd) == "table" then
    if cd.SetSwipeColor then pcall(cd.SetSwipeColor, cd, 0, 0, 0, 0.7) end
    if cd.SetDrawEdge then pcall(cd.SetDrawEdge, cd, false) end
  end
  local bar = rawget(item, "Bar")
  if type(bar) == "table" and bar.SetStatusBarTexture then
    pcall(bar.SetStatusBarTexture, bar, FLAT)
    local acc = col.accent or {0.86, 0.7, 0.35, 1}
    pcall(bar.SetStatusBarColor, bar, acc[1], acc[2], acc[3], 1)
    for _, k in ipairs({"BarBG", "Pip", "Background"}) do
      local r = rawget(bar, k)
      if IsTexture(r) then Fade(r) end
    end
    S:Backdrop(bar, "inset", {-1, 1, 1, -1})
  end
end
local function SkinCooldownViewers()
  for _, n in ipairs(CD_VIEWERS) do
    local v = G(n)
    if v then
      for _, c in ipairs(Children(v)) do pcall(SkinCooldownItem, c) end
      if not v.pssCdHooked then
        v.pssCdHooked = true
        local again = function() if S.active then PSS:Soon("cdm-skin", function() pcall(SkinCooldownViewers) end, 0.1) end end
        for _, m in ipairs({"RefreshLayout", "Layout", "OnAcquireItemFrame"}) do
          if type(v[m]) == "function" then pcall(PSS.HookSecure, v, m, again) end
        end
        pcall(PSS.HookScript, v, "OnShow", again)
      end
    end
  end
end
S.SkinCooldownViewers = SkinCooldownViewers
-- After every loading screen (zone change, ship, instance): once the game has
-- laid the icons out again.
local cdmLoad = CreateFrame("Frame")
cdmLoad:RegisterEvent("PLAYER_ENTERING_WORLD")
cdmLoad:SetScript("OnEvent", function()
  if not C_Timer then return end
  for _, t in ipairs({0.5, 2}) do
    C_Timer.After(t, function()
      if S.active then pcall(SkinCooldownViewers) end
      if PSS.Layout and PSS.Layout.PlaceCooldowns then pcall(PSS.Layout.PlaceCooldowns) end
    end)
  end
end)

local function SkinUnitFrames()
  for _, u in ipairs(UNITS) do
    local f = G(u[1])
    if f then
      for _, n in ipairs(u[2]) do Fade(G(n)) end
      local hp, mp = G(u[3]), G(u[4])
      FlatBar(hp); FlatBar(mp)
      if hp and mp and hp.CreateTexture then
        -- Panel behind both bars, owned by the health bar.
        local bd = S:Backdrop(hp, "slot", {-1, 1, 1, -1}, "BACKGROUND")
        if bd then
          bd.bg:ClearAllPoints()
          bd.bg:SetPoint("TOPLEFT", hp, "TOPLEFT", -1, 1)
          bd.bg:SetPoint("BOTTOMRIGHT", mp, "BOTTOMRIGHT", 1, -1)
        end
      end
    end
  end
  for _, n in ipairs({"CastingBarFrameBorder", "CastingBarFrameBorderShield"}) do Fade(G(n)) end
  local cb = G("CastingBarFrame") or G("PlayerCastingBarFrame")
  if cb then
    for _, k in ipairs({"Border", "TextBorder", "Background"}) do local t = rawget(cb, k); if t then Fade(t) end end
    FlatBar(cb); S:Backdrop(cb, "slot", {-1, 1, 1, -1}, "BACKGROUND")
  end
end

-- Quest / objective tracker: flat theme headers ---------------------------
-- The gold header art goes; each header gets a flat panel, accent text and
-- an accent line underneath. Quest lines keep Blizzard's colours (red =
-- high level), only the header look changes.
local TRACKER_MODULES = {"QuestObjectiveTracker", "CampaignQuestObjectiveTracker", "AchievementObjectiveTracker",
  "BonusObjectiveTracker", "WorldQuestObjectiveTracker", "ScenarioObjectiveTracker", "ProfessionsRecipeTracker",
  "MonthlyActivitiesObjectiveTracker", "AdventureObjectiveTracker", "InitiativeTasksObjectiveTracker"}
local TRACKER_HEADERS = {"QuestHeader", "AchievementHeader", "ScenarioHeader", "CampaignQuestHeader",
  "ProfessionHeader", "MonthlyActivitiesHeader", "BonusObjectiveHeader", "WorldQuestHeader", "UIWidgetsHeader"}

local trackerLines = setmetatable({}, {__mode = "k"})
local function StyleTrackerHeader(h, main)
  if type(h) ~= "table" or not h.GetRegions then return end
  local text = F(h, "Text")
  local minimize = F(h, "MinimizeButton")
  for _, r in ipairs(Regions(h)) do
    if IsTexture(r) and r ~= text then Fade(r) end
  end
  if F(h, "Background") then Fade(F(h, "Background")) end
  S:Backdrop(h, main and "button" or "panel", {0, -2, 0, 2})
  local acc = col.accent or {1, 1, 1, 1}
  if text and text.SetTextColor then pcall(text.SetTextColor, text, acc[1], acc[2], acc[3]) end
  local line = trackerLines[h]
  if not line then
    line = h:CreateTexture(nil, "OVERLAY")
    line:SetTexture(FLAT)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 2)
    line:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 0, 2)
    trackerLines[h] = line
  end
  line:SetVertexColor(acc[1], acc[2], acc[3], 0.8)
  line:Show()
  if minimize then
    -- keep the button, drop its round/gold frame pieces
    for _, k in ipairs({"Border", "Background"}) do if F(minimize, k) then Fade(F(minimize, k)) end end
  end
end

local function SkinTracker()
  local otf = G("ObjectiveTrackerFrame")
  if otf then
    StyleTrackerHeader(F(otf, "Header") or F(otf, "HeaderMenu"), true)
    local blocks = G("ObjectiveTrackerBlocksFrame")
    if blocks then
      for _, k in ipairs(TRACKER_HEADERS) do StyleTrackerHeader(F(blocks, k), false) end
    end
  end
  for _, n in ipairs(TRACKER_MODULES) do
    local m = G(n)
    if m then StyleTrackerHeader(F(m, "Header"), false) end
  end
end

-- Quest blocks: theme fonts for titles and objective lines, accent dashes,
-- and the round yellow POI badges replaced by square theme markers
-- ("?" ready to turn in, "…" in progress; brighter for the tracked quest).
TRACK_FONT = "Interface\\AddOns\\PetSkillScout\\Fonts\\NotoSans-Regular.ttf"
local poiMarks = setmetatable({}, {__mode = "k"})

-- The tracker measures each line with its font object before laying the
-- blocks out. Changing only the font string afterwards left the block sized
-- for the old font (gaps after a quest was turned in and lines were rebuilt),
-- so the tracker's own font objects get the theme font too, and the tracker
-- is laid out once more when one of them changes.
local trackFontObjs = {}
local function TrackFontObject(fs, size)
  if not fs.GetFontObject then return end
  local ok, fo = pcall(fs.GetFontObject, fs)
  if not ok or type(fo) ~= "table" or not fo.GetName or not fo.SetFont then return end
  local name = fo:GetName()
  -- Once per font object: a title and a line can share one, and setting it to
  -- 12 then 11 again and again relaid the tracker without end.
  if type(name) ~= "string" or not name:find("^ObjectiveTracker") or trackFontObjs[name] then return end
  trackFontObjs[name] = size
  pcall(fo.SetFont, fo, TRACK_FONT, size, "")
end

local function SetTrackFont(fs, size)
  -- Already in the theme font at this size: nothing to do (most passes).
  if type(fs) == "table" and fs.GetFont then
    local ok, cur, sz = pcall(fs.GetFont, fs)
    if ok and cur == TRACK_FONT and type(sz) == "number" and math.floor(sz + 0.5) == size then return end
  end
  if type(fs) == "table" then pcall(TrackFontObject, fs, size) end
  if type(fs) == "table" and fs.SetFont then pcall(fs.SetFont, fs, TRACK_FONT, size, "") end
  if type(fs) == "table" and fs.SetShadowOffset then
    pcall(fs.SetShadowOffset, fs, 1, -1)
    pcall(fs.SetShadowColor, fs, 0, 0, 0, 1)
  end
end

local function QuestDone(q)
  if type(q) ~= "number" then return false end
  local cq = C_QuestLog
  local f = (cq and (cq.ReadyForTurnIn or cq.IsComplete)) or IsQuestComplete
  if not f then return false end
  local ok, r = pcall(f, q)
  return ok and r and true or false
end

local function StylePOI(b, title)
  if type(b) ~= "table" or not b.GetRegions then return end
  for _, r in ipairs(Regions(b)) do if IsTexture(r) then Fade(r) end end
  for _, k in ipairs({"Display", "NormalTexture", "PushedTexture", "HighlightTexture", "Glow"}) do
    local c = F(b, k)
    if c then
      if c.GetRegions then for _, r in ipairs(Regions(c)) do if IsTexture(r) then Fade(r) end end end
      if IsTexture(c) then Fade(c) end
    end
  end
  -- A small filled square, centred on the first line of the quest title.
  local m = poiMarks[b]
  if not m then
    m = CreateFrame("Frame", nil, b)
    m:SetSize(8, 8)
    m:SetFrameLevel((b:GetFrameLevel() or 1) + 2)
    m.fill = m:CreateTexture(nil, "ARTWORK")
    m.fill:SetAllPoints()
    m.fill:SetTexture(FLAT)
    -- The mark itself: a gold "?" = ready to turn in, a dim dot "•" =
    -- still in progress (the plain squares said neither).
    m.glyph = m:CreateFontString(nil, "OVERLAY")
    m.glyph:SetFont(TRACK_FONT, 13, "OUTLINE")
    m.glyph:SetPoint("CENTER", m, "CENTER", 0, 0)
    m.ring = {}
    for i = 1, 4 do
      local t = m:CreateTexture(nil, "OVERLAY")
      t:SetTexture(FLAT)
      m.ring[i] = t
    end
    -- 1 px ring two pixels outside the square (tracked quest).
    m.ring[1]:SetPoint("TOPLEFT", m, "TOPLEFT", -3, 3); m.ring[1]:SetPoint("TOPRIGHT", m, "TOPRIGHT", 3, 3); m.ring[1]:SetHeight(1)
    m.ring[2]:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", -3, -3); m.ring[2]:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", 3, -3); m.ring[2]:SetHeight(1)
    m.ring[3]:SetPoint("TOPLEFT", m, "TOPLEFT", -3, 3); m.ring[3]:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", -3, -3); m.ring[3]:SetWidth(1)
    m.ring[4]:SetPoint("TOPRIGHT", m, "TOPRIGHT", 3, 3); m.ring[4]:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", 3, -3); m.ring[4]:SetWidth(1)
    poiMarks[b] = m
  end
  m:ClearAllPoints()
  if type(title) == "table" then
    m:SetPoint("TOPRIGHT", title, "TOPLEFT", -5, -2)
  else
    m:SetPoint("CENTER", b, "CENTER", 0, 0)
  end
  local q = rawget(b, "questID")
  local done = QuestDone(q)
  local tracked = false
  if C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and type(q) == "number" then
    local ok, t = pcall(C_SuperTrack.GetSuperTrackedQuestID)
    tracked = ok and t == q
  end
  local acc = col.accent or {1, 1, 1, 1}
  local sig = tostring(done) .. tostring(tracked) .. acc[1] .. acc[2] .. acc[3]
  if m.pssSig == sig and m:IsShown() then return end
  m.pssSig = sig
  m:SetSize(12, 12)
  if done then
    m.fill:SetVertexColor(0, 0, 0, 0)
    m.glyph:SetText("?")
    m.glyph:SetFont(TRACK_FONT, 15, "OUTLINE")
    m.glyph:SetTextColor(1, 0.82, 0.15)
  else
    m.fill:SetVertexColor(0, 0, 0, 0)
    m.glyph:SetText("•")
    m.glyph:SetFont(TRACK_FONT, 13, "OUTLINE")
    m.glyph:SetTextColor(acc[1] * 0.8, acc[2] * 0.8, acc[3] * 0.8)
  end
  -- The quest you follow: no white box any more, a slim bar in the theme's
  -- accent colour left of the mark, and the mark itself a little larger.
  for _, t in ipairs(m.ring) do t:Hide() end
  if not m.sel then
    m.sel = m:CreateTexture(nil, "OVERLAY")
    m.sel:SetTexture(FLAT)
    m.sel:SetWidth(2)
    m.sel:SetPoint("TOPRIGHT", m, "TOPLEFT", -3, 2)
    m.sel:SetPoint("BOTTOMRIGHT", m, "BOTTOMLEFT", -3, -2)
  end
  m.sel:SetVertexColor(acc[1], acc[2], acc[3], 1)
  m.sel:SetShown(tracked and true or false)
  if tracked then
    local _, size = m.glyph:GetFont()
    m.glyph:SetFont(TRACK_FONT, (size or 13) + 2, "OUTLINE")
    if not done then m.glyph:SetTextColor(acc[1], acc[2], acc[3]) end
  end
  m:Show()
end

local function WalkTracker(frame, depth)
  if type(frame) ~= "table" or depth > 6 or not frame.GetChildren then return end
  local acc = col.accent or {1, 1, 1, 1}
  for _, c in ipairs({frame:GetChildren()}) do
    local title = rawget(c, "HeaderText")
    if type(title) == "table" then SetTrackFont(title, 12) end
    local text, dash = rawget(c, "Text"), rawget(c, "Dash")
    if type(text) == "table" and type(dash) == "table" then
      SetTrackFont(text, 11)
      SetTrackFont(dash, 11)
      if dash.SetTextColor then pcall(dash.SetTextColor, dash, acc[1], acc[2], acc[3]) end
    end
    local poi = rawget(c, "poiButton")
    if type(poi) == "table" then pcall(StylePOI, poi, type(title) == "table" and title or nil) end
    if rawget(c, "questID") ~= nil and c.GetObjectType and c:GetObjectType() == "Button" and c.GetRegions then
      local parentTitle = rawget(frame, "HeaderText")
      pcall(StylePOI, c, type(parentTitle) == "table" and parentTitle or nil)
    end
    WalkTracker(c, depth + 1)
  end
end

local function SkinTrackerBlocks()
  for _, n in ipairs(TRACKER_MODULES) do
    local m = G(n)
    if m then WalkTracker(F(m, "ContentsFrame") or m, 1) end
  end
  WalkTracker(G("ObjectiveTrackerBlocksFrame"), 1)
end

local function HidePOIMarks()
  for _, m in pairs(poiMarks) do pcall(m.Hide, m) end
end

local poiEvents = CreateFrame("Frame")
for _, e in ipairs({"SUPER_TRACKING_CHANGED", "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED"}) do
  pcall(poiEvents.RegisterEvent, poiEvents, e)
end
poiEvents:SetScript("OnEvent", function()
  if S.active then PSS:Soon("tracker-poi", function() if S.active then pcall(SkinTrackerBlocks) end end, 0.2) end
end)

local trackerHooked = false
local function HookTracker()
  if trackerHooked or not hooksecurefunc then return end
  trackerHooked = true
  -- Every tracker section calls Update, often several times per frame, and
  -- restyling it marks the tracker for another layout: one pass per burst.
  local function again()
    if not S.active then return end
    PSS:Soon("tracker", function() if S.active then pcall(SkinTracker); pcall(SkinTrackerBlocks) end end, 0.5)
  end
  local otf = G("ObjectiveTrackerFrame")
  if otf then
    for _, m in ipairs({"Update", "Layout"}) do
      if type(otf[m]) == "function" then pcall(PSS.HookSecure, otf, m, again) end
    end
  end
  for _, fn in ipairs({"ObjectiveTracker_Update", "ObjectiveTracker_Expand", "ObjectiveTracker_Collapse"}) do
    if type(_G[fn]) == "function" then PSS.HookSecure(fn, again) end
  end
  for _, n in ipairs(TRACKER_MODULES) do
    local m = G(n)
    if m and type(m.Update) == "function" then pcall(PSS.HookSecure, m, "Update", again) end
  end
end

local function HideTrackerLines()
  for _, line in pairs(trackerLines) do pcall(line.Hide, line) end
end

-- Action bars ----------------------------------------------------------------
local BAR_BUTTONS = {
  {"ActionButton", 12}, {"MultiBarBottomLeftButton", 12}, {"MultiBarBottomRightButton", 12},
  {"MultiBarRightButton", 12}, {"MultiBarLeftButton", 12}, {"MultiBar5Button", 12},
  {"MultiBar6Button", 12}, {"MultiBar7Button", 12}, {"PetActionButton", 10}, {"StanceButton", 10},
  {"ShapeshiftButton", 10}, {"PossessButton", 2}, {"BonusActionButton", 12},
}
local BAR_ART = {
  "MainMenuBarTexture0", "MainMenuBarTexture1", "MainMenuBarTexture2", "MainMenuBarTexture3",
  "MainMenuBarLeftEndCap", "MainMenuBarRightEndCap", "MainMenuMaxLevelBar0", "MainMenuMaxLevelBar1",
  "MainMenuMaxLevelBar2", "MainMenuMaxLevelBar3", "MainMenuXPBarTexture0", "MainMenuXPBarTexture1",
  "MainMenuXPBarTexture2", "MainMenuXPBarTexture3", "ReputationWatchBarTexture0", "ReputationWatchBarTexture1",
  "ReputationWatchBarTexture2", "ReputationWatchBarTexture3", "ReputationXPBarTexture0", "ReputationXPBarTexture1",
  "ReputationXPBarTexture2", "ReputationXPBarTexture3", "SlidingActionBarTexture0", "SlidingActionBarTexture1",
  "ShapeshiftBarLeft", "ShapeshiftBarMiddle", "ShapeshiftBarRight", "PossessBackground1", "PossessBackground2",
  "MainMenuBarPerformanceBarFrame", "MainMenuBarBackpackButtonNormalTexture",
}

local BTN_FONT = "Interface\\AddOns\\PetSkillScout\\Fonts\\NotoSans-Regular.ttf"

local function Fill(region, b, inset)
  if type(region) ~= "table" or not region.ClearAllPoints then return end
  inset = inset or 1
  pcall(region.ClearAllPoints, region)
  pcall(region.SetPoint, region, "TOPLEFT", b, "TOPLEFT", inset, -inset)
  pcall(region.SetPoint, region, "BOTTOMRIGHT", b, "BOTTOMRIGHT", -inset, inset)
end

local function Font(fs, size)
  if type(fs) == "table" and fs.SetFont then pcall(fs.SetFont, fs, BTN_FONT, size, "OUTLINE") end
end

-- Key labels: small, top right, short ("CTRL-1" / "c-1" -> "C1").
local SHORT_KEYS = {{"CTRL%-", "C"}, {"SHIFT%-", "S"}, {"ALT%-", "A"}, {"c%-", "C"}, {"s%-", "S"}, {"a%-", "A"},
  {"Mouse Button ", "M"}, {"BUTTON", "M"}, {"Middle Mouse", "M3"}, {"Num Pad ", "N"}, {"NUMPAD", "N"},
  {"Mouse Wheel Up", "WU"}, {"Mouse Wheel Down", "WD"}, {"MOUSEWHEELUP", "WU"}, {"MOUSEWHEELDOWN", "WD"}}
local function StyleHotkey(b)
  if not S.bars then return end
  local name = b.GetName and b:GetName()
  local hk = F(b, "HotKey") or (name and G(name .. "HotKey"))
  if not hk then return end
  -- Text only in combat; font and anchors out of combat.
  if not (InCombatLockdown and InCombatLockdown()) then
    Font(hk, 10)
    pcall(hk.ClearAllPoints, hk)
    pcall(hk.SetPoint, hk, "TOPRIGHT", b, "TOPRIGHT", -2, -2)
    pcall(hk.SetPoint, hk, "TOPLEFT", b, "TOPLEFT", 2, -2)
    if hk.SetJustifyH then pcall(hk.SetJustifyH, hk, "RIGHT") end
  end
  local ok, t = pcall(hk.GetText, hk)
  if ok and type(t) == "string" and not (PSS.IsSecret and PSS.IsSecret(t)) and t ~= "" then
    local short = t
    for _, r in ipairs(SHORT_KEYS) do short = short:gsub(r[1], r[2]) end
    if short ~= t then pcall(hk.SetText, hk, short) end
  end
end
S.StyleHotkey = StyleHotkey

local function SkinActionButton(b)
  if type(b) ~= "table" then return end
  local name = b.GetName and b:GetName()
  if b.GetNormalTexture then
    local ok, nt = pcall(b.GetNormalTexture, b)
    if ok and IsTexture(nt) then Fade(nt) end
  end
  for _, k in ipairs({"SlotBackground", "SlotArt", "FloatingBG", "NormalTexture", "IconMask"}) do
    if F(b, k) then Fade(F(b, k)) end
  end
  if name then
    Fade(G(name .. "FloatingBG")); Fade(G(name .. "NormalTexture")); Fade(G(name .. "NormalTexture2"))
  end
  -- Same size for every icon: no round mask, cropped, 1 px inside the border.
  local icon = F(b, "icon") or F(b, "Icon") or (name and G(name .. "Icon"))
  if icon then
    local mask = F(b, "IconMask")
    if mask and icon.RemoveMaskTexture then pcall(icon.RemoveMaskTexture, icon, mask) end
    Fill(icon, b, 1)
    Crop(icon)
  end
  -- Cooldown, flash, glow and state textures follow the same square.
  for _, k in ipairs({"cooldown", "Cooldown", "Flash", "Border", "NewActionTexture", "SpellHighlightTexture",
    "AutoCastable", "AutoCastShine", "AutoCastOverlay"}) do
    local r = F(b, k) or (name and G(name .. k))
    if r then Fill(r, b, 1) end
  end
  if name then Fill(G(name .. "Cooldown"), b, 1); Fill(G(name .. "Flash"), b, 1) end
  local function flat(getter, setter, r, g, bl, a)
    if type(b[setter]) ~= "function" then return end
    pcall(b[setter], b, FLAT)
    local ok, t = pcall(b[getter], b)
    if ok and IsTexture(t) then
      Fill(t, b, 1)
      pcall(t.SetVertexColor, t, r, g, bl, a)
    end
  end
  local acc = col.accent or {1, 1, 1, 1}
  flat("GetHighlightTexture", "SetHighlightTexture", 1, 1, 1, 0.18)
  flat("GetPushedTexture", "SetPushedTexture", 0, 0, 0, 0.35)
  flat("GetCheckedTexture", "SetCheckedTexture", acc[1], acc[2], acc[3], 0.35)
  -- Texts: count bottom right, macro name bottom, key top right.
  local count = F(b, "Count") or (name and G(name .. "Count"))
  if count then
    Font(count, 11)
    pcall(count.ClearAllPoints, count)
    pcall(count.SetPoint, count, "BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
  end
  local mname = F(b, "Name") or (name and G(name .. "Name"))
  if mname then
    Font(mname, 9)
    pcall(mname.ClearAllPoints, mname)
    pcall(mname.SetPoint, mname, "BOTTOMLEFT", b, "BOTTOMLEFT", 2, 2)
    pcall(mname.SetPoint, mname, "BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
  end
  StyleHotkey(b)
  if not hookedShow[b] and hooksecurefunc then
    hookedShow[b] = true
    if type(b.UpdateHotkeys) == "function" then pcall(PSS.HookSecure, b, "UpdateHotkeys", StyleHotkey) end
  end
  -- Border on the button edge, fill behind the icon.
  S:Backdrop(b, "slot", {0, 0, 0, 0}, "OVERLAY")
  local bd = backdrops[b]
  if bd and bd.bg.SetDrawLayer then pcall(bd.bg.SetDrawLayer, bd.bg, "BACKGROUND", -8) end
end

S.SkinActionButton = SkinActionButton -- also used by GamepadTheme.lua

local hotkeyHooked = false
local function SkinBars()
  if not hotkeyHooked and type(ActionButton_UpdateHotkeys) == "function" and hooksecurefunc then
    hotkeyHooked = true
    PSS.HookSecure("ActionButton_UpdateHotkeys", function(b) pcall(StyleHotkey, b) end)
  end
  for _, def in ipairs(BAR_BUTTONS) do
    for i = 1, def[2] do SkinActionButton(G(def[1] .. i)) end
  end
  for _, n in ipairs(BAR_ART) do Fade(G(n)) end
  for _, n in ipairs({"MainMenuBar", "MainMenuBarArtFrame", "MainActionBar", "MainMenuBarArtFrameBackground"}) do
    local f = G(n)
    if f then
      for _, k in ipairs({"LeftEndCap", "RightEndCap", "BorderArt", "Background", "BackgroundLarge", "BackgroundSmall"}) do
        if F(f, k) then Fade(F(f, k)) end
      end
      if F(f, "EndCaps") then Fade(F(f, "EndCaps")) end
      if F(f, "ActionBarPageNumber") then Fade(F(f, "ActionBarPageNumber")) end
    end
  end
  for _, n in ipairs({"MainMenuExpBar", "ReputationWatchStatusBar"}) do
    local bar = G(n)
    if bar then FlatBar(bar); S:Backdrop(bar, "slot", {-1, 1, 1, -1}, "BACKGROUND") end
  end
end

-- Public -------------------------------------------------------------------
local pendingCombat = false

local function Clear()
  S.clears = (S.clears or 0) + 1
  S.gen = (S.gen or 0) + 1
  HideTrackerLines()
  HidePOIMarks()
  Unfade()
  -- Everything faded is shown again: the inner art pass must run again too.
  if S.ResetInnerArt then S.ResetInnerArt() end
  for t in pairs(S.tinted or {}) do pcall(t.SetVertexColor, t, 1, 1, 1, 1); S.tinted[t] = nil end
  HideBackdrops()
  Uncrop()
  UnflatBars()
  UnskinMinimap()
  pcall(UnskinSwingTimers)
end

function S:Refresh()
  if InCombat() then pendingCombat = true; return end
  pendingCombat = false
  local db = PetSkillScoutDB
  local clash = db and db.skinGame == true and self:Conflict()
  if clash and self.warned ~= clash then
    self.warned = clash
    PSS:Print(string.format(PSS:L("skinConflict"), clash))
  end
  local want, wantBars = self:Wanted(), self:BarsWanted()
  self.active = false
  Clear()
  self.active, self.bars = want, wantBars
  if not want then return end
  UpdateColours()
  pcall(SkinWindows)
  pcall(SkinTooltips)
  pcall(SkinChat)
  pcall(SkinMinimap)
  pcall(SkinUnitFrames)
  pcall(SkinCooldownViewers)
  pcall(SkinTracker)
  pcall(SkinTrackerBlocks)
  pcall(HookTracker)
  if wantBars then pcall(SkinBars) end
  if PSS.Layout and PSS.Layout.Restyle then pcall(PSS.Layout.Restyle, PSS.Layout) end
  self.appliedKey = self:StateKey()
end

-- What the theme was last built for: a change of any of these needs the full
-- rebuild (Clear + Refresh).
function S:StateKey()
  return tostring(self:Wanted()) .. "|" .. tostring(self:BarsWanted()) .. "|" .. tostring(Theme())
end

-- After a loading screen: the theme as it is, applied again without taking it
-- down first - only what is shown now is themed again (every window keeps its
-- OnShow hook); the full rebuild only when the theme itself changed.
function S:Reapply()
  if InCombat() then pendingCombat = true; return end
  if not self.active or self:StateKey() ~= self.appliedKey then return self:Refresh() end
  self.reapplies = (self.reapplies or 0) + 1
  UpdateColours()
  pcall(SkinWindows, true)
  pcall(SkinTooltips)
  pcall(SkinChat)
  pcall(SkinMinimap)
  pcall(SkinUnitFrames)
  pcall(SkinCooldownViewers)
  pcall(SkinTracker)
  pcall(SkinTrackerBlocks)
  pcall(HookTracker)
  if self.bars then pcall(SkinBars) end
  if PSS.Layout and PSS.Layout.Restyle then pcall(PSS.Layout.Restyle, PSS.Layout) end
end

-- A load-on-demand Blizzard addon just loaded: its windows get their OnShow
-- hook and, when already shown, the theme at once (same frame - no frame with
-- the game's look); a few addons have their own part of the theme.
local LOADED = {
  Blizzard_CooldownViewer = function() pcall(SkinCooldownViewers) end,
  Blizzard_ObjectiveTracker = function() pcall(SkinTracker); pcall(SkinTrackerBlocks); pcall(HookTracker) end,
  Blizzard_PlayerSpells = function() pcall(HookSpellBook) end,
  Blizzard_DamageMeter = function() pcall(SkinMeter) end,
  Blizzard_SwingTimer = function() pcall(SkinSwingTimers) end,
}
function S:SkinLoaded(name)
  if not self.active then return end
  for _, n in ipairs(WINDOWS) do
    local f = G(n)
    if f and not hookedShow[f] then
      HookShow(f, WindowNow)
      if f.IsShown and f:IsShown() then pcall(WindowNow, f) end
    end
  end
  local fn = LOADED[name]
  if fn then fn() end
end

-- Number of faded Blizzard pieces (tests).
function S:Count()
  local n = 0
  for _ in pairs(hidden) do n = n + 1 end
  return n
end
function S:BackdropOf(frame) return backdrops[frame] end
function S:Colour(k) return col[k] end

S.frame = CreateFrame("Frame")
for _, e in ipairs({"PLAYER_ENTERING_WORLD", "ADDON_LOADED", "PLAYER_REGEN_ENABLED"}) do
  pcall(S.frame.RegisterEvent, S.frame, e)
end
local loadTimer = nil
S.frame:SetScript("OnEvent", function(_, event, name, reload)
  if event == "PLAYER_REGEN_ENABLED" then
    if pendingCombat then pcall(S.Refresh, S) end
  elseif event == "ADDON_LOADED" then
    -- Load-on-demand Blizzard windows (talents, auction house, journals...):
    -- at once, then once more a moment later as a safety net (light pass).
    if S.active and type(name) == "string" and name:find("^Blizzard_") then
      pcall(S.SkinLoaded, S, name)
      if C_Timer and C_Timer.After and not loadTimer then
        loadTimer = true
        C_Timer.After(0.5, function() loadTimer = nil; if S.active then pcall(S.Reapply, S) end end)
      end
    end
  elseif event == "PLAYER_ENTERING_WORLD" then
    -- Log in / reload: the full build; an ordinary loading screen: light.
    if name or reload or not S.appliedKey then pcall(S.Refresh, S) else pcall(S.Reapply, S) end
  else
    pcall(S.Refresh, S)
  end
end)
