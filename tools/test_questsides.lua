-- Quests of the other side (the owner, 2026-12-02): a Horde character is
-- never shown or counted a quest only the Alliance can take, and the
-- reverse, in the upgrade lists and the dungeon quest lists alike. Both
-- sides' neutral quests stay.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("questsides")

local ns = env.Load()
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

local Finder, DQ, S = ns.Finder, ns.DungeonQuests, ns.Sources
local HORDE = { level = 60, faction = "H", classBit = 1, raceBit = 2 }        -- orc warrior
local ALLIANCE = { level = 60, faction = "A", classBit = 1, raceBit = 1 }     -- human warrior

suite.check("the quest sides file loads", type(ns.QUEST_SIDES) == "table" and next(ns.QUEST_SIDES) ~= nil)

-- The Eye of Paleth: Classic's data gives no races, yet only the Alliance
-- can take it.
suite.check("an Alliance quest with no race bits is the Alliance's", Finder.QuestSide(292) == "A")
suite.check("not open to a Horde character", not Finder:QuestOpenTo(292, HORDE))
suite.check("open to an Alliance one", Finder:QuestOpenTo(292, ALLIANCE))
-- Taretha's Gift, the other way round.
suite.check("a Horde quest is closed to the Alliance", not Finder:QuestOpenTo(508, ALLIANCE)
    and Finder:QuestOpenTo(508, HORDE))
-- Fuel for the Zapping, in Feralas, is for both.
suite.check("a neutral quest stays open to both", Finder.QuestSide(7721) == nil
    and Finder:QuestOpenTo(7721, HORDE) and Finder:QuestOpenTo(7721, ALLIANCE))

-- A quest after an Alliance quest is the Alliance's too.
S.QUESTS[990001] = { "After Paleth", 1, 30, 0, 0, "Someone", 0, 0, 0, "" }
S.NEEDS[990001] = { 292 }
suite.check("a quest that needs an Alliance quest first is closed to the Horde",
    not Finder:QuestOpenTo(990001, HORDE) and Finder:QuestOpenTo(990001, ALLIANCE))
S.QUESTS[990001], S.NEEDS[990001] = nil, nil

-- The upgrade lists: Onyxia's head is handed in on each side by its own
-- quest. Only this side's quest is offered as a place to get the reward.
local function QuestIDs(itemID, player)
    local ids = {}
    for _, source in ipairs(Finder:SourcesFor(itemID, player) or {}) do
        if source.kind == "quest" then ids[source.questID] = true end
    end
    return ids
end
local horde, alliance = QuestIDs(18406, HORDE), QuestIDs(18406, ALLIANCE)
suite.check("the Horde gets the reward from its own quest", horde[7491] and not horde[7496])
suite.check("the Alliance from its own", alliance[7496] and not alliance[7491])

-- Every quest of the other side, in every list the shipped data has, is
-- left out of the gear sources.
local leaks = {}
for questID in pairs(S.QUESTS) do
    local side = Finder.QuestSide(questID)
    if side == "A" and Finder:QuestOpenTo(questID, HORDE) then leaks[#leaks + 1] = questID end
    if side == "H" and Finder:QuestOpenTo(questID, ALLIANCE) then leaks[#leaks + 1] = questID end
end
suite.check("no quest of the other side is open, in all the data", #leaks == 0, table.concat(leaks, ","))

-- The dungeon quest lists and their counts.
ns.Finder.Player = function() return HORDE end
DQ:SetMyLevelOnly(false)
DQ.version = (DQ.version or 0) + 1
local function Shown(player)
    ns.Finder.Player = function() return player end
    local ids, wrong = {}, {}
    local data = DQ:Build(true)
    local counted = 0
    for _, dungeon in ipairs(data.dungeons) do
        counted = counted + dungeon.all
        for _, quest in ipairs(dungeon.quests) do
            ids[quest.questID] = true
            local side = Finder.QuestSide(quest.questID)
            if side and side ~= player.faction then wrong[#wrong + 1] = quest.questID end
        end
    end
    return ids, wrong, counted, data.all
end
local ids, wrong, counted, all = Shown(HORDE)
suite.check("Victory for the Alliance is not on a Horde list", not ids[7495])
suite.check("Krol'dok No More shows the Horde its own quest only", ids[95056] and not ids[94969])
suite.check("no Alliance quest on a Horde list", #wrong == 0, table.concat(wrong, ","))
suite.check("the counts match what is listed", counted == all)
local hordeAll = all
ids, wrong, counted, all = Shown(ALLIANCE)
suite.check("the Alliance list has its own Krol'dok No More", ids[94969] and not ids[95056])
suite.check("no Horde quest on an Alliance list", #wrong == 0, table.concat(wrong, ","))
suite.check("neutral dungeon quests count for both", ids[8183] and hordeAll > 0)

suite.done()
