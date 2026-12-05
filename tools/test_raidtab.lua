-- Raids apart from dungeons in the upgrade quest (the owner, 2026-12-02:
-- raids are much harder, so they never share a pick with dungeons).
--
-- What must hold:
--   1. Upgrade Quest has a Dungeons tab and a Raids tab; a raid's drop
--      goes on Raids, a dungeon's on Dungeons.
--   2. Each tab picks only from its own kind: a raid never takes the
--      Dungeons tab's place.
--   3. A raid's quest saved on Dungeons before raids had a tab moves to
--      Raids, once.
--   4. The Dungeons and Raids boxes in Find Upgrades each hide only their
--      own tab.
--   5. A raid says Needs a raid group, a dungeon Needs a group.
--   6. A raid's tag has its own colour everywhere sources are tagged.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("raidtab")

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER", 3 end

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

local Quest, UI, Theme = ns.UpgradeQuest, ns.FinderUI, ns.Theme

local RAID = { kind = "dungeon", name = "Core Lord", dungeon = "Molten Core", raid = true, chance = 15 }
local DUNGEON = { kind = "dungeon", name = "Lord Test", dungeon = "Test Caverns", minLevel = 17, maxLevel = 24,
    chance = 15 }

-- 1. The tabs
do
    local keys = {}
    for _, tab in ipairs(Quest.TABS) do keys[#keys + 1] = tab.key end
    suite.check("Dungeons and Raids are two tabs", table.concat(keys, ",") == "vendor,quest,dungeon,raid,craft",
        table.concat(keys, ","))
    suite.check("a raid's drop goes on Raids", Quest.TabOf(RAID) == "raid", tostring(Quest.TabOf(RAID)))
    suite.check("a dungeon's drop goes on Dungeons", Quest.TabOf(DUNGEON) == "dungeon", tostring(Quest.TabOf(DUNGEON)))
    suite.check("Raids says when it has nothing", Quest.NONE.raid ~= nil and Quest.NONE.raid:find("raid", 1, true) ~= nil)
    suite.check("and Dungeons no longer speaks of raids", Quest.NONE.dungeon:find("raid", 1, true) == nil, Quest.NONE.dungeon)
end

-- 2. Each tab its own kind. The raid is made easier than the dungeon, so
-- a mixed tab would have picked it.
do
    local realEase = Quest.Ease
    Quest.Ease = function(source) return source.raid and 0.9 or 0.4 end
    local forDungeons = Quest.BestSource({ RAID, DUNGEON }, nil, "dungeon")
    local forRaids = Quest.BestSource({ RAID, DUNGEON }, nil, "raid")
    Quest.Ease = realEase
    suite.check("Dungeons never picks a raid", forDungeons == DUNGEON, forDungeons and forDungeons.name)
    suite.check("Raids picks the raid", forRaids == RAID, forRaids and forRaids.name)
end

-- 3. An old save
do
    ns.charDB.upgradeQuestTabs = { dungeon = { itemID = 1007, link = "item:1007", source = RAID } }
    ns.charDB.upgradeQuestTab = "dungeon"
    local quests = Quest:Quests()
    suite.check("a raid saved on Dungeons moves to Raids", quests.raid and quests.raid.itemID == 1007)
    suite.check("and Dungeons is free to pick a dungeon", quests.dungeon == nil)
    suite.check("the tab picked follows it", ns.charDB.upgradeQuestTab == "raid", tostring(ns.charDB.upgradeQuestTab))
    ns.charDB.upgradeQuestTabs = { dungeon = { itemID = 1001, link = "item:1001", source = DUNGEON } }
    ns.charDB.upgradeQuestTab = "dungeon"
    quests = Quest:Quests()
    suite.check("a dungeon's quest stays on Dungeons", quests.dungeon and quests.dungeon.itemID == 1001
        and ns.charDB.upgradeQuestTab == "dungeon")
    ns.charDB.upgradeQuestTabs, ns.charDB.upgradeQuestTab = nil, nil
end

-- 4. The boxes
do
    ns.db.finderSourcesOff = { raid = true }
    suite.check("Raids unticked hides only Raids", not Quest:TabShown("raid") and Quest:TabShown("dungeon"))
    ns.db.finderSourcesOff = { dungeon = true }
    suite.check("Dungeons unticked hides only Dungeons", Quest:TabShown("raid") and not Quest:TabShown("dungeon"))
    ns.db.finderSourcesOff = nil
end

-- 5. The chips
do
    local function Has(quest, words)
        for _, chip in ipairs(ns.QuestTab.Chips(quest)) do
            if chip.text == words then return true end
        end
        return false
    end
    local raid = { itemID = 1007, source = RAID }
    local dungeon = { itemID = 1001, source = DUNGEON }
    suite.check("a raid needs a raid group", Has(raid, "Needs a raid group") and not Has(raid, "Needs a group"))
    suite.check("a dungeon needs a group", Has(dungeon, "Needs a group") and not Has(dungeon, "Needs a raid group"))
    -- The tab shows them as one line, not as pills.
    local text = ns.QuestTab.NeedsText({
        { text = "Needs level 18", short = "Level 18", met = false },
        { text = "Part of a 3 quest chain", short = "part of a 3 quest chain", met = true },
    })
    local plain = text and text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    suite.check("what it asks reads as one line", plain == "Needs: Level 18, part of a 3 quest chain", plain)
    local r, g, b = Theme.Unpack("warn")
    local amber = ("|cff%02x%02x%02xLevel 18|r"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5),
        math.floor(b * 255 + 0.5))
    suite.check("what you still lack is amber", text and text:find(amber, 1, true) ~= nil, text)
    suite.check("nothing asked, no line", ns.QuestTab.NeedsText({}) == nil)
end

-- 6. The colour
do
    suite.check("raids have a colour of their own", type(Theme.colors.raid) == "table"
        and table.concat(Theme.colors.raid, ",") ~= table.concat(Theme.colors.dungeon, ","))
    suite.check("a raid's tag takes it", UI.KindColor(RAID) == "raid", UI.KindColor(RAID))
    suite.check("a dungeon's keeps its own", UI.KindColor(DUNGEON) == "dungeon", UI.KindColor(DUNGEON))
    suite.check("the Raids tab is drawn in it", Quest.TABS[4].color == "raid")
end

suite.done()
