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
suite.check("Gear Road says it too", where:find(NEEDS, 1, true) ~= nil, where)
suite.check("in two short lines, which its fixed rows have room for", select(2, where:gsub("\n", "")) == 1
    and where:find("Engineering 230$") ~= nil, where)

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
