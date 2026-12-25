-- Find Upgrades reads a scan once and keeps its lines (2026-12-25).
--
--   1. The same scan drawn again uses the same lines; a new scan, or an
--      upgrade ignored or restored, is read afresh.
--   2. A line whose places all pass keeps the pick's own list of them.
--   3. The order: biggest gain first, a tie as read, gear that waits last.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("findlines")

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER", 3 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems({}, {}, { [0] = {} }, 20)
for _, module in ipairs(ns.moduleOrder) do if module.OnEnable then module:OnEnable() end end

local Find, FinderUI = ns.FindUpgrades, ns.FinderUI
ns.GearWindow:Open("find")

local function Pick(itemID, percent, needs)
    return { itemID = itemID, link = "item:" .. itemID, needs = needs,
        result = { verdict = "upgrade", percent = percent, slot = 1 },
        sources = { { kind = "vendor", name = "Sample Vendor", zone = "Westfall" },
            { kind = "quest", name = "Sample Quest", title = "Sample Quest", zone = "Westfall" } } }
end
local function Scan()
    return { all = { [1] = { Pick(11, 5), Pick(12, 9), Pick(13, 9),
        Pick(14, 50, { standing = "Honored", faction = "Sample" }) } }, player = { level = 20 } }
end
local reads, realRead = 0, Find.Read
Find.Read = function(...) reads = reads + 1 return realRead(...) end

-- 1.
local found = Scan()
Find:Present(found)
local lines = Find.state.lines
suite.check("a scan is read", reads == 1 and #lines == 4, reads)
lines[1].hay, lines[1].level = "old words", 3
Find:Present(found)
suite.check("drawn again, it is not read again", reads == 1 and Find.state.lines == lines, reads)
suite.check("and the game is asked again for what a line kept", lines[1].hay == nil and lines[1].level ~= 3)
local skipped = ns.UpgradeQuest:Skipped()
skipped[12] = true
Find:Present(found)
suite.check("one ignored is left out", reads == 2 and #Find.state.lines == 3, #Find.state.lines)
skipped[12] = nil
Find:Present(found)
suite.check("and back once restored", reads == 3 and #Find.state.lines == 4, #Find.state.lines)
Find:Present(Scan())
suite.check("a new scan is read", reads == 4, reads)

-- 2.
lines = Find.state.lines
local first = lines[1]
suite.check("every place passes: the pick's own list", first.sources == first.pick.sources)
FinderUI:SetSource("vendor", false)
Find:Narrow()
suite.check("one held back: a list without it", #first.sources == 1 and first.sources[1].kind == "quest"
    and #first.pick.sources == 2, #first.sources)
FinderUI:SetSource("quest", false)
Find:Narrow()
suite.check("none pass: no lines", #Find.shown == 0 and #first.sources == 0 and #first.pick.sources == 2)
ns.db.finderSourcesOff = nil
Find:Narrow()

-- 3.
local function Order()
    local ids = {}
    for _, line in ipairs(Find.shown) do ids[#ids + 1] = line.pick.itemID end
    return table.concat(ids, " ")
end
suite.check("the biggest gain first, one that waits last", Order() == "12 13 11 14", Order())
Find:SortBy("gain")
suite.check("turned round", Order() == "14 11 13 12", Order())
Find:SortBy("gain")

suite.done()
