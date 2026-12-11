-- Raids not open on Forever yet (Discord, 2026-12-11: a holy priest with
-- the best bracers was shown bracers from a raid not out yet, and the
-- enchant pick changed for it).
--
-- What must hold:
--   1. A raid on Finder.RAIDS_NOT_OPEN gives no source, from Classic's
--      loot tables or from drops seen on Forever.
--   2. So it is not an upgrade, and the enchant pick does not wait on it.
--   3. A raid that is open (Onyxia's Lair) still gives its drops at 60.
--   4. The list holds only raids, so no dungeon is ever shut by it.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("raidsnotopen")

local function Bracers(n)
    return { loc = "INVTYPE_WRIST", class = 4, subclass = 1, stats = { ITEM_MOD_INTELLECT_SHORT = n } }
end
local ITEMS = {
    ["item:900"] = Bracers(10),     -- worn
    ["item:1001"] = Bracers(30),    -- Molten Core
    ["item:1002"] = Bracers(25),    -- seen on Forever in Molten Core
    ["item:1003"] = Bracers(20),    -- Onyxia's Lair
}

local ns = env.Load()
_G.UnitClass = function() return "Priest", "PRIEST", 5 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems(ITEMS, { [9] = "item:900" }, {}, 60)

local S = ns.Sources
local SHIPPED = S.DUNGEONS
ns.Crafts.ITEMS = {}
ns.RollData.ITEMS = {}
S.ZONES, S.NPCS, S.QUESTS = {}, {}, {}
S.DUNGEONS = {
    ["409"] = { "Molten Core", 60, 60, "Blackrock Mountain", "", true },
    ["249"] = { "Onyxia's Lair", 60, 60, "Dustwallow Marsh", "", true },
}
S.BOSSES = {
    [102] = { "Ragnaros", "409", 63 },
    [103] = { "Onyxia", "249", 63 },
}
S.ITEMS = {
    [1001] = { 0, 60, 0, 0, 0, d = { 102, 20 } },
    [1003] = { 0, 60, 0, 0, 0, d = { 103, 20 } },
}
S.FOREVER = { [1002] = { { "Ragnaros", "409", 12 } } }

local Finder = ns.Finder
local player = Finder:Player()
player.level = 60

-- 1. No source from a raid not open yet
suite.check("Molten Core is not open yet", Finder.RAIDS_NOT_OPEN and Finder.RAIDS_NOT_OPEN["409"] == true)
suite.check("a Classic drop there gives no source", #Finder:SourcesFor(1001, player) == 0,
    #Finder:SourcesFor(1001, player))
suite.check("a drop seen there on Forever gives none either", #Finder:SourcesFor(1002, player) == 0,
    #Finder:SourcesFor(1002, player))

-- 3. An open raid still counts
local ony = Finder:SourcesFor(1003, player)[1]
suite.check("Onyxia's Lair is open", ony and ony.raid == true and ony.dungeon == "Onyxia's Lair")

-- 2. Upgrades and the enchant pick
local found = Finder:Scan()
local ids = {}
for _, pick in ipairs(found and found.slots[9] or {}) do ids[#ids + 1] = pick.itemID end
suite.check("only the open raid's bracers are an upgrade", table.concat(ids, ",") == "1003", table.concat(ids, ","))
S.ITEMS[1003] = nil
found = Finder:Scan()
Finder.latest = found
suite.check("with Onyxia's left out, no bracers wait", found.slots[9] == nil)
suite.check("so the enchant pick does not wait on a raid not open", not ns.Enchants:UpgradeWaits(9))

-- 4. Raids only
for key in pairs(Finder.RAIDS_NOT_OPEN or {}) do
    local row = SHIPPED[key]
    suite.check("listed key " .. key .. " is a shipped raid", row ~= nil and row[6] == true)
end

suite.done()
