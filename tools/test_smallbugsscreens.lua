-- Smaller faults on the screens, found by the code review of 2026-12-24.
--
-- 1. The step box stayed up when the quest arrow was turned off.
-- 2. One hover read the worn gear from the game many times over.
-- 3. The quest arrow's chat line told of clicks it no longer has.
-- 4. Find Upgrades sorted by OFF fell into slot order once OFF was gone.
-- 5. The sheet had five buttons for six things to do.
-- 6. The sheet's slot lists offered auctions the player can't pay for.
-- 7. A map marker looked for the player far too seldom.
-- 8. A second copy of a worn ring got no arrow on a vendor or in loot.
-- 9. The slot lists kept ignored gear, and hid the level a piece waits on.
-- 10. Show on Map from a tracked upgrade's menu lost the item's icon.
-- 11. A typed weight went to the spec picked after it.
-- 12. Settings had a See-Through row for a panel that is gone.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("smallbugsscreens")

local ARMOR, PLATE = 4, 4
local function Tank(n) return { ITEM_MOD_STAMINA_SHORT = n, ITEM_MOD_STRENGTH_SHORT = math.floor(n / 4) } end
local function Ret(n) return { ITEM_MOD_STRENGTH_SHORT = n } end
local function Piece(loc, stats) return { loc = loc, class = ARMOR, subclass = PLATE, stats = stats, bind = 0 } end

local ITEMS = {
    ["item:1"] = Piece("INVTYPE_HEAD", Ret(10)),
    ["item:2"] = Piece("INVTYPE_CHEST", Ret(10)),
    ["item:3"] = Piece("INVTYPE_FEET", Ret(10)),
    ["item:4"] = { loc = "INVTYPE_FINGER", class = ARMOR, subclass = 0, stats = Ret(9), bind = 0 },
    ["item:5"] = { loc = "INVTYPE_FINGER", class = ARMOR, subclass = 0, stats = Ret(2), bind = 0 },
    -- On offer: small, big and middling, in slot order.
    ["item:11"] = Piece("INVTYPE_HEAD", Ret(12)),
    ["item:12"] = Piece("INVTYPE_CHEST", Ret(30)),
    ["item:13"] = Piece("INVTYPE_FEET", Ret(20)),
    ["item:14"] = Piece("INVTYPE_CHEST", Ret(20)),
}

local ns = env.Load()
_G.UnitClass = function() return "Paladin", "PALADIN", 2 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
_G.InCombatLockdown = function() return false end
env.InstallItems(ITEMS, { [1] = "item:1", [5] = "item:2", [8] = "item:3", [11] = "item:4", [12] = "item:5" },
    { [0] = {} }, 40)

local S = ns.Sources
ns.Crafts.ITEMS = {}
ns.RollData.ITEMS = {}
S.ZONES = { [12] = "Elwynn Forest" }
S.NPCS = { [1] = { "Corina Steele", 12, 41.5, 65.9, "A" } }
S.QUESTS, S.DUNGEONS, S.BOSSES, S.FOREVER = {}, {}, {}, {}
S.ITEMS = {}
for _, id in ipairs({ 11, 12, 13, 14 }) do S.ITEMS[id] = { 30, 30, 0, 0, 100, v = { 1, 0 } } end
for _, module in ipairs(ns.moduleOrder) do if module.OnEnable then module:OnEnable() end end
ns.charDB.spec, ns.charDB.offSpec = "ret", "prot"
ns.OffSpec:Forget()
ns.Finder:Scan()

--------------------------------------------------------------------------------
-- 1 and 3. The quest arrow
--------------------------------------------------------------------------------

local ArrowUI, realOn = ns.QuestArrowUI, ns.QuestArrow.IsOn
local hides, realHide = 0, ns.TravelCard.Hide
ns.TravelCard.Hide = function(self) hides = hides + 1 return realHide(self) end
ns.QuestArrow.IsOn = function() return false end
ArrowUI:Refresh()
suite.check("turning the arrow off puts its step box away", hides > 0, hides)
ns.TravelCard.Hide = realHide

ns.QuestArrow.IsOn = function() return true end
local realQuest = ns.QuestArrow.Quest
ns.QuestArrow.Quest = function() return { itemID = 11 } end
local before = #env.chat
ns.HandleSlash("arrow")
local said = table.concat(env.chat, "\n", before + 1)
suite.check("/beq arrow says it is on", said:find("quest arrow on.", 1, true) ~= nil, said)
suite.check("and tells of no clicks", not said:lower():find("click", 1, true), said)
ns.QuestArrow.IsOn, ns.QuestArrow.Quest = realOn, realQuest

--------------------------------------------------------------------------------
-- 2. One hover
--------------------------------------------------------------------------------

do
    local real, reads = _G.GetInventoryItemLink, {}
    local most = 0
    _G.GetInventoryItemLink = function(unit, slot)
        reads[slot] = (reads[slot] or 0) + 1
        most = math.max(most, reads[slot])
        return real(unit, slot)
    end
    local tip = _G.GameTooltip
    tip.GetItem = function() return "x", "item:12" end
    tip._shown, tip._lines = true, { "item:12" }
    ns.Tooltip.ForgetLines()
    ns.TooltipBlock.OnItem(tip, { id = 12, hyperlink = "item:12" })
    suite.check("the hover asked for the worn gear", most > 0, most)
    suite.check("the block reads a worn slot once", most <= 1, most)
    reads, most = {}, 0
    ns.Tooltip.ForgetLines()
    ns.Tooltip.OnBottom(tip, { id = 12, hyperlink = "item:12" })
    suite.check("and so do the better or worse lines", most <= 1, most)
    suite.check("nothing is kept once the hover is drawn", not ns.Items.Sharing())
    _G.GetInventoryItemLink = real
end

--------------------------------------------------------------------------------
-- 4 and 5. Find Upgrades
--------------------------------------------------------------------------------

local Gear, Find = ns.GearWindow, ns.FindUpgrades
ns.UI:Show()
Gear:ShowTab("find")
Find.sheetHold:SetHeight(590)
Find:Refresh()
local function Head(key)
    for _, head in ipairs(Find.heads) do if head.key == key then return head end end
end
local function Order()
    local out = {}
    for _, line in ipairs(Find.shown or {}) do out[#out + 1] = line.pick.itemID end
    return table.concat(out, " ")
end
local best = Order()
suite.check("the biggest gain leads", best:find("^12 ") ~= nil, best)
Find:SortBy("off")
suite.check("OFF is lit when it is sorted by", Head("off").arrow:IsShown())
for _, step in ipairs({
    { "Show on the Main Spec", function() Find:SetShow("main") end },
    { "Off Spec on None", function()
        Find:SetShow("both")
        ns.HandleSlash("spec off none")
        Find:Refresh()
    end },
}) do
    step[2]()
    suite.check(step[1] .. ": the biggest gain leads again", Order() == best, Order())
    suite.check(step[1] .. ": and the gain heading is lit", Head("gain").arrow:IsShown())
end
Find:SortBy("gain")
local turned = Order()
suite.check("one click on it turns the list round", turned:find(" 12$") ~= nil, turned)
Find:SortBy("gain")
suite.check("and one more turns it back", Order() == best, Order())

local actions = {}
for index, name in ipairs({ "Quest", "Search", "Track", "Map", "Queue", "Ignore" }) do
    actions[index] = { key = name:lower(), text = name, primary = index == 1, run = function() end }
end
local realActions = Find.Actions
Find.Actions = function() return actions end
Find:PaintSheet()
local named = {}
for _, button in ipairs(Find.sheetButtons) do
    if button:IsShown() then named[#named + 1] = button.label:GetText() end
end
suite.check("all six things to do have a button", #named == 6 and named[6] == "Ignore", table.concat(named, " "))
Find.Actions = realActions

--------------------------------------------------------------------------------
-- 6 and 9. The slot lists
--------------------------------------------------------------------------------

do
    local Auction = ns.AuctionGear
    local real = Auction.Affords
    Auction.Affords = function(_, source) return source.price <= 100 end
    local pass = ns.FinderUI:SourceFilter(ns.Finder.latest)
    local function Left(price) return #pass({ sources = { { kind = "auction", price = price } } }) end
    suite.check("an auction you can pay for stays", Left(50) == 1, Left(50))
    suite.check("one you can't is left out", Left(500) == 0, Left(500))
    Auction.Affords = real
end

local Slots = ns.SlotUpgrades
local function Picks()
    local picks, hidden = Slots:PicksFor(5)
    local out = {}
    for _, pick in ipairs(picks) do out[#out + 1] = pick.itemID end
    return table.concat(out, " "), hidden
end
ns.Finder:Scan()
suite.check("the chest slot lists both", Picks() == "12 14", Picks())
ns.UpgradeQuest:Skipped()[12] = true
local left, hidden = Picks()
suite.check("an ignored one is left out", left == "14", left)
suite.check("and not counted as hidden by the filters", hidden == 0, hidden)
ns.UpgradeQuest:Skipped()[12] = nil

local tip = env.Stub({ _lines = {},
    AddLine = function(self, text) self._lines[#self._lines + 1] = text end,
    AddDoubleLine = function(self, a, b) self._lines[#self._lines + 1] = a .. " " .. b end,
    NumLines = function(self) return #self._lines end })
local later = { itemID = 12, link = "item:12", at = 42, sources = {}, result = { percent = 20 } }
suite.check("gear for a later level is amber", Slots.GainKey(later) == "warn", Slots.GainKey(later))
Slots:AddLines(tip, 5, { later }, 0)
suite.check("with the level beside it", table.concat(tip._lines, "\n"):find("You can wear it from level 42", 1, true) ~= nil,
    table.concat(tip._lines, " | "))
later.at = nil
suite.check("gear you can wear now is green", Slots.GainKey(later) == "good", Slots.GainKey(later))

--------------------------------------------------------------------------------
-- 7. The map marker
--------------------------------------------------------------------------------

do
    local Pins = ns.MapPins
    local reached, draw, spot = Pins.Reached, Pins.Draw, Pins.spotlight
    local looks = 0
    Pins.Reached = function() looks = looks + 1 return false end
    Pins.Draw = function() end
    Pins.spotlight, Pins.since, Pins.arriveSince = { place = {} }, 0, 0
    for _ = 1, 60 * 5 do Pins:Step(1 / 60) end
    suite.check("the marker looks for you about once a second", looks >= 4 and looks <= 5, looks)
    Pins.Reached, Pins.Draw, Pins.spotlight = reached, draw, spot
end

--------------------------------------------------------------------------------
-- 8. Vendors and loot
--------------------------------------------------------------------------------

_G.MerchantFrame = env.Stub({ page = 1, selectedTab = 1 })
_G.MERCHANT_ITEMS_PER_PAGE = 10
_G.GetMerchantItemLink = function(i) return i == 1 and "item:4" or i == 2 and "item:5" or nil end
_G.MerchantItem1ItemButton, _G.MerchantItem2ItemButton = env.Stub(), env.Stub()
ns.MoreMarks:RefreshMerchant()
local function Marked(button)
    local arrow = ns.BagIcons:ExistingArrow(button)
    return arrow ~= nil and arrow:IsShown()
end
suite.check("a second copy of the better ring is marked on a vendor", Marked(_G.MerchantItem1ItemButton))
suite.check("one of the weaker ring is not", not Marked(_G.MerchantItem2ItemButton))
_G.LootButton1 = env.Stub({ slot = 1 })
_G.GetLootSlotLink = function(slot) return slot == 1 and "item:4" or nil end
ns.MoreMarks:RefreshLoot()
suite.check("and in the loot window", Marked(_G.LootButton1))
-- The hover on the same button is judged the same way, so it says why.
local function Hovered(name)
    local owner = env.Stub({ GetName = function() return name end })
    return ns.Tooltip:Carried(env.Stub({ GetOwner = function() return owner end }))
end
suite.check("a vendor's button is hovered as a copy not worn", Hovered("MerchantItem1ItemButton"))
suite.check("a loot button too", Hovered("LootButton1"))
suite.check("a bag slot as ever", Hovered("ContainerFrame1Item2") == true)
suite.check("a slot on the character sheet is not", not Hovered("CharacterFinger0Slot"))
do
    local real = ns.BackupWeapons.InSet
    ns.BackupWeapons.InSet = function() return true end
    local function Kept(name) return ns.Tooltip.KeptLine("item:4", Hovered(name), { verdict = "worse" }) ~= nil end
    suite.check("a piece in the bags can be kept for the backup set", Kept("ContainerFrame1Item2"))
    suite.check("one on a vendor or in loot is not yours to keep",
        not Kept("MerchantItem1ItemButton") and not Kept("LootButton1"))
    ns.BackupWeapons.InSet = real
end

--------------------------------------------------------------------------------
-- 10. A tracked upgrade's menu
--------------------------------------------------------------------------------

do
    local open, show = ns.RowMenu.Open, ns.Waypoints.Show
    local lines, icon
    local realIcon = ns.Theme.ItemIcon
    ns.Theme.ItemIcon = function(link) return "icon of " .. link end
    ns.RowMenu.Open = function(_, given) lines = given end
    ns.Waypoints.Show = function(_, _, _, given) icon = given return true end
    ns.SmallPanel:HuntMenu({ itemID = 12, link = "item:12",
        place = { zone = "Elwynn Forest", x = 41, y = 65, name = "Corina Steele" } })
    lines[1].run()
    suite.check("Show on Map carries the item's icon", icon == "icon of item:12", tostring(icon))
    ns.Theme.ItemIcon = realIcon
    ns.RowMenu.Open, ns.Waypoints.Show = open, show
end

--------------------------------------------------------------------------------
-- 11. Typed weights
--------------------------------------------------------------------------------

ns.HandleSlash("weights")
local Page, Weights = ns.OnePages.weights, ns.Weights
local function Row(key)
    for _, row in ipairs(Page.rows) do if row.entry.key == key and row:IsShown() then return row end end
end
local function Type(text)
    local box = Row("stamina").box
    box:GetScript("OnEditFocusGained")(box)
    box:SetText(text)
    return box
end
-- The game runs a box's OnEditFocusLost when its focus is cleared.
local function Loses(box)
    box.ClearFocus = function(self) self:GetScript("OnEditFocusLost")(self) end
end
local function Stamina(spec) return Weights:Get("PALADIN", spec).stamina end
Page:PickSpec("ret")
local protWas = Stamina("prot")
Loses(Type("7"))
Page:PickSpec("prot")
suite.check("a typed weight stays with the spec it was typed for", Stamina("ret") == 7, Stamina("ret"))
suite.check("and leaves the one picked next alone", Stamina("prot") == protWas, Stamina("prot"))
suite.check("whose box shows its own weight", tonumber(Row("stamina").box:GetText()) == protWas,
    Row("stamina").box:GetText())
Type("not a number")
Page:PickSpec("ret")
suite.check("words are dropped", Stamina("prot") == protWas and Row("stamina").box:GetText() == "7",
    Row("stamina").box:GetText())
Type("8")
Page:PickClass("HUNTER")
suite.check("picking a class keeps it too", Stamina("ret") == 8, Stamina("ret"))
Page:PickClass("PALADIN")
Page:PickSpec("ret")
Type("9")
ns.charDB.spec = "prot"
Page:Refresh()
suite.check("and so does a new Main Spec", Page.spec == "prot" and Stamina("ret") == 9 and Stamina("prot") == protWas,
    tostring(Page.spec) .. " " .. Stamina("ret") .. " " .. Stamina("prot"))

--------------------------------------------------------------------------------
-- 12. See-Through
--------------------------------------------------------------------------------

local panels = env.SettingsRows(ns, "equipment", "panels")
suite.check("See-Through has the quest panel", panels["Upgrade Quest:"] ~= nil)
suite.check("and no panel that is gone", panels["Upgrade Hunts:"] == nil)

suite.done()
