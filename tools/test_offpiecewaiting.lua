-- A better Off Spec piece waiting in the bags (bug pass, 2026-12-04).
-- With the Off Spec's set on, a better Off Spec piece landing in the bags
-- takes the worn piece's place in the Off Spec's outfit. The worn piece
-- then no longer counted as the Off Spec's, so the Main Spec's own piece
-- stopped standing in for that slot and the Main Spec was weighed against
-- the Off Spec's piece worn: every Main Spec piece for the slot showed as
-- better, even one worse than the Main Spec's set. What must hold:
--   1. The Main Spec's set pieces in the bags are no upgrade.
--   2. A Main Spec piece worse than the set's is worse.
--   3. The guard: every piece on offer gets the same Main Spec verdict as
--      with no new piece in the bags.

local lfs_cwd = os.getenv("PWD") or "."
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("offpiecewaiting")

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
    -- New and better for Feral: a polearm and a head.
    ["item:41"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = POLEARM, stats = Feral(26) },
    ["item:42"] = { loc = "INVTYPE_HEAD", class = ARMOR, subclass = LEATHER, stats = Feral(19) },
    -- On offer: Resto pieces worse than the Resto set's.
    ["item:43"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = MACE, stats = Resto(5) },
    ["item:44"] = { loc = "INVTYPE_HEAD", class = ARMOR, subclass = LEATHER, stats = Resto(5) },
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


local OFFERS = { "item:20", "item:21", "item:22", "item:43", "item:44" }
local function Verdicts()
    OffSpec:Forget()
    Tooltip.ForgetLines()
    local out = {}
    for _, link in ipairs(OFFERS) do
        local main = Compare:Judge(link)
        out[link] = Verdict(main) .. " " .. tostring(math.floor((Percent(main) or 0) + 0.5))
    end
    return out
end

-- Both sets worn once; the Feral set is on.
WearResto()
SwitchGear:State()
WearFeral()
suite.check("the Feral set counts as on", (SwitchGear:State() or {}).on == "off")
local calm = Verdicts()
suite.check("a weak Resto mace is worse than the Resto set's", calm["item:43"]:find("^downgrade") ~= nil, calm["item:43"])

-- A better Feral polearm and head land in the bags, never worn.
env.bags[0][5], env.bags[0][6] = "item:41", "item:42"
OffSpec:Forget()
suite.check("the Feral set still counts as on", (SwitchGear:State() or {}).on == "off")
for _, link in ipairs({ "item:12", "item:13" }) do
    local own = Compare:JudgeCarried(link)
    suite.check("the Resto set's " .. link .. " in the bags is no upgrade", Verdict(own) ~= "upgrade", Verdict(own))
end
local waiting = Verdicts()
suite.check("the weak Resto mace is still worse", waiting["item:43"]:find("^downgrade") ~= nil, waiting["item:43"])
suite.check("so is the weak Resto head", waiting["item:44"]:find("^downgrade") ~= nil, waiting["item:44"])
for _, link in ipairs(OFFERS) do
    suite.check("the same Main Spec verdict for " .. link, waiting[link] == calm[link], waiting[link] .. " vs " .. calm[link])
end

suite.done()
