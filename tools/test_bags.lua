-- Your bags on My Gear (Logic/Bags.lua, UI/MyGearBags.lua, Data/Bags.lua).
--
-- What must hold:
--   1. The four bags are read with their size, the smallest ordinary one is
--      the one to replace, an empty slot counts as 0, and a quiver is no bag.
--   2. Bigger bags are listed by size, then the easiest: for the player's
--      level first, a higher level only when there is nothing else, and an
--      auction row only for what the last scan saw.
--   3. My Gear shows them on the figure, the list and the side, and they add
--      nothing to the upgrades counted.
--   4. Put It On never runs in a fight, and a refusal is told.
--   5. The switch turns all of it off, and every language has the words.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("bags")

local BAG = { loc = "INVTYPE_BAG", class = 1, subclass = 0, quality = 1, bind = 0 }
local QUIVER = { loc = "INVTYPE_BAG", class = 11, subclass = 2, quality = 1, bind = 0 }
local ITEMS = {}
for _, id in ipairs({ 1652, 3914, 4238, 4240, 4496, 4500, 5762, 5763, 5764, 9587, 10050, 10051, 14046, 14155 }) do
    ITEMS["item:" .. id] = BAG
end
ITEMS["item:7371"] = QUIVER

-- What each bag slot holds, by inventory slot (31 to 34 on this client).
local SIZES = { [4496] = 6, [5763] = 10, [5764] = 12, [14155] = 18, [1652] = 12, [7371] = 14, [4238] = 6,
    [10050] = 12, [3914] = 14 }
local level = 44

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER", 3 end
_G.UnitFactionGroup = function() return "Horde", "Horde" end
_G.UnitRace = function() return "Orc", "Orc", 2 end
env.InstallItems(ITEMS, {}, { [0] = {} }, level)
_G.UnitLevel = function() return level end
_G.C_Container.ContainerIDToInventoryID = function(bag) return 30 + bag end
_G.C_Container.GetContainerNumSlots = function(bag)
    if bag == 0 then return 16 end
    local link = env.worn[30 + bag]
    return link and SIZES[tonumber(link:match("%d+"))] or 0
end
local timers = {}
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end, NewTicker = function() return {} end }
local function Later()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
local Bags, MyGear = ns.Bags, ns.MyGear

local function Wear(...)
    for index = 1, 4 do
        local id = select(index, ...)
        env.worn[30 + index] = id and "item:" .. id or nil
    end
end
local function Carry(...)
    env.bags[0] = {}
    for index = 1, select("#", ...) do env.bags[0][index] = "item:" .. select(index, ...) end
end
--- Tradeskills with these on sale and these material prices, or none.
local function Sale(list, prices)
    _G.BlackthornesTS = list and { Prices = {
        OnSale = function() return list, 1000 end,
        GetValue = function(_, id) return prices and prices[id] or list[id] and list[id].price end,
        WatchScans = function() end,
    } } or nil
    ns.AuctionGear.list, ns.AuctionGear.ids, ns.AuctionGear.sig = nil, nil, nil
end
--- "14 auction 3914, 14 craft 10051".
local function Picks(state)
    local out = {}
    for _, pick in ipairs(state.picks) do
        out[#out + 1] = ("%d %s %d%s"):format(pick.size, pick.source.kind, pick.itemID,
            pick.needs and " at " .. pick.needs or "")
    end
    return table.concat(out, ", ")
end

--------------------------------------------------------------------------------
-- The data
--------------------------------------------------------------------------------

local Data = ns.BagData
suite.check("a bag has its slots and a level", Data.ITEMS[3914][1] == 14 and Data.ITEMS[3914][2] == 45)
suite.check("a quiver has no row", Data.ITEMS[7371] == nil and Data.ITEMS[2101] == nil)
suite.check("the game's test bags are left out", Data.ITEMS[23162] == nil and Data.ITEMS[277845] == nil
    and Data.ITEMS[253391] == nil)
for itemID, row in pairs(Data.CRAFTS) do
    suite.check("a crafted bag is a bag", Data.ITEMS[itemID] ~= nil, itemID)
    suite.check("no crafted bag is in the gear table the scans walk", ns.Crafts.ITEMS[itemID] == nil, itemID)
    suite.check("its trainers are known", not row.t or ns.Crafts.TRAINERS[row.t[2]] ~= nil, itemID)
    for _, recipe in ipairs(row.r or {}) do
        suite.check("its recipe is known", Data.RECIPES[recipe] ~= nil, recipe)
    end
    for index = 1, #row.m, 2 do
        suite.check("its materials have names", ns.Crafts.MATERIALS[row.m[index]] or Data.MATERIALS[row.m[index]],
            row.m[index])
    end
end
suite.check("a placeholder level goes by the recipe's skill", Data.ITEMS[239147][2] == 50 and Data.ITEMS[239148][2] == 58)
for itemID, quests in pairs(ns.Sources.BAGS) do
    suite.check("a quest's bag is a bag with a quest", Data.ITEMS[itemID] and ns.Sources.QUESTS[quests[1]], itemID)
end
suite.check("the quests that give a bag are noted", ns.Sources.BAGS[9587][1] == 2440 and ns.Sources.BAGS[11324][1] == 626)

--------------------------------------------------------------------------------
-- 1. What you carry
--------------------------------------------------------------------------------

Sale(nil)
Wear(4496, 5763, 5764, 5764)
Carry()
local state = Bags:Read()
suite.check("the smallest is found", state.smallest == 1 and state.size == 6)
suite.check("the backpack is counted", state.total == 56, state.total)

Wear(4496, 5764, 5764, 7371)
state = Bags:Read()
suite.check("a quiver is not counted", state.total == 46, state.total)
suite.check("nor compared", state.bags[4].special and state.smallest == 1)
Wear(5764, 7371, 7371, 7371)
suite.check("the one ordinary bag is the smallest beside quivers", Bags:Read().smallest == 1)
Wear(7371, 7371, 7371, 7371)
state = Bags:Read()
suite.check("nothing but quivers: nothing to compare", state.smallest == nil and #state.picks == 0 and not state.tone)

Wear(4238)
state = Bags:Read()
suite.check("an empty slot is the smallest", state.smallest == 2 and state.size == 0 and not state.link)
suite.check("and adds nothing", state.total == 22, state.total)

local slots = _G.C_Container.GetContainerNumSlots
_G.C_Container.GetContainerNumSlots = function() return 0 end
suite.check("bags the game can't read yet are no empty slots", Bags:Read() == nil)
_G.C_Container.GetContainerNumSlots = function() error("secret") end
suite.check("nor ones it won't tell", Bags:Read() == nil)
_G.C_Container.GetContainerNumSlots = slots

--------------------------------------------------------------------------------
-- 2. Bigger bags
--------------------------------------------------------------------------------

Wear(4496, 5763, 5764, 5764)
suite.check("no scan: the crafted one and the quest, no auction row",
    Picks(Bags:Read()) == "14 craft 10051, 14 quest 9587", Picks(Bags:Read()))

local MATS = { [4339] = 1000, [2604] = 50, [8343] = 600 }
Sale({ [3914] = { price = 7800 }, [10051] = { price = 9500 }, [4500] = { price = 90000 } }, MATS)
state = Bags:Read()
suite.check("the auction house first, then the crafted one, then the quest",
    Picks(state) == "14 auction 3914, 14 craft 10051, 14 quest 9587", Picks(state))
suite.check("the arrow is green", state.tone == "good")
suite.check("a bag that costs more than its materials says both", Bags.Where(state.picks[2].source):find("or", 1, true))
local quest = Bags.Where(state.picks[3].source)
suite.check("a quest's level is left out", not quest:find("level", 1, true), quest)
suite.check("a map spot's numbers stay on one line", quest:find(",\194\160", 1, true), quest)

Sale({ [10051] = { price = 3000 } }, MATS)
suite.check("a bag cheaper to buy than to make is an auction row",
    Picks(Bags:Read()) == "14 auction 10051, 14 quest 9587", Picks(Bags:Read()))

-- The filter My Gear shares with Find Upgrades.
state = Bags:Read(function(pick)
    local kept = {}
    for _, source in ipairs(pick.sources) do if source.kind ~= "auction" then kept[#kept + 1] = source end end
    return kept
end)
suite.check("a kind of place filtered out names no bag",
    Picks(state) == "14 craft 10051, 14 quest 9587", Picks(state))

-- In your bags.
Sale({ [3914] = { price = 7800 } })
Carry(10050, 10050, 4238)
state = Bags:Read()
suite.check("a bigger bag you carry is listed once, a smaller one never", #state.owned == 1
    and state.owned[1].itemID == 10050 and state.owned[1].size == 12)
suite.check("a bag to get must beat it too", Picks(state):find("^14") and not Picks(state):find("12 ", 1, true), Picks(state))
Carry(3914)
Sale(nil)
state = Bags:Read()
suite.check("nothing beats what is in the bags for this level", state.owned[1].itemID == 3914 and state.tone == "good")
Carry()

-- A higher level.
Wear(3914, 3914, 3914, 3914)
Sale({ [4500] = { price = 90000 } })
state = Bags:Read()
suite.check("a bag for a higher level when nothing else is bigger", Picks(state):find("16 auction 4500", 1, true), Picks(state))
Wear(5764, 5764, 1652, 1652)
Sale(nil)
level = 30
state = Bags:Read()
suite.check("bags that can be had leave out a quest to come", #state.picks > 0 and not Picks(state):find(" at ", 1, true),
    Picks(state))
suite.check("three of those at most", #state.picks <= Bags.LATER_ROWS)
suite.check("they can go on now", state.tone == "good")
state = Bags:Read(function(pick)
    local quests = {}
    for _, source in ipairs(pick.sources) do
        if source.kind == "quest" then quests[#quests + 1] = source end
    end
    return quests
end)
suite.check("with none of those the nearest quest to come says its level", Picks(state) == "14 quest 9587 at 44", Picks(state))
suite.check("and the arrow is the one for later", state.tone == "warn")
-- My Gear's own filter: Only What I Can Get Now leaves a quest to come out.
local crafted = ns.BagData.CRAFTS
ns.BagData.CRAFTS = {}
suite.check("My Gear's filter lets a quest to come through", Picks(Bags:Read(MyGear.Filter({}))) == "14 quest 9587 at 44")
ns.db.finderGetNow = true
state = Bags:Read(MyGear.Filter({}))
suite.check("Only What I Can Get Now does not", #state.picks == 0 and not state.tone, Picks(state))
ns.db.finderGetNow = nil
ns.BagData.CRAFTS = crafted
level = 44

-- A bag of which only one can be carried.
Wear(4496, 9587, 5764, 5764)
suite.check("a bag you already have one of, and can't have two, is left out",
    Picks(Bags:Read()):find("^14 craft 10051") and not Picks(Bags:Read()):find("9587", 1, true), Picks(Bags:Read()))

-- Low level, an empty slot.
Wear(4238)
level = 8
Sale({ [4238] = { price = 150 }, [5762] = { price = 400 }, [828] = { price = 900 } }, { [2996] = 30, [2321] = 40, [2604] = 50 })
state = Bags:Read()
suite.check("sorted by size, the dearer of two alike left out",
    Picks(state):find("^8 craft 5762, 6 craft 4238, 6 quest") and not Picks(state):find("828", 1, true), Picks(state))
suite.check("six rows at most", #state.picks <= Bags.ROWS)
level = 44

Wear(14155, 14155, 14155, 14155)
Sale(nil)
state = Bags:Read()
suite.check("the biggest bags: only far off ones", not state.tone or state.tone == "warn" or #state.picks > 0)

-- Someone who makes it.
ns.Crafting.professions, ns.Crafting.stale = { [197] = 200 }, false
ns.Crafting.known = { [12079] = { mine = true, alts = {} } }
Wear(4496, 5763, 5764, 5764)
Sale({ [3914] = { price = 7800 }, [10051] = { price = 100 } }, MATS)
suite.check("one you can make comes first", Picks(Bags:Read()):find("^14 craft 10051"), Picks(Bags:Read()))
ns.Crafting.professions, ns.Crafting.known = {}, {}

--------------------------------------------------------------------------------
-- 3. My Gear
--------------------------------------------------------------------------------

Sale({ [3914] = { price = 7800 }, [10051] = { price = 9500 } }, MATS)
Carry(10050)
ns.UI:Show()
Later() Later() Later()
MyGear:Present(ns.Finder.latest)
local row = MyGear.bagRow
suite.check("the row shows under the figure", row and row:IsShown())
suite.check("with the total", row.total:GetText() == "56 slots", row.total:GetText())
suite.check("each size", row.icons[1].size:GetText() == 6 or row.icons[1].size:GetText() == "6")
suite.check("and the arrow on the smallest alone", row.icons[1].mark:IsShown() and not row.icons[2].mark:IsShown())
suite.check("bags are no upgrade", MyGear.state.upgrades == 0 and MyGear.state.next == nil, MyGear.state.upgrades)
suite.check("nor picked by themselves", MyGear.slot ~= "bags")

local function Rows()
    local out = {}
    for _, line in ipairs(MyGear.rows) do
        if line:IsShown() then
            if rawget(line, "heading") == true then
                out[#out + 1] = line.headingLabel:GetText()
            elseif rawget(line, "bag") then
                local put = rawget(line, "putOn")
                out[#out + 1] = line.gain:GetText() .. (put and put:IsShown() and " Put It On" or "")
            end
        end
    end
    return table.concat(out, ", ")
end
row:GetScript("OnClick")(row)
suite.check("a click picks the bags", MyGear.slot == "bags" and row.background:IsShown())
suite.check("the head names the smallest", MyGear.headLabel:GetText():find("Your Smallest Bag", 1, true)
    and MyGear.headLabel:GetText():find("6 slots", 1, true), MyGear.headLabel:GetText())
suite.check("then the bags to put on and to get",
    Rows() == "In Your Bags, 12 slots Put It On, To Go and Get, 14 slots, 14 slots, 14 slots", Rows())
suite.check("no See All: Find Upgrades has no bags", not MyGear.seeAll:IsShown())

-- No click on a bag makes an upgrade quest.
local followed = false
local realFollow = ns.FinderUI.Follow
ns.FinderUI.Follow = function() followed = true end
for _, line in ipairs(MyGear.rows) do
    if rawget(line, "bag") then
        line:GetScript("OnClick")(line, "LeftButton")
        line:GetScript("OnClick")(line, "RightButton")
        line:GetScript("OnEnter")(line)
        line:GetScript("OnLeave")(line)
    end
end
ns.FinderUI.Follow = realFollow
suite.check("a click on a bag follows nothing", not followed)

MyGear:PickSlot(1)
suite.check("a slot picked puts the head back", MyGear.slot == 1 and MyGear.headLabel:GetText():find("You Wear", 1, true)
    and Rows() == "")
suite.check("and the row's light goes", not row.background:IsShown())

-- The game says a hovered bag's name came in on every draw of its tooltip.
local soon = 0
local realSoon = MyGear.BagsSoon
MyGear.BagsSoon = function() soon = soon + 1 end
for _ = 1, 10 do MyGear:OnBagName(3914) end
suite.check("a name waited for draws once", soon == 1, soon)
MyGear:PickSlot("bags")
for _ = 1, 10 do MyGear:OnBagName(3914) end
suite.check("and never again", soon == 1, soon)
for _ = 1, 10 do MyGear:OnBagName(4500) end
suite.check("one nobody waits for draws nothing", soon == 1, soon)
MyGear.BagsSoon = realSoon
MyGear:PickSlot(1)

-- A bag comes: looked at again, with no gear judged.
MyGear:PickSlot("bags")
local judged, realJudge = 0, ns.Compare.Judge
ns.Compare.Judge = function(...) judged = judged + 1 return realJudge(...) end
MyGear:LookAtBags()
timers = {}
MyGear.bagsPending = false
MyGear:LookAtBags()
suite.check("nothing moved: nothing drawn again", #timers == 0)
Wear(5764, 5763, 5764, 5764)
MyGear:LookAtBags()
MyGear:LookAtBags()
suite.check("a bag put on is drawn once", #timers == 1, #timers)
Later()
suite.check("with the new total", row.total:GetText() == "62 slots" and row.icons[2].mark:IsShown(), row.total:GetText())
suite.check("and no gear judged", judged == 0, judged)
ns.Compare.Judge = realJudge

-- An empty slot, and nothing bigger.
Wear(4496)
Carry()
MyGear:BagsChanged()
suite.check("an empty slot says so", MyGear.headName:GetText() == "Empty Bag Slot" and MyGear.headLabel:GetText() == ""
    and MyGear.headWell:IsShown())
local realPicks = Bags.Picks
Bags.Picks = function() return {} end
Wear(14155, 14155, 14155, 14155)
MyGear:BagsChanged()
suite.check("nothing bigger says so", MyGear.empty:IsShown()
    and MyGear.empty:GetText() == "Nothing you can get now beats your bags." and not row.icons[1].mark:IsShown())
suite.check("the well is for an empty slot only", not MyGear.headWell:IsShown())
Bags.Picks = realPicks

-- The list.
Wear(4496, 5763, 5764, 5764)
Carry(10050)
MyGear:SetView("list")
MyGear:BagsChanged()
local line = MyGear.bagLine
suite.check("the list's last line is the bags", line:IsShown() and line.slotLabel:GetText() == "Bags")
suite.check("with whole sizes", line.gains.bags:GetText() == "12 slots" and line.gains.get:GetText() == "14 slots")
suite.check("sorting leaves it last", (function()
    MyGear:SortBy("best")
    local _, _, _, _, y = line:GetPoint(1)
    for _, other in ipairs(MyGear.listRows) do
        local _, _, _, _, at = other:GetPoint(1)
        if other:IsShown() and type(at) == "number" and type(y) == "number" and at < y then return false end
    end
    return true
end)())
line:GetScript("OnClick")(line)
suite.check("a click on it picks the bags", MyGear.slot == "bags")

-- The bags' line never costs the backup set its room under the list.
local GetHeight = MyGear.left.GetHeight
ns.db.backupWeapons = true
local function LineTall(room)
    MyGear.left.GetHeight = function() return room end
    MyGear:BagsChanged()
    return line:GetHeight(), MyGear:StripOver()
end
local whole = MyGear:StripTop() + 54
suite.check("lines keep their height with room to spare", LineTall(whole) == 24)
local tall, over = LineTall(whole - 10)
suite.check("they close up a little when it is short", tall == 23 and over == 0, tall .. " " .. over)
suite.check("but not past reading", LineTall(whole - 100) == 24)
MyGear.left.GetHeight = GetHeight
ns.db.backupWeapons = false
MyGear:BagsChanged()
MyGear:SetView("figure")

-- What changes while the road shows is there on the way back.
MyGear:SetView("road")
Wear(5764, 5764, 5764, 5764)
MyGear:LookAtBags()
Later()
MyGear:SetView("figure")
suite.check("bags put on during the road show after it", row.total:GetText() == "64 slots", row.total:GetText())
MyGear:SetView("road")
Bags:SetOn(false)
MyGear:BagsChanged()
MyGear:SetView("figure")
suite.check("the switch turned off there too", not row:IsShown() and MyGear.slot ~= "bags")
Bags:SetOn(true)
Wear(4496, 5763, 5764, 5764)
MyGear:BagsChanged()
MyGear:PickSlot("bags")

-- Closer slots only with a backup set and the character or Switch Gear's row.
suite.check("the slots keep their height", MyGear:SlotHeight() == 50)
ns.db.backupWeapons = true
suite.check("a backup set alone moves nothing", MyGear:SlotHeight() == 50)
local SwitchRoom = MyGear.SwitchRoom
MyGear.SwitchRoom = function() return 34 end
suite.check("nor Switch Gear's row its room", MyGear:SlotHeight() == 46)
MyGear.SwitchRoom = SwitchRoom
ns.db.showMyCharacter = true
MyGear:CharacterChanged()
suite.check("with the character too they close up", MyGear:SlotHeight() == 46 and MyGear.slotButtons[1]:GetHeight() == 46)
suite.check("and the character is as much shorter", MyGear.model:GetHeight() == 234 - 4 * 7, MyGear.model:GetHeight())
ns.db.backupWeapons = false
MyGear:Redraw()
suite.check("the backup set off puts them back", MyGear.slotButtons[1]:GetHeight() == 50 and MyGear.model:GetHeight() == 234)
ns.db.showMyCharacter = false
MyGear:CharacterChanged()

--------------------------------------------------------------------------------
-- 4. Put It On
--------------------------------------------------------------------------------

local cursor, equipped
_G.CursorHasItem = function() return cursor ~= nil end
_G.ClearCursor = function() cursor = nil end
_G.C_Container.PickupContainerItem = function(bag, slot) cursor = env.bags[bag][slot] end
local refuse = false
_G.EquipCursorItem = function(slot)
    equipped = slot
    if refuse then return end
    env.worn[slot], cursor = cursor, nil
end
timers = {}
_G.InCombatLockdown = function() return true end
suite.check("never in a fight", Bags:PutOn("item:10050") == false and equipped == nil)
_G.InCombatLockdown = function() return false end
suite.check("not one that left the bags", Bags:PutOn("item:3914") == false and equipped == nil)

MyGear:PickSlot("bags")
for _, shown in ipairs(MyGear.rows) do
    local put = rawget(shown, "bag") and shown:IsShown() and rawget(shown, "putOn")
    if put and put:IsShown() then env.Click(put) end
end
suite.check("the button puts it in the smallest one's place", equipped == 31 and env.worn[31] == "item:10050", equipped)
local said = #env.chat
Later()
suite.check("and says nothing when it went on", #env.chat == said, env.ChatText())

Wear(4496, 5763, 5764, 5764)
refuse = true
Bags:PutOn("item:10050")
Later()
suite.check("a bag the game won't put on is told", env.ChatText():find("Couldn't put it on. Try it from your bags.", 1, true))
suite.check("and is not left on the cursor", cursor == nil)
said = #env.chat
_G.StaticPopup_Visible = function(name) return name == "EQUIP_BIND" and "StaticPopup1" or nil end
Bags:PutOn("item:10050")
Later()
suite.check("the game's question about binding is left to the player", cursor ~= nil and #env.chat == said)
_G.StaticPopup_Visible, refuse, cursor = nil, false, nil
Wear(4238)
Bags:PutOn("item:10050")
suite.check("an empty bag slot is filled first", equipped == 32, equipped)
Wear(4496, 4238, 5764, 5764)
Carry()
env.bags[1] = { "item:10050" }
Bags:PutOn("item:10050")
suite.check("a bag never goes in the place of the one it lies in", equipped == 32, equipped)
env.bags[1] = nil

--------------------------------------------------------------------------------
-- 5. The switch and the words
--------------------------------------------------------------------------------

Wear(4496, 5763, 5764, 5764)
MyGear:BagsChanged()
MyGear:PickSlot("bags")
suite.check("on to start", ns.DEFAULTS.showMyBags == true and row:IsShown())
local box = env.SettingsControl(ns, "equipment", "gear", "Show My Bags:")
ns.UI:Show()
MyGear:BagsChanged()
box:SetChecked(true)
box:GetScript("OnClick")(box)
MyGear:BagsChanged()
suite.check("the switch saves it", ns.db.showMyBags == false)
suite.check("off: no row, and a slot is picked instead", not row:IsShown() and MyGear.slot ~= "bags" and MyGear.state.bags == nil)
MyGear:SetView("list")
suite.check("no line either", not MyGear.bagLine:IsShown())
MyGear:SetView("figure")

for _, locale in ipairs({ "deDE", "frFR", "esES", "ruRU", "zhCN" }) do
    local other = env.Load(locale)
    for _, key in ipairs({ "Bags", "%d slots", "Your Smallest Bag", "Empty Bag Slot", "Show My Bags:",
        "Nothing you can get now beats your bags.", "My Gear shows your bags and where to get bigger ones.",
        "Your backpack is counted too." }) do
        suite.check(locale .. " has its own words", other.L[key] ~= key, key)
    end
    suite.check(locale .. " keeps the number", other.MyGear.SlotsText(14):find("14", 1, true))
end

suite.done()
