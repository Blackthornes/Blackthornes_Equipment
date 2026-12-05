-- A new Main Spec upgrade with an Off Spec picked and no Off Spec gear of
-- its own in the bags (bug pass, 2026-12-01). Both specs wear the same
-- pieces. A chest that only helps the Main Spec lands: Switch Gear said
-- the Off Spec's gear was on, so the chest got no arrow, no chat line, was
-- not put on, and a soulbound one was marked to sell.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("offspecnewupgrade")

local ARMOR, WEAPON = 4, 2
local SHIELD, PLATE = 6, 4
local SWORD1H, SWORD2H = 7, 8

local function Tank(n) return { ITEM_MOD_STAMINA_SHORT = n, ITEM_MOD_STRENGTH_SHORT = math.floor(n / 4) } end

local ITEMS = {
    ["item:3"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = SWORD1H, stats = Tank(20), bind = 1 },
    ["item:4"] = { loc = "INVTYPE_SHIELD", class = ARMOR, subclass = SHIELD, stats = Tank(20), bind = 1 },
    -- Worn, and the best chest owned for both specs.
    ["item:12"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE,
        stats = { ITEM_MOD_STAMINA_SHORT = 40, ITEM_MOD_STRENGTH_SHORT = 40 }, bind = 1 },
    -- Lands later: better for Protection, worse for Retribution.
    ["item:13"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE,
        stats = { ITEM_MOD_STAMINA_SHORT = 100 }, bind = 0 },
    -- Lands last: a two-hander only Retribution wants.
    ["item:1"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = SWORD2H,
        stats = { ITEM_MOD_STRENGTH_SHORT = 80 }, bind = 1 },
}

local ns = env.Load()
_G.UnitClass = function() return "Paladin", "PALADIN", 2 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems(ITEMS, { [16] = "item:3", [17] = "item:4", [5] = "item:12" },
    { [0] = { [1] = false, [2] = false, [3] = false, [4] = false, [5] = false } }, 40)

local realInfo = _G.C_Item.GetItemInfo
_G.C_Item.GetItemInfo = function(link)
    local item = ITEMS[link]
    if not item then return realInfo(link) end
    local values = { realInfo(link) }
    values[1] = "Item " .. link:match("%d+")
    values[14] = item.bind
    return unpack(values, 1, 14)
end

local S = ns.Sources
ns.Crafts.ITEMS = {}
ns.RollData.ITEMS = {}
S.ZONES = { [12] = "Elwynn Forest" }
S.NPCS = {}
S.QUESTS, S.DUNGEONS, S.BOSSES, S.FOREVER = {}, {}, {}, {}
S.ITEMS = {}

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

_G.InCombatLockdown = function() return false end
_G.C_Timer = nil

local equipped = {}
_G.C_Item.EquipItemByName = function(link)
    for bag, slots in pairs(env.bags) do
        for slot, held in pairs(slots) do
            if held == link then
                local to = ITEMS[link].loc == "INVTYPE_CHEST" and 5 or 16
                equipped[#equipped + 1] = link
                env.bags[bag][slot] = env.worn[to] or false
                env.worn[to] = link
                if ITEMS[link].loc == "INVTYPE_2HWEAPON" and env.worn[17] then
                    env.bags[0][5] = env.worn[17]
                    env.worn[17] = nil
                end
                return
            end
        end
    end
end

local SwitchGear, OffSpec, Wear, UpgradeChat, Compare = ns.SwitchGear, ns.OffSpec, ns.Wear, ns.UpgradeChat, ns.Compare
ns.charDB.spec = "prot"
OffSpec:Set("ret")
UpgradeChat:PLAYER_ENTERING_WORLD()

local state = SwitchGear:State()
suite.check("both specs wear the same pieces: the Main Spec's gear is on", state and state.on == "main")

-- The chest lands.
env.bags[0][4] = "item:13"
OffSpec:Forget()
state = SwitchGear:State()
suite.check("a new Main Spec upgrade in the bags does not put the Off Spec's gear on",
    state and state.on == "main", state and state.on)
local judged = Compare:JudgeCarried("item:13")
suite.check("it is judged an upgrade, not as worn", Compare.WearableUpgrade(judged) == true,
    judged and judged.verdict)
suite.check("Tradeskills hears it is an upgrade", Compare:IsUpgrade("item:13") == true)
suite.check("My Gear's best in bags holds it", Compare:BestInBags()[5] ~= nil)

_G.C_Container.GetContainerItemInfo = function(bag, slot)
    if env.bags[bag] and env.bags[bag][slot] then return { isBound = true, quality = 2, stackCount = 1 } end
end
suite.check("soulbound, it gets no sell coin", not ns.BagIcons:Sells(0, 4, "item:13", judged))
local advice = ns.Butler:Advise("item:13", 0, 4)
suite.check("Butler is not told to sell it", not (advice and advice.sell), tostring(advice and advice.sell))

UpgradeChat:Scan()
suite.check("chat says so", env.ChatText():find("upgrade in your bags: item:13", 1, true) ~= nil, env.ChatText())

-- With Put On Upgrades on, it goes on by itself.
suite.check("it may go on by itself", (function()
    Wear:SetAuto(true)
    return Wear:CanAuto("item:13") == true
end)(), select(2, Wear:CanAuto("item:13")))
SwitchGear:Go("main")
suite.check("nothing to switch yet: the button puts nothing on", #equipped == 0, tostring(equipped[1]))

-- Put on by hand, the old chest is the Off Spec's own piece now.
_G.C_Item.EquipItemByName("item:13")
OffSpec:Forget()
state = SwitchGear:State()
suite.check("with it on, the Main Spec's gear is on and the old chest is the way to the Off Spec",
    state and state.on == "main" and state.go == "off" and #state.steps == 1, state and state.go)

-- The Off Spec's gear put on by hand still counts as on.
env.bags[0][1] = "item:1"
OffSpec:Forget()
SwitchGear:State()
_G.C_Item.EquipItemByName("item:12")
_G.C_Item.EquipItemByName("item:1")
OffSpec:Forget()
state = SwitchGear:State()
suite.check("the Off Spec's gear put on by hand counts as on", state and state.on == "off" and state.go == "main",
    state and state.on)
suite.check("and the way back holds the pieces worn before", state and #state.steps >= 2, state and #state.steps)

suite.done()
