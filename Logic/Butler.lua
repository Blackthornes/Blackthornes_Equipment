-- Blackthornes Equipment -- Logic/Butler.lua
-- What Equipment says about one carried item, for Blackthornes Butler, which
-- tells the player what to do with each thing in the bags.
--
-- The one call Butler makes here, inside a pcall and read only:
--
--   _G.BlackthornesEquipment.Butler:Advise(link [, bag, slot])
--
-- It answers what the bags already show: the green arrow
-- (Compare:JudgeCarried, Compare.WearableUpgrade), the gold sell coin
-- (BagIcons:Sells) and the tools that never get one (BagIcons.IsTool), so
-- Butler and the bags cannot disagree. Keep the name, the fields and their
-- meaning stable; see CLAUDE.md ("What Butler calls here").
--
-- Butler asks once per bag item when it judges the bags, so a burst of a
-- hundred calls. Each one only reads: no bag scan, no list rebuilt, nothing
-- on a timer. Anything that is not gear is turned away after two cheap item
-- calls, and scores, sell prices and tools are kept per link where the bag
-- icons keep them.

local _, ns = ...

local Butler = ns.NewModule("Butler")

local Items = ns.Items
local Compare = ns.Compare

-- Read by Butler: Advise gives `noUse` (2026-12-23). Never rename it.
Butler.SAYS_NO_USE = true

-- What GetItemInfoInstant gives an item that is never worn.
local NOT_WORN = { [""] = true, INVTYPE_NON_EQUIP = true, INVTYPE_NON_EQUIP_IGNORE = true }
-- A fishing pole is kept to use, like the tools (the bag coin skips it too).
local CLASS_WEAPON, FISHING_POLE = 2, 20

--- A link or item string to judge, from a link or an item ID.
local function LinkOf(item)
    if type(item) == "number" then return ("item:%d"):format(item) end
    return Items.PlainLink(item)
end

--- The size of an upgrade as a whole percent, or nil when there is nothing
--- to measure it against (an empty slot, a worn piece that scores nothing).
local function Gain(result)
    if type(result.percent) ~= "number" then return nil end
    return math.floor(result.percent + 0.5)
end

-- The slots a weapon, a shield or a held piece goes in.
local HAND_LOCS = { INVTYPE_2HWEAPON = true, INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true,
    INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true }

--- Is it sure that nobody wants this gear? BagIcons:NoUse reads what is
--- worked out now, and the sell coin comes and goes with it. Butler sells
--- the gear, so whatever can't be told now is no answer: who is playing (then
--- the bank and the other characters can't be read), the backup weapon set,
--- and the Off Spec. Nor the Main Spec's pieces Switch Gear will put back on.
--- A second answer, true, when it only waits on gear still loading.
local function Sure(link, info)
    if not (ns.Alts and ns.Alts.PlayerGUID()) then return false end
    local Backup, OffSpec = ns.BackupWeapons, ns.OffSpec
    local back, key = ns.charDB and ns.charDB.swapBack, Items.SteadyKey(link)
    for _, piece in pairs(type(back) == "table" and back or {}) do
        if type(piece) == "string" and Items.SteadyKey(piece) == key then return false end
    end
    if Backup and HAND_LOCS[info.equipLoc] then
        local unsure, loading = Backup:Unsure()
        if unsure then return false, loading end
    end
    if not OffSpec then return true end
    local wants, loading = OffSpec:MayWant(link)
    return not wants, loading
end

local function Read(item, bag, slot)
    local link = LinkOf(item)
    if not link then return nil end

    local BagIcons = ns.BagIcons
    local id = tonumber(link:match("item:(%d+)"))
    local knownTool = id ~= nil and BagIcons.TOOLS[id] == true

    -- The cheap check first: not gear, and not a tool, says nothing.
    local info = Items:Info(link)
    local worn = info ~= nil and not NOT_WORN[info.equipLoc]
    if not worn then
        if knownTool then return { tool = true, sell = false } end
        return nil
    end

    local result = Compare:JudgeCarried(link)
    -- Gear that is a tool only by its tooltip counts while this class
    -- could wear it (BagIcons.KeptTool); a plate helm with Mining on it is
    -- gear to a mage.
    local tool = knownTool
        or (info.classID == CLASS_WEAPON and info.subclassID == FISHING_POLE)
        or BagIcons.KeptTool(link, result)
    if type(result) ~= "table" and not tool then return nil end

    local advice = { tool = tool, sell = false }
    if type(result) == "table" and result.verdict == "upgrade" then
        advice.upgrade = (Compare.WearableUpgrade(result) and not result.skill) and "now" or "later"
        advice.gain = Gain(result)
    end
    -- No way this class ever wears it (BagIcons.NeverWears).
    if BagIcons.NeverWears(result) then advice.never = true end
    if not tool then
        -- Judged, and no use here, whatever Sell Coins says: Butler sells
        -- common gear drops on it (2026-12-23).
        local noUse = BagIcons:NoUse(bag, slot, link, result) == true
        advice.sell = BagIcons:Sells(bag, slot, link, result, noUse) == true
        -- A piece of the backup weapon set (Logic/BackupWeapons.lua): kept,
        -- never sold, broken or mailed away (the owner, 2026-11-27).
        local Backup = ns.BackupWeapons
        if Backup and not advice.upgrade and Backup:InSet(link) then
            advice.backup, advice.sell = true, false
        end
        -- A piece of the Off Spec's outfit (Logic/OffSpec.lua): kept like
        -- the backup set. A Discord report on 2.5.0: Off Spec boots taken
        -- as a quest reward went under Butler's Look at it.
        local OffSpec = ns.OffSpec
        if OffSpec and not advice.upgrade and not advice.backup and OffSpec:On() and OffSpec:InOutfit(link) then
            advice.offSpec, advice.sell = true, false
        end
        -- No use to the character playing: is it an upgrade for another?
        if not advice.upgrade and not advice.backup and not advice.offSpec
            and type(result) == "table" and ns.Alts then
            local alt, loading = ns.Alts:BestFor(link, bag, slot)
            -- Another character's gear still loading: it may need this.
            if noUse and loading then noUse, advice.loading = false, true end
            if alt then advice.alt = { key = alt.key, gain = alt.gain, level = alt.level, have = alt.have } end
        end
        if noUse then
            local sure, loading = Sure(link, info)
            if sure then advice.noUse = true elseif loading then advice.loading = true end
        end
    end
    return advice
end

--- What Equipment says about one carried item.
-- `item` is an item link (or an item ID). `bag` and `slot`, when given, say
-- where it is carried, so soulbound green and better gear can be told apart
-- for the sell coin; without them that gear never gets `sell`.
-- @return nil for anything that is not gear (or not loaded yet), else a table:
--   upgrade  "now" (the bag arrow shows), "later" (an upgrade waiting on a
--            level or on training), or nil
--   gain     the upgrade's size as a whole percent, or nil
--   sell     true when the bag's sell coin would show on it
--   noUse    true when the gear was judged and is no use to the character
--            playing (BagIcons:NoUse): as `sell`, but whatever Sell Coins is
--            set to and whatever its quality or price. Missing means it is
--            useful, was not judged, or can't be told now (Sure, above),
--            never "no use". `alt` can stand beside it. Butler.SAYS_NO_USE tells Butler this field is here
--   loading  true when `noUse` is missing only because gear it leans on is
--            still loading: ask again in a moment
--   never    true when this class can never wear it (other classes only,
--            or an armor or weapon kind it never learns)
--   tool     true for gathering and profession tools and fishing poles,
--            kept to use and never sold; gear that is a tool only by its
--            tooltip counts while this class could wear it
--   backup   true for a piece of the backup weapon set (Backup:InSet):
--            keep it; never sold, broken or mailed away; never with `alt`
--   offSpec  true for a piece of the Off Spec's outfit (OffSpec:InOutfit),
--            while an Off Spec is picked: kept the same as `backup`
--   alt      when it is no upgrade here but is for another of the player's
--            characters on this realm and side (Alts:BestFor): { key (that
--            character's GUID), gain (whole percent, nil for an empty
--            slot), level (when it waits on that character's level), have
--            (the level that character was when last played) }
-- Never raises.
function Butler:Advise(item, bag, slot)
    local ok, advice = pcall(Read, item, bag, slot)
    if ok then return advice end
    return nil
end

--- What each of the player's characters wears, for Butler's search
--- (2026-11-26): counted in All Characters as "worn". Read from the notes
--- each character keeps of itself (Alts, `characterGear`), as last played.
-- @return { { key (GUID), worn = { [itemID] = count }, at } }, one per
--   character with a note; Butler keeps only those on its realm and side.
--   Fresh tables each time. Never raises; nil when anything goes wrong.
function Butler:Worn()
    local ok, list = pcall(function()
        local out = {}
        local notes = ns.Alts and ns.Alts:Notes() or {}
        for key, note in pairs(notes) do
            if type(key) == "string" and type(note) == "table" and type(note.worn) == "table" then
                local worn = {}
                for _, link in pairs(note.worn) do
                    local id = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
                    if id then worn[id] = (worn[id] or 0) + 1 end
                end
                out[#out + 1] = { key = key, worn = worn, at = type(note.at) == "number" and note.at or nil }
            end
        end
        return out
    end)
    if ok then return list end
    return nil
end
