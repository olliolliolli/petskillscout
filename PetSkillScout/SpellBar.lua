-- Copyright (c) 2025-2026 DarthRev1. All rights reserved. See LICENSE.txt.
-- Your action bars (Settings > Hunter, on by default): when you learn a new
-- rank of a spell, every button with an older rank gets the new one; a
-- newly learned active spell goes into the first free slot of the main bar
-- (then the bottom left / bottom right bars). Only out of combat, with the
-- same actions as dragging a spell from the spellbook onto a button.
local PSS = PetSkillScout
PSS.SpellBar = {}
local SB = PSS.SpellBar

-- 1-120: the classic bars and pages; 145-180: Forever's bars 5-7 (MultiBar5-7,
-- pages 13-15 in Blizzard_ActionBar/Shared/MultiActionBars.lua).
local ACTION_SLOTS = 180
local FREE_ORDER = {}
for s = 1, 12 do FREE_ORDER[#FREE_ORDER + 1] = s end   -- main bar
for s = 61, 72 do FREE_ORDER[#FREE_ORDER + 1] = s end  -- bottom left
for s = 49, 60 do FREE_ORDER[#FREE_ORDER + 1] = s end  -- bottom right

local function DB() return PetSkillScoutDB or {} end
function SB:Enabled() return DB().spellBarAuto ~= false end
local function InCombat() return InCombatLockdown and InCombatLockdown() end
local function Call(f, ...)
  if type(f) ~= "function" then return nil end
  local r = {pcall(f, ...)}
  if not r[1] then return nil end
  return unpack(r, 2)
end
local function Plain(v) if PSS.IsSecret and PSS.IsSecret(v) then return nil end return v end

local BANK = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or "spell"
local ITEM_SPELL = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell

local function RankNum(sub) return type(sub) == "string" and tonumber(sub:match("(%d+)")) or 0 end

local function BookItem(i)
  local name, sub, id, isSpell = nil, nil, nil, true
  if C_SpellBook and C_SpellBook.GetSpellBookItemName then
    name, sub = Call(C_SpellBook.GetSpellBookItemName, i, BANK)
    local info = Call(C_SpellBook.GetSpellBookItemInfo, i, BANK)
    if type(info) == "table" then
      id = info.spellID or info.actionID
      if ITEM_SPELL and info.itemType and info.itemType ~= ITEM_SPELL then isSpell = false end
      if info.isPassive or info.isOffSpec then isSpell = false end
    end
  else
    name, sub = Call(GetSpellBookItemName, i, "spell")
    local kind, sid = Call(GetSpellBookItemInfo, i, "spell")
    id = sid
    if kind and kind ~= "SPELL" then isSpell = false end
  end
  name = Plain(name)
  if type(name) ~= "string" then return nil end
  local passive = not isSpell
  if not passive then
    if C_SpellBook and C_SpellBook.IsSpellBookItemPassive then
      passive = Call(C_SpellBook.IsSpellBookItemPassive, i, BANK) and true or false
    elseif IsPassiveSpell then
      passive = Call(IsPassiveSpell, i, "spell") and true or false
    end
  end
  return {index = i, name = name, rank = RankNum(Plain(sub)), id = id, passive = passive}
end

-- Highest rank of every active spell in your spellbook, by name.
function SB:Book()
  local best = {}
  for i = 1, 500 do
    local it = BookItem(i)
    if it and not it.passive then
      local cur = best[it.name]
      if not cur or it.rank > cur.rank then best[it.name] = it end
    end
  end
  return best
end

local function SpellNameRank(id)
  local name, sub
  if C_Spell and C_Spell.GetSpellName then name = Call(C_Spell.GetSpellName, id) else name = Call(GetSpellInfo, id) end
  if C_Spell and C_Spell.GetSpellSubtext then sub = Call(C_Spell.GetSpellSubtext, id)
  elseif GetSpellSubtext then sub = Call(GetSpellSubtext, id) end
  return Plain(name), RankNum(Plain(sub))
end

-- slot -> {name, rank} for spell buttons; false for empty slots.
function SB:Bars()
  local bars = {}
  for s = 1, ACTION_SLOTS do
    if not Call(HasAction, s) then bars[s] = false else
      local kind, id = Call(GetActionInfo, s)
      if kind == "spell" and id then
        local name, rank = SpellNameRank(id)
        if name then bars[s] = {name = name, rank = rank} end
      end
    end
  end
  return bars
end

-- The spell is picked up by its ID (spellbook positions move while the book
-- is rebuilt, e.g. on a spec switch: a stale position gave another spell) and
-- placed only when the cursor really holds that spell.
-- Is this spell (same rank or higher) on another button already, as a spell
-- or as the spell a macro casts? Looked up on the bars as they are now.
local function AlreadyOn(item, except)
  for s = 1, ACTION_SLOTS do
    if s ~= except then
      local kind, id = Call(GetActionInfo, s)
      kind, id = Plain(kind), Plain(id)
      if kind == "macro" and id then
        id = GetMacroSpell and Plain(Call(GetMacroSpell, id)) or nil
        kind = id and "spell" or nil
      end
      if kind == "spell" and id then
        if id == item.id then return s end
        local name, rank = SpellNameRank(id)
        if name == item.name and rank >= (item.rank or 0) then return s end
      end
    end
  end
end

-- isNew: a newly learned spell going to a free button; it is skipped when
-- the spell is on the bars already. (A new rank on a button that holds an
-- older rank of the same spell is always placed: two buttons of one spell
-- are your choice.)
-- What the helper and the game did lately, for /pss spellbar.
-- Kept in the saved variables too (read after a /reload when a button
-- changes by itself: who put what where).
SB.log = {}
local function Log(fmt, ...)
  -- Go on with the saved log of the last session instead of starting over.
  if #SB.log == 0 and PetSkillScoutDB and type(PetSkillScoutDB.spellBarLog) == "table" then
    SB.log = PetSkillScoutDB.spellBarLog
    table.insert(SB.log, "-- new session")
  end
  local ok, line = pcall(string.format, fmt, ...)
  table.insert(SB.log, string.format("%.1f %s", GetTime and GetTime() or 0, ok and line or fmt))
  if #SB.log > 400 then table.remove(SB.log, 1) end
  if PetSkillScoutDB then PetSkillScoutDB.spellBarLog = SB.log end
end
SB.Log = Log
function SB:Print()
  PSS:Print("spell bar helper: on=" .. tostring(self:Enabled()))
  for _, l in ipairs(self.log) do PSS:Print("  " .. l) end
end

local function Place(item, slot, isNew)
  if isNew and AlreadyOn(item, slot) then Log("skip %s: on the bars already", tostring(item.name)); return false end
  ClearCursor()
  if item.id then
    if C_Spell and C_Spell.PickupSpell then Call(C_Spell.PickupSpell, item.id) else Call(PickupSpell, item.id) end
  end
  local kind, _, _, cursorID = Call(GetCursorInfo)
  if not (kind == "spell" and item.id and Plain(cursorID) == item.id) then
    ClearCursor()
    return false
  end
  Call(PlaceAction, slot)
  ClearCursor()
  Log("placed %s (rank %s) on slot %d", tostring(item.name), tostring(item.rank), slot)
  return true
end

-- The game put a spell on a free button by itself (it does so for spells it
-- counts as newly learned, e.g. talent spells on a spec switch). When that
-- spell is on the bars already, the extra copy is taken off again.
function SB:Pushed(spellID, slot)
  spellID, slot = tonumber(spellID), tonumber(slot)
  if not (self:Enabled() and spellID and slot and slot >= 1 and slot <= ACTION_SLOTS) then return end
  local name, rank = SpellNameRank(spellID)
  local other = AlreadyOn({id = spellID, name = name, rank = rank}, slot)
  Log("game pushed %s (%d) to slot %d, also on %s", tostring(name), spellID, slot, tostring(other))
  if not other then return end
  -- The game sends the event first and fills the button up to a few seconds
  -- later (seen: 1.3 s): watch that button until the spell is there.
  self.watch = self.watch or {}
  self.watch[slot] = {id = spellID, name = name, untilT = (GetTime and GetTime() or 0) + 10}
  self:TakeOff(slot)
end

-- Take a watched extra copy off once it is really on the button.
function SB:TakeOff(slot)
  local w = self.watch and self.watch[slot]
  if not w then return end
  if (GetTime and GetTime() or 0) > w.untilT then self.watch[slot] = nil; return end
  local kind, id = Call(GetActionInfo, slot)
  if not (Plain(kind) == "spell" and Plain(id) == w.id) then return end -- not there yet
  if InCombat() then self.pushedOff = self.pushedOff or {}; self.pushedOff[slot] = w.id; return end
  self.watch[slot] = nil
  ClearCursor(); Call(PickupAction, slot); ClearCursor()
  Log("took the extra %s off slot %d", tostring(w.name), slot)
end

-- A spec switch rebuilds the spellbook and talent spells come and go: the
-- helper waits until it has settled.
local lastSpecSwitch = -1e9
local function SpecSwitchRecent()
  local now = GetTime and GetTime() or 0
  return now - lastSpecSwitch < 10
end

function SB:Update()
  if not self:Enabled() or InCombat() then self.pending = self:Enabled(); return 0 end
  if SpecSwitchRecent() then
    PSS:Soon("spellbar", function() SB:Update() end, 11)
    return 0
  end
  self.pending = false
  if not (PlaceAction and GetActionInfo) then return 0 end
  if GetCursorInfo and GetCursorInfo() then return 0 end -- you are dragging something
  local book, bars = self:Book(), self:Bars()
  local changed, onBar = 0, {}
  for s = 1, ACTION_SLOTS do
    local b = bars[s]
    if b then
      onBar[b.name] = true
      local top = book[b.name]
      -- Rank 0 on the button = its rank text not read yet: leave it.
      if top and b.rank > 0 and top.rank > b.rank and Place(top, s) then changed = changed + 1 end
    end
  end
  -- New spells: only ones learned since the addon last looked (a spell you
  -- took off your bars stays off).
  local db = DB()
  db.spellBarKnown = db.spellBarKnown or {}
  local key = (Call(UnitName, "player") or "?") .. "-" .. (Call(GetRealmName) or "")
  local known = db.spellBarKnown[key]
  local first = known == nil
  known = known or {}
  db.spellBarKnown[key] = known
  local names = {}
  for name in pairs(book) do
    if not first and not known[name] and not onBar[name] then names[#names + 1] = name end
    known[name] = true
  end
  table.sort(names)
  -- A spec switch brings "new" talent spells: the spec's own bars decide then.
  if PSS.SpecBars and PSS.SpecBars:Enabled() and PSS.SpecBars:Busy() then names = {} end
  for _, name in ipairs(names) do
    for _, s in ipairs(FREE_ORDER) do
      if bars[s] == false then
        if Place(book[name], s, true) then bars[s] = {name = name, rank = book[name].rank}; changed = changed + 1 end
        break
      end
    end
  end
  return changed
end

SB.frame = CreateFrame("Frame")
for _, e in ipairs({"LEARNED_SPELL_IN_TAB", "SPELLS_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "ACTIVE_TALENT_GROUP_CHANGED",
                    "SPELL_PUSHED_TO_ACTIONBAR", "ACTIONBAR_SLOT_CHANGED"}) do
  pcall(SB.frame.RegisterEvent, SB.frame, e)
end
SB.frame:SetScript("OnEvent", function(_, event, a, b)
  if event == "SPELL_PUSHED_TO_ACTIONBAR" then
    -- The button is filled right after the event: look a moment later.
    if C_Timer and C_Timer.After then C_Timer.After(0.1, function() pcall(SB.Pushed, SB, a, b) end)
    else pcall(SB.Pushed, SB, a, b) end
    return
  end
  if event == "ACTIVE_TALENT_GROUP_CHANGED" then lastSpecSwitch = GetTime and GetTime() or 0; Log("spec switch %s -> %s", tostring(b), tostring(a)) end
  if event == "ACTIONBAR_SLOT_CHANGED" then
    local slot = tonumber(a)
    if slot and slot >= 1 and slot <= ACTION_SLOTS and not SB.placing then
      local kind, id = Call(GetActionInfo, slot)
      kind, id = Plain(kind), Plain(id)
      local name = kind == "spell" and id and SpellNameRank(id) or nil
      if kind or not (SB.lastNil and SB.lastNil == (GetTime and GetTime() or 0)) then
        Log("slot %d now %s %s %s", slot, tostring(kind), tostring(id), tostring(name))
      end
      if not kind then SB.lastNil = GetTime and GetTime() or 0 end
      if SB.watch and SB.watch[slot] then pcall(SB.TakeOff, SB, slot) end
    end
    return
  end
  if event == "LEARNED_SPELL_IN_TAB" then Log("learned spell %s", tostring(a)) end
  if event == "PLAYER_REGEN_ENABLED" then
    local off = SB.pushedOff
    SB.pushedOff = nil
    for slot, id in pairs(off or {}) do pcall(SB.Pushed, SB, id, slot) end
  end
  if event == "PLAYER_REGEN_ENABLED" and not SB.pending then return end
  PSS:Soon("spellbar", function() SB:Update() end, 1)
end)
