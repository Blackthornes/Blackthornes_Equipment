-- The Settings tab in the glass look (UI/GlassLook.lua, 2026-12-10).
--
-- In the glass look the gems (close, fold, swap) sit inside the window's top
-- right corner, where the house frame has them on its rim. They sat over the
-- Settings tab at the right end of the tab bar.
--
-- What must hold:
--   1. In glass, on a window of its own, the Settings tab ends left of all
--      three gems.
--   2. Without Blackthornes UI it ends where it always did.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("glasssettings")
local check = suite.check

local NAMES = { "C_AddOns", "IsAddOnLoaded", "GetAddOnEnableState", "UnitName", "CreateColor" }
local saved = {}
for _, name in ipairs(NAMES) do saved[name] = rawget(_G, name) end

--- Load Equipment with Blackthornes UI loaded or missing.
local function Load(bui)
    _G.UnitName = function() return "Tester" end
    _G.CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
    _G.IsAddOnLoaded = nil
    _G.GetAddOnEnableState = nil
    _G.C_AddOns = {
        IsAddOnLoaded = function(name) return bui and name == "Blackthornes_UI" end,
        GetAddOnEnableState = function(name) return bui and name == "Blackthornes_UI" and 2 or 0 end,
        IsAddOnLoadable = function(name) return bui and name == "Blackthornes_UI" end,
    }
    local ns = env.Load()
    ns.db.oneWindow = false
    return ns
end

--- How far in from the window's right edge the Settings tab ends: the tab
--- bar sits `side` in from the window's edges (its last point is its top
--- right), the strip `tabX` in from the bar's left, and the tab `left`
--- along the strip.
local function SettingsRight(Gear)
    local frame, strip = Gear.frame, Gear.strip
    local settings
    for _, tab in ipairs(strip.tabs) do
        if tab.key == "settings" then settings = tab end
    end
    local bar, at = Gear.bar._point, strip._point
    check("the bar's last point is its top right", bar[1] == "TOPRIGHT" and bar[2] == frame)
    check("the strip hangs from the bar's left", at[1] == "BOTTOMLEFT" and at[2] == Gear.bar)
    local side = -bar[4]
    return frame:GetWidth() - (side + at[4] + settings.left + settings.span), settings
end

-- 1. Glass, a window of its own.
local ns = Load(true)
local Gear, Glass = ns.GearWindow, ns.GlassLook
check("glass is on", Glass.On() == true)
Gear:Build()
local frame = Gear.frame
check("the window wears the glass frame", frame.titan and rawget(frame.titan, "glass") == true)
check("with a fold gem and a swap gem", rawget(frame, "blackthornesFold") ~= nil
    and rawget(frame, "blackthornesSwap") ~= nil)
local gems = Glass.GEM_X + Glass.GEM / 2 + 2 * (Glass.GEM_GAP + Glass.GEM)
local right, settings = SettingsRight(Gear)
check("the Settings tab is at the bar's right end", settings and settings.right == true)
check("and ends left of all three gems", right >= gems + 4, right)

-- 2. Without Blackthornes UI.
ns = Load(false)
Gear = ns.GearWindow
check("no glass", ns.GlassLook.On() == false)
Gear:Build()
right = SettingsRight(Gear)
check("the Settings tab ends where it always did", right == 6 + 12, right)

for _, name in ipairs(NAMES) do _G[name] = saved[name] end
suite.done()
