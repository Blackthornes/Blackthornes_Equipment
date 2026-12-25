-- What an upgrade scan makes and keeps (Logic/Compare.lua, Logic/Finder.lua,
-- Data/Items.lua). A scan judges about a thousand items, so a table grown
-- field by field or made once an item is megabytes for the game to clean up.
-- Memory is counted here, never time.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("scanmemory")

local LOW, MANY = 5001, 200
local function Piece(loc, n)
    return { loc = loc, class = 4, subclass = 2, stats = { ITEM_MOD_AGILITY_SHORT = n }, bind = 0 }
end
local ITEMS = { ["item:800"] = Piece("INVTYPE_HEAD", 5), ["item:900"] = Piece("INVTYPE_CHEST", 90) }
for id = LOW, LOW + MANY - 1 do ITEMS["item:" .. id] = Piece("INVTYPE_CHEST", id % 40 + 1) end

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER", 3 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems(ITEMS, { [1] = "item:800", [5] = "item:900" }, { [0] = {} }, 20)

local Compare, Items = ns.Compare, ns.Items

--- KB made by fn, with nothing cleaned up meanwhile. The least of three
--- goes: now and then one also pays for Lua's own string table growing.
local function Made(fn)
    local least
    for _ = 1, 3 do
        collectgarbage("collect")
        collectgarbage("stop")
        local before = collectgarbage("count")
        fn()
        local made = collectgarbage("count") - before
        collectgarbage("restart")
        least = math.min(least or made, made)
    end
    return least
end

--------------------------------------------------------------------------------
-- A verdict
--------------------------------------------------------------------------------

local function JudgeAll()
    for id = LOW, LOW + MANY - 1 do Compare:Judge("item:" .. id) end
end
JudgeAll()
local each = Made(JudgeAll) * 1024 / MANY
suite.check("a verdict makes its own table and little else", each < 1150, each)

local a, b = Compare:Judge("item:5001"), Compare:Judge("item:5002")
suite.check("both are full verdicts", a.verdict == "downgrade" and a.slot == 5 and a.against == b.against
    and a.weights == b.weights and a.empty == false and a.hitCapped == false, a.verdict)
suite.check("verdicts against the same gear share the list of it",
    rawequal(a.replaced, b.replaced) and a.replaced[1] == "item:900" and #a.replaced == 1)

-- Other gear on: a new list, and the old verdict keeps what it had.
env.worn[5] = "item:5040"
local c = Compare:Judge("item:5001")
suite.check("a gear change makes a new list", c.replaced[1] == "item:5040", c.replaced[1])
suite.check("and leaves the old verdict's alone", a.replaced[1] == "item:900", a.replaced[1])
env.worn[5] = "item:900"

suite.done()
