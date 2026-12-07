-- Dungeon quests both sides take are shown to both sides.
--
-- The save keeps the side of whoever took a quest, and the refresh shipped
-- that side, so quests open to both sides were hidden from the other one:
-- the Alliance never saw Extinguishing the Idol or Willix the Importer
-- (deep audit, 2026-12-07). A quest checked by hand with no side
-- (tools/forever_facts.json) or seen offered to both is open to both;
-- quests one side takes stay that side's.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("quests both sides take")
local ns = env.Load()
ns.db = ns.db or {}
ns.db.learnedQuests = {}
ns.QuestLearn:LayAll()
local Finder = ns.Finder
Finder.QuestDone = function() return false end

local function Shown(itemID, questID, level, faction)
    local player = {}
    for key, value in pairs(Finder:Player() or {}) do player[key] = value end
    player.level, player.faction = level, faction
    player.raceBit = faction == "A" and 1 or 2   -- a human or an orc
    for _, source in ipairs(Finder:SourcesFor(itemID, player) or {}) do
        if source.kind == "quest" and source.questID == questID then return true end
    end
    return false
end

for _, quest in ipairs({
    { 3525, "Extinguishing the Idol" }, { 1144, "Willix the Importer" }, { 2904, "A Fine Mess" },
    { 2278, "The Platinum Discs" }, { 2418, "Power Stones" }, { 709, "Solution to Doom" },
}) do
    suite.check(quest[2] .. " is open to the Alliance and the Horde",
        Finder.SideOpenTo(quest[1], "A") and Finder.SideOpenTo(quest[1], "H"))
end
suite.check("an Alliance character gets Extinguishing the Idol's ring", Shown(10710, 3525, 40, "A"))
suite.check("and Willix the Importer's gear", Shown(6748, 1144, 30, "A"))
suite.check("the Horde still does too", Shown(10710, 3525, 40, "H") and Shown(6748, 1144, 30, "H"))

local DQ = ns.DungeonQuests
local idol = DQ:All()[3525]
suite.check("the Dungeons tab lists the Idol for the Alliance",
    idol and DQ.ForMe(idol, { faction = "A", classBit = 0, raceBit = 1 }))

-- Quests one side takes stay that side's.
suite.check("Important Heirlooms, given in Ironforge, stays the Alliance's",
    Finder.SideOpenTo(96403, "A") and not Finder.SideOpenTo(96403, "H"))
suite.check("Tinkmaster Overspark stays the Alliance's", not Finder.SideOpenTo(2923, "H"))
suite.check("Chief Engineer Scooty stays the Horde's", not Finder.SideOpenTo(2842, "A"))

suite.done()
