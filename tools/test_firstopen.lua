-- Less work on the first open, less held in memory (2026-12-22).
--
--   1. A tab's page is built when the tab is first asked for, once; opening
--      the window on My Gear makes none of the other pages.
--   2. A new scan takes the old one's place on a page out of sight, so two
--      are never held; a page on screen keeps its own until it redraws.
--   3. The shipped quests' records are let go once laid, and who may take
--      each reads as before.
--   4. A dungeon's drop seen in game is the data's own row, not a copy.
--   5. Nothing nobody can wear ships in the drops.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("firstopen")

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER", 3 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems({}, {}, { [0] = {} }, 20)

-- 3. Before the modules start: who may take each quest.
local QL, DQ = ns.QuestLearn, ns.DungeonQuests
local before, quests = {}, 0
for questID in pairs(ns.ForeverQuests) do
    before[questID] = { QL.ShippedToBoth(questID), ns.ForeverQuests[questID].races }
    quests = quests + 1
end

local Gear = ns.GearWindow
local built = {}
for key, page in pairs(Gear.pages) do
    local real = page.Build
    if real then
        page.Build = function(self, ...) built[key] = (built[key] or 0) + 1 return real(self, ...) end
    end
end
for _, module in ipairs(ns.moduleOrder) do if module.OnEnable then module:OnEnable() end end

suite.check("there are shipped quests", quests > 100, quests)
local records, distinct = {}, 0
for questID, was in pairs(before) do
    local rec = ns.ForeverQuests[questID]
    if not records[rec] then records[rec] = true distinct = distinct + 1 end
    suite.check("quest " .. questID .. " is for the same side", QL.ShippedToBoth(questID) == was[1])
    suite.check("quest " .. questID .. " is for the same races", rec.races == was[2])
end
suite.check("a few records stand for them all", distinct < quests / 5, distinct)

-- 1.
local function Built()
    local keys = {}
    for key, times in pairs(built) do keys[#keys + 1] = key .. "=" .. times end
    table.sort(keys)
    return table.concat(keys, ",")
end
Gear:Open("gear")
suite.check("opening on My Gear builds My Gear alone", Built() == "gear=1", Built())
Gear:Open("instances")
suite.check("Dungeons is built when it is asked for", Built() == "gear=1,instances=1", Built())
suite.check("and it shows", ns.DungeonsTab:IsShown() and not ns.MyGear:IsShown())
Gear:Open("gear")
Gear:Open("instances")
Gear:Close()
Gear:Open("instances")
suite.check("each is built once", Built() == "gear=1,instances=1", Built())
for _, key in ipairs({ "find", "quest", "training", "gear" }) do
    Gear:Open(key)
    suite.check(key .. " opens", built[key] == 1 and Gear.tab == key, built[key])
end

-- 2.
local MyGear, Find = ns.MyGear, ns.FindUpgrades
local old = { slots = {}, all = {} }
Gear:Open("gear")
MyGear.state, MyGear.lastFound = old, old
Find.state, Find.lastFound, Find.aheadFound = old, old, old
MyGear:LetGo()
Find:LetGo()
suite.check("the page on screen keeps its scan", MyGear.state == old and MyGear.lastFound == old)
suite.check("the one out of sight lets it go", Find.state == nil and Find.lastFound == nil and Find.aheadFound == nil)
Gear:Open("find")
MyGear:LetGo()
suite.check("and so does My Gear once it is left", MyGear.lastFound ~= old and MyGear.state ~= old)
Gear:Open("gear")
suite.check("which draws again when it comes back", MyGear:IsShown())
Gear:Close()

-- 4.
local DL, S = ns.DungeonLoot, ns.Sources
local own, copies = 0, 0
for key in pairs(DL:Index().counts) do
    local items = DL:Drops(key)
    for itemID, row in pairs(items) do
        if not row.classic then
            local found = false
            for _, drop in ipairs(S.FOREVER[itemID]) do if drop == row then found = true end end
            if found then own = own + 1 else copies = copies + 1 end
        end
    end
end
suite.check("drops seen in game are the data's rows", own > 500 and copies == 0, own .. " own, " .. copies .. " copies")

-- 5. Cloth, potions and bags nobody wears (Linen Cloth, Healing Potion).
for _, itemID in ipairs({ 2589, 2592, 858, 929 }) do
    suite.check("item " .. itemID .. " is not in the drops", S.FOREVER[itemID] == nil)
end

suite.done()
