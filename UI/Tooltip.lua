-- Blackthornes Equipment -- UI/Tooltip.lua
-- One line on a piece of gear's tooltip: an upgrade or not, for the spec the
-- character is judged as, and by how much. Under it, for a weapon the class
-- can learn but the character has not, where its weapon master is.
--
-- Hooked the way Tradeskills' UI/ItemTooltip.lua is. Its measurement on
-- Forever (docs/FOREVER_API_FINDINGS.md there) is that retail's
-- TooltipDataProcessor is what fires; the older OnTooltipSetItem script is
-- installed too, in case, and a guard stops the line going on twice.
--
-- Blizzard's tooltips are appended to, never replaced, and only the game's
-- main tooltip and the one a chat link opens are touched. The comparison
-- tooltips beside them show what is worn, which needs no verdict.

local _, ns = ...
local L = ns.L

local Tooltip = ns.NewModule("Tooltip")

local Compare = ns.Compare
local Items = ns.Items
local WeaponSkills = ns.WeaponSkills

local TOOLTIP_NAMES = { "GameTooltip", "ItemRefTooltip" }

-- Each line's key for Off, Shift or Always (UI/TooltipShift.lua): the
-- verdict and the weapon master under it ("upgrade", tooltipLine), a random
-- roll's name ("suffix", suffixLine), an alt's upgrade ("alt",
-- altTooltipLine), the best enchant ("enchant", enchantTooltip), and why
-- it is better or worse ("why", whyTooltip, Compare:WhyLine). A line
-- carries its key as `line.key`; the Shift answer is asked as the lines go
-- on the tooltip, never kept with them.
--
-- The boss that drops an item is no longer on its tooltip (the owner,
-- 2026-11-29); the Equipment window still shows it. `dropsTooltip` stays in
-- old saves, read by nothing.
--
-- Better or worse goes at the very bottom of the tooltip (the owner,
-- 2026-11-29): the verdict, the spec and backup set lines, Why It's
-- Better and the weapon master under the verdict carry `bottom = true`, and a post-call hooked after every addon
-- has loaded puts them on last, below other addons' lines
-- (Tooltip:WriteBottom).
if ns.TooltipShift then
    ns.TooltipShift.KEYS = { "upgrade", "suffix", "alt", "enchant", "why" }
end

local function Get(object, key) return object[key] end

local function Field(object, key)
    if type(object) ~= "table" then return nil end
    local ok, value = pcall(Get, object, key)
    if ok then return value end
    return nil
end

function Tooltip:IsEnabled()
    return not (ns.db and ns.db.tooltipLine == false)
end

--- Is this one of the tooltips the line belongs on?
function Tooltip:Wanted(tooltip)
    for _, name in ipairs(TOOLTIP_NAMES) do
        if _G[name] ~= nil and _G[name] == tooltip then return true end
    end
    return false
end

--- The link of the item a tooltip shows, however this client offers it.
function Tooltip:LinkFor(tooltip, data)
    local fromData = Items.PlainLink(Field(data, "hyperlink"))
    if fromData then return fromData end

    local displayed = Field(_G.TooltipUtil, "GetDisplayedItem")
    if type(displayed) == "function" then
        local ok, _, link = pcall(displayed, tooltip)
        link = ok and Items.PlainLink(link)
        if link then return link end
    end

    local getItem = Field(tooltip, "GetItem")
    if type(getItem) == "function" then
        local ok, _, link = pcall(getItem, tooltip)
        link = ok and Items.PlainLink(link)
        if link then return link end
    end

    -- Last, the bare id: good enough for the item's base stats.
    local id = Field(data, "id")
    if type(id) == "number" then
        local ok, text = pcall(function() if id > 0 then return "item:" .. id end end)
        if ok and text then return text end
    end
    return nil
end

--- Is the tooltip showing an item from one of the game's bag buttons? Only
--- a button that says its bag (retail) or is named as a bag slot (classic)
--- counts; the character sheet's buttons never do.
function Tooltip:FromBag(tooltip)
    local getOwner = Field(tooltip, "GetOwner")
    if type(getOwner) ~= "function" then return false end
    local ok, owner = pcall(getOwner, tooltip)
    if not ok or type(owner) ~= "table" then return false end

    local getBag = Field(owner, "GetBagID")
    if type(getBag) == "function" then
        local okBag, bag = pcall(getBag, owner)
        if okBag and type(bag) == "number" then return true end
    end
    local getName = Field(owner, "GetName")
    if type(getName) == "function" then
        local okName, name = pcall(getName, owner)
        if okName and type(name) == "string" then
            local okMatch, found = pcall(string.find, name, "^ContainerFrame%d+Item%d+$")
            return okMatch and found ~= nil
        end
    end
    return false
end

--- The bag and slot of the bag button the tooltip belongs to, or nil.
function Tooltip:BagSlot(tooltip)
    local getOwner = Field(tooltip, "GetOwner")
    if type(getOwner) ~= "function" then return nil end
    local ok, owner = pcall(getOwner, tooltip)
    if not ok or type(owner) ~= "table" then return nil end
    local getBag, getID = Field(owner, "GetBagID"), Field(owner, "GetID")
    if type(getBag) ~= "function" or type(getID) ~= "function" then return nil end
    local okBag, bag = pcall(getBag, owner)
    local okSlot, slot = pcall(getID, owner)
    if okBag and okSlot and type(bag) == "number" and type(slot) == "number" then return bag, slot end
    return nil
end

-- Which tooltip already carries the line, for which item and at what length.
-- Cleared when the tooltip is, so the next showing gets it again.
local decorated = setmetatable({}, { __mode = "k" })

function Tooltip.Forget(tooltip)
    decorated[tooltip] = nil
end

local function LineCount(tooltip)
    local numLines = Field(tooltip, "NumLines")
    if type(numLines) ~= "function" then return nil end
    local ok, count = pcall(numLines, tooltip)
    if ok and type(count) == "number" then return count end
    return nil
end

--- The extra lines: a random roll's name
--- and stats, which Forever's own tooltip leaves off ("of the Monkey: +5
--- Agility, +5 Stamina"), and who on the account can make a crafted piece.
function Tooltip:MoreLines(link)
    local lines = {}
    if not (ns.db and ns.db.suffixLine == false) and ns.Rolls and ns.Rolls.RollOf(link) then
        local name, stats = ns.Rolls:Describe(link)
        if stats then
            lines[#lines + 1] = { name and (name .. ": " .. stats) or L.Format("Random roll: %s", stats), "accent",
                key = "suffix", label = name and (name .. ":") or L["Random Roll:"], answer = stats }
        end
    end
    local itemID = tonumber(link:match("item:(%d+)"))
    if itemID and ns.Crafting then
        local text, color = ns.Crafting:TooltipLine(itemID)
        if text then lines[#lines + 1] = { text, color, label = L["Crafting:"], answer = text } end
    end
    return lines
end

-- While the pointer rests on a bag slot the game draws its tooltip again
-- several times a second, and each draw used to judge the item from scratch.
-- The last item's lines are kept for a moment instead, and dropped at once
-- when gear, level, talents or weights change.
local LINES_KEPT = 1
local lastLines = nil

local function Now()
    local clock = rawget(_G, "GetTime")
    if type(clock) ~= "function" then return nil end
    local ok, now = pcall(clock)
    if ok and type(now) == "number" then return now end
    return nil
end

function Tooltip.ForgetLines()
    lastLines = nil
end

--- "Upgrade for Ana Smith: +9%" when the item is no upgrade for the
--- character playing but is for another of the player's characters on this
--- realm and side (Alts:BestFor, the same answer Butler mails by), or nil.
function Tooltip:AltLine(link, result, bag, slot)
    if ns.db and ns.db.altTooltipLine == false then return nil end
    if not ns.Alts or type(result) ~= "table" or result.verdict == "upgrade"
        or result.verdict == "equipped" then return nil end
    local alt = ns.Alts:BestFor(link, bag, slot)
    if not alt then return nil end
    local name = ns.Alts:NameOf(alt.key) or L["another of your characters"]
    local how = alt.gain and ("%+d%%"):format(alt.gain) or L["fills an empty slot"]
    local label = L.Format("For %s:", name)
    if alt.level then
        return L.Format("Upgrade for %s at level %d: %s", name, alt.level, how), label,
            L.Format("Upgrade at level %d, %s", alt.level, how)
    end
    return L.Format("Upgrade for %s: %s", name, how), label, L.Format("Upgrade, %s", how)
end

--- The lines for one item, worked out afresh.
function Tooltip:WorkOutLines(link, carried, bag, slot)
    local lines = {}
    -- An item shown from a bag slot is a carried copy, so a second copy of a
    -- worn ring is judged against the other ring, as its bag arrow is.
    local judge = carried and Compare.JudgeCarried or Compare.Judge
    local result = judge(Compare, link)
    -- A main hand or off hand while a two-hander is worn: weighed with the
    -- best partner you own (Logic/BackupWeapons.lua), not on its own.
    local okPair, paired = pcall(Tooltip.Paired, link, result)
    if okPair and paired then result = paired end
    local text, color = Compare:Describe(result)
    -- With an Off Spec (Logic/OffSpec.lua): a line for each spec when either
    -- gains, "Restoration: +97%" and "Feral: +42%".
    local specLines, off = Tooltip.SpecLines(link, carried, result)
    local partnerLine = Tooltip.PartnerLine(result)
    if specLines then
        if partnerLine then specLines[1] = partnerLine end
        for _, line in ipairs(specLines) do
            line.bottom = true
            lines[#lines + 1] = line
        end
    elseif partnerLine then
        partnerLine.bottom = true
        lines[#lines + 1] = partnerLine
    elseif text then
        local label, answer = Tooltip.VerdictPair(result)
        lines[#lines + 1] = { text, color, key = "upgrade", label = label, answer = answer, bottom = true }
    end
    if partnerLine and result.verdict == "upgrade" then
        lines[#lines + 1] = { L["Your backup set beats your two-hander."], "muted", true, key = "upgrade",
            bottom = true }
    end
    -- A carried piece of the backup set is kept, never sold.
    local okKept, kept = pcall(Tooltip.KeptLine, link, carried, result)
    if okKept and kept then lines[#lines + 1] = kept end
    -- Better than the backup set's piece for its hand, with Backup Weapon
    -- Set on: "Backup Set: +12% over Sample Ritual Dagger".
    local okBeats, beatsLine = pcall(Tooltip.BackupLine, link)
    if okBeats and beatsLine then
        beatsLine.bottom = true
        lines[#lines + 1] = beatsLine
    end
    -- Why It's Better: "More Strength and Crit. A little less Agility."
    -- With an Off Spec, it speaks for the spec the item helps.
    local okWhy, why = pcall(Tooltip.WhyLine, link, result, off)
    if okWhy and why then lines[#lines + 1] = { why, "muted", true, key = "why", bottom = true } end
    -- No use to you, but an upgrade for another of your characters.
    local okAlt, altLine, altLabel, altAnswer = pcall(Tooltip.AltLine, Tooltip, link, result, bag, slot)
    if okAlt and altLine then
        lines[#lines + 1] = { altLine, "accent", key = "alt", label = altLabel, answer = altAnswer }
    end
    local okTrainer, trainer, trainerColor = pcall(WeaponSkills.Describe, WeaponSkills, link)
    if okTrainer and trainer then
        local okPair, answer = pcall(Tooltip.TrainerAnswer, link)
        lines[#lines + 1] = { trainer, trainerColor, true, key = "upgrade", bottom = true,
            label = okPair and answer and L["Weapon Master:"] or nil, answer = okPair and answer or nil }
    end
    -- On a piece you wear: the best enchant for it (Logic/Enchants.lua).
    if ns.Enchants then
        local okEnchant, enchantLine = pcall(ns.Enchants.TooltipLine, ns.Enchants, link)
        if okEnchant and enchantLine then
            local answer = enchantLine:match("^[^:]+:%s*(.+)$")
            lines[#lines + 1] = { enchantLine, "accent", key = "enchant",
                label = answer and L["Best Enchant:"] or nil, answer = answer }
        end
    end
    local okMore, more = pcall(Tooltip.MoreLines, Tooltip, link)
    if okMore then
        for _, line in ipairs(more) do lines[#lines + 1] = line end
    end
    return lines
end

--- The lines for one item, kept for LINES_KEPT seconds.
function Tooltip:LinesFor(link, carried, bag, slot)
    local now = Now()
    local generation = ns.Weights and ns.Weights.generation or 0
    local where = bag and slot and (bag .. ":" .. slot) or nil
    local kept = lastLines
    if now and kept and kept.link == link and kept.carried == carried and kept.where == where
        and kept.generation == generation and now >= kept.at and now - kept.at < LINES_KEPT then
        return kept.lines
    end
    local lines = self:WorkOutLines(link, carried, bag, slot)
    -- Were the item's details loaded when it was judged? (OnItemInfo.)
    local okKnown, known = pcall(Items.Info, Items, link)
    lastLines = now and { link = link, carried = carried, where = where, generation = generation,
        at = now, lines = lines, known = okKnown and known ~= nil } or nil
    return lines
end

--- Put the line on a tooltip.
-- @return "added", "quiet" (nothing to say), "duplicate" or "noitem"
function Tooltip:Decorate(tooltip, data)
    if not self:IsEnabled() then return "quiet" end
    if not self:Wanted(tooltip) then return "quiet" end
    if self.writing then return "duplicate" end

    local link = self:LinkFor(tooltip, data)
    if not link then return "noitem" end

    local mark = decorated[tooltip]
    if mark and mark.link == link then
        local now = LineCount(tooltip)
        if not now or now >= mark.lines then return "duplicate" end
    end

    local bag, slot = self:BagSlot(tooltip)
    local lines = self:LinesFor(link, self:FromBag(tooltip), bag, slot)
    if #lines == 0 then return "quiet" end

    local addLine = Field(tooltip, "AddLine")
    if type(addLine) ~= "function" then return "noitem" end

    self.writing = true
    local shift = ns.TooltipShift
    local held = false
    for _, line in ipairs(Tooltip.BottomLast(lines)) do
        -- A line on Shift waits while Shift is up.
        if line.key and shift and not shift:Shows(line.key) then
            held = true
        else
            -- The trainer line wraps, so a list of cities folds onto a
            -- second line rather than stretching the tooltip.
            pcall(addLine, tooltip, ("|c%s%s|r"):format(ns.COLORS[line[2]] or ns.COLORS.text, line[1]),
                nil, nil, nil, line[3])
        end
    end
    if held then pcall(shift.Held, shift, tooltip) end

    -- Adding a line needs the tooltip resized, which Show does; on a client
    -- where that re-enters the hook, `writing` is what stops it.
    local show = Field(tooltip, "Show")
    if type(show) == "function" then pcall(show, tooltip) end
    self.writing = false

    decorated[tooltip] = { link = link, lines = LineCount(tooltip) or 0 }
    return "added"
end

--- Every hook comes through here, so one bad item costs its line and never a
--- Lua error on hover.
function Tooltip:OnTooltip(tooltip, data, source)
    -- The worn gear is read once for all of this tooltip's lines.
    Items.Open()
    local ok, outcome = pcall(self.Decorate, self, tooltip, data)
    Items.Close()
    if not ok then
        self.writing = false
        return "noitem"
    end
    if outcome == "added" then
        self.fired[source] = (self.fired[source] or 0) + 1
    end
    return outcome
end

function Tooltip:InstallDataProcessor()
    local processor = _G.TooltipDataProcessor
    local dataType = Field(Field(_G.Enum, "TooltipDataType"), "Item")
    local add = Field(processor, "AddTooltipPostCall")
    if type(add) ~= "function" or dataType == nil then return false end

    return (pcall(add, dataType, function(tooltip, data)
        Tooltip:OnTooltip(tooltip, data, "TooltipDataProcessor")
    end))
end

function Tooltip:InstallScriptHooks()
    local installed = false
    for _, name in ipairs(TOOLTIP_NAMES) do
        local tooltip = _G[name]
        local hook = Field(tooltip, "HookScript")
        if type(hook) == "function" then
            if pcall(hook, tooltip, "OnTooltipSetItem", function(shown)
                Tooltip:OnTooltip(shown, nil, "OnTooltipSetItem")
            end) then
                installed = true
            end
            pcall(hook, tooltip, "OnTooltipCleared", function(shown)
                Tooltip.Forget(shown)
            end)
        end
    end
    return installed
end

--- An item's details arrived. Forever says so each time a tooltip reads
--- gear it already knows, the item under the pointer too, on every draw of
--- its tooltip. So the kept lines go only when they were worked out before
--- the item's details had loaded, and the item that arrived is theirs (or
--- the client names no item). Lines judged with the details in hand stay:
--- throwing them away judged the hovered item afresh five times a second
--- (a player's report, 2026-11-28).
function Tooltip.OnItemInfo(_, _, itemID)
    local kept = lastLines
    if not kept or kept.known then return end
    local id = tonumber(itemID)
    local shown = type(kept.link) == "string" and tonumber(kept.link:match("item:(%d+)")) or nil
    if id and shown and id ~= shown then return end
    lastLines = nil
end

--------------------------------------------------------------------------------
-- The shared tooltip block (UI/TooltipBlock.lua, 2026-11-21)
--------------------------------------------------------------------------------

--- A spec's name as a tooltip label: "Restoration:". Every spec line
--- names its spec, one line or two, so the labels match (Discord, 12-04).
function Tooltip.SpecLabel(name)
    return L.Format("%s:", name)
end

--- The verdict as a name and an answer: "Fury:" and "Upgrade, +12%".
--- Nil for a verdict with nothing to say, as Compare:Describe.
function Tooltip.VerdictPair(result)
    if type(result) ~= "table" then return nil end
    local verdict = result.verdict
    local label
    if result.specName then
        label = Tooltip.SpecLabel(result.specName)
    else
        label = L.Format("For %s:", result.className or L["You"])
    end
    local percent = result.percent and ("%+d%%"):format(math.floor(result.percent + 0.5)) or nil
    if verdict == "cantuse" and result.ignoredSkill then
        return label, L.Format("Ignored until you train %s", Compare.SkillShown(result.ignoredSkill))
    elseif verdict == "cantuse" then
        return label, L["Can't use this"]
    elseif verdict == "upgrade" then
        local how = result.empty and L["fills an empty slot"] or percent or L["better stats"]
        if result.level then return label, L.Format("Upgrade at level %d, %s", result.level, how) end
        if result.train or result.skill then
            return label, L.Format("Upgrade once you train %s, %s",
                result.train or Compare.SkillShown(result.skill), how)
        end
        return label, L.Format("Upgrade, %s", how)
    elseif verdict == "downgrade" then
        return label, L.Format("Worse, %s", percent or "")
    end
    return label, L["About the same"]
end

--- The verdict weighed with a partner (Logic/BackupWeapons.lua), or nil.
function Tooltip.Paired(link, result)
    local Backup = ns.BackupWeapons
    return Backup and Backup:WithPartner(link, result) or nil
end

--- "Restoration: +5% with Sample Ritual Dagger", for a verdict weighed with
--- a partner; nil for any other.
function Tooltip.PartnerLine(result)
    local partner = type(result) == "table" and result.partner
    if not partner then return nil end
    local how, tone
    if result.verdict == "upgrade" then
        how, tone = Compare:HowMuch(result), "upgrade"
        if result.level or result.train or result.skill then tone = "warn" end
    elseif result.verdict == "downgrade" then
        how, tone = ("%+d%%"):format(math.floor((result.percent or 0) + 0.5)), "downgrade"
    else
        how, tone = L["About the same"], "muted"
    end
    local answer = L.Format("%s with %s", how, ns.Items.ShowLink(partner.link) or "")
    local label = Tooltip.SpecLabel(Tooltip.MainSpecName(result))
    return { label .. " " .. answer, tone, key = "upgrade", label = label, answer = answer }
end

--- "Kept for your backup set.", for a carried piece of the backup set
--- that is no upgrade on its own; nil for any other.
function Tooltip.KeptLine(link, carried, result)
    if not carried or (type(result) == "table" and result.verdict == "upgrade") then return nil end
    local Backup = ns.BackupWeapons
    if not (Backup and Backup:InSet(link)) then return nil end
    return { L["Kept for your backup set."], "accent", key = "kept" }
end

--- "Backup Set: +12% over Sample Ritual Dagger", or nil.
function Tooltip.BackupLine(link)
    local Backup = ns.BackupWeapons
    if not Backup then return nil end
    local percent, piece = Backup:BeatsPiece(link)
    if not percent then return nil end
    local label = L["Backup Set:"]
    local answer = L.Format("%s over %s", ("%+d%%"):format(math.floor(percent + 0.5)),
        ns.Items.ShowLink(piece.link) or "")
    return { label .. " " .. answer, "upgrade", key = "upgrade", label = label, answer = answer }
end

--- One spec's answer on the tooltip: "+97%", "Upgrade at level 30, +5%",
--- "Worse, -2%", "About the same", "Can't use this" or "no upgrade"; and
--- its colour.
function Tooltip.SpecAnswer(result, tone)
    local verdict = type(result) == "table" and result.verdict or nil
    if verdict == "downgrade" or verdict == "same" or verdict == "cantuse" then
        local _, answer = Tooltip.VerdictPair(result)
        return answer, verdict == "downgrade" and "downgrade" or "muted"
    end
    if verdict ~= "upgrade" then return L["no upgrade"], "muted" end
    if result.level or result.train or result.skill then
        local _, answer = Tooltip.VerdictPair(result)
        return answer, "warn"
    end
    return Compare:HowMuch(result), tone
end

--- The Main Spec's name for a verdict ("Restoration"), or "Main Spec"
--- when no name is known.
function Tooltip.MainSpecName(result)
    local name = type(result) == "table" and result.specName or nil
    if not name then
        local Weights = ns.Weights
        if Weights then
            local ok, spec = pcall(Weights.MainSpec, Weights)
            name = ok and spec and Weights:SpecName(Weights:PlayerClass(), spec) or nil
        end
    end
    return name or L["Main Spec"]
end

--- The Off Spec's name for a verdict ("Feral"), or "Off Spec".
function Tooltip.OffSpecName(result)
    local name = type(result) == "table" and result.specName or nil
    if not name and ns.OffSpec then name = ns.OffSpec:Name() end
    return name or L["Off Spec"]
end

--- The two spec lines, when an Off Spec is picked and the item is better
--- or worse for either; else nil (the one line as before). Both show
--- whichever gear is on, so a piece is weighed for each spec at once (a
--- Discord report on 2.7.0: worse for the spec worn, the other spec's line
--- went missing).
function Tooltip.SpecLines(link, carried, main)
    local OffSpec = ns.OffSpec
    if not (OffSpec and OffSpec:On()) then return nil end
    local off = OffSpec:Judge(link, carried)
    local function Moves(result)
        return type(result) == "table" and (result.verdict == "upgrade" or result.verdict == "downgrade")
    end
    if not (Moves(main) or Moves(off)) then return nil end
    -- One spec's own piece (worn, or its set's piece in the bags) shows
    -- them only when the other spec gains from it: the gear worn said
    -- "no upgrade" and "Worse, -100%" on every piece (bug pass, 2026-12-04).
    local function Own(result) return type(result) == "table" and result.verdict == "equipped" end
    local function Gains(result) return type(result) == "table" and result.verdict == "upgrade" end
    if (Own(main) or Own(off)) and not (Gains(main) or Gains(off)) then return nil end
    local out = {}
    -- Each line names its spec, "Restoration: +97%" and "Feral: +42%",
    -- Main first (Discord, 12-04).
    local mainLabel = Tooltip.SpecLabel(Tooltip.MainSpecName(main))
    local offLabel = Tooltip.SpecLabel(Tooltip.OffSpecName(off))
    for _, entry in ipairs({ { mainLabel, main, "upgrade" }, { offLabel, off, "offspec" } }) do
        local answer, tone = Tooltip.SpecAnswer(entry[2], entry[3])
        out[#out + 1] = { entry[1] .. " " .. answer, tone, key = "upgrade", label = entry[1], answer = answer }
    end
    return out, off
end

--- The Why It's Better line for an item's verdict, or nil. Only for gear
--- that is better or worse; with an Off Spec, for the Main Spec unless only
--- the Off Spec gains.
function Tooltip.WhyLine(link, main, off)
    if ns.db and ns.db.whyTooltip == false then return nil end
    local result = main
    local mainMoves = type(main) == "table" and (main.verdict == "upgrade" or main.verdict == "downgrade")
    if type(off) == "table" and off.verdict == "upgrade" and not (mainMoves and main.verdict == "upgrade") then
        result = off
    end
    if type(result) ~= "table" or not (result.verdict == "upgrade" or result.verdict == "downgrade") then
        return nil
    end
    return Compare.WhyLine(Compare:Why(link, result))
end

--- "Learn Maces in Orgrimmar" for the weapon master line, or nil.
function Tooltip.TrainerAnswer(link)
    local name, cities, from = WeaponSkills:TrainerFor(link)
    if not name or type(cities) ~= "table" or #cities == 0 then return nil end
    name = WeaponSkills.Shown(name)
    local list = cities[1]
    if #cities > 1 then
        list = L.Format("%s or %s", table.concat(cities, ", ", 1, #cities - 1), cities[#cities])
    end
    if from then return L.Format("Learn %s at level %d in %s", name, from, list) end
    return L.Format("Learn %s in %s", name, list)
end

-- Line colors the answer keeps; "accent" and "text" lines get white, since
-- the name is the yellow part now.
local function AnswerColor(key)
    if key == nil or key == "accent" or key == "text" then return nil end
    local hex = ns.COLORS[key]
    if type(hex) ~= "string" or #hex < 8 then return nil end
    local function c(i) return (tonumber(hex:sub(i, i + 1), 16) or 255) / 255 end
    return { c(3), c(5), c(7) }
end
Tooltip.AnswerColor = AnswerColor

--- The lines with every `bottom` line moved to the end, each part in its
--- own order.
function Tooltip.BottomLast(lines)
    local out, last = {}, {}
    for _, line in ipairs(lines) do
        if line.bottom then last[#last + 1] = line else out[#out + 1] = line end
    end
    for _, line in ipairs(last) do out[#out + 1] = line end
    return out
end

--- Equipment's lines for the shared block, `bottom` (better or worse) or
--- not, and whether one was held back for Shift. Lines on Shift come last.
function Tooltip:BlockLines(tooltip, data, bottom)
    if not self:IsEnabled() or not self:Wanted(tooltip) then return nil end
    local link = self:LinkFor(tooltip, data)
    if not link then return nil end
    local bag, slot = self:BagSlot(tooltip)
    local lines = self:LinesFor(link, self:FromBag(tooltip), bag, slot)
    local shift = ns.TooltipShift
    local out, extra, held = {}, {}, false
    for _, line in ipairs(lines) do
        if (line.bottom and true or false) == (bottom and true or false) then
            if line.key and shift and not shift:Shows(line.key) then
                held = true
            else
                -- A line on Shift shows only while Shift is held, so it
                -- goes at the bottom of its part (2026-11-26).
                local onShift = line.key and shift and shift.Read and shift.Read(line.key) and true or nil
                local made
                if line.label and line.answer then
                    made = { line.label, line.answer, rightColor = AnswerColor(line[2]), shift = onShift }
                else
                    made = { line[1], leftColor = AnswerColor(line[2]) or { 1, 1, 1 },
                        wrap = line[3] and true, shift = onShift }
                end
                if onShift and bottom then extra[#extra + 1] = made else out[#out + 1] = made end
            end
        end
    end
    for _, line in ipairs(extra) do out[#out + 1] = line end
    return out, held
end

-- Which tooltip already carries the bottom lines, for which item and at what
-- length; and the gold line over them, one texture per tooltip.
local bottomDone = setmetatable({}, { __mode = "k" })
local bottomRules = setmetatable({}, { __mode = "k" })
local bottomHooked = setmetatable({}, { __mode = "k" })
Tooltip.bottomDone = bottomDone
Tooltip.bottomRules = bottomRules

local function ForgetBottom(tooltip)
    bottomDone[tooltip] = nil
    local rule = bottomRules[tooltip]
    if rule then pcall(rule.Hide, rule) end
end
Tooltip.ForgetBottom = ForgetBottom

local function HookBottomClear(tooltip)
    if bottomHooked[tooltip] then return end
    if type(tooltip.HookScript) ~= "function" then return end
    if pcall(tooltip.HookScript, tooltip, "OnTooltipCleared", ForgetBottom) then bottomHooked[tooltip] = true end
end

--- Put the better or worse lines on last, below every other line on the
--- tooltip. They follow the block straight on when nothing came after it;
--- otherwise they start under a blank row with a gold line of their own.
-- @return "added", "quiet", "duplicate" or "noitem"
function Tooltip:WriteBottom(tooltip, data)
    local block = ns.TooltipBlock
    if type(tooltip) ~= "table" or not block then return "noitem" end
    if self.writingBottom then return "duplicate" end
    if type(tooltip.AddLine) ~= "function" or type(tooltip.AddDoubleLine) ~= "function" then return "noitem" end
    local key = block.ItemKey(tooltip, data)
    if not key then return "noitem" end
    local mark = bottomDone[tooltip]
    if mark and mark.key == key then
        local now = LineCount(tooltip)
        if not now or now >= mark.lines then return "duplicate" end
    end
    local lines, held = self:BlockLines(tooltip, data, true)
    if type(lines) ~= "table" or #lines == 0 then
        -- Held back for Shift with nothing else to say: the hint, once.
        if held and ns.TooltipShift then pcall(ns.TooltipShift.Held, ns.TooltipShift, tooltip) end
        return "quiet"
    end

    HookBottomClear(tooltip)
    self.writingBottom = true
    local shared = block.shared
    local blockMark = shared and shared.decorated and shared.decorated[tooltip]
    local count = LineCount(tooltip)
    local followsBlock = blockMark and blockMark.key == key and count == blockMark.lines
    if not followsBlock then
        pcall(tooltip.AddLine, tooltip, " ")
        local ruleAt = LineCount(tooltip)
        if ruleAt and block.PlaceRule then pcall(block.PlaceRule, tooltip, ruleAt, bottomRules) end
    end
    for _, line in ipairs(lines) do block.WriteLine(tooltip, line) end
    if held and ns.TooltipShift then pcall(ns.TooltipShift.Held, ns.TooltipShift, tooltip) end
    pcall(function() if tooltip:IsShown() then tooltip:Show() end end)
    self.writingBottom = false
    bottomDone[tooltip] = { key = key, lines = LineCount(tooltip) or 0 }
    return "added"
end

local function OnBottom(tooltip, data)
    local ok = pcall(Tooltip.WriteBottom, Tooltip, tooltip, data)
    if not ok then Tooltip.writingBottom = false end
end
Tooltip.OnBottom = OnBottom

--- Hook the bottom lines, once. Hooked a frame after login, so the hook
--- runs after the ones every other addon made as it loaded.
function Tooltip:InstallBottom()
    if self.bottomInstalled then return self.bottomInstalled end
    for _, name in ipairs(TOOLTIP_NAMES) do
        local tooltip = rawget(_G, name)
        if type(tooltip) == "table" then HookBottomClear(tooltip) end
    end
    local processor = rawget(_G, "TooltipDataProcessor")
    local itemType = Field(Field(rawget(_G, "Enum"), "TooltipDataType"), "Item")
    local add = Field(processor, "AddTooltipPostCall")
    if type(add) == "function" and itemType ~= nil and pcall(add, itemType, OnBottom) then
        self.bottomInstalled = "post-call"
        return self.bottomInstalled
    end
    for _, name in ipairs(TOOLTIP_NAMES) do
        local tooltip = rawget(_G, name)
        local hook = Field(tooltip, "HookScript")
        if type(hook) == "function" and pcall(hook, tooltip, "OnTooltipSetItem", function(shown)
            OnBottom(shown, nil)
        end) then
            self.bottomInstalled = "scripts"
        end
    end
    return self.bottomInstalled
end

function Tooltip:OnEnable()
    for _, event in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "TRAIT_CONFIG_UPDATED",
        "SKILL_LINES_CHANGED" }) do
        ns.RegisterEvent(self, event, Tooltip.ForgetLines)
    end
    ns.RegisterEvent(self, "GET_ITEM_INFO_RECEIVED", Tooltip.OnItemInfo)
    self.fired = {}
    -- The shared block writes every Blackthornes addon's lines in one go,
    -- in one order; Equipment hands it its lines instead of writing them.
    -- Better or worse goes on last, by its own hook (Tooltip:WriteBottom).
    local block = ns.TooltipBlock
    if block then
        block:Provide("Equipment:advice", "advice", 1, function(tooltip, data)
            return Tooltip:BlockLines(tooltip, data, false)
        end)
        self.installed = { ["tooltip block"] = block:Install() }
        local timer = rawget(_G, "C_Timer")
        if not (type(timer) == "table" and type(timer.After) == "function"
            and pcall(timer.After, 0, function() Tooltip:InstallBottom() end)) then
            self:InstallBottom()
        end
        return
    end
    self.installed = {
        TooltipDataProcessor = self:InstallDataProcessor(),
        OnTooltipSetItem = self:InstallScriptHooks(),
    }
end
