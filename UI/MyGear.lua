-- Blackthornes Equipment -- UI/MyGear.lua
-- My Gear, the page the Equipment window opens on (UI/GearWindow.lua;
-- rework step 2, the owner approved the mockup, 2026-11-22).
--
-- Along the top, up to three cards say what to do next: put on what is in
-- your bags, go and get the best piece, visit the trainer. A card with
-- nothing to do is left out. Under them the character's slots are laid out
-- as on the game's character sheet, each with what is worn and a green
-- arrow where something better waits (amber for later: a level, a
-- reputation, a crafter still to find). A ring between them shows the gear
-- rating. Click a slot and the right side shows it: what you own that
-- beats it, the best enchant for it, and the top three pieces to go and
-- get. List swaps the figure for rows that sort.
--
-- Nothing here judges gear. It reads the finder's shared scan
-- (Finder:Fresh, else Finder:ScanInBackground, a slice per frame), the
-- bags as the old gear window read them (UI:ReadBags), the kept enchant
-- plans (Enchants:Line) and the kept training plan. A click on a slot or a
-- heading only draws again from what was read. Nothing runs while the
-- page is hidden, and bursts of events fold into one look.

local _, ns = ...
local L = ns.L

local MyGear = ns.NewModule("MyGear")

local Theme = ns.Theme
local Widgets = ns.Widgets
local Motion = ns.Motion
local Finder = ns.Finder
local Weights = ns.Weights

local PAD = 18
-- The room the page is laid out in; a wider window gives the rest to the
-- slot's side.
local WIDTH = 1040

local CARDS_TOP = 10
local CARD_HEIGHT = 60
local CARD_GAP = 10
local CARD_WIDTH = math.floor((WIDTH - PAD * 2 - CARD_GAP * 2) / 3)

local FOOTER = 30
-- Switch Gear's row above the cards (Logic/SwitchGear.lua), only while an
-- Off Spec is picked.
local SWITCH = 34
-- The figure's side, and the gap before the slot's side.
local LEFT = 566
local GAP = 12
local VIEW_ROW = 28

-- One slot on the figure.
local SLOT_WIDTH = 190
local SLOT_HEIGHT = 50
-- Closer together when the bags, the backup set and the character or Switch
-- Gear's row all want room under one another (MyGear:SlotHeight).
local SLOT_CLOSE = 46
local ICON = 38
-- The ring of dots in the middle.
local RING = 54
local DOTS = 48
-- Try It On: the character in the middle, and the ring the rating moves
-- to. The ring sits at the top with the rating word inside, the name and
-- level under it over the empty top of the figure (MODEL_TOP), Now and With Upgrade
-- under the figure, and the spec choices on a row under the foot slots.
-- The figure reaches a little behind the slots on each side
-- (MODEL_REACH), under them so their clicks still work.
local SMALL_RING = 34
local SMALL_DOTS = 40
local SMALL_CENTER = -(SMALL_RING + 4)
local MODEL_TOP = 96
local MODEL_HEIGHT = 234
local MODEL_REACH = 24

-- One line of the list view, and its columns.
local LIST_HEAD = 22
local LIST_ROW = 24
-- A line whose piece needs two lines of words.
local LIST_TALL = 31
-- The most taken off each line when the backup set needs the room.
local LIST_LESS = 2
local LIST_GAIN = 44
local LIST_GAP = 4

-- The slot's side: its head, then rows that grow to fit.
local HEAD = 56
local ROW_MIN = 40
local ROW_ICON = 28
local ROW_TEXT = ROW_ICON + 20
local GAIN_WIDTH = 96
local HEADING_ROW = 24
local ROWS = 12
-- How many pieces to go and get a slot shows; See All has the rest.
local TOP = 3

local MAIN_HAND, OFF_HAND = 16, 17

-- The figure: seven down the left, seven down the right, three along the
-- foot, as the game's character sheet has them.
local LEFT_SLOTS = { 1, 2, 3, 15, 5, 9, 10 }
local RIGHT_SLOTS = { 6, 7, 8, 11, 12, 13, 14 }
local FOOT_SLOTS = { 16, 17, 18 }

--- Every slot in sheet order, { slot, name } (UI/MainWindow.lua).
local function Slots()
    return ns.UI and ns.UI.SLOTS or {}
end

local Colored, Shown, TextHeight = Theme.Colored, Theme.Shown, Theme.TextHeight

--- Does a piece wait on something (a level, a reputation, a crafter)? Then
--- it shows in amber, as in the old list.
function MyGear.Later(pick)
    return (pick.needs or pick.at or pick.remote or ns.Crafting.WearWaits(pick)) and true or false
end

--- The gain a slot's badge shows: "+14%", or "+" for an empty slot.
function MyGear.Badge(result)
    if type(result) ~= "table" then return "" end
    local shown = Finder.Shown(result)
    if shown then return ("%+d%%"):format(shown) end
    return "+"
end

--- The gain a row shows, as the old list words it.
function MyGear.GainText(result)
    result = result or {}
    if result.empty then return L["empty slot"] end
    if result.percent then return ("%+d%%"):format(math.floor(result.percent + 0.5)) end
    return L["better"]
end

--------------------------------------------------------------------------------
-- Reading
--------------------------------------------------------------------------------

--- The better pieces in the bags by slot, judged once for each scan: gear
--- coming or going makes a new scan, so asking again judges nothing. The
--- character sheet's arrows read it too (UI/SlotUpgrades.lua).
function MyGear:Owned(found)
    local owned = found and self.bagsFor == found and self.bags or nil
    if owned then return owned end
    owned = {}
    if ns.UI and ns.UI.ReadBags then
        local ok, read = pcall(ns.UI.ReadBags, ns.UI)
        if ok and type(read) == "table" then owned = read end
    end
    self.bagsFor, self.bags = found, owned
    return owned
end

--- The test Find Upgrades' filters make (its From boxes, Only What I Can
--- Get Now and This Zone Only), so My Gear and the character sheet show
--- what that list shows. Nil when FinderShared is not loaded.
function MyGear.Filter(found)
    local FinderUI = ns.FinderUI
    if not (FinderUI and FinderUI.SourceFilter) then return nil end
    return FinderUI:SourceFilter(found)
end

local Passing = ns.GearRoad.Passing

--- A slot's pieces to go and get, from a scan: those to wear now, then
--- those for later, each best first and at most TOP. Only those Find
--- Upgrades' filters let through (`pass`, from MyGear.Filter).
function MyGear.Picks(found, slot, skipped, pass)
    local now, later = {}, {}
    for _, whole in ipairs(found and found.all and found.all[slot] or {}) do
        local pick = not (skipped and skipped[whole.itemID]) and Passing(whole, pass) or nil
        if pick then
            if MyGear.Later(pick) then
                if #later < TOP then later[#later + 1] = pick end
            else
                if #now < TOP then now[#now + 1] = pick end
            end
            if #now >= TOP then break end
        end
    end
    return now, later
end

--- A slot's mark: what you own comes first, then the best to get now
--- (both green), then the best for later (amber).
function MyGear.Mark(mine, now, later)
    if mine then return mine.result, "good" end
    if now then return now.result, "good" end
    if later then return later.result, "warn" end
    return nil, nil
end

--- The slots with a green mark, { [slot] = true }, for the character
--- sheet's arrows: the same answer the figure shows.
function MyGear:GreenSlots(found)
    local quest = ns.UpgradeQuest
    local skipped = quest and quest:Skipped() or {}
    local owned = self:Owned(found)
    local pass = MyGear.Filter(found)
    local green = {}
    for _, entry in ipairs(Slots()) do
        local slot = entry[1]
        local now, later = MyGear.Picks(found, slot, skipped, pass)
        local _, tone = MyGear.Mark((owned[slot] or {})[1], now[1], later[1])
        if tone == "good" then green[slot] = true end
    end
    return green
end

--- Switch Gear's state while the Off Spec's gear counts as on, else nil.
function MyGear.OffWorn()
    local SwitchGear = ns.SwitchGear
    if not SwitchGear then return nil end
    local ok, state = pcall(SwitchGear.State, SwitchGear)
    if ok and type(state) == "table" and state.on == "off" then return state end
    return nil
end

-- A swap worth less than this (percent) is not told.
MyGear.SWAP_LEAST = 1

--- What the two weapons worn would gain held the other way round, in whole
--- percent, or nil: both must fit either hand, and the one in the off hand
--- must not be the faster (a slow main hand is worth more to some classes).
function MyGear.SwapGain()
    local Items, Compare = ns.Items, ns.Compare
    local main, off = Items:WornNow(MAIN_HAND), Items:WornNow(OFF_HAND)
    if not (main and off) then return nil end
    local a, b = Items:Info(main), Items:Info(off)
    if not (a and b and a.equipLoc == "INVTYPE_WEAPON" and b.equipLoc == "INVTYPE_WEAPON") then return nil end
    -- Inside the pcall to the end: an instance can hand out secret numbers.
    local read, slower = pcall(function()
        local mainSpeed, offSpeed = _G.UnitAttackSpeed("player")
        return offSpeed >= mainSpeed - 0.05
    end)
    if not (read and slower) then return nil end
    local weights = Weights:ForPlayer()
    if not weights then return nil end
    local mainScore, offScore = Compare:ScoreOf(main, weights), Compare:ScoreOf(off, weights)
    if not (mainScore and offScore) then return nil end
    local now = mainScore + offScore - Compare:OffHandCut(off, weights)
    local swapped = mainScore + offScore - Compare:OffHandCut(main, weights)
    if now <= 0 then return nil end
    local percent = (swapped - now) / now * 100
    return percent >= MyGear.SWAP_LEAST and math.floor(percent + 0.5) or nil
end

local function InFight()
    return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

--- Swap Them: the two weapons change hands, on a click and never in a fight
--- (the button is grey through one).
function MyGear:SwapHands()
    if InFight() then return end
    if not (_G.PickupInventoryItem and MyGear.SwapGain()) then return end
    if GetCursorInfo and GetCursorInfo() then return end
    pcall(_G.PickupInventoryItem, OFF_HAND)
    pcall(_G.PickupInventoryItem, MAIN_HAND)
end

--- The page from a scan. With the Off Spec's gear on (`MyGear.OffWorn`)
--- the page follows it (a Discord report on 2.1.1): pass the Off Spec's
--- scan as `found`; slots show what is worn, and Ready Now lists the Off
--- Spec's pieces still in the bags (`offWorn`), never a Main Spec piece.
function MyGear:Read(found, off)
    local Items, FinderUI = ns.Items, ns.FinderUI
    local quest = ns.UpgradeQuest
    local skipped = quest and quest:Skipped() or {}
    local offWorn = MyGear.OffWorn()
    if offWorn then off = nil end
    -- The bags are judged once for each scan: gear coming or going makes
    -- a new scan, so opening the page again judges nothing.
    local owned = offWorn and {} or self:Owned(found)
    local pass = MyGear.Filter(found)

    local state = { slots = {}, ready = {}, upgrades = 0, enchants = 0, found = found }
    local readySeen = {}
    local bestShown
    for _, entry in ipairs(Slots()) do
        local slot = entry[1]
        local link
        if Items then link = offWorn and Items:WornNow(slot) or (not offWorn and Items:Equipped(slot)) or nil end
        local info = { slot = slot, name = entry[2], link = link,
            owned = owned[slot] or {}, picks = {} }

        -- The pieces to go and get: those you can wear now first, then
        -- those for later, each best first as the finder sorted them.
        local now, later = MyGear.Picks(found, slot, skipped, pass)
        for _, pick in ipairs(now) do info.picks[#info.picks + 1] = pick end
        for _, pick in ipairs(later) do
            if #info.picks < TOP then info.picks[#info.picks + 1] = pick end
        end
        info.now, info.later = now[1], later[1]

        -- The slot's mark: what you own comes first, then the best to get.
        info.mark, info.tone = MyGear.Mark(info.owned[1], info.now, info.later)
        if info.tone == "good" then state.upgrades = state.upgrades + 1 end
        -- Nothing for the Main Spec, but something to wear now for the Off
        -- Spec (Logic/OffSpec.lua): the blue mark.
        if off then
            local offNow = MyGear.Picks(off, slot, skipped, pass)
            info.offPicks = offNow
            if not info.mark and offNow[1] then
                info.mark, info.tone, info.offNow = offNow[1].result, "offSpec", offNow[1]
            end
        end

        for _, piece in ipairs(info.owned) do
            if FinderUI and FinderUI.CanPutOn(piece) and not readySeen[piece.link] then
                readySeen[piece.link] = true
                state.ready[#state.ready + 1] = piece.link
            end
        end

        if ns.Enchants then
            local ok, line = pcall(ns.Enchants.Line, ns.Enchants, slot)
            if ok and type(line) == "table" then
                info.enchant = line
                state.enchants = state.enchants + 1
            end
        end

        -- The best piece to go and get, of every slot: the second card.
        local pick = info.now
        if pick and not pick.mainToo and quest and quest.CanFollow(pick) then
            local shown = Finder.Shown(pick.result) or 1000
            if not bestShown or shown > bestShown then
                bestShown, state.next = shown, pick
            end
        end

        state.slots[slot] = info
    end

    if offWorn then
        state.offWorn = true
        for _, step in ipairs(offWorn.fill or {}) do
            if step.to and not readySeen[step.to] then
                readySeen[step.to] = true
                state.ready[#state.ready + 1] = step.to
            end
        end
    end

    -- An empty off hand under a two-hander is no gap.
    local off, main = state.slots[OFF_HAND], state.slots[MAIN_HAND]
    if off and not off.link and main and main.link and Items then
        local info = Items:Info(main.link)
        if info and info.equipLoc == "INVTYPE_2HWEAPON" then off.held = true end
    end

    if not offWorn then state.swap = MyGear.SwapGain() end

    -- The bags add nothing to the upgrades counted, nor to what to get next.
    if ns.Bags then
        local ok, bags = pcall(ns.Bags.Read, ns.Bags, pass)
        state.bags = ok and bags or nil
    end

    local training = ns.ClassTraining
    if training and training:IsOn() then
        local ok, plan = pcall(training.Plan, training)
        if ok and type(plan) == "table" and #plan.ready > 0 then
            state.training = { count = #plan.ready,
                cost = training.CostText(plan.cost or 0, plan.unknown or 0, #plan.ready) }
        end
    end

    if quest and quest.GearRating then
        local ok, rating = pcall(quest.GearRating, quest)
        if ok and type(rating) == "table" then state.rating = rating end
    end
    return state
end

--- The slot to show: the one clicked, else the first with something
--- better, else the first.
function MyGear:ChooseSlot(state)
    -- Asked for from the character sheet: that slot, once.
    local asked = self.asked
    self.asked = nil
    if asked and state.slots[asked] then return asked end
    if self.slot and (state.slots[self.slot] or (self.slot == MyGear.BAGS and state.bags)) then return self.slot end
    for _, entry in ipairs(Slots()) do
        if state.slots[entry[1]] and state.slots[entry[1]].tone == "good" then return entry[1] end
    end
    for _, entry in ipairs(Slots()) do
        if state.slots[entry[1]] and state.slots[entry[1]].mark then return entry[1] end
    end
    local first = Slots()[1]
    return first and first[1] or 1
end

--------------------------------------------------------------------------------
-- The cards
--------------------------------------------------------------------------------

-- In the glass look (UI/GlassLook.lua) a card has no box and no number:
-- its words sit on the glass, with a faint line between it and the next.
local function GlassOn()
    local Glass = ns.GlassLook
    return Glass and Glass.On() and true or false
end

local function BuildCard(parent, primary)
    local glass = GlassOn()
    local card = Theme.CreatePanel(parent, "panel", primary and "accent" or "border")
    card:SetSize(CARD_WIDTH, CARD_HEIGHT)
    Theme.TopSheen(card, 0.05)
    if glass then
        for _, region in ipairs({ card:GetRegions() }) do ns.GlassLook.Quiet(region) end
        local rule = card:CreateTexture(nil, "ARTWORK")
        rule:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, -8)
        rule:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, 8)
        rule:SetWidth(1)
        rule:SetColorTexture(1, 1, 1, 0.08)
        card.rule = rule
    end
    card.glass = glass

    -- Its place in the order: 1, 2, 3.
    local step = CreateFrame("Frame", nil, card)
    step:SetSize(glass and 1 or 24, 24)
    step:SetPoint("LEFT", glass and 2 or 12, 0)
    if not glass then
        step.background = Theme.Fill(step, "glassActive")
        Theme.Border(step, "metal")
    end
    local number = Theme.CreateLabel(step, "large", "gilt", "CENTER")
    number:SetPoint("CENTER", 0, 0)
    if glass then number:Hide() end
    card.number = number

    local icon = Theme.CreateItemIcon(card, 30)
    icon:SetPoint("LEFT", step, "RIGHT", 10, 0)
    card.icon = icon

    local heading = Theme.CreateLabel(card, glass and "small" or "tiny", glass and "accent" or "gilt")
    card.heading = heading
    local line = Theme.CreateLabel(card, "normal", "text")
    line:SetWordWrap(true)
    card.line = line

    local button = Widgets.CreateButton(card, "", function(self)
        local run = rawget(card, "run")
        if run then run(self) end
    end, { width = 104, height = 24, primary = primary })
    button:SetPoint("RIGHT", -12, 0)
    card.button = button

    card:Hide()
    return card
end

--- Fill a card and size its line to the room left. `item` puts an item's
--- icon before the words.
local function SetCard(card, heading, line, label, run, item)
    card.heading:SetText(heading)
    card.line:SetText(line)
    card.button:SetText(label)
    card.run = run
    local width = math.max(104, Theme.TextWidth("normal", label) + 28)
    card.button:SetWidth(width)
    Theme.SetItemIcon(card.icon, item)
    local left = (rawget(card, "glass") and 14 or 12 + 24 + 10) + (item and 40 or 0)
    card.heading:ClearAllPoints()
    card.heading:SetPoint("TOPLEFT", left, -12)
    card.line:ClearAllPoints()
    card.line:SetPoint("TOPLEFT", left, -26)
    card.line:SetWidth(CARD_WIDTH - left - width - 22)
end

function MyGear:BuildCards()
    self.cards = {
        ready = BuildCard(self.page, true),
        next = BuildCard(self.page, false),
        trainer = BuildCard(self.page, false),
    }
end

--- The first card's button: grey in a fight while it offers a swap.
function MyGear:PaintSwap(fighting)
    local button = self.cards and self.cards.ready.button
    if button then button:SetDimmed(self.swapShown and fighting) end
end

--- The cards as the state has them, left to right, numbered in order.
-- @return how many show
function MyGear:PaintCards(state)
    local cards = self.cards
    local shown = {}

    local ready = #state.ready
    self.swapShown = ready == 0 and state.swap ~= nil
    self:PaintSwap(InFight())
    if ready > 0 then
        SetCard(cards.ready, L["Ready Now"],
            ready == 1 and L["1 upgrade in your bags."] or L.Format("%d upgrades in your bags.", ready),
            ready == 1 and L["Put It On"] or L["Put Them On"], function() MyGear:PutThemOn() end)
        shown[#shown + 1] = cards.ready
    elseif state.swap then
        SetCard(cards.ready, L["Swap Your Weapons"],
            L["Your harder hitter is in your off hand."] .. "  " .. Colored("good", ("+%d%%"):format(state.swap)),
            L["Swap Them"], function() MyGear:SwapHands() end)
        shown[#shown + 1] = cards.ready
    end

    local pick = state.next
    if pick then
        local tone = MyGear.Later(pick) and "warn" or "good"
        SetCard(cards.next, L["Next to Go Get"],
            ns.Items.ShowLink(pick.link) .. "  " .. Colored(tone, MyGear.GainText(pick.result)),
            L["Show Me How"], function() MyGear:ShowMeHow() end, pick.link)
        cards.next.pick = pick
        shown[#shown + 1] = cards.next
    end

    local training = state.training
    if training then
        local words = training.count == 1 and L["1 spell to train."]
            or L.Format("%d spells to train.", training.count)
        SetCard(cards.trainer, L["At the Trainer"], words .. "\n" .. training.cost,
            L["Take Me There"], function()
                if ns.ClassTraining then ns.ClassTraining:ShowTheWay() end
            end)
        shown[#shown + 1] = cards.trainer
    end

    for _, card in pairs(cards) do card:Hide() end
    for index, card in ipairs(shown) do
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", self.page, "TOPLEFT", PAD + (index - 1) * (CARD_WIDTH + CARD_GAP),
            -(CARDS_TOP + self:SwitchRoom()))
        card.number:SetText(tostring(index))
        local rule = rawget(card, "rule")
        if rule then rule:SetShown(index < #shown) end
        card:Show()
    end
    return #shown
end

--------------------------------------------------------------------------------
-- Switch Gear (Logic/SwitchGear.lua): which spec's gear is on, and one
-- button that puts the other's on. Shows only while an Off Spec is picked.
--------------------------------------------------------------------------------

local function SpecButton(parent, which)
    return Widgets.CreateButton(parent, "", function()
        local state = MyGear.switchState
        if state and state.go == which and ns.SwitchGear then ns.SwitchGear:Go(which) end
    end, { width = 120, height = 22 })
end

function MyGear:BuildSwitch()
    local bar = CreateFrame("Frame", nil, self.page)
    bar:SetPoint("TOPLEFT", self.page, "TOPLEFT", PAD, -CARDS_TOP)
    bar:SetPoint("TOPRIGHT", self.page, "TOPRIGHT", -PAD, -CARDS_TOP)
    bar:SetHeight(SWITCH - 8)
    bar:Hide()
    self.switchBar = bar

    local wearing = Theme.CreateLabel(bar, "small", "gilt")
    wearing:SetPoint("LEFT", 2, 0)
    wearing:SetText(L["Wearing:"])
    local main = SpecButton(bar, "main")
    main:SetPoint("LEFT", wearing, "RIGHT", 8, 0)
    local off = SpecButton(bar, "off")
    off:SetPoint("LEFT", main, "RIGHT", 4, 0)
    self.switchMain, self.switchOff = main, off

    local go = Widgets.CreateButton(bar, "", function()
        if ns.SwitchGear then ns.SwitchGear:Go() end
    end, { width = 150, height = 24, primary = true })
    go:SetPoint("RIGHT", 0, 0)
    go:SetScript("OnEnter", function(self) MyGear:SwitchTooltip(self) end)
    go:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    self.switchGo = go

    local count = Theme.CreateLabel(bar, "small", "muted", "RIGHT")
    count:SetPoint("RIGHT", go, "LEFT", -12, 0)
    self.switchCount = count
end

--- The room the row takes above the cards: none while it is hidden.
function MyGear:SwitchRoom()
    return Shown(self.switchBar) and SWITCH or 0
end

--- Every piece that will change, in a tooltip: "Head: Green Iron Helm ->
--- Helm of Sample Guarding".
function MyGear:SwitchTooltip(owner)
    local state = self.switchState
    if not (state and GameTooltip) then return end
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMLEFT")
    local count = #state.steps
    GameTooltip:AddLine(count == 1 and L["1 piece will change"] or L.Format("%d pieces will change", count),
        Theme.Unpack("gilt"))
    local names = {}
    for _, entry in ipairs(Slots()) do names[entry[1]] = entry[2] end
    local twoHander = false
    pcall(function()
        local held = ns.Items:Info(ns.Items:WornNow(MAIN_HAND))
        twoHander = held and held.equipLoc == "INVTYPE_2HWEAPON" or false
    end)
    local show = ns.Items.ShowLink
    for _, step in ipairs(state.steps) do
        local from = step.from and show(step.from)
            or (step.slot == OFF_HAND and twoHander and L["Held by your two-hander"]) or L["Empty"]
        GameTooltip:AddDoubleLine(names[step.slot] or "", (from or "") .. "  >  " .. (show(step.to) or ""),
            Theme.Unpack("muted"))
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["Equipment picks the best pieces you carry for each spec. There is nothing to save or set up."],
        Theme.Unpack("muted"))
    GameTooltip:Show()
end

--- Fill the row from where things stand. A row that comes or goes moves
--- the cards and the slots under it.
function MyGear:PaintSwitch()
    if not self.page then return end
    local SwitchGear = ns.SwitchGear
    local state = SwitchGear and self:IsShown() and SwitchGear:State() or nil
    self.switchState = state
    local was = Shown(self.switchBar)
    if state and not self.switchBar then self:BuildSwitch() end
    if self.switchBar then self.switchBar:SetShown(state ~= nil) end
    if state then
        local mainName = Weights:SpecName(Weights:PlayerClass(), (Weights:MainSpec())) or ""
        local offName = ns.OffSpec:Name() or ""
        self.switchMain:SetText(L.Format("Main Spec (%s)", mainName))
        self.switchOff:SetText(L.Format("Off Spec (%s)", offName))
        self.switchMain:SetLabelColor(state.on == "main" and "good" or "gilt")
        self.switchOff:SetLabelColor(state.on == "off" and "good" or "gilt")
        local count = #state.steps
        local busy = SwitchGear:Busy()
        self.switchGo:SetShown(state.go ~= nil and not busy)
        if state.go then
            self.switchGo:SetText(L.Format("Put On %s Gear", state.go == "off" and offName or mainName))
        end
        if busy then
            self.switchCount:SetText(SwitchGear.waiting and L["They go on after the fight."] or "")
        elseif state.go then
            self.switchCount:SetText(count == 1 and L["1 piece will change"] or L.Format("%d pieces will change", count))
        else
            self.switchCount:SetText("")
        end
    end
    if was ~= (state ~= nil) and self.state and not self.painting then
        self:PlaceBody(self:PaintCards(self.state))
        -- The room under the figure changed with it.
        self:PaintStrip()
    end
end

--- Put on every upgrade in the bags that needs no training, one after the
--- other (Logic/Wear.lua). In a fight they wait for its end.
function MyGear:PutThemOn()
    local state = self.state
    if not state then return 0 end
    return MyGear.PutOnReady(state)
end

--- Put on Ready Now's pieces: the Off Spec's through Switch Gear while its
--- gear is on, so they are judged for the Off Spec, else through Wear.
function MyGear.PutOnReady(state)
    if state.offWorn then
        local SwitchGear = ns.SwitchGear
        return SwitchGear and SwitchGear:Go("off") and #state.ready or 0
    end
    if not ns.Wear then return 0 end
    return ns.Wear:PutOnAll(state.ready)
end

--- Follow the second card's piece as the upgrade quest, as a click on its
--- row in the list does.
function MyGear:ShowMeHow()
    local pick = self.state and self.state.next
    if pick and ns.FinderUI then ns.FinderUI:Follow(pick) end
end

--------------------------------------------------------------------------------
-- The figure
--------------------------------------------------------------------------------

local function Tint(texture, key)
    pcall(texture.SetVertexColor, texture, Theme.Unpack(key))
end

--- One slot on the figure: its icon with the gain on it and an arrow at
--- its corner, the slot's name and what is worn. `mirror` puts the icon at
--- the right, for the right-hand column.
function MyGear:BuildSlot(parent, slot, mirror)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(SLOT_WIDTH, SLOT_HEIGHT)
    button.slot = slot

    local near, far = mirror and "RIGHT" or "LEFT", mirror and "LEFT" or "RIGHT"
    local sign = mirror and -1 or 1

    -- An empty slot keeps its place: a dark well with a fine edge.
    local well = CreateFrame("Frame", nil, button)
    well:SetSize(ICON, ICON)
    well:SetPoint(near, sign * 6, 0)
    Theme.Fill(well, "well")
    Theme.Border(well, "border")
    local icon = Theme.CreateItemIcon(button, ICON)
    icon:SetPoint("CENTER", well, "CENTER", 0, 0)
    button.icon = icon

    -- The gain, on a dark strip along the icon's foot.
    local strip = CreateFrame("Frame", nil, button)
    strip:SetSize(ICON - 2, 13)
    strip:SetPoint("BOTTOM", well, "BOTTOM", 0, 1)
    pcall(strip.SetFrameLevel, strip, (button:GetFrameLevel() or 1) + 3)
    local band = Theme.Fill(strip, "well", 0.85)
    -- The glass well is faint; the gain band keeps a dark ground to read on.
    if GlassOn() and band and band.SetColorTexture then band:SetColorTexture(0, 0, 0, 0.82) end
    local gain = Theme.CreateLabel(strip, "tiny", "good", "CENTER")
    gain:SetPoint("CENTER", 0, 0)
    button.strip, button.gain = strip, gain

    local arrow = Widgets.CreateGainArrow(strip, 12)
    arrow:SetPoint("CENTER", well, "TOPRIGHT", -2, -2)
    button.arrow = arrow

    local label = Theme.CreateLabel(button, "tiny", "muted", mirror and "RIGHT" or "LEFT")
    label:SetPoint("TOP" .. near, button, "TOP" .. near, sign * (ICON + 14), -8)
    label:SetWidth(SLOT_WIDTH - ICON - 20)
    button.label = label
    local name = Theme.CreateLabel(button, "small", "text", mirror and "RIGHT" or "LEFT")
    name:SetPoint("TOP" .. near, label, "BOTTOM" .. near, 0, -2)
    name:SetWidth(SLOT_WIDTH - ICON - 20)
    name:SetWordWrap(true)
    button.name = name
    button.far = far

    button:SetScript("OnEnter", function(self)
        self.over = true
        MyGear:PaintSlotLight(self)
        local link = rawget(self, "link")
        if type(link) == "string" then
            GameTooltip:SetOwner(self, mirror and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
            pcall(GameTooltip.SetHyperlink, GameTooltip, link)
            GameTooltip:Show()
        end
    end)
    button:SetScript("OnLeave", function(self)
        self.over = false
        MyGear:PaintSlotLight(self)
        GameTooltip:Hide()
    end)
    button:SetScript("OnClick", function(self)
        -- The gear worn there: Shift-click links it, Ctrl-click tries it on.
        local link = rawget(self, "link")
        if type(link) == "string" and Widgets.ItemClick(nil, link) then return end
        MyGear:PickSlot(self.slot)
    end)
    return button
end

--- A slot's frame: gold when picked, a soft light under the mouse.
function MyGear:PaintSlotLight(button)
    local picked = button.slot == self.slot
    local over = rawget(button, "over") == true
    if not rawget(button, "background") then
        -- Made the first time the slot is lit: most never are.
        if not (picked or over) then return end
        button.background = Theme.Fill(button, "glassActive")
        Theme.Border(button, "accent")
    end
    button.background:SetShown(picked or over)
    button.background:SetColorTexture(Theme.Unpack(picked and "glassActive" or "glassHover"))
    for _, edge in ipairs(rawget(button, "borderTextures") or {}) do edge:SetShown(picked) end
end

--- One slot as the state has it.
function MyGear:PaintSlot(button, info)
    info = info or {}
    button.link = info.link or false
    button.label:SetText(info.name or "")
    Theme.SetItemIcon(button.icon, info.link)
    if info.link then
        button.name:SetText(ns.FinderUI and ns.FinderUI.ItemText(info.link) or info.link)
    elseif info.held then
        button.name:SetText(Colored("dim", L["Held by your two-hander"]))
    else
        button.name:SetText(Colored("dim", L["Empty"]))
    end
    local mark = info.mark
    button.strip:SetShown(mark ~= nil)
    button.arrow:SetShown(mark ~= nil)
    if mark then
        button.gain:SetText(MyGear.Badge(mark))
        button.gain:SetTextColor(Theme.Unpack(info.tone))
        Tint(button.arrow, info.tone)
    end
    self:PaintSlotLight(button)
end

--- The ring of dots: gold as far round as the rating reaches, from the
--- top, the rest dim.
local function PaintRing(dots, share)
    local lit = math.floor(#dots * math.max(0, math.min(1, share)) + 0.5)
    for index, dot in ipairs(dots) do
        if index <= lit then
            dot:SetColorTexture(Theme.Unpack("accentHi"))
        else
            dot:SetColorTexture(Theme.Unpack("border", 0.9))
        end
    end
end

function MyGear:BuildFigure()
    local figure = CreateFrame("Frame", nil, self.left)
    figure:SetPoint("TOPLEFT", 0, -VIEW_ROW)
    figure:SetPoint("BOTTOMRIGHT", 0, 0)
    self.figure = figure

    self.slotButtons = {}
    for _, slot in ipairs(LEFT_SLOTS) do self.slotButtons[slot] = self:BuildSlot(figure, slot, false) end
    for _, slot in ipairs(RIGHT_SLOTS) do self.slotButtons[slot] = self:BuildSlot(figure, slot, true) end
    for _, slot in ipairs(FOOT_SLOTS) do self.slotButtons[slot] = self:BuildSlot(figure, slot, false) end

    -- The middle: the rating in its ring, who this is, the spec gear is
    -- judged as, and what the arrows' colours mean.
    local middle = CreateFrame("Frame", nil, figure)
    middle:SetPoint("TOP", figure, "TOP", 0, 0)
    middle:SetWidth(LEFT - SLOT_WIDTH * 2)
    self.middle = middle
    self.slotTall = nil
    self:PlaceSlots()

    local centerY = -(RING + 14)
    local dots = {}
    for index = 1, DOTS do
        local angle = (index - 0.5) / DOTS * 2 * math.pi
        local dot = middle:CreateTexture(nil, "ARTWORK")
        dot:SetSize(3, 3)
        dot:SetPoint("CENTER", middle, "TOP", math.sin(angle) * RING, centerY + math.cos(angle) * RING)
        dots[index] = dot
    end
    self.dots = dots

    local ringHead = Theme.CreateLabel(middle, "tiny", "muted", "CENTER")
    ringHead:SetPoint("CENTER", middle, "TOP", 0, centerY + 22)
    ringHead:SetText(L["Your Gear"])
    self.ringHead = ringHead
    local rating = Theme.CreateLabel(middle, "title", "text", "CENTER")
    rating:SetPoint("CENTER", middle, "TOP", 0, centerY)
    self.ratingLabel = rating
    local count = Theme.CreateLabel(middle, "tiny", "good", "CENTER")
    count:SetPoint("CENTER", middle, "TOP", 0, centerY - 22)
    self.countLabel = count

    local who = Theme.CreateLabel(middle, "normal", "text", "CENTER")
    who:SetPoint("TOP", middle, "TOP", 0, centerY - RING - 16)
    who:SetWidth(LEFT - SLOT_WIDTH * 2 - 8)
    who:SetWordWrap(true)
    self.whoLabel = who
    local level = Theme.CreateLabel(middle, "small", "muted", "CENTER")
    level:SetPoint("TOP", who, "BOTTOM", 0, -4)
    self.levelLabel = level

    local judge = Theme.CreateLabel(middle, "small", "gilt", "CENTER")
    judge:SetPoint("TOP", level, "BOTTOM", 0, -16)
    judge:SetText(L["Main Spec:"])
    self.judgeLabel = judge
    local FinderUI = ns.FinderUI
    local spec = FinderUI.MainSpecChoice(middle, 150)
    spec:SetPoint("TOP", judge, "BOTTOM", 0, -6)
    self.specChoice = spec
    local offLabel = Theme.CreateLabel(middle, "small", "gilt", "CENTER")
    offLabel:SetPoint("TOP", spec, "BOTTOM", 0, -10)
    offLabel:SetText(L["Off Spec:"])
    self.offLabel = offLabel
    local off = FinderUI.OffSpecChoice(middle, 150)
    off:SetPoint("TOP", offLabel, "BOTTOM", 0, -6)
    self.offChoice = off

    -- The key: green to wear now, blue for the Off Spec (while one is
    -- picked), amber for later.
    local keys = { { "good", L["Wear it now"] }, { "offSpec", L["Off Spec"] }, { "warn", L["For later"] } }
    local anchor = off
    self.keyWords = {}
    for index, key in ipairs(keys) do
        local words = Theme.CreateLabel(middle, "tiny", "muted", "CENTER")
        words:SetPoint("TOP", anchor, "BOTTOM", 6, index == 1 and -16 or -6)
        words:SetText(key[2])
        local arrow = Widgets.CreateGainArrow(middle, 10)
        arrow:SetPoint("RIGHT", words, "LEFT", -4, 0)
        Tint(arrow, key[1])
        self.keyWords[key[1]] = { words = words, arrow = arrow }
        anchor = words
    end
    self.keyOrder = keys

    self:PlaceMiddle()
end

--- How tall a slot stands: less while the bags and a backup set stand under
--- them and the character or Switch Gear's row takes room too.
function MyGear:SlotHeight()
    local Backup, Bags = ns.BackupWeapons, ns.Bags
    if Backup and Backup.On() and Bags and Bags:On() and (self:CharacterOn() or self:SwitchRoom() > 0) then
        return SLOT_CLOSE
    end
    return SLOT_HEIGHT
end

--- Put the slots, the middle and the character where the slots' height has
--- them. Nothing moves while it is the same.
function MyGear:PlaceSlots()
    if not (self.slotButtons and self.middle) then return end
    local tall = self:SlotHeight()
    if self.slotTall == tall then return end
    self.slotTall = tall
    local function Put(slot, ...)
        local button = self.slotButtons[slot]
        button:SetHeight(tall)
        button:ClearAllPoints()
        button:SetPoint(...)
    end
    for index, slot in ipairs(LEFT_SLOTS) do Put(slot, "TOPLEFT", 0, -(index - 1) * tall) end
    for index, slot in ipairs(RIGHT_SLOTS) do Put(slot, "TOPRIGHT", 0, -(index - 1) * tall) end
    local footLeft = math.floor((LEFT - #FOOT_SLOTS * SLOT_WIDTH) / 2)
    for index, slot in ipairs(FOOT_SLOTS) do
        Put(slot, "TOPLEFT", footLeft + (index - 1) * SLOT_WIDTH, -(#LEFT_SLOTS * tall + 8))
    end
    self.middle:SetHeight(#LEFT_SLOTS * tall)
    if self.model then self:PlaceModel() end
    -- The spec choices stand under the foot slots with the character.
    self.placedFor = nil
end

--- The character is as much shorter as the slots beside it.
function MyGear:PlaceModel()
    local tall = MODEL_HEIGHT - (SLOT_HEIGHT - (self.slotTall or SLOT_HEIGHT)) * #LEFT_SLOTS
    self.model:SetHeight(tall)
    self.nowButton:ClearAllPoints()
    self.nowButton:SetPoint("TOPLEFT", self.middle, "TOP",
        -math.floor((self.nowButton:GetWidth() + self.withButton:GetWidth() + 4) / 2), -(MODEL_TOP + tall + 4))
end

--------------------------------------------------------------------------------
-- Try It On (the owner said build it, 2026-11-26, from the mockup): the
-- character stands in the middle in the gear worn, and puts on the slot's
-- best upgrade. Now and With Upgrade flip between the two; drag to turn.
-- The figure is the game's dress-up model (`/beq probe looks` found it on
-- Forever). It draws only while My Gear shows, and is dressed again only
-- when what it wears would change. "Show My Character:" on the Gear page
-- (`showMyCharacter`, off unless ticked, as big new features start;
-- never rename it) swaps the ring for the character.
--------------------------------------------------------------------------------

function MyGear:BuildModel(middle)
    if self.model ~= nil then return end
    local ok, model = pcall(CreateFrame, "DressUpModel", nil, middle)
    if not ok or not model then
        self.model = false
        return
    end
    local width = LEFT - SLOT_WIDTH * 2 + MODEL_REACH * 2
    model:SetPoint("TOP", middle, "TOP", 0, -MODEL_TOP)
    model:SetSize(width, MODEL_HEIGHT)
    -- Under the slot buttons where it reaches behind them.
    local okLevel, level = pcall(self.figure.GetFrameLevel, self.figure)
    if okLevel and type(level) == "number" then pcall(model.SetFrameLevel, model, level) end
    pcall(model.EnableMouse, model, true)
    model:SetScript("OnMouseDown", function() MyGear:StartTurn() end)
    model:SetScript("OnMouseUp", function() MyGear:StopTurn() end)
    model:SetScript("OnHide", function() MyGear:StopTurn() end)
    model:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Drag to turn"])
        GameTooltip:AddLine(L["The figure wears it so you can see how it looks before you put it on."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    model:SetScript("OnLeave", function() GameTooltip:Hide() end)
    model:Hide()
    self.model = model
    self.turn = 0

    local nowWidth = math.max(52, Theme.TextWidth("normal", L["Now"]) + 20)
    local withWidth = math.max(90, Theme.TextWidth("normal", L["With Upgrade"]) + 20)
    local now = Widgets.CreateButton(middle, L["Now"], function() MyGear:SetFigureMode("now") end,
        { width = nowWidth, height = 20 })
    local with = Widgets.CreateButton(middle, L["With Upgrade"], function() MyGear:SetFigureMode("upgrade") end,
        { width = withWidth, height = 20 })
    with:SetPoint("LEFT", now, "RIGHT", 4, 0)
    self.nowButton, self.withButton = now, with
    self:PlaceModel()
    -- On the figure's feet, as the room under it holds the buttons.
    local drag = Theme.CreateLabel(middle, "tiny", "muted", "CENTER")
    drag:SetPoint("BOTTOM", model, "BOTTOM", 0, 2)
    drag:SetText(L["Drag to turn"])
    self.dragLabel = drag

    -- The rating word inside its gold ring, at the top.
    local rating = Theme.CreateLabel(middle, "title", "text", "CENTER")
    rating:SetPoint("CENTER", middle, "TOP", 0, SMALL_CENTER + 6)
    self.smallRating = rating
    local count = Theme.CreateLabel(middle, "tiny", "good", "CENTER")
    count:SetPoint("CENTER", middle, "TOP", 0, SMALL_CENTER - 14)
    self.smallCount = count
    local dots = {}
    for index = 1, SMALL_DOTS do
        local angle = (index - 0.5) / SMALL_DOTS * 2 * math.pi
        local dot = middle:CreateTexture(nil, "ARTWORK")
        dot:SetSize(3, 3)
        dot:SetPoint("CENTER", middle, "TOP", math.sin(angle) * SMALL_RING,
            SMALL_CENTER + math.cos(angle) * SMALL_RING)
        dots[index] = dot
    end
    self.smallDots = dots
    -- Out of sight until PlaceMiddle lays the middle out for them.
    for _, part in ipairs({ now, with, drag, rating, count }) do part:Hide() end
    for _, dot in ipairs(dots) do dot:Hide() end
end

--- Is the character shown in the middle? Not when unticked, nor on a
--- client with no dress-up model. The model is made the first time it is
--- asked for: it is off unless ticked.
function MyGear:CharacterOn()
    if not (ns.db ~= nil and ns.db.showMyCharacter == true) then return false end
    if self.middle and self.model == nil then self:BuildModel(self.middle) end
    return self.model and true or false
end

--- Lay out the middle for the character or for the ring, and the colour
--- key: under the spec choices with the ring, along the top with the
--- character.
function MyGear:PlaceMiddle()
    if not self.middle then return end
    self:PlaceSlots()
    local on = self:CharacterOn()
    if self.placedFor == on then return end
    self.placedFor = on
    local middle = self.middle
    for _, dot in ipairs(self.dots) do dot:SetShown(not on) end
    self.ringHead:SetShown(not on)
    self.ratingLabel:SetShown(not on)
    self.countLabel:SetShown(not on)
    if self.model then
        for _, part in ipairs({ self.model, self.nowButton, self.withButton, self.dragLabel, self.smallRating, self.smallCount }) do
            part:SetShown(on)
        end
        for _, dot in ipairs(self.smallDots) do dot:SetShown(on) end
    end

    self.whoLabel:ClearAllPoints()
    self.judgeLabel:ClearAllPoints()
    self.specChoice:ClearAllPoints()
    self.offLabel:ClearAllPoints()
    self.offChoice:ClearAllPoints()
    if on then
        self.whoLabel:SetPoint("TOP", middle, "TOP", 0, SMALL_CENTER - SMALL_RING - 6)
        -- Main Spec and Off Spec side by side, under the foot slots.
        local footBottom = -((#LEFT_SLOTS + 1) * self.slotTall + 8 + 12)
        self.judgeLabel:SetPoint("TOPLEFT", self.figure, "TOPLEFT", 4, footBottom - 4)
        self.specChoice:SetPoint("LEFT", self.judgeLabel, "RIGHT", 6, 0)
        self.offLabel:SetPoint("LEFT", self.specChoice, "RIGHT", 18, 0)
        self.offChoice:SetPoint("LEFT", self.offLabel, "RIGHT", 6, 0)
    else
        self.whoLabel:SetPoint("TOP", middle, "TOP", 0, -(RING + 14) - RING - 16)
        self.judgeLabel:SetPoint("TOP", self.levelLabel, "BOTTOM", 0, -16)
        self.specChoice:SetPoint("TOP", self.judgeLabel, "BOTTOM", 0, -6)
        self.offLabel:SetPoint("TOP", self.specChoice, "BOTTOM", 0, -10)
        self.offChoice:SetPoint("TOP", self.offLabel, "BOTTOM", 0, -6)
    end

    self:PlaceKeys(ns.OffSpec and ns.OffSpec:On() or false)
    self.dressed = nil
end

--- The key: one line along the top beside View. The Off Spec's word takes
--- no room while no Off Spec is picked.
function MyGear:PlaceKeys(offOn)
    local anchor
    for index = #self.keyOrder, 1, -1 do
        local name = self.keyOrder[index][1]
        local key = self.keyWords[name]
        if name ~= "offSpec" or offOn then
            key.words:ClearAllPoints()
            if anchor then
                key.words:SetPoint("RIGHT", anchor, "LEFT", -12, 0)
            else
                key.words:SetPoint("TOPRIGHT", self.left, "TOPRIGHT", -4, -7)
            end
            anchor = key.arrow
        end
    end
end

--- The upgrade the figure tries on: the row last clicked on the slot's
--- side, else what is in the bags for the slot, else its best pick.
function MyGear:TryLink()
    if self.tryLink then return self.tryLink end
    local info = self.state and self.state.slots[self.slot]
    if not info then return nil end
    local owned, pick = info.owned[1], info.picks[1]
    return owned and owned.link or pick and pick.link or nil
end

--- Now or With Upgrade (`figureMode`, this session only; With Upgrade
--- unless Now was picked).
function MyGear:SetFigureMode(mode)
    self.figureMode = mode == "now" and "now" or "upgrade"
    self:DressModel()
end

--- Put the figure in the gear worn and, With Upgrade, the upgrade. Done
--- only when what it wears would change, and never while hidden.
function MyGear:DressModel()
    local model = self.model
    if not (model and self:CharacterOn() and self:View() ~= "list" and self:IsShown()) then return end
    local link = self:TryLink()
    local upgrade = self.figureMode ~= "now" and link or nil
    self.nowButton:SetLabelColor(upgrade and "gilt" or "good")
    self.withButton:SetLabelColor(upgrade and "good" or (link and "gilt" or "muted"))
    local key = tostring(self.state) .. "|" .. tostring(upgrade)
    if self.dressed == key then return end
    self.dressed = key
    pcall(model.SetUnit, model, "player")
    pcall(model.SetRotation, model, self.turn or 0)
    if upgrade then pcall(model.TryOn, model, upgrade) end
end

--- Drag to turn: the figure follows the mouse while the button is held.
function MyGear:StartTurn()
    local model = self.model
    if not model or type(GetCursorPosition) ~= "function" then return end
    local ok, x = pcall(GetCursorPosition)
    if not ok or type(x) ~= "number" then return end
    local from, start = x, self.turn or 0
    model:SetScript("OnUpdate", function(frame)
        local okNow, now = pcall(GetCursorPosition)
        if not okNow or type(now) ~= "number" then return end
        MyGear.turn = start + (now - from) * 0.012
        pcall(frame.SetRotation, frame, MyGear.turn)
    end)
end

function MyGear:StopTurn()
    if self.model then self.model:SetScript("OnUpdate", nil) end
end

--- "Show My Character:" ticked or unticked on the Gear page.
function MyGear:CharacterChanged()
    self:PlaceMiddle()
    if self.state and self:View() ~= "list" and self.slotButtons then self:PaintFigure(self.state) end
    -- The bags and the backup set stand under the spec choices.
    if self.state then self:PaintStrip() end
end

--- The spec drop-down as the character's choice stands.
function MyGear:SyncSpec()
    local choice, FinderUI = self.specChoice, ns.FinderUI
    if not (choice and FinderUI) then return end
    FinderUI.SyncSpecChoices(choice, self.offChoice)
    -- The blue key shows only while an Off Spec is picked.
    local key = self.keyWords and self.keyWords.offSpec
    if key then
        local on = ns.OffSpec and ns.OffSpec:On() or false
        key.words:SetText(on and L["Off Spec"] or "")
        key.arrow:SetShown(on)
        self:PlaceKeys(on)
    end
end

--- The character's name as the game shows it, and "Level 38 Warrior".
local function Who()
    local name, class
    pcall(function()
        local guid = ns.Alts and ns.Alts.PlayerGUID()
        name = guid and ns.Alts:NameOf(guid) or nil
        class = _G.UnitClass and (_G.UnitClass("player")) or nil
    end)
    local level = ns.Items and ns.Items:PlayerLevel()
    local line = ""
    if level and type(class) == "string" then
        line = L.Format("Level %d %s", level, class)
    elseif level then
        line = L.Format("Level %d", level)
    end
    return type(name) == "string" and name or "", line
end

function MyGear:PaintFigure(state)
    for slot, button in pairs(self.slotButtons) do
        self:PaintSlot(button, state.slots[slot])
    end
    local rating = state.rating
    if rating and rating.rating then
        self.ratingLabel:SetText(rating.rating.label or "")
        PaintRing(self.dots, (rating.score or 0) / 100)
    else
        self.ratingLabel:SetText("")
        PaintRing(self.dots, 0)
    end
    local count = state.upgrades
    self.countLabel:SetText(count == 1 and L["1 upgrade"] or count > 1 and L.Format("%d upgrades", count) or "")
    local name, line = Who()
    self.whoLabel:SetText(name)
    self.levelLabel:SetText(line)
    self:SyncSpec()
    self:PlaceMiddle()
    if self:CharacterOn() then
        local label = rating and rating.rating and rating.rating.label or ""
        self.smallRating:SetText(label)
        self.smallCount:SetText(self.countLabel:GetText() or "")
        PaintRing(self.smallDots, label ~= "" and (rating.score or 0) / 100 or 0)
        self:DressModel()
    end
    self:PaintBagRow()
end

--------------------------------------------------------------------------------
-- The list
--------------------------------------------------------------------------------

local HEADS = {
    { key = "slot", text = L["Slot"] },
    { key = "worn", text = L["You Wear"] },
    { key = "best", text = L["Best Upgrade"] },
    { key = "bags", text = L["In Bags"], gain = true },
    { key = "get", text = L["To Get"], gain = true },
    { key = "enchant", text = L["Enchant"], gain = true },
}

--- An enchant's color: amber when someone else has to make it.
function MyGear.EnchantTone(enchant)
    local state = enchant.source and enchant.source.state
    return (state == "skill" or state == "other") and "warn" or "good"
end

--- The three gains a slot's line shows, each a judged result or nil: the
--- best piece in the bags, the best to go and get, the best enchant. Then
--- the colors of the last two, the slot's side's own: green to wear now,
--- blue for the Off Spec, amber for later or for someone else to make.
function MyGear.ListGains(info)
    local get, tone = info.now, "good"
    if not get then get, tone = info.later, "warn" end
    if not get and not info.owned[1] then get, tone = info.offNow, "offSpec" end
    local enchant = info.enchant and info.enchant.pick
    return info.owned[1] and info.owned[1].result or nil, get and get.result or nil,
        enchant and enchant.percent or nil, tone, info.enchant and MyGear.EnchantTone(info.enchant) or "good"
end

--- The piece the Best Upgrade column names and its judged result: the
--- biggest gain you can wear now, whether it is in the bags or still to get.
function MyGear.ListBest(info)
    local mine, get = info.owned[1], info.now
    local best = mine or get or info.later or info.offNow
    if mine and get and (Finder.Shown(get.result) or 1000) > (Finder.Shown(mine.result) or 1000) then best = get end
    if best then return best.link, best.result end
end

--- What a slot's line sorts by under a heading; nil sorts last.
function MyGear.SortValue(info, key, order)
    if key == "worn" then
        local name = type(info.link) == "string" and info.link:match("%[(.-)%]")
        return name and name:lower() or nil
    end
    if key == "bags" or key == "get" or key == "enchant" then
        local bags, get, enchant = MyGear.ListGains(info)
        if key == "enchant" then return enchant end
        local result = key == "bags" and bags or key == "get" and get or nil
        return result and (Finder.Shown(result) or 1000) or nil
    end
    if key == "best" then
        if not info.mark then return nil end
        -- Wear-it-now before later, each best first.
        local _, result = MyGear.ListBest(info)
        local shown = Finder.Shown(result) or 1000
        return (info.tone == "good" and 100000 or 0) + shown
    end
    return order
end

--- The slots in the order the list shows them: sheet order, or by the
--- heading clicked (`flip` the other way round), empty values last.
function MyGear:Sorted(state)
    local key, flip = self.sortKey or "slot", self.sortFlip == true
    local lines = {}
    for order, entry in ipairs(Slots()) do
        local info = state.slots[entry[1]]
        if info then lines[#lines + 1] = { info = info, order = order, value = MyGear.SortValue(info, key, order) } end
    end
    -- Best Upgrade starts with the biggest; names and slots start at the top.
    local down = (key ~= "slot" and key ~= "worn") ~= flip
    table.sort(lines, function(a, b)
        if (a.value == nil) ~= (b.value == nil) then return a.value ~= nil end
        if a.value ~= b.value and a.value ~= nil then
            if down then return a.value > b.value end
            return a.value < b.value
        end
        return a.order < b.order
    end)
    return lines
end

--- A heading clicked: sort by it, a second click turns it round.
function MyGear:SortBy(key)
    if self.sortKey == key or (not self.sortKey and key == "slot") then
        self.sortFlip = not self.sortFlip
    else
        self.sortKey, self.sortFlip = key, false
    end
    if self.state then self:PaintList(self.state) end
end

function MyGear:BuildList()
    local list = CreateFrame("Frame", nil, self.left)
    list:SetPoint("TOPLEFT", 0, -VIEW_ROW)
    list:SetPoint("BOTTOMRIGHT", 0, 0)
    list:Hide()
    self.list = list

    local well = Theme.CreatePanel(list, "panel", "border")
    well:SetPoint("TOPLEFT", 0, 0)
    well:SetPoint("TOPRIGHT", 0, 0)
    well:SetHeight(LIST_HEAD + #Slots() * LIST_ROW + 4)
    Theme.Recess(well)
    self.listWell = well

    -- The slot names take what the longest asks; the two name columns share
    -- the rest.
    local widest = Theme.TextWidth("small", L["Bags"])
    for _, entry in ipairs(Slots()) do widest = math.max(widest, Theme.TextWidth("small", entry[2])) end
    local slotWidth = math.ceil(widest) + 14
    -- A gain's column holds its heading with the sort mark beside it, in
    -- every language.
    local right, gains = 8, {}
    for index = #HEADS, 1, -1 do
        local head = HEADS[index]
        if head.gain then
            local width = math.max(LIST_GAIN, math.ceil(Theme.TextWidth("tiny", head.text)) + 12)
            -- The bags' line has whole sizes there, "14 slots".
            if head.key ~= "enchant" then
                width = math.max(width, math.ceil(Theme.TextWidth("small", MyGear.SlotsText(30))) + 4)
            end
            gains[head.key] = { right = right, width = width }
            right = right + width + LIST_GAP
        end
    end
    local names = math.floor((LEFT - 4 - 4 - slotWidth - right) / 2)
    self.listNames = names - 8
    local across = { slot = 10, worn = 10 + slotWidth, best = 10 + slotWidth + names }

    self.heads = {}
    for _, head in ipairs(HEADS) do
        local button = CreateFrame("Button", nil, list)
        button:SetSize(Theme.TextWidth("tiny", head.text) + 20, LIST_HEAD)
        local label = Theme.CreateLabel(button, "tiny", "heading")
        if head.gain then
            button:SetWidth(gains[head.key].width)
            button:SetPoint("TOPRIGHT", -gains[head.key].right, 0)
            label:SetPoint("RIGHT", 0, 0)
        else
            button:SetPoint("TOPLEFT", across[head.key], 0)
            label:SetPoint("LEFT", 0, 0)
        end
        label:SetText(head.text)
        button.label = label
        local arrow = Theme.SortArrow(button, 8, true)
        if head.gain then arrow:SetPoint("RIGHT", label, "LEFT", -4, 0) else arrow:SetPoint("LEFT", label, "RIGHT", 4, 0) end
        arrow:Hide()
        button.arrow = arrow
        button.key = head.key
        button:SetScript("OnClick", function(self) MyGear:SortBy(self.key) end)
        button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(L["Click a heading to sort. Click it again to flip the order, and a third time for best first."], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        self.heads[#self.heads + 1] = button
    end

    self.listRows = {}
    -- One more for the bags, always the last line.
    for index = 1, #Slots() + 1 do
        local row = CreateFrame("Button", nil, list)
        row:SetHeight(LIST_ROW)
        row:SetPoint("TOPLEFT", 2, -(LIST_HEAD + (index - 1) * LIST_ROW))
        row:SetPoint("TOPRIGHT", -2, -(LIST_HEAD + (index - 1) * LIST_ROW))
        Theme.DressRow(row, index)

        local slot = Theme.CreateLabel(row, "small", "text")
        slot:SetPoint("LEFT", 8, 0)
        slot:SetWidth(slotWidth - 4)
        row.slotLabel = slot
        local worn = Theme.CreateLabel(row, "small", "text")
        worn:SetPoint("LEFT", 8 + slotWidth, 0)
        worn:SetWidth(names - 8)
        pcall(worn.SetWordWrap, worn, true)
        row.worn = worn
        row.gains = {}
        for column, at in pairs(gains) do
            local gain = Theme.CreateLabel(row, "small", "good", "RIGHT")
            gain:SetPoint("RIGHT", -(at.right - 2), 0)
            gain:SetWidth(at.width)
            row.gains[column] = gain
        end
        local best = Theme.CreateLabel(row, "small", "text")
        best:SetPoint("LEFT", 8 + slotWidth + names, 0)
        best:SetWidth(names - 8)
        pcall(best.SetWordWrap, best, true)
        row.best = best

        row:SetScript("OnEnter", function(self)
            self.over = true
            MyGear:PaintListRow(self)
            local link = rawget(self, "link")
            if type(link) == "string" then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                pcall(GameTooltip.SetHyperlink, GameTooltip, link)
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function(self)
            self.over = false
            MyGear:PaintListRow(self)
            GameTooltip:Hide()
        end)
        row:SetScript("OnClick", function(self)
            local link = rawget(self, "link")
            if type(link) == "string" and Widgets.ItemClick(nil, link) then return end
            if rawget(self, "slot") then MyGear:PickSlot(self.slot) end
        end)
        if index > #Slots() then
            row:Hide()
            self.bagLine = row
        else
            self.listRows[index] = row
        end
    end
end

--- A list line's dark glass: picked, under the mouse, or at rest.
function MyGear:PaintListRow(row)
    local picked = rawget(row, "slot") == self.slot
    local over = rawget(row, "over") == true
    row.background:SetColorTexture(Theme.Unpack(picked and "glassActive" or over and "glassHover" or row.restKey))
    row.edge:SetShown(picked or over)
    row.edge:SetColorTexture(Theme.Unpack(picked and "accentHi" or "accent"))
end

--- Put a filled line at `y`, as tall as its words ask: a long name takes
--- two lines, never cut. `less` is what is taken off each line's height.
-- @return its height
function MyGear:PlaceListRow(row, y, less)
    local words = math.max(TextHeight(row.worn, "small", self.listNames),
        TextHeight(row.best, "small", self.listNames))
    local height = (words > 18 and LIST_TALL or LIST_ROW) - (less or 0)
    row:SetHeight(height)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 2, -y)
    row:SetPoint("TOPRIGHT", -2, -y)
    row:Show()
    self:PaintListRow(row)
    return height
end

function MyGear:PaintList(state)
    local key = self.sortKey or "slot"
    for _, head in ipairs(self.heads) do
        local sorted = head.key == key and (key ~= "slot" or self.sortFlip == true)
        head.label:SetTextColor(Theme.Unpack(sorted and "text" or "heading"))
        head.arrow:SetShown(sorted)
        if sorted then
            local down = (key ~= "slot" and key ~= "worn") ~= (self.sortFlip == true)
            pcall(head.arrow.SetTexCoord, head.arrow, 0, 1, down and 0 or 1, down and 1 or 0)
        end
    end
    local lines = self:Sorted(state)
    local shown = {}
    for index, row in ipairs(self.listRows) do
        local line = lines[index]
        local info = line and line.info
        if info then
            row.slot, row.link = info.slot, info.link or false
            row.slotLabel:SetText(info.name or "")
            if info.link then
                row.worn:SetText(ns.FinderUI.ItemText(info.link))
            else
                row.worn:SetText(Colored("dim", info.held and L["Held by your two-hander"] or L["Empty"]))
            end
            local best = MyGear.ListBest(info)
            row.best:SetText(best and ns.FinderUI.ItemText(best) or "")
            local bags, get, enchant, getTone, enchantTone = MyGear.ListGains(info)
            row.gains.bags:SetText(bags and MyGear.Badge(bags) or "")
            row.gains.get:SetText(get and MyGear.Badge(get) or "")
            row.gains.get:SetTextColor(Theme.Unpack(getTone))
            row.gains.enchant:SetText(info.enchant and (enchant and ("+%d%%"):format(math.floor(enchant + 0.5))
                or L["better"]) or "")
            row.gains.enchant:SetTextColor(Theme.Unpack(enchantTone))
            shown[#shown + 1] = row
        else
            row.slot = false
            row:Hide()
        end
    end
    local withBags = self:FillBagLine(self.bagLine, state.bags)
    if withBags then shown[#shown + 1] = self.bagLine end
    local function Place(less)
        local y = LIST_HEAD
        for _, row in ipairs(shown) do y = y + self:PlaceListRow(row, y, less) end
        self.listTall = y + 4
    end
    Place(0)
    -- The bags' line never costs the backup set its room under the list:
    -- the lines close up a little instead.
    local over = withBags and self:StripOver() or 0
    if over > 0 and over <= #shown * LIST_LESS then Place(math.ceil(over / #shown)) end
    self.listWell:SetHeight(self.listTall)
end

local VIEWS = { figure = true, list = true, road = true }

--- Figure, List or Road (`myGearView`, account wide; Figure unless another
--- was picked).
function MyGear:View()
    local view = ns.db and ns.db.myGearView
    return VIEWS[view] and view or "figure"
end

function MyGear:SetView(view)
    if ns.db then ns.db.myGearView = VIEWS[view] and view or "figure" end
    self:PaintView()
    if self:View() == "road" then
        ns.GearRoad:Show()
        self.footer:SetText(L["Amber gear is for later. The road only lists gear your class can wear."])
        return
    end
    if self.state then
        -- The road shows no bags, so none were read while it was up.
        self:ReadBags(self.state)
        self:PlaceBody(self:PaintCards(self.state))
        if self:View() == "list" then self:PaintList(self.state) else self:PaintFigure(self.state) end
        self:PaintSide(self.state)
        self.footer:SetText(MyGear.FooterText(self.state))
    else
        self:Refresh()
    end
end

--- Gear Road takes the whole body: no cards, no slot side.
function MyGear:PaintView()
    local view = self:View()
    local road = view == "road"
    -- A view is built the first time it is picked: most players keep one.
    if view == "figure" and not self.figure then self:BuildFigure() end
    if view == "list" and not self.list then self:BuildList() end
    if self.figure then self.figure:SetShown(view == "figure") end
    if self.list then self.list:SetShown(view == "list") end
    self.side:SetShown(not road)
    if road and self.strip then self.strip:Hide() end
    self.hint:SetShown(road)
    if road then
        for _, card in pairs(self.cards) do card:Hide() end
        self:PlaceBody(0)
    end
    if road then
        ns.GearRoad:Build(self.body, VIEW_ROW)
        ns.GearRoad.frame:Show()
    else
        ns.GearRoad:Hide()
    end
    -- In glass the picked view is light gold and the others grey.
    local on, off = "good", "gilt"
    if GlassOn() then on, off = "accentHi", "muted" end
    self.figureButton:SetLabelColor(view == "figure" and on or off)
    self.listButton:SetLabelColor(view == "list" and on or off)
    if self.roadButton then self.roadButton:SetLabelColor(road and on or off) end
end

--------------------------------------------------------------------------------
-- The slot's side
--------------------------------------------------------------------------------

--- A row's one button: Queue It or Show the Way, or for a piece in the
--- bags Put It On. Each is made when a row first has something to press.
local function RowButton(row)
    if rawget(row, "button") then return row.button end
    local button = Widgets.CreateButton(row, "", function(self)
        local run = rawget(row, "run")
        if run then run(self) end
    end, { width = 78, height = 20 })
    button:SetPoint("BOTTOMRIGHT", -10, 6)
    row.button = button
    return button
end

local function PutOnButton(row)
    if rawget(row, "putOn") then return row.putOn end
    local gold = Widgets.CreateButton(row, L["Put It On"], function()
        local owned, bag = rawget(row, "owned"), rawget(row, "bag")
        if bag then ns.Bags:PutOn(bag.link) return end
        if owned and ns.Wear then ns.Wear:PutOn(owned.link) end
    end, { width = 78, height = 20, primary = not GlassOn() })
    gold:SetPoint("BOTTOMRIGHT", -10, 6)
    row.putOn = gold
    return gold
end

function MyGear:BuildRow(index)
    local side = self.side
    local row = CreateFrame("Button", nil, side)
    row:SetHeight(ROW_MIN)
    Theme.DressRow(row, index, 2)
    row.edge:SetColorTexture(Theme.Unpack("accentHi", 0))
    row.edge:Show()

    local icon = Theme.CreateItemIcon(row, ROW_ICON)
    icon:SetPoint("TOPLEFT", 10, -6)
    row.icon = icon

    local item = Theme.CreateLabel(row, "normal", "text")
    item:SetPoint("TOPLEFT", ROW_TEXT, -7)
    item:SetWordWrap(true)
    row.item = item
    local under = Theme.CreateLabel(row, "tiny", "muted")
    under:SetPoint("TOPLEFT", item, "BOTTOMLEFT", 0, -3)
    under:SetWordWrap(true)
    row.under = under

    local gain = Theme.CreateLabel(row, "normal", "good", "RIGHT")
    gain:SetPoint("TOPRIGHT", -10, -7)
    gain:SetWidth(GAIN_WIDTH)
    gain:SetWordWrap(true)
    row.gain = gain
    local arrow = Widgets.CreateGainArrow(row, 10)
    row.arrow = arrow

    local heading = Theme.CreateLabel(row, "tiny", "gilt")
    heading:SetPoint("LEFT", 12, 0)
    heading:Hide()
    row.headingLabel = heading

    local function Light(p)
        row.background:SetColorTexture(Motion.Mix(row.restKey, "glassHover", p))
        row.edge:SetColorTexture(Theme.Unpack("accentHi", p))
    end
    row:SetScript("OnEnter", function(self)
        self.over = true
        if rawget(self, "heading") then return end
        Motion:Blend(self, "hover", 1, 0.12, Light)
        if rawget(self, "bag") then MyGear.BagTooltip(self) return end
        if ns.FinderUI then ns.FinderUI.ShowRowTooltip(self) end
    end)
    row:SetScript("OnLeave", function(self)
        self.over = false
        Motion:Blend(self, "hover", 0, 0.18, Light)
        GameTooltip:Hide()
    end)
    -- The clicks the old list's rows take: follow, put on, link, try on,
    -- and the right-click menu.
    row:SetScript("OnClick", function(self, mouse)
        -- A bag has no upgrade quest and nothing to try on: only the game's
        -- own clicks (link it, pin its place).
        local bag = rawget(self, "bag")
        if bag then
            if mouse ~= "RightButton" and ns.FinderUI then ns.FinderUI.GameClick(bag) end
            return
        end
        -- A click on a piece puts it on the figure too (Try It On).
        local piece = mouse ~= "RightButton" and (rawget(self, "pick") or rawget(self, "owned")) or nil
        if piece and type(piece.link) == "string" then
            MyGear.tryLink = piece.link
            MyGear.figureMode = "upgrade"
            MyGear:DressModel()
        end
        if ns.FinderUI then ns.FinderUI.RowClicked(self, mouse) end
    end)
    if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    row:Hide()
    return row
end

function MyGear:BuildSide()
    local side = Theme.CreatePanel(self.body, "panel", "border")
    side:SetPoint("TOPLEFT", LEFT + GAP, 0)
    side:SetPoint("BOTTOMRIGHT", 0, 0)
    Theme.Recess(side)
    self.side = side

    local icon = Theme.CreateItemIcon(side, 36)
    icon:SetPoint("TOPLEFT", 12, -10)
    self.headIcon = icon
    local heading = Theme.CreateLabel(side, "tiny", "gilt")
    heading:SetPoint("TOPLEFT", 60, -12)
    self.headLabel = heading
    local name = Theme.CreateLabel(side, "large", "text")
    name:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -5)
    name:SetPoint("RIGHT", side, "RIGHT", -12, 0)
    self.headName = name
    local rule = Theme.CreateDivider(side, "border")
    rule:SetPoint("TOPLEFT", 1, -HEAD)
    rule:SetPoint("TOPRIGHT", -1, -HEAD)

    -- Rows are made as slots need them (PaintSide).
    self.rows = {}

    local empty = Theme.CreateLabel(side, "small", "muted", "CENTER")
    empty:SetPoint("TOP", side, "TOP", 0, -(HEAD + 40))
    empty:SetWordWrap(true)
    empty:Hide()
    self.empty = empty

    -- See All for Head: the Upgrades tab, on this slot.
    local all = Widgets.CreateButton(side, "", function() MyGear:SeeAll() end, { width = 140, height = 22 })
    all:Hide()
    self.seeAll = all
end

--- The lines a slot's side shows: what you own, the best enchant, then
--- the pieces to go and get.
function MyGear.Lines(info)
    local lines = {}
    if #info.owned > 0 then
        lines[#lines + 1] = { heading = L["In Your Bags"] }
        for _, piece in ipairs(info.owned) do lines[#lines + 1] = { owned = piece } end
    end
    if info.enchant then
        lines[#lines + 1] = { heading = L["Best Enchant"] }
        lines[#lines + 1] = { enchant = info.enchant }
    end
    if #info.picks > 0 then
        lines[#lines + 1] = { heading = L["To Go and Get"] }
        for _, pick in ipairs(info.picks) do lines[#lines + 1] = { pick = pick } end
    end
    if info.offPicks and #info.offPicks > 0 then
        lines[#lines + 1] = { heading = L["Off Spec"] }
        for _, pick in ipairs(info.offPicks) do lines[#lines + 1] = { pick = pick, off = true } end
    end
    return lines
end

--- Fill one row of the slot's side.
-- @return its height
function MyGear:FillRow(row, line, width)
    row.pick, row.owned, row.enchant, row.heading, row.run, row.bag = nil, false, nil, false, nil, nil
    if rawget(row, "button") then row.button:Hide() end
    if rawget(row, "putOn") then row.putOn:Hide() end
    row.arrow:Hide()
    row.headingLabel:Hide()
    row.background:SetColorTexture(Theme.Unpack(row.restKey))
    if not line then
        row:Hide()
        return 0
    end
    row:Show()
    if line.heading then
        row.heading = true
        Theme.SetItemIcon(row.icon, nil)
        row.item:SetText("")
        row.under:SetText("")
        row.gain:SetText("")
        row.headingLabel:SetText(line.heading)
        row.headingLabel:Show()
        row:SetHeight(HEADING_ROW)
        return HEADING_ROW
    end

    local FinderUI = ns.FinderUI
    local textWidth = width - ROW_TEXT - GAIN_WIDTH - 20
    row.item:SetWidth(textWidth)
    row.under:SetWidth(textWidth)
    local tone, buttonShown = "good", false

    if line.bag then
        tone = self:FillBag(row, line.bag)
        if line.owns then
            PutOnButton(row):Show()
            buttonShown = true
        end
    elseif line.owned then
        local piece = line.owned
        local result = piece.result or {}
        row.owned = piece
        Theme.SetItemIcon(row.icon, piece.link)
        row.item:SetText(ns.Items.ShowLink(piece.link))
        row.under:SetText(piece.where ~= "bags" and ns.UI and ns.UI.WhereText(piece.where) or "")
        local gain = MyGear.GainText(result)
        if result.skill then
            gain = L.Format("Train: %s", gain)
            tone = "loss"
        end
        row.gain:SetText(gain)
        if FinderUI.CanPutOn(piece) then
            PutOnButton(row):Show()
            buttonShown = true
        end
    elseif line.enchant then
        local Enchants = ns.Enchants
        local enchant = line.enchant
        local pick, source = enchant.pick, enchant.source
        row.enchant = enchant
        Theme.SetItemIcon(row.icon, enchant.plan and enchant.plan.link)
        row.item:SetText(Enchants:ShownName(pick.recipeID) or "")
        row.under:SetText(Enchants:Describe(source, Finder.Money) or "")
        row.gain:SetText(pick.percent and ("%+d%%"):format(math.floor(pick.percent + 0.5)) or L["better"])
        local state = source and source.state
        tone = MyGear.EnchantTone(enchant)
        if Enchants:CanQueue() then
            RowButton(row):SetText(L["Queue It"])
            row.run = function() Enchants:Queue(pick.recipeID) end
            row.button:Show()
            buttonShown = true
        elseif (state == "learn" or state == "skill") and Enchants:CanShowTheWay(pick.recipeID) then
            RowButton(row):SetText(L["Take Me There"])
            row.run = function()
                if not Enchants:ShowTheWay(pick.recipeID) then
                    ns.Print(L["Couldn't find where to learn it."])
                end
            end
            row.button:Show()
            buttonShown = true
        end
    else
        local pick = line.pick
        row.pick = FinderUI.RowPick(pick)
        Theme.SetItemIcon(row.icon, pick.link)
        row.item:SetText(ns.Items.ShowLink(pick.link))
        local under = pick.sources and pick.sources[1] and FinderUI.SourceLine(pick.sources[1]) or ""
        if pick.needs then
            under = Colored("warn", L.Format("Needs %s with %s", pick.needs.standing, pick.needs.faction))
                .. "  " .. under
        else
            under = FinderUI.WaitsFor(pick) .. under
        end
        row.under:SetText(under)
        local gain = MyGear.GainText(pick.result)
        local train = ns.WeaponSkills and ns.WeaponSkills:NeedsTraining(pick.link)
        if train then
            gain = L.Format("Train: %s", gain)
            tone = "loss"
        elseif MyGear.Later(pick) then
            tone = "warn"
        elseif line.off then
            tone = "offSpec"
        end
        row.gain:SetText(gain)
    end

    row.gain:SetTextColor(Theme.Unpack(tone))
    Tint(row.arrow, tone)
    row.arrow:ClearAllPoints()
    row.arrow:SetPoint("RIGHT", row.gain, "RIGHT", -(math.min(GAIN_WIDTH, Theme.TextWidth("normal", row.gain:GetText() or "")) + 4), 0)
    row.arrow:Show()

    local underHeight = TextHeight(row.under, "tiny", textWidth)
    local height = 7 + TextHeight(row.item, "normal", textWidth) + (underHeight > 0 and underHeight + 3 or 0) + 8
    local right = 7 + TextHeight(row.gain, "normal", GAIN_WIDTH) + (buttonShown and 4 + 20 + 6 or 8)
    height = math.max(ROW_MIN, math.ceil(math.max(height, right)))
    row:SetHeight(height)
    return height
end

--------------------------------------------------------------------------------
-- The backup weapon set (Logic/BackupWeapons.lua), at the foot of the
-- slot's side while a hand is picked and "Backup Weapon Set:" is ticked
--------------------------------------------------------------------------------

local BACKUP_HEIGHT = 262
local BACKUP_ROW = 40

local function BackupRow(parent, index)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(BACKUP_ROW)
    row.background = Theme.Fill(row, index % 2 == 0 and "glassAlt" or "glass")
    Theme.RowLine(row)
    local icon = Theme.CreateItemIcon(row, 24)
    icon:SetPoint("LEFT", 10, 0)
    row.icon = icon
    local slot = Theme.CreateLabel(row, "tiny", "gilt")
    slot:SetPoint("TOPLEFT", 42, -5)
    row.slot = slot
    local name = Theme.CreateLabel(row, "small", "text")
    name:SetPoint("TOPLEFT", slot, "BOTTOMLEFT", 0, -3)
    name:SetPoint("RIGHT", row, "RIGHT", -56, 0)
    name:SetWordWrap(true)
    row.name = name
    local score = Theme.CreateLabel(row, "small", "muted", "RIGHT")
    score:SetPoint("RIGHT", -10, 0)
    row.score = score
    return row
end

local function BackupBar(parent)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(18)
    local label = Theme.CreateLabel(bar, "small", "muted")
    label:SetPoint("LEFT", 0, 0)
    bar.label = label
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", 110, 0)
    track:SetPoint("RIGHT", -44, 0)
    track:SetHeight(8)
    track:SetColorTexture(Theme.Unpack("border", 0.6))
    bar.track = track
    local fill = bar:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("LEFT", track, "LEFT", 0, 0)
    fill:SetHeight(8)
    bar.fill = fill
    local number = Theme.CreateLabel(bar, "small", "text", "RIGHT")
    number:SetPoint("RIGHT", 0, 0)
    bar.number = number
    return bar
end

function MyGear:BuildBackup()
    local side = self.side
    local card = CreateFrame("Frame", nil, side)
    card:SetPoint("BOTTOMLEFT", 1, 1)
    card:SetPoint("BOTTOMRIGHT", -1, 1)
    card:SetHeight(BACKUP_HEIGHT)
    Theme.Fill(card, "panel")
    local rule = Theme.CreateDivider(card, "border")
    rule:SetPoint("TOPLEFT", 0, 0)
    rule:SetPoint("TOPRIGHT", 0, 0)
    local heading = Theme.CreateLabel(card, GlassOn() and "small" or "tiny", GlassOn() and "accent" or "gilt")
    heading:SetPoint("TOPLEFT", 12, -10)
    heading:SetText(L["Backup Weapon Set"])
    card.heading = heading

    card.rows = { BackupRow(card, 1), BackupRow(card, 2) }
    card.rows[1]:SetPoint("TOPLEFT", 0, -28)
    card.rows[1]:SetPoint("TOPRIGHT", 0, -28)
    card.rows[2]:SetPoint("TOPLEFT", card.rows[1], "BOTTOMLEFT", 0, 0)
    card.rows[2]:SetPoint("TOPRIGHT", card.rows[1], "BOTTOMRIGHT", 0, 0)

    card.wornBar, card.backupBar = BackupBar(card), BackupBar(card)
    card.wornBar:SetPoint("TOPLEFT", 12, -(28 + BACKUP_ROW * 2 + 10))
    card.wornBar:SetPoint("RIGHT", card, "RIGHT", -12, 0)
    card.backupBar:SetPoint("TOPLEFT", card.wornBar, "BOTTOMLEFT", 0, -4)
    card.backupBar:SetPoint("RIGHT", card, "RIGHT", -12, 0)

    local line = Theme.CreateLabel(card, "small", "good")
    line:SetPoint("TOPLEFT", card.backupBar, "BOTTOMLEFT", 0, -8)
    line:SetPoint("RIGHT", card, "RIGHT", -12, 0)
    line:SetWordWrap(true)
    card.line = line

    local label = L["Put Them On"]
    local button = Widgets.CreateButton(card, label, function()
        if ns.BackupWeapons then ns.BackupWeapons:PutOn() end
    end, { width = math.max(100, Theme.TextWidth("normal", label) + 28), height = 22, primary = true })
    button:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -8)
    card.button = button

    local foot = Theme.CreateLabel(card, "tiny", "muted")
    foot:SetPoint("BOTTOMLEFT", 12, 10)
    foot:SetPoint("RIGHT", card, "RIGHT", -12, 0)
    foot:SetWordWrap(true)
    foot:SetText(L["Equipment picks the best main hand and off hand you carry. There is nothing to set up."])
    card.foot = foot

    card:Hide()
    self.backupCard = card
    return card
end

--- The backup set to show, or nil: the switch on, a hand picked, a set.
function MyGear:BackupSet()
    local Backup = ns.BackupWeapons
    if not (Backup and Backup.On()) then return nil end
    if self.slot ~= MAIN_HAND and self.slot ~= OFF_HAND then return nil end
    if self:View() == "road" then return nil end
    local ok, set = pcall(Backup.Set, Backup)
    return ok and set or nil
end

--- Fill the card; nil (and hidden) when there is nothing to show.
function MyGear:PaintBackup()
    if not self.side then return nil end
    local set = self:BackupSet()
    if not set then
        if self.backupCard then self.backupCard:Hide() end
        return nil
    end
    local card = self.backupCard or self:BuildBackup()
    local Backup = ns.BackupWeapons
    local names = {}
    for _, entry in ipairs(Slots()) do names[entry[1]] = entry[2] end
    local pieces = set.mode == "pair" and { { MAIN_HAND, set.main }, { OFF_HAND, set.off } }
        or { { MAIN_HAND, set.two } }
    for index, row in ipairs(card.rows) do
        local entry = pieces[index]
        if entry then
            local piece = entry[2]
            Theme.SetItemIcon(row.icon, piece.link)
            row.slot:SetText(names[entry[1]] or "")
            row.name:SetText((ns.Items.ShowLink(piece.link) or "") .. "  "
                .. Colored("muted", Backup.WhereWords(piece.where)))
            row.score:SetText(tostring(math.floor(piece.score + 0.5)))
            row:Show()
        else
            row:Hide()
        end
    end
    local top = 28 + BACKUP_ROW * #pieces + 10
    card.wornBar:ClearAllPoints()
    card.wornBar:SetPoint("TOPLEFT", 12, -top)
    card.wornBar:SetPoint("RIGHT", card, "RIGHT", -12, 0)

    local most = math.max(set.score, set.against, 1)
    for _, entry in ipairs({ { card.wornBar, set.against, "accent",
        set.mode == "pair" and L["Your Two-Hander:"] or L["Your Pair:"] },
        { card.backupBar, set.score, "good", L["Backup Set:"] } }) do
        local bar, value = entry[1], entry[2]
        bar.label:SetText(entry[4])
        bar.number:SetText(tostring(math.floor(value + 0.5)))
        local okWidth, width = pcall(bar.track.GetWidth, bar.track)
        if not (okWidth and type(width) == "number" and width > 0) then width = 120 end
        bar.fill:SetWidth(math.max(1, width * value / most))
        bar.fill:SetColorTexture(Theme.Unpack(entry[3]))
    end

    if set.beats then
        local how = set.percent and ("%+d%%"):format(math.floor(set.percent + 0.5)) or L["better stats"]
        card.line:SetText(set.mode == "pair" and L.Format("Your backup set now beats your two-hander by %s", how)
            or L.Format("Your backup set now beats your pair by %s", how))
        card.line:Show()
    elseif set.mode == "pair" and Backup.Carried(set) then
        card.line:SetText(Colored("muted", L["Your two-hander wins for now. The pair stays in your bags."]))
        card.line:Show()
    else
        card.line:SetText("")
        card.line:Hide()
    end
    card.button:SetShown(set.beats and Backup.Carried(set) and true or false)
    card:Show()
    return set
end

--------------------------------------------------------------------------------
-- The backup set strip (the owner said build it from the mockup,
-- 2026-11-27): under the figure or the list whatever slot is picked, while
-- "Backup Weapon Set:" is ticked. A click picks the main hand, which opens
-- the full card on the slot's side.
--------------------------------------------------------------------------------

local STRIP_HEAD = 24
local STRIP_ROW = 28
local STRIP_HEIGHT = STRIP_HEAD + STRIP_ROW + 2

local function StripPiece(parent)
    local piece = CreateFrame("Frame", nil, parent)
    piece:SetHeight(STRIP_ROW)
    local icon = Theme.CreateItemIcon(piece, 20)
    icon:SetPoint("LEFT", 10, 0)
    piece.icon = icon
    local name = Theme.CreateLabel(piece, "small", "text")
    name:SetPoint("LEFT", 36, 0)
    name:SetPoint("RIGHT", piece, "RIGHT", -6, 0)
    name:SetWordWrap(true)
    piece.name = name
    return piece
end

function MyGear:BuildStrip()
    local strip = CreateFrame("Button", nil, self.left)
    strip:SetHeight(STRIP_HEIGHT)
    strip.background = Theme.Fill(strip, "glass")
    Theme.RowLine(strip)
    local split = strip:CreateTexture(nil, "BACKGROUND", nil, 1)
    split:SetPoint("TOPLEFT", 0, -STRIP_HEAD)
    split:SetPoint("TOPRIGHT", 0, -STRIP_HEAD)
    split:SetHeight(1)
    split:SetColorTexture(Theme.Unpack("border", 0.6))
    Theme.RowEdge(strip):SetColorTexture(Theme.Unpack("accent"))

    local label = Theme.CreateLabel(strip, "small", "gilt")
    label:SetPoint("TOPLEFT", 10, -6)
    label:SetText(L["Backup Set:"])
    strip.label = label
    local status = Theme.CreateLabel(strip, "small", "muted")
    status:SetPoint("LEFT", label, "RIGHT", 8, 0)
    strip.status = status

    local words = L["Put Them On"]
    local button = Widgets.CreateButton(strip, words, function()
        if ns.BackupWeapons then ns.BackupWeapons:PutOn() end
    end, { width = math.max(100, Theme.TextWidth("normal", words) + 28), height = 20, primary = true })
    button:SetPoint("TOPRIGHT", -6, -2)
    strip.button = button
    local scores = Theme.CreateLabel(strip, "tiny", "muted", "RIGHT")
    scores:SetPoint("TOPRIGHT", -10, -7)
    strip.scores = scores
    status:SetPoint("RIGHT", scores, "LEFT", -8, 0)

    strip.pieces = { StripPiece(strip), StripPiece(strip) }
    strip.pieces[1]:SetPoint("TOPLEFT", 0, -STRIP_HEAD)
    strip.pieces[1]:SetPoint("RIGHT", strip, "CENTER", 0, 0)
    strip.pieces[2]:SetPoint("TOPLEFT", strip, "TOP", 0, -STRIP_HEAD)
    strip.pieces[2]:SetPoint("RIGHT", strip, "RIGHT", 0, 0)

    strip:SetScript("OnEnter", function(frame)
        frame.background:SetColorTexture(Theme.Unpack("glassHover"))
        frame.edge:Show()
    end)
    strip:SetScript("OnLeave", function(frame)
        frame.background:SetColorTexture(Theme.Unpack("glass"))
        frame.edge:Hide()
    end)
    strip:SetScript("OnClick", function() MyGear:PickSlot(MAIN_HAND) end)
    strip:Hide()
    self.strip = strip
    return strip
end

--- How far down the left side the figure or the list reaches.
function MyGear:StripTop()
    if self:View() == "list" then
        return VIEW_ROW + (self.listTall or LIST_HEAD + #Slots() * LIST_ROW + 4) + 8
    end
    if self.state and self.state.bags then return self:FootBottom() + self.BAG_ROW + 10 end
    return self:FootBottom() + (self:CharacterOn() and 4 or 0)
end

--- How far down the slots reach, with the spec choices under them while the
--- character shows. The bags' row starts there.
function MyGear:FootBottom()
    local top = VIEW_ROW + (#LEFT_SLOTS + 1) * (self.slotTall or SLOT_HEIGHT) + 8 + 10
    if self:CharacterOn() then top = top + 34 end
    return top
end

--- How much too low the strip would reach under the figure or the list, 0
--- when it fits or none is wanted.
function MyGear:StripOver()
    local Backup = ns.BackupWeapons
    if not (Backup and Backup.On()) then return 0 end
    local ok, height = pcall(self.left.GetHeight, self.left)
    if not ok or type(height) ~= "number" or height <= 0 then return 0 end
    return math.max(0, self:StripTop() + STRIP_HEIGHT - height)
end

--- Fill the strip; hidden with the switch off, on the road, or with no
--- room left under the figure.
function MyGear:PaintStrip()
    if not self.left then return nil end
    -- The backup set switched on or off moves what is above it.
    if self:View() == "figure" then
        self:PlaceMiddle()
        self:PaintBagRow()
    end
    local Backup = ns.BackupWeapons
    if not (Backup and Backup.On()) or self:View() == "road" then
        if self.strip then self.strip:Hide() end
        return nil
    end
    local strip = self.strip or self:BuildStrip()
    local okSet, set = pcall(Backup.Set, Backup)
    if not okSet then set = nil end
    local missing
    if not set then
        local okMissing, mode = pcall(Backup.Missing, Backup)
        missing = okMissing and mode or nil
        if not missing then
            strip:Hide()
            return nil
        end
    end
    local top = self:StripTop()
    if self:StripOver() > 0 then
        strip:Hide()
        return nil
    end
    strip:ClearAllPoints()
    strip:SetPoint("TOPLEFT", self.left, "TOPLEFT", 0, -top)
    strip:SetPoint("TOPRIGHT", self.left, "TOPRIGHT", 0, -top)

    if not set then
        strip.status:SetText(missing == "pair" and L["You carry no main hand and off hand to switch to yet."]
            or L["You carry no two-hander to switch to yet."])
        strip.scores:SetText("")
        strip.button:Hide()
        for _, piece in ipairs(strip.pieces) do piece:Hide() end
        strip:SetHeight(STRIP_HEAD)
        strip:Show()
        return nil
    end

    strip:SetHeight(STRIP_HEIGHT)
    local pair = set.mode == "pair"
    if set.beats then
        local how = set.percent and ("%+d%%"):format(math.floor(set.percent + 0.5)) or L["better stats"]
        strip.status:SetText(Colored("good", L.Format(pair and "Beats your two-hander by %s" or "Beats your pair by %s", how)))
    else
        strip.status:SetText(pair and L["Your two-hander wins for now."] or L["Your pair wins for now."])
    end
    local putOn = set.beats and Backup.Carried(set) and true or false
    strip.button:SetShown(putOn)
    if putOn then
        strip.scores:SetText("")
    else
        strip.scores:SetText(("%s %d   %s %d"):format(pair and L["Your Two-Hander:"] or L["Your Pair:"],
            math.floor(set.against + 0.5), L["Backup Set:"], math.floor(set.score + 0.5)))
    end
    local pieces = pair and { set.main, set.off } or { set.two }
    for index, frame in ipairs(strip.pieces) do
        local piece = pieces[index]
        if piece then
            Theme.SetItemIcon(frame.icon, piece.link)
            frame.name:SetText((ns.Items.ShowLink(piece.link) or "") .. "  "
                .. Colored("muted", Backup.WhereWords(piece.where)))
            frame:Show()
        else
            frame:Hide()
        end
    end
    strip:Show()
    return set
end

--- The slot picked, on the right: what is worn, then its lines.
function MyGear:PaintSide(state)
    local bags = self.slot == MyGear.BAGS and state.bags or nil
    local info = bags and { owned = {}, picks = {}, link = bags.link } or state.slots[self.slot]
    if not info then return end
    local side = self.side
    local okWidth, width = pcall(side.GetWidth, side)
    if not (okWidth and type(width) == "number" and width > 100) then width = WIDTH - PAD * 2 - LEFT - GAP end

    self:PlaceHead(bags)
    self.headLabel:SetText(L["You Wear"] .. "  " .. Colored("muted", info.name or ""))
    Theme.SetItemIcon(self.headIcon, info.link)
    if info.link then
        self.headName:SetText(ns.Items.ShowLink(info.link))
    else
        self.headName:SetText(Colored("dim", info.held and L["Held by your two-hander"] or L["Empty"]))
    end

    if bags then self:PaintBagHead(bags) end

    local lines = bags and MyGear.BagLines(bags) or MyGear.Lines(info)
    self.lines = lines
    local used = HEAD + 1
    -- The backup weapon set's card takes the foot of the side; the rows
    -- stop above it.
    local backup = self:PaintBackup()
    self:PaintStrip()
    local room = math.huge
    if backup then
        local okHeight, height = pcall(side.GetHeight, side)
        if okHeight and type(height) == "number" and height > 0 then
            room = height - BACKUP_HEIGHT - 40
        end
    end
    for index = 1, ROWS do
        local line = lines[index]
        if line and used + ROW_MIN > room then line = nil end
        local row = self.rows[index]
        if not row and line then
            row = self:BuildRow(index)
            self.rows[index] = row
        end
        local height = row and self:FillRow(row, line, width - 2)
        if line then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", side, "TOPLEFT", 1, -used)
            row:SetPoint("TOPRIGHT", side, "TOPRIGHT", -1, -used)
            used = used + height
        end
    end

    if #lines == 0 then
        local words
        if bags then
            words = L["Nothing you can get now beats your bags."]
        elseif not state.found then
            words = L["Looking for your next upgrade..."]
        elseif ns.Alts and ns.Alts:PlayerSkipped() then
            words = L["Upgrades are skipped for this character. Untick it in Settings, or type /beq skip off."]
        else
            words = L["Nothing on offer beats what you wear here."]
        end
        self.empty:SetWidth(width - 40)
        self.empty:SetText(words)
        self.empty:Show()
    else
        self.empty:Hide()
    end

    if #info.picks > 0 then
        local label = L.Format("See All for %s", info.name or "")
        self.seeAll:SetText(label)
        self.seeAll:SetWidth(math.max(120, Theme.TextWidth("normal", label) + 28))
        self.seeAll:ClearAllPoints()
        self.seeAll:SetPoint("TOPLEFT", side, "TOPLEFT", 12, -(used + 10))
        self.seeAll:Show()
    else
        self.seeAll:Hide()
    end
end

--- See All: Find Upgrades, narrowed to the slot picked here.
function MyGear:SeeAll()
    local Find, Gear = ns.FindUpgrades, ns.GearWindow
    if not (Find and Gear and self.slot) then return end
    Gear:ShowTab("find")
    Find:SetSlot(self.slot)
end

--- A slot clicked: light it and show it on the right. Nothing is read
--- again.
function MyGear:PickSlot(slot)
    local state = self.state
    if not (state and (state.slots[slot] or (slot == MyGear.BAGS and state.bags))) then return end
    self.slot = slot
    self.tryLink = nil
    if self:View() == "list" then
        for _, row in ipairs(self.listRows) do
            if Shown(row) then self:PaintListRow(row) end
        end
        if Shown(self.bagLine) then self:PaintListRow(self.bagLine) end
    else
        for _, button in pairs(self.slotButtons or {}) do self:PaintSlotLight(button) end
        if self.bagRow then self:PaintSlotLight(self.bagRow) end
        self:DressModel()
    end
    self:PaintSide(state)
end

--------------------------------------------------------------------------------
-- Building
--------------------------------------------------------------------------------

function MyGear:Build(area)
    if self.page then return self.page end
    if not area then return nil end

    local page = CreateFrame("Frame", nil, area)
    page:SetAllPoints(area)
    Theme.Fill(page, "window")
    page:Hide()
    self.page = page

    self:BuildCards()

    -- Everything under the cards: it moves up when no card shows.
    local body = CreateFrame("Frame", nil, page)
    self.body = body

    local left = CreateFrame("Frame", nil, body)
    left:SetPoint("TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", 0, 0)
    left:SetWidth(LEFT)
    self.left = left

    -- View: Figure or List, and what a click does.
    local view = Theme.CreateLabel(left, "small", "gilt")
    view:SetPoint("TOPLEFT", 2, -5)
    view:SetText(L["View:"])
    local figureButton = Widgets.CreateButton(left, L["Figure"], function() MyGear:SetView("figure") end,
        { width = math.max(60, Theme.TextWidth("normal", L["Figure"]) + 24), height = 20 })
    figureButton:SetPoint("LEFT", view, "RIGHT", 8, 0)
    local listButton = Widgets.CreateButton(left, L["List"], function() MyGear:SetView("list") end,
        { width = math.max(52, Theme.TextWidth("normal", L["List"]) + 24), height = 20 })
    listButton:SetPoint("LEFT", figureButton, "RIGHT", 6, 0)
    self.figureButton, self.listButton = figureButton, listButton
    local roadButton = Widgets.CreateButton(left, L["Road"], function() MyGear:SetView("road") end,
        { width = math.max(52, Theme.TextWidth("normal", L["Road"]) + 24), height = 20 })
    roadButton:SetPoint("LEFT", listButton, "RIGHT", 6, 0)
    self.roadButton = roadButton
    -- Gear Road's one hint; the figure has the color key there.
    local hint = Theme.CreateLabel(left, "tiny", "muted", "RIGHT")
    hint:SetPoint("TOPRIGHT", self.body, "TOPRIGHT", -4, -7)
    hint:SetText(L["Click a stop to see every piece it opens."])
    hint:Hide()
    self.hint = hint

    self:BuildSide()

    -- The footer: how much waits on the left, the version on the right.
    local rule = Theme.CreateDivider(page, "border")
    rule:SetPoint("BOTTOMLEFT", PAD, FOOTER - 2)
    rule:SetPoint("BOTTOMRIGHT", -PAD, FOOTER - 2)
    local footer = Theme.CreateLabel(page, "small", "muted")
    footer:SetPoint("BOTTOMLEFT", PAD, 10)
    self.footer = footer
    local version = Theme.CreateLabel(page, "tiny", "dim", "RIGHT")
    version:SetPoint("BOTTOMRIGHT", -PAD, 10)
    version:SetText(ns.VersionLabel and ns.VersionLabel() or "")
    self.versionLabel = version

    self:PaintView()
    return page
end

--- The body sits under the cards, or at the top when none shows.
function MyGear:PlaceBody(cards)
    local top = (cards > 0 and (CARDS_TOP + CARD_HEIGHT + 10) or CARDS_TOP) + self:SwitchRoom()
    if self.bodyTop == top then return end
    self.bodyTop = top
    self.body:ClearAllPoints()
    self.body:SetPoint("TOPLEFT", self.page, "TOPLEFT", PAD, -top)
    self.body:SetPoint("BOTTOMRIGHT", self.page, "BOTTOMRIGHT", -PAD, FOOTER + 4)
end

--- "11 slots have an upgrade. 3 have a better enchant."
function MyGear.FooterText(state)
    if not state.found then return L["Looking for your next upgrade..."] end
    local parts = {}
    local slots, enchants = state.upgrades, state.enchants
    if slots == 1 then
        parts[#parts + 1] = L["1 slot has an upgrade."]
    elseif slots > 1 then
        parts[#parts + 1] = L.Format("%d slots have an upgrade.", slots)
    end
    if enchants == 1 then
        parts[#parts + 1] = L["1 has a better enchant."]
    elseif enchants > 1 then
        parts[#parts + 1] = L.Format("%d have a better enchant.", enchants)
    end
    if #parts == 0 then return L["Nothing on offer beats what you wear right now."] end
    return table.concat(parts, " ")
end

--------------------------------------------------------------------------------
-- Looking and drawing
--------------------------------------------------------------------------------

--- Draw the page from a scan (nil before the first one is in).
function MyGear:Present(found)
    if not self.page then return nil end
    self.lastFound = found
    local off = ns.OffSpec and ns.OffSpec:On() and self.offFound or nil
    -- With the Off Spec's gear on, the page follows the Off Spec's scan.
    if off and MyGear.OffWorn() then found, off = off, nil end
    local state = self:Read(found, off)
    self.state = state
    self.slot = self:ChooseSlot(state)
    self.painting = true
    pcall(self.PaintSwitch, self)
    self.painting = false
    -- Gear Road draws from its own scan (UI/GearRoad.lua).
    if self:View() == "road" then return state end
    self:PlaceBody(self:PaintCards(state))
    if self:View() == "list" then self:PaintList(state) else self:PaintFigure(state) end
    self:PaintSide(state)
    self.footer:SetText(MyGear.FooterText(state))
    return state
end

--- Look and draw: the finder's scan when it is up to date, else what
--- shows stays while a new one is made a slice per frame.
--- The Off Spec's scan (Logic/OffSpec.lua), kept while fresh, else made
--- a slice per frame and drawn when in. Nothing with Off Spec on None.
function MyGear:LookOff()
    if not (ns.OffSpec and ns.OffSpec:On()) then
        self.offFound = nil
        return
    end
    local kept = Finder:OffFound(0)
    if kept then
        self.offFound = kept
        return
    end
    self.offFound = self.offFound or Finder:OffLatest()
    Finder:ScanOff(0, function(off)
        if not MyGear:IsShown() then return end
        if off then MyGear.offFound = off end
        if MyGear.lastFound then MyGear:Present(MyGear.lastFound) end
    end)
end

function MyGear:Refresh()
    if not self:IsShown() then return nil end
    if self:View() == "road" then
        self.footer:SetText(L["Amber gear is for later. The road only lists gear your class can wear."])
        return ns.GearRoad:Refresh()
    end
    self:LookOff()
    local found = Finder:Fresh()
    if found then return self:Present(found) end
    if not self.state then self:Present(Finder.latest) end
    Finder:ScanInBackground(function(scan)
        if not MyGear:IsShown() then return end
        MyGear:Present(scan)
        -- Gear changed, or the item answers came in, while the scan ran:
        -- look once more. Each scan clears the mark, so this stops as
        -- soon as a scan runs with nothing changing under it.
        if Finder.stale and not Finder.background then MyGear:RefreshSoon() end
    end)
    return self.state
end

--- A new scan is in while the page is out of sight: the old one goes.
function MyGear:LetGo()
    if self:IsShown() then return end
    self.state, self.lastFound = nil, nil
end

--- Once for a burst of events, and only while the page shows.
function MyGear:RefreshSoon()
    if not self:IsShown() or self.pending then return end
    self.pending = true
    C_Timer.After(0.5, function()
        MyGear.pending = false
        MyGear:Refresh()
    end)
end

--- Gear went on or came off: the slots and Switch Gear's row follow at
--- once, from the last scan. The new scan's gains come when it is in.
function MyGear:WornSoon()
    if self.wornPending or not (C_Timer and self:IsShown()) then return end
    self.wornPending = true
    C_Timer.After(0.1, function()
        MyGear.wornPending = false
        if not (MyGear:IsShown() and MyGear.lastFound) then return end
        -- A swap under way draws once, when it is done.
        if ns.SwitchGear and ns.SwitchGear.queue then return end
        MyGear.bagsFor = nil
        MyGear:Present(MyGear.lastFound)
    end)
end

--- Draw again from what was read: a tag or a button changed, no gear did.
function MyGear:Redraw()
    if self:IsShown() and self.state then self:PaintSide(self.state) end
end

function MyGear:OnTrackingChanged()
    self:Redraw()
end

function MyGear:OnUpgradeQuestChanged()
    self:Redraw()
end

--- Is the page on screen? Not while its window is closed or folded, so
--- nothing here runs then.
function MyGear:IsShown()
    return Theme.OnScreen(self.page)
end

--- Open on a slot (an Alt-click on the character sheet). The window is
--- already on My Gear, or about to be: the next draw starts on this slot.
function MyGear:Ask(slot)
    self.asked = slot
    -- A slot shows on the figure or the list, not on the road.
    if self:View() == "road" and self.page then self:SetView("figure") end
    if self:IsShown() and self.state and self.state.slots[slot] then
        self.asked = nil
        self:PickSlot(slot)
    end
end

function MyGear:Show()
    if not self.page then return end
    local was = self:IsShown()
    self.page:Show()
    -- A new look starts on the first slot with something better.
    if not was then self.slot = nil end
    self:Refresh()
end

function MyGear:Hide()
    if self.page then self.page:Hide() end
end

local EVENTS = {
    "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "QUEST_TURNED_IN", "TRAIT_CONFIG_UPDATED",
    "ZONE_CHANGED_NEW_AREA",
}

function MyGear:OnEnable()
    for _, event in ipairs(EVENTS) do
        ns.RegisterEvent(self, event, self.RefreshSoon)
    end
    ns.OnWornMoved(self, self.WornSoon)
    ns.RegisterEvent(self, "PLAYER_REGEN_DISABLED", function() MyGear:PaintSwap(true) end)
    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function() MyGear:PaintSwap(false) end)
    -- A stack growing or shrinking changes no upgrade; gear coming or
    -- going does.
    ns.RegisterEvent(self, "BAG_UPDATE_DELAYED", function()
        MyGear:LookAtBags()
        if type(Finder.CarriedMoved) ~= "function" or Finder:CarriedMoved("myGear") then
            MyGear:RefreshSoon()
        end
    end)
    ns.RegisterEvent(self, "GET_ITEM_INFO_RECEIVED", function(_, _, itemID) MyGear:OnBagName(itemID) end)
    -- While the page is up the finder keeps asking the server about gear
    -- it has not seen, as it does for the old list, and the page looks
    -- again once the answers are in.
    local before = Finder.keepAsking
    Finder.keepAsking = function()
        if MyGear:IsShown() then return true end
        return type(before) == "function" and before() or false
    end
    Finder:WatchAnswers(function(again, done)
        if again or done then MyGear:RefreshSoon() end
    end)
end

if ns.GearWindow then ns.GearWindow:AddPage("gear", MyGear) end
