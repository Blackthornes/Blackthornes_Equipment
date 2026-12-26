-- Blackthornes Equipment -- UI/MyGearBags.lua
-- Your bags on My Gear (UI/MyGear.lua): a row at the foot of the figure
-- with each bag's size and an arrow on the smallest, the last line of the
-- List view, and on the slot's side the bigger bags you can put on or go
-- and get. Logic/Bags.lua finds them; nothing is judged here.
--
-- "Show My Bags:" on the Gear page (`showMyBags`, on to start; never
-- rename it) turns all of it off.

local _, ns = ...
local L = ns.L

local MyGear = ns.MyGear
local Theme = ns.Theme
local Widgets = ns.Widgets
local Finder = ns.Finder

local Colored, Shown = Theme.Colored, Theme.Shown

-- What `MyGear.slot` holds while the bags are picked.
MyGear.BAGS = "bags"

local ICON = 32
local ICON_GAP = 6
local EDGE = 4
-- The row's height, and where its words start.
MyGear.BAG_ROW = 40
local WORDS = EDGE + 4 * (ICON + ICON_GAP) + 4
-- A bag that is no ordinary one (a quiver) is dimmed.
local DIM = 0.42

--- "14 slots".
function MyGear.SlotsText(count)
    return L.Format("%d slots", count or 0)
end

-- The bags whose name the game has yet to send, by item ID: true while
-- waited for, false once it answered. Each is waited for once, so an item
-- the game has no name for is not drawn again and again.
local waiting = {}

--- A bag's name as a link, the game's own once it has the item, else the
--- shipped name, so a row never waits blank.
local function NameOf(link)
    local shown = ns.Items.ShowLink(link)
    local itemID = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    if type(shown) == "string" and shown:find("|h", 1, true) then
        return shown
    end
    if itemID and waiting[itemID] == nil then waiting[itemID] = true end
    local row = itemID and ns.BagData.ITEMS[itemID]
    if not row then return shown or "" end
    return ns.Items.ColorName(itemID, "[" .. row[3] .. "]")
end

--------------------------------------------------------------------------------
-- The row under the figure
--------------------------------------------------------------------------------

local function BuildIcon(row, index)
    local well = CreateFrame("Frame", nil, row)
    well:SetSize(ICON, ICON)
    well:SetPoint("LEFT", EDGE + (index - 1) * (ICON + ICON_GAP), 0)
    Theme.Fill(well, "well")
    Theme.Border(well, "border")
    local icon = Theme.CreateItemIcon(row, ICON)
    icon:SetPoint("CENTER", well, "CENTER", 0, 0)

    local over = (row:GetFrameLevel() or 1) + 3
    local strip = CreateFrame("Frame", nil, row)
    strip:SetSize(ICON - 2, 13)
    strip:SetPoint("BOTTOM", well, "BOTTOM", 0, 1)
    pcall(strip.SetFrameLevel, strip, over)
    -- The size needs a dark ground to read on, as a slot's gain does.
    local band = Theme.Fill(strip, "well", 0.85)
    local Glass = ns.GlassLook
    if Glass and Glass.On() and band and band.SetColorTexture then band:SetColorTexture(0, 0, 0, 0.82) end
    local size = Theme.CreateLabel(strip, "tiny", "text", "CENTER")
    size:SetPoint("CENTER", 0, 0)

    local mark = CreateFrame("Frame", nil, row)
    mark:SetAllPoints(well)
    pcall(mark.SetFrameLevel, mark, over)
    local arrow = Widgets.CreateGainArrow(mark, 12)
    arrow:SetPoint("CENTER", well, "TOPRIGHT", -2, -2)
    return { icon = icon, strip = strip, size = size, mark = mark, arrow = arrow }
end

function MyGear:BuildBagRow()
    local row = CreateFrame("Button", nil, self.figure)
    row:SetHeight(self.BAG_ROW)
    row.slot = MyGear.BAGS
    row.icons = {}
    for index = 1, 4 do row.icons[index] = BuildIcon(row, index) end
    local label = Theme.CreateLabel(row, "tiny", "muted")
    label:SetPoint("TOPLEFT", WORDS, -5)
    label:SetText(L["Bags"])
    local total = Theme.CreateLabel(row, "small", "text")
    total:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -2)
    row.label, row.total = label, total

    row:SetScript("OnEnter", function(self)
        self.over = true
        MyGear:PaintSlotLight(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Your backpack is counted too."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function(self)
        self.over = false
        MyGear:PaintSlotLight(self)
        GameTooltip:Hide()
    end)
    row:SetScript("OnClick", function() MyGear:PickSlot(MyGear.BAGS) end)
    self.bagRow = row
    return row
end

--- Fill the row from the last look; hidden with the switch off or while
--- the bags can't be read.
function MyGear:PaintBagRow()
    if not self.figure then return end
    local bags = self.state and self.state.bags
    if not bags then
        if self.bagRow then self.bagRow:Hide() end
        return
    end
    local row = self.bagRow or self:BuildBagRow()
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", self.left, "TOPLEFT", 0, -self:FootBottom())
    row.total:SetText(MyGear.SlotsText(bags.total))
    row:SetWidth(WORDS + 14 + math.ceil(math.max(Theme.TextWidth("small", MyGear.SlotsText(bags.total)),
        Theme.TextWidth("tiny", L["Bags"]))))
    for index, part in ipairs(row.icons) do
        local bag = bags.bags[index]
        Theme.SetItemIcon(part.icon, bag.link)
        Theme.SetBorderColor(part.icon, "border")
        local light = bag.special and DIM or 1
        part.icon.icon:SetVertexColor(light, light, light)
        local sized = bag.link and not bag.special
        part.strip:SetShown(sized and true or false)
        part.size:SetText(sized and bag.size or "")
        local marked = bags.tone and bags.smallest == index
        part.mark:SetShown(marked and true or false)
        if marked then pcall(part.arrow.SetVertexColor, part.arrow, Theme.Unpack(bags.tone)) end
    end
    row:Show()
    self:PaintSlotLight(row)
end

--------------------------------------------------------------------------------
-- The List view's last line
--------------------------------------------------------------------------------

--- Fill the line, or hide it. True when it shows.
function MyGear:FillBagLine(row, bags)
    if not (bags and bags.smallest) then
        row.slot = false
        row:Hide()
        return false
    end
    local mine, get = bags.owned[1], bags.picks[1]
    local later = get and get.needs
    local best = (not mine or (get and not later)) and get or mine
    local ItemText = ns.FinderUI.ItemText
    row.slot, row.link = MyGear.BAGS, bags.link or false
    row.slotLabel:SetText(L["Bags"])
    row.worn:SetText(bags.link and ItemText(NameOf(bags.link)) or Colored("dim", L["Empty"]))
    row.best:SetText(best and ItemText(NameOf(best.link)) or "")
    row.gains.bags:SetText(mine and MyGear.SlotsText(mine.size) or "")
    row.gains.get:SetText(get and MyGear.SlotsText(get.size) or "")
    row.gains.get:SetTextColor(Theme.Unpack(later and "warn" or "good"))
    row.gains.enchant:SetText("")
    return true
end

--------------------------------------------------------------------------------
-- The slot's side
--------------------------------------------------------------------------------

--- The lines under the head: the bags to put on, then those to go and get.
function MyGear.BagLines(bags)
    local lines = {}
    for _, part in ipairs({ { L["In Your Bags"], bags.owned, true }, { L["To Go and Get"], bags.picks } }) do
        if part[2][1] then
            lines[#lines + 1] = { heading = part[1] }
            for _, bag in ipairs(part[2]) do lines[#lines + 1] = { bag = bag, owns = part[3] } end
        end
    end
    return lines
end

--- The head's big line stands beside the icon alone when it has no small
--- line over it: an empty bag slot.
function MyGear:PlaceHead(bags)
    local alone = bags and not bags.link and true or false
    if self.headWell then self.headWell:SetShown(alone) end
    if (self.headAlone or false) == alone then return end
    self.headAlone = alone
    self.headName:ClearAllPoints()
    if alone then
        self.headName:SetPoint("LEFT", self.headIcon, "RIGHT", 12, 0)
    else
        self.headName:SetPoint("TOPLEFT", self.headLabel, "BOTTOMLEFT", 0, -5)
    end
    self.headName:SetPoint("RIGHT", self.side, "RIGHT", -12, 0)
end

--- "Your Smallest Bag  6 slots" over its name, or "Empty Bag Slot" beside a
--- dark well.
function MyGear:PaintBagHead(bags)
    if bags.link then
        self.headLabel:SetText(L["Your Smallest Bag"] .. "  " .. Colored("muted", MyGear.SlotsText(bags.size)))
        self.headName:SetText(NameOf(bags.link))
        return
    end
    self.headLabel:SetText("")
    self.headName:SetText(bags.smallest and L["Empty Bag Slot"] or L["Bags"])
    if not self.headWell then
        local well = CreateFrame("Frame", nil, self.side)
        well:SetAllPoints(self.headIcon)
        Theme.Fill(well, "well")
        Theme.Border(well, "border")
        self.headWell = well
    end
    self.headWell:Show()
end

--- Fill a row with a bag: its size, and where a bag to get comes from.
-- @return the color of its size
function MyGear:FillBag(row, bag)
    row.bag = bag
    Theme.SetItemIcon(row.icon, bag.link)
    row.item:SetText(NameOf(bag.link))
    row.gain:SetText(MyGear.SlotsText(bag.size))
    local under = ""
    local source = bag.source
    if source then
        under = Colored(ns.FinderUI.KindColor(source), Finder.Label(source)) .. "  "
            .. ns.FinderUI.MarkZone(ns.Bags.Where(source), ns.UpgradeQuest and ns.UpgradeQuest.Zone())
        if bag.needs then under = Colored("warn", L.Format("Needs level %d", bag.needs)) .. "  " .. under end
    end
    row.under:SetText(under)
    return bag.needs and "warn" or "good"
end

--- The bag's own tooltip, and the click that pins where it comes from.
function MyGear.BagTooltip(row)
    local bag = row.bag
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    pcall(GameTooltip.SetHyperlink, GameTooltip, bag.link)
    if ns.FinderUI.Place(bag) then
        GameTooltip:AddLine(L["Alt-click to pin it on your map"], Theme.Unpack("dim"))
    end
    GameTooltip:Show()
end

--------------------------------------------------------------------------------
-- Looking again
--------------------------------------------------------------------------------

--- What the bags are now, as one string: the four carried and the bigger
--- ones lying in them.
local function Signature()
    local carried = ns.Bags:Carried()
    if not carried then return "" end
    local parts = {}
    for _, bag in ipairs(carried.bags) do parts[#parts + 1] = tostring(bag.itemID) .. "x" .. bag.size end
    local smallest = carried.smallest and carried.bags[carried.smallest]
    for _, bag in ipairs(smallest and ns.Bags:Owned(smallest.size) or {}) do parts[#parts + 1] = bag.itemID end
    return table.concat(parts, " ")
end

--- The bags changed: look again only when a bag came, went or moved.
function MyGear:LookAtBags()
    if not (self:IsShown() and self.state and ns.Bags:On()) then return end
    local ok, now = pcall(Signature)
    if not ok or now == self.bagsSeen then return end
    self.bagsSeen = now
    self:BagsSoon()
end

--- Read and draw the bags alone, once for a burst: no gear is judged again.
function MyGear:BagsSoon()
    if self.bagsPending or not self:IsShown() then return end
    self.bagsPending = true
    C_Timer.After(0.3, function()
        MyGear.bagsPending = false
        MyGear:BagsChanged()
    end)
end

--- Read the bags into what My Gear shows, and pick a slot when they went.
function MyGear:ReadBags(state)
    local ok, bags = pcall(ns.Bags.Read, ns.Bags, MyGear.Filter(state.found))
    state.bags = ok and bags or nil
    self.slot = self:ChooseSlot(state)
end

--- The switch, a bag, a price or a bag's name changed.
function MyGear:BagsChanged()
    local state = self.state
    if not (state and self:IsShown()) or self:View() == "road" then return end
    self:ReadBags(state)
    if self:View() == "list" then self:PaintList(state) else self:PaintFigure(state) end
    self:PaintSide(state)
end

--- A bag's name came in (GET_ITEM_INFO_RECEIVED). The game says so on every
--- draw of a hovered item's tooltip too, so only a name waited for counts,
--- and only once.
function MyGear:OnBagName(itemID)
    if type(itemID) ~= "number" or not waiting[itemID] then return end
    waiting[itemID] = false
    if self.state and self.state.bags then self:BagsSoon() end
end
