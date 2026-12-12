-- Gear Road's goal is the best gear before raids (bug pass, 2026-12-12).
--
-- The goal card says "Best gear before raids", but the goal took every
-- piece the scan found, so a raid boss's drop or the reward of a quest
-- that needs a raid became the goal.
--
-- What must hold:
--   1. A raid's drop is never the goal; the best piece from somewhere else
--      is, even one the raid's drop had beaten off the slot's road.
--   2. The reward of a quest that needs a raid is never the goal.
--   3. A slot whose only better gear is a raid's counts as done.
--   4. A piece with a raid's drop and another place too stays, without the
--      raid.
--   5. The stops before the goal are as they were.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("gearroadraids")

local ARMOR, LEATHER = 4, 2
local function Agi(n) return { ITEM_MOD_AGILITY_SHORT = n } end
local function Piece(loc, n, level)
    return { loc = loc, class = ARMOR, subclass = LEATHER, stats = Agi(n), bind = 0, minLevel = level }
end

local ITEMS = {
    ["item:800"] = Piece("INVTYPE_HEAD", 5),         -- worn
    ["item:810"] = Piece("INVTYPE_CHEST", 5),        -- worn
    ["item:820"] = Piece("INVTYPE_LEGS", 5),         -- worn
    ["item:830"] = Piece("INVTYPE_FEET", 5),         -- worn
    ["item:1301"] = Piece("INVTYPE_HEAD", 14, 55),   -- a dungeon's drop
    ["item:1302"] = Piece("INVTYPE_HEAD", 30, 60),   -- a raid's drop
    ["item:1303"] = Piece("INVTYPE_HEAD", 20, 60),   -- a vendor's, at 60 too
    ["item:1401"] = Piece("INVTYPE_CHEST", 40, 58),  -- a raid quest's reward
    ["item:1402"] = Piece("INVTYPE_CHEST", 20, 58),  -- a vendor's
    ["item:1501"] = Piece("INVTYPE_LEGS", 30, 60),   -- a raid's drop, nothing else for the slot
    ["item:1601"] = Piece("INVTYPE_FEET", 30, 60),   -- a raid's drop, a vendor's too
}

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER", 3 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems(ITEMS, { [1] = "item:800", [5] = "item:810", [7] = "item:820", [8] = "item:830" }, { [0] = {} }, 40)

local S = ns.Sources
ns.Crafts.ITEMS = {}
ns.RollData.ITEMS = {}
S.ZONES = { [12] = "Elwynn Forest" }
S.NPCS = { [1] = { "Corina Steele", 12, 41.5, 65.9, "A" } }
S.FOREVER = {}
S.QUESTS = { [500] = { "The Dragon's Head", 55, 60, 0, 0, "Marshal Maxwell", 12, 10, 10, "", "raid" } }
S.DUNGEONS = {
    ["229"] = { "Blackrock Spire", 55, 60, "Blackrock Mountain", "" },
    ["249"] = { "Onyxia's Lair", 60, 60, "Dustwallow Marsh", "", true },
}
S.BOSSES = { [1] = { "Overlord Wyrmthalak", "229", 60 }, [2] = { "Onyxia", "249", 63 } }
S.ITEMS = {
    [1301] = { 55, 60, 0, 0, 0, d = { 1, 20 } },
    [1302] = { 60, 70, 0, 0, 0, d = { 2, 20 } },
    [1303] = { 60, 60, 0, 0, 100, v = { 1, 0 } },
    [1401] = { 58, 60, 0, 0, 0, q = { 500 } },
    [1402] = { 58, 60, 0, 0, 100, v = { 1, 0 } },
    [1501] = { 60, 70, 0, 0, 0, d = { 2, 20 } },
    [1601] = { 60, 70, 0, 0, 100, d = { 2, 20 }, v = { 1, 0 } },
}
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
ns.db.questLevelsAbove = ns.Finder.QUEST_LEVELS_ANY

local Road, Finder = ns.GearRoad, ns.Finder
local player = Finder:Player()
local found = Finder:Build(nil, 60 - player.level, nil, true)
local read = Road.Read(found, player, ns.FinderUI:KindFilter())

local goal = read.stops[#read.stops]
suite.check("the last stop is the goal", goal.kind == "goal" and goal.level == 60)
local bySlot = {}
for _, step in ipairs(goal.steps) do bySlot[step.slot] = step.pick end

-- The scan itself found the raid's gear: the test leans on it.
local scanned = {}
for _, list in pairs(found.all) do
    for _, pick in ipairs(list) do scanned[pick.itemID] = true end
end
suite.check("the scan found the raid's helm and the raid quest's chest", scanned[1302] and scanned[1401])

-- 1.
suite.check("the goal's helm is the vendor's, not the raid's", bySlot[1] and bySlot[1].itemID == 1303,
    bySlot[1] and bySlot[1].itemID)
-- 2.
suite.check("the goal's chest is the vendor's, not the raid quest's", bySlot[5] and bySlot[5].itemID == 1402,
    bySlot[5] and bySlot[5].itemID)
-- 3.
suite.check("legs only a raid betters are not in the goal", bySlot[7] == nil, bySlot[7] and bySlot[7].itemID)
suite.check("and count as done", read.done == read.total - 3, ("%s of %s"):format(tostring(read.done), tostring(read.total)))
-- 4.
local feet = bySlot[8]
suite.check("boots a vendor sells too stay in the goal", feet and feet.itemID == 1601, feet and feet.itemID)
suite.check("with the vendor alone", feet and #feet.sources == 1 and feet.sources[1].kind == "vendor",
    feet and #feet.sources)
suite.check("a raid's drop and a raid's quest are told as such",
    Road.RaidSource({ kind = "dungeon", raid = true }) and Road.RaidSource({ kind = "quest", group = "raid" })
    and Road.RaidSource({ kind = "quest", chainGroup = "raid" })
    and not Road.RaidSource({ kind = "dungeon" }) and not Road.RaidSource({ kind = "quest", group = "dungeon" })
    and not Road.RaidSource({ kind = "vendor" }))
-- 5.
local spire
for index = 2, #read.stops - 1 do
    local stop = read.stops[index]
    if stop.level == 55 then spire = stop end
end
suite.check("the stop at 55 is still the dungeon's helm",
    spire and spire.steps[1] and spire.steps[1].pick.itemID == 1301 and Road.Head(spire) == "Blackrock Spire",
    spire and Road.Head(spire))

suite.done()
