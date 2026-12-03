-- Blackthornes Equipment -- Logic/TradeskillsQueue.lua
-- Queue it: a crafted upgrade sent to Blackthornes Tradeskills' queue.
--
-- A player asked (2026-10-10, the owner agreeing) to queue a crafted upgrade
-- from Where to get upgrades and the Upgrade quest's Crafted tab. Gear this
-- character or an alt can make is queued as a craft, so its materials land
-- on Tradeskills' shopping list. Gear it still has to learn (or needs more
-- skill for) has its materials put on the list instead, ready for when it
-- can. Gear nobody on the account makes goes on the list itself, to buy
-- from a vendor or the auction house.
--
-- Only when Tradeskills is loaded and has the calls. Everything is asked
-- inside a pcall; nothing of Tradeskills' is read or written directly.

local _, ns = ...
local L = ns.L

local TSQueue = ns.NewModule("TradeskillsQueue")

--- Tradeskills' queue, when it is loaded and has the calls this needs.
local function TSQueueModule()
    local ts = _G.BlackthornesTS
    if type(ts) ~= "table" then return nil end
    local ok, queue = pcall(function() return ts.Queue end)
    if not ok or type(queue) ~= "table" then return nil end
    if type(queue.Ensure) ~= "function" or type(queue.EnsureBuy) ~= "function" then return nil end
    return queue
end

--- Can the button do anything?
function TSQueue:Available()
    return TSQueueModule() ~= nil
end

--- The crafted source among a pick's sources, or nil.
function TSQueue.CraftSource(sources)
    for _, source in ipairs(sources or {}) do
        if source.kind == "craft" then return source end
    end
    return nil
end

--- The crafted source as it stands now: a source kept by the upgrade quest
--- can be from before the recipe was learned or the skill went up.
function TSQueue.Fresh(source)
    if not (source and source.itemID and ns.Finder) then return source end
    local ok, sources = pcall(function()
        return ns.Finder:SourcesFor(source.itemID, ns.Finder:Player())
    end)
    return ok and TSQueue.CraftSource(sources) or source
end

--- What Queue it does for this source: "craft" (queue the craft),
--- "materials" (buy its materials, to make it once learned) or "buy" (buy
--- the gear itself).
function TSQueue.Plan(source)
    local state = source and source.state
    if state == "known" or state == "alt" then return "craft" end
    if state == "learn" or state == "skill" then return "materials" end
    return "buy"
end

--- The recipe that makes this gear, from the data (its spell ID).
local function RecipeOf(itemID)
    local craft = ns.Crafts and ns.Crafts.ITEMS[itemID]
    return craft and craft[3] or nil
end

--- What Tradeskills already holds for this gear: "craft", "buy" or nil.
--- The recipe goes along so materials put on the list for it count too.
function TSQueue:Holds(itemID)
    local queue = TSQueueModule()
    if not (queue and type(queue.ForUpgrade) == "function") then return nil end
    local ok, held = pcall(queue.ForUpgrade, queue, itemID, RecipeOf(itemID))
    if ok and (held == "craft" or held == "buy") then return held end
    return nil
end

--- Only its materials are on the list, but it can be made now: the click
--- queues the craft. A pattern bought and learned after the first click
--- left the button on Queued with nothing in the queue (a player's report,
--- 2026-11-07).
local function CanQueueCraftNow(held, source)
    return held == "buy" and source ~= nil and TSQueue.Plan(source) == "craft"
end

--- The button's words: "Queued" once Tradeskills holds it, unless only its
--- materials are listed and it can be made now.
-- @param source optional: the crafted source the row shows
function TSQueue:Label(itemID, source)
    local held = self:Holds(itemID)
    if not held then return L["Queue It"] end
    -- Read again only then: a kept source can be from before the recipe was learned.
    if held == "buy" and source and CanQueueCraftNow(held, TSQueue.Fresh(source)) then
        return L["Queue It"]
    end
    return L["Queued"]
end

local function Name(itemID)
    local ok, name = pcall(function()
        local info = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(itemID)
            or (GetItemInfo and GetItemInfo(itemID))
        return info
    end)
    -- Chat names it in its rarity colour.
    if ok and type(name) == "string" then return ns.Items.ColorName(itemID, name) end
    return L["that upgrade"]
end

--- The item's own name, plain, for Tradeskills' list.
local function PlainName(itemID)
    local ok, name = pcall(function()
        return C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(itemID)
            or (GetItemInfo and GetItemInfo(itemID))
    end)
    return ok and type(name) == "string" and name or nil
end

--- The button's tooltip: a title and what a click does.
function TSQueue:Explain(source)
    source = TSQueue.Fresh(source)
    if not source then return L["Queue It"], nil end
    local held = self:Holds(source.itemID)
    if held and not CanQueueCraftNow(held, source) then
        return L["In Tradeskills' queue"], L["Click to open Tradeskills on the Queue tab."]
    end
    local plan = TSQueue.Plan(source)
    if plan == "craft" then
        local who = source.state == "alt" and source.who and source.who[1]
        return L["Queue the craft"],
            who and L.Format("Adds it to Tradeskills' queue and its materials to the shopping list. %s makes it.", who)
                or L["Adds it to Tradeskills' queue and its materials to the shopping list."]
    elseif plan == "materials" then
        return L["Queue the materials"],
            L["Puts its materials on Tradeskills' shopping list for when you can make it."]
    end
    return L["Put it on the shopping list"],
        L["Nobody on your account makes it, so it goes on Tradeskills' shopping list to buy."]
end

--- Every material of a crafted item onto the list to buy. Tied to its
--- recipe, as Tradeskills' own Learn next does: once this character learns
--- it, Tradeskills queues the craft itself and lets these lines go.
local function BuyMaterials(queue, itemID, name)
    local craft = ns.Crafts and ns.Crafts.ITEMS[itemID]
    local list = craft and craft.m
    if not list or #list == 0 then return nil, L["its materials aren't known"] end
    local forRecipe = craft[3] and { recipeID = craft[3], name = name, crafts = 1 } or nil
    for i = 1, #list, 2 do
        local ok, done, why = pcall(queue.EnsureBuy, queue, list[i], list[i + 1], itemID, forRecipe)
        if not ok then return nil, L["Tradeskills ran into an error"] end
        if not done then return nil, why end
    end
    return true
end

--- Queue a crafted upgrade. Says in chat what happened.
-- @param source the finder's crafted source for it (kind "craft")
-- @return true when Tradeskills took it
function TSQueue:Queue(source)
    local queue = TSQueueModule()
    source = TSQueue.Fresh(source)
    if not (queue and source and source.itemID) then
        ns.Print(L["Queue it needs Blackthornes Tradeskills."])
        return false
    end
    local itemID = source.itemID
    local name = Name(itemID)

    -- Already there: the click opens it instead.
    local held = self:Holds(itemID)
    if held and not CanQueueCraftNow(held, source) then return self:ShowQueue() end

    local plan = TSQueue.Plan(source)
    local done, why

    if plan == "craft" then
        local craft = ns.Crafts.ITEMS[itemID]
        local ok
        ok, done, why = pcall(queue.Ensure, queue, craft and craft[3], 1)
        if not ok then done, why = nil, L["Tradeskills ran into an error"] end
        if done then
            ns.Print(L.Format("Queued %s in Tradeskills. Its materials are on the shopping list.", name))
            return true
        end
        -- Tradeskills has not read the recipe yet: its materials still help.
        local bought, buyWhy = BuyMaterials(queue, itemID, PlainName(itemID))
        if bought then
            ns.Print(L.Format("Put the materials for %s on Tradeskills' shopping list (%s).", name, why or L["it couldn't queue the craft"]))
            return true
        end
        why = buyWhy or why
    elseif plan == "materials" then
        done, why = BuyMaterials(queue, itemID, PlainName(itemID))
        if done then
            ns.Print(L.Format("Put the materials for %s on Tradeskills' shopping list.", name))
            return true
        end
    else
        local ok
        ok, done, why = pcall(queue.EnsureBuy, queue, itemID, 1, itemID)
        if not ok then done, why = nil, L["Tradeskills ran into an error"] end
        if done then
            ns.Print(L.Format("Put %s on Tradeskills' shopping list.", name))
            return true
        end
    end

    ns.Print(L.Format("Couldn't queue %s: %s.", name, why or L["Tradeskills said no"]))
    return false
end

--------------------------------------------------------------------------------
-- Who Makes It: the steps from the queue to your bags
--------------------------------------------------------------------------------

-- A player asked, the owner said build it (2026-12-03): Queue It on gear
-- an alt makes already queues it for that alt, and Butler tells the alt
-- with the materials to mail them and the crafter to mail it back. The
-- Find Upgrades sheet shows each step, read from Tradeskills'
-- Queue:TripFor (Docs/claude-notes.md, "Who Makes It steps").

--- Tradeskills' trip for a piece an alt makes, or nil: no Tradeskills,
--- not an alt's craft, made here, or nothing Tradeskills will show.
function TSQueue:Trip(source)
    source = TSQueue.Fresh(source)
    if not (source and source.itemID and source.state == "alt") then return nil end
    local queue = TSQueueModule()
    if not (queue and type(queue.TripFor) == "function") then return nil end
    local ok, trip = pcall(queue.TripFor, queue, source.itemID, RecipeOf(source.itemID))
    if not ok or type(trip) ~= "table" or trip.mine then return nil end
    return trip, source
end

--- Butler is loaded: it fills the mails and shows the crafts.
function TSQueue.ButlerOn()
    return type(_G.BlackthornesButler) == "table"
end

--- "3 Bolt of Silk Cloth": the client's name, else the data's.
local function Count(item)
    local material = ns.Crafts and ns.Crafts.MATERIALS and ns.Crafts.MATERIALS[item.itemID]
    local name = PlainName(item.itemID) or (material and material[1]) or L["materials"]
    return ("%d %s"):format(tonumber(item.count) or 0, name)
end

--- "3 Bolt of Silk Cloth, 2 Blue Dye" for each sender: { { from, text } }.
local function BySender(list)
    local order, by = {}, {}
    for _, item in ipairs(list or {}) do
        local from = type(item.from) == "string" and item.from or L["an alt"]
        if not by[from] then
            by[from] = {}
            order[#order + 1] = from
        end
        by[from][#by[from] + 1] = Count(item)
    end
    local out = {}
    for _, from in ipairs(order) do out[#out + 1] = { from = from, text = table.concat(by[from], ", ") } end
    return out
end

--- The block's title after "Who Makes It:": the crafter, their profession
--- and skill.
function TSQueue.TripTitle(trip, source)
    local who = trip.crafterName or (source.who and source.who[1]) or L["an alt"]
    local profession = source.profession
    if not profession then return who end
    if trip.skill then return ("%s, %s %d"):format(who, profession, trip.skill) end
    return ("%s, %s"):format(who, profession)
end

--- The steps, in order: { kind = "done" | "now" | "next", text, when }.
--- The first step not done is the one waiting now.
-- @param butler true when Butler is loaded to fill the mails
function TSQueue.TripSteps(trip, source, butler)
    local who = trip.crafterName or (source.who and source.who[1]) or L["an alt"]
    local steps = {}
    local function Add(done, text, when)
        steps[#steps + 1] = { kind = done and "done" or "next", text = text, when = when }
    end
    local stage = trip.stage

    if trip.unread then
        Add(false, L.Format("Log in on %s and open %s once, so Tradeskills can read the recipe.",
            who, source.profession or L["the profession"]))
        Add(false, L["Then Queue It queues the craft."])
    elseif stage == "before" then
        Add(false, L.Format("Queue It puts it in Tradeskills' queue for %s.", who))
        for _, sender in ipairs(BySender(trip.mats)) do
            Add(false, butler and L.Format("%s has the materials. Butler asks %s to mail them to %s.", sender.from, sender.from, who)
                or L.Format("Mail %s %s from %s.", who, sender.text, sender.from))
        end
        Add(false, L.Format("%s makes it and mails it to you.", who))
    else
        Add(true, L["Queued in Tradeskills."])
        if stage == "queued" then
            for _, sender in ipairs(BySender(trip.sent)) do
                Add(true, L.Format("%s sent %s %s.", sender.from, who, sender.text),
                    L.Format("In %s's mail", who))
            end
            for _, sender in ipairs(BySender(trip.mats)) do
                Add(false, butler and L.Format("%s mails %s %s. Butler fills the mail at the mailbox.", sender.from, who, sender.text)
                    or L.Format("Mail %s %s from %s.", who, sender.text, sender.from))
            end
            for _, item in ipairs(trip.short or {}) do
                Add(false, L.Format("Buy or gather %s. It's on Tradeskills' shopping list.", Count(item)))
            end
            if butler then
                Add(false, L.Format("%s makes it. Butler shows the craft when you log in on %s.", who, who))
                Add(false, L.Format("%s mails it to you. Butler fills the mail at the mailbox.", who))
            else
                Add(false, L.Format("%s makes it and mails it to you.", who))
            end
            Add(false, L["Put it on when it comes."])
        elseif stage == "made" then
            Add(true, L.Format("%s made it.", who))
            Add(false, butler and L.Format("%s mails it to you. Butler fills the mail at the mailbox.", who)
                or L.Format("%s mails it to you.", who))
            Add(false, L["Put it on when it comes."])
        else
            Add(true, L.Format("%s made it.", who))
            Add(true, L.Format("%s mailed it to you.", who), trip.inMail and L["In your mail"] or nil)
            Add(false, L["Take it from the mailbox and put it on."])
        end
    end

    -- Before the click every step waits; after it, the first one left is now.
    if stage ~= "before" or trip.unread then
        for _, step in ipairs(steps) do
            if step.kind == "next" then
                step.kind = "now"
                break
            end
        end
    end
    return steps
end

--- Open Tradeskills on its Queue tab.
function TSQueue:ShowQueue()
    local queue = TSQueueModule()
    if not (queue and type(queue.ShowQueue) == "function") then return false end
    local ok = pcall(queue.ShowQueue, queue)
    return ok
end
