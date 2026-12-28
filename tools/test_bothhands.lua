-- A weapon's tooltip for a character who can hold two weapons. It gave one
-- answer, for the hand that gained most, and never said which hand.
--
-- What must hold:
--   1. A One-Hand weapon has a line for each hand, Main Hand first, with each
--      hand's own answer. A Main Hand or Off Hand weapon has its one line.
--   2. An Off Spec names its hands too, judged against its own gear.
--   3. A spec that tanks with a shield keeps its one plain line.
--   4. So do a two-hander, a weapon looked at with a two-hander worn, one
--      that can't be used, and a character who can't dual wield.
--   5. A worn weapon still says nothing. A second copy has the other hand.
--   6. An empty off hand reads "fills an empty slot".
--   7. The reason line speaks for the better hand.
--   8. The hands are named as the game names them, in all six languages.
--   9. The bag arrow's one verdict is the same as before.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("bothhands")

local WEAPON, ARMOR = 2, 4
local MACE, MACE2H, SHIELD = 4, 5, 6
local function Stats(dps, more)
    local stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps }
    for name, value in pairs(more or {}) do stats["ITEM_MOD_" .. name .. "_SHORT"] = value end
    return stats
end
local function Weapon(loc, dps, more, sub, level)
    return { loc = "INVTYPE_" .. loc, class = WEAPON, subclass = sub or MACE, stats = Stats(dps, more), minLevel = level }
end
local ITEMS = {
    ["item:1"] = Weapon("WEAPON", 15.6),                                   -- looked at, One-Hand
    ["item:2"] = Weapon("WEAPONMAINHAND", 15.6),
    ["item:3"] = Weapon("WEAPONMAINHAND", 9.6, { AGILITY = 2 }),           -- worn main hand
    ["item:4"] = Weapon("WEAPON", 12.1, { STRENGTH = 1 }),                 -- a plain off hand
    ["item:5"] = Weapon("WEAPON", 14, { STRENGTH = 5, AGILITY = 4 }),      -- a strong off hand
    ["item:6"] = Weapon("2HWEAPON", 20.5, { STRENGTH = 6 }, MACE2H),
    ["item:7"] = Weapon("WEAPONOFFHAND", 15.6),
    ["item:8"] = Weapon("WEAPON", 15.6, nil, nil, 30),                     -- needs level 30
    ["item:9"] = { loc = "INVTYPE_SHIELD", class = ARMOR, subclass = SHIELD, stats = Stats(nil, { STRENGTH = 3 }) },
    ["item:10"] = Weapon("WEAPON", 0.1),                                   -- worse in both hands
}
local MAIN, PLAIN_OFF, STRONG_OFF = "item:3", "item:4", "item:5"

local function Start(locale)
    local ns = env.Load(locale)
    _G.UnitClass = function() return "Warrior", "WARRIOR", 1 end
    _G.UnitFactionGroup = function() return "Horde", "Horde" end
    _G.UnitRace = function() return "Orc", "Orc", 2 end
    env.InstallItems(ITEMS, { [16] = MAIN, [17] = PLAIN_OFF }, { [0] = {} }, 20)
    for _, module in ipairs(ns.moduleOrder) do
        if module.OnEnable then pcall(module.OnEnable, module) end
    end
    _G.InCombatLockdown = function() return false end
    _G.C_Timer = nil
    _G.IsPlayerSpell = function() return true end
    _G.IsSpellKnown = _G.IsPlayerSpell
    ns.charDB.spec = "fury"
    return ns
end

local dual = true
_G.CanDualWield = function() return dual end
local ns = Start()

local function Lines(link, main, off, carried)
    env.worn[16], env.worn[17] = main, off
    ns.Compare:ForgetScores()
    ns.BackupWeapons:Forget()
    ns.OffSpec:Forget()
    ns.Weights.generation = (ns.Weights.generation or 0) + 1
    ns.Tooltip.ForgetLines()
    local out = {}
    for _, line in ipairs(ns.Tooltip:WorkOutLines(link, carried)) do
        if line.key == "upgrade" and line.label then out[#out + 1] = line end
    end
    return out
end
local function Read(...)
    local out = {}
    for _, line in ipairs(Lines(...)) do out[#out + 1] = line.label .. " " .. line.answer end
    return table.concat(out, " / ")
end
local function Off(spec) ns.charDB.offSpec = spec end
local function Is(name, want, ...)
    local got = Read(...)
    suite.check(name, got == want, got)
end

-- 1.
Off(nil)
Is("a One-Hand weapon has a line for each hand", "Fury, Main Hand: Upgrade, +58% / Fury, Off Hand: Upgrade, +11%",
    "item:1", MAIN, PLAIN_OFF)
Is("better in one hand and worse in the other", "Fury, Main Hand: Upgrade, +58% / Fury, Off Hand: Worse, -5%",
    "item:1", MAIN, STRONG_OFF)
Is("worse in both", "Fury, Main Hand: Worse, -99% / Fury, Off Hand: Worse, -98%", "item:10", MAIN, PLAIN_OFF)
Is("a Main Hand weapon has its one line", "Fury, Main Hand: Upgrade, +58%", "item:2", MAIN, PLAIN_OFF)
Is("an Off Hand weapon has its one line", "Fury, Off Hand: Upgrade, +11%", "item:7", MAIN, PLAIN_OFF)
Is("beside a worn shield it only fits the main hand", "Fury, Main Hand: Upgrade, +58%", "item:1", MAIN, "item:9")
Is("one to wear later says so for each hand",
    "Fury, Main Hand: Upgrade at level 30, +58% / Fury, Off Hand: Upgrade at level 30, +11%", "item:8", MAIN, PLAIN_OFF)
local lines = Lines("item:1", MAIN, STRONG_OFF)
suite.check("each answer keeps its color", lines[1][2] == "upgrade" and lines[2][2] == "downgrade")
suite.check("both go at the tooltip's bottom", lines[1].bottom and lines[2].bottom)

-- 2 and 3.
Off("arms")
Is("the Off Spec names its hands too", "Fury, Main Hand: +58% / Fury, Off Hand: Worse, -5%"
    .. " / Arms, Main Hand: +60% / Arms, Off Hand: Worse, -2%", "item:1", MAIN, STRONG_OFF)
lines = Lines("item:1", MAIN, STRONG_OFF)
suite.check("the Off Spec's better answer stays blue",
    lines[1][2] == "upgrade" and lines[3][2] == "offspec" and lines[4][2] == "downgrade")
ITEMS["item:11"] = Weapon("2HWEAPON", 80, nil, MACE2H)
env.bags = { [0] = { "item:11" } }
Is("an Off Spec whose own weapon is a two-hander keeps its plain line",
    "Fury, Main Hand: +58% / Fury, Off Hand: +11% / Arms: Worse, -80%", "item:1", MAIN, PLAIN_OFF)
env.bags = { [0] = {} }
Off("prot")
Is("a spec with a shield keeps its plain line", "Fury, Main Hand: +58% / Fury, Off Hand: +11% / Protection: +53%",
    "item:1", MAIN, PLAIN_OFF)

-- 4.
Is("a two-hander's lines are as before", "Fury: +35% / Protection: Can't use this", "item:6", MAIN, PLAIN_OFF)
Off(nil)
Is("so is a two-hander's one line", "Fury: Upgrade, +35%", "item:6", MAIN, PLAIN_OFF)
Is("with a two-hander worn the line is plain", "Fury: Worse, -28%", "item:1", "item:6", nil)
env.bags = { [0] = { STRONG_OFF } }
lines = Lines("item:1", "item:6", nil)
suite.check("and it still names the partner it goes with",
    lines[1].label == "Fury:" and lines[1].answer:find(" with ", 1, true) ~= nil, lines[1].label .. lines[1].answer)
env.bags = { [0] = {} }
dual = false
Is("before Dual Wield the line is plain", "Fury: Upgrade, +58%", "item:1", MAIN, nil)
dual = true
local hidden = ns.WeaponSkills.Untrained
local isHidden = ns.WeaponSkills.IsHidden
ns.WeaponSkills.Untrained = function() return "Maces", MACE end
ns.WeaponSkills.IsHidden = function() return true end
Is("a weapon ignored until trained has its plain line", "Fury: Ignored until you train Maces", "item:1", MAIN, PLAIN_OFF)
ns.WeaponSkills.Untrained, ns.WeaponSkills.IsHidden = hidden, isHidden

-- 5.
Is("a worn weapon says nothing", "", "item:1", "item:1", PLAIN_OFF)
Is("a second copy of the main hand has the off hand only", "Fury, Off Hand: Upgrade, +11%",
    "item:1", "item:1", PLAIN_OFF, true)
Is("a second copy of the off hand has the main hand only", "Fury, Main Hand: Upgrade, +24%",
    PLAIN_OFF, MAIN, PLAIN_OFF, true)

-- 6.
Is("an empty off hand", "Fury, Main Hand: Upgrade, +58% / Fury, Off Hand: Upgrade, fills an empty slot",
    "item:1", MAIN, nil)
Off("prot")
suite.check("an empty off hand, short", Read("item:1", MAIN, nil):find("Fury, Off Hand: fills an empty slot", 1, true) ~= nil)
Off(nil)

-- 7.
local function Reason(link, main, off)
    Lines(link, main, off)
    ns.Tooltip.ForgetLines()
    for _, line in ipairs(ns.Tooltip:WorkOutLines(link)) do
        if line.key == "why" then return line[1] end
    end
end
local function HandReason(link, hand)
    return ns.Compare.WhyLine(ns.Compare:Why(link, ns.Compare:Judge(link, hand)))
end
local reason = Reason("item:1", MAIN, STRONG_OFF)
suite.check("the reason is the main hand's when that gains most",
    reason and reason == HandReason("item:1", 16) and reason ~= HandReason("item:1", 17), reason)
reason = Reason("item:1", STRONG_OFF, PLAIN_OFF)
suite.check("and the off hand's when that does",
    reason and reason == HandReason("item:1", 17) and reason ~= HandReason("item:1", 16), reason)

-- 9.
Lines("item:1", MAIN, STRONG_OFF)
local arrow = ns.Compare:Judge("item:1")
suite.check("the bag arrow still has one verdict, for the hand that gains most",
    arrow.verdict == "upgrade" and arrow.slot == 16 and ns.Compare:IsUpgradeNow("item:1", true))

-- 8.
_G.INVTYPE_WEAPONMAINHAND, _G.INVTYPE_WEAPONOFFHAND = "Game Main", "Game Off"
Is("the hands are named in the game's own words", "Fury, Game Main: Upgrade, +58% / Fury, Game Off: Upgrade, +11%",
    "item:1", MAIN, PLAIN_OFF)
_G.INVTYPE_WEAPONMAINHAND, _G.INVTYPE_WEAPONOFFHAND = nil, nil
for _, entry in ipairs({
    { "deDE", ", Waffenhand:", ", Schildhand:" },
    { "esES", ", Mano principal:", ", Mano secundaria:" },
    { "frFR", ", Main droite :", ", Main gauche :" },
    { "ruRU", ", Правая рука:", ", Левая рука:" },
    { "zhCN", "，主手：", "，副手：" },
}) do
    ns = Start(entry[1])
    lines = Lines("item:1", MAIN, PLAIN_OFF)
    suite.check(entry[1] .. " names both hands", #lines == 2 and lines[1].label:find(entry[2], 1, true) ~= nil
        and lines[2].label:find(entry[3], 1, true) ~= nil, lines[1] and lines[1].label)
end

-- The suites after this one share these.
_G.CanDualWield, _G.IsPlayerSpell, _G.IsSpellKnown = nil, nil, nil

suite.done()
