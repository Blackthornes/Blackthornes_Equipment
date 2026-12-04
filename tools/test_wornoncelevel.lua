-- Gear worn before a level-up still counts as worn (bug pass, 2026-12-04).
-- The game writes the character's level into every item link, so a link
-- kept at level 45 is not the link the same piece has at level 46. The
-- list of pieces worn before was kept by whole link: after a level-up,
-- every piece not on right then read as never worn. With the Off Spec's
-- set on (put on by hand, so no note of the way back), the Main Spec's set
-- in the bags then showed as upgrades and could be put on by itself over
-- the Off Spec's set. What must hold after the level-up:
--   1. The Off Spec's set still counts as on.
--   2. The Main Spec's own chest in the bags is no upgrade.
--   3. Put On Upgrades still waits for a click.
--   4. A list kept by whole link, from before the fix, still counts.
--   5. The guard: the answers are the same at every level on the way up.

local lfs_cwd = os.getenv("PWD") or "."
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("wornoncelevel")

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


-- Links as the game writes them, with the level and the spec number in.
local LEVEL = 45
local base = ITEMS
local function Tag(link) return link and ("|cff1eff00|H" .. link .. "::::::::" .. LEVEL .. ":1490:::::|h[Piece]|h|r") or nil end
env.items = setmetatable({}, { __index = function(_, link)
    return type(link) == "string" and base[link:match("item:%d+")] or nil
end })
_G.UnitLevel = function() return LEVEL end
_G.GetInventoryItemLink = function(_, slot) return Tag(env.worn[slot]) end
_G.C_Container.GetContainerItemLink = function(bag, slot) return Tag(env.bags[bag] and env.bags[bag][slot] or nil) end
ns.Items.SlotBound = function() return true end
ns.db.autoEquip = true

local function Answers()
    OffSpec:Forget()
    Tooltip.ForgetLines()
    local state = SwitchGear:State() or {}
    local chest = Compare:JudgeCarried(Tag("item:11"))
    local can = ns.Wear:CanAuto(Tag("item:11"))
    return tostring(state.on) .. " " .. Verdict(chest) .. " " .. tostring(can)
end

-- Both sets worn at level 45, the Feral set last and by hand.
WearResto()
SwitchGear:State()
WearFeral()
local before = Answers()
suite.check("at level 45 the Feral set counts as on and the Resto chest waits", before == "off equipped false", before)

LEVEL = 46
WearFeral()
local state = SwitchGear:State() or {}
suite.check("after the level-up the Feral set still counts as on", state.on == "off", tostring(state.on))
local chest = Compare:JudgeCarried(Tag("item:11"))
suite.check("the Resto set's chest in the bags is no upgrade", Verdict(chest) ~= "upgrade", Verdict(chest))
local can, why = ns.Wear:CanAuto(Tag("item:11"))
suite.check("Put On Upgrades waits for a click", can == false and why == "offspec", tostring(can) .. " " .. tostring(why))

-- 4. A list from before the fix: whole links at the level they were seen.
LEVEL = 45
local old = {}
for link in pairs(ITEMS) do
    if link ~= "item:21" and link ~= "item:22" and link ~= "item:20" then old[Tag(link)] = true end
end
ns.charDB.wornOnce = old
LEVEL = 47
WearFeral()
local kept = Answers()
suite.check("a list kept by whole link still counts", kept == "off equipped false", kept)

-- 5. The guard.
for level = 48, 60 do
    LEVEL = level
    WearFeral()
    local now = Answers()
    suite.check("the same answers at level " .. level, now == "off equipped false", now)
end
local count = 0
for _ in pairs(ns.charDB.wornOnce) do count = count + 1 end
suite.check("and the list does not grow with each level", count <= 8, count)

suite.done()
