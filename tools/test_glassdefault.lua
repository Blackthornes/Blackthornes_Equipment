-- Glass as the default Window Style (2026-12-17), outside WoW.
--
-- What must hold:
--   1. A new save gets Glass, and glass is drawn with no Blackthornes UI:
--      the art comes from this addon's own Media/Glass.
--   2. An old save keeps its look: Gold Frame and Game stay, and are never
--      written over. Gold Frame with Blackthornes UI loaded still draws
--      glass, as it did before Glass was a pick, until the player keeps
--      their look.
--   3. The one-time card shows for every old save, glass already drawn or
--      not, once across all the
--      addons: one addon showing it stops the others that session, and
--      the answer is written to every addon's save so none asks again.
--      Keep My Look and the close gem keep the look; Try Glass sets Glass
--      everywhere and reloads (the game's own /reload).
--   4. Settings offers Glass, Gold Frame and Game; a pick there answers the
--      card; Colors shows only with Gold Frame.
--   5. In glass a check box is a switch named first ("Name:"), coins are
--      pictures, and with the art missing here Blackthornes UI's is used.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("glassdefault")
local check = suite.check

local function Addons(state)
    _G.UnitName = function() return "Tester" end
    _G.CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
    _G.IsAddOnLoaded = nil
    _G.GetAddOnEnableState = nil
    _G.C_AddOns = {
        IsAddOnLoaded = function(name) return name == "Blackthornes_UI" and state == "loaded" end,
        GetAddOnEnableState = function(name)
            return (name == "Blackthornes_UI" and state == "loaded") and 2 or 0
        end,
        IsAddOnLoadable = function(name) return name == "Blackthornes_UI" and state == "loaded" end,
    }
end

--- Load with a save as given (nil: a brand new save). The suite env sets
--- Gold Frame for every suite; this one puts back what the save held.
local function Load(save, state)
    Addons(state or "missing")
    _G.BlackthornesSharedChoices = nil
    local ns = env.Load()
    _G.BlackthornesEquipmentDB = save
    ns.LoadSavedVariables()
    ns.GlassLook.Reset()
    ns.SharedChoices.board.glassCard = nil
    return ns
end

-- 1. A new save.
do
    local ns = Load(nil)
    local Glass = ns.GlassLook
    check("a new save gets Glass", ns.db.windowStyle == "glass", ns.db.windowStyle)
    check("glass with no Blackthornes UI", Glass.On() == true)
    check("the art is this addon's own", Glass.MEDIA:find("Blackthornes_Equipment\\Media\\Glass\\", 1, true) ~= nil,
        Glass.MEDIA)
    check("glass is drawn", ns.Theme.colors.window[4] == 0.95)
    check("no card for a new save", Glass.CardNeeded() == false)
    check("the neutral smoke", math.abs(Glass.COLORS.bodyMid[1] - 22 / 255) < 1e-6)
end

-- 2. Old saves keep their look.
do
    local ns = Load({ windowStyle = "titanforged", welcomeSeen = true })
    check("Gold Frame stays Gold Frame", ns.db.windowStyle == "titanforged")
    check("no glass for Gold Frame", ns.GlassLook.On() == false)
    check("Gold Frame is what is drawn", ns.GlassLook.Drawn() == "titanforged")
    check("the house palette", ns.Theme.colors.window[4] == nil)

    ns = Load({ windowStyle = "blizzard", welcomeSeen = true })
    check("Game stays Game", ns.db.windowStyle == "blizzard")
    check("no glass for Game", ns.GlassLook.On() == false)
    check("Game is what is drawn", ns.GlassLook.Drawn() == "blizzard")

    ns = Load({ windowStyle = "titanforged", welcomeSeen = true }, "loaded")
    check("Gold Frame with Blackthornes UI drew glass before, and still does", ns.GlassLook.On() == true)
    check("never written over", ns.db.windowStyle == "titanforged")
    check("an old save in glass is asked too", ns.GlassLook.CardNeeded() == true)

    ns = Load({ windowStyle = "titanforged", welcomeSeen = true,
        lookChoices = { glass = "kept", at = 5 } }, "loaded")
    check("kept, Gold Frame stays even with Blackthornes UI", ns.GlassLook.On() == false)
end

-- 3. The one-time card.
do
    local ns = Load({ windowStyle = "titanforged", welcomeSeen = true })
    local Glass = ns.GlassLook
    local board = ns.SharedChoices.board
    local sister = { lookChoices = { font = "house", colors = "warm", fold = "round", at = 1 } }
    board.lookSaves.Sister = function() return sister end

    check("an old save is asked", Glass.CardNeeded() == true)
    local card = Glass.ShowCard()
    check("the card shows", card ~= nil and card:IsShown())
    check("its words", card.title:GetText() == "A New Look" and card.line:GetText()
        == "Blackthornes windows have a new glass look. We kept the look you picked.", card.line:GetText())
    check("its buttons", card.try.label:GetText() == "Try Glass" and card.keep.label:GetText() == "Keep My Look")
    check("one addon showing it stops the rest this session", Glass.CardNeeded() == false)

    card.keep:GetScript("OnClick")(card.keep)
    check("Keep My Look shuts it", not card:IsShown())
    check("kept in this save", ns.db.lookChoices.glass == "kept")
    check("and in every other addon's save", sister.lookChoices.glass == "kept")
    check("the other picks stay", sister.lookChoices.colors == "warm" and ns.db.lookChoices.fold == "round")
    check("the look is unchanged", ns.db.windowStyle == "titanforged")
    board.glassCard = nil
    check("never asked again", Glass.CardNeeded() == false)
    board.lookSaves.Sister = nil

    -- The close gem keeps the look too.
    ns = Load({ windowStyle = "blizzard", welcomeSeen = true })
    card = ns.GlassLook.ShowCard()
    card.close:GetScript("OnClick")(card.close)
    check("the close gem keeps the look", ns.db.lookChoices.glass == "kept" and ns.db.windowStyle == "blizzard")

    -- Try Glass.
    ns = Load({ windowStyle = "titanforged", welcomeSeen = true })
    local reloaded = false
    _G.ReloadUI = function() reloaded = true end
    local said
    local print = ns.Print
    ns.Print = function(text) said = text end
    card = ns.GlassLook.ShowCard()
    card.try:GetScript("OnClick")(card.try)
    check("Try Glass sets Glass", ns.db.windowStyle == "glass", ns.db.windowStyle)
    check("and answers the card", ns.db.lookChoices.glass == "tried")
    check("and never calls ReloadUI, which the game blocks", not reloaded)
    check("a click the secure button missed says to type /reload", said == "Type /reload to finish.", said)
    ns.Print = print
    _G.ReloadUI = nil
end

-- 4. Settings.
do
    local ns = Load({ windowStyle = "titanforged", welcomeSeen = true })
    local write
    for _, member in pairs(ns.SharedChoices.board.members) do write = member end
    check("the shared writer takes Glass", pcall(write, "windowStyle", "glass") and ns.db.windowStyle == "glass")
    pcall(write, "windowStyle", "titanforged")
    check("and Gold Frame", ns.db.windowStyle == "titanforged")
    pcall(write, "windowStyle", "nonsense")
    check("never anything else", ns.db.windowStyle == "titanforged")
end

-- 5. Glass pieces.
do
    local ns = Load(nil)
    local Glass, Widgets = ns.GlassLook, ns.Widgets
    check("glass on", Glass.On())
    local parent = CreateFrame("Frame", nil, UIParent)
    parent:SetSize(300, 200)
    local ticked
    local box = Widgets.CreateCheckbox(parent, "This Zone Only", function(on) ticked = on end, false)
    check("a check box is a switch", rawget(box, "isSwitch") == true and rawget(box, "glassCheckbox") == true)
    check("named first, with a colon", box.label:GetText() == "This Zone Only:", box.label:GetText())
    box:GetScript("OnClick")(box)
    check("a click flips it and says so", box:GetChecked() == true and ticked == true)
    box:SetChecked(false)
    check("SetChecked still works", box.checked == false)
    box:SetDisabled(true)
    check("SetDisabled still works", box.disabled == true)
    local said = rawget(box.label, "_color") or {}
    local dr, dg, db = ns.Theme.Unpack("dim")
    check("a switch that can't be used greys its name", said[1] == dr and said[2] == dg and said[3] == db)
    local on = Widgets.CreateCheckbox(parent, ns.L["On"], function() end, true)
    check("a box that only said On has no name", on.label:GetText() == "")
    local long = Widgets.CreateCheckbox(parent, "Only What I Can Get Now", function() end, false, 120)
    check("a name wraps to the room given", long:GetWidth() <= 120, long:GetWidth())

    local money = ns.Finder.Money(1205005)
    check("coins as pictures", money:find("coin_gold", 1, true) and money:find("coin_silver", 1, true)
        and money:find("coin_copper", 1, true) and money:find("120", 1, true), money)
    check("nothing for nothing", ns.Finder.Money(0) == nil)
end

-- 6. The art: this addon's own first, Blackthornes UI's when it lacks it.
do
    local ns = Load(nil, "loaded")
    local Glass = ns.GlassLook
    local has = Glass.HasArt
    Glass.HasArt = function(name)
        if Glass.MEDIA == Glass.OWN_MEDIA then return false end
        return true
    end
    check("Blackthornes UI's art when this addon has none", Glass.FindArt() == Glass.UI_MEDIA)
    Glass.HasArt = has
end

_G.C_AddOns, _G.UnitName, _G.CreateColor = nil, nil, nil
_G.BlackthornesSharedChoices = nil
suite.done()
