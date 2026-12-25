-- What login makes and throws away.
--
-- Every shipped quest, vendor and piece of gear is looked at once at login.
-- What must hold:
--   1. A zone's number is looked for once, however many quests name it, and
--      other data is never answered from an old look.
--   2. Asking whether a reward can be worn makes no tables.
--   3. Listing the gear to sort makes the list and no second table of IDs.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("loginwork")

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER", 3 end
env.InstallItems({ ["item:5"] = { loc = "INVTYPE_CHEST", class = 4, subclass = 2 } }, {}, {}, 20)
local QuestLearn, S = ns.QuestLearn, ns.Sources

--- KB made by `fn`, with nothing cleaned up meanwhile.
local function Made(fn)
    collectgarbage("collect")
    collectgarbage("stop")
    local before = collectgarbage("count")
    fn()
    local made = collectgarbage("count") - before
    collectgarbage("restart")
    return made
end

--------------------------------------------------------------------------------
-- 1. Zones
--------------------------------------------------------------------------------

S.ZONES = { [12] = "Elwynn Forest", [40] = "Westfall" }
local realPairs, walks = _G.pairs, 0
_G.pairs = function(list) if list == S.ZONES then walks = walks + 1 end return realPairs(list) end
for _ = 1, 50 do QuestLearn.ZoneID("Westfall") end
suite.check("fifty quests in one zone look for it once", walks == 1, walks)
_G.pairs = realPairs
suite.check("the number is right", QuestLearn.ZoneID("Westfall") == 40)
S.ZONES = { [7] = "Westfall", [40] = "Durotar" }
suite.check("other data is looked through again", QuestLearn.ZoneID("Westfall") == 7)
suite.check("a new zone is added past the last", QuestLearn.ZoneID("Duskwood") == 41 and S.ZONES[41] == "Duskwood")

--------------------------------------------------------------------------------
-- 2. Rewards
--------------------------------------------------------------------------------

local loc = "INVTYPE_BAG"
_G.C_Item.GetItemInfoInstant = function() return 1, "a", "b", loc, "icon", 1, 0 end
suite.check("a bag is not worn", QuestLearn.NotWorn(5) == true)
loc = "INVTYPE_CHEST"
suite.check("a chest piece is", QuestLearn.NotWorn(5) == false)
local made = Made(function() for _ = 1, 1000 do QuestLearn.NotWorn(5) end end)
suite.check("a thousand rewards asked about make nothing", made < 1, made)

--------------------------------------------------------------------------------
-- 3. The gear list
--------------------------------------------------------------------------------

-- Plate for a class that can't be this one: sorted from the data alone, so
-- only the list's own tables count.
local rows = {}
for id = 1, 4000 do rows[id * 7] = { 1, 1, 1, 0, 0 } end
S.ITEMS, S.FOREVER = rows, { [7] = rows[7] }
ns.Crafts.ITEMS = {}
local List = ns.GearList
ns.Finder.Player = function() return { class = "HUNTER", classBit = 4, raceBit = 1 } end
List:Forget()
List.making = nil
List.sorted = 0
ns.Worker.Run = function(_, build, finish) finish(build(function() end)) end
made = Made(function() List:Make() end)
suite.check("every piece is sorted once", List.sorted == 4000, List.sorted)
-- The answers (160 KB) and the list of IDs (64 KB).
suite.check("nothing is made but the answers and the list", made < 300, made)

suite.done()
