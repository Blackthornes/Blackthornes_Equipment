-- Put On Upgrades with the Off Spec's gear on (Equipment bug pass,
-- 2026-11-28). A Main Spec upgrade that lands in the bags must wait for a
-- click, not go on over the Off Spec's piece.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("autoequipoffspec")

local ARMOR, WEAPON = 4, 2
local SHIELD, PLATE = 6, 4
local SWORD1H, SWORD2H = 7, 8

local function Tank(n) return { ITEM_MOD_STAMINA_SHORT = n, ITEM_MOD_STRENGTH_SHORT = math.floor(n / 4) } end
local function Ret(n) return { ITEM_MOD_STRENGTH_SHORT = n } end

local ITEMS = {
    -- Worn: the Main Spec's (Protection) one-hander, shield and chest.
    ["item:3"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = SWORD1H, stats = Tank(20), bind = 1 },
    ["item:4"] = { loc = "INVTYPE_SHIELD", class = ARMOR, subclass = SHIELD, stats = Tank(20), bind = 1 },
    ["item:12"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Tank(40), bind = 1 },
    -- In the bags: the Off Spec's (Retribution) two-hander and chest.
    ["item:1"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = SWORD2H, stats = Ret(60), bind = 1 },
    ["item:10"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Ret(40), bind = 1 },
    -- Lands later: a better Protection chest that never binds.
    ["item:13"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Tank(80), bind = 0 },
}

local ns = env.Load()
_G.UnitClass = function() return "Paladin", "PALADIN", 2 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems(ITEMS, { [16] = "item:3", [17] = "item:4", [5] = "item:12" },
    { [0] = { [1] = "item:1", [2] = "item:10", [3] = false, [4] = false, [5] = false } }, 40)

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

local function FindInBags(link)
    for bag, slots in pairs(env.bags) do
        for slot, held in pairs(slots) do
            if held == link then return bag, slot end
        end
    end
end
local function FirstFree()
    for slot = 1, 9 do
        if env.bags[0][slot] == false or env.bags[0][slot] == nil then return 0, slot end
    end
end
local equipped = {}
local function Equip(link, slot)
    local bag, bagSlot = FindInBags(link)
    if not bag then return end
    local loc = ITEMS[link].loc
    slot = tonumber(slot) or (loc == "INVTYPE_CHEST" and 5) or (loc == "INVTYPE_2HWEAPON" and 16)
        or (loc == "INVTYPE_WEAPON" and 16) or (loc == "INVTYPE_SHIELD" and 17)
    equipped[#equipped + 1] = link
    env.bags[bag][bagSlot] = env.worn[slot] or false
    env.worn[slot] = link
    if loc == "INVTYPE_2HWEAPON" and env.worn[17] then
        local freeBag, freeSlot = FirstFree()
        env.bags[freeBag][freeSlot] = env.worn[17]
        env.worn[17] = nil
    end
end
_G.C_Item.EquipItemByName = Equip

local SwitchGear, OffSpec, Wear, UpgradeChat = ns.SwitchGear, ns.OffSpec, ns.Wear, ns.UpgradeChat
ns.charDB.spec = "prot"
OffSpec:Set("ret")
Wear:SetAuto(true)
UpgradeChat:PLAYER_ENTERING_WORLD()

SwitchGear:Go("off")
suite.check("the Off Spec's gear is on", env.worn[5] == "item:10" and env.worn[16] == "item:1",
    tostring(env.worn[5]) .. " " .. tostring(env.worn[16]))
local state = SwitchGear:State()
suite.check("Switch Gear says so", state and state.on == "off")

-- A better Protection chest lands.
equipped = {}
local before = #env.chat
env.bags[0][4] = "item:13"
UpgradeChat:Scan()
suite.check("it is a Main Spec upgrade", (function()
    local ok, judged = pcall(ns.Compare.JudgeCarried, ns.Compare, "item:13")
    return ok and ns.Compare.WearableUpgrade(judged)
end)())
suite.check("it does not go on over the Off Spec's chest", env.worn[5] == "item:10" and #equipped == 0,
    tostring(env.worn[5]))
suite.check("it waits for a click with the usual line",
    env.ChatText():find("upgrade in your bags: item:13", 1, true) ~= nil, env.ChatText())

-- Back in the Main Spec's gear, it goes on by itself again.
SwitchGear:Go("main")
suite.check("the Main Spec's gear is back on", env.worn[5] == "item:12" or env.worn[5] == "item:13",
    tostring(env.worn[5]))
suite.check("then upgrades may go on by themselves again", Wear:CanAuto("item:13") == true)

suite.done()
