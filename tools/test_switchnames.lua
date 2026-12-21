-- Switch names and labels kept to the standard (bug pass, 2026-12-21).
--
-- 1. One switch has one name: Settings' Quest Filters chips read as the
--    quest tab's switches do, and the hover says "on", not "ticked".
-- 2. "Upgrade Hunts:" on Settings' Panels page is not in capitals in any
--    language.
-- 3. The backup card's labels are Title Case.
-- 4. The Dungeons tab keeps "Upgrades Only" between sessions.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("switchnames")

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER" end
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then pcall(module.OnEnable, module) end
end

-- 1.
local rows = env.SettingsRows(ns, "equipment", "quest")
local row = rows["Quest Filters:"]
local chips = {}
for _, frame in ipairs(env.Descendants(row)) do
    if rawget(frame, "isSwitch") and frame.label then chips[#chips + 1] = frame end
end
suite.check("two chips on Quest Filters", #chips == 2, #chips)
suite.check("named as on the quest tab", chips[1] and chips[2]
    and chips[1].label:GetText() == "Solo Quests Only" and chips[2].label:GetText() == "Change on a New Zone",
    chips[1] and chips[1].label:GetText())
if chips[2] then
    chips[2]:GetScript("OnEnter")(chips[2])
    local said = table.concat(GameTooltip._lines, "\n")
    suite.check("the hover says on, not ticked", said:find("This Zone Only is on.", 1, true) ~= nil
        and not said:find("ticked", 1, true), said)
    chips[2]:GetScript("OnLeave")(chips[2])
end
-- The chip takes a style's name off, and the row under it shows that.
ns.UpgradeQuest:SetStyle("nodungeon")
ns.OneSettings:Refresh()
if chips[1] then
    suite.check("the chip is on with a style that sets it", chips[1]:GetChecked() == true)
    chips[1]:GetScript("OnClick")(chips[1])
    suite.check("off at the chip reads Anything", ns.UpgradeQuest:Style().key == "anything")
end

-- 2. and 3.
local function Capitals(text)
    local letters = text:gsub("[%s%p%d]", "")
    return #letters > 3 and letters == letters:upper() and letters ~= letters:lower()
end
for _, locale in ipairs({ "deDE", "frFR", "esES" }) do
    local here = env.Load(locale)
    local label = here.L["Upgrade Hunts:"]
    suite.check(locale .. ": Upgrade Hunts is not in capitals", not Capitals(label), label)
    suite.check(locale .. ": and still ends in a colon", label:find("[:：]%s*$") ~= nil, label)
end
do
    local here = env.Load("ruRU")
    local label = here.L["Upgrade Hunts:"]
    suite.check("ruRU: Upgrade Hunts is not in capitals", label ~= "ОХОТА ЗА УЛУЧШЕНИЯМИ:" and label ~= "Upgrade Hunts:", label)
    here = env.Load("frFR")
    suite.check("frFR: the hover reads on", here.L["Picks new quests in each new zone while This Zone Only is on."]
        ~= "Picks new quests in each new zone while This Zone Only is on.")
    suite.check("frFR: the backup labels are still French",
        here.L["Backup Set:"] ~= "Backup Set:" and here.L["Your Pair:"] ~= "Your Pair:"
        and here.L["Your Two-Hander:"] ~= "Your Two-Hander:")
end

-- A hover's heading on the welcome card loses its colon whole in every
-- language (the wide colon is three bytes; a byte set cut it in two).
for _, locale in ipairs({ "zhCN", "frFR" }) do
    local here = env.Load(locale)
    _G.UnitClass = function() return "Hunter", "HUNTER" end
    for _, module in ipairs(here.moduleOrder) do
        if module.OnEnable then pcall(module.OnEnable, module) end
    end
    here.db.oneWindow = false
    here.db.welcomeSeen = false
    here.GearWindow:Open()
    local row = here.Welcome.rows and here.Welcome.rows[1]
    suite.check(locale .. ": the welcome card shows a row", row ~= nil)
    if row then
        local name = row.name:GetText()
        local bare = here.L["Upgrade Quest"]
        row:GetScript("OnEnter")(row)
        suite.check(locale .. ": the row keeps its colon", name == here.L["Upgrade Quest:"], name)
        suite.check(locale .. ": the hover's heading is the name with no colon", GameTooltip._lines[1] == bare,
            tostring(GameTooltip._lines[1]) .. " vs " .. tostring(bare))
        row:GetScript("OnLeave")(row)
    end
end

-- 4.
ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER" end
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then pcall(module.OnEnable, module) end
end
ns.db.oneWindow = false
local Gear, Dungeons = ns.GearWindow, ns.DungeonsTab
Gear:Open()
Gear:ShowTab("dungeons")
suite.check("Upgrades Only starts off", Dungeons.onlyBox and Dungeons.onlyBox:GetChecked() == false
    and ns.db.dungeonsUpgradesOnly == nil)
Dungeons.onlyBox:GetScript("OnClick")(Dungeons.onlyBox)
suite.check("on is kept in the save", ns.db.dungeonsUpgradesOnly == true and Dungeons.upgradesOnly == true)
Dungeons.onlyBox:GetScript("OnClick")(Dungeons.onlyBox)
suite.check("off takes it out of the save", ns.db.dungeonsUpgradesOnly == nil and Dungeons.upgradesOnly == false)

-- A new session with it saved on: the tab opens with it on.
_G.BlackthornesEquipmentDB.dungeonsUpgradesOnly = true
local kept = _G.BlackthornesEquipmentDB
ns = env.Load()
_G.BlackthornesEquipmentDB = kept
ns.LoadSavedVariables()
ns.db.windowStyle = "titanforged"
_G.UnitClass = function() return "Hunter", "HUNTER" end
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then pcall(module.OnEnable, module) end
end
ns.db.oneWindow = false
ns.GearWindow:Open()
ns.GearWindow:ShowTab("dungeons")
suite.check("the next session opens with it on", ns.DungeonsTab.upgradesOnly == true
    and ns.DungeonsTab.onlyBox:GetChecked() == true)

suite.done()
