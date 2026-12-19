-- The glass look (UI/GlassLook.lua), outside WoW. The same test in all five
-- Blackthornes addons, apart from the addon's name.
--
-- What must hold:
--   1. Without Blackthornes UI nothing changes: the palette is the house's,
--      colors keep the alpha a caller asks for, windows wear the house frame
--      and buttons the house plate.
--   2. With Blackthornes UI loaded, or on and loadable (it loads after this
--      addon), the palette turns to glass, colors carry their own alpha,
--      windows wear the glass frame with a close gem that closes, and
--      buttons paint as glass.
--   3. Blackthornes UI turned off, not loadable or missing: no glass.
--   4. The player's pick of the Blizzard window style wins over glass.
--   5. The choice is read once: Blackthornes UI loading later in the same
--      session does not turn a house-drawn session to glass.
--   6. See-Through fades the whole glass body and button faces, not only
--      the rim. The game ignores SetAlpha on a shaded texture (one with
--      SetGradient), so a fade must paint each piece again.
--   7. Buttons are Bronze Plate in glass: solid dark faces, the main one
--      bronze, never the solid gold the owner turned down (2026-12-10).
--      Square, in a thin gold edge, with a bevel lit from above; switches
--      a groove with a diamond knob (the new look, 2026-12-15).
--   8. Windows and panels on their own keep below Blackthornes UI's bar:
--      the Your Run card sat over it (2026-12-10). The insets a window
--      reads back are the house's own, so reading them and setting them
--      back never takes the bar twice: each visit to Butler pushed the
--      one window's highest spot one bar further down (2026-12-10).
--      A panel open at login is built before the bar: the bar is read
--      again once the world comes in, and each time it shows, hides or
--      changes size (2026-12-12). A bar the player unlocked and left
--      lower down holds nothing under it, and windows follow the bar each
--      time it is set in a new place: a drag fires no OnSizeChanged
--      (Blackthornes UI's Unlock Bar, 2026-12-14). In a fight a protected
--      window is left as it is until the fight ends (2026-12-15).
--   9. A hanging tab strip's picked tab is as solid as the tabs at rest,
--      with a gold tint: it was see-through, so the world showed through
--      Butler's Your Bags tab (2026-12-10).
--  10. Glass.GemRoom says how far in from the right edge a button beside
--      the gems starts, clear of all three: the gems sat over Butler's Bags
--      button and Equipment's Settings tab (2026-12-10).
--  11. Glass words carry a soft shadow. Lists sink a step and filter rows
--      and headings rise one, fading with See-Through; none of it is made
--      with the glass look off. A tab strip's line is out while a band
--      shows right under it, and back when the band hides (FILE_VERSION 18).

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("glasslook")
local check = suite.check

local NAMES = { "C_AddOns", "IsAddOnLoaded", "GetAddOnEnableState", "UnitName", "CreateColor",
    "BlackthornesOneWindow" }
local saved = {}
for _, name in ipairs(NAMES) do saved[name] = rawget(_G, name) end

--- Load the addon with Blackthornes UI in the state given:
--- "loaded", "enabled" (on, loads later), "unloadable", "off" or "missing".
local function Load(state, style)
    _G.UnitName = function() return "Tester" end
    _G.CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
    _G.IsAddOnLoaded = nil
    _G.GetAddOnEnableState = nil
    _G.C_AddOns = {
        IsAddOnLoaded = function(name) return name == "Blackthornes_UI" and state == "loaded" end,
        GetAddOnEnableState = function(name)
            if name ~= "Blackthornes_UI" then return 0 end
            if state == "loaded" or state == "enabled" or state == "unloadable" then return 2 end
            return 0
        end,
        IsAddOnLoadable = function(name)
            if name ~= "Blackthornes_UI" then return false end
            return state ~= "unloadable" and state ~= "missing"
        end,
    }
    local ns = env.Load()
    if style and ns.db then ns.db.windowStyle = style end
    return ns
end

local function Window(ns)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(400, 300)
    return frame
end

-- 1. Without Blackthornes UI.
do
    local ns = Load("missing")
    local Glass, Theme = ns.GlassLook, ns.Theme
    check("the file loads", Glass ~= nil)
    check("no glass", Glass.On() == false)
    check("the window color is the house's", Theme.colors.window[4] == nil)
    local _, _, _, a = Theme.Unpack("glassAlt", 0.5)
    check("a caller's alpha stays", a == 0.5, a)
    local _, _, _, full = Theme.Unpack("window")
    check("no alpha asked is whole", full == 1, full)
    local trim = ns.Titanforged:Dress(Window(ns), { title = "Window", close = function() end })
    check("the house frame", type(trim) == "table" and not rawget(trim, "glass"))
    local face = env.Stub()
    Theme.PaintPlate(face, false, 0, false)
    check("buttons wear the house plate", face.plateTop and face.plateTop[1] < 0.5)
    local houseSwitch = ns.Widgets.CreateSwitch(Window(ns), "Test:", function() end, false)
    check("the house switch", rawget(houseSwitch, "glassSwitch") == nil)
end

-- 2. With Blackthornes UI loaded.
do
    local ns = Load("loaded")
    local Glass, Theme = ns.GlassLook, ns.Theme
    check("glass with Blackthornes UI loaded", Glass.On() == true)
    check("the window is see-through glass", Theme.colors.window[4] == 0.96, Theme.colors.window[4])
    local rr, rg, rb, a = Theme.Unpack("glassAlt", 1)
    check("a row's own alpha counts", a > 0 and a < 0.5, a)
    check("a row painted solid is dark, not white", rr < 0.25 and rg < 0.25 and rb < 0.25, rr)
    local hr = Theme.Unpack("rowHover")
    check("a hover painted solid is dark, not white", hr < 0.3, hr)
    local _, _, _, half = Theme.Unpack("panel", 0.5)
    check("a caller's alpha is folded in", math.abs(half - 0.46) < 1e-6, half)
    local r, g, b, t = Theme.Unpack("text")
    check("values are a warm near white", r > 0.9 and g > 0.88 and b > 0.85 and r >= b and t == 1)
    local closed = false
    local frame = Window(ns)
    local trim = ns.Titanforged:Dress(frame, { title = "Window", close = function() closed = true end })
    check("the glass frame", type(trim) == "table" and rawget(trim, "glass") == true)
    check("the frame keeps its trim", rawget(frame, "titan") == trim)
    check("a name in the corner", trim.plate and trim.plate.label ~= nil)
    local close = trim.closeButton
    check("a close gem", close ~= nil)
    if close then close:GetScript("OnClick")(close) end
    check("the close gem closes", closed)
    -- The close gem (the owner's pick, 2026-12-10): a bold X on a calm red,
    -- no edge at rest, a gold edge under the mouse.
    do
        local G = ns.GlassLook
        -- A button and textures that keep what is set on them, the same in
        -- every addon's fake game.
        local function Keeper()
            return setmetatable({}, { __index = function() return function() end end })
        end
        local function Texture()
            local t = Keeper()
            function t:SetTexture(path) self._tex = path end
            function t:GetTexture() return self._tex end
            function t:SetSize(w, h) self._w, self._h = w, h end
            function t:GetWidth() return self._w end
            function t:SetVertexColor(r, g, b2, a2) self._vc = { r, g, b2, a2 == nil and 1 or a2 } end
            function t:GetVertexColor() return unpack(self._vc or { 1, 1, 1, 1 }) end
            return t
        end
        local function Gem(art)
            local button = Keeper()
            function button:SetSize(w, h) self._w, self._h = w, h end
            function button:GetWidth() return self._w end
            function button:CreateTexture() return Texture() end
            local had = G.HasArt
            G.HasArt = art
            G.Gem(button, "close")
            G.HasArt = had
            return button
        end
        local gem = Gem(function() return true end)
        local tex = gem.cross:GetTexture()
        check("the close gem's X is the bold one", type(tex) == "string" and tex:find("close_x") ~= nil, tex)
        local share = gem.cross:GetWidth() / gem:GetWidth()
        check("drawn two thirds of the gem's width", math.abs(share - 0.66) < 0.01, share)
        local fr, fg, _, fa = gem.disc:GetVertexColor()
        check("a dark red at its rim", math.abs(fr - 142 / 255) < 0.01 and math.abs(fg - 51 / 255) < 0.01
            and fa > 0.9, fr)
        local lr, lg = gem.glassLight:GetVertexColor()
        check("lit a calm red in its body", gem.glassLight:GetTexture():find("gem_light") ~= nil
            and math.abs(lr - 194 / 255) < 0.01 and math.abs(lg - 88 / 255) < 0.01, lr)
        check("a light inside its top", gem.glassShine:GetTexture():find("gem_shine") ~= nil)
        check("a thin dark ring round it", gem.glassOutline:GetTexture():find("disc") ~= nil
            and select(4, gem.glassOutline:GetVertexColor()) > 0.5)
        check("no edge of its own", select(4, gem.ring:GetVertexColor()) == 0)
        gem.PaintGlass(1)
        local er, eg, eb, ea = gem.ring:GetVertexColor()
        check("a gold edge under the mouse", ea == 1 and er > eb and math.abs(eg - 226 / 255) < 0.01, eg)
        gem.PaintGlass(0)
        check("and none after", select(4, gem.ring:GetVertexColor()) == 0)
        local old = Gem(function(name) return name ~= "close_x" end)
        local oldTex = old.cross:GetTexture()
        local oldShare = old.cross:GetWidth() / old:GetWidth()
        check("an older Blackthornes UI: its thin X, drawn bigger", type(oldTex) == "string"
            and oldTex:find("cross") ~= nil and math.abs(oldShare - 1.05) < 0.01, oldShare)
        local flat = Gem(function(name) return name ~= "gem_light" end)
        local flatRed = flat.disc:GetVertexColor()
        check("without the light's art, one calm red", math.abs(flatRed - 168 / 255) < 0.01
            and rawget(flat, "glassLight") == nil and rawget(flat, "glassOutline") == nil, flatRed)
    end
    check("reaches nowhere past its edges", select(1, ns.Titanforged.Reach(trim)) == 0)
    -- 7. Bronze Plate in glass.
    local plain, on, held = env.Stub(), env.Stub(), env.Stub()
    Theme.PaintPlate(plain, false, 0, false)
    Theme.PaintPlate(on, true, 0, false)
    Theme.PaintPlate(held, true, 0, true)
    check("a plain button is a solid smoked glass face", plain.plateTop and plain.plateTop[1] < 0.3
        and plain.plateAlpha[1] >= 0.9 and plain.plateAlpha[2] >= 0.9, plain.plateTop and plain.plateTop[1])
    check("lighter at the top", plain.plateTop and plain.plateTop[1] > plain.plateBottom[1])
    check("a switch that is on is bronze", on.plateTop and on.plateTop[1] > on.plateTop[3]
        and on.plateTop[1] < 0.6 and on.plateAlpha[1] >= 0.9, on.plateTop and on.plateTop[1])
    check("held, a step darker", held.plateTop and held.plateTop[1] < on.plateTop[1])
    local main = ns.Widgets.CreateButton(Window(ns), "Go", function() end, { primary = true })
    local face = main and main.background
    check("the main button is bronze, never solid gold", face and rawget(face, "glassMain") == nil
        and face.plateTop[1] < 0.6 and face.plateTop[1] > face.plateTop[3], face and face.plateTop and face.plateTop[1])
    if main and main.Light then main.Light(1) end
    check("under the mouse the bronze lights", face and face.plateTop[1] > on.plateTop[1])
    local _, _, _, shadow = Theme.Unpack("plateShadow")
    check("the words keep their black shadow", shadow == 1, shadow)

    -- Square Bronze Plate with a bevel lit from above, in a thin gold edge,
    -- and switches as a groove with a diamond knob (the new look,
    -- 2026-12-15). The file is the same in all five; Tradeskills' test
    -- reads the colors drawn.
    local Glass = ns.GlassLook
    local lit, down = env.Stub(), env.Stub()
    Theme.PaintPlate(lit, false, 1, false)
    Theme.PaintPlate(down, false, 0, true)
    check("under the mouse a plain face lightens a step", lit.plateTop[1] > plain.plateTop[1])
    check("held, a plain face sinks: darker at the top", down.plateTop[1] < down.plateBottom[1])
    local button = ns.Widgets.CreateButton(Window(ns), "Go", function() end)
    check("a button has a dark line along its foot", rawget(button, "glassBevel") ~= nil)
    local edges = rawget(button, "borderTextures")
    check("its edges take the glass's color", type(edges) == "table" and rawget(edges[1], "glassEdge") == true)
    local rest = Glass.EdgeColor(button)
    check("a thin gold edge", math.abs(rest[1] - 230 / 255) < 0.01 and math.abs(rest[4] - 0.38) < 0.01, rest[4])
    local value = ns.Motion.Value
    ns.Motion.Value = function() return 1 end
    local hot = Glass.EdgeColor(button)
    ns.Motion.Value = value
    check("brighter under the mouse", hot[4] > 0.7, hot[4])
    local hasArt = Glass.HasArt
    Glass.HasArt = function() return true end
    local switch = ns.Widgets.CreateSwitch(Window(ns), "Test:", function() end, false)
    Glass.HasArt = hasArt
    check("a switch is a groove with a diamond knob", rawget(switch, "glassSwitch") == true
        and rawget(switch, "glassFill") ~= nil)
    switch.knob.SetTexture = function(self, path) self._art = path end
    switch:SetChecked(true)
    local art = rawget(switch.knob, "_art")
    check("on, the knob turns gold", type(art) == "string" and art:find("knob_on") ~= nil, art)
    local point, _, _, x = switch.knob:GetPoint()
    check("centred where the round one was", point == "CENTER" and x == 27, x)
    -- Blackthornes UI's proportions: groove a third of the height, the gold
    -- in it a fifth (Tradeskills' test checks the diamond's size).
    local tall = switch.box:GetHeight()
    check("the groove a third of the switch's height",
        math.abs(switch.glassGroove:GetHeight() - tall / 3) < 0.01, switch.glassGroove:GetHeight())
    check("the gold in it a fifth", math.abs(switch.glassFill:GetHeight() - tall / 5) < 0.01,
        switch.glassFill:GetHeight())
    -- A button the game turns off fades its face, edge and gold words
    -- together, as Blackthornes UI's own; Enable brings them back.
    local game = ns.Widgets.CreateButton(Window(ns), "Go", function() end)
    game.IsEnabled = function() return false end
    game:GetScript("OnDisable")(game)
    local gameFace = game.background
    check("the game's Disable fades the face", math.abs(gameFace.plateAlpha[1] - 0.97 * Glass.DIM) < 0.01,
        gameFace.plateAlpha[1])
    local words = rawget(game.label, "_color")
    check("its words stay gold", words and math.abs(words[1] - 230 / 255) < 0.01
        and math.abs(words[2] - 188 / 255) < 0.01, words and words[1])
    check("and its edge fades", Glass.EdgeColor(game)[4] < 0.2)
    game.IsEnabled = function() return true end
    game:GetScript("OnEnable")(game)
    check("Enable brings it back", gameFace.plateAlpha[1] > 0.9, gameFace.plateAlpha[1])
    local portrait = ns.Titanforged:Dress(Window(ns), { title = "Window", portrait = true })
    check("a window that wore the portrait keeps its corner clear",
        portrait.plate and portrait.plate:IsShown() == false)
end

-- 8. Below Blackthornes UI's bar.
do
    local ns = Load("loaded")
    local Glass, Theme = ns.GlassLook, ns.Theme
    check("glass for the bar checks", Glass.On() == true)
    UIParent._top = 768
    local bar = env.Stub({ _shown = true })
    bar.GetBottom = function() return 768 - 31 end
    _G.BlackthornesUIBar = bar
    check("the bar reaches 31 down, with its gap", Glass.BarDrop() == 31 + Glass.BAR_GAP, Glass.BarDrop())

    local function Clamped(frame)
        frame.SetClampRectInsets = function(self, l, r, t, b) self.clamp = { l, r, t, b } end
        frame.GetClampRectInsets = function(self)
            local c = rawget(self, "clamp") or { 0, 0, 0, 0 }
            return c[1], c[2], c[3], c[4]
        end
        return frame
    end
    local frame = Clamped(Window(ns))
    Theme.Fill(frame, "window", 0.94)
    check("a window on its own keeps below the bar", frame.clamp and frame.clamp[3] == 31 + Glass.BAR_GAP,
        frame.clamp and frame.clamp[3])
    frame:SetClampRectInsets(-2, 2, 6, -2)
    check("the house's own insets still count", frame.clamp[1] == -2 and frame.clamp[3] == 6 + 31 + Glass.BAR_GAP
        and frame.clamp[4] == -2, frame.clamp[3])
    bar._shown = false
    frame:GetScript("OnShow")(frame)
    check("the bar hidden: only the house's insets", frame.clamp[3] == 6, frame.clamp[3])
    bar._shown = true

    local inside = Clamped(CreateFrame("Frame", nil, frame))
    Theme.Fill(inside, "panel")
    check("a piece inside a window is left alone", rawget(inside, "clamp") == nil)

    -- Farmer's Your Run card itself, which sat over the bar.
    if ns.RecapUI then
        local create = _G.CreateFrame
        _G.CreateFrame = function(kind, name, ...)
            local made = create(kind, name, ...)
            if name == "BlackthornesFarmerRecap" then Clamped(made) end
            return made
        end
        local ok, err = pcall(function() ns.RecapUI:Build() end)
        _G.CreateFrame = create
        local card = ns.RecapUI.frame
        check("the Your Run card is built", ok and card ~= nil, err)
        check("the Your Run card keeps below the bar", card and rawget(card, "clamp")
            and card.clamp[3] == 31 + Glass.BAR_GAP, card and rawget(card, "clamp") and card.clamp[3])
    end
    _G.BlackthornesUIBar = nil
end

-- 8b. The insets a window reads back are the house's own. Butler reads the
-- one window's insets, sets them with its tabs' reach and puts them back
-- as it leaves. Each read gave the bar's room as if the house had asked
-- for it, so every visit to Butler pushed the window's highest spot one
-- bar further down the screen (2026-12-10).
do
    local ns = Load("loaded")
    local Glass, Theme = ns.GlassLook, ns.Theme
    UIParent._top = 768
    local bar = env.Stub({ _shown = true })
    bar.GetBottom = function() return 768 - 31 end
    _G.BlackthornesUIBar = bar
    local drop = 31 + Glass.BAR_GAP

    local function Clamped(frame)
        frame.SetClampRectInsets = function(self, l, r, t, b) self.clamp = { l, r, t, b } end
        frame.GetClampRectInsets = function(self)
            local c = rawget(self, "clamp") or { 0, 0, 0, 0 }
            return c[1], c[2], c[3], c[4]
        end
        return frame
    end
    local frame = Clamped(Window(ns))
    Theme.Fill(frame, "window")
    frame:SetClampRectInsets(0, 0, 0, 0)
    local _, _, top = frame:GetClampRectInsets()
    check("the insets read back are the house's own", top == 0, top)
    for _ = 1, 7 do
        local l, r, t, b = frame:GetClampRectInsets()
        frame:SetClampRectInsets(l, r, t, -32)
        frame:SetClampRectInsets(l, r, t, b)
    end
    check("read and set back 7 times, the window still goes up to the bar",
        frame.clamp[3] == drop, frame.clamp[3])
    check("and its bottom inset is back", frame.clamp[4] == 0, frame.clamp[4])

    -- Butler's own steps as it comes into the one window and leaves.
    if ns.ButlerTabs and ns.ButlerTabs.HoldTabsOnScreen then
        local one = Clamped(Window(ns))
        Theme.Fill(one, "window")
        one:SetClampRectInsets(0, 0, 0, 0)
        for _ = 1, 7 do
            ns.ButlerTabs:HoldTabsOnScreen(one)
            check("with Butler in, its tabs are held on screen", one.clamp[4] == -ns.ButlerTabs.REACH,
                one.clamp[4])
            ns.ButlerTabs:LetTabsGo()
        end
        check("7 visits to Butler, the one window still goes up to the bar",
            one.clamp[3] == drop, one.clamp[3])
    end

    -- Two of the five keep the same window: the bar counts once.
    local other = Load("loaded")
    UIParent._top = 768
    other.GlassLook.KeepBelowBar(frame)
    frame:SetClampRectInsets(0, 0, 0, 0)
    frame:GetScript("OnShow")(frame)
    check("kept by two addons, the bar counts once", frame.clamp[3] == drop, frame.clamp[3])
    _G.BlackthornesUIBar = nil
end

-- 8c. A panel open at login is built and shown before Blackthornes UI
-- builds its bar (that addon loads after this one), so the bar was never
-- counted until the panel was closed and opened again. Once everyone has
-- logged in the bar is read again, and from then on each time it shows,
-- hides or changes size.
do
    local ns = Load("loaded")
    local Glass, Theme = ns.GlassLook, ns.Theme
    UIParent._top = 768
    _G.BlackthornesUIBar = nil
    local drop = 31 + Glass.BAR_GAP

    local function Clamped(frame)
        frame.sets = 0
        frame.SetClampRectInsets = function(self, l, r, t, b)
            self.clamp = { l, r, t, b }
            self.sets = self.sets + 1
        end
        frame.GetClampRectInsets = function(self)
            local c = rawget(self, "clamp") or { 0, 0, 0, 0 }
            return c[1], c[2], c[3], c[4]
        end
        return frame
    end
    local panel = Clamped(Window(ns))
    Theme.Fill(panel, "window")
    panel:SetClampRectInsets(0, 0, 6, 0)
    check("no bar yet: only the house's insets", panel.clamp[3] == 6, panel.clamp[3])

    -- Blackthornes UI logs in and builds its bar; then the world comes in.
    local bar = env.Stub({ _shown = true })
    bar.GetBottom = function() return 768 - 31 end
    _G.BlackthornesUIBar = bar
    local watcher = Glass.barWatcher
    check("the look waits for the world to come in", watcher ~= nil and watcher:GetScript("OnEvent") ~= nil)
    watcher:GetScript("OnEvent")(watcher, "PLAYER_ENTERING_WORLD")
    check("the bar built after the panel: the panel is held below it", panel.clamp[3] == 6 + drop, panel.clamp[3])

    -- The bar hidden (Show the Bar: off, or no room) and shown again.
    bar._shown = false
    bar:GetScript("OnHide")(bar)
    check("the bar hidden: only the house's insets again", panel.clamp[3] == 6, panel.clamp[3])
    bar._shown = true
    bar:GetScript("OnShow")(bar)
    check("the bar shown again: held below it again", panel.clamp[3] == 6 + drop, panel.clamp[3])

    -- A taller bar.
    bar.GetBottom = function() return 768 - 40 end
    bar:GetScript("OnSizeChanged")(bar)
    check("a taller bar: held below its new foot", panel.clamp[3] == 6 + 40 + Glass.BAR_GAP, panel.clamp[3])

    -- The bar where it was: nothing is set again.
    local sets = panel.sets
    bar:GetScript("OnSizeChanged")(bar)
    bar:GetScript("OnShow")(bar)
    check("the bar where it was: nothing set again", panel.sets == sets, panel.sets - sets)

    -- A panel built later is held at once, and follows the bar too.
    local later = Clamped(Window(ns))
    Theme.Fill(later, "window")
    check("a panel built later is held below the bar", later.clamp and later.clamp[3] == 40 + Glass.BAR_GAP,
        later.clamp and later.clamp[3])
    bar._shown = false
    bar:GetScript("OnHide")(bar)
    check("and lets go with the bar", later.clamp[3] == 0 and panel.clamp[3] == 6, later.clamp[3])
    _G.BlackthornesUIBar = nil
end

-- 8d. Blackthornes UI's Unlock Bar (2026-12-14): the player can drag the
-- bar anywhere. A bar left lower down holds no window under it, and the
-- windows follow the bar each time it is set in a new place (a drag ends
-- with SetPoint and fires no OnSizeChanged).
do
    local ns = Load("loaded")
    local Glass, Theme = ns.GlassLook, ns.Theme
    UIParent._top = 768
    local hook = rawget(_G, "hooksecurefunc")
    -- As the game's: runs after the method, on that one frame.
    _G.hooksecurefunc = function(object, method, fn)
        local real = object[method]
        object[method] = function(...)
            real(...)
            fn(...)
        end
    end
    local bar = env.Stub({ _shown = true, _top = 768 })
    bar.GetBottom = function(self) return self._top - 31 end
    _G.BlackthornesUIBar = bar
    local drop = 31 + Glass.BAR_GAP
    check("a bar along the top counts", Glass.BarDrop() == drop, Glass.BarDrop())

    local panel = Window(ns)
    panel.SetClampRectInsets = function(self, l, r, t, b) self.clamp = { l, r, t, b } end
    panel.GetClampRectInsets = function(self)
        local c = rawget(self, "clamp") or { 0, 0, 0, 0 }
        return c[1], c[2], c[3], c[4]
    end
    Theme.Fill(panel, "window")
    panel:SetClampRectInsets(0, 0, 6, 0)
    check("a window is held below the bar", panel.clamp[3] == 6 + drop, panel.clamp[3])

    -- Dragged down the screen and let go.
    bar._top = 400
    bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -368)
    check("a bar left lower down doesn't count", Glass.BarDrop() == 0, Glass.BarDrop())
    check("the window follows: it may go up to the top again", panel.clamp[3] == 6, panel.clamp[3])

    -- Let go a hair under the top, it still counts.
    bar._top = 767
    bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -1)
    check("a bar a hair under the top still counts", panel.clamp[3] == 6 + 32 + Glass.BAR_GAP, panel.clamp[3])

    -- Bar Location: Set Default puts it back along the top.
    bar._top = 768
    bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    check("back along the top, the window is held below it again", panel.clamp[3] == 6 + drop, panel.clamp[3])
    _G.hooksecurefunc = hook
    _G.BlackthornesUIBar = nil
end

-- 8e. In a fight (2026-12-15). A window holding a secure button (Pets'
-- Feed button, Butler's Bags, Farmer's fishing bars) is protected, and the
-- game blocks an addon changing it in a fight. The bar can move in a fight
-- (Blackthornes UI fits it again as buffs come and go), and held each kept
-- window at once. A protected window now waits for the fight to end; one
-- that isn't follows the bar at once.
do
    local ns = Load("loaded")
    local Glass, Theme = ns.GlassLook, ns.Theme
    UIParent._top = 768
    local bar = env.Stub({ _shown = true })
    bar.GetBottom = function() return 768 - 31 end
    _G.BlackthornesUIBar = bar
    local drop = 31 + Glass.BAR_GAP
    local fighting = false
    local lockdown = rawget(_G, "InCombatLockdown")
    _G.InCombatLockdown = function() return fighting end

    -- As the game's: a protected frame refuses a change in a fight.
    local function Kept(protected)
        local frame = Window(ns)
        frame.blocked = 0
        frame.IsProtected = function() return protected end
        frame.SetClampRectInsets = function(self, l, r, t, b)
            if protected and fighting then
                self.blocked = self.blocked + 1
                return
            end
            self.clamp = { l, r, t, b }
        end
        frame.GetClampRectInsets = function(self)
            local c = rawget(self, "clamp") or { 0, 0, 0, 0 }
            return c[1], c[2], c[3], c[4]
        end
        Theme.Fill(frame, "window")
        return frame
    end
    local secure, plain = Kept(true), Kept(false)
    Glass.BarMoved()
    check("out of a fight both keep below the bar", secure.clamp[3] == drop and plain.clamp[3] == drop,
        tostring(secure.clamp[3]) .. " " .. tostring(plain.clamp[3]))

    -- A fight starts; the bar hides.
    fighting = true
    bar._shown = false
    Glass.BarMoved()
    check("in a fight a protected window is not changed", secure.blocked == 0, secure.blocked .. " blocked")
    check("in a fight a plain window follows the bar at once", plain.clamp[3] == 0, plain.clamp[3])
    secure:GetScript("OnShow")(secure)   -- shown by a secure click in the fight
    check("shown in a fight, a protected window is not changed", secure.blocked == 0, secure.blocked .. " blocked")
    secure:SetClampRectInsets(0, 0, 6, 0)   -- the house sets its own insets
    check("the house's insets in a fight wait too", secure.blocked == 0, secure.blocked .. " blocked")
    check("and read back as the house set them", select(3, secure:GetClampRectInsets()) == 6)

    -- The fight ends: the protected window is held where the bar is now.
    fighting = false
    local watcher = Glass.fightWatcher
    check("a watcher hears the fight end", watcher and watcher._events and watcher._events.PLAYER_REGEN_ENABLED == true)
    watcher:GetScript("OnEvent")(watcher, "PLAYER_REGEN_ENABLED")
    check("after the fight the protected window follows the bar", secure.clamp[3] == 6, secure.clamp[3])
    check("the watcher stops listening once nothing waits", not watcher._events.PLAYER_REGEN_ENABLED)

    -- Out of a fight a protected window follows at once.
    bar._shown = true
    Glass.BarMoved()
    check("out of a fight a protected window follows at once", secure.clamp[3] == 6 + drop, secure.clamp[3])

    _G.InCombatLockdown = lockdown
    _G.BlackthornesUIBar = nil
end

-- Without Blackthornes UI the world coming in changes no frame's clamp.
do
    local ns = Load("missing")
    UIParent._top = 768
    local bar = env.Stub({ _shown = true })
    bar.GetBottom = function() return 768 - 31 end
    _G.BlackthornesUIBar = bar
    local watcher = ns.GlassLook.barWatcher
    if watcher and watcher:GetScript("OnEvent") then
        watcher:GetScript("OnEvent")(watcher, "PLAYER_ENTERING_WORLD")
    end
    check("no glass: the bar is not listened to", bar:GetScript("OnShow") == nil and bar:GetScript("OnHide") == nil)
    _G.BlackthornesUIBar = nil
end

-- Without Blackthornes UI no frame's clamp changes.
do
    local ns = Load("missing")
    UIParent._top = 768
    local bar = env.Stub({ _shown = true })
    bar.GetBottom = function() return 768 - 31 end
    _G.BlackthornesUIBar = bar
    local frame = Window(ns)
    local set = 0
    frame.SetClampRectInsets = function() set = set + 1 end
    ns.Theme.Fill(frame, "window")
    check("no glass: a window's clamp is the house's", set == 0 and rawget(frame, "SetClampRectInsets") ~= nil)
    _G.BlackthornesUIBar = nil
end

-- 2b. On and loadable, loading after this addon.
do
    local ns = Load("enabled")
    check("glass when Blackthornes UI loads later", ns.GlassLook.On() == true)
end

-- 3. Off, not loadable, missing.
for _, state in ipairs({ "off", "unloadable", "missing" }) do
    local ns = Load(state)
    check("no glass when Blackthornes UI is " .. state, ns.GlassLook.On() == false)
end

-- 4. The Blizzard window style wins.
do
    local ns = Load("loaded", "blizzard")
    check("the Blizzard style wins", ns.GlassLook.On() == false)
    check("its palette is not glass", ns.Theme.colors.window[4] == nil)
end

-- 5. Read once.
do
    local state = "missing"
    local ns = Load("missing")
    check("house first", ns.GlassLook.On() == false)
    _G.C_AddOns.IsAddOnLoaded = function(name) return name == "Blackthornes_UI" end
    check("still house after it loads", ns.GlassLook.On() == false)
    check("palette untouched", ns.Theme.colors.window[4] == nil)
    state = state
end

-- 6. See-Through fades the whole body, as the game draws it.
do
    local ns = Load("loaded")
    local Glass, Theme = ns.GlassLook, ns.Theme
    -- A texture that draws as the game does: its own alpha counts only
    -- while it has no gradient.
    local function GameTexture()
        local tex = env.Stub()
        function tex:SetColorTexture(_, _, _, a) self._gradient, self._paint = nil, a or 1 end
        function tex:SetTexture() self._gradient, self._paint = nil, 1 end
        function tex:SetGradient(_, low, high) self._gradient = math.max(low.a or 1, high.a or 1) end
        function tex:SetVertexColor(_, _, _, a) self._vertex = a or 1 end
        function tex:SetAlpha(value) self._alpha = value end
        function tex:Shows()
            local shade = rawget(self, "_gradient")
            local own = shade and 1 or (rawget(self, "_alpha") or 1)
            return own * (shade or rawget(self, "_paint") or 1) * (rawget(self, "_vertex") or 1)
        end
        return tex
    end
    local hasArt = Glass.HasArt
    Glass.HasArt = function() return true end
    local made = {}
    local frame = Window(ns)
    frame.CreateTexture = function()
        local tex = GameTexture()
        made[#made + 1] = tex
        return tex
    end
    local back = Theme.Fill(frame, "window", 0.88)
    Glass.HasArt = hasArt
    local body = rawget(frame, "glassBody")
    check("a window on its own wears a glass body", body ~= nil and body.upper ~= nil)
    local base = {}
    for i, tex in ipairs(made) do base[i] = tex:Shows() end
    local see = {}
    for _, tex in ipairs(body.seeEdges or {}) do see[tex] = true end
    local function Worst(want)
        local worst, at = 0, nil
        for i, tex in ipairs(made) do
            local off = see[tex] and 0 or math.abs(tex:Shows() - base[i] * want)
            if off > worst then worst, at = off, i end
        end
        return worst, at
    end
    local function EdgeShows()
        local least, most = 1, 0
        for _, tex in ipairs(body.seeEdges) do
            least, most = math.min(least, tex:Shows()), math.max(most, tex:Shows())
        end
        return least, most
    end
    check("the gold rim and its See-Through edge are there",
        body.edges and #body.edges > 0 and body.seeEdges and #body.seeEdges >= 4)
    local _, wholeMost = EdgeShows()
    check("whole, the See-Through edge is put out", wholeMost == 0)
    back:SetAlpha(0.15)
    local worst, at = Worst(0.15)
    check("at Most every piece fades, the shaded middle too", worst < 1e-6, at)
    local least = EdgeShows()
    check("faded, a thin gold edge keeps the panel's outline", least > 0.4)
    back:SetAlpha(1)
    local _, again = EdgeShows()
    check("solid again, whole", (Worst(1)) < 1e-6 and again == 0)

    local face = GameTexture()
    Theme.PaintPlate(face, false, 0, false)
    local plain = face:Shows()
    Theme.PaintPlate(face, false, 1, false)
    local lit = face:Shows()
    Theme.PaintPlate(face, false, 0, false)
    face:SetAlpha(0.2)
    check("a button face fades", math.abs(face:Shows() - plain * 0.2) < 1e-6, face:Shows())
    Theme.PaintPlate(face, false, 1, false)
    check("a face lit under the mouse keeps its fade", math.abs(face:Shows() - lit * 0.2) < 1e-6)
    face:SetAlpha(1)
    check("a face comes back whole", math.abs(face:Shows() - lit) < 1e-6)
end

-- 9. The picked hanging tab is solid glass with a gold tint.
do
    local function Strip(ns)
        local strip = ns.Widgets.CreateTabStrip(Window(ns),
            { { key = "a", text = "A" }, { key = "b", text = "B" } }, nil, { width = 300, hanging = true })
        for _, tab in ipairs(strip.tabs) do
            for _, piece in ipairs({ tab.background, tab.lit }) do
                piece.SetColorTexture = function(self, r, g, b, a)
                    self._paint, self._gradient = { r, g, b, a or 1 }, nil
                end
                piece.SetGradient = function(self, _, low, high) self._gradient = { low, high } end
            end
        end
        return strip
    end

    local ns = Load("loaded")
    local strip = Strip(ns)
    strip:Select("a")
    local picked, rest = strip.tabs[1], strip.tabs[2]
    local alpha, restAlpha = picked.background._paint[4], rest.background._paint[4]
    check("the picked tab is as solid as the tab at rest", alpha >= restAlpha and alpha >= 0.9, alpha)
    local shade = rawget(picked.lit, "_gradient")
    check("with a gold tint over it", picked.lit:IsShown() and shade ~= nil
        and shade[2].r > 0.85 and shade[2].b < 0.5 and shade[2].a > 0 and shade[2].a < 0.5)
    strip:Select("b")
    check("the next tab picked is solid too", strip.tabs[2].background._paint[4] >= 0.9,
        strip.tabs[2].background._paint[4])

    local house = Load("missing")
    local plain = Strip(house)
    plain:Select("a")
    local hr, hg, hb, ha = house.Theme.Unpack("header")
    local face = plain.tabs[1].background._paint
    check("without glass the house paints it as before",
        face[1] == hr and face[2] == hg and face[3] == hb and face[4] == ha)
end

-- 10. Room for a button beside the gems.
do
    local ns = Load("loaded")
    local Glass = ns.GlassLook
    local frame = Window(ns)
    check("no frame, no room", Glass.GemRoom(nil) == 0 and Glass.GemRoom(frame) == 0)
    ns.Titanforged:Dress(frame, { title = "Window", close = function() end })
    local one = Glass.GEM_X + Glass.GEM / 2
    check("clear of the close gem", math.abs(Glass.GemRoom(frame) - (one + Glass.BESIDE_GAP)) < 1e-6,
        Glass.GemRoom(frame))
    frame.blackthornesSwap = CreateFrame("Button", nil, frame)
    check("clear of the swap gem with no fold gem",
        Glass.GemRoom(frame) >= one + Glass.GEM_GAP + Glass.GEM + 4, Glass.GemRoom(frame))
    frame.blackthornesFold = { button = CreateFrame("Button", nil, frame) }
    local three = one + 2 * (Glass.GEM_GAP + Glass.GEM)
    check("clear of all three gems", Glass.GemRoom(frame) >= three + 4, Glass.GemRoom(frame))
    check("in line with them", Glass.GEM_Y == Glass.NAME_Y - 5)

    local house = Load("missing")
    local plain = Window(house)
    house.Titanforged:Dress(plain, { title = "Window", close = function() end })
    check("without glass the gems sit on the rim: no room", house.GlassLook.GemRoom(plain) == 0)
end

-- 11. The gold rim with cut corners, and tabs inside the glass
-- (FILE_VERSION 11 and 12, copied from Tradeskills).
do
    local ns = Load("loaded")
    local Glass, Widgets = ns.GlassLook, ns.Widgets
    check("the shared file is version 16 or newer", Glass.FILE_VERSION >= 16)
    check("the corners are cut", Glass.CUT and Glass.CUT > 0)
    local paths = {}
    local window = Window(ns)
    local make = window.CreateTexture
    window.CreateTexture = function(...)
        local tex = make(...)
        tex.seen = {}
        local point, clear = tex.SetPoint, tex.ClearAllPoints
        tex.SetPoint = function(self, a, relative, b, x, y, ...)
            self.seen[#self.seen + 1] = { point = a, relative = relative, at = b, x = x, y = y }
            if point then return point(self, a, relative, b, x, y, ...) end
        end
        tex.GetNumPoints = function(self) return #self.seen end
        tex.GetPoint = function(self, index)
            local seen = self.seen[index or 1]
            if seen then return seen.point, seen.relative, seen.at, seen.x, seen.y end
        end
        tex.ClearAllPoints = function(self, ...)
            self.seen = {}
            if clear then return clear(self, ...) end
        end
        local set = tex.SetTexture
        tex.SetTexture = function(self, path, ...)
            if type(path) == "string" then paths[#paths + 1] = path end
            if set then return set(self, path, ...) end
        end
        return tex
    end
    local hasArt = Glass.HasArt
    Glass.HasArt = function() return true end
    ns.Titanforged:Dress(window, { title = "Window", close = function() end })
    Glass.HasArt = hasArt
    local cutFill, cutEdge = false, false
    for _, path in ipairs(paths) do
        if path:find("cut_fill", 1, true) then cutFill = true end
        if path:find("cut_edge", 1, true) then cutEdge = true end
    end
    check("the body draws its cut corners and their gold slants", cutFill and cutEdge)
    local body = rawget(window, "glassBody")
    check("the gold rim is there", body ~= nil and body.edges ~= nil and #body.edges > 0)

    local function Feet()
        local list = {}
        body:Each(function(tex)
            for _, seen in ipairs(rawget(tex, "seen") or {}) do
                if seen.relative == window and type(seen.at) == "string" and seen.at:find("BOTTOM") then
                    list[#list + 1] = seen.y or 0
                end
            end
        end)
        return list
    end
    local before = Feet()
    local strip = Widgets.CreateTabStrip(window, {
        { key = "a", text = "One" }, { key = "b", text = "Two" },
    }, function() end, { width = 300, hanging = true })
    strip:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 34, 0)
    strip:Select("a")
    Glass.TabsInside(window, strip, 28)
    local after = Feet()
    local lowered = #before > 0 and #before == #after
    for index, y in ipairs(before) do
        if math.abs((after[index] or 0) - (y - 28)) > 1e-6 then lowered = false end
    end
    check("tabs inside: the body reaches 28 further down", lowered)
    Glass.TabsInside(window, strip, 28)
    check("asked twice, it reaches down once", Feet()[1] == after[1])
    check("a cut line parts the contents from the tabs", rawget(window, "glassTabCut") ~= nil)

    local house = Load("missing")
    local plain = Window(house)
    house.Titanforged:Dress(plain, { title = "Window", close = function() end })
    local houseStrip = house.Widgets.CreateTabStrip(plain, { { key = "a", text = "One" } }, function() end,
        { width = 300, hanging = true })
    house.GlassLook.TabsInside(plain, houseStrip, 28)
    check("without glass the tabs stay as they were", rawget(houseStrip, "glassInside") == nil)
end

-- 13. The gold rim inside the one window, the grip and the cut corners
-- (FILE_VERSION 13): a window inside the one window wears no rim of its
-- own, the size grip sits inside the bottom right corner, and the shadow
-- reaches into the corners cut on the slant.
do
    local ns = Load("loaded")
    local Glass = ns.GlassLook
    local window = Window(ns)
    local hasArt = Glass.HasArt
    Glass.HasArt = function() return true end
    local trim = ns.Titanforged:Dress(window, { title = "Window", close = function() end })
    Glass.HasArt = hasArt
    local body = rawget(window, "glassBody")
    local function AnyShown(list)
        for _, tex in ipairs(list) do if tex:IsShown() then return true end end
        return false
    end
    body:SetShown(true)
    check("one window: the window wears a gold rim", body.rimPieces and AnyShown(body.rimPieces))
    trim:SetShown(false)
    check("inside the one window its own rim is put out", not AnyShown(body.rimPieces))
    body:SetShown(true)
    check("shown again, the rim stays out and the glass stays",
        not AnyShown(body.rimPieces) and body.upper:IsShown())
    trim:SetShown(true)
    check("on its own again, the rim is back", AnyShown(body.rimPieces))

    local corners = 0
    for _, tex in ipairs(rawget(window, "glassShadow") or {}) do
        if rawget(tex, "glassStrength") then corners = corners + 1 end
    end
    check("the shadow fills the four cut corners", corners == 4)

    local grip = CreateFrame("Button", nil, window)
    grip:SetSize(16, 16)
    grip:SetPoint("TOPRIGHT", window, "BOTTOMRIGHT", -6, -3)
    Glass.TuckGrip(window, grip)
    local point, relative, relativePoint, x, y = grip:GetPoint()
    check("the grip sits inside the bottom right corner", point == "BOTTOMRIGHT" and relative == window
        and relativePoint == "BOTTOMRIGHT" and x < 0 and y > 0)
    grip:SetPoint("TOPRIGHT", window, "BOTTOMRIGHT", -6, -3)
    point = grip:GetPoint()
    check("set again by the house, it stays inside", point == "BOTTOMRIGHT")

    local one = Window(ns)
    _G.BlackthornesOneWindow = one
    ns.Titanforged:Dress(one, { title = "Blackthornes", close = function() end })
    local oneGrip = CreateFrame("Button", nil, one)
    oneGrip:SetSize(16, 16)
    oneGrip:SetPoint("TOPRIGHT", one, "BOTTOMRIGHT", -6, -3)
    Glass.TuckGrip(one, oneGrip)
    local page = Window(ns)
    page:SetFrameStrata("DIALOG")
    page:SetFrameLevel(40)
    local pageTrim = ns.Titanforged:Dress(page, { title = "Page", close = function() end })
    pageTrim:SetShown(false)
    check("the one window's grip sits over a page inside it",
        oneGrip:GetFrameStrata() == "DIALOG" and oneGrip:GetFrameLevel() > 40)
    one:SetFrameStrata("HIGH")
    pageTrim:SetShown(true)
    check("and back to the one window's strata when the page leaves", oneGrip:GetFrameStrata() == "HIGH")
    _G.BlackthornesOneWindow = nil
end

-- 11. Word shadows, lit layers and the rim light (FILE_VERSION 18).
do
    -- Labels that keep the shadow they are given, and textures that keep
    -- their color.
    local function Labels(parent)
        parent.CreateFontString = function()
            local label = env.Stub()
            label.SetShadowColor = function(s, r, g, b, a) s._shadow = { r, g, b, a } end
            label.SetShadowOffset = function(s, x, y) s._offset = { x, y } end
            return label
        end
        return parent
    end
    local function Painted(frame)
        frame.CreateTexture = function()
            local tex = env.Stub()
            tex.SetColorTexture = function(s, r, g, b, a) s._paint = { r, g, b, a or 1 } end
            return tex
        end
        return frame
    end
    -- A line that keeps its alpha.
    local function Faded(stub)
        stub.SetAlpha = function(s, a) s._faded = a end
        stub.GetAlpha = function(s) return rawget(s, "_faded") or 1 end
        return stub
    end
    local ns = Load("loaded")
    local Glass, Theme = ns.GlassLook, ns.Theme
    check("the shared file is version 18 or newer", Glass.FILE_VERSION >= 18)
    local window = Labels(Window(ns))
    local label = Theme.CreateLabel(window, "normal", "text")
    check("a glass word has a soft shadow down and right",
        label._shadow and label._shadow[4] == Glass.WORD_SHADOW and label._offset
        and label._offset[1] == 1 and label._offset[2] == -1)
    local gold = Theme.CreateLabel(window, "normal", "accent")
    check("gold words have a firmer one", gold._shadow and gold._shadow[4] == Glass.WORD_SHADOW_GOLD)
    local edit = Labels(Window(ns)).CreateFontString()
    Glass.ShadeWords(edit)
    check("words made their own way take it too", edit._shadow and edit._shadow[4] == Glass.WORD_SHADOW)

    local hasArt = Glass.HasArt
    Glass.HasArt = function() return true end
    local frame = Window(ns)
    local back = Theme.Fill(frame, "window", 0.88)
    Glass.HasArt = hasArt
    local body = rawget(frame, "glassBody")
    check("the rim light is there, corners and runs", body and type(body.rimGlow) == "table" and #body.rimGlow > 8)

    local list = Painted(CreateFrame("Frame", nil, frame))
    local well = Glass.Sink(list, { lip = false })
    check("a list sinks into the glass", well ~= nil and rawget(list, "glassWell") == well)
    check("its well is darker", well and well._paint and well._paint[1] == 0 and well._paint[4] > 0.1)
    check("a list inside it does not sink twice", Glass.Sink(CreateFrame("Frame", nil, list)) == nil)
    local headings = Painted(CreateFrame("Frame", nil, frame))
    local rule = Faded(env.Stub())
    local band = Glass.Raise(headings, { to = list, foot = false, rules = { rule } })
    check("headings sit on a raised band", band ~= nil and band._paint and band._paint[1] == 1)
    check("the rule under the headings is put out", rule:GetAlpha() == 0)
    check("a band right on a list has no dark line of its own",
        #(rawget(headings, "glassBandPieces") or {}) == 2)
    back:SetAlpha(0.15)
    check("See-Through fades the well and the band with the glass",
        well._paint and math.abs(well._paint[4] - Glass.COLORS.sunk[4] * 0.15) < 1e-6
        and band._paint and math.abs(band._paint[4] - Glass.COLORS.raised[4] * 0.15) < 1e-6)
    back:SetAlpha(1)

    -- The well ends at the last row shown: no part row of shade under it.
    local rows = {}
    for i = 1, 3 do
        local row = env.Stub({ _shown = true, _height = 22 })
        row.placedY = (i - 1) * 22
        rows[i] = row
    end
    list.rows = rows
    list:SetHeight(100)
    Glass.FitWell(list, 22)
    local point = well._point
    check("the well ends at the last row shown", point and point[1] == "BOTTOMRIGHT"
        and point[5] == (100 - 66) % 22, point and point[5])

    -- A tab strip's line goes out while a band shows right under it. The
    -- fake game runs no OnHide, so the test tidies by hand there.
    frame:Show()
    local strip = CreateFrame("Frame", nil, frame)
    strip:Show()
    local base = Faded(env.Stub())
    strip.base = base
    base.GetBottom = function() return 250 end
    base.GetLeft = function() return 0 end
    base.GetRight = function() return 400 end
    local filters = CreateFrame("Frame", nil, frame)
    filters:Show()
    local filterBand = Glass.Raise(filters, { height = 22 })
    filterBand.GetTop = function() return 250 end
    filterBand.GetLeft = function() return 10 end
    filterBand.GetRight = function() return 390 end
    Glass.strips[strip] = true
    Glass.TidyRules()
    check("the tab line is out while a band shows under it", base:GetAlpha() == 0)
    Glass.RaiseShown(filters, false)
    check("and back when the band is put out", base:GetAlpha() == 1)
    Glass.RaiseShown(filters, true)
    filters:Hide()
    Glass.TidyRules()
    check("and back when the band hides", base:GetAlpha() == 1)
    filters:Show()
    Glass.TidyRules()
    check("and out again when it shows", base:GetAlpha() == 0)
    Glass.strips[strip] = nil
    Glass.bands[filters], Glass.bands[headings] = nil, nil

    -- A list's well drawn on its parent, under words the parent shows over
    -- the list (the "working it out" line), there only while the list is.
    -- The fake game runs no OnShow or OnHide, so the test runs them.
    local page = CreateFrame("Frame", nil, frame)
    page.CreateTexture = function(self)
        local tex = env.Stub()
        tex._host = self
        return tex
    end
    local inner = CreateFrame("Frame", nil, page)
    inner:Show()
    local under = Glass.Sink(inner, { host = page })
    check("a list's well can be drawn on its parent", under ~= nil and rawget(under, "_host") == page)
    inner:Hide()
    inner:GetScript("OnHide")(inner)
    check("and goes with the list", under:IsShown() == false)
    inner:Show()
    inner:GetScript("OnShow")(inner)
    check("and comes back with it", under:IsShown() == true)

    -- Found in review (FILE_VERSION 18): inside the one window the rim is
    -- put out, and its light must go with it.
    body:SetShown(true)
    body:SetHosted(true)
    local lit = 0
    for _, tex in ipairs(body.rimGlow) do if tex:IsShown() then lit = lit + 1 end end
    check("inside the one window the rim light goes out with the rim", lit == 0)
    body:SetHosted(false)

    -- A window's own SetScript drops hooks on it; the top fade must still
    -- follow its size. The fake game runs no OnSizeChanged, so the test does.
    local hook = rawget(_G, "hooksecurefunc")
    _G.hooksecurefunc = function(object, method, fn)
        local real = object[method]
        object[method] = function(...)
            local a, b, c = real(...)
            fn(...)
            return a, b, c
        end
    end
    local tall = Window(ns)
    tall:SetHeight(600)
    Theme.Fill(tall, "window", 0.88)
    local fade = rawget(tall, "glassBody").fade
    tall:SetScript("OnSizeChanged", function() end)
    tall:SetHeight(60)
    tall:GetScript("OnSizeChanged")(tall, 400, 60)
    check("a short window's top fade fits it after its own size script",
        fade and fade:GetHeight() < 20, fade and fade:GetHeight())

    -- A list's well on its parent goes with the list's own Hide, even while
    -- the parent is hidden (no OnHide then), and moves with the list.
    local holder = CreateFrame("Frame", nil, frame)
    holder.CreateTexture = function(self)
        local tex = env.Stub()
        tex._host = self
        tex.SetParent = function(s, p) s._host = p end
        return tex
    end
    local moving = CreateFrame("Frame", nil, holder)
    moving:Show()
    local held = Glass.Sink(moving, { host = holder })
    moving:Hide()
    check("hidden while its parent is hidden, the well goes too", held and held:IsShown() == false)
    moving:Show()
    local other = CreateFrame("Frame", nil, frame)
    moving:SetParent(other)
    check("moved to another frame, the well goes with it",
        held and rawget(held, "_host") == other and held:IsShown() == true)
    local glassy = CreateFrame("Frame", nil, frame)
    glassy.glassBody = { paints = {} }
    moving:SetParent(glassy)
    check("moved onto a window's own glass, the well sits on the list itself",
        held and rawget(held, "_host") == moving and held:IsShown() == true)
    moving:SetParent(other)
    check("moved back off the glass, the well comes back under the words",
        held and rawget(held, "_host") == other and held:IsShown() == true)
    _G.hooksecurefunc = hook

    ns = Load("missing")
    Glass, Theme = ns.GlassLook, ns.Theme
    local plain = Theme.CreateLabel(Labels(Window(ns)), "normal", "text")
    check("without glass a word keeps the house's shadow", rawget(plain, "_shadow") == nil)
    local loose = Labels(Window(ns)).CreateFontString()
    Glass.ShadeWords(loose)
    check("and words made their own way too", rawget(loose, "_shadow") == nil)
    local flat = CreateFrame("Frame", nil, Window(ns))
    check("without glass nothing sinks or rises",
        Glass.Sink(flat) == nil and Glass.Raise(flat) == nil
        and rawget(flat, "glassWell") == nil)
end

for _, name in ipairs(NAMES) do _G[name] = saved[name] end
suite.done()
