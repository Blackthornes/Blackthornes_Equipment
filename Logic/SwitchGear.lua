-- Blackthornes Equipment -- Logic/SwitchGear.lua
-- Switch Gear (the owner said build it from the mockup, 2026-11-26): one
-- button puts the Off Spec's gear on, and the same button puts the Main
-- Spec's gear back.
--
-- Nothing is saved or set up by the player, and works without the game's own
-- gear sets (BT Gear Sets, Logic/GearSets.lua, only help tell which spec's
-- gear is on). The Off Spec's pieces are the outfit
-- Logic/OffSpec.lua already works out: the best piece the character owns
-- for the Off Spec in each slot, worn, in the bags or in the bank. Only
-- carried pieces are put on: a slot whose best piece is banked stays as it is. On the way there,
-- what was worn in each slot that changes is noted per character in
-- `charDB.swapBack` ({ [slot] = link }, never rename it), so the way back
-- puts those very pieces on again. Without a note (the Off Spec gear was
-- put on by hand) the way back is the Main Spec's own outfit
-- (OffSpec:MainOutfit).
--
-- Which gear is on is worked out, not saved: the Off Spec's when no piece
-- of its outfit waits in the bags and the way back has something to do.
-- A Main Spec piece this character has never worn is no way back: it is a
-- new upgrade waiting in the bags (bug pass, 2026-12-01). Every piece
-- seen worn is kept per character in `charDB.wornOnce` ({ [key] = true }
-- by Items.SteadyKey: the link without the level the game writes into
-- it; never rename it); the first time, what is carried and both outfits
-- count too, so gear owned before the list began is known.
--
-- Pieces go on together through Wear.Equip (picked up and put on from the
-- cursor, like a drag), out of combat only; the two hands take turns. One
-- the game did not take is tried again, a few times. In a fight nothing is
-- tried: the swap waits for the fight's end (PLAYER_REGEN_ENABLED), as Put
-- Them On does.
-- Only the carried bags are used, never the bank. A slot is never left
-- empty: a piece is only ever swapped for another.
--
-- The dungeon door card ("Ask at Dungeon Doors:", `swapAtDoors`, account
-- wide, off unless ticked; never rename it): standing at a dungeon's door
-- (Logic/DungeonDoors.lua notes the spot every few seconds) while the Main
-- Spec's gear is on, a banner offers Put It On and Not Now.

local _, ns = ...
local L = ns.L

local SwitchGear = ns.NewModule("SwitchGear")

local Items = ns.Items

-- Seconds the game gets to put a piece on before it is tried again.
SwitchGear.SETTLE = 0.4
-- How often a piece is tried before the swap goes on without it.
SwitchGear.TRIES = 6
-- Seconds the rest waits for an answer to the game's "this will bind" box.
SwitchGear.BOX_WAIT = 30
-- How near a door counts as at it, on the zone map (0 to 100).
SwitchGear.DOOR_NEAR = 3
-- After Not Now, the same door asks again only after this many seconds.
SwitchGear.QUIET = 600

local PAIRS = { [11] = 12, [13] = 14 }
local MAIN_HAND, OFF_HAND = 16, 17
local OTHER_HAND = { [MAIN_HAND] = OFF_HAND, [OFF_HAND] = MAIN_HAND }

local function InCombat()
    return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

local function Now()
    local ok, now = pcall(function() return _G.GetTime() + 0 end)
    return ok and now or 0
end

local function Equipper()
    local item = rawget(_G, "C_Item")
    local fn = type(item) == "table" and item.EquipItemByName or nil
    if type(fn) ~= "function" then fn = rawget(_G, "EquipItemByName") end
    return type(fn) == "function" and fn or nil
end
SwitchGear.Equipper = Equipper

local function Store()
    local db = ns.charDB
    return type(db) == "table" and db or nil
end

--------------------------------------------------------------------------------
-- What would change
--------------------------------------------------------------------------------

--- Is this link carried in the bags?
local function Carried(link)
    return ns.Wear and ns.Wear.Find(link) ~= nil
end

--- The same piece? Its link changes with the player's level.
local function SameItem(a, b)
    if not (a and b) then return false end
    return a == b or Items.SteadyKey(a) == Items.SteadyKey(b)
end

--- The steps from what is worn to `target` ({ [slot] = link or false }):
--- { { slot, from = link or nil, to = link }, ... } in slot order. Rings and
--- trinkets count as a pair, so a ring worn on the other finger is not
--- moved. A slot the target leaves empty is left as it is. A weapon wanted
--- in one hand and held in the other is a step too (`hand`, where it is),
--- when that other hand gets another piece.
function SwitchGear.Steps(target, only)
    local steps = {}
    if type(target) ~= "table" then return steps end
    local worn = {}
    for slot = 1, 19 do worn[slot] = Items:WornNow(slot) end
    -- A fishing pole in hand: the weapons stay out of it.
    local pole = Items.IsFishingPole and worn[MAIN_HAND] and Items:IsFishingPole(worn[MAIN_HAND]) == true
    local done = {}
    for slot = 1, 19 do
        if not done[slot] and (not only or only[slot]) then
            local partner = PAIRS[slot]
            if partner then
                done[partner] = true
                -- Each piece wanted that is not worn goes over a worn piece
                -- that is not wanted.
                local wanted = {}
                if target[slot] then wanted[#wanted + 1] = target[slot] end
                if target[partner] then wanted[#wanted + 1] = target[partner] end
                local spare = {}
                for _, link in ipairs(wanted) do
                    local key = Items.SteadyKey(link)
                    spare[key] = (spare[key] or 0) + 1
                end
                local free = {}
                for _, s in ipairs({ slot, partner }) do
                    local key = worn[s] and Items.SteadyKey(worn[s])
                    if key and (spare[key] or 0) > 0 then
                        spare[key] = spare[key] - 1
                    else
                        free[#free + 1] = s
                    end
                end
                for _, link in ipairs(wanted) do
                    local key = Items.SteadyKey(link)
                    if (spare[key] or 0) > 0 then
                        spare[key] = spare[key] - 1
                        local s = table.remove(free, 1)
                        if s and Carried(link) then
                            steps[#steps + 1] = { slot = s, from = worn[s], to = link }
                        end
                    end
                end
            elseif not (pole and OTHER_HAND[slot]) then
                local link = target[slot]
                if link and not SameItem(link, worn[slot]) then
                    local other = OTHER_HAND[slot]
                    if other and SameItem(worn[other], link) and not SameItem(target[other], link) then
                        local there = target[other]
                        if there and (not only or only[other]) and (SameItem(there, worn[slot]) or Carried(there)) then
                            steps[#steps + 1] = { slot = slot, from = worn[slot], to = link, hand = other }
                        end
                    elseif Carried(link) then
                        steps[#steps + 1] = { slot = slot, from = worn[slot], to = link }
                    end
                end
            end
        end
    end
    table.sort(steps, function(a, b) return a.slot < b.slot end)
    return steps
end

--- Was this piece worn before? `known` is what WornOnce gave.
function SwitchGear.WasWorn(known, link)
    local key = Items.SteadyKey(link)
    return key ~= nil and type(known) == "table" and known[key] == true
end

-- The list whose keys were last made steady: one kept by whole link, from
-- before the level was left out, is read once and kept by the new keys.
local steadied

local function Steady(known)
    if steadied == known then return end
    steadied = known
    local old = {}
    for link in pairs(known) do
        if Items.SteadyKey(link) ~= link then old[#old + 1] = link end
    end
    for _, link in ipairs(old) do
        known[link] = nil
        local key = Items.SteadyKey(link)
        if key then known[key] = true end
    end
end

--- The pieces this character has worn, { [key] = true } by
--- Items.SteadyKey, with what is worn now added. `targets` are outfits
--- whose pieces count the first time. Ask with SwitchGear.WasWorn.
function SwitchGear:WornOnce(...)
    local db = Store()
    if not db then return {} end
    local known = db.wornOnce
    if type(known) ~= "table" then
        known = {}
        db.wornOnce = known
        for bag = 0, 4 do
            for slot = 1, Items:BagSize(bag) or 0 do
                local key = Items.SteadyKey(Items:InBag(bag, slot))
                if key then known[key] = true end
            end
        end
        for index = 1, select("#", ...) do
            local target = select(index, ...)
            if type(target) == "table" then
                for _, link in pairs(target) do
                    local key = type(link) == "string" and Items.SteadyKey(link)
                    if key then known[key] = true end
                end
            end
        end
    end
    Steady(known)
    for slot = 1, 19 do
        local key = Items.SteadyKey(Items:WornNow(slot))
        if key then known[key] = true end
    end
    return known
end

--- The Off Spec's pieces, { [slot] = link or false }, or nil with Off Spec
--- on None.
function SwitchGear:OffTarget()
    local OffSpec = ns.OffSpec
    if not (OffSpec and OffSpec:On()) then return nil end
    return (OffSpec:Outfit())
end

--- The way back: the pieces noted on the way there, while still carried,
--- else the Main Spec's own outfit. Also says which slots to look at.
function SwitchGear:MainTarget()
    local db = Store()
    local back = db and type(db.swapBack) == "table" and db.swapBack or nil
    if back and next(back) then
        local target, only = {}, {}
        for slot, link in pairs(back) do
            slot = tonumber(slot)
            if slot and type(link) == "string" then
                target[slot] = link
                only[slot] = true
                local partner = PAIRS[slot] or (slot == 12 and 11) or (slot == 14 and 13)
                if partner and only[partner] == nil then only[partner] = true end
            end
        end
        -- One hand noted without the other (half a swap): the other gets the
        -- weapon the Main Spec holds beside the noted one, if worn before.
        for slot, other in pairs(OTHER_HAND) do
            if target[slot] and target[other] == nil then
                local outfit = ns.OffSpec and ns.OffSpec:MainOutfit()
                local beside = outfit and SameItem(outfit[slot], target[slot]) and outfit[other]
                if beside and SwitchGear.WasWorn(db.wornOnce, beside) then
                    target[other], only[other] = beside, true
                end
                break
            end
        end
        -- A pair's other piece stays as it is unless noted.
        for slot in pairs(only) do
            if target[slot] == nil then target[slot] = Items:WornNow(slot) or false end
        end
        return target, only
    end
    local OffSpec = ns.OffSpec
    return OffSpec and OffSpec:MainOutfit() or nil, nil
end

--- Where things stand: { on = "main" or "off", go = "off" or "main" or
--- nil, steps = { ... }, fill = { ... } }, or nil with Off Spec on None.
--- The gear on is the spec's whose gear is fewer pieces away, so one piece
--- swapped by hand never flips it (a Discord report on 2.1.1). Only Main
--- Spec pieces worn before count as away, so a new upgrade landing in the
--- bags never flips it either. With the Off Spec's gear on, `fill` holds
--- the steps to its last pieces.
function SwitchGear:State()
    local state = self:Where()
    -- With the Main Spec's gear on, a note of the way back is old: the gear
    -- went back on by hand, with the game's own gear sets (a Discord report
    -- on 2.7.0). Kept, it brought back pieces from an old swap. A swap under
    -- way or waiting on a fight keeps it, and so does one the game cut short.
    if self.cutShort and #SwitchGear.Steps(self:MainTarget()) == 0 then self.cutShort = nil end
    if state and state.on == "main" and not (self:Busy() or self.resuming or self.cutShort) then
        local db = Store()
        if db and db.swapBack ~= nil then
            db.swapBack = nil
            if ns.OffSpec then ns.OffSpec:Forget() end
            state = self:Where()
        end
    end
    return state
end

function SwitchGear:Where()
    local off = self:OffTarget()
    if not off then return nil end
    local toOff = SwitchGear.Steps(off)
    local target, only = self:MainTarget()
    local toMain = SwitchGear.Steps(target, only)
    local known = self:WornOnce(off, target)
    if #toOff == 0 and #toMain == 0 then
        -- Both specs wear the same pieces: nothing to switch.
        return { on = "main", steps = {} }
    end
    -- One spec's whole BT gear set on settles it (Logic/GearSets.lua), however
    -- many new pieces for the other spec, or this one, wait in the bags.
    local set = ns.GearSets and ns.GearSets:Wearing()
    if set == "off" and #toMain > 0 then
        return { on = "off", go = "main", steps = toMain, fill = toOff }
    end
    if set == "main" and #toOff > 0 then return { on = "main", go = "off", steps = toOff } end
    local away = 0
    for _, step in ipairs(toMain) do
        if SwitchGear.WasWorn(known, step.to) then away = away + 1 end
    end
    if #toOff < away then
        return { on = "off", go = "main", steps = toMain, fill = toOff }
    end
    if #toOff == 0 then
        -- Only new Main Spec pieces wait in the bags: nothing to switch.
        return { on = "main", steps = {} }
    end
    return { on = "main", go = "off", steps = toOff }
end

--- Is a swap under way, or waiting for the fight to end?
function SwitchGear:Busy()
    return self.queue ~= nil or self.waiting ~= nil
end

--------------------------------------------------------------------------------
-- Putting it on
--------------------------------------------------------------------------------

--- Put the other spec's gear on (or `want`, "off" or "main"). In a fight
--- it waits for the fight's end. True when a swap was started or set to wait.
function SwitchGear:Go(want)
    local state = self:State()
    if not state then
        ns.Print(L["Pick an Off Spec first, on the My Gear tab."])
        return false
    end
    if self.queue then return true end
    local steps = state.steps
    if want and want ~= state.go then
        -- A swap cut short by a fight goes on the way it was going, even
        -- though half the pieces are on. Asked by name otherwise, the way
        -- already worn does nothing, but for the Off Spec's last pieces
        -- (`fill`), so My Gear's Ready Now can put them on.
        if not self.resuming and not (want == "off" and state.on == "off") then return false end
        if want == "off" then
            steps = SwitchGear.Steps(self:OffTarget())
        else
            steps = SwitchGear.Steps(self:MainTarget())
        end
        if #steps == 0 then return false end
        state = { on = state.on, go = want, steps = steps }
    end
    if not state.go then return false end
    if InCombat() then
        self.waiting = state.go
        ns.Print(L["They go on after the fight."])
        self:Changed()
        return true
    end
    if not Equipper() then
        ns.Print(ns.Wear and ns.Wear.NO_EQUIP or L["the game didn't put that on."])
        return false
    end
    local db = Store()
    if state.go == "off" and db then
        -- Note what comes off, so the way back puts it on again. A note
        -- already kept (a swap cut short) keeps its pieces.
        local back = type(db.swapBack) == "table" and db.swapBack or {}
        for _, step in ipairs(state.steps) do
            if back[step.slot] == nil and step.from then back[step.slot] = step.from end
        end
        -- A two-hander pushes the off hand into the bags with no step of
        -- its own, so the shield or off hand worn is noted too (bug pass,
        -- 2026-11-28: the way back left the shield in the bags).
        local offWorn = Items:WornNow(OFF_HAND)
        if offWorn and back[OFF_HAND] == nil then
            local twoHander, offStep = false, false
            for _, step in ipairs(state.steps) do
                if step.slot == OFF_HAND then offStep = true end
                if step.slot == MAIN_HAND then
                    local info = Items:Info(step.to)
                    twoHander = info and info.equipLoc == "INVTYPE_2HWEAPON" or false
                end
            end
            if twoHander and not offStep then back[OFF_HAND] = offWorn end
        end
        db.swapBack = back
    end
    self.going = state.go
    self.queue = state.steps
    self.box = nil
    self:Changed()
    self:Next(true)
    return true
end

local function CursorHolds()
    local holds = rawget(_G, "CursorHasItem")
    local ok, held = pcall(holds or error)
    return ok and held and true or false
end

local function IsOn(step)
    return SameItem(Items:WornNow(step.slot), step.to)
end

--- Is a step's piece, or the slot it goes to, still moving?
local function Moving(step)
    local moving = false
    pcall(function() moving = _G.IsInventoryItemLocked(step.slot) and true or false end)
    local bag, bagSlot = ns.Wear.Find(step.to)
    if moving or not bag then return moving end
    pcall(function() moving = _G.C_Container.GetContainerItemInfo(bag, bagSlot).isLocked == true end)
    return moving
end

--- The two weapons change hands, as Swap Them on My Gear does it.
local function TradeHands()
    if CursorHolds() or not _G.PickupInventoryItem then return end
    pcall(_G.PickupInventoryItem, OFF_HAND)
    pcall(_G.PickupInventoryItem, MAIN_HAND)
end

--- May this hand's step be tried now? The hands take turns: the main hand
--- first, or the hand that holds the weapon the other one waits for. The
--- main hand is never left empty for a shield.
local function HandReady(step, steps)
    local other
    for _, one in ipairs(steps) do
        if one.slot == OTHER_HAND[step.slot] then other = one end
    end
    if other and not other.failed then
        if step.hand and other.hand then return step.slot == MAIN_HAND end
        if step.hand or other.hand then return other.hand ~= nil end
        return step.slot == MAIN_HAND
    end
    if step.hand and other and SameItem(Items:WornNow(step.hand), step.to) then
        -- The piece meant to take its place there never went on.
        step.failed = true
        return false
    end
    if step.slot == OFF_HAND and other then
        local held = Items:Info(Items:WornNow(MAIN_HAND))
        if held and held.equipLoc == "INVTYPE_2HWEAPON" then
            step.failed = true
            return false
        end
    end
    return true
end

local function TryStep(step)
    if step.hand and SameItem(Items:WornNow(step.hand), step.to) then
        TradeHands()
    else
        local held = CursorHolds()
        ns.Wear.Equip(step.to, step.slot)
        -- Still on the cursor: the game asks "this will bind" first, or
        -- refused it (LookAtBox tells).
        if not held and CursorHolds() then SwitchGear.box = { step = step, at = Now() } end
    end
    -- Gear moved by our own hand: reads shared for this piece of work are old.
    if Items.Forget then Items.Forget() end
end

local BOXES = { "EQUIP_BIND", "EQUIP_BIND_TRADEABLE", "EQUIP_BIND_REFUNDABLE", "AUTOEQUIP_BIND" }

--- Is the game's "this will bind" box up? Nil when the client can't say.
local function BoxShown()
    local visible = rawget(_G, "StaticPopup_Visible")
    if type(visible) ~= "function" then return nil end
    for _, name in ipairs(BOXES) do
        local ok, shown = pcall(visible, name)
        if ok and shown then return true end
    end
    return false
end

--- A piece stayed on the cursor. True while the rest must wait for it.
function SwitchGear:LookAtBox(again)
    local box = self.box
    if not box then return false end
    if CursorHolds() then
        local shown = BoxShown()
        if shown then box.step.asked = "up" end
        if shown == false and not again then return true end
        if shown ~= false and Now() - box.at < SwitchGear.BOX_WAIT then return true end
        if shown == false and box.step.asked == nil then
            -- No box: the game refused it. It goes back to its bag slot
            -- and is tried again.
            local clear = rawget(_G, "ClearCursor")
            if type(clear) == "function" then pcall(clear) end
        else
            -- No answer in time. Never asked twice.
            box.step.asked, box.step.failed = "up", true
        end
    else
        -- Answered: the server gets a moment to put it on.
        box.step.asked = "answered"
    end
    self.box = nil
    return false
end

--- Put on every piece that can go on now, then look again when the game
--- says gear moved, or after SETTLE. `again` (that wait is over): pieces
--- already tried are tried once more.
function SwitchGear:Next(again)
    if not self.queue then return end
    local left, open = {}, false
    for _, step in ipairs(self.queue) do
        if not IsOn(step) then
            left[#left + 1] = step
            if not step.failed then open = true end
        end
    end
    self.queue = left
    if not open then return self:Finish() end
    if InCombat() then
        -- A fight began mid-swap: the rest waits for its end. A piece still
        -- on the cursor goes back, and its box is asked again after.
        local clear = rawget(_G, "ClearCursor")
        if self.box and CursorHolds() and type(clear) == "function" then pcall(clear) end
        self.waiting, self.queue, self.box = self.going, nil, nil
        self:Changed()
        return
    end
    local tried = again
    local held = self:LookAtBox(again)
    for _, step in ipairs(left) do
        if held or self.box or InCombat() then break end
        if step.asked == "answered" then
            step.asked, tried = "last", true
        elseif step.asked == "last" then
            if again and not Moving(step) then step.failed = true end
        elseif not step.failed and (again or not step.tries) and (not OTHER_HAND[step.slot] or HandReady(step, left)) then
            local here = Carried(step.to) or (step.hand and SameItem(Items:WornNow(step.hand), step.to))
            -- A weapon on its way from the other hand to the bags is not
            -- there yet: the next look finds it.
            if here or again then
                step.tries = (step.tries or 0) + 1
                if step.tries > SwitchGear.TRIES or not (here or step.hand) then
                    step.failed = true
                elseif here and not Moving(step) then
                    TryStep(step)
                end
                tried = true
            end
        end
    end
    if not tried then return end
    local after = rawget(_G, "C_Timer") and _G.C_Timer.After
    if type(after) ~= "function" then
        self.box = nil
        return self:Next(true)
    end
    -- One wait at a time: a newer one takes the older one's place.
    local wait = {}
    self.wait = wait
    after(SwitchGear.SETTLE, function()
        if SwitchGear.wait == wait then SwitchGear:Next(true) end
    end)
end

function SwitchGear:Finish()
    local going = self.going
    local left = self.queue or {}
    self.queue, self.going, self.wait, self.box = nil, nil, nil, nil
    self.cutShort = going == "off" and #left > 0 or nil
    for _, step in ipairs(left) do
        if not step.asked then
            ns.Print(L["the game didn't put that on."])
            break
        end
    end
    local db = Store()
    if going == "main" and db then
        -- Every noted piece that is back on is let go; one that would not go
        -- on stays noted for the next try.
        local back = type(db.swapBack) == "table" and db.swapBack or {}
        for slot, link in pairs(back) do
            if Items:WornNow(tonumber(slot) or 0) == link or not Carried(link) then back[slot] = nil end
        end
        db.swapBack = next(back) and back or nil
    end
    if ns.OffSpec then ns.OffSpec:Forget() end
    self:Changed()
end

--- After a fight: the swap that waited goes ahead.
function SwitchGear:FightOver()
    local want = self.waiting
    if not want then return end
    self.waiting = nil
    self.resuming = true
    pcall(self.Go, self, want)
    self.resuming = nil
    -- The last piece may have landed in the fight: nothing is left to do,
    -- but the button still says it waits.
    self:Changed()
end

--- Something changed that the button shows.
function SwitchGear:Changed()
    local MyGear = ns.MyGear
    if MyGear and MyGear.PaintSwitch then pcall(MyGear.PaintSwitch, MyGear) end
    if MyGear and MyGear.WornSoon and not self:Busy() then MyGear:WornSoon() end
    -- The gear just put on may be a BT gear set to save (Logic/GearSets.lua).
    if ns.GearSets and not self:Busy() then pcall(ns.GearSets.LookSoon, ns.GearSets) end
end

--------------------------------------------------------------------------------
-- The dungeon door card
--------------------------------------------------------------------------------

function SwitchGear:AskAtDoors()
    return type(ns.db) == "table" and ns.db.swapAtDoors == true
end

-- Every door in a zone, worked out once per zone: { { key, x, y } }.
local doorsIn = {}

local function DoorsIn(zone)
    if doorsIn[zone] then return doorsIn[zone] end
    local list, seen = {}, {}
    local Doors = ns.DungeonDoors
    local function Add(key)
        if seen[key] or not Doors then return end
        seen[key] = true
        local spot = Doors:Spot(key)
        if spot and spot.zone == zone then list[#list + 1] = { key = key, x = spot.x, y = spot.y } end
    end
    for key in pairs(ns.FOREVER_DUNGEON_PLACES or {}) do Add(key) end
    for key in pairs(ns.Sources and ns.Sources.DUNGEONS or {}) do Add(key) end
    doorsIn[zone] = list
    return list
end

--- The door the spot stands at, by key, or nil.
function SwitchGear.DoorAt(spot)
    if type(spot) ~= "table" or type(spot.zone) ~= "string" then return nil end
    for _, door in ipairs(DoorsIn(spot.zone)) do
        if math.abs(door.x - spot.x) <= SwitchGear.DOOR_NEAR and math.abs(door.y - spot.y) <= SwitchGear.DOOR_NEAR then
            return door.key
        end
    end
    return nil
end

--- The dungeon's name, as the data has it.
local function DungeonName(key)
    local DQ = ns.DungeonQuests
    local dungeon = DQ and DQ.Dungeon(key)
    return dungeon and dungeon.name or ""
end

--- The spot outside was noted (Logic/DungeonDoors.lua): at a door with the
--- Main Spec's gear on, ask once.
function SwitchGear:NoteSpot(spot)
    if not self:AskAtDoors() or InCombat() or self:Busy() then return end
    local key = SwitchGear.DoorAt(spot)
    if not key then
        self.atDoor = nil
        return
    end
    if self.atDoor == key then return end
    self.atDoor = key
    self.quiet = self.quiet or {}
    if (self.quiet[key] or -math.huge) > Now() then return end
    local state = self:State()
    if not (state and state.go == "off" and #state.steps > 0) then return end
    self:AskAt(key, state)
end

function SwitchGear:AskAt(key, state)
    local Toast = ns.Toast
    if not Toast then return false end
    local name = ns.OffSpec and ns.OffSpec:Name() or ""
    local count = #state.steps
    return Toast:Show({
        title = DungeonName(key),
        line = L.Format("Put on your %s gear.", name),
        text = count == 1 and L["1 piece from your bags."] or L.Format("%d pieces from your bags.", count),
        icon = state.steps[1] and state.steps[1].to,
        always = true,
        actions = {
            { text = L["Put It On"], fn = function() SwitchGear:Go("off") end },
            { text = L["Not Now"], fn = function()
                SwitchGear.quiet = SwitchGear.quiet or {}
                SwitchGear.quiet[key] = Now() + SwitchGear.QUIET
            end },
        },
    })
end

--------------------------------------------------------------------------------
-- Start-up, the command and the key
--------------------------------------------------------------------------------

function SwitchGear:OnEnable()
    -- My Gear draws the row again on its own gear and bag events.
    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function() SwitchGear:FightOver() end)
    -- A piece worn only for a moment still counts as worn before. Nothing
    -- is noted until the first look at which gear is on has begun the list.
    ns.RegisterEvent(self, "PLAYER_EQUIPMENT_CHANGED", function()
        local db = Store()
        if db and type(db.wornOnce) == "table" then pcall(SwitchGear.WornOnce, SwitchGear) end
    end)
    ns.OnWornMoved(self, function() SwitchGear:Next() end)
    ns.RegisterEvent(self, "BAG_UPDATE_DELAYED", function() SwitchGear:Next() end)
end

-- The key under Options, Keybindings, AddOns (Bindings.xml).
_G.BINDING_NAME_BLACKTHORNESEQUIPMENT_SWITCHGEAR = L["Switch Gear"]

-- /beq swap
ns.RegisterCommand("swap", L["put on your Off Spec gear, or your Main Spec gear again"], function()
    SwitchGear:Go()
end)
