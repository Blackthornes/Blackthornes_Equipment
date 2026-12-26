-- The profession and skill an item needs, on its tooltip, where to get it
-- and the rows of My Gear and Gear Road, in the player's language.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("professionneeded")

local LEATHER = 2
local function Gear(agility)
    return { loc = "INVTYPE_HEAD", class = 4, subclass = LEATHER, bind = 0,
        stats = { ITEM_MOD_AGILITY_SHORT = agility } }
end

local function Load(locale)
    local ns = env.Load(locale)
    _G.UnitClass = function() return "Hunter", "HUNTER", 3 end
    _G.UnitFactionGroup = function() return "Alliance", "Alliance" end
    _G.UnitRace = function() return "Human", "Human", 1 end
    _G.InCombatLockdown = function() return false end
    _G.C_TooltipInfo = nil
    _G.C_TradeSkillUI = nil
    env.InstallItems({ ["item:800"] = Gear(5), ["item:1101"] = Gear(12), ["item:1102"] = Gear(11) },
        { [1] = "item:800" }, { [0] = {} }, 20)
    ns.Sources.ITEMS, ns.Sources.FOREVER = {}, {}
    ns.RollData.ITEMS = {}
    ns.Crafts.ITEMS = {
        -- Goggles only an engineer can wear, and a tailor's hat for anyone.
        [1101] = { 202, 230, 3934, 15, 20, 0, 0, 0, m = {}, w = { 202, 245 } },
        [1102] = { 197, 225, 3935, 15, 20, 0, 0, 0, m = {} },
    }
    for _, module in ipairs(ns.moduleOrder) do if module.OnEnable then module:OnEnable() end end
    return ns
end

--------------------------------------------------------------------------------
-- The rows: gear that waits on a crafting skill says which
--------------------------------------------------------------------------------

local ns = Load()
local NEEDS = "Needs Engineering 245 to wear"
ns.Finder:Scan()
local goggles, hat
for _, pick in ipairs(ns.Finder.latest.all[1]) do
    if pick.itemID == 1101 then goggles = pick else hat = pick end
end
suite.check("the finder offers both", goggles and hat and hat.itemID == 1102)

ns.UI:Show()
ns.GearWindow:ShowTab("gear")
local row = ns.MyGear:BuildRow(1)
local function Under(pick)
    ns.MyGear:FillRow(row, { pick = pick }, 300)
    return row.under:GetText()
end
suite.check("My Gear says the skill the goggles wait on", Under(goggles):find(NEEDS, 1, true) ~= nil, Under(goggles))
suite.check("and how they are made", Under(goggles):find("Made with Engineering 230", 1, true) ~= nil, Under(goggles))
suite.check("a hat anyone can wear waits on nothing", not Under(hat):find("to wear", 1, true)
    and Under(hat):find("Made with Tailoring 225", 1, true) ~= nil, Under(hat))

ns.MyGear:SetView("road")
local step = ns.GearRoad:BuildRow(1)
ns.GearRoad:FillRow(step, { pick = goggles, name = "Head" }, 1, 900, 100)
local where = step.where:GetText()
suite.check("Gear Road says it too", where:find(NEEDS .. "|r\n", 1, true) ~= nil, where)
suite.check("and how it is made", where:find("Made with Engineering 230", 1, true) ~= nil, where)

-- Gear that waits on a level and a skill names both.
local both = setmetatable({ at = 32 }, { __index = goggles })
local LEVEL = "You can wear it from level 32"
suite.check("My Gear names the level and the skill", Under(both):find(LEVEL, 1, true) ~= nil
    and Under(both):find(NEEDS, 1, true) ~= nil, Under(both))
ns.GearRoad:FillRow(step, { pick = both, name = "Head" }, 1, 900, 100)
where = step.where:GetText()
suite.check("so does Gear Road", where:find(LEVEL, 1, true) ~= nil and where:find(NEEDS, 1, true) ~= nil, where)

-- And the hover of a slot on the character sheet.
local lines = {}
local slotTip = { AddLine = function(_, text) lines[#lines + 1] = text end, Show = function() end }
slotTip.AddDoubleLine = slotTip.AddLine
local listShown = ns.SlotUpgrades.ListShown
ns.SlotUpgrades.ListShown = function() return true end
ns.SlotUpgrades:AddLines(slotTip, 1, { both }, 0)
ns.SlotUpgrades.ListShown = listShown
local hover = table.concat(lines, "\n")
suite.check("a slot's hover names both", hover:find(LEVEL, 1, true) ~= nil and hover:find(NEEDS, 1, true) ~= nil, hover)

-- A row that takes three lines is taller, the next starts below it, and
-- every piece can still be scrolled to.
local TextHeight = ns.Theme.TextHeight
ns.Theme.TextHeight = function(label, ...)
    return (label:GetText() or ""):find(NEEDS, 1, true) and 50 or TextHeight(label, ...)
end
local Road = ns.GearRoad
local steps = {}
for index = 1, 12 do steps[index] = { pick = index % 2 == 1 and goggles or hat, name = "Head " .. index } end
Road.road = { level = 20, stops = { { kind = "now", level = 20, steps = steps } } }
Road.picked, Road.offset = 1, 0
Road.list.GetHeight = function() return 24 + 5 * 36 end
Road:PaintList()
local tops = {}
for index = 1, 5 do
    local shown = Road.rows[index]
    if shown and shown:IsShown() then tops[#tops + 1] = shown:GetHeight() end
end
suite.check("tall and short rows share the room", table.concat(tops, ",") == "56,36,56", table.concat(tops, ","))
suite.check("with more below", Road.more == true)
for _ = 1, 30 do Road:Scroll(1) end
suite.check("the last piece can be reached", Road.rows[Road.last].slotLabel:GetText() == "Head 12"
    and Road.offset == 9 and not Road.more, Road.rows[Road.last].slotLabel:GetText() .. " from " .. Road.offset)
for _ = 1, 30 do Road:Scroll(-1) end
suite.check("and the first again", Road.offset == 0 and Road.rows[1].slotLabel:GetText() == "Head 1")
Road.offset = 11
Road:PaintList()
suite.check("a window made taller at the end fills up", Road.offset == 9 and Road.last == 3, Road.offset)
ns.Theme.TextHeight = TextHeight

local short = { kind = "craft", itemID = 1101, state = "skill", profession = "Engineering", skill = 230, have = 200 }
suite.check("the skill to make it can't be taken for the skill to wear it",
    ns.Crafting:Describe(short, ns.Finder.Money) == "Made with Engineering 230, you have 200",
    ns.Crafting:Describe(short, ns.Finder.Money))
short.learn = { how = "trainer", name = "Somebody" }
suite.check("and still says how to learn it", ns.Crafting:Describe(short, ns.Finder.Money)
    == "Made with Engineering 230, you have 200; then learn it from Somebody", ns.Crafting:Describe(short, ns.Finder.Money))
short.itemID = 1102
suite.check("other gear reads as before", ns.Crafting:Describe(short, ns.Finder.Money):find("Needs Engineering 230, you have 200; then", 1, true) == 1)

--------------------------------------------------------------------------------
-- The hover: the item's Crafting line, left off where the list below has it
--------------------------------------------------------------------------------

local tip = _G.GameTooltip
local function Crafting()
    local out = ns.Tooltip:BlockLines(tip, { hyperlink = "item:1102" }, false) or {}
    for _, line in ipairs(out) do if line[1] == "Crafting:" then return line[2] end end
end
suite.check("a hover anywhere names the profession and skill", Crafting() == "Made with Tailoring 225", Crafting())
local during = "not asked"
local before = tip.SetHyperlink
tip.SetHyperlink = function() during = Crafting() end
row.pick = hat
ns.FinderUI.ShowRowTooltip(row)
suite.check("a row that lists the craft says it once", during == nil, during)
row.pick = setmetatable({ sources = { { kind = "vendor", name = "Somebody", zone = "Durotar" } } }, { __index = hat })
ns.FinderUI.ShowRowTooltip(row)
suite.check("a row that lists no craft keeps the line", during == "Made with Tailoring 225", during)
tip.SetHyperlink = before
suite.check("and so does the next hover", Crafting() == "Made with Tailoring 225", Crafting())

-- A few late recipes carry a skill of 1 that is not so.
ns.Crafts.ITEMS[1103] = { 202, 1, 3936, 15, 20, 0, 0, 0, m = {} }
ns.Crafts.ITEMS[1104] = { 197, 1, 3937, 1, 5, 0, 0, 0, m = {}, s = 1 }
local function Made(itemID, profession, state)
    return ns.Crafting:Describe({ kind = "craft", itemID = itemID, state = state or "other", profession = profession, skill = 1 },
        ns.Finder.Money)
end
suite.check("a skill the data does not know is left out", Made(1103, "Engineering") == "Made with Engineering",
    Made(1103, "Engineering"))
suite.check("and when you can learn it", Made(1103, "Engineering", "learn") == "Engineering: you can learn it",
    Made(1103, "Engineering", "learn"))
suite.check("a recipe that comes with the profession keeps its 1", Made(1104, "Tailoring") == "Made with Tailoring 1",
    Made(1104, "Tailoring"))

--------------------------------------------------------------------------------
-- An enchant's words follow gear's
--------------------------------------------------------------------------------

suite.check("an enchant you can make", ns.Enchants:Describe({ state = "known", profession = "Enchanting", skill = 150 })
    == "You can make it (Enchanting 150)")
suite.check("one with no known skill", ns.Enchants:Describe({ state = "alt", who = { "Bob Wither" },
    profession = "Enchanting" }) == "Bob Wither can make it (Enchanting)")

--------------------------------------------------------------------------------
-- In the player's language: professions read in English before
--------------------------------------------------------------------------------

for locale, words in pairs({
    deDE = { "Schneiderei", "Ingenieurskunst" }, frFR = { "Couture", "Ingénierie" },
    esES = { "Sastrería", "Ingeniería" }, ruRU = { "Портняжное дело", "Инженерное дело" },
    zhCN = { "裁缝", "工程学" },
}) do
    ns = Load(locale)
    local text = ns.Crafting:TooltipLine(1102) or ""
    suite.check(locale .. ": the tooltip names Tailoring", text:find(words[1] .. " 225", 1, true) ~= nil, text)
    local wear = ns.Crafting.WearText({ wear = ns.Crafting:Wear(1101) }) or ""
    suite.check(locale .. ": and the skill to wear it", wear:find(words[2] .. " 245", 1, true) ~= nil, wear)
    for _, name in pairs(ns.Crafts.PROFESSIONS) do
        suite.check(locale .. ": " .. name .. " is translated", rawget(ns.L, name) ~= nil)
    end
end

suite.done()
