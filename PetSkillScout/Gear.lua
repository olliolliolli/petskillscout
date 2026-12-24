-- Copyright (c) 2025-2026 DarthRev1. All rights reserved. See LICENSE.txt.
-- Gear advisor for hunters (WoW Forever): best items per slot for a spec,
-- upgrades for the current level, where to get them and the gain over what
-- is equipped now.
-- Candidates and sources: PSS.GearData (wow-classic-items, MIT, see GearData.lua).
-- Stats: the real WoW Forever stats are read from the item in game
-- (GetItemStats); the Classic numbers are only a fallback until the item is
-- cached, and for equip effects the client does not report.
-- Stat weights are estimates (no official Forever numbers exist yet).
local PSS = PetSkillScout
PSS.Gear = {}
local G = PSS.Gear

local function Secret(v) return PSS.IsSecret and PSS.IsSecret(v) end
local function Plain(v) if Secret(v) then return nil end return v end
local function Pack(...) return {n = select("#", ...), ...} end
local function Call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local r = Pack(pcall(fn, ...))
  if not r[1] then return nil end
  return unpack(r, 2, r.n)
end
local function L(k) return PSS:L(k) end

-- Specs and weights (attack-power equivalents) -----------------------------
G.SPECS = {"BM", "MM", "SV"}
-- An item's value is the sum of weight x amount over every stat
-- it has; the weights are our own, in ranged attack power:
-- * agi: 2 ranged AP plus the crit it gives; crit / hit / haste per 1 %.
-- * int: 15 mana each, valued like mp5 over a fight (Careful Aim is added
--   on top from your rank, see G:CarefulAimPct); spi: mostly out-of-combat
--   regeneration; res: per point of any resistance.
G.WEIGHTS = {
  MM = {agi = 2.6, ap = 1.0, rap = 1.0, map = 0.1, crit = 28, hit = 22, haste = 16, int = 0.5, spi = 0.15, sta = 0.4,
    str = 0.1, armor = 0.01, mp5 = 1.5, res = 0.05},
  BM = {agi = 2.5, ap = 1.05, rap = 1.0, map = 0.1, crit = 24, hit = 22, haste = 15, int = 0.6, spi = 0.15, sta = 0.4,
    str = 0.1, armor = 0.01, mp5 = 2.0, res = 0.05},
  -- Survival on Forever is a melee spec first (Raptor Strike, Mongoose Bite,
  -- Strider Kick, auto attack), the bow second: its weights are in MELEE
  -- attack power. Strength = 1 melee AP; agility = 1 melee AP + 2 ranged AP
  -- (worth less here) + crit; attack power on items counts for both.
  SV = {agi = 2.4, ap = 1.4, rap = 0.4, map = 1.0, crit = 26, hit = 22, haste = 15, int = 0.3, spi = 0.15, sta = 0.4,
    str = 1.0, armor = 0.01, mp5 = 1.0, res = 0.05},
}
-- A change under 0.5 % of the equipped item's value is no change.
G.MIN_UPGRADE = 0.005
-- BM and MM fight at range: their melee weapon damage counts for little.
-- Survival's melee weapon makes its auto attack and every melee strike (the
-- weapon's damage is in Raptor Strike, Mongoose Bite, Strider Kick): its main
-- stat; the ranged weapon comes second.
G.RANGED_DPS = {MM = 14, BM = 14, SV = 6}
G.MELEE_DPS = {MM = 1.2, BM = 1.2, SV = 20}
-- Off hand: only its auto attacks, at half damage (no special attack uses it):
-- 14 attack power per DPS of white damage, halved.
G.OFFHAND_DPS = {MM = 0.6, BM = 0.6, SV = 7}

-- Slots shown in the tab, with the inventory slot of each.
G.SLOTS = {
  {key = "head", inv = 1, kinds = {"head"}},
  {key = "neck", inv = 2, kinds = {"neck"}},
  {key = "shoulder", inv = 3, kinds = {"shoulder"}},
  {key = "back", inv = 15, kinds = {"back"}},
  {key = "chest", inv = 5, kinds = {"chest"}},
  {key = "wrist", inv = 9, kinds = {"wrist"}},
  {key = "hands", inv = 10, kinds = {"hands"}},
  {key = "waist", inv = 6, kinds = {"waist"}},
  {key = "legs", inv = 7, kinds = {"legs"}},
  {key = "feet", inv = 8, kinds = {"feet"}},
  {key = "finger1", inv = 11, kinds = {"finger"}, pair = "finger2"},
  {key = "finger2", inv = 12, kinds = {"finger"}, pair = "finger1"},
  {key = "trinket1", inv = 13, kinds = {"trinket"}, pair = "trinket2"},
  {key = "trinket2", inv = 14, kinds = {"trinket"}, pair = "trinket1"},
  {key = "mainhand", inv = 16, kinds = {"twohand", "mainhand", "onehand"}},
  {key = "offhand", inv = 17, kinds = {"onehand", "offhand"}},
  {key = "ranged", inv = 18, kinds = {"ranged"}},
}
G.DUAL_WIELD_LEVEL = 20

-- Data index ---------------------------------------------------------------
local byId, bySlot
-- Quest rewards of WoW Forever (ATT, QuestDB / QuestItems) that the classic
-- item list lacks: new Forever items like Master Hunter's Wand. Inventory type
-- (Enum.InventoryType) -> slot kind and equip location.
local INV = {[1] = {"head", "INVTYPE_HEAD"}, [2] = {"neck", "INVTYPE_NECK"}, [3] = {"shoulder", "INVTYPE_SHOULDER"},
  [5] = {"chest", "INVTYPE_CHEST"}, [20] = {"chest", "INVTYPE_ROBE"}, [6] = {"waist", "INVTYPE_WAIST"},
  [7] = {"legs", "INVTYPE_LEGS"}, [8] = {"feet", "INVTYPE_FEET"}, [9] = {"wrist", "INVTYPE_WRIST"},
  [10] = {"hands", "INVTYPE_HAND"}, [11] = {"finger", "INVTYPE_FINGER"}, [12] = {"trinket", "INVTYPE_TRINKET"},
  [13] = {"onehand", "INVTYPE_WEAPON"}, [21] = {"mainhand", "INVTYPE_WEAPONMAINHAND"},
  [22] = {"offhand", "INVTYPE_WEAPONOFFHAND"}, [17] = {"twohand", "INVTYPE_2HWEAPON"},
  [15] = {"ranged", "INVTYPE_RANGED"}, [26] = {"ranged", "INVTYPE_RANGEDRIGHT"},
  [16] = {"back", "INVTYPE_CLOAK"}}
local function AddQuestRewards()
  local items, quests = PSS.QuestItems, PSS.QuestDB
  if not (items and quests) then return end
  local GC = PSS.GearCompare
  -- Class rewards: an item given by a class quest of another class (the T0.5
  -- sets of shamans, rogues, druids...) is that class's, even where the same
  -- item is also listed under a quest without a class (the Alliance versions
  -- of the T0.5 quests have none in the data).
  local hunterItem, otherItem = {}, {}
  for _, r in pairs(quests) do
    if type(r.cl) == "table" and type(r.i) == "table" then
      local hunter = false
      for _, c in ipairs(r.cl) do if c == 3 then hunter = true end end
      for _, id in ipairs(r.i) do
        if hunter then hunterItem[id] = true else otherItem[id] = true end
      end
    end
  end
  for qid, r in pairs(quests) do
    -- Class quests of other classes: no.
    local forUs = true
    if type(r.cl) == "table" then
      forUs = false
      for _, c in ipairs(r.cl) do if c == 3 then forUs = true end end
    end
    if forUs and type(r.i) == "table" then
      for _, id in ipairs(r.i) do
        local it = items[id]
        local inv = it and INV[it.inv]
        -- The same reward from the other faction's quest: one more source.
        local have = byId[id]
        if have and have.questReward then
          local dup = false
          for _, x in ipairs(have.src) do if x.t == "q" and x.n == r.n and x.f == r.s then dup = true end end
          if not dup then table.insert(have.src, {t = "q", n = r.n, f = r.s, id = qid}) end
          if have.fac and r.s ~= have.fac then have.fac = nil end
        end
        -- Only items ATT describes (name, item level) and that are not
        -- encrypted in the game; they arrive with the data updates.
        if inv and not byId[id] and not (otherItem[id] and not hunterItem[id]) and (it.q or 0) >= 2 and type(it.n) == "string" and it.n ~= "" and it.il then
          local ok, from = true, nil
          if GC and GC.Usable then ok, from = GC:Usable(it.c, it.sc, inv[2]) end
          if ok then
            local lvl = math.max(r.l or 1, from or 0)
            local rec = {id = id, n = it.n, slot = inv[1], q = it.q, lvl = lvl, req = lvl, st = {}, fac = r.s,
              src = {{t = "q", n = r.n, f = r.s, id = qid}}, forever = true, questReward = true,
              -- Quests of a raid (QuestDB d=2): only with raids included.
              raid = r.d == 2 or nil}
            byId[id] = rec
            bySlot[rec.slot] = bySlot[rec.slot] or {}
            table.insert(bySlot[rec.slot], rec)
          end
        end
      end
    end
  end
end
local function Index()
  if byId then return end
  byId, bySlot = {}, {}
  -- GearForever: the items WoW Forever added under its own IDs (ATT), no stats
  -- of their own: the game gives them (forever = true, like quest rewards).
  for _, list in ipairs({PSS.GearData or {}, PSS.CraftData or {}, PSS.GearForever or {}}) do
    for _, rec in ipairs(list) do
      if not byId[rec.id] then
        byId[rec.id] = rec
        bySlot[rec.slot] = bySlot[rec.slot] or {}
        table.insert(bySlot[rec.slot], rec)
      end
    end
  end
  pcall(AddQuestRewards)
  -- BiS items the lists above lack, and the faction of one-side BiS items.
  local B = PSS.GearBiS or {}
  for id, it in pairs(B.items or {}) do
    if not byId[id] and it.slot then
      local rec = {id = id, n = it.n, slot = it.slot, kind = it.kind, lvl = it.lvl, req = it.lvl, q = it.q, st = {},
        forever = true, pvp = it.pvp, src = it.src or {{t = "b"}}}
      byId[id] = rec
      bySlot[rec.slot] = bySlot[rec.slot] or {}
      table.insert(bySlot[rec.slot], rec)
    end
  end
  for id, f in pairs(B.fac or {}) do
    if byId[id] and not byId[id].fac then byId[id].fac = f end
  end
  -- WoW Forever replaced some classic rewards with its own items of the same
  -- name (the T0.5 sets: Beastmaster's Cap 22013 -> 226887): the classic item
  -- is no longer given.
  local foreverNames = {}
  for _, rec in pairs(byId) do
    if rec.forever then foreverNames[rec.slot .. ":" .. rec.n] = true end
  end
  for _, rec in pairs(byId) do
    if not rec.forever and foreverNames[rec.slot .. ":" .. rec.n] then rec.replaced = true end
  end
  -- Vendors from ATT (VendorDB): where the vendor stands, and the reputation
  -- the item needs (Revered with League of Arathor...), for every item.
  local V = PSS.VendorDB or {}
  local f = G.PlayerFaction and G.PlayerFaction()
  local mine = (f == "Horde" and "H") or (f == "Alliance" and "A") or nil
  for id, rec in pairs(byId) do
    -- (what an earlier build of the index took from a vendor)
    if rec.vendorSet then
      rec.vendor, rec.vendorSet = nil, nil
      if rec.repFromVendor then rec.rep, rec.rr, rec.repFromVendor = nil, nil, nil end
      if rec.facFromVendor then rec.fac, rec.facFromVendor = nil, nil end
    end
    local v = V[id]
    -- Your side's vendor: h = the Horde one; an item only the other side sells
    -- has no vendor for you (and is not offered when vendors are its only source).
    if v and mine == "H" and type(v.h) == "table" then v = v.h end
    if v and v.side and mine and v.side ~= mine then
      local onlyVendors = rec.src and #rec.src > 0
      for _, s in ipairs(rec.src or {}) do if s.t ~= "v" then onlyVendors = false end end
      if onlyVendors and not rec.fac then rec.fac, rec.facFromVendor, rec.vendorSet = v.side, true, true end
      v = nil
    end
    if v then
      rec.vendor, rec.vendorSet = v, true
      if v.rep and not rec.rep then
        local val = v.rep[2] or 0
        rec.rep = v.rep[1]
        rec.rr = val >= 42000 and 7 or val >= 21000 and 6 or val >= 9000 and 5 or val >= 3000 and 4 or nil
        rec.repFromVendor = true
      end
    end
  end
end
function G.PlayerFaction()
  local p = PSS.player and PSS.player.faction
  if p == "Alliance" or p == "Horde" then return p end
  if not UnitFactionGroup then return nil end
  local ok, f = pcall(UnitFactionGroup, "player")
  if ok and type(f) == "string" and not (PSS.IsSecret and PSS.IsSecret(f)) then return f end
end
-- Faction name: our list first, then the game.
function G:RepName(fid)
  if self.REP_NAMES[fid] then return self.REP_NAMES[fid] end
  local fn = C_Reputation and C_Reputation.GetFactionDataByID
  if fn then
    local ok, d = pcall(fn, fid)
    if ok and type(d) == "table" and d.name then return d.name end
  end
  if GetFactionInfoByID then
    local ok, name = pcall(GetFactionInfoByID, fid)
    if ok and name then return name end
  end
  return "#" .. fid
end
function G:Get(id) Index(); return byId[id] end
-- Built again on the next use (tests; the vendor side follows your faction).
function G:ResetIndex() byId, bySlot = nil, nil end

-- Settings -----------------------------------------------------------------
local function DB() return PetSkillScoutDB or {} end
-- Talent tree with the most points (hunter trees: 1 Beast Mastery,
-- 2 Marksmanship, 3 Survival); nil below 5 points or on a tie. Cached until
-- the talents change.
local SPEC_BY_TAB = {"BM", "MM", "SV"}
local talentSpec
-- Points per hunter tree: Forever's talents are traits - the active set's
-- config, its tree, one group per talent tree (skill line 50 Beast Mastery,
-- 163 Marksmanship, 51 Survival) and the points spent in each.
local SKILL_SPEC = {[50] = "BM", [163] = "MM", [51] = "SV"}
local function TraitPoints()
  local S, TR = C_SpecializationInfo, C_Traits
  if not (S and TR and S.GetCombatConfigIDForSpecGroup and TR.GetConfigInfo and TR.GetGroupDisplayInfoByTreeID
    and TR.GetGroupCurrencyInfo) then return nil end
  local group = S.GetActiveSpecGroup and Plain(Call(S.GetActiveSpecGroup)) or 1
  local configID = Plain(Call(S.GetCombatConfigIDForSpecGroup, group))
  if type(configID) ~= "number" then return nil end
  local info = Call(TR.GetConfigInfo, configID)
  local treeID = type(info) == "table" and type(info.treeIDs) == "table" and Plain(info.treeIDs[1])
  if type(treeID) ~= "number" then return nil end
  local disp = Call(TR.GetGroupDisplayInfoByTreeID, treeID)
  if type(disp) ~= "table" then return nil end
  local ids = {}
  for _, d in ipairs(disp) do if type(d) == "table" and Plain(d.groupID) then ids[#ids + 1] = d.groupID end end
  local cur = Call(TR.GetGroupCurrencyInfo, configID, ids)
  if type(cur) ~= "table" then return nil end
  local out, any = {}, false
  for i, d in ipairs(disp) do
    if type(d) == "table" then
      local oi = Plain(d.orderIndex)
      local sp = SKILL_SPEC[Plain(d.skillLineID) or -1] or SPEC_BY_TAB[(type(oi) == "number" and oi + 1) or i]
      local spent = 0
      for _, g in ipairs(cur) do
        if type(g) == "table" and Plain(g.traitNodeGroupID) == Plain(d.groupID) and type(g.currencyInfos) == "table"
           and type(g.currencyInfos[1]) == "table" then
          spent = tonumber(Plain(g.currencyInfos[1].spent)) or 0
        end
      end
      if sp then out[sp] = (out[sp] or 0) + spent; any = true end
    end
  end
  return any and out or nil
end
function G:TalentSpec()
  if talentSpec ~= nil then return talentSpec or nil end
  talentSpec = false
  local pts = TraitPoints()
  if not pts then
    local SI = C_SpecializationInfo
    if not (SI and SI.GetSpecializationInfo) then return nil end
    pts = {}
    for i = 1, 3 do pts[SPEC_BY_TAB[i]] = tonumber(Plain((select(7, Call(SI.GetSpecializationInfo, i))))) or 0 end
  end
  local best, bestN, tie = nil, 0, false
  for _, sp in ipairs(SPEC_BY_TAB) do
    local n = pts[sp] or 0
    if n > bestN then best, bestN, tie = sp, n, false
    elseif n == bestN and n > 0 then tie = true end
  end
  if best and not tie and bestN >= 5 then talentSpec = best end
  return talentSpec or nil
end
function G:ForgetTalents() talentSpec = nil end
function G:Spec()
  -- New talents: the gear spec follows them (a hand-picked one stays until then).
  local t = self:TalentSpec()
  if t and PetSkillScoutDB and PetSkillScoutDB.gearSpecTalent ~= t then
    PetSkillScoutDB.gearSpecTalent = t
    PetSkillScoutDB.gearSpec = t
  end
  local s = DB().gearSpec
  if s == "BM" or s == "MM" or s == "SV" then return s end
  return "MM"
end
function G:SetSpec(s)
  if PetSkillScoutDB then PetSkillScoutDB.gearSpec = s end
end
-- BiS mode takes every source (raids, rare drops, PvP) regardless of the toggles.
-- Raids are closed on WoW: Forever (PSS.RAIDS_OPEN): their items never show.
function G:IncludeRaids()
  if not PSS.RAIDS_OPEN then return false end
  return self.allSources or DB().gearRaids == true
end

-- Raid items: a raid flag in the data, a drop in a raid instance, a reward of
-- a raid quest (QuestDB d=2), a craft that needs a raid-only material, or a
-- raid reputation (Zandalar Tribe, Hydraxian Waterlords).
G.RAID_ZONES = {["Molten Core"] = true, ["Onyxia's Lair"] = true, ["Zul'Gurub"] = true,
  ["Ruins of Ahn'Qiraj"] = true, ["Temple of Ahn'Qiraj"] = true, ["Ahn'Qiraj"] = true,
  ["Blackwing Lair"] = true, ["Naxxramas"] = true}
-- Fiery Core, Lava Core, Core Leather, Sulfuron Ingot, Scale of Onyxia,
-- Bloodvine, Souldarite, Primal Bat Leather, Primal Tiger Leather.
G.RAID_REAGENTS = {[17010] = true, [17011] = true, [17012] = true, [17203] = true, [15410] = true,
  [19726] = true, [19774] = true, [19767] = true, [19768] = true}
G.RAID_REPS = {[270] = true, [749] = true}
local raidQuestNames
-- Quest names that exist only as raid quests (a name also used outside a
-- raid is not enough).
local function RaidQuestNames()
  if raidQuestNames then return raidQuestNames end
  raidQuestNames = {}
  local other = {}
  for _, r in pairs(PSS.QuestDB or {}) do
    if type(r) == "table" and r.n then
      if r.d == 2 then raidQuestNames[r.n] = true else other[r.n] = true end
    end
  end
  for n in pairs(other) do raidQuestNames[n] = nil end
  return raidQuestNames
end
local raidChainItems
function G:IsRaid(rec)
  if not rec then return false end
  if rec.raid then return true end
  -- Rewards of the hunter quest chains that need a raid (The Perfect Poison:
  -- Zul'Gurub and Ruins of Ahn'Qiraj drops).
  if not raidChainItems then
    raidChainItems = {}
    for _, e in ipairs(PSS.QuestDataRaid or {}) do
      for _, id in ipairs(e.items or {}) do raidChainItems[id] = true end
    end
  end
  if raidChainItems[rec.id] then return true end
  if rec.rep and self.RAID_REPS[rec.rep] then return true end
  for _, s in ipairs(rec.src or {}) do
    if self.RAID_ZONES[s.i or ""] or self.RAID_ZONES[s.z or ""] then return true end
    if s.t == "c" then
      for _, r in ipairs(s.r or {}) do if self.RAID_REAGENTS[r[1]] then return true end end
    end
    if s.t == "q" and s.n and RaidQuestNames()[s.n] then return true end
  end
  return false
end
function G:IncludePvp() return self.allSources or DB().gearPvp == true end
function G:IncludeRare() return self.allSources or DB().gearRare == true end

-- Realistic sources: a quest, a vendor or a drop with at least 2% chance.
-- Rare world drops (BoE, auction house) only with the option on.
G.MIN_CHANCE = 2

function G:PlayerLevel()
  return Plain(Call(UnitLevel, "player")) or (PSS.player and PSS.player.level) or 1
end

-- Level cap of the realm (the beta runs at 30); the data covers 1-60.
function G:MaxLevel()
  local v = tonumber(DB().gearCap)
  if v and v >= 10 and v <= 60 then return v end
  local m = Plain(Call(GetMaxPlayerLevel)) or MAX_PLAYER_LEVEL or 60
  if type(m) ~= "number" or m < 10 then m = 60 end
  return math.min(m, 60)
end

local function Faction()
  local f = PSS.player and PSS.player.faction
  if f == "Alliance" then return "A" elseif f == "Horde" then return "H" end
end

-- Stats --------------------------------------------------------------------
-- Real Forever stats of an item, from the client (nil until cached).
local STAT_KEYS = {
  {"RANGED_ATTACK_POWER", "rap"}, {"ATTACK_POWER", "ap"}, {"AGILITY", "agi"}, {"STAMINA", "sta"},
  {"INTELLECT", "int"}, {"SPIRIT", "spi"}, {"STRENGTH", "str"}, {"DAMAGE_PER_SECOND", "dps"},
  {"RESISTANCE0", "armor"}, {"RESISTANCE", "res"}, {"MANA_REGENERATION", "mp5"}, {"POWER_REGEN0", "mp5"},
}
-- Hit / crit in percent as the tooltip prints them ("Improves your chance to
-- hit by 0.3%"). GetItemStats gives Forever's own unit (3 for 0.3 %), which
-- was read as 3 % and made such items look far better than they are.
local pctCache = {}
local function TooltipPercents(link)
  local c = pctCache[link]
  if c ~= nil then return c or nil end
  if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then pctCache[link] = false; return nil end
  local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
  if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
  local out = {}
  for _, line in ipairs(data.lines) do
    local t = line.leftText
    if type(t) == "string" and not (PSS.IsSecret and PSS.IsSecret(t)) then
      local low = t:lower()
      local n = tonumber(low:match("([%d%.]+)%s*%%"))
      if n then
        if low:find("critical") or low:find("крит") then out.crit = (out.crit or 0) + n
        elseif low:find("to hit") or low:find("влуч") then out.hit = (out.hit or 0) + n
        elseif low:find("haste") or low:find("швидк") or low:find("attack speed") then out.haste = (out.haste or 0) + n end
      end
    end
  end
  if next(out) then pctCache[link] = out end
  return out
end

-- Attack power must be printed on the item itself. WoW: Forever's
-- GetItemStats also reports attack power the game derives from Strength
-- (Warbear Woolies, +28 Strength: "56 attack power"), which a hunter's shots
-- never get and which no line of the item's tooltip shows. So attack power is
-- kept only when its number is in the tooltip (any client language; the
-- enchant line is left out: an enchant stays on the old item).
-- Returns a set of the numbers in the tooltip, or nil when it cannot be read.
local numCache = {}
local function TooltipNumbers(link)
  local c = numCache[link]
  if c ~= nil then return c or nil end
  if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then numCache[link] = false; return nil end
  local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
  if not ok or type(data) ~= "table" or type(data.lines) ~= "table" or #data.lines == 0 then return nil end
  local nums = {}
  for _, line in ipairs(data.lines) do
    for _, t in ipairs({line.leftText, line.rightText}) do
      if type(t) == "string" and not (PSS.IsSecret and PSS.IsSecret(t)) then
        local low = t:lower()
        if not (low:find("enchanted:", 1, true) or low:find("зачаровано", 1, true)) then
          for n in low:gmatch("%d+") do nums[tonumber(n)] = true end
        end
      end
    end
  end
  numCache[link] = nums
  return nums
end
G.TooltipNumbers = TooltipNumbers

-- Stats the client does not give are taken from our item data (crit / hit
-- equip effects...). Attack power only when its number is on the item's
-- tooltip: the data can be wrong (Warbear Woolies: "ap 56" for +28 Strength).
function G:FillFromData(st, rec, link)
  if not (st and rec and rec.st) then return st end
  local nums
  for _, k in ipairs({"crit", "hit", "ap", "rap", "map", "mp5"}) do
    local v = rec.st[k]
    if st[k] == nil and v then
      if k == "ap" or k == "rap" or k == "map" then
        if nums == nil then nums = (link and TooltipNumbers(link)) or false end
        if nums == false or nums[math.floor(v + 0.5)] then st[k] = v end
      else
        st[k] = v
      end
    end
  end
  return st
end

-- An item's stats do not change: read once per link (the Gear tab asked
-- thousands of times per redraw, each with a tooltip scan).
local statCache = {}
local RuntimeStatsRaw
local function RuntimeStats(link)
  if type(link) ~= "string" then return nil end
  local c = statCache[link]
  if c then return c end
  c = RuntimeStatsRaw(link)
  if c then statCache[link] = c end
  return c
end
function RuntimeStatsRaw(link)
  local fn = (C_Item and C_Item.GetItemStats) or GetItemStats
  local t = Call(fn, link)
  if type(t) ~= "table" or next(t) == nil then return nil end
  local st = {}
  for k, v in pairs(t) do
    v = Plain(v)
    if type(k) == "string" and type(v) == "number" and not k:find("SPELL") then
      if k:find("CRIT") then
        st.crit = (st.crit or 0) + (v > 5 and v / 14 or v)
      elseif k:find("HIT") then
        st.hit = (st.hit or 0) + (v > 5 and v / 14 or v)
      elseif k:find("HASTE") then
        st.haste = (st.haste or 0) + (v > 5 and v / 14 or v)
      else
        for _, m in ipairs(STAT_KEYS) do
          if k:find(m[1]) then st[m[2]] = (st[m[2]] or 0) + v; break end
        end
      end
    end
  end
  -- Attack power only when the item prints it (see TooltipNumbers).
  if st.ap or st.rap then
    local nums = TooltipNumbers(link)
    if nums then
      if st.ap and not nums[math.floor(st.ap + 0.5)] then st.ap = nil end
      if st.rap and not nums[math.floor(st.rap + 0.5)] then st.rap = nil end
    elseif st.ap and st.str and (st.ap == st.str * 2 or st.ap == st.str) then
      st.ap = nil -- tooltip not readable: drop at least what Strength gives a melee class
    end
  end
  if st.hit or st.crit or st.haste then
    local pct = TooltipPercents(link)
    if pct then
      if st.hit and pct.hit then st.hit = pct.hit end
      if st.crit and pct.crit then st.crit = pct.crit end
      if st.haste and pct.haste then st.haste = pct.haste end
    end
  end
  return next(st) and st or nil
end
G.RuntimeStats = RuntimeStats

-- /pss gearwhy [item link]: what the game gives for an item and what we make of it.
function G:Why(link)
  if type(link) ~= "string" and GameTooltip and GameTooltip.GetItem then
    local _, l = GameTooltip:GetItem(); link = Plain(l)
  end
  if type(link) ~= "string" then PSS:Print("gearwhy: hover an item or add its link (shift-click)"); return end
  local raw = Call((C_Item and C_Item.GetItemStats) or GetItemStats, link)
  local parts = {}
  for k, v in pairs(type(raw) == "table" and raw or {}) do parts[#parts + 1] = tostring(k):gsub("^ITEM_MOD_", ""):gsub("_SHORT$", "") .. "=" .. tostring(Plain(v)) end
  table.sort(parts)
  PSS:Print("gearwhy " .. link .. " raw: " .. table.concat(parts, " "))
  -- The same stats the comparison uses: the client's, completed from our data.
  local id = tonumber(link:match("item:(%d+)"))
  local st = RuntimeStatsRaw(link) or {}
  local rec = id and self:Get(id)
  if rec then self:FillFromData(st, rec, link); PSS:Print("gearwhy data: " .. (rec.n or "?")) end
  local mine = {}
  for k, v in pairs(st) do mine[#mine + 1] = k .. "=" .. tostring(v) end
  table.sort(mine)
  PSS:Print("gearwhy counted: " .. table.concat(mine, " "))
  local sc = {}
  for _, spec in ipairs(self.SPECS) do sc[#sc + 1] = spec .. " " .. math.floor(self:Score(st, "other", spec) + 0.5) end
  PSS:Print("gearwhy value: " .. table.concat(sc, ", "))
end

local function ItemLink(id)
  local name, link = Call(C_Item and C_Item.GetItemInfo or GetItemInfo, id)
  return Plain(link), Plain(name)
end

local exists = {}
function G:Exists(id)
  local v = exists[id]
  if v == nil then
    local fn = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not fn then return true end
    local itemID, _, _, _, icon = Call(fn, id)
    v = Plain(itemID) ~= nil and Plain(icon) ~= nil
    exists[id] = v
  end
  return v
end

-- Items the WoW Forever server does not have (later content in the classic
-- data, like the Abyssal Council weapons of Silithus): the client knows the
-- item, but its data never comes ("Retrieving item information"); the
-- server's answer is ITEM_DATA_LOAD_RESULT with success = false. Kept per
-- game build: a game update may add them.
local function MissingTable()
  local db = PetSkillScoutDB
  if not db then return {} end
  local build = select(2, Call(GetBuildInfo))
  build = tostring(Plain(build) or "?")
  if type(db.gearMissing) ~= "table" or db.gearMissing.build ~= build then
    db.gearMissing = {build = build, ids = {}}
  end
  return db.gearMissing.ids
end
function G:Missing(id) return MissingTable()[id] == true end
function G:MarkMissing(id)
  if type(id) == "number" then MissingTable()[id] = true end
end

local requested, askedAt = {}, {}
-- An item asked once ("got") is asked again when the game has dropped it from
-- its cache (at most every 10 s): its stats come back, the list keeps it.
function G:Request(id)
  if not id then return end
  local now = GetTime and GetTime() or 0
  if requested[id] == true then return end
  if requested[id] == "got" then
    if now - (askedAt[id] or 0) < 10 then return end
    -- Loaded but without stats (trinkets, rings with only Use / Equip lines):
    -- asking again would bring nothing but another redraw.
    local cached = C_Item and C_Item.IsItemDataCachedByID and Plain(Call(C_Item.IsItemDataCachedByID, id))
    if cached ~= false then askedAt[id] = now; return end
  end
  requested[id] = true
  askedAt[id] = now
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id)
  else Call(GetItemInfo, id) end
end

-- Forever stats when the item is cached; Classic equip effects the client
-- does not list (crit / hit / attack power from "Equip:" lines) are added.
function G:Stats(id, link)
  local rec = byId and byId[id] or self:Get(id)
  -- A plain "item:<id>" link works for cached items too.
  link = link or ItemLink(id) or ("item:" .. id)
  local st = RuntimeStats(link)
  if st then
    if rec then
      self:FillFromData(st, rec, link)
    end
    st.live = true
    return st
  end
  -- Forever quest rewards carry no stats of their own: ask the client.
  if rec and rec.forever then self:Request(id) end
  if rec then return rec.st end
  self:Request(id)
  return nil
end

-- Careful Aim (Forever hunter talent, Marksmanship): attack power from
-- Intellect, 20 % per rank in the tooltip. The rank is read the way the
-- game's talent frame does (C_ClassTalents.GetActiveConfigID -> C_Traits);
-- the percent comes from the spell text when it can be read.
local CAREFUL_AIM = {["careful aim"] = true, ["ретельне прицілювання"] = true}
local aimPct
local rankCache = {} -- talent spell ID -> rank (G:TalentRank)
function G:CarefulAimPct()
  if aimPct ~= nil then return aimPct end
  aimPct = 0
  if not (C_ClassTalents and C_Traits and C_ClassTalents.GetActiveConfigID) then return 0 end
  local configID = Plain(Call(C_ClassTalents.GetActiveConfigID))
  local cfg = configID and Call(C_Traits.GetConfigInfo, configID)
  for _, tree in ipairs(cfg and cfg.treeIDs or {}) do
    for _, node in ipairs(Call(C_Traits.GetTreeNodes, tree) or {}) do
      local ni = Call(C_Traits.GetNodeInfo, configID, node)
      local rank = ni and Plain(ni.activeRank)
      local entry = ni and ((ni.activeEntry and ni.activeEntry.entryID) or (ni.entryIDs and ni.entryIDs[1]))
      local ei = entry and Call(C_Traits.GetEntryInfo, configID, entry)
      local di = ei and ei.definitionID and Call(C_Traits.GetDefinitionInfo, ei.definitionID)
      local spellID = di and Plain(di.spellID)
      local name = spellID and Plain(Call(C_Spell and C_Spell.GetSpellName, spellID))
      if type(name) == "string" and CAREFUL_AIM[name:lower()] then
        G.aimDiag = {rank = rank, maxRank = ni and Plain(ni.maxRanks), spellID = spellID,
          desc = Plain(Call(C_Spell and C_Spell.GetSpellDescription, spellID))}
        if type(rank) == "number" and rank > 0 then
          -- The spell text holds the top rank's value (rank 1 / 5 read "100%",
          -- the talent tooltip says 20 %): per rank = text / max rank.
          local maxR = ni and Plain(ni.maxRanks)
          local desc = G.aimDiag.desc
          local n = type(desc) == "string" and tonumber(desc:match("(%d+)%%"))
          local per = 20
          if n and type(maxR) == "number" and maxR > 0 and n <= 100 then per = n / maxR end
          aimPct = math.min(per * rank, 100)
        end
        return aimPct
      end
    end
  end
  return aimPct
end
local aimEv = CreateFrame("Frame")
for _, e in ipairs({"PLAYER_ENTERING_WORLD", "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE",
    "CHARACTER_POINTS_CHANGED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED"}) do pcall(aimEv.RegisterEvent, aimEv, e) end
aimEv:SetScript("OnEvent", function(_, event)
  aimPct = nil
  for k in pairs(rankCache) do rankCache[k] = nil end
  G:ForgetTalents()
  if PSS.GearCompare and PSS.GearCompare.Reset then PSS.GearCompare:Reset() end
  if event ~= "PLAYER_ENTERING_WORLD" and G.Redraw then pcall(G.Redraw) end
end)

-- Rank of a talent by its spell ID (0 when not taken), cached until the
-- talents change (rankCache: up with aimPct).
function G:TalentRank(want)
  if rankCache[want] ~= nil then return rankCache[want] end
  rankCache[want] = 0
  if not (C_ClassTalents and C_Traits and C_ClassTalents.GetActiveConfigID) then return 0 end
  local configID = Plain(Call(C_ClassTalents.GetActiveConfigID))
  local cfg = configID and Call(C_Traits.GetConfigInfo, configID)
  for _, tree in ipairs(cfg and cfg.treeIDs or {}) do
    for _, node in ipairs(Call(C_Traits.GetTreeNodes, tree) or {}) do
      local ni = Call(C_Traits.GetNodeInfo, configID, node)
      local entry = ni and ((ni.activeEntry and ni.activeEntry.entryID) or (ni.entryIDs and ni.entryIDs[1]))
      local ei = entry and Call(C_Traits.GetEntryInfo, configID, entry)
      local di = ei and ei.definitionID and Call(C_Traits.GetDefinitionInfo, ei.definitionID)
      if di and Plain(di.spellID) == want then
        local rank = Plain(ni.activeRank)
        rankCache[want] = type(rank) == "number" and rank or 0
        return rankCache[want]
      end
    end
  end
  return 0
end
G.PREDATORS_EDGE = 1310627

-- Worth of one off-hand weapon DPS: its auto attacks at half damage, more
-- with Predator's Edge (+10 % off-hand damage per rank).
function G:OffhandDps(spec)
  local base = self.OFFHAND_DPS[spec or self:Spec()] or 0
  local pe = self:TalentRank(self.PREDATORS_EDGE)
  return base * (1 + 0.1 * math.min(pe, 5))
end

-- offhand: scored for the off-hand slot (its weapon DPS counts less).
function G:Score(st, slot, spec, offhand)
  if not st then return 0 end
  local w = self.WEIGHTS[spec or self:Spec()]
  local s = 0
  for k, v in pairs(st) do
    if w[k] then s = s + w[k] * v end
  end
  -- Intellect also gives ranged attack power with Careful Aim.
  if st.int then
    local pct = self:CarefulAimPct()
    if pct > 0 then s = s + st.int * pct / 100 * (w.rap or 1) end
  end
  if st.dps then
    if slot == "ranged" then s = s + st.dps * self.RANGED_DPS[spec or self:Spec()]
    elseif offhand then s = s + st.dps * self:OffhandDps(spec)
    else s = s + st.dps * self.MELEE_DPS[spec or self:Spec()] end
  end
  return s
end


-- Equipped item of an inventory slot: id, link, score.
function G:Equipped(inv, spec)
  local link = Plain(Call(GetInventoryItemLink, "player", inv))
  if type(link) ~= "string" then return nil, nil, 0, nil end
  local id = tonumber(link:match("item:(%d+)"))
  local slotKey = inv == 18 and "ranged" or "other"
  local st = RuntimeStats(link) or (id and self:Get(id) and self:Get(id).st)
  if id and self:Get(id) then st = self:Stats(id, link) end
  return id, link, self:Score(st, slotKey, spec, inv == 17), st
end

-- Availability ----------------------------------------------------------------
-- Sources this character can use: quests of the other faction are dropped,
-- raid-only / PvP items only with the options on.
-- crafts: also crafted items of professions you do not have (BiS items:
-- someone can make it for you; the source line says who).
function G:Sources(rec, crafts)
  local fac = Faction()
  local out = {}
  for _, s in ipairs(rec.src or {}) do
    if s.t == "c" then
      -- Crafted: only for your own professions (also when the skill is still too low).
      if crafts or self:ProfSkill(s.p) then table.insert(out, s) end
    elseif not ((s.t == "q" or s.t == "v") and s.f and fac and s.f ~= fac) then
      table.insert(out, s)
    end
  end
  return out
end

-- Professions -------------------------------------------------------------------
-- Learned professions and skill, by English name (skill line IDs are the same
-- in every language). Cached for 10 s.
G.PROF_LINES = {[165] = "Leatherworking", [164] = "Blacksmithing", [197] = "Tailoring",
  [202] = "Engineering", [171] = "Alchemy", [333] = "Enchanting"}
local PROF_EN = {}
for _, n in pairs(G.PROF_LINES) do PROF_EN[n] = true end
local profCache, profAt = nil, -1e9
function G:Professions()
  local now = GetTime and GetTime() or 0
  if profCache and now - profAt < 10 then return profCache end
  local out = {}
  if type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" then
    local list = {Call(GetProfessions)}
    for i = 1, 2 do
      local idx = Plain(list[i])
      if idx then
        local _, _, rank, maxRank, _, _, line = Call(GetProfessionInfo, idx)
        local name = self.PROF_LINES[tonumber(Plain(line)) or 0]
        if name then out[name] = {rank = tonumber(Plain(rank)) or 0, max = tonumber(Plain(maxRank)) or 0} end
      end
    end
  end
  if not next(out) and type(GetNumSkillLines) == "function" and type(GetSkillLineInfo) == "function" then
    -- Older clients: the skill list (English names only; other languages
    -- fall back to the localised names below).
    local n = tonumber(Plain(Call(GetNumSkillLines))) or 0
    for i = 1, n do
      local name, header, _, rank, _, _, maxRank = Call(GetSkillLineInfo, i)
      name = Plain(name)
      if name and not Plain(header) then
        local en = PROF_EN[name] and name
        if not en then
          for line, eng in pairs(self.PROF_LINES) do
            local loc = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName and Call(C_TradeSkillUI.GetTradeSkillDisplayName, line)
            if Plain(loc) == name then en = eng end
          end
        end
        if en then out[en] = {rank = tonumber(Plain(rank)) or 0, max = tonumber(Plain(maxRank)) or 0} end
      end
    end
  end
  -- Anything missing: the quest module merges the skill list and spell book.
  if PSS.QuestWorth and PSS.QuestWorth.Skills then
    for line, rank in pairs(PSS.QuestWorth:Skills()) do
      local name = type(line) == "number" and self.PROF_LINES[line]
      if name and not out[name] then out[name] = {rank = rank, max = 0} end
    end
  end
  profCache, profAt = out, now
  return out
end
function G:ProfSkill(name)
  local p = self:Professions()[name]
  return p and p.rank
end
function G:ProfName(en)
  local k = "prof" .. tostring(en)
  local t = L(k)
  return t ~= k and t or tostring(en)
end

function G:Practical(rec)
  for _, s in ipairs(self:Sources(rec)) do
    if s.t == "q" or s.t == "v" or s.t == "c" then return true end
    if s.t == "d" and (s.c or 0) >= self.MIN_CHANCE then return true end
    -- A dungeon boss drop from ATT (no chance known): a normal loot item.
    if s.t == "d" and s.b and s.c == nil and s.r == nil then return true end
  end
  return false
end

-- "Classes: Shaman" on the item (class sets, class quest rewards): only
-- items your class may wear. Read once per item from the game's tooltip
-- when the item is loaded; until then the item counts as allowed.
local classOK = {}
function G:ClassAllowed(id)
  local v = classOK[id]
  if v ~= nil then return v end
  local fmt = Plain(_G.ITEM_CLASSES_ALLOWED)
  local get = C_TooltipInfo and C_TooltipInfo.GetItemByID
  if type(fmt) ~= "string" or not get then return true end
  local cached = C_Item and C_Item.IsItemDataCachedByID and Plain(Call(C_Item.IsItemDataCachedByID, id))
  if cached == false then return true end
  local data = Call(get, id)
  if not (type(data) == "table" and type(data.lines) == "table" and #data.lines > 1) then return true end
  local prefix = fmt:gsub("%%s.*$", "")
  local mine = Plain(Call(UnitClass, "player"))
  v = true
  for _, line in ipairs(data.lines) do
    local t = type(line) == "table" and Plain(line.leftText)
    if type(t) == "string" and prefix ~= "" and t:sub(1, #prefix) == prefix then
      v = type(mine) == "string" and t:find(mine, #prefix + 1, true) ~= nil
    end
  end
  classOK[id] = v
  return v
end

-- relaxed: also rare drops (used when the slot is empty and nothing practical exists).
G.FOREVER_WINDOW = 12
function G:Allowed(rec, maxLevel, relaxed)
  if rec.lvl > maxLevel then return false end
  -- Hunters in Forever cannot use thrown weapons; staves: no hunter guide
  -- takes one (the melee weapon is a polearm, an axe or a sword).
  if rec.kind == "thrown" or rec.kind == "staff" then return false end
  -- Hunters wear mail from level 40.
  if rec.kind == "mail" and maxLevel < 40 then return false end
  -- Forever's own items (stats asked from the server one by one): only those
  -- near the level you look at.
  if rec.forever and not relaxed and rec.lvl < maxLevel - self.FOREVER_WINDOW and not (rec.src and rec.src[1] and rec.src[1].t == "q") then return false end
  -- Only items the game client knows: the classic list also holds items that
  -- do not exist in Forever (shown as "?"). GetItemInfoInstant answers from
  -- the client database without a server query.
  if not self:Exists(rec.id) then return false end
  if self:Missing(rec.id) then return false end
  if rec.replaced then return false end
  -- Content ATT marks "not in Forever yet" (Naxxramas patch rewards).
  if rec.nf then return false end
  if not self:ClassAllowed(rec.id) then return false end
  local fac = Faction()
  if rec.fac and fac and rec.fac ~= fac then return false end
  if not self:IncludeRaids() and self:IsRaid(rec) then return false end
  if rec.pvp and not self:IncludePvp() then return false end
  if #self:Sources(rec, relaxed) == 0 then return false end
  if not (relaxed or self:IncludeRare() or self:Practical(rec)) then return false end
  -- Forever's own items only once the game has told us their stats (asked
  -- last: only items that pass everything else go to the server).
  if rec.forever then
    local st = self:Stats(rec.id)
    -- A BiS item (relaxed) stays even while the game loads its stats.
    if not (st and st.live and next(st)) and not relaxed then return false end
  end
  return true
end

-- BiS lists (GearBiS.lua): for each spec and slot the best items, best
-- first; they lead the slot's list in that order, the rest follow by score.
-- Slot keys: head ... finger, trinket, mainhand, offhand, ranged.
local function BisList(spec, slotKey)
  local b = PSS.GearBiS and PSS.GearBiS[spec]
  return b and b[(slotKey:gsub("%d", ""))]
end
function G:BisRank(spec, slotKey, id)
  local l = BisList(spec or self:Spec(), slotKey)
  if not l then return nil end
  for i, v in ipairs(l) do if v == id then return i end end
end
-- The lists are for the level cap: below this level the items go by score.
G.BIS_LEVEL = 58
-- A spec whose BiS fights with two one-handers (Survival).
function G:DualWield(spec)
  local b = PSS.GearBiS and PSS.GearBiS[spec or self:Spec()]
  return b and b.dual == true or false
end

-- Ranked candidates for a slot key at a level.
function G:Candidates(slotDef, spec, maxLevel, limit, relaxed)
  Index()
  spec = spec or self:Spec()
  local list = {}
  for _, kind in ipairs(slotDef.kinds) do
    for _, rec in ipairs(bySlot[kind] or {}) do
      local bis = maxLevel >= self.BIS_LEVEL and self:BisRank(spec, slotDef.key, rec.id) or nil
      -- A BiS item is shown whatever its source (rare drop, raid quest...).
      if self:Allowed(rec, maxLevel, relaxed or bis ~= nil) then
        list[#list + 1] = {rec = rec, score = self:Score(self:Stats(rec.id), rec.slot, spec, slotDef.inv == 17), bis = bis}
      end
    end
  end
  table.sort(list, function(a, b)
    if (a.bis or 1e9) ~= (b.bis or 1e9) then return (a.bis or 1e9) < (b.bis or 1e9) end
    if a.score ~= b.score then return a.score > b.score end
    return a.rec.id < b.rec.id
  end)
  if limit then for i = #list, limit + 1, -1 do list[i] = nil end end
  return list
end

-- Plan for every slot ---------------------------------------------------------
-- mode "now": best items you can wear at your level, compared with what is
-- equipped; mode "max": the best items at the level cap.
-- Each entry: {slot, pick = {rec, score}, alts = {...}, equipped = {id, link,
-- score}, gain (percent, nil when nothing equipped), better (bool)}.
function G:Plan(mode, spec)
  if mode == "bis" then
    -- Best in slot at your level from every source (raids, rare drops, PvP).
    self.allSources = true
    local ok, plan, level = pcall(self.Plan, self, "now", spec)
    self.allSources = nil
    if ok then return plan, level end
    return {}, self:PlayerLevel()
  end
  spec = spec or self:Spec()
  local level = mode == "max" and self:MaxLevel() or self:PlayerLevel()
  local plan, used = {}, {}
  local bySlotKey = {}
  for _, def in ipairs(self.SLOTS) do
    local eqId, eqLink, eqScore, eqStats = self:Equipped(def.inv, spec)
    local cands = self:Candidates(def, spec, level, 12)
    local e = {slot = def, equipped = {id = eqId, link = eqLink, score = eqScore, st = eqStats}, alts = {}}
    -- Pairs (rings, trinkets): the second slot skips the first slot's pick;
    -- unique items are taken once.
    for _, c in ipairs(cands) do
      if not used[c.rec.id] then
        if not e.pick then e.pick = c else table.insert(e.alts, c) end
      end
    end
    -- Empty slot and nothing practical: anything is better than nothing, so
    -- rare drops are offered too.
    if not e.pick and not eqId then
      for _, c in ipairs(self:Candidates(def, spec, level, 12, true)) do
        if not used[c.rec.id] then
          if not e.pick then e.pick = c; e.relaxed = true else table.insert(e.alts, c) end
        end
      end
    end
    -- Still nothing at your level: the nearest item that comes later
    -- (lowest required level, best score among those), shown as "from level N".
    if not e.pick and not eqId and mode ~= "max" then
      local best
      for _, c in ipairs(self:Candidates(def, spec, self:MaxLevel(), nil, true)) do
        if not used[c.rec.id] and (not best or c.rec.lvl < best.rec.lvl
           or (c.rec.lvl == best.rec.lvl and c.score > best.score)) then best = c end
      end
      e.upcoming = best
    end
    if e.pick and def.pair then used[e.pick.rec.id] = true end
    bySlotKey[def.key] = e
    table.insert(plan, e)
  end
  -- Weapons: a two-hander against main hand + off hand (dual wield from 20).
  local mh, oh = bySlotKey.mainhand, bySlotKey.offhand
  if mh and oh then
    local canDual = level >= self.DUAL_WIELD_LEVEL
    local best2h, best1h
    for _, c in ipairs(self:Candidates(mh.slot, spec, level, 12)) do
      if c.rec.slot == "twohand" then best2h = best2h or c else best1h = best1h or c end
    end
    local ohBest
    for _, c in ipairs(oh.pick and {oh.pick} or {}) do ohBest = c end
    if best1h and ohBest and ohBest.rec.id == best1h.rec.id then
      -- the same one-hander cannot be in both hands unless there are two; use the next
      ohBest = oh.alts[1]
    end
    local dual = (best1h and best1h.score or 0) + (canDual and ohBest and ohBest.score or 0)
    local wantDual = canDual and level >= self.BIS_LEVEL and self:DualWield(spec) and best1h ~= nil and ohBest ~= nil
    if best2h and best2h.score >= dual and not wantDual then
      mh.pick, oh.pick, oh.twoHand = best2h, nil, true
    else
      mh.pick = best1h or mh.pick
      oh.pick = canDual and ohBest or nil
    end
    if not canDual then oh.locked = self.DUAL_WIELD_LEVEL end
  end
  local mhE, ohE = bySlotKey.mainhand, bySlotKey.offhand
  for _, e in ipairs(plan) do
    local eq = e.equipped.score or 0
    if e == mhE and ohE and ohE.twoHand then eq = eq + (ohE.equipped.score or 0) end
    if e.pick then
      if e.equipped.id == e.pick.rec.id then
        e.wearing = true
      elseif eq > 0 then
        e.gain = (e.pick.score - eq) / eq * 100
      end
      e.better = (e.pick.score > eq + 0.5 or not e.equipped.id) and not e.wearing
    end
  end
  return plan, level
end

-- Armory view: lists per slot and over all slots ------------------------------
function G:SlotDef(key)
  for _, d in ipairs(self.SLOTS) do if d.key == key then return d end end
end
-- One candidate against what you wear in the slot.
function G:Entry(c, def, eqId, eqLink, eqScore, eqSt, spec)
  local e = {slot = def, pick = c, alts = {}, equipped = {id = eqId, link = eqLink, score = eqScore, st = eqSt}}
  local eq = eqScore or 0
  e.wearing = eqId ~= nil and eqId == c.rec.id
  if eq > 0 and not e.wearing then e.gain = (c.score - eq) / eq * 100 end
  e.better = not e.wearing and (c.score > eq + 0.5 or not eqId)
  if c.bis and not e.wearing then
    local wornRank = eqId and def and self:BisRank(spec, def.key, eqId)
    if not wornRank or c.bis < wornRank then e.better = true end
  end
  return e
end
-- Every item for one slot at the level of the mode, best first. An empty
-- slot with nothing practical gets rare drops too; still nothing (and not
-- "max"): the first item that comes later (e.upcoming).
function G:SlotList(key, mode, spec, limit)
  local def = self:SlotDef(key)
  if not def then return {} end
  spec = spec or self:Spec()
  if mode == "bis" then self.allSources = true end
  local ok, out = pcall(function()
    local level = mode == "max" and self:MaxLevel() or self:PlayerLevel()
    local list = {}
    if key == "offhand" and level < self.DUAL_WIELD_LEVEL then return list end
    local eqId, eqLink, eqScore, eqSt = self:Equipped(def.inv, spec)
    local cands = self:Candidates(def, spec, level, limit or 40)
    if #cands == 0 and not eqId then cands = self:Candidates(def, spec, level, limit or 40, true) end
    -- Main hand: a one-hander is worth it only with a second one; when the best
    -- two-hander beats the best pair, the one-handers are left out.
    if key == "mainhand" and level >= self.DUAL_WIELD_LEVEL and not self:DualWield(spec) then
      local best2h, best1h, ohBest
      for _, c in ipairs(cands) do
        if c.rec.slot == "twohand" then best2h = best2h or c else best1h = best1h or c end
      end
      local ohDef = self:SlotDef("offhand")
      for _, c in ipairs(ohDef and self:Candidates(ohDef, spec, level, 2) or {}) do
        if not (best1h and c.rec.id == best1h.rec.id) then ohBest = ohBest or c end
      end
      local pair = (best1h and best1h.score or 0) + (ohBest and ohBest.score or 0)
      if best2h and best2h.score >= pair then
        local only = {}
        for _, c in ipairs(cands) do if c.rec.slot == "twohand" or c.rec.id == eqId then only[#only + 1] = c end end
        cands = only
      end
    end
    for _, c in ipairs(cands) do list[#list + 1] = self:Entry(c, def, eqId, eqLink, eqScore, eqSt, spec) end
    -- Best first, by the value the gain comes from: the worn item by what it
    -- gives you now (enchant too), so better items are always above it.
    for _, e in ipairs(list) do e.value = (e.wearing and eqScore) or e.pick.score end
    table.sort(list, function(a, b)
      local ab, bb = a.pick.bis or 1e9, b.pick.bis or 1e9
      if ab ~= bb then return ab < bb end
      if a.value ~= b.value then return a.value > b.value end
      return a.pick.rec.id < b.pick.rec.id
    end)
    for i, e in ipairs(list) do e.rank = i end
    if #list == 0 and not eqId and mode ~= "max" then
      local best
      for _, c in ipairs(self:Candidates(def, spec, self:MaxLevel(), nil, true)) do
        if not best or c.rec.lvl < best.rec.lvl or (c.rec.lvl == best.rec.lvl and c.score > best.score) then best = c end
      end
      if best then
        local e = self:Entry(best, def, eqId, eqLink, eqScore, eqSt, spec)
        e.upcoming, e.better = true, false
        list[1] = e
      end
    end
    return list
  end)
  self.allSources = nil
  return ok and out or {}
end
-- All slots: the lists of every slot, and the upgrades over all of them
-- (empty slots first, then the biggest gain), at most perSlot per slot.
-- yieldEach: called from a coroutine, it yields after every slot (the
-- Gear tab spreads the work over frames: the first run took 380 ms).
function G:Overview(mode, spec, perSlot, yieldEach)
  local lists, ups, seen = {}, {}, {}
  for _, def in ipairs(self.SLOTS) do
    if yieldEach then coroutine.yield() end
    local list = self:SlotList(def.key, mode, spec)
    lists[def.key] = list
    -- The server is asked about the top items early: those it does not have
    -- drop out before you see them.
    for i = 1, math.min(6, #list) do self:Request(list[i].pick.rec.id) end
    local n = 0
    for _, e in ipairs(list) do
      local id = e.pick.rec.id
      if e.better and not seen[id] and n < (perSlot or 3)
         and (e.gain == nil or e.gain >= self.MIN_UPGRADE * 100) then
        seen[id], n = true, n + 1
        ups[#ups + 1] = e
      end
    end
  end
  table.sort(ups, function(a, b)
    if (a.gain == nil) ~= (b.gain == nil) then return a.gain == nil end
    if a.gain and b.gain and a.gain ~= b.gain then return a.gain > b.gain end
    if a.pick.score ~= b.pick.score then return a.pick.score > b.pick.score end
    return a.pick.rec.id < b.pick.rec.id
  end)
  return lists, ups
end

-- Item sets ------------------------------------------------------------------
-- Set of an item (setID from the client, nil until the item is cached).
function G:SetOf(id)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local r = fn and Pack(pcall(fn, id))
  if not (r and r[1]) then return nil end
  local setID = Plain(r[17])
  if type(setID) == "number" and setID > 0 then return setID end
end
function G:SetName(setID)
  local fn = (C_Item and C_Item.GetItemSetInfo) or GetItemSetInfo
  local name = fn and Plain(Call(fn, setID))
  return type(name) == "string" and name ~= "" and name or nil
end
-- Pieces of a set: the items of our data with the same set (same armour
-- kind, levels close to the item's), else the game's list.
function G:SetItems(setID, around)
  -- Our own items of the set first (real items you can get: the game's
  -- list held other versions of the pieces that did not show on the model).
  Index()
  local ids, have = {}, {}
  local base = around and byId[around]
  for id, rec in pairs(byId) do
    if (not base or (rec.kind == base.kind and math.abs((rec.lvl or 0) - (base.lvl or 0)) <= 15))
       and not rec.replaced and self:SetOf(id) == setID and not have[id] then
      have[id] = true; ids[#ids + 1] = id
    end
  end
  if #ids < 2 then
    local lj = C_LootJournal and C_LootJournal.GetItemSetItems
    local items = lj and Call(lj, setID)
    if type(items) == "table" then
      for _, it in ipairs(items) do
        local id = type(it) == "table" and Plain(it.itemID)
        if type(id) == "number" and not have[id] then have[id] = true; ids[#ids + 1] = id end
      end
    end
  end
  table.sort(ids)
  return ids
end

-- Stat changes against the equipped item, most important first:
-- "+5 agi · +2 sta · -3 int" (at most 4 entries).
local DIFF_ORDER = {"dps", "agi", "ap", "rap", "crit", "hit", "haste", "sta", "int", "str", "spi", "mp5", "res", "armor"}
function G:Diff(new, old, slot)
  new, old = new or {}, old or {}
  local parts = {}
  for _, k in ipairs(DIFF_ORDER) do
    local d = (new[k] or 0) - (old[k] or 0)
    local pct = k == "crit" or k == "hit" or k == "haste"
    local min = pct and 0.05 or (k == "dps" and 0.1 or 0.999)
    if math.abs(d) >= min and not (k == "dps" and slot ~= "ranged" and #parts >= 2) then
      local label = L("stat_" .. k)
      if pct then
        table.insert(parts, string.format("%+.1f%% %s", d, label))
      elseif k == "dps" then
        table.insert(parts, string.format("%+.1f %s", d, label))
      else
        table.insert(parts, string.format("%+d %s", d > 0 and math.floor(d + 0.001) or math.ceil(d - 0.001), label))
      end
      if #parts >= 4 then break end
    end
  end
  return table.concat(parts, "  ·  ")
end

-- Structured stat changes: {{text, up}, ...}, most important first.
function G:DiffParts(new, old, slot, max)
  new, old = new or {}, old or {}
  local parts = {}
  for _, k in ipairs(DIFF_ORDER) do
    local d = (new[k] or 0) - (old[k] or 0)
    local pct = k == "crit" or k == "hit" or k == "haste"
    local min = pct and 0.05 or (k == "dps" and 0.1 or 0.999)
    if math.abs(d) >= min and not (k == "armor" and #parts >= 2) then
      local label, text = L("stat_" .. k)
      if pct then text = string.format("%+.1f%% %s", d, label)
      elseif k == "dps" then text = string.format("%+.1f %s", d, label)
      -- Like the game's own comparison: the fraction is dropped (14.7 -> 14).
      else text = string.format("%+d %s", d > 0 and math.floor(d + 0.001) or math.ceil(d - 0.001), label) end
      table.insert(parts, {text = text, up = d > 0})
      if #parts >= (max or 3) then break end
    end
  end
  return parts
end

-- The main source as two short lines: who / what, and kind · place · chance.
-- Quest behind the first quest source of an item: QuestDB entry matched by the
-- quest name (gear data has no quest IDs). Prefers your faction and a quest
-- with a known quest giver position.
local questByName
-- Name of the first quest source of an item (nil when it is not a quest reward).
function G:QuestSourceName(rec)
  for _, x in ipairs(self:Sources(rec)) do if x.t == "q" then return x.n end end
end
function G:QuestFor(rec)
  local s
  for _, x in ipairs(self:Sources(rec)) do if x.t == "q" then s = x; break end end
  if not (s and s.n and PSS.QuestDB) then return nil end
  if not questByName then
    questByName = {}
    for id, r in pairs(PSS.QuestDB) do
      if r.n then
        -- Chains are stored as "Name (2/7)": index them under the plain name.
        local k = r.n:gsub("%s*%(%d+/%d+%)$", ""):lower()
        questByName[k] = questByName[k] or {}
        table.insert(questByName[k], id)
      end
    end
    for _, ids in pairs(questByName) do table.sort(ids) end
  end
  local fac = Faction()
  local best, bestScore
  for _, id in ipairs(questByName[s.n:lower()] or {}) do
    local r = PSS.QuestDB[id]
    local score = 0
    if r.s and fac and r.s ~= fac then score = score - 10 end
    if r.m and r.x then score = score + 2 end
    -- A chain starts at its first step: that is where you go.
    local step, total = (r.n or ""):match("%((%d+)/(%d+)%)$")
    if step == "1" then score = score + 1 end
    if not bestScore or score > bestScore then best, bestScore = id, score end
  end
  if not best or bestScore < 0 or not (PSS.QuestDB[best].m and PSS.QuestDB[best].x) then
    -- Not in the database (or no giver position there): quests learned in game.
    local L = PSS.QuestLearn
    local lid, lr
    if L then lid, lr = L:ByTitle(s.n) end
    if lid and lr.m and lr.x then return lid, lr end
    if not best or bestScore < 0 then return nil end
  end
  local r = PSS.QuestDB[best]
  local _, total = (r.n or ""):match("%((%d+)/(%d+)%)$")
  return best, r, tonumber(total)
end

-- Zone name of a uiMapID, from the game (cached).
local mapNames = {}
function G:MapName(m)
  m = tonumber(m)
  if not m then return nil end
  if mapNames[m] == nil then
    local info = C_Map and C_Map.GetMapInfo and Call(C_Map.GetMapInfo, m)
    mapNames[m] = (type(info) == "table" and Plain(info.name)) or false
  end
  return mapNames[m] or nil
end
-- Quest of a source: our name, else the game's title, else "Quest".
function G:QuestName(s)
  if s.n then return s.n end
  local t = s.id and C_QuestLog and C_QuestLog.GetTitleForQuestID and Plain(Call(C_QuestLog.GetTitleForQuestID, s.id))
  if type(t) == "string" and t ~= "" then return t end
  local W = PSS.QuestWorth
  t = s.id and W and W.Title and Plain(Call(W.Title, W, s.id))
  if type(t) == "string" and t ~= "" then return t end
  return L("gearKindQuest")
end
-- Where a reward quest starts: its giver and place, and the quests before it.
local questIdByName
function G:QuestID(s)
  if s.id then return s.id end
  if not s.n then return nil end
  if not questIdByName then
    questIdByName = {}
    for id, r in pairs(PSS.QuestDB or {}) do
      if type(r) == "table" and r.n then
        local l = questIdByName[r.n] or {}
        questIdByName[r.n] = l
        l[#l + 1] = id
      end
    end
    for _, l in pairs(questIdByName) do table.sort(l) end
  end
  local l = questIdByName[s.n]
  if not l then return nil end
  local fac = s.f or Faction()
  for _, id in ipairs(l) do
    local r = PSS.QuestDB[id]
    if not r.s or r.s == fac then return id end
  end
  return l[1]
end
local function QuestPlace(self, r)
  local who = r.g and PSS.QuestNPC and PSS.QuestNPC[r.g]
  -- The position belongs to the map m; the dungeon (iz) is where the quest
  -- leads, shown apart when the giver stands outside it.
  local where = self:MapName(r.m)
  if where and r.x and r.y then where = string.format("%s (%.1f, %.1f)", where, r.x, r.y) end
  if r.iz and r.iz ~= where then where = where and (where .. "  ·  [" .. r.iz .. "]") or r.iz end
  if who and where then return who .. "  ·  " .. where end
  return who or where
end
-- Lines under a quest source: "Quest giver: X · place" and the chain of
-- earlier quests (each with its giver), at most 4 back.
function G:QuestHow(s)
  local Q = PSS.QuestDB or {}
  local id = self:QuestID(s)
  local r = id and Q[id]
  if type(r) ~= "table" then return {} end
  local lines = {}
  local place = QuestPlace(self, r)
  if place then lines[#lines + 1] = string.format(L("qGiver"), place) end
  local chain, seen, cur = {}, {}, r
  for _ = 1, 4 do
    local prev = type(cur.p) == "table" and cur.p[1]
    local pr = prev and not seen[prev] and Q[prev]
    if type(pr) ~= "table" then break end
    seen[prev] = true
    local nm = pr.n or (PSS.QuestWorth and PSS.QuestWorth.Title and Plain(Call(PSS.QuestWorth.Title, PSS.QuestWorth, prev))) or ("#" .. prev)
    local pl = QuestPlace(self, pr)
    table.insert(chain, 1, pl and (nm .. " (" .. pl .. ")") or nm)
    cur = pr
  end
  if #chain > 0 then
    chain[#chain + 1] = r.n or self:QuestName(s)
    lines[#lines + 1] = L("qChain") .. " " .. table.concat(chain, " -> ")
  end
  return lines
end
-- "text  ·  chance" only when the chance is known.
local function WithChance(self, text, c)
  if c == nil then return text end
  return text .. "  ·  " .. self:Chance(c)
end

-- Sources to show: one line per quest name (both factions' copies are one).
function G:ShownSources(rec)
  local out, seen = {}, {}
  for _, s in ipairs(self:Sources(rec, true)) do
    local key = s.t == "q" and ("q:" .. tostring(s.n or s.id)) or nil
    if not (key and seen[key]) then
      if key then seen[key] = true end
      out[#out + 1] = s
    end
  end
  return out
end
function G:SourceShort(rec)
  local s = self:ShownSources(rec)[1]
  if not s then return nil end
  local more = #self:ShownSources(rec) - 1
  local tail = more > 0 and ("  ·  " .. string.format(L("gearMore"), more)) or ""
  local rep = ""
  if rec.rep then
    local rank = rec.rr and L("gearRepRank" .. rec.rr) or ""
    rep = "  ·  " .. self:RepName(rec.rep) .. (rank ~= "" and (" (" .. rank .. ")") or "")
  end
  if s.t == "d" then
    local who = s.n .. ((s.r == 2 or s.r == 4) and (" (" .. L("gearRare") .. ")") or "")
    local where = s.i or s.z or self:MapName(s.m) or (s.l and string.format(L("gearLevelN"), s.l)) or ""
    local chance = s.c and ("  ·  " .. self:Chance(s.c)) or ""
    return who, L("gearKindDrop") .. (where ~= "" and ("  ·  " .. where) or "") .. chance .. tail
  elseif s.t == "w" then
    return L("gearKindWorld"), (s.c and self:Chance(s.c) or "") .. tail
  elseif s.t == "z" then
    return s.z or self:MapName(s.m) or "?", L("gearKindZone") .. tail
  elseif s.t == "q" then
    local where = s.z and ("  ·  " .. s.z) or ""
    return self:QuestName(s), L("gearKindQuest") .. where .. rep .. tail
  elseif s.t == "v" then
    local hol = rec.vendor and rec.vendor.hol and ("  ·  " .. L("gearSeasonal")) or ""
    return s.n, L("gearKindVendor") .. (s.i and ("  ·  " .. s.i) or "") .. rep .. hol .. tail
  elseif s.t == "c" and not s.s then
    -- Crafted, the skill it needs not known.
    return self:ProfName(s.p), L("gearKindCraft") .. tail
  elseif s.t == "c" then
    local have = self:ProfSkill(s.p) or 0
    local need = tonumber(s.s) or 1
    local state = have >= need and ("|cff70d070" .. L("gearCraftReady") .. "|r")
      or ("|cffff7a5a" .. string.format(L("gearCraftNeed"), have) .. "|r")
    return self:ProfName(s.p) .. " " .. need, L("gearKindCraft") .. "  ·  " .. state .. tail
  end
end

-- Text helpers ------------------------------------------------------------------
function G:Chance(c)
  c = tonumber(c) or 0
  if c >= 10 then return string.format("%d%%", math.floor(c + 0.5)) end
  if c >= 1 then return string.format("%.1f%%", c) end
  if c >= 0.01 then return string.format("%.2f%%", c) end
  return "<0.01%"
end

-- Reputation factions of the items in the data.
G.REP_NAMES = {[509] = "League of Arathor", [510] = "The Defilers", [729] = "Frostwolf Clan", [730] = "Stormpike Guard",
  [889] = "Warsong Outriders", [890] = "Silverwing Sentinels", [910] = "Brood of Nozdormu", [529] = "Argent Dawn",
  [576] = "Timbermaw Hold", [609] = "Cenarion Circle", [59] = "Thorium Brotherhood", [270] = "Zandalar Tribe",
  [749] = "Hydraxian Waterlords", [87] = "Bloodsail Buccaneers", [21] = "Booty Bay", [369] = "Gadgetzan",
  [470] = "Ratchet", [577] = "Everlook", [809] = "Shen'dralar", [68] = "Undercity", [72] = "Stormwind",
  [47] = "Ironforge", [69] = "Darnassus", [76] = "Orgrimmar", [81] = "Thunder Bluff", [530] = "Darkspear Trolls",
  [54] = "Gnomeregan Exiles", [911] = "Silvermoon City", [930] = "Exodar"}

-- One line per source, most useful first.
function G:SourceLines(rec)
  local lines = {}
  if rec.rep then
    local rank = rec.rr and L("gearRepRank" .. rec.rr)
    table.insert(lines, string.format(L("gearRep"), self:RepName(rec.rep),
      rank and rank ~= ("gearRepRank" .. rec.rr) and rank or ""))
  end
  for _, s in ipairs(self:ShownSources(rec)) do
    if s.t == "d" then
      local where = s.i or s.z or self:MapName(s.m) or (s.l and string.format(L("gearLevelN"), s.l)) or "?"
      local who = s.n .. ((s.r == 2 or s.r == 4) and (" (" .. L("gearRare") .. ")") or "")
      local line = string.format(L("gearSrcDrop"), who, where, s.c and self:Chance(s.c) or "")
      if not s.c then line = line:gsub("%s*·%s*$", "") end
      table.insert(lines, line)
    elseif s.t == "w" then
      if s.l1 then
        table.insert(lines, string.format(L("gearSrcWorld"), s.l1, s.l2 or s.l1, self:Chance(s.c)))
      else
        local line = string.format(L("gearSrcRareWorld"), s.c and self:Chance(s.c) or "")
        if not s.c then line = line:gsub("%s*·%s*$", "") end
        table.insert(lines, line)
      end
    elseif s.t == "z" then
      table.insert(lines, string.format(L("gearSrcZone"), s.z or self:MapName(s.m) or "?"))
    elseif s.t == "q" then
      if s.l then
        table.insert(lines, string.format(L("gearSrcQuest"), self:QuestName(s), s.l, s.z and (", " .. s.z) or ""))
      else
        table.insert(lines, string.format(L("gearSrcQuestShort"), self:QuestName(s)))
      end
      for _, l in ipairs(self:QuestHow(s)) do table.insert(lines, "   " .. l) end
    elseif s.t == "v" then
      table.insert(lines, string.format(L("gearSrcVendor"), s.n .. (s.i and (" (" .. s.i .. ")") or "")))
    elseif s.t == "c" and not s.s then
      table.insert(lines, L("gearKindCraft") .. ": " .. self:ProfName(s.p))
    elseif s.t == "c" then
      local have = self:ProfSkill(s.p) or 0
      table.insert(lines, string.format(L("gearSrcCraft"), self:ProfName(s.p), tonumber(s.s) or 1, have))
      local parts = {}
      for _, r in ipairs(s.r or {}) do
        local name = C_Item and C_Item.GetItemNameByID and Call(C_Item.GetItemNameByID, r[1])
        if not Plain(name) and C_Item and C_Item.RequestLoadItemDataByID then Call(C_Item.RequestLoadItemDataByID, r[1]) end
        parts[#parts + 1] = (r[2] or 1) .. "x " .. (Plain(name) or ("#" .. r[1]))
      end
      if #parts > 0 then table.insert(lines, L("gearReagents") .. ": " .. table.concat(parts, ", ")) end
    end
  end
  return lines
end

-- Display name and quality colour (localised name once the item is cached).
local QUALITY = {[2] = {0.12, 1, 0}, [3] = {0, 0.44, 0.87}, [4] = {0.64, 0.21, 0.93}, [5] = {1, 0.5, 0}}
function G:Name(rec)
  local _, name = ItemLink(rec.id)
  local c = QUALITY[rec.q] or {1, 1, 1}
  return name or rec.n, c
end

function G:Icon(id)
  local tex = C_Item and C_Item.GetItemIconByID and Call(C_Item.GetItemIconByID, id)
  if not tex and GetItemIcon then tex = Call(GetItemIcon, id) end
  return Plain(tex) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Cache refresh: when items arrive, the open tab redraws (throttled).
G.frame = CreateFrame("Frame")
-- Not UNIT_INVENTORY_CHANGED: it fires on every shot (ammo count).
for _, e in ipairs({"GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP"}) do
  pcall(G.frame.RegisterEvent, G.frame, e)
end
local dirty = false
local function RedrawGear()
  local UI = PSS.UI
  local f = _G.PetSkillScoutFrame
  if UI and UI.view == "gear" and UI.UpdateGear and f and f:IsShown() then pcall(UI.UpdateGear, UI) end
end
G.Redraw = RedrawGear
G.frame:SetScript("OnEvent", function(_, event, unit, success)
  -- Item data arrives for every item the game loads (tooltips, chat, other
  -- addons): redraw only for the ones this tab asked for.
  if event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
    if not (type(unit) == "number" and requested[unit]) then return end
    -- success = false: the server has no such item.
    if success == false then G:MarkMissing(unit); dirty = true end
    if requested[unit] ~= true then return end
    requested[unit] = "got"
  end
  dirty = true
  -- The tab's last result is out of date even while the tab is closed.
  local UI = PSS.UI
  if UI and UI.gearCache then UI.gearCache.stale = true end
  -- New gear: redraw at once and again when the item's stats have arrived.
  -- Slot 0 is ammo (changes on every shot): nothing to redraw.
  if event == "PLAYER_EQUIPMENT_CHANGED" and unit ~= 0 and C_Timer then
    if PSS.GearCompare and PSS.GearCompare.Reset then pcall(PSS.GearCompare.Reset, PSS.GearCompare) end
    C_Timer.After(0.2, RedrawGear)
    C_Timer.After(1.5, RedrawGear)
  end
end)
local t = 0
G.frame:SetScript("OnUpdate", function(_, e)
  t = t + (e or 0)
  if t < 1.5 then return end
  t = 0
  if dirty then
    dirty = false
    RedrawGear()
  end
end)
G.frame.pssKey = "Gear"
PSS:Every(G.frame, 0.5)
