-- The Off Spec stays on when Auto lands on its tree (a Discord report,
-- 2026-12-02). A druid with a Resto set and a Feral set, Main Spec on
-- Auto and Off Spec Feral, saw only one spec on tooltips: once the
-- talents moved into Feral, Auto judged as Feral, the Off Spec was the
-- same spec and quietly counted as None. What must hold:
--   1. Talents in Resto: Main judges Resto, Off judges Feral.
--   2. Talents moved to Feral: Main judges Feral and Off judges Resto,
--      the spec the Main Spec judged as last, so both lines still show.
--   3. Each is judged against its own gear: the Resto set in the bags is
--      no Off Spec upgrade, a better Resto piece is.
--   4. A Main Spec picked by hand as the same spec still counts as None.
--   5. With no earlier Main Spec known, it counts as None (as before).
--   6. The guard: for every class, every Off Spec pick and Auto on each
--      tree, the Off Spec stays on once another Main Spec was seen, and
--      never judges the same spec as the Main Spec.

local lfs_cwd = os.getenv("PWD") or "."
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("offspecauto")

local ARMOR, LEATHER = 4, 2
local function Feral(n) return { ITEM_MOD_AGILITY_SHORT = n, ITEM_MOD_STRENGTH_SHORT = n } end
local function Resto(n) return { ITEM_MOD_INTELLECT_SHORT = n, ITEM_MOD_SPIRIT_SHORT = n } end

local ITEMS = {
    ["item:1"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = LEATHER, stats = Feral(20) },   -- worn
    ["item:2"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = LEATHER, stats = Resto(20) },   -- bags
    ["item:3"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = LEATHER, stats = Resto(40) },   -- better Resto
}

local ns = env.Load()
_G.UnitClass = function() return "Druid", "DRUID", 11 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Night Elf", "NightElf", 4 end
env.InstallItems(ITEMS, { [5] = "item:1" }, { [0] = { [1] = "item:2" } }, 40)
_G.C_QuestLog = { IsQuestFlaggedCompleted = function() return false end }
local S = ns.Sources
ns.Crafts.ITEMS = {}
ns.RollData.ITEMS = {}
S.FOREVER, S.QUESTS, S.DUNGEONS, S.BOSSES, S.ITEMS = {}, {}, {}, {}, {}
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
_G.InCombatLockdown = function() return false end

local OffSpec, Weights, Compare = ns.OffSpec, ns.Weights, ns.Compare

-- Talent points by tree, as Weights reads them.
local points = { 0, 0, 0 }
Weights.SpentPoints = function() return points end
local function Talents(a, b, c)
    points = { a, b, c }
    Weights:ForgetPoints()
    OffSpec:Forget()
end

local function Verdict(result) return type(result) == "table" and result.verdict or tostring(result) end

ns.charDB.spec = nil          -- Auto
ns.charDB.offSpec = "feral"
ns.charDB.lastMainSpec = nil

-- 1.
Talents(0, 0, 31)
suite.check("Resto talents: Main judges Resto", Weights:MainSpec() == "resto", tostring(Weights:MainSpec()))
suite.check("Resto talents: Off judges Feral", OffSpec:Key() == "feral", tostring(OffSpec:Key()))

-- 2.
Talents(0, 31, 0)
suite.check("Feral talents: Main judges Feral", Weights:MainSpec() == "feral", tostring(Weights:MainSpec()))
suite.check("Feral talents: the Off Spec stays on", OffSpec:On())
suite.check("Feral talents: Off judges Resto", OffSpec:Key() == "resto", tostring(OffSpec:Key()))
suite.check("the Off Spec's name is Resto's", OffSpec:Name() == Weights:SpecName("DRUID", "resto"), tostring(OffSpec:Name()))
suite.check("the Feral pick is kept as it was", ns.charDB.offSpec == "feral")

-- 3.
local carried = OffSpec:Judge("item:2", true)
suite.check("the Resto set in the bags is no Off Spec upgrade", Verdict(carried) ~= "upgrade", Verdict(carried))
local better = OffSpec:Judge("item:3")
suite.check("a better Resto chest is an Off Spec upgrade", Verdict(better) == "upgrade", Verdict(better))
local lines = ns.Tooltip.SpecLines("item:3", false, Compare:Judge("item:3"))
suite.check("its tooltip shows both spec lines", type(lines) == "table" and #lines == 2)

-- 4.
ns.charDB.spec = "feral"
OffSpec:Forget()
suite.check("Main picked by hand as Feral: the Off Spec counts as None", not OffSpec:On())
ns.charDB.spec = nil

-- 5.
ns.charDB.lastMainSpec = nil
Talents(0, 31, 0)
suite.check("no earlier Main Spec known: the Off Spec counts as None", not OffSpec:On())

-- 6.
local bad = {}
for class, specs in pairs(Weights.SPECS) do
    if type(specs) == "table" and type(specs.order) == "table" then
        _G.UnitClass = function() return class, class, 1 end
        for _, off in ipairs(specs.order) do
            for tree = 1, math.min(3, #specs.order) do
                local other = tree == 1 and 2 or 1
                ns.charDB.spec, ns.charDB.offSpec, ns.charDB.lastMainSpec = nil, off, nil
                local p = { 0, 0, 0 }
                p[other] = 31
                Talents(p[1], p[2], p[3])
                OffSpec:Key()   -- the Main Spec judged as before the respec
                p = { 0, 0, 0 }
                p[tree] = 31
                Talents(p[1], p[2], p[3])
                local main, key = Weights:MainSpec(), OffSpec:Key()
                if key == main or (not key and ns.charDB.lastMainSpec ~= main) then
                    bad[#bad + 1] = class .. " " .. off .. " tree " .. tree
                end
            end
        end
    end
end
suite.check("the guard: the Off Spec stays on and never matches the Main Spec", #bad == 0, table.concat(bad, ", "))

suite.done()
