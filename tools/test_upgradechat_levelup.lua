-- A level-up or a spec change is no new loot (bug pass, 2026-12-19).
--
-- The game writes the character's level and spec into every item link, so
-- after a ding every piece carried has a new link. The bag scan kept its
-- counts by link, so each piece looked newly looted: a piece that only
-- became wearable at the new level was announced as "upgrade in your bags"
-- with a banner, and with Put on upgrades on it was put on by itself. Only
-- loot is announced; a piece that became an upgrade later is not.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("upgradechat_levelup")

local function Chest(agility, minLevel)
    return { loc = "INVTYPE_CHEST", class = 4, subclass = 2, minLevel = minLevel, bind = 0,
        stats = { ITEM_MOD_AGILITY_SHORT = agility } }
end
-- Links as the game writes them: the 9th number after the ID is the
-- character's level, the 10th the spec.
local function Link(id, level, spec)
    return ("item:%d::::::::%d:%d"):format(id, level, spec or 253)
end
local ITEMS = {}
for _, level in ipairs({ 29, 30 }) do
    for _, spec in ipairs({ 253, 254 }) do
        ITEMS[Link(1, level, spec)] = Chest(10)       -- worn
        ITEMS[Link(7, level, spec)] = Chest(40, 30)   -- carried, wearable from 30
        ITEMS[Link(8, level, spec)] = Chest(60)       -- looted after the ding
    end
end

local ns = env.Load()
_G.UnitClass = function() return "HUNTER", "HUNTER" end
local level = 29
env.InstallItems(ITEMS, { [5] = Link(1, 29) }, { [0] = { [1] = Link(7, 29) } }, 29)
_G.UnitLevel = function() return level end
local equipped = 0
_G.C_Item.EquipItemByName = function() equipped = equipped + 1 end
_G.EquipItemByName = _G.C_Item.EquipItemByName
_G.InCombatLockdown = function() return false end

local UpgradeChat = ns.UpgradeChat
UpgradeChat:OnEnable()
UpgradeChat:PLAYER_ENTERING_WORLD()
UpgradeChat.settling = false
UpgradeChat:Scan()
UpgradeChat:Scan()
suite.check("level 29: nothing said", #env.chat == 0, env.chat[1])

-- Ding: every link changes.
level = 30
env.worn[5] = Link(1, 30)
env.bags[0][1] = Link(7, 30)
UpgradeChat:PLAYER_EQUIPMENT_CHANGED()
UpgradeChat:Scan()
suite.check("a ding is not loot: nothing said", #env.chat == 0, env.chat[1])
suite.check("and no banner", not (ns.Toast.frame and ns.Toast.frame:IsShown()))

-- A spec change rewrites the links too.
env.worn[5] = Link(1, 30, 254)
env.bags[0][1] = Link(7, 30, 254)
UpgradeChat:PLAYER_EQUIPMENT_CHANGED()
UpgradeChat:Scan()
suite.check("a spec change is not loot either", #env.chat == 0, env.chat[1])

-- Real loot after the ding is still announced.
env.bags[0][2] = Link(8, 30, 254)
UpgradeChat:Scan()
suite.check("loot after the ding is still said", #env.chat == 1 and env.chat[1]:find("item:8", 1, true) ~= nil,
    env.chat[1])

-- With Put on upgrades on, a ding puts nothing on.
local ns2 = env.Load()
level = 29
env.InstallItems(ITEMS, { [5] = Link(1, 29) }, { [0] = { [1] = Link(7, 29) } }, 29)
_G.C_Item.EquipItemByName = function() equipped = equipped + 1 end
_G.EquipItemByName = _G.C_Item.EquipItemByName
ns2.db.autoEquip = true
equipped = 0
local Chat2 = ns2.UpgradeChat
Chat2:OnEnable()
Chat2:PLAYER_ENTERING_WORLD()
Chat2.settling = false
Chat2:Scan()
Chat2:Scan()
level = 30
env.worn[5] = Link(1, 30)
env.bags[0][1] = Link(7, 30)
Chat2:PLAYER_EQUIPMENT_CHANGED()
Chat2:Scan()
suite.check("Put on upgrades puts nothing on at a ding", equipped == 0 and not (ns2.Wear.queue and #ns2.Wear.queue > 0),
    equipped)

suite.done()
