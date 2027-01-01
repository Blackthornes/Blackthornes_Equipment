-- Count My Enchants (Logic/Compare.lua, issue 722, 2027-01-01).
--
-- A player's grey staff with a strong spell damage enchant lost to a plain
-- better staff, since gear was scored with no enchant.
--
-- What must hold:
--   1. Off at the start, and off changes nothing: every score and verdict is
--      the one the piece has without its enchant.
--   2. On, a piece counts with its own enchant, worn or in the bags.
--   3. An enchant never counts twice, even on a client whose item stats
--      already hold it.
--   4. Best Enchant's percents are the same on and off.
--   5. Weapon damage from an enchant counts half in the off hand.
--   6. A proc counts as nothing. A hit enchant goes through the hit cap.
--   7. Why It's Better names what the enchant gave.
--   8. Alts, the Off Spec, the backup set, the gear sets and Butler follow.
--   9. Another player's enchants don't count in the list of what to get.
--  10. The switch is on the Gear page, saves for all characters, judges
--      everything again, and Set Default puts it back off.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("countenchants")

local WEAPON, ARMOR = 2, 4
local SPELL65, DAMAGE5, CRUSADER, HIT3 = 7662, 1897, 1900, 2523
local function Near(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 1e-6 end

local PIECES = {
    [1] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = 10, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 5 } },
    [2] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = 10,
        stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 20, ITEM_MOD_INTELLECT_SHORT = 10 } },
    -- One-handed swords: alike but for what is on them.
    [3] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = 7, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10 } },
    [4] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = 7, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 11 } },
    [5] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = 8, stats = { ITEM_MOD_STRENGTH_SHORT = 20 } },
    [6] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = 1, stats = { ITEM_MOD_STRENGTH_SHORT = 2 } },
    [7] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = 1, stats = { ITEM_MOD_STRENGTH_SHORT = 3 } },
    [8] = { loc = "INVTYPE_RANGED", class = WEAPON, subclass = 2, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10 } },
}
local PLAIN, BETTER = "item:1:7662", "item:2"

-- A link with any enchant is the same item. `leaks` is a client whose stats
-- and tooltips already hold the enchant.
local leaks = false
local ITEMS = setmetatable({}, { __index = function(_, link)
    local id, enchant = tostring(link):match("item:(%d+):?(%d*)")
    local piece = PIECES[tonumber(id)]
    if not (piece and leaks and enchant == tostring(SPELL65)) then return piece end
    local stats = { ITEM_MOD_SPELL_POWER_SHORT = 65 }
    for key, value in pairs(piece.stats) do stats[key] = value end
    return { loc = piece.loc, class = piece.class, subclass = piece.subclass, stats = stats }
end })

local function Start(class, level, worn, bags)
    local ns = env.Load()
    local names = { MAGE = "Mage", WARRIOR = "Warrior", HUNTER = "Hunter" }
    _G.UnitClass = function() return names[class], class, 1 end
    _G.UnitFactionGroup = function() return "Horde", "Horde" end
    _G.UnitRace = function() return "Orc", "Orc", 2 end
    _G.UnitGUID = function() return "Player-1-ME" end
    _G.GetRealmName = function() return "Here" end
    env.InstallItems(ITEMS, worn, { [0] = bags or {} }, level)
    _G.C_Timer = nil
    _G.InCombatLockdown = function() return false end
    _G.IsPlayerSpell = function() return true end
    _G.IsSpellKnown = _G.IsPlayerSpell
    _G.CanDualWield = function() return true end
    return ns
end

-- 1, 2, 3, 4, 7: the reported case.
local ns = Start("MAGE", 20, { [16] = PLAIN }, { [1] = BETTER })
ns.charDB.spec = "frost"
local Compare, Weights = ns.Compare, ns.Weights
local function W() return (Weights:ForPlayer()) end
local function Verdict(link) local r = Compare:Judge(link); return r and r.verdict end
local function Percents()
    local plan = ns.Enchants:ForSlot(16, W())
    local out = { tostring(plan.worn) }
    for _, pick in ipairs(plan.picks) do out[#out + 1] = pick.recipeID .. "=" .. tostring(pick.percent) end
    return table.concat(out, ",")
end

suite.check("off at the start", ns.db.countEnchants == false and not Compare.CountsEnchants())
suite.check("off, the enchant counts for nothing", Near(Compare:ScoreOf(PLAIN, W()), Compare:ScoreOf("item:1", W())))
suite.check("off, the plain better staff is an upgrade", Verdict(BETTER) == "upgrade", Verdict(BETTER))
suite.check("off, a link is left alone", Compare.WithoutEnchant(PLAIN) == PLAIN)
-- The worn staff with an enchant of its own, so better ones are offered.
env.worn[16] = "item:1:241"
local before = Percents()
env.worn[16] = PLAIN

Compare:SetCountEnchants(true)
local bare, whole = Compare:ScoreOf("item:1", W()), Compare:ScoreOf(PLAIN, W())
local enchant = ns.Enchants:ScoreOf(SPELL65, W(), "INVTYPE_2HWEAPON")
suite.check("on, the enchant is worth something here", enchant > 0, enchant)
suite.check("on, a piece counts with its enchant once", Near(whole, bare + enchant), whole)
suite.check("on, the plain staff is no upgrade any more", Verdict(BETTER) == "downgrade", Verdict(BETTER))
env.worn[16] = "item:1:241"
suite.check("Best Enchant says the same on and off", Percents() == before, before .. " / " .. Percents())
env.worn[16] = PLAIN

local power
for _, change in ipairs(Compare:Why(BETTER, Compare:Judge(BETTER))) do
    if change.key == "spellPower" then power = change.amount end
end
suite.check("Why It's Better counts the enchant lost", power == -65, power)

leaks = true
ns.Items.ForgetStats(); Compare:ForgetScores()
suite.check("no double count when the client's stats hold the enchant", Near(Compare:ScoreOf(PLAIN, W()), whole))
leaks = false
ns.Items.ForgetStats(); Compare:ForgetScores()

suite.check("a whole link loses its enchant alone", Compare.WithoutEnchant("|cff|Hitem:1:7662:::::512:20:::|h[Staff]|h|r")
    == "|cff|Hitem:1::::::512:20:::|h[Staff]|h|r")
suite.check("no link is no error", Compare.WithoutEnchant(nil) == nil)
-- In an instance a link can be one that raises when searched.
local SECRET, find, match = "item:1:7662:secret", string.find, string.match
string.find = function(text, ...) if text == SECRET then error("secret value") end return find(text, ...) end
string.match = function(text, ...) if text == SECRET then error("secret value") end return match(text, ...) end
local okSecret, kept = pcall(Compare.WithoutEnchant, SECRET)
string.find, string.match = find, match
suite.check("a link that can't be read is handed back", okSecret and kept == SECRET, kept)

-- An enchanted piece taken off is the one to put back on, and Butler knows.
env.worn[16], env.bags[0] = BETTER, { [1] = PLAIN }
local carried = Compare:JudgeCarried(PLAIN)
suite.check("the enchanted staff in the bags wins", carried and carried.verdict == "upgrade", carried and carried.verdict)
local advice = ns.Butler:Advise(PLAIN, 0, 1)
suite.check("Butler says keep it", advice and advice.upgrade == "now", advice and advice.upgrade)
Compare:SetCountEnchants(false)
advice = ns.Butler:Advise(PLAIN, 0, 1)
suite.check("off, Butler says as before", advice and advice.upgrade == nil)

-- 8: an alt's worn enchant.
local alt = { class = "MAGE", spec = "frost", level = 20, realm = "Here", faction = "Horde", worn = { [16] = PLAIN } }
suite.check("off, the staff helps the alt", ns.Alts:Judge(alt, BETTER) ~= nil)
Compare:SetCountEnchants(true)
suite.check("on, the alt's own enchant counts", ns.Alts:Judge(alt, BETTER) == nil)

-- 9: what another player wears.
ns.Finder.SourcesFor = function() return { { kind = "vendor" } } end
env.worn[16], env.bags[0] = "item:1", {}
local theirs = ns.InspectGear.Upgrades({ [16] = "item:2:7662" })
suite.check("their staff is listed without their enchant", theirs[1] and theirs[1].link == "item:2::"
    or theirs[1] and theirs[1].link == "item:2:", theirs[1] and theirs[1].link)
suite.check("and for what it gives alone", theirs[1] and Near(theirs[1].result.score, Compare:ScoreOf(BETTER, W())))

-- 5 and 6: weapon damage, procs and hit, for a warrior with two swords.
ns = Start("WARRIOR", 40, { [16] = "item:4", [17] = "item:3" })
ns.charDB.spec = "fury"
Compare, Weights = ns.Compare, ns.Weights
Compare:SetCountEnchants(true)
local sword = "item:3:" .. DAMAGE5
local dps = 5 / ns.Enchants.SPEED.one * Weights.WeightOf("dps", W(), false)
suite.check("weapon damage counts in full in the main hand",
    Near(Compare:ScoreOf(sword, W()) - Compare:ScoreOf("item:3", W()), dps))
suite.check("and half in the off hand",
    Near(Compare:OffHandScore(sword, W()) - Compare:OffHandScore("item:3", W()), dps / 2))
suite.check("a proc counts as nothing", Near(Compare:ScoreOf("item:3:" .. CRUSADER, W()), Compare:ScoreOf("item:3", W())))
env.worn[17] = sword
local second = Compare:Judge("item:4", 17)
suite.check("a plain sword loses to the enchanted off hand", second and second.verdict == "downgrade",
    second and second.verdict)
local lost
for _, change in ipairs(Compare:Why("item:4", second)) do if change.key == "dps" then lost = change.amount end end
suite.check("and says by half the damage", Near(lost, (11 - 10 - 5 / ns.Enchants.SPEED.one) / 2), lost)

-- 8: the backup set holds the enchanted sword; the switch moves it at once.
env.worn[16], env.worn[17] = "item:5", nil
env.bags[0] = { [1] = "item:4", [2] = "item:3", [3] = sword }
local function Pair()
    local pair = ns.BackupWeapons:Set()
    return pair and (tostring(pair.main and pair.main.link) .. "+" .. tostring(pair.off and pair.off.link)) or "none"
end
suite.check("the backup pair leads with the enchanted sword", Pair():find("^" .. sword) ~= nil, Pair())
Compare:SetCountEnchants(false)
suite.check("off, it leads with the plain better one", Pair():find("^item:4%+") ~= nil, Pair())

-- 8: the Off Spec's outfit, which the gear sets and Switch Gear put on.
env.worn[16], env.worn[17] = "item:5", nil
env.bags[0] = { [1] = "item:7", [2] = "item:6:1891" }
env.worn[5] = "item:7"
ns.charDB.offSpec = "arms"
suite.check("off, the outfit takes the plain better chest", ns.OffSpec:Outfit()[5] == "item:7", ns.OffSpec:Outfit()[5])
Compare:SetCountEnchants(true)
suite.check("on, it takes the enchanted one", ns.OffSpec:Outfit()[5] == "item:6:1891", ns.OffSpec:Outfit()[5])
suite.check("the Main Spec's too", ns.OffSpec:MainOutfit() == nil or ns.OffSpec:MainOutfit()[5] == "item:6:1891")

-- 6: hit on a scope.
ns = Start("HUNTER", 40, { [18] = "item:8:" .. HIT3 })
Compare, Weights = ns.Compare, ns.Weights
Compare:SetCountEnchants(true)
local _, hit, hitValue = Compare:ScoreOf("item:8:" .. HIT3, W())
suite.check("a hit enchant is handed to the hit cap", hit == 3 and hitValue > 0, hit)

-- 10: the switch itself.
Compare:SetCountEnchants(false)
local generation = Weights.generation
local switch = env.SettingsControl(ns, "equipment", "gear", "Count My Enchants:")
suite.check("the switch is on the Gear page", switch ~= nil)
env.Click(switch)
suite.check("a click turns it on for all characters", ns.db.countEnchants == true and rawget(ns.charDB, "countEnchants") == nil)
suite.check("and everything is judged again", Weights.generation > generation)
env.Click(switch)
suite.check("a second click turns it off", ns.db.countEnchants == false)
ns.db.countEnchants = true
ns.SettingsUI:RestoreDefaults()
suite.check("Set Default puts it back off", ns.db.countEnchants == false)

suite.done()
