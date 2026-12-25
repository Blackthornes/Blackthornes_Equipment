-- Shipped data that is held lightly (2026-12-25).
--
--   1. Data/QuestEnds.lua keeps its rows as text and makes a quest's table
--      when it is asked for. Every row must read as Lua itself reads it.
--   2. Data/ForeverDrops.lua hands one table to every item with the same
--      drop.
--   3. Data/Sources.lua hands one list to every item with the same vendors,
--      quests or drops, and what is learned in game never writes into one.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("lightdata")
local ns = env.Load()

-- 1.
local ends = ns.Sources.ENDS
suite.check("nothing is made before it is asked for", next(ends) == nil)

local function Same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for key, value in pairs(a) do if not Same(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end

local rows, wrong, first = 0, 0, nil
for line in io.lines(lfs_cwd .. "/Data/QuestEnds.lua") do
    local id, row = line:gsub("\r$", ""):match("^%[(%d+)%] = (.*),$")
    if id then
        rows = rows + 1
        first = first or tonumber(id)
        if not Same(assert(loadstring("return " .. row))(), ends[tonumber(id)]) then wrong = wrong + 1 end
    end
end
suite.check("every row reads the same", rows > 1500 and wrong == 0, wrong .. " of " .. rows)
suite.check("a row is made once", ends[first] == ends[first] and rawget(ends, first) ~= nil)
suite.check("a quest with no row has none", ends[999999] == nil and ends.x == nil and ends[1.5] == nil)

-- 2.
local seen, tables, uses, twice = {}, 0, 0, 0
local texts = {}
for _, drops in pairs(ns.Sources.FOREVER) do
    for _, drop in ipairs(drops) do
        uses = uses + 1
        if not seen[drop] then
            seen[drop], tables = true, tables + 1
            local text = table.concat({ drop[1], drop[2], drop[3] }, "|")
            if texts[text] then twice = twice + 1 end
            texts[text] = true
        end
    end
end
suite.check("the same drop is one table", twice == 0 and tables < uses / 2, tables .. " tables, " .. uses .. " drops")

-- 3.
local S = ns.Sources
local users = {}
for itemID, item in pairs(S.ITEMS) do
    if item.v then
        users[item.v] = users[item.v] or {}
        table.insert(users[item.v], itemID)
    end
end
local one, two
for _, ids in pairs(users) do if ids[2] then one, two = ids[1], ids[2] break end end
suite.check("items with the same vendors share a list", one ~= nil)
local list = S.ITEMS[one].v
local before = table.concat(list, ",")
ns.NPCSpots:LayVendor(990001, { name = "Test Vendor", side = "AH", items = { [one] = { 100, 1, 5 } } })
suite.check("a vendor met in game is put on the one item",
    S.ITEMS[one].v[#S.ITEMS[one].v - 1] == 990001 and #S.ITEMS[one].v == #list + 2)
suite.check("and on no other", S.ITEMS[two].v == list and table.concat(list, ",") == before)

local given
users = {}
for _, item in pairs(S.ITEMS) do
    if item.q and #item.q > 0 then
        if users[item.q] then given = item.q break end
        users[item.q] = true
    end
end
local owners = {}
for itemID, item in pairs(S.ITEMS) do if item.q == given then owners[#owners + 1] = itemID end end
before = table.concat(given, ",")
ns.QuestLearn:Lay(990002, { title = "Test Quest", level = 5, side = "AH", rewards = { { owners[1], 1, 5, true } } })
suite.check("a quest met in game is put on the one item", S.ITEMS[owners[1]].q[#given + 1] == 990002)
suite.check("and on no other either", S.ITEMS[owners[2]].q == given and table.concat(given, ",") == before)

suite.done()
