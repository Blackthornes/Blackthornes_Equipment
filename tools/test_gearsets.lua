-- BT Gear Sets (Logic/GearSets.lua, 2026-12-30): a game gear set for the
-- Main Spec and one for the Off Spec, saved while their best gear is on.
--
-- What must hold:
--   1. Off at the start: no game set is made or saved.
--   2. On, the worn spec's set is made; the other waits until it is worn.
--   3. A better piece put on saves the set again; half a set never saves.
--   4. The player's own sets are never saved, renamed or deleted, even one
--      with our name; full sets are said once.
--   5. The shirt, tabard and empty slots are left out, and the player's own
--      left-out slots come back.
--   6. Nothing in a fight or with a fishing pole in hand.
--   7. A set the player deleted is not made again until the gear changes.
--   8. LetsGo: only a replaced piece in our own set.
--   9. The game is never asked where a set's pieces are.
--  10. Names fit 16 letters.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("gearsets")

local ARMOR, WEAPON = 4, 2
local SHIELD, PLATE, MISC = 6, 4, 0
local function Tank(n) return { ITEM_MOD_STAMINA_SHORT = n, ITEM_MOD_STRENGTH_SHORT = math.floor(n / 4) } end
local function Ret(n) return { ITEM_MOD_STRENGTH_SHORT = n } end

local ITEMS = {
    ["item:1"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = 8, stats = Ret(30) },
    ["item:10"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Ret(40) },
    ["item:11"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Ret(60) },
    ["item:3"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = 7, stats = Tank(10) },
    ["item:4"] = { loc = "INVTYPE_SHIELD", class = ARMOR, subclass = SHIELD, stats = Tank(10) },
    ["item:12"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Tank(20) },
    ["item:40"] = { loc = "INVTYPE_BODY", class = ARMOR, subclass = MISC, stats = {} },
    ["item:50"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = 20, stats = {} },
}

local ns = env.Load()
_G.UnitClass = function() return "Paladin", "PALADIN", 2 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems(ITEMS, { [16] = "item:1", [5] = "item:10", [4] = "item:40" },
    { [0] = { "item:3", "item:4", "item:12", false, false, false } }, 40)
_G.GetInventoryItemID = function(_, slot)
    return env.worn[slot] and tonumber(env.worn[slot]:match("%d+")) or nil
end
_G.GetInventoryItemTexture = function() return 135 end
local fighting, clock = false, 1000
_G.InCombatLockdown = function() return fighting end
_G.GetTime = function() return clock end
ns.Crafts.ITEMS, ns.RollData.ITEMS = {}, {}
local S = ns.Sources
S.ZONES, S.NPCS, S.QUESTS, S.DUNGEONS, S.BOSSES, S.FOREVER, S.ITEMS = {}, {}, {}, {}, {}, {}, {}

-- The game's gear sets, as the Forever client documents them.
local sets, nextID, ignored, calls, whereAsked = {}, 0, {}, {}, 0
local late = false
local Fire
local function Snapshot()
    local ids, left = {}, {}
    for slot = 1, 19 do
        if ignored[slot] then left[slot], ids[slot] = true, -1
        else ids[slot] = GetInventoryItemID("player", slot) or 0 end
    end
    return ids, left
end
local function ByName(name)
    for id, set in pairs(sets) do if set.name == name and not set.hidden then return id end end
end
_G.C_EquipmentSet = {
    CanUseEquipmentSets = function() return true end,
    GetNumEquipmentSets = function() local n = 0 for _ in pairs(sets) do n = n + 1 end return n end,
    GetEquipmentSetID = ByName,
    GetEquipmentSetInfo = function(id)
        local set = sets[id]
        if not set or set.hidden then return end
        local on = true
        for slot, item in pairs(set.ids) do
            if not set.left[slot] and item ~= (GetInventoryItemID("player", slot) or 0) then on = false end
        end
        return set.name, 1, id, on
    end,
    GetItemIDs = function(id) return sets[id] and sets[id].ids end,
    IsSlotIgnoredForSave = function(slot) return ignored[slot] == true end,
    IgnoreSlotForSave = function(slot) ignored[slot] = true end,
    UnignoreSlotForSave = function(slot) ignored[slot] = nil end,
    CreateEquipmentSet = function(name, icon)
        assert(icon == nil or type(icon) == "string")
        calls[#calls + 1] = "create " .. name
        nextID = nextID + 1
        local ids, left = Snapshot()
        sets[nextID] = { name = name, ids = ids, left = left, hidden = late }
        if not late then Fire("EQUIPMENT_SETS_CHANGED") end
    end,
    SaveEquipmentSet = function(id)
        calls[#calls + 1] = "save " .. sets[id].name
        sets[id].ids, sets[id].left = Snapshot()
        Fire("EQUIPMENT_SETS_CHANGED")
    end,
    ModifyEquipmentSet = function() calls[#calls + 1] = "modify" end,
    DeleteEquipmentSet = function() calls[#calls + 1] = "delete" end,
    UseEquipmentSet = function() calls[#calls + 1] = "use" end,
    GetItemLocations = function() whereAsked = whereAsked + 1 end,
}
local onEvent = ns.eventFrame:GetScript("OnEvent")
Fire = function(event, ...) onEvent(ns.eventFrame, event, ...) end

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
local GearSets, OffSpec = ns.GearSets, ns.OffSpec
ns.charDB.spec = "ret"
OffSpec:Set("prot")

local function Wear(worn, bags)
    env.worn, env.bags = worn, { [0] = bags }
    clock = clock + 1
    ns.Items.Forget()
    Fire("PLAYER_EQUIPMENT_CHANGED")
    Fire("BAG_UPDATE_DELAYED")
end
local function Calls() local text = table.concat(calls, ",") calls = {} return text end
local RET = { [16] = "item:1", [5] = "item:10", [4] = "item:40" }
local RETBAGS = { "item:3", "item:4", "item:12", false, false, false }
local PROT = { [16] = "item:3", [17] = "item:4", [5] = "item:12", [4] = "item:40" }
local PROTBAGS = { "item:1", "item:10", false, false, false, false }

-- 1.
Fire("PLAYER_ENTERING_WORLD")
Wear(RET, RETBAGS)
suite.check("off at the start, no set is touched", Calls() == "")

-- 4 and 5, a set of the player's own, and slots left out by hand.
sets[90] = { name = "PvP", ids = { [5] = 777 }, left = {} }
ignored = { [2] = true }

-- 2.
GearSets:SetOn(true)
local got = Calls()
suite.check("on, the worn spec's set is made", got == "create BT - Retribution", got)
local ret = ByName("BT - Retribution")
suite.check("with the pieces worn", ret and sets[ret].ids[16] == 1 and sets[ret].ids[5] == 10)
suite.check("the shirt, tabard and empty slots are left out",
    ret and sets[ret].left[4] and sets[ret].left[19] and sets[ret].left[1] and not sets[ret].left[5])
suite.check("the player's left-out slots come back", ignored[2] == true and ignored[4] == nil and ignored[1] == nil)
suite.check("the game's answer names the set on", GearSets:Wearing() == "main", tostring(GearSets:Wearing()))
Fire("PLAYER_LEVEL_UP")
suite.check("nothing new, nothing saved", Calls() == "")

-- 3. Half way to Protection.
Wear({ [16] = "item:3", [17] = "item:4", [5] = "item:10" }, { "item:1", "item:12", false, false, false, false })
suite.check("half a set never saves", Calls() == "")
Wear(PROT, PROTBAGS)
got = Calls()
suite.check("all on, the Off Spec's set is made", got == "create BT - Protection", got)
suite.check("and is the one on", GearSets:Wearing() == "off")
-- A better Retribution chest lands while Protection is on.
Wear(PROT, { "item:1", "item:10", "item:11", false, false, false })
suite.check("a piece for the other spec waits", Calls() == "")
-- Pieces for the other spec wait in the bags: the set on says which is on.
Wear(PROT, { "item:1", "item:10", "item:11", false, false, false })
local state = ns.SwitchGear:State()
suite.check("Switch Gear knows the Off Spec's set is on", state and state.on == "off" and state.go == "main",
    state and state.on)
suite.check("the replaced chest in our set can go", GearSets:LetsGo(ret, 10) == true)
suite.check("the pieces still wanted can't", GearSets:LetsGo(ret, 1) == false)
suite.check("nor any piece of the player's set", GearSets:LetsGo(90, 777) == false)
Wear({ [16] = "item:1", [5] = "item:10" }, { "item:3", "item:4", "item:12", "item:11", false, false })
suite.check("the old chest on does not save", Calls() == "")
Wear({ [16] = "item:1", [5] = "item:11" }, { "item:3", "item:4", "item:12", "item:10", false, false })
got = Calls()
suite.check("the better chest on saves the set again", got == "save BT - Retribution", got)
suite.check("with it", sets[ret].ids[5] == 11)

-- 6.
fighting = true
sets[ret].ids[5] = 5
Fire("PLAYER_LEVEL_UP")
suite.check("nothing in a fight", Calls() == "")
fighting = false
Fire("PLAYER_REGEN_ENABLED")
got = Calls()
suite.check("after it, other gear saved into ours is put right", got == "save BT - Retribution", got)
Wear({ [16] = "item:50", [5] = "item:11" }, { "item:1", "item:3", "item:4", "item:12", "item:10", false })
suite.check("nothing with a fishing pole", Calls() == "")
Wear({ [16] = "item:1", [5] = "item:11" }, { "item:3", "item:4", "item:12", "item:10", false, false })
suite.check("nothing new after it", Calls() == "")

-- A set whose spec is no longer picked keeps all its pieces.
local prot = ByName("BT - Protection")
OffSpec:Set("none")
Calls()
suite.check("a set for a spec no longer picked lets nothing go",
    GearSets:LetsGo(prot, 12) == false and GearSets:LetsGo(prot, 4) == false)
OffSpec:Set("prot")
Calls()

-- Both sets in the bank and plain clothes on: neither set is saved over.
ITEMS["item:60"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Ret(1) }
ITEMS["item:61"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = 8, stats = Ret(1) }
local guid = "Player-1-00000001"
local keptGUID, keptNotes = ns.Alts.PlayerGUID, ns.Alts.Notes
ns.Alts.PlayerGUID = function() return guid end
ns.Alts.Notes = function() return { [guid] = { bank = { { link = "item:1" }, { link = "item:11" }, { link = "item:3" },
    { link = "item:4" }, { link = "item:12" } } } } end
Wear({ [16] = "item:61", [5] = "item:60" }, { false, false, false, false, false, false })
got = Calls()
suite.check("plain clothes are not saved over banked sets", got == "", got)
suite.check("and nothing in them is let go", GearSets:LetsGo(ret, 10) == false)
ns.Alts.PlayerGUID, ns.Alts.Notes = keptGUID, keptNotes
Wear({ [16] = "item:1", [5] = "item:11" }, { "item:3", "item:4", "item:12", "item:10", false, false })
Calls()

-- Gear still loading: nothing is saved on a guess, and it looks again when
-- the item comes.
ITEMS["item:13"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Ret(70) }
Wear({ [16] = "item:1", [5] = "item:13" }, { "item:3", "item:4", "item:12", "item:14", false, false })
suite.check("nothing while gear is loading", Calls() == "" and GearSets.unsure == true)
ITEMS["item:14"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Tank(5) }
clock = clock + 60
Fire("GET_ITEM_INFO_RECEIVED", 12, true)
got = Calls()
suite.check("saved once it has loaded", got == "save BT - Retribution" and not GearSets.unsure, got)
Wear({ [16] = "item:1", [5] = "item:11" }, { "item:3", "item:4", "item:12", "item:10", false, false })
Calls()

-- 7.
sets[ret] = nil
Fire("EQUIPMENT_SETS_CHANGED")
Fire("PLAYER_LEVEL_UP")
suite.check("a deleted set is not made again at once", Calls() == "")
GearSets.tried, GearSets.seen, GearSets.since = {}, {}, nil
clock = clock + 100
Fire("PLAYER_ENTERING_WORLD")
Fire("PLAYER_LEVEL_UP")
suite.check("nor after a /reload in the same gear", Calls() == "")
Wear(PROT, { "item:1", "item:11", false, false, false, false })
Calls()

-- 4. The player's own set with our name.
sets[91] = { name = "BT - Retribution", ids = {}, left = {} }
GearSets.tried = {}
ns.charDB.gearSetsMade.ret = nil
Wear({ [16] = "item:1", [5] = "item:11" }, { "item:3", "item:4", "item:12", false, false, false })
Fire("PLAYER_LEVEL_UP")
suite.check("a player's set with our name is left alone", Calls() == "" and GearSets:IsOurs(91) == false)
local function Said(words)
    local count = 0
    for _, line in ipairs(env.chat) do if tostring(line):find(words, 1, true) then count = count + 1 end end
    return count
end
suite.check("and said once", Said("already have a gear set named BT - Retribution") == 1)
sets[91] = nil
for id = 100, 107 do sets[id] = { name = "Mine " .. id, ids = {}, left = {} } end
Fire("EQUIPMENT_SETS_CHANGED")
suite.check("full sets are said", C_EquipmentSet.GetNumEquipmentSets() == 10 and Calls() == "" and Said("gear sets are full") == 1)
for id = 100, 107 do sets[id] = nil end

-- A set the game shows only later is still noted as ours.
late = true
Fire("PLAYER_LEVEL_UP")
got = Calls()
suite.check("made once while the game is slow", got == "create BT - Retribution", got)
Fire("PLAYER_LEVEL_UP")
suite.check("and not twice", Calls() == "")
late = false
for _, set in pairs(sets) do set.hidden = nil end
Fire("EQUIPMENT_SETS_CHANGED")
suite.check("then known as ours", GearSets:IsOurs(ByName("BT - Retribution")) == true and Calls() == "")

-- The same gear best for both specs, and the game slow: one set at a time,
-- and both are ours.
local keptSets, keptMade = sets, ns.charDB.gearSetsMade
sets, ns.charDB.gearSetsMade, GearSets.tried, GearSets.seen = {}, nil, {}, {}
late = true
Wear({ [5] = "item:11" }, { false, false, false, false, false, false })
Fire("PLAYER_LEVEL_UP")
got = Calls()
suite.check("one set is made at a time", got == "create BT - Retribution", got)
late = false
for _, set in pairs(sets) do set.hidden = nil end
Fire("EQUIPMENT_SETS_CHANGED")
got = Calls()
suite.check("then the other, and both are ours", got == "create BT - Protection"
    and GearSets:IsOurs(ByName("BT - Retribution")) and GearSets:IsOurs(ByName("BT - Protection")), got)
sets, ns.charDB.gearSetsMade, GearSets.tried, GearSets.seen = keptSets, keptMade, {}, {}
Wear({ [16] = "item:1", [5] = "item:11" }, { "item:3", "item:4", "item:12", false, false, false })
Calls()

-- After a login the game's sets can come late: no second one is made.
for _, set in pairs(sets) do set.hidden = true end
GearSets.seen, GearSets.tried, GearSets.since = {}, {}, clock
Fire("PLAYER_LEVEL_UP")
Fire("EQUIPMENT_SETS_CHANGED")
suite.check("sets still on the way at login are waited for", Calls() == "")
for _, set in pairs(sets) do set.hidden = nil end
Fire("EQUIPMENT_SETS_CHANGED")
suite.check("and are ours when they come", GearSets:IsOurs(ByName("BT - Retribution")) == true and Calls() == "")

-- One the player renamed is theirs.
local mine = ByName("BT - Retribution")
sets[mine].name = "Raid"
Fire("EQUIPMENT_SETS_CHANGED")
suite.check("a renamed set is the player's", GearSets:IsOurs(mine) == false and Calls() == "")

-- Two of the Off Spec's pieces wait and one Main Spec piece: counting pieces
-- alone would guess, a whole set on settles it.
do
    local keptMade, keptSets, keptTried = ns.charDB.gearSetsMade, sets, GearSets.tried
    local wearing = GearSets.Wearing
    for _, on in ipairs({ "main", "off" }) do
        GearSets.Wearing = function() return on end
        Wear({ [16] = "item:3", [5] = "item:10" }, { "item:1", "item:4", "item:12", false, false, false })
        local where = ns.SwitchGear:Where()
        suite.check("a whole set on settles which spec: " .. on, where and where.on == on
            and where.go == (on == "main" and "off" or "main"), where and where.on)
    end
    GearSets.Wearing = wearing
    ns.charDB.gearSetsMade, sets, GearSets.tried = keptMade, keptSets, keptTried
    Calls()
end

-- Rings on the other fingers are still the set.
do
    local kept = ns.charDB.gearSetsMade
    sets[95] = { name = "BT - Protection", ids = {}, left = {} }
    ns.charDB.gearSetsMade = { prot = { id = 95, name = "BT - Protection",
        sign = "-;-;-;-;-;-;-;-;-;-;item:3;item:4;-;-;-;-;-;-;-" } }
    env.worn = { [11] = "item:4", [12] = "item:3" }
    ns.Items.Forget()
    suite.check("rings traded between fingers are still the set", GearSets:Wearing() == "off")
    env.worn = { [11] = "item:4", [12] = "item:4" }
    ns.Items.Forget()
    suite.check("one ring short is not", GearSets:Wearing() == nil)
    sets[95] = nil
    ns.charDB.gearSetsMade = kept
end

-- Two rings alike: one worn and one in the bags is not the whole set.
do
    ITEMS["item:30"] = { loc = "INVTYPE_FINGER", class = ARMOR, subclass = MISC, stats = Ret(20) }
    ITEMS["item:31"] = { loc = "INVTYPE_FINGER", class = ARMOR, subclass = MISC, stats = Ret(1) }
    local bags = { "item:3", "item:4", "item:12", "item:30", false, false }
    Wear({ [16] = "item:1", [5] = "item:11", [11] = "item:31", [12] = "item:30" }, bags)
    suite.check("the second ring waits in the bags: not saved", Calls() == "")
    Wear({ [16] = "item:1", [5] = "item:11", [11] = "item:30", [12] = "item:31" }, bags)
    suite.check("nor on the other finger", Calls() == "")
    Wear({ [16] = "item:1", [5] = "item:11", [11] = "item:30", [12] = "item:30" },
        { "item:3", "item:4", "item:12", "item:31", false, false })
    got = Calls()
    suite.check("both on, saved", got:find("BT - Retribution", 1, true) ~= nil, got)
end

-- The sets shown after Switch Gear's first look: it is told once.
do
    local told, changed = 0, ns.SwitchGear.Changed
    ns.SwitchGear.Changed = function() told = told + 1 end
    GearSets.wearing = nil
    GearSets:Look()
    GearSets:Look()
    ns.SwitchGear.Changed = changed
    suite.check("Switch Gear hears once that a set is on", told == 1 and GearSets.wearing == "main", tostring(told))
end

-- Switched off, a set deleted, switched on: it is made again, and Switch
-- Gear hears of both clicks.
do
    local told, changed = 0, ns.SwitchGear.Changed
    ns.SwitchGear.Changed = function(...) told = told + 1 return changed(...) end
    GearSets:SetOn(false)
    suite.check("Switch Gear hears the switch go off", told > 0)
    sets[ByName("BT - Retribution")] = nil
    Fire("EQUIPMENT_SETS_CHANGED")
    suite.check("off, nothing is made", Calls() == "")
    told = 0
    GearSets:SetOn(true)
    got = Calls()
    suite.check("on again, the deleted set is made", got == "create BT - Retribution", got)
    suite.check("and Switch Gear hears it", told > 0)
    ns.SwitchGear.Changed = changed
end

-- Off again.
GearSets:SetOn(false)
suite.check("off, no set is ours to let go of", GearSets:LetsGo(ByName("BT - Protection"), 999) == false)

-- 9.
suite.check("the game is never asked where set pieces are", whereAsked == 0)

-- 10.
for class, specs in pairs(ns.Weights.SPECS) do
    for _, spec in ipairs(specs.order or {}) do
        local name = GearSets.NameFor(ns.Weights:SpecName(class, spec))
        suite.check(name .. " fits", #name <= 16 and name:find("^BT ?%- ?%a") ~= nil)
    end
end
suite.check("a long name keeps every letter", GearSets.NameFor("Beast Mastery") == "BT-Beast Mastery"
    and GearSets.NameFor("Fury") == "BT - Fury")
suite.check("letters are never cut in half", GearSets.NameFor("Повелитель зверей") == "BT-Повелитель зв",
    GearSets.NameFor("Повелитель зверей"))

_G.C_EquipmentSet, _G.GetInventoryItemID, _G.GetInventoryItemTexture, _G.GetTime = nil, nil, nil, nil
suite.done()
