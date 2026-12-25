-- Blackthornes Equipment -- UI/Theme.lua
-- Palette and panel construction.
--
-- Farmer's Theme.lua, which is Tradeskills' palette: the three addons are worn
-- together and should read as one set. Everything is built from plain
-- textures rather than Blizzard backdrops, which keeps the look consistent and
-- avoids depending on BackdropTemplate being present on this client.

local _, ns = ...

local Theme = {}
ns.Theme = Theme

Theme.colors = {
    window    = { 0.067, 0.055, 0.039 },   -- #110E0A outermost shell
    panel     = { 0.102, 0.086, 0.067 },   -- #1A1611
    header    = { 0.129, 0.106, 0.075 },   -- #211B13
    row       = { 0.165, 0.137, 0.094 },   -- #2A2318
    rowHover  = { 0.204, 0.169, 0.114 },   -- #342B1D
    -- Dark glass (2026-10-10, asked to calm the gold glare behind list
    -- rows; Tradeskills' palette has the same): rows sit in the well they
    -- are recessed in, a faint band apart, with a fine line under each.
    -- Hover lifts a little and keeps the gold to the row's edge.
    glass       = { 0.090, 0.075, 0.055 },   -- #17130E
    glassAlt    = { 0.059, 0.047, 0.031 },   -- #0F0C08, the well itself
    glassHover  = { 0.125, 0.102, 0.071 },   -- #201A12
    glassActive = { 0.141, 0.122, 0.078 },   -- #241F14, gold in the dark

    border    = { 0.290, 0.235, 0.141 },   -- #4A3C24
    borderLit = { 0.420, 0.353, 0.227 },   -- #6B5A3A

    accent    = { 0.784, 0.643, 0.302 },   -- #C8A44D
    -- Titanforged (2026-10-04): the lit gold of a hovered edge, the gold of
    -- a button's label, the dark ink on a gold button, the dark well a list
    -- sits recessed in, and the dim metal edge of a button at rest.
    accentHi  = { 0.945, 0.831, 0.533 },   -- #F1D488
    gilt      = { 0.941, 0.824, 0.494 },   -- #F0D27E
    ink       = { 0.110, 0.078, 0.024 },   -- #1C1406
    well      = { 0.059, 0.047, 0.031 },   -- #0F0C08
    metal     = { 0.541, 0.427, 0.180 },   -- #8A6D2E
    -- Bronze Plate buttons (2026-12-04): the main button's face fades from
    -- bronzeTop to bronzeBottom (bronzeLit* under the mouse) in a metal
    -- edge; every other button's face fades from plateTop to plateBottom.
    bronzeTop       = { 0.227, 0.184, 0.110 },   -- #3A2F1C
    bronzeBottom    = { 0.110, 0.086, 0.051 },   -- #1C160D
    bronzeLitTop    = { 0.290, 0.235, 0.133 },   -- #4A3C22
    bronzeLitBottom = { 0.141, 0.110, 0.063 },   -- #241C10
    plateTop        = { 0.149, 0.125, 0.086 },   -- #262016
    plateBottom     = { 0.078, 0.063, 0.039 },   -- #14100A
    plateShadow     = { 0, 0, 0 },               -- the words' drop shadow
    good      = { 0.310, 0.820, 0.545 },   -- #4FD18B, an upgrade
    warn      = { 0.910, 0.757, 0.353 },
    loss      = { 0.898, 0.376, 0.310 },   -- #E5604F, a downgrade, or a close button under the mouse
    quest     = { 0.400, 0.690, 1.000 },   -- #66B0FF, a quest reward in the upgrade finder
    dungeon   = { 0.722, 0.522, 1.000 },   -- #B885FF, a dungeon drop in the upgrade finder
    raid      = { 1.000, 0.478, 0.851 },   -- #FF7AD9, a raid drop: raids are much harder, so they stand apart
    craft     = { 1.000, 0.584, 0.302 },   -- #FF954D, crafted gear in the upgrade finder
    offSpec   = { 0.345, 0.651, 1.000 },   -- #58A6FF, an upgrade only for the Off Spec (Logic/OffSpec.lua)

    -- Column headings in the game's own yellow.
    heading   = { 1.000, 0.820, 0.000 },   -- #FFD100
    text      = { 1.000, 1.000, 1.000 },   -- #FFFFFF, plain values in white as the game draws them
    muted     = { 0.608, 0.573, 0.486 },   -- #9B927C
    dim       = { 0.478, 0.443, 0.369 },   -- #7A715E
    -- Grey words while a panel is see-through (2026-12-04): light
    -- parchment, so they read over grass, snow or fire.
    mutedSeeThrough = { 0.937, 0.902, 0.812 },   -- #EFE6CF
}

-- The house font, the game's own. The Font choice on the All Addons page
-- (UI/SharedChoices.lua) can swap it once the save is in, so Theme.FONT is
-- looked up as it is read rather than kept.
local HOUSE_FONT do
    local ok, path = pcall(function() return (GameFontNormal:GetFont()) end)
    HOUSE_FONT = (ok and path) or [[Fonts\FRIZQT__.TTF]]
end

--- The font to draw with. Also puts the Colors choice into the palette,
--- once, the first time it is asked after the save is in.
function Theme.Font()
    local Shared = ns.SharedChoices
    if Shared and Shared.FontPath then
        Shared:Recolor(Theme.colors)
        return Shared:FontPath(HOUSE_FONT)
    end
    return HOUSE_FONT
end

setmetatable(Theme, { __index = function(_, key)
    if key == "FONT" then return Theme.Font() end
end })

-- The sizes at Normal text size.
Theme.BASE_SIZES = {
    tiny = 10,
    small = 11,
    normal = 12,
    large = 14,
    title = 16,
}

-- Text size (Tradeskills' setting, asked for here 2026-10-09): Large and
-- Larger add a point or two to every size this addon draws.
Theme.TEXT_STEPS = { normal = 0, large = 1, larger = 2 }

-- Read once, the first time a size is asked for after the saved settings
-- are in: text drawn before a change and after it would not match, so a
-- change waits for /reload.
local textStep

--- The points added to every size: 0, 1 or 2.
function Theme.TextStep()
    if textStep then return textStep end
    if not ns.db then return 0 end
    textStep = Theme.TEXT_STEPS[ns.db.textSize] or 0
    return textStep
end

-- Looked up rather than stored, so the step is added wherever a size is
-- read: Theme.sizes.small is 11 at Normal, 13 at Larger.
Theme.sizes = setmetatable({}, {
    __index = function(_, key)
        local base = Theme.BASE_SIZES[key]
        if base then return base + Theme.TextStep() end
    end,
})

function Theme.Unpack(key, alpha)
    local Shared = ns.SharedChoices
    if Shared and Shared.Recolor then Shared:Recolor(Theme.colors) end
    local color = Theme.colors[key] or Theme.colors.text
    return color[1], color[2], color[3], alpha or 1
end

--- Flat filled texture covering a frame.
function Theme.Fill(frame, key, alpha, layer)
    local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetAllPoints(frame)
    texture:SetColorTexture(Theme.Unpack(key, alpha))
    return texture
end

--- One-pixel border drawn as four edge textures, so it stays crisp at any size.
function Theme.Border(frame, key, alpha)
    local r, g, b, a = Theme.Unpack(key or "border", alpha)
    local edges = {}

    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local edge = frame:CreateTexture(nil, "BORDER")
        edge:SetColorTexture(r, g, b, a)

        if side == "TOP" then
            edge:SetPoint("TOPLEFT")
            edge:SetPoint("TOPRIGHT")
            edge:SetHeight(1)
        elseif side == "BOTTOM" then
            edge:SetPoint("BOTTOMLEFT")
            edge:SetPoint("BOTTOMRIGHT")
            edge:SetHeight(1)
        elseif side == "LEFT" then
            edge:SetPoint("TOPLEFT")
            edge:SetPoint("BOTTOMLEFT")
            edge:SetWidth(1)
        else
            edge:SetPoint("TOPRIGHT")
            edge:SetPoint("BOTTOMRIGHT")
            edge:SetWidth(1)
        end

        edges[#edges + 1] = edge
    end

    frame.borderTextures = edges
    return edges
end

--- Recolour a border drawn by Theme.Border.
function Theme.SetBorderColor(frame, key, alpha)
    if not frame.borderTextures then return end

    local r, g, b, a = Theme.Unpack(key, alpha)
    for _, edge in ipairs(frame.borderTextures) do
        edge:SetColorTexture(r, g, b, a)
    end
end

--- A panel: filled background plus a border.
function Theme.CreatePanel(parent, backgroundKey, borderKey)
    local panel = CreateFrame("Frame", nil, parent)
    panel.background = Theme.Fill(panel, backgroundKey or "panel")

    if borderKey ~= false then
        Theme.Border(panel, borderKey or "border")
    end

    return panel
end

--- A text label.
function Theme.CreateLabel(parent, size, colorKey, justify)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:SetFont(Theme.Font(), Theme.sizes[size] or size or Theme.sizes.normal, "")
    label:SetTextColor(Theme.Unpack(colorKey or "text"))
    label:SetJustifyH(justify or "LEFT")
    label:SetWordWrap(false)
    return label
end

--------------------------------------------------------------------------------
-- Words over the world (see-through panels, 2026-12-04)
--------------------------------------------------------------------------------

-- While a panel is see-through every word gets a thin black outline and the
-- grey ones (muted, dim) turn light parchment. What each word had is kept,
-- so the glass coming back puts it all back. A row's redraw sets its color
-- again: the word's own SetTextColor and SetFont are wrapped once, so a
-- redraw while see-through keeps the look and still updates what goes back.
local overWorld = setmetatable({}, { __mode = "k" })
local wrapped = setmetatable({}, { __mode = "k" })

local function Outlined(flags)
    return type(flags) == "string" and flags:find("OUTLINE") ~= nil
end

local function WithOutline(flags)
    if type(flags) ~= "string" or flags == "" then return "OUTLINE" end
    return flags .. ",OUTLINE"
end

local function Near(a, b) return math.abs(a - b) < 0.01 end

--- True for the house greys: the words that turn parchment.
function Theme.IsGreyWord(r, g, b)
    r, g, b = tonumber(r), tonumber(g), tonumber(b)
    if not (r and g and b) then return false end
    for _, key in ipairs({ "muted", "dim" }) do
        local c = Theme.colors[key]
        if c and Near(r, c[1]) and Near(g, c[2]) and Near(b, c[3]) then return true end
    end
    return false
end

local function Wrap(label)
    if wrapped[label] then return end
    wrapped[label] = true
    local ownColor, ownFont = label.SetTextColor, label.SetFont
    label.SetTextColor = function(self, r, g, b, a)
        local was = overWorld[self]
        if was then
            was.r, was.g, was.b, was.a = r, g, b, a
            if Theme.IsGreyWord(r, g, b) then
                local c = Theme.colors.mutedSeeThrough
                return ownColor(self, c[1], c[2], c[3], a)
            end
        end
        return ownColor(self, r, g, b, a)
    end
    label.SetFont = function(self, font, size, flags, ...)
        local was = overWorld[self]
        if was then
            was.flags = flags
            if not Outlined(flags) then flags = WithOutline(flags) end
        end
        return ownFont(self, font, size, flags, ...)
    end
end

--- Turn one word's see-through look on or off.
function Theme.WordOverWorld(label, on)
    if type(label) ~= "table" or type(label.GetObjectType) ~= "function" then return end
    local ok, kind = pcall(label.GetObjectType, label)
    if not ok or kind ~= "FontString" then return end
    if on then
        if overWorld[label] then return end
        local okFont, font, size, flags = pcall(label.GetFont, label)
        if not okFont or not font or not size then return end
        -- Banners and floats with their own outline are left alone.
        if Outlined(flags) then return end
        local okColor, r, g, b, a = pcall(label.GetTextColor, label)
        if not okColor then r, g, b, a = nil, nil, nil, nil end
        Wrap(label)
        overWorld[label] = { flags = flags or "", r = r, g = g, b = b, a = a }
        pcall(label.SetFont, label, font, size, flags or "")
        if r and g and b then pcall(label.SetTextColor, label, r, g, b, a) end
    else
        local was = overWorld[label]
        if not was then return end
        overWorld[label] = nil
        local okFont, font, size = pcall(label.GetFont, label)
        if okFont and font and size then pcall(label.SetFont, label, font, size, was.flags or "") end
        if was.r and was.g and was.b then pcall(label.SetTextColor, label, was.r, was.g, was.b, was.a) end
    end
end

--- The see-through look on every word in `frame` and the frames inside it.
function Theme.WordsOverWorld(frame, on)
    if type(frame) ~= "table" then return end
    if type(frame.GetRegions) == "function" then
        local regions = { pcall(frame.GetRegions, frame) }
        for i = 2, #regions do Theme.WordOverWorld(regions[i], on) end
    end
    if type(frame.GetChildren) == "function" then
        local children = { pcall(frame.GetChildren, frame) }
        for i = 2, #children do Theme.WordsOverWorld(children[i], on) end
    end
end

-- One unanchored, unbounded label per size, for measuring text: a label
-- anchored at both ends reports the width it was given, not the width its
-- text wants.
local measures = {}

--- How wide `text` is in pixels at a label size, as the game draws it.
--
-- The game's font runs wider than any fixed width we could guess, which is
-- how "Loot a corpse and it shows up he..." happened. Measure instead.
function Theme.TextWidth(size, text)
    if type(text) ~= "string" or text == "" then return 0 end

    local label = measures[size]
    if not label then
        label = Theme.CreateLabel(UIParent, size, "text")
        label:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 0, -200)
        label:SetAlpha(0)
        measures[size] = label
    end

    -- Colour codes take no room on screen.
    label:SetText((text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))

    -- The unbounded width where the client has it, else the plain one.
    local width
    for _, method in ipairs({ "GetUnboundedStringWidth", "GetStringWidth" }) do
        if not width and type(label[method]) == "function" then
            local ok, value = pcall(label[method], label)
            width = ok and tonumber(value) or nil
        end
    end

    return math.ceil(width or 0)
end

--- How tall a label's text runs at its width: the client's answer, else a
--- measure of its words.
function Theme.TextHeight(label, size, width)
    local text = label:GetText() or ""
    if text == "" then return 0 end
    local ok, height = pcall(label.GetStringHeight, label)
    if ok and type(height) == "number" and height > 0 then return height end
    local lines = 0
    for part in (text .. "\n"):gmatch("(.-)\n") do
        local plain = part:gsub("|H.-|h", ""):gsub("|h", "")
        lines = lines + math.max(1, math.ceil(Theme.TextWidth(size, plain) / math.max(1, width)))
    end
    return lines * ((Theme.sizes[size] or 10) + 2)
end

--- `text` in a palette color, as the game's own color code.
function Theme.Colored(key, text)
    local r, g, b = Theme.Unpack(key)
    return ("|cff%02x%02x%02x%s|r"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5),
        math.floor(b * 255 + 0.5), text)
end

function Theme.Shown(frame)
    if not frame then return false end
    local ok, shown = pcall(frame.IsShown, frame)
    return ok and shown == true
end

--- A sorted column's triangle, pointing down with `down`.
function Theme.SortArrow(parent, size, down)
    local arrow = parent:CreateTexture(nil, "OVERLAY")
    if ns.Titanforged then arrow:SetTexture(ns.Titanforged.MEDIA .. "SortArrow") end
    arrow:SetSize(size, size)
    if down then pcall(arrow.SetTexCoord, arrow, 0, 1, 1, 0) end
    return arrow
end

--- Is a page on screen? Not while its window is closed or folded.
function Theme.OnScreen(page)
    if not Theme.Shown(page) then return false end
    local ok, visible = pcall(page.IsVisible, page)
    if ok and type(visible) == "boolean" then return visible end
    return true
end

--- A plain hover: a title and a line of words.
function Theme.Tip(frame, title, words, anchor)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, anchor or "ANCHOR_RIGHT")
        GameTooltip:AddLine(title, Theme.Unpack("accent"))
        if words then GameTooltip:AddLine(words, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

--- The fine line under a dark glass row.
function Theme.RowLine(row)
    local line = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    line:SetColorTexture(Theme.Unpack("border", 0.6))
    return line
end

--- The gold edge at a row's left, hidden until it is lit.
function Theme.RowEdge(row, width)
    local edge = row:CreateTexture(nil, "ARTWORK")
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetWidth(width or 3)
    edge:Hide()
    row.edge = edge
    return edge
end

--- Dress a row in dark glass: `glass` and `glassAlt` in turn, the line and
--- the edge. Returns the line.
function Theme.DressRow(row, index, width)
    row.restKey = index % 2 == 0 and "glassAlt" or "glass"
    row.background = Theme.Fill(row, row.restKey)
    Theme.RowEdge(row, width)
    return Theme.RowLine(row)
end

--- A dark glass row that takes both mouse buttons, and its line.
function Theme.GlassRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    local line = Theme.DressRow(row, index)
    if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    return row, line
end

--- A glass row's color now: picked, under the mouse, or at rest.
function Theme.PaintRow(row)
    local picked = rawget(row, "picked") == true
    local over = rawget(row, "over") == true
    row.background:SetColorTexture(Theme.Unpack(picked and "glassActive" or over and "glassHover" or row.restKey))
    row.edge:SetShown(picked or over)
    row.edge:SetColorTexture(Theme.Unpack(picked and "accentHi" or "accent"))
end

--- Sink a panel into the window, as the game's inset panels sit: a darker
--- well, a shadow falling from its top edge and a faint light along its foot.
function Theme.Recess(frame)
    -- Read raw: the test stubs answer any missing field with a function.
    local background = rawget(frame, "background")
    if background then background:SetColorTexture(Theme.Unpack("well")) end

    local shadow = frame:CreateTexture(nil, "BACKGROUND", nil, 3)
    shadow:SetPoint("TOPLEFT", 1, -1)
    shadow:SetPoint("TOPRIGHT", -1, -1)
    shadow:SetHeight(14)
    shadow:SetColorTexture(0, 0, 0, 1)
    local ok = type(CreateColor) == "function" and type(shadow.SetGradient) == "function"
        and pcall(shadow.SetGradient, shadow, "VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0.6))
    if not ok then shadow:Hide() end

    local foot = frame:CreateTexture(nil, "BORDER", nil, 2)
    foot:SetPoint("BOTTOMLEFT", 1, 0)
    foot:SetPoint("BOTTOMRIGHT", -1, 0)
    foot:SetHeight(1)
    foot:SetColorTexture(1, 1, 1, 0.05)

    if rawget(frame, "borderTextures") then
        Theme.SetBorderColor(frame, "border", 0.8)
        -- The top edge in shadow, so the panel reads as sunk rather than raised.
        local top = frame.borderTextures[1]
        if top then top:SetColorTexture(0.024, 0.020, 0.012, 1) end
    end
    return shadow
end

function Theme.CreateDivider(parent, key)
    local divider = parent:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(Theme.Unpack(key or "border"))
    divider:SetHeight(1)
    return divider
end

--------------------------------------------------------------------------------
-- House trim, shared with Blackthornes Tradeskills and Farmer
--
-- The same few touches their Theme.lua draws, so the windows read as one set:
-- a gold stripe down the left of a header and a faint sheen along the top of
-- a raised surface.
--------------------------------------------------------------------------------

--- A gold stripe down the left edge of a header or band.
function Theme.AccentStripe(frame, width, alpha)
    local stripe = frame:CreateTexture(nil, "ARTWORK")
    stripe:SetPoint("TOPLEFT")
    stripe:SetPoint("BOTTOMLEFT")
    stripe:SetWidth(width or 3)
    stripe:SetColorTexture(Theme.Unpack("accent", alpha))
    return stripe
end

--- A faint lighter line along the top edge, so a flat fill reads as a raised
--- surface rather than a hole.
function Theme.TopSheen(frame, alpha)
    local sheen = frame:CreateTexture(nil, "BORDER")
    sheen:SetPoint("TOPLEFT", 1, -1)
    sheen:SetPoint("TOPRIGHT", -1, -1)
    sheen:SetHeight(1)
    sheen:SetColorTexture(1, 1, 1, alpha or 0.05)
    return sheen
end

--- Light a gradient made by Theme.SetGradientAlpha to `p` of its full
--- strength, hiding it at 0. The alpha goes into the gradient itself and the
--- texture hides when dark: faded with SetAlpha alone, Tradeskills' hover
--- wash showed lit on every row of a list on Forever (seen 2026-10-10).
function Theme.LightGradient(texture, orientation, key, fromAlpha, toAlpha, p)
    p = math.max(0, math.min(1, tonumber(p) or 0))
    texture:SetShown(p > 0)
    if p > 0 then
        Theme.SetGradientAlpha(texture, orientation, key, fromAlpha * p, toAlpha * p)
    end
end

--------------------------------------------------------------------------------
-- Glow
--
-- Farmer's neon edge, so the four addons' windows glow the same way.
--------------------------------------------------------------------------------

--- Shade `texture` from one alpha of a palette colour to another, along
--- "VERTICAL" (bottom to top) or "HORIZONTAL" (left to right). Where the
--- client cannot draw a gradient it gets one flat, fainter wash instead.
--- Returns true when the gradient was drawn.
function Theme.SetGradientAlpha(texture, orientation, key, fromAlpha, toAlpha)
    local r, g, b = Theme.Unpack(key or "accent")
    texture:SetColorTexture(1, 1, 1, 1)

    local ok = false
    if type(CreateColor) == "function" and type(texture.SetGradient) == "function" then
        ok = pcall(texture.SetGradient, texture, orientation,
            CreateColor(r, g, b, fromAlpha), CreateColor(r, g, b, toAlpha))
    end

    if not ok then
        texture:SetColorTexture(r, g, b, math.max(fromAlpha, toAlpha) * 0.4)
    end
    return ok
end

--- A soft glow round the outside of a frame, fading out from its edge.
--- Returns the four sides, so a caller can brighten or dim them together
--- with Theme.SetHalo.
function Theme.Halo(frame, spread, alpha, key)
    spread = spread or 6
    local sides = {}

    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local halo = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
        pcall(halo.SetBlendMode, halo, "ADD")

        if side == "TOP" or side == "BOTTOM" then
            local out = side == "TOP" and 1 or -1
            -- Running past the corners, so the glow has no dark notches.
            halo:SetPoint(side .. "LEFT", frame, side .. "LEFT", -spread, out * spread)
            halo:SetPoint(side .. "RIGHT", frame, side .. "RIGHT", spread, out * spread)
            halo:SetHeight(spread)
        else
            local out = side == "LEFT" and -1 or 1
            halo:SetPoint("TOP" .. side, frame, "TOP" .. side, out * spread, 0)
            halo:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, out * spread, 0)
            halo:SetWidth(spread)
        end

        halo.side = side
        sides[#sides + 1] = halo
    end

    frame.haloTextures = sides
    frame.haloKey = key
    -- Where it settles; Motion:Open flares it from brighter as a window opens.
    frame.haloRest = alpha or 0.12
    Theme.SetHalo(frame, frame.haloRest, key)
    return sides
end

--- Relight a halo drawn by Theme.Halo: `alpha` at the frame's edge, in the
--- palette colour `key` (its own colour, else gold).
function Theme.SetHalo(frame, alpha, key)
    local sides = frame and frame.haloTextures
    if not sides then return end

    key = key or frame.haloKey or "accent"
    alpha = math.max(0, tonumber(alpha) or 0)

    for _, halo in ipairs(sides) do
        -- The bright end sits against the frame.
        if halo.side == "TOP" then
            Theme.SetGradientAlpha(halo, "VERTICAL", key, alpha, 0)
        elseif halo.side == "BOTTOM" then
            Theme.SetGradientAlpha(halo, "VERTICAL", key, 0, alpha)
        elseif halo.side == "LEFT" then
            Theme.SetGradientAlpha(halo, "HORIZONTAL", key, 0, alpha)
        else
            Theme.SetGradientAlpha(halo, "HORIZONTAL", key, alpha, 0)
        end
        halo:SetShown(alpha > 0)
    end
end

--- The house window shell: dark fill, lit border and the gold halo round it.
function Theme.Window(frame)
    Theme.Fill(frame, "window")
    Theme.Border(frame, "borderLit")
    Theme.Halo(frame, 10, 0.14)
end

--------------------------------------------------------------------------------
-- Item icons
--------------------------------------------------------------------------------

local FALLBACK_ICON = [[Interface\Icons\INV_Misc_QuestionMark]]

--- An item's icon texture, or nil while the game has not sent it. Read in a
--- pcall: inside an instance the client can hand back values that raise.
function Theme.ItemIcon(item)
    local id = ns.Items.ItemIDOf(item)
    if not id then return nil end

    local calls = { type(C_Item) == "table" and C_Item.GetItemIconByID or false, _G.GetItemIcon or false }
    for _, fn in ipairs(calls) do
        if type(fn) == "function" then
            local ok, icon = pcall(function()
                local value = fn(id)
                -- A number or a path, copied so a secret value raises here.
                if type(value) == "number" then return value + 0 end
                if type(value) == "string" then return value .. "" end
            end)
            if ok and icon then return icon end
        end
    end
    return nil
end

--- The quality colour of an item (r, g, b), or nil when not known yet or
--- plain: grey and white items keep the quiet house border, so green and
--- better stand out.
function Theme.QualityColor(item)
    local id = ns.Items and ns.Items.ItemIDOf(item)
    if not id then return nil end

    local _, _, quality = ns.Items.Call({ "C_Item.GetItemInfo", "GetItemInfo" }, id)
    -- Compared inside the pcall: a client value could be one that raises.
    local ok, number = pcall(function()
        local value = tonumber(quality)
        if value and value >= 2 then return value end
    end)
    if not ok or not number then return nil end

    local r, g, b = ns.Items.Call({ "C_Item.GetItemQualityColor", "GetItemQualityColor" }, number)
    local fine = pcall(function() return r + g + b end)
    if fine and type(r) == "number" then return r, g, b end
    return nil
end

--- A square item icon in a thin frame that takes the item's quality colour.
function Theme.CreateItemIcon(parent, size)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(size, size)
    holder.background = Theme.Fill(holder, "panel")
    Theme.Border(holder, "border")

    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    holder.icon = icon

    holder:Hide()
    return holder
end

--- Show an item in an icon made by CreateItemIcon, or hide it for none.
function Theme.SetItemIcon(holder, item)
    if not holder then return end
    if not item then
        holder:Hide()
        return
    end

    holder.icon:SetTexture(Theme.ItemIcon(item) or FALLBACK_ICON)
    local r, g, b = Theme.QualityColor(item)
    local alpha = 0.9
    if not r and ns.ItemLook then
        -- Grey and white get the same ring, softer, as in every addon's
        -- lists (UI/ItemLook.lua).
        local quality = ns.ItemLook.QualityOf(item)
        if quality == 0 or quality == 1 then
            r, g, b = ns.ItemLook.Color(quality)
            alpha = ns.ItemLook.PLAIN_ALPHA
        end
    end
    if r then
        for _, edge in ipairs(holder.borderTextures or {}) do edge:SetColorTexture(r, g, b, alpha) end
    else
        Theme.SetBorderColor(holder, "border")
    end
    holder:Show()
end

--------------------------------------------------------------------------------
-- Bronze Plate buttons (2026-12-04)
--
-- The same in all five addons. A button's face is lighter at the top like
-- worn metal: bronze for the main button, a plain dark plate for the rest.
-- The colors live here, so Widgets.CreateButton never names one.
--------------------------------------------------------------------------------

--- How much darker a held button's face goes: one step toward black.
Theme.PLATE_PRESSED = 0.3

--- Paint a Bronze Plate face on `texture`. `primary` picks the bronze face;
--- `p` (0 to 1) lights the bronze face toward its hover colors (a plain
--- plate keeps its face under the mouse); `pressed` drops it one step
--- darker. Where the client cannot draw a gradient the face is one flat
--- color between the two.
function Theme.PaintPlate(texture, primary, p, pressed)
    if not texture then return end
    p = math.max(0, math.min(1, tonumber(p) or 0))

    local top = { Theme.Unpack(primary and "bronzeTop" or "plateTop") }
    local bottom = { Theme.Unpack(primary and "bronzeBottom" or "plateBottom") }
    if primary and p > 0 then
        local litTop = { Theme.Unpack("bronzeLitTop") }
        local litBottom = { Theme.Unpack("bronzeLitBottom") }
        for i = 1, 3 do
            top[i] = top[i] + (litTop[i] - top[i]) * p
            bottom[i] = bottom[i] + (litBottom[i] - bottom[i]) * p
        end
    end
    if pressed then
        local keep = 1 - Theme.PLATE_PRESSED
        for i = 1, 3 do
            top[i] = top[i] * keep
            bottom[i] = bottom[i] * keep
        end
    end

    local ok = ns.Titanforged.Gradient(texture, "VERTICAL", bottom, top)
    texture.plateTop, texture.plateBottom = top, bottom
    return ok
end

--- A Bronze Plate button's words: a black drop shadow, one pixel down and
--- right, so gold words stay sharp on the dark face.
function Theme.PlateLabel(label)
    if not label then return end
    pcall(label.SetShadowColor, label, Theme.Unpack("plateShadow"))
    pcall(label.SetShadowOffset, label, 1, -1)
end

--- The faint light line inside a main button's top edge.
function Theme.PlateSheen(sheen, primary)
    if not sheen then return end
    sheen:SetColorTexture(Theme.Unpack("accentHi", 0.18))
    sheen:SetShown(primary and true or false)
end
