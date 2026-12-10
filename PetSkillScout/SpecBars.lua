-- Copyright (c) 2025-2026 DarthRev1. All rights reserved. See LICENSE.txt.
-- Own action bars for each spec (dual spec). WoW: Forever keeps one set of
-- bars for both specs, so we keep a copy of every action slot per spec and,
-- after a spec switch, put the new spec's copy back on the bars (spells,
-- items, macros, equipment sets) the same way as dragging them there by hand.
-- The first time a spec is used it starts with a copy of the bars you had.
-- Also (own option): after a talent reset, spells you no longer know come off.
-- Off by default (it changes your action bars); never in combat.
local PSS = PetSkillScout
local SB = {}
PSS.SpecBars = SB

SB.SLOTS = 180 -- incl. Forever's bars 5-7 (slots 145-180)
local function DB() return PetSkillScoutDB end
local function Call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local r = {pcall(fn, ...)}
  if r[1] then return unpack(r, 2, 6) end
end
local function Plain(v)
  if PSS.IsSecret and PSS.IsSecret(v) then return nil end
  return v
end
local function InCombat() return InCombatLockdown and InCombatLockdown() end

function SB:Enabled() local d = DB(); return d and d.specBars == true end

function SB:Group()
  local g = C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup
    and Plain(Call(C_SpecializationInfo.GetActiveSpecGroup))
  if not g then g = Plain(Call(GetActiveTalentGroup)) end
  return tonumber(g) or 1
end

local function CharKey()
  return (Plain(Call(UnitName, "player")) or "?") .. "-" .. (Plain(Call(GetRealmName)) or "")
end

-- What is on a slot, in a form that can be put back: false = empty.
function SB:Read(slot)
  local t, id, sub = Call(GetActionInfo, slot)
  t, id, sub = Plain(t), Plain(id), Plain(sub)
  if not t then return false end
  if t == "macro" then
    local name, _, body = Call(GetMacroInfo, id)
    return {"macro", name, body}
  end
  return {t, id, sub}
end

local function Same(a, b)
  if a == false or b == false then return a == b end
  return a[1] == b[1] and a[2] == b[2]
end

-- Put one saved thing on the cursor. True when it is there.
local function Pickup(e)
  local t, id = e[1], e[2]
  if t == "spell" then
    if C_Spell and C_Spell.PickupSpell then Call(C_Spell.PickupSpell, id) else Call(PickupSpell, id) end
  elseif t == "item" then
    if C_Item and C_Item.PickupItem then Call(C_Item.PickupItem, id) else Call(PickupItem, id) end
  elseif t == "macro" then
    local idx = id and Call(GetMacroIndexByName, id)
    if idx and idx > 0 then Call(PickupMacro, idx) end
  elseif t == "equipmentset" then
    local setID = C_EquipmentSet and Call(C_EquipmentSet.GetEquipmentSetID, id)
    if setID then Call(C_EquipmentSet.PickupEquipmentSet, setID) end
  end
  return GetCursorInfo and Call(GetCursorInfo) ~= nil
end

function SB:Store()
  local d = DB()
  if not d then return nil end
  d.specBarSets = d.specBarSets or {}
  local k = CharKey()
  d.specBarSets[k] = d.specBarSets[k] or {}
  return d.specBarSets[k]
end

-- Copy of every slot for a spec.
function SB:Snapshot(group)
  local store = self:Store()
  if not store then return end
  local snap = {}
  for s = 1, self.SLOTS do snap[s] = self:Read(s) end
  store[group] = snap
  return snap
end

-- Put a spec's copy on the bars; slots that already match are left alone.
-- Returns how many slots changed.
function SB:Apply(snap)
  if not (snap and PlaceAction and PickupAction and ClearCursor) then return 0 end
  self.restoring = true
  local n = 0
  for s = 1, self.SLOTS do
    local want, cur = snap[s], self:Read(s)
    if want ~= nil and not Same(want, cur) then
      Call(ClearCursor)
      if want == false then
        Call(PickupAction, s)
        n = n + 1
      elseif Pickup(want) then
        Call(PlaceAction, s) -- a button that was taken goes onto the cursor ...
        n = n + 1
      end
      Call(ClearCursor)      -- ... and is dropped here
    end
  end
  self.restoring = false
  return n
end

-- After a switch: the new spec's own bars, or a copy of the bars you had.
function SB:Switched()
  if not self:Enabled() then self.switching = nil; return end
  if InCombat() then self.pending = true; return end
  self.pending = false
  local store = self:Store()
  local g = self:Group()
  if store and store[g] then
    self.last = self:Apply(store[g])
  else
    self:Snapshot(g)
    self.last = 0
  end
  self:Log("switched to spec %d", g)
  self.group = g
  self.switching = nil
  -- The game (and the spell bar helper) then learns the new spec's spells and
  -- may push them onto free buttons a moment later: for a few seconds no
  -- change is taken into the copy, and the copy is put back again.
  self.settling = true
  local function again(last)
    if not self:Enabled() then self.settling = nil; return end -- turned off meanwhile
    if not last and not self.settling then return end
    local st = self:Store()
    if st and st[g] and self:Group() == g and not InCombat() then self:Apply(st[g]) end
    if last then self.settling = nil; self.doneAt = GetTime and GetTime() or 0 end
  end
  if C_Timer and C_Timer.After then
    C_Timer.After(1, function() pcall(again, false) end)
    C_Timer.After(3, function() pcall(again, false) end)
    C_Timer.After(6, function() pcall(again, true) end)
  else
    self.settling = nil
  end
  self.doneAt = GetTime and GetTime() or 0
end

-- While a switch is under way (and a moment after) other modules leave the
-- bars alone (the spell bar helper does not place "new" spells then).
function SB:Busy()
  if self.switching or self.restoring or self.settling then return true end
  local now = GetTime and GetTime() or 0
  return self.doneAt ~= nil and now - self.doneAt < 3
end

-- Last things that happened, for /pss specbars.
SB.log = {}
function SB:Log(fmt, ...)
  local ok, line = pcall(string.format, fmt, ...)
  local t = GetTime and GetTime() or 0
  table.insert(self.log, string.format("%.1f %s", t - (self.doneAt or t), ok and line or fmt))
  if #self.log > 40 then table.remove(self.log, 1) end
end
function SB:Print()
  PSS:Print(string.format("spec bars: on=%s group=%s switching=%s settling=%s",
    tostring(self:Enabled()), tostring(self:Group()), tostring(self.switching), tostring(self.settling)))
  for _, l in ipairs(self.log) do PSS:Print("  " .. l) end
end

local function SpellOn(id, except)
  for s = 1, SB.SLOTS do
    if s ~= except then
      local t, sid = Call(GetActionInfo, s)
      if Plain(t) == "spell" and Plain(sid) == id then return s end
    end
  end
end

-- The game puts a spell on a free button by itself (SPELL_PUSHED_TO_ACTIONBAR:
-- the icon flies there, IconIntroAnimation.lua, and the button is filled
-- ~1.5 s later by C_SpellBook.SetBarSlotFromIntro) - talent spells each time
-- you come back to a spec. Option pushDedupe (on by default, on its own, not
-- tied to the spell bar helper or the spec bars): when that spell is on
-- another button already, the copy the game just made comes off again. Only
-- the button the game named, only when it is first filled, within 10 s:
-- a spell you put twice yourself is never touched. With the spec bars on,
-- anything pushed right after a switch comes off (the spec's own bars decide).
function SB:DedupeOn() local d = DB(); return d ~= nil and d.pushDedupe ~= false end
-- RevUI and PetSkillScout both loaded: one of them does it (PetSkillScout).
function SB:Yield()
  local O = rawget(_G, "Pet" .. "SkillScout")
  return O ~= nil and O ~= PSS and O.SpecBars ~= nil and O.SpecBars.DedupeOn ~= nil and O.SpecBars:DedupeOn() and true or false
end
local function PushLog(fmt, ...)
  SB:Log(fmt, ...)
  local L = PSS.SpellBar and PSS.SpellBar.Log
  if L then pcall(L, fmt, ...) end
end
local function Now() return GetTime and GetTime() or 0 end
local function CursorBusy() return Call(GetCursorInfo) ~= nil end
local function Base(id)
  local b = C_Spell and C_Spell.GetBaseSpell and Plain(Call(C_Spell.GetBaseSpell, id))
  return type(b) == "number" and b or id
end
-- Another "spell" button with this spell (its ID, its base spell).
local function OtherCopy(id, slot)
  local s = SpellOn(id, slot)
  if s then return s end
  local b = Base(id)
  if b ~= id then s = SpellOn(b, slot); if s then return s end end
  local F = C_ActionBar and C_ActionBar.FindSpellActionButtons
  if F then
    local list = Call(F, b)
    if type(list) == "table" then
      for _, x in ipairs(list) do
        x = Plain(x)
        if type(x) == "number" and x ~= slot then
          local t = Plain(Call(GetActionInfo, x))
          if t == "spell" then return x end
        end
      end
    end
  end
end
SB.pushWatch = {}
function SB:Pushed(spellID, slot, page)
  spellID, slot = tonumber(spellID), tonumber(slot)
  local cur = slot and Plain(Call(GetActionInfo, slot))
  PushLog("game pushed spell %s to slot %s (page %s), now %s, also on %s", tostring(spellID), tostring(slot),
    tostring(page), tostring(cur), tostring(spellID and slot and OtherCopy(spellID, slot)))
  if not (spellID and slot and slot >= 1 and slot <= self.SLOTS) then return end
  local recent = self:Enabled() and (self.switching or self.settling or (self.doneAt and Now() - self.doneAt < 30)) and true or false
  local dedupe = self:DedupeOn() and not self:Yield()
  if not (recent or dedupe) then return end
  self.pushWatch[slot] = {id = spellID, untilT = Now() + 10, recent = recent}
  -- The button is filled up to a few seconds after the event: look again
  -- (the slot change event does it too).
  local tries = 0
  local function poll()
    tries = tries + 1
    if not self.pushWatch[slot] then return end
    pcall(self.PushFilled, self, slot)
    if self.pushWatch[slot] and tries < 20 and C_Timer and C_Timer.After then C_Timer.After(0.5, poll) end
  end
  poll()
end
-- The watched button: decided once, when it is first filled.
function SB:PushFilled(slot)
  local w = self.pushWatch[slot]
  if not w then return end
  if not w.later and Now() > w.untilT then self.pushWatch[slot] = nil; return end
  local t, sid = Call(GetActionInfo, slot)
  t, sid = Plain(t), Plain(sid)
  if not t then return end -- not filled yet
  if not (t == "spell" and (sid == w.id or Base(sid or 0) == Base(w.id))) then
    self.pushWatch[slot] = nil -- something else is there now: not ours to touch
    return
  end
  if not w.decided then
    w.decided = true
    w.other = OtherCopy(sid, slot)
    if not (w.recent or w.other) then
      self.pushWatch[slot] = nil
      PushLog("kept spell %d on slot %d (a new spell)", sid, slot)
      return
    end
  end
  -- Not in combat and not while you hold something: after that.
  if InCombat() or CursorBusy() then
    w.later = true
    if not InCombat() and C_Timer and C_Timer.After then C_Timer.After(1, function() pcall(SB.PushFilled, SB, slot) end) end
    return
  end
  self.pushWatch[slot] = nil
  self.restoring = true
  Call(ClearCursor); Call(PickupAction, slot); Call(ClearCursor)
  self.restoring = false
  PushLog("took the extra spell %d off slot %d (also on %s)", sid, slot, tostring(w.other))
end

-- One slot changed by you (or the game): the current spec's copy follows.
function SB:SlotChanged(slot)
  if not self:Enabled() or self.restoring or self.switching or self.settling then return end
  local store = self:Store()
  local g = self.group or self:Group()
  if not (store and store[g]) then self:Snapshot(g); return end
  slot = tonumber(slot)
  if slot and slot >= 1 and slot <= self.SLOTS then
    store[g][slot] = self:Read(slot)
  elseif slot == 0 or slot == nil then
    self:Snapshot(g)
  end
end

-- Talents reset and learned anew (option pruneSpells, off by default): spells
-- you knew before the change and no longer know (the old build's talent
-- spells) come off the bars. Items, macros, pet spells and every spell you
-- still know stay where they are. It waits until all talent points are spent
-- (Forever's talents: C_ClassTalents.HasUnspentTalentPoints) or 30 s without a
-- talent change, and for a spec switch to settle; never in combat, never with
-- something on the cursor. Turning the option on cleans the bars at once.
function SB:PruneOn() local d = DB(); return d and d.pruneSpells == true end

local PLAYER_BANK = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
local PET_BANK = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet) or 1
-- Unknown = no way of reading it says known (an unsure answer keeps the button).
function SB:Known(id)
  local SBK = C_SpellBook
  local function yes(fn, ...) if type(fn) ~= "function" then return false end local v = Call(fn, ...); return v == nil or Plain(v) ~= false end
  if SBK then
    if SBK.IsSpellKnown and (yes(SBK.IsSpellKnown, id, PLAYER_BANK) or yes(SBK.IsSpellKnown, id, PET_BANK)) then return true end
    if SBK.IsSpellKnownOrInSpellBook and (yes(SBK.IsSpellKnownOrInSpellBook, id, PLAYER_BANK) or yes(SBK.IsSpellKnownOrInSpellBook, id, PET_BANK)) then return true end
  end
  if IsPlayerSpell and yes(IsPlayerSpell, id) then return true end
  if IsSpellKnown and yes(IsSpellKnown, id) then return true end
  -- A talent that replaces the spell on the button: the replacement counts.
  local over = C_Spell and C_Spell.GetOverrideSpell and Plain(Call(C_Spell.GetOverrideSpell, id))
  if over and over ~= id and self:Known(over) then return true end
  -- An older rank on the button while you know a newer one: the same spell by name.
  if not self.byName and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellInfo then
    local name = Plain(Call(C_Spell.GetSpellName, id))
    local info = name and Plain(Call(C_Spell.GetSpellInfo, name))
    local cur = type(info) == "table" and Plain(info.spellID)
    if cur and cur ~= id then
      self.byName = true
      local k = self:Known(cur)
      self.byName = nil
      if k then return true end
    end
  end
  -- Nothing to ask the game at all: keep it.
  return not (SBK and (SBK.IsSpellKnown or SBK.IsSpellKnownOrInSpellBook)) and not IsPlayerSpell and not IsSpellKnown
end

-- Spells on the bars you know now: remembered (never forgotten here), so a
-- prune takes off only what you knew before and lost with the talents.
SB.knownSet = {}
function SB:Remember()
  if not GetActionInfo then return end
  for s = 1, self.SLOTS do
    local t, id, sub = Call(GetActionInfo, s)
    t, id, sub = Plain(t), Plain(id), Plain(sub)
    if t == "spell" and type(id) == "number" and sub ~= "pet" and self:Known(id) then self.knownSet[id] = true end
  end
end

-- all = true: every unknown spell (turning the option on); else only the ones
-- you knew before. Pet spells (sub "pet": the pet is away, or another pet)
-- always stay. Returns how many came off (nil: not now, cursor busy).
function SB:Prune(all)
  if not (GetActionInfo and PickupAction and ClearCursor) or InCombat() then return 0 end
  if GetCursorInfo and Call(GetCursorInfo) ~= nil then return nil end
  self.restoring = true
  local n = 0
  for s = 1, self.SLOTS do
    local t, id, sub = Call(GetActionInfo, s)
    t, id, sub = Plain(t), Plain(id), Plain(sub)
    if t == "spell" and type(id) == "number" and sub ~= "pet" and (all or self.knownSet[id])
       and not self:Known(id) then
      Call(ClearCursor); Call(PickupAction, s); Call(ClearCursor)
      n = n + 1
    end
  end
  self.restoring = false
  if n > 0 then
    -- Own spec bars on: the copy of this spec follows.
    if self:Enabled() then self:Snapshot(self.group or self:Group()) end
    self:Log("took %d spells you no longer know off the bars", n)
    local text = PSS.L and PSS:L("pruneDone")
    if type(text) ~= "string" or text == "pruneDone" then text = "%d spells you no longer know were taken off the action bars." end
    if PSS.Print then pcall(PSS.Print, PSS, string.format(text, n)) end
  end
  return n
end

-- Talent points left to spend. Forever's talents are traits: the classic
-- GetUnspentTalentPoints does not exist there (only in the Cata talent frame).
local function Unspent()
  local CT = C_ClassTalents
  if CT and CT.HasUnspentTalentPoints then
    local has, a, b = Call(CT.HasUnspentTalentPoints)
    has = Plain(has)
    if has ~= nil then return has and math.max(1, (tonumber(Plain(a)) or 0) + (tonumber(Plain(b)) or 0)) or 0 end
  end
  local v = GetUnspentTalentPoints and Plain(Call(GetUnspentTalentPoints, false, false, SB:Group()))
  if v == nil then v = Plain(Call(UnitCharacterPoints, "player")) end
  return tonumber(v) or 0
end

-- A talent changed: look 2 s later (all points spent) and 31 s later (anyway).
function SB:TalentsChanged()
  if not self:PruneOn() then return end
  local now = GetTime and GetTime() or 0
  self.talentAt = now
  local function check(late, tries)
    if not self:PruneOn() then return end
    if InCombat() then self.prunePending = true; return end
    local t = GetTime and GetTime() or 0
    if late then
      if self.talentAt and t - self.talentAt < 30 then return end -- changed again meanwhile
    elseif Unspent() > 0 then
      return
    end
    -- A spec switch still settling (the game teaches its spells a few seconds
    -- later), or something on the cursor: look again shortly.
    if (self:Busy() or (GetCursorInfo and Call(GetCursorInfo) ~= nil)) and (tries or 0) < 10 and C_Timer and C_Timer.After then
      C_Timer.After(3, function() pcall(check, late, (tries or 0) + 1) end)
      return
    end
    self.prunePending = nil
    self:Prune()
    self:Remember()
  end
  if C_Timer and C_Timer.After then
    C_Timer.After(2, function() pcall(check, false) end)
    C_Timer.After(31, function() pcall(check, true) end)
  else
    pcall(check, false)
  end
end

-- The talent frame's button: the bars as they are now belong to the old spec.
if hooksecurefunc and C_SpecializationInfo and C_SpecializationInfo.SetActiveSpecGroup then
  hooksecurefunc(C_SpecializationInfo, "SetActiveSpecGroup", function()
    if not SB:Enabled() then return end
    SB:Snapshot(SB.group or SB:Group())
    SB.switching = true
    -- A cancelled switch never sends the event: stop waiting after a while.
    if C_Timer and C_Timer.After then C_Timer.After(20, function() if SB.switching then SB.switching = nil end end) end
  end)
end

if CreateFrame then
  local f = CreateFrame("Frame")
  for _, e in ipairs({"PLAYER_LOGIN", "ACTIVE_TALENT_GROUP_CHANGED", "ACTIONBAR_SLOT_CHANGED", "PLAYER_REGEN_ENABLED",
                      "SPELL_PUSHED_TO_ACTIONBAR", "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED"}) do
    pcall(f.RegisterEvent, f, e)
  end
  f:SetScript("OnEvent", function(_, event, a, b, c)
    if event == "PLAYER_LOGIN" then
      SB.group = SB:Group()
      -- What you know at login (the bars are filled a moment later).
      if C_Timer and C_Timer.After then C_Timer.After(5, function() pcall(SB.Remember, SB) end) else pcall(SB.Remember, SB) end
      if SB:Enabled() then
        local store = SB:Store()
        if store and not store[SB.group] then pcall(SB.Snapshot, SB, SB.group) end
      end
    elseif event == "ACTIVE_TALENT_GROUP_CHANGED" then
      pcall(SB.Switched, SB)
      -- The other talent set: its spells go only when each set keeps its own
      -- bars (else switching back would find them gone).
      if SB:Enabled() then pcall(SB.TalentsChanged, SB) end
    elseif event == "CHARACTER_POINTS_CHANGED" or event == "PLAYER_TALENT_UPDATE" or event == "TRAIT_CONFIG_UPDATED" then
      pcall(SB.TalentsChanged, SB)
    elseif event == "ACTIONBAR_SLOT_CHANGED" then
      local slot = tonumber(a)
      if slot and SB.pushWatch[slot] then pcall(SB.PushFilled, SB, slot) end
      pcall(SB.SlotChanged, SB, a)
    elseif event == "SPELL_PUSHED_TO_ACTIONBAR" then
      pcall(SB.Pushed, SB, a, b, c)
    elseif event == "PLAYER_REGEN_ENABLED" then
      if SB.pending then pcall(SB.Switched, SB) end
      if SB.prunePending and SB:PruneOn() then
        local all = SB.prunePending == "all"
        SB.prunePending = nil
        pcall(SB.Prune, SB, all); pcall(SB.Remember, SB)
      end
      for slot, w in pairs(SB.pushWatch) do if w.later then pcall(SB.PushFilled, SB, slot) end end
    end
  end)
end
