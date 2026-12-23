-- Blackthornes Equipment -- UI/Settings.lua
-- What stays of the old Settings tab once the one Settings window
-- (UI/OneSettings.lua) holds every page (step 5, 2026-12-04): the spec
-- picks, Window Locations, Set Default and its saved keys, the game's
-- AddOns options entry, the slash commands and the Join. Equipment's pages
-- are built in UI/SettingsOnePages.lua; the Settings tab, /beq settings
-- and the gear open the one window on them.

local _, ns = ...
local L = ns.L

local SettingsUI = ns.NewModule("SettingsUI")

local Theme = ns.Theme
local Widgets = ns.Widgets

local TITLE = "Blackthornes Equipment"

-- The old Settings pages and where each is now: Equipment's own pages kept
-- their keys; Tooltips and the shared pages went to All Addons.
SettingsUI.OLD_PAGES = {
    gear = { "equipment", "gear" }, weights = { "equipment", "weights" },
    quest = { "equipment", "quest" }, characters = { "equipment", "characters" },
    general = { "equipment", "panels" }, panels = { "equipment", "panels" },
    tooltips = { "all", "tooltips" }, all = { "all" }, about = { "all", "about" },
}

--------------------------------------------------------------------------------
-- The spec choices
--
-- The stepper holds an index; index 1 is always "Auto", then the class's
-- specs in talent-tree order.
--------------------------------------------------------------------------------

--- The spec keys this character can pick from, "auto" first.
function SettingsUI:SpecChoices()
    local choices = { "auto" }
    local class = ns.Weights:PlayerClass()
    local specs = class and ns.Weights.SPECS[class]
    if specs then
        for _, key in ipairs(specs.order) do choices[#choices + 1] = key end
    end
    return choices, specs
end

--- Judge gear as `key` ("auto" hands it back to the talents).
function SettingsUI:SetSpec(key)
    if key == "auto" then
        ns.charDB.spec = nil
    else
        ns.charDB.spec = key
    end
    self:Refresh()
    -- Every verdict can change with the spec: the bag arrows, quest rewards,
    -- the main window and Tradeskills' arrows.
    ns.Weights:Changed()
end

--- The Off Spec keys this character can pick from, "none" first.
function SettingsUI:OffSpecChoices()
    local choices = { "none" }
    local class = ns.Weights:PlayerClass()
    local specs = class and ns.Weights.SPECS[class]
    if specs then
        for _, key in ipairs(specs.order) do choices[#choices + 1] = key end
    end
    return choices, specs
end

--- Pick the Off Spec (`key`, or "none"). Logic/OffSpec.lua.
function SettingsUI:SetOffSpec(key)
    if ns.OffSpec then ns.OffSpec:Set(key ~= "none" and key or nil) end
    self:Refresh()
end

--- The Off Spec drop-down's index for the saved pick.
function SettingsUI:OffSpecIndex()
    local choices = self:OffSpecChoices()
    local picked = ns.charDB and ns.charDB.offSpec
    for i, key in ipairs(choices) do
        if key == picked then return i end
    end
    return 1
end

--- What the spec row's description says: which spec is in use, and why.
function SettingsUI:SpecHint()
    local spec, why, class = ns.Weights:CurrentSpec()
    if not spec then
        return L.Format("There are no stat weights for %s yet.", class or L["this class"])
    end

    local name = ns.Weights:SpecName(class, spec)
    if why == "picked" then
        return L.Format("Judging gear as %s because you picked it. Auto goes back to your talents.", name)
    elseif why == "talents" then
        return L.Format("Judging gear as %s, the tree with most of your talent points.", name)
    end
    return L.Format("Judging gear as %s until your talents say otherwise.", name)
end

-- Where each window keeps its spot in the saved data.
local POSITION_KEYS = {
    { "point", "relativePoint", "x", "y" },
    { "settingsPoint", "settingsRelativePoint", "settingsX", "settingsY" },
    { "weightsPoint", "weightsRelativePoint", "weightsX", "weightsY" },
    { "finderPoint", "finderRelativePoint", "finderX", "finderY", "finderMoved" },
    { "gearSheetSpot" },
    { "trackerPoint", "trackerRelativePoint", "trackerX", "trackerY" },
    { "questPoint", "questRelativePoint", "questX", "questY" },
    { "questArrowX", "questArrowY" },
    { "ignoredPoint", "ignoredRelativePoint", "ignoredX", "ignoredY" },
    { "dungeonQuestsPoint", "dungeonQuestsRelPoint", "dungeonQuestsX", "dungeonQuestsY" },
    { "dungeonLootPoint", "dungeonLootRelPoint", "dungeonLootX", "dungeonLootY" },
}

--- Put every Equipment window back where it started: the Equipment
--- window, the small panel and the quest arrow. Only the saved spots are
--- cleared (the old windows' too); nothing else is touched. Laid into the
--- one window, the Equipment window stays there.
function SettingsUI:ResetPositions()
    for _, keys in ipairs(POSITION_KEYS) do
        for _, key in ipairs(keys) do ns.db[key] = nil end
    end
    for _, module in ipairs({ ns.GearWindow, ns.SmallPanel, ns.QuestArrowUI }) do
        if module and module.frame and module.RestorePosition then
            module:RestorePosition()
        end
    end
end

--- Every Blackthornes window back where it started, in every addon loaded
--- (the owner, 2026-11-12): the one window, its docked spots, the small
--- windows and each addon's own. Settings and data stay the same.
function SettingsUI:ResetAllWindows()
    local shared = ns.SharedWindow
    if shared and shared.ResetAllSpots then
        shared.ResetAllSpots()
    else
        SettingsUI:ResetPositions()
    end
    ns.Print(L["Every window is back in its first spot."])
end

if ns.SharedWindow and ns.SharedWindow.AddSpotReset then
    ns.SharedWindow.AddSpotReset("Equipment", function() SettingsUI:ResetPositions() end)
end

--------------------------------------------------------------------------------
-- Equipment Settings: Set Default (the owner said build it, 2026-11-23)
--------------------------------------------------------------------------------

--- Every saved key a Settings control writes, and only those. Data, window
--- spots and the ALL ADDONS choices the five addons share are left out on
--- purpose. tools/test_restoredefaults.lua clicks every control and fails
--- if one writes a key missing here.
SettingsUI.SETTING_KEYS = {
    "altTooltipLine", "arrowBy", "arrowCorpse", "arrowDanger", "arrowRoute", "arrowTeleports", "arrowTrail", "autoEquip", "backupWeapons", "bagArrows", "bagSellCoins",
    "classTraining", "enchantTooltip", "finderAhead",
    "finderGetNow", "finderScale", "finderShow", "finderZoneOnly",
    "hideQuestTracker", "huntsSeeThrough", "levelUpCard", "mapPins", "otherPlayersGear", "questArrow", "questArrowSize",
    "questLevelsAbove", "questLogTrackedOnly", "questPanelOff", "questPanelSeeThrough", "questScale", "rewardButton",
    "settingsDescriptions", "showMyCharacter", "showTracker", "slotUpgrades", "soloQuestsOnly",
    "suffixLine", "swapAtDoors", "tooltipLine", "tooltipShift", "upgradeChat",
    "upgradeDoneBanner", "upgradeQuest", "upgradeQuestBiggest", "upgradeQuestStepOnly",
    "upgradeQuestStyle", "upgradeQuestZoneOnly", "upgradeQuestZoneSwap",
    "upgradeToast", "useTomTom", "whyTooltip",
}

--- The same, for keys saved for one character.
SettingsUI.CHAR_SETTING_KEYS = {
    "bestArmorOnly", "hideUntrainedWeapons", "hitCap", "ignoredWeaponTypes", "spec", "offSpec",
}


--- Puts every Equipment setting back to how it started, then reloads the
--- game's interface so every window reads them again. Saved data stays.
function SettingsUI:RestoreDefaults()
    local db, defaults = ns.db, ns.DEFAULTS or {}
    if type(db) ~= "table" then return false end
    for _, key in ipairs(SettingsUI.SETTING_KEYS) do
        local value = defaults[key]
        if type(value) == "table" and CopyTable then value = CopyTable(value) end
        db[key] = value
    end
    if type(ns.charDB) == "table" then
        local charDefaults = ns.CHAR_DEFAULTS or {}
        for _, key in ipairs(SettingsUI.CHAR_SETTING_KEYS) do
            ns.charDB[key] = charDefaults[key]
        end
    end

    -- Said after the reload, once. The one Settings window's Set Default
    -- reloads (restoreReloads): the game blocks ReloadUI from addon code.
    db.settingsRestored = true
    return true
end

--- The chat line after Set Default, said once.
function SettingsUI:SayRestored()
    if not (ns.db and ns.db.settingsRestored) then return end
    ns.db.settingsRestored = nil
    ns.Print(L["Every Equipment setting is back to how it started."])
end

--- What the Untrained weapons row says: which types this character
--- ignores, if any.
function SettingsUI:WeaponsHint()
    local skills = ns.WeaponSkills
    if skills and skills:HidesAll() then
        return L["Weapons you haven't trained don't show as upgrades until you train them."]
    end
    local names = skills and skills:IgnoredNames() or {}
    if #names == 0 then
        return L["Weapons you haven't trained still show as upgrades, with where to learn them."]
    end
    return L.Format("Ignored until you train them: %s. Show brings them back.",
        table.concat(names, ", "))
end

--- "Upgrade Arrows:" changed: redraw every arrow it covers, in the bags,
--- on quest rewards, loot rolls, vendors and loot. The welcome card's Green
--- Arrows box calls it too (UI/Welcome.lua).
function SettingsUI.RedrawArrows()
    if ns.BagIcons then pcall(ns.BagIcons.Refresh, ns.BagIcons) end
    if ns.QuestRewards then pcall(ns.QuestRewards.Refresh, ns.QuestRewards) end
    if ns.LootRolls then pcall(ns.LootRolls.Refresh, ns.LootRolls) end
    if ns.MoreMarks then
        pcall(ns.MoreMarks.RefreshMerchant, ns.MoreMarks)
        pcall(ns.MoreMarks.RefreshLoot, ns.MoreMarks)
    end
end


--- What the How You Gear Up row's hover says: the boxes a style sets.
function SettingsUI.StyleDescription(style)
    local lines = ns.UpgradeQuest and ns.UpgradeQuest.StyleLines(style) or {}
    if #lines == 0 then return "" end
    return L["This sets:"] .. " " .. table.concat(lines, ", ")  -- house-ok: a hover's lead-in, moved from the old page
end

--- The Equipment window's size, the one its grip saves.
function SettingsUI:SetWindowSize(percent)
    if not ns.db then return end
    ns.db.finderScale = percent
    -- Laid into the one window, that window's own size holds.
    local Gear = ns.GearWindow
    if Gear and Gear.frame and not Gear.hostArea and Widgets.ApplySize then
        Widgets.ApplySize(Gear.frame, percent)
    end
end

--- Open Settings on the All Addons page (the one window's gear).
function SettingsUI:ShowAllAddons()
    -- The one Settings window holds the All Addons pages (2026-12-04).
    if ns.OneSettings then
        ns.OneSettings:Open("all")
        return
    end
    self:Show("all")
end


--------------------------------------------------------------------------------
-- Visibility: the one Settings window
--------------------------------------------------------------------------------

--- Read the page showing again (a slash command or a sister changed a key).
function SettingsUI:Refresh()
    if ns.OneSettings and ns.OneSettings.Refresh then ns.OneSettings:Refresh() end
end

--- Is the one Settings window up?
function SettingsUI:IsShown()
    return ns.OneSettings ~= nil and ns.OneSettings:IsShown() == true
end

--- Open the one Settings window on Equipment's pages, on `page` when one
--- is named (an old page name opens the page that holds its rows now).
function SettingsUI:Show(page)
    local One = ns.OneSettings
    if not One then return end
    local where = page and SettingsUI.OLD_PAGES[page]
    if where then
        One:Open(where[1], where[2])
    else
        One:Open("equipment", page)
    end
end

function SettingsUI:Hide()
    if ns.OneSettings then ns.OneSettings:Hide() end
end

--- /beq settings: open the one Settings window, or close it.
function SettingsUI:Toggle()
    if self:IsShown() then self:Hide() else self:Show() end
end

--- Turn "All Addons in One Window:" on or off in every loaded addon. The
--- Equipment window moves to or from the one window when it next opens.
function SettingsUI:SetOneWindow(on)
    local Gear = ns.GearWindow
    local One = Gear and Gear.One()
    if not One then return end
    One.SetOn(on)
end

--------------------------------------------------------------------------------

-- The game's own AddOns options list
--
-- As in Farmer: a small launcher under Options > AddOns rather than this page
-- squeezed into Blizzard's frame. Every call is guarded, because a missing
-- options entry is no reason for the addon to fail to load.
--------------------------------------------------------------------------------

function SettingsUI:RegisterGameOptions()
    if self.optionsPanel then return end

    local panel = CreateFrame("Frame")
    panel.name = TITLE

    local title = Theme.CreateLabel(panel, "title", "accent")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(TITLE)

    local blurb = Theme.CreateLabel(panel, "normal", "text")
    blurb:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    blurb:SetText(L["Equipment's settings have a window of their own."])

    local open = Widgets.CreateButton(panel, L["Open Equipment settings"], function()
        -- The game's panel is left open: hiding one of its frames from here
        -- would run its own code as this addon. Ours opens on top of it.
        SettingsUI:Show()
    end, { width = 190, height = 24 })
    open:SetPoint("TOPLEFT", blurb, "BOTTOMLEFT", 0, -14)

    local hint = Theme.CreateLabel(panel, "small", "muted")
    hint:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -10)
    hint:SetText(L["Or type /beq settings, or click the minimap button."])

    self.optionsPanel = panel

    local registered = false

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        registered = pcall(function()
            local category = Settings.RegisterCanvasLayoutCategory(panel, TITLE)
            Settings.RegisterAddOnCategory(category)
            SettingsUI.optionsCategory = category
        end)
    end

    -- The older options API, in case this client still has it instead.
    if not registered and type(InterfaceOptions_AddCategory) == "function" then
        registered = pcall(InterfaceOptions_AddCategory, panel)
    end

    if not registered then
        ns.Debug("no game options panel to register with; /beq settings still works")
    end

    return registered
end

function SettingsUI:OnEnable()
    self:SayRestored()
    local ok, err = pcall(self.RegisterGameOptions, self)
    if not ok then
        ns.Debug("could not add Equipment to the game's options:", tostring(err))
    end
end

ns.RegisterCommand("settings", L["open the settings window"], function()
    SettingsUI:Toggle()
end)

-- Common names for the same thing, so a guess works. Kept out of the help
-- list, which would otherwise print the same line three times.
-- Mute All Sounds: kept in this addon's own save as muteSounds and
-- muteSoundsAt (never rename them) and told to every sister.
function SettingsUI:SetMuteSounds(on)
    on = on and true or false
    local at = ns.SharedChoices and ns.SharedChoices:SetMute(on) or nil
    if ns.db then
        ns.db.muteSounds = on
        ns.db.muteSoundsAt = at
    end
    if self:IsShown() then pcall(self.Refresh, self) end
end

ns.RegisterCommand("mute", L["turn every Blackthornes sound off or back on (on/off)"], function(arg)
    arg = ((arg or ""):match("^%s*(.-)%s*$") or ""):lower()
    local on
    if arg == "on" then on = true
    elseif arg == "off" then on = false
    else on = not (ns.Muted and ns.Muted()) end
    SettingsUI:SetMuteSounds(on)
    ns.Print(on and L["All Blackthornes sounds are off. /beq mute off turns them back on."]
        or L["Blackthornes sounds are back on."])
end)

ns.commands.options = ns.commands.settings
ns.commands.config = ns.commands.settings

--------------------------------------------------------------------------------
-- Choices every Blackthornes addon shares (UI/SharedChoices.lua): a change
-- made in a sister is written here the way this addon writes it itself.
--------------------------------------------------------------------------------

if ns.SharedChoices then
    local function WriteShared(choice, value)
        if not ns.db then return end
        if choice == "textSize" then
            if ns.Theme.TEXT_STEPS and ns.Theme.TEXT_STEPS[value] then ns.db.textSize = value end
        elseif choice == "windowStyle" then
            if value == "glass" or value == "titanforged" or value == "blizzard" then ns.db.windowStyle = value end
        elseif choice == "effects" then
            if value == "full" or value == "subtle" or value == "off" then ns.Motion.SetLevel(value) end
        elseif choice == "useTomTom" then
            if ns.TomTom then ns.TomTom:SetOn(value and true or false) end
        elseif choice == "arrowBy" then
            if ns.Polestar then ns.Polestar:SetBy(value) end
        elseif choice == "arrowRoute" then
            if ns.Travel then ns.Travel:SetOn(value and true or false) end
        elseif choice == "arrowTeleports" then
            if ns.Travel and ns.Travel.SetTeleports then ns.Travel:SetTeleports(value and true or false) end
        elseif choice == "arrowDanger" then
            if ns.Travel and ns.Travel.SetDanger then ns.Travel:SetDanger(value and true or false) end
        elseif choice == "arrowTrail" then
            if ns.Travel and ns.Travel.SetTrail then ns.Travel:SetTrail(value and true or false) end
        elseif choice == "arrowCorpse" then
            if ns.Travel and ns.Travel.SetCorpse then ns.Travel:SetCorpse(value and true or false) end
        elseif choice == "arrowSize" then
            if ns.QuestArrowUI then ns.QuestArrowUI:SetSize(value) end
        elseif choice == "muteSounds" then
            ns.db.muteSounds = value and true or false
            ns.db.muteSoundsAt = ns.SharedChoices.board.mute.at
        end
        if ns.SettingsUI and ns.SettingsUI.Refresh then pcall(ns.SettingsUI.Refresh, ns.SettingsUI) end
    end
    SettingsUI.WriteShared = WriteShared
    ns.SharedChoices:Join("Equipment", WriteShared, function()
        if not ns.db then return nil end
        return ns.db.muteSounds == true, ns.db.muteSoundsAt
    end)
end

ns.RegisterCommand("windows", L["put every Blackthornes window back where it started (reset)"], function(arg)
    arg = ((arg or ""):match("^%s*(.-)%s*$") or ""):lower()
    if arg == "reset" then
        SettingsUI:ResetAllWindows()
    else
        ns.Print(L["Type /beq windows reset to put every window back in its first spot."])
    end
end)

-- A window folded into its round button before step 6 opens Settings.
if ns.FoldWindow and ns.FoldWindow.Opener then
    ns.FoldWindow:Opener("Settings", { open = function() SettingsUI:Show() end })
end


--------------------------------------------------------------------------------
-- The one Settings window (UI/OneSettings.lua, 2026-12-04): Equipment's
-- rows on the All Addons pages, built with that window's kit. They write
-- the same saved keys as the old pages.
--------------------------------------------------------------------------------

local function ShiftRow(kit, label, hover, key, lineKey)
    local Shift = ns.TooltipShift
    local function IsOn() return ns.db[key] ~= false end
    return kit:Pick(label, hover, {
        { text = Shift.NAMES[0], value = 0 }, { text = Shift.NAMES[1], value = 1 }, { text = Shift.NAMES[2], value = 2 },
    }, function() return Shift:Mode(IsOn(), lineKey) end,
    function(mode)
        Shift:Apply(mode, lineKey, IsOn(), function(on) ns.db[key] = on end)
        -- The kept lines were worked out with the old setting.
        if ns.Tooltip and ns.Tooltip.ForgetLines then ns.Tooltip.ForgetLines() end
    end)
end

SettingsUI.OneSettingsParts = {
    tooltips = function(kit)
        ShiftRow(kit, L["Tooltip Line:"], L["Says if gear beats what you wear."], "tooltipLine", "upgrade")
        ShiftRow(kit, L["Why It's Better:"], nil, "whyTooltip", "why")
        ShiftRow(kit, L["Random Roll Names:"], L["Adds a green's roll, like of the Monkey, to its tooltip."], "suffixLine", "suffix")
        ShiftRow(kit, L["Upgrades for Alts:"], L["Names the other character an item helps most."], "altTooltipLine", "alt")
        ShiftRow(kit, L["Best Enchant:"], L["Names the best enchant for a piece you wear."], "enchantTooltip", "enchant")
    end,
}

-- The old About page's share switch, on All Addons' Sharing page in North
-- America only, off until turned on (Logic/Contribute.lua). Asked for each
-- time, so outside North America Equipment adds no Sharing page.
local function SharePart(kit)
    kit:Switch(L["Share your data with Blackthornes to improve the Equipment AddOn."], nil,
        function() return ns.db.shareData == true end, function(on) ns.Contribute:SetOn(on) end)
end
setmetatable(SettingsUI.OneSettingsParts, { __index = function(_, key)
    if key == "sharing" and ns.Contribute and ns.Contribute:InRegion() then return SharePart end
end })

if ns.OneSettings and SettingsUI.WriteShared then
    ns.OneSettings:Join("equipment", {
        name = "Equipment",
        order = 3,
        icon = [[Interface\Icons\INV_Chest_Chain]],
        db = function() return ns.db end,
        -- Equipment keeps its window size and arrow size under its own names.
        get = function(choice)
            if not ns.db then return nil end
            if choice == "windowScale" then return ns.db.finderScale or 100 end
            if choice == "arrowSize" then return ns.db.questArrowSize or 100 end
            if choice == "effects" then return ns.Motion and ns.Motion.Level and ns.Motion.Level() end
            return ns.db[choice]
        end,
        write = SettingsUI.WriteShared,
        set = function(choice, value)
            if not ns.db then return end
            if choice == "windowScale" then
                SettingsUI:SetWindowSize(value)
            elseif choice == "oneWindow" then
                SettingsUI:SetOneWindow(value == true)
            elseif choice == "resetWindows" then
                SettingsUI:ResetAllWindows()
            end
        end,
        restore = function() SettingsUI:RestoreDefaults() end,
        restoreReloads = true,
        restoreLabel = L["Equipment Settings:"],
        restoreHover = L["Puts Equipment's settings back to how they started. Your gear, characters and stat weights stay."],
        parts = SettingsUI.OneSettingsParts,
        -- Equipment's own pages, in UI/SettingsOnePages.lua.
        pages = ns.OnePages and ns.OnePages.PAGES,
        page = function(pageKey, kit)
            if ns.OnePages then ns.OnePages.Build(pageKey, kit) end
        end,
    })
end
