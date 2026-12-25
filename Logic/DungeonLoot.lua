-- Dungeon Loot (the owner said build it, 2026-10-22, from a mockup): what
-- each dungeon's bosses drop, with the pieces that are upgrades for the
-- character playing marked by how much. UI/DungeonLootWindow.lua draws it.
--
-- The drops are the data's: a Classic boss's from an item's `d` list in
-- Sources.ITEMS, Forever's own from Sources.FOREVER (what was seen drop
-- there, its rate winning). A dungeon's are laid out once, the first time
-- its list shows. Each item is judged by Compare:Judge through the
-- finder's kept verdicts, so a list is cheap to draw again; an item the
-- client has not loaded is asked for, and the window draws again when it
-- comes in.
--
-- A Forever dungeon also lists every boss the Forever client's game tables
-- name for it (Data/ForeverBosses.lua), in the game's order, so a boss
-- nobody has seen drop gear yet still has a line of its own.

local _, ns = ...

local DL = ns.NewModule("DungeonLoot")
local L = ns.L

-- The armor chips, by the client's armor subclass.
DL.ARMOR = { cloth = 1, leather = 2, mail = 3 }
-- The stat chips, by the stat the item's stats name.
DL.STATS = {
    strength = "ITEM_MOD_STRENGTH_SHORT", agility = "ITEM_MOD_AGILITY_SHORT",
    stamina = "ITEM_MOD_STAMINA_SHORT", intellect = "ITEM_MOD_INTELLECT_SHORT",
    spirit = "ITEM_MOD_SPIRIT_SHORT",
}
-- Items asked of the server each time a dungeon's list is laid out.
DL.ASK = 30

local function Sources()
    return ns.Sources
end

--- How many items drop in each dungeon: { counts = { [key] = n }, drops =
--- { [key] = what DL:Drops laid out } }. Read once; no drop is laid out for
--- a dungeon until its list is asked for.
function DL:Index()
    if self.index then return self.index end
    local S = Sources()
    local counts = {}
    if not S then return { counts = counts, drops = {} } end
    local bosses, forever, items = S.BOSSES or {}, S.FOREVER or {}, S.ITEMS or {}
    -- The item last counted in each dungeon, so two bosses with the same
    -- drop count it once.
    local last = {}
    local function Count(key, itemID)
        if last[key] == itemID then return end
        last[key] = itemID
        counts[key] = (counts[key] or 0) + 1
    end
    local function CountSeen(itemID, seen)
        if type(seen) ~= "table" then return end
        for i = 1, #seen do
            local drop = seen[i]
            local key = type(drop) == "table" and drop[1] and drop[2]
            if key and last[key] ~= itemID then Count(key, itemID) end
        end
    end
    for itemID, item in pairs(items) do
        local drops = type(item) == "table" and item.d
        if type(drops) == "table" then
            for i = 1, #drops, 2 do
                local boss = bosses[drops[i]]
                if type(boss) == "table" and boss[1] and boss[2] then Count(boss[2], itemID) end
            end
        end
        if forever[itemID] then CountSeen(itemID, forever[itemID]) end
    end
    for itemID, seen in pairs(forever) do
        if items[itemID] == nil then CountSeen(itemID, seen) end
    end
    self.index = { counts = counts, drops = {} }
    return self.index
end

--- One dungeon's drops: { [itemID] = { boss, dungeon, chance } }. A drop
--- seen in game is the data's own row, not a copy of it. Laid out once,
--- when first asked for.
function DL:Drops(key)
    local index = self:Index()
    local list = index.drops[key]
    if list or not index.counts[key] then return list or {} end
    list = {}
    local S = Sources()
    local function Add(itemID, boss, chance, row)
        if not boss then return end
        local kept = list[itemID]
        chance = tonumber(chance) or 0
        local better = kept and chance > (tonumber(kept[3]) or 0)
        if not kept or (row and kept.classic) or (better and (row == nil) == (kept.classic == true)) then
            list[itemID] = row or { boss, key, chance, classic = true }
        end
    end
    local bosses = S.BOSSES or {}
    for itemID, item in pairs(S.ITEMS or {}) do
        local drops = type(item) == "table" and item.d
        if type(drops) == "table" then
            for i = 1, #drops, 2 do
                local boss = bosses[drops[i]]
                if type(boss) == "table" and boss[2] == key then Add(itemID, boss[1], drops[i + 1]) end
            end
        end
    end
    for itemID, seen in pairs(S.FOREVER or {}) do
        for i = 1, type(seen) == "table" and #seen or 0 do
            local drop = seen[i]
            if type(drop) == "table" and drop[2] == key then Add(itemID, drop[1], drop[3], drop) end
        end
    end
    index.drops[key] = list
    return list
end

--- A Forever dungeon's bosses in the game's order, or an empty list.
function DL:Bosses(key)
    local list = ns.FOREVER_BOSSES and ns.FOREVER_BOSSES[key]
    return type(list) == "table" and list or {}
end

--- A boss's name to match on: lower case, a leading "The " left off.
function DL.BossKey(name)
    if type(name) ~= "string" then return nil end
    local key = (name:lower():gsub("^the%s+", ""))
    return DL.SAME_BOSS[key] or key
end
-- Bosses whose drops are noted under another name than the game's list has.
DL.SAME_BOSS = { ["handler ashka"] = "war handler ashka", ["overseer mugg"] = "overlord mugg" }

--- The dungeons with drops for this side: { key, name, low, high, door,
--- raid, forever, count }, by level, raids after.
function DL:Dungeons(player)
    local S = Sources()
    local DQ = ns.DungeonQuests
    local list = {}
    local keys = {}
    for key, count in pairs(self:Index().counts) do keys[key] = count end
    for key in pairs(ns.FOREVER_BOSSES or {}) do keys[key] = keys[key] or 0 end
    for key, count in pairs(keys) do
        local row = S and S.DUNGEONS and S.DUNGEONS[key]
        local side = type(row) == "table" and row[5] or ""
        local dungeon = DQ and DQ.Dungeon(key)
        if dungeon and (side == "" or not player or side == player.faction) then
            dungeon.count = count
            list[#list + 1] = dungeon
        end
    end
    table.sort(list, function(a, b)
        if (a.raid or false) ~= (b.raid or false) then return not a.raid end
        local x, y = tonumber(a.low) or 999, tonumber(b.low) or 999
        if x ~= y then return x < y end
        return a.name < b.name
    end)
    return list
end

local function Link(itemID)
    return ("item:%d"):format(itemID)
end

--- Is a piece the armor chip asks for? Cloth, leather and mail chips leave
--- out other body armor; cloaks, jewelry, shields and weapons always stay.
function DL.ArmorMatches(info, armor)
    if not armor or armor == "all" then return true end
    if not info or info.classID ~= 4 or info.equipLoc == "INVTYPE_CLOAK" then return true end
    local sub = info.subclassID
    if sub == nil or sub < 1 or sub > 4 then return true end
    return sub == DL.ARMOR[armor]
end

--- Does a piece give the stat the chip asks for? Nil while its stats have
--- not come in.
function DL.StatMatches(link, stat)
    if not stat or stat == "all" then return true end
    local stats = ns.Items and ns.Items:Stats(link)
    if not stats then return nil end
    return (tonumber(stats[DL.STATS[stat]]) or 0) > 0
end

--- What the slot column says: "Legs, Leather" for body armor, the weapon's
--- kind for a weapon, else the slot.
function DL.SlotText(link, info)
    if not info then return "" end
    local slot = rawget(_G, info.equipLoc)
    slot = type(slot) == "string" and slot or ""
    local okInfo, _, _, _, _, _, _, subType = pcall(function()
        local get = _G.C_Item and _G.C_Item.GetItemInfo or _G.GetItemInfo
        return get(link)
    end)
    subType = okInfo and type(subType) == "string" and subType or nil
    if info.classID == 2 and subType then return subType end
    if info.classID == 4 and info.equipLoc ~= "INVTYPE_CLOAK" and subType
        and (info.subclassID or 0) >= 1 and (info.subclassID or 0) <= 4 and slot ~= "" then
        return L.Format("%s, %s", slot, subType)
    end
    return slot
end

--- One dungeon's rows for the chips picked: { rows = { { itemID, link,
--- boss, chance, slot, upgrade, gain (whole percent or nil), result, owned
--- ("bags" or "bank" when you have it already) } },
--- shown, waiting, upgrades }. Rows come best first: upgrades by gain, an
--- empty slot's ahead of any, then the rest by name. With no chip picked, a
--- Forever boss no drop names yet follows as a row of its own (`bossOnly`,
--- `order` its place in the game's list); `shown` counts only the items.
function DL:Rows(key, armor, stat, upgradesOnly)
    local items = self:Drops(key)
    local Finder, Compare = ns.Finder, ns.Compare
    local judged = Finder and Finder:Judged()
    -- A drop owned already is no upgrade to go and get: its row says
    -- where it is instead (Finder:Owned).
    local owned = Finder and Finder.Owned and Finder:Owned() or {}
    -- A raid not open yet (Finder.RAIDS_NOT_OPEN) still lists its loot to
    -- browse, but nothing in it is an upgrade to go and get.
    local closed = Finder and Finder.RAIDS_NOT_OPEN and Finder.RAIDS_NOT_OPEN[key] or false
    local rows, waiting, upgrades, asked = {}, 0, 0, 0
    local dropped = {}
    for _, drop in pairs(items) do
        local bossKey = DL.BossKey(drop[1])
        if bossKey then dropped[bossKey] = true end
    end
    for itemID, drop in pairs(items) do
        local link = Link(itemID)
        local info = ns.Items and ns.Items:Info(link)
        local gear = info and Compare and Compare.SLOTS[info.equipLoc]
        if info == nil or (gear and Finder and not Finder:IsCached(itemID)) then
            waiting = waiting + 1
            if Finder and asked < DL.ASK and Finder:Request(itemID) then asked = asked + 1 end
        elseif gear and DL.ArmorMatches(info, armor) then
            local statOK = DL.StatMatches(link, stat)
            if statOK == nil then
                waiting = waiting + 1
            elseif statOK then
                local result
                if Finder and judged then
                    local _, ok, judgedResult = Finder:JudgeOnce(judged, itemID)
                    result = ok and judgedResult or nil
                end
                local where = owned[itemID]
                local upgrade = not closed and not where and result ~= nil
                    and Compare.WearableUpgrade(result) == true
                if upgrade then upgrades = upgrades + 1 end
                -- An upgrade only for the Off Spec (Logic/OffSpec.lua): shown
                -- in blue, after the Main Spec's.
                local offUpgrade, offGain = false, nil
                if not closed and not upgrade and not where and ns.OffSpec and ns.OffSpec:On() then
                    local _, okOff, offResult = ns.OffSpec:JudgeOnce(itemID)
                    if okOff and Compare.WearableUpgrade(offResult) then
                        offUpgrade, offGain = true, Finder.Shown(offResult)
                    end
                end
                if upgrade or offUpgrade or not upgradesOnly then
                    local row = {
                        itemID = itemID, link = link, boss = drop[1], chance = tonumber(drop[3]) or 0,
                        slot = DL.SlotText(link, info), upgrade = upgrade, result = result,
                        name = DL.NameOf(itemID),
                    }
                    -- What most drops lack is left out: a field set to
                    -- nothing takes room too.
                    if upgrade then row.gain = Finder.Shown(result) end
                    if offUpgrade then row.offUpgrade, row.offGain = true, offGain end
                    if where then row.owned = where end
                    rows[#rows + 1] = row
                end
            end
        end
    end
    local shown = #rows
    if (not armor or armor == "all") and (not stat or stat == "all") and not upgradesOnly then
        for order, boss in ipairs(self:Bosses(key)) do
            if not dropped[DL.BossKey(boss)] then
                rows[#rows + 1] = { bossOnly = true, boss = boss, order = order,
                    name = "", slot = "", upgrade = false, itemID = 0 }
            end
        end
    end
    table.sort(rows, DL.Best)
    return { rows = rows, shown = shown, waiting = waiting, upgrades = upgrades }
end

--- The item's name from the client, or "" while it is on its way.
function DL.NameOf(itemID)
    local ok, name = pcall(function()
        local get = _G.C_Item and _G.C_Item.GetItemNameByID
        local value = get and get(itemID)
        if type(value) ~= "string" then value = (_G.GetItemInfo and _G.GetItemInfo(itemID)) end
        return type(value) == "string" and value or nil
    end)
    return ok and name or ""
end

--- Best first: upgrades before the rest, an empty slot's first, then the
--- biggest gain; then by name. Bosses with no drops seen come last, in
--- the game's order.
function DL.Best(a, b)
    if (a.bossOnly or false) ~= (b.bossOnly or false) then return not a.bossOnly end
    if a.bossOnly then return a.order < b.order end
    if a.upgrade ~= b.upgrade then return a.upgrade end
    if a.upgrade then
        if (a.gain == nil) ~= (b.gain == nil) then return a.gain == nil end
        if a.gain ~= b.gain then return a.gain > b.gain end
    end
    if (a.offUpgrade or false) ~= (b.offUpgrade or false) then return a.offUpgrade == true end
    if a.offUpgrade then
        if (a.offGain == nil) ~= (b.offGain == nil) then return a.offGain == nil end
        if a.offGain ~= b.offGain then return a.offGain > b.offGain end
    end
    if a.name ~= b.name then return a.name < b.name end
    return a.itemID < b.itemID
end

--- A sorted copy by a column (item, slot, boss, gain), flipped on a second
--- click; nil key keeps best first.
function DL.SortRows(rows, key, flip)
    if not key then return rows end
    local function Value(row)
        if key == "item" then return row.name ~= "" and row.name or nil end
        if key == "slot" then return row.slot ~= "" and row.slot or nil end
        if key == "boss" then return row.boss end
        if key == "gain" then
            return row.gain or (row.upgrade and math.huge) or row.offGain or (row.offUpgrade and 100000) or nil
        end
    end
    local keyed = {}
    for index, row in ipairs(rows) do keyed[index] = { row = row, index = index, value = Value(row) } end
    table.sort(keyed, function(a, b)
        if a.value ~= b.value then
            if a.value == nil then return false end
            if b.value == nil then return true end
            if key == "gain" then return a.value > b.value end
            return a.value < b.value
        end
        return a.index < b.index
    end)
    local sorted = {}
    for index, entry in ipairs(keyed) do sorted[index] = entry.row end
    if flip then
        local flipped = {}
        for index = #sorted, 1, -1 do flipped[#flipped + 1] = sorted[index] end
        sorted = flipped
    end
    return sorted
end

--- Where the dungeon's door is, for the arrow and the map pin: the spot
--- learned walking in (DungeonDoors), else only the zone. Nil when the data
--- names no door.
function DL.Door(dungeon)
    if not (dungeon and dungeon.door) then return nil end
    local place = { zone = dungeon.door, name = dungeon.name }
    if ns.DungeonDoors then ns.DungeonDoors:Fill(place, dungeon.name) end
    return place
end

--- The quest arrow to the door.
function DL:Follow(dungeon)
    local place = DL.Door(dungeon)
    local arrow = ns.QuestArrow
    if not (place and arrow and arrow.AimAtQuest) then return false end
    local ok, aimed = pcall(arrow.AimAtQuest, arrow, nil, dungeon.name, place)
    return ok and aimed == true
end

--- The game's map pin on the door.
function DL:ShowTheWay(dungeon)
    local place = DL.Door(dungeon)
    if not (place and ns.Waypoints) then return false end
    local ok, shown = pcall(ns.Waypoints.Show, ns.Waypoints, place, dungeon.name)
    return ok and shown == true
end

-- The Dungeons tab (UI/DungeonsTab.lua) lists them.
ns.RegisterCommand("loot", L["what each dungeon drops, with your upgrades"], function()
    if ns.DungeonsTab then ns.DungeonsTab:Open() end
end)
