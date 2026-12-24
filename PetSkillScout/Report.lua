-- Copyright (c) 2025-2026 DarthRev1. All rights reserved. See LICENSE.txt.
-- Report a problem: a small window with the report page link and a short
-- diagnostic code the player copies (Ctrl+C) into the form. Nothing is sent
-- by the addon itself; no character, realm or target names in the code.
local PSS = PetSkillScout
PSS.REPORT_URL = "https://revaddons.com/report/?addon=pss"

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function Base64(s)
  local out = {}
  for i = 1, #s, 3 do
    local a, b, c = s:byte(i, i + 2)
    local n = a * 65536 + (b or 0) * 256 + (c or 0)
    local c1 = math.floor(n / 262144) % 64
    local c2 = math.floor(n / 4096) % 64
    local c3 = math.floor(n / 64) % 64
    local c4 = n % 64
    out[#out + 1] = B64:sub(c1 + 1, c1 + 1) .. B64:sub(c2 + 1, c2 + 1)
      .. (b and B64:sub(c3 + 1, c3 + 1) or "=") .. (c and B64:sub(c4 + 1, c4 + 1) or "=")
  end
  return table.concat(out)
end

local function Str(v)
  if v == nil then return "-" end
  if PSS.IsSecret and PSS.IsSecret(v) then return "secret" end
  return (tostring(v):gsub("\n", " | "))
end

-- "File.lua:123" of the first line of our code in a stack, both formats:
-- "[Interface/AddOns/PetSkillScout/UI.lua]:1893" and
-- '[string "@Interface/AddOns/PetSkillScout/UI.lua"]:1893'.
function PSS.StackPlace(st)
  if type(st) ~= "string" then return nil end
  local f, n = st:match('PetSkillScout/([%w_]+%.lua)["%]]*:(%d+)')
  return f and (f .. ":" .. n) or nil
end

function PSS:ReportText()
  local db = PetSkillScoutDB or {}
  local L = {}
  local function Add(s) L[#L + 1] = s end
  local function Get(fn, ...) if type(fn) ~= "function" then return nil end local r = {pcall(fn, ...)}; return r[1] and r[2], r[3] end
  local _, class = Get(UnitClass, "player")
  local _, inst = Get(IsInInstance)
  Add(("v=%s lang=%s class=%s lvl=%s inst=%s"):format(Str(self.version), Str(Get(GetLocale)),
    Str(class), Str((Get(UnitLevel, "player"))), Str(inst)))
  local opts = {}
  for _, k in ipairs({"skinGame", "ownBags", "bagsUI", "skinPlates", "plateExtras", "plateStack", "gearTooltip",
      "gearSpec", "language", "mmButtonsFree", "petBarAuto", "spellBarAuto", "guardAggro", "guardAggressive",
      "hawkTimer", "shotTimer", "feedButton", "petCareReminder", "specBars", "pruneSpells",
      "skinBars", "skinChat", "skinUnits"}) do
    opts[#opts + 1] = k .. "=" .. Str(db[k])
  end
  Add("opts: " .. table.concat(opts, " "))
  local G = self.Gear
  if G and G.CarefulAimPct then Add("aim=" .. Str(G:CarefulAimPct())) end
  local SK, MM, QP = self.Skin, self.Minimap or self.MM, self.QuestPins
  Add("errors: skin=" .. Str(SK and SK.lastError) .. " minimap=" .. Str(MM and MM._lastError)
    .. " pins=" .. Str(QP and QP._lastError) .. " holidays=" .. Str(self.Holidays and self.Holidays.lastError))
  -- Network: switches (net/sync/autojoin), channel id, channels joined, last
  -- notice of our channel, join tries/refusals, members (confirmed), roster
  -- read, other-realm members, known hunters, online, send results, chat
  -- restriction, trial account.
  local N, SY = self.Net, self.Sync
  if N then
    local function b(v) return v == false and "0" or "1" end
    local okc, nch = pcall(function() return math.floor(select("#", GetChannelList()) / 3) end)
    if not okc then nch = "?" end
    local mem, conf = 0, 0
    for _, m in pairs(N.members or {}) do mem = mem + 1; if m.ok then conf = conf + 1 end end
    local xr = 0
    for _ in pairs(N.otherRealm or {}) do xr = xr + 1 end
    local peers = 0
    for _, p in pairs(db.peers or {}) do if type(p) == "table" and p.v then peers = peers + 1 end end
    local res = {}
    for r, n in pairs(SY and SY.results or {}) do res[#res + 1] = tostring(r) .. ":" .. tostring(n) end
    table.sort(res)
    local RA, E = C_RestrictedActions, Enum and Enum.AddOnRestrictionType
    local chatR = RA and E and E.Chat and Get(RA.IsAddOnRestrictionActive, E.Chat)
    local ln = N.lastNotice
    Add(("net: on=%s%s%s ch=%s n=%s ntc=%s try=%d/%d mem=%d/%d ro=%s xr=%d peers=%d onl=%s tx=%s chatR=%s trial=%s"):format(
      b(db.netEnabled), b(db.syncEnabled), b(db.netAutoJoin), Str(Get(N.ChannelIDRaw, N)), Str(nch),
      ln and Str(ln.c) or Str(db.netNotice), N.joinTries or 0, N.joinFails or 0, mem, conf, Str(N.rosterSeen), xr, peers,
      Str(Get(N.OnlineCount, N)), #res > 0 and table.concat(res, ",") or "-", Str(chatR), Str(Get(IsTrialAccount))))
  end
  -- World map state written by addon code (taints the map's own pins in combat).
  local wm = _G.WorldMapFrame
  if wm and type(issecurevariable) == "function" then
    local okS, sec, by = pcall(issecurevariable, wm, "mapID")
    local bad = 0
    if type(wm.pinPools) == "table" then
      for k in pairs(wm.pinPools) do
        local o, s = pcall(issecurevariable, wm.pinPools, k)
        if o and s == false then bad = bad + 1 end
      end
    end
    Add(("map: sec=%s by=%s badPools=%d links=%d"):format(okS and Str(sec) or "?", Str(by), bad, (self.Map and self.Map.links) or 0))
  end
  -- Actions the game blocked: the most frequent 6 - "fn xN", " c" when seen in
  -- combat, "@File.lua:line" = the first line of our code in the stack (none:
  -- the game's or a macro's own call, made while something of ours tainted it).
  local list = {}
  for fn, e in pairs(db.blockedLog or {}) do
    if type(e) == "table" then
      local where, combat, best = nil, false, -1
      for st, p in pairs(e.paths or {}) do
        if type(p) == "table" and p.combat then combat = true end
        -- the place of the path seen most often
        local at = PSS.StackPlace(st)
        if at and type(p) == "table" and (p.n or 0) > best then where, best = at, p.n or 0 end
      end
      if not where then where = PSS.StackPlace(e.stack) end
      list[#list + 1] = {fn = tostring(fn), n = tonumber(e.n) or 0, c = combat, at = where}
    end
  end
  table.sort(list, function(a, b) return a.n > b.n end)
  if #list > 0 then
    local parts = {}
    for i = 1, math.min(6, #list) do
      local x = list[i]
      parts[#parts + 1] = x.fn .. " x" .. x.n .. (x.c and " c" or "") .. (x.at and (" @" .. x.at) or "")
    end
    Add("blocked: " .. table.concat(parts, "; "))
  else
    Add("blocked: -")
  end
  return table.concat(L, "\n")
end

function PSS:Report()
  local code = "PSS1:" .. Base64(self:ReportText())
  local f = _G.PetSkillScoutReport
  if not f then
    f = CreateFrame("Frame", "PetSkillScoutReport", UIParent, "BackdropTemplate")
    f:SetSize(460, 190); f:SetPoint("CENTER"); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetToplevel(true)
    f:SetClampedToScreen(true)
    if f.SetBackdrop then
      f:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1})
      f:SetBackdropColor(0.05, 0.08, 0.07, 0.97); f:SetBackdropBorderColor(0.86, 0.7, 0.35, 1)
    end
    f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    t:SetPoint("TOPLEFT", 12, -10); t:SetPoint("TOPRIGHT", -12, -10); t:SetJustifyH("LEFT")
    t:SetText(PSS:L("reportHint"))
    local link = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    link:SetSize(420, 20); link:SetPoint("TOPLEFT", 18, -32); link:SetAutoFocus(false)
    link:SetText(PSS.REPORT_URL)
    link:SetScript("OnTextChanged", function(self, user) if user then self:SetText(PSS.REPORT_URL); self:HighlightText() end end)
    link:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    link:SetScript("OnEscapePressed", function() f:Hide() end)
    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", 12, -58); sub:SetPoint("TOPRIGHT", -12, -58); sub:SetJustifyH("LEFT")
    sub:SetText(PSS:L("reportCode"))
    local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 12, -74); sf:SetPoint("BOTTOMRIGHT", -32, 40)
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true); eb:SetMaxLetters(0); eb:SetFontObject(ChatFontNormal); eb:SetWidth(400); eb:SetAutoFocus(false)
    eb:SetScript("OnEscapePressed", function() f:Hide() end)
    eb:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.code or ""); self:HighlightText() end end)
    sf:SetScrollChild(eb)
    f.eb = eb
    local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    close:SetSize(90, 22); close:SetPoint("BOTTOMRIGHT", -12, 10); close:SetText(CLOSE or "Close")
    close:SetScript("OnClick", function() f:Hide() end)
    if UISpecialFrames then table.insert(UISpecialFrames, "PetSkillScoutReport") end
  end
  f.code = code
  f.eb:SetText(code)
  f:Show(); if f.Raise then f:Raise() end
  f.eb:SetFocus(); f.eb:HighlightText()
end
