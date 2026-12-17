-- Blackthornes Equipment -- Probe/Probe.lua
-- /beq probe: ask the running client what it actually supports, rather than
-- trusting documentation written for another version of the game.
--
-- Same idea as Tradeskills' /bts probe. It only reads: nothing is changed,
-- saved or sent anywhere. Every call is inside a pcall, because Forever hands
-- out secret values in instances that raise when touched.

local _, ns = ...

local Probe = ns.NewModule("Probe")

-- The equipment slots worth looking at for a hunter: main hand, off hand and
-- ranged. Forever may have no separate ranged slot; the probe says so.
local SLOTS = { { 16, "main hand" }, { 17, "off hand" }, { 18, "ranged" } }

-- The calls worth knowing about. Talents on Forever turned out to be the
-- newer trait system (C_ClassTalents, C_Traits), not the classic tabs.
local APIS = {
    "UnitClass", "UnitLevel", "CanDualWield", "GetNumTalentTabs", "GetTalentTabInfo",
    "GetNumTalents", "GetTalentInfo", "GetSpecialization",
    "C_SpecializationInfo.GetSpecialization", "C_ClassTalents.GetActiveConfigID",
    "C_Traits.GetConfigInfo", "C_Traits.GetTreeCurrencyInfo", "C_Traits.GetTreeNodes",
    "C_Item.GetItemStats", "GetItemStats", "GetInventoryItemLink",
    "GetQuestItemLink", "GetNumQuestChoices", "GetNumQuestRewards", "GetQuestReward",
    "C_Item.EquipItemByName", "EquipItemByName", "EquipCursorItem", "AutoEquipCursorItem",
    "CursorHasItem", "ClearCursor", "C_Container.PickupContainerItem",
    "C_Traits.GetNodeInfo", "C_Traits.GetEntryInfo", "C_Traits.GetDefinitionInfo",
    "C_Spell.GetSpellName", "GetSpellInfo",
    "C_Item.GetItemInfo", "C_Item.GetItemInfoInstant", "GetItemInfo",
    "C_Container.GetContainerItemLink", "GetContainerItemLink", "ContainerFrame_Update",
    "TooltipDataProcessor.AddTooltipPostCall", "TooltipUtil.GetDisplayedItem",
    "C_Texture.GetAtlasInfo", "QuestInfo_Display", "C_CreatureInfo.GetClassInfo",
    "UnitFactionGroup", "C_SpellBook.IsSpellKnown", "IsPlayerSpell", "IsSpellKnown",
    "GetNumSkillLines", "GetSkillLineInfo",
    -- The upgrade finder: who the character is, where they stand, which
    -- quests they have done, and asking the server about unseen items.
    "UnitRace", "GetRealZoneText", "C_QuestLog.IsQuestFlaggedCompleted",
    "IsQuestFlaggedCompleted", "C_Item.IsItemDataCachedByID",
    "C_Item.RequestLoadItemDataByID", "C_Reputation.GetFactionDataByID",
    "GetFactionInfoByID",
    -- Crafted upgrades, show on map, and the vendor and loot window arrows.
    "C_TradeSkillUI.GetAllProfessionTradeSkillLines", "C_TradeSkillUI.GetProfessionInfoBySkillLineID",
    "C_Map.GetBestMapForUnit", "C_Map.GetMapInfo", "C_Map.GetMapChildrenInfo",
    "C_Map.SetUserWaypoint", "UiMapPoint.CreateFromCoordinates",
    "C_SuperTrack.SetSuperTrackedUserWaypoint", "OpenWorldMap",
    "C_Map.CanSetUserWaypointOnMap", "C_Map.GetMapRectOnMap", "C_Map.HasUserWaypoint",
    "GetMerchantItemLink", "MerchantFrame_UpdateMerchantInfo", "GetLootSlotLink", "LootFrame_Update",
    -- The upgrade quest: is a quest in the log, are its objectives done,
    -- and how many of an item the bags hold.
    "C_QuestLog.IsOnQuest", "C_QuestLog.GetLogIndexForQuestID", "C_QuestLog.IsComplete",
    "C_QuestLog.ReadyForTurnIn", "C_Item.GetItemCount", "GetItemCount",
    -- Learning where vendors and trainers stand (Logic/NPCSpots.lua).
    "C_Map.GetPlayerMapPosition",
    -- Learning what vendors charge, and whether the character can pay.
    "GetMerchantNumItems", "C_MerchantFrame.GetItemInfo", "GetMerchantItemInfo", "GetMerchantItemID",
    "GetMoney",
    -- The quest arrow (Logic/QuestArrow.lua): world coordinates, a map's
    -- size in yards, and which way the character faces.
    "C_Map.GetWorldPosFromMapPos", "C_Map.GetMapWorldSize", "CreateVector2D", "GetPlayerFacing",
    "IsInInstance",
}
-- The Quest log tab (Logic/QuestLog.lua) adds its own list below.

local function Has(path)
    local value = _G
    for part in path:gmatch("[^.]+") do
        if type(value) ~= "table" then return false end
        value = value[part]
    end
    return type(value) == "function"
end

local function Line(label, value)
    local ok, text = pcall(tostring, value)
    ns.PrintRaw(("  |c%s%s|r  %s"):format(ns.COLORS.muted, label, ok and text or "(unreadable)"))
end

--- Walk the active talent config as far as the client lets us: its id, its
--- trees, and for each tree how many points are spent and how many nodes it
--- has. This is what decides how Weights will read the spec on Forever.
function Probe:Traits()
    if not Has("C_ClassTalents.GetActiveConfigID") then return end

    local ok, configID = pcall(C_ClassTalents.GetActiveConfigID)
    if not ok or not configID then
        Line("talent config", "none active (no points yet?)")
        return
    end
    Line("talent config", configID)

    if not Has("C_Traits.GetConfigInfo") then return end
    local okInfo, info = pcall(C_Traits.GetConfigInfo, configID)
    if not okInfo or type(info) ~= "table" then
        Line("config info", "not readable")
        return
    end

    local trees = type(info.treeIDs) == "table" and info.treeIDs or {}
    Line("config", ("type %s, name %s, %d tree(s)"):format(
        tostring(info.type), tostring(info.name), #trees))

    for index, treeID in ipairs(trees) do
        local parts = { "id " .. tostring(treeID) }

        if Has("C_Traits.GetTreeCurrencyInfo") then
            local okCur, currencies = pcall(C_Traits.GetTreeCurrencyInfo, configID, treeID, false)
            if okCur and type(currencies) == "table" then
                for _, currency in ipairs(currencies) do
                    parts[#parts + 1] = ("spent %s of %s"):format(
                        tostring(currency.spent), tostring(currency.maxQuantity or currency.quantity))
                end
            end
        end

        local nodes
        if Has("C_Traits.GetTreeNodes") then
            local okNodes, list = pcall(C_Traits.GetTreeNodes, treeID)
            if okNodes and type(list) == "table" then
                nodes = list
                parts[#parts + 1] = #nodes .. " nodes"
            end
        end

        Line("  tree " .. index, table.concat(parts, ", "))
        if nodes then self:Nodes(configID, nodes) end
    end
end

--- The name of the talent a node grants, or nil. Node, entry, definition,
--- spell: four calls, any of which may be missing or raise.
function Probe:NodeName(configID, info)
    local entryID = type(info.entryIDs) == "table" and info.entryIDs[1]
    if not entryID or not Has("C_Traits.GetEntryInfo") then return nil end

    local ok, entry = pcall(C_Traits.GetEntryInfo, configID, entryID)
    if not ok or type(entry) ~= "table" or not entry.definitionID then return nil end
    if not Has("C_Traits.GetDefinitionInfo") then return nil end

    local okDef, definition = pcall(C_Traits.GetDefinitionInfo, entry.definitionID)
    if not okDef or type(definition) ~= "table" then return nil end
    if type(definition.overrideName) == "string" and definition.overrideName ~= "" then
        return definition.overrideName
    end

    local spellID = definition.spellID
    if not spellID then return nil end
    if Has("C_Spell.GetSpellName") then
        local okName, name = pcall(C_Spell.GetSpellName, spellID)
        if okName and type(name) == "string" then return name end
    end
    if Has("GetSpellInfo") then
        local okName, name = pcall(GetSpellInfo, spellID)
        if okName and type(name) == "string" then return name end
    end
    return "spell " .. tostring(spellID)
end

--- How the nodes of one tree are laid out, so the three specs can be told
--- apart: each column (by horizontal position) with its node count and the
--- name of its top talent, and every talent with points in it.
function Probe:Nodes(configID, nodes)
    if not Has("C_Traits.GetNodeInfo") then return end

    local columns, purchased = {}, {}
    for _, nodeID in ipairs(nodes) do
        local ok, info = pcall(C_Traits.GetNodeInfo, configID, nodeID)
        if ok and type(info) == "table" and type(info.posX) == "number" then
            local x = math.floor(info.posX + 0.5)
            local column = columns[x]
            if not column then
                column = { x = x, count = 0 }
                columns[x] = column
            end
            column.count = column.count + 1

            local y = tonumber(info.posY) or 0
            if not column.topY or y < column.topY then
                column.topY = y
                column.top = self:NodeName(configID, info)
            end

            local ranks = tonumber(info.ranksPurchased) or tonumber(info.currentRank) or 0
            if ranks > 0 then
                purchased[#purchased + 1] = ("%s %d at x%d"):format(
                    self:NodeName(configID, info) or ("node " .. tostring(nodeID)), ranks, x)
            end
        end
    end

    local sorted = {}
    for _, column in pairs(columns) do sorted[#sorted + 1] = column end
    table.sort(sorted, function(a, b) return a.x < b.x end)

    local parts = {}
    for _, column in ipairs(sorted) do
        parts[#parts + 1] = ("x%d: %d (%s)"):format(column.x, column.count, column.top or "?")
    end
    Line("  columns", #parts > 0 and table.concat(parts, "; ") or "no positions readable")
    Line("  spent in", #purchased > 0 and table.concat(purchased, "; ") or "nothing yet")
end

--- The raw table GetItemStats returns for a link, from whichever version of
--- the call the client has, or nil.
function Probe:ItemStats(link)
    if Has("C_Item.GetItemStats") then
        local ok, stats = pcall(C_Item.GetItemStats, link)
        if ok and type(stats) == "table" then return stats end
    end
    if Has("GetItemStats") then
        local ok, stats = pcall(GetItemStats, link)
        if ok and type(stats) == "table" then return stats end
    end
    return nil
end

--- Every class this client knows, as class tokens, with any this addon has
--- no weights for marked. Forever may have classes classic did not.
function Probe:Classes()
    if not Has("C_CreatureInfo.GetClassInfo") then return "not readable" end

    local names = {}
    for id = 1, 30 do
        local ok, info = pcall(C_CreatureInfo.GetClassInfo, id)
        if ok and type(info) == "table" and type(info.classFile) == "string" then
            local token = info.classFile
            if not ns.Weights.SPECS[token] then token = token .. " (no weights)" end
            names[#names + 1] = token
        end
    end
    return #names > 0 and table.concat(names, ", ") or "none listed"
end

function Probe:Run()
    ns.Print("probe: what this client supports")

    -- Two lines rather than one per call, so the whole probe fits in the
    -- chat window without scrolling.
    local present, missing = {}, {}
    for _, api in ipairs(APIS) do
        if Has(api) then
            present[#present + 1] = api
        else
            missing[#missing + 1] = api
        end
    end
    Line("has", #present > 0 and table.concat(present, ", ") or "none of them")
    Line("missing", #missing > 0 and table.concat(missing, ", ") or "nothing")

    if Has("UnitLevel") then
        local ok, level = pcall(UnitLevel, "player")
        Line("level", ok and level or "unreadable")
    end

    if Has("C_SpecializationInfo.GetSpecialization") then
        local ok, index = pcall(C_SpecializationInfo.GetSpecialization)
        Line("spec index", ok and tostring(index) or "raised")
    end

    self:Traits()
    self:QuestLog()

    local Weights = ns.Weights
    Line("class", Weights:PlayerClass() or "unknown")
    Line("classes", self:Classes())
    if type(CanDualWield) == "function" then
        local ok, can = pcall(CanDualWield)
        Line("can dual wield", ok and tostring(can) or "raised")
    else
        Line("can dual wield", "no CanDualWield, using classic's levels")
    end

    local points = Weights:TreePoints(Weights:PlayerClass())
    if points then
        local parts = {}
        for tab, spent in ipairs(points) do parts[tab] = tostring(spent) end
        Line("points per spec", table.concat(parts, " / "))
    else
        Line("points per spec", "no talents to read")
    end

    if ns.WeaponSkills then
        local skills = ns.WeaponSkills
        Line("faction", skills:Faction() or "unknown")
        local ok, known = pcall(skills.Known, skills)
        local names = {}
        if ok and known then
            for subclassID in pairs(known) do
                names[#names + 1] = ns.WeaponTrainers.SKILLS[subclassID].name
            end
            table.sort(names)
        end
        Line("weapon skills", #names > 0 and table.concat(names, ", ")
            or "none read, so no trainer lines")
    end

    if ns.Enchants then
        -- The enchant on each worn piece, read off its link, and how many
        -- of them the enchant data knows.
        local parts, known = {}, 0
        for _, slot in ipairs(ns.Enchants.SLOTS) do
            local ok, link = pcall(function() return ns.Items:Equipped(slot) end)
            local enchant = ok and link and ns.Enchants.EnchantOf(link) or nil
            if enchant then
                parts[#parts + 1] = slot .. "=" .. enchant
                if ns.EnchantData and ns.EnchantData.EFFECTS[enchant] then known = known + 1 end
            end
        end
        Line("worn enchants", #parts > 0 and (table.concat(parts, ", ") .. " (" .. known .. " known)")
            or "none read")
    end

    if ns.DungeonQuests then
        local ok, text = pcall(ns.DungeonQuests.Describe, ns.DungeonQuests)
        Line("dungeon quests", ok and text or "could not read")
        local okTitles, titles = pcall(ns.DungeonQuests.DescribeTitles, ns.DungeonQuests)
        Line("quest names", okTitles and titles or "could not read")
    end
    if ns.DungeonDoors then
        local ok, text = pcall(ns.DungeonDoors.Describe, ns.DungeonDoors)
        Line("dungeon doors", ok and text or "could not read")
    end

    if ns.GearList then
        local ok, text = pcall(ns.GearList.Describe, ns.GearList)
        Line("gear list", ok and text or "could not read")
    end

    local spec, why = Weights:CurrentSpec()
    Line("judged as", spec and (spec .. " (" .. why .. ")") or "no weights for this class")

    if ns.BagIcons then
        local frames, hooks = ns.BagIcons:Describe()
        Line("bag windows", frames)
        Line("bag hooks", hooks)
        Line("arrows showing", ns.BagIcons.lastShown or "bags not looked at yet")
    end
    if ns.LootRolls then
        local frames, hooks = ns.LootRolls:Describe()
        Line("loot roll windows", frames)
        Line("loot roll hooks", hooks)
    end
    if ns.Tooltip and ns.Tooltip.fired then
        local parts = {}
        for source, count in pairs(ns.Tooltip.fired) do
            parts[#parts + 1] = ("%s %d"):format(source, count)
        end
        Line("tooltip lines added", #parts > 0 and table.concat(parts, ", ") or "none yet")
    end
    pcall(self.Upgrades, self)

    -- The Blizzard window style draws with the game's own art; this says
    -- which pieces the client has (UI/BlizzardLook.lua).
    if ns.BlizzardLook then
        local ok, lines = pcall(ns.BlizzardLook.ProbeLines)
        for _, text in ipairs(ok and lines or {}) do
            local name, value = text:match("^(.-): (.*)$")
            Line(name or "window style", value or text)
        end
    end

    -- Ratings, the hit cap and racials (Weights:RatingPer, Compare:CurrentHit,
    -- Weights:Racials).
    pcall(function()
        local parts = {}
        for _, key in ipairs({ "ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_CRIT_RATING_SHORT",
            "ITEM_MOD_DODGE_RATING_SHORT", "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT",
            "ITEM_MOD_HASTE_RATING_SHORT", "ITEM_MOD_EXPERTISE_RATING_SHORT" }) do
            local rating = Weights.RATINGS and Weights.RATINGS[key]
            if rating then
                parts[#parts + 1] = ("%s=%.2f"):format(key:gsub("^ITEM_MOD_", ""):gsub("_SHORT$", ""):lower(),
                    Weights:RatingPer(rating))
            end
        end
        Line("rating for 1%", #parts > 0 and table.concat(parts, ", ") or "none")
        -- Whether the client names haste and expertise at all; gear with a
        -- name we read under another key shows up in "not weighted".
        local named = {}
        for _, key in ipairs({ "ITEM_MOD_HASTE_RATING_SHORT", "ITEM_MOD_HASTE_MELEE_RATING_SHORT",
            "ITEM_MOD_HASTE_SPELL_RATING_SHORT", "ITEM_MOD_EXPERTISE_RATING_SHORT" }) do
            local text = _G[key]
            named[#named + 1] = ("%s=%s"):format(key:gsub("^ITEM_MOD_", ""):gsub("_SHORT$", ""):lower(),
                type(text) == "string" and text or "missing")
        end
        Line("haste and expertise", table.concat(named, ", "))
        local melee, spell = ns.Compare:CurrentHit("melee"), ns.Compare:CurrentHit("spell")
        Line("hit now", ("weapons %s, spells %s"):format(melee and ("%.2f%%"):format(melee) or "unknown",
            spell and ("%.2f%%"):format(spell) or "unknown"))
        local racial = {}
        for stat, factor in pairs(Weights:Racials()) do
            racial[#racial + 1] = ("%s x%.2f"):format(stat, factor)
        end
        table.sort(racial)
        Line("racial stat bonuses", #racial > 0 and table.concat(racial, ", ") or "none")
        if Weights:PlayerClass() == Weights.CAREFUL_AIM.class then
            local ranks = Weights:CarefulAimRanks()
            Line("careful aim", ("%d of %d ranks, Intellect +%d%% as attack power"):format(ranks,
                Weights.CAREFUL_AIM.maxRanks, ranks * Weights.CAREFUL_AIM.perRank))
        end
        if Weights:PlayerClass() == Weights.MENTAL_DEXTERITY.class then
            local talent = Weights.MENTAL_DEXTERITY
            local ranks = Weights:MentalDexterityRanks()
            Line("mental dexterity", ("%d of %d ranks, Intellect +%d%% as attack power"):format(ranks,
                talent.maxRanks, Weights.TalentShare(talent, ranks)))
        end
    end)

    if not Has("GetInventoryItemLink") then return end

    for _, slot in ipairs(SLOTS) do
        local ok, link = pcall(GetInventoryItemLink, "player", slot[1])
        if not ok or not link then
            Line(slot[2], "empty or not readable")
        else
            local stats = self:ItemStats(link)
            if not stats then
                Line(slot[2], "no stats readable")
            else
                local keys = {}
                for key, value in pairs(stats) do
                    keys[#keys + 1] = ("%s=%s"):format(tostring(key), tostring(value))
                end
                table.sort(keys)
                Line(slot[2], table.concat(keys, ", "))

                local _, unknown = Weights:Normalize(stats)
                if #unknown > 0 then
                    Line("  not weighted", table.concat(unknown, ", "))
                end

                -- School spell damage, read off the tooltip (Items:SchoolDamage).
                local schools = ns.Items and ns.Items:SchoolDamage(link)
                if schools and next(schools) then
                    local parts = {}
                    for name, amount in pairs(schools) do
                        parts[#parts + 1] = ("%s=%d"):format(name, amount)
                    end
                    table.sort(parts)
                    Line("  school damage", table.concat(parts, ", "))
                end
            end
        end
    end
end

--- The Quest log tab (Logic/QuestLog.lua, UI/QuestLogTab.lua): which quest
--- log calls and tracker frames this client has, and what reading the log
--- found. Only reads.
function Probe:QuestLog()
    local log = ns.QuestLog
    if not log then return end
    local present, missing = {}, {}
    for _, name in ipairs(log.CALLS) do
        local value = _G
        for part in name:gmatch("[^.]+") do
            value = type(value) == "table" and rawget(value, part) or nil
        end
        if type(value) == "function" or type(value) == "table" then
            present[#present + 1] = name
        else
            missing[#missing + 1] = name
        end
    end
    Line("quest log has", #present > 0 and table.concat(present, ", ") or "none of them")
    Line("quest log missing", #missing > 0 and table.concat(missing, ", ") or "nothing")
    local ok, text = pcall(log.Describe, log)
    Line("quest log", ok and text or "raised")
end

--- The upgrade hunt and crafting features: the professions read, whether a link
--- with a random roll gives that roll's stats, and whether a zone's map
--- can be found for a pin.
function Probe:Upgrades()
    if ns.Crafting then
        local parts = {}
        for line, skill in pairs(ns.Crafting:Professions()) do
            parts[#parts + 1] = ("%s %d"):format(ns.Crafts.PROFESSIONS[line] or line, skill)
        end
        table.sort(parts)
        Line("professions", #parts > 0 and table.concat(parts, ", ") or "none read")
        Line("Tradeskills recipes", next(ns.Crafting:Known()) and "read" or "none (not loaded, or no window opened yet)")
    end
    local data = ns.RollData
    local itemID, group = next(data and data.ITEMS or {})
    if itemID and ns.Rolls then
        local roll = data.GROUPS[group][1]
        local name, stats = ns.Rolls:Describe(ns.Rolls.Link(itemID, roll))
        Line("random roll stats", stats and ((name or "unnamed") .. ": " .. stats)
            or "not readable (the item may not be cached yet; try again)")
    end
    if ns.Waypoints then
        local zone = _G.GetRealZoneText and select(2, pcall(_G.GetRealZoneText))
        local mapID = type(zone) == "string" and ns.Waypoints:MapFor(zone)
        local takes = ""
        local map = _G.C_Map
        if mapID and map and type(map.CanSetUserWaypointOnMap) == "function" then
            local ok, can = pcall(map.CanSetUserWaypointOnMap, mapID)
            takes = ok and (can == false and ", takes no pin" or ", takes a pin") or ""
        end
        Line("map pin", ns.Waypoints:CanPin() and ("can pin; this zone's map " .. tostring(mapID or "not found") .. takes)
            or "this client cannot pin")
    end
    if ns.NPCSpots then
        -- Target a vendor (or any NPC) before probing to see what would be kept.
        local spots = ns.NPCSpots
        local zone, x, y, mapID = spots:Here()
        Line("standing at", zone and ("%s (%s, %s), map %s"):format(zone, x, y, tostring(mapID))
            or "not readable here (inside an instance?)")
        local seen = spots:Read("target")
        Line("target NPC", seen and ("%s, ID %d"):format(seen.name or "unnamed", seen.npcID)
            or "none (target an NPC to see its ID)")
        Line("vendor spots learned", spots:Count())
        Line("vendor prices learned", spots:PriceCount())
    end
    if ns.ClassTraining then
        local ok, text = pcall(ns.ClassTraining.ProbeText, ns.ClassTraining)
        Line("class training", ok and text or "error")
    end
end

--------------------------------------------------------------------------------
-- /beq probe looks: can Try It On and Another Player's Gear be built?
--------------------------------------------------------------------------------
-- Try It On wants a frame that draws the player and dresses it, inside our own
-- window. Another Player's Gear wants the item links of an inspected player.
-- This makes the model frames once, hidden and see-through, asks to inspect
-- the target, waits LOOKS_WAIT seconds for the model to load and the inspect
-- to answer, then reports. Nothing is saved but the report, nothing is sent.

Probe.LOOKS_WAIT = 2

Probe.LOOKS_CALLS = {
    "DressUpItemLink", "DressUpLink", "DressUpFrame_Show", "C_ModelInfo.GetModelSceneInfoByID",
    "CanInspect", "NotifyInspect", "ClearInspectPlayer", "InspectUnit", "UnitIsPlayer",
    "GetInspectSpecialization", "C_PaperDollInfo.GetInspectItemLevel", "C_Timer.After",
    "GetInventoryItemID", "GetInventoryItemTexture", "UnitExists",
}
Probe.LOOKS_FRAMES = { "DressUpFrame", "InspectFrame", "CharacterModelScene", "CharacterModelFrame" }
Probe.MODEL_METHODS = { "SetUnit", "TryOn", "Undress", "Dress", "SetRotation", "GetModelFileID",
    "SetPortraitZoom", "SetCamDistanceScale", "SetSheathed", "SetAnimation", "RefreshUnit" }
Probe.ACTOR_METHODS = { "SetModelByUnit", "TryOn", "Dress", "Undress", "SetYaw", "GetModelFileID" }

local function Call(object, method, ...)
    if type(object) ~= "table" and type(object) ~= "userdata" then return false, "no object" end
    local ok, fn = pcall(function() return object[method] end)
    if not ok or type(fn) ~= "function" then return false, "no " .. method end
    return pcall(fn, object, ...)
end

local function Methods(object, names)
    local has, lacks = {}, {}
    for _, name in ipairs(names) do
        local ok, fn = pcall(function() return object[name] end)
        if ok and type(fn) == "function" then has[#has + 1] = name else lacks[#lacks + 1] = name end
    end
    return ("has %s; lacks %s"):format(#has > 0 and table.concat(has, ", ") or "none",
        #lacks > 0 and table.concat(lacks, ", ") or "nothing")
end

local function Text(ok, ...)
    if not ok then return "raised: " .. tostring((...)) end
    local parts = {}
    for i = 1, select("#", ...) do
        local okText, text = pcall(tostring, (select(i, ...)))
        parts[i] = okText and text or "(secret)"
    end
    return #parts > 0 and table.concat(parts, ", ") or "nothing"
end

--- A worn item to try on: chest, then legs, main hand, head.
local function WornLink()
    if not Has("GetInventoryItemLink") then return nil end
    for _, slot in ipairs({ 5, 7, 16, 1 }) do
        local ok, link = pcall(GetInventoryItemLink, "player", slot)
        if ok and type(link) == "string" then return link end
    end
end

--- How many of the unit's 19 gear slots give a link, and the first one.
local function CountLinks(unit)
    if not Has("GetInventoryItemLink") then return 0, nil, "no GetInventoryItemLink" end
    local count, first, raised = 0, nil, 0
    for slot = 1, 19 do
        local ok, link = pcall(GetInventoryItemLink, unit, slot)
        if not ok then
            raised = raised + 1
        elseif type(link) == "string" then
            count = count + 1
            first = first or link
        end
    end
    return count, first, raised > 0 and (raised .. " raised") or nil
end

--- What the unit's 19 gear slots give: links, item IDs and icons, since a
--- client may hand out an ID or icon before (or instead of) a link.
local function GearSummary(unit)
    local links, first, note = CountLinks(unit)
    local ids, icons, firstID = 0, 0, nil
    for slot = 1, 19 do
        if Has("GetInventoryItemID") then
            local ok, id = pcall(GetInventoryItemID, unit, slot)
            if ok and type(id) == "number" and id > 0 then ids = ids + 1; firstID = firstID or id end
        end
        if Has("GetInventoryItemTexture") then
            local ok, icon = pcall(GetInventoryItemTexture, unit, slot)
            if ok and icon then icons = icons + 1 end
        end
    end
    local name = type(first) == "string" and (first:match("%[(.-)%]") or first) or "none"
    return ("links %d, item IDs %d, icons %d of 19; first link %s, first ID %s%s"):format(
        links, ids, icons, name, tostring(firstID or "none"), note and (", " .. note) or ""), first
end

local function Plain(link)
    return type(link) == "string" and (link:match("%[(.-)%]") or link) or "none"
end

--- Makes a model frame once and keeps it, so running the probe again does
--- not leave more frames behind. Hidden from sight: 1 pixel and see-through.
function Probe:LooksFrame(kind)
    self.looksFrames = self.looksFrames or {}
    local made = self.looksFrames[kind]
    if made then return true, made end
    local ok, frame = pcall(CreateFrame, kind, nil, UIParent)
    if not ok or not frame then return false, frame end
    pcall(frame.SetSize, frame, 1, 1)
    pcall(frame.SetAlpha, frame, 0)
    pcall(frame.SetPoint, frame, "TOPLEFT", UIParent, "TOPLEFT", -10, 10)
    self.looksFrames[kind] = frame
    return true, frame
end

--- Starts the check: makes and dresses the models, asks to inspect the
--- target, then reports after LOOKS_WAIT seconds.
function Probe:Looks()
    local found = { started = {} }
    self.looks = found
    local link = WornLink()
    found.link = link

    for _, kind in ipairs({ "DressUpModel", "PlayerModel" }) do
        local ok, frame = self:LooksFrame(kind)
        local entry = { made = ok, frame = ok and frame or nil, err = not ok and tostring(frame) or nil }
        if ok then
            pcall(frame.Show, frame)
            entry.methods = Methods(frame, self.MODEL_METHODS)
            entry.setUnit = Text(Call(frame, "SetUnit", "player"))
            if kind == "DressUpModel" then
                entry.undress = Text(Call(frame, "Undress"))
                entry.tryOn = link and Text(Call(frame, "TryOn", link)) or "no worn item to try"
            end
        end
        found[kind] = entry
    end

    local okScene, scene = self:LooksFrame("ModelScene")
    local sceneEntry = { made = okScene, err = not okScene and tostring(scene) or nil }
    if okScene then
        pcall(scene.Show, scene)
        local okActor, actor = Call(scene, "CreateActor")
        if okActor and actor then
            sceneEntry.actor = actor
            sceneEntry.methods = Methods(actor, self.ACTOR_METHODS)
            sceneEntry.setUnit = Text(Call(actor, "SetModelByUnit", "player"))
            sceneEntry.tryOn = link and Text(Call(actor, "TryOn", link)) or "no worn item to try"
        else
            sceneEntry.actorErr = Text(okActor, actor)
        end
    end
    found.ModelScene = sceneEntry

    -- The target: a player, which class, and can we inspect them.
    local target = {}
    if Has("UnitIsPlayer") then
        local ok, isPlayer = pcall(UnitIsPlayer, "target")
        target.isPlayer = ok and isPlayer == true
        target.read = ok
    end
    if target.isPlayer then
        if Has("UnitClass") then
            local okMine, mineFile = pcall(function() return select(2, UnitClass("player")) end)
            local okTheirs, theirFile = pcall(function() return select(2, UnitClass("target")) end)
            target.sameClass = okMine and okTheirs and mineFile ~= nil and mineFile == theirFile
            target.class = okTheirs and tostring(theirFile) or "unreadable"
        end
        if Has("CanInspect") then
            target.canInspect = Text(pcall(CanInspect, "target"))
        end
        target.gearBefore = GearSummary("target")
        if Has("NotifyInspect") then
            ns.RegisterEvent(self, "INSPECT_READY", function(_, _, guid)
                found.inspectReady = Text(true, guid)
                -- Read right away too: another addon may let go of the
                -- inspect before the report runs.
                found.gearAtReady = GearSummary("target")
            end)
            target.notify = Text(pcall(NotifyInspect, "target"))
        end
    end
    found.target = target
    if Has("IsInInstance") then found.instance = Text(pcall(IsInInstance)) end

    ns.Print("probe looks: checking, the report comes in a moment.")
    local function Report() ns.KeepCheck("probe looks", Probe.LooksReport, Probe) end
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(self.LOOKS_WAIT, Report)
    else
        Report()
    end
end

--- The report, once the models had time to load and the inspect to answer.
function Probe:LooksReport()
    local found = self.looks or {}
    ns.Print("probe looks: Try It On and Another Player's Gear")

    local present, missing = {}, {}
    for _, name in ipairs(self.LOOKS_CALLS) do
        if Has(name) then present[#present + 1] = name else missing[#missing + 1] = name end
    end
    Line("looks has", #present > 0 and table.concat(present, ", ") or "none of them")
    Line("looks missing", #missing > 0 and table.concat(missing, ", ") or "nothing")
    local frames = {}
    for _, name in ipairs(self.LOOKS_FRAMES) do
        frames[#frames + 1] = name .. (rawget(_G, name) ~= nil and " yes" or " no")
    end
    Line("game frames", table.concat(frames, ", "))
    Line("worn item tried", Plain(found.link))

    for _, kind in ipairs({ "DressUpModel", "PlayerModel" }) do
        local entry = found[kind] or {}
        if not entry.made then
            Line(kind, "could not be made: " .. tostring(entry.err))
        else
            Line(kind, "made; " .. entry.methods)
            Line("  SetUnit player", entry.setUnit)
            if entry.undress then Line("  Undress", entry.undress) end
            if entry.tryOn then Line("  TryOn", entry.tryOn) end
            -- A model file means a body loaded; 0 or nil means nothing drew.
            Line("  model file", Text(Call(entry.frame, "GetModelFileID")))
            pcall(entry.frame.Hide, entry.frame)
        end
    end

    local scene = found.ModelScene or {}
    if not scene.made then
        Line("ModelScene", "could not be made: " .. tostring(scene.err))
    elseif not scene.actor then
        Line("ModelScene", "made, but no actor: " .. tostring(scene.actorErr))
    else
        Line("ModelScene", "made, actor " .. scene.methods)
        Line("  SetModelByUnit", scene.setUnit)
        Line("  TryOn", scene.tryOn)
        Line("  model file", Text(Call(scene.actor, "GetModelFileID")))
    end
    if self.looksFrames and self.looksFrames.ModelScene then
        pcall(self.looksFrames.ModelScene.Hide, self.looksFrames.ModelScene)
    end

    local target = found.target or {}
    if not target.isPlayer then
        Line("inspect", target.read == false and "target not readable"
            or "no player targeted (target a player of your class and run it again)")
    else
        Line("target", ("player, class %s, %s"):format(tostring(target.class),
            target.sameClass and "same class as you" or "not your class"))
        Line("  CanInspect", target.canInspect or "no CanInspect")
        Line("  NotifyInspect", target.notify or "no NotifyInspect")
        Line("  inspect ready", found.inspectReady or "no answer in " .. self.LOOKS_WAIT .. " seconds")
        Line("  gear before", target.gearBefore or "not read")
        Line("  gear at ready", found.gearAtReady or "no answer")
        local summary, first = GearSummary("target")
        Line("  gear after", summary)
        Line("  target still there", Has("UnitExists") and Text(pcall(UnitExists, "target")) or "no UnitExists")
        if Has("C_PaperDollInfo.GetInspectItemLevel") then
            Line("  their item level", Text(pcall(C_PaperDollInfo.GetInspectItemLevel, "target")))
        end
        if first then
            local stats = self:ItemStats(first)
            Line("  their stats read", stats and next(stats) and "yes" or "no")
        end
        if Has("GetInspectSpecialization") then
            Line("  their spec", Text(pcall(GetInspectSpecialization, "target")))
        end
        ns.UnregisterEvent(self, "INSPECT_READY")
        -- Let go of the inspect, unless the game's own inspect window is open.
        local inspect = rawget(_G, "InspectFrame")
        local shown = inspect and select(2, pcall(inspect.IsShown, inspect))
        if not shown and Has("ClearInspectPlayer") then pcall(ClearInspectPlayer) end
    end
    Line("in instance", found.instance or "unknown")
end

ns.RegisterHiddenCommand("probe", function(rest)
    if (rest or ""):lower():match("^%s*looks") then
        Probe:Looks()
        return
    end
    ns.KeepCheck("probe", Probe.Run, Probe)
end)
