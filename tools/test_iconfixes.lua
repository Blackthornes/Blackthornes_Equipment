-- The next marks in the family (2026-12-21), look only: the drop-down's
-- arrow, the swap gem's panes, the small padlock and eyes, and the gold
-- See-Through gem. Drawn by tools/make_gem_marks.py and tools/make_eye_art.py.
--
-- What must hold:
--   1. Every new picture is on disk at its size, and every old one is
--      still there under its old name (a client not restarted, or an older
--      copy in another addon, still reads it).
--   2. A drop-down's arrow is ChevronDown, 12 across, its middle where the
--      four bars' middle was, grey, gold under the mouse. Without the art,
--      the four bars as before.
--   3. The swap gem's panes are MarkSwapJoin or MarkSwapSplit, the gem's
--      own size, in the middle, in its dark ink, and stay inside the
--      smaller glass gem. Without the art, the thin lines as before.
--   4. A small lock gem (16 across, and the glass look's) has the padlock
--      with no keyhole; a bigger one has the keyhole. Without the small
--      art, the padlock as before.
--   5. A row's eye (16 across) takes the small eyes; without them, the
--      eyes for each state; a bigger eye takes those too.
--   6. The See-Through gem lights under the mouse as the other gold gems
--      do, and the glass look quiets it.
--   7. Open and shut is the bar, with the same bar across it while shut. A
--      typed +, - or x, the search glass, the better gear arrow, a picked
--      menu line, Show More's arrow and Butler's bag marks wear our own
--      marks. Without the art, each keeps the mark it had.
--   8. Nothing else moves: the sizes and spots of the drop-down, the gems
--      and the eye are the ones they had.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("iconfixes")
local check = suite.check

local NAMES = { "CreateFrame", "C_AddOns", "IsAddOnLoaded", "GetAddOnEnableState", "UnitName",
    "CreateColor" }
local saved = {}
for _, name in ipairs(NAMES) do saved[name] = rawget(_G, name) end

-- Frames and textures that keep their size and what is set on them.
local function Recording()
    local make = _G.CreateFrame
    _G.CreateFrame = function(...)
        local frame = make(...)
        local create = frame.CreateTexture
        local regions = {}
        frame.GetRegions = function() return unpack(regions) end
        function frame:SetSize(w, h) self._width, self._height = w, h end
        frame.CreateTexture = function(self, name, layer, inherits, sub)
            local t = create(self, name, layer, inherits, sub)
            regions[#regions + 1] = t
            function t:GetDrawLayer() return self._layer, self._sub end
            setmetatable(t, { __index = function(tex, key)
                if type(key) == "string" and key:sub(1, 1) == "_" then return nil end
                local noop = function() end
                rawset(tex, key, noop)
                return noop
            end })
            t._layer, t._sub, t._shown = layer, sub, true
            function t:SetTexture(path) self._tex, self._color = path, nil return true end
            function t:GetTexture() return self._tex end
            function t:SetColorTexture(r, g, b, a) self._tex, self._color = nil, { r, g, b, a } end
            function t:SetVertexColor(r, g, b, a) self._vc = { r, g, b, a or 1 } end
            function t:SetTexCoord(...) self._coord = { ... } end
            function t:SetAllPoints(to) self._all = to or true end
            function t:SetPoint(...) self._point = { ... } end
            function t:SetDrawLayer(l, s) self._layer, self._sub = l, s end
            function t:SetSize(w, h) self._w, self._h = w, h end
            function t:GetWidth() return self._w end
            function t:SetAlpha(a) self._alpha = a end
            function t:GetAlpha() return self._alpha or 1 end
            function t:SetBlendMode(mode) self._blend = mode end
            return t
        end
        return frame
    end
end

local function Load(glass)
    _G.UnitName = function() return "Tester" end
    _G.CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
    _G.IsAddOnLoaded, _G.GetAddOnEnableState = nil, nil
    _G.C_AddOns = {
        IsAddOnLoaded = function(name) return glass and name == "Blackthornes_UI" end,
        GetAddOnEnableState = function(name) return (glass and name == "Blackthornes_UI") and 2 or 0 end,
        IsAddOnLoadable = function(name) return glass and name == "Blackthornes_UI" end,
    }
    local ns = env.Load({ ui = true })
    Recording()
    return ns
end

local function Art(texture, name)
    local path = texture and texture:GetTexture()
    return type(path) == "string" and path:sub(-#name - 1) == "\\" .. name
end

local function Same(a, b)
    if not (a and b) then return false end
    for i = 1, 3 do
        if math.abs(a[i] - b[i]) > 1e-6 then return false end
    end
    return true
end

local function Color(ns, key)
    local r, g, b = ns.Theme.Unpack(key)
    return { r, g, b }
end

local function Window()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(400, 300)
    return frame
end

local function Textures(frame)
    local list = {}
    for _, region in ipairs({ frame:GetRegions() }) do list[#list + 1] = region end
    return list
end

-- 1. The pictures on disk: width and height from the TGA header.
local function Size(name)
    local file = io.open(lfs_cwd .. "/Media/Frame/" .. name .. ".tga", "rb")
    if not file then return nil end
    local head = file:read(18)
    file:close()
    if not head or #head < 18 then return nil end
    return head:byte(13) + head:byte(14) * 256, head:byte(15) + head:byte(16) * 256
end
-- How far a mark reaches from its middle, in the 24 squares it is drawn on:
-- its farthest pixel that is more than half painted.
local function Reach(name)
    local file = io.open(lfs_cwd .. "/Media/Frame/" .. name .. ".tga", "rb")
    if not file then return nil end
    local data = file:read("*a")
    file:close()
    local w, h = data:byte(13) + data:byte(14) * 256, data:byte(15) + data:byte(16) * 256
    local far = 0
    for y = 0, h - 1 do
        for x = 0, w - 1 do
            if data:byte(18 + (y * w + x) * 4 + 4) > 127 then
                local u, v = (x + 0.5) * 24 / w - 12, (y + 0.5) * 24 / h - 12
                far = math.max(far, math.sqrt(u * u + v * v))
            end
        end
    end
    return far
end
do
    for _, name in ipairs({ "ChevronDown", "ChevronRight", "MarkSwapJoin", "MarkSwapSplit",
        "MarkLockShutSmall", "MarkLockOpenSmall", "UpgradeArrow" }) do
        local w, h = Size(name)
        check(name .. " is drawn, 64 across", w == 64 and h == 64)
    end
    for _, name in ipairs({ "MarkFold", "MarkRing", "MarkLockShut", "MarkLockOpen", "FoldGem", "Glow",
        "SortArrow" }) do
        check(name .. " is still there", Size(name) ~= nil)
    end
    -- The swap mark is drawn 22 across, and the glass gem under it is only
    -- 16.3 across: its face ends 8.9 squares from the middle.
    for _, name in ipairs({ "MarkSwapJoin", "MarkSwapSplit" }) do
        local reach = Reach(name)
        check(name .. " stays inside the glass gem", reach and reach > 7 and reach <= 8.6)
    end
    if io.open(lfs_cwd .. "/UI/ZoneBoard.lua", "r") then
        for _, name in ipairs({ "EyeOnSmall", "EyeOffSmall", "EyeEmptySmall" }) do
            local w, h = Size(name)
            check(name .. " is drawn, 64 across", w == 64 and h == 64)
        end
        for _, name in ipairs({ "EyeOn", "EyeOff", "EyeEmpty", "Eye" }) do
            check(name .. " is still there", Size(name) ~= nil)
        end
    end
end

-- 2. The drop-down's arrow.
local function DropdownArrow(ns)
    local dropdown = ns.Widgets.CreateDropdown(Window(), { { value = 1, text = "One" } }, function() end, {})
    local bars, chevron = {}, nil
    for _, t in ipairs(Textures(dropdown)) do
        if Art(t, "ChevronDown") then chevron = t
        elseif t._color and t._point and t._point[1] == "TOPLEFT" and t._point[3] == "RIGHT" then
            bars[#bars + 1] = t
        end
    end
    return dropdown, chevron, bars
end
do
    local ns = Load(false)
    ns.HouseKit.HasArt = function() return true end
    local dropdown, chevron, bars = DropdownArrow(ns)
    check("the drop-down's arrow is the chevron", chevron ~= nil and #bars == 0)
    check("12 across, its middle where the bars' was", chevron and chevron._w == 12 and chevron._h == 12
        and chevron._point[1] == "CENTER" and chevron._point[2] == dropdown and chevron._point[3] == "RIGHT"
        and chevron._point[4] == -9.5 and chevron._point[5] == 0)
    check("grey at rest", chevron and Same(chevron._vc, Color(ns, "muted")))
    dropdown:GetScript("OnEnter")(dropdown)
    if ns.Motion and ns.Motion.Finish then pcall(ns.Motion.Finish, ns.Motion, dropdown, "hover") end
    check("tinted, never painted over, under the mouse", chevron and chevron._tex ~= nil and chevron._color == nil)

    ns = Load(false)
    ns.HouseKit.HasArt = function(name) return name ~= "ChevronDown" end
    local _, none, old = DropdownArrow(ns)
    check("without the art, the four bars as before", none == nil and #old == 4
        and old[1]._point[4] == -13 and old[1]._point[5] == 2 and old[4]._point[4] == -10 and old[4]._point[5] == -1)
end

-- 3. The swap gem, loaded on its own as its test does.
local function SwapGlyph(hasArt, join)
    local function Object()
        local o = { scripts = {} }
        function o:SetSize(w, h) self.w, self.h = w, h end
        function o:GetWidth() return self.w or 0 end
        function o:SetPoint(...) self.point = { ... } end
        function o:SetTexture(path) self.tex = path end
        function o:SetColorTexture(...) self.color = { ... } end
        function o:SetVertexColor(...) self.vc = { ... } end
        function o:CreateTexture(_, layer, _, sub)
            local t = Object()
            t.layer, t.sub = layer, sub
            return t
        end
        function o:SetScript(name, fn) self.scripts[name] = fn end
        return setmetatable(o, { __index = function() return function() end end })
    end
    local keep = { CreateFrame = _G.CreateFrame, UIParent = _G.UIParent, BlackthornesWindow = _G.BlackthornesWindow }
    _G.CreateFrame = function() return Object() end
    _G.UIParent = Object()
    _G.BlackthornesWindow = nil
    local ns = {
        Theme = { Unpack = function() return 0, 0, 0, 1 end, Fill = function() end, Border = function() end,
            CreateLabel = function() return Object() end },
        HouseKit = { HasArt = function() return hasArt end },
    }
    local chunk = assert(loadfile(lfs_cwd .. "/UI/SharedWindow.lua"))
    chunk("Blackthornes_Test", ns)
    local frame = Object()
    local trim = Object()
    trim.closeButton = Object()
    trim.closeButton:SetSize(26, 26)
    frame.titan = trim
    ns.SharedWindow.Join(ns.SharedWindow, { key = "alpha", order = 1, name = "alpha",
        db = function() return {} end, open = function() end })
    if not join then ns.SharedWindow.Hosts = function() return true end end
    local button = ns.SharedWindow.AddSwap(frame, join and "alpha" or nil)
    for key, value in pairs(keep) do _G[key] = value end
    return button, ns.SharedWindow
end
do
    local button, SW = SwapGlyph(true, true)
    local mark = button and button.glyph and button.glyph[1]
    check("the join gem's panes are one picture", button and #button.glyph == 1
        and type(mark.tex) == "string" and mark.tex:sub(-13) == "\\MarkSwapJoin")
    check("the gem's own size, in its middle", mark and mark.w == SW.SWAP_GEM and mark.h == SW.SWAP_GEM
        and mark.point[1] == "CENTER" and mark.point[2] == button and mark.point[4] == 0 and mark.point[5] == 0)
    check("in the gem's dark ink, laid over it", mark and mark.vc and mark.vc[1] < 0.2 and mark.vc[3] < 0.1
        and mark.layer == "OVERLAY")
    check("the gem keeps its size", button and button.w == SW.SWAP_GEM)
    local split = SwapGlyph(true, false)
    check("the one window's gem has the two windows", split and #split.glyph == 1
        and split.glyph[1].tex:sub(-14) == "\\MarkSwapSplit")
    local old = SwapGlyph(false, true)
    check("without the art, the thin lines as before", old and #old.glyph == 5 and old.glyph[1].color ~= nil)
    check("the file is version 21 or newer", SW.FILE_VERSION >= 21)
end

-- 4 and 5. Farmer's padlock and eyes.
do
    local ns = Load(false)
    if ns.PanelLock then
        ns.HouseKit.HasArt = function() return true end
        ns.db.lockedPanels = nil
        local small = ns.PanelLock:Gem(Window(), "tracker", 16)
        check("a 16 gem's padlock has no keyhole", Art(small.glyph.art, "MarkLockOpenSmall"))
        check("its size is the one asked for", small:GetWidth() == 16)
        env.Click(small)
        check("locked, still the small one", Art(small.glyph.art, "MarkLockShutSmall"))
        env.Click(small)
        local big = ns.PanelLock:Gem(Window(), "zoneboard", 22)
        check("a 22 gem's padlock has its keyhole", Art(big.glyph.art, "MarkLockOpen"))
        ns.HouseKit.HasArt = function(name) return not name:find("Small", 1, true) end
        local plain = ns.PanelLock:Gem(Window(), "levelupmini", 16)
        check("without the small art, the padlock as before", Art(plain.glyph.art, "MarkLockOpen"))
    end

    local Board = ns.ZoneBoardUI
    if Board and Board.PaintEye then
        ns.HouseKit.HasArt = function() return true end
        local eye = Board.Eye(Window())
        check("a row's eye is 16 across", eye.art._w == 16 and eye.art._w <= Board.SMALL_EYE)
        Board.PaintEye(eye, true, true)
        check("on, the small gold eye", Art(eye.art, "EyeOnSmall") and Same(eye.art._vc, Color(ns, "accent")))
        Board.PaintEye(eye, false, true)
        check("off, the small outline with its dot", Art(eye.art, "EyeOffSmall") and eye:GetAlpha() == 1)
        Board.PaintEye(eye, false, false)
        check("no spot yet, the small outline, dim", Art(eye.art, "EyeEmptySmall") and eye:GetAlpha() < 1)
        eye.art:SetSize(24, 24)
        Board.PaintEye(eye, true, true)
        check("a bigger eye takes the eyes for each state", Art(eye.art, "EyeOn"))
        eye.art:SetSize(16, 16)
        ns.HouseKit.HasArt = function(name) return not name:find("Small", 1, true) end
        Board.PaintEye(eye, true, true)
        check("without the small eyes, the eyes for each state", Art(eye.art, "EyeOn"))
        ns.HouseKit.HasArt = function(name) return name ~= "EyeOnSmall" and name:sub(1, 3) ~= "Eye" or name == "Eye" end
        Board.PaintEye(eye, true, true)
        check("older still, the one eye", Art(eye.art, "Eye"))
    end
end

-- 6. The See-Through gem: lit under the mouse, quieted in glass.
do
    local ns = Load(false)
    if ns.SeeThrough and ns.SeeThrough.Round then
        ns.HouseKit.HasArt = function() return true end
        local round = ns.SeeThrough.Round(Window(), { on = function() return false end })
        local gem = rawget(round, "seeGem")
        check("a gold gem with its glow and its light", gem and Art(gem.face, "FoldGem") and Art(gem.lit, "FoldGem")
            and Art(gem.glow, "Glow") and gem.face._all == round)
        check("the dark disc under it is out of sight", round.back:GetAlpha() == 0 and round.face:GetAlpha() == 0)
        check("its light is off at rest", gem and gem.lit:GetAlpha() == 0)
        round:GetScript("OnEnter")(round)
        check("under the mouse it lights as the other gems do", gem and gem.lit:GetAlpha() > 0.4)
        round:GetScript("OnLeave")(round)
        check("and goes back after", gem and gem.lit:GetAlpha() == 0)
        check("the button keeps its size", round:GetWidth() == 16)
    end

    ns = Load(true)
    if ns.SeeThrough and ns.SeeThrough.Round and ns.GlassLook then
        ns.HouseKit.HasArt = function() return true end
        local round = ns.SeeThrough.Round(Window(), { on = function() return false end })
        check("in glass no gold gem is made", rawget(round, "seeGem") == nil)
        -- A button made before the look turned on has its gold gem quieted.
        local house = Window()
        house.back, house.face = house:CreateTexture(), house:CreateTexture()
        house.half = house:CreateTexture()
        local parts = { glow = house:CreateTexture(), face = house:CreateTexture(), lit = house:CreateTexture() }
        house.seeGem = parts
        ns.GlassLook.HasArt = function() return true end
        ns.GlassLook.RestyleRound(house)
        check("the glass look quiets the gold gem", parts.glow:GetAlpha() == 0 and parts.face:GetAlpha() == 0
            and parts.lit:GetAlpha() == 0)
        if ns.PanelLock then
            -- Asked for at 22, the glass look makes it a hair over 16.
            local lock = ns.PanelLock:Gem(Window(), "zoneboard", 22)
            check("in glass the lock gem is small and has no keyhole", lock:GetWidth() > 16
                and lock:GetWidth() < 17 and Art(lock.glyph.art, "MarkLockOpenSmall"))
        end
    end
end

-- 7. The small marks where a letter or one of the game's marks stood: open
--    and shut, plus and minus, the X, search, better gear and a picked line.
do
    for _, name in ipairs({ "MarkClose", "MarkSearch", "MarkCheck", "UpgradeBadge" }) do
        local w, h = Size(name)
        check(name .. " is drawn, 64 across", w == 64 and h == 64)
    end
    local ns = Load(false)
    local Kit = ns.HouseKit
    local gold, grey = Color(ns, "accent"), Color(ns, "muted")

    Kit.HasArt = function() return true end
    local mark = Kit.FoldMark(Window())
    check("open, only the bar shows", Art(mark.bar, "MarkFold") and mark.bar:IsShown() ~= false
        and not mark.stem:IsShown())
    mark:SetFolded(true)
    check("shut, the same bar stands across it", mark.stem:IsShown() and Art(mark.stem, "MarkFold")
        and #(mark.stem._coord or {}) == 8)
    mark:SetFolded(nil)
    check("open again, it is gone", not mark.stem:IsShown())
    check("gold, 14 across", Same(mark.bar._vc, gold) and Same(mark.stem._vc, gold) and mark:GetWidth() == 14
        and mark.bar:GetWidth() == 14)
    mark:SetColor("muted")
    check("or the color it is given", Same(mark.bar._vc, grey) and Same(mark.stem._vc, grey))

    -- A label that types a plus, a minus or an x.
    local function Label()
        local label = { said = nil }
        function label:SetText(value) self.said = value end
        function label:GetText() return self.said end
        function label:SetTextColor(r, g, b) self.color = { r, g, b } end
        function label:GetTextColor() return 0.1, 0.2, 0.3, 1 end
        return label
    end
    local function Signs(label)
        local out = {}
        for _, part in ipairs({ "bar", "stem", "cross" }) do
            local sign = label.signs and label.signs[part]
            if sign and sign:IsShown() ~= false then out[#out + 1] = part end
        end
        return table.concat(out, " ")
    end
    local label = Label()
    label:SetText("+")
    Kit.Sign(Window(), label, "+")
    check("a typed + is drawn", label.said == " " and Signs(label) == "bar stem", Signs(label))
    check("and the label still says + when asked", label:GetText() == "+")
    check("in the label's own color", Same(label.signs.bar._vc, { 0.1, 0.2, 0.3 }))
    check("in the label's place", label.signs.bar._point[1] == "CENTER" and label.signs.bar._point[2] == label)
    label:SetText("-")
    check("then a -", label.said == " " and Signs(label) == "bar", Signs(label))
    label:SetText("x")
    check("then an x", Signs(label) == "cross" and Art(label.signs.cross, "MarkClose"), Signs(label))
    label:SetText("Buy")
    check("any other word shows as before", label.said == "Buy" and label:GetText() == "Buy" and Signs(label) == "", Signs(label))
    label:SetText("+")
    label:SetTextColor(1, 0.5, 0)
    check("a new color colors the mark too", Same(label.color, { 1, 0.5, 0 })
        and Same(label.signs.bar._vc, label.color) and Same(label.signs.stem._vc, label.color))
    local word = Label()
    word:SetText("Buy")
    Kit.Sign(Window(), word, "Buy")
    check("a button with a word is left alone", word.signs == nil and word.said == "Buy")

    local glass, badge = Window():CreateTexture(), Window():CreateTexture()
    Kit.SearchArt(glass)
    check("the search box has our magnifying glass", Art(glass, "MarkSearch"))
    check("better gear has our arrow in its color", Kit.UpgradeBadge(badge, "accent") and Art(badge, "UpgradeBadge")
        and Same(badge._vc, gold))

    -- A client not restarted since the art came.
    Kit.HasArt = function() return false end
    check("without the art, no open and shut mark", Kit.FoldMark(Window()) == nil)
    local typed = Label()
    typed:SetText("+")
    Kit.Sign(Window(), typed, "+")
    check("a + stays typed", typed.signs == nil and typed.said == "+")
    Kit.SearchArt(glass)
    check("the game's magnifying glass stays", (glass:GetTexture() or ""):find("Searchbox", 1, true) ~= nil)
    check("and better gear says so", Kit.UpgradeBadge(badge, "accent") == false)
end

-- 8. The check before a picked line in a right-click menu.
do
    local ns = Load(false)
    for _, has in ipairs({ true, false }) do
        ns.HouseKit.HasArt = function() return has end
        local menu = ns.RowMenu:Open({ { text = "Keep", checked = true, run = function() end },
            { text = "Sell", run = function() end } })
        local said = menu and menu.lines[1].label:GetText() or ""
        check(has and "a picked line has our check" or "or the game's without the art",
            said:find(has and "MarkCheck" or "UI-CheckBox-Check", 1, true) ~= nil and said:find("Keep", 1, true) ~= nil, said)
        check("the other line has none", menu and menu.lines[2].label:GetText() == "Sell")
    end
end

-- 9. The arrow after Show More, on the Zone Board and the Grind to 60 panel.
do
    local ns = Load(false)
    local Board = ns.ZoneBoardUI
    if Board and Board.DressStripArrow then
        for _, has in ipairs({ true, false }) do
            ns.HouseKit.HasArt = function() return has end
            local strip = Window()
            strip.label, strip.arrow = strip:CreateTexture(), strip:CreateTexture()
            Board.DressStripArrow(strip)
            check(has and "Show More has the drop-down's arrow" or "or the small triangle without the art",
                Art(strip.arrow, "ChevronDown") == has and strip.arrow:GetWidth() == (has and 12 or 8))
            check("its middle 8 past the words", strip.arrow._point[1] == "CENTER" and strip.arrow._point[2] == strip.label
                and strip.arrow._point[4] == 8)
        end
    end
end

-- 10. Butler's bag marks and the bank's lock are cells of its own sheet.
do
    local ns = Load(false)
    if ns.BagWindow and ns.BagWindow.OWN_MARKS and ns.Marks then
        for kind, own in pairs(ns.BagWindow.OWN_MARKS) do
            local texture = Window():CreateTexture()
            ns.BagWindow.ShowMark(texture, kind)
            local want = { ns.Marks.Coords(ns.Marks.KINDS[own][1]) }
            check(kind .. " wears its own mark", texture:GetTexture() == ns.Marks.TEXTURE and #want == 4
                and texture._coord[1] == want[1] and texture._coord[3] == want[3])
        end
    end
end

for _, name in ipairs(NAMES) do _G[name] = saved[name] end
suite.done()
