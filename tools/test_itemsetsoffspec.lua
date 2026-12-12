-- Set bonuses with an Off Spec picked (bug pass, 2026-12-12).
--
-- The worn set pieces were kept in one list for both specs. Judged for the
-- Off Spec, gear is weighed against its outfit (Items.wornAs), not what is
-- worn. Whichever spec was judged first after a gear change filled the
-- list, and the other spec's set bonuses were counted over the wrong gear:
-- the Main Spec missed a bonus its worn pieces give, or the Off Spec got
-- one its outfit does not have.
--
-- What must hold:
--   1. Main Spec first, then Off Spec: the Off Spec counts its outfit's
--      set pieces only.
--   2. Off Spec first, then Main Spec: the Main Spec counts what is worn.
-- (tools/test_itemsets.lua checks the worn list is still read once.)

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("itemsetsoffspec")

local ARMOR, PLATE = 4, 4
local function Tank(n) return { ITEM_MOD_STAMINA_SHORT = n, ITEM_MOD_STRENGTH_SHORT = math.floor(n / 4) } end
local function Ret(n) return { ITEM_MOD_STRENGTH_SHORT = n } end

local ITEMS = {
    ["item:10"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Ret(10) },  -- worn, set
    ["item:11"] = { loc = "INVTYPE_FEET", class = ARMOR, subclass = PLATE, stats = Ret(5) },    -- worn, plain
    ["item:12"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Tank(40) }, -- bags: the tank chest
    ["item:13"] = { loc = "INVTYPE_FEET", class = ARMOR, subclass = PLATE, stats = Ret(4) },    -- on offer, set
}

local ns = env.Load()
_G.UnitClass = function() return "Paladin", "PALADIN", 2 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems(ITEMS, { [5] = "item:10", [8] = "item:11" }, { [0] = { [1] = "item:12" } }, 40)
ns.ItemSetData = { SETS = { [1] = { items = { 10, 13 }, b = { [2] = { strength = 20, stamina = 20 } }, name = "Wolf" } } }
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

local OffSpec, Compare, Items, Sets = ns.OffSpec, ns.Compare, ns.Items, ns.ItemSets
ns.charDB.spec = "ret"
OffSpec:Set("prot")
suite.check("the Off Spec is on", OffSpec:On() == true)
suite.check("its outfit wears the tank chest, not the set's",
    OffSpec:Run(function() return Items:Equipped(5) end) == "item:12")

local function Main() return Compare:Judge("item:13") end
local function Off() return OffSpec:Run(function() return Compare:Judge("item:13") end) end

-- 1. Main Spec first
Sets:GearChanged()
local main = Main()
suite.check("Main Spec: the set's boots finish the bonus", (main.setChange or 0) > 0, main.setChange)
local off = Off()
suite.check("Off Spec after it: no bonus, its outfit has no set chest", (off.setChange or 0) == 0, off.setChange)
suite.check("so they are no Off Spec upgrade", off.verdict == "downgrade", off.verdict)

-- 2. Off Spec first
Sets:GearChanged()
off = Off()
suite.check("Off Spec first: no bonus", (off.setChange or 0) == 0, off.setChange)
main = Main()
suite.check("Main Spec after it: the bonus still counts", (main.setChange or 0) > 0, main.setChange)
suite.check("so they are a Main Spec upgrade", main.verdict == "upgrade", main.verdict)

suite.done()
