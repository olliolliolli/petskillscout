-- Copyright (c) 2025-2026 DarthRev1. All rights reserved. See LICENSE.txt.
-- PetSkillScout - WoW: Forever Interface 16001
-- Data-first helper. Never invents spawn coordinates or claims route/pathfinding.
local ADDON, PSS = ...
PSS = PSS or {}
_G.PetSkillScout = PSS
PSS.name = ADDON or "PetSkillScout"
PSS.loadStart = debugprofilestop and debugprofilestop() or nil
-- Author credit, shown in the window, the settings, the button tooltips and
-- once per version in chat. PetSkillScout is All Rights Reserved (LICENSE.txt):
-- copies must keep it.
PSS.AUTHOR = "DarthRev1"
PSS.HOME = "curseforge.com/wow/addons/petskillscout"
function PSS:Credit(short)
  local v = tostring(PSS.version or "")
  if short then return "by " .. PSS.AUTHOR end
  return "PetSkillScout " .. v .. "  ·  by " .. PSS.AUTHOR .. "  ·  " .. PSS.HOME
end
local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
PSS.version = (GetMeta and GetMeta(PSS.name, "Version")) or "3.7.247"
PSS.events = CreateFrame("Frame")
PSS.player = { faction = "Unknown", race = "Unknown", level = 1, zone = "Unknown", mapID = nil, x = nil, y = nil }
PSS.filters = { ability = "Bite", rank = 3, family = "All", minLevel = 1, maxLevel = 60 }
PSS.selected = nil
-- Raids are not open on WoW: Forever yet (only the pre-raid T0.5 set): raid
-- items, raid quests and the raid toggle stay hidden while this is false.
PSS.RAIDS_OPEN = false

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
end

-- WoW: Forever (12.x engine) returns some unit values as "secret": they can be
-- shown on widgets but comparing them, doing math on them or printing them throws.
function PSS.IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) == true
end

-- The game's own fonts (tooltips, chat, raid warnings) lack some glyphs that the
-- addon font has, e.g. the middle dot. Use plain equivalents there.
-- A secret value (unreadable to addons) becomes nil.
function PSS.Plain(v)
    if PSS.IsSecret and PSS.IsSecret(v) then return nil end
    return v
end

-- At most n bytes of s without cutting a UTF-8 character in half ("Ветробе?"):
-- a lead byte whose continuation bytes did not fit is dropped. Also repairs a
-- string that was cut that way before (n = nil).
function PSS.Cut(s, n)
  if type(s) ~= "string" then return s end
  if n and #s > n then s = s:sub(1, n) end
  local i = #s
  -- back over continuation bytes (10xxxxxx) to the lead byte
  local k = 0
  while i > 0 do
    local b = s:byte(i)
    if b < 128 then break end
    if b >= 192 then
      local need = b >= 240 and 3 or b >= 224 and 2 or 1
      if k < need then s = s:sub(1, i - 1) end
      break
    end
    k = k + 1
    i = i - 1
  end
  if i == 0 and k > 0 then s = "" end
  return s
end

function PSS:Safe(text)
    if type(text) ~= "string" then return text end
    text = text:gsub("%s*\194\183%s*", ", ")      -- middle dot
    text = text:gsub("\226\128\147", "-")         -- en dash
    text = text:gsub("\226\128\166", "...")       -- ellipsis
    text = text:gsub("\194\171", '"'):gsub("\194\187", '"') -- guillemets
    text = text:gsub("\195\151", "x")              -- multiplication sign
    return text
end

-- Runs fn once, a moment later, however often it is asked in between.
-- Blizzard fires layout hooks in bursts (and our own changes can trigger
-- them again); this keeps each burst to one pass instead of one per call.
-- Secure buttons must listen to both mouse down and up: the client runs the
-- action on the phase set by the "ActionButtonUseKeyDown" option (down by
-- default). This tells whether a PostClick belongs to the phase that ran it.
function PSS:ClickRan(down)
  local keyDown = true
  if GetCVarBool then
    local ok, v = pcall(GetCVarBool, "ActionButtonUseKeyDown")
    if ok and v ~= nil then keyDown = v and true or false end
  end
  return (down and true or false) == keyDown
end

-- Map pin drivers only need to run while the world map is open: a hidden
-- frame gets no OnUpdate at all, so they cost nothing the rest of the time.
local mapBound, mapHooked = {}, false
local function HookWorldMap()
  if mapHooked or not (WorldMapFrame and WorldMapFrame.HookScript) then return false end
  mapHooked = true
  -- Lay the pins out at once (this frame and the next, when the canvas has its
  -- size), not on the next 0.25 s tick: until then they stood where they were
  -- on the previous map and then jumped.
  local function now()
    for _, f in ipairs(mapBound) do
      local fn = f.pssTick or f:GetScript("OnUpdate")
      if fn and f:IsShown() then pcall(fn, f, 1) end
    end
  end
  local function soon()
    now()
    if C_Timer and C_Timer.After then C_Timer.After(0, now) end
  end
  PSS.MapPinsNow = soon
  WorldMapFrame:HookScript("OnShow", function() for _, f in ipairs(mapBound) do f:Show() end soon() end)
  WorldMapFrame:HookScript("OnHide", function() for _, f in ipairs(mapBound) do f:Hide() end end)
  if type(WorldMapFrame.OnMapChanged) == "function" and hooksecurefunc then
    pcall(hooksecurefunc, WorldMapFrame, "OnMapChanged", soon)
  end
  return true
end
function PSS:OnlyWithWorldMap(f)
  mapBound[#mapBound + 1] = f
  if HookWorldMap() or mapHooked then
    if not WorldMapFrame:IsShown() then f:Hide() end
  end
end
do
  local w = CreateFrame("Frame")
  w:RegisterEvent("PLAYER_ENTERING_WORLD")
  w:SetScript("OnEvent", function(self)
    if HookWorldMap() then
      for _, f in ipairs(mapBound) do f:SetShown(WorldMapFrame:IsShown()) end
      self:UnregisterAllEvents()
    end
  end)
end

-- fn, timed by /pss cpu while a check runs (free otherwise).
function PSS:Timed(key, fn)
  return function(...)
    local P = PSS.Profiler
    if not (P and P.cost and debugprofilestop) then return fn(...) end
    local t = debugprofilestop()
    local r = {fn(...)} -- keep the results (chat filters return them)
    P:Add(key, debugprofilestop() - t)
    return unpack(r)
  end
end

-- Run a frame's OnUpdate on a timer instead of every frame. Most of our
-- OnUpdate handlers only count time until their next pass; called 60-144
-- times a second that counting alone was most of the addon's CPU. The
-- handler gets the timer step as "elapsed"; a hidden frame is skipped, so
-- Show/Hide still switch it on and off.
function PSS:Every(frame, interval)
  local fn = frame and frame:GetScript("OnUpdate")
  if type(fn) ~= "function" or not (C_Timer and C_Timer.NewTicker) then return end
  frame:SetScript("OnUpdate", nil)
  frame.pssTick = fn
  frame.pssTicker = C_Timer.NewTicker(interval, function()
    if frame:IsShown() then
      local P = PSS.Profiler
      if P and P.cost and debugprofilestop then
        local t = debugprofilestop(); pcall(fn, frame, interval)
        P:Add((frame.GetName and frame:GetName() or "timer") .. " " .. tostring(frame.pssKey or ""), debugprofilestop() - t)
      else
        pcall(fn, frame, interval)
      end
    end
  end)
end

-- Hooks on Blizzard functions and scripts, timed by /pss cpu while a check
-- runs (named after the hooked function). Same as hooksecurefunc / HookScript.
local function HookName(a, b)
  if type(a) == "string" then return a end
  local n = type(a) == "table" and a.GetName and a:GetName()
  return (n or "?") .. ":" .. tostring(b)
end
function PSS.HookSecure(a, b, c)
  if type(a) == "string" then return hooksecurefunc(a, PSS:Timed("hook " .. HookName(a), b)) end
  return hooksecurefunc(a, b, PSS:Timed("hook " .. HookName(a, b), c))
end
function PSS.HookScript(f, script, fn)
  return f:HookScript(script, PSS:Timed("hook " .. HookName(f, script), fn))
end

local soonQueued = {}
function PSS:Soon(key, fn, delay)
  if soonQueued[key] then return end
  soonQueued[key] = true
  local function run()
    soonQueued[key] = nil
    local P = PSS.Profiler
    if P and P.cost and debugprofilestop then
      local t = debugprofilestop(); pcall(fn)
      P:Add("pass " .. tostring(type(key) == "string" and key or "bag"), debugprofilestop() - t)
    else pcall(fn) end
  end
  if C_Timer and C_Timer.After then C_Timer.After(delay or 0.1, run) else run() end
end

-- RevUI (the same author's theme addon, built from this theme code) takes
-- over the whole theme when it is loaded: PetSkillScout's own copy stays off.
function PSS:RevUILoaded()
    local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if not f then return false end
    local ok, r = pcall(f, "RevUI")
    return ok and r and true or false
end

function PSS:Print(msg)
    local prefix = "|cff70d6ffPetSkillScout|r: "
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(prefix .. PSS:Safe(tostring(msg)))
    elseif print then print("PetSkillScout: " .. tostring(msg)) end
end

function PSS:RefreshPlayer()
    local faction = SafeCall(UnitFactionGroup, "player")
    local raceName = SafeCall(UnitRace, "player")
    local level = SafeCall(UnitLevel, "player")
    local zone = SafeCall(GetRealZoneText) or SafeCall(GetZoneText) or "Unknown"
    local mapID = SafeCall(C_Map and C_Map.GetBestMapForUnit, "player")
    local pos
    if mapID and C_Map and C_Map.GetPlayerMapPosition then
        pos = SafeCall(C_Map.GetPlayerMapPosition, mapID, "player")
    end
    local x, y
    if pos and pos.GetXY then x, y = SafeCall(pos.GetXY, pos) end
    self.player.faction = faction or "Unknown"
    self.player.race = raceName or "Unknown"
    self.player.level = tonumber(level) or 1
    self.player.zone = zone or "Unknown"
    self.player.mapID = mapID
    self.player.x, self.player.y = x, y
    self:LearnZoneMap(mapID)
end

-- Zone name -> uiMapID. Classic zones come from the database; zones new in
-- Forever (e.g. Zephras Isle) are learned the first time the player is there.
function PSS:ZoneMapID(zone)
    if not zone then return nil end
    if not self.zoneMapIDs then
        self.zoneMapIDs = {}
        for _, b in ipairs(self.Beasts or {}) do
            if b.zone and b.mapID then self.zoneMapIDs[b.zone] = b.mapID end
        end
    end
    local learned = PetSkillScoutDB and PetSkillScoutDB.zoneMapIDs
    return self.zoneMapIDs[zone] or (learned and learned[zone])
end

function PSS:LearnZoneMap(mapID)
    if not (mapID and C_Map and C_Map.GetMapInfo and PetSkillScoutDB) then return end
    -- Walk up from sub-zones/caves to the zone map (UIMapType.Zone == 3).
    local id, guard = mapID, 0
    while id and guard < 6 do
        local info = SafeCall(C_Map.GetMapInfo, id)
        if not info then return end
        if info.mapType == 3 then
            PetSkillScoutDB.zoneMapIDs = PetSkillScoutDB.zoneMapIDs or {}
            if info.name and PetSkillScoutDB.zoneMapIDs[info.name] ~= id then
                PetSkillScoutDB.zoneMapIDs[info.name] = id
                self.zoneMapsChanged = true
            end
            return
        end
        if not info.mapType or info.mapType < 3 then return end
        id, guard = info.parentMapID, guard + 1
    end
end

function PSS:InitializeDB()
    if type(PetSkillScoutDB) ~= "table" then PetSkillScoutDB = {} end
    PetSkillScoutDB.language = PetSkillScoutDB.language or (({ukUA="uk",plPL="pl",deDE="de",frFR="fr",itIT="it",esES="es",esMX="es",ptBR="pt",ptPT="pt",ruRU="ru"})[GetLocale and GetLocale() or ""] or "en")
    PetSkillScoutDB.theme = (PetSkillScoutDB.theme == "classic" or PetSkillScoutDB.theme == "blizzard" or PetSkillScoutDB.theme == "moonglade" or PetSkillScoutDB.theme == "campfire") and PetSkillScoutDB.theme or "journal"
    PetSkillScoutDB.tracked = PetSkillScoutDB.tracked or {}
    -- 3.7.39: the network tab and network messages are opt-in now (once).
    if not PetSkillScoutDB.netOptIn then
        PetSkillScoutDB.netOptIn = true
        PetSkillScoutDB.netChatTab = nil
        if PetSkillScoutDB.syncNotify == "wanted" then PetSkillScoutDB.syncNotify = nil end
    end
    -- 3.7.52: blocked log restarts with per-path counts (once).
    -- 3.7.62: cause found (PetGuard range check in combat); log restarts to confirm.
    if not PetSkillScoutDB.blockedLogV3 then
        PetSkillScoutDB.blockedLogV3 = true
        PetSkillScoutDB.blockedLog = nil
    end
    if not PetSkillScoutDB.blockedLogV2 then
        PetSkillScoutDB.blockedLogV2 = true
        PetSkillScoutDB.blockedLog = nil
    end
    -- 3.7.43: grey quest pins are opt-in now (once).
    if not PetSkillScoutDB.greyPinsOptIn then
        PetSkillScoutDB.greyPinsOptIn = true
        PetSkillScoutDB.questPinsSkip = nil
    end
    -- Fields from older builds that are no longer used.
    PetSkillScoutDB.progress, PetSkillScoutDB.visited, PetSkillScoutDB.found = nil, nil, nil
    self.tracked = PetSkillScoutDB.tracked
    -- Builds before 1.1.0 saved the zone UID from creature GUIDs as the NPC ID.
    -- Drop those values once; correct IDs are re-learned when rares are seen.
    if not PetSkillScoutDB.observedIDsV2 then
        PetSkillScoutDB.observedCreatureIDs = nil
        PetSkillScoutDB.observedIDsV2 = true
    end
    -- 3.0.3: the rare alert sound (wolf howl) is on by default now.
    if not PetSkillScoutDB.howlV1 then
        PetSkillScoutDB.rareSound = nil
        PetSkillScoutDB.howlV1 = true
    end
    -- 3.7.197: everything that changes or adds to the game's own interface
    -- (game settings, action bars, tooltips, map pins, alerts, chat posts)
    -- is off unless the player switches it on. Options the player set
    -- themselves keep their value.
    -- 3.7.209: the rare alert (window + sound) is the addon's core and stays on
    -- by default for new players; saved choices are kept.
    if not PetSkillScoutDB.defaultsOffV1 then
        for _, k in ipairs({"plateStack", "spellBarAuto", "petBarAuto", "gearBagArrows", "gearTooltip", "gearQuest", "gearRolls", "shotTimer", "hawkTimer", "tooltip", "tooltipSkills", "tooltipSeen", "rareMapPins", "minimapPins", "questMinimap", "questObjPins", "questAlert", "questWorth", "rareChat", "rareTimerAlert", "announceOn", "announceRare", "announceRank", "announceMilestone", "petCareReminder", "guardSound", "showcaseShare"}) do
            if PetSkillScoutDB[k] == nil then PetSkillScoutDB[k] = false end
        end
        PetSkillScoutDB.defaultsOffV1 = true
    end
end

function PSS:IsTracked(beast)
    local key = type(beast) == "table" and beast.id or beast
    return key and PetSkillScoutDB and PetSkillScoutDB.tracked and PetSkillScoutDB.tracked[key] == true
end

function PSS:SetTracked(beast, value)
    local key = type(beast) == "table" and beast.id or beast
    if not key then return end
    PetSkillScoutDB.tracked = PetSkillScoutDB.tracked or {}
    PetSkillScoutDB.tracked[key] = value and true or nil
    self.tracked = PetSkillScoutDB.tracked
    if self.Map and self.Map.RefreshTrackedPins then self.Map:RefreshTrackedPins() end
end

function PSS:Open()
    if self.UI and self.UI.Toggle then self.UI:Toggle() end
end

SLASH_PETSKILLSCOUT1 = "/petskills"
SLASH_PETSKILLSCOUT2 = "/pss"
function PSS.PlateMap()
    -- Names only (positions of nameplate parts cannot be measured on this
    -- client): every frame and text under the plate, with alpha and text.
    local pl = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
    if not pl and C_NamePlate and C_NamePlate.GetNamePlates then pl = C_NamePlate.GetNamePlates()[1] end
    if not pl then PSS:Print("no nameplate on screen") return end
    local n = 0
    local function key(o) return tostring((o.GetParentKey and o:GetParentKey()) or o:GetName() or o:GetObjectType()) end
    local function walk(fr, path, depth)
        if depth > 5 or n > 40 then return end
        for _, r in ipairs({fr:GetRegions()}) do
            if r:GetObjectType() == "Texture" and key(fr) == "PlayerLevelDiffFrame" then
                local okV, cr, cg, cb = pcall(r.GetVertexColor, r)
                local okA, at = pcall(r.GetAtlas, r)
                PSS:Print(string.format("   badge tex %s atlas %s colour %s %s %s", key(r), tostring(okA and at), tostring(cr), tostring(cg), tostring(cb)))
            end
            if r:GetObjectType() == "FontString" and n <= 40 then
                n = n + 1
                local okT, t = pcall(r.GetText, r)
                local txt = okT and (issecretvalue and issecretvalue(t) and "<secret>" or tostring(t)) or "?"
                PSS:Print(string.format("%s.%s text '%s' a=%.2f", path, key(r), txt, (r.GetAlpha and r:GetAlpha()) or 0))
                local okC, cr, cg, cb = pcall(r.GetTextColor, r)
                if okC and cr then PSS:Print(string.format("   colour %s %s %s", tostring(cr), tostring(cg), tostring(cb))) end
            end
        end
        for _, c in ipairs({fr:GetChildren()}) do
            n = n + 1
            if n <= 40 then
                PSS:Print(string.format("%s>%s a=%.2f eff=%.2f shown=%s ignoreParentAlpha=%s", path, key(c), (c.GetAlpha and c:GetAlpha()) or 0,
                    (c.GetEffectiveAlpha and c:GetEffectiveAlpha()) or 0, tostring(c.IsShown and c:IsShown()), tostring(c.IsIgnoringParentAlpha and c:IsIgnoringParentAlpha())))
            end
            walk(c, path .. ">" .. key(c), depth + 1)
        end
    end
    walk(pl.UnitFrame or pl, "UF", 0)
end
SlashCmdList.PETSKILLSCOUT = function(msg)
    local rawMsg = msg or ""
    msg = rawMsg:lower()
    if msg:match("^gearwhy") then
        if PSS.Gear and PSS.Gear.Why then PSS.Gear:Why(rawMsg:match("(|c.-|r)") or rawMsg:match("(|H.-|h)")) end
        return
    end
    if msg == "gearlog" then
        if PetSkillScoutDB then PetSkillScoutDB.gearModelLog = {} end
        PSS:Print("gear model log cleared: open the Gear tab, then /reload")
        return
    end
    if msg == "spellbar" then
        if PSS.SpellBar then PSS.SpellBar:Print() end
        return
    end
    if msg == "specbars" then
        if PSS.SpecBars then PSS.SpecBars:Print() end
        return
    end
    if msg == "tashkal" then
        if PSS.Tashkal then PSS.Tashkal:Debug() else PSS:Print("Tashkal.lua is not loaded: restart the game (a /reload does not load new files).") end
        return
    end
    if msg == "gamepad" then
        if PSS.Gamepad then PSS.Gamepad:Print() end
        return
    end
    if msg == "skills" then
        -- Skill lines the addon sees (quests needing Cooking, Fishing... and crafted gear).
        local W = PSS.QuestWorth
        local list = {}
        for line, rank in pairs(W and W:Skills() or {}) do
            if type(line) == "number" then list[#list + 1] = tostring((W.SKILL_EN or {})[line] or line) .. " " .. tostring(rank) end
        end
        table.sort(list)
        -- Raw sources, to see where each skill comes from.
        if type(GetProfessions) == "function" then
            local idx = {GetProfessions()}
            for i = 1, 6 do
                if idx[i] and GetProfessionInfo then
                    local n, _, rank, maxr, _, _, line = GetProfessionInfo(idx[i])
                    PSS:Print(string.format("  GetProfessions[%d]: %s %s/%s line %s", i, tostring(n), tostring(rank), tostring(maxr), tostring(line)))
                end
            end
        end
        if type(GetNumSkillLines) == "function" and GetSkillLineInfo then
            local parts = {}
            for i = 1, (GetNumSkillLines() or 0) do
                local n, header, _, rank = GetSkillLineInfo(i)
                if n and not header then parts[#parts + 1] = tostring(n) .. " " .. tostring(rank) end
            end
            PSS:Print("  skill list: " .. table.concat(parts, ", "))
        end
        PSS:Print("skills: " .. (#list > 0 and table.concat(list, ", ") or "none") ..
            " (GetProfessions " .. tostring(type(GetProfessions) == "function") .. ", skill list " ..
            tostring(type(GetSkillLineInfo) == "function") .. ")")
        return
    end
    if msg == "questdone" then
        local W = PSS.QuestWorth
        if not W then return end
        local got = W:LoadCompleted()
        local n = 0
        for _ in pairs(PetSkillScoutDB.questDone or {}) do n = n + 1 end
        PSS:Print(string.format("questdone: %d from the server now, %d completed quests known", got, n))
        return
    end
    if msg == "questwhy" then
        if PSS.QuestWorth then PSS.QuestWorth:Why(4) end
        return
    end
    if msg == "questsrc" then
        -- Where quest pins come from on the current map: the game's list or the database.
        local mapID = PSS.Nav and PSS.Nav:PlayerPos()
        local W = PSS.QuestWorth
        local game = W and mapID and W:GameAvailable(mapID)
        local n = 0
        for _ in pairs(game or {}) do n = n + 1 end
        PSS:Print(string.format("questsrc: map %s, C_QuestLine %s, game list %s quests", tostring(mapID),
            tostring(C_QuestLine and C_QuestLine.GetAvailableQuestLines ~= nil), game and n or "none"))
        return
    end
    if msg == "pinsreset" then
        if PSS.QuestPins then PSS.QuestPins:ResetHidden() end
        PSS:Print(PSS:L("qPinsReset"))
        return
    end
    if msg == "holidays" then
        if PSS.Holidays then PSS.Holidays:Print() end
        return
    end
    if msg:sub(1, 9) == "raresound" then
        if PSS.RarePets then PSS.RarePets:SoundTest((msg:sub(10):gsub("^%s+", ""))) end
        return
    end
    if msg == "feedcheck" then
        if PSS.PetCare then PSS.PetCare:FeedCheck() end
        return
    end
    if msg == "roles" then
        -- What the client says about group roles (Forever check).
        for _, u in ipairs({"player", "party1", "party2", "party3", "party4"}) do
            local okE, e = pcall(UnitExists, u)
            if okE and e then
                local ok, r = pcall(UnitGroupRolesAssigned, u)
                PSS:Print(string.format("roles: %s %s = %s (ok=%s)", u, tostring(UnitName and PSS.Plain(UnitName(u))), tostring(PSS.Plain(r)), tostring(ok)))
            end
        end
        if GetLFGRoles then
            local ok, a1, a2, a3, a4 = pcall(GetLFGRoles)
            PSS:Print("roles: GetLFGRoles " .. tostring(ok) .. " " .. tostring(a1) .. " " .. tostring(a2) .. " " .. tostring(a3) .. " " .. tostring(a4))
        end
        PSS:Print("roles: LFGList " .. tostring(C_LFGList ~= nil) .. " active=" .. tostring(C_LFGList and C_LFGList.HasActiveEntryInfo and select(2, pcall(C_LFGList.HasActiveEntryInfo))))
        PSS:Print("roles: GetLFGMode " .. tostring(GetLFGMode ~= nil) .. " inLFG=" .. tostring(IsInGroup and LE_PARTY_CATEGORY_INSTANCE and select(2, pcall(IsInGroup, LE_PARTY_CATEGORY_INSTANCE))))
        return
    end
    if msg == "turnin" then
        -- What the client says about quests on the map you stand in (Forever check).
        local api = C_QuestLog
        local mapID = C_Map and C_Map.GetBestMapForUnit and PSS.Plain(C_Map.GetBestMapForUnit("player"))
        if not (api and api.GetQuestsOnMap and mapID) then PSS:Print("turnin: no GetQuestsOnMap") return end
        local ok, list = pcall(api.GetQuestsOnMap, mapID)
        PSS:Print("turnin: map " .. tostring(mapID) .. " ok=" .. tostring(ok) .. " quests=" .. tostring(ok and type(list) == "table" and #list or list))
        for i, q in ipairs(ok and type(list) == "table" and list or {}) do
            if i > 12 then break end
            local done = api.IsComplete and select(2, pcall(api.IsComplete, q.questID))
            PSS:Print(string.format("  %s complete=%s x=%s y=%s indicator=%s", tostring(q.questID), tostring(done), tostring(q.x), tostring(q.y), tostring(q.isMapIndicatorQuest)))
        end
        return
    end
    if msg == "announce" then
        if PSS.Announce then PSS.Announce:SendLast() end
        return
    end
    if msg == "netlist" then
        -- Network members as whisper targets, and who the server said is not online.
        local N = PSS.Net
        if not N then return end
        PSS:Print("netlist: list API " .. tostring(type(ListChannelByName) == "function") .. ", my name " ..
            tostring(GetUnitName and GetUnitName("player", true)) .. ", realm " ..
            tostring(GetNormalizedRealmName and GetNormalizedRealmName()))
        local idx = N.DisplayIndex and N:DisplayIndex()
        PSS:Print("netlist: channel list index " .. tostring(idx) .. ", roster read " ..
            tostring(N.ReadRoster and N:ReadRoster(idx)))
        local n = 0
        for who, m in pairs(N.members or {}) do
            n = n + 1
            local bad = N.unreachable and N.unreachable[who]
            PSS:Print(string.format("  %s -> [%s]%s", who, tostring(m.target), bad and "  NOT FOUND" or ""))
        end
        for who in pairs(N.unreachable or {}) do
            if not (N.members and N.members[who]) then PSS:Print("  " .. who .. "  NOT FOUND (dropped)") end
        end
        PSS:Print("netlist: " .. n .. " members")
        return
    end
    if msg == "netdiag" then
        if PSS.Sync and PSS.Sync.Diag then PSS.Sync:Diag() end
        return
    end
    if msg == "chatdebug" then
        -- Chat windows: index, name, docked, shown, tab position (for bug reports).
        local LY = PSS.Layout
        if LY then
            if LY.PlaceCombatTab then LY.PlaceCombatTab() end
            PSS:Print("tabs: chat theme " .. tostring(LY.applied and LY.applied.chat) .. " error " .. tostring(LY.tabError))
        end
        for i = 1, tonumber(NUM_CHAT_WINDOWS) or 10 do
            local cf, tab = _G["ChatFrame" .. i], _G["ChatFrame" .. i .. "Tab"]
            local ok, name, _, _, _, _, _, shown, _, docked = pcall(GetChatWindowInfo, i)
            if ok and name and name ~= "" then
                local p, rel, rp, x, y
                if tab and tab.GetPoint then p, rel, rp, x, y = tab:GetPoint(1) end
                PSS:Print(string.format("%d %s docked=%s(%s) shown=%s tab=%s %s %s %.0f %.0f", i, tostring(name),
                    tostring(docked), tostring(cf and cf.isDocked), tostring(shown), tostring(p),
                    tostring(rel and rel.GetName and rel:GetName()), tostring(rp), x or 0, y or 0))
            end
        end
        PSS:Print("PetSkillScout " .. tostring(PSS.version))
        return
    end
    if msg == "stableslots" then
        if PSS.Stable then PSS.Stable:InspectSlots() end
    elseif msg == "stabledebug" then
        if PSS.Stable then PSS.Stable:Debug(); PSS.Stable:InspectUI() end
    elseif msg == "petdebug" then
        if PSS.MyPet and PSS.MyPet.Debug then PSS.MyPet:Debug() end
    elseif msg == "arrow" then
        if PSS.Nav then PSS.Nav:ClearTarget() end
    elseif msg == "tooltip" then
        PetSkillScoutDB.tooltip = PetSkillScoutDB.tooltip == false
        PSS:Print("Tooltip: " .. (PetSkillScoutDB.tooltip and "on" or "off"))
    elseif msg == "mapdebug" then
        if PSS.RareMap then PSS.RareMap:Debug() end
    elseif msg == "guardtest" or msg == "guardtest aggro" then
        if PSS.PetGuard then PSS.PetGuard:Test(msg == "guardtest aggro" and "aggro" or "fall") end
    elseif msg == "raretest" then
        if PSS.RareAlert then PSS.RareAlert:Test() end
    elseif msg == "settings" or msg == "config" or msg == "options" then
        if PSS.UI and PSS.UI.Open then PSS.UI:Open("settings") end
    elseif msg == "rares" then
        if PSS.UI and PSS.UI.Open then PSS.UI:Open("rares") end
    elseif msg == "pet" then
        if PSS.UI and PSS.UI.Open then PSS.UI:Open("pet") end
    elseif msg == "route" then
        if PSS.UI and PSS.UI.Open then PSS.UI:Open("route") end
    elseif msg == "route next" or msg == "next" then
        if PSS.Route and not PSS.Route:Go() then PSS:Print(PSS:L("routeNothing")) end
    elseif msg == "move" or msg == "unlock" then
        if PSS.Layout then PSS.Layout:Unlock(not PSS.Layout.unlocked) end
    elseif msg == "ammo" then
        if PSS.Ammo then PSS.Ammo:Report() end
    elseif msg == "passport" or msg == "card" then
        if PSS.UI and PSS.UI.ShowPassport then PSS.UI:Create(); PSS.UI:ShowPassport() end
    elseif msg == "share" then
        if PSS.PetLink then PSS.PetLink:Share() end
    elseif msg == "cdm" then
        -- Cooldown Manager state (theme debugging).
        PSS:Print("cooldownViewerEnabled = " .. tostring(GetCVar and GetCVar("cooldownViewerEnabled")))
        for _, n in ipairs({"EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer"}) do
            local v = _G[n]
            if not v then PSS:Print(n .. ": missing") else
                local x, y = v:GetCenter()
                local par = v:GetParent()
                PSS:Print(string.format("  own alpha %.2f, parent %s alpha %.2f", v:GetAlpha() or 0,
                    tostring(par and (par:GetName() or par:GetObjectType())), par and par:GetEffectiveAlpha() or -1))
                PSS:Print(string.format("%s: shown %s visible %s alpha %.2f %dx%d at %s,%s strata %s level %s items %d", n,
                    tostring(v:IsShown()), tostring(v:IsVisible()), v:GetEffectiveAlpha() or 0, v:GetWidth() or 0, v:GetHeight() or 0,
                    tostring(x and math.floor(x)), tostring(y and math.floor(y)), tostring(v:GetFrameStrata()), tostring(v:GetFrameLevel()),
                    select("#", v:GetChildren())))
            end
        end
    elseif msg == "platemap" then
        local okM, errM = pcall(PSS.PlateMap)
        if not okM then PSS:Print("map error: " .. tostring(errM)) end
    elseif msg == "plates" then
        local P, S = PSS.Plates, PSS.Skin
        PSS:Print(string.format("plates on %s, theme active %s, option skinPlates %s, extras %s",
            tostring(P and P.on), tostring(S and S.active), tostring(PetSkillScoutDB.skinPlates), tostring(PetSkillScoutDB.plateExtras)))
        local list = C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}
        PSS:Print("plates on screen: " .. #list)
        local okM, errM = pcall(PSS.PlateMap)
        if not okM then PSS:Print("map error: " .. tostring(errM)) end
        for i, pl in ipairs(list) do
            if i > 3 then break end
            local uf = pl.UnitFrame or pl
            local okF, forb = pcall(uf.IsForbidden, uf)
            local hb = rawget(uf, "healthBar") or rawget(uf, "HealthBar")
            PSS:Print(string.format("  %d: unit %s forbidden %s healthBar %s", i, tostring(rawget(pl, "namePlateUnitToken")),
                tostring(okF and forb), tostring(hb and (hb:GetName() or "yes"))))
            if hb then
                local t = hb.GetStatusBarTexture and hb:GetStatusBarTexture()
                local okT, tex = pcall(t and t.GetTexture or function() end, t)
                local okA, atl = pcall(t and t.GetAtlas or function() end, t)
                local e = PSS.Plates.extra and PSS.Plates.extra[uf]
                PSS:Print(string.format("     bar visible %s %dx%d tex %s atlas %s | unit %s | extras %s pct '%s' | skinned %s",
                    tostring(hb:IsVisible()), hb:GetWidth() or 0, hb:GetHeight() or 0, tostring(okT and tex), tostring(okA and atl),
                    tostring(PSS.Plates.plateUnit and PSS.Plates.plateUnit[uf]), tostring(e ~= nil), tostring(e and e.pct:GetText()),
                    tostring(PSS.Skin.BackdropOf and PSS.Skin:BackdropOf(hb) ~= nil)))
                local kids = {}
                for _, c in ipairs({uf:GetChildren()}) do kids[#kids + 1] = tostring(c:GetName() or (c.GetDebugName and c:GetDebugName()) or c:GetObjectType()) end
                PSS:Print("     children: " .. table.concat(kids, ", "):sub(1, 220))
            end
        end
    elseif msg == "aim" then
      -- Careful Aim as the gear comparison sees it.
      local G = PSS.Gear
      local pct = G and G.CarefulAimPct and G:CarefulAimPct() or 0
      PSS:Print(string.format("Careful Aim: %d%% of Intellect -> attack power%s", pct,
        pct == 0 and " (talent not found or not learned)" or ""))
      local d = G and G.aimDiag
      if d then
        PSS:Print(string.format("rank %s / %s, spell %s, text: %s", tostring(d.rank), tostring(d.maxRank),
          tostring(d.spellID), tostring(d.desc)))
      end
    elseif msg == "inv diag" then
      local keys = {"PADDUP", "PADDDOWN", "PAD1", "PAD2", "PAD3", "PAD4"}
      local out = {}
      for _, k in ipairs(keys) do out[#out + 1] = k .. "=" .. tostring(GetBindingAction(k, true)) end
      local I = PSS.Inventory
      local line = "inv: pad " .. tostring(InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled())
        .. " owns " .. tostring(I and I.Owns and I:Owns()) .. " | " .. table.concat(out, " ")
        .. " | " .. tostring(I and I.Diag and I:Diag())
      PSS:Print(line); PetSkillScoutDB.invDiag = line
    elseif msg == "gp tip" then
      local GT = PSS.GamepadTheme
      local c = _G.GameTooltipDefaultContainer
      local u = PSS.Layout and PSS.Layout.units or {}
      local p1, r1, p2, x1, y1
      if c then p1, r1, p2, x1, y1 = c:GetPoint(1) end
      local t1, tr = GameTooltip:GetPoint(1)
      local out = string.format("pad %s active %s combat %s | container %s %s>%s.%s %s,%s | pet %s %s player %s | tip %s>%s",
        tostring(GT and GT.Pad and GT.Pad()), tostring(GT and GT.active), tostring(InCombatLockdown()),
        tostring(c ~= nil), tostring(p1), tostring(r1 and r1.GetName and r1:GetName()), tostring(p2), tostring(x1), tostring(y1),
        tostring(u.pet ~= nil), tostring(u.pet and u.pet:IsVisible()), tostring(u.player and u.player:IsVisible()),
        tostring(t1), tostring(tr and tr.GetName and tr:GetName()))
      PSS:Print(out); PetSkillScoutDB.gpTip = out
    elseif msg == "tip diag" then
      PSS.tipDiag = not PSS.tipDiag
      PSS:Print("tooltip diag " .. (PSS.tipDiag and "on: hover an item and wait" or "off"))
      if not PSS.tipDiagHooked and GameTooltip then
        PSS.tipDiagHooked = true
        GameTooltip:HookScript("OnHide", function()
          if not PSS.tipDiag then return end
          local st = debugstack and debugstack(2, 12, 0) or "?"
          PSS:Print("tooltip hidden by: " .. st)
          PetSkillScoutDB.tipDiag = st
        end)
        hooksecurefunc(GameTooltip, "Hide", function()
          if not PSS.tipDiag then return end
          local st = debugstack and debugstack(2, 12, 0) or "?"
          PSS:Print("GameTooltip:Hide from: " .. st)
          PetSkillScoutDB.tipDiagHide = st
        end)
      end
    elseif msg == "tabtrace" then
      -- Records the chat tabs frame by frame after the next tab click (where
      -- each tab is, and which game functions ran), into PetSkillScoutDB.tabTrace.
      local log, frame, tracer = {}, 0, PSS.tabTracer
      PetSkillScoutDB.tabTrace = log
      local function Snap(tag)
        local parts = {tag, "f" .. frame}
        for i = 1, tonumber(NUM_CHAT_WINDOWS) or 10 do
          local t = _G["ChatFrame" .. i .. "Tab"]
          if t and t:IsVisible() then
            parts[#parts + 1] = string.format("%d:%.0f,%.0f,w%.0f,a%.2f", i, t:GetLeft() or -1, t:GetBottom() or -1, t:GetWidth() or 0, t:GetEffectiveAlpha() or 0)
          end
        end
        log[#log + 1] = table.concat(parts, " ")
      end
      if not tracer then
        tracer = CreateFrame("Frame"); PSS.tabTracer = tracer
        for _, fn in ipairs({"FCF_Tab_OnClick", "FCFDock_SelectWindow", "FCFDock_UpdateTabs", "FCFTab_UpdateColors", "FCF_DockUpdate"}) do
          if type(_G[fn]) == "function" then hooksecurefunc(fn, function()
            if tracer.armed then tracer.armed = false; tracer.on = true; tracer.start() end
            if tracer.on then tracer.snap(fn) end
          end) end
        end
        tracer:SetScript("OnUpdate", function(self)
          if not self.on then return end
          frame = frame + 1; self.snap("frame")
          if frame > 40 then self.on = false; PSS:Print("tabtrace: saved, do /reload") end
        end)
      end
      tracer.snap = Snap
      tracer.start = function() frame = 0; Snap("start") end
      tracer.on = false
      tracer.armed = true
      PSS:Print("tabtrace: now click another chat tab once")
    elseif msg == "chat diag" then
      local out = {}
      local function P(t) out[#out + 1] = t; PSS:Print(t) end
      local function D(n)
        local f = _G[n]
        if not f then P(n .. " nil"); return end
        local pts = {}
        for i = 1, (f.GetNumPoints and f:GetNumPoints() or 0) do
          local a1, r, a2, x, y = f:GetPoint(i)
          pts[#pts + 1] = string.format("%s>%s.%s %.0f,%.0f", tostring(a1), r and r.GetName and (r:GetName() or "?") or "nil", tostring(a2), x or 0, y or 0)
        end
        P(string.format("%s shown %s top %.0f bottom %.0f h %.0f scale %.2f strata %s lvl %s | %s", n, tostring(f:IsShown()),
          f:GetTop() or -1, f:GetBottom() or -1, f:GetHeight() or 0, f:GetEffectiveScale() or 0, tostring(f:GetFrameStrata()),
          tostring(f:GetFrameLevel()), table.concat(pts, "; ")))
      end
      P("gamepad active " .. tostring(PSS.GamepadTheme and PSS.GamepadTheme.active))
      for _, n in ipairs({"GeneralDockManager", "GeneralDockManagerScrollFrame", "GeneralDockManagerScrollFrameChild",
        "ChatFrame1", "ChatFrame1Background", "PetSkillScoutChatPanel"}) do D(n) end
      for i = 1, tonumber(NUM_CHAT_WINDOWS) or 10 do
        local cf = _G["ChatFrame" .. i]
        if cf and _G["ChatFrame" .. i .. "Tab"] and _G["ChatFrame" .. i .. "Tab"]:IsShown() then
          P(string.format("cf%d docked %s static %s sel %s", i, tostring(cf.isDocked), tostring(cf.isStaticDocked),
            tostring(SELECTED_CHAT_FRAME == cf)))
          D("ChatFrame" .. i .. "Tab")
        end
      end
      for i = 1, 3 do
        local tab = _G["ChatFrame" .. i .. "Tab"]
        local fs = tab and (tab.GetFontString and tab:GetFontString() or tab.Text or _G["ChatFrame" .. i .. "TabText"])
        if fs then
          local a1, r, a2, x, y = fs:GetPoint(1)
          P(string.format("tab%d w %.0f | text '%s' w %.0f str %.0f np %d %s>%s.%s %.0f,%.0f font %s", i, tab:GetWidth() or 0,
            tostring(fs:GetText()), fs:GetWidth() or 0, fs:GetStringWidth() or 0, fs:GetNumPoints() or 0, tostring(a1),
            r and r.GetName and (r:GetName() or "?") or "nil", tostring(a2), x or 0, y or 0, tostring(select(2, fs:GetFont()))))
          for _, k in ipairs({"Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight"}) do
            local t = tab[k] or _G[tab:GetName() .. k]
            if t then P(string.format("  %s w %.0f shown %s", k, t:GetWidth() or 0, tostring(t:IsShown()))) end
          end
        end
      end
      PetSkillScoutDB.chatDiag = out
    elseif msg == "hawk" then
        if PSS.HawkTimer and PSS.HawkTimer.Diag then PSS.HawkTimer:Diag() end
    elseif msg == "menu" then
        -- First buttons of the game menu and their pictures (theme debugging).
        local gm = _G.GameMenuFrame
        if not (gm and gm:IsShown()) then PSS:Print("open the game menu (Esc) first, then type it") else
            local nb = 0
            local function walk(fr, depth)
                if depth > 4 or nb >= 2 then return end
                for _, c in ipairs({fr:GetChildren()}) do
                    if nb >= 2 then return end
                    if c.GetObjectType and c:GetObjectType() == "Button" and c.GetFontString and c:GetFontString() then
                        nb = nb + 1
                        PSS:Print(string.format("button %d: %s %s", nb, tostring(c:GetName() or "-"), tostring(c:GetText())))
                        local k = 0
                        for _, r in ipairs({c:GetRegions()}) do
                            if r.GetObjectType and r:GetObjectType() == "Texture" and k < 10 then
                                k = k + 1
                                local okA, atlas = pcall(r.GetAtlas, r)
                                local okT, tex = pcall(r.GetTexture, r)
                                PSS:Print(string.format("  tex %d: %s %s a=%.2f shown=%s %dx%d %s %s", k,
                                    tostring(r:GetName() or (r.GetParentKey and r:GetParentKey()) or "-"), tostring(r:GetDrawLayer()),
                                    r:GetAlpha() or 0, tostring(r:IsShown()), r:GetWidth() or 0, r:GetHeight() or 0,
                                    tostring(okA and atlas or ""), tostring(okT and tex or "")))
                            end
                        end
                        for _, g in ipairs({"GetNormalTexture", "GetPushedTexture", "GetHighlightTexture"}) do
                            local ok, t = pcall(c[g], c)
                            if ok and t then
                                local okA, atlas = pcall(t.GetAtlas, t)
                                PSS:Print(string.format("  %s: a=%.2f %s", g, t:GetAlpha() or 0, tostring(okA and atlas or "")))
                            end
                        end
                    end
                    walk(c, depth + 1)
                end
            end
            walk(gm, 0)
            if nb == 0 then PSS:Print("no text buttons found in the game menu") end
        end
    elseif msg == "char" then
        -- Character window pictures still visible, saved for the developer.
        local f = _G.CharacterFrame
        if not (f and f:IsShown()) then PSS:Print("open the character window first") else
            local SK = PSS.Skin
            if SK and SK.CharacterPanel then
                local ok, err = pcall(SK.CharacterPanel)
                PSS:Print("character theme pass: " .. (ok and "ok" or tostring(err)))
            end
            local out = {}
            local function walk(fr, path, depth)
                if depth > 8 or #out >= 400 then return end
                for _, r in ipairs({fr:GetRegions()}) do
                    if r.GetObjectType and r:GetObjectType() == "Texture" and r:IsVisible() and (r:GetAlpha() or 0) > 0.05 then
                        local okA, atlas = pcall(r.GetAtlas, r)
                        local okT, tex = pcall(r.GetTexture, r)
                        out[#out + 1] = string.format("%s | %s | %dx%d | %s | %s %s", path, tostring(r:GetName() or "-"),
                            r:GetWidth() or 0, r:GetHeight() or 0, tostring(r:GetDrawLayer()),
                            tostring(okA and atlas or ""), tostring(okT and tex or ""))
                    end
                end
                for _, c in ipairs({fr:GetChildren()}) do
                    if c:IsVisible() then
                        local key
                        for kk, vv in pairs(fr) do if vv == c and type(kk) == "string" then key = kk break end end
                        walk(c, path .. ">" .. tostring(c:GetName() or key or c:GetObjectType()), depth + 1)
                    end
                end
            end
            walk(f, "CharacterFrame", 0)
            PetSkillScoutDB.diagChar = out
            PSS:Print(#out .. " pictures saved. Do /reload so the developer can read them.")
        end
    elseif msg == "book" then
        -- Pictures of the open book window (theme debugging).
        local f = _G.ItemTextFrame
        local SK = PSS.Skin
        PSS:Print("theme active " .. tostring(SK and SK.active) .. ", last window error: " .. tostring(SK and SK.lastError))
        if SK and SK.ItemTextPage and f and f:IsShown() then
            local ok, err = pcall(SK.ItemTextPage)
            PSS:Print("book theme pass: " .. (ok and "ok" or tostring(err)))
        end
        if not (f and f:IsShown()) then PSS:Print("open a book first") else
            local n = 0
            local function walk(fr, path, depth)
                if depth > 6 or n >= 30 then return end
                for _, r in ipairs({fr:GetRegions()}) do
                    if r.GetObjectType and r:GetObjectType() == "Texture" and n < 30 then
                        n = n + 1
                        local okA, atlas = pcall(r.GetAtlas, r)
                        local okT, tex = pcall(r.GetTexture, r)
                        PSS:Print(string.format("%d. %s %s %dx%d a=%.2f %s %s", n, path, tostring(r:GetName() or "-"),
                            r:GetWidth() or 0, r:GetHeight() or 0, r:GetAlpha() or 0, tostring(r:GetDrawLayer()),
                            tostring(okA and atlas or "") .. " " .. tostring(okT and tex or "")))
                    end
                end
                for _, c in ipairs({fr:GetChildren()}) do walk(c, path .. ">" .. tostring(c:GetName() or c:GetObjectType()), depth + 1) end
            end
            walk(f, "ItemTextFrame", 0)
        end
    elseif msg == "under" then
        -- Frames under the mouse (hover the problem spot, type it in chat).
        -- GetMouseFoci returns one table of frames on this client.
        local list = GetMouseFoci and GetMouseFoci() or {GetMouseFocus and GetMouseFocus()}
        if type(list) ~= "table" then list = {list} end
        if type(list[1]) == "table" and not list[1].GetName and type(list[1][1]) == "table" then list = list[1] end
        local f = list[1]
        local n = 0
        while f and n < 6 do
            local nm = f.GetName and f:GetName() or "?"
            PSS:Print(string.format("%d. %s  strata %s level %s mouse %s", n + 1, tostring(nm),
                tostring(f.GetFrameStrata and f:GetFrameStrata()), tostring(f.GetFrameLevel and f:GetFrameLevel()),
                tostring(f.IsMouseEnabled and f:IsMouseEnabled())))
            f = f.GetParent and f:GetParent()
            n = n + 1
        end
        if n == 0 then PSS:Print("nothing under the mouse") end
        -- Pictures of the frame under the mouse (theme debugging).
        local top = list[1]
        if top and top.GetRegions then
            local k = 0
            for _, r in ipairs({top:GetRegions()}) do
                if r.GetObjectType and r:GetObjectType() == "Texture" and k < 12 then
                    k = k + 1
                    local okA, atlas = pcall(r.GetAtlas, r)
                    local okT, tex = pcall(r.GetTexture, r)
                    PSS:Print(string.format("  tex %d: %s %s a=%.2f shown=%s %s %s", k, tostring(r:GetName() or (r.GetParentKey and r:GetParentKey()) or "-"),
                        tostring(r:GetDrawLayer()), r:GetAlpha() or 0, tostring(r:IsShown()),
                        tostring(okA and atlas or ""), tostring(okT and tex or "")))
                end
            end
        end
    elseif msg == "tracker" then
        -- Quest tracker blocks: position, size and visibility (gaps hunt).
        local root = _G.ObjectiveTrackerFrame
        local n = 0
        local function walk(fr, depth)
            if type(fr) ~= "table" or depth > 7 or not fr.GetChildren or n >= 40 then return end
            for _, c in ipairs({fr:GetChildren()}) do
                local h = rawget(c, "HeaderText")
                if type(h) == "table" or rawget(c, "questID") ~= nil and c:GetObjectType() ~= "Button" then
                    n = n + 1
                    local top = c.GetTop and c:GetTop()
                    local txt = type(h) == "table" and h.GetText and h:GetText() or "-"
                    PSS:Print(string.format("%d. %s q=%s shown=%s vis=%s a=%.2f top=%s h=%s %s", n, tostring(c:GetName() or "?"),
                        tostring(rawget(c, "questID")), tostring(c:IsShown()), tostring(c:IsVisible()), c:GetEffectiveAlpha() or -1,
                        top and string.format("%.0f", top) or "nil", string.format("%.0f", c:GetHeight() or 0), tostring(txt):sub(1, 30)))
                end
                walk(c, depth + 1)
            end
        end
        if root then walk(root, 1) else PSS:Print("no ObjectiveTrackerFrame") end
        if n == 0 then PSS:Print("no tracker blocks found") end
    elseif msg == "bars" then
        if PSS.Layout and PSS.Layout.SideDiag then PSS.Layout.SideDiag() end
    elseif msg == "cpu login" then
        -- Measure the first 30 s after the next login / reload.
        PetSkillScoutDB.cpuAtLogin = true
        PSS:Print("CPU check will run for 30 s after the next /reload or login.")
    elseif msg == "cpu" then
        if PSS.Profiler then PSS.Profiler:Start() end
    elseif msg == "postcard" then
        -- (a preview of the Christmas postcard; remembers nothing, not in the help)
        if PSS.Postcard then PSS.Postcard:Show() end
    elseif msg == "fps" or msg:match("^fps %d+$") then
        if PSS.Profiler then PSS.Profiler:Fps(msg:match("%d+")) end
    elseif msg == "net" or msg == "network" then
        if PSS.UI and PSS.UI.Open then PSS.UI:Open("network") end
    elseif msg == "quests" or msg == "quest" then
        if PSS.UI and PSS.UI.Open then PSS.UI:Open("quests") end
    elseif msg == "collection" or msg == "looks" then
        if PSS.UI and PSS.UI.Open then PSS.UI:Open("collection") end
    elseif msg == "queue" then
        if PSS.Queue then
            if PSS.Queue.mine then PSS.Queue:Leave() elseif PSS.Queue.near then PSS.Queue:Join(PSS.Queue.near) end
        end
    elseif msg == "scan" then
        -- Refresh silently; the addon only posts its startup command hint to chat.
        PSS:RefreshPlayer()
    else
        PSS:Open()
    end
end

-- Diagnostics: name the function if the client ever blocks this addon.
local blockWatch = CreateFrame("Frame")
blockWatch.pssNoProfile = true -- (/pss cpu leaves it alone: its stack must be the game's)
pcall(blockWatch.RegisterEvent, blockWatch, "ADDON_ACTION_FORBIDDEN")
pcall(blockWatch.RegisterEvent, blockWatch, "ADDON_ACTION_BLOCKED")
local blockSeen = {}
blockWatch:SetScript("OnEvent", function(_, event, addon, func)
  if addon ~= PSS.name then return end
  -- Counted per function for the next check of the saved data.
  if PetSkillScoutDB then
    local log = PetSkillScoutDB.blockedLog or {}
    local e = log[tostring(func)] or {n = 0}
    e.n = e.n + 1
    local st = debugstack and debugstack(2, 12, 8)
    if not e.stack then e.stack = st end
    -- Every distinct call path with its own count and times (up to 8): the
    -- first stack alone hid what is blocked later in another place.
    if st then
      e.paths = e.paths or {}
      local p = e.paths[st]
      if not p then
        local n = 0
        for _ in pairs(e.paths) do n = n + 1 end
        if n < 8 then p = {n = 0, first = time and time() or 0}; e.paths[st] = p end
      end
      if p then p.n = p.n + 1; p.last = time and time() or 0; p.combat = InCombatLockdown and InCombatLockdown() or false end
    end
    log[tostring(func)] = e
    PetSkillScoutDB.blockedLog = log
  end
  if tostring(func):find("SendChatMessage") and PetSkillScoutDB then PetSkillScoutDB.announceBlocked = true end
  if blockSeen[tostring(func)] then return end
  blockSeen[tostring(func)] = true
  PSS:Print("blocked: " .. tostring(func) .. " (" .. tostring(event) .. ") - please report this")
end)

PSS.events:RegisterEvent("ADDON_LOADED")
PSS.events:RegisterEvent("PLAYER_ENTERING_WORLD")
PSS.events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
PSS.events:RegisterEvent("PLAYER_LEVEL_UP")
PSS.events:SetScript("OnEvent", function(_, event, addon)
    if event == "ADDON_LOADED" and addon == PSS.name then
        PSS:InitializeDB()
        PSS:RefreshPlayer()
        if PSS.CreateLauncher then PSS:CreateLauncher() end
        PSS:Print(PSS:L("loaded"))
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_LEVEL_UP" then
        PSS:RefreshPlayer()
        if PSS.UI and PSS.UI.Refresh then PSS.UI:Refresh() end
    end
end)

-- Which action the game blocked (shown as "PetSkillScout has been blocked"):
-- kept for the developer (the last 20, with the time); printed once per
-- function by blockWatch above - never a line per press (a report: chat spam
-- in combat with a pet attack macro).
do
  local f = CreateFrame("Frame")
  f.pssNoProfile = true
  for _, e in ipairs({"ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN"}) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, e, addon, func)
    if addon ~= "PetSkillScout" then return end
    local line = (date and date("%H:%M:%S") or "") .. " " .. e .. " " .. tostring(func)
    if PetSkillScoutDB then
      PetSkillScoutDB.blocked = PetSkillScoutDB.blocked or {}
      table.insert(PetSkillScoutDB.blocked, 1, line)
      while #PetSkillScoutDB.blocked > 20 do table.remove(PetSkillScoutDB.blocked) end
    end
  end)
end
