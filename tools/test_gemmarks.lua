-- The gem marks (2026-12-21): one family on every small round gem, drawn
-- by tools/make_gem_marks.py and tools/make_eye_art.py on a grid of 24
-- squares across the gem.
--
-- What must hold:
--   1. With the art: the fold gem's bar is MarkFold over the whole gem, in
--      the gem's dark ink; a panel's folded gem shows a plus, the same file
--      stood on its end. The lock gem is MarkLockOpen while free and
--      MarkLockShut while locked: the state it is in, not what a click does.
--   2. The See-Through button: a ring over the disc, empty while off and
--      with its left half filled in gold (accent, not accentHi) while on.
--   3. The eye: EyeOn in gold while on, EyeOff in grey while off, EyeEmpty
--      dim while off with no spot kept, and no glow behind it. A state
--      change swaps the picture and nothing else.
--   4. A client not restarted since the art came keeps today's marks: a
--      plain bar, the padlock of blocks, the half that brightens and the
--      one eye, gold and lit when on.
--   5. In glass every grey gem's mark is the close X's white, a smoky dark
--      disc lies just under each grey gem and not under the red one, and
--      the See-Through ring keeps the house ring with the half inside it.
--
-- The same test in all five Blackthornes addons: the lock and the eye are
-- Farmer's, and each addon's See-Through button is checked where it has
-- one (Farmer's panels, Tradeskills' Goblin Gold, the Pets shard bar).

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("gemmarks")
local check = suite.check

local NAMES = { "CreateFrame", "C_AddOns", "IsAddOnLoaded", "GetAddOnEnableState", "UnitName",
    "CreateColor" }
local saved = {}
for _, name in ipairs(NAMES) do saved[name] = rawget(_G, name) end

-- Textures that keep what is set on them.
local function Recording()
    local make = _G.CreateFrame
    _G.CreateFrame = function(...)
        local frame = make(...)
        local create = frame.CreateTexture
        local regions = {}
        frame.GetRegions = function() return unpack(regions) end
        frame.CreateTexture = function(self, name, layer, inherits, sub)
            local t = create(self, name, layer, inherits, sub)
            regions[#regions + 1] = t
            function t:GetDrawLayer() return self._layer, self._sub end
            -- What a test reads back is nil until set; any other call is a
            -- no-op, as before.
            setmetatable(t, { __index = function(tex, key)
                if type(key) == "string" and key:sub(1, 1) == "_" then return nil end
                local noop = function() end
                rawset(tex, key, noop)
                return noop
            end })
            t._layer, t._sub = layer, sub
            function t:SetTexture(path) self._tex, self._color = path, nil return true end
            function t:GetTexture() return self._tex end
            function t:SetColorTexture(r, g, b, a) self._tex, self._color = nil, { r, g, b, a } end
            function t:SetVertexColor(r, g, b, a) self._vc = { r, g, b, a or 1 } end
            function t:GetVertexColor() return unpack(self._vc or { 1, 1, 1, 1 }) end
            function t:SetTexCoord(...) self._coord = { ... } end
            function t:SetAllPoints(to) self._all = to or true end
            function t:SetDrawLayer(l, s) self._layer, self._sub = l, s end
            function t:SetSize(w, h) self._w, self._h = w, h end
            function t:SetAlpha(a) self._alpha = a end
            function t:GetAlpha() return self._alpha or 1 end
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

--- This addon's See-Through button, if it has one, with a painter that
--- turns it on or off through the addon's own code, and its size.
local function SeeThroughButton(ns)
    local on = false
    if ns.SeeThrough and ns.SeeThrough.Round then
        local round = ns.SeeThrough.Round(Window(), { on = function() return on end })
        return round, function(value) on = value round:Paint() end, 16
    end
    local Gold = ns.GoldGoalUI
    if Gold and Gold.MakeRound and Gold.PaintRound then
        local round = Gold.MakeRound(Window())
        return round, function(value)
            local level, kept = Gold.SeeThroughLevel, Gold.round
            Gold.SeeThroughLevel = function() return value and 2 or 0 end
            Gold.round = round
            Gold:PaintRound()
            Gold.SeeThroughLevel, Gold.round = level, kept
        end, 14
    end
    local Shards = ns.ShardTracker
    if Shards and Shards.MakeRound and Shards.PaintRound then
        local round = Shards:MakeRound(Window())
        return round, function(value)
            local seeing, kept = Shards.SeeThroughOn, Shards.frame
            Shards.SeeThroughOn = function() return value end
            Shards.frame = { round = round }
            Shards:PaintRound()
            Shards.SeeThroughOn, Shards.frame = seeing, kept
        end, Shards.ROUND
    end
end

-- 1-3. With the art, in the house look.
do
    local ns = Load(false)
    local Kit = ns.HouseKit
    Kit.HasArt = function() return true end

    local gems = ns.Widgets.CreatePanelGems(Window(), {})
    local across, down = gems.fold.across, gems.fold.down
    check("the panel fold gem's bar is the round-ended art", Art(across, "MarkFold") and across._all == gems.fold)
    check("in the gem's dark ink", across._vc and across._vc[1] < 0.2 and across._vc[3] < 0.1)
    check("folded, a plus of the same bar stood on its end", Art(down, "MarkFold") and down._coord ~= nil
        and #down._coord == 8)
    gems:SetFolded(true)
    check("the plus shows while folded", down:IsShown() == true)

    local frame = Window()
    ns.Titanforged:Dress(frame, { title = "Window", close = function() end })
    local fold = ns.FoldWindow:Add(frame, { key = "GemMarks" })
    local bar = fold and fold.glyph and fold.glyph.across
    check("a window's fold gem has the round-ended bar", Art(bar, "MarkFold") and bar._all == fold)

    if ns.PanelLock then
        ns.db.lockedPanels = nil
        local lock = ns.PanelLock:Gem(Window(), "tracker", 16)
        local art = lock.glyph.art
        check("a free panel's lock is open", Art(art, "MarkLockOpen") and art._all == lock)
        env.Click(lock)
        check("locked, the shackle comes down", ns.PanelLock.IsLocked("tracker") and Art(art, "MarkLockShut"))
        env.Click(lock)
        check("freed, it opens again", Art(art, "MarkLockOpen"))
    end

    local round, Paint, size = SeeThroughButton(ns)
    if round then
        -- Beside the gold lock and fold gems (Farmer's panels, Goblin Gold)
        -- it is a gold gem like them, its marks in their dark ink
        -- (2026-12-21); the Pets shard bar's, alone, keeps its dark disc.
        local gem = rawget(round, "seeGem") ~= nil
        local INK = { 0.12, 0.08, 0.03 }
        check("a gold gem where gold gems sit beside it", gem == (ns.SeeThrough ~= nil or ns.GoldGoalUI ~= nil))
        check("the See-Through button has its ring", Art(round.seeRing, "MarkRing")
            and Same(round.seeRing._vc, gem and INK or Color(ns, "text")))
        Paint(true)
        check("on, the left half is filled", round.half:IsShown() == true)
        if gem then
            check("in the gem's dark ink", Same(round.half._vc, INK))
        else
            check("in gold, not the bright gold", Same(round.half._vc, Color(ns, "accent"))
                and not Same(round.half._vc, Color(ns, "accentHi")))
        end
        Paint(false)
        check("off, the ring is empty", round.half:IsShown() == false)
        -- In the ring's own ink it reaches under the ring, so no light line
        -- shows between the two; the gold one stops at the ring's inside.
        check("the half fills the ring", round.half._w
            and math.abs(round.half._w - size * (gem and 5 or 4.4) / 24) < 1e-6)
    end

    local Board = ns.ZoneBoardUI
    if Board and Board.PaintEye then
        local eye = Board.Eye(Window())
        Board.PaintEye(eye, true, true)
        check("an eye that is on is the filled gold one", Art(eye.art, "EyeOn") and Same(eye.art._vc, Color(ns, "accent")))
        check("with no glow behind it", eye.glow:IsShown() == false)
        Board.PaintEye(eye, false, true)
        check("off, the outline with a grey dot", Art(eye.art, "EyeOff") and Same(eye.art._vc, Color(ns, "muted"))
            and eye:GetAlpha() == 1)
        Board.PaintEye(eye, false, false)
        check("off with no spot, the empty outline, dim", Art(eye.art, "EyeEmpty") and eye:GetAlpha() < 1)
        Board.PaintEye(eye, true, false)
        check("on with no spot yet, still the gold one", Art(eye.art, "EyeOn") and eye:GetAlpha() == 1)
    end
end

-- 4. Not restarted since the art came: today's marks.
do
    local ns = Load(false)
    ns.HouseKit.HasArt = function() return false end
    local gems = ns.Widgets.CreatePanelGems(Window(), {})
    check("without the art, the plain bar", gems.fold.across._color ~= nil and gems.fold.across._tex == nil)
    if ns.PanelLock then
        local lock = ns.PanelLock:Gem(Window(), "tracker", 16)
        check("without the art, the padlock of blocks", lock.glyph.art == nil and lock.glyph.body ~= nil)
        env.Click(lock)
        env.Click(lock)
    end
    local round, Paint = SeeThroughButton(ns)
    if round then
        Paint(false)
        check("without the art, no ring and the half dims while off", rawget(round, "seeRing") == nil
            and round.half:GetAlpha() < 1)
    end
    local Board = ns.ZoneBoardUI
    if Board and Board.PaintEye then
        local eye = Board.Eye(Window())
        Board.PaintEye(eye, true, true)
        check("without the art, the one eye, bright gold and lit", Art(eye.art, "Eye")
            and Same(eye.art._vc, Color(ns, "accentHi")) and eye.glow:IsShown() == true)
    end
end

-- 5. In glass.
do
    local ns = Load(true)
    local Glass = ns.GlassLook
    check("glass is on", Glass.On() == true)
    ns.HouseKit.HasArt = function() return true end
    local hasArt = Glass.HasArt
    Glass.HasArt = function() return true end
    local white = { Glass.Color("gemMark") }

    local gems = ns.Widgets.CreatePanelGems(Window(), {})
    local fold, close = gems.fold, gems.close
    check("a grey gem's bar is the close X's white", Same(fold.across._vc, white))
    local backing = rawget(fold, "glassBacking")
    check("a smoky dark disc lies under the grey gem", backing ~= nil and Art(backing, "disc"))
    local _, _, _, a = backing:GetVertexColor()
    local r = backing:GetVertexColor()
    check("dark, about half see-through", r < 0.05 and math.abs(a - 0.45) < 1e-6, a)
    check("under the gem's own disc", backing._layer == "ARTWORK" and backing._sub < fold.disc._sub)
    check("none under the red close gem", rawget(close, "glassBacking") == nil)

    if ns.PanelLock then
        local lock = ns.PanelLock:Gem(Window(), "tracker", 16)
        check("the lock's padlock is the close X's white", Same(lock.glyph.art._vc, white))
        env.Click(lock)
        check("and stays so when it shuts", Art(lock.glyph.art, "MarkLockShut") and Same(lock.glyph.art._vc, white))
        env.Click(lock)
    end

    local round, Paint = SeeThroughButton(ns)
    if round and rawget(round, "glassGem") then
        Paint(true)
        check("the glass See-Through button keeps the house ring", Art(round.seeRing, "MarkRing")
            and rawget(round, "seeMark") == nil)
        check("in the close X's white, over the gem", Same(round.seeRing._vc, white) and round.seeRing._layer == "OVERLAY")
        check("the gold half fills it to its inside edge", math.abs(round.half._w - Glass.GEM * 4.4 / 24) < 1e-6
            and round.half:IsShown() == true and round.half._layer == "OVERLAY" and round.half._sub < round.seeRing._sub)
        Paint(false)
        check("off, the glass ring is empty", round.half:IsShown() == false)
    end
    Glass.HasArt = hasArt
end

for _, name in ipairs(NAMES) do _G[name] = saved[name] end
suite.done()
