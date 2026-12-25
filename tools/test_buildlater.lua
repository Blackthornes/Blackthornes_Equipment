-- What a page never shows is never built (2026-12-25).
--
--   1. My Gear builds the view that is picked, a row of the slot's side for
--      each line it has, and the backup set, the spec row and the dress-up
--      model only once they show.
--   2. Upgrade Quest builds its lists on the first click on one, and a row
--      for each step.
--   3. Training builds a row for each line in sight.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("buildlater")

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER", 3 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems({}, {}, { [0] = {} }, 20)
for _, module in ipairs(ns.moduleOrder) do if module.OnEnable then module:OnEnable() end end

local Gear, MyGear = ns.GearWindow, ns.MyGear

-- 1.
Gear:Open("gear")
suite.check("the figure is built", MyGear.figure and MyGear.figure:IsShown() and MyGear.slotButtons[1] ~= nil)
suite.check("the list waits for a click on List", MyGear.list == nil and MyGear.listRows == nil)
suite.check("so does the road", ns.GearRoad.frame == nil and ns.GearRoad.cards == nil)
suite.check("and the backup set, while it is off", MyGear.strip == nil and MyGear.backupCard == nil)
suite.check("and the row of specs, with no Off Spec", MyGear.switchBar == nil)
suite.check("and the dress-up model, while it is off", MyGear.model == nil and MyGear.smallDots == nil)
suite.check("a side row for each line", #MyGear.rows == math.min(12, #MyGear.lines), #MyGear.rows)
MyGear:SetView("list")
suite.check("List builds the list", MyGear.list:IsShown() and #MyGear.listRows == 17 and not MyGear.figure:IsShown())
local list = MyGear.list
MyGear:SetView("road")
suite.check("Road builds the road", ns.GearRoad.frame:IsShown() and not list:IsShown())
MyGear:SetView("list")
suite.check("each once", MyGear.list == list and list:IsShown() and not ns.GearRoad.frame:IsShown())
MyGear:SetView("figure")

-- 2.
local Quest = ns.modules.QuestTab
Gear:Open("quest")
suite.check("no rows with no quest", Quest.stepRows and #Quest.stepRows == 0 and #Quest.alsoRows == 0)
suite.check("the lists wait for a click", Quest.listView == nil)
Quest:Open("ignored")
suite.check("one click builds them", Quest.listView and Quest.listView:IsShown() and not Quest.questView:IsShown())
suite.check("with a row for each line", #Quest.rows == #Quest.lines, #Quest.rows)
local view = Quest.listView
Quest:Open("quest")
Quest:Open("tracking")
suite.check("once", Quest.listView == view)
Quest:Open("quest")

-- 3.
local Train = ns.modules.TrainingTab
Gear:Open("training")
local shown = 0
for _, row in ipairs(Train.rows) do if row:IsShown() then shown = shown + 1 end end
suite.check("a row for each spell line in sight", #Train.rows <= Train.linesShown + 1 and shown == Train.linesShown,
    #Train.rows .. " made, " .. Train.linesShown .. " shown")
suite.check("and for each weapon skill", #Train.skillRows == math.min(16, #Train.skills), #Train.skillRows)

suite.done()
