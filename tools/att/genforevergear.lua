-- Build PetSkillScout/GearForever.lua from ATT's Forever database (MIT):
-- hunter-usable gear that WoW Forever added under its own item IDs (new
-- dungeon drops, quest rewards, vendor and crafted items) - the classic item
-- list (GearData.lua) does not have them. Only names, slots and sources are
-- written: the stats come from the game itself when the item is loaded.
-- Usage (from tools/att): lua5.1 genforevergear.lua <.contrib/.db> <out> <commit> <GearData.lua> <CraftData.lua>
--   <ItemSearchName.csv> <VendorDB.lua> <QuestDB.lua>
-- Quest rewards (PSS.QuestItems in QuestDB.lua) are left out: the Gear tab
-- builds those itself, with the quest's class and raid.
local BASE, OUT, COMMIT, GEAR, CRAFT, ISN, VENDORS, QUESTDB = arg[1], arg[2], arg[3], arg[4], arg[5], arg[6], arg[7], arg[8]
dofile("driver.lua")

-- Items the classic lists already have: left to them.
local known = {}
for _, f in ipairs({GEAR, CRAFT}) do
  local fh = f and io.open(f)
  if fh then
    for l in fh:lines() do local id = l:match("^%s*{id=(%d+),") if id then known[tonumber(id)] = true end end
    fh:close()
  end
end
-- Quest rewards: QuestDB.lua's PSS.QuestItems.
do
  local fh = QUESTDB and io.open(QUESTDB)
  if fh then
    local inItems = false
    for l in fh:lines() do
      if l:find("^PSS%.QuestItems") then inItems = true
      elseif inItems then local id = l:match("^%[(%d+)%]=") if id then known[tonumber(id)] = true end end
    end
    fh:close()
  end
end
-- Required level and item level from the client's item table (ItemSearchName).
local req, ilvl, qual, iname = {}, {}, {}, {}
do
  local fh = assert(io.open(ISN))
  local head = fh:read("*l")
  for l in fh:lines() do
    -- ID,"Name",Quality,Expansion,MinFaction,MinRep,AllowableClass,RequiredLevel,...,ItemLevel,...
    -- The name is quoted only when it has spaces or commas.
    local id, nm, rest = l:match("^(%d+),\"([^\"]*)\",(.*)$")
    if not id then id, nm, rest = l:match("^(%d+),([^,\"]*),(.*)$") end
    if id then
      iname[tonumber(id)] = nm
      local f = {}
      for v in (rest .. ","):gmatch("([^,]*),") do f[#f + 1] = v end
      req[tonumber(id)] = tonumber(f[6]) or 0
      qual[tonumber(id)] = tonumber(f[1])
      ilvl[tonumber(id)] = tonumber(f[10]) or 0
    end
  end
  fh:close()
end

local IDB = (_ and _.ItemDB) or ItemDB or (AllTheThings and AllTheThings.ItemDB) or {}
-- Items ATT's item export lacks (older classic items it only names in its
-- source files): class, slot and quality from the game's item tables.
local ITEMCSV = ISN and ISN:gsub("ItemSearchName", "Item")
local CSV = {}
do
  local fh = ITEMCSV and io.open(ITEMCSV)
  if fh then
    fh:read("*l")
    for l in fh:lines() do
      -- ID,ClassID,SubclassID,Material,InventoryType,...
      local id, cl, sc, _, inv = l:match("^(%d+),(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+),")
      if id then CSV[tonumber(id)] = {class = tonumber(cl), subclass = tonumber(sc), inventoryType = tonumber(inv)} end
    end
    fh:close()
  end
end
local function ItemInfo(id)
  local d = IDB[id]
  if d then return d end
  local c = CSV[id]
  if not (c and iname[id] and (c.inventoryType or 0) > 0) then return nil end
  return {class = c.class, subclass = c.subclass, inventoryType = c.inventoryType, equippable = 1,
    name = iname[id], q = qual[id], iLvl = ilvl[id]}
end
-- Slot of an inventory type, as the Gear tab names it.
local SLOT = {[1] = "head", [2] = "neck", [3] = "shoulder", [5] = "chest", [20] = "chest", [6] = "waist",
  [7] = "legs", [8] = "feet", [9] = "wrist", [10] = "hands", [11] = "finger", [12] = "trinket",
  [13] = "onehand", [21] = "mainhand", [22] = "offhand", [17] = "twohand", [15] = "ranged", [26] = "ranged",
  [16] = "back"}
-- Weapons a hunter can use (item class 2 subclass -> kind); no maces, wands, thrown, fishing poles.
local WEAPON = {[0] = "axe", [1] = "axe", [2] = "bow", [3] = "gun", [6] = "polearm", [7] = "sword", [8] = "sword",
  [10] = "staff", [13] = "fist", [15] = "dagger", [18] = "crossbow"}
-- Armour a hunter wears (class 4): misc (jewellery, trinkets), cloth (cloaks), leather, mail.
local ARMOR = {[0] = true, [1] = true, [2] = true, [3] = true}

local function usable(id)
  local d = ItemInfo(id)
  if not d or not d.equippable then return nil end
  local slot = SLOT[d.inventoryType or 0]
  if not slot then return nil end
  local q = d.q or qual[id] or 0
  if q < 2 or type(d.name) ~= "string" or d.name == "" or d.name:find("^Monster %-") then return nil end
  if type(d.classes) == "table" then
    local ok = false
    for _, c in ipairs(d.classes) do if c == 3 then ok = true end end
    if not ok then return nil end
  end
  local kind
  if d.class == 2 then
    kind = WEAPON[d.subclass or -1]
    if not kind then return nil end
  elseif d.class == 4 then
    if not ARMOR[d.subclass or -1] then return nil end
    -- Cloth only as a cloak.
    if d.subclass == 1 and slot ~= "back" then return nil end
    kind = ({[1] = "cloth", [2] = "leather", [3] = "mail"})[d.subclass]
  else
    return nil
  end
  return d, slot, kind
end

-- Walk with the context every item inherits: instance (map), raid, the NPC
-- that drops it, the quest that gives it, the profession that makes it.
-- NPC and instance names from the comments of ATT's source files
-- ("n(1853, {	-- Darkmaster Gandling", "creatureID = 261812,	-- Thunderhoof",
-- "instanceroot(3001, {	-- The Shaper's Terrace").
local NPCN, INSTN = {}, {}
do
  local p = io.popen('find "' .. BASE .. '/forever" -name "*.lua" -not -path "*/.config/*"')
  for f in p:lines() do
    local fh = io.open(f, "rb")
    if fh then
      for line in fh:lines() do
        local id, nm = line:match("[^%w_]n%((%d+)%s*,.-%-%-%s*(.-)%s*$")
        if not id then id, nm = line:match("creatureID%s*=%s*(%d+),?%s*%-%-%s*(.-)%s*$") end
        if not id then id, nm = line:match("npcID%s*=%s*(%d+),?%s*%-%-%s*(.-)%s*$") end
        if id and nm ~= "" and not NPCN[tonumber(id)] then NPCN[tonumber(id)] = nm end
        local iid, inm = line:match("inst[a-z]*%((%d+)%s*,.-%-%-%s*(.-)%s*$")
        if iid and inm ~= "" and not INSTN[tonumber(iid)] then INSTN[tonumber(iid)] = inm end
      end
      fh:close()
    end
  end
  p:close()
end
-- Items sold by a vendor (VendorDB, from genvendors.lua): a vendor source.
local VEND = {}
do
  local fh = io.open(VENDORS or "")
  if fh then
    for l in fh:lines() do
      local id, npc = l:match("^%[(%d+)%]={(%d+),")
      if id then
        local t = {[tonumber(npc)] = true}
        local h = l:match("h={(%d+),")
        if h then t[tonumber(h)] = true end
        VEND[tonumber(id)] = t
      end
    end
    fh:close()
  end
end
local function npcName(id)
  local n = (NNAME and NNAME[id]) or NPCN[id]
  return n and (n:gsub("%s*<.->", ""))
end

local SKIP = {NeverImplemented = true, Unsorted = true, Secrets = true, Promotions = true, HiddenQuestTriggers = true,
  ItemDB = true, _petDB = true, Holidays = true}
local found = {} -- id -> {sources}
local function add(id, s)
  local t = found[id]
  if not t then t = {}; found[id] = t end
  for _, o in ipairs(t) do
    if o.t == s.t and o.n == s.n and o.m == s.m then return end
  end
  t[#t + 1] = s
end
local function walk(node, ctx, depth)
  if type(node) ~= "table" or depth > 60 then return end
  local c = ctx
  local function fork() if c == ctx then c = {}; for k, v in pairs(ctx) do c[k] = v end end end
  if rawget(node, "instanceID") then
    fork(); c.inst = node.instanceID; c.raid = rawget(node, "isRaid") and true or nil
    local maps = rawget(node, "maps")
    c.map = (type(maps) == "table" and maps[1]) or rawget(node, "mapID") or c.map
  elseif rawget(node, "mapID") and not c.inst then
    fork(); c.map = node.mapID
  end
  local npc = rawget(node, "npcID") or rawget(node, "creatureID")
  if npc and not rawget(node, "questID") then
    fork(); c.npc = npc; c.quest = nil
    local r = rawget(node, "races")
    c.side = (r ~= nil and r == HORDE_ONLY and "H") or (r ~= nil and r == ALLIANCE_ONLY and "A") or nil
  end
  if rawget(node, "questID") then fork(); c.quest = node.questID; c.qname = QNAME and QNAME[node.questID]; c.npc = nil end
  local sk = rawget(node, "professionID") or rawget(node, "requireSkill")
  if sk then fork(); c.skill = sk; c.learned = rawget(node, "learnedAt") or c.learned end
  if rawget(node, "headerID") and RARES and node.headerID == RARES then fork(); c.rare = true end
  local id = rawget(node, "itemID")
  if id and not known[id] then
    local d, slot = usable(id)
    if d then
      local s
      local where = c.inst and INSTN[c.inst]
      if c.root == "Professions" or c.root == "Craftables" then
        s = {t = "c", skill = c.skill, s = c.learned}
      elseif c.quest then
        s = {t = "q", q = c.quest, n = c.qname}
      elseif c.npc and VEND[id] and VEND[id][c.npc] and npcName(c.npc) then
        s = {t = "v", n = npcName(c.npc), f = c.side}
      elseif c.npc and npcName(c.npc) then
        s = {t = "d", n = npcName(c.npc), i = where, m = c.map, inst = c.inst and true or nil, raid = c.raid, rare = c.rare}
      elseif c.root == "WorldDrops" then
        s = {t = "w"}
      elseif where then
        s = {t = "z", z = where, raid = c.raid}
      elseif c.map then
        s = {t = "z", m = c.map, raid = c.raid}
      end
      if s then add(id, s) end
    end
  end
  local g = rawget(node, "groups") or rawget(node, "g")
  if type(g) == "table" then for _, ch in ipairs(g) do walk(ch, c, depth + 1) end end
  for i = 1, #node do if type(node[i]) == "table" then walk(node[i], c, depth + 1) end end
end
for k, v in pairs(AllTheThings) do
  if type(v) == "table" and not SKIP[k] then walk(v, {root = tostring(k)}, 0) end
end

local PROF = {[164] = "Blacksmithing", [165] = "Leatherworking", [197] = "Tailoring", [202] = "Engineering",
  [171] = "Alchemy", [333] = "Enchanting",
  -- specialisations: their profession
  [9787] = "Blacksmithing", [9788] = "Blacksmithing", [17039] = "Blacksmithing", [17040] = "Blacksmithing",
  [17041] = "Blacksmithing", [10656] = "Leatherworking", [10658] = "Leatherworking", [10660] = "Leatherworking",
  [20219] = "Engineering", [20222] = "Engineering"}
local ids = {}
for id in pairs(found) do ids[#ids + 1] = id end
table.sort(ids)
local fh = assert(io.open(OUT, "w"))
fh:write("-- Hunter gear that WoW Forever added under its own item IDs (generated by tools/att/genforevergear.lua,\n")
fh:write("-- do not edit by hand). Data: AllTheThings Forever database, commit " .. (COMMIT or "?") .. ", MIT licence\n")
fh:write("-- (QuestDB-LICENSE.txt); levels from the game's item table. No stats: the game gives them when the item\n")
fh:write("-- is loaded. src: t=d drop {n npc, m uiMapID, b in a dungeon, raid, r rare}, t=q quest {n}, t=v vendor,\n")
fh:write("-- t=c crafted {p profession, s skill}, t=w world drop, t=z zone drop {m}.\n")
fh:write("local PSS = PetSkillScout\nPSS.GearForever = {\n")
local n, byslot = 0, {}
for _, id in ipairs(ids) do
  local d, slot, kind = usable(id)
  local r = req[id] or 0
  local il = ilvl[id] or d.iLvl or 0
  -- Forever rewards often need no level at all (1): the item level tells.
  local lvl = r > 1 and r or math.max(1, math.min(60, il - 5))
  if il >= 10 and lvl <= 60 then
    local src = {}
    for _, s in ipairs(found[id]) do
      local f
      if s.t == "d" then
        f = string.format("{t=\"d\",n=%q", s.n)
        if s.i then f = f .. string.format(",i=%q", s.i) elseif s.m then f = f .. ",m=" .. s.m end
        if s.inst then f = f .. ",b=true" end
        if s.raid then f = f .. ",raid=true" end
        if s.rare then f = f .. ",r=2" end
        f = f .. "}"
      elseif s.t == "q" then
        f = s.n and string.format("{t=\"q\",n=%q}", s.n) or "{t=\"q\"}"
      elseif s.t == "c" then
        local p = PROF[s.skill or 0]
        if p then f = tonumber(s.s) and string.format("{t=\"c\",p=%q,s=%d}", p, tonumber(s.s)) or string.format("{t=\"c\",p=%q}", p) end
      elseif s.t == "v" then
        f = s.f and string.format("{t=\"v\",n=%q,f=%q}", s.n, s.f) or string.format("{t=\"v\",n=%q}", s.n)
      elseif s.t == "w" then
        f = "{t=\"w\"}"
      elseif s.t == "z" then
        f = s.z and string.format("{t=\"z\",z=%q%s}", s.z, s.raid and ",raid=true" or "")
          or string.format("{t=\"z\",m=%d%s}", s.m, s.raid and ",raid=true" or "")
      end
      if f then src[#src + 1] = f end
    end
    -- Only from raids: marked, the Gear tab shows it when raids are open.
    local allRaid = true
    for _, x in ipairs(found[id]) do if not x.raid then allRaid = false end end
    if #src > 0 then
      local line = string.format("{id=%d,n=%q,slot=%q,kind=%q,req=%d,lvl=%d,il=%d,q=%d,st={},forever=true,%ssrc={%s}},",
        id, d.name, slot, kind or "", r, lvl, il, d.q or qual[id] or 2, allRaid and "raid=true," or "", table.concat(src, ","))
      fh:write(line, "\n")
      n = n + 1
      byslot[slot] = (byslot[slot] or 0) + 1
    end
  end
end
fh:write("}\n")
fh:close()
local s = {}
for k, v in pairs(byslot) do s[#s + 1] = k .. "=" .. v end
table.sort(s)
io.stderr:write("forever gear items " .. n .. " (" .. table.concat(s, " ") .. ")\n")
