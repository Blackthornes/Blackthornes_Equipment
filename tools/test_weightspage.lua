-- The Stat Weights page of Settings (UI/WeightsPage.lua): opens on the spec
-- gear is judged by, steps and typed values land in the saved weights,
-- reset puts them back, and nothing is cut off.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("weightspage")

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER" end

local Weights = ns.Weights

ns.HandleSlash("weights")
-- The one Settings window draws a copy of the page (UI/SettingsOnePages.lua).
local WeightsUI = ns.OnePages.weights
suite.check("/beq weights opens Settings on Stat Weights", WeightsUI ~= nil and ns.SettingsUI:IsShown()
    and ns.OneSettings.Window.addon == "equipment" and ns.OneSettings.Window.page == "weights")
suite.check("there is no window of its own", ns.WeightsUI == nil and _G.BlackthornesEquipmentWeights == nil)
suite.check("on the player's class", WeightsUI.class == "HUNTER", WeightsUI.class)
suite.check("and the spec gear is judged by", WeightsUI.spec == "beast", WeightsUI.spec)
suite.check("the class picker reads Hunter",
    WeightsUI.classPicker.text:GetText() == "Hunter", WeightsUI.classPicker.text:GetText())
suite.check("the spec picker reads Beast Mastery",
    WeightsUI.specPicker.text:GetText() == "Beast Mastery", WeightsUI.specPicker.text:GetText())
suite.check("the status says the built-in weights are in use",
    WeightsUI.status:GetText():find("uses the built-in weights", 1, true), WeightsUI.status:GetText())
suite.check("the status keeps one sentence",
    not WeightsUI.status:GetText():find("judged by this spec", 1, true), WeightsUI.status:GetText())
suite.check("no notes under the rows", rawget(WeightsUI, "hint") == nil and rawget(WeightsUI, "goldHint") == nil)
suite.check("there is nothing to reset yet", not WeightsUI.reset:IsShown())

-- Picks an option the way a click does: open the menu, click its line.
local function Pick(dropdown, value)
    dropdown:Toggle()
    for _, entry in ipairs(dropdown.entries) do
        if entry.option and entry.option.value == value then
            entry:GetScript("OnClick")(entry)
            return
        end
    end
    error("no option " .. tostring(value))
end

-- Every stat and weapon kind as a row: a row is made when first listed,
-- so the ones no list has asked for yet are made here.
local function EveryRow(page, order)
    local rows = {}
    for _, list in ipairs({ order, page.typeEntries }) do
        for _, entry in ipairs(list) do rows[#rows + 1] = page:BuildRow(entry) end
    end
    return rows
end

local function Row(key)
    for _, row in ipairs(WeightsUI.rows) do
        if row.entry.key == key then return row end
    end
end

-- Which stats are listed.
suite.check("a hunter sees agility", Row("agility"):IsShown())
suite.check("but not spell power", Row("spellPower") == nil)
local function Listed(list)
    for _, row in ipairs(list) do if not row:IsShown() then return false end end
    return #list > 0
end
suite.check("only the rows listed are made", Listed(WeightsUI.rows) and Listed(WeightsUI.typeRows)
    and #WeightsUI.rows < #Weights.STAT_ORDER, #WeightsUI.rows)
WeightsUI.allStats:GetScript("OnClick")(WeightsUI.allStats)
suite.check("every stat shows them all", Row("spellPower"):IsShown())
do
    local inOrder = #WeightsUI.rows == #Weights.STAT_ORDER
    for index, entry in ipairs(Weights.STAT_ORDER) do
        inOrder = inOrder and WeightsUI.rows[index].entry == entry
    end
    suite.check("in the order of the list", inOrder, #WeightsUI.rows)
end
WeightsUI.allStats:GetScript("OnClick")(WeightsUI.allStats)
suite.check("and unticking hides them again", not Row("spellPower"):IsShown())

-- Drawn by another addon's copy of the window (Butler loads first), the
-- scroll still follows the page when it grows, and stays where it was
-- (Discord, 2026-12-05: lists past the bottom could not be reached).
do
    local hub = _G.BlackthornesOneSettings
    local own = ns.OneSettings.Window
    table.insert(hub.copies, 1, { version = 999, api = { Window = own } })
    ns.OneSettings.Window = {}
    local kit = own.shown and own.shown.kit
    own.scroll:SetHeight(1)
    own.scroll.offset = 0
    WeightsUI.allStats:GetScript("OnClick")(WeightsUI.allStats)
    suite.check("the scroll grows with the page", kit ~= nil and own.scroll.height == kit.y and kit.y > 1,
        tostring(own.scroll.height) .. " " .. tostring(kit and kit.y))
    WeightsUI.allStats:GetScript("OnClick")(WeightsUI.allStats)
    table.remove(hub.copies, 1)
    ns.OneSettings.Window = own
end

suite.check("a row shows the built-in weight", Row("crit").box:GetText() == "12", Row("crit").box:GetText())
suite.check("without trailing zeros", Row("armor").box:GetText() == "0.02", Row("armor").box:GetText())

-- Steps.
Row("crit").plus:GetScript("OnClick")(Row("crit").plus)
suite.check("+ adds a whole point to crit", Weights:Get("HUNTER", "beast").crit == 13)
suite.check("the box shows it", Row("crit").box:GetText() == "13")
suite.check("the row is marked as changed", Row("crit").mark:IsShown())
suite.check("and reset appears", WeightsUI.reset:IsShown())
suite.check("the status counts it",
    WeightsUI.status:GetText():find("1 stat changed", 1, true), WeightsUI.status:GetText())

Row("stamina").minus:GetScript("OnClick")(Row("stamina").minus)
suite.check("- takes a small step off a small weight",
    Weights:Get("HUNTER", "beast").stamina == 0.45, Weights:Get("HUNTER", "beast").stamina)

suite.check("1 steps down to 0.95", WeightsUI.Nudge(1, -1) == 0.95, WeightsUI.Nudge(1, -1))
suite.check("0 does not go below 0", WeightsUI.Nudge(0, -1) == 0)
suite.check("0.02 steps up to 0.03", WeightsUI.Nudge(0.02, 1) == 0.03, WeightsUI.Nudge(0.02, 1))

-- Typing.
local box = Row("hit").box
box:GetScript("OnEditFocusGained")(box)
box:SetText("7,5")
box:GetScript("OnEnterPressed")(box)
suite.check("a typed weight is kept, with a comma for a point",
    Weights:Get("HUNTER", "beast").hit == 7.5, Weights:Get("HUNTER", "beast").hit)

box:GetScript("OnEditFocusGained")(box)
box:SetText("abc")
box:GetScript("OnEnterPressed")(box)
suite.check("text that is not a number changes nothing", Weights:Get("HUNTER", "beast").hit == 7.5)
suite.check("and the box goes back to the weight", box:GetText() == "7.5", box:GetText())

box:GetScript("OnEditFocusGained")(box)
box:SetText("3")
box:GetScript("OnEscapePressed")(box)
suite.check("escape throws away what was typed", Weights:Get("HUNTER", "beast").hit == 7.5
    and box:GetText() == "7.5", box:GetText())

-- Other specs and classes.
Pick(WeightsUI.specPicker, "marks")
suite.check("picking the spec shows Marksmanship", WeightsUI.spec == "marks"
    and Row("crit").box:GetText() == "15", Row("crit").box:GetText())
suite.check("which is untouched", not WeightsUI.reset:IsShown())
suite.check("and not the spec gear is judged by",
    not WeightsUI.status:GetText():find("judged by this spec", 1, true))

Pick(WeightsUI.classPicker, "MAGE")
suite.check("picking the class to Mage", WeightsUI.class == "MAGE" and WeightsUI.spec == "arcane",
    WeightsUI.class .. " " .. tostring(WeightsUI.spec))
suite.check("lists spell power", Row("spellPower"):IsShown())
suite.check("and not ranged attack power", not Row("rangedAttackPower"):IsShown())

Pick(WeightsUI.classPicker, "HUNTER")
suite.check("back on Hunter it opens on the spec gear is judged by", WeightsUI.spec == "beast")

-- Reset.
WeightsUI.reset:GetScript("OnClick")(WeightsUI.reset)
suite.check("reset puts every weight back",
    not Weights:IsCustom("HUNTER", "beast") and Row("crit").box:GetText() == "12")

-- Another page and back: the page keeps the class and spec picked.
ns.OneSettings.Window:PickPage("gear")
suite.check("on another page it is not showing", ns.OneSettings.Window.page == "gear")
ns.OneSettings.Window:PickPage("weights")
suite.check("picked from the list it shows again", ns.OneSettings.Window.page == "weights" and WeightsUI.class == "HUNTER")

-- Dark glass rows, the stats down the left and the weapon kinds down the
-- right, each with room for its whole name.
local stats, kinds = 0, 0
for _, row in ipairs(WeightsUI.rows) do
    if row:IsShown() then
        stats = stats + 1
        suite.check(row.entry.name .. " is a glass row", row.restKey == (stats % 2 == 0 and "glassAlt" or "glass"))
    end
end
for _, row in ipairs(WeightsUI.typeRows) do
    if row:IsShown() then kinds = kinds + 1 end
end
suite.check("stats and weapon kinds both list", stats > 0 and kinds > 0, stats .. " " .. kinds)
suite.check("the page is as tall as its longer list", WeightsUI.frame.fixedHeight >= math.max(stats, kinds) * 26)
for _, row in ipairs(EveryRow(WeightsUI, Weights.STAT_ORDER)) do
    local text = row.label:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    suite.check(row.entry.name .. " fits its label", row.label:GetWidth() >= #text * 6,
        row.label:GetWidth() .. " < " .. #text * 6)
end
suite.check("the spec dropdown lists only this class's specs", #WeightsUI.specPicker.options == 3,
    #WeightsUI.specPicker.options)
suite.check("both columns fit the page",
    WeightsUI.columnWidth * 2 <= WeightsUI.width, WeightsUI.width)

-- The top line fits the page in every language, and never runs under the
-- reset button (Discord, 2026-12-12: on a German client the Every Stat
-- switch sat on top of Use the Built-in Weights). The fake client lays
-- nothing out, so each piece's spot is worked out from its anchors.
local function Width(frame)
    local width = rawget(frame, "_width")
    if width then return width end
    if rawget(frame, "_text") then return frame:GetStringWidth() end
    return 500
end
local function Spot(frame, panel)
    local p = rawget(frame, "_point")
    if not p then return nil end
    local point, rel, relPoint, x, y = p[1], p[2], p[3], p[4], p[5]
    if type(rel) ~= "table" then
        rel, relPoint, x, y = panel, point, p[2], p[3]
    end
    x, y = x or 0, y or 0
    local width = Width(frame)
    if rel == panel then
        if point:find("RIGHT") then return Width(panel) + x - width, y end
        -- A middle anchor: its line's top is half a line above.
        if point == "LEFT" then return x, y + 11 end
        return x, y
    end
    local relLeft, relTop = Spot(rel, panel)
    if not relLeft then return nil end
    if relPoint:find("RIGHT") and point:find("LEFT") then return relLeft + Width(rel) + x, relTop end
    return relLeft + x, relTop
end

-- Sizes kept here only, so other suites see the fake client as before.
local install = env.InstallClient
env.InstallClient = function(...)
    install(...)
    local create = _G.CreateFrame
    _G.CreateFrame = function(...)
        local frame = create(...)
        rawset(frame, "SetSize", function(self, width, height) self._width, self._height = width, height end)
        return frame
    end
end

for _, locale in ipairs({ "enUS", "deDE", "frFR", "esES", "ruRU", "zhCN" }) do
    local here = env.Load(locale ~= "enUS" and locale or nil)
    _G.UnitClass = function() return "Hunter", "HUNTER" end
    here.HandleSlash("weights")
    local page = here.OnePages.weights
    local panel = page.frame
    page.reset:Show()
    local resetLeft, resetTop = Spot(page.reset, panel)
    -- "Every Stat:" is named first, then its switch (bug pass, 2026-12-21:
    -- the name came after the switch).
    do
        local nameLeft, nameTop = Spot(page.allStatsLabel, panel)
        local switchLeft, switchTop = Spot(page.allStats, panel)
        suite.check(locale .. ": Every Stat is named before its switch",
            nameLeft + Width(page.allStatsLabel) <= switchLeft and math.abs(nameTop - switchTop) < 14
            and rawget(page.allStats, "label") == nil,
            nameLeft .. " then " .. switchLeft)
    end
    local widest, lowest = 0, 0
    for _, piece in ipairs({ page.classPicker, page.specPicker, page.allStatsLabel, page.allStats }) do
        local left, top = Spot(piece, panel)
        local right = left + Width(piece)
        widest = math.max(widest, right)
        lowest = math.min(lowest, top - 22)
        suite.check(locale .. ": a picker stays on the page", right <= Width(panel),
            right .. " > " .. Width(panel))
        if math.abs(top - resetTop) < 10 then
            suite.check(locale .. ": a picker stays left of the reset button", right + 8 <= resetLeft,
                right .. " vs " .. resetLeft)
        end
    end
    local _, statusTop = Spot(page.status, panel)
    suite.check(locale .. ": the status sits under the pickers", statusTop <= lowest - 4,
        statusTop .. " vs " .. lowest)
    local _, headTop = Spot(page.statHeading, panel)
    suite.check(locale .. ": the headings sit under the status", headTop <= statusTop - 24,
        headTop .. " vs " .. statusTop)
    -- A name wraps to at most two lines in its row. The fake client counts
    -- bytes, so Russian and Chinese are left to the game.
    if locale ~= "ruRU" and locale ~= "zhCN" then
        for _, row in ipairs(EveryRow(page, here.Weights.STAT_ORDER)) do
            local text = row.label:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            suite.check(locale .. ": " .. row.entry.key .. " fits two lines", #text * 6 <= row.label:GetWidth() * 2,
                #text * 6 .. " > " .. row.label:GetWidth() * 2)
        end
    end
    for _, row in ipairs(page.rows) do
        if row:IsShown() then
            local _, rowTop = Spot(row, panel)
            suite.check(locale .. ": rows sit under the headings", -rowTop >= -headTop + 16, rowTop)
            break
        end
    end
end

suite.done()
