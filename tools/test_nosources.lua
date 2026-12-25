-- Gear with nowhere to get it is worked out once (Logic/Finder.lua,
-- Finder:NoSources), and a scan's walk of the item table rests on the way.
--
-- Players said the game still stuttered with Equipment on. About two items
-- in three a scan looks at have no vendor, quest, dungeon, craft or auction
-- open to the character. No verdict is kept for them, so every scan (each
-- gear swap, each item answer) worked out their places again.
--
-- What must hold:
--   1. A second scan works out places only for gear that has some.
--   2. It lists the same upgrades as a scan made from nothing.
--   3. Gear shows as soon as a place opens: a quest learned in game, a
--      vendor learned, a quest filter changed, a giver's quests forgotten,
--      a level, a quest that can be done again, a listing on the auction
--      house.
--   4. A sliced scan rests while it walks the item table.
--   5. The places found for gear are kept between scans too (a scan made
--      about 13 MB of garbage, most of it working out places again,
--      2026-12-15), and still follow a vendor's price and spot seen in
--      game, a quest picked up that a drop needs, and the zone.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("nosources")

local function Piece(loc, n)
    return { loc = loc, class = 4, subclass = 2, stats = { ITEM_MOD_AGILITY_SHORT = n }, bind = 0 }
end
local ITEMS = {
    ["item:800"] = Piece("INVTYPE_HEAD", 5),      -- worn
    ["item:801"] = Piece("INVTYPE_HEAD", 6),      -- in the bags, put on later
    ["item:900"] = Piece("INVTYPE_CHEST", 10),    -- worn
    ["item:1001"] = Piece("INVTYPE_CHEST", 15),   -- sold by a vendor
    ["item:1101"] = Piece("INVTYPE_HEAD", 8),     -- the Horde's vendor only
    ["item:1102"] = Piece("INVTYPE_HEAD", 9),     -- a quest for the Horde only
    ["item:1103"] = Piece("INVTYPE_HEAD", 10),    -- a group quest
    ["item:1104"] = Piece("INVTYPE_HEAD", 11),    -- a quest already done
    ["item:1105"] = Piece("INVTYPE_HEAD", 12),    -- a quest its giver did not offer
    ["item:1106"] = Piece("INVTYPE_HEAD", 13),    -- a dungeon from level 30
    ["item:1107"] = Piece("INVTYPE_HEAD", 14),    -- nothing at all
    ["item:1108"] = Piece("INVTYPE_HEAD", 15),    -- nothing, until it is on the auction house
}

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER", 3 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
_G.GetRealZoneText = function() return "Elwynn Forest" end
local level = 20
env.InstallItems(ITEMS, { [1] = "item:800", [5] = "item:900" }, { [0] = { "item:801" } }, level)
_G.UnitLevel = function() return level end
local done = { [14] = true }
_G.C_QuestLog = {
    IsQuestFlaggedCompleted = function(questID) return done[questID] == true end,
    IsOnQuest = function() return false end,
}

local HUMAN = 1   -- the race bit the data uses for a human
local S = ns.Sources
ns.Crafts.ITEMS = {}
ns.RollData.ITEMS = {}
S.ZONES = { [12] = "Elwynn Forest" }
S.NPCS = {
    [1] = { "Corina Steele", 12, 41.5, 65.9, "A" },
    [2] = { "Grimtak", 12, 10, 10, "H" },
}
-- { title, min level, level, races, classes, giver, zone, x, y, after, needs }
S.QUESTS = {
    [12] = { "For the Horde", 15, 18, 0, 0, "Grimtak", 12, 10, 10, "" },
    [13] = { "The Big Wolf", 15, 18, 0, 0, "Marshal Dughan", 12, 42, 65, "", "group" },
    [14] = { "Done Before", 15, 18, 0, 0, "Marshal Dughan", 12, 42, 65, "" },
    [15] = { "Not Offered", 15, 18, 0, 0, "Marshal Dughan", 12, 42, 65, "" },
}
S.DUNGEONS = { [1] = { "The Deadmines", 30, 40, "Westfall", "", false } }
S.BOSSES = { [1] = { "Edwin VanCleef", 1 } }
S.FOREVER = {}
S.ITEMS = {
    [1001] = { 15, 15, 0, 0, 100, v = { 1, 0 } },
    [1101] = { 15, 15, 0, 0, 100, v = { 2, 0 } },
    [1102] = { 15, 15, 0, 0, 0, q = { 12 } },
    [1103] = { 15, 15, 0, 0, 0, q = { 13 } },
    [1104] = { 15, 15, 0, 0, 0, q = { 14 } },
    [1105] = { 15, 15, 0, 0, 0, q = { 15 } },
    [1106] = { 15, 15, 0, 0, 0, d = { 1, 20 } },
    [1107] = { 15, 15, 0, 0, 0 },
    [1108] = { 15, 15, 0, 0, 0 },
}
-- The Horde's quest is kept to orcs by its races, as the data does.
S.QUESTS[12][4] = 2

local Finder = ns.Finder
ns.db.soloQuestsOnly = true
ns.charDB.questsNotOffered = { [15] = level }
-- Does the fake data read as meant? Only the vendor's chest has a place.
local function Places(itemID)
    return #Finder:SourcesFor(itemID, Finder:Player())
end

local worked = {}
local realSources = Finder.SourcesFor
Finder.SourcesFor = function(self, itemID, ...)
    worked[#worked + 1] = itemID
    return realSources(self, itemID, ...)
end
local function Scan()
    worked = {}
    return Finder:Scan()
end
local function Listed(found, itemID)
    for slot = 1, 19 do
        for _, pick in ipairs(found.all[slot] or {}) do
            if pick.itemID == itemID then return true end
        end
    end
    return false
end
local function Picture(found)
    local ids = {}
    for slot = 1, 19 do
        for _, pick in ipairs(found.all[slot] or {}) do
            ids[#ids + 1] = slot .. ":" .. pick.itemID .. ":" .. #pick.sources
        end
    end
    table.sort(ids)
    return table.concat(ids, " ")
end

--------------------------------------------------------------------------------
-- 1 and 2. A second scan works out places only for gear that has some
--------------------------------------------------------------------------------

local found = Scan()
suite.check("the first scan lists the vendor's chest only", Picture(found) == "5:1001:1", Picture(found))
suite.check("and worked out a place for all nine", #worked == 9, #worked)

-- A gear swap: every scan is made again.
env.worn[1], env.bags[0][1] = "item:801", "item:800"
Finder:MarkStale()
found = Scan()
suite.check("the next scan works out places for the chest and the done quest's helm only",
    #worked == 2, table.concat(worked, ","))
local kept = Picture(found)
Finder.noSources = nil
suite.check("and lists what a scan from nothing lists", Picture(Scan()) == kept, kept)
suite.check("which worked them all out again", #worked == 9, #worked)

--------------------------------------------------------------------------------
-- 3. Gear shows as soon as a place opens
--------------------------------------------------------------------------------

Scan()
suite.check("nothing new: still two", #worked == 2, #worked)

-- A quest that can be done again.
done[14] = nil
suite.check("a quest that can be done again lists its helm", Listed(Scan(), 1104))
done[14] = true

-- The quest filter.
Finder:SetSoloOnly(false)
suite.check("Solo Quests Only off lists the group quest's helm", Listed(Scan(), 1103))
Finder:SetSoloOnly(true)
suite.check("and on again takes it off", not Listed(Scan(), 1103))

-- A hand-in forgets what givers did not offer.
suite.check("the quest not offered has no helm yet", not Listed(Scan(), 1105))
Finder:OnQuestTurnedIn("QUEST_TURNED_IN", 999)
suite.check("a hand-in asks the giver again, and its helm is listed", Listed(Scan(), 1105))
Finder:NoteNotOffered(15)
suite.check("not offered again takes it off", not Listed(Scan(), 1105))

-- A vendor learned in game.
suite.check("the Horde vendor's helm is not listed", not Listed(Scan(), 1101))
ns.NPCSpots:LayVendor(77, { name = "Brog", zone = "Elwynn Forest", x = 50, y = 50, side = "A",
    items = { [1101] = { 100, 15, 15 } } })
suite.check("a vendor learned in game lists it", Listed(Scan(), 1101))

-- A quest learned in game.
suite.check("the helm with nothing is not listed", not Listed(Scan(), 1107))
ns.QuestLearn:Lay(500, { title = "A New Quest", level = 18, min = 15, giver = "Marshal Dughan",
    zone = "Elwynn Forest", x = 42, y = 65, rewards = { { 1107, 15, 15 } } })
suite.check("a quest learned in game lists it", Listed(Scan(), 1107))

-- A level.
suite.check("the dungeon's helm waits for level 30", not Listed(Scan(), 1106))
level = 30
S.ITEMS[1106][2], S.ITEMS[1108][2] = 30, 30
Finder:MarkStale()
suite.check("at level 30 it is listed", Listed(Scan(), 1106))

-- The auction house.
suite.check("the last helm has nowhere", not Listed(Scan(), 1108))
_G.BlackthornesTS = { Prices = {
    OnSale = function() return { [1108] = { price = 5000, count = 1, seen = 1 } }, 1000 end,
    WatchScans = function() end,
} }
ns.AuctionGear.list, ns.AuctionGear.ids = nil, nil
Finder:MarkStale()
suite.check("on the auction house it is listed", Listed(Scan(), 1108))
_G.BlackthornesTS = nil
ns.AuctionGear.list, ns.AuctionGear.ids = nil, nil

--------------------------------------------------------------------------------
-- 5. Places kept between scans
--------------------------------------------------------------------------------

Finder.SourcesFor = realSources
local player = Finder:Player()
local first = Finder:SourcesFor(1001, player)
suite.check("a second ask with nothing changed hands back the kept places",
    Finder:SourcesFor(1001, Finder:Player()) == first)

ns.db.vendorPrices = { [1001] = 555 }
local priced = Finder:SourcesFor(1001, Finder:Player())[1]
suite.check("a vendor price seen in game shows at once", priced.price == 555 and priced.priceSeen, priced.price)
ns.db.vendorPrices = nil
priced = Finder:SourcesFor(1001, Finder:Player())[1]
suite.check("and without it the data's price is back", priced.price == 100 and not priced.priceSeen, priced.price)

ns.db.npcSpots = { [1] = { "Corina Steele", "Westfall", 50.5, 40.5 } }
local spot = Finder:SourcesFor(1001, Finder:Player())[1]
suite.check("a vendor seen standing elsewhere shows at once", spot.zone == "Westfall" and spot.x == 50.5, spot.zone)
ns.db.npcSpots = nil
spot = Finder:SourcesFor(1001, Finder:Player())[1]
suite.check("and the data's spot is back without it", spot.zone == "Elwynn Forest" and spot.x == 41.5, spot.zone)

Finder:SourcesMoved()
suite.check("a place opening works them out afresh", Finder:SourcesFor(1001, Finder:Player()) ~= first)

-- A drop that needs a quest in the log (Sources.HOLD): picking it up
-- takes it off the chain.
S.QUESTS[16] = { "Held Drop", 15, 18, 0, 0, "Marshal Dughan", 12, 42, 65, "" }
S.QUESTS[26] = { "Keep Me", 15, 18, 0, 0, "Marshal Dughan", 12, 42, 65, "" }
S.ITEMS[1109] = { 15, 15, 0, 0, 0, q = { 16 } }
local oldHold = S.HOLD
S.HOLD = { [16] = 26 }
Finder:SourcesMoved()
local onQuest = {}
_G.C_QuestLog.IsOnQuest = function(questID) return onQuest[questID] == true end
local held = Finder:SourcesFor(1109, Finder:Player())[1]
suite.check("the held quest is on the chain first", held and held.chain == 1, held and held.chain)
onQuest[26] = true
Finder:OnQuestLog("QUEST_ACCEPTED", 26)
held = Finder:SourcesFor(1109, Finder:Player())[1]
suite.check("picked up, it is off the chain", held and held.chain == 0, held and held.chain)
onQuest[26] = nil
Finder:OnQuestLog("QUEST_REMOVED", 26)
held = Finder:SourcesFor(1109, Finder:Player())[1]
suite.check("dropped again, it is back on the chain", held and held.chain == 1, held and held.chain)
S.HOLD, S.ITEMS[1109], S.QUESTS[16], S.QUESTS[26] = oldHold, nil, nil, nil
_G.C_QuestLog.IsOnQuest = function() return false end

-- The zone the character stands in comes first, and the kept list keeps
-- its own order.
S.NPCS[3] = { "Far Vendor", 40, 50, 50, "A" }
S.ZONES[40] = "Westfall"
S.ITEMS[1110] = { 15, 15, 0, 0, 100, v = { 3, 0, 1, 0 } }
Finder:SourcesMoved()
_G.GetRealZoneText = function() return "Westfall" end
local here = Finder:SourcesFor(1110, Finder:Player())
_G.GetRealZoneText = function() return "Elwynn Forest" end
local home = Finder:SourcesFor(1110, Finder:Player())
suite.check("the vendor in the zone you stand in comes first",
    here[1].zone == "Westfall" and home[1].zone == "Elwynn Forest", here[1].zone .. " " .. home[1].zone)
S.ITEMS[1110], S.NPCS[3] = nil, nil
Finder:SourcesMoved()

--------------------------------------------------------------------------------
-- 6. One table for each boss and rate, however many items drop there
--------------------------------------------------------------------------------

do
    local dungeons, bosses, seen = S.DUNGEONS, S.BOSSES, S.FOREVER
    S.DUNGEONS = { [1] = { "The Deadmines", 10, 20, "Westfall", "", false } }
    S.BOSSES = { [1] = { "Edwin VanCleef", 1 } }
    S.FOREVER = { [1203] = { { "Edwin VanCleef", 1, 0 } }, [1204] = { { "Edwin VanCleef", 1, 35 } } }
    for id = 1201, 1204 do S.ITEMS[id] = { 15, 15, 0, 0, 0, d = { 1, 20 } } end
    S.ITEMS[1205] = { 15, 15, 0, 0, 0 }
    S.ITEMS[1206] = { 15, 15, 0, 0, 0 }
    Finder:SourcesMoved()
    local function From(itemID) return Finder:SourcesFor(itemID, Finder:Player()) end
    local plain, confirmed = From(1201)[1], From(1203)[1]
    suite.check("two items off one boss at one rate share its place",
        plain ~= nil and rawequal(plain, From(1202)[1]))
    suite.check("a drop seen in game is marked", confirmed.forever == true and confirmed.chance == 20)
    suite.check("with its own rate where there is one", From(1204)[1].chance == 35 and #From(1204) == 1)
    suite.check("and the other items' place is not marked", plain.forever == nil and plain.chance == 20)
    suite.check("items with nowhere share one empty list",
        #From(1205) == 0 and rawequal(From(1205), From(1206)))
    S.DUNGEONS[1][4] = "Duskwood"
    Finder:SourcesMoved()
    suite.check("a dungeon's row that changed makes a new place",
        From(1201)[1].zone == "Duskwood" and plain.zone == "Westfall")
    for id = 1201, 1206 do S.ITEMS[id] = nil end
    S.DUNGEONS, S.BOSSES, S.FOREVER = dungeons, bosses, seen
    Finder:SourcesMoved()
end

--------------------------------------------------------------------------------
-- 4. A sliced scan rests while it walks the item table
--------------------------------------------------------------------------------

local big = {}
for id = 20001, 21000 do big[id] = { 15, 15, 0, 0, 0 } end
for id, row in pairs(S.ITEMS) do big[id] = row end
S.ITEMS = big
local rests = 0
local ids = Finder:CandidateIDs(Finder:Player(), nil, function() rests = rests + 1 end)
suite.check("a walk of 1,000 rows rests on the way", rests >= 4, rests)
suite.check("and with no rest asked for gives the same list",
    #Finder:CandidateIDs(Finder:Player()) == #ids, #ids)

-- A quest learned during a rest lays new rows into the table being walked.
local laid = 0
local ok, why = pcall(Finder.CandidateIDs, Finder, Finder:Player(), nil, function()
    for _ = 1, 300 do
        laid = laid + 1
        S.ITEMS[30000 + laid] = { 15, 15, 0, 0, 0 }
    end
end)
local seen, twice = {}, false
for _, id in ipairs(ok and why or {}) do
    if seen[id] then twice = true end
    seen[id] = true
end
suite.check("rows laid during a rest don't break the walk", ok and not twice, tostring(why))
local missing = 0
for _, id in ipairs(ids) do if not seen[id] then missing = missing + 1 end end
suite.check("and every row listed before is listed still", ok and missing == 0, missing)
for id = 30001, 30000 + laid do S.ITEMS[id] = nil end

suite.done()