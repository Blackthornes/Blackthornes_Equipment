-- Asks held while a quest or gossip window is open must wait, not be lost
-- (bug hunt, 2026-12-15). A batch of answers that settled while the player
-- talked to an innkeeper emptied the Find Upgrades ask queue without asking,
-- and a scan made while talking queued nothing. Nothing asked again once the
-- window closed, so the list stayed short until gear or level changed.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("talkresume")

local function Piece(n) return { loc = "INVTYPE_CHEST", class = 4, subclass = 2, stats = { ITEM_MOD_AGILITY_SHORT = n }, bind = 0 } end
local ITEMS = { ["item:900"] = Piece(10) }
local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER", 3 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems(ITEMS, { [5] = "item:900" }, { [0] = {} }, 20)
local S = ns.Sources
ns.RollData.ITEMS, ns.Crafts.ITEMS = {}, {}
S.ZONES = { [12] = "Elwynn Forest" }
S.NPCS = { [1] = { "Corina Steele", 12, 41.5, 65.9, "A" } }
S.QUESTS, S.DUNGEONS, S.BOSSES, S.FOREVER = {}, {}, {}, {}
S.ITEMS = {}
-- Sixty vendor chests the client has not loaded yet.
local have, asks = { [900] = true }, 0
for id = 1001, 1060 do
    ITEMS["item:" .. id] = Piece(20)
    S.ITEMS[id] = { 15, 15, 0, 0, 100, v = { 1, 0 } }
end
local info, stats = _G.C_Item.GetItemInfo, _G.C_Item.GetItemStats
local function Id(link) return tonumber(tostring(link):match("item:(%d+)") or link) end
_G.C_Item.GetItemInfo = function(link) if have[Id(link)] then return info(type(link) == "number" and "item:" .. link or link) end end
_G.C_Item.GetItemStats = function(link) if have[Id(link)] then return stats(link) end end
_G.C_Item.IsItemDataCachedByID = function(id) return have[id] == true end
_G.C_Item.RequestLoadItemDataByID = function() asks = asks + 1 end
local timers = {}
_G.C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
local function RunTimers()
    local ran = 0
    while #timers > 0 and ran < 50 do ran = ran + 1; table.remove(timers, 1)() end
end
for _, module in ipairs(ns.moduleOrder) do if module.OnEnable then pcall(module.OnEnable, module) end end
timers = {}
local function Fire(event, ...) ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, event, ...) end
local Finder = ns.Finder
Finder.keepAsking = function() return true end   -- Find Upgrades is open

local talking = false
_G.GossipFrame = { IsShown = function() return talking end }

local function Reset()
    asks, timers = 0, {}
    Finder.asked, Finder.tries, Finder.pending, Finder.askedAt, Finder.queue = {}, {}, {}, {}, nil
    Finder.talkHeld, Finder.waits, Finder.answers = nil, nil, nil
end

-- 1. A batch settles while the player talks: the queue stays.
Reset()
local queue = {}
for id = 5000, 5200 do queue[#queue + 1] = id end
Finder.queue = queue
Finder.followUp = false
talking = true
local _, done = Finder:AnswersSettled()
suite.check("nothing is asked while a gossip window is open", asks == 0, asks)
suite.check("the ask queue is kept", #Finder.queue == 201, #Finder.queue)
suite.check("the batch is not called done", done == false, tostring(done))
talking = false
Fire("GOSSIP_CLOSED")
RunTimers()
suite.check("asks go out once the window closes", asks > 0, asks)
suite.check("a batch at a time", #Finder.queue < 201, #Finder.queue)

-- 2. A scan made while talking queues what it could not ask.
Reset()
talking = true
Finder:MarkStale()
local found = Finder:Scan()
suite.check("the scan waits on the chests", (found.waiting or 0) > 0, found.waiting)
suite.check("the scan asks nothing while talking", asks == 0, asks)
suite.check("and queues them for later", #(Finder.queue or {}) > 0, #(Finder.queue or {}))
-- The quest window shuts; the event comes before the game hides it.
Fire("QUEST_FINISHED")
suite.check("nothing while the window still shows", asks == 0, asks)
talking = false
RunTimers()
suite.check("the scan's items are asked once it closes", asks > 0, asks)
suite.check("the scan is out of date", Finder.stale == true)

-- 3. A window closing with nothing held changes nothing.
Reset()
Finder.stale = false
Fire("GOSSIP_CLOSED")
RunTimers()
suite.check("no asks when nothing was held", asks == 0, asks)
suite.check("and no new scan", Finder.stale == false)

_G.GossipFrame = nil
suite.done()
