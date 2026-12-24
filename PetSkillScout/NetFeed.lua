-- Copyright (c) 2025-2026 DarthRev1. All rights reserved. See LICENSE.txt.
-- Live feed of the hunter network (Network tab): who is online and what
-- they share right now. Built from the hidden addon messages that arrive
-- anyway (Sync.lua); nothing extra is sent. Events are kept for this session
-- (the newest 300); counters of what you sent and received are saved.
local PSS = PetSkillScout
PSS.NetFeed = {events = {}}
local F = PSS.NetFeed

local MAX = 300
local function Now() return time and time() or 0 end
local function DB() return PetSkillScoutDB end

-- kind: quest / rare / tame / kill / vendor / queue / join
F.GROUP = {quest = "quest", rare = "rare", tame = "rare", kill = "rare", queue = "rare", vendor = "other", join = "hunter"}

function F:Stats()
  local d = DB()
  if not d then return {sent = 0, recv = 0} end
  d.netStats = d.netStats or {sent = 0, recv = 0}
  return d.netStats
end

-- qid: the quest of a quest event (its title is shown in your language).
function F:Add(kind, who, a, b, mine, qid)
  local list = self.events
  if kind == "quest" and qid then
    if self.seenNews["q" .. qid] then return end
    self.seenNews["q" .. qid] = true
  end
  table.insert(list, 1, {t = Now(), kind = kind, who = who, a = a, b = b, mine = mine, qid = qid})
  if #list > MAX then list[#list] = nil end
  self.changed = true
  if PSS.NetChat then pcall(PSS.NetChat.Post, PSS.NetChat, list[1]) end
  if PSS.UI and PSS.UI.view == "network" and PSS.UI.UpdateNetwork then pcall(PSS.UI.UpdateNetwork, PSS.UI) end
end

local function RareName(npc, id)
  local find = PSS.Sync and PSS.Sync.FindEntry
  local e = find and find(tonumber(npc), id)
  return e and e.name, e and e.zone
end

local joined = {}
F.seenNews = {}
-- Every message that passed the checks in Sync:Receive.
function F:OnMessage(parts, who)
  local kind = parts[1]
  local st = self:Stats()
  if kind ~= "P" then st.recv = (st.recv or 0) + 1 end
  -- The feed shows only news: rares, and quests / vendors our data did not
  -- have yet (this runs before Sync stores the record). Hellos are not shown.
  if kind == "H" then
    joined[who] = true
  elseif kind == "S" then
    local name, zone = RareName(parts[2], parts[3])
    if name then self:Add("rare", who, name, zone) end
  elseif kind == "K" then
    local name = RareName(parts[2], parts[3])
    if name then self:Add(parts[5] == "tame" and "tame" or "kill", who, name) end
  elseif kind == "V" then
    local npc = tonumber(parts[2])
    local known = npc and PSS.Ammo and PSS.Ammo.Vendors and PSS.Ammo:Vendors()[npc]
    if npc and not known and not self.seenNews["v" .. npc] then
      self.seenNews["v" .. npc] = true
      local A = PSS.Ammo
      local nm = A and A.VendorName and A:VendorName({n = parts[7], from = who,
        l = tostring(parts[8] or ""):match("^%a%a%u%u$")}) or PSS:L("ammoVendorGeneric")
      self:Add("vendor", who, nm)
    end
  elseif kind == "O" then
    local id = tonumber(parts[2])
    local r = id and PSS.QuestDB and PSS.QuestDB[id]
    local learned = id and PSS.QuestLearn and PSS.QuestLearn.Records and PetSkillScoutDB and PetSkillScoutDB.questObs
      and PSS.QuestLearn:Records()[id]
    if id and not (r and r.m and r.x) and not learned then
      local lang = tostring(parts[11] or ""):match("^%a%a%u%u$")
      local QLx = PSS.QuestLearn
      local t9 = parts[9] or ""
      local title = t9 ~= "" and QLx and QLx.Readable and QLx:Readable({l = lang}) and t9 or ("#" .. id)
      self:Add("quest", who, title, nil, false, id)
    end
  elseif kind == "Q" and (parts[3] == "j") then
    local name = RareName(nil, parts[2])
    if name then self:Add("queue", who, name) end
  end
end

-- What this player sent (Sync:SendAll); quest records show in the feed too.
function F:OnSent(msg)
  local kind = msg:match("^(%a)")
  if kind == "P" or kind == "H" then return end
  local st = self:Stats()
  st.sent = (st.sent or 0) + 1
  -- (Your finds go into the feed when you find them - QuestLearn - not when
  -- a record is sent: answers and relays send records you found long ago.)
end

-- Hunters seen on the network in the last 30 minutes, newest first.
function F:Online()
  local out, now = {}, Now()
  for name, p in pairs((DB() and DB().peers) or {}) do
    -- (only hunters who answered: their version is known)
    if p.t and p.v and now - p.t < 1800 then
      out[#out + 1] = {name = name, t = p.t, v = p.v, score = p.score or 0, g = p.g, guild = p.guild}
    end
  end
  table.sort(out, function(x, y) if x.t ~= y.t then return x.t > y.t end return x.name < y.name end)
  return out
end

-- Events for a filter: all / quest / rare / hunter / other; mine = only your own.
function F:List(filter, mine)
  local out = {}
  for _, e in ipairs(self.events) do
    if (filter == "all" or self.GROUP[e.kind] == filter) and (not mine or e.mine) then out[#out + 1] = e end
  end
  return out
end

-- Learned quests summary for the contribution block.
function F:QuestCounts()
  local L = PSS.QuestLearn
  local n, ok, mine = 0, 0, 0
  if L then
    for _, rec in pairs(L:Records()) do
      n = n + 1
      if L:Confirmed(rec) then ok = ok + 1 end
      if rec.me then mine = mine + 1 end
    end
  end
  return n, ok, mine
end
