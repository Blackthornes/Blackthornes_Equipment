-- Words over the world (the owner picked Brighter Words, Thin Outline,
-- 2026-12-04): while a panel is see-through every word gets a thin black
-- outline and the grey ones turn light parchment. Once the glass comes back
-- (the mouse on it, or see-through off) each word gets its own font flags
-- and color back, exactly. A redraw while see-through keeps the look.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("seethroughwords")

local ns = env.Load()
local Theme, SeeThrough = ns.Theme, ns.SeeThrough

local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.001 end
local function Same(c, key)
    local want = Theme.colors[key]
    return c and Near(c[1], want[1]) and Near(c[2], want[2]) and Near(c[3], want[3])
end

-- A word as the game keeps one: its font, flags, color and shadow.
local function Word(colorKey, flags)
    local c = Theme.colors[colorKey]
    local word = {
        font = "Fonts\\FRIZQT__.TTF", size = 12, flags = flags or "",
        color = { c[1], c[2], c[3], 1 }, shadow = { 0, 0 },
    }
    function word:GetObjectType() return "FontString" end
    function word:GetFont() return self.font, self.size, self.flags end
    function word:SetFont(font, size, f) self.font, self.size, self.flags = font, size, f end
    function word:GetTextColor() return self.color[1], self.color[2], self.color[3], self.color[4] end
    function word:SetTextColor(r, g, b, a) self.color = { r, g, b, a or 1 } end
    function word:GetShadowOffset() return self.shadow[1], self.shadow[2] end
    function word:GetShadowColor() return 0, 0, 0, 1 end
    function word:SetShadowColor() end
    function word:SetShadowOffset(x, y) self.shadow = { x, y } end
    return word
end

local function Holder(...)
    local words = { ... }
    return { GetRegions = function() return (table.unpack or unpack)(words) end }
end

-- One word, on and off.
local grey, gold, banner, dim = Word("muted"), Word("accent"), Word("muted", "THICKOUTLINE"), Word("dim")
local box = Holder(grey, gold, banner, dim)
Theme.WordsOverWorld(box, true)
suite.check("a grey word turns parchment", Same(grey.color, "mutedSeeThrough"))
suite.check("a dim word turns parchment too", Same(dim.color, "mutedSeeThrough"))
suite.check("every word gets a thin outline", grey.flags == "OUTLINE" and gold.flags == "OUTLINE")
suite.check("gold stays gold", Same(gold.color, "accent"))
suite.check("a word with its own outline is left alone", banner.flags == "THICKOUTLINE"
    and Same(banner.color, "muted"))

-- A redraw while see-through: the row sets its grey again.
grey:SetTextColor(Theme.Unpack("muted"))
suite.check("a redraw keeps the parchment", Same(grey.color, "mutedSeeThrough"))
gold:SetTextColor(Theme.Unpack("good"))
suite.check("a redraw to green stays green", Same(gold.color, "good"))
grey:SetFont("Fonts\\FRIZQT__.TTF", 14, "")
suite.check("a new text size keeps the outline", grey.flags == "OUTLINE" and grey.size == 14)

Theme.WordsOverWorld(box, false)
suite.check("off, the grey word is grey again", Same(grey.color, "muted"))
suite.check("off, its flags come back", grey.flags == "" and grey.size == 14)
suite.check("off, a word recolored while on keeps that color", Same(gold.color, "good")
    and gold.flags == "")
suite.check("off, the dim word is dim again", Same(dim.color, "dim") and dim.flags == "")
grey:SetTextColor(Theme.Unpack("muted"))
suite.check("after, a redraw is plain grey", Same(grey.color, "muted"))

-- Through a panel (the small panel and the hunts list share this code):
-- on, the mouse on it, away again, and off.
local word = Word("muted")
local frame = CreateFrame("Frame")
local over = false
frame.IsMouseOver = function() return over end
frame.GetRegions = function() return word end
SeeThrough:Attach("hunts", frame)
local state = SeeThrough.states.hunts
SeeThrough:Set("hunts", 2)
ns.Motion:FinishAll()
suite.check("see-through: the grey word turns parchment with an outline and a shadow",
    Same(word.color, "mutedSeeThrough") and word.flags == "OUTLINE"
    and word.shadow[1] == 1 and word.shadow[2] == -1)

local later = Word("muted")
SeeThrough:Grew("hunts", Holder(later))
suite.check("a row made while see-through gets the look", Same(later.color, "mutedSeeThrough")
    and later.flags == "OUTLINE")

over = true
state.watch:GetScript("OnUpdate")(state.watch, 1)
ns.Motion:FinishAll()
suite.check("the mouse on the panel brings the word's own look back", Same(word.color, "muted")
    and word.flags == "")
over = false
state.watch:GetScript("OnUpdate")(state.watch, 1)
ns.Motion:FinishAll()
suite.check("away again, the look comes back", Same(word.color, "mutedSeeThrough")
    and word.flags == "OUTLINE")
SeeThrough:Set("hunts", 0)
suite.check("see-through off: color, flags and shadow come back exactly", Same(word.color, "muted")
    and word.flags == "" and word.shadow[1] == 0 and word.shadow[2] == 0)

suite.done()
