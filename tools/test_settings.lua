-- The settings window.
--
-- What matters is that every way in opens it, that each control changes the
-- same saved value its chat command does, and that the page shows what is
-- saved rather than what it last drew.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("settings")

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER" end

local SettingsUI = ns.SettingsUI

-- A client with retail's Settings API, recording what is registered.
local registered = {}
_G.Settings = {
    RegisterCanvasLayoutCategory = function(panel, name) return { panel = panel, name = name } end,
    RegisterAddOnCategory = function(category) registered[#registered + 1] = category end,
}

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

suite.check("it is listed under the game's AddOns options",
    registered[1] and registered[1].name == "Blackthornes Equipment")

-- Ways in: all open the one Settings window (UI/OneSettings.lua) on
-- Equipment's pages.
ns.HandleSlash("settings")
suite.check("/beq settings opens it", SettingsUI:IsShown() and ns.OneSettings.Window.addon == "equipment")
ns.HandleSlash("settings")
suite.check("and closes it", not SettingsUI:IsShown())
ns.HandleSlash("options")
suite.check("/beq options works too", SettingsUI:IsShown())
suite.check("options is not listed twice in help",
    not (function()
        for _, name in ipairs(ns.commandOrder) do
            if name == "options" or name == "config" then return true end
        end
    end)())
SettingsUI:Hide()

local function Control(addon, page, label) return env.SettingsControl(ns, addon, page, label) end

-- The Main Spec pick.
local spec = Control("equipment", "gear", "Main Spec:")
suite.check("the spec starts on Auto", spec:GetValue() == "auto", tostring(spec:GetValue()))
local specRow = env.SettingsRows(ns, "equipment", "gear")["Main Spec:"]
suite.check("and says what Auto means now", tostring(rawget(specRow, "hover")):find("Beast Mastery until your talents", 1, true),
    tostring(rawget(specRow, "hover")))
spec.choose("marks")
suite.check("picking Marksmanship picks it", ns.charDB.spec == "marks", ns.charDB.spec)
suite.check("and the hover says it was picked", tostring(rawget(specRow, "hover")):find("because you picked it", 1, true))
ns.HandleSlash("spec sv")
spec = Control("equipment", "gear", "Main Spec:")
suite.check("/beq spec while it is open moves the pick", ns.charDB.spec ~= "marks" and spec:GetValue() == ns.charDB.spec,
    tostring(spec:GetValue()))
spec.choose("auto")
suite.check("back to Auto clears the pick", ns.charDB.spec == nil)

-- Every verdict can change with the spec: quest rewards and Tradeskills'
-- arrows are drawn again too, not only the bag arrows.
local asked, rewards = 0, 0
_G.BlackthornesTS = { Upgrades = { RedrawSoon = function() asked = asked + 1 end } }
local QuestRefresh = ns.QuestRewards.Refresh
ns.QuestRewards.Refresh = function(...) rewards = rewards + 1; return QuestRefresh(...) end
local function Told() return ("%d/%d"):format(asked, rewards) end
spec.choose("beast")
suite.check("picking a spec redraws quest rewards and Tradeskills' arrows",
    asked == 1 and rewards == 1, Told())
ns.HandleSlash("spec mm")
suite.check("and so does /beq spec", asked == 2 and rewards == 2, Told())
ns.HandleSlash("spec auto")
suite.check("and /beq spec auto", asked == 3 and rewards == 3 and ns.charDB.spec == nil, Told())
ns.QuestRewards.Refresh = QuestRefresh
_G.BlackthornesTS = nil

-- Motion: Full until picked, so nobody's windows change.
local motion = Control("all", "panels", "Motion:")
suite.check("motion starts at Full", ns.Motion.Level() == "full" and motion:GetValue() == "full")
motion.choose("subtle")
suite.check("Less is kept", ns.db.effectsLevel == "subtle" and ns.Motion.Level() == "subtle")
motion.choose("off")
suite.check("Off is kept", ns.db.effectsLevel == "off" and ns.Motion.Level() == "off")
motion.choose("full")
suite.check("Full saves nothing", ns.db.effectsLevel == nil and ns.Motion.Level() == "full")

-- Debug, the speed check and the client check are typed only (the owner,
-- 2026-10-23): no row for them, and help leaves them out.
local everyLabel = {}
for _, page in ipairs(ns.OneSettings.hub.entries.equipment.pages) do
    for label in pairs(env.SettingsRows(ns, "equipment", page.key)) do everyLabel[label] = true end
end
suite.check("there is no debug or minimap row", not everyLabel["Debug:"] and not everyLabel["Probe:"]
    and not everyLabel["Minimap Button:"])
ns.HandleSlash("debug")
suite.check("/beq debug turns debug on", ns.db.debug == true)
ns.HandleSlash("debug off")
suite.check("/beq debug off turns it off", ns.db.debug == false)
local listed = {}
for _, name in ipairs(ns.commandOrder) do listed[name] = true end
suite.check("help leaves out debug, probe and perf",
    not listed.debug and not listed.probe and not listed.perf
    and ns.commands.debug and ns.commands.probe and ns.commands.perf)

-- The sister note (Core/SisterNote.lua), now on All Addons.
local sisters = Control("all", "whatsnew", "Sister Addons:")
suite.check("Sister Addons starts on", sisters and sisters:GetChecked())
env.Click(sisters)
suite.check("a click turns the note off", ns.db.sisterNote == false)
ns.HandleSlash("sisters")
ns.OneSettings:Refresh()
suite.check("/beq sisters turns it back on", ns.db.sisterNote == true and sisters:GetChecked())

-- The verdict switches.
local tooltip = Control("all", "tooltips", "Tooltip Line:")
local arrows = Control("equipment", "gear", "Upgrade Arrows:")
local chat = Control("equipment", "gear", "Upgrades in Chat:")
suite.check("the tooltip line starts on Always", tooltip:GetValue() == 2, tooltip:GetValue())
suite.check("the bag arrows start on", arrows:GetChecked())
env.Click(arrows)
suite.check("a click switches the arrows off", ns.db.bagArrows == false, ns.db.bagArrows)
tooltip.choose(0)
suite.check("and Off turns the tooltip line off", ns.db.tooltipLine == false, ns.db.tooltipLine)
suite.check("upgrades in chat start on", chat:GetChecked())
env.Click(chat)
suite.check("a click switches the chat line off", ns.db.upgradeChat == false, ns.db.upgradeChat)

-- The command buttons run their commands.
local ran = {}
local realSlash = ns.HandleSlash
ns.HandleSlash = function(text) ran[#ran + 1] = text end
for _, row in ipairs({ { "equipment", "quest", "Quest Log:" }, { "equipment", "quest", "Next Place:" } }) do
    env.Click(Control(row[1], row[2], row[3]))
end
ns.HandleSlash = realSlash
suite.check("the command buttons run their commands",
    table.concat(ran, ",") == "quest log,arrow next", table.concat(ran, ","))

-- Mute All Sounds: the switch, the command and every sister agree.
local mute = Control("all", "sounds", "Mute All Sounds:")
suite.check("Mute All Sounds starts off", not ns.Muted() and not mute:GetChecked())
env.Click(mute)
suite.check("on, every Blackthornes sound is muted", ns.Muted() == true
    and ns.db.muteSounds == true and type(ns.db.muteSoundsAt) == "number")
ns.HandleSlash("mute off")
suite.check("/beq mute off plays them again", ns.Muted() == false and ns.db.muteSounds == false)
ns.HandleSlash("mute")
suite.check("/beq mute alone flips it", ns.Muted() == true)
ns.HandleSlash("mute off")
suite.check("and back off", ns.Muted() == false)

-- Every command registered has a control here, but for the ones that are
-- typed only (the owner, 2026-10-15): commands that only list things in
-- chat, or only do what a panel already has a button for. The window's
-- own tabs stand for window, find, dungeons, loot and training.
local covered = { sisters = true, whatsnew = true,
    window = true, find = true, quest = true, arrow = true,
    spec = true, weights = true,
    settings = true, weapons = true, training = true, skip = true, autoequip = true,
    dungeons = true, loot = true, mute = true, windows = true,
    -- My Gear's Switch Gear button (Logic/SwitchGear.lua).
    swap = true,
}
local typedOnly = { bags = true, tracked = true, help = true, welcome = true }
for _, name in ipairs(ns.commandOrder) do
    suite.check("/beq " .. name .. " has a button or a tab, or is typed only",
        covered[name] == true or typedOnly[name] == true)
end
suite.check("the chat-only commands still work", ns.commands.bags and ns.commands.tracked
    and ns.commands.help and ns.commands.training)

-- Window Locations.
ns.db.finderX = 400
SettingsUI:ResetPositions()
suite.check("Set Default forgets where it was dragged", ns.db.finderX == nil)
ns.db.finderX = 400
ns.commands.windows.fn("reset")
suite.check("/beq windows reset does the same", ns.db.finderX == nil)
suite.check("and says so", env.chat[#env.chat]:find("Every window is back in its first spot.", 1, true) ~= nil, env.chat[#env.chat])

-- The share switch on All Addons' Sharing page shows only in North
-- America, off until turned on.
suite.check("no share switch outside North America",
    env.SettingsRows(ns, "all", "sharing")["Share your data with Blackthornes to improve the Equipment AddOn."] == nil)
_G.GetCurrentRegion = function() return 1 end
ns.OneSettings.Window.contents["all:sharing"] = nil
local share = Control("all", "sharing", "Share your data with Blackthornes to improve the Equipment AddOn.")
suite.check("a share switch in North America", share ~= nil)
suite.check("off at first", share and not share:GetChecked())
if share then env.Click(share) end
suite.check("turning it on turns sharing on", ns.db.shareData == true)
_G.GetCurrentRegion = nil

-- A client with neither options API still loads.
_G.Settings = nil
-- The done banner belongs to the upgrade quest: dim while that is off.
ns.UpgradeQuest:SetEnabled(false)
local doneBanner = Control("equipment", "gear", "Upgrade Quest Done Banner:")
suite.check("the done banner is dim without the quest", doneBanner.disabled == true and ns.db.upgradeDoneBanner == true)
local questSwitch = Control("equipment", "gear", "Upgrade Quest:")
questSwitch:GetScript("OnClick")(questSwitch)
suite.check("and wakes with it", doneBanner.disabled == false)
doneBanner:GetScript("OnClick")(doneBanner)
suite.check("a click turns it off", ns.db.upgradeDoneBanner == false)

local ns2 = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER" end
suite.check("no options API is not an error", ns2.SettingsUI:RegisterGameOptions() == false)

suite.done()
