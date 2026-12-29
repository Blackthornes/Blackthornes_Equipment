-- Blackthornes Equipment -- Logic/BackupWeapons.lua
-- The backup weapon set (the owner said build it from the mockup,
-- 2026-11-26). Many casters carry a one-hander and an off hand in case the
-- pair beats their staff.
--
-- Nothing is picked or saved by the player. While a two-hander is worn,
-- the backup set is the best main hand and the best off hand the character
-- owns (the carried bags, and its bank as last seen open); while a pair is
-- worn, it is the best two-hander owned, unless that is far behind the pair
-- (`Backup.TOO_FAR`). Only gear that can be worn now
-- counts (no level, training or weapon skill to wait on). Main Spec only.
--
-- What it fixes for everyone, with no switch (a wrong number):
--   * A new off hand or one-hander looked at while a two-hander is worn
--     was weighed against the whole two-hander, on its own. Now it is
--     weighed with the best partner owned (`Backup:WithPartner`), for the
--     tooltip ("Main Spec: +5% with ...").
--   * Find Upgrades pairs new pieces with owned ones (Finder:MakePairs reads
--     `Backup:Pieces`).
--   * A piece of the backup set is never offered for sale (BagIcons:Sells,
--     which Butler asks too).
-- Behind "Backup Weapon Set:" (`backupWeapons`, account wide, off unless
-- ticked; never rename it): the card on My Gear (UI/MyGear.lua) and the
-- banner when the backup set starts to beat what is worn.
--
-- Nothing here scans. The pieces are worked out from the bags and the
-- kept bank once, and again only after gear, bags, level or weights change.

local _, ns = ...
local L = ns.L

local Backup = ns.NewModule("BackupWeapons")

local Items = ns.Items
local Weights = ns.Weights
local Compare = ns.Compare

local MAIN_HAND, OFF_HAND = 16, 17
-- Seconds between the main hand and the off hand going on.
Backup.SETTLE = 0.4
-- How many of each kind are kept, so a piece looked at can skip itself.
local KEEP = 3
-- Seconds before pieces that were still loading are read again.
local PARTIAL_WAIT = 2
-- Within this many percent counts as the same, as Compare has it.
local SAME_WITHIN = 1
-- A two-hander this many percent or more behind the pair worn is no backup.
-- The pair is not held to it: a poor pair can hold one good piece that
-- wants a better partner.
Backup.TOO_FAR = 25

local MAIN_LOCS = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true }
local OFF_LOCS = { INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true, INVTYPE_WEAPONOFFHAND = true }
local WEAPON_LOCS = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true }

local function InCombat()
    return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

local function Key(link)
    return Items.LinkKey(link)
end

local function Now()
    local ok, now = pcall(function() return _G.GetTime() + 0 end)
    return ok and now or 0
end

--- Is the card and banner switched on? Off unless ticked.
function Backup.On()
    return type(ns.db) == "table" and ns.db.backupWeapons == true
end

function Backup:SetOn(on)
    if type(ns.db) ~= "table" then return end
    ns.db.backupWeapons = on and true or nil
    self:Forget()
    -- Ticked now: what wins already is not news, so no banner for it.
    self.seen = nil
    -- Find Upgrades lists new pieces for the backup set only while it is on.
    if ns.Finder and ns.Finder.MarkStale then pcall(ns.Finder.MarkStale, ns.Finder) end
    self:Changed()
end

--------------------------------------------------------------------------------
-- What the character owns
--------------------------------------------------------------------------------

--- Is this known to be something no hand holds? Most of the bags is.
local function NotHeld(link)
    local info = Items:Info(link)
    local loc = info and info.equipLoc
    return loc ~= nil and not (MAIN_LOCS[loc] or OFF_LOCS[loc] or loc == "INVTYPE_2HWEAPON")
end

--- Every weapon and off-hand piece owned: { { link, where = "bags" or
--- "bank" } }. The bank as last seen open (Alts:ReadBank); no GUID, the
--- bags only.
function Backup:Owned()
    local out = {}
    for bag = 0, 4 do
        for slot = 1, Items:BagSize(bag) do
            local link = Items:InBag(bag, slot)
            if link and not NotHeld(link) then out[#out + 1] = { link = link, where = "bags" } end
        end
    end
    local Alts = ns.Alts
    local me = Alts and Alts.PlayerGUID and Alts.PlayerGUID()
    local note = me and Alts:Notes()[me]
    for _, entry in ipairs(type(note) == "table" and type(note.bank) == "table" and note.bank or {}) do
        local link = type(entry) == "table" and entry.link or entry
        if type(link) == "string" then out[#out + 1] = { link = link, where = "bank" } end
    end
    return out
end

--- Can this piece go on now? Judged as the bags are: not for another
--- class, no level, training or weapon skill to wait on. Nil when it
--- can't be judged yet.
local function WearsNow(link)
    local ok, result = pcall(Compare.Judge, Compare, link)
    if not ok or type(result) ~= "table" then return nil end
    if result.verdict == "cantuse" then return false end
    return not (result.level or result.train or result.skill)
end

local function ByScore(a, b)
    if a.score ~= b.score then return a.score > b.score end
    return (a.key or "") < (b.key or "")
end

--- Forget what was worked out: gear, bags, level or weights changed.
function Backup:Forget()
    self.kept, self.pairKept = nil, nil
    local held = Items.Held and Items.Held()
    if held then held.backupSet = nil end
end

--- The owned pieces by kind, best first, a few of each: { mains, offs,
--- twos, weights }, and every one-hand weapon in `ones`, each entry { link, where, score, key }. `partial` when a
--- piece was still loading: then the lists are read again a moment later.
--- Nil while the weights can't be read or a fishing pole is in hand.
function Backup:Pieces(weights)
    weights = weights or Weights:ForPlayer()
    if not weights then return nil end
    if Items.PoleInHand and Items:PoleInHand() then return nil end
    local generation = Weights.generation or 0
    local kept = self.kept
    if kept and kept.weights == weights and kept.generation == generation
        and not (kept.partial and Now() - kept.at >= PARTIAL_WAIT) then return kept end

    local partial
    local dual = Weights:CanDualWield(Weights:PlayerClass(), Items:PlayerLevel())
    local mains, offs, twos, ones = {}, {}, {}, {}
    local seen = {}
    for _, piece in ipairs(self:Owned()) do
        local info = Items:Info(piece.link)
        local loc = info and info.equipLoc
        local isMain, isOff = loc and MAIN_LOCS[loc], loc and (OFF_LOCS[loc] or (dual and loc == "INVTYPE_WEAPON"))
        local isTwo = loc == "INVTYPE_2HWEAPON"
        -- Judging a two-hander asks for the pair, which reads these lists.
        self.reading = true
        local wears = (isMain or isOff or isTwo) and WearsNow(piece.link)
        self.reading = false
        if (not info or wears == nil) and not Items:Whole(piece.link) then partial = true end
        if wears then
            local score = Compare:ScoreOf(piece.link, weights)
            if type(score) ~= "number" then
                partial = partial or not Items:Whole(piece.link)
            else
                local key = Key(piece.link)
                -- Two copies of one piece count twice (a pair of daggers);
                -- the same copy seen in the bags and the kept bank once.
                local copy = (seen[key] or 0) + 1
                seen[key] = copy
                local entry = { link = piece.link, where = piece.where, score = score, key = key, copy = copy }
                if isMain then mains[#mains + 1] = entry end
                -- In the off hand a weapon deals half its damage.
                if isOff then
                    offs[#offs + 1] = { link = piece.link, where = piece.where, key = key, copy = copy,
                        score = score - Compare:OffHandCut(piece.link, weights) }
                end
                if WEAPON_LOCS[loc] then ones[#ones + 1] = entry end
                if isTwo then twos[#twos + 1] = entry end
            end
        end
    end
    for _, list in ipairs({ mains, offs, twos }) do
        table.sort(list, ByScore)
        for i = #list, KEEP + 1, -1 do list[i] = nil end
    end
    kept = { mains = mains, offs = offs, twos = twos, ones = ones, weights = weights, generation = generation, dual = dual,
        partial = partial, at = Now() }
    self.kept = kept
    return kept
end

--- The best of a list that is not `skip` (a link): the piece looked at
--- can't be its own partner.
local function BestBut(list, skip)
    local skipKey = skip and Key(skip)
    for _, entry in ipairs(list or {}) do
        if not skipKey or entry.key ~= skipKey then return entry end
    end
    return nil
end

--- One one-hander worn, the off hand empty, and a character who can hold
--- two weapons: the best pair of one-handers owned, which a two-hander has
--- to beat (Compare:Against). Weighed against the lone weapon, a two-hander
--- looked like an upgrade that the pair would beat.
--- { main, off (links), score, links, worn (the worn weapon is in it), key },
--- or nil when there is no second weapon that can go on now.
function Backup:PairFor(weights)
    if self.reading or not weights then return nil end
    local main = Items:Equipped(MAIN_HAND)
    if not main or Items:Equipped(OFF_HAND) then return nil end
    local info = Items:Info(main)
    if not (info and MAIN_LOCS[info.equipLoc]) then return nil end
    if not Weights:CanDualWield(Weights:PlayerClass(), Items:PlayerLevel()) then return nil end

    local generation = Weights.generation or 0
    local kept = self.pairKept and self.pairKept[weights]
    if kept and kept.worn == main and kept.generation == generation then return kept.pair or nil end

    local score = Compare:ScoreOf(main, weights)
    local pieces = type(score) == "number" and self:Pieces(weights)
    if not pieces then return nil end
    local all = { { link = main, score = score, loc = info.equipLoc, worn = true } }
    -- A worn piece the Main Spec's own stands in for is still in the bags,
    -- and only one of a unique weapon can be worn: neither pairs with itself.
    local skip = (Items:WornNow(MAIN_HAND) ~= main or Compare:IsUnique(main)) and Key(main) or nil
    for _, piece in ipairs(pieces.ones) do
        if skip and piece.key == skip then
            skip = nil
        else
            local own = Items:Info(piece.link)
            all[#all + 1] = { link = piece.link, score = piece.score, loc = own and own.equipLoc }
        end
    end
    local best
    for i, first in ipairs(all) do
        for j, second in ipairs(all) do
            if i ~= j and MAIN_LOCS[first.loc] and second.loc ~= "INVTYPE_WEAPONMAINHAND" then
                local total = first.score + second.score - Compare:OffHandCut(second.link, weights)
                if not best or total > best.score then
                    best = { main = first.link, off = second.link, score = total,
                        worn = (first.worn or second.worn) and true or false }
                end
            end
        end
    end
    if best then
        best.links = { best.main, best.off }
        best.key = Key(best.main) .. "+" .. Key(best.off)
    end
    -- Weapons still loading: worked out again at the next ask.
    if not pieces.partial then
        self.pairKept = self.pairKept or setmetatable({}, { __mode = "k" })
        self.pairKept[weights] = { worn = main, generation = generation, pair = best or false }
    end
    return best
end

--------------------------------------------------------------------------------
-- The backup set
--------------------------------------------------------------------------------

--- The worn hands and what they are worth: mode "pair" while a two-hander
--- is worn (the backup is a main hand and off hand), "two" while one-handers
--- are (the backup is a two-hander). Nil otherwise.
local function Worn(weights)
    local main = Items:Equipped(MAIN_HAND)
    local info = main and Items:Info(main)
    if not info then return nil end
    local score = Compare:ScoreOf(main, weights)
    if type(score) ~= "number" then return nil end
    if info.equipLoc == "INVTYPE_2HWEAPON" then
        return { mode = "pair", main = main, score = score }
    end
    if not MAIN_LOCS[info.equipLoc] then return nil end
    local off = Items:Equipped(OFF_HAND)
    if off then
        local offScore = Compare:OffHandScore(off, weights)
        if type(offScore) ~= "number" then return nil end
        score = score + offScore
    end
    -- One weapon and an empty hand: the two-hander has the best pair owned
    -- to beat, as Compare:Against has it.
    local pair = not off and Backup:PairFor(weights) or nil
    return { mode = "two", main = main, off = off, score = pair and pair.score or score, alone = score }
end

--- The backup set now: { mode, main, off (pieces, for "pair"), two (a
--- piece, for "two"), score, against (what is worn), percent, beats,
--- worn (the worn main hand's link) }, or nil when there is none.
function Backup:Set()
    -- Inside one piece of work (Items.Scoped) the set is worked out once:
    -- a bag window's redraw asked for it twice for every piece of gear.
    local held = Items.Held and Items.Held()
    if not held then return self:SetNow() end
    local kept = held.backupSet
    if not kept then
        kept = { set = self:SetNow() }
        held.backupSet = kept
    end
    return kept.set
end

function Backup:SetNow()
    local weights, spec = Weights:ForPlayer()
    if not weights then return nil end
    -- A shield tank wants a shield there; a two-hander is not for it.
    if Weights:ShieldTank(Weights:PlayerClass(), spec) then return nil end
    local worn = Worn(weights)
    if not worn then return nil end
    local pieces = self:Pieces(weights)
    if not pieces then return nil end
    local set = { mode = worn.mode, against = worn.score, worn = worn.main }
    if worn.mode == "pair" then
        -- The best two different copies: the strongest main hand with the
        -- best off hand left, or the other way round when one dagger is
        -- best for both.
        local best
        for _, main in ipairs(pieces.mains) do
            for _, off in ipairs(pieces.offs) do
                if not (main.key == off.key and main.copy == off.copy) then
                    local total = main.score + off.score
                    if not best or total > best.score then best = { main = main, off = off, score = total } end
                end
            end
        end
        if not best then return nil end
        set.main, set.off, set.score = best.main, best.off, best.score
    else
        local two = pieces.twos[1]
        if not two then return nil end
        set.two, set.score = two, two.score
    end
    if set.against > 0 then
        set.percent = (set.score - set.against) / set.against * 100
        set.beats = set.percent >= SAME_WITHIN
    else
        set.beats = set.score > 0
    end
    -- Better than the lone weapon worn, though a pair owned beats it.
    set.beatsWorn = worn.alone ~= nil and set.score > worn.alone
    -- The best two-hander owned can still be a poor one: with the switch on
    -- it was kept for good, however far behind.
    if set.mode == "two" and not set.beatsWorn and set.percent and set.percent <= -Backup.TOO_FAR then
        return nil
    end
    return set
end

--- Can the backup set not be told now? A fishing pole in hand (the set is
--- not worked out then), or a weapon still loading. For Butler, which must
--- not take a missing set for "not in the set" (Logic/Butler.lua). A second
--- answer, true, when loading is the reason.
function Backup:Unsure()
    local hand = Items:WornNow(MAIN_HAND)
    if hand and Items:IsFishingPole(hand) then return true end
    local weights, spec = Weights:ForPlayer()
    if not weights then return true end
    if Weights:ShieldTank(Weights:PlayerClass(), spec) then return false end
    if not Worn(weights) then
        for hand = MAIN_HAND, OFF_HAND do
            local worn = Items:Equipped(hand)
            if worn and not Items:Whole(worn) then return true, true end
        end
    end
    local pieces = self:Pieces(weights)
    local loading = pieces ~= nil and pieces.partial == true
    return loading or not pieces, loading
end

--- With no backup set: "pair" when a two-hander is worn and no main hand
--- and off hand can stand in, "two" when a pair is worn and no two-hander
--- can. Nil when there is a set, when the two-hander owned is too far
--- behind to be one, or none is wanted (a shield tank, a fishing pole, nothing in hand), for My Gear's strip (2026-11-27).
function Backup:Missing()
    if self:Set() then return nil end
    local weights, spec = Weights:ForPlayer()
    if not weights then return nil end
    if Weights:ShieldTank(Weights:PlayerClass(), spec) then return nil end
    if Items.PoleInHand and Items:PoleInHand() then return nil end
    local worn = Worn(weights)
    if not worn then return nil end
    -- One is owned but too far behind (TOO_FAR): "none" would be untrue.
    if worn.mode == "two" then
        local pieces = self:Pieces(weights)
        if pieces and pieces.twos[1] then return nil end
    end
    return worn.mode
end

--- The set's pieces in a list: the main hand and off hand, or the
--- two-hander. A set has one kind or the other, and a list made of the
--- three fields stopped at the missing main hand, so a two-hander was
--- never kept from the sell coin or Butler.
local function PiecesOf(set)
    local list = {}
    for _, field in ipairs({ "main", "off", "two" }) do
        if type(set[field]) == "table" then list[#list + 1] = set[field] end
    end
    return list
end
Backup.PiecesOf = PiecesOf

--- Is this link a piece of the backup set? Kept, never sold, while the
--- switch is on or while the set beats what is worn (a warrior's spare
--- shield beside a big axe still sells with the switch off). Someone who
--- swings two weapons always keeps the best pair of one-handers (the
--- owner asked, 2026-11-27).
function Backup:InSet(link)
    local key = type(link) == "string" and Key(link)
    if not key then return false end
    local ok, set = pcall(self.Set, self)
    if not (ok and set) then return false end
    local always = Backup.On() or set.beats or set.beatsWorn
    local pair = set.mode == "pair" and self.kept and self.kept.dual
    for _, piece in ipairs(PiecesOf(set)) do
        if piece.key == key then
            if always then return true end
            local info = pair and Items:Info(link)
            return info and WEAPON_LOCS[info.equipLoc] and true or false
        end
    end
    return false
end

--- Are both pieces in the bags, so they can go on?
function Backup.Carried(set)
    if type(set) ~= "table" then return false end
    local pieces = PiecesOf(set)
    if #pieces == 0 then return false end
    for _, piece in ipairs(pieces) do
        if piece.where ~= "bags" or not (ns.Wear and ns.Wear.Find(piece.link)) then return false end
    end
    return true
end

--------------------------------------------------------------------------------
-- A new piece with its partner
--------------------------------------------------------------------------------

--- A main hand or off hand judged while a two-hander is worn, weighed
--- with the best partner owned for the other hand against the two-hander.
--- Returns a new verdict with `partner` ({ link, where }), or nil when
--- there is no partner to weigh it with (the verdict stands).
function Backup:WithPartner(link, result)
    if type(result) ~= "table" or result.partner or type(link) ~= "string" then return nil end
    if result.slot ~= MAIN_HAND and result.slot ~= OFF_HAND then return nil end
    local verdict = result.verdict
    if verdict ~= "upgrade" and verdict ~= "downgrade" and verdict ~= "same" then return nil end
    local weights, spec = Weights:ForPlayer()
    if not weights or Weights:ShieldTank(Weights:PlayerClass(), spec) then return nil end
    local worn = Worn(weights)
    if not (worn and worn.mode == "pair") then return nil end
    local info = Items:Info(link)
    local loc = info and info.equipLoc
    if not loc then return nil end
    local pieces = self:Pieces(weights)
    if not pieces then return nil end
    local full = Compare:ScoreOf(link, weights)
    if type(full) ~= "number" then return nil end
    -- In the off hand a weapon deals half its damage. A one-hander for
    -- someone who swings two goes in whichever hand makes the better pair.
    local partner, total, asPair
    local asMain = MAIN_LOCS[loc] and (result.slot == MAIN_HAND or loc == "INVTYPE_WEAPON")
    local asOff = OFF_LOCS[loc] or (pieces.dual and loc == "INVTYPE_WEAPON")
    if asMain then
        local off = BestBut(pieces.offs, link)
        if off then partner, total, asPair = off, full + off.score, "main" end
    end
    if asOff then
        local main = BestBut(pieces.mains, link)
        local sum = main and main.score + full - Compare:OffHandCut(link, weights)
        if sum and (not total or sum > total) then partner, total, asPair = main, sum, "off" end
    end
    if not partner then return nil end

    local out = {}
    for key, value in pairs(result) do out[key] = value end
    out.score = total
    out.against = worn.score
    out.empty = false
    out.partner = { link = partner.link, where = partner.where }
    -- Why It's Better counts the partner's stats too (Compare:Why).
    out.added = { partner.link }
    out.replaced = { worn.main }
    -- Weighed with no hit cap, and one of the two is the off hand's.
    out.hitLost, out.comesOff = nil, nil
    out.goesOff = asPair == "main" and "partner" or "item"
    out.weights = weights
    out.verdict, out.percent = Compare.Verdict(out.score, worn.score)
    return out
end

--- With the switch on and a two-hander worn: does this main hand or off
--- hand beat the backup set's piece for that hand, even while the pair
--- still loses? Returns the percent and that piece, or nil.
function Backup:BeatsPiece(link)
    if not Backup.On() or type(link) ~= "string" then return nil end
    local info = Items:Info(link)
    local loc = info and info.equipLoc
    if not loc or not WearsNow(link) then return nil end
    local set = self:Set()
    if not (set and set.mode == "pair") then return nil end
    local key = Key(link)
    if key == set.main.key or key == set.off.key then return nil end
    local piece
    if MAIN_LOCS[loc] then piece = set.main elseif OFF_LOCS[loc] then piece = set.off end
    if not piece or piece.score <= 0 then return nil end
    local weights = Weights:ForPlayer()
    local score = piece == set.off and Compare:OffHandScore(link, weights) or Compare:ScoreOf(link, weights)
    if type(score) ~= "number" then return nil end
    local percent = (score - piece.score) / piece.score * 100
    if percent < SAME_WITHIN then return nil end
    return percent, piece
end

--- The words a partner is shown with: "in your bags" or "in your bank".
function Backup.WhereWords(where)
    return where == "bank" and L["in your bank"] or L["in your bags"]
end

--------------------------------------------------------------------------------
-- Put Them On
--------------------------------------------------------------------------------

local Equipper = ns.SwitchGear.Equipper

--- The steps that put the backup set on: { { slot, link } }.
function Backup.Steps(set)
    if type(set) ~= "table" then return {} end
    if set.mode == "pair" then
        return { { slot = MAIN_HAND, link = set.main.link }, { slot = OFF_HAND, link = set.off.link } }
    end
    return { { slot = MAIN_HAND, link = set.two.link } }
end

--- Put the backup set on. In a fight it waits for the fight's end. True
--- when it started or was set to wait.
function Backup:PutOn()
    if self.queue then return true end
    -- Steps already wait for the fight's end. The set is not worked out
    -- again: with the main hand on, it would be the old two-hander.
    if not (self.waiting and InCombat()) then
        local set = self:Set()
        if not (set and Backup.Carried(set)) then return false end
        self.waiting = Backup.Steps(set)
    end
    if InCombat() then
        ns.Print(L["They go on after the fight."])
        return true
    end
    return self:Start()
end

--- Is a step's piece on already? Its link changes with the player's level.
local function StepDone(step)
    return Items.SteadyKey(Items:WornNow(step.slot)) == Items.SteadyKey(step.link)
end

--- Put on the set that waits. True when it started. Not when a piece has
--- left the bags since: half a set would leave a hand empty.
function Backup:Start()
    local steps = self.waiting
    self.waiting = nil
    for _, step in ipairs(steps) do
        if not StepDone(step) and not (ns.Wear and ns.Wear.Find(step.link)) then return false end
    end
    if not Equipper() then
        ns.Print(ns.Wear and ns.Wear.NO_EQUIP or L["the game didn't put that on."])
        return false
    end
    self.queue, self.steps = {}, steps
    for index, step in ipairs(steps) do self.queue[index] = step end
    self:Next()
    return true
end

function Backup:Next()
    if not self.queue then return end
    -- A fight: the whole set waits for its end. A piece already on is
    -- passed over then, or goes on again if it was swapped in the fight.
    if InCombat() and #self.queue > 0 then
        self.queue, self.waiting = nil, self.steps
        return
    end
    local step = table.remove(self.queue, 1)
    if not step then
        self.queue = nil
        self:Forget()
        self:Changed()
        return
    end
    local equip = Equipper()
    if equip and not StepDone(step) and ns.Wear and ns.Wear.Find(step.link) then
        local ok = ns.Wear.Equip(step.link, step.slot)
        -- Gear moved by our own hand: reads shared for this piece of work are old.
        if ns.Items and ns.Items.Forget then ns.Items.Forget() end
        if not ok then ns.Print(L["the game didn't put that on."]) end
    end
    local after = rawget(_G, "C_Timer") and _G.C_Timer.After
    if type(after) == "function" and Backup.SETTLE > 0 then
        after(Backup.SETTLE, function() Backup:Next() end)
    else
        self:Next()
    end
end

function Backup:FightOver()
    if not self.waiting then return end
    pcall(self.Start, self)
end

--------------------------------------------------------------------------------
-- The banner
--------------------------------------------------------------------------------

--- The set as one string: which pieces, and whether they win.
local function SetKey(set)
    if not set then return "" end
    local parts = { set.mode, Key(set.worn) or "" }
    for _, piece in ipairs(PiecesOf(set)) do parts[#parts + 1] = piece.key or "" end
    return table.concat(parts, ";")
end
Backup.SetKey = SetKey

--- "Sample Orb with Sample Dagger: +5%" or "Sample Staff: +5%".
function Backup.SetLine(set)
    local how = set.percent and ("%+d%%"):format(math.floor(set.percent + 0.5)) or L["better stats"]
    if set.mode == "pair" then
        local first, second = set.off, set.main
        return L.Format("%s with %s: %s", Items.ShowLink(first.link), Items.ShowLink(second.link), how)
    end
    return Items.ShowLink(set.two.link) .. ": " .. how
end

--- Look again after a change. With the switch on, a banner says so once
--- when the backup set starts to beat what is worn. The first look after
--- logging in only notes what is so.
function Backup:Check()
    if not Backup.On() then return end
    local ok, set = pcall(self.Set, self)
    if not ok then set = nil end
    local winning = set and set.beats and Backup.Carried(set) and SetKey(set) or ""
    local before = self.seen
    self.seen = winning
    if before == nil or winning == "" or winning == before then return end
    self.quiet = self.quiet or {}
    if self.quiet[winning] or InCombat() then return end
    self:Banner(set, winning)
end

function Backup:Banner(set, key)
    local Toast = ns.Toast
    if not Toast then return false end
    return Toast:Show({
        title = L["Backup Weapon Set"],
        line = L.Format("Your backup set beats your %s.", Items.ShowLink(set.worn)),
        text = Backup.SetLine(set),
        icon = (set.off or set.two).link,
        always = true,
        actions = {
            { text = L["Put Them On"], fn = function() Backup:PutOn() end },
            { text = L["Not Now"], fn = function()
                Backup.quiet = Backup.quiet or {}
                Backup.quiet[key] = true
            end },
        },
    })
end

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

--- Something changed: forget, look once for a burst, and draw the card.
function Backup:Soon()
    self:Forget()
    if self.pending then return end
    self.pending = true
    local after = rawget(_G, "C_Timer") and _G.C_Timer.After
    local function Go()
        Backup.pending = false
        Backup:Check()
        Backup:Changed()
    end
    if type(after) == "function" then after(0.5, Go) else Go() end
end

--- Draw My Gear's card again, if it shows.
function Backup:Changed()
    local MyGear = ns.MyGear
    if MyGear and MyGear.Redraw then pcall(MyGear.Redraw, MyGear) end
end

function Backup:OnEnable()
    for _, event in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP",
        "TRAIT_CONFIG_UPDATED", "PLAYER_ENTERING_WORLD" }) do
        ns.RegisterEvent(self, event, function() Backup:Soon() end)
    end
    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function() Backup:FightOver() end)
end
