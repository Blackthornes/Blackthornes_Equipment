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

--------------------------------------------------------------------------------
-- What kind of item it is
--------------------------------------------------------------------------------

local tables, kinds = {}, 0
for id = LOW, LOW + MANY - 1 do
    local info = Items:Info("item:" .. id)
    if not tables[info] then tables[info], kinds = true, kinds + 1 end
end
suite.check("items of one kind, level and quality share a table", kinds == 1, kinds)
local head = Items:Info("item:800")
suite.check("another slot has its own", head.equipLoc == "INVTYPE_HEAD" and not tables[head])

--------------------------------------------------------------------------------
-- A tooltip's lines
--------------------------------------------------------------------------------

local realGsub, gsubs = string.gsub, 0
string.gsub = function(...) gsubs = gsubs + 1 return realGsub(...) end
local stat, amount
for _ = 1, 50 do stat, amount = Items.HealthLine("Equip: Restores 3 health per 5 sec.") end
local first = gsubs
local format = _G.ITEM_MOD_HEALTH_REGEN
_G.ITEM_MOD_HEALTH_REGEN = "Stellt alle 5 Sek. %s Gesundheit wieder her."
local german, more = Items.HealthLine("Anlegen: Stellt alle 5 Sek. 7 Gesundheit wieder her.")
_G.ITEM_MOD_HEALTH_REGEN = format
string.gsub = realGsub
suite.check("the health line is read", stat == "hp5" and amount == 3, amount)
suite.check("its pattern is made once, not for every line", first <= 4, first)
suite.check("and again when the client's words change", german == "hp5" and more == 7, more)

--------------------------------------------------------------------------------
-- A quest that needs nothing first
--------------------------------------------------------------------------------

local Finder, S = ns.Finder, ns.Sources
S.QUESTS = {
    [90021] = { "Alone", 15, 18, 0, 0, "Marshal Dughan", 12, 42, 65, "" },
    [90022] = { "Second", 15, 18, 0, 0, "Marshal Dughan", 12, 42, 65, "First", p = 90023 },
    [90023] = { "First", 15, 18, 0, 0, "Marshal Dughan", 12, 42, 65, "" },
    [90024] = { "Named Only", 15, 18, 0, 0, "Marshal Dughan", 12, 42, 65, "Far Away" },
    [90025] = { "Round", 15, 18, 0, 0, "Marshal Dughan", 12, 42, 65, "", p = 90026 },
    [90026] = { "And Round", 15, 18, 0, 0, "Marshal Dughan", 12, 42, 65, "", p = 90025 },
    [90027] = { "After Theirs", 15, 18, 0, 0, "Marshal Dughan", 12, 42, 65, "", p = 90028 },
    [90028] = { "Theirs", 15, 18, 2, 0, "Grimtak", 12, 42, 65, "" },
}
S.NEEDS, S.NEEDED, S.HOLD = {}, {}, {}
local player = { faction = "A", raceBit = 1, classBit = 4, level = 20 }
local open
local kb = Made(function() for _ = 1, 200 do open = Finder:QuestOpenTo(90021, player) end end)
suite.check("a quest open to all is", open == true)
suite.check("asking makes nothing to clean up", kb < 1, kb)
suite.check("a quest after the other side's is not open", Finder:QuestOpenTo(90027, player) == false)
suite.check("quests that need each other end the walk", Finder:QuestOpenTo(90025, player) == true)
local chain, unknown = Finder:Chain(90021)
suite.check("nothing before it: an empty chain", #chain == 0 and unknown == nil)
chain, unknown = Finder:Chain(90022)
suite.check("the quest before it is on the chain", #chain == 1 and chain[1].questID == 90023 and unknown == nil)
chain, unknown = Finder:Chain(90024)
suite.check("one only named is told by name", #chain == 0 and unknown == "Far Away", unknown)

--------------------------------------------------------------------------------
-- The Dungeons tab's counts
--------------------------------------------------------------------------------

local DQ, Dungeons = ns.DungeonQuests, ns.DungeonsTab
local dungeonQuests = ns.DUNGEON_QUESTS
ns.DUNGEON_QUESTS = {}
for n = 1, 100 do
    ns.DUNGEON_QUESTS[90100 + n] = { "9001", "Quest " .. n, 15, 18, "", 0, "", "", 0, 0, 0, 0 }
end
S.DUNGEONS = { ["9001"] = { "Test Keep", 10, 20, "Westfall", "", false } }
DQ.version = (DQ.version or 0) + 1
local function Rows()
    for _, dungeon in ipairs(DQ:Build(true).dungeons) do
        if dungeon.key == "9001" then return dungeon.quests end
    end
end
local before, after = Rows(), Rows()
suite.check("a dungeon's quests are listed", #before == 100 and before[1].level == 18, #before)
suite.check("reading them again makes no new link to each quest",
    getmetatable(before[1]) ~= nil and rawequal(getmetatable(before[1]), getmetatable(after[1])))
DQ.version = DQ.version + 1
suite.check("laid out again, a row reads the new one", Rows()[1].title == before[1].title
    and not rawequal(getmetatable(Rows()[1]), getmetatable(before[1])))
ns.DUNGEON_QUESTS = dungeonQuests

local picks = {}
for n = 1, 200 do
    picks[n] = { itemID = 700000 + n, result = { verdict = "upgrade" },
        sources = { { kind = "dungeon", dungeon = "Test Keep" }, { kind = "dungeon", dungeon = "Test Keep" } } }
end
local found = { all = { [5] = picks, [16] = { picks[1] } } }
local counts
local made = Made(function() counts = Dungeons.Counts(found) end)
suite.check("each upgrade counts once for a dungeon", counts["9001"] == 200, counts["9001"])
suite.check("with no words made for each one", made < 20, made)

suite.done()
