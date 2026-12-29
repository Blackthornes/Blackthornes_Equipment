-- A one-hander judged for the off hand of someone swinging two weapons
-- (bug hunt, 2026-12-15). It was scored at full damage against the worn
-- off hand at full damage, though a weapon there deals half
-- (Compare:OffHandCut). A hard-hitting weapon with few stats read as an
-- upgrade, and the pair was worse once it went on.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("offhandpair")

local WEAPON, DAGGER = 2, 15
local function W(agi, dps) return { ITEM_MOD_AGILITY_SHORT = agi, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps } end
local ITEMS = {
    ["item:1"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = DAGGER, stats = W(30, 40) }, -- main hand
    ["item:2"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = DAGGER, stats = W(30, 10) }, -- off hand
    ["item:3"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = DAGGER, stats = W(0, 0) },   -- set below
    ["item:4"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = DAGGER, stats = W(40, 20) }, -- better all round
}
local ns = env.Load()
_G.UnitClass = function() return "Rogue", "ROGUE", 4 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Dwarf", "Dwarf", 3 end
env.InstallItems(ITEMS, { [16] = "item:1", [17] = "item:2" }, { [0] = { [1] = "item:3", [2] = "item:4" } }, 40)
for _, module in ipairs(ns.moduleOrder) do if module.OnEnable then pcall(module.OnEnable, module) end end
local Compare, Weights = ns.Compare, ns.Weights
local weights = Weights:ForPlayer()

-- 10% over the worn off hand at full damage, with no stats.
local perDps = Weights.WeightOf("dps", weights, false)
ITEMS["item:3"].stats = W(0, Compare:ScoreOf("item:2", weights) * 1.10 / perDps)
Compare:ForgetScores(); ns.Items.ForgetStats()
local held, newHeld = Compare:OffHandScore("item:2", weights), Compare:OffHandScore("item:3", weights)
suite.check("the rig: held in the off hand it is worse", newHeld < held, newHeld .. " < " .. held)

local result = Compare:JudgeCarried("item:3")
suite.check("it is no upgrade for the off hand", result and result.verdict ~= "upgrade",
    result and (tostring(result.verdict) .. " " .. tostring(result.slot) .. " " .. tostring(result.percent)))

result = Compare:JudgeCarried("item:4")
suite.check("a dagger better in every way is still an off-hand upgrade",
    result and result.verdict == "upgrade" and result.slot == 17,
    result and (tostring(result.verdict) .. " " .. tostring(result.slot)))

-- The percent is of what the worn weapon gives in the off hand (a player's
-- report, 2026-12-28). The new weapon's lost half was added to the score to
-- beat instead, so twice the weapon read +33% in the off hand.
ITEMS["item:2"].stats, ITEMS["item:3"].stats = W(0, 10), W(0, 20)
Compare:ForgetScores(); ns.Items.ForgetStats()
local function Percent(link, hand)
    local judged = Compare:Judge(link, hand)
    return judged and judged.slot == hand and judged.percent and math.floor(judged.percent + 0.5)
end
suite.check("twice the damage in the off hand is +100%", Percent("item:3", 17) == 100, Percent("item:3", 17))
env.worn[16] = "item:2"
env.worn[17] = "item:4"
suite.check("the main hand's percent is as before", Percent("item:3", 16) == 100, Percent("item:3", 16))
env.worn[16], env.worn[17] = "item:1", "item:3"
suite.check("half the damage in the off hand is -50%", Percent("item:2", 17) == -50, Percent("item:2", 17))

-- Beside a held item, and an off-hand weapon beside a two-hander, too.
local function Agility(dps) return dps * perDps / Weights.WeightOf("agility", weights, false) end
ITEMS["item:5"] = { loc = "INVTYPE_HOLDABLE", class = 4, subclass = 0, stats = { ITEM_MOD_AGILITY_SHORT = Agility(5) } }
ITEMS["item:6"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = 10, stats = { ITEM_MOD_AGILITY_SHORT = Agility(20) } }
ITEMS["item:7"] = { loc = "INVTYPE_WEAPONOFFHAND", class = WEAPON, subclass = DAGGER, stats = W(0, 20) }
env.worn[17] = "item:5"
suite.check("in a held item's place it counts at half", Percent("item:3", 17) == 100, Percent("item:3", 17))
env.worn[16], env.worn[17] = "item:6", nil
suite.check("against a two-hander it counts at half", Percent("item:7", 17) == -50, Percent("item:7", 17))

-- A held item with no stats leaves nothing to measure against.
ITEMS["item:5"].stats = { ITEM_MOD_AGILITY_SHORT = 0 }
Compare:ForgetScores(); ns.Items.ForgetStats()
env.worn[16], env.worn[17] = "item:1", "item:5"
local bare = Compare:Judge("item:3", 17)
suite.check("over a held item worth nothing it is better, with no percent",
    bare == nil or (bare.verdict == "upgrade" and bare.percent == nil), bare and tostring(bare.percent))

suite.done()
