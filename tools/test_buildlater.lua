-- What a page never shows is never built (2026-12-25).
--
--   1. My Gear builds the view that is picked, a row of the slot's side for
--      each line it has, and the backup set, the spec row and the dress-up
--      model only once they show.
--   2. Upgrade Quest builds its lists on the first click on one, and a row
--      for each step.
--   3. Training builds a row for each line in sight.
--   4. So does Find Upgrades, and Who Makes It waits for a piece an alt makes.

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
local lit = 0
for _, button in pairs(MyGear.slotButtons) do if rawget(button, "background") then lit = lit + 1 end end
suite.check("a slot's light only where one is lit", lit == 1, lit)
local buttons = 0
for _, row in ipairs(MyGear.rows) do if rawget(row, "button") or rawget(row, "putOn") then buttons = buttons + 1 end end
suite.check("no button on a row with nothing to press", buttons == 0, buttons)
MyGear:SetView("list")
suite.check("List builds the list", MyGear.list:IsShown() and #MyGear.listRows == 17 and not MyGear.figure:IsShown())
local list = MyGear.list
MyGear:SetView("road")
suite.check("Road builds the road", ns.GearRoad.frame:IsShown() and not list:IsShown())
MyGear:SetView("list")
suite.check("each once", MyGear.list == list and list:IsShown() and not ns.GearRoad.frame:IsShown())
MyGear:SetView("figure")

-- "Show My Character:" switched on over the road, the figure never built.
do
    local built, view = MyGear.slotButtons, MyGear.View
    MyGear.slotButtons, MyGear.View = nil, function() return "road" end
    local ok, err = pcall(MyGear.CharacterChanged, MyGear)
    MyGear.slotButtons, MyGear.View = built, view
    suite.check("the switch works before the figure is built", ok, err)
end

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

-- 4.
local Find = ns.FindUpgrades
Gear:Open("find")
suite.check("with nothing found, no rows", #Find.rows == 0 and #Find.whyRows == 0, #Find.rows)
suite.check("and no Who Makes It", Find.sheetTrip == nil)
local lines = {}
for i = 1, 40 do
    lines[i] = { key = i, group = 1, sources = {}, slotName = "Head",
        pick = { itemID = i, link = "item:" .. i, sources = {}, result = { verdict = "upgrade", percent = 5 } } }
    lines[i].main = lines[i].pick
end
Find.shown, Find.offset, Find.listArea = lines, 0, 200
Find:Draw()
local made = #Find.rows
suite.check("a row for each line in view, and the one that did not fit", made == Find.inView + 1 and made < 22, made)
Find:ScrollBy(3)
suite.check("scrolling uses the same rows", #Find.rows <= made + 1 and Find.rows[1].line == lines[4], #Find.rows)

suite.done()
