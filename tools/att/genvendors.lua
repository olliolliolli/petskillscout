-- Build PetSkillScout/VendorDB.lua from ATT's Forever database (MIT):
-- for gear sold by NPC vendors, where the vendor stands and the reputation
-- the item needs (ATT ItemDB minReputation), plus holiday-only vendors.
local BASE, OUT, COMMIT = arg[1], arg[2], arg[3]
local vend = {} -- item -> {npc, x, y, m, rep = {faction, value}, hol}
-- Each side is sent to its own vendor: the entry is the Alliance one (or a
-- vendor for both), h = {...} the Horde one when it is another vendor;
-- side = "A" / "H" when only that side's vendors sell it.
local byFac = {} -- item -> {A = vendor, H = vendor, N = vendor}
local rejected = {} -- NPCs with goods outside a vendors header
local function coordOf(n)
  local c = rawget(n, "coord") or (type(rawget(n, "coords")) == "table" and n.coords[1])
  if type(c) == "table" and type(c[1]) == "table" then c = c[1] end
  if type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number" then return c end
end
local function items(node, out, depth)
  if type(node) ~= "table" or depth > 4 then return end
  local id = rawget(node, "itemID")
  -- (an item's own groups are its contents, not more goods of the vendor)
  if id then out[#out + 1] = node; return end
  local g = rawget(node, "groups") or rawget(node, "g")
  if type(g) == "table" then for _, ch in ipairs(g) do items(ch, out, depth + 1) end end
end
__visit = function(node)
  -- Rare creatures (n(RARES, ...)) drop their items, they do not sell them.
  if RARES and rawget(node, "headerID") == RARES then
    local kids = rawget(node, "groups") or rawget(node, "g") or node
    for _, ch in ipairs(kids) do if type(ch) == "table" then rawset(ch, "__drops", true) end end
  end
  -- Only NPCs under a vendors header sell (a world event boss with a single
  -- position, like Princess Tempestria, drops her items).
  if VENDORS and rawget(node, "headerID") == VENDORS then
    local kids = rawget(node, "groups") or rawget(node, "g") or node
    for _, ch in ipairs(kids) do if type(ch) == "table" then rawset(ch, "__sells", true) end end
  end
  local npc = rawget(node, "npcID")
  if not npc or rawget(node, "__drops") then return end
  if VENDORS and not rawget(node, "__sells") then
    -- Listed, so a real vendor outside the header shows up at the next update.
    if coordOf(node) then
      local l = {}
      items(node, l, 0)
      if #l > 0 then rejected[#rejected + 1] = npc end
    end
    return
  end
  local c = coordOf(node)
  if not c then return end
  local list = {}
  items(node, list, 0)
  local r = rawget(node, "races")
  local f = (r ~= nil and r == HORDE_ONLY and "H") or (r ~= nil and r == ALLIANCE_ONLY and "A") or "N"
  for _, it in ipairs(list) do
    local id = it.itemID
    local v = {npc = npc, x = c[1], y = c[2], m = c[3], rep = rawget(it, "minReputation") or rawget(node, "minReputation"),
      hol = rawget(it, "e") or rawget(node, "e")}
    -- A vendor that is always there before one only during a holiday.
    local function better(old) return not old or (old.hol and not v.hol) end
    if better(vend[id]) then vend[id] = v end
    byFac[id] = byFac[id] or {}
    if better(byFac[id][f]) then byFac[id][f] = v end
  end
end
dofile("driver.lua")
local DB = (_ and _.ItemDB) or ItemDB or {}
local n = 0
local fh = assert(io.open(OUT, "w"))
fh:write("-- Vendors of hunter-usable gear: generated from AllTheThings (Forever), commit " .. (COMMIT or "?") .. ", MIT licence (QuestDB-LICENSE.txt).\n")
fh:write("-- [item] = {npc, x, y, uiMapID, rep = {factionID, standing}, hol = event, h = the Horde vendor when another, side = A / H when only that side can buy}\n")
fh:write("local PSS = PetSkillScout\nPSS.VendorDB = {\n")
local ids = {}
for id in pairs(vend) do ids[#ids + 1] = id end
table.sort(ids)
local split, oneSide = 0, 0
local function Rep(v, d)
  local rep = v.rep or d.minReputation
  if type(rep) == "table" and rep[1] then return string.format(",rep={%d,%d}", rep[1], rep[2] or 0) end
  return ""
end
for _, id in ipairs(ids) do
  local v, d = vend[id], DB[id] or {}
  -- (ATT marks every item "equippable": gear is what has an inventory type)
  if (d.inventoryType or 0) > 0 then
    local bf = byFac[id] or {}
    local A, H = bf.A or bf.N, bf.H or bf.N
    local h, side
    if A and H then
      v = A
      if H ~= A then h = H; split = split + 1 end
    elseif A or H then
      v, side = A or H, A and "A" or "H"; oneSide = oneSide + 1
    end
    local f = string.format("[%d]={%d,%.1f,%.1f,%d", id, v.npc, v.x, v.y, v.m) .. Rep(v, d)
    if v.hol then f = f .. ",hol=" .. tostring(v.hol) end
    if side then f = f .. string.format(",side=%q", side) end
    if h then
      f = f .. string.format(",h={%d,%.1f,%.1f,%d", h.npc, h.x, h.y, h.m) .. Rep(h, d)
      if h.hol then f = f .. ",hol=" .. tostring(h.hol) end
      f = f .. "}"
    end
    fh:write(f .. "},\n"); n = n + 1
  end
end
io.stderr:write("vendor items per faction " .. split .. ", one side only " .. oneSide .. "\n")
fh:write("}\n"); fh:close()
io.stderr:write("vendor gear items " .. n .. "\n")
io.stderr:write("not vendors (outside a vendors header): " .. table.concat(rejected, " ") .. "\n")
