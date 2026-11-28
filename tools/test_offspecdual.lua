-- The Off Spec's outfit with two one-handers (Equipment bug pass,
-- 2026-11-28). A weapon in the off hand deals half its damage
-- (Compare:OffHandCut), so a pair of one-handers that only wins at full
-- damage must not beat a better two-hander.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("offspecdual")

local WEAPON = 2
local AXE1H, AXE2H, SWORD1H = 0, 1, 7
local function Melee(agility, dps)
    return { ITEM_MOD_AGILITY_SHORT = agility, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps }
end

local ITEMS = {
    ["item:1"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = AXE2H, stats = Melee(20, 55) },   -- worn
    ["item:3"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = SWORD1H, stats = Melee(12, 30) },   -- bags
    ["item:4"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = AXE1H, stats = Melee(10, 28) },     -- bags
}

local ns = env.Load()
_G.UnitClass = function() return "HUNTER", "HUNTER", 3 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Dwarf", "Dwarf", 3 end
env.InstallItems(ITEMS, { [16] = "item:1" },
    { [0] = { [1] = "item:3", [2] = "item:4", [3] = false, [4] = false } }, 44)
_G.C_QuestLog = { IsQuestFlaggedCompleted = function() return false end }
local S = ns.Sources
ns.Crafts.ITEMS = {}
ns.RollData.ITEMS = {}
S.FOREVER, S.QUESTS, S.DUNGEONS, S.BOSSES, S.ITEMS = {}, {}, {}, {}, {}
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
_G.InCombatLockdown = function() return false end
_G.C_Timer = nil

local OffSpec, Compare, Weights = ns.OffSpec, ns.Compare, ns.Weights
ns.charDB.spec = "marksmanship"
OffSpec:Set("survival")
suite.check("Survival is the Off Spec", OffSpec:On())

-- The sample, judged as Survival.
ns.charDB.spec = "survival"
local weights = Weights:ForPlayer()
local s1, s3, s4 = Compare:ScoreOf("item:1", weights), Compare:ScoreOf("item:3", weights),
    Compare:ScoreOf("item:4", weights)
suite.check("the sample: at full damage the pair would beat the two-hander", s3 + s4 > s1, s3 + s4 .. " vs " .. s1)
suite.check("the sample: at half damage in the off hand it does not",
    s3 + s4 - Compare:OffHandCut("item:4", weights) < s1)
ns.charDB.spec = "marksmanship"
OffSpec:Forget()

local outfit = OffSpec:Outfit()
suite.check("the Off Spec's outfit keeps the two-hander", outfit and outfit[16] == "item:1" and outfit[17] == false,
    outfit and (tostring(outfit[16]) .. "/" .. tostring(outfit[17])))

suite.done()
