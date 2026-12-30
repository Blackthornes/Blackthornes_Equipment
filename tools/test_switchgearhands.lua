-- Switch Gear, a weapon that changes hands, and a server that takes a moment.
--
-- A Fury warrior wears an axe and a hammer; the Protection set is the
-- hammer in the main hand and a shield. The hammer was worn, not in the
-- bags, so the swap put on the shield alone: the button then still read
-- "Put On Protection Gear, 1 piece will change", with the shield on.
--
-- The fake game here answers late, as the real one does: a piece is locked
-- until the server says it is on. What must hold:
--   1. The hammer counts, one press puts the whole set on, and the button
--      offers Fury at once. The way back puts both weapons back.
--   2. Many pieces go on together, not one every 0.4 seconds.
--   3. A piece the game refuses is tried again; one that never goes on
--      ends the swap, says so once, and keeps the way back.
--   4. The "this will bind" box holds the rest, and is not raised again.
--   5. Half a swap left by an older version still finds the way back.
--   6. My Gear shows the new gear and button before any new scan is in.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("switchgearhands")

local ARMOR, WEAPON = 4, 2
local function Str(n) return { ITEM_MOD_STRENGTH_SHORT = n } end
local function Sta(n) return { ITEM_MOD_STAMINA_SHORT = n } end
local function Piece(loc, stats) return { loc = loc, class = ARMOR, subclass = 3, stats = stats } end

local AXE, HAMMER, SHIELD = "item:1", "item:2", "item:3"
local ITEMS = {
    [AXE] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = 0, stats = Str(30) },
    [HAMMER] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = 4,
        stats = { ITEM_MOD_STRENGTH_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 30 } },
    [SHIELD] = { loc = "INVTYPE_SHIELD", class = ARMOR, subclass = 6, stats = Sta(20) },
}
local ARMOR_SLOTS = { [1] = "INVTYPE_HEAD", [3] = "INVTYPE_SHOULDER", [5] = "INVTYPE_CHEST",
    [6] = "INVTYPE_WAIST", [7] = "INVTYPE_LEGS", [8] = "INVTYPE_FEET", [9] = "INVTYPE_WRIST", [10] = "INVTYPE_HAND" }
for slot, loc in pairs(ARMOR_SLOTS) do
    ITEMS["item:" .. (100 + slot)] = Piece(loc, Str(20))
    ITEMS["item:" .. (200 + slot)] = Piece(loc, Sta(40))
end

local ns = env.Load()
_G.UnitClass = function() return "Warrior", "WARRIOR", 1 end
_G.UnitFactionGroup = function() return "Horde", "Horde" end
_G.UnitRace = function() return "Orc", "Orc", 2 end
_G.IsPlayerSpell = function() return true end
_G.CanDualWield = function() return true end
_G.InCombatLockdown = function() return false end

-- The clock and its timers.
local clock, timers = 100, {}
_G.GetTime = function() return clock end
_G.C_Timer = { After = function(wait, fn) timers[#timers + 1] = { at = clock + wait, fn = fn } end }
local function Run(seconds)
    local stop = clock + seconds
    while true do
        local first
        for index, timer in ipairs(timers) do
            if timer.at <= stop and (not first or timer.at < timers[first].at) then first = index end
        end
        if not first then break end
        local timer = table.remove(timers, first)
        clock = math.max(clock, timer.at)
        timer.fn()
    end
    clock = stop
end

env.InstallItems(ITEMS, {}, { [0] = {} }, 23)
local fire = _G.BlackthornesEquipmentEventFrame:GetScript("OnEvent")
local frame = _G.BlackthornesEquipmentEventFrame

-- The server: LAG seconds after the call, the piece and what was worn trade
-- places. Until then both are locked.
local LAG = 0.15
local lockedBag, lockedWorn, held, calls = {}, {}, nil, 0
local refuse, binds, boxes, stuck = {}, {}, 0, {}
local popup = false
_G.StaticPopup_Visible = function(name) return popup and name == "EQUIP_BIND" and "StaticPopup1" or nil end
local function Settle(done)
    _G.C_Timer.After(LAG, function()
        done()
        fire(frame, "PLAYER_EQUIPMENT_CHANGED", 16)
        fire(frame, "BAG_UPDATE_DELAYED")
    end)
end
_G.CursorHasItem = function() return held ~= nil end
_G.ClearCursor = function() held = nil end
_G.C_Container.GetContainerItemInfo = function(bag, slot)
    local link = env.bags[bag] and env.bags[bag][slot]
    return link and { hyperlink = link, isLocked = lockedBag[slot] == true, isBound = true, stackCount = 1 } or nil
end
_G.C_Container.PickupContainerItem = function(_, slot)
    if held or lockedBag[slot] or not env.bags[0][slot] then return end
    held = { bagSlot = slot, link = env.bags[0][slot] }
end
_G.IsInventoryItemLocked = function(slot) return lockedWorn[slot] == true end
local function PutOn(slot)
    local item = held
    calls = calls + 1
    if binds[item.link] and not item.yes then boxes, popup = boxes + 1, true return end
    if stuck[item.link] then return end
    held = nil
    if lockedWorn[slot] then return end
    if refuse[item.link] and refuse[item.link] > 0 then refuse[item.link] = refuse[item.link] - 1 return end
    lockedWorn[slot], lockedBag[item.bagSlot] = true, true
    Settle(function()
        env.bags[0][item.bagSlot] = env.worn[slot] or false
        env.worn[slot] = item.link
        lockedWorn[slot], lockedBag[item.bagSlot] = nil, nil
    end)
end
_G.EquipCursorItem = PutOn
_G.PickupInventoryItem = function(slot)
    if not held then
        if env.worn[slot] and not lockedWorn[slot] then held = { wornSlot = slot, link = env.worn[slot] } end
        return
    end
    local from = held.wornSlot
    held = nil
    Settle(function() env.worn[slot], env.worn[from] = env.worn[from], env.worn[slot] end)
end
_G.C_Item.EquipItemByName = function() calls = calls + 1 end

for _, module in ipairs(ns.moduleOrder) do if module.OnEnable then pcall(module.OnEnable, module) end end
local SwitchGear, OffSpec = ns.SwitchGear, ns.OffSpec
ns.Crafts.ITEMS, ns.RollData.ITEMS = {}, {}
local S = ns.Sources
S.ZONES, S.NPCS, S.QUESTS, S.DUNGEONS, S.BOSSES, S.FOREVER, S.ITEMS = {}, {}, {}, {}, {}, {}, {}

local function Dress(worn, bags)
    Run(60)
    env.worn, env.bags = worn, { [0] = bags }
    for slot = #bags + 1, 20 do bags[slot] = false end
    lockedBag, lockedWorn, held, calls, refuse, binds, boxes = {}, {}, nil, 0, {}, {}, 0
    stuck, popup = {}, false
    ns.db.autoEquip = false
    ns.charDB.spec, ns.charDB.offSpec, ns.charDB.swapBack = "fury", "prot", nil
    ns.charDB.wornOnce = {}
    for link in pairs(ITEMS) do ns.charDB.wornOnce[ns.Items.SteadyKey(link)] = true end
    OffSpec:Forget()
end
local function Hands() return tostring(env.worn[16]) .. "/" .. tostring(env.worn[17]) end
local function Say(state) return state and (state.on .. " go " .. tostring(state.go) .. " " .. #state.steps) or "none" end

-- 1.
Dress({ [16] = AXE, [17] = HAMMER }, { SHIELD })
local state = SwitchGear:State()
suite.check("the hammer moving to the main hand counts", state.on == "main" and #state.steps == 2, Say(state))
SwitchGear:Go()
Run(1)
suite.check("one press puts the hammer and shield on", Hands() == HAMMER .. "/" .. SHIELD, Hands())
state = SwitchGear:State()
suite.check("and the button offers Fury", state.on == "off" and state.go == "main", Say(state))
SwitchGear:Go()
Run(1)
suite.check("which puts both weapons back", Hands() == AXE .. "/" .. HAMMER, Hands())
state = SwitchGear:State()
suite.check("and the button offers Protection", state.on == "main" and state.go == "off", Say(state))

-- The two only trade hands.
Dress({ [16] = AXE, [17] = HAMMER }, {})
local steps = SwitchGear.Steps({ [16] = HAMMER, [17] = AXE })
suite.check("two weapons trading hands are two steps", #steps == 2, #steps)
SwitchGear.going, SwitchGear.queue = "off", steps
SwitchGear:Next()
Run(1)
suite.check("and trade", Hands() == HAMMER .. "/" .. AXE, Hands())
suite.check("a weapon wanted from a hand that keeps it is no step",
    #SwitchGear.Steps({ [16] = AXE, [17] = false }) == 0)

-- 2.
local function Whole()
    local worn, bags = { [16] = AXE, [17] = HAMMER }, { SHIELD }
    for slot in pairs(ARMOR_SLOTS) do
        worn[slot] = "item:" .. (100 + slot)
        bags[#bags + 1] = "item:" .. (200 + slot)
    end
    Dress(worn, bags)
end
Whole()
state = SwitchGear:State()
suite.check("ten pieces change", #state.steps == 10, #state.steps)
SwitchGear:Go()
local began = clock
while SwitchGear:Busy() and clock - began < 20 do Run(0.01) end
local took = clock - began
suite.check("ten pieces are on within a second", took < 1, took)
print(("   ten pieces took %.2f s"):format(took))
state = SwitchGear:State()
suite.check("all of them", state.on == "off" and #state.fill == 0, Say(state))

-- 3.
Dress({ [16] = AXE, [17] = HAMMER, [5] = "item:105" }, { SHIELD, "item:205" })
refuse["item:205"] = 2
SwitchGear:Go()
Run(4)
suite.check("a piece refused twice goes on", env.worn[5] == "item:205", tostring(env.worn[5]))
Dress({ [16] = AXE, [17] = HAMMER, [5] = "item:105" }, { SHIELD, "item:205" })
refuse["item:205"] = 1000
local chat = #env.chat
SwitchGear:Go()
Run(20)
suite.check("one that never goes on ends the swap", not SwitchGear:Busy())
suite.check("the rest is on", Hands() == HAMMER .. "/" .. SHIELD, Hands())
suite.check("said once", #env.chat == chat + 1, #env.chat - chat)
SwitchGear:State()
SwitchGear:Go("main")
Run(4)
suite.check("and the way back is whole", Hands() == AXE .. "/" .. HAMMER, Hands())

-- 4.
Dress({ [16] = AXE, [17] = HAMMER, [5] = "item:105" }, { SHIELD, "item:205" })
binds["item:205"] = true
SwitchGear:Go()
Run(3)
suite.check("the box is raised once", boxes == 1, boxes)
suite.check("the rest waits for the answer", Hands() == AXE .. "/" .. HAMMER, Hands())
held, popup = nil, false -- "Cancel"
Run(2)
suite.check("then goes on", Hands() == HAMMER .. "/" .. SHIELD, Hands())
suite.check("and the box stays away", boxes == 1 and not SwitchGear:Busy(), boxes)

-- The shield asks, and the player says yes at any moment.
for tenth = 0, 9 do
    Dress({ [16] = AXE, [17] = HAMMER }, { SHIELD })
    binds[SHIELD] = true
    SwitchGear:Go()
    Run(1 + tenth * 0.05)
    held.yes, popup = true, false
    PutOn(17)
    Run(3)
    suite.check("a bind box said yes to puts the whole set on", Hands() == HAMMER .. "/" .. SHIELD,
        tenth .. " " .. Hands())
end

-- Refused with the piece left on the cursor and no box: the rest goes on.
Dress({ [16] = AXE, [17] = HAMMER, [5] = "item:105" }, { SHIELD, "item:205" })
stuck["item:205"] = true
chat = #env.chat
SwitchGear:Go()
Run(6)
suite.check("a piece stuck on the cursor does not hold the swap", not SwitchGear:Busy()
    and Hands() == HAMMER .. "/" .. SHIELD and held == nil, Hands())
suite.check("and the player is told", #env.chat == chat + 1, #env.chat - chat)

-- A fight cuts the swap in half: the way back stays whole.
Whole()
local fight = false
_G.InCombatLockdown = function() return fight end
for slot in pairs(ARMOR_SLOTS) do if slot > 5 then refuse["item:" .. (200 + slot)] = 1 end end
SwitchGear:Go()
fight = true
Run(3)
suite.check("a fight holds the rest", SwitchGear.waiting == "off")
fight = false
SwitchGear:FightOver()
Run(3)
suite.check("which goes on after it", env.worn[10] == "item:210", tostring(env.worn[10]))
SwitchGear:Go("main")
Run(3)
local stray
for slot in pairs(ARMOR_SLOTS) do if env.worn[slot] ~= "item:" .. (100 + slot) then stray = slot end end
suite.check("and every piece comes back", stray == nil and Hands() == AXE .. "/" .. HAMMER, tostring(stray) .. Hands())

-- A fight starts with the box up.
Dress({ [16] = AXE, [17] = HAMMER }, { SHIELD })
binds[SHIELD] = true
SwitchGear:Go()
Run(0.2)
fight = true
Run(1)
suite.check("a fight puts the piece on the cursor back", held == nil and SwitchGear.waiting == "off")
popup, binds, fight = false, {}, false
SwitchGear:FightOver()
Run(2)
suite.check("and the set goes on after it", Hands() == HAMMER .. "/" .. SHIELD, Hands())

-- A level-up between the two swaps writes another level into every link.
local function AtLevel(link, level) return link .. "::::::::" .. level .. ":1491:::::::::" end
for _, level in ipairs({ 22, 23 }) do
    for _, link in ipairs({ AXE, HAMMER, SHIELD }) do ITEMS[AtLevel(link, level)] = ITEMS[link] end
end
Dress({ [16] = AtLevel(AXE, 22), [17] = AtLevel(HAMMER, 22) }, { AtLevel(SHIELD, 22) })
SwitchGear:Go()
Run(1)
suite.check("the set is on at 22", Hands() == AtLevel(HAMMER, 22) .. "/" .. AtLevel(SHIELD, 22), Hands())
local function Raise(link) return type(link) == "string" and link:gsub(":22:1491", ":23:1491") or link end
for slot, link in pairs(env.worn) do env.worn[slot] = Raise(link) end
for slot, link in pairs(env.bags[0]) do env.bags[0][slot] = Raise(link) end
OffSpec:Forget()
SwitchGear:Go()
Run(2)
suite.check("and both weapons come back at 23", Hands() == AtLevel(AXE, 23) .. "/" .. AtLevel(HAMMER, 23), Hands())

env.worn[11], env.worn[12], env.bags[0][5] = AtLevel("item:30", 23), nil, AtLevel("item:31", 23)
steps = SwitchGear.Steps({ [11] = AtLevel("item:30", 22), [12] = AtLevel("item:31", 22) })
suite.check("a ring worn since the last level stays on its finger", #steps == 1 and steps[1].slot == 12,
    #steps .. " " .. tostring(steps[1] and steps[1].slot))

-- 5.
Dress({ [16] = HAMMER, [17] = SHIELD }, { AXE })
ns.charDB.swapBack = { [16] = AXE }
state = SwitchGear:State()
suite.check("with half a note Protection counts as on", state.on == "off", Say(state))
SwitchGear:Go()
Run(2)
suite.check("both Fury weapons come back", Hands() == AXE .. "/" .. HAMMER, Hands())

-- 6.
Dress({ [16] = AXE, [17] = HAMMER }, { SHIELD })
ns.GearWindow:Open("gear")
local MyGear = ns.MyGear
MyGear:Refresh()
Run(5)
suite.check("My Gear offers Protection", MyGear.switchGo.label:GetText() == "Put On Protection Gear",
    MyGear.switchGo.label:GetText())
-- From here no scan ever comes in.
ns.Finder.ScanInBackground = function() end
ns.Finder.ScanOff = function() end
MyGear.switchGo:GetScript("OnClick")(MyGear.switchGo)
Run(0.7)
suite.check("then Fury, with no scan in", MyGear.switchGo:IsShown()
    and MyGear.switchGo.label:GetText() == "Put On Fury Gear", MyGear.switchGo.label:GetText())
suite.check("the slots show what is worn", MyGear.slotButtons[16].link == HAMMER
    and MyGear.slotButtons[17].link == SHIELD, tostring(MyGear.slotButtons[16].link))
-- The last piece lands in a fight: the button is back when it ends.
SwitchGear.waiting = "off"
SwitchGear:Changed()
suite.check("the button waits out a fight", not MyGear.switchGo:IsShown())
SwitchGear:FightOver()
suite.check("and is back after it", MyGear.switchGo:IsShown())
-- The same gear put back by hand.
env.worn[16], env.worn[17], env.bags[0][1], env.bags[0][2] = AXE, HAMMER, SHIELD, false
fire(frame, "PLAYER_EQUIPMENT_CHANGED", 16)
fire(frame, "BAG_UPDATE_DELAYED")
Run(0.3)
suite.check("gear changed by hand moves the button too",
    MyGear.switchGo.label:GetText() == "Put On Protection Gear", MyGear.switchGo.label:GetText())

suite.done()
