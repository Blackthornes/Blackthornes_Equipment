-- Each spec weighed against its own set, whichever set is on (a Discord
-- report on 2.7.0). A druid with Resto as Main Spec and Feral as Off Spec
-- swaps sets with the game's own gear sets. With the Feral set on, a chest
-- for the Resto set showed "Main Spec: +62%"; with the Resto set on, the
-- same chest was 2% worse and the Off Spec line was gone. An old Switch
-- Gear note kept an old Resto chest as the Main Spec's piece, and the
-- tooltip showed the two lines only when one spec gained. What must hold:
--   1. With the Feral set on and an old note, a chest is weighed for Resto
--      against the Resto set's chest, not the old one.
--   2. Both lines show with either set on, and say the same thing.
--   3. A new Resto chest never worn, landing in the bags while the Feral
--      set is on, is still a Main Spec upgrade.
--   4. With the Main Spec's set on, the old note is let go.
--   5. The guard: every piece owned or on offer gets the same Main Spec
--      and Off Spec verdicts with either set on.

local lfs_cwd = os.getenv("PWD") or "."
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("offspecbothsets")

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

-- Both sets worn once, the Resto set first.
WearResto()
SwitchGear:State()
WearFeral()
-- An old note from a swap long ago: the old Resto chest.
ns.charDB.swapBack = { [5] = "item:30" }
OffSpec:Forget()
suite.check("the Feral set counts as on", (SwitchGear:State() or {}).on == "off")

-- 1.
local chest = Compare:Judge("item:20")
suite.check("with the Feral set on, the banked chest is worse for Resto than the Resto set's",
    Verdict(chest) == "downgrade", Verdict(chest) .. " " .. tostring(Percent(chest)))
local feralChestLine = Spoken("item:20")
local feralPoleLine = Spoken("item:21")

-- 2.
suite.check("its tooltip has both lines", feralChestLine:find("^Restoration: Worse") ~= nil
    and feralChestLine:find("Feral Combat: ", 1, true) ~= nil, feralChestLine)
suite.check("the polearm on offer shows both lines, the Feral gain too",
    feralPoleLine:find("^Restoration: ") ~= nil and feralPoleLine:find("Feral Combat: %+%d+%%$") ~= nil, feralPoleLine)

-- 3.
env.bags[0][5] = "item:22"
OffSpec:Forget()
local fresh = Compare:JudgeCarried("item:22")
suite.check("a new Resto chest in the bags is a Main Spec upgrade over the Resto set's",
    Verdict(fresh) == "upgrade" and Percent(fresh) and Percent(fresh) > 40 and Percent(fresh) < 90,
    Verdict(fresh) .. " " .. tostring(Percent(fresh)))
env.bags[0][5] = nil

-- 4. The Resto set goes back on by hand.
WearResto()
suite.check("the Resto set counts as on", (SwitchGear:State() or {}).on == "main")
suite.check("and the old note is let go", ns.charDB.swapBack == nil)
suite.check("the chest's tooltip says the same with the Resto set on", Spoken("item:20") == feralChestLine,
    Spoken("item:20") .. " vs " .. feralChestLine)
suite.check("so does the polearm's", Spoken("item:21") == feralPoleLine, Spoken("item:21") .. " vs " .. feralPoleLine)

-- 5. The guard, with the old note back each time.
local function Verdicts()
    local out = {}
    for link in pairs(ITEMS) do
        local main = Compare:Judge(link)
        local off = OffSpec:Judge(link)
        out[link] = Verdict(main) .. " " .. tostring(math.floor((Percent(main) or 0) + 0.5)) .. " | "
            .. Verdict(off) .. " " .. tostring(math.floor((Percent(off) or 0) + 0.5))
    end
    return out
end
WearResto()
local withResto = Verdicts()
WearFeral()
ns.charDB.swapBack = { [5] = "item:30" }
OffSpec:Forget()
local withFeral = Verdicts()
for link in pairs(ITEMS) do
    -- The pieces worn are judged as worn, so only what is off in both counts.
    if not (RESTO_ON[5] == link or FERAL_ON[5] == link or link == "item:2" or link == "item:12"
        or link == "item:3" or link == "item:13") then
        suite.check("the same verdicts for " .. link .. " with either set on", withResto[link] == withFeral[link],
            withResto[link] .. " vs " .. withFeral[link])
    end
end

suite.done()
