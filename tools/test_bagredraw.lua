-- A bag window drawn again costs little.
--
-- The game draws an open bag window again for every item looted. Each
-- redraw judged every piece of gear in it from nothing, worked out the
-- backup set twice a piece and read the worn gear over and over (players
-- said the game hitched while looting with the bags open).
--
-- What must hold:
--   1. A second redraw with nothing changed judges no gear again, and the
--      arrows stay as they were.
--   2. A redraw reads each bag slot once and works the backup set out once.
--   3. New gear worn, new stat weights or a new level judge again at the
--      very next redraw, with no event needed.
--   4. A piece still loading is judged again each redraw until it has an
--      answer.
--   5. A kept answer is the Main Spec's: it never answers for the Off Spec.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("bagredraw")

local function Chest(agi)
    return { loc = "INVTYPE_CHEST", class = 4, subclass = 2, stats = { ITEM_MOD_AGILITY_SHORT = agi } }
end
local ITEMS = {
    ["item:1"] = Chest(10),   -- worn
    ["item:2"] = Chest(15),   -- in the bags, better
    ["item:3"] = Chest(5),    -- in the bags, worse
    ["item:4"] = Chest(12),   -- in the bags, better
    ["item:9"] = Chest(30),   -- put on later
    ["item:50"] = { loc = "", class = 7, subclass = 0, stats = {} },   -- cloth
}
local worn = { [5] = "item:1" }
local bags = { [0] = { [1] = "item:2", [2] = "item:3", [3] = "item:4", [4] = "item:50" } }

local ns = env.Load()
_G.UnitClass = function() return "HUNTER", "HUNTER" end
env.InstallItems(ITEMS, worn, bags, 30)
env.InstallHooks()
_G.C_Texture = { GetAtlasInfo = function(name) if name == "bags-greenarrow" then return {} end end }

local function Button(bag, slot)
    local button = env.Stub({ _textures = {} })
    button.GetID = function() return slot end
    button.GetBagID = function() return bag end
    button.CreateTexture = function(self)
        local texture = env.Stub()
        self._textures[#self._textures + 1] = texture
        return texture
    end
    return button
end
local buttons = {}
for slot = 1, 6 do buttons[slot] = Button(0, slot) end
local window = env.Stub({ _shown = true })
window.EnumerateValidItems = function() return ipairs(buttons) end
window.UpdateItems = function() end
_G.ContainerFrameCombinedBags = window

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
local Compare, BagIcons, Backup, Items = ns.Compare, ns.BagIcons, ns.BackupWeapons, ns.Items

local judged, sets, slotReads = 0, 0, {}
local judgeNow = Compare.JudgeCarriedNow
-- Cloth is not gear: it has no verdict to keep, and saying so costs nothing.
Compare.JudgeCarriedNow = function(self, link)
    if link ~= "item:50" then judged = judged + 1 end
    return judgeNow(self, link)
end
local setNow = Backup.SetNow
Backup.SetNow = function(...) sets = sets + 1 return setNow(...) end
local container = _G.C_Container
local getLink = container.GetContainerItemLink
container.GetContainerItemLink = function(bag, slot)
    local key = bag * 100 + slot
    slotReads[key] = (slotReads[key] or 0) + 1
    return getLink(bag, slot)
end

local function Arrows()
    local out = {}
    for slot, button in ipairs(buttons) do
        local arrow = BagIcons:ExistingArrow(button)
        if arrow and arrow:IsShown() then out[#out + 1] = slot end
    end
    return table.concat(out, ",")
end
local function Redraw()
    judged, sets, slotReads = 0, 0, {}
    window:UpdateItems()
end
local function MostSlotReads()
    local most = 0
    for _, n in pairs(slotReads) do if n > most then most = n end end
    return most
end

-- 1.
Redraw()
suite.check("the first redraw judges each piece of gear", judged == 3, judged)
suite.check("the two better chests get arrows", Arrows() == "1,3", Arrows())
Redraw()
suite.check("a second redraw judges nothing again", judged == 0, judged)
suite.check("and the arrows stay", Arrows() == "1,3", Arrows())

-- 2.
suite.check("a redraw reads each bag slot once", MostSlotReads() == 1, MostSlotReads())
suite.check("and works the backup set out once at most", sets <= 1, sets)
suite.check("nothing shared outlives the redraw", not Items.Sharing())

-- 3.
worn[5] = "item:9"
Redraw()
suite.check("new gear worn judges again at the next redraw", judged == 3, judged)
suite.check("and the arrows go, with no event", Arrows() == "", Arrows())
worn[5] = "item:1"
Redraw()
suite.check("the old chest back on brings them back", Arrows() == "1,3", Arrows())
Redraw()
ns.Weights.generation = (ns.Weights.generation or 0) + 1
Redraw()
suite.check("new stat weights judge again", judged == 3, judged)
Redraw()
suite.check("then are kept again", judged == 0, judged)
local level = _G.UnitLevel
_G.UnitLevel = function() return 31 end
Redraw()
suite.check("a new level judges again", judged == 3, judged)
_G.UnitLevel = level

-- 4.
Redraw()
local real = judgeNow
judgeNow = function(self, link)
    if link == "item:2" then return nil end
    return real(self, link)
end
ns.Weights.generation = ns.Weights.generation + 1
Redraw()
Redraw()
suite.check("a piece with no answer yet is judged again each redraw", judged == 1, judged)
judgeNow = real
Redraw()
suite.check("and gets its arrow once it has one", judged == 1 and Arrows() == "1,3", Arrows())

-- 5.
local OffSpec = ns.OffSpec
local inside
Compare:KeepCarried("a key", function()
    Compare:JudgeCarried("item:2")
    judged = 0
    Compare:JudgeCarried("item:2")
    local kept = judged
    OffSpec:Run(function() Compare:JudgeCarried("item:2") end)
    inside = judged - kept
    suite.check("the Main Spec's answer is kept", kept == 0, kept)
end)
suite.check("but judged fresh for the Off Spec", inside == 1, inside)

suite.done()
