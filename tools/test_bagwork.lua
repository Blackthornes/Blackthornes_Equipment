-- What one bag event asks of the game, and what it leaves out.
--
-- One looted cloth read how many were in every bag slot twice, a table from
-- the game each time, and each part that listens made its own list of all
-- that is carried. What must hold:
--   1. With the changed bag named (BAG_UPDATE), only that bag's counts are
--      read again. With none named, or after a while, all are.
--   2. A change in a bag is never missed, whichever way it was told.
--   3. The chat line counts only what could be worn.
--   4. The carried gear is worked out once for one event, and the backup
--      weapons look past what no hand holds.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("bagwork")

local function Gear(loc, class, subclass)
    return { loc = loc, class = class, subclass = subclass, stats = { ITEM_MOD_AGILITY_SHORT = 5 }, bind = 0 }
end
local ITEMS = {
    ["item:900"] = Gear("INVTYPE_CHEST", 4, 2),
    ["item:901"] = Gear("INVTYPE_CHEST", 4, 2),
    ["item:700"] = Gear("INVTYPE_WEAPON", 2, 7),
    ["item:2318"] = { loc = "", class = 7, subclass = 6 },
    ["item:2319"] = { loc = "", class = 7, subclass = 6 },
}
local bags = {}
for bag = 0, 4 do
    bags[bag] = {}
    for slot = 1, 10 do bags[bag][slot] = "item:2318" end
end
bags[1][1], bags[2][1] = "item:901", "item:700"

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER", 3 end
_G.UnitGUID = function() return "Player-1-00000001" end
env.InstallItems(ITEMS, { [5] = "item:900" }, bags, 20)
local clock = 1000
_G.GetTime = function() return clock end

local counts, infoReads = {}, 0
_G.C_Container.GetContainerItemInfo = function(bag, slot)
    infoReads = infoReads + 1
    if not bags[bag][slot] then return nil end
    return { stackCount = counts[bag * 100 + slot] or 1 }
end

local Items, Finder = ns.Items, ns.Finder
Items:OnEnable()
local heard, listener = 0, {}
ns.RegisterEvent(listener, "BAG_UPDATE_DELAYED", function() heard = heard + 1 end)
local function Fire(event, ...) ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, event, ...) end
local function Bags(...)
    infoReads, heard = 0, 0
    for i = 1, select("#", ...) do Fire("BAG_UPDATE", (select(i, ...))) end
    Fire("BAG_UPDATE_DELAYED")
    return heard == 1
end

--------------------------------------------------------------------------------
-- 1 and 2. The bags that changed
--------------------------------------------------------------------------------

suite.check("the first look reads every bag", Bags() and infoReads == 50, infoReads)
counts[303] = 5
suite.check("a stack growing in a named bag is a change", Bags(3))
suite.check("and only that bag was read", infoReads == 10, infoReads)
suite.check("a named bag with nothing new is no change", not Bags(3) and infoReads == 10, infoReads)
bags[0][2], bags[4][2] = "item:2319", "item:2319"
suite.check("two bags named, both read", Bags(0, 4) and infoReads == 20, infoReads)
counts[101] = 2
suite.check("no bag named: all are read and the change is seen", Bags() and infoReads == 50, infoReads)
suite.check("a bank bag alone names none", not Bags(7) and infoReads == 50, infoReads)
suite.check("a bag that can't be read names all", not Bags({}) and infoReads == 50, infoReads)
bags[2][11] = "item:2318"
suite.check("a bigger bag is read though another was named", Bags(0) and infoReads == 21, infoReads)
counts[402] = 9
clock = clock + Items.ALL_BAGS_EVERY
suite.check("after a while all are read whatever was named", Bags(0) and infoReads == 51, infoReads)

--------------------------------------------------------------------------------
-- 3. The chat line's counts
--------------------------------------------------------------------------------

infoReads = 0
local seen, readable = ns.UpgradeChat:Counts()
suite.check("gear is counted", seen["item:901"] == 2 and seen["item:700"] == 1)
suite.check("cloth is not", seen["item:2318"] == nil and seen["item:2319"] == nil)
suite.check("so only the gear's slots are asked how many", readable and infoReads == 2, infoReads)
bags[3][4] = "item:5555"
suite.check("an item the client can't name yet is counted", ns.UpgradeChat:Counts()["item:5555"] == 1)
bags[3][4] = "item:2318"

--------------------------------------------------------------------------------
-- 4. What is carried, once
--------------------------------------------------------------------------------

ns.Sources.ITEMS = { [901] = { 1, 1, 0, 0, 0 } }
local realInBag, asked = Items.InBag, 0
Items.InBag = function(...) asked = asked + 1 return realInBag(...) end
Items.Scoped(function()
    for _, who in ipairs({ "one", "two", "three" }) do Finder:CarriedMoved(who) end
end)
suite.check("three pages asking walk the bags once", asked == 51, asked)
suite.check("the gear is what is remembered", Finder.carriedSeen.three:find("901", 1, true) ~= nil)
Items.InBag = realInBag

local owned = ns.BackupWeapons:Owned()
suite.check("the backup weapons see only the weapon", #owned == 1 and owned[1].link == "item:700", #owned)

--------------------------------------------------------------------------------
-- A link without its level and spec
--------------------------------------------------------------------------------

suite.check("the level and spec are taken out",
    Items.SteadyKey("|Hitem:12:1:2:3:4:5:6:7:45:253:9:8|h[A]|h") == "item:12:1:2:3:4:5:6:7:::9:8",
    Items.SteadyKey("|Hitem:12:1:2:3:4:5:6:7:45:253:9:8|h[A]|h"))
suite.check("a link that ends at the level", Items.SteadyKey("item:12:1:2:3:4:5:6:7:45") == "item:12:1:2:3:4:5:6:7:")
suite.check("a short link stays as it is", Items.SteadyKey("item:12:0:0") == "item:12:0:0")

--------------------------------------------------------------------------------
-- What the game says about a slot is asked once in one piece of work
--------------------------------------------------------------------------------

infoReads = 0
Items.Scoped(function()
    Items:SlotQuality(1, 1, "item:901")
    Items:SlotBound(1, 1)
    Items:SlotCount(1, 1)
    suite.check("a slot's quality, binding and count are one read", infoReads == 1, infoReads)
    Items.Forget()
    Items:SlotCount(1, 1)
    suite.check("read again once gear was moved", infoReads == 2, infoReads)
end)
counts[101] = 4
suite.check("and nothing is kept past the work", Items:SlotCount(1, 1) == 4)

suite.done()
