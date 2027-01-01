-- Blackthornes Equipment: its own pages in the one Settings window
-- (UI/OneSettings.lua, step 4 of the build the owner said yes to,
-- 2026-12-04). Words from the Equipment word table. Every row writes the
-- saved key the old Settings page writes; no key was renamed. The old
-- pages stay until step 5. UI/Settings.lua joins with these pages.

local _, ns = ...
local L = ns.L or setmetatable({ Format = string.format }, { __index = function(_, key) return key end })

local Theme = ns.Theme
local Widgets = ns.Widgets

local OnePages = {}
ns.OnePages = OnePages

OnePages.PAGES = {
    { key = "gear", text = L["Gear"] },
    { key = "weights", text = L["Stat Weights"] },
    { key = "quest", text = L["Upgrade Quest"] },
    { key = "characters", text = L["Characters"] },
    { key = "panels", text = L["Panels"] },
}

local Page = {}
OnePages.Page = Page

function OnePages.Build(pageKey, kit)
    local build = Page[pageKey]
    if build then build(kit) end
end

local function db() return ns.db end
local function OnKey(key) return function() return db()[key] ~= false end end
local function OffKey(key) return function() return db()[key] == true end end
local function Writes(key, after)
    return function(on)
        db()[key] = on
        if after then pcall(after, on) end
    end
end
local function Settings() return ns.SettingsUI end

local function Wide(text)
    local measure = ns.OneSettings and ns.OneSettings.Measure
    local ok, width = pcall(measure, "small", text)
    return math.ceil(ok and tonumber(width) or 60)
end

local function Size(frame, fallback)
    local ok, width = pcall(frame.GetWidth, frame)
    return ok and tonumber(width) or fallback
end

--- A hover on a small control of its own.
local function Hover(frame, title, words)
    frame:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_NONE")
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)
        GameTooltip:SetText(title, Theme.Unpack("accent"))
        GameTooltip:AddLine(words, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function(self)
        if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
end

--- Controls side by side at a row's right end.
local function Holder(kit, row, controls, gap)
    local holder = CreateFrame("Frame", nil, row)
    holder:SetHeight(22)
    local left = 0
    for index, control in ipairs(controls) do
        control:SetParent(holder)
        control:ClearAllPoints()
        control:SetPoint("LEFT", holder, "LEFT", left, 0)
        left = left + Size(control, 60) + (index < #controls and (gap or 6) or 0)
    end
    holder:SetWidth(left)
    kit:Place(row, holder)
    return holder
end

--- The scroll follows a page that grew or shrank while it shows, and
--- stays where it was. The window belongs to the copy of OneSettings.lua
--- that draws it, often another addon's (Butler loads first), so ask that
--- copy, never this one's own Window.
local function FitScroll(kit)
    local OneSettings = ns.OneSettings
    if not OneSettings then return end
    local drawer = OneSettings.Drawer and OneSettings.Drawer()
    local api = drawer and drawer.api or OneSettings
    local Window = type(api) == "table" and rawget(api, "Window")
    local scroll = Window and Window.scroll
    if not (scroll and Window.shown and Window.shown.kit == kit) then return end
    local offset = scroll.offset
    pcall(scroll.SetHeight, scroll, kit.y)
    if offset then pcall(scroll.To, scroll, offset) end
end

--- A list page made by a module of its own (Stat Weights, Characters): a
--- copy of the module draws into this page and grows it to fit.
local function ListPage(kit, module, key)
    if not (module and module.Build) then return end
    local top = kit.y
    local copy = setmetatable({ frame = false }, { __index = module })
    copy.IsShown = function() return true end
    local adapter = { shown = key, pages = { [key] = { content = kit.content } }, opts = {} }
    function adapter:Place(_, _, frame)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", kit.content, "TOPLEFT", 14, -top)
    end
    function adapter.Searchable() end
    function adapter:UpdateScroll()
        local height = copy.frame and Size(copy.frame, 0) or 0
        local ok, tall = pcall(copy.frame.GetHeight, copy.frame)
        height = ok and tonumber(tall) or height
        kit.y = top + height + 10
        kit.content:SetHeight(kit.y)
        FitScroll(kit)
    end
    local frame = copy:Build(adapter, key, kit.width - 22)
    if not frame then return end
    kit.y = top + (frame.fixedHeight or 200)
    kit:OnSync(function()
        copy:Refresh()
        adapter:UpdateScroll()
    end)
    OnePages[key] = copy
    return copy
end

--------------------------------------------------------------------------------
-- Gear
--------------------------------------------------------------------------------

function Page.gear(kit)
    kit:Section(L["Your Specs"])
    local UI = Settings()
    local choices, specs = UI:SpecChoices()
    local list = {}
    for _, key in ipairs(choices) do
        list[#list + 1] = { text = key == "auto" and L["Auto"] or ns.Weights.Label(specs[key].name), value = key }
    end
    local specRow = kit:Pick(L["Main Spec:"], nil, list,
        function() return ns.charDB and ns.charDB.spec or "auto" end,
        function(key) Settings():SetSpec(key); kit:Sync() end, { maxWidth = 320 })
    kit:OnSync(function() specRow.hover = Settings():SpecHint() end)

    local offChoices, offSpecs = UI:OffSpecChoices()
    local offList = {}
    for _, key in ipairs(offChoices) do
        local spec = offSpecs and offSpecs[key]
        offList[#offList + 1] = { text = spec and ns.Weights.Label(spec.name) or L["None"], value = key }
    end
    kit:Pick(L["Off Spec:"], L["None turns it off."], offList,
        function() return offChoices[Settings():OffSpecIndex()] or "none" end,
        function(key) Settings():SetOffSpec(key); kit:Sync() end, { maxWidth = 320 })
    kit:Pick(L["Hit Cap:"], nil, {
        { text = L["Same Level"], value = "same" }, { text = L["Raid Bosses"], value = "raid" },
    }, function() return ns.Compare and ns.Compare.HitTarget() or "same" end,
        function(target) if ns.Compare then ns.Compare:SetHitTarget(target) end end)
    kit:Switch(L["Best Armor Only:"], L["Only your heaviest armor type. Cloaks, rings, necks and trinkets still show."],
        function() return ns.Compare and ns.Compare.BestArmorOnly() or false end,
        function(on) if ns.Compare then ns.Compare:SetBestArmorOnly(on) end end)
    kit:Switch(L["Count My Enchants:"], L["Counts the enchants on your gear when looking for upgrades."],
        OffKey("countEnchants"), function(on) if ns.Compare then ns.Compare:SetCountEnchants(on) end end)
    local weaponsRow = kit:Pick(L["Untrained Weapons:"], nil, {
        { text = L["Hide"], value = 0 }, { text = L["Show"], value = 1 },
    }, function()
        local skills = ns.WeaponSkills
        return (skills and skills:AnyHidden()) and 0 or 1
    end, function(value)
        local skills = ns.WeaponSkills
        if not skills then return end
        if value == 1 then skills:ShowAll(true) else skills:HideAll(true) end
        kit:Sync()
    end)
    kit:OnSync(function() weaponsRow.hover = Settings():WeaponsHint() end)

    kit:Section(L["On Screen"])
    kit:Switch(L["Upgrade Arrows:"], L["On upgrades you can wear now."], OnKey("bagArrows"),
        Writes("bagArrows", function() Settings().RedrawArrows() end))
    kit:Switch(L["Sell Coin on Bag Gear:"], L["Gear that's no upgrade and sells to a vendor."], OnKey("bagSellCoins"),
        Writes("bagSellCoins", function() if ns.BagIcons then ns.BagIcons:Refresh() end end))
    kit:Switch(L["Take Reward Button:"], L["Under the quest window. Takes the best reward."], OnKey("rewardButton"),
        Writes("rewardButton", function() if ns.QuestRewards then ns.QuestRewards:UpdateTake() end end))
    kit:Switch(L["Upgrades in Chat:"], nil, OnKey("upgradeChat"), Writes("upgradeChat"))
    kit:Switch(L["Level-Up Card:"], L["New gear and spells to train after you level."], OnKey("levelUpCard"),
        Writes("levelUpCard", function(on) if not on and ns.LevelUpCard then ns.LevelUpCard:Hide() end end))
    kit:Switch(L["Character Sheet:"], L["Hover a gear slot to see its upgrades."], OnKey("slotUpgrades"),
        Writes("slotUpgrades", function()
            if ns.SlotUpgrades and ns.SlotUpgrades.OnTrackingChanged then ns.SlotUpgrades:OnTrackingChanged() end
        end))
    kit:Switch(L["Upgrade Banner:"], nil, OnKey("upgradeToast"),
        Writes("upgradeToast", function() if ns.Toast then ns.Toast:SwitchChanged() end; kit:Sync() end))
    local stays = {}
    for _, seconds in ipairs(ns.Toast and ns.Toast.STAYS or {}) do
        stays[#stays + 1] = { value = seconds,
            text = seconds > 0 and L.Format("%d Seconds", seconds) or L["Until You Act"] }
    end
    local staysRow, staysPick = kit:Pick(L["Banner Stays:"], L["Until You Act keeps the banner up until you close it or put the piece on."],
        stays, function() return ns.Toast and ns.Toast.Stays() end,
        function(seconds) db().upgradeToastStays = seconds end)
    kit:OnSync(function()
        local on = db().upgradeToast ~= false
        -- Greyed as Butler greys Mail Upgrades Within: glass fades the whole
        -- row, its gold pick with it. The other looks' choices draw their
        -- own greyed look.
        local fade = ns.GlassLook and ns.GlassLook.On() or false
        staysRow:SetAlpha((on or not fade) and 1 or 0.4)
        staysRow.label:SetAlpha((on or fade) and 1 or 0.5)
        staysPick:SetAlpha((on or fade) and 1 or 0.8)
        staysPick:SetEnabled(on or fade)
        for _, choice in ipairs(rawget(staysPick, "segments") or {}) do choice:EnableMouse(on) end
    end)
    for _, hunt in ipairs({
        { "showTracker", L["Upgrade Tracker:"], L["The panel of upgrades you're tracking."], "SmallPanel" },
        { "mapPins", L["Map Pins:"], L["Shows where each tracked upgrade comes from."], "MapPins" },
    }) do
        kit:Switch(hunt[2], hunt[3], OnKey(hunt[1]), Writes(hunt[1], function()
            local module = hunt[4] and ns[hunt[4]]
            if module and module.OnTrackingChanged then module:OnTrackingChanged() end
        end))
    end
    kit:Switch(L["Upgrade Quest:"], nil, OffKey("upgradeQuest"),
        function(on) if ns.UpgradeQuest then ns.UpgradeQuest:SetEnabled(on) end; kit:Sync() end)
    local _, questDone = kit:Switch(L["Upgrade Quest Done Banner:"], nil, OnKey("upgradeDoneBanner"),
        Writes("upgradeDoneBanner", function(on) if not on and ns.UpgradeDone then ns.UpgradeDone:Hide() end end))
    kit:OnSync(function() questDone:SetDisabled(db().upgradeQuest ~= true) end)
    kit:Switch(L["Quest Arrow:"], L["Click a step to aim it."], OffKey("questArrow"),
        function(on) if ns.QuestArrow then ns.QuestArrow:SetOn(on) end end)
    kit:Switch(L["Class Training:"], L["Visit a class trainer once so prices show."],
        function() return ns.ClassTraining and ns.ClassTraining:IsOn() or false end,
        function(on) if ns.ClassTraining then ns.ClassTraining:SetOn(on) end end)
    kit:Switch(L["Show My Character:"], L["Your figure tries on gear before you put it on."], OffKey("showMyCharacter"),
        Writes("showMyCharacter", function() if ns.MyGear then ns.MyGear:CharacterChanged() end end))
    kit:Switch(L["Show My Bags:"], L["My Gear shows your bags and where to get bigger ones."], OnKey("showMyBags"),
        Writes("showMyBags", function() if ns.MyGear then ns.MyGear:BagsChanged() end end))
    kit:Switch(L["Upgrades on Others:"], L["When you inspect your class, marks what would be an upgrade."],
        OffKey("otherPlayersGear"),
        Writes("otherPlayersGear", function() if ns.InspectGear then ns.InspectGear:Changed() end end))
    kit:Switch(L["Put On Upgrades:"], L["Gear that would bind waits for your click."], OffKey("autoEquip"), Writes("autoEquip"))
    kit:Switch(L["Ask at Dungeon Doors:"], L["Offers to put on your Off Spec gear."], OffKey("swapAtDoors"), Writes("swapAtDoors"))
    kit:Switch(L["Backup Weapon Set:"], L["Remembers your best other weapon setup."], OffKey("backupWeapons"),
        function(on) if ns.BackupWeapons then ns.BackupWeapons:SetOn(on) end end)
    kit:Switch(L["BT Gear Sets:"], L["Saves each spec's best gear as a gear set when you wear it."], OffKey("gearSets"),
        function(on) if ns.GearSets then ns.GearSets:SetOn(on) end end)
end

--------------------------------------------------------------------------------
-- Stat Weights and Characters: their lists, as on the old pages
--------------------------------------------------------------------------------

function Page.weights(kit)
    ListPage(kit, ns.WeightsPage, "weights")
end

function Page.characters(kit)
    ListPage(kit, ns.CharactersPage, "characters")
end

--------------------------------------------------------------------------------
-- Upgrade Quest
--------------------------------------------------------------------------------

function Page.quest(kit)
    kit:Section(L["Upgrade Quest"])
    local _, ignored = kit:Button(L["Quest Panel:"], L["Ignored brings back upgrades you skipped."], L["Ignored"],
        function() ns.HandleSlash("quest ignored") end)
    kit:OnSync(function()
        local quest = ns.UpgradeQuest
        local count = 0
        for _ in pairs(quest and quest:Skipped() or {}) do count = count + 1 end
        ignored:SetText(count > 0 and L.Format("Ignored (%d)", count) or L["Ignored"])
    end)

    local sizeRow = kit:Row(L["Panel Size:"], nil)
    local sizes = {}
    for _, size in ipairs(ns.SmallPanel and ns.SmallPanel.SIZES or {}) do
        local button = Widgets.CreateButton(sizeRow, size.text, function()
            ns.HandleSlash("quest size " .. size.key)
            kit:Sync()
        end, { width = math.max(54, Wide(size.text) + 20), height = 20 })
        button.scale = size.scale
        sizes[#sizes + 1] = button
    end
    if #sizes > 0 then Holder(kit, sizeRow, sizes) end
    kit:OnSync(function()
        local panel = ns.SmallPanel
        if not (panel and panel.GetScale) then return end
        local scale = panel:GetScale()
        for _, button in ipairs(sizes) do
            if button.SetLabelColor then button:SetLabelColor(math.abs(button.scale - scale) < 0.005 and "good" or "gilt") end
        end
    end)

    -- Solo Quests Only and Change on a New Zone, named as on the quest tab,
    -- each with its hover.
    local filterRow = kit:Row(L["Quest Filters:"], nil)
    local solo = Widgets.CreateToggleChip(filterRow, L["Solo Quests Only"], function(checked)
        if ns.Finder then ns.Finder:SetSoloOnly(checked) end
        -- A style that set it reads Anything again on the row below.
        kit:Sync()
    end, false)
    local swap = Widgets.CreateToggleChip(filterRow, L["Change on a New Zone"], function(checked)
        if ns.UpgradeQuest then ns.UpgradeQuest:SetZoneSwap(checked) end
    end, true)
    Hover(solo, L["Solo Quests Only"], L["Skips group quests."])
    Hover(swap, L["Change on a New Zone"], L["Picks new quests in each new zone while This Zone Only is on."])
    Holder(kit, filterRow, { solo, swap })
    kit:OnSync(function()
        solo:SetChecked(db().soloQuestsOnly == true)
        swap:SetChecked(db().upgradeQuestZoneSwap ~= false)
    end)

    local styles = ns.UpgradeQuest and ns.UpgradeQuest.STYLES or {}
    local styleList = {}
    for _, style in ipairs(styles) do styleList[#styleList + 1] = { text = style.label, value = style.key } end
    local styleRow = kit:Pick(L["How You Gear Up:"], nil, styleList,
        function() return ns.UpgradeQuest and ns.UpgradeQuest:Style().key end,
        function(key) if ns.UpgradeQuest then ns.UpgradeQuest:SetStyle(key) end; kit:Sync() end, { maxWidth = 320 })
    kit:OnSync(function()
        local describe = Settings().StyleDescription
        if describe and ns.UpgradeQuest then styleRow.hover = describe(ns.UpgradeQuest:Style()) end
    end)
    kit:Switch(L["Biggest Upgrade First:"], L["Even when it's far away or harder to get."], OffKey("upgradeQuestBiggest"),
        function(on) if ns.UpgradeQuest then ns.UpgradeQuest:SetBiggestFirst(on) end end)
    kit:Button(L["Next Place:"], L["Points the arrow at the next step's place."], L["Next"],
        function() ns.HandleSlash("arrow next") end)

    kit:Section(L["Quest Log"])
    kit:Button(L["Quest Log:"], L["On a tab of the quest panel."], L["Show"], function() ns.HandleSlash("quest log") end)
    kit:Switch(L["Tracked Only:"], nil, OffKey("questLogTrackedOnly"),
        function(on) if ns.QuestLogUI then ns.QuestLogUI:SetTrackedOnly(on) end end)
    kit:Switch(L["Hide Game's Tracker:"], L["While the quest panel is up."], OffKey("hideQuestTracker"),
        function(on) if ns.QuestLogUI then ns.QuestLogUI:SetHidesTracker(on) end end)
end

--------------------------------------------------------------------------------
-- Panels
--------------------------------------------------------------------------------

function Page.panels(kit)
    kit:Section(L["See-Through"])
    local see = ns.SeeThrough
    local names = see and see.Names() or { [0] = L["Off"] }
    local choices = {}
    for level = 0, see and #see.LEVELS or 0 do choices[#choices + 1] = { text = names[level], value = level } end
    kit:Pick(L["Upgrade Quest:"], nil, choices, function() return see and see:Level("quest") or 0 end,
        function(level) if see then see:Set("quest", level) end end)
end
