-- Switches, toggle chips and glass check boxes at Larger text
-- (UI/Widgets.lua, UI/GlassLook.lua): each is as wide as its own words drawn
-- at the Text Size picked, so no knob or groove sits on them.
--
-- Words measured before the save is read (a width worked out while a file
-- loads) are measured at Normal size. A switch sized from that measure came
-- out too narrow at Larger text and the next knob sat on its words, as it
-- did in Tradeskills (2026-12-18).

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("switchtextsize")

local ADDON = "equipment"
local SWITCH_WORDS = "Show Descriptions:"
local CHIP_WORDS = "Mailboxes"
local BOX_WORDS = "Show Finished"

--- A fresh game at Larger text. `early` is measured before the save is
--- read, as a file can while it loads.
local function Game(early)
    env.sizedFonts = true
    local ns = env.Load()
    local db = ns.db
    if early then
        ns.db = nil
        for _, words in ipairs(early) do ns.Theme.TextWidth("small", words) end
        ns.db = db
    end
    db.textSize = "larger"
    suite.check("the save's Larger text is read", ns.Theme.TextStep() == 2, ns.Theme.TextStep())
    return ns
end

--- A switch with words is as wide as its track and its words; a chip is
--- as wide as its words and its two ends.
local function CheckFits(where, Widgets, control)
    local words = control.label:GetStringWidth()
    if rawget(control, "box") then
        local need = Widgets.SWITCH_WIDTH + 6 + words
        suite.check(where .. ": a switch is as wide as its track and its words: " .. control.label:GetText(),
            control:GetWidth() >= need, ("%s, needs %s"):format(tostring(control:GetWidth()), tostring(need)))
    else
        local need = words + 22
        suite.check(where .. ": a chip is as wide as its words: " .. control.label:GetText(),
            control:GetWidth() >= need, ("%s, needs %s"):format(tostring(control:GetWidth()), tostring(need)))
    end
end

--------------------------------------------------------------------------------
-- Words measured before the save was read
--------------------------------------------------------------------------------

do
    local ns = Game({ SWITCH_WORDS, CHIP_WORDS, BOX_WORDS .. ":" })
    local Theme, Widgets = ns.Theme, ns.Widgets
    local parent = CreateFrame("Frame", nil, UIParent)
    local switch = Widgets.CreateSwitch(parent, SWITCH_WORDS, nil, false)
    suite.check("a switch's words are drawn at Larger text",
        rawget(switch.label, "_fontSize") == Theme.sizes.small and Theme.sizes.small == Theme.BASE_SIZES.small + 2)
    CheckFits("measured early", Widgets, switch)
    CheckFits("measured early", Widgets, Widgets.CreateToggleChip(parent, CHIP_WORDS, nil, true))

    -- In glass a check box is a switch named first: its groove starts
    -- after its name (UI/GlassLook.lua).
    local box = ns.GlassLook.CheckboxSwitch(parent, BOX_WORDS, nil, true)
    local point = rawget(box.box, "_point")
    local at, words = point and point[4], box.label:GetStringWidth()
    suite.check("measured early: a glass check box's groove starts after its name",
        type(at) == "number" and words > 0 and at >= words, ("%s, needs %s"):format(tostring(at), tostring(words)))
end

--------------------------------------------------------------------------------
-- Every switch and chip on the Settings pages
--------------------------------------------------------------------------------

do
    local ns = Game()
    local made = {}
    for _, name in ipairs({ "CreateSwitch", "CreateToggleChip" }) do
        local real = ns.Widgets[name]
        ns.Widgets[name] = function(...)
            local control = real(...)
            made[#made + 1] = control
            return control
        end
    end
    for _, module in ipairs(ns.moduleOrder) do
        if module.OnEnable then module:OnEnable() end
    end
    ns.HandleSlash("settings")
    for _, addon in ipairs({ ADDON, "all" }) do
        for _, page in ipairs(ns.OneSettings.hub.entries[addon] and ns.OneSettings.hub.entries[addon].pages
            or ns.OneSettings.ALL_PAGES) do
            env.SettingsRows(ns, addon, page.key)
        end
    end
    local named = 0
    for _, control in ipairs(made) do
        -- Words set when it was made; a row that names its switch later
        -- holds its words on the row instead.
        local label = rawget(control, "label")
        if label and (label:GetText() or "") ~= "" then
            named = named + 1
            CheckFits("Settings", ns.Widgets, control)
        end
    end
    suite.check("the Settings pages have switches with words", named > 0, named)
end

env.sizedFonts = nil
suite.done()
