-- The one Settings window (UI/OneSettings.lua, 2026-12-04): three columns,
-- the emblem, the All Addons pages, and Equipment's rows there. Every row
-- writes the saved key it always has.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("onesettings")

local ns = env.Load()
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

local One = ns.OneSettings
suite.check("the shared file loaded", One ~= nil and One.FILE_VERSION == 10)
suite.check("Equipment joined", One.hub.entries["equipment"] ~= nil and One.hub.entries["equipment"].name == "Equipment")
suite.check("this copy draws the window", One.Drawer().api == One)

local Window = One.Window
One:Open()
suite.check("it opens on All Addons", Window.addon == "all")
suite.check("at the mockup's size", Window.frame:GetWidth() == 940 and Window.frame:GetHeight() == 580,
    tostring(Window.frame:GetWidth()) .. "x" .. tostring(Window.frame:GetHeight()))

local addonWords = {}
for _, item in ipairs(Window.addonItems) do
    if item:IsShown() ~= false then addonWords[#addonWords + 1] = item.text:GetText() end
end
suite.check("the left column lists All Addons and Equipment",
    table.concat(addonWords, ",") == "All Addons,Equipment", table.concat(addonWords, ","))

local pageKeys = {}
for _, item in ipairs(Window.pageItems) do pageKeys[#pageKeys + 1] = item.key end
suite.check("the All Addons pages, in order", table.concat(pageKeys, " ") == "visual panels arrows tooltips sounds whatsnew about", table.concat(pageKeys, " "))

local function Labels(addon, page)
    local content = Window:Content(addon, page)
    local list = {}
    for _, row in ipairs(content.kit.rows) do list[#list + 1] = row.label end
    return list, content
end

local function Has(list, label)
    for _, each in ipairs(list) do if each == label then return true end end
    return false
end

local function Control(addon, page, label)
    local content = Window:Content(addon, page)
    for _, row in ipairs(content.kit.rows) do
        if row.label == label then return row.frame.control end
    end
end

local panels = Labels("all", "panels")
for _, label in ipairs({ "All Addons in One Window:", "One Minimap Button:", "Window Size:", "Folded Windows:",
        "Motion:", "Window Locations:", "Equipment Settings:" }) do
    suite.check("Panels has " .. label, Has(panels, label), table.concat(panels, ","))
end
local arrows = Labels("all", "arrows")
for _, label in ipairs({ "Lead Me There:", "Use Teleports:", "Walk Around Danger:",
        "Trail on Minimap:", "Lead Me to My Body:", "Arrow Size:" }) do
    suite.check("Arrows has " .. label, Has(arrows, label), table.concat(arrows, ","))
end

-- Visual Styles: Glass, Gold Frame and Game; Colors only with Gold Frame
-- (2026-12-17). A pick there answers the one-time card about glass.
do
    Window:ShowPage("all", "visual")
    local function Row(label)
        local content = Window:Content("all", "visual")
        for _, row in ipairs(content.kit.rows) do
            if row.label == label then return row.frame end
        end
    end
    local style = Row("Window Style:")
    suite.check("Window Style is on Visual Styles", style ~= nil)
    suite.check("Colors is there", Row("Colors:") ~= nil)
    local pick = style.control
    pick.choose("glass")
    suite.check("Glass writes windowStyle", ns.db.windowStyle == "glass", tostring(ns.db.windowStyle))
    suite.check("and answers the card", ns.SharedChoices:Look("glass") == "tried")
    suite.check("Colors hides with Glass", Row("Colors:"):IsShown() == false)
    pick.choose("titanforged")
    suite.check("Gold Frame writes windowStyle", ns.db.windowStyle == "titanforged")
    suite.check("and keeps the look", ns.SharedChoices:Look("glass") == "kept")
    suite.check("Colors shows with Gold Frame", Row("Colors:"):IsShown() ~= false)
    pick.choose("blizzard")
    suite.check("Game writes windowStyle", ns.db.windowStyle == "blizzard")
    suite.check("Colors hides with Game", Row("Colors:"):IsShown() == false)
    pick.choose("titanforged")
end

-- The shared rows write this addon's own saved keys.
Window:ShowPage("all", "arrows")
suite.check("without TomTom or Polestar there is no Arrow pick", not Has(Labels("all", "arrows"), "Arrow:"))
_G.TomTom = { AddWaypoint = function() return {} end, RemoveWaypoint = function() end }
for id in pairs(Window.contents) do if tostring(id):find("arrows", 1, true) then Window.contents[id] = nil end end
Window:ShowPage("all", "arrows")
local arrowBy = Control("all", "arrows", "Arrow:")
suite.check("with TomTom the Arrow pick shows", arrowBy ~= nil)
arrowBy.choose("ours")
suite.check("Arrow: Blackthornes writes arrowBy and unticks useTomTom", ns.db.arrowBy == "ours" and ns.db.useTomTom == false)
arrowBy.choose("tomtom")
suite.check("Arrow: TomTom ticks useTomTom", ns.db.arrowBy == "tomtom" and ns.db.useTomTom == true)
_G.TomTom = nil
local size = Control("all", "arrows", "Arrow Size:")
size.choose(75)
suite.check("Arrow Size writes questArrowSize", ns.db.questArrowSize == 75, tostring(ns.db.questArrowSize))

Window:ShowPage("all", "sounds")
local mute = Control("all", "sounds", "Mute All Sounds:")
local wasMuted = ns.Muted and ns.Muted() == true
mute:GetScript("OnClick")(mute)
suite.check("Mute All Sounds flips the mute", (ns.Muted() == true) == not wasMuted)
mute:GetScript("OnClick")(mute)

-- Equipment's tooltip lines, each Off, Shift or Always.
local tips = Labels("all", "tooltips")
for _, label in ipairs({ "Tooltip Line:", "Why It's Better:", "Random Roll Names:", "Upgrades for Alts:", "Best Enchant:" }) do
    suite.check("Tooltips has Equipment's " .. label, Has(tips, label), table.concat(tips, ","))
end
Window:ShowPage("all", "tooltips")
local line = Control("all", "tooltips", "Tooltip Line:")
line.choose(ns.TooltipShift.OFF)
suite.check("Tooltip Line Off writes tooltipLine", ns.db.tooltipLine == false)
line.choose(ns.TooltipShift.ALWAYS)
suite.check("Tooltip Line Always turns it back on", ns.db.tooltipLine ~= false)

-- Window Size writes the Equipment window's own size.
Window:ShowPage("all", "panels")
Control("all", "panels", "Window Size:"):SetValue(120)
suite.check("Window Size writes finderScale", ns.db.finderScale == 120, tostring(ns.db.finderScale))

-- The emblem turns only while Motion is Full.
suite.check("the emblem is built", Window.emblem ~= nil and Window.emblem.ring ~= nil)
ns.Motion.SetLevel("off")
suite.check("Motion Off: the ring sits still", One.MayTurn() == false)
ns.Motion.SetLevel("full")
suite.check("Motion Full: the ring turns", One.MayTurn() == true)

-- The one window's gear opens the All Addons pages here.
Window:Hide()
ns.SettingsUI:ShowAllAddons()
suite.check("the gear opens the one Settings window", Window.frame:IsShown() ~= false and Window.addon == "all")

-- Step 4: Equipment's own pages. A page is built inside a pcall, so one
-- that stops part way shows only as missing rows.
local entry = One.hub.entries["equipment"]
local keys = {}
for _, page in ipairs(entry.pages or {}) do keys[#keys + 1] = page.key end
suite.check("Equipment lists its five pages", table.concat(keys, " ") == "gear weights quest characters panels",
    table.concat(keys, " "))
local last = { gear = "Backup Weapon Set:", quest = "Hide Game's Tracker:", panels = "Upgrade Quest:" }
local onPage = {}
for _, key in ipairs(keys) do
    Window:ShowPage("equipment", key)
    local rows = Labels("equipment", key)
    if last[key] then
        suite.check("the " .. key .. " page builds to its last row", rows[#rows] == last[key], tostring(rows[#rows]))
    end
    for _, label in ipairs(rows) do onPage[key .. ":" .. label] = true end
end
-- The list pages draw their module's list into the page.
for _, key in ipairs({ "weights", "characters" }) do
    local copy = ns.OnePages[key]
    suite.check("the " .. key .. " page draws its list", copy ~= nil and copy.frame and copy.frame ~= rawget(ns.WeightsPage, "frame")
        and copy.frame ~= rawget(ns.CharactersPage, "frame"))
    local content = Window:Content("equipment", key)
    -- No footer notes under either list since the cleaner screens pass:
    -- the page is its heading and rows (an empty list keeps one line).
    suite.check("the " .. key .. " page is as tall as its list",
        content.kit.y >= (copy.frame.fixedHeight or copy.frame:GetHeight() or 0) and content.kit.y > 60,
        tostring(content.kit.y))
end

-- Step 5: the old pages are gone; the old ways in open the one window on
-- the page that holds their rows now.
Window:Hide()
ns.SettingsUI:Show()
suite.check("Settings opens Equipment's pages", ns.SettingsUI:IsShown() and Window.addon == "equipment")
ns.SettingsUI:Show("general")
suite.check("the old Windows page opens Panels", Window.addon == "equipment" and Window.page == "panels", tostring(Window.page))
ns.SettingsUI:Show("tooltips")
suite.check("the old Tooltips page opens All Addons' Tooltips", Window.addon == "all" and Window.page == "tooltips")
ns.SettingsUI:Show("quest")
suite.check("the old Upgrade Quest page opens its page", Window.addon == "equipment" and Window.page == "quest")
ns.HandleSlash("settings")
suite.check("/beq settings closes it", not ns.SettingsUI:IsShown())
ns.HandleSlash("settings")
suite.check("and opens it again", ns.SettingsUI:IsShown())
ns.GearWindow:Open("settings")
suite.check("the Equipment window's Settings tab key opens it too", ns.SettingsUI:IsShown())

local grid = { "Upgrade Arrows:", "Sell Coin on Bag Gear:", "Take Reward Button:", "Upgrades in Chat:", "Level-Up Card:",
    "Character Sheet:", "Upgrade Banner:", "Upgrade Tracker:", "Map Pins:", "Upgrade Quest:", "Quest Arrow:",
    "Class Training:", "Show My Character:", "Show My Bags:", "Upgrades on Others:", "Put On Upgrades:", "Ask at Dungeon Doors:",
    "Backup Weapon Set:" }
for _, label in ipairs(grid) do suite.check("Gear has the old grid's " .. label, onPage["gear:" .. label] == true) end

-- Rows write the keys they always have.
Window:ShowPage("equipment", "gear")
local coins = Control("equipment", "gear", "Sell Coin on Bag Gear:")
ns.db.bagSellCoins = nil
Window:ShowPage("equipment", "gear")
coins:GetScript("OnClick")(coins)
suite.check("Sell Coin on Bag Gear writes bagSellCoins", ns.db.bagSellCoins == false)
local others = Control("equipment", "gear", "Upgrades on Others:")
others:GetScript("OnClick")(others)
suite.check("Upgrades on Others writes otherPlayersGear", ns.db.otherPlayersGear == true)
Window:ShowPage("equipment", "quest")
local tracked = Control("equipment", "quest", "Tracked Only:")
tracked:GetScript("OnClick")(tracked)
suite.check("Tracked Only writes questLogTrackedOnly", ns.db.questLogTrackedOnly == true)

-- What's New: Open only opens; a second click leaves the window up.
Window:ShowPage("all", "whatsnew")
local newsButton
for _, row in ipairs(Window:Content("all", "whatsnew").kit.rows) do
    if row.label == "What's New:" then newsButton = row.frame.control end
end
local newsOwner = ns.WhatsNew.Owner()
if newsOwner.frame then newsOwner.frame:Hide() end
newsOwner.closing = nil
if newsButton then
    newsButton:GetScript("OnClick")(newsButton)
    newsButton:GetScript("OnClick")(newsButton)
    suite.check("What's New: Open opens the window", newsOwner.frame and newsOwner.frame:IsShown())
    newsButton:GetScript("OnClick")(newsButton)
    suite.check("a second click leaves it open", newsOwner.frame:IsShown() == true and not newsOwner.closing)
else
    suite.check("the What's New Open button was found", false)
end

-- Find a Setting: rows used again, and no row its page hides.
dofile(lfs_cwd .. "/tools/findsetting.lua")(ns, suite.check)

suite.done()
