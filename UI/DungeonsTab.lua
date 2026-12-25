-- Blackthornes Equipment -- UI/DungeonsTab.lua
-- Dungeons, the Equipment window's fourth tab (rework step 5, the owner
-- approved the mockup 2026-11-22). Dungeon Loot and Dungeon Quests were
-- two tabs that each made the player pick the dungeon again. Here it is
-- picked once.
--
--   The bar    Dungeons or Raids (the owner, 2026-12-02: raids are much
--              harder, so they never share a list), saved account wide as
--              `dungeonsShowRaids` (true for Raids; never rename it). On
--              Raids a line under the bar says they need a big group.
--   The left   every dungeon, or every raid: its levels, how many of its
--              drops are upgrades, and how many of its quests are done. A
--              heading sorts. One above the character's level reads Later.
--   The right  the dungeon picked: each boss with its drops, the drop
--              chance and the gain, then QUESTS INSIDE with where each
--              starts, its reward and Show the Way.
--
-- What it reads is the old tabs' own: Logic/DungeonLoot.lua for the drops
-- and Logic/DungeonQuests.lua for the quests. Upgrades Only is this page's
-- for the session; Hide Finished Quests writes the old tab's saved
-- `dungeonQuestsHideDone`, and the dungeon picked is the old tab's
-- `dungeonLootPick`. Switching lists picks again when the one picked is
-- on the other list.
--
-- The work it does: the count beside each dungeon comes from the finder's
-- last whole scan (nothing is judged for it), and only the dungeon picked
-- has its drops judged, through the finder's kept verdicts, so a second
-- look judges nothing. A click on a dungeon, a heading or a box starts no
-- scan. Nothing runs while the page is hidden.

local _, ns = ...
local L = ns.L

local Dungeons = ns.NewModule("DungeonsTab")

local Theme = ns.Theme
local Widgets = ns.Widgets

-- The page's key in the Equipment window. The old tabs' keys, "dungeons"
-- and "loot", open it too (GearWindow.FORMER). /beq loot and /beq dungeons
-- open it.
Dungeons.KEY = "instances"

local PAD = 18
local WIDTH = 1040
local LEFT_SHARE = 0.40
local ROW = 26
local HEAD = 22
local ICON = 20
local MOST_DUNGEONS = 26
local MOST_LINES = 26
local WHEEL = 3
local FOOT = 22

-- The left list's cells, from the right.
local QUESTS_WIDTH = 64
local UPGRADES_WIDTH = 78
local LEVELS_WIDTH = 60
-- The right list's cells, from the right.
local GAIN_WIDTH = 104
local DROPS_WIDTH = 50
local SLOT_WIDTH = 120
local GAP = 8
local FIND_WIDTH = 150
local BAR_ROW = 28
local NOTE_ROW = 22

local DONE_ICON = [[Interface\AddOns\Blackthornes_Equipment\Media\Arrow\Check]]

local function Shown(frame)
    if not frame then return false end
    local ok, shown = pcall(frame.IsShown, frame)
    return ok and shown == true
end

local function TextHeight(label, size, width)
    local text = label:GetText() or ""
    if text == "" then return 0 end
    local ok, height = pcall(label.GetStringHeight, label)
    if ok and type(height) == "number" and height > 0 then return height end
    local lines = 0
    for part in (text .. "\n"):gmatch("(.-)\n") do
        local plain = part:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        lines = lines + math.max(1, math.ceil(Theme.TextWidth(size, plain) / math.max(1, width)))
    end
    return lines * ((Theme.sizes[size] or 10) + 2)
end

local function Tip(frame, title, words)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(title, Theme.Unpack("accent"))
        if words then GameTooltip:AddLine(words, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

--------------------------------------------------------------------------------
-- What it shows
--------------------------------------------------------------------------------

--- A wing's dungeon: "189Library" shares the quests of "189".
function Dungeons.BaseKey(key)
    return type(key) == "string" and key:match("^(%d+)%a") or nil
end

--- "25-35", "60", or "" when the data gives no levels.
function Dungeons.Levels(dungeon)
    local low, high = dungeon.low, dungeon.high
    if not low then return "" end
    if not high or high == low then return tostring(low) end
    return ("%d-%d"):format(low, high)
end

--- Is the dungeon above the character's level for now?
function Dungeons.IsLater(dungeon, level)
    return (dungeon.low or 0) > (level or 0)
end

--- How many upgrades each dungeon holds, by its key, read from a whole
--- scan of the finder: every upgrade to wear now whose places name a boss
--- there. Nothing is judged here.
function Dungeons.Counts(found)
    local counts = {}
    if type(found) ~= "table" or type(found.all) ~= "table" then return counts end
    local S = ns.Sources
    local keyOf = {}
    for key, row in pairs(S and S.DUNGEONS or {}) do
        if type(row) == "table" and type(row[1]) == "string" then keyOf[row[1]] = key end
    end
    local seen = {}
    for _, list in pairs(found.all) do
        for _, pick in ipairs(list) do
            if not pick.mainToo and ns.Compare.WearableUpgrade(pick.result) then
                for _, source in ipairs(pick.sources or {}) do
                    local key = source.kind == "dungeon" and keyOf[source.dungeon]
                    -- An item may be listed for two slots, or drop twice there.
                    local items = key and seen[key]
                    if key and not items then
                        items = {}
                        seen[key] = items
                    end
                    if key and not items[pick.itemID] then
                        items[pick.itemID] = true
                        counts[key] = (counts[key] or 0) + 1
                    end
                end
            end
        end
    end
    return counts
end

--- The finder's line for an item, when its last scan holds one: what the
--- row's menu acts on (track it, make it the quest).
function Dungeons.PickFor(itemID)
    local found = ns.Finder and ns.Finder.latest
    if not (itemID and type(found) == "table" and type(found.all) == "table") then return nil end
    for _, list in pairs(found.all) do
        for _, pick in ipairs(list) do
            if pick.itemID == itemID and not pick.mainToo then return pick end
        end
    end
    return nil
end

--- Every dungeon and raid for this character's side: the ones with drops
--- and the ones with quests, each { key, name, low, high, door, raid,
--- forever, later, upgrades, done, all, quests }.
function Dungeons:Read(found)
    local Finder, DL, DQ = ns.Finder, ns.DungeonLoot, ns.DungeonQuests
    local player = Finder and Finder:Player()
    local level = player and player.level or 0
    local counts = Dungeons.Counts(found)
    local quests = {}
    local okQuests, built = pcall(DQ.Build, DQ, true)
    for _, dungeon in ipairs(okQuests and built.dungeons or {}) do quests[dungeon.key] = dungeon end

    local list, have = {}, {}
    local okLoot, loot = pcall(DL.Dungeons, DL, player)
    for _, dungeon in ipairs(okLoot and loot or {}) do
        have[dungeon.key] = true
        local base = Dungeons.BaseKey(dungeon.key)
        if base then have[base] = true end
        list[#list + 1] = dungeon
    end
    -- A dungeon with quests and no drops seen still gets its line.
    for key, dungeon in pairs(quests) do
        if not have[key] then
            list[#list + 1] = { key = key, name = dungeon.name, low = dungeon.low, high = dungeon.high,
                door = dungeon.door, raid = dungeon.raid, forever = dungeon.forever, count = 0 }
        end
    end
    for order, dungeon in ipairs(list) do
        local own = quests[dungeon.key] or quests[Dungeons.BaseKey(dungeon.key) or ""]
        dungeon.order = order
        dungeon.quests = own and own.quests or {}
        dungeon.done, dungeon.all = own and own.done or 0, own and own.all or 0
        if dungeon.forever and not dungeon.low and own then dungeon.low, dungeon.high = own.low, own.high end
        dungeon.later = Dungeons.IsLater(dungeon, level)
        dungeon.upgrades = counts[dungeon.key] or 0
    end
    -- By their levels, then their names; one with no levels known after
    -- the rest. Every dungeon is the game's own: none is set apart for
    -- where it came from (the owner, 2026-12-02).
    table.sort(list, function(a, b)
        local x, y = tonumber(a.low) or 999, tonumber(b.low) or 999
        if x ~= y then return x < y end
        return a.name < b.name
    end)
    for order, dungeon in ipairs(list) do dungeon.order = order end
    return list, level
end

--- Is the Raids list showing? Dungeons until the player picks Raids.
function Dungeons.ShowsRaids()
    return type(ns.db) == "table" and ns.db.dungeonsShowRaids == true
end

--- Only the dungeons, or only the raids, of a list read.
function Dungeons.OfView(list, raids)
    local kept = {}
    for _, dungeon in ipairs(list or {}) do
        if (dungeon.raid == true) == (raids == true) then kept[#kept + 1] = dungeon end
    end
    return kept
end

--- The list in the order a heading asks for. No key: the order read.
function Dungeons.Sorted(list, key, flip)
    local sorted = {}
    for index, dungeon in ipairs(list) do sorted[index] = dungeon end
    if not key then return sorted end
    local function Value(dungeon)
        if key == "name" then return dungeon.name end
        if key == "levels" then return dungeon.low or 999 end
        if key == "upgrades" then return dungeon.later and -1 or -(dungeon.upgrades or 0) - 1 end
        if key == "quests" then return -((dungeon.all or 0) - (dungeon.done or 0)) end
    end
    table.sort(sorted, function(a, b)
        local x, y = Value(a), Value(b)
        if key == "upgrades" then
            -- Later ones go last either way round.
            if a.later ~= b.later then return b.later end
        end
        if x ~= y then
            if flip then return x > y end
            return x < y
        end
        return a.order < b.order
    end)
    return sorted
end

--- What the gain cell says for a drop: the words and their colour.
function Dungeons.GainText(row)
    local result = row.result
    -- Owned already: where it is, not a gain to go and get.
    if row.owned == "bags" then return L["in your bags"], "dim" end
    if row.owned == "bank" then return L["in your bank"], "dim" end
    if row.upgrade then
        if row.gain then return ("%+d%%"):format(row.gain), "good" end
        return L["empty slot"], "good"
    end
    -- Only for the Off Spec: in blue.
    if row.offUpgrade then
        if row.offGain then return ("%+d%%"):format(row.offGain), "offSpec" end
        return L["empty slot"], "offSpec"
    end
    if type(result) ~= "table" then return "", "muted" end
    if result.verdict == "upgrade" and result.level then
        return L.Format("Level %d", result.level), "warn"
    end
    if result.verdict == "upgrade" and (result.train or result.skill) then
        local percent = ns.Finder.Shown(result)
        return percent and ("%+d%%"):format(percent) or L["empty slot"], "warn"
    end
    if result.verdict == "cantuse" then
        local who = result.specName
        if type(who) ~= "string" or who == "" then return "", "muted" end
        return L.Format("Not for %s", who), "dim"
    end
    return "", "muted"
end

--- "24%", "Under 1%", or "" when nobody has counted.
function Dungeons.ChanceText(chance)
    chance = tonumber(chance) or 0
    if chance <= 0 then return "" end
    if chance < 1 then return L["Under 1%"] end
    return ("%d%%"):format(math.floor(chance + 0.5))
end

-- How far the rows under Other Mobs step in: past its own words.
local INSIDE = 30

--- The lines of the right side for a dungeon, top to bottom: a boss's
--- heading then its drops; the bosses nobody has seen drop gear, on one
--- line; Other Mobs and what every other mob drops (`inside`, which
--- Dungeons.Match leaves out while it is folded); then QUESTS INSIDE and
--- its quests. Returns the lines, the upgrades among the drops
--- and how many items the client has yet to send.
function Dungeons:Lines(dungeon)
    local lines = {}
    if not dungeon then return lines, 0, 0 end
    local DL, DQ, Finder = ns.DungeonLoot, ns.DungeonQuests, ns.Finder
    local ok, data = pcall(DL.Rows, DL, dungeon.key, nil, nil, self.upgradesOnly)
    if not ok or type(data) ~= "table" then data = { rows = {}, upgrades = 0, waiting = 0 } end

    -- Bosses in the game's order where it gives one, else as their best
    -- drop comes (the rows are best first).
    local order, byBoss = {}, {}
    local function Boss(name)
        local key = DL.BossKey(name) or ""
        local boss = byBoss[key]
        if not boss then
            boss = { name = name, rows = {} }
            byBoss[key] = boss
            order[#order + 1] = boss
        end
        return boss
    end
    if not self.upgradesOnly then
        for _, name in ipairs(DL:Bosses(dungeon.key)) do Boss(name) end
    end
    -- The game's own boss list says who is a boss, never how often a thing
    -- drops: a few kills read as 100%. A dungeon with no list folds nothing.
    local known, names = {}, DL:Bosses(dungeon.key)
    for _, name in ipairs(names) do known[DL.BossKey(name) or ""] = true end
    for _, row in ipairs(data.rows) do
        local boss = Boss(row.boss)
        if not row.bossOnly then
            boss.rows[#boss.rows + 1] = row
            if row.upgrade then boss.upgrades = (boss.upgrades or 0) + 1 end
        end
    end
    local function Add(boss, inside)
        lines[#lines + 1] = { kind = "boss", text = boss.name, inside = inside }
        for _, row in ipairs(boss.rows) do
            local gain, color = Dungeons.GainText(row)
            lines[#lines + 1] = { kind = "drop", itemID = row.itemID, link = row.link,
                name = row.name ~= "" and row.name or DL.NameOf(row.itemID), slot = row.slot,
                chance = Dungeons.ChanceText(row.chance), gain = gain, gainColor = color, upgrade = row.upgrade,
                inside = inside }
        end
    end
    local others, unseen = {}, {}
    local otherDrops, otherUpgrades = 0, 0
    for _, boss in ipairs(order) do
        if #boss.rows == 0 then
            unseen[#unseen + 1] = boss.name
        elseif #names > 0 and not self.upgradesOnly and not known[DL.BossKey(boss.name) or ""] then
            others[#others + 1] = boss
            otherDrops = otherDrops + #boss.rows
            otherUpgrades = otherUpgrades + (boss.upgrades or 0)
        else
            Add(boss)
        end
    end
    if #unseen > 0 then
        lines[#lines + 1] = { kind = "boss", text = L["Loot Not Seen Yet"] }
        lines[#lines + 1] = { kind = "note", text = table.concat(unseen, ", ") }
    end
    if #others > 0 then
        lines[#lines + 1] = { kind = "others", text = L["Other Mobs"],
            drops = otherDrops, upgrades = otherUpgrades }
        for _, boss in ipairs(others) do Add(boss, true) end
    end
    if #order == 0 then
        lines[#lines + 1] = { kind = "note", text = self.upgradesOnly
            and (data.waiting > 0 and L["Reading the drops. This takes a moment the first time."]
                or L["No drop here is an upgrade for you right now."])
            or L["No drops seen here yet."] }
    end

    if #dungeon.quests > 0 or dungeon.all > 0 then
        lines[#lines + 1] = { kind = "section", text = L["Quests Inside"] }
        if #dungeon.quests == 0 then
            lines[#lines + 1] = { kind = "note", text = L["Every quest here is done."] }
        end
        local judged = Finder and Finder:Judged()
        local owned = Finder and Finder.Owned and Finder:Owned() or {}
        -- A raid not open yet: its quests' rewards show no gain, like its
        -- drops (DL:Rows).
        local closed = Finder and Finder.RAIDS_NOT_OPEN and Finder.RAIDS_NOT_OPEN[dungeon.key] or false
        for _, quest in ipairs(dungeon.quests) do
            local parts = {}
            if (quest.level or 0) > 0 then parts[#parts + 1] = L.Format("Level %d.", quest.level) end
            if quest.zone and quest.zone ~= "" then
                parts[#parts + 1] = L.Format("Starts in %s.", Finder.ShownZone(quest.zone))
            end
            local reward = (quest.reward or 0) > 0 and quest.reward or nil
            local gain, gainColor
            if reward then
                local name = DL.NameOf(reward)
                if name ~= "" then
                    local link = ("item:%d"):format(reward)
                    local r, g, b = Theme.QualityColor(link)
                    if r then
                        name = ("|cff%02x%02x%02x%s|r"):format(math.floor(r * 255 + 0.5),
                            math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5), name)
                    end
                    -- Where it is, when you have it already; else its
                    -- gain, when the client holds the item.
                    -- The GAIN column: where it is, when you have it
                    -- already; else its gain, when the client holds it.
                    if owned[reward] then
                        gain = owned[reward] == "bank" and L["in your bank"] or L["in your bags"]
                        gainColor = "dim"
                    elseif not closed and judged and Finder:IsCached(reward) then
                        local _, okJudge, result = Finder:JudgeOnce(judged, reward)
                        if okJudge and ns.Compare.WearableUpgrade(result) then
                            local percent = Finder.Shown(result)
                            gain = percent and ("%+d%%"):format(percent) or L["empty slot"]
                            gainColor = "good"
                        elseif ns.OffSpec and ns.OffSpec:On() then
                            local _, okOff, offResult = ns.OffSpec:JudgeOnce(reward)
                            if okOff and ns.Compare.WearableUpgrade(offResult) then
                                local percent = Finder.Shown(offResult)
                                gain = percent and ("%+d%%"):format(percent) or L["empty slot"]
                                gainColor = "offSpec"
                            end
                        end
                    end
                    parts[#parts + 1] = L.Format("Reward: %s.", name)
                elseif Finder then
                    Finder:Request(reward)
                end
            end
            lines[#lines + 1] = { kind = "quest", quest = quest, status = quest.status,
                name = DQ:TitleOf(quest), sub = table.concat(parts, " "), reward = reward,
                gain = gain, gainColor = gainColor,
                way = quest.status ~= "done" and DQ.Place(quest) ~= nil }
        end
    end
    return lines, data.upgrades or 0, data.waiting or 0
end

--- A line's words in small letters for the Find box: a drop's item, slot
--- and boss, a quest's title and what it gives. Made once a line.
function Dungeons.Hay(line, boss)
    if line.hay then return line.hay end
    local parts = { line.name, line.slot, boss, line.sub }
    local words = {}
    for _, part in pairs(parts) do
        if type(part) == "string" and part ~= "" then words[#words + 1] = part end
    end
    line.hay = table.concat(words, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|c[%w_]+:", "")
        :gsub("|r", ""):lower()
    return line.hay
end

--- The lines the Find box lets through: drops and quests whose words hold
--- what was typed, each under its heading. A boss whose name matches
--- keeps all its drops. Notes are left out while something is typed, and
--- Other Mobs heads its own that match. With nothing typed, what is inside
--- Other Mobs is left out unless `open`.
-- @return lines, then how many drops and quests match and how many there
-- are (nil and nil with nothing typed)
function Dungeons.Match(lines, find, open)
    lines = lines or {}
    local out, matched, total = {}, 0, 0
    if type(find) ~= "string" or find == "" then
        for _, line in ipairs(lines) do
            if not line.inside then out[#out + 1] = line end
        end
        return (open or #out == #lines) and lines or out, nil, nil
    end
    local others
    local heading, headingShown, bossHit
    for _, line in ipairs(lines) do
        if line.kind == "others" then
            others = line
        elseif line.kind == "boss" or line.kind == "section" then
            heading, headingShown = line, false
            bossHit = type(line.text) == "string" and line.text:lower():find(find, 1, true) ~= nil
        elseif line.kind == "drop" or line.kind == "quest" then
            total = total + 1
            local boss = line.kind == "drop" and heading and heading.text or nil
            if bossHit or Dungeons.Hay(line, boss):find(find, 1, true) then
                if others and line.inside then
                    out[#out + 1] = others
                    others = nil
                end
                if heading and not headingShown then
                    out[#out + 1] = heading
                    headingShown = true
                end
                out[#out + 1] = line
                matched = matched + 1
            end
        end
    end
    return out, matched, total
end

--- The foot's line: "7 upgrades. 3 quests left."
function Dungeons.FootText(dungeon, upgrades)
    if not dungeon then return "" end
    local ups
    if dungeon.later then
        ups = L["Its gear is for later."]
    elseif upgrades == 0 then
        ups = L["No upgrades."]
    elseif upgrades == 1 then
        ups = L["1 upgrade."]
    else
        ups = L.Format("%d upgrades.", upgrades)
    end
    local left = (dungeon.all or 0) - (dungeon.done or 0)
    if (dungeon.all or 0) == 0 then return ups end
    local quests = left == 0 and L["Every quest done."] or left == 1 and L["1 quest left."]
        or L.Format("%d quests left.", left)
    return ups .. " " .. quests
end

--------------------------------------------------------------------------------
-- Building
--------------------------------------------------------------------------------

local function Glass(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row.restKey = index % 2 == 0 and "glassAlt" or "glass"
    row.background = Theme.Fill(row, row.restKey)
    local under = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    under:SetPoint("BOTTOMLEFT")
    under:SetPoint("BOTTOMRIGHT")
    under:SetHeight(1)
    under:SetColorTexture(Theme.Unpack("border", 0.6))
    local edge = row:CreateTexture(nil, "ARTWORK")
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetWidth(3)
    edge:Hide()
    row.edge = edge
    if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    return row
end

local function Paint(row)
    local picked = rawget(row, "picked") == true
    local over = rawget(row, "over") == true and rawget(row, "plain") ~= true
    row.background:SetColorTexture(Theme.Unpack(rawget(row, "headed") and "header"
        or picked and "glassActive" or over and "glassHover" or row.restKey))
    row.edge:SetShown(picked or over)
    row.edge:SetColorTexture(Theme.Unpack(picked and "accentHi" or "accent"))
end

local function Arrow(parent, size)
    local arrow = parent:CreateTexture(nil, "OVERLAY")
    if ns.Titanforged then arrow:SetTexture(ns.Titanforged.MEDIA .. "SortArrow") end
    arrow:SetSize(size, size)
    return arrow
end

function Dungeons:BuildBar(page)
    local FinderUI = ns.FinderUI
    local view = Widgets.CreatePickBar(page, {
        min = 0, max = 1, value = Dungeons.ShowsRaids() and 1 or 0,
        format = function(value) return value == 1 and L["Raids"] or L["Dungeons"] end,
        onChange = function(value) Dungeons:ShowRaids(value == 1) end,
    })
    self.viewBar = view
    local note = Theme.CreateLabel(page, "small", "muted")
    note:SetWordWrap(true)
    note:SetText(Dungeons.RaidNote())
    self.raidNote = note

    local judge = Theme.CreateLabel(page, "small", "muted")
    judge:SetText(L["Main Spec:"])
    local spec = FinderUI.MainSpecChoice(page, 150)
    spec:SetPoint("LEFT", judge, "RIGHT", 8, 0)
    self.specChoice = spec
    local offLabel = Theme.CreateLabel(page, "small", "muted")
    offLabel:SetText(L["Off Spec:"])
    local off = FinderUI.OffSpecChoice(page, 120)
    off:SetPoint("LEFT", offLabel, "RIGHT", 8, 0)
    self.offChoice = off

    -- "Upgrades Only" as it was left (`dungeonsUpgradesOnly`, never rename it).
    if Dungeons.upgradesOnly == nil then
        Dungeons.upgradesOnly = type(ns.db) == "table" and ns.db.dungeonsUpgradesOnly == true
    end
    local hide = Widgets.CreateCheckbox(page, L["Hide Finished Quests"], function(checked)
        ns.DungeonQuests:SetHideDone(checked)
    end, ns.DungeonQuests.HideDone())
    self.hideBox = hide

    local only = Widgets.CreateCheckbox(page, L["Upgrades Only"], function(checked)
        Dungeons.upgradesOnly = checked == true
        -- Kept between sessions, as Hide Finished Quests is.
        if type(ns.db) == "table" then ns.db.dungeonsUpgradesOnly = checked == true or nil end
        Dungeons.offset = 0
        Dungeons:Draw()
    end, Dungeons.upgradesOnly == true)
    Tip(only, L["Upgrades Only"], L["Shows only the drops that are better than what you wear."])
    self.onlyBox = only

    -- Find: narrows the dungeon picked to the drops and quests that
    -- match, as you type.
    local findLabel = Theme.CreateLabel(page, "small", "muted")
    findLabel:SetText(L["Find:"])
    local box = Widgets.CreateSearchBox(page, L["Item or place"], function(text)
        local find = type(text) == "string" and text:lower():gsub("^%s+", ""):gsub("%s+$", "") or nil
        Dungeons.find = find ~= "" and find or nil
        Dungeons.offset = 0
        if Dungeons.page and Dungeons.allLines then Dungeons:PaintLines(true) end
    end)
    box:SetWidth(FIND_WIDTH)
    box:SetPoint("LEFT", findLabel, "RIGHT", 8, 0)
    self.findBox = box

    self.rule = Theme.CreateDivider(page, "border")
    -- Each piece of the bar, with the labels that lead it, laid out by
    -- PlaceBar so nothing sits on top of another in any language.
    self.barGroups = {
        { item = view },
        { lead = judge, text = L["Main Spec:"], item = spec },
        { lead = offLabel, text = L["Off Spec:"], item = off },
        { lead = findLabel, text = L["Find:"], item = box },
        { item = only },
        { item = hide, right = true },
    }
    return self:PlaceBar()
end

local function Width(frame, fallback)
    local ok, width = pcall(frame.GetWidth, frame)
    if ok and type(width) == "number" and width > 0 then return width end
    return fallback
end

--- Lays the bar out left to right, the next piece on a new row when it
--- would not fit, Hide Finished Quests at the right of its row. Returns
--- how far down the lists start.
function Dungeons:PlaceBar()
    local page, groups = self.page, self.barGroups
    if not (page and groups) then return BAR_ROW + 24 end
    local room = Width(page, WIDTH) - PAD * 2
    local x, row = 0, 0
    for _, group in ipairs(groups) do
        local lead = group.lead and (Theme.TextWidth("small", group.text) + 8) or 0
        local width = lead + Width(group.item, 120)
        -- A box's words can measure short before the font loads.
        local label = rawget(group.item, "label")
        local ok, words = pcall(function() return label:GetText() end)
        if ok and type(words) == "string" then
            width = math.max(width, Theme.TextWidth("small", words) + 24)
        end
        if x > 0 and x + width > room then x, row = 0, row + 1 end
        local left = x
        if group.right then left = math.max(x, room - width) end
        local y = -14 - row * BAR_ROW
        local first = group.lead or group.item
        first:ClearAllPoints()
        first:SetPoint("TOPLEFT", page, "TOPLEFT", PAD + left, group.lead and y or y + 2)
        if group.lead then
            group.item:ClearAllPoints()
            group.item:SetPoint("LEFT", group.lead, "RIGHT", 8, 0)
        end
        group.left, group.row, group.width = left, row, width
        x = left + width + 16
    end
    local below = 44 + row * BAR_ROW
    -- On Raids, a line under the bar says what sets them apart.
    local note = self.raidNote
    if note then
        note:ClearAllPoints()
        if Dungeons.ShowsRaids() then
            note:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, -(below - 6))
            note:SetWidth(room)
            note:Show()
            below = below + NOTE_ROW
        else
            note:Hide()
        end
    end
    self.rule:ClearAllPoints()
    self.rule:SetPoint("TOPLEFT", PAD, -below)
    self.rule:SetPoint("TOPRIGHT", -PAD, -below)
    self.barRows = row + 1
    return below + 8
end

function Dungeons:SyncSpec()
    local FinderUI = ns.FinderUI
    if not (self.specChoice and FinderUI) then return end
    FinderUI.SyncSpecChoices(self.specChoice, self.offChoice)
end

local function Heads(parent, heads, onClick)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetPoint("TOPLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", 0, 0)
    bar:SetHeight(HEAD)
    Theme.Fill(bar, "header")
    local made = {}
    for _, head in ipairs(heads) do
        local button = CreateFrame("Button", nil, bar)
        button:SetHeight(HEAD)
        if head.left then
            button:SetPoint("LEFT", head.left, 0)
            button:SetWidth(head.width or 160)
        else
            button:SetPoint("RIGHT", -head.right, 0)
            button:SetWidth(head.width)
        end
        local label = Theme.CreateLabel(button, "tiny", "heading", head.justify)
        local arrow = Arrow(button, 8)
        if head.justify == "RIGHT" then
            label:SetPoint("RIGHT", 0, 0)
            arrow:SetPoint("RIGHT", label, "LEFT", -4, 0)
        else
            label:SetPoint("LEFT", 0, 0)
            arrow:SetPoint("LEFT", label, "RIGHT", 4, 0)
        end
        label:SetText(head.text)
        arrow:Hide()
        button.label, button.arrow, button.key = label, arrow, head.key
        if onClick then
            button:SetScript("OnClick", function(self) onClick(self.key) end)
            button:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:AddLine(L["Click a heading to sort. Click it again to flip the order, and a third time for best first."], 1, 1, 1, true)
                GameTooltip:Show()
            end)
            button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        made[#made + 1] = button
    end
    return bar, made
end

function Dungeons:BuildLeft(body, width)
    local left = Theme.CreatePanel(body, "well", "border")
    left:SetPoint("TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", 0, FOOT)
    left:SetWidth(width)
    self.left = left
    local questsRight = 8
    local upgradesRight = questsRight + QUESTS_WIDTH + GAP
    local levelsRight = upgradesRight + UPGRADES_WIDTH + GAP
    self.leftColumns = { quests = questsRight, upgrades = upgradesRight, levels = levelsRight,
        name = width - levelsRight - LEVELS_WIDTH - GAP - 12 }
    local _, heads = Heads(left, {
        { key = "name", text = Dungeons.ShowsRaids() and L["Raid"] or L["Dungeon"], left = 12,
            width = self.leftColumns.name },
        { key = "levels", text = L["Levels"], right = levelsRight, width = LEVELS_WIDTH },
        { key = "upgrades", text = L["Upgrades"], right = upgradesRight, width = UPGRADES_WIDTH, justify = "RIGHT" },
        { key = "quests", text = L["Quests"], right = questsRight, width = QUESTS_WIDTH, justify = "RIGHT" },
    }, function(key) Dungeons:SortBy(key) end)
    self.leftHeads = heads

    local list = CreateFrame("Frame", nil, left)
    list:SetPoint("TOPLEFT", 1, -HEAD)
    list:SetPoint("BOTTOMRIGHT", -1, 1)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta) Dungeons:ScrollDungeons(-delta * WHEEL) end)
    self.dungeonList = list
    self.dungeonRows = {}
    local columns = self.leftColumns
    for index = 1, MOST_DUNGEONS do
        local row = Glass(list, index)
        row.name = Theme.CreateLabel(row, "normal", "text")
        row.name:SetPoint("TOPLEFT", 11, -6)
        row.name:SetWidth(columns.name)
        row.name:SetWordWrap(true)
        row.levels = Theme.CreateLabel(row, "small", "muted")
        row.levels:SetPoint("TOPRIGHT", -columns.levels, -7)
        row.levels:SetWidth(LEVELS_WIDTH)
        row.upgrades = Theme.CreateLabel(row, "normal", "good", "RIGHT")
        row.upgrades:SetPoint("TOPRIGHT", -columns.upgrades, -6)
        row.upgrades:SetWidth(UPGRADES_WIDTH)
        row.quests = Theme.CreateLabel(row, "small", "muted", "RIGHT")
        row.quests:SetPoint("TOPRIGHT", -columns.quests, -7)
        row.quests:SetWidth(QUESTS_WIDTH)
        row:SetScript("OnEnter", function(self)
            self.over = true
            Paint(self)
        end)
        row:SetScript("OnLeave", function(self)
            self.over = false
            Paint(self)
        end)
        row:SetScript("OnClick", function(self)
            local dungeon = rawget(self, "dungeon")
            if dungeon then Dungeons:Pick(dungeon.key) end
        end)
        row:Hide()
        self.dungeonRows[index] = row
    end
end

function Dungeons:BuildRight(body, left)
    local right = Theme.CreatePanel(body, "well", "border")
    right:SetPoint("TOPLEFT", left + 8, 0)
    right:SetPoint("BOTTOMRIGHT", 0, FOOT)
    self.right = right
    local width = WIDTH - PAD * 2 - left - 8
    self.rightWidth = width

    -- The dungeon picked: its name, where its door is, and the way there.
    local top = CreateFrame("Frame", nil, right)
    top:SetPoint("TOPLEFT", 1, -1)
    top:SetPoint("TOPRIGHT", -1, -1)
    top:SetHeight(44)
    Theme.Fill(top, "panel")
    local way = Widgets.CreateButton(top, L["Take Me There"], function()
        local dungeon = Dungeons:Picked()
        if not dungeon then return end
        ns.DungeonLoot:ShowTheWay(dungeon)
        ns.DungeonLoot:Follow(dungeon)
    end, { width = math.max(80, Theme.TextWidth("small", L["Take Me There"]) + 24), height = 22 })
    way:SetPoint("RIGHT", -10, 0)
    way:HookScript("OnEnter", function(self)
        local dungeon = Dungeons:Picked()
        local zone = dungeon and dungeon.door and ns.Finder.ShownZone(dungeon.door)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Take Me There"], Theme.Unpack("accent"))
        GameTooltip:AddLine(zone and zone ~= "" and L.Format("Points the arrow at the door in %s.", zone)
            or L["Points the arrow at the dungeon's door and marks it on your map."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    way:HookScript("OnLeave", function() GameTooltip:Hide() end)
    self.wayButton = way
    local name = Theme.CreateLabel(top, "large", "accentHi")
    name:SetPoint("LEFT", 12, 0)
    self.dungeonName = name

    local gainRight = 10
    local dropsRight = gainRight + GAIN_WIDTH + GAP
    local slotRight = dropsRight + DROPS_WIDTH + GAP
    self.rightColumns = { gain = gainRight, drops = dropsRight, slot = slotRight,
        name = width - slotRight - SLOT_WIDTH - GAP - (ICON + 18) }
    local heads = Heads(right, {
        { key = "item", text = L["Item"], left = ICON + 18, width = 120 },
        { key = "slot", text = L["Slot"], right = slotRight, width = SLOT_WIDTH },
        { key = "drops", text = L["Drops"], right = dropsRight, width = DROPS_WIDTH, justify = "RIGHT" },
        { key = "gain", text = L["Gain"], right = gainRight, width = GAIN_WIDTH, justify = "RIGHT" },
    })
    heads:ClearAllPoints()
    heads:SetPoint("TOPLEFT", 1, -45)
    heads:SetPoint("TOPRIGHT", -1, -45)

    local list = CreateFrame("Frame", nil, right)
    list:SetPoint("TOPLEFT", 1, -45 - HEAD)
    list:SetPoint("BOTTOMRIGHT", -1, 1)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta) Dungeons:Scroll(-delta * WHEEL) end)
    self.list = list
    self.rows = {}
    local columns = self.rightColumns
    local wayWidth = math.max(80, Theme.TextWidth("small", L["Take Me There"]) + 24)
    self.wayWidth = wayWidth
    for index = 1, MOST_LINES do
        local row = Glass(list, index)
        row.icon = Theme.CreateItemIcon(row, ICON)
        row.icon:SetPoint("TOPLEFT", 8, -3)
        row.mark = row:CreateTexture(nil, "ARTWORK")
        row.mark:SetSize(14, 14)
        row.mark:SetPoint("TOPLEFT", 11, -6)
        row.mark:SetTexture(DONE_ICON)
        -- A quest still to do: a small dim square where the tick will go.
        row.ring = row:CreateTexture(nil, "ARTWORK")
        row.ring:SetSize(6, 6)
        row.ring:SetPoint("TOPLEFT", 15, -10)
        row.ring:SetColorTexture(Theme.Unpack("dim"))
        row.name = Theme.CreateLabel(row, "normal", "text")
        row.name:SetPoint("TOPLEFT", ICON + 18, -6)
        row.name:SetWordWrap(true)
        row.sub = Theme.CreateLabel(row, "small", "muted")
        row.sub:SetWordWrap(true)
        row.slot = Theme.CreateLabel(row, "small", "muted")
        row.slot:SetPoint("TOPRIGHT", -columns.slot, -7)
        row.slot:SetWidth(SLOT_WIDTH)
        row.slot:SetWordWrap(true)
        row.drops = Theme.CreateLabel(row, "small", "muted", "RIGHT")
        row.drops:SetPoint("TOPRIGHT", -columns.drops, -7)
        row.drops:SetWidth(DROPS_WIDTH)
        row.gain = Theme.CreateLabel(row, "normal", "good", "RIGHT")
        row.gain:SetPoint("TOPRIGHT", -columns.gain, -6)
        row.gain:SetWidth(GAIN_WIDTH)
        row.gain:SetWordWrap(true)
        row.way = Widgets.CreateButton(row, L["Take Me There"], function()
            local line = rawget(row, "line")
            local quest = line and line.quest
            if not quest then return end
            ns.DungeonQuests:ShowTheWay(quest)
            ns.DungeonQuests:Follow(quest)
        end, { width = wayWidth, height = 20 })
        row.way:SetPoint("TOPRIGHT", -8, -4)
        row:SetScript("OnEnter", function(self)
            self.over = true
            Paint(self)
            local line = rawget(self, "line")
            if not line then return end
            if line.kind == "drop" then
                Widgets.ItemTooltip(self, line.itemID, line.link, "ANCHOR_RIGHT")
            elseif line.kind == "quest" then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(line.name or "", Theme.Unpack("accent"))
                if line.sub and line.sub ~= "" then GameTooltip:AddLine(line.sub, 1, 1, 1, true) end
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function(self)
            self.over = false
            Paint(self)
            GameTooltip:Hide()
        end)
        row:SetScript("OnClick", function(self) Dungeons:ClickLine(rawget(self, "line")) end)
        row:Hide()
        self.rows[index] = row
    end
end

function Dungeons:Build(area)
    if self.page then return self.page end
    if not (area and ns.DungeonLoot and ns.DungeonQuests and ns.FinderUI) then return nil end

    local page = CreateFrame("Frame", nil, area)
    page:SetAllPoints(area)
    Theme.Fill(page, "window")
    page:Hide()
    self.page = page

    local top = self:BuildBar(page)
    local body = CreateFrame("Frame", nil, page)
    body:SetPoint("TOPLEFT", PAD, -top)
    body:SetPoint("BOTTOMRIGHT", -PAD, 12)
    self.body, self.bodyTop = body, top
    -- A narrower window or longer words: the bar wraps, and the lists
    -- move down under it.
    page:SetScript("OnSizeChanged", function() Dungeons:Relayout() end)
    local left = math.floor((WIDTH - PAD * 2) * LEFT_SHARE)
    self:BuildLeft(body, left)
    self:BuildRight(body, left)

    local foot = Theme.CreateLabel(body, "small", "muted")
    foot:SetPoint("BOTTOMLEFT", 2, 3)
    self.foot = foot
    return page
end

--- Lay the bar out again and move the lists under it, when the window's
--- size or the list shown changed. Says whether they moved.
function Dungeons:Relayout()
    local page, body = self.page, self.body
    if not (page and body) then return false end
    local now = self:PlaceBar()
    if now == self.bodyTop then return false end
    self.bodyTop = now
    body:ClearAllPoints()
    body:SetPoint("TOPLEFT", PAD, -now)
    body:SetPoint("BOTTOMRIGHT", -PAD, 12)
    if page:IsShown() then self:Draw() end
    return true
end

--- The line on Raids.
function Dungeons.RaidNote()
    return L["Raids need a big group."]
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

local function Room(self, taken)
    local ok, height = pcall(self.page.GetHeight, self.page)
    if not (ok and type(height) == "number" and height > 200) then height = 620 end
    return height - self.bodyTop - 12 - FOOT - taken
end

function Dungeons:Picked()
    local key = ns.db and ns.db.dungeonLootPick
    for _, dungeon in ipairs(self.dungeons or {}) do
        if dungeon.key == key then return dungeon end
    end
    return nil
end

function Dungeons:PaintHeads()
    local key, flip = self.sortKey, self.sortFlip == true
    for _, head in ipairs(self.leftHeads) do
        if head.key == "name" then head.label:SetText(Dungeons.ShowsRaids() and L["Raid"] or L["Dungeon"]) end
        local sorted = head.key == key
        head.label:SetTextColor(Theme.Unpack(sorted and "text" or "heading"))
        head.arrow:SetShown(sorted)
        if sorted then
            -- Upgrades and quests start with the most; the rest at the top.
            local down = (key == "upgrades" or key == "quests") ~= flip
            pcall(head.arrow.SetTexCoord, head.arrow, 0, 1, down and 0 or 1, down and 1 or 0)
        end
    end
end

function Dungeons:PaintDungeons()
    local list = Dungeons.Sorted(self.dungeons or {}, self.sortKey, self.sortFlip)
    self.sorted = list
    local picked = self:Picked()
    local room = Room(self, HEAD + 2)
    local offset = math.max(0, math.min(self.dungeonOffset or 0, math.max(0, #list - 1)))
    self.dungeonOffset = offset
    local y, shown = 0, 0
    for index, row in ipairs(self.dungeonRows) do
        local dungeon = list[index + offset]
        row:Hide()
        row.dungeon = nil
        if dungeon and shown == index - 1 then
            row.name:SetText(dungeon.name)
            row.levels:SetText(Dungeons.Levels(dungeon))
            if dungeon.later then
                row.upgrades:SetText(L["Later"])
                row.upgrades:SetTextColor(Theme.Unpack("dim"))
            elseif dungeon.upgrades > 0 then
                row.upgrades:SetText(tostring(dungeon.upgrades))
                row.upgrades:SetTextColor(Theme.Unpack("good"))
            else
                row.upgrades:SetText(L["None"])
                row.upgrades:SetTextColor(Theme.Unpack("dim"))
            end
            row.quests:SetText(dungeon.all > 0 and L.Format("%d of %d", dungeon.done, dungeon.all) or "")
            local on = picked ~= nil and picked.key == dungeon.key
            row.name:SetTextColor(Theme.Unpack(on and "accentHi" or dungeon.later and "dim" or "text"))
            local height = math.max(ROW, 6 + TextHeight(row.name, "normal", self.leftColumns.name) + 6)
            if index == 1 or y + height <= room then
                row.dungeon = dungeon
                row.picked = on
                row.restKey = index % 2 == 0 and "glassAlt" or "glass"
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -y)
                row:SetPoint("TOPRIGHT", 0, -y)
                row:SetHeight(height)
                Paint(row)
                row:Show()
                y = y + height
                shown = index
            end
        end
    end
    self.dungeonsShown = shown
    self:PaintHeads()
end

--- Lay one line into a row and say how tall it stands.
function Dungeons:PaintLine(row, line, index)
    local columns = self.rightColumns
    row.line = line
    row.headed = line.kind == "boss" or line.kind == "section"
    row.plain = line.kind ~= "drop" and line.kind ~= "quest" and line.kind ~= "others"
    row.picked = false
    row.restKey = index % 2 == 0 and "glassAlt" or "glass"
    local drop, quest = line.kind == "drop", line.kind == "quest"
    row.icon:SetShown(drop)
    row.mark:SetShown(quest and line.status == "done")
    row.ring:SetShown(quest and line.status ~= "done")
    row.slot:SetText(drop and line.slot or "")
    row.drops:SetText(drop and line.chance or "")
    row.gain:SetText("")
    row.sub:SetText("")
    row.way:SetShown(quest and line.way == true)
    row.name:ClearAllPoints()
    local fold = rawget(row, "fold")
    if fold then fold:Hide() end
    -- What is under Other Mobs steps in, so its mobs never read as bosses.
    local inset = line.inside and INSIDE or 0
    row.icon:SetPoint("TOPLEFT", 8 + inset, -3)
    if line.kind == "others" then
        local up = line.upgrades or 0
        local count = up == 1 and L["1 upgrade"] or up > 1 and L.Format("%d upgrades", up)
            or line.drops == 1 and L["1 drop"] or L.Format("%d drops", line.drops or 0)
        row.icon:SetShown(false)
        row.name:SetFont(Theme.FONT, Theme.sizes.normal, "")
        row.name:SetPoint("TOPLEFT", ICON + 18, -6)
        row.name:SetWidth(columns.name)
        row.name:SetTextColor(Theme.Unpack("accent"))
        row.name:SetText(line.text)
        row.gain:ClearAllPoints()
        row.gain:SetPoint("TOPRIGHT", -columns.gain, -6)
        row.gain:SetText(count)
        row.gain:SetTextColor(Theme.Unpack(up > 0 and "good" or "muted"))
        if not fold then
            fold = ns.HouseKit and ns.HouseKit.FoldMark(row)
            row.fold = fold
            if fold then fold:SetPoint("CENTER", row, "LEFT", 20, 0) end
        end
        if fold then
            local finding = type(self.find) == "string" and self.find ~= ""
            fold:SetFolded(not (self.othersOpen or finding))
            fold:Show()
        end
        return ROW
    end
    if line.kind == "section" then
        -- "Quests Inside": a section name, Title Case one size up.
        row.name:SetPoint("TOPLEFT", 12, -5)
        row.name:SetWidth(self.rightWidth - 24)
        row.name:SetFont(Theme.FONT, Theme.sizes.small, "")
        row.name:SetTextColor(Theme.Unpack("accent"))
        row.name:SetText(line.text)
        return math.max(HEAD, 5 + TextHeight(row.name, "small", self.rightWidth - 24) + 5)
    end
    if line.kind == "boss" then
        row.name:SetPoint("TOPLEFT", 12 + inset, -5)
        row.name:SetWidth(self.rightWidth - 24 - inset)
        row.name:SetFont(Theme.FONT, Theme.sizes.tiny, "")
        row.name:SetTextColor(Theme.Unpack("accent"))
        row.name:SetText(line.text)
        return HEAD
    end
    row.name:SetFont(Theme.FONT, Theme.sizes.normal, "")
    if line.kind == "note" then
        row.name:SetPoint("TOPLEFT", 12, -6)
        row.name:SetWidth(self.rightWidth - 24)
        row.name:SetTextColor(Theme.Unpack("muted"))
        row.name:SetText(line.text)
        return math.max(ROW, 6 + TextHeight(row.name, "normal", self.rightWidth - 24) + 6)
    end
    row.name:SetPoint("TOPLEFT", ICON + 18 + inset, -6)
    if drop then
        Theme.SetItemIcon(row.icon, line.link)
        row.name:SetWidth(columns.name - inset)
        local r, g, b = Theme.QualityColor(line.link)
        if r then row.name:SetTextColor(r, g, b) else row.name:SetTextColor(Theme.Unpack("text")) end
        row.name:SetText(line.name ~= "" and line.name or ns.Items.ShowLink(line.link) or "?")
        row.gain:SetPoint("TOPRIGHT", -columns.gain, -6)
        row.gain:SetText(line.gain)
        row.gain:SetTextColor(Theme.Unpack(line.gainColor or "good"))
        return math.max(ROW, 6 + math.max(TextHeight(row.name, "normal", columns.name - inset),
            TextHeight(row.gain, "normal", GAIN_WIDTH), TextHeight(row.slot, "small", SLOT_WIDTH)) + 6)
    end
    -- A quest: one line, its name and the reward's gain in the GAIN
    -- column. Its level, where it starts and its reward are on the hover.
    local done = line.status == "done"
    local room = self.rightWidth - (ICON + 18) - 16 - (line.way and self.wayWidth + 8 or 0) - GAIN_WIDTH
    row.name:SetWidth(room)
    row.name:SetTextColor(Theme.Unpack(done and "muted" or "text"))
    row.name:SetText(line.name)
    row.gain:ClearAllPoints()
    if line.way then
        row.gain:SetPoint("TOPRIGHT", row.way, "TOPLEFT", -8, -2)
    else
        row.gain:SetPoint("TOPRIGHT", -columns.gain, -6)
    end
    if done or not line.gain then
        row.gain:SetText(done and L["Done"] or line.status == "log" and L["In Log"] or "")
        row.gain:SetTextColor(Theme.Unpack(done and "muted" or "accentHi"))
    else
        row.gain:SetText(line.gain)
        row.gain:SetTextColor(Theme.Unpack(line.gainColor or "good"))
    end
    row.sub:SetText("")
    return math.max(ROW, 6 + TextHeight(row.name, "normal", room) + 6)
end

--- Draw the right side. With `keep` (the wheel) the lines read last are
--- laid out again from a new place and nothing is read.
function Dungeons:PaintLines(keep)
    local dungeon = self:Picked()
    local all, upgrades, waiting = self.allLines, self.lineUpgrades, self.waiting
    if not (keep and all) then
        all, upgrades, waiting = self:Lines(dungeon)
        self.allLines, self.lineUpgrades, self.waiting = all, upgrades, waiting
    end
    -- The Find box: only the drops and quests that match (no judging).
    local lines, matched, total = Dungeons.Match(all, self.find, self.othersOpen == true)
    self.lines = lines
    -- The dungeon looked at shows what its own list counts.
    if dungeon and not dungeon.later and waiting == 0 then
        dungeon.upgrades = upgrades
    end
    self.dungeonName:SetText(dungeon and dungeon.name or "")
    local door = dungeon and ns.DungeonLoot.Door(dungeon)
    self.wayButton:SetShown(door ~= nil)

    local room = Room(self, 46 + HEAD + 2)
    local offset = math.max(0, math.min(self.offset or 0, math.max(0, #lines - 1)))
    self.offset = offset
    local y, shown = 0, 0
    for index, row in ipairs(self.rows) do
        local line = lines[index + offset]
        row:Hide()
        if line and shown == index - 1 then
            local height = self:PaintLine(row, line, index)
            if index == 1 or y + height <= room then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -y)
                row:SetPoint("TOPRIGHT", 0, -y)
                row:SetHeight(height)
                Paint(row)
                row:Show()
                y = y + height
                shown = index
            else
                row.line = nil
            end
        else
            row.line = nil
        end
    end
    self.linesShown = shown
    local foot = Dungeons.FootText(dungeon, dungeon and dungeon.upgrades or 0)
    if matched then foot = foot .. " " .. L.Format("%d of %d shown", matched, total) .. "." end
    self.foot:SetText(foot)
end

--- Draw from what was read: a box, a pick or a heading changed, no gear.
function Dungeons:Draw()
    if not self.page then return end
    if self.onlyBox.SetChecked then self.onlyBox:SetChecked(self.upgradesOnly == true) end
    if self.hideBox.SetChecked then self.hideBox:SetChecked(ns.DungeonQuests.HideDone()) end
    self:PaintLines()
    self:PaintDungeons()
end

--- Read the dungeons with a scan's counts and draw them.
function Dungeons:Present(found)
    local ok, list, level = pcall(self.Read, self, found)
    self.allDungeons, self.level = ok and list or {}, ok and level or 0
    if not ok and ns.Debug then ns.Debug("dungeons:", tostring(list)) end
    self:FillView()
    self.read = true
    self:SyncSpec()
    self:Draw()
end

--- The list on show, from what was read: the dungeons or the raids. When
--- the one picked is on the other list, the first one at or past the
--- character's level is picked, else the first.
function Dungeons:FillView()
    self.dungeons = Dungeons.OfView(self.allDungeons, Dungeons.ShowsRaids())
    if self:Picked() or not self.dungeons[1] then return end
    local pick
    for _, dungeon in ipairs(self.dungeons) do
        if (dungeon.high or 0) >= (self.level or 0) then
            pick = dungeon
            break
        end
    end
    pick = pick or self.dungeons[1]
    if ns.db then ns.db.dungeonLootPick = pick.key end
end

--------------------------------------------------------------------------------
-- Clicks
--------------------------------------------------------------------------------

--- Dungeons or Raids. Kept for next time.
function Dungeons:ShowRaids(on)
    on = on == true
    if type(ns.db) == "table" then ns.db.dungeonsShowRaids = on or nil end
    if self.viewBar and self.viewBar.SetValue then self.viewBar:SetValue(on and 1 or 0, true) end
    self.dungeonOffset, self.offset = 0, 0
    self:FillView()
    if not self:Relayout() then self:Draw() end
end

function Dungeons:Pick(key)
    if ns.db then ns.db.dungeonLootPick = key end
    self.offset = 0
    self:Draw()
end

--- A heading: sort by it, flip on a second click, back to the levels on a
--- third.
function Dungeons:SortBy(key)
    if self.sortKey ~= key then
        self.sortKey, self.sortFlip = key, false
    elseif not self.sortFlip then
        self.sortFlip = true
    else
        self.sortKey, self.sortFlip = nil, false
    end
    self.dungeonOffset = 0
    self:PaintDungeons()
end

function Dungeons:ScrollDungeons(steps)
    local total = self.sorted and #self.sorted or 0
    local before = self.dungeonOffset or 0
    self.dungeonOffset = math.max(0, math.min(before + steps, math.max(0, total - 1)))
    if self.dungeonOffset ~= before then self:PaintDungeons() end
end

function Dungeons:Scroll(steps)
    local total = self.lines and #self.lines or 0
    local before = self.offset or 0
    self.offset = math.max(0, math.min(before + steps, math.max(0, total - 1)))
    if self.offset ~= before then self:PaintLines(true) end
end

--- A click on a drop: the game's own Shift and Ctrl clicks first, else
--- the menu the upgrade lists give it (make it the quest, track it). A
--- drop the finder holds no line for has nothing to offer.
function Dungeons:ClickLine(line)
    if line and line.kind == "others" then
        self.othersOpen = not self.othersOpen
        return self:PaintLines(true)
    end
    if not line or line.kind ~= "drop" then return end
    if Widgets.ItemClick(line.itemID, line.link) then return end
    local pick = Dungeons.PickFor(line.itemID)
    local FinderUI = ns.FinderUI
    if not (pick and ns.RowMenu and FinderUI and FinderUI.PickMenu) then return end
    local lines = FinderUI.PickMenu(pick)
    if #lines == 0 then return end
    GameTooltip:Hide()
    local title = line.name ~= "" and line.name or nil
    return ns.RowMenu:Open(lines, { title = title })
end

--------------------------------------------------------------------------------
-- Looking
--------------------------------------------------------------------------------

function Dungeons:IsShown()
    local page = self.page
    if not Shown(page) then return false end
    local ok, visible = pcall(page.IsVisible, page)
    if ok and type(visible) == "boolean" then return visible end
    return true
end

--- Take the finder's scan when it is up to date, else ask for the shared
--- one (it rests in a fight) and draw what there is meanwhile.
function Dungeons:Refresh()
    if not self:IsShown() then return nil end
    local Finder = ns.Finder
    local found = Finder:Fresh()
    if found then
        self:Present(found)
        return true
    end
    self:Present(Finder.latest)
    Finder:ScanInBackground(function(scan)
        if not Dungeons:IsShown() then return end
        Dungeons:Present(scan)
        if Finder.stale and not Finder.background then Dungeons:RefreshSoon() end
    end)
    return false
end

--- Once for a burst of events, and only while the page shows.
function Dungeons:RefreshSoon()
    if not self:IsShown() or self.pending then return end
    local after = C_Timer and C_Timer.After
    if type(after) ~= "function" then return self:Refresh() end
    self.pending = true
    after(0.5, function()
        Dungeons.pending = false
        Dungeons:Refresh()
    end)
end

--- Items the client sent, a quest's name, a tracked mark: draw again, with
--- nothing read anew but the dungeon picked.
function Dungeons:RedrawSoon()
    if not self:IsShown() or self.redraw or not self.read then return end
    local after = C_Timer and C_Timer.After
    if type(after) ~= "function" then return self:Draw() end
    self.redraw = true
    after(0.3, function()
        Dungeons.redraw = false
        if Dungeons:IsShown() then Dungeons:Draw() end
    end)
end

--- Quests done, taken or hidden changed (Logic/DungeonQuests.lua).
function Dungeons:OnDungeonQuestsChanged()
    if not self:IsShown() then return end
    self:Present(ns.Finder.latest)
end

function Dungeons:OnTrackingChanged() self:RedrawSoon() end
function Dungeons:OnUpgradeQuestChanged() self:RedrawSoon() end

function Dungeons:Show()
    if not self.page then return end
    self.page:Show()
    self:Refresh()
end

function Dungeons:Hide()
    if self.page then self.page:Hide() end
end

--- Open the Equipment window on this tab.
function Dungeons:Open()
    if ns.GearWindow then ns.GearWindow:Open(Dungeons.KEY) end
end

function Dungeons:OnEnable()
    for _, event in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "QUEST_TURNED_IN" }) do
        ns.RegisterEvent(self, event, function() Dungeons:RefreshSoon() end)
    end
    ns.RegisterEvent(self, "GET_ITEM_INFO_RECEIVED", function() Dungeons:RedrawSoon() end)
end

if ns.GearWindow then ns.GearWindow:AddPage(Dungeons.KEY, Dungeons) end
