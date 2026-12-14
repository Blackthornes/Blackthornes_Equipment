-- A quest open to both sides stays open to both, however the account's
-- characters met it (bug pass, 2026-12-14).
--
-- The same kind of bug came back five times: a taker's side narrowed a quest
-- both sides can take, so the account's other side lost it. Fixed in the
-- fold-in tools (2026-12-07, 2026-12-10), the dungeon quest list
-- (2026-12-08) and here in Logic/QuestLearn.lua, which a Horde alt seeing
-- "Willix the Importer" still narrowed for every Alliance character. This
-- guard walks every quest the shipped data opens to both sides, lets the
-- account's characters of one side meet each one every way the game can
-- (the quest window, the quest log, the dungeon list), and fails if any
-- quest is lost to the other side.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("sidesstayboth")

local SIDES = {
    A = { faction = "Alliance", race = "Human", raceID = 1, guid = "Player-1-00000A1" },
    H = { faction = "Horde", race = "Troll", raceID = 8, guid = "Player-1-00000B2" },
}

local function Login(side, learned, dungeons)
    local ns = env.Load()
    local who = SIDES[side]
    _G.UnitClass = function() return "Mage", "MAGE", 8 end
    _G.UnitFactionGroup = function() return who.faction, who.faction end
    _G.UnitRace = function() return who.race, who.race, who.raceID end
    _G.UnitGUID = function() return who.guid end
    env.InstallItems({}, {}, {}, 60)
    if learned then ns.db.learnedQuests = learned end
    if dungeons then ns.db.learnedDungeonQuests = dungeons end
    for _, module in ipairs(ns.moduleOrder) do
        if module.OnEnable then pcall(module.OnEnable, module) end
    end
    return ns
end

local function OpenTo(ns, questID, side)
    local Finder = ns.Finder
    local row = ns.Sources.QUESTS[questID]
    return Finder.SideOpenTo(questID, side) and (row == nil or (row[4] or 0) == 0
        or Finder.Allows(row[4], side == "A" and 1 or 2))
end

-- The quests a fresh account sees open to both sides.
local fresh = Login("A")
local both, dungeonBoth = {}, {}
for questID, rec in pairs(fresh.ForeverQuests or {}) do
    if type(rec) == "table" and OpenTo(fresh, questID, "A") and OpenTo(fresh, questID, "H") then
        both[#both + 1] = questID
    end
end
table.sort(both)
suite.check("the shipped data opens quests to both sides", #both > 50, #both)
local ok, all = pcall(fresh.DungeonQuests.All, fresh.DungeonQuests)
for questID, quest in pairs(ok and all or {}) do
    -- Shipped with no side here and open to both in Data/ForeverQuests.lua
    -- ("AH", or no side: checked by hand as both), away from the capitals.
    local shipped = type(fresh.ForeverQuests) == "table" and fresh.ForeverQuests[questID]
    if quest.side == "" and type(shipped) == "table" and (shipped.side == nil or shipped.side == "AH")
        and not fresh.QuestLearn.HOME_SIDES[shipped.zone or ""] then
        dungeonBoth[#dungeonBoth + 1] = questID
    end
end
table.sort(dungeonBoth)
suite.check("the shipped data has dungeon quests open to both sides", #dungeonBoth > 0, #dungeonBoth)

-- One side's characters met every one of them: the save as the game hands
-- it back at the other side's next login.
for side, other in pairs({ A = "H", H = "A" }) do
    local learned, dungeons = {}, {}
    for _, questID in ipairs(both) do
        local shipped = fresh.ForeverQuests[questID]
        learned[questID] = { title = shipped.title, level = shipped.level, side = side, rewards = {},
            giver = shipped.giver, zone = shipped.zone, x = shipped.x, y = shipped.y, at = 1 }
    end
    for _, questID in ipairs(dungeonBoth) do
        dungeons[questID] = { side = side, giver = "Someone", zone = "Somewhere", x = 0.5, y = 0.5 }
    end
    local ns = Login(other, learned, dungeons)
    local lost = {}
    for _, questID in ipairs(both) do
        if not OpenTo(ns, questID, other) then lost[#lost + 1] = questID end
    end
    suite.check(("a quest %s's characters met stays open to %s"):format(side, other), #lost == 0,
        table.concat(lost, ", ", 1, math.min(#lost, 12)))

    local okAll, after = pcall(ns.DungeonQuests.All, ns.DungeonQuests)
    local narrowed = {}
    for _, questID in ipairs(dungeonBoth) do
        local quest = okAll and after[questID]
        if not quest or quest.side == side then narrowed[#narrowed + 1] = questID end
    end
    suite.check(("a dungeon quest %s's characters took stays open to %s"):format(side, other), #narrowed == 0,
        table.concat(narrowed, ", ", 1, math.min(#narrowed, 12)))

    -- And met in this session: the quest window seen by this side, then the
    -- other side logs in with that save.
    local here = Login(side)
    for _, questID in ipairs(both) do
        local shipped = here.ForeverQuests[questID]
        pcall(here.QuestLearn.Learn, here.QuestLearn, questID, { title = shipped.title, level = shipped.level,
            side = side, rewards = { { 900000 + questID % 1000, 2, 20 } }, playerLevel = 60 })
    end
    local later = Login(other, here.db.learnedQuests)
    lost = {}
    for _, questID in ipairs(both) do
        if not OpenTo(later, questID, other) then lost[#lost + 1] = questID end
    end
    suite.check(("a quest window seen by %s keeps it open to %s"):format(side, other), #lost == 0,
        table.concat(lost, ", ", 1, math.min(#lost, 12)))
end

-- The case a reviewer found: Willix the Importer, shipped open to both.
local horde = Login("H")
pcall(horde.QuestLearn.Learn, horde.QuestLearn, 1144, { title = "Willix the Importer", level = 30, side = "H",
    rewards = { { 900001, 2, 30 } }, playerLevel = 33 })
local alliance = Login("A", horde.db.learnedQuests)
suite.check("Willix the Importer stays open to Alliance after a Horde alt saw it",
    OpenTo(alliance, 1144, "A") == true)

suite.done()
