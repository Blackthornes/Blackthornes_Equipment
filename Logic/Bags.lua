-- Blackthornes Equipment -- Logic/Bags.lua
-- The bags you carry, and the bigger ones you can get (My Gear's bag row,
-- UI/MyGear.lua).
--
-- A bag is no gear: it has no score, and the finder never lists one. Here
-- the size decides, and nothing else. The smallest ordinary bag is the one
-- to replace, an empty bag slot counts as 0, and quivers, ammo pouches,
-- soul bags and bags for one trade are left alone.
--
-- Where a bag comes from: Data/Bags.lua (which are bags, who makes them,
-- the one a creature drops often), the quests that give one (Sources.BAGS,
-- noted by QuestLearn:Lay) and Tradeskills' last auction scan
-- (Logic/AuctionGear.lua). Nothing here is saved.

local _, ns = ...
local L = ns.L

local Bags = ns.NewModule("Bags")

local Items = ns.Items
local Finder = ns.Finder

-- A bag's item level says who it is meant for: most ask for no level.
-- One this far over the player's still counts as theirs.
Bags.LEVELS_OVER = 2
-- Rows in all, and how many of them are bags you already carry.
Bags.ROWS = 6
Bags.OWNED_ROWS = 3
-- How many bags for a higher level show when nothing else is bigger.
Bags.LATER_ROWS = 3

local CLASS_BAG, ANY_BAG = 1, 0
local INVENTORY_ID = { "C_Container.ContainerIDToInventoryID", "ContainerIDToInventoryID" }

local function IDOf(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

local function InCombat()
    return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

--- Is the row on My Gear wanted? Saved account wide as `showMyBags` (never
--- rename it), on until turned off.
function Bags:On()
    return not (ns.db and ns.db.showMyBags == false)
end

function Bags:SetOn(on)
    if not ns.db then return end
    ns.db.showMyBags = on and true or false
end

--------------------------------------------------------------------------------
-- What you carry
--------------------------------------------------------------------------------

--- Does this bag hold anything? False for a quiver, an ammo pouch, a soul
--- bag or a bag for one trade. One Data/Bags.lua has no row for is asked of
--- the game.
function Bags.Ordinary(itemID)
    if ns.BagData.ITEMS[itemID] then return true end
    local _, classID, subclassID = Items:Kind(itemID)
    return classID == CLASS_BAG and subclassID == ANY_BAG
end

--- The inventory slot a carried bag (1 to 4) is worn in, or nil.
function Bags.InventorySlot(bag)
    return tonumber((Items.Call(INVENTORY_ID, bag)))
end

--- The four bags carried and what they hold, or nil while the game can't
--- say: { bags = { { bag, invSlot, link, itemID, size, special } },
--- smallest = index, total }. A special bag is never the smallest and is
--- not in the total; an empty slot has size 0.
function Bags:Carried()
    local pack = Items:BagSize(0)
    if pack <= 0 then return nil end
    local out = { bags = {}, total = pack }
    for index = 1, 4 do
        local slot = Bags.InventorySlot(index)
        if not slot then return nil end
        local link = Items:WornNow(slot)
        local itemID = IDOf(link)
        local entry = { bag = index, invSlot = slot, link = link, itemID = itemID, size = 0 }
        if itemID then
            entry.special = not Bags.Ordinary(itemID)
            local row = ns.BagData.ITEMS[itemID]
            entry.size = Items:BagSize(index)
            if entry.size <= 0 then entry.size = row and row[1] or 0 end
            if not entry.special then out.total = out.total + entry.size end
        elseif Items:BagSize(index) > 0 then
            -- A bag is there but the game hasn't named it yet.
            return nil
        end
        out.bags[index] = entry
        if not entry.special and (not out.smallest or entry.size < out.bags[out.smallest].size) then
            out.smallest = index
        end
    end
    return out
end

--- Bags lying in the bags that hold more than `size`, biggest first, each
--- kind once: { { itemID, link, size } }.
function Bags:Owned(size)
    local owned, seen = {}, {}
    for bag = 0, 4 do
        for slot = 1, Items:BagSize(bag) do
            local link = Items:InBag(bag, slot)
            local itemID = IDOf(link)
            local row = itemID and ns.BagData.ITEMS[itemID]
            if row and not seen[itemID] and row[1] > size then
                seen[itemID] = true
                owned[#owned + 1] = { itemID = itemID, link = link, size = row[1] }
            end
        end
    end
    table.sort(owned, function(a, b)
        if a.size ~= b.size then return a.size > b.size end
        return a.itemID < b.itemID
    end)
    return owned
end

--------------------------------------------------------------------------------
-- Bigger bags to get
--------------------------------------------------------------------------------

-- The easiest first, among bags of one size.
local RANK = { made = 1, auction = 2, craft = 3, quest = 4, dungeon = 5 }

local function Rank(source)
    if source.kind == "craft" and (source.state == "known" or source.state == "alt") then return RANK.made end
    return RANK[source.kind] or 9
end

--- What a source costs in copper, or nil when it can't be told.
local function PriceOf(source)
    if source.kind == "auction" then return source.price end
    if source.kind == "craft" and not source.partial then return source.cost end
    return nil
end

--- Every place to get a bag now, or for a quest at `level`.
function Bags:Sources(itemID, player)
    local found = {}
    found[#found + 1] = ns.AuctionGear and ns.AuctionGear:Source(itemID)
    if ns.BagData.CRAFTS[itemID] and not Finder.CraftInClosedRaid(itemID) then
        found[#found + 1] = ns.Crafting and ns.Crafting:SourceFor(itemID, player, Finder.Band)
    end
    for _, questID in ipairs(ns.Sources.BAGS and ns.Sources.BAGS[itemID] or {}) do
        found[#found + 1] = (Finder:QuestSource(itemID, questID, player))
    end
    local drop = ns.BagData.DROPS[itemID]
    local dungeon = drop and ns.Sources.DUNGEONS[drop[2]]
    if dungeon and dungeon[2] <= player.level then
        found[#found + 1] = { kind = "dungeon", name = drop[1], dungeon = dungeon[1], minLevel = dungeon[2],
            maxLevel = dungeon[3], zone = dungeon[4], raid = dungeon[6] or false, chance = drop[3] }
    end
    return found
end

--- The one place a bag's row names: the auction house when it asks no more
--- than the materials do (a craft's words already say what buying costs),
--- else the easiest.
function Bags.Best(sources)
    local best, craft, auction
    for _, source in ipairs(sources) do
        if source.kind == "craft" then craft = source elseif source.kind == "auction" then auction = source end
        if not best or Rank(source) < Rank(best) then best = source end
    end
    if best == auction and craft then
        local cost = PriceOf(craft)
        if cost and auction.price and cost < auction.price then return craft end
    end
    return best
end

local function Before(a, b)
    if a.size ~= b.size then return a.size > b.size end
    local one, two = Rank(a.source), Rank(b.source)
    if one ~= two then return one < two end
    local price, other = PriceOf(a.source), PriceOf(b.source)
    if price ~= other then return (price or math.huge) < (other or math.huge) end
    return a.itemID < b.itemID
end

--- Leave out bags there is no reason to pick: the same kind of place gives
--- one as big for less, or a bigger one asks less than twice as much.
--- `list` is in order, biggest first. A bag you or an alt can make is always
--- worth its row, and so is a quest or a drop until one gives a bigger bag.
--- `size` is what a bag must beat: one that adds less than half of what the
--- biggest on sale adds is left out too.
local function Trim(list, size)
    -- What each costs to buy now, its row an auction one or not: a craft's
    -- words name that price too.
    local onSale, biggest = {}, size
    for _, pick in ipairs(list) do
        for _, source in ipairs(pick.sources) do
            if source.kind == "auction" and source.price then
                onSale[#onSale + 1] = { price = source.price, size = pick.size }
                biggest = math.max(biggest, pick.size)
            end
        end
    end
    local function Dear(pick, price)
        for _, other in ipairs(onSale) do
            if other.size >= pick.size and other.price < price then return true end
        end
        return false
    end
    -- The lowest price so far: of a bag there for the asking, and of any.
    local kept, kinds, sure, any, crafted, free = {}, {}, nil, nil, nil, nil
    for _, pick in ipairs(list) do
        local rank, price = Rank(pick.source), PriceOf(pick.source)
        local key = rank .. "/" .. pick.size
        local least = rank == RANK.craft and any or sure
        local keep = false
        if rank == RANK.quest or rank == RANK.dungeon then
            keep = not free or free == pick.size
            free = free or pick.size
        elseif not kinds[key] then
            if rank == RANK.made then
                keep = true
            elseif rank == RANK.auction and price and Dear(pick, price)
                or (pick.size - size) * 2 < biggest - size then
                keep = false
            elseif price then
                keep = not least or least.size == pick.size or price * 2 <= least.price
            else
                keep = (not crafted or crafted == pick.size) and (not sure or sure.size == pick.size)
            end
        end
        if keep then
            kept[#kept + 1] = pick
            kinds[key] = true
            local paid = price and { price = price, size = pick.size }
            if paid and (not any or price < any.price) then any = paid end
            if paid and rank ~= RANK.craft and (not sure or price < sure.price) then sure = paid end
            if pick.source.kind == "craft" then crafted = crafted or pick.size end
        end
    end
    return kept
end

--- Bags bigger than `size` to go and get: { { itemID, link, size, source,
--- sources, needs } }, the best first. Those for the player's level; a bag
--- for a higher level only when there are none, and `needs` is the level a
--- quest asks for. `have` is what is carried or worn already, by item ID;
--- `pass` is My Gear's filter (MyGear.Filter).
function Bags:Picks(size, player, have, pass)
    if not player then return {} end
    local now, later = {}, {}
    for itemID, row in pairs(ns.BagData.ITEMS) do
        if row[1] > size and not (row.u and have and have[itemID]) then
            local pick = { itemID = itemID, link = ("item:%d"):format(itemID), size = row[1], level = row[2] }
            pick.sources = self:Sources(itemID, player)
            if pass then pick.sources = pass(pick) end
            pick.source = Bags.Best(pick.sources)
            if pick.source then
                -- A quest or a dungeon open now is for this level, whatever
                -- level the bag has.
                local kind = pick.source.kind
                local mine = kind == "quest" or kind == "dungeon" or row[2] <= player.level + Bags.LEVELS_OVER
                local list = mine and now or later
                list[#list + 1] = pick
            else
                local quest = self:LaterQuest(itemID, player, pick, pass)
                if quest then later[#later + 1] = quest end
            end
        end
    end
    if now[1] then
        table.sort(now, Before)
        return Trim(now, size)
    end
    -- Nothing for this level: the nearest few that can be had and used
    -- already, and only with none of those the quests to come.
    local open = {}
    for _, pick in ipairs(later) do
        if not pick.needs then open[#open + 1] = pick end
    end
    if open[1] then later = open end
    table.sort(later, function(a, b)
        local one, two = a.needs or a.level, b.needs or b.level
        if one ~= two then return one < two end
        return Before(a, b)
    end)
    local near, seen = {}, {}
    for _, pick in ipairs(later) do
        -- One of a size from each kind of place is enough.
        local key = Rank(pick.source) .. "/" .. pick.size
        if #near < Bags.LATER_ROWS and not seen[key] then
            seen[key] = true
            near[#near + 1] = pick
        end
    end
    table.sort(near, Before)
    return near
end

--- A bag a quest gives at a higher level: `pick` with that quest and the
--- level it `needs`, or nil.
function Bags:LaterQuest(itemID, player, pick, pass)
    local lowest
    for _, questID in ipairs(ns.Sources.BAGS and ns.Sources.BAGS[itemID] or {}) do
        local quest = ns.Sources.QUESTS[questID]
        local opens = quest and tonumber(quest[2])
        if opens and opens > player.level and (not lowest or opens < lowest.opens) then
            lowest = { questID = questID, opens = opens }
        end
    end
    if not lowest then return nil end
    local then_ = {}
    for key, value in pairs(player) do then_[key] = value end
    then_.level = lowest.opens
    local source = Finder:QuestSource(itemID, lowest.questID, then_)
    if not source then return nil end
    -- The level goes on first: Only What I Can Get Now asks for it.
    pick.source, pick.sources, pick.needs = source, { source }, lowest.opens
    if pass then pick.sources = pass(pick) end
    if not pick.sources[1] then return nil end
    return pick
end

--- Everything My Gear shows, or nil when the row is off or the bags can't
--- be read: { bags, smallest, total, size, link, owned, picks, tone }.
--- `tone` is the arrow on the smallest: "good" for a bag to have now,
--- "warn" for one at a higher level.
function Bags:Read(pass)
    if not self:On() then return nil end
    local state = self:Carried()
    if not state then return nil end
    -- Four quivers: there is nothing to compare.
    local smallest = state.smallest and state.bags[state.smallest]
    state.owned, state.picks = {}, {}
    if not smallest then return state end
    state.link, state.size = smallest.link, smallest.size

    local have = {}
    for _, entry in ipairs(state.bags) do
        if entry.itemID then have[entry.itemID] = true end
    end
    local owned = self:Owned(smallest.size)
    for index, entry in ipairs(owned) do
        have[entry.itemID] = true
        if index <= Bags.OWNED_ROWS then state.owned[index] = entry end
    end
    -- A bag to go and get must beat the ones lying in the bags too.
    local best = math.max(smallest.size, owned[1] and owned[1].size or 0)
    local picks = self:Picks(best, Finder:Player(), have, pass)
    for index = 1, math.min(#picks, Bags.ROWS - #state.owned) do state.picks[index] = picks[index] end

    if state.owned[1] or (state.picks[1] and not state.picks[1].needs) then
        state.tone = "good"
    elseif state.picks[1] then
        state.tone = "warn"
    end
    return state
end

--- Where a bag comes from, in words, after its colored tag: a quest's level
--- is left out, and the two numbers of a map spot stay on one line. A cost
--- that knows only some of the materials is no price to pick a bag by.
function Bags.Where(source)
    if source.partial then
        local bare = {}
        for key, value in pairs(source) do bare[key] = value end
        bare.cost, bare.partial = nil, nil
        source = bare
    end
    local text = Finder:Describe(source, nil, true)
    return (text:gsub("%((%-?[%d%.]+), (%-?[%d%.]+)%)", "(%1,\194\160%2)"))
end

--------------------------------------------------------------------------------
-- Put It On
--------------------------------------------------------------------------------

-- Seconds until the bag slot is looked at again.
Bags.SETTLE = 1

--- Is the game asking whether to bind what is on the cursor?
local function Asking()
    local shown = _G.StaticPopup_Visible
    if type(shown) ~= "function" then return false end
    for _, name in ipairs({ "EQUIP_BIND", "AUTOEQUIP_BIND" }) do
        local ok, up = pcall(shown, name)
        if ok and up then return true end
    end
    return false
end

--- Put a bag from the bags in the place of the smallest one (or in an empty
--- bag slot), out of combat only. The game has the last word: a bag that
--- still holds things may not come off, and it says nothing an addon can
--- read, so the slot is looked at again a moment later and the player told.
function Bags:PutOn(link)
    if InCombat() then
        ns.Print(L.Format("can't put that on: %s.", L["you're in combat, so put it on after the fight"]))
        return false, "combat"
    end
    local state = self:Carried()
    local to = state and state.smallest and state.bags[state.smallest]
    if not to then return false, "unread" end
    local from = ns.Wear.Find(link)
    if not from then
        ns.Print(L.Format("can't put that on: %s.", L["it's not in your bags"]))
        return false, "gone"
    end
    -- Never in the place of the bag it lies in while another is as small.
    if to.bag == from then
        for _, entry in ipairs(state.bags) do
            if not entry.special and entry.bag ~= from and entry.size == to.size then
                to = entry
                break
            end
        end
    end
    local ok = ns.Wear.Equip(link, to.invSlot)
    Items.Forget()
    if not ok then
        ns.Print(ns.Wear.NO_EQUIP)
        return false, "refused"
    end
    local after = _G.C_Timer and _G.C_Timer.After
    if after then after(Bags.SETTLE, function() Bags:Settled(link, to.invSlot) end) end
    return true
end

--- Did the bag go on? If not, what the cursor still holds goes back and the
--- player is told.
function Bags:Settled(link, invSlot)
    Items.Forget()
    if IDOf(Items:WornNow(invSlot)) == IDOf(link) or Asking() then return true end
    local holds = _G.CursorHasItem
    local ok, held = pcall(function() return holds and holds() end)
    if ok and held and _G.ClearCursor then pcall(_G.ClearCursor) end
    ns.Print(ns.Wear.NO_EQUIP)
    return false
end
