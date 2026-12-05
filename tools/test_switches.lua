-- Switches, pick bars and toggle chips (UI/Widgets.lua), and Settings built
-- from them: no check box left on a page, a click anywhere on a row flips
-- its switch, and every control still reads and writes its own setting.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("switches")

local ns = env.Load()
local Widgets, SettingsUI = ns.Widgets, ns.SettingsUI
local parent = CreateFrame("Frame", nil, UIParent)
-- A click runs OnClick, as the game's Button:Click does.
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end

--------------------------------------------------------------------------------
-- The switch takes a check box's calls
--------------------------------------------------------------------------------

local told = {}
local switch = Widgets.CreateSwitch(parent, nil, function(on) told[#told + 1] = on end, false)
suite.check("a switch starts as asked", switch:GetChecked() == false and switch.isSwitch)
suite.check("with no word beside it, it is just the pill", switch:GetWidth() == Widgets.SWITCH_WIDTH)
Click(switch)
suite.check("a click turns it on and says so", switch:GetChecked() == true and told[1] == true)
switch:SetChecked(false)
suite.check("SetChecked says nothing", switch:GetChecked() == false and #told == 1)
switch:SetDisabled(true)
Click(switch)
suite.check("a disabled switch ignores clicks", switch:GetChecked() == false and #told == 1)

local named = Widgets.CreateSwitch(parent, "Show Descriptions", nil, true)
suite.check("a switch with words is wider", named:GetWidth() > Widgets.SWITCH_WIDTH and named.label ~= nil)

--------------------------------------------------------------------------------
-- Toggle chips
--------------------------------------------------------------------------------

local picked
local chip = Widgets.CreateToggleChip(parent, "Vendors", function(on) picked = on end, true)
local chip2 = Widgets.CreateToggleChip(parent, "Mailboxes", nil, false)
Click(chip)
suite.check("a chip turns off on a click", chip:GetChecked() == false and picked == false)
local right = Widgets.PlaceChips(parent, { chip, chip2 }, 10, -2, 6)
suite.check("chips sit side by side", right == 10 + chip:GetWidth() + 6 + chip2:GetWidth())

--------------------------------------------------------------------------------
-- The pick bar takes a drop-down's opts and calls
--------------------------------------------------------------------------------

local names = { [0] = "Off", "Shift", "Always" }
local value
local bar = Widgets.CreatePickBar(parent, {
    min = 0, max = 2, step = 1, value = 1,
    format = function(i) return names[i] end,
    onChange = function(i) value = i end,
})
suite.check("three short words make a pick bar", bar.isPickBar and #bar.segments == 3)
suite.check("it shows the pick", bar:GetValue() == 1 and bar.text:GetText() == "Shift")
Click(bar.segments[3])
suite.check("a click on a choice picks it", bar:GetValue() == 2 and value == 2)
bar:SetValue(0, true)
suite.check("SetValue silent says nothing", bar:GetValue() == 0 and value == 2)
bar:SetEnabled(false)
Click(bar.segments[2])
suite.check("greyed out, a click does nothing", bar:GetValue() == 0 and not bar:IsEnabled())
local wide = bar:GetWidth()
bar:SetWidth(400)
suite.check("a caller's width leaves it as wide as its words", bar:GetWidth() == wide)

local many = Widgets.CreatePickBar(parent, { min = 1, max = 6, step = 1, value = 1 })
suite.check("six choices keep the drop-down", not rawget(many, "isPickBar") and many.Toggle ~= nil)
local long = Widgets.CreatePickBar(parent, { min = 1, max = 2, step = 1, value = 1,
    format = function(i) return ("A very long choice name number %d"):format(i) end })
suite.check("words too wide keep the drop-down", not rawget(long, "isPickBar"))

-- A pick bar in a drop-down's place takes CreateDropdown's arguments.
local said
local drop = Widgets.CreatePickDropdown(parent, {
    { text = "Off", value = "off" }, { text = "Shift", value = "shift" }, { text = "Always", value = "always" },
}, function(v) said = v end, { placeholder = "Mixed" })
suite.check("short options make a pick bar", rawget(drop, "isPickBar") and drop:GetValue() == nil)
suite.check("no pick shows the placeholder", drop.text:GetText() == "Mixed")
Click(drop.segments[2])
suite.check("a click picks and says so", drop:GetValue() == "shift" and said == "shift")
drop:SetValue("always")
suite.check("SetValue says nothing", drop:GetValue() == "always" and said == "shift")
drop:SetOptions({ { text = "Shift", value = "shift" }, { text = "Always", value = "always" } })
suite.check("new options keep the pick", drop:GetValue() == "always" and drop.segments[3]:IsShown() == false)
local plain = Widgets.CreatePickDropdown(parent, {
    { text = "One", value = 1 }, { text = "Two", value = 2 }, { text = "Three", value = 3 },
    { text = "Four", value = 4 }, { text = "Five", value = 5 },
}, nil, {})
suite.check("five options keep the drop-down", not rawget(plain, "isPickBar"))

--------------------------------------------------------------------------------
-- Settings: switches everywhere, and a row click flips its switch
--------------------------------------------------------------------------------

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
ns.HandleSlash("settings")

-- Every page Equipment has on the one Settings window, and the All Addons pages.
local rows = {}
for _, addon in ipairs({ "equipment", "all" }) do
    for _, page in ipairs(ns.OneSettings.hub.entries[addon] and ns.OneSettings.hub.entries[addon].pages
        or ns.OneSettings.ALL_PAGES) do
        local _, list = env.SettingsRows(ns, addon, page.key)
        for _, row in ipairs(list) do rows[#rows + 1] = row end
    end
end
suite.check("the Settings pages have rows", #rows > 10, #rows)

local boxes, switches = 0, 0
for _, row in ipairs(rows) do
    for _, control in ipairs(env.Descendants(row.frame)) do
        if type(control) == "table" and control.GetChecked and rawget(control, "checked") ~= nil then
            if rawget(control, "isSwitch") then switches = switches + 1 else boxes = boxes + 1 end
        end
    end
end
suite.check("no check box is left in Settings", boxes == 0 and switches > 0, boxes .. " boxes")

local flipped = 0
for _, entry in ipairs(rows) do
    local row = entry.frame
    local own = rawget(row, "rowSwitch")
    if own and not own.disabled and flipped == 0 then
        local before = own:GetChecked()
        row:GetScript("OnMouseUp")(row, "LeftButton")
        suite.check("a click on the row flips its switch", own:GetChecked() == not before)
        row:GetScript("OnMouseUp")(row, "RightButton")
        suite.check("a right click leaves it", own:GetChecked() == not before)
        row:GetScript("OnMouseUp")(row, "LeftButton")
        suite.check("and a second click puts it back", own:GetChecked() == before)
        flipped = flipped + 1
    end
end
suite.check("rows with a switch were found", flipped == 1)

suite.done()
