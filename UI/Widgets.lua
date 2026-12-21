-- Blackthornes Equipment -- UI/Widgets.lua
-- The controls the settings page needs: a button, a checkbox, a stepper and a
-- search box, with the small tweens that make them feel alive. Farmer's
-- Widgets.lua, trimmed to those, so the pages feel the same under the mouse.

local _, ns = ...

-- The family of small marks (tools/make_gem_marks.py).
local MARK_ART = ([[Interface\AddOns\%s\Media\Frame\]]):format(tostring((...) or ""))

local Widgets = {}
ns.Widgets = Widgets

local Theme = ns.Theme

--------------------------------------------------------------------------------
-- Motion
--
-- Small tweens for the windows and controls: a button easing into its hover
-- colour, a window fading up as it opens. Off means every tween lands at its
-- end at once.
--
-- One OnUpdate on one small frame, shown only while something is moving, so
-- an idle window costs nothing per frame. A tween that errors is dropped
-- rather than raised: a hover colour must never break a click.
--------------------------------------------------------------------------------

local Motion = {}
ns.Motion = Motion

Motion.tweens = {}

--- The Effects setting: Full, Subtle or Off, from most movement to none.
--- Full until the player picks another, so nobody's windows change.
Motion.LEVELS = { "full", "subtle", "off" }

--- "full", "subtle" or "off", as the player picked it.
function Motion.Level()
    local level = ns.db and ns.db.effectsLevel
    if level == "subtle" or level == "off" then return level end
    return "full"
end

function Motion.SetLevel(level)
    if not ns.db then return end
    ns.db.effectsLevel = (level == "subtle" or level == "off") and level or nil
    if ns.SharedChoices then ns.SharedChoices:Changed("effects", ns.db.effectsLevel or "full") end
end

function Motion.EaseOut(p)
    return 1 - (1 - p) ^ 3
end

--- Overshoots a touch and settles, for things that should feel like they
--- landed.
function Motion.EaseOutBack(p)
    local c = 1.4
    return 1 + (c + 1) * (p - 1) ^ 3 + c * (p - 1) ^ 2
end

function Motion.Lerp(from, to, p)
    return from + (to - from) * p
end

--- Two colours mixed, `p` of the way from `a` to `b`. Each is a palette key
--- or an { r, g, b[, a] } table.
function Motion.Mix(a, b, p, alphaA, alphaB)
    local r1, g1, b1, a1
    if type(a) == "table" then r1, g1, b1, a1 = a[1], a[2], a[3], alphaA or a[4] or 1
    else r1, g1, b1, a1 = Theme.Unpack(a, alphaA) end

    local r2, g2, b2, a2
    if type(b) == "table" then r2, g2, b2, a2 = b[1], b[2], b[3], alphaB or b[4] or 1
    else r2, g2, b2, a2 = Theme.Unpack(b, alphaB) end

    return r1 + (r2 - r1) * p, g1 + (g2 - g1) * p, b1 + (b2 - b1) * p, a1 + (a2 - a1) * p
end

function Motion:Driver()
    if self.driver then return self.driver end

    local driver = CreateFrame("Frame", nil, UIParent)
    driver:SetScript("OnUpdate", function(_, elapsed) Motion:Step(elapsed) end)
    driver:Hide()

    self.driver = driver
    return driver
end

local function Finish(tween)
    pcall(tween.apply, 1)
    if tween.done then pcall(tween.done) end
end

--- Run `apply(p)` with p going 0 to 1 over `duration` seconds.
--
-- `owner` and `slot` name the tween: a new one for the same owner and slot
-- replaces the old, so hovering on and off quickly never leaves two fighting.
-- opts: delay (seconds before it starts), done (called at the end), ease
-- (a function of p; EaseOut unless given, false for linear).
function Motion:Run(owner, slot, duration, apply, opts)
    opts = opts or {}

    self:Stop(owner, slot)

    local tween = { owner = owner, slot = slot, duration = duration or 0.2,
        apply = apply, done = opts.done, age = -(opts.delay or 0) }

    local ease = opts.ease
    if ease == nil then ease = Motion.EaseOut end
    tween.ease = ease or nil

    if self.Level() == "off" or tween.duration <= 0 then
        Finish(tween)
        return
    end

    -- Drawn at its start now, so nothing flashes at its end for a frame
    -- before the first step.
    pcall(apply, 0)

    self.tweens[#self.tweens + 1] = tween
    self:Driver():Show()
end

--- Stop a running tween where it is. `finish` lands it at its end first.
function Motion:Stop(owner, slot, finish)
    for index = #self.tweens, 1, -1 do
        local tween = self.tweens[index]
        if tween.owner == owner and (slot == nil or tween.slot == slot) then
            table.remove(self.tweens, index)
            if finish then Finish(tween) end
        end
    end
end

--- Whether a tween is running for this owner (and slot, when given).
function Motion:Running(owner, slot)
    for _, tween in ipairs(self.tweens) do
        if tween.owner == owner and (slot == nil or tween.slot == slot) then return true end
    end
    return false
end

--- Land every running tween at its end. For the tests, and for a window
--- being hidden mid-animation.
function Motion:FinishAll()
    local tweens = self.tweens
    self.tweens = {}
    for _, tween in ipairs(tweens) do Finish(tween) end
    if self.driver then self.driver:Hide() end
end

function Motion:Step(elapsed)
    elapsed = tonumber(elapsed) or 0

    local live = {}
    local tweens = self.tweens
    self.tweens = live

    for _, tween in ipairs(tweens) do
        tween.age = tween.age + elapsed

        if tween.age >= 0 then
            local p = math.min(1, tween.age / tween.duration)
            local eased = tween.ease and tween.ease(p) or p
            local ok = pcall(tween.apply, eased)

            if not ok or p >= 1 then
                if ok and tween.done then pcall(tween.done) end
            else
                live[#live + 1] = tween
            end
        else
            live[#live + 1] = tween
        end
    end

    -- Tweens started from inside an apply or done landed in `live` already.
    if #self.tweens == 0 and self.driver then self.driver:Hide() end
end

--- Ease a number kept on `owner` toward `target`, calling `apply(value)` as
--- it goes. Starts from wherever the last one left it, so a hover that is
--- undone halfway turns round smoothly instead of jumping.
function Motion:Blend(owner, slot, target, duration, apply)
    local from = self:Value(owner, slot)
    if from == target and not self:Running(owner, slot) then
        apply(target)
        return
    end

    self:Run(owner, slot, duration, function(p)
        local value = from + (target - from) * p
        self:SetValue(owner, slot, value)
        apply(value)
    end, { ease = false })
end

-- Blended values, kept here rather than as fields on the frames so they never
-- collide with a frame's own keys.
Motion.values = setmetatable({}, { __mode = "k" })

--- Where Blend last left `owner`'s `slot`: 0 until it has moved.
function Motion:Value(owner, slot)
    local values = self.values[owner]
    return values and values[slot] or 0
end

function Motion:SetValue(owner, slot, value)
    local values = self.values[owner]
    if not values then
        values = {}
        self.values[owner] = values
    end
    values[slot] = value
end

--- Fade a window up as it opens: from clear, and a few pixels low.
--
-- Only the alpha and one point's offset move, so the window's saved spot is
-- never touched: the last step puts back exactly the point it started with.
function Motion:Open(frame, rise)
    if not frame then return end

    -- Opened again before the last opening finished: land that one first,
    -- which puts its point back, or the window would start from the
    -- lowered spot and settle a few pixels further down every time.
    self:Stop(frame, "open", true)

    -- A window with the house glow round it flares as it opens.
    local rest = frame.haloTextures and frame.haloRest
    if rest then
        self:Run(frame, "halo", 0.7, function(p)
            Theme.SetHalo(frame, rest * 3.2 + (rest - rest * 3.2) * p)
        end)
    end

    local level = self.Level()
    if level == "off" then
        frame:SetAlpha(1)
        return
    end

    rise = level == "full" and (rise or 8) or 0

    local point, relativeTo, relativePoint, x, y = frame:GetPoint(1)
    local canMove = rise ~= 0 and point ~= nil and type(x) == "number" and type(y) == "number"

    self:Run(frame, "open", level == "full" and 0.2 or 0.12, function(p)
        frame:SetAlpha(p)
        -- A point the client turns down never leaves the window half faded.
        if canMove then
            pcall(frame.SetPoint, frame, point, relativeTo, relativePoint, x, y - rise * (1 - p))
        end
    end)
end

--------------------------------------------------------------------------------
-- Row light (Farmer's)
--------------------------------------------------------------------------------

--- The house hover for a list row: a lighter glass, a gold edge down its
--- left and a soft gold wash from the left, only under the mouse. Unlit
--- until Widgets.SetRowLight lights it.
function Widgets.RowLight(row)
    -- Filled at full strength and hidden with SetAlpha: a texture whose
    -- colour is clear stays clear whatever alpha it is given later.
    row.highlight = Theme.Fill(row, "glassHover", nil, "BORDER")
    row.highlight:SetAlpha(0)

    row.edge = row:CreateTexture(nil, "OVERLAY")
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.edge:SetWidth(2)
    row.edge:SetColorTexture(Theme.Unpack("accentHi"))
    row.edge:SetAlpha(0)

    -- Both gold lights hide at rest and are lit by Theme.LightGradient:
    -- faded with SetAlpha alone they stayed on every row in game.
    row.lightWash = row:CreateTexture(nil, "BORDER", nil, 1)
    row.lightWash:SetAllPoints(row)
    row.lightWash:Hide()

    row.bleed = row:CreateTexture(nil, "BORDER", nil, 1)
    row.bleed:SetPoint("TOPLEFT", 2, 0)
    row.bleed:SetPoint("BOTTOMLEFT", 2, 0)
    row.bleed:SetWidth(18)
    pcall(row.bleed.SetBlendMode, row.bleed, "ADD")
    row.bleed:Hide()
end

--- How lit a row from Widgets.RowLight is: 0 at rest, 1 under the mouse.
--- In glass the wash is half as strong (UI/GlassLook.lua, HOVER_WASH).
function Widgets.SetRowLight(row, value)
    row.highlight:SetAlpha(value)
    row.edge:SetAlpha(value)
    local Glass = ns.GlassLook
    local wash = (Glass and Glass.On and Glass.On() and Glass.HOVER_WASH) or 0.10
    Theme.LightGradient(row.bleed, "HORIZONTAL", "accent", 0.18, 0, value)
    Theme.LightGradient(row.lightWash, "HORIZONTAL", "accent", wash, 0, value)
end

--------------------------------------------------------------------------------
-- Button
--------------------------------------------------------------------------------

local HOVER_TIME = 0.12

--- A button in the house style.
--
-- opts: width, height; primary (solid gold with dark lettering, for the one
-- button on a screen that does the main thing); danger (lights red under
-- the mouse, for a close button); labelKey (the label's resting colour);
-- baseColor (an explicit { r, g, b, a } resting face, for a button that sits
-- over the game world and keeps to its own look).
function Widgets.CreateButton(parent, text, onClick, opts)
    opts = opts or {}

    local button = CreateFrame("Button", nil, parent)
    button:SetSize(opts.width or 80, opts.height or 22)

    -- Bronze Plate (2026-12-04): every button is a dark metal face, lighter
    -- at the top, in a 1 px edge with gold words. The main button
    -- (opts.primary) wears bronze in a metal edge with a bright top edge
    -- and bright gold words; the rest a plain plate in the border color.
    -- Under the mouse the edge and words brighten; no glow. A danger
    -- button keeps red words and edge on the dark face.
    -- The Blizzard window style dresses every button in the game's red with
    -- a gold label (UI/BlizzardLook.lua), as before.
    local Look = ns.BlizzardLook
    local blizzard = Look and Look.DressesButtons()
    local primary = opts.primary and not opts.baseColor and true or false
    local edgeKey = opts.danger and "loss" or primary and "metal" or "border"
    local edgeAlpha = opts.danger and 0.7 or 1
    local hotEdge = opts.danger and "loss" or "accent"
    local topKey = opts.danger and "loss" or primary and "accent" or edgeKey
    local hotTop = opts.danger and "loss" or primary and "accentHi" or hotEdge
    local labelKey = opts.danger and "loss" or primary and "accentHi" or opts.labelKey or "accent"
    local labelHot = opts.danger and "loss" or "accentHi"
    if blizzard then
        labelKey = opts.danger and "loss" or opts.labelKey or "gilt"
        labelHot = opts.danger and "loss" or { 1, 0.953, 0.784 }
    end

    -- Painted by Light below.
    button.background = Theme.Fill(button, "plateBottom")
    Theme.Border(button, edgeKey, opts.danger and edgeAlpha or nil)
    button.sheen = Theme.TopSheen(button)
    Theme.PlateSheen(button.sheen, primary)
    -- Kept so the Blizzard style leaves a button over the game world alone.
    button.baseColor = opts.baseColor

    button.label = Theme.CreateLabel(button, "small", labelKey, "CENTER")
    button.label:SetPoint("CENTER")
    button.label:SetText(text)
    -- A "+", "-" or "x" is drawn in our own marks, in the label's place.
    if ns.HouseKit and ns.HouseKit.Sign then ns.HouseKit.Sign(button, button.label, text) end
    Theme.PlateLabel(button.label)

    -- Never narrower than its text: the game's font runs wider than a width
    -- picked by eye.
    local function Fit(value)
        button:SetWidth(math.max(opts.width or 80, Theme.TextWidth("small", value) + 12))
    end
    Fit(text)

    --- How lit the button is: 0 at rest, 1 under the mouse. The face, the
    --- edge and the label are all drawn from this one number.
    local function Light(p)
        p = p or 0
        if opts.baseColor then
            button.background:SetColorTexture(Motion.Mix(opts.baseColor, "rowHover", p))
        else
            Theme.PaintPlate(button.background, primary, p, rawget(button, "held"))
        end

        local r, g, b, a = Motion.Mix(edgeKey, hotEdge, p, edgeAlpha, 1)
        for _, edge in ipairs(button.borderTextures or {}) do
            edge:SetColorTexture(r, g, b, a)
        end
        local top = button.borderTextures and button.borderTextures[1]
        if top then top:SetColorTexture(Motion.Mix(topKey, hotTop, p, edgeAlpha, 1)) end

        -- A dimmed label (a stepper at the end of its range) stays dim.
        if rawget(button, "dimmed") == true then
            button.label:SetTextColor(Theme.Unpack("dim"))
        else
            button.label:SetTextColor(Motion.Mix(labelKey, labelHot, p))
        end
    end
    button.Light = Light

    button:SetScript("OnEnter", function(self)
        Motion:Blend(self, "hover", 1, HOVER_TIME, Light)
    end)

    button:SetScript("OnLeave", function(self)
        Motion:Blend(self, "hover", 0, HOVER_TIME * 1.5, Light)
    end)

    -- The label dips a pixel while held, so a click feels pressed. Wherever
    -- the label was put (a caller may have moved it beside an icon), it
    -- goes back to exactly there.
    button:SetScript("OnMouseDown", function(self)
        -- Held, for the Blizzard style's pressed art and the darker face.
        self.held = true
        Light(Motion:Value(self, "hover"))
        local point, relativeTo, relativePoint, x, y = self.label:GetPoint(1)
        if not (point and type(x) == "number" and type(y) == "number") then return end

        self.restPoint = { point, relativeTo, relativePoint, x, y }
        self.label:SetPoint(point, relativeTo, relativePoint, x, y - 1)
    end)

    button:SetScript("OnMouseUp", function(self)
        local wasHeld = rawget(self, "held")
        self.held = nil
        if wasHeld then Light(Motion:Value(self, "hover")) end
        local rest = rawget(self, "restPoint")
        if not rest then return end

        self.restPoint = nil
        self.label:SetPoint(rest[1], rest[2], rest[3], rest[4], rest[5])
    end)

    if onClick then
        button:SetScript("OnClick", function(self, mouseButton)
            onClick(self, mouseButton)
        end)
    end

    function button:SetText(value)
        self.label:SetText(value)
        Fit(value)
    end

    --- The label's resting colour, for a button whose text means something
    --- (an upgrade in green, say). The main button keeps its bright gold.
    function button:SetLabelColor(key)
        if not primary then labelKey = key end
        Light(Motion:Value(self, "hover"))
    end

    --- Grey the label out (true) or bring it back, as a stepper's - and +
    --- do at the ends of their range. The button still takes clicks.
    function button:SetDimmed(dimmed)
        self.dimmed = dimmed and true or false
        Light(Motion:Value(self, "hover"))
    end

    Light(0)
    if blizzard then Look.Button(button) end
    return button
end

--------------------------------------------------------------------------------
-- Checkbox
--------------------------------------------------------------------------------

--- A square toggle with its label beside it. Ported from the tradeskills addon
--- so the two settings pages feel the same under the mouse.
function Widgets.CreateCheckbox(parent, text, onToggle, initial)
    local checkbox = CreateFrame("Button", nil, parent)
    checkbox:SetHeight(18)

    local box = CreateFrame("Frame", nil, checkbox)
    box:SetSize(14, 14)
    box:SetPoint("LEFT")
    -- A small dark well in a gold edge, glowing when ticked (Titanforged).
    box.background = Theme.Fill(box, "well")
    Theme.Border(box, "metal")
    Theme.Halo(box, 4, 0)

    local tick = box:CreateTexture(nil, "OVERLAY")
    tick:SetPoint("CENTER")
    tick:SetSize(8, 8)
    tick:SetColorTexture(Theme.Unpack("accent"))

    local function PaintBox(hovered)
        tick:SetShown(checkbox.checked)
        tick:SetColorTexture(Theme.Unpack(checkbox.checked and "accentHi" or "accent"))
        Theme.SetBorderColor(box, checkbox.checked and "accentHi"
            or hovered and "accent" or "metal")
        if rawget(box, "haloTextures") then
            Theme.SetHalo(box, checkbox.checked and 0.3 or hovered and 0.15 or 0)
        end
    end

    local label = Theme.CreateLabel(checkbox, "small", "text")
    label:SetPoint("LEFT", box, "RIGHT", 6, 0)
    label:SetText(text)

    checkbox.label = label
    checkbox:SetWidth((label:GetStringWidth() or 60) + 24)
    checkbox.checked = initial and true or false
    checkbox.disabled = false
    PaintBox(false)

    function checkbox:SetChecked(value)
        self.checked = value and true or false
        PaintBox(rawget(self, "hovered") == true)
    end

    function checkbox:GetChecked()
        return self.checked
    end

    --- A disabled box keeps showing its state but ignores clicks, for a
    --- setting this client cannot honour.
    function checkbox:SetDisabled(disabled)
        self.disabled = disabled and true or false
        label:SetTextColor(Theme.Unpack(self.disabled and "dim" or "text"))
        -- In the Blizzard style the house tick stays out of sight.
        if not rawget(self, "blizzard") then tick:SetAlpha(self.disabled and 0.4 or 1) end
    end

    checkbox:SetScript("OnClick", function(self)
        if self.disabled then return end
        self:SetChecked(not self.checked)

        -- Ticking pops the mark in from small, a touch past size and back.
        if self.checked then
            Motion:Run(self, "tick", 0.22, function(p)
                local size = math.max(1, 8 * p)
                tick:SetSize(size, size)
            end, { ease = Motion.EaseOutBack })
        end

        if onToggle then onToggle(self.checked) end
    end)

    checkbox:SetScript("OnEnter", function(self)
        if not self.disabled then
            self.hovered = true
            label:SetTextColor(Theme.Unpack("accent"))
            PaintBox(true)
        end
    end)

    checkbox:SetScript("OnLeave", function(self)
        self.hovered = false
        label:SetTextColor(Theme.Unpack(self.disabled and "dim" or "text"))
        PaintBox(false)
    end)

    -- The Blizzard window style's box and tick (UI/BlizzardLook.lua).
    if ns.BlizzardLook and ns.BlizzardLook.Checkbox(checkbox, box, tick) then
        checkbox.blizzard = true
    end

    return checkbox
end

--------------------------------------------------------------------------------
-- Switch, pick bar and toggle chips (Settings, the owner said yes 2026-11-29)
--------------------------------------------------------------------------------

-- The same in all five addons' Widgets.lua; a fix to one belongs in all.
-- The art is the goal arrow's pill and the game's round mask, both already
-- shipped, so no file is added.
local SWITCH_ART = ([[Interface\AddOns\%s\Media\Arrow\]]):format(tostring((...) or ""))
local SWITCH_ROUND = [[Interface\CharacterFrame\TempPortraitAlphaMask]]
local SWITCH_WIDTH, SWITCH_HEIGHT, KNOB = 36, 18, 12

Widgets.SWITCH_WIDTH = SWITCH_WIDTH

--- A pill drawn in three slices, so it stretches to any width and keeps
--- round ends `height` tall.
local function PillSlices(frame, file, layer, sublevel, height)
    local parts = {}
    for index, coords in ipairs({ { 0, 0.25 }, { 0.25, 0.75 }, { 0.75, 1 } }) do
        local texture = frame:CreateTexture(nil, layer, nil, sublevel)
        texture:SetTexture(file)
        pcall(texture.SetTexCoord, texture, coords[1], coords[2], 0, 1)
        parts[index] = texture
    end
    local left, middle, right = parts[1], parts[2], parts[3]
    local cap = math.floor(height / 2)
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(cap)
    right:SetPoint("TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    right:SetWidth(cap)
    middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
    middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
    return parts
end

local function TintSlices(parts, r, g, b, a)
    for _, texture in ipairs(parts) do texture:SetVertexColor(r, g, b, a or 1) end
end

--- A settings row (the one Settings window's Kit:Row) flips
--- the first switch on it when clicked anywhere, so the switch is easy to
--- hit. Only rows that ask for it (`flipsSwitch`) take one.
local function JoinRow(parent, control)
    if type(parent) == "table" and rawget(parent, "flipsSwitch") and not rawget(parent, "rowSwitch") then
        parent.rowSwitch = control
    end
end

--- How wide a control's own label draws `text`. The label is at the Text
--- Size picked now. The shared measure can be older: words measured before
--- the save was read keep Normal's size, so at Larger text a switch came out
--- too narrow and the next knob sat on its words. The wider of the two is
--- used, so a measure that runs wider (an outline) still counts.
local function LabelWidth(label, text)
    local own = 0
    for _, method in ipairs({ "GetUnboundedStringWidth", "GetStringWidth" }) do
        local measure = label[method]
        if own == 0 and type(measure) == "function" then
            local ok, width = pcall(measure, label)
            if ok and type(width) == "number" and width > 0 then own = width end
        end
    end
    local ok, shared = pcall(Theme.TextWidth, "small", text)
    return math.max(own, ok and tonumber(shared) or 0)
end

--- An on and off switch: a small pill with a round knob, gold and to the
--- right when on. It takes CreateCheckbox's calls (SetChecked, GetChecked,
--- SetDisabled, .checked, onToggle(checked)), so a row swaps one for the
--- other and nothing else changes. `text` is optional: the setting's own
--- name says what it does, so Settings passes none.
function Widgets.CreateSwitch(parent, text, onToggle, initial)
    local switch = CreateFrame("Button", nil, parent)
    switch:SetHeight(SWITCH_HEIGHT)

    local track = CreateFrame("Frame", nil, switch)
    track:SetSize(SWITCH_WIDTH, SWITCH_HEIGHT)
    track:SetPoint("LEFT")
    local fill = PillSlices(track, SWITCH_ART .. "Pill", "BACKGROUND", 0, SWITCH_HEIGHT)
    local edge = PillSlices(track, SWITCH_ART .. "PillEdge", "BORDER", 0, SWITCH_HEIGHT)

    local knob = track:CreateTexture(nil, "ARTWORK")
    knob:SetTexture(SWITCH_ROUND)
    knob:SetSize(KNOB, KNOB)

    local label
    -- "" still makes the label, for a list that names its rows later.
    if text ~= nil then
        label = Theme.CreateLabel(switch, "small", "text")
        label:SetPoint("LEFT", track, "RIGHT", 6, 0)
        label:SetText(text)
        switch:SetWidth(SWITCH_WIDTH + 6 + math.ceil(LabelWidth(label, text)) + 2)
    else
        switch:SetWidth(SWITCH_WIDTH)
    end

    switch.label = label
    switch.box = track
    switch.knob = knob
    switch.isSwitch = true
    switch.checked = initial and true or false
    switch.disabled = false

    local travel = SWITCH_WIDTH - KNOB - 6
    local function PlaceKnob(p)
        knob:ClearAllPoints()
        knob:SetPoint("LEFT", track, "LEFT", 3 + travel * p, 0)
    end

    --- Off: a dark well with a metal edge and a grey knob. On: gold with a
    --- bright edge and a pale gold knob. The mouse lifts the edge to gold.
    local function Paint()
        local hover = switch.disabled and 0 or Motion:Value(switch, "hover")
        local fade = switch.disabled and 0.45 or 1
        if switch.checked then
            TintSlices(fill, Theme.Unpack("accent", fade))
            TintSlices(edge, Theme.Unpack("accentHi", fade))
            knob:SetVertexColor(Theme.Unpack("accentHi", fade))
        else
            TintSlices(fill, Theme.Unpack("well", fade))
            local r, g, b = Motion.Mix("metal", "accent", hover)
            TintSlices(edge, r, g, b, fade)
            knob:SetVertexColor(Theme.Unpack("muted", fade))
        end
        if label then
            label:SetTextColor(Motion.Mix(switch.disabled and "dim" or "text", "accent", hover))
        end
    end

    function switch:SetChecked(value)
        self.checked = value and true or false
        Motion:Stop(self, "knob")
        PlaceKnob(self.checked and 1 or 0)
        Paint()
    end

    function switch:GetChecked()
        return self.checked
    end

    --- Shows its state but ignores clicks, for a setting this client
    --- cannot honour.
    function switch:SetDisabled(disabled)
        self.disabled = disabled and true or false
        Paint()
    end

    switch:SetScript("OnClick", function(self)
        if self.disabled then return end
        self.checked = not self.checked
        Paint()
        -- The knob slides across rather than jumping.
        local from, to = self.checked and 0 or 1, self.checked and 1 or 0
        Motion:Run(self, "knob", 0.16, function(p) PlaceKnob(from + (to - from) * p) end)
        if onToggle then onToggle(self.checked) end
    end)

    switch:SetScript("OnEnter", function(self)
        Motion:Blend(self, "hover", 1, 0.12, Paint)
    end)
    switch:SetScript("OnLeave", function(self)
        Motion:Blend(self, "hover", 0, 0.18, Paint)
    end)

    PlaceKnob(switch.checked and 1 or 0)
    Paint()
    JoinRow(parent, switch)
    return switch
end

--- A chip that turns on and off, for a row that picks several things
--- (Open Butler At: Vendors, Mailboxes, The Bank). Gold when on. It takes
--- CreateCheckbox's calls too; set the chips side by side with
--- Widgets.PlaceChips.
function Widgets.CreateToggleChip(parent, text, onToggle, initial)
    local chip = CreateFrame("Button", nil, parent)
    chip:SetHeight(SWITCH_HEIGHT)

    local fill = PillSlices(chip, SWITCH_ART .. "Pill", "BACKGROUND", 0, SWITCH_HEIGHT)
    local edge = PillSlices(chip, SWITCH_ART .. "PillEdge", "BORDER", 0, SWITCH_HEIGHT)

    local label = Theme.CreateLabel(chip, "small", "text", "CENTER")
    label:SetPoint("CENTER", 0, 0)
    label:SetText(text or "")
    chip:SetWidth(math.ceil(LabelWidth(label, text or "")) + 22)

    chip.label = label
    chip.isSwitch = true
    chip.checked = initial and true or false
    chip.disabled = false

    local function Paint()
        local hover = chip.disabled and 0 or Motion:Value(chip, "hover")
        local fade = chip.disabled and 0.45 or 1
        if chip.checked then
            TintSlices(fill, Theme.Unpack("accent", fade))
            TintSlices(edge, Theme.Unpack("accentHi", fade))
            label:SetTextColor(Theme.Unpack("ink", fade))
        else
            TintSlices(fill, Theme.Unpack("well", fade))
            local r, g, b = Motion.Mix("borderLit", "accent", hover)
            TintSlices(edge, r, g, b, fade)
            label:SetTextColor(Motion.Mix(chip.disabled and "dim" or "muted", "accent", hover))
        end
    end

    function chip:SetChecked(value)
        self.checked = value and true or false
        Paint()
    end
    function chip:GetChecked() return self.checked end
    function chip:SetDisabled(disabled)
        self.disabled = disabled and true or false
        Paint()
    end

    chip:SetScript("OnClick", function(self)
        if self.disabled then return end
        self:SetChecked(not self.checked)
        if onToggle then onToggle(self.checked) end
    end)
    chip:SetScript("OnEnter", function(self) Motion:Blend(self, "hover", 1, 0.12, Paint) end)
    chip:SetScript("OnLeave", function(self) Motion:Blend(self, "hover", 0, 0.18, Paint) end)

    Paint()
    return chip
end

--- Set chips in a line from `x`, `y` on `parent`, `gap` apart.
function Widgets.PlaceChips(parent, chips, x, y, gap)
    local left = x or 0
    for _, chip in ipairs(chips) do
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", parent, "TOPLEFT", left, y or 0)
        left = left + chip:GetWidth() + (gap or 6)
    end
    return left - (gap or 6)
end

-- How wide a pick bar may grow before it stays a drop-down.
Widgets.PICK_BAR_MAX = 150
local PICK_PAD = 8

local function PickWidth(text)
    local ok, width = pcall(Theme.TextWidth, "small", text or "")
    return math.ceil(ok and tonumber(width) or 0) + PICK_PAD * 2
end

--- Whether `words` fit a pick bar: two to four of them, no wider together
--- than `room`.
function Widgets.FitsPickBar(words, room)
    if #words < 2 or #words > 4 then return false end
    local total = 0
    for _, text in ipairs(words) do total = total + PickWidth(text) end
    return total <= (room or Widgets.PICK_BAR_MAX)
end

--- The bar itself: choices side by side, the picked one in gold. `onPick`
--- runs on a click on a choice not already picked. bar:SetChoices(list of
--- { text, value }) lays them out; bar:ShowPick(value) lights one (none
--- when no choice has that value).
local function NewPickBar(parent, onPick)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(20)
    bar.isPickBar = true
    local RealSetWidth = bar.SetWidth
    bar.options = {}
    bar.segments = {}
    bar.background = Theme.Fill(bar, "well")
    Theme.Border(bar, "metal")

    -- What a drop-down showed, for code that reads the pick's words.
    local words = bar:CreateFontString(nil, "OVERLAY")
    if words.SetFontObject and GameFontNormalSmall then pcall(words.SetFontObject, words, GameFontNormalSmall) end
    words:Hide()
    bar.text = words
    bar.label = words

    local function Paint()
        local greyed = rawget(bar, "greyed")
        for _, segment in ipairs(bar.segments) do
            if segment:IsShown() then
                local picked = segment.value == bar.picked
                local hover = greyed and 0 or Motion:Value(segment, "hover")
                segment.fill:SetShown(picked or hover > 0)
                local Glass = ns.GlassLook
                if picked and Glass and Glass.On() then
                    -- The glass look (UI/GlassLook.lua): a gold tint.
                    Glass.PaintPicked(segment.fill, segment.label, greyed)
                elseif picked then
                    segment.fill:SetColorTexture(Theme.Unpack("accent", greyed and 0.45 or 1))
                    segment.label:SetTextColor(Theme.Unpack("ink"))
                else
                    segment.fill:SetColorTexture(Theme.Unpack("accent", 0.15 * hover))
                    segment.label:SetTextColor(Motion.Mix(greyed and "dim" or "muted", "accentHi", hover))
                end
            end
        end
    end
    bar.Paint = Paint

    local function Segment(index)
        local segment = bar.segments[index]
        if segment then return segment end
        segment = CreateFrame("Button", nil, bar)
        segment.fill = segment:CreateTexture(nil, "BACKGROUND", nil, 1)
        segment.fill:SetAllPoints(segment)
        segment.line = segment:CreateTexture(nil, "BORDER")
        segment.line:SetPoint("TOPLEFT")
        segment.line:SetPoint("BOTTOMLEFT")
        segment.line:SetWidth(1)
        segment.line:SetColorTexture(Theme.Unpack("border"))
        segment.label = Theme.CreateLabel(segment, "small", "muted", "CENTER")
        segment.label:SetPoint("CENTER", 0, 0)
        segment:SetScript("OnClick", function(self)
            if rawget(bar, "greyed") or self.value == bar.picked then return end
            onPick(self.value, self.option)
        end)
        segment:SetScript("OnEnter", function(self) Motion:Blend(self, "hover", 1, 0.12, Paint) end)
        segment:SetScript("OnLeave", function(self) Motion:Blend(self, "hover", 0, 0.18, Paint) end)
        bar.segments[index] = segment
        return segment
    end

    function bar:SetChoices(list)
        self.options = list
        local left = 1
        for index, option in ipairs(list) do
            local segment = Segment(index)
            segment.value, segment.option = option.value, option
            segment.label:SetText(option.text)
            local width = PickWidth(option.text)
            segment:ClearAllPoints()
            segment:SetPoint("TOPLEFT", self, "TOPLEFT", left, -1)
            segment:SetSize(width, 18)
            segment.line:SetShown(index > 1)
            segment:Show()
            left = left + width
        end
        for index = #list + 1, #self.segments do self.segments[index]:Hide() end
        self.naturalWidth = left + 1
        RealSetWidth(self, self.naturalWidth)
        Paint()
    end

    function bar:ShowPick(value)
        self.picked = value
        -- A value no choice has shows the drop-down's placeholder (Mixed).
        local text = rawget(self, "placeholder") or ""
        for _, option in ipairs(self.options) do
            if option.value == value then text = option.text end
        end
        words:SetText(text)
        Paint()
    end

    --- As wide as its words; a caller's width (FitStepper, EvenSteppers)
    --- is left alone so the choices never squeeze.
    function bar:SetWidth() end

    --- Greyed out: drawn dim in its place, and a click does nothing.
    function bar:SetEnabled(on)
        self.greyed = not on
        Paint()
    end

    function bar:IsEnabled()
        return not rawget(self, "greyed")
    end

    return bar
end

--- A pick bar for two to four short choices (Off, Shift, Always). It takes
--- CreateChoice's opts (min, max, step, value, format, onChange) and answers
--- its calls (SetValue(value, silent), GetValue(), Pick(value), SetEnabled,
--- IsEnabled, .text, .options), so a row swaps one for the other. More
--- choices, or words wider than `opts.maxWidth` (PICK_BAR_MAX), keep the
--- drop-down.
function Widgets.CreatePickBar(parent, opts)
    opts = opts or {}
    local step = opts.step or 1
    local low = opts.min or 0
    local high = opts.max or 100
    local function Words(value)
        return opts.format and opts.format(value) or tostring(value)
    end

    local list = {}
    for value = low, high, step do list[#list + 1] = Words(value) end
    if not Widgets.FitsPickBar(list, opts.maxWidth) then
        if Widgets.CreateChoice then return Widgets.CreateChoice(parent, opts) end
        local options = {}
        for value = low, high, step do options[#options + 1] = { text = Words(value), value = value } end
        local dropdown = Widgets.CreateDropdown(parent, options, function(value)
            if opts.onChange then opts.onChange(value) end
        end, { width = opts.width })
        dropdown:SetValue(opts.value or low)
        return dropdown
    end

    local function Clamp(value)
        value = low + math.floor((value - low) / step + 0.5) * step
        return math.max(low, math.min(high, value))
    end

    local bar
    bar = NewPickBar(parent, function(value) bar:Pick(value) end)

    function bar:SetValue(value, silent)
        self.value = Clamp(tonumber(value) or low)
        -- The words are read again each time, since some follow the game.
        local choices = {}
        for v = low, high, step do choices[#choices + 1] = { text = Words(v), value = v } end
        self:SetChoices(choices)
        self:ShowPick(self.value)
        if not silent and opts.onChange then opts.onChange(self.value) end
    end

    function bar:GetValue()
        return self.value
    end

    function bar:Pick(value)
        if Clamp(tonumber(value) or low) ~= self.value then self:SetValue(value) end
    end

    bar:SetValue(opts.value or low, true)
    return bar
end

--- A pick bar in a drop-down's place: the same arguments as CreateDropdown
--- (options of { text, value }, onSelect(value, option), opts) and its calls
--- (SetValue(value) without onSelect, GetValue, SetOptions, SetEnabled,
--- IsEnabled, .label, .options, .selected). A value no choice has lights
--- none, as the drop-down showed its placeholder. More than four choices,
--- words too wide, headers or a multi pick keep the drop-down.
function Widgets.CreatePickDropdown(parent, options, onSelect, opts)
    opts = opts or {}
    local list = {}
    local plain = not opts.multi
    for _, option in ipairs(options or {}) do
        if option.header then plain = false end
        list[#list + 1] = option.text
    end
    if not (plain and Widgets.FitsPickBar(list, opts.maxWidth)) then
        return Widgets.CreateDropdown(parent, options, onSelect, opts)
    end

    local bar
    bar = NewPickBar(parent, function(value, option)
        bar:SetValue(value)
        if onSelect then onSelect(value, option) end
    end)
    bar.placeholder = opts.placeholder

    function bar:SetValue(value)
        self.selected = value
        self:ShowPick(value)
    end

    function bar:GetValue()
        return rawget(self, "selected")
    end

    --- New options; the choice stays when it is still one of them.
    function bar:SetOptions(newOptions)
        self:SetChoices(newOptions or {})
        local value = self.options[1] and self.options[1].value
        for _, option in ipairs(self.options) do
            if option.value == self.selected then value = self.selected break end
        end
        self:SetValue(value)
    end

    bar:SetChoices(options)
    bar:SetValue(nil)
    return bar
end

--------------------------------------------------------------------------------
-- Stepper
--------------------------------------------------------------------------------

--- [-] value [+], for a number with a small sensible range such as a scale.
--
-- Chosen over a slider: a slider on this client needs a thumb texture and a
-- drag to land on a round number, and a stepper only ever holds values from
-- its own list of steps.
--
-- @param opts
--   min, max, step  the range, in the stored unit
--   format          function(value) -> text shown between the buttons
--   onChange        function(value)
function Widgets.CreateStepper(parent, opts)
    opts = opts or {}

    local stepper = CreateFrame("Frame", nil, parent)
    stepper:SetSize(118, 20)

    local minus = Widgets.CreateButton(stepper, "-", nil, { width = 22, height = 20 })
    minus:SetPoint("LEFT")

    local plus = Widgets.CreateButton(stepper, "+", nil, { width = 22, height = 20 })
    plus:SetPoint("RIGHT")

    -- The value sits sunk into the window between the two buttons.
    local well = Theme.CreatePanel(stepper, "panel", "border")
    well:SetPoint("LEFT", minus, "RIGHT", 4, 0)
    well:SetPoint("RIGHT", plus, "LEFT", -4, 0)
    well:SetHeight(20)
    Theme.Recess(well)

    local text = Theme.CreateLabel(well, "small", "text", "CENTER")
    text:SetPoint("CENTER")

    stepper.minus = minus
    stepper.plus = plus
    stepper.text = text

    local step = opts.step or 1
    local low = opts.min or 0
    local high = opts.max or 100

    local function Clamp(value)
        -- Snapped to a whole number of steps, so repeated presses never drift
        -- to 0.8999999 and show a value that is not on the list.
        value = low + math.floor((value - low) / step + 0.5) * step
        return math.max(low, math.min(high, value))
    end

    function stepper:SetValue(value, silent)
        self.value = Clamp(tonumber(value) or low)
        text:SetText(opts.format and opts.format(self.value) or tostring(self.value))

        minus:SetDimmed(self.value <= low)
        plus:SetDimmed(self.value >= high)

        if not silent and opts.onChange then opts.onChange(self.value) end
    end

    function stepper:GetValue()
        return self.value
    end

    local function Nudge(direction)
        local wanted = Clamp((stepper.value or low) + direction * step)
        if wanted ~= stepper.value then stepper:SetValue(wanted) end
    end

    minus:SetScript("OnClick", function() Nudge(-1) end)
    plus:SetScript("OnClick", function() Nudge(1) end)

    stepper:SetValue(opts.value or low, true)
    return stepper
end

--------------------------------------------------------------------------------
-- Search box
--
-- Farmer's (by way of Pets), for Settings' Find a setting.
--------------------------------------------------------------------------------

--- Whether the mouse is on `frame` and the frame is on screen. Read in a
--- pcall, as every client value is; a client that cannot say answers no.
local function UnderMouse(frame)
    local ok, over = pcall(function() return frame:IsVisible() and frame:IsMouseOver() end)
    return ok and over and true or false
end

--- An edit box with placeholder text.
--
-- onChange fires on every keystroke so results follow typing; onAccept fires on
-- Enter. Escape clears focus rather than the text, because losing what you
-- typed on a mis-key is worse than an extra keystroke.
--
-- opts.plain leaves out the magnifier and the clear button, for a small box
-- that is not a search: the room they keep is most of a narrow box.
function Widgets.CreateSearchBox(parent, placeholder, onChange, onAccept, opts)
    opts = opts or {}
    local inset = opts.plain and 6 or 26

    local holder = Theme.CreatePanel(parent, "row", "border")
    holder:SetHeight(24)

    -- Sunk into the window, and glowing gold while it has the keyboard
    -- (Titanforged, as Tradeskills' search box).
    if Theme.Recess then Theme.Recess(holder) end
    if Theme.Halo then Theme.Halo(holder, 6, 0) end

    -- The magnifying glass, so the box reads as search at a glance.
    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetSize(14, 14)
    icon:SetPoint("LEFT", 7, 0)
    if ns.HouseKit and ns.HouseKit.SearchArt then
        ns.HouseKit.SearchArt(icon)
    else
        icon:SetTexture([[Interface\Common\UI-Searchbox-Icon]])
    end
    icon:SetVertexColor(Theme.Unpack("muted"))
    icon:SetShown(not opts.plain)
    holder.icon = icon

    local box = CreateFrame("EditBox", nil, holder)
    box:SetPoint("TOPLEFT", inset, 0)
    box:SetPoint("BOTTOMRIGHT", -inset, 0)
    box:SetAutoFocus(false)
    box:SetFont(Theme.FONT, Theme.sizes.normal, "")
    box:SetTextColor(Theme.Unpack("text"))
    if ns.GlassLook and ns.GlassLook.ShadeWords then ns.GlassLook.ShadeWords(box) end
    box:SetMaxLetters(80)

    local hint = Theme.CreateLabel(holder, "normal", "dim")
    hint:SetPoint("LEFT", inset, 0)
    hint:SetText(placeholder or "")

    -- Clears what you typed in one click, and only shows when there is
    -- something to clear.
    local clear = CreateFrame("Button", nil, holder)
    clear:SetSize(20, 20)
    clear:SetPoint("RIGHT", -3, 0)
    local cross = Theme.CreateLabel(clear, "normal", "muted", "CENTER")
    cross:SetPoint("CENTER", 0, 0)
    cross:SetText("x")
    if ns.HouseKit and ns.HouseKit.Sign then ns.HouseKit.Sign(clear, cross, "x") end
    clear:Hide()
    holder.clear = clear

    local function UpdateHint()
        local empty = box:GetText() == ""
        hint:SetShown(empty)
        clear:SetShown(not empty and not opts.plain)
    end

    --- The edge and the magnifier, from how far the mouse and the keyboard
    --- have each eased in: the edge lifts under the mouse and turns gold
    --- while the box has the keyboard, and the keyboard's gold wins.
    local function Paint()
        local hover = Motion:Value(holder, "hover")
        local focus = Motion:Value(holder, "focus")

        local r1, g1, b1 = Motion.Mix("border", "borderLit", hover)
        local r2, g2, b2 = Theme.Unpack("accent")
        local r, g, b = r1 + (r2 - r1) * focus, g1 + (g2 - g1) * focus, b1 + (b2 - b1) * focus
        for _, edge in ipairs(holder.borderTextures or {}) do
            edge:SetColorTexture(r, g, b, 1 - 0.2 * focus)
        end
        if rawget(holder, "haloTextures") then Theme.SetHalo(holder, 0.3 * focus) end

        icon:SetVertexColor(Motion.Mix("muted", "accent", math.max(focus, hover * 0.4)))
    end

    --- The mouse came onto part of the box or left it. Lit while it is
    --- anywhere on the box: going from the margin onto the text, or onto
    --- the x, is a leave and an enter of their own.
    local function Hover()
        local over = UnderMouse(holder)
        Motion:Blend(holder, "hover", over and 1 or 0, over and 0.12 or 0.18, Paint)
    end

    holder:EnableMouse(true)
    holder:SetScript("OnEnter", Hover)
    holder:SetScript("OnLeave", Hover)
    box:SetScript("OnEnter", Hover)
    box:SetScript("OnLeave", Hover)
    -- The margin answers the mouse now, so a click there (on the
    -- magnifier, say) gives the box the keyboard rather than nothing.
    holder:SetScript("OnMouseDown", function() box:SetFocus() end)

    -- The x lifts to the text colour under the mouse, eased like the rest.
    local function LightCross(p)
        cross:SetTextColor(Motion.Mix("muted", "text", p))
    end
    clear:SetScript("OnEnter", function(self)
        Motion:Blend(self, "hover", 1, 0.12, LightCross)
        Hover()
    end)
    clear:SetScript("OnLeave", function(self)
        Motion:Blend(self, "hover", 0, 0.18, LightCross)
        Hover()
    end)

    -- Hidden under the mouse (its window closing, or the x going with the
    -- text it cleared), no leave may come: let go, or it shows again lit.
    local function LetGo(frame, apply)
        Motion:Stop(frame, "hover")
        Motion:SetValue(frame, "hover", 0)
        apply(0)
    end
    holder:SetScript("OnHide", function() LetGo(holder, Paint) end)
    clear:SetScript("OnHide", function() LetGo(clear, LightCross) end)

    box:SetScript("OnEditFocusGained", function()
        Motion:Blend(holder, "focus", 1, 0.15, Paint)
    end)

    box:SetScript("OnEditFocusLost", function()
        Motion:Blend(holder, "focus", 0, 0.2, Paint)
    end)

    box:SetScript("OnTextChanged", function(self, userInput)
        UpdateHint()
        if userInput and onChange then
            onChange(self:GetText())
        end
    end)

    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if onAccept then onAccept(self:GetText()) end
    end)

    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    clear:SetScript("OnClick", function()
        box:SetText("")
        UpdateHint()
        if onChange then onChange("") end
        box:SetFocus()
    end)

    holder.editBox = box

    function holder:SetText(value)
        box:SetText(value or "")
        UpdateHint()
    end

    function holder:GetText()
        return box:GetText()
    end

    function holder:SetFocus()
        box:SetFocus()
    end

    function holder:ClearFocus()
        box:ClearFocus()
    end

    UpdateHint()
    return holder
end

--------------------------------------------------------------------------------
-- Dropdown
--
-- Pets' (itself Tradeskills', trimmed to one choice). Here for the stat
-- weights window's Class and Spec pickers, which a player found slow to step
-- through one at a time.
--------------------------------------------------------------------------------

-- Rows a menu shows at once; a longer list scrolls with the mouse wheel.
local MENU_ROWS = 12
local MENU_ROW_HEIGHT = 20

--- A box that opens a menu of options, each { text, value }; a click on one
--- picks it and calls onSelect(value, option). opts.width sets the box's
--- width; Widgets.DropdownWidth measures one that fits every option.
function Widgets.CreateDropdown(parent, options, onSelect, opts)
    opts = opts or {}

    local dropdown = Theme.CreatePanel(parent, "row")
    dropdown:SetSize(opts.width or 140, 22)
    dropdown:EnableMouse(true)
    Theme.TopSheen(dropdown)

    local label = Theme.CreateLabel(dropdown, "small", "text")
    label:SetPoint("LEFT", 6, 0)
    label:SetPoint("RIGHT", -18, 0)
    dropdown.label = label
    dropdown.text = label

    -- The arrow: the family's down chevron (tools/make_gem_marks.py),
    -- drawn where the solid arrow of four bars stood (7 wide, 4 tall, its
    -- middle 9.5 in from the box's right edge). A client not restarted
    -- since that art came keeps the bars.
    local arrow = {}
    local kit = ns.HouseKit
    if kit and kit.HasArt and kit.HasArt("ChevronDown") then
        local chevron = dropdown:CreateTexture(nil, "ARTWORK")
        chevron:SetSize(12, 12)
        chevron:SetPoint("CENTER", dropdown, "RIGHT", -9.5, 0)
        chevron:SetTexture(MARK_ART .. "ChevronDown")
        chevron:SetVertexColor(Theme.Unpack("muted"))
        chevron.isChevron = true
        arrow[1] = chevron
    else
        for row = 0, 3 do
            local bar = dropdown:CreateTexture(nil, "ARTWORK")
            bar:SetSize(7 - row * 2, 1)
            bar:SetPoint("TOPLEFT", dropdown, "RIGHT", -13 + row, 2 - row)
            bar:SetColorTexture(Theme.Unpack("muted"))
            arrow[#arrow + 1] = bar
        end
    end

    local menu = Theme.CreatePanel(parent, "panel", "borderLit")
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetPoint("TOPLEFT", dropdown, "BOTTOMLEFT", 0, -2)
    menu:SetPoint("TOPRIGHT", dropdown, "BOTTOMRIGHT", 0, -2)
    menu:EnableMouse(true)
    menu:Hide()
    dropdown.menu = menu

    -- The first option a long menu shows, and a slim bar saying how far
    -- through the list that is.
    menu.first = 1
    local thumb = menu:CreateTexture(nil, "OVERLAY")
    thumb:SetWidth(3)
    thumb:SetColorTexture(Theme.Unpack("borderLit"))
    thumb:Hide()

    dropdown.options = options or {}
    dropdown.selected = nil

    local entries = {}
    dropdown.entries = entries

    local function Rebuild()
        local count = #dropdown.options
        local shown = math.min(count, MENU_ROWS)
        local scrolls = count > shown
        menu.first = math.max(1, math.min(menu.first or 1, count - shown + 1))

        for index, option in ipairs(dropdown.options) do
            local entry = entries[index]
            if not entry then
                entry = CreateFrame("Button", nil, menu)
                entry:SetHeight(MENU_ROW_HEIGHT)
                -- Drawn in full and faded with SetAlpha: made with a colour
                -- alpha of 0, no hover ever showed (Tradeskills).
                entry.highlight = Theme.Fill(entry, "rowHover", nil, "ARTWORK")
                entry.highlight:SetAlpha(0)
                entry.label = Theme.CreateLabel(entry, "small", "text")
                entry.label:SetPoint("LEFT", 8, 0)
                entry.label:SetPoint("RIGHT", -8, 0)
                entry.mark = Theme.AccentStripe(entry, 2)
                -- Above the hover, which is near solid in glass.
                entry.mark:SetDrawLayer("ARTWORK", 1)
                entry.mark:Hide()

                local function Light(value) entry.highlight:SetAlpha(value) end
                entry:SetScript("OnEnter", function(self) Motion:Blend(self, "hover", 1, 0.08, Light) end)
                entry:SetScript("OnLeave", function(self) Motion:Blend(self, "hover", 0, 0.15, Light) end)
                entries[index] = entry
            end

            local slot = index - menu.first
            if slot >= 0 and slot < shown then
                local y = -4 - slot * MENU_ROW_HEIGHT
                entry:SetPoint("TOPLEFT", 1, y)
                entry:SetPoint("TOPRIGHT", scrolls and -7 or -1, y)
                entry.label:SetText(option.text)
                local on = option.value == dropdown.selected
                entry.label:SetTextColor(Theme.Unpack(on and "accent" or "text"))
                entry.mark:SetShown(on)
                entry.option = option
                entry:Show()
            else
                entry:Hide()
            end

            entry:SetScript("OnClick", function()
                -- A choice (Widgets.CreateChoice) calls its own onChange.
                if rawget(dropdown, "Pick") then return dropdown:Pick(option.value) end
                dropdown:SetValue(option.value)
                menu:Hide()
                if onSelect then onSelect(option.value, option) end
            end)
        end
        for index = count + 1, #entries do entries[index]:Hide() end

        menu:SetHeight(math.max(8, shown * MENU_ROW_HEIGHT + 8))

        thumb:SetShown(scrolls)
        if scrolls then
            local track = shown * MENU_ROW_HEIGHT
            local size = math.max(12, math.floor(track * shown / count))
            local offset = math.floor((track - size) * (menu.first - 1) / (count - shown) + 0.5)
            thumb:SetHeight(size)
            thumb:ClearAllPoints()
            thumb:SetPoint("TOPRIGHT", -2, -4 - offset)
        end
    end

    --- New options; the choice stays when it is still one of them.
    function dropdown:SetOptions(newOptions)
        self.options = newOptions or {}
        local value = self.options[1] and self.options[1].value
        for _, option in ipairs(self.options) do
            if option.value == self.selected then value = self.selected break end
        end
        self:SetValue(value)
        if menu:IsShown() then Rebuild() end
    end

    --- Show `value` as the choice, without calling onSelect.
    function dropdown:SetValue(value)
        self.selected = value
        for _, option in ipairs(self.options) do
            if option.value == value then
                label:SetText(option.text)
                return
            end
        end
        label:SetText(opts.placeholder or "")
    end

    function dropdown:GetValue()
        return self.selected
    end

    --- Down from the box, or up from it when the screen has no room below.
    local function Place()
        local up = false
        pcall(function()
            local scale = dropdown:GetEffectiveScale()
            local need = (menu:GetHeight() + 2) * scale
            local below = dropdown:GetBottom() * scale
            local above = UIParent:GetTop() * UIParent:GetEffectiveScale() - dropdown:GetTop() * scale
            up = below < need and above >= need
        end)
        menu:ClearAllPoints()
        if up then
            menu:SetPoint("BOTTOMLEFT", dropdown, "TOPLEFT", 0, 2)
            menu:SetPoint("BOTTOMRIGHT", dropdown, "TOPRIGHT", 0, 2)
        else
            menu:SetPoint("TOPLEFT", dropdown, "BOTTOMLEFT", 0, -2)
            menu:SetPoint("TOPRIGHT", dropdown, "BOTTOMRIGHT", 0, -2)
        end
    end

    -- The menu opens on UIParent at the box's own scale, so a window
    -- that scrolls (Settings) never cuts it off at its edge.
    local function Lift()
        pcall(function()
            if menu:GetParent() ~= UIParent then menu:SetParent(UIParent) end
            local mine, screen = dropdown:GetEffectiveScale(), UIParent:GetEffectiveScale()
            if mine and screen and screen > 0 then menu:SetScale(mine / screen) end
        end)
    end
    dropdown:HookScript("OnHide", function() menu:Hide() end)

    function dropdown:Toggle()
        if menu:IsShown() then
            menu:Hide()
            return
        end
        Lift()
        -- A long menu opens with the choice in view, near its middle.
        menu.first = 1
        for index, option in ipairs(self.options) do
            if option.value == self.selected then
                menu.first = index - math.floor(MENU_ROWS / 2)
                break
            end
        end
        Rebuild()
        Place()
        -- A window that sets its own strata (One Window does) takes the
        -- menu down with it, so lift it back on top each time it opens.
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:Show()
        menu:Raise()
        Motion:Run(menu, "open", 0.12, function(p) menu:SetAlpha(p) end)
    end

    dropdown:SetScript("OnMouseDown", function(self) self:Toggle() end)

    -- The wheel moves a long menu a row at a time.
    menu:EnableMouseWheel(true)
    menu:SetScript("OnMouseWheel", function(_, delta)
        local count = #dropdown.options
        if count <= MENU_ROWS then return end
        local step = (tonumber(delta) or 0) > 0 and -1 or 1
        local first = math.max(1, math.min(count - MENU_ROWS + 1, menu.first + step))
        if first ~= menu.first then
            menu.first = first
            Rebuild()
        end
    end)

    -- A click anywhere else closes the menu, as the game's own menus do. The
    -- event is asked for only while the menu is open, and inside a pcall: a
    -- client that does not know it raises, and the menu then stays open
    -- until picked from or clicked shut.
    menu:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    menu:SetScript("OnHide", function(self) pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    menu:SetScript("OnEvent", function(self)
        if self:IsMouseOver() or dropdown:IsMouseOver() then return end
        self:Hide()
    end)

    -- Its window closing takes the menu with it.
    dropdown:SetScript("OnHide", function() menu:Hide() end)

    --- How lit the box is under the mouse: its edge and its arrow.
    local function Light(p)
        local r, g, b = Motion.Mix("border", "borderLit", p)
        for _, edge in ipairs(dropdown.borderTextures or {}) do edge:SetColorTexture(r, g, b, 1) end
        local ar, ag, ab = Motion.Mix("muted", "accent", p)
        for _, bar in ipairs(arrow) do
            if rawget(bar, "isChevron") then bar:SetVertexColor(ar, ag, ab, 1) else bar:SetColorTexture(ar, ag, ab, 1) end
        end
    end
    dropdown:SetScript("OnEnter", function(self) Motion:Blend(self, "hover", 1, 0.12, Light) end)
    dropdown:SetScript("OnLeave", function(self) Motion:Blend(self, "hover", 0, 0.18, Light) end)

    dropdown:SetValue(nil)
    return dropdown
end

--- A drop-down in a stepper's place, for a setting that picks one of a
--- few words (the owner, 2026-10-23: drop-downs, never < > pickers). It
--- takes a stepper's opts (min, max, step, value, format, onChange) and
--- answers its calls: SetValue(value, silent), GetValue() and .text, so a
--- row swaps one for the other and nothing else changes. Number boxes stay
--- steppers. choice:Pick(value) is what a click on a line of its menu does.
function Widgets.CreateChoice(parent, opts)
    opts = opts or {}
    local step = opts.step or 1
    local low = opts.min or 0
    local high = opts.max or 100

    local function Clamp(value)
        value = low + math.floor((value - low) / step + 0.5) * step
        return math.max(low, math.min(high, value))
    end
    local function Words(value)
        return opts.format and opts.format(value) or tostring(value)
    end

    local options = {}
    for value = low, high, step do
        options[#options + 1] = { text = Words(value), value = value }
    end

    local choice = Widgets.CreateDropdown(parent, options, nil,
        { width = opts.width or Widgets.DropdownWidth(options, 100) })
    choice.text = choice.label

    local Show = choice.SetValue
    function choice:SetValue(value, silent)
        self.value = Clamp(tonumber(value) or low)
        -- The words are read again each time, since some follow the game
        -- (a level, a spec) and not only the value.
        for _, option in ipairs(self.options) do option.text = Words(option.value) end
        Show(self, self.value)
        if not silent and opts.onChange then opts.onChange(self.value) end
    end

    function choice:GetValue()
        return self.value
    end

    function choice:Pick(value)
        if self.menu then self.menu:Hide() end
        if Clamp(tonumber(value) or low) ~= self.value then self:SetValue(value) end
    end

    choice:SetValue(opts.value or low, true)
    return choice
end

--- A dropdown width that fits every option's words, never below `least`.
function Widgets.DropdownWidth(options, least)
    local widest = 0
    for _, option in ipairs(options or {}) do
        widest = math.max(widest, Theme.TextWidth("small", option.text))
    end
    return math.max(least or 0, math.ceil(widest) + 30)
end

--------------------------------------------------------------------------------
-- Tab strip
--
-- Farmer's tab strip (itself Tradeskills'), brought over for the hanging
-- tabs under the gear window: Upgrades, Enchants and Settings (a player
-- asked, the owner approved the mockup 2026-10-22).
--------------------------------------------------------------------------------

-- Room either side of a tab's name, and the narrowest a tab gets, when the
-- tabs are sized to their names.
local TAB_PAD = 20
local TAB_MIN = 56

--- Widths for tabs sized to their names: each name measured with room either
--- side, and what is left of `room` shared out, a little each, so a strip of
--- a few tabs does not stretch them wide. Nil when a name cannot be measured,
--- or when they do not all fit `room`.
local function NameWidths(buttons, room)
    local widths, total = {}, 0
    for index, button in ipairs(buttons) do
        local width = Theme.TextWidth(button.labelSize, button.label:GetText())
        if not width or width <= 0 then return nil end
        widths[index] = math.max(TAB_MIN, math.ceil(width) + TAB_PAD)
        total = total + widths[index]
    end

    if room and total > room then return nil end

    local extra = room and math.min(24, math.floor((room - total) / #buttons)) or 0
    for index in ipairs(widths) do widths[index] = widths[index] + extra end
    return widths
end

-- Hanging tabs (opts.hanging): how tall a tab is, and how far the one
-- showing reaches up over the window's rim to join it.
local HANG_HEIGHT = 26
local HANG_JOIN = 5

--- The metal edge round a hanging tab: down both sides and along the foot.
local function HangingEdges(button)
    local Gradient = ns.Titanforged and ns.Titanforged.Gradient
    local metalLo, metal = { 0.357, 0.267, 0.086 }, { 0.690, 0.545, 0.235 }
    local hi = { 0.941, 0.831, 0.541 }

    local function Edge(a, b, width, height)
        local edge = button:CreateTexture(nil, "BORDER", nil, 2)
        edge:SetPoint(a)
        edge:SetPoint(b)
        if width then edge:SetWidth(width) else edge:SetHeight(height) end
        return edge
    end

    local left = Edge("TOPLEFT", "BOTTOMLEFT", 2)
    local right = Edge("TOPRIGHT", "BOTTOMRIGHT", 2)
    local foot = Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
    button.edges = { left, right, foot }

    if Gradient then
        Gradient(left, "VERTICAL", hi, metalLo)
        Gradient(right, "VERTICAL", metal, metalLo)
        Gradient(foot, "HORIZONTAL", metal, hi)
    else
        for _, edge in ipairs({ left, right, foot }) do edge:SetColorTexture(Theme.Unpack("metal")) end
    end
end

--- An upgrade arrow, for better gear and what it gains: the family's block
--- arrow (tools/make_gem_marks.py), white, for the caller to color. A
--- sorted heading keeps the small triangle, SortArrow. A client not
--- restarted since that art came draws the triangle here too, turned to
--- point up.
function Widgets.CreateGainArrow(parent, size)
    local arrow = parent:CreateTexture(nil, "OVERLAY")
    local kit = ns.HouseKit
    if kit and kit.HasArt and kit.HasArt("UpgradeArrow") then
        arrow:SetTexture(MARK_ART .. "UpgradeArrow")
    else
        if ns.Titanforged then arrow:SetTexture(ns.Titanforged.MEDIA .. "SortArrow") end
        pcall(arrow.SetTexCoord, arrow, 0, 1, 1, 0)
    end
    arrow:SetSize(size, size)
    return arrow
end

--- A row of tabs, Tradeskills' tab strip. Each tab is { key, text, width };
--- a tab given no width is as wide as its name needs, and opts.width is the
--- room all of them have. opts.hanging hangs them below the strip's top
--- edge, as the game's own windows wear their tabs (Titanforged): anchor the
--- strip's top to the window's bottom.
function Widgets.CreateTabStrip(parent, tabs, onSelect, opts)
    opts = opts or {}
    local hanging = opts.hanging and true or false

    local strip = CreateFrame("Frame", nil, parent)
    strip:SetHeight(28)

    strip.tabs = {}
    -- False rather than nil until set: Farmer's test frames answer a field
    -- they were never given.
    strip.selected = false
    strip.lineX, strip.lineWidth = false, false

    -- In the Blizzard window style a resting tab's name is the game's gold,
    -- and hanging tabs wear the character window's tab art.
    local Look = ns.BlizzardLook
    local blizzard = Look and Look.On()
    local restKey = blizzard and "gilt" or "muted"

    --- How lit a tab is under the mouse, 0 to 1: its wash, its underline
    --- and its label.
    local function Hover(button, p)
        button.hover:SetAlpha(p)
        button.underline:SetAlpha(p)
        if strip.selected ~= button.key then
            button.label:SetTextColor(Motion.Mix(restKey, "text", p))
        end
    end

    for index, tab in ipairs(tabs) do
        local button = CreateFrame("Button", nil, strip)
        button:SetHeight(hanging and HANG_HEIGHT or 28)

        button.background = Theme.Fill(button, "panel")
        button.hover = Theme.Fill(button, "rowHover", 0.45, "BORDER")
        button.hover:SetAlpha(0)

        if hanging then
            HangingEdges(button)
            -- Each tab glows faintly gold when it is the one showing.
            if Theme.Halo then Theme.Halo(button, 6, 0) end
        end

        -- The tab showing sits in a soft gold light rising from its line.
        button.lit = button:CreateTexture(nil, "BORDER", nil, 1)
        button.lit:SetAllPoints(button)
        Theme.SetGradientAlpha(button.lit, "VERTICAL", "accent", hanging and 0.28 or 0.14, 0)
        button.lit:Hide()

        -- Under the mouse, a faint line along the tab's foot echoes the gold
        -- one under the tab showing. It is inset from the tab's edges and
        -- drawn on the tab, below the layer the gold line rides on, so the
        -- gold line passes over it as it slides, and the tab showing never
        -- lights its own.
        button.underline = button:CreateTexture(nil, "ARTWORK")
        button.underline:SetPoint("BOTTOMLEFT", 10, 0)
        button.underline:SetPoint("BOTTOMRIGHT", -10, 0)
        button.underline:SetHeight(1)
        button.underline:SetColorTexture(Theme.Unpack("muted"))
        button.underline:SetAlpha(0)

        -- A step smaller on a narrow tab given its width, so its name stays
        -- inside it. Tabs sized to their names are sized below.
        button.labelSize = tab.width and tab.width < 90 and "small" or "normal"
        button.label = Theme.CreateLabel(button, button.labelSize, restKey, "CENTER")
        button.label:SetPoint("CENTER", 0, 0)
        button.label:SetText(tab.text)

        if blizzard and hanging then Look.Tab(button) end

        button.key = tab.key
        button.fixedWidth = tab.width or false
        -- A tab marked right sits flush with the strip's right end (Settings
        -- is always last there, the owner 2026-10-27).
        button.right = tab.right and true or false

        button:SetScript("OnClick", function(self)
            strip:Select(self.key)
            if onSelect then onSelect(self.key) end
        end)

        button:SetScript("OnEnter", function(self)
            if strip.selected == self.key then return end
            Motion:Blend(self, "hover", 1, 0.12, function(p) Hover(self, p) end)
        end)

        button:SetScript("OnLeave", function(self)
            Motion:Blend(self, "hover", 0, 0.18, function(p) Hover(self, p) end)
        end)

        strip.tabs[index] = button
    end

    -- Tabs given no width are as wide as their names, at the full size when
    -- all of them fit opts.width and a step smaller when not. When a name
    -- cannot be measured they share the room equally.
    local sized, room = {}, opts.width
    for _, button in ipairs(strip.tabs) do
        if button.fixedWidth then
            if room then room = room - button.fixedWidth end
        else
            sized[#sized + 1] = button
        end
    end

    local widths = {}
    if #sized > 0 then
        local named = NameWidths(sized, room)
        if not named then
            for _, button in ipairs(sized) do
                button.labelSize = "small"
                button.label:SetFont(Theme.FONT, Theme.sizes.small, "")
            end
            named = NameWidths(sized, room)
        end

        for index, button in ipairs(sized) do
            widths[button] = named and named[index]
                or (room and math.min(96, math.floor(room / #sized)) or 96)
        end
    end

    -- Hanging tabs stand a little apart, so each reads as its own tab.
    local gap = hanging and 3 or 0
    local x = 0
    for _, button in ipairs(strip.tabs) do
        local width = button.fixedWidth or widths[button]
        if hanging then
            button:SetPoint("TOPLEFT", x, 0)
            width = math.max(1, width - gap)
        else
            button:SetPoint("BOTTOMLEFT", x, 0)
        end
        button:SetWidth(width)
        button.left, button.span = x, width
        x = x + width + gap
    end

    -- Tabs marked right move to the far end of the strip, keeping their
    -- order, when the strip has room for them. Again when the window it
    -- hangs from changes width (strip:SetRoom).
    local packed = math.max(x, 1)
    local function PlaceRight(width)
        local full = packed
        if (hanging or opts.spread) and type(width) == "number" and width > packed then
            local right = width
            for index = #strip.tabs, 1, -1 do
                local button = strip.tabs[index]
                if button.right then
                    right = right - button.span
                    button.left = right
                    right = right - gap
                    full = width
                end
            end
        end
        strip:SetWidth(full)
    end
    PlaceRight(opts.width)
    -- A strip along a window's top (opts.spread) sends them right too.
    local function SeatRight()
        for _, button in ipairs(strip.tabs) do
            if button.right and hanging then
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT", button.left, 0)
            elseif button.right and opts.spread then
                button:ClearAllPoints()
                button:SetPoint("BOTTOMLEFT", button.left, 0)
            end
        end
    end
    SeatRight()

    -- One gold line for the whole strip, gliding to the tab picked, with a
    -- soft glow over it. Both ride on a layer of their own above the tabs:
    -- drawn on the strip itself they sat under every tab's fill (a frame's
    -- children draw over it) and never showed.
    local layer = CreateFrame("Frame", nil, strip)
    layer:SetAllPoints(strip)
    local ok, level = pcall(strip.GetFrameLevel, strip)
    if ok and type(level) == "number" then layer:SetFrameLevel(level + 3) end
    pcall(layer.EnableMouse, layer, false)
    strip.lineLayer = layer

    local line = layer:CreateTexture(nil, "OVERLAY")
    line:SetHeight(2)
    line:SetColorTexture(Theme.Unpack("accent"))
    line:Hide()
    strip.line = line

    local glow = layer:CreateTexture(nil, "ARTWORK")
    glow:SetHeight(7)
    glow:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", -2, 0)
    glow:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", 2, 0)
    Theme.SetGradientAlpha(glow, "VERTICAL", "accent", 0.32, 0)
    pcall(glow.SetBlendMode, glow, "ADD")
    glow:Hide()
    strip.lineGlow = glow
    if blizzard and hanging then Look.TabStrip(strip) end

    --- Put the line under `button`, sliding there from wherever it is now,
    --- so a tab picked mid-slide turns the line round rather than making it
    --- jump back first.
    local function MarkTab(button)
        local fromX, fromWidth = strip.lineX or button.left, strip.lineWidth or button.span
        local still = fromX == button.left and fromWidth == button.span

        line:Show()
        glow:Show()

        -- Hung from the tab it is heading for, so it lands exactly under it;
        -- only the distance still to go is worked out.
        Motion:Run(line, "slide", still and 0 or 0.22, function(p)
            local x = fromX + (button.left - fromX) * p
            local width = fromWidth + (button.span - fromWidth) * p
            strip.lineX, strip.lineWidth = x, width

            line:ClearAllPoints()
            line:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", x - button.left, 0)
            line:SetWidth(math.max(1, width))
        end)
    end

    --- The strip's room changed (its window grew): the tabs marked right
    --- move to its new right end.
    function strip:SetRoom(width)
        PlaceRight(width)
        if opts.spread then SeatRight() end
        local picked = self.selected
        self.selected = false
        self.lineX, self.lineWidth = false, false
        if picked then self:Select(picked) end
    end

    function strip:Select(key)
        self.selected = key

        for _, button in ipairs(self.tabs) do
            local active = button.key == key
            button.selected = active
            Motion:Stop(button, "hover")
            Motion:SetValue(button, "hover", 0)
            button.hover:SetAlpha(0)
            button.underline:SetAlpha(0)
            button.lit:SetShown(active)
            button.label:SetTextColor(Theme.Unpack(active and (hanging and "accentHi" or "accent") or restKey))
            button.background:SetColorTexture(Theme.Unpack(active and "header" or (hanging and "window" or "panel")))
            if hanging then
                -- The tab showing is taller, reaching up over the window's
                -- rim so it joins the window, and glows.
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT", strip, "TOPLEFT", button.left, active and HANG_JOIN or 0)
                button:SetHeight(HANG_HEIGHT + (active and HANG_JOIN or 0))
                if rawget(button, "haloTextures") then Theme.SetHalo(button, active and 0.22 or 0) end
            end
            if active then MarkTab(button) end
            if blizzard then Look.SelectTab(button, active) end
        end
    end

    return strip
end

--------------------------------------------------------------------------------
-- Size grip
--
-- The house size grip, brought over from Farmer's Widgets.lua (the owner,
-- 2026-10-11: every window gets one): a small square
-- with a gold edge and six gold dots in a stair, hung outside a window's
-- bottom right corner. Drag it and the whole window grows or shrinks from its
-- top left corner, text and all; right-click it for the normal size. Only the
-- window's scale moves while dragging, so nothing is filled or laid out
-- again and no line is cut that was whole before. The size is saved, in
-- percent, when the drag ends.
--------------------------------------------------------------------------------

Widgets.SIZE_MIN, Widgets.SIZE_MAX = 50, 150
Widgets.SIZE_GRIP = 20

--- A size in percent, kept within bounds and whole; 100 for nothing.
function Widgets.ClampSize(value, low, high)
    value = tonumber(value)
    if not value or value ~= value then return 100 end
    low, high = low or Widgets.SIZE_MIN, high or Widgets.SIZE_MAX
    return math.floor(math.max(low, math.min(high, value)) + 0.5)
end

function Widgets.SizeText(percent)
    return ("%d%%"):format(math.floor((tonumber(percent) or 100) + 0.5))
end

--- A frame's own scale, or 1 when it cannot say.
local function ScaleOf(frame)
    local ok, scale = pcall(function() return frame:GetScale() end)
    if ok and type(scale) == "number" and scale > 0 then return scale end
    return 1
end

--- The largest size, in percent, at which `frame` (its trim and the grip
--- included) fits on the screen. Never under 100: a window that was taller
--- than the screen at its normal size is still drawn that way.
function Widgets.FitSize(frame, high)
    high = high or Widgets.SIZE_MAX
    local ok, width, height, wide, tall = pcall(function()
        return UIParent:GetWidth(), UIParent:GetHeight(), frame:GetWidth(), frame:GetHeight()
    end)
    if not (ok and type(width) == "number" and type(height) == "number" and width > 0 and height > 0
        and type(wide) == "number" and wide > 0 and type(tall) == "number" and tall > 0) then
        return high
    end
    local fit = math.min(width / (wide + 40), height / (tall + 60))
    return math.max(100, math.min(high, math.floor(fit * 100)))
end

--- Draw `frame` at a saved size, kept on the screen.
function Widgets.ApplySize(frame, percent, low, high)
    if not frame then return end
    local size = math.min(Widgets.ClampSize(percent, low, high), Widgets.FitSize(frame, high))
    pcall(frame.SetScale, frame, size / 100)
end

--- The grip. `opts`:
---   get()            the saved size in percent (nil means 100)
---   save(percent)    keep a new size, account wide
---   min, max         bounds in percent (50 and 150 unless given)
---   below            how far the window's trim hangs under its bottom edge
---   beside           hang to the right of the corner instead of under it
---   onStart()        before a drag (hide what sits outside the window)
---   done(percent)    after a drag or a right-click: save the window's spot,
---                    put back what was hidden, dock it again
---   name             "window" or "panel", for the tooltip
-- The grip's tooltip, whole for each window kind so a translation can put
-- its own article and word order round the noun.
local L = ns.L or setmetatable({ Format = string.format }, { __index = function(_, key) return key end })
local GRIP_TIPS = {
    window = L["Drag to make the window bigger or smaller."],
    panel = L["Drag to make the panel bigger or smaller."],
}

function Widgets.CreateSizeGrip(frame, opts)
    opts = opts or {}
    local low, high = opts.min or Widgets.SIZE_MIN, opts.max or Widgets.SIZE_MAX
    local name = opts.name or "window"

    local grip = Theme.CreatePanel(frame, "panel", "borderLit")
    grip:SetSize(Widgets.SIZE_GRIP, Widgets.SIZE_GRIP)
    if opts.beside then
        grip:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 3, 0)
    else
        grip:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", -6, -((opts.below or 0) + 3))
    end
    grip:SetFrameLevel((frame:GetFrameLevel() or 0) + 20)
    grip:EnableMouse(true)
    if Theme.TopSheen then Theme.TopSheen(grip) end

    -- Six gold dots in a stair down to the bottom right corner, the shape
    -- every resizable window in the game wears, drawn from plain colour.
    local dots = {}
    for row = 0, 2 do
        for column = 2 - row, 2 do
            local dot = grip:CreateTexture(nil, "ARTWORK")
            dot:SetSize(3, 3)
            dot:SetPoint("BOTTOMRIGHT", grip, "BOTTOMRIGHT", -3 - (2 - column) * 5, 3 + (2 - row) * 5)
            dot:SetColorTexture(Theme.Unpack("accent"))
            dots[#dots + 1] = dot
        end
    end
    grip.dots = dots

    local function Light(on)
        Theme.SetBorderColor(grip, on and "accent" or "borderLit")
        for _, dot in ipairs(dots) do
            dot:SetColorTexture(Theme.Unpack(on and "accentHi" or "accent"))
        end
    end

    local function Saved()
        return Widgets.ClampSize(opts.get and opts.get() or 100, low, high)
    end

    --- Put the window at `percent` with its top left corner where it is.
    local function Resize(percent)
        local old = ScaleOf(frame)
        local scale = percent / 100
        local ok, left, top = pcall(function() return frame:GetLeft(), frame:GetTop() end)
        frame:SetScale(scale)
        if ok and type(left) == "number" and type(top) == "number" then
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * old / scale, top * old / scale)
        end
    end

    local function Track(self)
        local cx, cy = GetCursorPosition()
        local uiScale = UIParent:GetEffectiveScale()
        if not (cx and cy and type(uiScale) == "number" and uiScale > 0) then return end
        cx, cy = cx / uiScale, cy / uiScale

        -- The size that keeps the cursor where it took hold of the grip:
        -- the width's and the height's answers averaged, so a drag off the
        -- diagonal still feels right. Only the scale moves, and only when
        -- it moved a whole percent.
        local width = cx - self.grabX - self.anchorLeft
        local height = self.anchorTop - (cy + self.grabY)
        local percent = Widgets.ClampSize((width / self.wide + height / self.tall) / 2 * 100, low, high)
        percent = math.min(percent, self.fit)
        local scale = percent / 100
        if math.abs(scale - ScaleOf(frame)) < 0.005 then return end

        frame:SetScale(scale)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", self.anchorLeft / scale, self.anchorTop / scale)

        if GameTooltip:IsOwned(self) then
            GameTooltip:SetText(Widgets.SizeText(percent), Theme.Unpack("accentHi"))
            GameTooltip:Show()
        end
    end

    local function StopSizing(self)
        if not self.sizing then return end
        self.sizing = false
        self:SetScript("OnUpdate", nil)
        local percent = Widgets.ClampSize(ScaleOf(frame) * 100, low, high)
        if opts.save then opts.save(percent) end
        if opts.done then opts.done(percent) end
    end

    grip:SetScript("OnMouseDown", function(self, button)
        if button == "RightButton" then
            Resize(100)
            if opts.save then opts.save(100) end
            if opts.done then opts.done(100) end
            return
        end
        if button ~= "LeftButton" then return end

        if ns.Motion and ns.Motion.Stop then pcall(ns.Motion.Stop, ns.Motion, frame, "open", true) end

        local scale = ScaleOf(frame)
        local ok, left, top, wide, tall = pcall(function()
            return frame:GetLeft(), frame:GetTop(), frame:GetWidth(), frame:GetHeight()
        end)
        local cx, cy = GetCursorPosition()
        local uiScale = UIParent:GetEffectiveScale()
        if not (ok and type(left) == "number" and type(top) == "number"
            and type(wide) == "number" and wide > 0 and type(tall) == "number" and tall > 0
            and cx and cy and type(uiScale) == "number" and uiScale > 0) then
            return
        end

        -- All in the screen's units, which do not change with the window's.
        self.wide, self.tall = wide, tall
        self.anchorLeft, self.anchorTop = left * scale, top * scale
        self.grabX = cx / uiScale - (self.anchorLeft + wide * scale)
        self.grabY = (self.anchorTop - tall * scale) - cy / uiScale
        self.fit = Widgets.FitSize(frame, high)

        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)

        if opts.onStart then opts.onStart() end
        self.sizing = true
        self:SetScript("OnUpdate", Track)
    end)
    grip:SetScript("OnMouseUp", StopSizing)
    grip:SetScript("OnHide", StopSizing)

    grip:SetScript("OnEnter", function(self)
        Light(true)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Widgets.SizeText(ScaleOf(frame) * 100), Theme.Unpack("accentHi"))
        GameTooltip:AddLine(GRIP_TIPS[name] or GRIP_TIPS.window, 1, 1, 1, true)
        GameTooltip:AddLine(L["Right-click to go back to normal size."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function()
        Light(false)
        GameTooltip:Hide()
    end)

    grip.Saved = Saved
    return grip
end

--- The grip on a window dressed in the house frame, its size saved in
--- `ns.db[key]` and drawn at that size now. `done` runs after a drag or a
--- right-click, to save where the window now stands.
function Widgets.WindowGrip(frame, key, done)
    Widgets.ApplySize(frame, ns.db and ns.db[key])
    local trim = rawget(frame, "titan")
    local below = 0
    if trim and ns.Titanforged and ns.Titanforged.Reach then
        local _, _, _, bottom = ns.Titanforged.Reach(trim)
        if type(bottom) == "number" then below = bottom end
    end
    return Widgets.CreateSizeGrip(frame, {
        below = below,
        get = function() return ns.db and ns.db[key] end,
        save = function(percent) if ns.db then ns.db[key] = percent end end,
        done = done,
    })
end

--------------------------------------------------------------------------------
-- Item rows answer the game's item clicks
--
-- Anywhere the game shows an item, Shift-click puts its link in the chat box
-- and Ctrl-click tries gear on. Every item row in the addon does the same
-- (the owner, 2026-11-21), through this one helper. Shift-click links only
-- while a chat box is open, so a row's own Shift job (if it has one) keeps
-- working when it is shut. The game's own click handler does the work where
-- it is there; every call is inside a pcall.
--------------------------------------------------------------------------------

--- The game's answer to IsModifiedClick(kind) (CHATLINK, DRESSUP), which
--- follows the player's own key choice; else the plain key.
local function ModifiedClick(kind, key)
    local modified = _G.IsModifiedClick
    if type(modified) == "function" then
        local ok, on = pcall(modified, kind)
        if ok then return on and true or false end
    end
    local down = _G[key]
    if type(down) ~= "function" then return false end
    local ok, on = pcall(down)
    return ok and on and true or false
end

--- True while the player has a chat box open to type in.
function Widgets.ChatBoxOpen()
    local util = _G.ChatFrameUtil
    local active = (type(util) == "table" and type(util.GetActiveWindow) == "function" and util.GetActiveWindow)
        or _G.ChatEdit_GetActiveWindow
    if type(active) ~= "function" then return false end
    local ok, box = pcall(active)
    return ok and box ~= nil and true or false
end

--- The item's full link, from the one given or the game's item cache; nil
--- while the game has not loaded the item yet (it is asked to).
function Widgets.ItemLink(itemID, link)
    if type(link) == "string" and link:find("item:", 1, true) then return link end
    itemID = tonumber(itemID)
    if not itemID then return nil end
    local items = type(_G.C_Item) == "table" and _G.C_Item or nil
    local info = (items and type(items.GetItemInfo) == "function" and items.GetItemInfo) or _G.GetItemInfo
    if type(info) == "function" then
        local ok, _, found = pcall(info, itemID)
        if ok and type(found) == "string" then return found end
    end
    if items and type(items.RequestLoadItemDataByID) == "function" then
        pcall(items.RequestLoadItemDataByID, itemID)
    end
    return nil
end

--- Ctrl-click alone: try gear on. For rows whose Shift-click already links.
-- @return true when the click was taken
function Widgets.ItemTryOn(itemID, link)
    if not ModifiedClick("DRESSUP", "IsControlKeyDown") then return false end
    if ModifiedClick("CHATLINK", "IsShiftKeyDown") then return false end
    return Widgets.ItemClick(itemID, link)
end

--- Shift-click or Ctrl-click on an item row, as the game's bags take them:
--- Shift with a chat box open puts the link in it, Ctrl tries gear on.
--- Anything else is left to the row.
-- @return true when the click was taken
function Widgets.ItemClick(itemID, link)
    local chat = ModifiedClick("CHATLINK", "IsShiftKeyDown")
    local dress = not chat and ModifiedClick("DRESSUP", "IsControlKeyDown")
    if not (chat or dress) then return false end
    if chat and not Widgets.ChatBoxOpen() then return false end

    link = Widgets.ItemLink(itemID, link)
    if not link then
        itemID = tonumber(itemID)
        -- Trying on needs only the number; a chat link needs the whole link.
        if chat or not itemID then return false end
        link = "item:" .. itemID
    end

    local handle = _G.HandleModifiedItemClick
    if type(handle) == "function" then
        local ok, taken = pcall(handle, link)
        if ok and taken then return true end
    end

    local call
    if chat then
        local util = _G.ChatFrameUtil
        call = (type(util) == "table" and type(util.InsertLink) == "function" and util.InsertLink)
            or _G.ChatEdit_InsertLink
    else
        call = _G.DressUpItemLink or _G.DressUpLink
    end
    if type(call) ~= "function" then return false end
    local ok, taken = pcall(call, link)
    return ok and taken and true or false
end

--- The game's own tooltip for an item, beside `owner`.
-- @return true when the game drew it
function Widgets.ItemTooltip(owner, itemID, link, anchor)
    local tip = _G.GameTooltip
    if not (tip and owner) then return false end
    link = Widgets.ItemLink(itemID, link)
    itemID = tonumber(itemID)
    if not (link or itemID) then return false end
    pcall(tip.SetOwner, tip, owner, anchor or "ANCHOR_RIGHT")
    local shown = false
    if link then shown = pcall(tip.SetHyperlink, tip, link) end
    if not shown and itemID and type(tip.SetItemByID) == "function" then
        shown = pcall(tip.SetItemByID, tip, itemID)
    end
    return shown and true or false
end
