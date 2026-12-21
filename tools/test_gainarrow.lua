-- The arrow for better gear (2026-12-21), look only: a gain's arrow is the
-- family's block arrow, the shape Butler's bag mark for an upgrade has; the
-- small triangle stays for a sorted heading, a direction and the step a
-- list is on.
--
-- What must hold:
--   1. Widgets.CreateGainArrow draws UpgradeArrow as it is, never turned.
--      Without the art, SortArrow turned to point up, as before.
--   2. My Gear's slots, its color key, its rows, Gear Road and Find
--      Upgrades' sheet ask for it, at the sizes they had.
--   3. The sorted headings on My Gear and Find Upgrades still wear
--      SortArrow.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("gainarrow")

local ns = env.Load()
local Widgets, Kit = ns.Widgets, ns.HouseKit
local hasArt = Kit.HasArt

-- A parent whose textures keep what is set on them.
local function Parent(made)
    return { CreateTexture = function(_, _, layer)
        local t = { layer = layer }
        function t:SetTexture(path) self.path = path end
        function t:SetTexCoord(...) self.coord = { ... } end
        function t:SetSize(w, h) self.w, self.h = w, h end
        made[#made + 1] = t
        return t
    end }
end
local function Ends(path, name) return type(path) == "string" and path:sub(-#name - 1) == "\\" .. name end

-- 1.
local made = {}
Kit.HasArt = function() return true end
local arrow = Widgets.CreateGainArrow(Parent(made), 10)
suite.check("the family's block arrow", #made == 1 and Ends(arrow.path, "UpgradeArrow"), arrow.path)
suite.check("not turned", arrow.coord == nil)
suite.check("at the size asked, over the row", arrow.w == 10 and arrow.h == 10 and arrow.layer == "OVERLAY")
Kit.HasArt = function(name) return name ~= "UpgradeArrow" end
arrow = Widgets.CreateGainArrow(Parent(made), 10)
suite.check("without the art, the triangle turned up", Ends(arrow.path, "SortArrow")
    and arrow.coord[3] == 1 and arrow.coord[4] == 0 and arrow.w == 10)
Kit.HasArt = hasArt

-- 2 and 3. Every page built, each asking the one maker.
local asked = {}
local make = Widgets.CreateGainArrow
Widgets.CreateGainArrow = function(parent, size)
    local a = make(parent, size)
    asked[a] = size
    return a
end
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
ns.UI:Show()
local MyGear, Find, Road = ns.MyGear, ns.FindUpgrades, ns.GearRoad
local slots, right = 0, 0
for _, button in pairs(MyGear.slotButtons) do
    slots = slots + 1
    if asked[button.arrow] == 12 then right = right + 1 end
end
suite.check("each slot's corner arrow, 12 across", slots == 17 and right == 17, right)
local key = 0
for _, line in pairs(MyGear.keyWords) do
    if asked[line.arrow] == 10 then key = key + 1 end
end
suite.check("the color key's three, 10 across", key == 3, key)
suite.check("a My Gear row's, 10 across", asked[MyGear:BuildRow(1).arrow] == 10)
ns.GearWindow:ShowTab("find")
suite.check("the sheet's in Find Upgrades, 12 across", Find.sheetArrow and asked[Find.sheetArrow] == 12)
if not Road.frame then Road:Build(CreateFrame("Frame", nil, UIParent), 0) end
suite.check("Gear Road's row, 10 across", asked[Road:BuildRow(1).arrow] == 10)
local card = Road:BuildCard(1)
local pieces, small = 0, 0
for _, piece in ipairs(card.pieces or {}) do
    pieces = pieces + 1
    if asked[piece.arrow] == 9 then small = small + 1 end
end
suite.check("a stop's pieces, 9 across", pieces > 0 and small == pieces, pieces)

local headings, theirs = 0, 0
for _, list in ipairs({ MyGear.heads or {}, Find.heads or {} }) do
    for _, head in ipairs(list) do
        if rawget(head, "arrow") then
            headings = headings + 1
            if asked[head.arrow] then theirs = theirs + 1 end
        end
    end
end
suite.check("no sorted heading takes it", headings > 0 and theirs == 0, headings .. " " .. theirs)

suite.done()
