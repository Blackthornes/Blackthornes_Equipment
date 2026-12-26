-- Blackthornes Equipment -- UI/Toast.lua
-- A slim strip above the action bars when something worth a cheer happens:
-- an upgrade lands in the bags, a tracked upgrade is got, a hunt is done.
--
-- One line of glass (the owner's pick, 2026-12-17): the item's icon in its
-- quality edge, the item's name in its quality color, and under it what it
-- is worth ("+12% for you", in green) or, for any other banner, the banner's
-- own title in gold. Then Put It On, or the banner's own buttons, and the
-- red close gem inside the top right corner. No title line, no rim, no
-- glow. In the glass look (Blackthornes UI loaded) it wears a glass body;
-- without it the house dark fill in a thin gold edge.
-- It drops in, waits, and fades. Click it to open the upgrade finder; the
-- gem closes it. While it shows an item in the bags, and the bags are open,
-- that item's bag slot is lit gold (the game's bags or Butler's Bags).
-- An upgrade in the bags gets a Put It On button (Logic/Wear.lua). A banner
-- can carry its own buttons instead (`actions`, up to two, each { text, fn }):
-- an untrained weapon's Show the trainer and Ignore.
-- Several at once wait their turn. Switched off with the "Upgrade banner"
-- setting (`upgradeToast`); the chat line has its own switch.
-- "Banner Stays:" (`upgradeToastStays`, seconds, 0 for Until You Act; never
-- rename it) says how long an upgrade banner waits before it fades. Until
-- You Act keeps up only a banner with something to do on it. See "How long
-- the banner stays (2026-12-26)" in Docs/claude-notes.md.
-- Drag moves it (a player asked, the owner said build it, 2026-11-05). It is
-- no guarded button, so it moves in a fight too. Its top left is kept per
-- character in `BlackthornesEquipmentCharDB.toastSpot` (`{ left, top }` on
-- UIParent; never rename it); right-click puts it back above the action
-- bars.

local _, ns = ...
local L = ns.L

local Toast = ns.NewModule("Toast")

local Theme = ns.Theme
local Widgets = ns.Widgets
local Motion = ns.Motion

-- Sizes from the mockup (Docs: equipment-put-it-on, src/draw.py).
local HEIGHT = 40
local PAD = 4
local ICON = 32
-- From the strip's left edge to its words.
local TEXT_X = PAD + ICON + 8
local NAME_Y = -6
local LINE_GAP = 2
-- Between the words and the first button, and between buttons.
local TEXT_GAP = 14
local BUTTON_GAP = 6
-- The last button's right edge sits this far in from the strip's: room for
-- the close gem.
local GEM_ROOM = 28
-- With no buttons the words end this far in from the right edge.
local GEM_ROOM_BARE = 34
-- The house gem's art has a clear margin; the glass gem fills its square,
-- so it is drawn smaller to look the same size.
local GEM = 16
local GLASS_GEM = 12
local GEM_IN = 13
local BUTTON_HEIGHT = 22
local BUTTON_PAD = 20
-- The words wrap past this width, and the strip grows taller.
local TEXT_MOST = 300
-- Above the action bars' top row, and where it goes when no bar is seen.
local ABOVE_BARS = 12
local NO_BARS_Y = 160
-- The game's bars along the bottom, the highest shown one counted.
local BARS = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight",
    "StanceBar", "PetActionBar", "PossessActionBar" }

-- The usual time, and every one "Banner Stays:" offers (0: Until You Act).
local SHOWN_FOR = 6
Toast.STAYS = { SHOWN_FOR, 30, 0 }
local QUEUE_MOST = 4
local ACTIONS_MOST = 2
-- How often the bag slot light looks again while the strip shows.
local LIGHT_EVERY = 0.25
-- And while the bags can't be read (in some dungeons).
local UNSURE_EVERY = 5

function Toast:IsEnabled()
    return not (ns.db and ns.db.upgradeToast == false)
end

--- What "Banner Stays:" is set to: seconds, or 0 for Until You Act.
function Toast.Stays()
    local kept = ns.db and ns.db.upgradeToastStays
    for _, seconds in ipairs(Toast.STAYS) do
        if kept == seconds then return seconds end
    end
    return SHOWN_FOR
end

local function InCombat()
    return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

--- Seen on the screen: shown, and its parents too. A client without
--- IsVisible answers by IsShown.
local function Shown(object)
    local ok, shown = pcall(function() return object:IsVisible() end)
    if ok and type(shown) == "boolean" then return shown end
    ok, shown = pcall(function() return object:IsShown() end)
    return ok and shown == true
end

--- The red close gem, inside the top right corner.
local function CloseGem(frame)
    local close
    local Titan = ns.Titanforged
    if ns.GlassLook.On() and Titan then
        -- The glass look frames it: a glass body, shadow and glass gem.
        local trim = Titan:Dress(frame, { close = function() Toast:Dismiss() end })
        close = trim and rawget(trim, "closeButton")
    elseif Titan and type(Titan.CloseGem) == "function" then
        Theme.Border(frame, "borderLit")
        local holder = CreateFrame("Frame", nil, frame)
        holder:SetAllPoints(frame)
        local ok, level = pcall(frame.GetFrameLevel, frame)
        if ok and type(level) == "number" then holder:SetFrameLevel(level + 20) end
        pcall(holder.EnableMouse, holder, false)
        close = Titan.CloseGem(holder, function() Toast:Dismiss() end)
        local glow = rawget(close, "glow")
        if glow then glow:SetSize(GEM * 2, GEM * 2) end
    else
        Theme.Border(frame, "borderLit")
    end
    if close then
        local size = rawget(frame, "glassBody") and GLASS_GEM or GEM
        close:SetSize(size, size)
        close:ClearAllPoints()
        close:SetPoint("CENTER", frame, "TOPRIGHT", -GEM_IN, -GEM_IN)
    end
    return close
end

function Toast:Build()
    if self.frame then return self.frame end

    local frame = CreateFrame("Button", "BlackthornesEquipmentToast", UIParent)
    frame:SetSize(300, HEIGHT)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        -- Land the drop-in first, or its last step would pull it back.
        Motion:Stop(self, "open", true)
        Toast.dragging = true
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        Toast.dragging = false
        Toast.droppedAt = GetTime()
        -- The game would keep the spot in its own layout file too; ours is
        -- the only one kept.
        local setUserPlaced = rawget(self, "SetUserPlaced") or self.SetUserPlaced
        if type(setUserPlaced) == "function" then pcall(setUserPlaced, self, false) end
        Toast:SaveSpot()
    end)
    frame:SetScript("OnMouseUp", function(_, mouse)
        if mouse == "RightButton" then Toast:ResetSpot() end
    end)
    Theme.Fill(frame, "window")
    self.close = CloseGem(frame)
    frame.closeButton = self.close

    local icon = Theme.CreateItemIcon(frame, ICON)
    icon:SetPoint("TOPLEFT", PAD, -PAD)
    self.icon = icon

    local item = Theme.CreateLabel(frame, "normal", "text")
    item:SetPoint("TOPLEFT", TEXT_X, NAME_Y)
    self.item = item

    -- What it is worth, or the banner's own title.
    local text = Theme.CreateLabel(frame, "small", "good")
    text:SetPoint("TOPLEFT", item, "BOTTOMLEFT", 0, -LINE_GAP)
    self.text = text

    -- An upgrade in the bags can be put on from here, out of combat.
    local wear = Widgets.CreateButton(frame, L["Put It On"], function()
        local link = rawget(Toast, "link")
        if link and ns.Wear:PutOn(link) then Toast:Dismiss() end
    end, { height = BUTTON_HEIGHT, primary = true })
    wear:Hide()
    self.wear = wear

    -- A banner's own buttons, right to left.
    self.actions = {}
    for index = 1, ACTIONS_MOST do
        local button = Widgets.CreateButton(frame, "", function(button)
            local fn = button.fn
            Toast:Dismiss()
            if type(fn) == "function" then pcall(fn) end
        end, { height = BUTTON_HEIGHT, primary = index == 1 })
        button:Hide()
        self.actions[index] = button
    end

    frame:SetScript("OnClick", function()
        -- A drag ends with the mouse going up on it; that is no click.
        local dropped = rawget(Toast, "droppedAt")
        if type(dropped) == "number" and GetTime() - dropped < 0.3 then return end
        if ns.FinderUI then ns.FinderUI.OpenFind() end
        Toast:Dismiss()
    end)
    frame:SetScript("OnEnter", function(self)
        Toast.hovered = true
        if not GameTooltip then return end
        local link = rawget(Toast, "link")
        local more = rawget(Toast, "more")
        if not (link or more) then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if link then
            pcall(GameTooltip.SetHyperlink, GameTooltip, link)
        else
            GameTooltip:SetText(more, 1, 1, 1, 1, true)
            more = nil
        end
        -- The words the strip has no room for.
        if more then GameTooltip:AddLine(more, Theme.Unpack("text")) end
        if link then
            GameTooltip:AddLine(L["Click to open Find Upgrades."], Theme.Unpack("muted"))
            GameTooltip:AddLine(L["Drag to move it. Right-click to put it back."], Theme.Unpack("muted"))
        end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        Toast.hovered = false
        if GameTooltip then GameTooltip:Hide() end
    end)

    frame:Hide()
    self.frame = frame
    self:Place()
    return frame
end

--------------------------------------------------------------------------------
-- Where it sits
--------------------------------------------------------------------------------

--- The spot the player dragged it to, or nil.
function Toast:Spot()
    local spot = ns.charDB and ns.charDB.toastSpot
    if type(spot) == "table" and type(spot[1]) == "number" and type(spot[2]) == "number" then
        return spot
    end
    return nil
end

--- The top of the game's highest action bar along the bottom of the screen,
--- in UIParent's units, or nil when none is seen. A bar moved up past the
--- screen's middle is not counted, nor one hidden or replaced.
function Toast.BarsTop()
    local parent = rawget(_G, "UIParent")
    if type(parent) ~= "table" then return nil end
    local top
    for _, name in ipairs(BARS) do
        local bar = rawget(_G, name)
        if type(bar) == "table" then
            local ok, value = pcall(function()
                if not Shown(bar) then return nil end
                local barTop = bar:GetTop()
                local scale = bar:GetEffectiveScale() / parent:GetEffectiveScale()
                local height = parent:GetHeight()
                -- Copied by arithmetic, so a secret value raises here.
                local y = barTop * scale + 0
                if y > 0 and y < height / 2 then return y end
                return nil
            end)
            if ok and type(value) == "number" and value == value and (not top or value > top) then
                top = value
            end
        end
    end
    return top
end

--- Where the player left it, else centered just above the action bars. Kept
--- by its top left, so a taller strip (wrapped words) grows down.
function Toast:Place()
    local frame = self.frame
    if not frame then return end
    frame:ClearAllPoints()
    local spot = self:Spot()
    self.barsTop = nil
    if spot then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", spot[1], spot[2])
    else
        local top = Toast.BarsTop()
        self.barsTop = top
        frame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, top and (top + ABOVE_BARS) or NO_BARS_Y)
    end
end

--- Keep where it was dropped, as its top left on UIParent.
function Toast:SaveSpot()
    local frame = self.frame
    if not (frame and ns.charDB) then return end
    local ok, left, top, scale = pcall(function()
        return frame:GetLeft(), frame:GetTop(),
            frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    end)
    if not (ok and type(left) == "number" and type(top) == "number" and type(scale) == "number") then
        return
    end
    ns.charDB.toastSpot = { left * scale, top * scale }
    self:Place()
end

--- Back above the action bars.
function Toast:ResetSpot()
    if ns.charDB then ns.charDB.toastSpot = nil end
    self:Place()
end

--------------------------------------------------------------------------------
-- Showing it
--------------------------------------------------------------------------------

--- Is it the same piece? A link changes with the character's level and spec.
local function SamePiece(link, other)
    if not (link and other) then return false end
    local Key = ns.Items.SteadyKey
    return link == other or (Key(link) ~= nil and Key(link) == Key(other))
end

--- Show a banner: { title, link, text }. Waits behind one already showing.
--- `gain` shows `text` (what it is worth) as the second line, in green;
--- else the second line is the title, in gold, and `text` goes on the
--- hover. `line` puts words in the item's place, `icon` shows an item's icon
--- without its link, and `always` shows it even with the banner switched
--- off (Switch Gear's dungeon door card has a switch of its own).
function Toast:Show(banner)
    if type(banner) ~= "table" or not (banner.always or self:IsEnabled()) then return false end
    self.queue = self.queue or {}
    -- News of a piece whose banner was put back takes that one's place.
    for index = #self.queue, 1, -1 do
        local waiting = self.queue[index]
        if waiting.seen and SamePiece(waiting.link, banner.link) then table.remove(self.queue, index) end
    end
    if self.frame and self.frame:IsShown() then
        if self:Waiting(false) < QUEUE_MOST then self.queue[#self.queue + 1] = banner end
        return true
    end
    self:Present(banner)
    return true
end

--- The item's name in its quality color, without the link's brackets.
function Toast.NameOf(link)
    local shown = ns.Items.ShowLink(link)
    if type(shown) ~= "string" then return "" end
    local color, name = shown:match("^|c(%x%x%x%x%x%x%x%x)|H.-|h%[(.-)%]|h|r$")
    if color then return "|c" .. color .. name .. "|r" end
    local plain = shown:match("|h%[(.-)%]|h")
    if plain then return ns.Items.ColorName(link, plain) end
    return shown
end

local function Width(size, text)
    return tonumber(Theme.TextWidth(size, text)) or 0
end

local function Height(label, fallback)
    local ok, value = pcall(label.GetStringHeight, label)
    value = ok and tonumber(value) or nil
    if not value or value <= 0 then return fallback end
    return value
end

function Toast:Present(banner)
    self:Build()
    self.banner = banner
    self.link = banner.link
    -- Each character keeps its own spot.
    self:Place()
    -- The mouse left with the last banner, even if the client said nothing.
    self.hovered = false
    self:Fill()

    self.frame:SetAlpha(1)
    self.frame:Show()
    -- Drops in from a little above.
    Motion:Open(self.frame, -12)
    -- One that comes back was heard the first time.
    if not banner.seen and type(_G.PlaySound) == "function" and not (ns.Muted and ns.Muted()) then
        local kit = _G.SOUNDKIT and _G.SOUNDKIT.UI_EPICLOOT_TOAST
        pcall(_G.PlaySound, kit or 31578, "Master")
    end

    self.shownAt = 0
    self.slot = nil
    self.lightIn = 0
    -- One that comes back may have been beaten, or be worth less, by now.
    self.lookAgain = banner.seen == true
    self.unsure = false
    if not self.ticker then
        self.ticker = CreateFrame("Frame", nil, self.frame)
        self.ticker:SetScript("OnUpdate", function(_, elapsed) Toast:Step(elapsed) end)
    end
    self:LightSlot()
end

--- Put the banner's words and buttons on the strip, sized to fit them.
function Toast:Fill()
    local banner = self.banner
    local first = banner.line or (banner.link and Toast.NameOf(banner.link)) or ""
    local second, secondKey
    if banner.gain and banner.text then
        second, secondKey = banner.text, "good"
        self.more = nil
    else
        second, secondKey = banner.title or "", "accent"
        self.more = banner.text
    end
    self.item:SetText(first)
    self.text:SetText(second)
    self.text:SetTextColor(Theme.Unpack(secondKey))
    Theme.SetItemIcon(self.icon, banner.link or banner.icon)

    local actions = type(banner.actions) == "table" and banner.actions or {}
    local wears = #actions == 0 and banner.wear == true and banner.link ~= nil and ns.Wear ~= nil
        and (ns.Wear:Can(banner.link)) == true
    local shown = {}
    if wears then
        self.wear:SetWidth(Width("small", L["Put It On"]) + BUTTON_PAD)
        shown[1] = self.wear
    end
    self.wear:SetShown(wears)
    for index, button in ipairs(self.actions) do
        local action = actions[index]
        if type(action) == "table" and action.text then
            button:SetText(action.text)
            button:SetWidth(Width("small", action.text) + BUTTON_PAD)
            button.fn = action.fn
            button:Show()
            shown[#shown + 1] = button
        else
            button.fn = nil
            button:Hide()
        end
    end

    -- Sized to what it holds: the words, then the buttons right to left
    -- (the banner's first button the rightmost), then the gem.
    local words = math.max(Width("normal", first), Width("small", second))
    words = math.min(math.ceil(words) + 2, TEXT_MOST)
    self.item:SetWidth(words)
    self.text:SetWidth(words)
    local buttons = 0
    local right = -GEM_ROOM
    for _, button in ipairs(shown) do
        button:ClearAllPoints()
        button:SetPoint("RIGHT", self.frame, "RIGHT", right, 0)
        local width = tonumber(button:GetWidth()) or 0
        right = right - width - BUTTON_GAP
        buttons = buttons + width + BUTTON_GAP
    end
    local tail = #shown > 0 and (TEXT_GAP + buttons - BUTTON_GAP + GEM_ROOM) or GEM_ROOM_BARE
    self.frame:SetWidth(TEXT_X + words + tail)
    -- Long words wrap rather than end in "...": the strip grows to fit.
    local tall = -NAME_Y + Height(self.item, 12) + LINE_GAP + Height(self.text, 11) + 6
    self.frame:SetHeight(math.max(HEIGHT, math.ceil(tall)))
end

--- Is the mouse on the strip or a button on it? The strip hears the mouse
--- leave when it moves on to a button.
local function MouseOver(frame)
    local ok, over = pcall(frame.IsMouseOver, frame)
    return ok and over == true
end

--- Seconds this banner stays, or nil for until the player acts on it. The
--- cards with a switch of their own (`always`) keep the usual time, and so
--- does one with nothing to do on it. In a fight an upgrade has no Put It
--- On yet, so it waits for the fight's end.
function Toast:StaysFor()
    local banner = self.banner
    if not banner or banner.always then return SHOWN_FOR end
    local stays = Toast.Stays()
    if stays > 0 then return stays end
    if (self.wear and self.wear:IsShown()) or (self.actions and self.actions[1]:IsShown())
        or (banner.wear == true and InCombat()) then
        return nil
    end
    return SHOWN_FOR
end

--- Count down, but not while the mouse is on it; then fade. The bag slot
--- light looks again a few times a second, for bags opened meanwhile.
function Toast:Step(elapsed)
    if not (self.frame and self.frame:IsShown()) then return end
    self.lightIn = (self.lightIn or 0) - (elapsed or 0)
    local looked = self.lightIn <= 0
    if looked then self:LightSlot() end
    local held = self.hovered or MouseOver(self.frame)
    if not held then self.shownAt = (self.shownAt or 0) + (elapsed or 0) end
    -- Past the usual time, or back in its second turn, a banner is kept
    -- true, the mouse on it or not. This comes before the count: after a
    -- fight it brings Put It On.
    local late = (self.shownAt or 0) >= SHOWN_FOR or (self.banner and self.banner.seen)
    if late and not self.fading and (looked or (self.lookAgain and not self.unsure)) and not self:KeepTrue() then
        return self:Dismiss()
    end
    if held or (self.shownAt or 0) < SHOWN_FOR or self.fading then return end
    local stays = self:StaysFor()
    local had = self.shownAt + (self.banner and self.banner.had or 0)
    if not stays or had < stays then
        if self:Waiting(false) > 0 then self:MakeWay() end
        return
    end
    self.fading = true
    Motion:Run(self.frame, "fade", 0.4, function(p)
        self.frame:SetAlpha(1 - p)
        if self.light then self.light:SetAlpha(1 - p) end
    end, { done = function() Toast:Dismiss() end })
end

--- How many wait in line: those shown before and put back (`seen`), or
--- those not shown yet.
function Toast:Waiting(seen)
    local count = 0
    for _, banner in ipairs(self.queue or {}) do
        if (banner.seen == true) == seen then count = count + 1 end
    end
    return count
end

--- A banner that stays longer has had the usual time and a new one waits:
--- the new one shows now, and this one comes back after it for the time it
--- has left (`had`).
function Toast:MakeWay()
    local banner, queue = self.banner, self.queue
    local same
    for _, waiting in ipairs(queue) do
        if SamePiece(waiting.link, banner.link) then same = true end
    end
    -- News of the same piece takes this one's place.
    if not same then
        banner.seen = true
        banner.had = (banner.had or 0) + (self.shownAt or 0)
        queue[#queue + 1] = banner
        if self:Waiting(true) > QUEUE_MOST then
            for index, waiting in ipairs(queue) do
                if waiting.seen then table.remove(queue, index) break end
            end
        end
    end
    self:Dismiss()
end

--- The next in line: a new one first, else the last one put back.
function Toast:TakeNext()
    local queue = self.queue or {}
    for index, banner in ipairs(queue) do
        if not banner.seen then return table.remove(queue, index) end
    end
    return table.remove(queue)
end

--- A banner up past the usual time is looked at again: false when its piece
--- left the bags or is no upgrade any more. After a fight, a level or a gear
--- change its worth and its Put It On are drawn again. It also follows the
--- action bars when a row comes or goes.
function Toast:KeepTrue()
    local banner = self.banner
    if not banner then return true end
    if not (self:Spot() or rawget(self, "dragging")) and Toast.BarsTop() ~= rawget(self, "barsTop") then
        self:Place()
    end
    local hasButtons = self.actions and self.actions[1]:IsShown()
    if not banner.link or not (banner.wear == true or hasButtons) then return true end
    if not self:SlotOf() then
        if Toast.Gone(banner) then return false end
        -- Bags that can't be read now say nothing: a slower look till then.
        self.lightIn = UNSURE_EVERY
        self.unsure = true
        return true
    end
    self.unsure = false
    if not self.lookAgain then return true end
    self.lookAgain = false
    if Toast.Stale(banner, true) then return false end
    if banner.gain and ns.UpgradeChat then
        local ok, worth = pcall(ns.UpgradeChat.WorthOf, banner.link)
        if ok and worth then banner.text = worth end
    end
    self:Fill()
    return true
end

--- The gear, the level, the talents or the weights changed, or a fight ended: look again
--- at a banner still up (KeepTrue, a moment later, once for a burst).
function Toast:LookAgain()
    self.lookAgain = true
end

--- The Upgrade Banner switch went off: upgrade banners up or waiting go.
function Toast:SwitchChanged()
    if self:IsEnabled() then return end
    local kept = {}
    for _, banner in ipairs(self.queue or {}) do
        if banner.always then kept[#kept + 1] = banner end
    end
    self.queue = kept
    if self.frame and self.frame:IsShown() and not (self.banner and self.banner.always) then self:Dismiss() end
end

function Toast:OnEnable()
    for _, event in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED",
        "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED" }) do
        ns.RegisterEvent(self, event, function() Toast:LookAgain() end)
    end
end

--- Close the banner, and show the next one waiting.
function Toast:Dismiss()
    -- A fade still running would dim, then close, the next banner.
    Motion:Stop(self.frame, "fade")
    self.fading = false
    if self.frame then self.frame:Hide() end
    self:Unlight()
    local nextBanner = self:TakeNext()
    -- An upgrade banner that waited is judged again: the piece may have
    -- been put on, sold or beaten meanwhile (bug pass, 2026-12-19).
    while nextBanner and Toast.Stale(nextBanner) do nextBanner = self:TakeNext() end
    if nextBanner then self:Present(nextBanner) end
end

--- The item and its random roll ("of the Monkey"), or nil.
local ROLL = "item:(%d+):?[^:|]*:?[^:|]*:?[^:|]*:?[^:|]*:?[^:|]*:?([^:|]*)"
local function Roll(link)
    if type(link) ~= "string" then return nil end
    local id, roll = link:match(ROLL)
    return id and id .. ":" .. ((roll == "" or roll == "0") and "" or roll)
end

--- Is `held` the banner's piece? Its link comes from the bags for an upgrade
--- and a weapon to train for, so another roll of the item is not it. A hunt's
--- is the link it was tracked by, so any roll is.
local function IsPiece(banner, held)
    if type(held) ~= "string" then return false end
    if banner.gain or banner.actions then return Roll(held) == Roll(banner.link) end
    local id = held:match("item:(%d+)")
    return id ~= nil and id == banner.link:match("item:(%d+)")
end

--- The bag and slot holding the banner's piece, or nil. False when the look
--- itself failed.
local function Where(banner)
    local link = banner.link
    local ok, bag, slot = pcall(ns.Wear.Find, link)
    if not ok then return false end
    if type(bag) ~= "number" or type(slot) ~= "number" then return nil end
    local read, held = pcall(ns.Items.InBag, ns.Items, bag, slot)
    if read and IsPiece(banner, held) then return bag, slot end
    return nil
end

--- Has the piece left the bags? Not when some slot can't be read: it may be
--- in that one.
function Toast.Gone(banner)
    if Where(banner) ~= nil then return false end
    if (ns.Items:BagSize(0) or 0) <= 0 then return false end
    local read, _, readable = pcall(ns.UpgradeChat.Counts, ns.UpgradeChat)
    return not read or readable ~= false
end

--- Is a waiting "put it on" banner out of date: its piece no longer in the
--- bags, or (an upgrade banner, `gain`) no longer an upgrade that can be
--- worn? A tracked hunt's banner may be gear for a later level, so only
--- the bags count for it. A weapon to train for (buttons of its own) is
--- asked about once it was `up`: is it still an upgrade that needs training?
function Toast.Stale(banner, up)
    if type(banner) ~= "table" or not banner.link then return false end
    local training = banner.wear ~= true and banner.actions ~= nil
    if banner.wear ~= true and not (training and (up or banner.seen)) then return false end
    local Compare = ns.Compare
    if Toast.Gone(banner) then return true end
    if training then
        local ok, result = pcall(Compare.JudgeCarried, Compare, banner.link)
        return ok and type(result) == "table" and not (result.verdict == "upgrade" and result.skill)
    end
    if banner.gain ~= true or not (Compare and type(Compare.JudgeCarried) == "function") then return false end
    local ok, result = pcall(Compare.JudgeCarried, Compare, banner.link)
    if ok and result and not Compare.WearableUpgrade(result) then return true end
    return false
end

--------------------------------------------------------------------------------
-- The bag slot light
--------------------------------------------------------------------------------

--- The bag and slot holding the banner's item, looked up once and checked
--- again while it shows (it may be moved or put on).
function Toast:SlotOf()
    local banner, Wear = rawget(self, "banner"), ns.Wear
    if not (banner and banner.link and Wear and type(Wear.Find) == "function") then return nil end
    local slot = rawget(self, "slot")
    if slot then
        local ok, held = pcall(ns.Items.InBag, ns.Items, slot[1], slot[2])
        if ok and IsPiece(banner, held) then
            return slot[1], slot[2]
        end
    end
    local bag, index = Where(banner)
    if bag then
        self.slot = { bag, index }
        return bag, index
    end
    self.slot = nil
    return nil
end

--- The square shown for a bag slot now: Butler's Bags window first, then
--- the game's bags. Nil when no open bag shows it.
function Toast.SlotButton(bag, slot)
    local butler = rawget(_G, "BlackthornesButler")
    local window = type(butler) == "table" and rawget(butler, "BagWindow") or nil
    if type(window) == "table" and type(window.ButtonFor) == "function" then
        local ok, button = pcall(window.ButtonFor, window, bag, slot)
        if ok and type(button) == "table" and Shown(button) then return button end
    end
    local Bags = ns.BagIcons
    for _, frame in ipairs(Bags:Frames()) do
        if Shown(frame) then
            for _, button in ipairs(Bags:Buttons(frame)) do
                local inBag, inSlot = Bags:Location(button, frame)
                if inBag == bag and inSlot == slot and Shown(button) then return button end
            end
        end
    end
    return nil
end

--- The gold light: a two pixel gold edge round the slot and a fainter one
--- outside it. Our own frame laid over the slot; nothing of the bag's is
--- changed.
function Toast:Light()
    if self.light then return self.light end
    local light = CreateFrame("Frame", nil, UIParent)
    light:SetFrameStrata("DIALOG")
    pcall(light.EnableMouse, light, false)
    local function Edge(inset, alpha)
        local ring = CreateFrame("Frame", nil, light)
        ring:SetPoint("TOPLEFT", inset, -inset)
        ring:SetPoint("BOTTOMRIGHT", -inset, inset)
        pcall(ring.EnableMouse, ring, false)
        Theme.Border(ring, "accent", alpha)
        for _, edge in ipairs(ring.borderTextures or {}) do
            if edge.SetDrawLayer then pcall(edge.SetDrawLayer, edge, "OVERLAY") end
        end
    end
    Edge(-1, 0.45)
    Edge(0, 1)
    Edge(1, 1)
    light:Hide()
    self.light = light
    return light
end

function Toast:LightSlot()
    self.lightIn = LIGHT_EVERY
    local button
    local bag, slot = self:SlotOf()
    if bag then button = Toast.SlotButton(bag, slot) end
    if not button then
        self:Unlight()
        return
    end
    local light = self:Light()
    if rawget(self, "litOn") ~= button then
        light:ClearAllPoints()
        light:SetAllPoints(button)
        self.litOn = button
    end
    light:SetAlpha(self.frame and self.frame:GetAlpha() or 1)
    light:Show()
end

function Toast:Unlight()
    self.litOn = nil
    if self.light then
        self.light:ClearAllPoints()
        self.light:Hide()
    end
end
