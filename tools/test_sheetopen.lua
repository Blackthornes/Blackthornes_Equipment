-- Opening the character sheet lagged hard every time (a Discord report on
-- 2.4.2: "opening char menu is causing massive lag every time", gone with
-- Equipment turned off).
--
-- The sheet's arrows read the gear you own (UI:ReadBags): your bags, your
-- bank and your other characters' spare gear. Each new upgrade scan read
-- it all again and judged every piece in one frame, though the gear and
-- what it is judged by had not changed. Most things that make a scan old
-- (a quest handed in, item answers from the server) change no verdict, so
-- each time the sheet opened after one, hundreds of pieces were judged at
-- once and the game stood still.
--
-- What must hold:
--   1. Opening the sheet after a scan went old for a reason that changes
--      no verdict judges none of the gear you own again.
--   2. The arrows are the same as before.
--   3. Putting gear on, a level, or new weights judge it all again, so the
--      arrows stay right.
--   4. A piece the client had not loaded yet is judged once it loads.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("sheetopen")

local ARMOR, LEATHER = 4, 2
local function Piece(loc, n)
    return { loc = loc, class = ARMOR, subclass = LEATHER, stats = { ITEM_MOD_AGILITY_SHORT = n }, bind = 0 }
end
local ITEMS = {
    ["item:800"] = Piece("INVTYPE_HEAD", 5),       -- worn
    ["item:900"] = Piece("INVTYPE_CHEST", 10),     -- worn
    ["item:901"] = Piece("INVTYPE_CHEST", 14),     -- in the bags
    ["item:1101"] = Piece("INVTYPE_HEAD", 8),      -- at a vendor
    ["item:1201"] = Piece("INVTYPE_LEGS", 5),      -- at a vendor, empty slot
    ["item:802"] = Piece("INVTYPE_FEET", 50),      -- worn, the best there is
}
-- Plenty of gear in the bags, the bank and on other characters.
local bagLinks = { "item:901" }
for i = 1, 30 do
    local link = "item:" .. (2000 + i)
    ITEMS[link] = Piece("INVTYPE_FEET", 1)
    bagLinks[#bagLinks + 1] = link
end
for i = 1, 40 do ITEMS["item:" .. (3000 + i)] = Piece("INVTYPE_WRIST", 1) end
for i = 1, 40 do ITEMS["item:" .. (4000 + i)] = Piece("INVTYPE_HAND", 1) end

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER", 3 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
_G.UnitGUID = function() return "Player-1-00000001" end
env.InstallItems(ITEMS, { [1] = "item:800", [5] = "item:900", [8] = "item:802" }, { [0] = bagLinks }, 20)

local S = ns.Sources
ns.Crafts.ITEMS = {}
ns.RollData.ITEMS = {}
S.ZONES = { [12] = "Elwynn Forest" }
S.NPCS = { [1] = { "Corina Steele", 12, 41.5, 65.9, "A" } }
S.QUESTS, S.DUNGEONS, S.BOSSES, S.FOREVER = {}, {}, {}, {}
S.ITEMS = {}
for _, id in ipairs({ 1101, 1201 }) do S.ITEMS[id] = { 15, 15, 0, 0, 100, v = { 1, 0 } } end

local sheetShown = false
local sheet = env.Stub({ _left = 20, _top = 900 })
sheet.GetRight = function() return 360 end
sheet.IsVisible = function() return sheetShown end
_G.CharacterFrame = sheet
local slots = {}
for name, id in pairs({ CharacterHeadSlot = 1, CharacterChestSlot = 5, CharacterLegsSlot = 7, CharacterFeetSlot = 8 }) do
    local button = env.Stub({ GetID = function() return id end })
    _G[name] = button
    slots[id] = button
end
_G.UIParent.GetWidth = function() return 1920 end

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

local Finder, Compare, Icons, Alts = ns.Finder, ns.Compare, ns.BagIcons, ns.Alts

-- The bank, and another character on this realm with spare gear.
local notes = Alts:Notes()
notes["Player-1-00000001"] = { bank = {} }
for i = 1, 40 do notes["Player-1-00000001"].bank[i] = { link = "item:" .. (3000 + i) } end
local alt = { name = "Ana Smith", spare = {}, bank = {} }
for i = 1, 40 do alt.spare[i] = "item:" .. (4000 + i) end
notes["Player-1-00000002"] = alt

local judges = 0
local realJudge = Compare.Judge
Compare.Judge = function(...) judges = judges + 1 return realJudge(...) end

local function Arrows()
    local list = {}
    for _, id in ipairs({ 1, 5, 7, 8 }) do
        local arrow = Icons:ExistingArrow(slots[id])
        list[#list + 1] = (arrow ~= nil and arrow:IsShown() == true) and "on" or "off"
    end
    return table.concat(list, ",")
end

local function Open()
    sheetShown = true
    judges = 0
    sheet:GetScript("OnShow")(sheet)
    return judges
end

--------------------------------------------------------------------------------
-- The first look judges what you own, once
--------------------------------------------------------------------------------

local first = Open()
local arrows = Arrows()
suite.check("the first open judges the gear you own", first > 100, first)
suite.check("the chest and head wear arrows", arrows == "on,on,on,off", arrows)

--------------------------------------------------------------------------------
-- 1 and 2. A scan gone old for a reason that changes no verdict
--------------------------------------------------------------------------------

sheetShown = false
-- A quest handed in, or a burst of item answers: the scan is old, the
-- gear and what it is judged by are not.
Finder:MarkStale()
local again = Open()
suite.check("opening again judges none of the gear you own", again < 10, again)
suite.check("the arrows are the same", Arrows() == arrows, Arrows())

sheetShown = false
Finder:MarkStale()
local third = Open()
suite.check("and again the next time", third < 10, third)

--------------------------------------------------------------------------------
-- 3. Real changes judge it all again
--------------------------------------------------------------------------------

sheetShown = false
env.worn[5] = "item:901"
bagLinks[1] = "item:900"
Finder:MarkStale()
local swapped = Open()
suite.check("new gear on judges what you own again", swapped > 100, swapped)
suite.check("the chest arrow goes: the better piece is on", Arrows() == "on,off,on,off", Arrows())

sheetShown = false
ns.Weights:Changed()
Finder:MarkStale()
local weighed = Open()
suite.check("new weights judge it again", weighed > 100, weighed)

sheetShown = false
_G.UnitLevel = function() return 21 end
Finder:MarkStale()
local levelled = Open()
suite.check("a new level judges it again", levelled > 100, levelled)

--------------------------------------------------------------------------------
-- 4. A piece still loading is judged once it loads
--------------------------------------------------------------------------------

sheetShown = false
local late = "item:5001"
local loaded = Piece("INVTYPE_LEGS", 9)
bagLinks[#bagLinks + 1] = late
Finder:MarkStale()
Open()
suite.check("a piece still loading has no arrow yet", Arrows() == "on,off,on,off", Arrows())
sheetShown = false
ITEMS[late] = loaded
Finder:MarkStale()
Open()
suite.check("loaded, it is judged and shows", Arrows() == "on,off,on,off", Arrows())
local owned = ns.MyGear:Owned(Finder.latest)
suite.check("and My Gear counts it as yours", owned[7] and owned[7][1].link == late,
    owned[7] and owned[7][1].link)

suite.done()
