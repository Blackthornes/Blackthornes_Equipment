-- Put On Upgrades and a fishing pole (bug pass, 2026-12-21).
--
-- With "Put On Upgrades:" on, a better weapon that landed in the bags while
-- a fishing pole was in hand went on over the pole. A weapon now waits for
-- a click while the pole is held; armor still goes on at once.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("polewaits")
local function Weapon(loc, subclass, agi)
    return { loc = loc, class = 2, subclass = subclass, bind = 0, stats = { ITEM_MOD_AGILITY_SHORT = agi } }
end
local sword, rod, axe = "item:500", "item:501", "item:504"
local ITEMS = { [sword] = Weapon("INVTYPE_2HWEAPON", 8, 10), [rod] = Weapon("INVTYPE_2HWEAPON", 20, 0), [axe] = Weapon("INVTYPE_2HWEAPON", 1, 30),
    ["item:506"] = { loc = "INVTYPE_CHEST", class = 4, subclass = 2, bind = 0, stats = { ITEM_MOD_AGILITY_SHORT = 5 } } }
local ns = env.Load()
_G.UnitClass = function() return "Warrior", "WARRIOR", 1 end
local bags = { [0] = { [1] = rod } }
env.InstallItems(ITEMS, { [16] = sword }, bags, 30)
local realInfo = _G.C_Item.GetItemInfo
_G.C_Item.GetItemInfo = function(link)
    if not ITEMS[link] then return nil end
    local v = { realInfo(link) } ; v[1] = "Item " .. link:match("%d+"); v[14] = 0
    return unpack(v, 1, 14)
end
_G.C_Container.GetContainerItemInfo = function(bag, slot)
    local link = env.bags[bag] and env.bags[bag][slot]
    if not link then return nil end
    return { stackCount = 1, isBound = true }
end
local equipped = {}
_G.C_Item.EquipItemByName = function(link, slot)
    equipped[#equipped + 1] = link
    for _, slots in pairs(env.bags) do for s, held in pairs(slots) do
        if held == link then
            local at = ITEMS[link].loc == "INVTYPE_CHEST" and 5 or 16
            slots[s] = env.worn[at]; env.worn[at] = link; return
        end
    end end
end
local Items, UpgradeChat, Wear = ns.Items, ns.UpgradeChat, ns.Wear
local frame = _G.BlackthornesEquipmentEventFrame
local fire = frame:GetScript("OnEvent")
fire(frame, "ADDON_LOADED", "Blackthornes_Equipment"); fire(frame, "PLAYER_LOGIN")
fire(frame, "PLAYER_EQUIPMENT_CHANGED", 16); fire(frame, "BAG_UPDATE_DELAYED")
UpgradeChat:OnEnable(); Wear:OnEnable(); UpgradeChat:PLAYER_ENTERING_WORLD()
ns.db.autoEquip = true
-- pole on: sword to the bag
env.worn[16] = rod; bags[0][1] = sword
fire(frame, "PLAYER_EQUIPMENT_CHANGED", 16); fire(frame, "BAG_UPDATE_DELAYED")
suite.check("the pole is in hand", Items:PoleInHand() == true and Items:WornNow(16) == rod)

-- A better axe lands in the bags while fishing.
bags[0][2] = axe
fire(frame, "BAG_UPDATE_DELAYED")
UpgradeChat:Scan()
suite.check("the axe is not put on over the pole", #equipped == 0, table.concat(equipped, ","))
suite.check("the pole stays in hand", env.worn[16] == rod, tostring(env.worn[16]))
suite.check("the axe is offered the usual way",
    env.ChatText():find("upgrade in your bags: " .. axe, 1, true) ~= nil, env.ChatText())
local can, why = Wear:CanAuto(axe)
suite.check("Put On Upgrades holds a weapon back for the pole", can == false and why == "pole", tostring(why))

-- Armor does not touch the pole, so it still goes on.
bags[0][3] = "item:506"
fire(frame, "BAG_UPDATE_DELAYED")
UpgradeChat:Scan()
suite.check("a chest piece still goes on while fishing", equipped[1] == "item:506", table.concat(equipped, ","))

-- The pole is put away: a weapon goes on again.
equipped = {}
env.worn[16] = sword
bags[0][1] = rod
fire(frame, "PLAYER_EQUIPMENT_CHANGED", 16)
fire(frame, "BAG_UPDATE_DELAYED")
suite.check("with the pole put away the axe may go on", Wear:CanAuto(axe) == true)

suite.done()
