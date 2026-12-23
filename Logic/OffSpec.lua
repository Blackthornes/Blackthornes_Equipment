-- Blackthornes Equipment -- Logic/OffSpec.lua
-- Main Spec and Off Spec (the owner said build it from the mockup,
-- 2026-11-25).
--
-- A player who fights alone as one spec and tanks or heals in dungeons as
-- another picks an Off Spec beside the Main Spec. The Main Spec is the old
-- "Judge Gear As" pick (`charDB.spec`, never renamed). The Off Spec is saved
-- per character as `charDB.offSpec` (never rename it) and starts on None:
-- with None nothing here runs.
--
-- Gear is judged for the Off Spec by setting two things for a moment:
--   Weights.judgeAs  the spec Weights:CurrentSpec answers with, so every
--                    weights table, the hit cap and the Protection
--                    no-two-hander rule follow the Off Spec;
--   Items.wornAs     what Items:Equipped answers with: the best piece the
--                    character owns for the Off Spec in each slot, worn or
--                    in the bags (the outfit). So a gain is measured against
--                    that, and a tank set carried in the bags counts.
-- The finder keeps a second set of verdicts for the Off Spec, swapped in
-- with them (Finder:SwapJudging). Enter and Leave always pair up; a scan
-- sliced over frames leaves before each pause and enters again after, so
-- nothing else ever sees the Off Spec. The worker settles any left open by
-- an error (Worker's Pump calls Settle).
--
-- What stays on the Main Spec: putting gear on (Logic/Wear.lua), the upgrade
-- quest, the small panel, Upgrade Done!, the character sheet's arrows, and
-- every answer Tradeskills and Butler ask for.

local _, ns = ...

local OffSpec = ns.NewModule("OffSpec")

local Items = ns.Items
local Weights = ns.Weights

local FIRST_BAG, LAST_BAG = 0, 4
-- An outfit with a piece whose stats were not in yet is made again after
-- this many seconds, not on every call.
local PARTIAL_WAIT = 2

local depth = 0
local saved = {}
-- True while an outfit or the Main Spec's stand-ins are made: they read
-- the gear really worn (Items:Equipped asks OffSpec:MainStandIns).
local making = false
-- Kept outfits by spec, the Off Spec's and the Main Spec's (for Switch
-- Gear, Logic/SwitchGear.lua):
-- [spec] = { key, slots = { [slot] = link or false }, owned = { [link] = true }, partial, at }
local outfits = {}
-- The Main Spec's stand-ins, kept: { key, slots = { [slot] = link or false } or nil }
local standIn

local function Now()
    local clock = rawget(_G, "GetTime")
    if type(clock) ~= "function" then return 0 end
    local ok, now = pcall(clock)
    return ok and type(now) == "number" and now or 0
end

--------------------------------------------------------------------------------
-- The pick
--------------------------------------------------------------------------------

--- The Off Spec judged for this character, or nil for None. A pick the
--- class has no weights for counts as None.
---
--- With the Main Spec on Auto, talents moved into the Off Spec's tree make
--- the two the same (a Resto and Feral druid who goes Feral). The Off Spec
--- then judges the spec the Main Spec judged as last (`charDB.lastMainSpec`,
--- never rename it), so both sets are still judged, each against its own
--- gear. With none known yet, or a Main Spec picked by hand as the same
--- spec, it counts as None, so no work is done twice.
function OffSpec:Key()
    local db = ns.charDB
    local key = type(db) == "table" and db.offSpec or nil
    if type(key) ~= "string" then return nil end
    local class = Weights:PlayerClass()
    local specs = class and Weights.SPECS[class]
    if not (specs and specs[key]) then return nil end
    local main, why = Weights:MainSpec()
    if key ~= main then
        if main and specs[main] and db.lastMainSpec ~= main then db.lastMainSpec = main end
        return key
    end
    if why == "picked" then return nil end
    local last = db.lastMainSpec
    if type(last) == "string" and last ~= main and specs[last] then return last end
    return nil
end

--- Is an Off Spec picked?
function OffSpec:On()
    return self:Key() ~= nil
end

--- The Off Spec's name ("Protection"), or nil for None.
function OffSpec:Name()
    local key = self:Key()
    if not key then return nil end
    return Weights:SpecName(Weights:PlayerClass(), key)
end

--- Pick the Off Spec: a spec key, or nil / "none" for None.
function OffSpec:Set(key)
    local db = ns.charDB
    if type(db) ~= "table" then return end
    if key == "none" or key == "" then key = nil end
    if db.offSpec == key then return end
    db.offSpec = key
    self:Forget()
    -- Every list and arrow can change with it.
    Weights:Changed()
end

--------------------------------------------------------------------------------
-- The outfit: the best piece owned for the Off Spec in each slot
--------------------------------------------------------------------------------

--- Forget the outfit (bags, gear worn, level or weights changed).
function OffSpec:Forget()
    outfits = {}
    standIn = nil
end

local function Score(link, weights)
    local ok, score = pcall(ns.Compare.ScoreOf, ns.Compare, link, weights)
    if ok then return score end
    return nil
end

-- Can the Off Spec wear this carried piece now? Judged against what is
-- worn, for the class, level, training and the Protection rule.
local function WearsNow(link)
    local ok, result = pcall(ns.Compare.Judge, ns.Compare, link)
    if not ok or type(result) ~= "table" then return nil end
    if result.verdict == "cantuse" or result.level or result.train or result.skill then return false end
    return true
end

local function Better(a, b)
    if not b then return true end
    return (a.score or 0) > (b.score or 0)
end

--- The gear in this character's bank, as its note kept it the last time
--- the bank was open (Logic/Alts.lua). Never another character's.
--- Inside a dungeon the GUID can be a secret value: then nothing is read.
local function BankLinks()
    local list = {}
    pcall(function()
        local Alts = ns.Alts
        local me = Alts and Alts.PlayerGUID()
        if type(me) ~= "string" then return end
        local note = Alts:Notes()[me]
        local bank = type(note) == "table" and type(note.bank) == "table" and note.bank or {}
        for _, entry in ipairs(bank) do
            local link = type(entry) == "table" and entry.link or entry
            if type(link) == "string" then list[#list + 1] = link end
        end
    end)
    return list
end

--- Work the outfit out. Must run with Weights.judgeAs set and Items.wornAs
--- not set. With `only` (the pieces worn before, SwitchGear:WornOnce), a
--- piece in the bags or bank counts only when it is listed there; what is
--- worn always counts.
local function MakeOutfit(weights, only)
    local Compare = ns.Compare
    local SLOTS = Compare.SLOTS
    -- The spec judged as now: the Off Spec inside Enter, else the Main.
    local shieldTank = Weights:ShieldTank(Weights:PlayerClass(), (Weights:CurrentSpec()))
    local canDual = Weights:CanDualWield(Weights:PlayerClass(), Items:PlayerLevel())
    local slots, owned, partial, loading = {}, {}, false, false
    -- `loading`: the client lacks one of them. `partial` is also gear it has
    -- that can't be scored.

    -- Every piece owned, worn first, then the bags.
    local pieces = {}
    for slot = 1, 19 do
        local link = Items:Equipped(slot)
        if link then pieces[#pieces + 1] = { link = link, worn = slot } end
    end
    for bag = FIRST_BAG, LAST_BAG do
        for bagSlot = 1, Items:BagSize(bag) do
            local link = Items:InBag(bag, bagSlot)
            if link then pieces[#pieces + 1] = { link = link, where = bag * 100 + bagSlot } end
        end
    end
    -- And this character's bank (a Discord report on 2.1.1): a set kept
    -- there to free bag space is still the set, so gear is measured against
    -- it. Switch Gear only puts on what the bags carry. A piece already
    -- worn or carried (taken out while the bank was open) counts once.
    local have = {}
    for _, piece in ipairs(pieces) do have[piece.link] = true end
    for index, link in ipairs(BankLinks()) do
        if not have[link] then
            have[link] = true
            pieces[#pieces + 1] = { link = link, where = 100000 + index, banked = true }
        end
    end

    if only then
        local kept = {}
        for _, piece in ipairs(pieces) do
            if piece.worn or ns.SwitchGear.WasWorn(only, piece.link) then kept[#kept + 1] = piece end
        end
        pieces = kept
    end

    local best = {}  -- [slot] = { piece, ... } best first, for pairs two
    local mains, offs, twoHands = {}, {}, {}
    for _, piece in ipairs(pieces) do
        local info = Items:Info(piece.link)
        local fits = info and SLOTS[info.equipLoc]
        if not info then loading = true end
        if fits then
            local wears = piece.worn and true or WearsNow(piece.link)
            if wears == nil then partial, loading = true, loading or not Items:Whole(piece.link) end
            local score = wears and Score(piece.link, weights)
            if wears and not score then
                partial, loading = true, loading or not Items:Whole(piece.link)
                -- A worn piece keeps its place while its stats load.
                if piece.worn then score = 0 end
            end
            if wears and score then
                piece.score, piece.loc = score, info.equipLoc
                local loc = info.equipLoc
                if fits[1] == 16 or fits[1] == 17 then
                    if loc == "INVTYPE_2HWEAPON" then
                        if not shieldTank then twoHands[#twoHands + 1] = piece end
                    else
                        if loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONMAINHAND" then
                            mains[#mains + 1] = piece
                        end
                        if loc == "INVTYPE_SHIELD" or loc == "INVTYPE_HOLDABLE"
                            or (canDual and (loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONOFFHAND")) then
                            -- A weapon in the off hand deals half its damage
                            -- (bug pass, 2026-11-28), as Logic/BackupWeapons.lua
                            -- counts it.
                            piece.offScore = score - (Compare:OffHandCut(piece.link, weights) or 0)
                            offs[#offs + 1] = piece
                        end
                    end
                else
                    local list = best[fits[1]] or {}
                    best[fits[1]] = list
                    list[#list + 1] = piece
                end
            end
        end
    end

    local function Sort(list)
        table.sort(list, function(a, b)
            if (a.score or 0) ~= (b.score or 0) then return (a.score or 0) > (b.score or 0) end
            -- What is worn wins a tie, so nothing swaps for no gain.
            if (a.worn ~= nil) ~= (b.worn ~= nil) then return a.worn ~= nil end
            return (a.where or a.worn or 0) < (b.where or b.worn or 0)
        end)
        return list
    end

    for first, list in pairs(best) do
        Sort(list)
        slots[first] = list[1].link
        if first == 11 or first == 13 then
            -- The second ring or trinket: the next best that isn't the same
            -- piece (a link worn twice is two pieces, two worn slots).
            local second
            for index = 2, #list do
                local piece = list[index]
                if piece ~= list[1] then second = piece break end
            end
            slots[first + 1] = second and second.link or false
        end
    end

    -- The hands: the best two-hander alone, or the best main hand and off
    -- hand together, whichever scores more.
    Sort(mains)
    Sort(twoHands)
    -- The off hands by what they are worth there.
    table.sort(offs, function(a, b)
        local x, y = a.offScore or a.score or 0, b.offScore or b.score or 0
        if x ~= y then return x > y end
        if (a.worn ~= nil) ~= (b.worn ~= nil) then return a.worn ~= nil end
        return (a.where or a.worn or 0) < (b.where or b.worn or 0)
    end)
    local main, off, pair = nil, nil, -1
    for _, first in ipairs(#mains > 0 and mains or { false }) do
        local partner
        for _, piece in ipairs(offs) do
            if piece ~= first then partner = piece break end
        end
        local sum = (first and first.score or 0) + (partner and (partner.offScore or partner.score) or 0)
        if sum > pair then main, off, pair = first or nil, partner, sum end
    end
    local two = twoHands[1]
    if two and (not (main or off) or two.score > pair) then
        slots[16], slots[17] = two.link, false
    else
        slots[16] = main and main.link or false
        slots[17] = off and off.link or false
    end

    for slot = 1, 19 do
        if slots[slot] == nil then slots[slot] = Items:Equipped(slot) or false end
        if slots[slot] then owned[slots[slot]] = true end
    end
    return slots, owned, partial, loading
end

--- What the outfit was made from: worn gear, bags, level, weights, spec.
local function OutfitKey(spec)
    local parts = { spec, tostring(Weights.generation or 0), tostring(Items:PlayerLevel() or 0),
        Items:WornSignature() }
    for bag = FIRST_BAG, LAST_BAG do
        for bagSlot = 1, Items:BagSize(bag) do
            parts[#parts + 1] = Items.LinkKey(Items:InBag(bag, bagSlot)) or "-"
        end
    end
    parts[#parts + 1] = "bank"
    for _, link in ipairs(BankLinks()) do parts[#parts + 1] = Items.LinkKey(link) or link end
    return table.concat(parts, ";")
end

--- The outfit for the spec judged as now (Weights.judgeAs set), kept until
--- something it was made from changes.
local function Count(set)
    local n = 0
    if type(set) == "table" then for _ in pairs(set) do n = n + 1 end end
    return n
end

local function OutfitNow(spec, only)
    local outfit = outfits[spec]
    local now = Now()
    -- With no clock (the tests) every call checks the key; in the game one
    -- frame's calls share one check.
    local timed = now > 0
    if outfit and outfit.spec == spec and (not outfit.partial or (timed and now - outfit.at < PARTIAL_WAIT))
        and ((timed and outfit.checkedAt == now)
            or outfit.key == OutfitKey(spec) .. (only and (";known" .. Count(only)) or "")) then
        outfit.checkedAt = now
        return outfit
    end
    local weights = Weights:ForPlayer()
    if not weights then return nil end
    local slots, owned, partial, loading = MakeOutfit(weights, only)
    outfit = { spec = spec, key = OutfitKey(spec) .. (only and (";known" .. Count(only)) or ""), slots = slots, owned = owned, partial = partial, loading = loading,
        at = now, checkedAt = now }
    outfits[spec] = outfit
    return outfit
end

local function Outfit(spec, only)
    local was = making
    making = true
    local ok, made = pcall(OutfitNow, spec, only)
    making = was
    if not ok then error(made, 0) end
    return made
end

--- The outfit's piece in each slot, { [slot] = link or false }, or nil for
--- None. For the tests and the probe.
function OffSpec:Outfit()
    local key = self:Key()
    if not key then return nil end
    local made
    self:Run(function() made = outfits[key] and outfits[key].slots end)
    return made
end

--- The Main Spec's outfit, made the same way: the best piece owned for the
--- Main Spec in each slot, worn or in the bags. For Switch Gear's way back
--- when it kept no note of what was worn. Nil while judging for the Off
--- Spec, or for a class with no weights.
function OffSpec:MainOutfit()
    if depth > 0 then return nil end
    local main = Weights:MainSpec()
    if not main then return nil end
    local keptJudge, keptWorn = Weights.judgeAs, Items.wornAs
    Weights.judgeAs, Items.wornAs = nil, nil
    local ok, made = pcall(Outfit, "main:" .. main)
    Weights.judgeAs, Items.wornAs = keptJudge, keptWorn
    if not ok then
        ns.Debug("offspec:", tostring(made))
        return nil
    end
    return made and made.slots or nil
end

--- Is this carried link one of the outfit's pieces?
function OffSpec:InOutfit(link)
    if not (link and self:On()) then return false end
    self:Run(function() end)
    local plain = Items.PlainLink(link)
    local outfit = outfits[self:Key()]
    return outfit ~= nil and outfit.owned ~= nil and plain ~= nil and outfit.owned[plain] == true
end

--- Might the Off Spec still want this carried link? An upgrade for it now
--- or later (a level or training to wait on), or it can't be told yet: the
--- link or a piece of the outfit is still loading. For Butler, which must
--- not take a piece missing from the outfit for one there is no use for. A
--- second answer, true, when loading is the reason.
function OffSpec:MayWant(link)
    if not self:On() then return false end
    local ok, result = pcall(self.Judge, self, link, true)
    if ok and type(result) == "table" and result.verdict == "upgrade" then return true end
    local outfit = outfits[self:Key()]
    local loading = outfit ~= nil and outfit.loading == true
    return loading or not ok or type(result) ~= "table" or outfit == nil, loading
end

--------------------------------------------------------------------------------
-- The Main Spec's gear while the Off Spec's is on
--------------------------------------------------------------------------------
-- With the Off Spec's gear on, the Main Spec is judged against its own
-- gear, not the gear worn (a Discord report on 2.0.2: the Main Spec's set
-- in the bags showed as nine upgrades). In each slot where the Main Spec
-- wants another piece than the one worn, Items:Equipped
-- answers with the Main Spec's piece: the best one owned for it that this
-- character has worn before (SwitchGear:WornOnce), worn, carried or banked.
-- So a new Main Spec piece that lands in the bags is still an upgrade. Like
-- a fishing pole in hand, the weapons from before stand in. Nothing is
-- saved.
--
-- Never Switch Gear's note alone (a Discord report on 2.7.0): a druid who
-- swaps sets with the game's own gear sets kept a note from an old swap,
-- so a chest for the Resto set was measured against an old Resto chest
-- (+62%) while the Feral set was on, and was 2% worse once the Resto set
-- was on.

local PAIRED = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }

--- The pieces this character has worn (Logic/SwitchGear.lua, WornOnce).
local function Known(...)
    local switch = ns.SwitchGear
    if not (switch and switch.WornOnce) then return nil end
    local ok, known = pcall(switch.WornOnce, switch, ...)
    return ok and type(known) == "table" and known or nil
end

--- What the stand-ins are made from: the pick, the outfits' and the pieces
--- worn before.
local function StandInKey(off, main)
    -- Read as kept, so the first list is still made with the outfits.
    local db = ns.charDB
    local parts = { off, main, OutfitKey(off), tostring(Count(type(db) == "table" and db.wornOnce)) }
    return table.concat(parts, ";")
end

--- The outfit for `spec` (the Off Spec's or "main:" .. the Main Spec's),
--- made as Enter would make it but without swapping the finder.
local function OutfitFor(spec, judgeAs, only)
    local keptJudge, keptWorn = Weights.judgeAs, Items.wornAs
    Weights.judgeAs, Items.wornAs = judgeAs, nil
    local ok, made = pcall(Outfit, spec, only)
    Weights.judgeAs, Items.wornAs = keptJudge, keptWorn
    if not ok then
        ns.Debug("offspec:", tostring(made))
        return nil
    end
    return made
end

local function MakeStandIns(off, main)
    local offOutfit = OutfitFor(off, off)
    local whole = OutfitFor("main:" .. main, nil)
    if not (offOutfit and whole and offOutfit.owned) then return nil end
    -- The Main Spec's piece in each slot: the best it owns that was worn
    -- before. The first time, what is carried and both outfits count.
    local known = Known(offOutfit.slots, whole.slots)
    local mainOutfit = known and OutfitFor("known:" .. main, nil, known) or whole
    if not mainOutfit then return nil end
    local want = {}
    for slot = 1, 19 do want[slot] = mainOutfit.slots[slot] end
    -- A two-hander wanted leaves the off hand empty.
    local mainHand = want[16] and Items:Info(want[16])
    if mainHand and mainHand.equipLoc == "INVTYPE_2HWEAPON" then want[17] = false end

    local slots, any = {}, false
    for slot = 1, 19 do
        local worn = Items:WornNow(slot)
        local partner = PAIRED[slot]
        -- Every piece worn counts as the Off Spec's here, its gear being on.
        -- Not only the pieces of its outfit: a better Off Spec piece
        -- waiting in the bags takes the worn one's place in the outfit, and
        -- the Main Spec was then weighed against the Off Spec's piece worn,
        -- so every Main Spec piece for that slot showed as better (bug
        -- pass, 2026-12-04).
        if worn then
            if partner then
                -- A ring or trinket: stands in only when neither of the
                -- Main Spec's two is this one; then the one not worn.
                local a, b = want[slot], want[partner]
                if worn ~= a and worn ~= b then
                    local other = Items:WornNow(partner)
                    local pick = (a and a ~= other) and a or ((b and b ~= other) and b or nil)
                    if pick then slots[slot], any = pick, true end
                end
            elseif want[slot] ~= nil and want[slot] ~= worn then
                slots[slot], any = want[slot], true
            end
        end
    end
    -- The off hand follows the main hand: a two-hander standing in empties it.
    if slots[16] and want[17] == false and Items:WornNow(17) then slots[17], any = false, true end
    -- And a one-hander standing in for a two-hander brings the Main Spec's
    -- off-hand piece with it: nothing is worn there to stand in for (bug
    -- pass, 2026-12-01: left out, any two-hander in the bags showed as a
    -- big Main Spec upgrade).
    if slots[16] and type(want[17]) == "string" and not Items:WornNow(17) then slots[17], any = want[17], true end
    return any and slots or nil
end

--- The Main Spec's pieces that stand in for the Off Spec's gear worn,
--- { [slot] = link or false }, or nil when the Main Spec's gear is on, the
--- Off Spec is None, or the Off Spec is being judged.
function OffSpec:MainStandIns()
    if making or depth > 0 then return nil end
    local off = self:Key()
    if not off then return nil end
    local main = Weights:MainSpec()
    if not main then return nil end
    local now = Now()
    if standIn and now > 0 and standIn.checkedAt == now then return standIn.slots end
    making = true
    local ok, slots = pcall(function()
        local key = StandInKey(off, main)
        if standIn and standIn.key == key then return standIn.slots end
        -- Only while the Off Spec's gear counts as on: with the Main Spec's
        -- gear on and one Off Spec piece swapped in by hand, what is worn
        -- is what the Main Spec is judged against.
        local switch = ns.SwitchGear
        local state = switch and switch:State()
        local made = state and state.on == "off" and MakeStandIns(off, main) or nil
        standIn = { key = key, slots = made }
        return made
    end)
    making = false
    if not ok then
        ns.Debug("offspec:", tostring(slots))
        standIn = nil
        return nil
    end
    if standIn then standIn.checkedAt = now end
    return slots
end

Items.mainStandIns = function() return OffSpec:MainStandIns() end

--------------------------------------------------------------------------------
-- Entering and leaving
--------------------------------------------------------------------------------

--- Judge as the Off Spec from here until Leave. `spec` defaults to the
--- saved pick; `real` keeps what is really worn (no outfit). Nested calls
--- count, and only the outermost one changes anything.
function OffSpec:Enter(spec, real)
    depth = depth + 1
    if depth > 1 then return true end
    spec = spec or self:Key()
    saved.judgeAs, saved.wornAs = Weights.judgeAs, Items.wornAs
    Weights.judgeAs = spec
    Items.wornAs = nil
    if spec and not real then
        local ok, made = pcall(Outfit, spec)
        if ok and made then Items.wornAs = made.slots end
    end
    local Finder = ns.Finder
    if Finder and Finder.SwapJudging then Finder:SwapJudging(true) end
    return true
end

function OffSpec:Leave()
    if depth <= 0 then return end
    depth = depth - 1
    if depth > 0 then return end
    local Finder = ns.Finder
    if Finder and Finder.SwapJudging then Finder:SwapJudging(false) end
    Weights.judgeAs, Items.wornAs = saved.judgeAs, saved.wornAs
end

--- Leave every Enter left open (a scan that hit an error mid-slice).
function OffSpec:Settle()
    while depth > 0 do self:Leave() end
end

--- Is the Off Spec being judged right now?
function OffSpec:Inside()
    return depth > 0
end

local function Finish(ok, ...)
    if not ok then
        ns.Debug("offspec:", tostring((...)))
        return nil
    end
    return ...
end

--- Run fn(...) judged as the Off Spec and hand back what it returns.
--- Errors are caught (nil comes back). Never yields.
function OffSpec:Run(fn, ...)
    self:Enter()
    return Finish(self:LeaveWith(pcall(fn, ...)))
end

--- Leave, and hand back what was given.
function OffSpec:LeaveWith(...)
    self:Leave()
    return ...
end

--------------------------------------------------------------------------------
-- Answers
--------------------------------------------------------------------------------

--- An item's verdict for the Off Spec, or nil with None. Measured against
--- the outfit, so a piece of it in the bags is no upgrade: it is the set
--- (a Discord report on 2.0.2: the whole set showed blue arrows).
function OffSpec:Judge(link, carried)
    if not (link and self:On()) then return nil end
    local Compare = ns.Compare
    local judge = carried and Compare.JudgeCarried or Compare.Judge
    return self:Run(judge, Compare, link)
end

--- The Off Spec verdict, only when the item is an upgrade that can be worn
--- now for the Off Spec and not for the Main Spec: the blue arrow. `main`
--- is the Main Spec verdict when the caller has it.
function OffSpec:OnlyUpgrade(link, carried, main)
    if not self:On() then return nil end
    local Compare = ns.Compare
    if main == nil then
        local ok, judged = pcall(carried and Compare.JudgeCarried or Compare.Judge, Compare, link)
        main = ok and judged or nil
    end
    if Compare.WearableUpgrade(main) then return nil end
    local result = self:Judge(link, carried)
    if Compare.WearableUpgrade(result) then return result end
    return nil
end

--- The finder's kept Off Spec verdict for one item, judged now when there
--- is none: (best roll, ok, result), as Finder:JudgeOnce.
function OffSpec:JudgeOnce(itemID)
    local Finder = ns.Finder
    if not (Finder and self:On()) then return nil, false, nil end
    return self:Run(function()
        return Finder:JudgeOnce(Finder:Judged(), itemID)
    end)
end

--- One finder scan for the Off Spec, a slice at a time when `pause` is
--- given (it leaves the Off Spec at each pause and comes back after).
function OffSpec:Build(spec, ahead, pause)
    local Finder = ns.Finder
    if not pause then
        self:Enter(spec)
        local ok, found, why = pcall(Finder.Build, Finder, nil, ahead)
        self:Leave()
        if not ok then
            ns.Debug("offspec:", tostring(found))
            return nil, "error"
        end
        return found, why
    end
    local function Step()
        self:Leave()
        pause()
        self:Enter(spec)
    end
    self:Enter(spec)
    local found, why = Finder:Build(nil, ahead, Step)
    self:Leave()
    return found, why
end

function OffSpec:OnEnable()
    for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP" }) do
        ns.RegisterEvent(self, event, self.Forget)
    end
end
