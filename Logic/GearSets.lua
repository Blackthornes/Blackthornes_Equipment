-- Blackthornes Equipment -- Logic/GearSets.lua
-- BT Gear Sets (2026-12-30): one of the game's own gear sets on the
-- character sheet for the Main Spec and one for the Off Spec, named
-- "BT - Fury", saved again as the spec's best gear changes.
--
-- The game can only save the gear worn, never a list of pieces. So a set is
-- saved while its spec's best gear is on, and the other spec's set waits
-- until that gear is next put on. Gear is never swapped to save a set.
--
-- Behind "BT Gear Sets:" (`gearSets`, account wide, off unless ticked).
-- The sets made here are noted per character in `charDB.gearSetsMade`
-- ({ [spec key] = { id, name, sign } }, or { letGo } for one the player
-- deleted or renamed, with the gear it held). Never rename either. A set not in
-- that note is the player's own, whatever its name, and is never saved
-- over, renamed or deleted. One of ours the player renamed becomes theirs.
--
-- Butler and Tradeskills keep the pieces of every game gear set. They ask
-- GearSets:LetsGo(setID, itemID) and pass over a piece one of our sets
-- still holds that neither spec wants any more.
--
-- Never ask the game where a set's pieces are (the item locations call): on
-- a Mac it closed the whole game, and a pcall can't catch that.

local _, ns = ...
local L = ns.L

local GearSets = ns.NewModule("GearSets")

local Items = ns.Items

-- Seconds after a change before looking, so a burst of events is one look.
GearSets.SOON = 1
-- The game's own window stops at these.
GearSets.MOST = 10
GearSets.LETTERS = 16
-- How long the game gets to show a set: one just made, or, after a login,
-- the sets it saved.
GearSets.WAIT = 30

-- [spec key] = the gear last saved, so a save the game did not take, or a
-- set the player deleted, is not made again until the gear changes.
GearSets.tried = {}
-- [set ID] = true for our sets the game has shown since the login.
GearSets.seen = {}

local SHIRT, TABARD = 4, 19
local MAIN_HAND = 16
local PAIR_OF = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }

--- One of the game's gear set calls, inside a pcall: its answers, or
--- nothing when it is missing or raises.
local function Client(name, ...)
    local api = rawget(_G, "C_EquipmentSet")
    local fn = type(api) == "table" and api[name]
    if type(fn) ~= "function" then return nil end
    return (function(ok, ...)
        if ok then return ... end
        return nil
    end)(pcall(fn, ...))
end

local function InCombat()
    return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

local function Now()
    local ok, now = pcall(function() return _G.GetTime() + 0 end)
    return ok and now or 0
end

--- The note of the sets made here, empty until the first one is.
local function Made()
    local db = ns.charDB
    return type(db) == "table" and type(db.gearSetsMade) == "table" and db.gearSetsMade or {}
end

--- The switch.
function GearSets:IsOn()
    return type(ns.db) == "table" and ns.db.gearSets == true
end

--------------------------------------------------------------------------------
-- Which sets are ours
--------------------------------------------------------------------------------

--- The first `most` letters, never cutting one in half.
local function Letters(text, most)
    local count, last = 0, 0
    for first, letter in text:gmatch("()([%z\1-\127\194-\244][\128-\191]*)") do
        count = count + 1
        if count > most then return text:sub(1, last), true end
        last = first + #letter - 1
    end
    return text, false
end

--- "BT - Fury", or "BT-Beast Mastery" when the spaces would not fit.
function GearSets.NameFor(specName)
    local name, cut = Letters("BT - " .. specName, GearSets.LETTERS)
    if cut then name = Letters("BT-" .. specName, GearSets.LETTERS) end
    return name
end

--- Our set for a spec, by ID, or nil. One that is gone, or that carries a
--- name we did not give it, is not ours.
local function OurSet(spec)
    local made = Made()
    local note = made[spec]
    if type(note) ~= "table" then return nil end
    if note.id == nil then return nil end
    if Client("GetEquipmentSetInfo", note.id) == note.name then
        GearSets.seen[note.id] = true
        return note.id
    end
    return nil
end

function GearSets:SetOn(on)
    if type(ns.db) ~= "table" then return end
    ns.db.gearSets = on and true or nil
    -- Switched on by hand: a set deleted earlier is wanted again.
    for spec, note in pairs(Made()) do
        if on and type(note) == "table"
            and (note.letGo or (note.id ~= nil and self.seen[note.id] and not OurSet(spec))) then
            Made()[spec] = nil
        end
    end
    self.said, self.tried = nil, {}
    -- Off, our sets count as any other for Butler; on, they are ours again.
    self:TellButler()
    -- Switch Gear leans on the sets only while this is on.
    self.wearing = nil
    if ns.OffSpec then ns.OffSpec:Forget() end
    if ns.SwitchGear then ns.SwitchGear:Changed() end
    self:LookSoon()
end

--- Is this game gear set one that Equipment keeps?
function GearSets:IsOurs(setID)
    if not self:IsOn() or setID == nil then return false end
    local name = Client("GetEquipmentSetInfo", setID)
    if type(name) ~= "string" then return false end
    -- The game says the sets changed before the new set's ID is noted.
    if self.making == name then return true end
    for _, note in pairs(Made()) do
        if type(note) == "table" and note.id == setID and note.name == name then return true end
    end
    return false
end

--------------------------------------------------------------------------------
-- The two specs' best gear
--------------------------------------------------------------------------------

--- The Main Spec and the Off Spec, { { spec, name, target }, ... }. Nothing
--- while the spec is only the class's default or gear is still loading (a
--- second answer, true), since a best set worked out then can be wrong.
local function Specs()
    local Weights, OffSpec = ns.Weights, ns.OffSpec
    if not (Weights and OffSpec) then return {} end
    local class = Weights:PlayerClass()
    local main, why = Weights:MainSpec()
    if not main or why == "default" then return {} end
    local list = {}
    local target, loading = OffSpec:MainOutfit()
    if not target or loading then return {}, true end
    list[1] = { on = "main", spec = main, name = Weights:SpecName(class, main), target = target }
    local off = OffSpec:Key()
    if off then
        target, loading = OffSpec:Outfit()
        if not target or loading then return {}, true end
        list[2] = { on = "off", spec = off, name = Weights:SpecName(class, off), target = target }
    end
    return list
end

local function Holds(target, link)
    local key = Items.SteadyKey(link)
    for slot = 1, 19 do
        if target[slot] and Items.SteadyKey(target[slot]) == key then return true end
    end
    return false
end

--- Is this spec's best gear on? A best piece that is neither worn nor
--- carried (it is in the bank) is let be, unless the piece in its place is
--- the other spec's. Most of the best pieces must be on all the same, so
--- plain clothes worn with a set in the bank are never saved over it.
local function AllOn(target, worn, other)
    local counts = {}
    for slot = 1, 19 do
        local key = worn[slot] and Items.SteadyKey(worn[slot])
        if key then counts[key] = (counts[key] or 0) + 1 end
    end
    -- Each piece in its own slot first, so of two alike each counts once.
    local here = {}
    for slot = 1, 19 do
        local key = target[slot] and worn[slot] and Items.SteadyKey(target[slot])
        if key and Items.SteadyKey(worn[slot]) == key then
            here[slot] = true
            counts[key] = counts[key] - 1
        end
    end
    local on, banked = 0, 0
    for slot = 1, 19 do
        local want = slot ~= SHIRT and slot ~= TABARD and target[slot] or nil
        local key = want and Items.SteadyKey(want)
        if key then
            local partner = PAIR_OF[slot]
            if not here[slot] and partner and worn[partner] and Items.SteadyKey(worn[partner]) == key
                and counts[key] > 0 then
                here[slot] = true
                counts[key] = counts[key] - 1
            end
            if here[slot] then
                on = on + 1
            else
                banked = banked + 1
                if (counts[key] or 0) > 0 then return false end
                if ns.Wear and ns.Wear.Find(want) then return false end
                if other and worn[slot] and Holds(other, worn[slot]) and not Holds(target, worn[slot]) then
                    return false
                end
            end
        end
    end
    return on > banked
end

--- What is worn, { [slot] = link }, or nil when it can't all be read or a
--- fishing pole is in hand.
local function Worn()
    local worn, any = {}, false
    for slot = 1, 19 do
        local link = Items:WornNow(slot)
        local ok, id = pcall(function() return tonumber((_G.GetInventoryItemID("player", slot))) end)
        if not ok then return nil end
        if id and not link then return nil end
        worn[slot] = link
        if link and slot ~= SHIRT and slot ~= TABARD then any = true end
    end
    if not any then return nil end
    if worn[MAIN_HAND] and Items:IsFishingPole(worn[MAIN_HAND]) then return nil end
    return worn
end

--------------------------------------------------------------------------------
-- Saving
--------------------------------------------------------------------------------

--- Does our set hold what is worn now? The note tells two copies of one
--- item with different stats apart; the game's list tells when the player
--- saved other gear into it.
local function UpToDate(id, note, worn, sign)
    if note.sign ~= sign then return false end
    local ids = Client("GetItemIDs", id)
    if type(ids) ~= "table" then return true end
    for slot = 1, 19 do
        if worn[slot] and slot ~= SHIRT and slot ~= TABARD
            and tonumber(ids[slot]) ~= tonumber(worn[slot]:match("item:(%d+)")) then
            return false
        end
    end
    return true
end

local function Sign(worn)
    local parts = {}
    for slot = 1, 19 do
        parts[slot] = slot ~= SHIRT and slot ~= TABARD and worn[slot] and Items.SteadyKey(worn[slot]) or "-"
    end
    return table.concat(parts, ";")
end

--- Run `save` with the shirt, the tabard and every empty slot left out, so
--- putting the set on never takes a piece off. The slots the player left
--- out on the character sheet are put back after.
local function LeavingOut(worn, save)
    local was = {}
    for slot = 1, 19 do was[slot] = Client("IsSlotIgnoredForSave", slot) == true end
    for slot = 1, 19 do
        local leave = slot == SHIRT or slot == TABARD or not worn[slot]
        Client(leave and "IgnoreSlotForSave" or "UnignoreSlotForSave", slot)
    end
    save()
    for slot = 1, 19 do
        Client(was[slot] and "IgnoreSlotForSave" or "UnignoreSlotForSave", slot)
    end
end

--- Once a session for each line.
local function SayOnce(text)
    GearSets.said = GearSets.said or {}
    if GearSets.said[text] then return end
    GearSets.said[text] = true
    ns.Print(text)
end

local function Save(entry, worn)
    local made = Made()
    if type(ns.charDB) ~= "table" or not entry.name then return end
    local sign = Sign(worn)
    local id = OurSet(entry.spec)
    if id then
        local note = made[entry.spec]
        if UpToDate(id, note, worn, sign) then
            -- The game took the save: other gear saved into it later is put right.
            GearSets.tried[entry.spec] = nil
            return
        end
        -- A save the game did not take is not tried again and again.
        if GearSets.tried[entry.spec] == sign then return end
        GearSets.tried[entry.spec] = sign
        note.sign = sign
        LeavingOut(worn, function() Client("SaveEquipmentSet", id) end)
        return
    end

    -- A set of ours the game has not shown yet: right after a login its sets
    -- may still be on the way, and a second one must not be made.
    local note = made[entry.spec]
    -- The player deleted or renamed it in this gear: made again once the
    -- gear changes.
    if note and note.letGo == sign then return end
    if note and not note.letGo and Now() - (GearSets.since or 0) < GearSets.WAIT then return end

    local name = GearSets.NameFor(entry.name)
    if Client("GetEquipmentSetID", name) ~= nil then
        SayOnce(L.Format("You already have a gear set named %s. Rename it so Equipment can save its own.", name))
        return
    end
    if (tonumber(Client("GetNumEquipmentSets")) or 0) >= GearSets.MOST then
        SayOnce(L.Format("Your gear sets are full. Delete one to make room for %s.", name))
        return
    end
    if GearSets.tried[entry.spec] == sign then return end
    GearSets.tried[entry.spec] = sign
    local ok, icon = pcall(function() return _G.GetInventoryItemTexture("player", worn[MAIN_HAND] and MAIN_HAND or 5) end)
    GearSets.making, GearSets.madeAt = name, Now()
    ns.charDB.gearSetsMade = made
    made[entry.spec] = { name = name, sign = sign }
    LeavingOut(worn, function()
        Client("CreateEquipmentSet", name, ok and icon and tostring(icon) or nil)
    end)
    GearSets:NoteNew()
end

--- Note the ID of a set just made once the game knows it, and let go of
--- one the player deleted or renamed.
function GearSets:NoteNew()
    local made = Made()
    for spec, note in pairs(made) do
        if type(note) ~= "table" then
            made[spec] = nil
        elseif note.id == nil and not note.letGo then
            note.id = Client("GetEquipmentSetID", note.name)
            if note.id ~= nil then
                self.seen[note.id] = true
            elseif not (self.making == note.name and Now() - (self.madeAt or 0) < GearSets.WAIT) then
                made[spec] = nil
            end
        elseif note.id ~= nil and not OurSet(spec) and self.seen[note.id] then
            self.seen[note.id] = nil
            made[spec] = { letGo = note.sign }
        end
    end
    local waiting = false
    for _, note in pairs(made) do waiting = waiting or (note.id == nil and not note.letGo) end
    if not waiting then self.making = nil end
end

--- Save each spec's set whose best gear is on. Never in a fight or while
--- pieces are still going on.
function GearSets:Look()
    if not self:IsOn() or InCombat() then return end
    if Client("CanUseEquipmentSets") == false or type(rawget(_G, "C_EquipmentSet")) ~= "table" then return end
    -- Switch Gear asks for a look when it is done.
    if ns.SwitchGear and ns.SwitchGear:Busy() then return end
    self:NoteNew()
    -- Switch Gear leans on which set is on. The game can show the sets after
    -- its first look, so tell it when the answer changes.
    local wearing = self:Wearing()
    if wearing ~= self.wearing then
        self.wearing = wearing
        if ns.OffSpec then ns.OffSpec:Forget() end
        if ns.SwitchGear then ns.SwitchGear:Changed() end
    end
    -- A set asked for that has not come yet.
    if self.making then return end
    -- An outfit made while gear was loading is kept a moment: make it again.
    if self.unsure and ns.OffSpec then ns.OffSpec:Forget() end
    local specs, loading = Specs()
    self.unsure = loading
    if #specs == 0 then return end
    self:Wants(specs)
    local worn = Worn()
    if not worn then return end
    for index, entry in ipairs(specs) do
        local other = specs[3 - index]
        if AllOn(entry.target, worn, other and other.target) then Save(entry, worn) end
        -- The game has yet to show the set just made: the other one waits.
        if self.making then return end
    end
end

--- One look a moment after a burst of changes.
function GearSets:LookSoon()
    if not self:IsOn() or self.soon then return end
    local after = rawget(_G, "C_Timer") and _G.C_Timer.After
    if type(after) ~= "function" then return end
    self.soon = true
    after(GearSets.SOON, function()
        GearSets.soon = nil
        local ok, err = pcall(GearSets.Look, GearSets)
        if not ok then ns.Debug("gearsets:", tostring(err)) end
    end)
end

--------------------------------------------------------------------------------
-- For Switch Gear, Butler and Tradeskills
--------------------------------------------------------------------------------

--- Is every piece last saved in this spec's set worn? Read from the note and
--- the gear worn, not from the game's own answer, which may come later than
--- the news that a piece moved. Rings and trinkets count on either side.
local function SetOn(spec)
    local note = spec and OurSet(spec) and Made()[spec]
    if not note or type(note.sign) ~= "string" then return false end
    local saved = {}
    for key in (note.sign .. ";"):gmatch("(.-);") do saved[#saved + 1] = key end
    local function Key(slot)
        local link = Items:WornNow(slot)
        return link and Items.SteadyKey(link) or "-"
    end
    for slot = 1, 19 do
        local key = saved[slot]
        if key and key ~= "-" and Key(slot) ~= key then
            local partner = PAIR_OF[slot]
            if not partner or Key(partner) ~= key or saved[partner] == key then return false end
        end
    end
    return true
end

--- Which spec's whole set is on, "main" or "off"; nil when it is neither or
--- both.
function GearSets:Wearing()
    if not self:IsOn() then return nil end
    local main = SetOn((ns.Weights:MainSpec()))
    local off = SetOn(ns.OffSpec and ns.OffSpec:Key())
    if main == off then return nil end
    return main and "main" or "off"
end

--- The items either spec wants, by ID, and the specs judged, noted at each
--- look. Butler keeps its own list of what the sets hold, so it is told when
--- this changes. A spec with a best piece in the bank lets nothing go: what
--- stands in for that piece is still worn.
function GearSets:Wants(specs)
    local wants, judged, list = {}, {}, {}
    for _, entry in ipairs(specs) do
        judged[entry.spec] = true
        for slot = 1, 19 do
            local link = entry.target[slot]
            local id = link and tonumber(link:match("item:(%d+)"))
            if id then
                wants[id] = true
                list[#list + 1] = id
                if judged[entry.spec] and not (ns.Wear and ns.Wear.Find(link)) then
                    local worn = false
                    for at = 1, 19 do worn = worn or Items:WornNow(at) == link end
                    if not worn then judged[entry.spec] = false end
                end
            end
        end
        list[#list + 1] = entry.spec .. tostring(judged[entry.spec])
    end
    local key = table.concat(list, ",")
    if key == self.wantsKey then return end
    self.wants, self.judged, self.wantsKey = wants, judged, key
    self:TellButler()
end

--- True when this game gear set is ours, for the Main or Off Spec, and holds
--- the item only because it has not been saved since a better piece took its
--- place. Nil or false: the set's pieces are kept, as any set's. That goes
--- for a set of ours whose spec is no longer picked, too.
function GearSets:LetsGo(setID, itemID)
    itemID = tonumber(itemID)
    if not itemID or not self.wants or self.wants[itemID] or not self:IsOurs(setID) then return false end
    for spec, note in pairs(Made()) do
        if type(note) == "table" and note.id == setID then
            -- The spec picked now, not at the last look.
            local main, off = ns.Weights:MainSpec(), ns.OffSpec and ns.OffSpec:Key()
            return self.judged[spec] == true and (spec == main or spec == off)
        end
    end
    return false
end

function GearSets:TellButler()
    pcall(function()
        local butler = rawget(_G, "BlackthornesButler")
        local verdicts = type(butler) == "table" and butler.Verdicts
        if type(verdicts) == "table" and type(verdicts.SetsChanged) == "function" then verdicts:SetsChanged() end
    end)
end

function GearSets:OnEnable()
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP",
        "PLAYER_REGEN_ENABLED", "PLAYER_TALENT_UPDATE", "EQUIPMENT_SETS_CHANGED" }) do
        ns.RegisterEvent(self, event, function()
            if event == "PLAYER_ENTERING_WORLD" then GearSets.since = GearSets.since or Now() end
            if event == "EQUIPMENT_SETS_CHANGED" and GearSets:IsOn() then GearSets:NoteNew() end
            GearSets:LookSoon()
        end)
    end
    -- Every gear change, also one the kept verdicts take for none.
    ns.OnWornMoved(self, function() GearSets:LookSoon() end)
    -- Gear was still loading at the last look.
    ns.RegisterEvent(self, "GET_ITEM_INFO_RECEIVED", function()
        if GearSets.unsure then GearSets:LookSoon() end
    end)
end
