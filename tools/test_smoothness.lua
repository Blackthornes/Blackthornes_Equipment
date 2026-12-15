-- Smooth play: scans nobody waits on, item stats kept for the session, and
-- tooltip facts kept between sessions.
--
-- The owner and players still felt a stutter of a few seconds at a
-- level-up and when hovering gear (2026-12-04). A level-up, a hover over a
-- character sheet slot and the upgrade quest's own look each start a full
-- scan, which took a quarter of every frame until it ended. The first
-- scan of a session read about 1,400 tooltips, and every scan asked the
-- game for each item's stats again.
--
-- What must hold:
--   1. A scan started by a hover or a level-up is gentle: it works about
--      a third as long in each frame, and still finishes.
--   2. An open page asking for the same scan hurries it to the full share.
--   3. A link's stats are asked of the game once a session, until the
--      game loads the item again. A level gained reads again only gear
--      that grows with the level (an heirloom): the rest stays kept
--      (2026-12-15, a level-up read about 1,000 stats again).
--   4. What a tooltip said of an item is kept in the save: a new session
--      reads no tooltip for it.
--   5. Another build of the game, or a week gone by, starts the facts
--      afresh. A tooltip with a line that can't be read is never kept.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("smoothness")

local function Piece(loc, n)
    return { loc = loc, class = 4, subclass = 2, stats = { ITEM_MOD_AGILITY_SHORT = n }, bind = 0, minLevel = 1 }
end
local ITEMS = {
    ["item:800"] = Piece("INVTYPE_HEAD", 5),
    ["item:900"] = Piece("INVTYPE_CHEST", 10),
    ["item:901"] = Piece("INVTYPE_CHEST", 14),
    ["item:802"] = Piece("INVTYPE_HEAD", 3),
    ["item:803:0:0:0:0:0:0:0:20:5"] = Piece("INVTYPE_FEET", 4),
}
ITEMS["item:802"].quality = 7

local tips, statsAsked = 0, 0
local secret = false
local function Client()
    _G.UnitClass = function() return "Hunter", "HUNTER", 3 end
    _G.UnitFactionGroup = function() return "Alliance", "Alliance" end
    _G.UnitRace = function() return "Human", "Human", 1 end
    _G.UnitGUID = function() return "Player-1-00000001" end
    _G.GetRealZoneText = function() return "Elwynn Forest" end
    env.InstallItems(ITEMS, { [5] = "item:900" }, { [0] = { "item:901" } }, 20)
    local real = _G.C_Item.GetItemStats
    _G.C_Item.GetItemStats = function(link)
        statsAsked = statsAsked + 1
        return real(link)
    end
    local function Lines()
        tips = tips + 1
        return { lines = {
            { leftText = "Item" },
            { leftText = not secret and "Classes: Hunter, Mage" or nil },
            { leftText = "Equip: Increases damage done by Frost spells and effects by up to 10." },
        } }
    end
    _G.C_TooltipInfo = { GetHyperlink = Lines, GetItemByID = Lines }
end

local ns = env.Load()
Client()
local Worker, Finder, Items = ns.Worker, ns.Finder, ns.Items

--------------------------------------------------------------------------------
-- 1 and 2. The worker's gentle share
--------------------------------------------------------------------------------

local now = 0
_G.debugprofilestop = function() return now end
local frames = {}
_G.C_Timer.After = function(_, fn) frames[#frames + 1] = fn end
_G.InCombatLockdown = function() return false end
_G.GetFramerate = function() return 60 end

--- Run the frames waiting. Returns how many ran and the longest one's work.
local function RunFrames(most)
    local used, longest = 0, 0
    while #frames > 0 and used < (most or 5000) do
        local before = now
        table.remove(frames, 1)()
        used = used + 1
        if now - before > longest then longest = now - before end
    end
    return used, longest
end

local function Steps(count)
    return function(pause)
        for _ = 1, count do
            now = now + 0.25
            pause()
        end
        return true
    end
end

local done = false
Worker:Run(Steps(400), function() done = true end, false, true)
local gentleFrames, gentleLongest = RunFrames()
suite.check("a gentle job works 1.5 ms a frame at most", gentleLongest <= 1.5, gentleLongest)
suite.check("and still finishes", done)

done = false
Worker:Run(Steps(400), function() done = true end)
local fullFrames, fullLongest = RunFrames()
suite.check("a job a page waits on keeps the full 4 ms", fullLongest == 4 and done, fullLongest)
suite.check("the gentle one took more frames", gentleFrames > fullFrames * 2, gentleFrames .. " against " .. fullFrames)

_G.GetFramerate = function() return 144 end
suite.check("at 144 a second a gentle share is under a millisecond", (function()
    Worker:Run(Steps(8), function() end, false, true)
    local share = Worker.Share()
    RunFrames()
    return share < 1 and share >= 0.5
end)())
_G.GetFramerate = function() return 60 end

-- A gentle job and one a page waits on: both get the full share.
done = false
local job = Worker:Run(Steps(400), function() done = true end, false, true)
RunFrames(3)
Worker.Hurry(job)
local _, hurried = RunFrames()
suite.check("a hurried job takes the full share", hurried == 4 and done, hurried)

-- The scans themselves.
local shares = {}
local realShare = Worker.Share
Worker.Share = function()
    local share = realShare()
    shares[#shares + 1] = share
    return share
end

-- A hover over a character sheet slot (Finder:Latest) with no scan yet.
Finder:Latest()
suite.check("a hover starts a scan", Finder:Scanning())
RunFrames(1)
suite.check("a hover's scan is gentle", shares[#shares] <= 1.5, shares[#shares])
-- The Equipment window opens on a page that reads the same scan.
local got
Finder:ScanInBackground(function(scan) got = scan end)
shares = {}
RunFrames(1)
suite.check("a page asking for it hurries it", #shares == 0 or shares[#shares] == 4, shares[#shares])
RunFrames()
suite.check("and gets the scan", got ~= nil or not Finder:Scanning())

-- A level-up's card asks for a gentle scan too.
Finder:MarkStale()
shares = {}
Finder:ScanInBackground(function() end, true)
RunFrames(1)
suite.check("a scan asked for gently takes the small share", shares[1] and shares[1] <= 1.5, shares[1])
RunFrames()
Worker.Share = realShare

--------------------------------------------------------------------------------
-- 3. Stats kept for the session
--------------------------------------------------------------------------------

-- Only the item reader listens here: its two events are what this checks.
Items:OnEnable()
statsAsked = 0
local first = Items:Stats("item:901")
local again = Items:Stats("item:901")
suite.check("a link's stats are asked of the game once", statsAsked == 1 and first == again, statsAsked)

ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, "GET_ITEM_INFO_RECEIVED", 901, true)
Items:Stats("item:901")
suite.check("the game loading the item again reads them afresh", statsAsked == 2, statsAsked)
Items:Stats("item:800")
ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, "GET_ITEM_INFO_RECEIVED", 901, true)
statsAsked = 0
Items:Stats("item:800")
suite.check("another item's stay kept", statsAsked == 0, statsAsked)

Items:Stats("item:802")
Items:Stats("item:803:0:0:0:0:0:0:0:20:5")
local keptBefore = Items.StatsKept()
ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, "PLAYER_LEVEL_UP", 21)
RunFrames()
statsAsked = 0
Items:Stats("item:800")
suite.check("a level gained keeps gear that does not grow with it", statsAsked == 0, statsAsked)
Items:Stats("item:802")
suite.check("and reads an heirloom's afresh", statsAsked == 1, statsAsked)
suite.check("a link with the old level in it is let go", Items.StatsKept() == keptBefore - 1, Items.StatsKept() .. " of " .. keptBefore)
suite.check("Items.Scales tells them apart", Items.Scales("item:802") and not Items.Scales("item:800"))

statsAsked = 0
suite.check("an item the client does not know keeps nothing",
    Items:Stats("item:999") == nil and Items:Stats("item:999") == nil and statsAsked == 2, statsAsked)

--------------------------------------------------------------------------------
-- 4 and 5. Tooltip facts kept between sessions
--------------------------------------------------------------------------------

--- A new session with what the last one saved.
local function NewSession(saved, build)
    local loaded = env.Load()
    Client()
    _G.GetBuildInfo = function() return "1.60.1", build or "66000" end
    _G.GetLocale = function() return "enUS" end
    _G.BlackthornesEquipmentDB = saved
    loaded.LoadSavedVariables()
    return loaded
end

ns = NewSession(nil)
tips = 0
local classes = ns.Items:ClassesOnTooltip(901)
local schools = ns.Items:SchoolDamage("item:901")
suite.check("the first session reads the tooltips", tips == 2 and classes.hunter and schools.frostDamage == 10, tips)
local saved = ns.db
suite.check("and keeps what they said in the save",
    type(saved.itemFacts) == "table" and saved.itemFacts.classes[901] == "hunter,mage"
    and saved.itemFacts.schools[901].frostDamage == 10)

ns = NewSession(saved)
tips = 0
classes = ns.Items:ClassesOnTooltip(901)
schools = ns.Items:SchoolDamage("item:901")
suite.check("a new session reads no tooltip for them", tips == 0, tips)
suite.check("and gives the same answers", classes.hunter and classes.mage and not classes.rogue
    and schools.frostDamage == 10)
suite.check("it knows the school damage is read", ns.Items:SchoolDamageKnown("item:901"))

-- A roll's link has its own line: never answered from the plain item's.
tips = 0
ns.Items:SchoolDamage("item:901:0:0:0:0:0:1234")
suite.check("a rolled link is read from its own tooltip", tips == 1, tips)

-- Another build of the game.
ns = NewSession(saved, "66001")
tips = 0
ns.Items:ClassesOnTooltip(901)
suite.check("a new build reads the tooltip again", tips == 1, tips)
suite.check("and starts the facts afresh", ns.db.itemFacts.stamp:find("66001", 1, true) ~= nil
    and ns.db.itemFacts.schools[901] == nil)

-- A week gone by.
saved = ns.db
saved.itemFacts.at = saved.itemFacts.at - (ns.Items.FACTS_DAYS * 86400 + 60)
ns = NewSession(saved, "66001")
tips = 0
ns.Items:ClassesOnTooltip(901)
suite.check("facts over a week old are read again", tips == 1, tips)

-- A line that can't be read (an instance's secret value).
ns = NewSession(nil)
secret = true
ns.Items:ClassesOnTooltip(800)
ns.Items:SchoolDamage("item:800")
suite.check("a tooltip with a line that can't be read is not kept in the save",
    ns.db.itemFacts.classes[800] == nil and ns.db.itemFacts.schools[800] == nil)
secret = false

-- A client that won't name its build keeps nothing between sessions.
ns = NewSession(nil)
_G.GetBuildInfo = nil
ns.Items:ClassesOnTooltip(901)
suite.check("no build to go by keeps nothing in the save", ns.db.itemFacts == nil)

suite.done()
