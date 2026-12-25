-- What a page never shows is never built (2026-12-25).
--
--   1. My Gear builds the view that is picked, a row of the slot's side for
--      each line it has, and the backup set, the spec row and the dress-up
--      model only once they show.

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

suite.done()
