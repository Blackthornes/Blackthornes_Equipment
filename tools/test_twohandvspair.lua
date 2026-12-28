-- A two-hander looked at with a one-hander worn and the off hand empty.
-- It was weighed against that one weapon alone, so a warrior who had just
-- learned to hold two weapons was told to use a two-hander even when the
-- two one-handers they owned scored higher.
--
-- What must hold:
--   1. The two-hander has the best pair of one-handers owned to beat, the
--      off hand weapon at half damage.
--   2. A stronger two-hander still wins.
--   3. With no second weapon that can go on now, or before Dual Wield, the
--      worn weapon alone is what it has to beat. A shield is no pair.
--   4. Why It's Better adds up to the verdict.
--   5. The backup set (card and banner) says the same, and the two-hander
--      that beats the lone weapon is still never sold.
--   6. The finder's kept verdict is made again when the second weapon
--      comes into the bags or leaves them, and other gear keeps its own.
--   7. An Off Spec look in between does not hide that change.
--   8. The bank read for the first time counts at once.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("twohandvspair")

local ARMOR, WEAPON = 4, 2
local MACE1H, AXE2H, SHIELD, SWORD1H = 4, 1, 6, 7
local function Melee(agility, dps)
    return { ITEM_MOD_AGILITY_SHORT = agility, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps }
end
local function One(sub, agility, dps, level)
    return { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = sub, stats = Melee(agility, dps), minLevel = level }
end
local ITEMS = {
    ["item:1"] = One(MACE1H, 3, 12),                                                                    -- worn
    ["item:2"] = One(SWORD1H, 3, 12.5),
    ["item:3"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = AXE2H, stats = Melee(5, 16.5) },
    ["item:4"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = AXE2H, stats = Melee(5, 30) },
    ["item:5"] = One(SWORD1H, 3, 40, 30),                                                               -- too high
    ["item:6"] = { loc = "INVTYPE_SHIELD", class = ARMOR, subclass = SHIELD, stats = { ITEM_MOD_STRENGTH_SHORT = 90 } },
    ["item:7"] = One(SWORD1H, 9, 14),
    ["item:8"] = One(SWORD1H, 9, 14.5),
    ["item:9"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = 3, stats = { ITEM_MOD_STRENGTH_SHORT = 5 } },
}

local ns = env.Load()
_G.UnitClass = function() return "Warrior", "WARRIOR", 1 end
_G.UnitFactionGroup = function() return "Horde", "Horde" end
_G.UnitRace = function() return "Orc", "Orc", 2 end
local dual = true
_G.CanDualWield = function() return dual end
env.InstallItems(ITEMS, { [16] = "item:1" }, { [0] = { false, false, false, false } }, 20)
_G.C_QuestLog = { IsQuestFlaggedCompleted = function() return false end }
local S = ns.Sources
ns.Crafts.ITEMS, ns.RollData.ITEMS = {}, {}
S.FOREVER, S.QUESTS, S.DUNGEONS, S.BOSSES, S.ITEMS = {}, {}, {}, {}, {}
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
_G.InCombatLockdown = function() return false end
_G.C_Timer = nil

local Backup, Compare, Finder, Weights = ns.BackupWeapons, ns.Compare, ns.Finder, ns.Weights
local function Bags(...)
    for slot = 1, 4 do env.bags[0][slot] = (select(slot, ...)) or false end
    Backup:Forget()
end
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.01 end

for _, spec in ipairs({ "fury", "arms" }) do
    ns.charDB.spec = spec
    Weights:Changed()
    local weights = Weights:ForPlayer()
    local function Score(id) return Compare:ScoreOf("item:" .. id, weights) end
    local function Off(id) return Compare:OffHandScore("item:" .. id, weights) end
    local function Say(what) return spec .. ": " .. what end

    -- 1.
    Bags("item:2", "item:3")
    local pair = math.max(Score(1) + Off(2), Score(2) + Off(1))
    suite.check(Say("the sample: it beats the lone weapon but not the pair"), Score(3) > Score(1) and Score(3) < pair)
    local result = Compare:JudgeCarried("item:3")
    suite.check(Say("the two-hander is weighed against the pair"), result and Near(result.against, pair),
        result and result.against)
    suite.check(Say("and is no upgrade"), result and result.verdict == "downgrade", result and result.verdict)
    suite.check(Say("the second one-hander is the upgrade"), Compare:JudgeCarried("item:2").verdict == "upgrade")

    -- 4.
    local sum = 0
    for _, change in ipairs(Compare:Why("item:3", result)) do sum = sum + change.worth end
    suite.check(Say("the reasons add up"), Near(sum, result.score - result.against), sum)

    -- 5.
    local set = Backup:Set()
    suite.check(Say("the backup two-hander does not beat the pair"), set and set.mode == "two" and not set.beats
        and Near(set.against, pair), set and set.against)
    suite.check(Say("but it is kept, not sold"), Backup:InSet("item:3"))

    -- 1. Two better ones in the bags make the pair.
    Bags("item:7", "item:8", "item:3")
    suite.check(Say("the best two owned make the pair"), Near(Compare:JudgeCarried("item:3").against,
        math.max(Score(7) + Off(8), Score(8) + Off(7))))
    -- A second copy of the worn weapon is a partner too.
    Bags("item:1", "item:3")
    suite.check(Say("a second copy counts"), Near(Compare:JudgeCarried("item:3").against, Score(1) + Off(1)))

    -- 2.
    Bags("item:2", "item:4")
    suite.check(Say("a stronger two-hander wins"), Compare:JudgeCarried("item:4").verdict == "upgrade")

    -- 3.
    Bags("item:5", "item:6", "item:3")
    local alone = Compare:JudgeCarried("item:3")
    suite.check(Say("a weapon for later or a shield is no pair"), alone.verdict == "upgrade"
        and Near(alone.against, Score(1)), alone.against)
    dual = false
    Bags("item:2", "item:3")
    suite.check(Say("no pair before Dual Wield"), Near(Compare:JudgeCarried("item:3").against, Score(1)))
    dual = true

    -- 6.
    Bags()
    local _, _, first = Finder:JudgeOnce(Finder:Judged(), 3)
    suite.check(Say("the finder: an upgrade over the lone weapon"), first and first.verdict == "upgrade")
    Finder:JudgeOnce(Finder:Judged(), 9)
    local before = Finder:JudgeKey()
    -- As the game says it: the bags change, then the finder hears.
    env.bags[0][1] = "item:2"
    Finder:OnBags()
    suite.check(Say("the finder's key moves"), Finder:JudgeKey() ~= before)
    local _, _, second = Finder:JudgeOnce(Finder:Judged(), 3)
    suite.check(Say("a chest keeps its verdict"), Finder:Kept(Finder:Judged(), 9) ~= nil)
    suite.check(Say("the finder: no upgrade once a pair is owned"), second and second.verdict == "downgrade")
    Bags()
    local _, _, third = Finder:JudgeOnce(Finder:Judged(), 3)
    suite.check(Say("and one again when it is gone"), third and third.verdict == "upgrade")

    -- 7. The pair sold again, with an Off Spec look in between.
    Bags("item:2")
    Finder:JudgeOnce(Finder:Judged(), 3)
    Bags()
    Finder:SwapJudging(true)
    Finder:Judged()
    Finder:SwapJudging(false)
    local _, _, fourth = Finder:JudgeOnce(Finder:Judged(), 3)
    suite.check(Say("an Off Spec look does not hide the change"), fourth and fourth.verdict == "upgrade")

    -- 8. The second weapon is in the bank, read for the first time.
    local Alts = ns.Alts
    local guid, gearIn, notes = Alts.PlayerGUID, Alts.GearIn, Alts.Notes
    local note = {}
    Alts.PlayerGUID = function() return "Player-1-1" end
    Alts.Notes = function() return { ["Player-1-1"] = note } end
    Alts.GearIn = function() return { "item:2" } end
    suite.check(Say("before the bank is read, the lone weapon"), Near(Compare:JudgeCarried("item:3").against, Score(1)))
    Alts:ReadBank()
    suite.check(Say("a one-hander in the bank counts at once"), Near(Compare:JudgeCarried("item:3").against, pair))
    Alts.PlayerGUID, Alts.GearIn, Alts.Notes = guid, gearIn, notes
    Backup:Forget()
end

suite.done()
