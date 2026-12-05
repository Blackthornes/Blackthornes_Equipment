-- Dark glass rows (asked 2026-10-10 to calm the gold glare behind list
-- rows, the standard for every list since 2026-10-12): the lists Settings
-- draws rest on glass and glassAlt in turn, and only the row under the
-- mouse lights. A gradient shows and hides itself, since faded with
-- SetAlpha alone it stayed lit on every row.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("rowglass")

local ns = env.Load()
local Theme = ns.Theme

-- The stand-in textures keep no colour, so each one watched notes the last
-- it was given.
local function Watch(texture)
    texture.SetColorTexture = function(self, r, g, b) self.seen = { r, g, b } end
end
local function Is(texture, key)
    local seen = rawget(texture, "seen")
    local r, g, b = Theme.Unpack(key)
    return type(seen) == "table" and seen[1] == r and seen[2] == g and seen[3] == b
end

-- The stat rows of the Stat Weights page.
-- (The list of pages down the left is the one Settings window's own,
-- tested in its suite.) The one window draws a copy of the page.
ns.SettingsUI:Show("weights")
local Weights = ns.OnePages.weights
local shown = {}
for _, row in ipairs(Weights.rows) do
    if row:IsShown() then
        shown[#shown + 1] = row
        Watch(row.background)
    end
end
Weights:Refresh()
suite.check("stat rows rest on dark glass", shown[1].restKey == "glass" and Is(shown[1].background, "glass"))
suite.check("a band apart from the next", shown[2].restKey == "glassAlt" and Is(shown[2].background, "glassAlt"))
shown[1]:GetScript("OnEnter")(shown[1])
suite.check("under the mouse the row lights", Is(shown[1].background, "glassHover") and shown[1].edge:IsShown())
suite.check("but not the row beside it", not shown[2].edge:IsShown())
shown[1]:GetScript("OnLeave")(shown[1])
suite.check("leaving, it goes dark", Is(shown[1].background, "glass") and not shown[1].edge:IsShown())

-- LightGradient itself: strength into the gradient, hidden at nothing.
local texture = { _shown = true }
function texture:SetShown(v) self._shown = v and true or false end
function texture:SetColorTexture() end
local from
function texture:SetGradient(_, a) from = a end
_G.CreateColor = _G.CreateColor or function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
Theme.LightGradient(texture, "HORIZONTAL", "accent", 0.10, 0, 0)
suite.check("at nothing it hides", texture._shown == false)
Theme.LightGradient(texture, "HORIZONTAL", "accent", 0.10, 0, 0.5)
suite.check("part lit shows", texture._shown == true)
local a = from and (from.a or (from.GetRGBA and select(4, from:GetRGBA())))
suite.check("at half strength", a and math.abs(a - 0.05) < 1e-6, tostring(a))

suite.done()
