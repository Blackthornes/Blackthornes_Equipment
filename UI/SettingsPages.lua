-- Blackthornes Equipment -- UI/SettingsPages.lua
-- The settings window's pages: what Tradeskills' Settings tab got
-- (2026-10-08), brought to Pets, Equipment and Farmer (asked 2026-10-09).
--
--   * Category pages picked along the top, like Tradeskills' Recipes /
--     Recipes to learn switch: gold and underlined when picked, grey until
--     hovered. The page you were on is remembered (settingsPage).
--   * What a setting does is the row's tooltip: the row lights gold under
--     the mouse and says it in white. "Show descriptions" (off by default,
--     settingsDescriptions) puts the words back under every row.
--   * "Find a setting": rows from every page glow where the words match,
--     pages with none dim, and the first page with a match is shown.
--   * Two columns a page, and the window fits its fullest page as far as
--     the screen has room. Past that the page scrolls, by the mouse wheel
--     or the slim bar at its right edge, so the window never grows off
--     the screen (a player's report, 2026-11-01: with descriptions on it
--     ran past the bottom and its size grip could not be reached).
--
-- The file is the same in Pets, Equipment and Farmer apart from this
-- header; a fix to it in one belongs in all three.

local _, ns = ...

local SettingsPages = {}
ns.SettingsPages = SettingsPages

-- The words through the addon's translation table where it has one (ns.L,
-- Locale/Locale.lua), else in English, so this file stays the same in all.
local L = ns.L or setmetatable({}, { __index = function(_, key) return key end })

local Theme = ns.Theme
local Widgets = ns.Widgets

local ROW_GAP = -8
local SECTION_GAP = -20
-- The switch along the top, and the room it takes.
local BAR_HEIGHT = 32
-- Between the switch and the search box, and the search box and the tick.
local BAR_GAP = 16
-- Between two names on the switch.
local SWITCH_GAP = 20
-- Each more line the switch wraps to when its names don't fit on one
-- (2026-11-16, for Farmer's ten pages): the bar and the page area grow by it.
local LINE_HEIGHT = 26
-- The room kept on screen round the window for its plate and hanging
-- tabs, and the least it is ever made, in the window's own units.
local SCREEN_MARGIN = 160
local MIN_HEIGHT = 320
-- How far one notch of the mouse wheel moves a page.
local WHEEL_STEP = 48
-- The scroll bar at the page's right edge.
local SCROLL_WIDTH = 6
local SCROLL_INSET = 4

local Page = {}
Page.__index = Page

--- The number a client value is, or nil.
local function Number(value)
    return type(value) == "number" and value or nil
end

--- How tall a wrapped label is, or `fallback` when the client cannot say.
local function TextHeight(label, fallback)
    local ok, height = pcall(function() return label:GetStringHeight() end)
    return ok and Number(height) and height > 0 and height or fallback
end

--------------------------------------------------------------------------------
-- Building a window's pages
--------------------------------------------------------------------------------

--- Lay out pages inside `frame`.
--
-- opts:
--   pages        { { key, text, tip }, ... } in switch order; the first is
--                shown until another is picked
--   top          from the window's top to where the switch starts
--   bottom       the room kept under the pages (a footer line)
--   padding      the space at each side of the window
--   columnWidth  how wide each of the two columns is
--   columnGap    between the two columns
--   controlX     where a row's control starts, inside the row
--   db           function() returning the saved table that holds
--                settingsPage and settingsDescriptions
function SettingsPages.New(frame, opts)
    local self = setmetatable({
        frame = frame,
        opts = opts,
        defs = opts.pages,
        pages = {},
        searchables = {},
        switch = {},
    }, Page)

    self.columnX = { opts.padding, opts.padding + opts.columnWidth + opts.columnGap }

    self:BuildBar()
    self:BuildScroll()
    -- The window can never be dragged off the screen.
    pcall(function() frame:SetClampedToScreen(true) end)

    for _, def in ipairs(opts.pages) do
        local content = CreateFrame("Frame", nil, self.scrollChild)
        content:SetPoint("TOPLEFT", self.scrollChild, "TOPLEFT", 0, 0)
        content:SetPoint("TOPRIGHT", self.scrollChild, "TOPRIGHT", 0, 0)
        content:SetHeight(10)
        content:Hide()

        self.pages[def.key] = {
            key = def.key, content = content,
            last = {}, items = { {}, {} }, rows = {},
        }
    end

    return self
end

function Page:DB()
    return self.opts.db() or {}
end

--------------------------------------------------------------------------------
-- Scrolling a page that is taller than the screen allows
--------------------------------------------------------------------------------

--- The view the pages sit in, under the bar and over the footer, and the
--- slim bar that says how far down the page is. Both are our own frames.
function Page:BuildScroll()
    local frame, opts = self.frame, self.opts
    self.offset = 0

    local view = CreateFrame("ScrollFrame", nil, frame)
    view:SetPoint("TOPLEFT", 0, -(opts.top + self:BarHeight() + 14))
    view:SetPoint("BOTTOMRIGHT", 0, opts.bottom or 0)
    self.view = view

    local child = CreateFrame("Frame", nil, view)
    child:SetSize(10, 10)
    view:SetScrollChild(child)
    self.scrollChild = child

    view:EnableMouseWheel(true)
    view:SetScript("OnMouseWheel", function(_, delta)
        self:ScrollTo(self.offset - (delta or 0) * WHEEL_STEP)
    end)
    view:SetScript("OnSizeChanged", function() self:UpdateScroll() end)

    local track = view:CreateTexture(nil, "ARTWORK")
    track:SetPoint("TOPRIGHT", view, "TOPRIGHT", -SCROLL_INSET, 0)
    track:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -SCROLL_INSET, 0)
    track:SetWidth(SCROLL_WIDTH)
    track:SetColorTexture(Theme.Unpack("border"))
    track:SetAlpha(0.5)
    track:Hide()
    self.scrollTrack = track

    -- A button, so it can be held and dragged as well as wheeled.
    local thumb = CreateFrame("Button", nil, view)
    thumb:SetWidth(SCROLL_WIDTH + 6)
    thumb:SetFrameLevel((view:GetFrameLevel() or 1) + 20)
    local face = thumb:CreateTexture(nil, "OVERLAY")
    face:SetPoint("TOP", 0, 0)
    face:SetPoint("BOTTOM", 0, 0)
    face:SetWidth(SCROLL_WIDTH)
    face:SetColorTexture(Theme.Unpack("accent"))
    face:SetAlpha(0.7)
    thumb.face = face
    thumb:EnableMouse(true)
    thumb:SetScript("OnEnter", function() face:SetAlpha(1) end)
    thumb:SetScript("OnLeave", function()
        if not thumb.dragging then face:SetAlpha(0.7) end
    end)
    thumb:SetScript("OnMouseDown", function()
        local ok, _, y = pcall(GetCursorPosition)
        if not (ok and Number(y)) then return end
        thumb.dragging = { y = y, offset = self.offset }
        thumb:SetScript("OnUpdate", function()
            local okNow, _, now = pcall(GetCursorPosition)
            local drag = thumb.dragging
            if not (okNow and Number(now) and drag) then return end
            local scale = Number(view:GetEffectiveScale()) or 1
            local track = self:TrackLength()
            local range = self:ScrollRange()
            if track <= 0 or range <= 0 then return end
            local moved = (drag.y - now) / scale
            self:ScrollTo(drag.offset + moved * range / track)
        end)
    end)
    thumb:SetScript("OnMouseUp", function()
        thumb.dragging = nil
        thumb:SetScript("OnUpdate", nil)
        if not thumb:IsMouseOver() then face:SetAlpha(0.7) end
    end)
    thumb:Hide()
    self.scrollThumb = thumb
end

--- How much room the screen leaves the window, in the window's own units,
--- or nil when the client cannot say.
function Page:ScreenRoom()
    local ok, room = pcall(function()
        local screen = UIParent:GetHeight() * UIParent:GetEffectiveScale()
        local scale = self.frame:GetEffectiveScale()
        return screen / scale - SCREEN_MARGIN
    end)
    if not (ok and Number(room)) then return nil end
    return math.max(MIN_HEIGHT, math.floor(room))
end

--- How tall the fullest column on one page is.
function Page:PageHeight(page)
    local tallest = 0
    for _, list in ipairs(page.items) do
        local height = 0
        for _, entry in ipairs(list) do
            height = height - entry.gap + self.HeightOf(entry.frame)
        end
        tallest = math.max(tallest, height)
    end
    return tallest
end

--- How tall the page view is now.
function Page:ViewHeight()
    return Number(self.view:GetHeight()) or 0
end

--- How far the page showing can scroll.
function Page:ScrollRange()
    local page = self.pages[self.shown or self:Current()]
    if not page then return 0 end
    return math.max(0, math.ceil(self:PageHeight(page)) - self:ViewHeight())
end

--- How far the thumb can travel.
function Page:TrackLength()
    local view = self:ViewHeight()
    return view - self:ThumbLength(view)
end

function Page:ThumbLength(view)
    local page = self.pages[self.shown or self:Current()]
    local full = page and self:PageHeight(page) or 0
    if full <= 0 then return view end
    return math.max(24, math.floor(view * math.min(1, view / full)))
end

--- Scroll the page to `offset`, kept inside its range.
function Page:ScrollTo(offset)
    self.offset = math.max(0, math.min(math.floor((offset or 0) + 0.5), self:ScrollRange()))
    pcall(self.view.SetVerticalScroll, self.view, self.offset)
    self:PlaceThumb()
end

--- Size the scrolled area to the page showing, keep the offset in range,
--- and show the bar only when there is more than fits.
function Page:UpdateScroll()
    local page = self.pages[self.shown or self:Current()]
    if not page then return end
    local width = Number(self.need and self.need[1]) or Number(self.frame:GetWidth()) or 10
    self.scrollChild:SetWidth(width)
    self.scrollChild:SetHeight(math.max(10, math.ceil(self:PageHeight(page))))
    self:ScrollTo(self.offset or 0)
end

function Page:PlaceThumb()
    local range = self:ScrollRange()
    local shown = range > 0
    self.scrollTrack:SetShown(shown)
    self.scrollThumb:SetShown(shown)
    if not shown then return end
    local view = self:ViewHeight()
    local length = self:ThumbLength(view)
    local travel = view - length
    local y = travel * self.offset / range
    self.scrollThumb:SetHeight(length)
    self.scrollThumb:ClearAllPoints()
    self.scrollThumb:SetPoint("TOPRIGHT", self.view, "TOPRIGHT", -(SCROLL_INSET - 3), -y)
end

--- How far down its page `item` starts, or nil when it is not on one.
function Page:ItemTop(page, item)
    for _, list in ipairs(page.items) do
        local y = 0
        for _, entry in ipairs(list) do
            y = y - entry.gap
            if entry.frame == item then return y end
            y = y + self.HeightOf(entry.frame)
        end
    end
end

--- Scroll so `item` on the page showing is in view.
function Page:ScrollIntoView(item)
    local page = self.pages[self.shown or self:Current()]
    local top = page and self:ItemTop(page, item)
    if not top then return end
    local view = self:ViewHeight()
    local bottom = top + self.HeightOf(item)
    if top < self.offset then
        self:ScrollTo(top - 8)
    elseif bottom > self.offset + view then
        self:ScrollTo(bottom - view + 8)
    end
end

--------------------------------------------------------------------------------
-- Placing things on a page
--------------------------------------------------------------------------------

--- Put `item` under the last thing in a page's column, or at its top, and
--- make it the new last thing there. Its height is read whenever the window
--- is fitted, so a row that grows with its description is measured again.
function Page:Place(pageKey, column, item, gap)
    local page = self.pages[pageKey]
    local last = page.last[column]
    gap = last and (gap or ROW_GAP) or 0

    if last then
        item:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, gap)
    else
        item:SetPoint("TOPLEFT", page.content, "TOPLEFT", self.columnX[column], 0)
    end

    page.last[column] = item
    local list = page.items[column]
    list[#list + 1] = { frame = item, gap = gap }
    return item
end

--- A soft gold frame behind something the search found.
local function AddFoundGlow(page, item)
    local glow = page.content:CreateTexture(nil, "BACKGROUND")
    glow:SetPoint("TOPLEFT", item, "TOPLEFT", -6, 3)
    glow:SetPoint("BOTTOMRIGHT", item, "BOTTOMRIGHT", 6, -3)
    glow:SetColorTexture(Theme.Unpack("accent"))
    glow:SetAlpha(0.16)
    glow:Hide()
    return glow
end

--- Let the search find `item` by its words.
function Page:Searchable(pageKey, item, words)
    local page = self.pages[pageKey]
    self.searchables[#self.searchables + 1] = {
        page = pageKey,
        frame = item,
        words = (words or ""):lower(),
        glow = AddFoundGlow(page, item),
    }
end

--- A section heading with a rule underneath, next in a page's column.
function Page:Section(pageKey, column, text)
    local page = self.pages[pageKey]
    local section = CreateFrame("Frame", nil, page.content)
    section:SetSize(self.opts.columnWidth, 20)
    section.fixedHeight = 20
    self:Place(pageKey, column, section, SECTION_GAP)

    local heading = Theme.CreateLabel(section, "tiny", "accent")
    heading:SetPoint("TOPLEFT", 0, 0)
    heading:SetText(text)

    local divider = Theme.CreateDivider(section, "border")
    divider:SetPoint("TOPLEFT", 0, -14)
    divider:SetWidth(self.opts.columnWidth)

    return section
end

--- The tooltip a row shows under the mouse: its name in gold, then what it
--- does in white so it reads easily.
local function ShowRowTip(row)
    if not (row.description and row.description ~= "" and GameTooltip) then return end
    if row.pages:DB().settingsDescriptions == true then return end

    GameTooltip:SetOwner(row, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 0, -2)
    GameTooltip:SetText(row.labelText, Theme.Unpack("accent"))
    GameTooltip:AddLine(row.description, 1, 1, 1, true)
    GameTooltip:Show()
end

--- Light a row while the mouse is over it or any control on it. Its
--- controls take the mouse from it, so it checks each frame until the mouse
--- has left the whole row rather than trusting OnLeave.
local function LightRow(row)
    row.hover:Show()
    ShowRowTip(row)
    row:SetScript("OnUpdate", function(self)
        local ok, over = pcall(self.IsMouseOver, self)
        if ok and over then return end
        self:SetScript("OnUpdate", nil)
        self.hover:Hide()
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
end

--- How tall a row is with its description shown, or without.
local function FitRow(row, show)
    if row.hint then row.hint:SetShown(show) end
    row.shownHeight = (show and row.hint) and row.fullHeight or row.compactHeight
    row:SetHeight(row.shownHeight)
end

--- One setting: its name and control on a line. What it does is the row's
--- tooltip, or the lines under it with Show Descriptions ticked. Returns
--- the row; anchor the control at controlX inside it.
--
-- `description` may be a function, for words that change (the spec a gear
-- judge picked, say); the row asks again each time it shows them.
function Page:Row(pageKey, column, labelText, description)
    local page = self.pages[pageKey]
    local opts = self.opts

    local row = CreateFrame("Frame", nil, page.content)
    row:SetSize(opts.columnWidth, 24)
    row.pages = self
    self:Place(pageKey, column, row)

    -- Wrapped rather than cut off should a name outgrow its room at the
    -- player's font; the description then starts under its last line.
    local label = Theme.CreateLabel(row, "small", "text")
    label:SetPoint("TOPLEFT", 0, -4)
    label:SetWidth(opts.controlX - 8)
    label:SetText(labelText)

    local top = 24
    if Theme.TextWidth("small", labelText) > opts.controlX - 8 then
        label:SetWordWrap(true)
        top = math.ceil(4 + TextHeight(label, 26) + 6)
    end
    row.compactHeight = top
    row.fullHeight = top
    row.label = label

    -- Lit under the mouse, so it is plain the row has more to say.
    row.hover = row:CreateTexture(nil, "BACKGROUND")
    row.hover:SetPoint("TOPLEFT", -6, 2)
    row.hover:SetPoint("BOTTOMRIGHT", 6, -2)
    row.hover:SetColorTexture(Theme.Unpack("accent"))
    row.hover:SetAlpha(0.1)
    row.hover:Hide()

    row.labelText = labelText
    row:EnableMouse(true)
    row:SetScript("OnEnter", LightRow)
    -- A click anywhere on the row flips its switch (Widgets.CreateSwitch
    -- joins the row it is made on), so the switch is easy to hit.
    row.flipsSwitch = true
    row:SetScript("OnMouseUp", function(self, button)
        local switch = rawget(self, "rowSwitch")
        local click = switch and button ~= "RightButton" and switch:GetScript("OnClick")
        if click then click(switch, "LeftButton") end
    end)

    -- "muted" rather than "dim": the small print says what each setting
    -- does, and "dim" was hard to read on the panel (Tradeskills found).
    local hint = Theme.CreateLabel(row, "tiny", "muted")
    hint:SetPoint("TOPLEFT", 0, -top)
    hint:SetWidth(opts.columnWidth)
    hint:SetWordWrap(true)
    row.hint = hint

    --- Change what the row says it does.
    function row:SetDescription(text)
        self.description = text or ""
        hint:SetText(self.description)
        local lines = TextHeight(hint, 13 * math.max(1, math.ceil(
            Theme.TextWidth("tiny", self.description) / opts.columnWidth)))
        self.fullHeight = self.description == "" and top or math.ceil(top + lines + 6)
        local shown = self.pages:DB().settingsDescriptions == true
        FitRow(self, shown)
        -- Words that change once the window is up (the spec a gear judge
        -- picked, say) may need more room under the row.
        if shown and self.pages.fitted then self.pages:Fit() end
    end

    --- Make room for a second line of controls under the first (a Reload
    --- button), the description moving down with it.
    function row:Grow(by)
        top = top + by
        self.compactHeight = top
        hint:ClearAllPoints()
        hint:SetPoint("TOPLEFT", 0, -top)
        self:SetDescription(self.description)
    end

    row:SetDescription(type(description) == "function" and description() or description)
    page.rows[#page.rows + 1] = row
    self:Searchable(pageKey, row, labelText .. " " .. (row.description or ""))

    return row
end

--------------------------------------------------------------------------------
-- The switch, the search and Show Descriptions
--------------------------------------------------------------------------------

function Page:BuildBar()
    local frame, opts = self.frame, self.opts

    local bar = CreateFrame("Frame", nil, frame)
    bar:SetPoint("TOPLEFT", 0, -opts.top)
    bar:SetPoint("TOPRIGHT", 0, -opts.top)
    bar:SetHeight(BAR_HEIGHT)
    self.bar = bar

    local rule = Theme.CreateDivider(bar, "border")
    rule:SetPoint("BOTTOMLEFT", opts.padding, 0)
    rule:SetPoint("BOTTOMRIGHT", -opts.padding, 0)

    for _, def in ipairs(opts.pages) do
        local button = CreateFrame("Button", nil, bar)
        button:SetHeight(22)

        local part = { key = def.key, button = button }
        part.label = Theme.CreateLabel(button, "small", "muted")
        part.label:SetPoint("LEFT", 0, 0)
        part.label:SetText(def.text)

        -- The game's own window tabs glow under the one picked; this does
        -- too, as a gold line with a soft light over it.
        part.underline = button:CreateTexture(nil, "ARTWORK")
        part.underline:SetColorTexture(Theme.Unpack("accent"))
        part.underline:SetHeight(2)
        part.underline:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, 1)
        part.underline:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", 0, 1)
        part.underline:Hide()

        part.glow = button:CreateTexture(nil, "BACKGROUND")
        part.glow:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", -4, -1)
        part.glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 4, -1)
        part.glow:SetHeight(12)
        if Theme.SetGradientAlpha then
            Theme.SetGradientAlpha(part.glow, "VERTICAL", "accent", 0.22, 0)
        else
            part.glow:SetColorTexture(Theme.Unpack("accent"))
            part.glow:SetAlpha(0.12)
        end
        part.glow:Hide()

        button:SetScript("OnClick", function() self:Show(def.key) end)
        button:SetScript("OnEnter", function(widget)
            part.hovered = true
            self:Paint()
            if def.tip and GameTooltip then
                GameTooltip:SetOwner(widget, "ANCHOR_BOTTOM")
                GameTooltip:SetText(def.tip, 1, 1, 1, 1, true)
                GameTooltip:Show()
            end
        end)
        button:SetScript("OnLeave", function()
            part.hovered = false
            self:Paint()
            if GameTooltip then GameTooltip:Hide() end
        end)

        self.switch[#self.switch + 1] = part
    end

    -- The house order for an option bar: search, then tick boxes.
    self.describe = (Widgets.CreateSwitch or Widgets.CreateCheckbox)(bar, L["Show Descriptions"], function(checked)
        self:DB().settingsDescriptions = checked
        self:ShowDescriptions(checked)
    end, false)
    -- Held to the first line, so a switch that wraps leaves them in place.
    self.describe:SetPoint("RIGHT", bar, "TOPRIGHT", -opts.padding, -BAR_HEIGHT / 2)

    self.find = Widgets.CreateSearchBox(bar, L["Find a setting"], function(text) self:Search(text) end)
    self.find:SetWidth(170)
    self.find:SetPoint("RIGHT", self.describe, "LEFT", -BAR_GAP, 0)

    self:LayoutSwitch()
    -- Laid into a window narrower than the bar asked for (the one window),
    -- the names would run under the search box: lay them out again at the
    -- bar's real width whenever it changes (seen in game 2026-11-17).
    bar:SetScript("OnSizeChanged", function()
        if self.laying or not self.need then return end
        self.laying = true
        if self:LayoutSwitch(self:SwitchRoom()) then self:UpdateScroll() end
        self.laying = false
    end)
end

--- The width the switch has: the window's asked-for width, or the bar's
--- own when the window is laid out narrower than that.
function Page:SwitchRoom()
    local asked = Number(self.need and self.need[1])
    local real = Number(self.bar:GetWidth())
    if real and real > 0 and (not asked or real < asked) then return real end
    return asked
end

--- How tall the bar stands: one line, and a line more for each the
--- switch wraps to.
function Page:BarHeight()
    return BAR_HEIGHT + ((self.lines or 1) - 1) * LINE_HEIGHT
end

--- The room the search box and the tick box take on the first line.
function Page:ToolsWidth()
    local tick = 24 + Theme.TextWidth("small", L["Show Descriptions"])
    return BAR_GAP + 170 + BAR_GAP + tick
end

--- True for a page left off the switch (still shown when asked for by
--- name, as the one window's All Addons gear does).
function Page:Hidden(key)
    return self.hidden ~= nil and self.hidden[key] == true
end

--- Leave a page off the switch, or put it back.
function Page:SetHidden(key, hidden)
    self.hidden = self.hidden or {}
    self.hidden[key] = hidden and true or nil
    self:LayoutSwitch(self:SwitchRoom())
    self:Paint()
end

--- Lay the switch out left to right, each name as wide as it is drawn. Given
--- the window's width, a name that would run into the search box starts a
--- new line under the first, and the bar and page area grow by a line.
function Page:LayoutSwitch(width)
    local opts = self.opts
    local room = width and (width - opts.padding * 2 - self:ToolsWidth()) or math.huge
    local previous, x, line = nil, 0, 1
    for _, part in ipairs(self.switch) do
        local hidden = self:Hidden(part.key)
        part.button:SetShown(not hidden)
        if not hidden then
            local w = Theme.TextWidth("small", part.label:GetText()) + 4
            part.button:SetWidth(w)
            part.button:ClearAllPoints()
            if previous and x + SWITCH_GAP + w > room then
                line = line + 1
                previous, x = nil, 0
            end
            if previous then
                part.button:SetPoint("LEFT", previous, "RIGHT", SWITCH_GAP, 0)
                x = x + SWITCH_GAP + w
            else
                part.button:SetPoint("LEFT", self.bar, "TOPLEFT", opts.padding,
                    -BAR_HEIGHT / 2 - (line - 1) * LINE_HEIGHT)
                x = w
            end
            previous = part.button
        end
    end
    local changed = (self.lines or 1) ~= line
    self.lines = line
    self.bar:SetHeight(self:BarHeight())
    if changed and self.view then
        self.view:ClearAllPoints()
        self.view:SetPoint("TOPLEFT", 0, -(opts.top + self:BarHeight() + 14))
        self.view:SetPoint("BOTTOMRIGHT", 0, opts.bottom or 0)
    end
    return changed
end

--- How wide the bar needs the window to be: the switch, the search box and
--- the tick box side by side at the player's font. A host that passes
--- `barCap` lets the switch wrap rather than grow the window past it.
function Page:BarWidth()
    local width = self.opts.padding * 2
    local first = true
    for _, part in ipairs(self.switch) do
        if not self:Hidden(part.key) then
            width = width + Theme.TextWidth("small", part.label:GetText()) + 4
            if not first then width = width + SWITCH_GAP end
            first = false
        end
    end
    width = width + self:ToolsWidth()
    local cap = Number(self.opts.barCap)
    if cap and width > cap then width = cap end
    return width
end

--- The page showing now: the one saved, or the first.
function Page:Current()
    local saved = self:DB().settingsPage
    return self.pages[saved] and saved or self.defs[1].key
end

--- Light the switch: the page showing gold and underlined, a page the
--- search found nothing on dimmed, the rest grey until hovered.
function Page:Paint()
    local current = self:Current()
    for _, part in ipairs(self.switch) do
        local active = part.key == current
        local color = active and "accent"
            or (self.query and not part.found) and "dim"
            or part.hovered and "text"
            or "muted"
        part.label:SetTextColor(Theme.Unpack(color))
        part.underline:SetShown(active)
        part.glow:SetShown(active)
    end
end

--- Show one page and remember it.
function Page:Show(key)
    if not self.pages[key] then key = self.defs[1].key end
    local db = self:DB()
    if db.settingsPage ~= key then db.settingsPage = key end
    for pageKey, page in pairs(self.pages) do
        page.content:SetShown(pageKey == key)
    end
    if self.shown ~= key then self.offset = 0 end
    self.shown = key
    self:UpdateScroll()
    self:Paint()
end

--- Find settings by their words. Each one found glows, each page with none
--- dims on the switch, and when the page showing has none, the first page
--- that does is shown.
function Page:Search(text)
    local query = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    self.query = query ~= "" and query or nil

    local counts = {}
    for _, entry in ipairs(self.searchables) do
        local found = self.query and entry.words:find(self.query, 1, true) ~= nil
        entry.glow:SetShown(found and true or false)
        if found then counts[entry.page] = (counts[entry.page] or 0) + 1 end
    end

    for _, part in ipairs(self.switch) do
        part.found = (counts[part.key] or 0) > 0
    end

    local show = self:Current()
    if self.query and not counts[show] then
        for _, def in ipairs(self.defs) do
            if counts[def.key] then show = def.key break end
        end
    end
    if show ~= self:Current() then self:Show(show) else self:Paint() end
    -- The first setting found on the page is scrolled into view.
    if self.query then
        for _, entry in ipairs(self.searchables) do
            if entry.page == self.shown and entry.words:find(self.query, 1, true) then
                self:ScrollIntoView(entry.frame)
                break
            end
        end
    end
    return counts
end

--- Show or hide the lines under every setting, and fit the window to them.
function Page:ShowDescriptions(show)
    for _, page in pairs(self.pages) do
        for _, row in ipairs(page.rows) do FitRow(row, show) end
    end
    self:Fit()
end

--------------------------------------------------------------------------------
-- Fitting the window
--------------------------------------------------------------------------------

--- How tall something placed on a page is now.
-- Read with rawget: a frame answers a field it lacks with nothing on the
-- client, but a test's stand-in frame answers with a function.
local function HeightOf(item)
    return Number(rawget(item, "shownHeight")) or Number(rawget(item, "fixedHeight"))
        or Number(item:GetHeight()) or 24
end
Page.HeightOf = HeightOf

--- How tall the fullest column on any page is.
function Page:TallestColumn()
    local tallest = 0
    for _, page in pairs(self.pages) do
        tallest = math.max(tallest, self:PageHeight(page))
    end
    return tallest
end

--- Size the window to its fullest page and its bar, so the bar never runs
--- off the edge and every page fits as far as the screen has room; past
--- that the page scrolls. The same size on every page, so the window does
--- not jump as the switch is clicked.
function Page:Fit()
    local opts = self.opts
    local width = math.max(opts.padding * 2 + opts.columnWidth * 2 + opts.columnGap, self:BarWidth())
    self:LayoutSwitch(width)
    local height = opts.top + self:BarHeight() + 14 + self:TallestColumn() + opts.bottom
    local room = self:ScreenRoom()
    if room then height = math.min(height, room) end
    self.fitted = true
    -- Kept, since the frame's own size can't be read back for it: laid
    -- into the one window, it fills the area whatever size is asked for.
    self.need = { math.ceil(width), math.ceil(height) }
    self.frame:SetWidth(self.need[1])
    self.frame:SetHeight(self.need[2])
    -- Laid into the one window the frame can come out narrower than asked.
    self:LayoutSwitch(self:SwitchRoom())
    for _, page in pairs(self.pages) do
        page.content:SetHeight(math.max(10, math.ceil(self:PageHeight(page))))
    end
    self:UpdateScroll()
end

--- Put the bar back in step with what is saved: the page, the tick box.
function Page:Refresh()
    local db = self:DB()
    self.describe:SetChecked(db.settingsDescriptions == true)
    self:Show(self:Current())
end

--------------------------------------------------------------------------------
-- What's New after updates (the All Addons page)
--------------------------------------------------------------------------------

-- One drop-down for the two What's New boxes (2026-11-16, the owner said
-- build it): Off, Show, or Show With Motion. It writes the same two saved
-- choices as before (UI/WhatsNew.lua's SetOn and SetMotionOn); Off leaves
-- the motion choice as it was, so nothing a player picked is lost.
SettingsPages.AFTER_UPDATES = { "off", "show", "motion" }

--- The drop-down's value for what is saved now.
function SettingsPages.AfterUpdatesValue(whatsNew)
    if not (whatsNew and whatsNew.IsOn) then return "show" end
    local okOn, on = pcall(whatsNew.IsOn, whatsNew)
    if okOn and not on then return "off" end
    local okMotion, motion = pcall(whatsNew.IsMotionOn, whatsNew)
    return (okMotion and motion) and "motion" or "show"
end

--- The "After Updates:" drop-down at `x` in `row`. Gives the control;
--- `control:Sync()` reads what is saved again.
function SettingsPages.AfterUpdatesControl(row, x, getWhatsNew)
    local words = { off = L["Off"], show = L["Show"], motion = L["Show With Motion"] }
    local options = {}
    for _, value in ipairs(SettingsPages.AFTER_UPDATES) do
        options[#options + 1] = { text = words[value], value = value }
    end
    local widest = 0
    for _, value in ipairs(SettingsPages.AFTER_UPDATES) do
        widest = math.max(widest, Theme.TextWidth("small", words[value]) or 0)
    end
    local control = (Widgets.CreatePickDropdown or Widgets.CreateDropdown)(row, options, function(value)
        local whatsNew = getWhatsNew()
        if not whatsNew then return end
        pcall(whatsNew.SetOn, whatsNew, value ~= "off")
        if value ~= "off" then pcall(whatsNew.SetMotionOn, whatsNew, value == "motion") end
    end, { width = math.max(140, math.ceil(widest) + 34) })
    control:SetPoint("TOPLEFT", x, 0)
    function control:Sync()
        self:SetValue(SettingsPages.AfterUpdatesValue(getWhatsNew()))
    end
    control:Sync()
    return control
end

--------------------------------------------------------------------------------
-- Text size
--------------------------------------------------------------------------------

-- Stored as words, so a save reads plainly; picked from a drop-down.
SettingsPages.TEXT_SIZES = { "normal", "large", "larger" }
SettingsPages.TEXT_LABELS = { normal = L["Normal"], large = L["Large"], larger = L["Larger"] }

--- Widen `stepper` to its longest word at the player's text size, so a
--- word like "Titanforged" stays inside its box: two 22 px buttons, the
--- gaps beside them and a little room, never under 100.
function SettingsPages.FitStepper(stepper, words)
    local widest = 0
    for _, word in pairs(words) do
        local ok, width = pcall(Theme.TextWidth, "small", word)
        width = ok and Number(width) or 0
        if width > widest then widest = width end
    end
    stepper:SetWidth(math.max(100, math.ceil(widest) + 22 * 2 + 4 * 2 + 12))
end

--- Put a row's Reload button under its control, lined up with the
--- control's right edge, the row a line taller for it. Every Reload in
--- Settings sits the same way, and none runs into a setting's name or the
--- other column.
function SettingsPages.ReloadUnder(row, control, reload)
    reload:ClearAllPoints()
    reload:SetPoint("TOPRIGHT", control, "BOTTOMRIGHT", 0, -4)
    if row.Grow then row:Grow(24) end
end

--- A "Window Size:" stepper on `row`, at `x`: 50% to 150% in steps of 10,
--- the size the window's grip saves (the owner, 2026-10-29: the same row in
--- every addon's WINDOWS section). `get()` reads the saved percent (nil for
--- 100); `set(percent)` keeps it and draws the window at it.
function SettingsPages.WindowSizeControl(row, x, get, set)
    local stepper = Widgets.CreateStepper(row, {
        min = Widgets.SIZE_MIN or 50, max = Widgets.SIZE_MAX or 150, step = 10, value = 100,
        format = function(value) return ("%d%%"):format(value) end,
        onChange = function(value) set(value) end,
    })
    stepper:SetPoint("TOPLEFT", x, 0)
    function stepper:Sync() self:SetValue(tonumber(get()) or 100, true) end
    return stepper
end

--- A "Text size" stepper and its "Reload" button on `row`, at `x`.
-- Returns the stepper; stepper:Sync() puts it back in step with the save.
function SettingsPages.TextSizeControl(row, x, db)
    local sizes = SettingsPages.TEXT_SIZES

    local reload
    local stepper = (Widgets.CreatePickBar or Widgets.CreateChoice)(row, {
        min = 1, max = #sizes, step = 1,
        format = function(value) return SettingsPages.TEXT_LABELS[sizes[value]] end,
        onChange = function(value)
            db().textSize = sizes[value]
            if ns.SharedChoices then ns.SharedChoices:Changed("textSize", sizes[value]) end
            reload:SetShown((Theme.TEXT_STEPS[sizes[value]] or 0) ~= Theme.TextStep())
        end,
    })
    SettingsPages.FitStepper(stepper, SettingsPages.TEXT_LABELS)
    stepper:SetPoint("TOPLEFT", x, -2)

    -- ReloadUI is allowed from a click, and saves everything first.
    reload = Widgets.CreateButton(row, L["Reload"], function()
        if ReloadUI then ReloadUI() end
    end, { width = 60, height = 20 })
    SettingsPages.ReloadUnder(row, stepper, reload)
    reload:Hide()
    stepper.reload = reload

    function stepper:Sync()
        local saved = db().textSize
        local index = 1
        for i, key in ipairs(sizes) do
            if key == saved then index = i end
        end
        self:SetValue(index, true)
        reload:SetShown((Theme.TEXT_STEPS[sizes[index]] or 0) ~= Theme.TextStep())
    end

    return stepper
end

-- "Clear" is a button's word elsewhere, so the font names carry "##font"
-- (as Tradeskills' "Queue##sell"), shown without it where no translation.
local function FontWord(english, word)
    if word:find("##", 1, true) then return english end
    return word
end

-- The look choices every Blackthornes addon shares (UI/SharedChoices.lua),
-- with their names.
SettingsPages.LOOK_NAMES = {
    font = { house = FontWord("House", L["House##font"]), game = FontWord("Game", L["Game##font"]), clear = FontWord("Clear", L["Clear##font"]) },
    colors = { warm = L["Warm"], darker = L["Darker"], blue = FontWord("Blue", L["Blue##colors"]) },
    fold = { round = L["Round Button"], bar = L["Small Bar"] },
}

--- A "Font:", "Colors:" or "Fold Gem:" choice on `row`, at `x`, written to
--- every Blackthornes addon at once. Font and Colors are read at login, so
--- they show Reload under them while the pick differs from what is drawn.
--- stepper:Sync() reads the pick back.
function SettingsPages.LookControl(row, x, kind)
    local Shared = ns.SharedChoices
    local values = Shared.LOOKS[kind]
    local names = SettingsPages.LOOK_NAMES[kind]

    local reload
    local stepper = (Widgets.CreatePickBar or Widgets.CreateChoice)(row, {
        min = 1, max = #values, step = 1,
        format = function(value) return names[values[value]] end,
        onChange = function(value)
            Shared:SetLook(kind, values[value])
            if reload then reload:SetShown(Shared:NeedsReload(kind)) end
        end,
    })
    SettingsPages.FitStepper(stepper, names)
    stepper:SetPoint("TOPLEFT", x, -2)

    if kind ~= "fold" then
        -- ReloadUI is allowed from a click, and saves everything first.
        reload = Widgets.CreateButton(row, L["Reload"], function()
            if ReloadUI then ReloadUI() end
        end, { width = 60, height = 20 })
        SettingsPages.ReloadUnder(row, stepper, reload)
        reload:Hide()
        stepper.reload = reload
    end

    function stepper:Sync()
        local pick = Shared:Look(kind)
        local index = 1
        for i, key in ipairs(values) do
            if key == pick then index = i end
        end
        self:SetValue(index, true)
        if reload then reload:SetShown(Shared:NeedsReload(kind)) end
    end

    return stepper
end
