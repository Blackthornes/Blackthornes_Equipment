-- No spec lines on a spec's own piece (bug pass, 2026-12-04). Since both
-- lines show when a piece is better or worse for either spec, the gear
-- worn said "Main Spec: no upgrade" and "Off Spec: Worse, -100%", and the
-- other set's pieces in the bags said the same pair turned around. A piece
-- that is one spec's own shows the two lines only when the other spec
-- gains from it. What must hold:
--   1. A piece worn has no spec lines.
--   2. Neither set's own pieces in the bags have them.
--   3. A piece on offer still shows both lines when it is worse for one.
--   4. One spec's own piece that the other spec gains from shows both.

local lfs_cwd = os.getenv("PWD") or "."
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("ownpiecelines")

local ARMOR, LEATHER, WEAPON, POLEARM, MACE = 4, 2, 2, 6, 4
local function Feral(n) return { ITEM_MOD_AGILITY_SHORT = n, ITEM_MOD_STRENGTH_SHORT = n } end
local function Resto(n) return { ITEM_MOD_INTELLECT_SHORT = n, ITEM_MOD_SPIRIT_SHORT = n } end

local ITEMS = {
    -- The Feral set.
    ["item:1"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = LEATHER, stats = Feral(15) },
    ["item:2"] = { loc = "INVTYPE_HEAD", class = ARMOR, subclass = LEATHER, stats = Feral(15) },
    ["item:3"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = POLEARM, stats = Feral(20) },
    -- The Resto set.
    ["item:11"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = LEATHER, stats = Resto(12) },
    ["item:12"] = { loc = "INVTYPE_HEAD", class = ARMOR, subclass = LEATHER, stats = Resto(12) },
    ["item:13"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = MACE, stats = Resto(15) },
    -- A head for both: the best Feral head, and better for Resto than its set's.
    ["item:50"] = { loc = "INVTYPE_HEAD", class = ARMOR, subclass = LEATHER,
        stats = { ITEM_MOD_AGILITY_SHORT = 16, ITEM_MOD_STRENGTH_SHORT = 16, ITEM_MOD_INTELLECT_SHORT = 14,
            ITEM_MOD_SPIRIT_SHORT = 14 } },
    -- An old Resto chest, still carried.
    ["item:30"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = LEATHER, stats = Resto(3) },
    -- In the bank: a chest a little worse than the Resto set's.
    ["item:20"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = LEATHER,
        stats = { ITEM_MOD_STRENGTH_SHORT = 3, ITEM_MOD_INTELLECT_SHORT = 8, ITEM_MOD_SPIRIT_SHORT = 14 } },
    -- On offer: a better polearm for Feral, and a better Resto chest.
    ["item:21"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = POLEARM, stats = Feral(24) },
    ["item:22"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = LEATHER, stats = Resto(20) },
}

local FERAL_ON = { [5] = "item:1", [1] = "item:2", [16] = "item:3" }
local RESTO_ON = { [5] = "item:11", [1] = "item:12", [16] = "item:13" }
local RESTO_BAGS = { [0] = { [1] = "item:11", [2] = "item:12", [3] = "item:13", [4] = "item:30" } }
local FERAL_BAGS = { [0] = { [1] = "item:1", [2] = "item:2", [3] = "item:3", [4] = "item:30" } }

local ns = env.Load()
_G.UnitClass = function() return "Druid", "DRUID", 11 end
-- A druid holds one weapon (an earlier suite may have left this set).
_G.CanDualWield = function() return false end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Night Elf", "NightElf", 4 end
_G.UnitGUID = function() return "Player-1-00000001" end
env.InstallItems(ITEMS, RESTO_ON, FERAL_BAGS, 46)
_G.C_QuestLog = { IsQuestFlaggedCompleted = function() return false end }
local S = ns.Sources
ns.Crafts.ITEMS = {}
ns.RollData.ITEMS = {}
S.FOREVER, S.QUESTS, S.DUNGEONS, S.BOSSES, S.ITEMS = {}, {}, {}, {}, {}
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
_G.InCombatLockdown = function() return false end

local OffSpec, Weights, Compare, Tooltip, SwitchGear = ns.OffSpec, ns.Weights, ns.Compare, ns.Tooltip, ns.SwitchGear
ns.charDB.spec = "resto"
ns.charDB.offSpec = "feral"
ns.Alts:Notes()["Player-1-00000001"] = { name = "Tester", bank = { { link = "item:20", bound = true } } }

local function Wear(worn, bags, tree)
    env.worn, env.bags = worn, bags
    Weights.SpentPoints = function() return tree end
    Weights:ForgetPoints()
    OffSpec:Forget()
    Tooltip.ForgetLines()
end
local function WearFeral() Wear(FERAL_ON, RESTO_BAGS, { 7, 25, 5 }) end
local function WearResto() Wear(RESTO_ON, FERAL_BAGS, { 7, 5, 25 }) end

local function Verdict(result) return type(result) == "table" and result.verdict or tostring(result) end
local function Percent(result) return type(result) == "table" and tonumber(result.percent) or nil end
local function Spoken(link, carried)
    local lines = Tooltip.SpecLines(link, carried, (carried and Compare.JudgeCarried or Compare.Judge)(Compare, link))
    if not lines then return "none" end
    return lines[1].label .. " " .. lines[1].answer .. " / " .. lines[2].label .. " " .. lines[2].answer
end


local function Lines(link, carried)
    Tooltip.ForgetLines()
    local out = {}
    for _, line in ipairs(Tooltip:WorkOutLines(link, carried)) do out[#out + 1] = tostring(line[1]) end
    return table.concat(out, " / ")
end
local function HasSpecLines(text)
    -- A spec line starts with its spec's name; the one verdict line reads
    -- "Worse for Restoration: -100%".
    for line in (" / " .. text):gmatch(" / ([^/]+)") do
        if line:find("^Restoration: ") or line:find("^Feral Combat: ") then return true end
    end
    return false
end

WearResto()
SwitchGear:State()
WearFeral()
SwitchGear:State()

for _, set in ipairs({ { "Resto", WearResto, RESTO_ON, FERAL_ON }, { "Feral", WearFeral, FERAL_ON, RESTO_ON } }) do
    set[2]()
    for _, link in pairs(set[3]) do
        local text = Lines(link, false)
        suite.check("with the " .. set[1] .. " set on, worn " .. link .. " has no spec lines", not HasSpecLines(text), text)
    end
    for _, link in pairs(set[4]) do
        local text = Lines(link, true)
        suite.check("with the " .. set[1] .. " set on, the other set's " .. link .. " has none", not HasSpecLines(text), text)
    end
    local offer = Lines("item:20", false)
    suite.check("with the " .. set[1] .. " set on, a chest on offer still shows both lines",
        offer:find("Restoration: Worse", 1, true) ~= nil and offer:find("Feral Combat:", 1, true) ~= nil, offer)
end

-- 4. The Resto set is on; the Feral set's head in the bags is better for
-- Resto too.
local bags = { [0] = { [1] = "item:1", [2] = "item:50", [3] = "item:3", [4] = "item:30" } }
Wear(RESTO_ON, bags, { 7, 5, 25 })
local text = Lines("item:50", true)
suite.check("one spec's own piece the other spec gains from shows both lines",
    text:find("Restoration: +", 1, true) ~= nil and text:find("Feral Combat:", 1, true) ~= nil, text)

suite.done()
