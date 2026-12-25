-- Class training's skips (Logic/ClassTraining.lua, the same file as
-- Butler's). A skip covers the whole spell (a player asked, the owner said
-- yes, 2026-12-06).
--
-- What must hold:
--   1. Each rank's line is its first rank, by the rank before, and by name
--      past a gap in the data.
--   2. A skip from any rank hides every rank, now and after a level, from
--      the plan and its cost, for the character playing only; Butler's
--      copy is told.
--   3. Old one-rank records still count; bringing the spell back clears
--      them too.
--   4. With no GUID nothing is kept.
--   5. A skipped spell always has one row to bring it back, even before
--      any rank is due.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("classtraining")

local ns = env.Load()
ns.CLASS_SPELLS = { MAGE = {
    { 1, 4, 1, "Frostbolt" },
    { 2, 8, 2, "Frostbolt", nil, 1 },
    { 3, 10, 1, "Frost Nova" },
    { 4, 12, 3, "Frostbolt", nil, 2 },
    { 6, 12, 1, "Quest Spell" },
} }
ns.CLASS_SPELL_PRICES = { [2] = 100, [3] = 150, [4] = 300, [6] = 50 }

local level, guid = 6, "Player-1-AAA"
local savedGUID = _G.UnitGUID
_G.UnitClass = function() return "Mage", "MAGE", 8 end
_G.UnitLevel = function() return level end
_G.UnitRace = function() return "Human", "Human", 1 end
_G.UnitGUID = function() return guid end
_G.IsPlayerSpell = function(id) return id == 1 end

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
local CT = ns.ClassTraining
CT:Data().skipped, CT:Data().skippedLines = {}, {}
CT:Changed()

-- A game update put new ranks before the first one a skip was kept under
-- (Ferocious Bite, 2026-12-22): the skip still covers the spell, and
-- bringing it back beats the old record.
do
    local savedList, savedLines = ns.CLASS_SPELLS, CT:Data().skippedLines
    ns.CLASS_SPELLS = { MAGE = { { 30, 2, 1, "Bite" }, { 31, 3, 2, "Bite", nil, 30 },
        { 399956, 4, 1, "Mutilate" }, { 14302, 5, 2, "Immolation Trap" } } }
    local savedSkips = CT:Data().skipped
    local me = UnitGUID("player")
    CT:Data().skipped = { [me] = { [14298] = 0.5 } }
    CT:Data().skippedLines = { ["Player-1-AAA"] = { [31] = 0.5, [1310707] = 0.5 } }
    CT:Changed()
    suite.check("a skip kept under a rank that is no longer the first still covers the spell",
        CT:IsSkipped(30) and CT:IsSkipped(31))
    suite.check("a skip kept under a first rank the game took out does too", CT:IsSkipped(399956))
    suite.check("one rank skipped under its old ID stays skipped", CT:IsSkipped(14302))
    CT:SetLineSkipped(14302, false)
    suite.check("and comes back", not CT:IsSkipped(14302))
    CT:SetLineSkipped(30, false)
    suite.check("bringing it back beats the old record", not CT:IsSkipped(30) and not CT:IsSkipped(31))
    ns.CLASS_SPELLS, CT:Data().skippedLines, CT:Data().skipped = savedList, savedLines, savedSkips
    CT:Changed()
end

-- The shipped list holds the spell a player casts, never the effect it sets
-- off (a trap's blast): the client never knows the effect, so it asked to be
-- trained again and again.
do
    local shipped = {}
    assert(loadfile("Data/ClassSpells.lua"))("shipped", shipped)
    local has, twice = {}, nil
    for _, class in ipairs({ "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
        local seen = {}
        for _, entry in ipairs(shipped.CLASS_SPELLS[class]) do
            has[entry[1]] = true
            local key = entry[4] .. ":" .. entry[3]
            if entry[3] > 0 and seen[key] then twice = key end
            seen[key] = true
        end
    end
    suite.check("the traps are the ones cast", has[13813] and has[14302] and not has[13812] and not has[14298])
    suite.check("Touch of Weakness is the one cast", has[19261] and not has[19249])
    suite.check("no rank is listed twice", not twice, twice)
    suite.check("starting prices are kept", (shipped.CLASS_SPELL_PRICES[8921] or 0) > 0)
end

local told = {}
_G.BlackthornesButler = { ClassTraining = {
    OwnSkips = function() return nil end,
    KeepSkip = function() end,
    KeepLineSkip = function(_, who, id, at) told[#told + 1] = { who, id, at } end,
} }

-- 1.
suite.check("each rank's line is its first rank", CT:LineOf(4) == 1 and CT:LineOf(2) == 1 and CT:LineOf(3) == 3)
local gap = CT.LinesOf({ { 20, 1, 1, "Holy Light" }, { 21, 6, 2, "Holy Light", nil, 20 }, { 22, 30, 5, "Holy Light" } })
suite.check("a gap in the data still joins the line", gap[22] == 20 and gap[21] == 20)

-- 2.
suite.check("a skip from any rank", CT:SetLineSkipped(2, true))
suite.check("kept under the first rank", (CT:Data().skippedLines[guid][1] or 0) > 0)
suite.check("Butler's copy is told", told[1] and told[1][1] == guid and told[1][2] == 1)
level = 12
CT:Changed()
local ids = {}
for _, spell in ipairs(CT:Plan().ready) do ids[#ids + 1] = spell.id end
suite.check("later ranks stay skipped after a level", table.concat(ids, ",") == "3,6", table.concat(ids, ","))
suite.check("and leave the cost", CT:Plan().cost == 200, CT:Plan().cost)
suite.check("named once in the skipped list", #CT:SkippedLines() == 1 and CT:SkippedLines()[1].name == "Frostbolt")
guid = "Player-1-BBB"
CT:Changed()
suite.check("another character keeps its own list", not CT:IsSkipped(4))
guid = nil
CT:Changed()
suite.check("nothing is kept without a GUID", CT:SetLineSkipped(3, true) == false)
guid = "Player-1-AAA"

-- One rank skipped the old way, then the whole spell (Frostbolt is still
-- skipped from 2.): one bring back clears both. Before, the old rank
-- stayed skipped until a second one (found 2026-12-06).
CT:Data().skipped[guid] = { [2] = 100 }
CT:Changed()
suite.check("the whole spell is skipped over an old one-rank skip", CT:IsSkipped(2) and CT:IsSkipped(4)
    and #CT:SkippedLines() == 1)
CT:SetLineSkipped(1, false)
suite.check("one bring back clears the old rank too", not CT:IsSkipped(2) and not CT:IsSkipped(4)
    and #CT:SkippedLines() == 0, #CT:SkippedLines())
CT:SetLineSkipped(2, true)

-- 3.
CT:Data().skipped[guid] = { [3] = 100 }
CT:Changed()
suite.check("an old one-rank skip still counts", CT:IsSkipped(3) and #CT:SkippedLines() == 2)
CT:SetLineSkipped(3, false)
CT:SetLineSkipped(4, false)
ids = {}
for _, spell in ipairs(CT:Plan().ready) do ids[#ids + 1] = spell.id end
suite.check("bringing back clears both", table.concat(ids, ",") == "2,3,4,6" and #CT:SkippedLines() == 0,
    table.concat(ids, ","))

-- 5. A spell skipped from Coming Soon, before any rank is due, still has
-- a row under Skipped: with none, Show Skipped stayed hidden and nothing
-- brought it back until its level (found 2026-12-06). One row a spell,
-- however many ranks are due.
level = 9
CT:Changed()
suite.check("Frost Nova is coming soon", CT:Plan().next[1] and CT:Plan().next[1].id == 3)
CT:SetLineSkipped(3, true)
local rows = CT:Plan().skipped
suite.check("skipped from Coming Soon, it can be brought back", #rows == 1 and rows[1].id == 3, #rows)
CT:SetLineSkipped(3, false)
suite.check("and comes back", CT:Plan().next[1] and CT:Plan().next[1].id == 3 and #CT:Plan().skipped == 0)
level = 12
CT:Changed()
CT:SetLineSkipped(2, true)
rows = CT:Plan().skipped
suite.check("a spell with two ranks due is one row", #rows == 1 and rows[1].id == 2, #rows)
CT:SetLineSkipped(2, false)

-- A trainer that asks a higher level than the shipped list (a level 40
-- druid was told to train Primal Bite Rank 2, which the trainer teaches at
-- 50, 2026-12-16): the trainer's level wins, is kept, and the spell waits.
level = 12
CT:Data().levels = nil
CT:Data().notTaught = {}
_G.IsPlayerSpell = function(id) return id == 1 or id == 2 end
CT:Changed()
local function ReadyIds()
    local out = {}
    for _, spell in ipairs(CT:Plan().ready) do out[#out + 1] = spell.id end
    return "," .. table.concat(out, ",") .. ","
end
suite.check("the shipped level offers rank 3 at 12", ReadyIds():find(",4,", 1, true) ~= nil, ReadyIds())
_G.IsTradeskillTrainer = function() return false end
_G.GetNumTrainerServices = function() return 1 end
_G.GetTrainerServiceInfo = function() return "Frostbolt", "Rank 3", "unavailable" end
_G.GetTrainerServiceCost = function() return 300 end
_G.GetTrainerServiceLevelReq = function() return 20 end
CT.trainerOpen = true
CT:ReadTrainer()
suite.check("the trainer's higher level is kept", CT:Data().levels and CT:Data().levels[4] == 20)
suite.check("the spell is not ready below that level", ReadyIds():find(",4,", 1, true) == nil, ReadyIds())
level = 20
CT:Changed()
suite.check("and is ready at 20", ReadyIds():find(",4,", 1, true) ~= nil, ReadyIds())
CT:Data().levels = nil
CT:Data().notTaught = {}
level = 12
CT.trainerOpen = false

-- Another character's realm and side, for a note without them: asked of
-- Tradeskills until both are known, then kept for the session (2026-12-25).
do
    local savedTS, savedRealm, savedFaction = _G.BlackthornesTS, _G.GetRealmName, _G.UnitFactionGroup
    local savedNotes = CT:Data().characters
    _G.GetRealmName = function() return "R" end
    _G.UnitFactionGroup = function() return "Alliance" end
    local asks, list = 0, {}
    _G.BlackthornesTS = { Butler = { Holdings = function() asks = asks + 1 return list end } }
    CT:Data().characters = { ["Player-1-OLD"] = { name = "Old Note", class = "MAGE", level = 14,
        ready = { 3 }, at = 1 } }
    suite.check("a note with no side known is left out", #CT:Others() == 0 and asks == 1, asks)
    list = { { key = "Player-1-OLD", realm = "R", faction = "Alliance" } }
    suite.check("and asked about again, so it comes in once known", #CT:Others() == 1 and asks == 2, asks)
    suite.check("then it is not asked for again", #CT:Others() == 1 and asks == 2, asks)
    CT:Data().characters = savedNotes
    _G.BlackthornesTS, _G.GetRealmName, _G.UnitFactionGroup = savedTS, savedRealm, savedFaction
end

_G.BlackthornesButler = nil
_G.UnitGUID = savedGUID
CT:Data().skipped, CT:Data().skippedLines = {}, {}
CT:Changed()
suite.done()
