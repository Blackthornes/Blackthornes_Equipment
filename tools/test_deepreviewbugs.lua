-- Seven wrong answers found by the review of 2026-12-21.
--
-- 1. The Off Spec's outfit wore a two-hander over a better pair: the best
--    one-hander took the main hand, and nothing was left for the off hand.
-- 2. An enchant that adds weapon damage counted in full in the off hand,
--    which deals half.
-- 3. Why It's Better counted hit past the cap and an off-hand weapon's full
--    damage, so its words disagreed with the verdict.
-- 4. An upgrade quest for the spec whose gear is off never finished.
-- 5. An ignored piece stayed under Also Good.
-- 6. A soulbound copy looked at first hid the one that can be mailed.
-- 7. Two bosses of Krol'dok Stronghold read as never seen: their drops are
--    noted under another name.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("deepreviewbugs")

local WEAPON, ARMOR = 2, 4
local class, classFile = "Warrior", "WARRIOR"
local function Load(worn, bags, items, level)
    local ns = env.Load()
    _G.UnitClass = function() return class, classFile, 1 end
    _G.UnitFactionGroup = function() return "Alliance", "Alliance" end
    _G.UnitRace = function() return "Human", "Human", 1 end
    _G.InCombatLockdown = function() return false end
    _G.GetTime = nil
    env.InstallItems(items, worn, { [0] = bags }, level or 60)
    _G.UnitLevel = function() return level or 60 end
    return ns
end
local function Weapon(loc, stats, dps, subclass)
    stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps
    return { loc = loc, class = WEAPON, subclass = subclass or 7, bind = 0, stats = stats }
end

--------------------------------------------------------------------------------
-- 1. The best pair, not the best main hand with whatever is left
--------------------------------------------------------------------------------

local PAIR = {
    ["item:1"] = Weapon("INVTYPE_WEAPON", { ITEM_MOD_STRENGTH_SHORT = 10 }, 40),
    ["item:2"] = Weapon("INVTYPE_WEAPONMAINHAND", { ITEM_MOD_STRENGTH_SHORT = 9 }, 39),
    ["item:3"] = { loc = "INVTYPE_SHIELD", class = ARMOR, subclass = 6, bind = 0,
        stats = { ITEM_MOD_STAMINA_SHORT = 10, RESISTANCE0_NAME = 1000 } },
    ["item:4"] = Weapon("INVTYPE_2HWEAPON", { ITEM_MOD_STRENGTH_SHORT = 12 }, 48, 1),
}
local ns = Load({ [16] = "item:2", [17] = "item:3" }, { "item:1", "item:4" }, PAIR)
ns.charDB.spec, ns.charDB.offSpec = "prot", "fury"
local outfit = ns.OffSpec:Outfit()
suite.check("the main hand only weapon goes in the main hand", outfit[16] == "item:2", outfit[16])
suite.check("and the one-hander beside it, not the two-hander", outfit[17] == "item:1", outfit[17])

PAIR["item:4"].stats.ITEM_MOD_STRENGTH_SHORT = 200
ns = Load({ [16] = "item:2", [17] = "item:3" }, { "item:1", "item:4" }, PAIR)
ns.charDB.spec, ns.charDB.offSpec = "prot", "fury"
outfit = ns.OffSpec:Outfit()
suite.check("a two-hander better than the pair still wins", outfit[16] == "item:4" and not outfit[17], outfit[16])

ns = Load({ [17] = "item:3" }, {}, PAIR)
ns.charDB.spec, ns.charDB.offSpec = "fury", "prot"
outfit = ns.OffSpec:Outfit()
suite.check("no main hand at all: the shield still counts", outfit[17] == "item:3" and not outfit[16], outfit[17])

--------------------------------------------------------------------------------
-- 2. Weapon damage enchants in the off hand
--------------------------------------------------------------------------------

class, classFile = "Rogue", "ROGUE"
ns = Load({ [16] = "item:1", [17] = "item:2" }, {}, {
    ["item:1"] = Weapon("INVTYPE_WEAPON", { ITEM_MOD_AGILITY_SHORT = 8 }, 40),
    ["item:2"] = Weapon("INVTYPE_WEAPON", { ITEM_MOD_AGILITY_SHORT = 7 }, 40),
})
ns.charDB.spec = "combat"
ns.Weights:Changed()
local weights = ns.Weights:ForPlayer()
local function Picks(slot)
    local plan, at = ns.Enchants:ForSlot(slot, weights), {}
    for i, pick in ipairs(plan.picks) do at[ns.Enchants:Name(pick.recipeID)] = { i, pick.score, pick.percent } end
    return plan, at
end
local _, main = Picks(16)
local plan, off = Picks(17)
local DAMAGE, STAT = "Enchant Weapon - Superior Striking", "Enchant Weapon - Strength"
suite.check("both enchants are known", main[DAMAGE] and main[STAT] and off[DAMAGE] and off[STAT])
suite.check("weapon damage counts half in the off hand", math.abs(off[DAMAGE][2] * 2 - main[DAMAGE][2]) < 1e-6,
    off[DAMAGE][2])
suite.check("a stat counts in full in both", math.abs(off[STAT][2] - main[STAT][2]) < 1e-6, off[STAT][2])
suite.check("so the off hand's list has another order", main[DAMAGE][1] < main[STAT][1] and off[DAMAGE][1] > off[STAT][1])
suite.check("the percent is of what the weapon is worth there",
    math.abs(plan.worn - ns.Compare:OffHandScore("item:2", weights)) < 1e-6, plan.worn)

--------------------------------------------------------------------------------
-- 3. Why It's Better agrees with the verdict
--------------------------------------------------------------------------------

local function Sum(changes)
    local sum = 0
    for _, change in ipairs(changes) do sum = sum + change.worth end
    return sum
end
local function Same(what, link)
    local result = ns.Compare:Judge(link)
    local changes = ns.Compare:Why(link, result)
    local gain = result.score - (result.against or 0)
    suite.check(what .. ": the words add up to the verdict's gain", math.abs(Sum(changes) - gain) < 1e-6,
        ("%.2f, not %.2f"):format(Sum(changes), gain))
    return result, changes
end
ns = Load({ [16] = "item:1", [17] = "item:2" }, { "item:3", "item:4" }, {
    ["item:1"] = Weapon("INVTYPE_WEAPON", { ITEM_MOD_AGILITY_SHORT = 40 }, 60),
    ["item:2"] = Weapon("INVTYPE_WEAPON", { ITEM_MOD_AGILITY_SHORT = 10 }, 40),
    ["item:3"] = Weapon("INVTYPE_WEAPONOFFHAND", { ITEM_MOD_AGILITY_SHORT = 1 }, 45),
    ["item:4"] = Weapon("INVTYPE_WEAPONOFFHAND", { ITEM_MOD_AGILITY_SHORT = 15 }, 37),
})
ns.charDB.spec = "combat"
ns.Weights:Changed()
local result, changes = Same("a faster off hand", "item:3")
suite.check("it is judged for the off hand", result.slot == 17, result.slot)
suite.check("its damage reads as half", changes[1].key == "dps" and math.abs(changes[1].amount - 2.5) < 1e-6,
    changes[1].amount)
Same("a slower one with more agility", "item:4")

-- Only what is really in the off hand counts half (the fresh review of
-- 2026-12-22): a two-hander coming off counts in full, and so does the main
-- hand of a pair a two-hander replaces.
local HANDS = {
    ["item:1"] = Weapon("INVTYPE_WEAPON", { ITEM_MOD_AGILITY_SHORT = 5 }, 30),
    ["item:5"] = Weapon("INVTYPE_2HWEAPON", { ITEM_MOD_AGILITY_SHORT = 5 }, 60, 1),
    ["item:6"] = Weapon("INVTYPE_WEAPONOFFHAND", { ITEM_MOD_AGILITY_SHORT = 15 }, 30),
    ["item:7"] = Weapon("INVTYPE_WEAPON", { ITEM_MOD_AGILITY_SHORT = 5 }, 30),
}
class, classFile = "Warrior", "WARRIOR"
ns = Load({ [16] = "item:5" }, { "item:6" }, HANDS)
ns.charDB.spec = "fury"
ns.Weights:Changed()
Same("an off hand against a two-hander", "item:6")
for _, off in ipairs({ "item:7", "item:1" }) do
    ns = Load({ [16] = "item:1", [17] = off }, { "item:5" }, HANDS)
    ns.charDB.spec = "fury"
    ns.Weights:Changed()
    Same("a two-hander against a pair with " .. off, "item:5")
end

-- The finder judges one text for an item and shows another: the hand it goes
-- in is what counts, never the text. And a held item in place of an off-hand
-- weapon has only that weapon's half damage to beat.
do
    local FULL = "|cff0070dd|Hitem:3::::::::60|h[Sample Sword]|h|r"
    local sword = Weapon("INVTYPE_WEAPONOFFHAND", { ITEM_MOD_AGILITY_SHORT = 1 }, 45)
    class, classFile = "Rogue", "ROGUE"
    ns = Load({ [16] = "item:1", [17] = "item:2" }, { "item:3", "item:8" }, {
        ["item:1"] = Weapon("INVTYPE_WEAPON", { ITEM_MOD_AGILITY_SHORT = 40 }, 60),
        ["item:2"] = Weapon("INVTYPE_WEAPON", { ITEM_MOD_AGILITY_SHORT = 10 }, 40),
        ["item:3"] = sword, [FULL] = sword,
        ["item:8"] = { loc = "INVTYPE_HOLDABLE", class = ARMOR, subclass = 0, bind = 0,
            stats = { ITEM_MOD_AGILITY_SHORT = 60 } },
    })
    ns.charDB.spec = "combat"
    ns.Weights:Changed()
    local judged = ns.Compare:Judge("item:3")
    local sum = Sum(ns.Compare:Why(FULL, judged))
    suite.check("shown by its full link, the words still add up",
        math.abs(sum - (judged.score - judged.against)) < 1e-6, sum)
    local held = Same("a held item against an off-hand weapon", "item:8")
    local weights = held.weights
    local worn = ns.Compare:ScoreOf("item:2", weights)
    suite.check("the weapon it replaces counts at half its damage",
        math.abs(held.against - (worn - ns.Compare:OffHandCut("item:2", weights))) < 1e-6
        and ns.Compare:OffHandCut("item:2", weights) > 0, held.against)
end

class, classFile = "Hunter", "HUNTER"
local function Head(agility, hit)
    return { loc = "INVTYPE_HEAD", class = ARMOR, subclass = 2, bind = 0,
        stats = { ITEM_MOD_AGILITY_SHORT = agility, ITEM_MOD_HIT_RATING_SHORT = hit } }
end
ns = Load({ [1] = "item:800" }, { "item:801" }, { ["item:800"] = Head(10), ["item:801"] = Head(9, 20) })
local clock = 0
_G.GetTime = function() clock = clock + 5 return clock end
_G.GetHitModifier = function() return 0 end
result, changes = Same("hit under the cap", "item:801")
suite.check("hit leads there", changes[1].key == "hit" and result.verdict == "upgrade", changes[1].key)
_G.GetHitModifier = function() return 5 end
ns.Weights:Changed()
result, changes = Same("hit past the cap", "item:801")
suite.check("a worse piece never reads as more Hit", result.verdict == "downgrade" and #changes == 1
    and changes[1].key == "agility", ns.Compare.WhyLine(changes))

--------------------------------------------------------------------------------
-- 4. An upgrade quest for the spec whose gear is off
--------------------------------------------------------------------------------

class, classFile = "Paladin", "PALADIN"
local PLATE = 4
local function Tank(n) return { ITEM_MOD_STAMINA_SHORT = n, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = n } end
local function Plate(loc, stats) return { loc = loc, class = ARMOR, subclass = PLATE, stats = stats } end
local SETS = {
    ["item:10"] = Plate("INVTYPE_CHEST", { ITEM_MOD_STRENGTH_SHORT = 80 }),
    ["item:11"] = Plate("INVTYPE_LEGS", { ITEM_MOD_STRENGTH_SHORT = 80 }),
    ["item:20"] = Plate("INVTYPE_CHEST", Tank(20)),
    ["item:21"] = Plate("INVTYPE_LEGS", Tank(20)),
    ["item:30"] = Plate("INVTYPE_CHEST", Tank(40)),
}
ns = Load({ [5] = "item:20", [7] = "item:21" }, { "item:10", "item:11", "item:30" }, SETS, 40)
for _, module in ipairs(ns.moduleOrder) do if module.OnEnable then module:OnEnable() end end
ns.charDB.spec, ns.charDB.offSpec = "ret", "prot"
ns.charDB.wornOnce = { ["item:10"] = true, ["item:11"] = true, ["item:20"] = true, ["item:21"] = true }
ns.OffSpec:Forget()
ns.db.upgradeQuest = true
local Quest = ns.UpgradeQuest
ns.charDB.upgradeQuestTabs = { vendor = { itemID = 30, link = "item:30", slot = 5, followed = true, at = 1,
    source = { kind = "vendor", name = "Somebody", zone = "Orgrimmar" } } }
ns.charDB.upgradeQuestTab = "vendor"
Quest:Update()
suite.check("the Off Spec's gear is on", ns.SwitchGear:State().on == "off", ns.SwitchGear:State().on)
suite.check("in the bags, the quest is still open", Quest:QuestOn("vendor") ~= nil and not Quest.Worn(30))
env.worn[5], env.bags[0][3] = "item:30", "item:20"
ns.OffSpec:Forget()
Quest:Update()
suite.check("put on, it is worn", Quest.Worn(30))
suite.check("and the quest is done", Quest:QuestOn("vendor") == nil and Quest:DoneCount() == 1, Quest:DoneCount())

--------------------------------------------------------------------------------
-- 5. Ignored pieces leave Also Good
--------------------------------------------------------------------------------

ns = Load({}, {}, {})
Quest = ns.UpgradeQuest
local here = { kind = "vendor", name = "Somebody", zone = "Orgrimmar" }
local list = {}
for id = 1, 4 do
    list[id] = { itemID = id, link = "item:" .. id, gain = 5, sources = { here },
        result = { slot = 5, percent = 10, verdict = "upgrade" } }
end
ns.Finder.latest = { all = { [5] = list }, slots = { [5] = list }, waiting = 0,
    player = { zone = "Orgrimmar", level = 60 } }
local quest = { itemID = 1, link = "item:1", slot = 5 }
local function Also()
    local ids = {}
    for _, also in ipairs(Quest:AlsoGood(quest)) do ids[#ids + 1] = also.pick.itemID end
    return table.concat(ids, ",")
end
suite.check("two more are good for the slot", Also() == "2,3", Also())
Quest:Ignore(2)
suite.check("an ignored one goes at once, the next takes its place", Also() == "3,4", Also())

--------------------------------------------------------------------------------
-- 6. A soulbound copy beside one that can be mailed
--------------------------------------------------------------------------------

ns = Load({}, { "item:5", "item:5" }, {
    ["item:5"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = 2, bind = 2,
        stats = { ITEM_MOD_AGILITY_SHORT = 8 } },
})
for _, boundSlot in ipairs({ 1, 2 }) do
    ns.Items.SlotBound = function(_, _, slot) return slot == boundSlot end
    local spare = ns.Alts.GearIn({ 0 }, true)
    suite.check("the mailable copy is found with the bound one in slot " .. boundSlot, #spare == 1, #spare)
end
ns.Items.SlotBound = function() return true end
suite.check("two bound copies offer nothing", #ns.Alts.GearIn({ 0 }, true) == 0)

--------------------------------------------------------------------------------
-- 7. Krol'dok Stronghold's bosses by either name
--------------------------------------------------------------------------------

local DL = ns.DungeonLoot
local found, seen = 0, {}
for key in pairs(DL:Index().counts) do
    local items = DL:Drops(key)
    for _, boss in ipairs(DL:Bosses(key)) do
        if boss == "Handler Ashka" or boss == "Overseer Mugg" then
            found = found + 1
            for _, drop in pairs(items) do
                if DL.BossKey(drop[1]) == DL.BossKey(boss) then seen[boss] = true end
            end
        end
    end
end
suite.check("both are on the game's boss list", found >= 2, found)
suite.check("and their drops are found", seen["Handler Ashka"] and seen["Overseer Mugg"])

suite.done()
