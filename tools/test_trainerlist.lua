-- What a class trainer's list says about the spells missing from it, and
-- the next level (Logic/ClassTraining.lua). The same test in Butler and
-- Equipment, as is the file.
--
-- What must hold:
--   1. A starter trainer lists a spell or two for later and stops early: a
--      spell past the last level it lists is not marked as not taught.
--   2. A spell missing from the list at or under that level is.
--   3. With the window's Available filter off, the spells it hides are
--      still read, and the filter is put back.
--   4. The next level is the lowest one with a spell waiting, also when a
--      trainer teaches a spell later than the shipped list says.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("trainerlist")

local saved = {}
for _, name in ipairs({ "UnitGUID", "UnitClass", "UnitLevel", "UnitRace", "IsPlayerSpell", "GetNumTrainerServices",
    "GetTrainerServiceInfo", "GetTrainerServiceCost", "GetTrainerServiceLevelReq", "GetTrainerServiceTypeFilter",
    "SetTrainerServiceTypeFilter", "IsTradeskillTrainer", "BlackthornesButler", "BlackthornesEquipment" }) do
    saved[name] = rawget(_G, name)
end

local ns = env.Load()
_G.BlackthornesButler, _G.BlackthornesEquipment = nil, nil
ns.CLASS_SPELLS = { MAGE = {
    { 1, 1, 1, "Fireball" },
    { 2, 1, 1, "Frost Armor" },
    { 3, 4, 1, "Frostbolt" },
    { 4, 6, 1, "Fire Blast" },
    { 5, 6, 1, "Quest Spell" },
    { 6, 8, 1, "Polymorph" },
    { 7, 10, 1, "Frost Nova" },
    { 8, 12, 1, "Slow Fall" },
    { 9, 20, 1, "Blink" },
} }
ns.CLASS_SPELL_PRICES = {}

local level, known = 3, { [1] = true, [2] = true }
_G.UnitClass = function() return "Mage", "MAGE", 8 end
_G.UnitLevel = function() return level end
_G.UnitRace = function() return "Human", "Human", 1 end
_G.UnitGUID = function(unit)
    if unit == "npc" then return "Creature-0-1-2-3-198-0000" end
    return "Player-1-AAA"
end
_G.IsPlayerSpell = function(id) return known[id] == true end

-- The trainer's window: its lines, and the filters that hide some.
local lines, filters = {}, {}
local function Listed()
    local list = {}
    for _, line in ipairs(lines) do
        if filters[line[3]] then list[#list + 1] = line end
    end
    return list
end
_G.IsTradeskillTrainer = function() return false end
_G.GetNumTrainerServices = function() return #Listed() end
_G.GetTrainerServiceInfo = function(i) local line = Listed()[i] return line[1], line[2], line[3] end
_G.GetTrainerServiceCost = function() return 100 end
_G.GetTrainerServiceLevelReq = function(i) return Listed()[i][4] end
_G.GetTrainerServiceTypeFilter = function(kind) return filters[kind] == true end
_G.SetTrainerServiceTypeFilter = function(kind, on) filters[kind] = on == 1 end

local CT = ns.ClassTraining
local function Fresh()
    local data = CT:Data()
    data.notTaught, data.levels, data.learned = {}, {}, {}
    data.skipped, data.skippedLines = {}, {}
    filters = { available = true, unavailable = true, used = true }
    CT:Changed()
    return data
end
local function Marked(data)
    local ids = {}
    for id in pairs(data.notTaught) do ids[#ids + 1] = id end
    table.sort(ids)
    return table.concat(ids, ",")
end
local function Ids(list)
    local ids = {}
    for _, spell in ipairs(list) do ids[#ids + 1] = spell.id end
    return table.concat(ids, ",")
end

-- 1 and 2. A starter trainer, whose list stops at 6.
local data = Fresh()
lines = {
    { "Frostbolt", "Rank 1", "unavailable", 4 },
    { "Fire Blast", "Rank 1", "unavailable", 6 },
}
CT:ReadTrainer()
suite.check("only the spell missing under its last level is marked", Marked(data) == "5", Marked(data))
level = 12
CT:Changed()
suite.check("at 12 every spell but the quest's is offered", Ids(CT:Plan().ready) == "3,4,6,7,8", Ids(CT:Plan().ready))
suite.check("and the one at 20 comes next", CT:Plan().nextLevel == 20 and Ids(CT:Plan().next) == "9")

-- With nothing listed for later, a high character marks no further either.
data = Fresh()
known[3], known[4] = true, true
lines = {
    { "Frostbolt", "Rank 1", "used", 4 },
    { "Fire Blast", "Rank 1", "used", 6 },
}
CT:ReadTrainer()
suite.check("the same with every line learned", Marked(data) == "5", Marked(data))
known[3], known[4] = nil, nil

-- 3. The Available filter off, then both.
lines = {
    { "Frostbolt", "Rank 1", "available", 4 },
    { "Fire Blast", "Rank 1", "available", 6 },
    { "Polymorph", "Rank 1", "available", 8 },
    { "Frost Nova", "Rank 1", "available", 10 },
    { "Slow Fall", "Rank 1", "available", 12 },
    { "Blink", "Rank 1", "unavailable", 20 },
}
for _, hides in ipairs({ { "available" }, { "unavailable" }, { "available", "unavailable" } }) do
    local name = table.concat(hides, " and ")
    data = Fresh()
    for _, kind in ipairs(hides) do filters[kind] = false end
    CT:ReadTrainer()
    suite.check("filter off (" .. name .. "): only the quest's spell is marked", Marked(data) == "5", Marked(data))
    for _, kind in ipairs({ "available", "unavailable", "used" }) do
        local off = kind == hides[1] or kind == hides[2]
        suite.check("filter off (" .. name .. "): " .. kind .. " is left as it was", filters[kind] == not off)
    end
end

-- 4. The next level, with a spell the trainer teaches later.
data = Fresh()
known = { [1] = true, [2] = true, [3] = true, [4] = true, [5] = true }
level = 7
data.levels[6] = 20
CT:Changed()
local plan = CT:Plan()
suite.check("the nearest level is next", plan.nextLevel == 10 and Ids(plan.next) == "7",
    tostring(plan.nextLevel) .. ": " .. Ids(plan.next))
level = 12
known[7], known[8] = true, true
CT:Changed()
plan = CT:Plan()
suite.check("and the later one waits with its own level", plan.nextLevel == 20 and Ids(plan.next) == "6,9",
    tostring(plan.nextLevel) .. ": " .. Ids(plan.next))

for name in pairs(saved) do _G[name] = nil end
for name, value in pairs(saved) do _G[name] = value end
suite.done()
