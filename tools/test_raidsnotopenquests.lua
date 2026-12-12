-- Raids not open on Forever yet: their quests and crafts (bug pass,
-- 2026-12-12). tools/test_raidsnotopen.lua shut the bosses' drops; a level
-- 60 priest was still offered the Zul'Gurub set bracers from their quest,
-- and Dark Iron Bracers, made from Molten Core's cores, and the enchant
-- pick still waited on them.
--
-- What must hold:
--   1. A quest on a closed raid's quest list gives no source.
--   2. Nor does a quest that comes after one.
--   3. Nor does a quest named in Finder.RAID_QUESTS for a closed raid.
--   4. A quest in an open raid, and a plain quest, still give theirs.
--   5. Gear made from a material found only in a closed raid gives no
--      craft source; other crafted gear still does.
--   6. So none of it is an upgrade, and the enchant pick does not wait.
--   7. Opening the raid (taking it off Finder.RAIDS_NOT_OPEN) opens them all.
--   8. The shipped lists name what they mean to.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("raidsnotopenquests")

local function Bracers(n)
    return { loc = "INVTYPE_WRIST", class = 4, subclass = 1, stats = { ITEM_MOD_INTELLECT_SHORT = n } }
end
local ITEMS = {
    ["item:900"] = Bracers(10),      -- worn
    ["item:1101"] = Bracers(30),     -- Zul'Gurub's set bracers (a named quest)
    ["item:1102"] = Bracers(31),     -- a quest on Naxxramas' list
    ["item:1103"] = Bracers(32),     -- the quest after it
    ["item:1104"] = Bracers(12),     -- a quest on Onyxia's Lair's list
    ["item:1105"] = Bracers(11),     -- a plain quest
    ["item:1201"] = Bracers(33),     -- made with a Fiery Core
    ["item:1202"] = Bracers(13),     -- made with plain bars
}

local ns = env.Load()
_G.UnitClass = function() return "Priest", "PRIEST", 5 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems(ITEMS, { [9] = "item:900" }, {}, 60)

local S = ns.Sources
local Finder = ns.Finder
local SHIPPED_QUESTS, SHIPPED_DUNGEONS, SHIPPED_CRAFTS = S.QUESTS, S.DUNGEONS, ns.Crafts.ITEMS
local SHIPPED_LIST = ns.DUNGEON_QUESTS

-- 8. The shipped lists
suite.check("the named quests and materials are there",
    type(Finder.RAID_QUESTS) == "table" and type(Finder.RAID_MATERIALS) == "table")
local named = 0
for questID, key in pairs(Finder.RAID_QUESTS or {}) do
    named = named + 1
    local row, place = SHIPPED_QUESTS[questID], SHIPPED_DUNGEONS[key]
    suite.check("named quest " .. questID .. " is a raid quest of a shipped raid",
        row ~= nil and row[11] == "raid" and place ~= nil and place[6] == true)
    suite.check("named quest " .. questID .. " is one of Zul'Gurub's",
        key == "309" and (row[1]:find("^Paragons of Power: ") ~= nil or row[1] == "A Collection of Heads"), row[1])
    suite.check("named quest " .. questID .. " is not on a list already", SHIPPED_LIST[questID] == nil)
end
suite.check("28 quests are named", named == 28, named)
local made = {}
for itemID, craft in pairs(SHIPPED_CRAFTS) do
    for i = 1, #(craft.m or {}), 2 do
        local key = Finder.RAID_MATERIALS and Finder.RAID_MATERIALS[craft.m[i]]
        if key then
            made[key] = (made[key] or 0) + 1
            suite.check("material " .. craft.m[i] .. " is a shipped raid's", SHIPPED_DUNGEONS[key] ~= nil
                and SHIPPED_DUNGEONS[key][6] == true and Finder.RAIDS_NOT_OPEN[key] == true)
            break
        end
    end
end
suite.check("shipped crafts use them: Molten Core, Zul'Gurub, Ahn'Qiraj, Naxxramas",
    (made["409"] or 0) > 0 and (made["309"] or 0) > 0 and (made["509"] or 0) > 0 and (made["533"] or 0) > 0)
suite.check("Dark Iron Bracers are made from Molten Core's cores",
    Finder.CraftInClosedRaid and Finder.CraftInClosedRaid(17014) == true)
suite.check("the shipped set bracers quest is shut",
    Finder.QuestInClosedRaid and Finder.QuestInClosedRaid(8070) == true)
suite.check("so is a quest after Molten Core's Hands of the Enemy", Finder.QuestInClosedRaid(7486) == true)
suite.check("a Deadmines quest is not", Finder.QuestInClosedRaid(166) == false)
suite.check("nor is Onyxia's", Finder.QuestInClosedRaid(7495) == false)

-- A small world of its own.
local function Quest(title, before)
    return { title, 60, 60, 0, 0, "Al'tabim the All-Seeing", 12, 15.3, 16.1, "", "raid", p = before }
end
S.ZONES, S.NPCS, S.BOSSES, S.FOREVER = { [12] = "Stranglethorn Vale" }, {}, {}, {}
S.DUNGEONS = {
    ["309"] = { "Zul'Gurub", 60, 60, "Stranglethorn Vale", "", true },
    ["533"] = { "Naxxramas", 60, 60, "Eastern Plaguelands", "", true },
    ["249"] = { "Onyxia's Lair", 60, 60, "Dustwallow Marsh", "", true },
}
S.QUESTS = {
    [8070] = Quest("Paragons of Power: The Confessor's Bindings"),
    [990001] = Quest("Echoes of War"),
    [990002] = Quest("After the War", 990001),
    [990003] = Quest("Victory for the Alliance"),
    [990004] = { "A Plain Errand", 60, 60, 0, 0, "Corina Steele", 12, 41.5, 65.9, "" },
}
ns.DUNGEON_QUESTS = {
    [990001] = { "533", "Echoes of War", 60, 60, "", 0, "Commander Eligor Dawnbringer", "Eastern Plaguelands", 0, 0, 1102, 0 },
    [990003] = { "249", "Victory for the Alliance", 60, 60, "", 0, "Head of Onyxia", "", 0, 0, 1104, 0 },
}
ns.FOREVER_DUNGEON_QUESTS = {}
S.ITEMS = {
    [1101] = { 0, 60, 0, 0, 0, q = { 8070 } },
    [1102] = { 0, 60, 0, 0, 0, q = { 990001 } },
    [1103] = { 0, 60, 0, 0, 0, q = { 990002 } },
    [1104] = { 0, 60, 0, 0, 0, q = { 990003 } },
    [1105] = { 0, 60, 0, 0, 0, q = { 990004 } },
}
ns.Crafts.ITEMS = {
    [1201] = { 164, 295, 20874, 54, 59, 0, 0, 0, m = { 11371, 4, 17010, 2 } },
    [1202] = { 164, 295, 20875, 54, 59, 0, 0, 0, m = { 11371, 4 } },
}
ns.RollData.ITEMS = {}
ns.db.questLevelsAbove = Finder.QUEST_LEVELS_ANY

local player = Finder:Player()
player.level = 60
local function Kinds(itemID)
    local kinds = {}
    for _, source in ipairs(Finder:SourcesFor(itemID, player)) do kinds[#kinds + 1] = source.kind end
    return table.concat(kinds, ",")
end

-- 1. to 5.
suite.check("a quest on a closed raid's list gives no source", Kinds(1102) == "", Kinds(1102))
suite.check("nor does the quest after it", Kinds(1103) == "", Kinds(1103))
suite.check("nor do the Zul'Gurub set bracers", Kinds(1101) == "", Kinds(1101))
suite.check("a quest in Onyxia's Lair still does", Kinds(1104) == "quest", Kinds(1104))
suite.check("and a plain quest", Kinds(1105) == "quest", Kinds(1105))
suite.check("gear made with a Fiery Core gives no source", Kinds(1201) == "", Kinds(1201))
suite.check("gear made with plain bars still does", Kinds(1202) == "craft", Kinds(1202))

-- 6.
local found = Finder:Scan()
local ids = {}
for _, pick in ipairs(found and found.slots[9] or {}) do ids[#ids + 1] = pick.itemID end
table.sort(ids)
suite.check("only the open places' bracers are upgrades", table.concat(ids, ",") == "1104,1105,1202",
    table.concat(ids, ","))
S.ITEMS[1104], S.ITEMS[1105], ns.Crafts.ITEMS[1202] = nil, nil, nil
Finder:SourcesMoved()
found = Finder:Scan()
Finder.latest = found
suite.check("with those left out, no bracers wait", found.slots[9] == nil)
suite.check("so the enchant pick does not wait on a raid not open", not ns.Enchants:UpgradeWaits(9))

-- 7.
local was = Finder.RAIDS_NOT_OPEN
Finder.RAIDS_NOT_OPEN = {}
suite.check("an open raid's listed quest gives its source", Kinds(1102) == "quest", Kinds(1102))
suite.check("and the one after it", Kinds(1103) == "quest", Kinds(1103))
suite.check("and its named quest", Kinds(1101) == "quest", Kinds(1101))
suite.check("and its crafted gear", Kinds(1201) == "craft", Kinds(1201))
Finder.RAIDS_NOT_OPEN = was

suite.done()
