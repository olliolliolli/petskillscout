-- Copyright (c) 2025-2026 DarthRev1. All rights reserved. See LICENSE.txt.
-- "A newer version is out": addons cannot ask CurseForge, so players with the
-- addon tell each other their version in a hidden addon message (guild and
-- group, never inside instances where the client may block them). A newer one
-- gives one chat line and is remembered for the next login; an older one gets
-- our version back so its owner learns too. Nothing goes to visible chat.
-- Same scheme as OneButtonRotation (Update.lua), own prefix.
local PSS = PetSkillScout
local U = {}
PSS.Update = U
local PREFIX = "PSSver1"
U.PREFIX = PREFIX

local function Plain(v) if issecretvalue and issecretvalue(v) then return nil end return v end
local function Now() return GetTime and GetTime() or 0 end

function U.MyVersion()
  local v = PSS.version
  return type(v) == "string" and v ~= "" and v or nil
end

-- "3.10.0" > "3.9.2"
function U.Newer(a, b)
  local pa, pb = {}, {}
  for n in tostring(a):gmatch("%d+") do pa[#pa + 1] = tonumber(n) end
  for n in tostring(b):gmatch("%d+") do pb[#pb + 1] = tonumber(n) end
  for i = 1, math.max(#pa, #pb) do
    local x, y = pa[i] or 0, pb[i] or 0
    if x ~= y then return x > y end
  end
  return false
end

local function InInstance()
  if type(IsInInstance) ~= "function" then return false end
  local ok, inside = pcall(IsInInstance)
  return ok and Plain(inside) == true
end

local lastSent = {}
local function Send(dist)
  if InInstance() then return end
  local my = U.MyVersion()
  if not my then return end
  if lastSent[dist] and Now() - lastSent[dist] < 60 then return end
  lastSent[dist] = Now()
  local reg = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
  if reg then pcall(reg, PREFIX) end
  local fn = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
  if type(fn) == "function" then pcall(fn, PREFIX, "V~" .. my, dist) end
end
U.Send = Send

local function GroupDist()
  if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  if IsInRaid and IsInRaid() then return "RAID" end
  if IsInGroup and IsInGroup() then return "PARTY" end
end

function U.Broadcast()
  if IsInGuild and IsInGuild() then Send("GUILD") end
  local g = GroupDist()
  if g then Send(g) end
end

-- A version another client claims: only a plausible next one (the same major
-- version a minor step ahead at most, or the next major's first releases).
-- "3.999" or "9.0" is made up - it would nag everyone about an update for ever.
function U.Plausible(ver, my)
  my = my or U.MyVersion()
  if type(ver) ~= "string" or type(my) ~= "string" then return false end
  local a, b, c = ver:match("^(%d+)%.(%d+)%.?(%d*)$")
  local x, y, z = my:match("^(%d+)%.(%d+)%.?(%d*)$")
  a, b, c, x, y, z = tonumber(a), tonumber(b), tonumber(c) or 0, tonumber(x), tonumber(y), tonumber(z) or 0
  if not (a and b and x and y) then return false end
  if a == x then
    if b == y then return c <= z + 60 end
    return b == y + 1 and c <= 60
  end
  return a == x + 1 and b <= 1 and c <= 60
end

local told = false
local function Say(ver, my)
  PSS:Print(string.format(PSS:L("newVersion"), ver, my))
end
-- One line per session, whoever noticed it first (this file or the network).
function U.Notify(ver)
  local my = U.MyVersion()
  if not (my and type(ver) == "string" and U.Newer(ver, my) and U.Plausible(ver, my)) then return end
  if PetSkillScoutDB and (not PetSkillScoutDB.newerVersion or U.Newer(ver, PetSkillScoutDB.newerVersion)) then
    PetSkillScoutDB.newerVersion = ver
  end
  if not told then told = true; Say(ver, my) end
end

function U.OnVersion(ver, sender, dist)
  local my = U.MyVersion()
  if not (my and type(ver) == "string" and ver:match("^%d+%.%d+%.?%d*$")) then return end
  local me = UnitName and Plain(UnitName("player"))
  local who = type(sender) == "string" and (sender:match("^([^%-]+)") or sender) or nil
  if not who or who == me then return end
  -- Made-up versions are ignored (U.Plausible).
  if U.Newer(ver, my) and not U.Plausible(ver, my) then return end
  if U.Newer(ver, my) then
    U.Notify(ver)
  elseif U.Newer(my, ver) and (dist == "GUILD" or dist == "PARTY" or dist == "RAID" or dist == "INSTANCE_CHAT") then
    Send(dist)
  end
end

function U.Remind()
  local my, seen = U.MyVersion(), PetSkillScoutDB and PetSkillScoutDB.newerVersion
  if not (my and seen) then return end
  if U.Newer(seen, my) and U.Plausible(seen, my) then
    if not told then told = true; Say(seen, my) end
  else
    PetSkillScoutDB.newerVersion = nil -- updated since
  end
end

local f = CreateFrame("Frame")
U.frame = f
for _, e in ipairs({"PLAYER_LOGIN", "CHAT_MSG_ADDON", "GROUP_ROSTER_UPDATE"}) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, e, a1, a2, a3, a4)
  if e == "CHAT_MSG_ADDON" then
    if a1 ~= PREFIX then return end
    local ver = type(a2) == "string" and a2:match("^V~(.+)$")
    if ver then pcall(U.OnVersion, ver, Plain(a4), a3) end
  elseif e == "PLAYER_LOGIN" then
    local reg = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
    if reg then pcall(reg, PREFIX) end
    if C_Timer and C_Timer.After then
      C_Timer.After(8, function() pcall(U.Remind) end)
      C_Timer.After(20, function() pcall(U.Broadcast) end)
    end
  elseif e == "GROUP_ROSTER_UPDATE" then
    pcall(U.Broadcast)
  end
end)
