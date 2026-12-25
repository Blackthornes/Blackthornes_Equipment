-- Smaller wrong answers found by the code review of 2026-12-24.
--
-- 1. Gear that needs a crafting skill you lack could be followed from a row
--    in Find Upgrades, My Gear and Gear Road.
-- 2. Also Good offered a faction's gear with the Reputation box off, and
--    kept rows from a box just turned off.
-- 3. The gear rating kept counting an upgrade after it was ignored.
-- 4. The quest chain chip stayed "not met" after the chain was done.
-- 5. The Done list showed one upgrade twice.
-- 6. Put Them On, stopped halfway by a fight, put the old weapon back on.
-- 7. Why It's Better showed hit past the cap for a second copy of a ring.
-- 8. A tooltip read while its lines were secret was kept all session.
-- 9. Weapon trainers' cities and ignored weapon types read in English.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("smallbugs")

local WEAPON, ARMOR, LEATHER = 2, 4, 2
local class, classFile = "Hunter", "HUNTER"
local function Load(worn, bags, items, level, locale)
    local ns = env.Load(locale)
    _G.UnitClass = function() return class, classFile, 1 end
    _G.UnitFactionGroup = function() return "Alliance", "Alliance" end
    _G.UnitRace = function() return "Human", "Human", 1 end
    _G.InCombatLockdown = function() return false end
    _G.C_TooltipInfo = nil
    _G.GetTime = nil
    env.InstallItems(items, worn, { [0] = bags }, level or 60)
    return ns
end
local function Agi(n) return { ITEM_MOD_AGILITY_SHORT = n } end
local function Enable(ns)
    for _, module in ipairs(ns.moduleOrder) do if module.OnEnable then module:OnEnable() end end
end

--------------------------------------------------------------------------------
-- 1. Gear that waits on a crafting skill to wear it
--------------------------------------------------------------------------------

local GOGGLES = {
    ["item:800"] = { loc = "INVTYPE_HEAD", class = ARMOR, subclass = LEATHER, stats = Agi(5), bind = 0 },
    ["item:1101"] = { loc = "INVTYPE_HEAD", class = ARMOR, subclass = LEATHER, stats = Agi(12), bind = 0 },
}
local ns = Load({ [1] = "item:800" }, {}, GOGGLES, 20)
local S = ns.Sources
ns.Crafts.ITEMS = { [1101] = { 202, 90, 3934, 0, 15, 0, 0, 0, m = {}, w = { 202, 245 } } }
ns.RollData.ITEMS = {}
S.ZONES = { [12] = "Elwynn Forest" }
S.NPCS = { [1] = { "Corina Steele", 12, 41.5, 65.9, "A" } }
S.QUESTS, S.DUNGEONS, S.BOSSES, S.FOREVER = {}, {}, {}, {}
S.ITEMS = { [1101] = { 15, 15, 0, 0, 100, v = { 1, 0 } } }
Enable(ns)
local Quest = ns.UpgradeQuest
local function Refused(where, pick)
    suite.check(where .. ": the row holds the goggles", pick and pick.itemID == 1101, pick and pick.itemID)
    local can, why = Quest.CanFollow(pick)
    suite.check(where .. ": they can't be followed", not can and (why or ""):find("245 to wear", 1, true) ~= nil,
        why or "followed")
end
ns.Finder:Scan()
ns.UI:Show()
ns.GearWindow:ShowTab("find")
local function RowPick(rows)
    for _, row in ipairs(rows) do
        local pick = rawget(row, "pick")
        if pick then return pick end
    end
end
Refused("Find Upgrades", RowPick(ns.FindUpgrades.rows))
local whole = ns.Finder.latest.all[1][1]
local row = ns.MyGear:BuildRow(1)
ns.MyGear:FillRow(row, { pick = whole }, 300)
Refused("My Gear", rawget(row, "pick"))
ns.GearWindow:ShowTab("gear")
ns.MyGear:SetView("road")
row = ns.GearRoad:BuildRow(1)
ns.GearRoad:FillRow(row, { pick = whole, name = "Head" }, 1, 900, 100)
Refused("Gear Road", rawget(row, "pick"))
local theirs = ns.InspectGear.Upgrades({ [1] = "item:1101" })
Refused("Other Players' Gear", theirs[1])

--------------------------------------------------------------------------------
-- 2. and 3. Also Good and the gear rating follow the boxes and Ignore
--------------------------------------------------------------------------------

ns = Load({}, {}, {})
Quest = ns.UpgradeQuest
local vendor = { kind = "vendor", name = "Somebody", zone = "Orgrimmar" }
local quests = { kind = "quest", name = "Somewhere", questID = 7, zone = "Orgrimmar" }
local list = {}
for id = 1, 4 do
    list[id] = { itemID = id, link = "item:" .. id, gain = 5, sources = { id == 4 and quests or vendor },
        result = { slot = 5, percent = 10, verdict = "upgrade" } }
end
list[2].rep = { faction = "Somebody", standing = "Honored" }
ns.Finder.latest = { all = { [5] = list }, slots = { [5] = list }, waiting = 0,
    player = { zone = "Orgrimmar", level = 60 } }
local function Also()
    local ids = {}
    for _, also in ipairs(Quest:AlsoGood({ itemID = 1, link = "item:1", slot = 5 })) do
        ids[#ids + 1] = also.pick.itemID
    end
    return table.concat(ids, ",")
end
suite.check("Also Good starts with the next two", Also() == "2,3", Also())
ns.db.finderSourcesOff = { rep = true }
suite.check("the Reputation box off: no gear a faction sells", Also() == "3,4", Also())
ns.db.finderSourcesOff = { vendor = true }
suite.check("the Vendor box off: only the quest's piece", Also() == "4", Also())
ns.db.finderSourcesOff = nil
suite.check("the boxes back on bring them back", Also() == "2,3", Also())
Quest:Ignore(2)
suite.check("one ignored", Also() == "3,4", Also())
Quest:Skipped()[2], Quest:Skipped()[3] = nil, true
suite.check("another ignored in its place", Also() == "2,4", Also())
Quest:RestoreAll()

list = { list[1] }
ns.Finder.latest = { all = { [5] = list }, slots = { [5] = list }, waiting = 0,
    player = { zone = "Orgrimmar", level = 60 } }
local before = Quest:GearRating()
suite.check("one upgrade waits", before.waiting == 1, before.waiting)
Quest:Ignore(1)
suite.check("ignored, none do", Quest:GearRating().waiting == 0, Quest:GearRating().waiting)
suite.check("the same answer is kept while nothing changes", Quest:GearRating() == Quest:GearRating())
Quest:Restore(1)
suite.check("restored, it waits again", Quest:GearRating().waiting == 1, Quest:GearRating().waiting)

--------------------------------------------------------------------------------
-- 4. The quest chain chip
--------------------------------------------------------------------------------

local left = { { questID = 6 } }
ns.Finder.Chain = function() return left end
local chained = { itemID = 1, link = "item:1", slot = 5,
    source = { kind = "quest", questID = 7, chain = 1, zone = "Orgrimmar" } }
local function ChainMet()
    for _, chip in ipairs(Quest:Chips(chained)) do
        if chip.text:find("quest chain", 1, true) then return chip.met end
    end
end
suite.check("the chain is still to do", ChainMet() == false, tostring(ChainMet()))
left = {}
suite.check("done, the chip says so", ChainMet() == true, tostring(ChainMet()))
suite.check("the chips are kept while nothing changes", Quest:Chips(chained) == Quest:Chips(chained))

--------------------------------------------------------------------------------
-- 5. The Done list
--------------------------------------------------------------------------------

local DAY = 86400
ns.charDB.upgradeQuestDoneList = { { itemID = 9, link = "item:9", done = 10 * DAY + 3 } }
ns.Tracking.Done = function()
    return { { itemID = 9, link = "item:9", done = 10 * DAY - 2 }, { itemID = 8, link = "item:8", done = 10 * DAY },
        { itemID = 9, link = "item:9", done = 3 * DAY } }
end
local done = {}
for _, line in ipairs(ns.QuestTab.DoneLines()) do done[#done + 1] = line.itemID end
suite.check("noted twice in one day, listed once; a week before, listed again",
    table.concat(done, ",") == "9,8,9", table.concat(done, ","))

--------------------------------------------------------------------------------
-- 6. Put Them On, with a fight in the middle
--------------------------------------------------------------------------------

class, classFile = "Paladin", "PALADIN"
local function Str(n) return { ITEM_MOD_STRENGTH_SHORT = n } end
local ARMS = {
    ["item:1"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = 8, stats = Str(30) },
    ["item:3"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = 7, stats = Str(14) },
    ["item:4"] = { loc = "INVTYPE_SHIELD", class = ARMOR, subclass = 6, stats = Str(20) },
    ["item:6"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = 7, stats = Str(2) },
}
local fighting, timers, equipped = false, {}, {}
local function Arms(bags)
    ns = Load({ [16] = "item:1" }, bags, ARMS, 40)
    timers, equipped, fighting = {}, {}, false
    _G.InCombatLockdown = function() return fighting end
    _G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    _G.C_Item.EquipItemByName = function(link, slot)
        equipped[#equipped + 1] = slot .. "=" .. link
        for index, held in pairs(env.bags[0]) do
            if held == link then env.bags[0][index] = env.worn[slot] or false end
        end
        env.worn[slot] = link
        -- A two-hander takes the off hand's piece off.
        if link == "item:1" and env.worn[17] then
            table.insert(env.bags[0], env.worn[17])
            env.worn[17] = nil
        end
    end
    ns.BackupWeapons:Forget()
    return ns.BackupWeapons
end
local function RunTimers()
    for _ = 1, 10 do
        local due = timers
        timers = {}
        for _, fn in ipairs(due) do fn() end
    end
end
local Backup = Arms({ "item:3", "item:4" })
suite.check("Put Them On starts", Backup:PutOn() == true and equipped[1] == "16=item:3", equipped[1])
fighting = true
RunTimers()
suite.check("in the fight the rest waits", #equipped == 1, table.concat(equipped, " "))
Backup:PutOn()
Backup:Forget()
fighting = false
Backup:FightOver()
RunTimers()
suite.check("after it the off hand goes on, not the old two-hander",
    env.worn[16] == "item:3" and env.worn[17] == "item:4", table.concat(equipped, " "))
Backup:Forget()
Backup:FightOver()
RunTimers()
suite.check("the next fight's end does nothing", #equipped == 2, table.concat(equipped, " "))

Backup = Arms({ "item:3", "item:4", "item:6" })
fighting = true
Backup:PutOn()
-- Swapped by hand while it waits.
env.worn[16], env.bags[0][3] = "item:6", "item:1"
Backup:Forget()
fighting = false
Backup:FightOver()
RunTimers()
suite.check("a swap by hand while it waits: still the set asked for",
    env.worn[16] == "item:3" and env.worn[17] == "item:4", table.concat(equipped, " "))

-- All on, a fight before the last look: the set is done, not waiting.
Backup = Arms({ "item:3", "item:4" })
Backup:PutOn()
local last = timers
timers = {}
for _, fn in ipairs(last) do fn() end
fighting = true
RunTimers()
_G.C_Item.EquipItemByName("item:1", 16)
fighting = false
Backup:FightOver()
RunTimers()
suite.check("a set already on is left alone after the fight", env.worn[16] == "item:1", table.concat(equipped, " "))

-- Stopped halfway, and the two-hander put back on by hand in the fight.
Backup = Arms({ "item:3", "item:4" })
Backup:PutOn()
fighting = true
RunTimers()
_G.C_Item.EquipItemByName("item:1", 16)
fighting = false
Backup:FightOver()
RunTimers()
suite.check("the old weapon put back mid-fight: the main hand goes on again before the off hand",
    table.concat(equipped, " ") == "16=item:3 16=item:1 16=item:3 17=item:4", table.concat(equipped, " "))

-- A level gained in that fight: every link carries the level, so the piece
-- already on reads differently from the one kept.
local function At(id, level) return "item:" .. id .. "::::::::" .. level .. ":::::" end
for _, id in ipairs({ 3, 4 }) do
    for _, level in ipairs({ 40, 41 }) do ARMS[At(id, level)] = ARMS["item:" .. id] end
end
Backup = Arms({ At(3, 40), At(4, 40) })
Backup:PutOn()
fighting = true
RunTimers()
env.worn[16] = At(3, 41)
for index, held in pairs(env.bags[0]) do
    if held == At(4, 40) then env.bags[0][index] = At(4, 41) end
end
fighting = false
Backup:FightOver()
RunTimers()
suite.check("a level gained in the fight: the off hand still goes on, the main hand is left alone",
    #equipped == 2 and (env.worn[17] or ""):find("item:4", 1, true) ~= nil, table.concat(equipped, " "))

-- Two copies of a shield, one enchanted: a link kept from a level ago still
-- finds the right one, though the plain one comes first.
do
    local function Shield(enchant, level) return "item:4:" .. enchant .. ":::::::" .. level .. ":::::" end
    for _, enchant in ipairs({ "", "77" }) do ARMS[Shield(enchant, 41)] = ARMS["item:4"] end
    Arms({ Shield("", 41), Shield("77", 41) })
    local _, slot = ns.Wear.Find(Shield("77", 40))
    suite.check("a link from a level ago finds its own copy", slot == 2, slot)
    _, slot = ns.Wear.Find(Shield("88", 40))
    suite.check("and with none left, one of the same item", slot == 1, slot)
end

Backup = Arms({ "item:3", "item:4" })
fighting = true
Backup:PutOn()
env.bags[0][1] = false
fighting = false
Backup:FightOver()
RunTimers()
suite.check("a piece gone while it waits: nothing goes on", #equipped == 0, table.concat(equipped, " "))

--------------------------------------------------------------------------------
-- 7. Hit past the cap on a second copy
--------------------------------------------------------------------------------

class, classFile = "Rogue", "ROGUE"
local function Ring(hit, agility)
    return { loc = "INVTYPE_FINGER", class = ARMOR, subclass = 0, bind = 0,
        stats = { ITEM_MOD_HIT_MELEE_RATING_SHORT = hit, ITEM_MOD_AGILITY_SHORT = agility } }
end
ns = Load({ [11] = "item:1", [12] = "item:2" }, { "item:1" }, { ["item:1"] = Ring(20, 10), ["item:2"] = Ring(nil, 5) })
ns.charDB.spec = "combat"
ns.Weights:Changed()
ns.Compare.CurrentHit = function() return 50 end
local judged = ns.Compare:JudgeCarried("item:1")
suite.check("the second copy goes over the other ring", judged.slot == 12 and judged.verdict == "upgrade",
    tostring(judged.slot) .. " " .. tostring(judged.verdict))
local sum, hitShown = 0, false
for _, change in ipairs(ns.Compare:Why("item:1", judged)) do
    sum = sum + change.worth
    if change.key == "hit" then hitShown = true end
end
suite.check("the words add up to the verdict's gain", math.abs(sum - (judged.score - judged.against)) < 1e-6,
    ("%.2f, not %.2f"):format(sum, judged.score - judged.against))
suite.check("and hit past the cap has no line", not hitShown)

--------------------------------------------------------------------------------
-- 8. A tooltip read while its lines are secret
--------------------------------------------------------------------------------

class, classFile = "Mage", "MAGE"
ns = Load({}, {}, {})
local now, reads, secret = 1000, 0, true
_G.GetTime = function() return now end
-- A value the game won't let an addon read raises when it is touched.
local LINES = { "Azure Silk Pants", false, "Equip: Increases damage done by Frost spells and effects by up to 10.",
    "Classes: Mage" }
local function Tip()
    reads = reads + 1
    local lines = {}
    for index, text in ipairs(LINES) do
        lines[index] = {}
        if text then
            if secret and index > 1 then
                lines[index] = setmetatable({}, { __index = function() error("secret value") end })
            else
                lines[index].leftText = text
            end
        end
    end
    return { lines = lines }
end
_G.C_TooltipInfo = { GetHyperlink = Tip, GetItemByID = Tip }
local Items = ns.Items
suite.check("unreadable lines give no school damage", next(Items:SchoolDamage("item:7::::1") or {}) == nil)
suite.check("it is not called known", not Items:SchoolDamageKnown("item:7::::1"))
suite.check("nor a Classes line", not Items:ClassesOnTooltip(7))
reads = 0
Items:SchoolDamage("item:7::::1")
Items:ClassesOnTooltip(7)
suite.check("asked again at once, the tooltip is not read again", reads == 0, reads)
secret, now = false, now + 120
suite.check("later the school damage is read", (Items:SchoolDamage("item:7::::1") or {}).frostDamage == 10,
    tostring((Items:SchoolDamage("item:7::::1") or {}).frostDamage))
local classes = Items:ClassesOnTooltip(7)
suite.check("and the Classes line", classes and classes.mage == true, tostring(classes))
reads, now = 0, now + 120
Items:SchoolDamage("item:7::::1")
Items:ClassesOnTooltip(7)
suite.check("read whole, they are kept (a line with no words counts as read)",
    reads == 0 and Items:SchoolDamageKnown("item:7::::1"), reads)
_G.C_TooltipInfo = nil

--------------------------------------------------------------------------------
-- 9. Cities and weapon types in the player's language
--------------------------------------------------------------------------------

class, classFile = "Krieger", "WARRIOR"
ns = Load({ [16] = "item:1" }, { "item:3" }, {
    ["item:1"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = 1, stats = Str(10) },
    ["item:3"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = 10, stats = Str(30) },
}, 40, "deDE")
_G.UnitFactionGroup = function() return "Horde" end
_G.IsPlayerSpell = function(id) return id == 196 or id == 197 end
_G.C_Spell = { GetSpellName = function(id) return id == 227 and "Stäbe" or nil end }
ns.Waypoints.ShowZone = function(zone) return ({ ["Thunder Bluff"] = "Donnerfels" })[zone] or zone end
Enable(ns)
local function German(label, text)
    text = tostring(text)
    suite.check(label .. " names the city in the player's words",
        text:find("Donnerfels", 1, true) ~= nil and not text:find("Thunder Bluff", 1, true), text)
end
German("the weapon master line", (ns.WeaponSkills:Describe("item:3")))
German("the Learn line", ns.Tooltip.TrainerAnswer("item:3"))
local aimed
ns.QuestArrow.AimAtQuest = function(_, _, _, place) aimed = place end
ns.WeaponSkills.MasterOf = function()
    return { name = "Ansekhwa", zone = "Thunder Bluff", x = 40, y = 62, skill = "Stäbe" }
end
env.chat = {}
ns.WeaponSkills:ShowMasterOf(10)
German("the chat line", env.ChatText())
suite.check("the arrow still gets the data's own zone", aimed and aimed.zone == "Thunder Bluff", aimed and aimed.zone)
local _, cities = ns.WeaponSkills:TrainerFor("item:3")
suite.check("and so do the lists other code reads", table.concat(cities, ","):find("Thunder Bluff", 1, true) ~= nil,
    table.concat(cities, ","))
ns.WeaponSkills:Ignore(10)
suite.check("ignored types are in the player's words", table.concat(ns.WeaponSkills:IgnoredNames(), ",") == "Stäbe",
    table.concat(ns.WeaponSkills:IgnoredNames(), ","))

suite.done()
