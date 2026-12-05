-- One read for one piece of work (Data/Items.lua, Items.Scoped).
--
-- Players said the game still stuttered with Equipment on. One bag change
-- had six parts of the addon each walk every bag slot, and the upgrade
-- quest's look read all the worn gear once for every tab.
--
-- What must hold:
--   1. One bag event reads each bag slot from the game once, however many
--      parts of the addon listen for it.
--   2. One look by the upgrade quest reads each worn slot once.
--   3. Nothing is kept past the piece of work: the next read sees the game
--      as it is now.
--   4. Gear the addon moves itself is read again at once (Items.Forget).

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("sharedreads")

local function Piece(loc, n)
    return { loc = loc, class = 4, subclass = 2, stats = { ITEM_MOD_AGILITY_SHORT = n }, bind = 0 }
end
local ITEMS = {
    ["item:800"] = Piece("INVTYPE_HEAD", 5),
    ["item:900"] = Piece("INVTYPE_CHEST", 10),
    ["item:901"] = Piece("INVTYPE_CHEST", 14),
    ["item:1101"] = Piece("INVTYPE_HEAD", 8),
    ["item:2318"] = { loc = "", class = 7, subclass = 6 },
    ["item:2319"] = { loc = "", class = 7, subclass = 6 },
}
local bag = { "item:901" }
for slot = 2, 16 do bag[slot] = "item:2318" end

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER", 3 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
_G.UnitGUID = function() return "Player-1-00000001" end
_G.GetRealZoneText = function() return "Elwynn Forest" end
_G.C_QuestLog = {
    IsQuestFlaggedCompleted = function() return false end,
    IsOnQuest = function() return false end,
    ReadyForTurnIn = function() return false end,
}
env.InstallItems(ITEMS, { [1] = "item:800", [5] = "item:900" }, { [0] = bag }, 20)

local S = ns.Sources
ns.Crafts.ITEMS = {}
ns.RollData.ITEMS = {}
S.ZONES = { [12] = "Elwynn Forest" }
S.NPCS = { [1] = { "Corina Steele", 12, 41.5, 65.9, "A" } }
S.QUESTS, S.DUNGEONS, S.BOSSES, S.FOREVER = {}, {}, {}, {}
S.ITEMS = { [1101] = { 15, 15, 0, 0, 100, v = { 1, 0 } } }

local bagReads, wornReads, statReads = 0, 0, 0
local realBag, realWorn, realStats = _G.C_Container.GetContainerItemLink, _G.GetInventoryItemLink, _G.C_Item.GetItemStats
_G.C_Container.GetContainerItemLink = function(...) bagReads = bagReads + 1 return realBag(...) end
_G.GetInventoryItemLink = function(...) wornReads = wornReads + 1 return realWorn(...) end
_G.C_Item.GetItemStats = function(...) statReads = statReads + 1 return realStats(...) end

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
-- Enabling lays Forever's own gear into the data; this suite keeps to its helm.
S.ITEMS = { [1101] = { 15, 15, 0, 0, 100, v = { 1, 0 } } }
S.FOREVER = {}
ns.Crafts.ITEMS = {}
local Items, Finder, Quest = ns.Items, ns.Finder, ns.UpgradeQuest
local function Fire(event, ...) ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, event, ...) end

--------------------------------------------------------------------------------
-- 1. A bag event reads each slot once
--------------------------------------------------------------------------------

-- Timers wait, so only the event's own handlers run here.
local later = {}
local realAfter = _G.C_Timer.After
_G.C_Timer.After = function(_, fn) later[#later + 1] = fn end
local function RunLater()
    local run = later
    later = {}
    for _, fn in ipairs(run) do fn() end
end

Fire("BAG_UPDATE_DELAYED")
RunLater()
env.bags[0][17] = "item:2319"
bagReads = 0
Fire("BAG_UPDATE_DELAYED")
suite.check("a bag event reads each of the 17 slots once", bagReads == 17, bagReads)
suite.check("several parts of the addon heard it", #later >= 2, #later)
suite.check("nothing is shared once the event is over", not Items.Sharing())


--------------------------------------------------------------------------------
-- 2. The upgrade quest's look reads each worn slot once
--------------------------------------------------------------------------------

-- Timers run at once again, as in the other suites.
_G.C_Timer.After = realAfter
later = {}
ns.HandleSlash("quest")
suite.check("the upgrade quest picked the vendor's helm", Quest:Current() and Quest:Current().itemID == 1101,
    Quest:Current() and Quest:Current().itemID)
wornReads, statReads, bagReads = 0, 0, 0
Quest:Update()
suite.check("one look reads each worn slot once", wornReads <= 19, wornReads)
suite.check("and each bag slot once", bagReads <= 17, bagReads)

--------------------------------------------------------------------------------
-- 3. Nothing is kept past the piece of work
--------------------------------------------------------------------------------

suite.check("a read outside sees the helm worn", Items:WornNow(1) == "item:800")
env.worn[1] = "item:1101"
suite.check("and the new helm the moment it is on", Items:WornNow(1) == "item:1101")
env.worn[1] = "item:800"

local inside, after
Items.Scoped(function()
    inside = Items:InBag(0, 1)
    env.bags[0][1] = "item:2318"
    after = Items:InBag(0, 1)
end)
suite.check("inside one piece of work a slot is read once", inside == "item:901" and after == "item:901", after)
suite.check("and afterwards the game is asked again", Items:InBag(0, 1) == "item:2318", Items:InBag(0, 1))
env.bags[0][1] = "item:901"

local ok = pcall(Items.Scoped, function() error("boom") end)
suite.check("an error ends the sharing too", not ok and not Items.Sharing())

--------------------------------------------------------------------------------
-- 4. Gear the addon moves is read again at once
--------------------------------------------------------------------------------

local seen
Items.Scoped(function()
    Items:WornNow(1)
    env.worn[1] = "item:1101"
    Items.Forget()
    seen = Items:WornNow(1)
end)
suite.check("Items.Forget reads the worn gear again", seen == "item:1101", seen)
env.worn[1] = "item:800"

-- The worn gear's key follows what stands in for it (the Off Spec's
-- outfit), so a look for the other spec inside the same work is its own.
local main, off
Items.Scoped(function()
    main = Finder:WornState()
    Items.wornAs = { [1] = "item:1101" }
    off = Finder:WornState()
    Items.wornAs = nil
end)
suite.check("the worn key is read again for the Off Spec's outfit", main ~= off and off:find("item:1101", 1, true) ~= nil, off)

suite.done()
