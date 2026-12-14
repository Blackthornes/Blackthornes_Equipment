-- With the Off Spec's gear on, or a fishing pole (bug pass, 2026-12-14).
--
-- Items:Equipped answers with the Main Spec's own pieces then
-- (OffSpec:MainStandIns), so the Main Spec is judged against its own gear.
-- Two places read it for what is really on:
-- 1. Tracking:Holding: a tracked tank chest put on never finished its hunt,
--    and "Tracked Upgrade in Your Bags" came back after switching gear.
-- 2. BagIcons:Sells: the Main Spec's set in the bags was judged "equipped"
--    and got the sell coin, and Butler was told to sell it.
-- 3. The same for a weapon put away for a fishing pole, which stands in for
--    the pole the same way.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("offspecgearon")

local ARMOR, PLATE = 4, 4
local function Tank(n) return { ITEM_MOD_STAMINA_SHORT = n, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = n } end
local function Ret(n) return { ITEM_MOD_STRENGTH_SHORT = n } end
local ITEMS = {
    ["item:10"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Ret(80) },
    ["item:11"] = { loc = "INVTYPE_LEGS", class = ARMOR, subclass = PLATE, stats = Ret(80) },
    ["item:20"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Tank(20) },
    ["item:21"] = { loc = "INVTYPE_LEGS", class = ARMOR, subclass = PLATE, stats = Tank(20) },
    ["item:30"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Tank(40) },
}

local function Paladin(worn, bags)
    local ns = env.Load()
    _G.UnitClass = function() return "Paladin", "PALADIN", 2 end
    _G.UnitFactionGroup = function() return "Alliance", "Alliance" end
    _G.UnitRace = function() return "Human", "Human", 1 end
    _G.InCombatLockdown = function() return false end
    env.InstallItems(ITEMS, worn, { [0] = bags }, 40)
    for _, module in ipairs(ns.moduleOrder) do if module.OnEnable then module:OnEnable() end end
    ns.charDB.spec = "ret"
    ns.charDB.offSpec = "prot"
    ns.charDB.wornOnce = { ["item:10"] = true, ["item:11"] = true, ["item:20"] = true, ["item:21"] = true }
    ns.OffSpec:Forget()
    return ns
end

--------------------------------------------------------------------------------
-- 1. A tracked hunt finishes when the piece is put on
--------------------------------------------------------------------------------

local ns = Paladin({ [5] = "item:20", [7] = "item:21" }, { [1] = "item:10", [2] = "item:11", [3] = "item:30" })
local state = ns.SwitchGear:State()
suite.check("the Off Spec's gear counts as on", state and state.on == "off", tostring(state and state.on))
local T = ns.Tracking
T:Track({ itemID = 30, link = "item:30", result = { slot = 5 } })
T:CheckNow()
suite.check("the tracked chest in the bags is got", ns.charDB.tracked[30] and ns.charDB.tracked[30].got ~= nil)

env.worn[5] = "item:30"
env.bags[0][3] = "item:20"
ns.OffSpec:Forget()
suite.check("the Main Spec's chest stands in for it", ns.Items:Equipped(5) == "item:10", tostring(ns.Items:Equipped(5)))
T:CheckNow()
suite.check("putting it on finishes the hunt", ns.charDB.tracked[30] == nil)
suite.check("and it is on the done list", #(ns.charDB.trackedDone or {}) == 1, #(ns.charDB.trackedDone or {}))

local toasts = {}
ns.Toast.Show = function(_, toast) toasts[#toasts + 1] = toast.title end
env.worn[5], env.worn[7] = "item:10", "item:11"
env.bags[0] = { [1] = "item:30", [2] = "item:21", [3] = "item:20" }
ns.OffSpec:Forget()
T:CheckNow()
suite.check("switching back to the Main Spec's gear shows no banner for it", #toasts == 0, tostring(toasts[1]))

-- A Main Spec hunt with the Off Spec's gear on: in the bags is got, not done.
ns = Paladin({ [5] = "item:20", [7] = "item:21" }, { [1] = "item:11" })
ITEMS["item:40"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Ret(120) }
env.InstallItems(ITEMS, { [5] = "item:20", [7] = "item:21" }, { [0] = { [1] = "item:11", [2] = "item:40" } }, 40)
ns.OffSpec:Forget()
ns.Tracking:Track({ itemID = 40, link = "item:40", result = { slot = 5 } })
ns.Tracking:CheckNow()
local hunt = ns.charDB.tracked and ns.charDB.tracked[40]
suite.check("a Main Spec piece in the bags is got, not done", hunt ~= nil and hunt.got ~= nil)

--------------------------------------------------------------------------------
-- 2. The Main Spec's own gear is kept, not sold
--------------------------------------------------------------------------------

local function Bound()
    _G.C_Container.GetContainerItemInfo = function(bag, slot)
        if env.bags[bag] and env.bags[bag][slot] then return { isBound = true, quality = 2, stackCount = 1 } end
    end
end

for _, case in ipairs({
    { "Main Spec's gear on, the tank set in the bags", { [5] = "item:10", [7] = "item:11" }, { [1] = "item:20", [2] = "item:21" } },
    { "Off Spec's gear on, the Ret set in the bags", { [5] = "item:20", [7] = "item:21" }, { [1] = "item:10", [2] = "item:11" } },
}) do
    ns = Paladin(case[2], case[3])
    Bound()
    ns.BagIcons.enchanter = false
    for slot, link in pairs(case[3]) do
        local judged = ns.Compare:JudgeCarried(link)
        suite.check(case[1] .. ": no sell coin on " .. link, ns.BagIcons:Sells(0, slot, link, judged) == false,
            tostring(judged and judged.verdict))
        local advice = ns.Butler:Advise(link, 0, slot)
        suite.check(case[1] .. ": Butler is not told to sell " .. link, advice and advice.sell == false)
    end
end

-- A spare copy of the worn piece still sells, as before (no Off Spec, so
-- it is no outfit piece either).
ns = Paladin({ [5] = "item:10", [7] = "item:11" }, { [1] = "item:10" })
ns.charDB.offSpec = nil
ns.OffSpec:Forget()
Bound()
ns.BagIcons.enchanter = false
local judged = ns.Compare:JudgeCarried("item:10")
suite.check("a spare copy of the worn chest is judged as the one worn", judged and judged.verdict == "equipped",
    tostring(judged and judged.verdict))
suite.check("and still gets the coin", ns.BagIcons:Sells(0, 1, "item:10", judged) == true)

--------------------------------------------------------------------------------
-- 3. The same for the weapon put away for a fishing pole
--------------------------------------------------------------------------------

local POLE = {
    ["item:6256"] = { loc = "INVTYPE_2HWEAPON", class = 2, subclass = 20, stats = {} },
    ["item:50"] = { loc = "INVTYPE_2HWEAPON", class = 2, subclass = 1, stats = { ITEM_MOD_STRENGTH_SHORT = 30 } },
}
ns = env.Load()
_G.UnitClass = function() return "Warrior", "WARRIOR", 1 end
_G.IsPlayerSpell = function() return true end
env.InstallItems(POLE, { [16] = "item:50" }, { [0] = {} }, 40)
for _, module in ipairs(ns.moduleOrder) do if module.OnEnable then pcall(module.OnEnable, module) end end
suite.check("the sword in hand is remembered", ns.Items:Equipped(16) == "item:50")
env.worn[16], env.bags[0][1] = "item:6256", "item:50"
Bound()
ns.BagIcons.enchanter = false
judged = ns.Compare:JudgeCarried("item:50")
suite.check("with the pole on, the sword is judged as the one worn", judged and judged.verdict == "equipped",
    tostring(judged and judged.verdict))
suite.check("and gets no sell coin", ns.BagIcons:Sells(0, 1, "item:50", judged) == false)

suite.done()
