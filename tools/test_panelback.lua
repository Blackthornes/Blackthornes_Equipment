-- The quest panel comes back, and How You Gear Up keeps its true name
-- (bug pass, 2026-12-21).
--
-- 1. With "Panel: Show" switched off on the Upgrade Quest tab, every way
--    that brings the upgrade quest back said "follow the steps on the quest
--    panel" and showed no panel. Set Default left it off too.
-- 2. With a style that sets Solo Quests Only picked, turning Solo Quests
--    Only off in Settings or on Find Upgrades left the style's name up. The
--    quest tab and the panel's menu already went back to Anything.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("panelback")

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER" end
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then pcall(module.OnEnable, module) end
end
local Panel, Quest, Finder = ns.SmallPanel, ns.UpgradeQuest, ns.Finder

-- 1.
Quest:TurnOn()
suite.check("the quest on shows its panel", Panel:Wanted() == true)
Panel:SetOff(true)
suite.check("Panel: Show off puts it away", Panel:Wanted() == false and Panel:IsOff())
Quest:TurnOff()
Quest:TurnOn()
suite.check("bringing the quest back brings its panel back", Panel:Wanted() == true and not Panel:IsOff())
Panel:SetOff(true)
Quest:TurnOn()
suite.check("and so does asking for it while it is on", Panel:Wanted() == true)

Panel:SetOff(true)
ns.SettingsUI:RestoreDefaults()
suite.check("Set Default turns Panel: Show back on", ns.db.questPanelOff == nil, tostring(ns.db.questPanelOff))
ns.db.settingsRestored = nil

-- 2.
for _, style in ipairs({ "nodungeon", "quick" }) do
    Quest:SetStyle(style)
    suite.check(style .. " sets Solo Quests Only", Finder:SoloOnly() == true and Quest:Style().key == style)
    Finder:SetSoloOnly(false)
    suite.check(style .. ": Solo Quests Only off anywhere reads Anything", Quest:Style().key == "anything",
        Quest:Style().key)
end
Quest:SetStyle("dungeon")
Finder:SetSoloOnly(true)
Finder:SetSoloOnly(false)
suite.check("a style that never set it keeps its name", Quest:Style().key == "dungeon", Quest:Style().key)
Quest:SetStyle("nodungeon")
Finder:SetSoloOnly(true)
suite.check("turning it on again changes no style", Quest:Style().key == "nodungeon")
Quest:SetStyle("anything")
suite.check("picking Anything turns Solo Quests Only off", Finder:SoloOnly() == false)

suite.done()
