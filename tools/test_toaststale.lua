-- A banner that waited in line is judged again before it shows (bug pass,
-- 2026-12-19). Two upgrades in one loot: the first banner shows and the
-- second waits. The player put the second on by hand meanwhile, yet when
-- the first closed, the second still showed its "+100%" for a piece that
-- was already worn.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("toaststale")

local function Gear(loc, agility)
    return { loc = loc, class = 4, subclass = 2, bind = 0, stats = { ITEM_MOD_AGILITY_SHORT = agility } }
end
local ITEMS = {
    ["item:1"] = Gear("INVTYPE_CHEST", 10), ["item:2"] = Gear("INVTYPE_LEGS", 10),
    ["item:11"] = Gear("INVTYPE_CHEST", 20), ["item:12"] = Gear("INVTYPE_LEGS", 20),
    ["item:13"] = Gear("INVTYPE_LEGS", 30),
}

local ns = env.Load()
_G.GetTime = function() return 100 end
_G.UnitClass = function() return "HUNTER", "HUNTER" end
env.InstallItems(ITEMS, { [5] = "item:1", [7] = "item:2" }, { [0] = { [1] = "item:500" } })

local UpgradeChat, Toast = ns.UpgradeChat, ns.Toast
UpgradeChat:OnEnable()
UpgradeChat:PLAYER_ENTERING_WORLD()
UpgradeChat.settling = false
UpgradeChat:Scan()
UpgradeChat:Scan()

-- One loot: a chest and legs, both upgrades.
env.bags[0][2] = "item:11"
env.bags[0][3] = "item:12"
UpgradeChat:Scan()
suite.check("one banner shows, one waits", Toast.frame:IsShown() and #(Toast.queue or {}) == 1)
local first = Toast.link
local second = first == "item:11" and "item:12" or "item:11"

-- The player puts the waiting piece on by hand.
if second == "item:11" then
    env.worn[5], env.bags[0][2] = "item:11", "item:1"
else
    env.worn[7], env.bags[0][3] = "item:12", "item:2"
end
UpgradeChat:PLAYER_EQUIPMENT_CHANGED()
UpgradeChat:Scan()

Toast:Dismiss()
suite.check("the worn piece's banner does not show", not Toast.frame:IsShown(), Toast.link)

-- Still in the bags but beaten meanwhile: left out too.
env.worn[5], env.worn[7] = "item:1", "item:2"
env.bags[0] = { [1] = "item:500", [2] = "item:12" }
Toast.queue = {}
Toast:Show({ title = "x", link = "item:500", text = "x" })
Toast:Show({ title = "Upgrade", link = "item:12", wear = true, gain = true, text = "x" })
env.worn[7] = "item:13"
Toast:Dismiss()
suite.check("a beaten piece's banner does not show", not Toast.frame:IsShown(), Toast.link)

-- A waiting banner still good shows as before.
env.worn[7] = "item:2"
Toast:Show({ title = "x", link = "item:500", text = "x" })
Toast:Show({ title = "Upgrade", link = "item:12", wear = true, gain = true, text = "x" })
Toast:Dismiss()
suite.check("a waiting upgrade still shows", Toast.frame:IsShown() and Toast.link == "item:12", Toast.link)

-- A tracked hunt's banner (no gain line) may be gear for a later level:
-- only leaving the bags makes it out of date.
Toast:Dismiss()
env.worn[7] = "item:13"
Toast:Show({ title = "x", link = "item:500", text = "x" })
Toast:Show({ title = "Tracked", link = "item:12", wear = true, text = "Put it on to finish the hunt." })
Toast:Dismiss()
suite.check("a tracked hunt's banner still shows", Toast.frame:IsShown() and Toast.link == "item:12", Toast.link)

suite.done()
