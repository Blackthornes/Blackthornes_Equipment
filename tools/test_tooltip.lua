-- The verdict line on item tooltips: which hook puts it there, that it goes
-- on once, and only on the tooltips it belongs on.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("tooltip")

local ITEMS = {
    ["item:1"] = { loc = "INVTYPE_CHEST", class = 4, subclass = 2, stats = { ITEM_MOD_AGILITY_SHORT = 10 } },
    ["item:2"] = { loc = "INVTYPE_CHEST", class = 4, subclass = 2, stats = { ITEM_MOD_AGILITY_SHORT = 15 } },
}

local postCalls = {}
local function postCall(...) for _, fn in ipairs(postCalls) do fn(...) end end
local function LoadWithProcessor()
    for i = #postCalls, 1, -1 do postCalls[i] = nil end
    local ns = env.Load()
    _G.UnitClass = function() return "HUNTER", "HUNTER" end
    env.InstallItems(ITEMS, { [5] = "item:1" })
    _G.Enum = { TooltipDataType = { Item = 0 } }
    _G.TooltipDataProcessor = {
        AddTooltipPostCall = function(_, fn) postCalls[#postCalls + 1] = fn end,
    }
    ns.Tooltip:OnEnable()
    -- Why It's Better has its own suite (tools/test_whybetter.lua); the
    -- line counts here are the verdict's.
    ns.db.whyTooltip = false
    return ns
end

local ns = LoadWithProcessor()
-- The shared tooltip block (UI/TooltipBlock.lua) puts the lines on, under a
-- blank row with the gold line on it; Equipment hands it its lines.
suite.check("the data processor is hooked", ns.Tooltip.installed["tooltip block"]
    and ns.TooltipBlock.shared.installed == "post-call")

local tip = _G.GameTooltip
postCall(tip, { id = 2, hyperlink = "item:2" })
suite.check("the block starts with a blank row", tip._lines[1] == " ", tip._lines[1])
suite.check("the line goes on", tip._lines[2] == "For Beast Mastery: Upgrade, +50%", tip._lines[2])

postCall(tip, { id = 2, hyperlink = "item:2" })
suite.check("but only once", #tip._lines == 2, #tip._lines)

tip._scripts.OnTooltipCleared(tip)
tip._lines = {}
postCall(tip, { id = 2, hyperlink = "item:2" })
suite.check("and again once the tooltip is cleared", #tip._lines == 2, #tip._lines)

tip._lines = {}
postCall(tip, { id = 2 })
suite.check("a bare id is enough", #tip._lines == 2, #tip._lines)

tip._lines = {}
postCall(tip, { id = 1, hyperlink = "item:1" })
suite.check("the worn item gets no verdict, only its best enchant", #tip._lines == 2
    and tip._lines[2]:find("Best Enchant: ", 1, true) ~= nil, tip._lines[2])

-- With the enchant line turned off, the worn item gets nothing.
ns.db.enchantTooltip = false
ns.Tooltip.ForgetLines()
tip._scripts.OnTooltipCleared(tip)
tip._lines = {}
postCall(tip, { id = 1, hyperlink = "item:1" })
suite.check("the worn item gets no line", #tip._lines == 0, #tip._lines)
ns.db.enchantTooltip = nil
ns.Tooltip.ForgetLines()

local shopping = env.Stub({ _lines = {}, AddLine = function(self, t) self._lines[#self._lines + 1] = t end })
postCall(shopping, { id = 2, hyperlink = "item:2" })
suite.check("the comparison tooltips are left alone", #shopping._lines == 0)

_G.ItemRefTooltip._lines = {}
postCall(_G.ItemRefTooltip, { id = 2, hyperlink = "item:2" })
suite.check("a chat link's tooltip gets it", #_G.ItemRefTooltip._lines == 2)

-- Hovering a bag slot: the game draws the tooltip again several times a
-- second, and the item is judged once a second at most, not on every draw.
ns = LoadWithProcessor()
tip = _G.GameTooltip
local clock = 100
_G.GetTime = function() return clock end
local realJudge, judges = ns.Compare.Judge, 0
ns.Compare.Judge = function(...) judges = judges + 1 return realJudge(...) end
local function Redraw()
    tip._scripts.OnTooltipCleared(tip)
    tip._lines = {}
    postCall(tip, { id = 2, hyperlink = "item:2" })
end
for _ = 1, 5 do Redraw() clock = clock + 0.15 end
suite.check("five redraws while hovering judge the item once", judges == 1, judges)
suite.check("and each still carries the line", #tip._lines == 2, #tip._lines)
clock = clock + 1
Redraw()
suite.check("a second later it is judged again", judges == 2, judges)

ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, "PLAYER_LEVEL_UP", 20)
Redraw()
suite.check("a level up judges it afresh at once", judges == 3, judges)
tip._lines = {}
tip._scripts.OnTooltipCleared(tip)
postCall(tip, { id = 1, hyperlink = "item:1" })
suite.check("another item is judged for itself", judges == 4, judges)
ns.Weights:Changed()
judges = 0
postCall(tip, { id = 1, hyperlink = "item:1" })
tip._scripts.OnTooltipCleared(tip)
postCall(tip, { id = 1, hyperlink = "item:1" })
suite.check("and new stat weights judge it afresh", judges == 1, judges)

-- Forever says GET_ITEM_INFO_RECEIVED each time a tooltip reads gear it
-- knows, the item under the pointer too. That threw the kept lines away on
-- every draw, so hovering judged the item over and over. Only lines judged
-- before the item's details had loaded go when it arrives.
local function Fire(...) ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, "GET_ITEM_INFO_RECEIVED", ...) end
judges = 0
for _ = 1, 5 do
    Fire(2, true)
    tip._scripts.OnTooltipCleared(tip)
    tip._lines = {}
    postCall(tip, { id = 1, hyperlink = "item:1" })
    clock = clock + 0.15
end
suite.check("another item arriving keeps the lines while hovering", judges == 0, judges)
for _ = 1, 5 do
    Fire(1, true)
    tip._scripts.OnTooltipCleared(tip)
    tip._lines = {}
    postCall(tip, { id = 1, hyperlink = "item:1" })
    clock = clock + 0.15
end
suite.check("the item shown arriving on every draw keeps them too", judges <= 1, judges)
-- An item the client had not loaded when it was judged: its arrival
-- judges it afresh at once.
clock = clock + 5
tip._scripts.OnTooltipCleared(tip)
tip._lines = {}
postCall(tip, { id = 3, hyperlink = "item:3" })
ITEMS["item:3"] = { loc = "INVTYPE_CHEST", class = 4, subclass = 2, stats = { ITEM_MOD_AGILITY_SHORT = 20 } }
judges = 0
Fire(3, true)
tip._scripts.OnTooltipCleared(tip)
tip._lines = {}
postCall(tip, { id = 3, hyperlink = "item:3" })
suite.check("an item judged before it loaded is judged afresh when it arrives", judges == 1, judges)
ns.Compare.Judge = realJudge
_G.GetTime = nil

-- The older script hook does the same job where the processor is missing.
ns = env.Load()
_G.UnitClass = function() return "HUNTER", "HUNTER" end
env.InstallItems(ITEMS, { [5] = "item:1" })
ns.Tooltip:OnEnable()
ns.db.whyTooltip = false
suite.check("no processor on this client", ns.TooltipBlock.shared.installed == "scripts")
tip = _G.GameTooltip
tip.GetItem = function() return "Item", "item:2" end
tip._scripts.OnTooltipSetItem(tip)
suite.check("OnTooltipSetItem adds it from GetItem", #tip._lines == 2, #tip._lines)

-- Switched off.
tip._scripts.OnTooltipCleared(tip)
tip._lines = {}
ns.db.tooltipLine = false
tip._scripts.OnTooltipSetItem(tip)
suite.check("the setting switches it off", #tip._lines == 0, #tip._lines)
ns.db.tooltipLine = true

-- A link that raises when touched is no item, and no error.
tip.GetItem = function() error("secret value") end
local ok = pcall(tip._scripts.OnTooltipSetItem, tip)
suite.check("a secret link does not raise", ok)
suite.check("and adds nothing", #tip._lines == 0, #tip._lines)

-- Boss drops are off the tooltip (the owner, 2026-11-29): an item a boss
-- drops gets no Drops From line, whatever the old setting says. The
-- Equipment window still shows the boss.
local S = ns.Sources
S.ITEMS[7001] = { d = { 9001, 12, 9002, 30 } }
S.BOSSES[9001] = { "Lord Cobrahn", "test_wc", 20 }
S.BOSSES[9002] = { "Mutanus", "test_wc", 22 }
S.DUNGEONS.test_wc = S.DUNGEONS.test_wc or { "Wailing Caverns", 17, 24, "The Barrens" }
S.FOREVER = S.FOREVER or {}
S.FOREVER[7001] = { { "Lady Anacondra", "test_wc", 5 } }
local function DropLines(link)
    local count = 0
    for _, line in ipairs(ns.Tooltip:MoreLines(link)) do
        if line.key == "drops" or line.label == "Drops From:" then count = count + 1 end
    end
    return count
end
suite.check("no drop line for a boss drop", DropLines("item:7001") == 0, DropLines("item:7001"))
ns.db.dropsTooltip = true
suite.check("not even with the old setting on", DropLines("item:7001") == 0)
ns.db.dropsTooltip = nil
suite.check("the block has no source part from Equipment", not ns.TooltipBlock:Provides("Equipment:source"))

-- The block's names and answers.
local pair = { ns.Tooltip.VerdictPair({ verdict = "upgrade", specName = "Fury", percent = 12 }) }
suite.check("an upgrade names the spec", pair[1] == "For Fury:" and pair[2] == "Upgrade, +12%", pair[2])
pair = { ns.Tooltip.VerdictPair({ verdict = "upgrade", specName = "Fury", percent = 12, level = 24 }) }
suite.check("a level wait is said", pair[2] == "Upgrade at level 24, +12%", pair[2])
pair = { ns.Tooltip.VerdictPair({ verdict = "downgrade", specName = "Fury", percent = -4 }) }
suite.check("worse", pair[2] == "Worse, -4%", pair[2])
pair = { ns.Tooltip.VerdictPair({ verdict = "same", specName = "Fury" }) }
suite.check("about the same", pair[2] == "About the same", pair[2])
pair = { ns.Tooltip.VerdictPair({ verdict = "cantuse", specName = "Fury", className = "WARRIOR" }) }
suite.check("can't use", pair[2] == "Can't use this", pair[2])
-- Better or worse at the very bottom (the owner, 2026-11-29): below every
-- other Blackthornes line and below other addons' lines, with Shift lines
-- of its own last.
ns = LoadWithProcessor()
tip = _G.GameTooltip
local function Show(link, id)
    if tip._scripts.OnTooltipCleared then tip._scripts.OnTooltipCleared(tip) end
    tip._lines = {}
    postCall(tip, { id = id, hyperlink = link })
    return tip._lines
end
local function Find(lines, text)
    for i, line in ipairs(lines) do if line == text then return i end end
    return nil
end
suite.check("the bottom lines have a hook of their own", ns.Tooltip.bottomInstalled == "post-call",
    ns.Tooltip.bottomInstalled)
suite.check("hooked after the block", #postCalls == 2, #postCalls)

-- Another Blackthornes addon's line in the last part of the block (Butler's
-- You Have:), and Equipment's own Best Enchant on a worn item.
ns.TooltipBlock:Provide("Butler:holders", "holders", 1, function()
    return { { "You Have:", "3" } }
end)
local lines = Show("item:2", 2)
local verdictAt, haveAt = Find(lines, "For Beast Mastery: Upgrade, +50%"), Find(lines, "You Have: 3")
suite.check("the verdict comes after every Blackthornes line", verdictAt and haveAt and verdictAt > haveAt,
    table.concat(lines, " | "))
local blanks = 0
for _, line in ipairs(lines) do if line == " " then blanks = blanks + 1 end end
suite.check("straight on from the block, no second blank row", verdictAt == haveAt + 1 and lines[1] == " "
    and blanks == 1, table.concat(lines, " | "))
suite.check("the verdict is the last line", verdictAt == #lines, #lines)

-- Another addon's line, from a hook it made as it loaded.
table.insert(postCalls, 2, function(shown) shown:AddLine("Other Addon: 12g") end)
local realRule, ruleAt = ns.TooltipBlock.PlaceRule, nil
ns.TooltipBlock.PlaceRule = function(shown, index, store)
    if store == ns.Tooltip.bottomRules then ruleAt = index end
    return realRule(shown, index, store)
end
lines = Show("item:2", 2)
ns.TooltipBlock.PlaceRule = realRule
local otherAt = Find(lines, "Other Addon: 12g")
verdictAt = Find(lines, "For Beast Mastery: Upgrade, +50%")
suite.check("below another addon's line", otherAt and verdictAt and verdictAt > otherAt,
    table.concat(lines, " | "))
suite.check("under a blank row of its own", lines[verdictAt - 1] == " ", lines[verdictAt - 1])
suite.check("with its gold line on that row", ruleAt == verdictAt - 1, ruleAt)
suite.check("and still the last line", verdictAt == #lines, #lines)

-- A second call for the same showing adds nothing.
local before = #tip._lines
postCall(tip, { id = 2, hyperlink = "item:2" })
local count = 0
for _, line in ipairs(tip._lines) do if line == "For Beast Mastery: Upgrade, +50%" then count = count + 1 end end
suite.check("the verdict goes on once a showing", count == 1, count)

-- Why It's Better rides with the verdict at the bottom; on Shift it goes
-- after it, and only while Shift is held.
ns.db.whyTooltip = nil
ns.Tooltip.ForgetLines()
lines = Show("item:2", 2)
verdictAt = Find(lines, "For Beast Mastery: Upgrade, +50%")
suite.check("why it's better sits under the verdict, at the bottom", verdictAt and #lines == verdictAt + 1
    and lines[#lines]:find("Agility", 1, true) ~= nil, table.concat(lines, " | "))
local savedShiftKey = _G.IsShiftKeyDown
_G.IsShiftKeyDown = function() return false end
ns.db.tooltipShift = { upgrade = true }
ns.Tooltip.ForgetLines()
lines = Show("item:2", 2)
suite.check("verdict on Shift: held back, the hint last", Find(lines, "For Beast Mastery: Upgrade, +50%") == nil
    and lines[#lines] == "Hold Shift for more.", table.concat(lines, " | "))
_G.IsShiftKeyDown = function() return true end
ns.Tooltip.ForgetLines()
lines = Show("item:2", 2)
suite.check("and with Shift held it goes after why it's better",
    lines[#lines] == "For Beast Mastery: Upgrade, +50%", table.concat(lines, " | "))
ns.db.tooltipShift = nil
_G.IsShiftKeyDown = savedShiftKey
ns.db.whyTooltip = false

-- A worn item: Best Enchant stays in the block, no bottom part.
ns.Tooltip.ForgetLines()
table.remove(postCalls, 2)
lines = Show("item:1", 1)
suite.check("a worn item keeps Best Enchant in the block", Find(lines, "You Have: 3") ~= nil
    and lines[2] ~= nil and lines[2]:find("Best Enchant: ", 1, true) ~= nil, table.concat(lines, " | "))

suite.done()
