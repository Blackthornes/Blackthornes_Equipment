-- The Dungeons tab's Raids list and a raid not open yet (bug pass,
-- 2026-12-12). The list still shows every raid's loot to browse, but a
-- closed raid read "None" for upgrades until it was clicked, and then its
-- own list counted its drops and quest rewards as upgrades, in green.
--
-- What must hold:
--   1. A closed raid's drops are still listed, none marked an upgrade, and
--      its count stays 0.
--   2. With Upgrades Only ticked its list is empty.
--   3. A quest inside it shows its reward with no gain.
--   4. An open raid's drops and quest rewards are marked as before.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("raidsnotopenlist")

local function Bracers(n, name)
    return { loc = "INVTYPE_WRIST", class = 4, subclass = 1, stats = { ITEM_MOD_INTELLECT_SHORT = n }, name = name }
end
local ITEMS = {
    ["item:900"] = Bracers(10, "Worn Bracers"),
    ["item:1001"] = Bracers(30, "Molten Bracers"),      -- Molten Core's drop
    ["item:1002"] = Bracers(31, "Hydraxian Bracers"),   -- a Molten Core quest's reward
    ["item:1003"] = Bracers(20, "Dragon Bracers"),      -- Onyxia's drop
    ["item:1004"] = Bracers(21, "Victory Bracers"),     -- an Onyxia quest's reward
}

local ns = env.Load()
_G.UnitClass = function() return "Priest", "PRIEST", 5 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems(ITEMS, { [9] = "item:900" }, {}, 60)
-- The fake game names an item by its number here, as the game does.
_G.GetItemInfo = function(itemID)
    local item = ITEMS[("item:%s"):format(tostring(itemID))]
    return item and item.name or nil
end

local S = ns.Sources
ns.Crafts.ITEMS = {}
ns.RollData.ITEMS = {}
S.ZONES, S.NPCS, S.QUESTS, S.FOREVER = {}, {}, {}, {}
S.DUNGEONS = {
    ["409"] = { "Molten Core", 60, 60, "Blackrock Mountain", "", true },
    ["249"] = { "Onyxia's Lair", 60, 60, "Dustwallow Marsh", "", true },
}
S.BOSSES = { [102] = { "Ragnaros", "409", 63 }, [103] = { "Onyxia", "249", 63 } }
S.ITEMS = {
    [1001] = { 0, 60, 0, 0, 0, d = { 102, 20 } },
    [1003] = { 0, 60, 0, 0, 0, d = { 103, 20 } },
}
ns.DUNGEON_QUESTS = {
    [990001] = { "409", "Hands of the Enemy", 60, 60, "", 0, "Duke Hydraxis", "Azshara", 79.2, 73.6, 1002, 0 },
    [990002] = { "249", "Victory for the Alliance", 60, 60, "", 0, "Head of Onyxia", "", 0, 0, 1004, 0 },
}
ns.FOREVER_DUNGEON_QUESTS, ns.FOREVER_DUNGEON_PLACES, ns.FOREVER_BOSSES = {}, {}, {}

local Finder, DL, Tab = ns.Finder, ns.DungeonLoot, ns.DungeonsTab
local found = Finder:Scan()
Finder.latest = found
suite.check("the reward items have names here", DL.NameOf(1002) ~= "" and DL.NameOf(1004) ~= "")

local list = Tab:Read(found)
local byKey = {}
for _, dungeon in ipairs(list) do byKey[dungeon.key] = dungeon end
local core, lair = byKey["409"], byKey["249"]
suite.check("both raids are on the list", core ~= nil and lair ~= nil and core.raid == true and lair.raid == true)
suite.check("the closed raid reads no upgrades before a click", core.upgrades == 0, core.upgrades)

local function Of(lines, kind)
    for _, line in ipairs(lines) do
        if line.kind == kind then return line end
    end
end

-- 1.
local data = DL:Rows("409")
suite.check("the closed raid's drop is still listed", #data.rows == 1 and data.rows[1].itemID == 1001, #data.rows)
suite.check("but is no upgrade", data.rows[1].upgrade == false and data.rows[1].gain == nil,
    tostring(data.rows[1].gain))
suite.check("and its count stays 0", data.upgrades == 0, data.upgrades)
suite.check("its gain cell is empty", Tab.GainText(data.rows[1]) == "", Tab.GainText(data.rows[1]))

-- 2.
suite.check("Upgrades Only lists nothing there", #DL:Rows("409", nil, nil, true).rows == 0)

-- 3.
Tab.upgradesOnly = false
local lines, upgrades = Tab:Lines(core)
local quest = Of(lines, "quest")
suite.check("the quest inside is listed with its reward", quest ~= nil and quest.reward == 1002)
suite.check("with no gain", quest.gain == nil, tostring(quest.gain))
suite.check("the lines count no upgrades", upgrades == 0, upgrades)

-- 4.
data = DL:Rows("249")
suite.check("an open raid's drop is an upgrade", data.rows[1].upgrade == true and data.upgrades == 1)
lines = Tab:Lines(lair)
quest = Of(lines, "quest")
suite.check("and its quest's reward shows its gain", quest ~= nil and type(quest.gain) == "string" and quest.gain ~= "",
    quest and tostring(quest.gain))

suite.done()
