-- Switch Gear with a shield (Equipment bug pass, 2026-11-28).
--
-- Main Spec wears a one-hander and a shield, the Off Spec a two-hander.
-- The two-hander pushes the shield into the bags, and the way back must
-- put the shield on again, not leave it there.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("switchgearshield")

local ARMOR, WEAPON = 4, 2
local SHIELD, PLATE = 6, 4
local SWORD1H, SWORD2H = 7, 8

local function Tank(n) return { ITEM_MOD_STAMINA_SHORT = n, ITEM_MOD_STRENGTH_SHORT = math.floor(n / 4) } end
local function Ret(n) return { ITEM_MOD_STRENGTH_SHORT = n } end

local ITEMS = {
    -- Worn: a tank one-hander, shield and chest.
    ["item:3"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = SWORD1H, stats = Tank(20) },
    ["item:4"] = { loc = "INVTYPE_SHIELD", class = ARMOR, subclass = SHIELD, stats = Tank(20) },
    ["item:12"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Tank(40) },
    -- In the bags: a Retribution two-hander and chest.
    ["item:1"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = SWORD2H, stats = Ret(60) },
    ["item:10"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Ret(40) },
}

local ns = env.Load()
_G.UnitClass = function() return "Paladin", "PALADIN", 2 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems(ITEMS, { [16] = "item:3", [17] = "item:4", [5] = "item:12" },
    { [0] = { [1] = "item:1", [2] = "item:10", [3] = false, [4] = false, [5] = false } }, 40)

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

-- The game's EquipItemByName: the piece and what was worn trade places; a
-- two-hander pushes the off hand into the first free bag slot.
local function FindInBags(link)
    for bag, slots in pairs(env.bags) do
        for slot, held in pairs(slots) do
            if held == link then return bag, slot end
        end
    end
end
local function FirstFree()
    for slot = 1, 5 do
        if env.bags[0][slot] == false or env.bags[0][slot] == nil then return 0, slot end
    end
end
_G.C_Item.EquipItemByName = function(link, slot)
    local bag, bagSlot = FindInBags(link)
    if not bag then return end
    env.bags[bag][bagSlot] = env.worn[slot] or false
    env.worn[slot] = link
    if ITEMS[link].loc == "INVTYPE_2HWEAPON" and env.worn[17] then
        local freeBag, freeSlot = FirstFree()
        env.bags[freeBag][freeSlot] = env.worn[17]
        env.worn[17] = nil
    end
end

local SwitchGear, OffSpec = ns.SwitchGear, ns.OffSpec
ns.charDB.spec = "prot"
OffSpec:Set("ret")

local function Worn() return tostring(env.worn[16]) .. "/" .. tostring(env.worn[17]) .. "/" .. tostring(env.worn[5]) end

local state = SwitchGear:State()
suite.check("the Main Spec's gear is on", state and state.on == "main" and state.go == "off")
SwitchGear:Go()
suite.check("the button puts the two-hander on", Worn() == "item:1/nil/item:10", Worn())
suite.check("the shield went to the bags", FindInBags("item:4") ~= nil)
local back = ns.charDB.swapBack
suite.check("the shield is noted for the way back", back and back[17] == "item:4",
    back and tostring(back[17]))
state = SwitchGear:State()
suite.check("now the Off Spec's gear is on", state and state.on == "off" and state.go == "main")

SwitchGear:Go()
suite.check("the way back puts the one-hander and the shield on", Worn() == "item:3/item:4/item:12", Worn())
suite.check("the note is let go", ns.charDB.swapBack == nil)
state = SwitchGear:State()
suite.check("and the Main Spec's gear is on again", state and state.on == "main" and state.go == "off")

suite.done()
