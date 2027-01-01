-- Blackthornes Equipment -- Logic/Compare.lua
-- Is this item better than what is worn in its slot, for the spec the
-- character is judged as?
--
-- Each item gets one number from Weights:Score (each stat times its weight),
-- and the verdict is that number against the worn item's. Rings and trinkets
-- have two slots, so a new one is measured against the weaker of the pair. A
-- two-handed weapon is measured against main hand and off hand together.
--
-- The tooltip line and the bag arrow both ask Judge, so they cannot disagree.

local _, ns = ...
local L = ns.L

local Compare = ns.NewModule("Compare")

local Items = ns.Items
local Weights = ns.Weights

-- Where each kind of item goes. Shirts, tabards, bags and ammunition are
-- left out: they carry no stats worth weighing.
local SLOTS = {
    INVTYPE_HEAD = { 1 },
    INVTYPE_NECK = { 2 },
    INVTYPE_SHOULDER = { 3 },
    INVTYPE_CHEST = { 5 },
    INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 },
    INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 },
    INVTYPE_WRIST = { 9 },
    INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 },
    INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16 },
    INVTYPE_2HWEAPON = { 16 },
    INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 },
    INVTYPE_SHIELD = { 17 },
    INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 },
    INVTYPE_RANGEDRIGHT = { 18 },
    INVTYPE_THROWN = { 18 },
    INVTYPE_RELIC = { 18 },
}

-- Weapon damage on these counts as ranged damage; on anything else, melee.
local RANGED = {
    INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true,
}

-- Closer than this, in percent, and the two are called the same: stat
-- weights are a guess, and a 0.3% "upgrade" would be noise.
local SAME_WITHIN = 1

-- A heavier armor kind the class learns later (mail or plate at 40) counts
-- only this many levels before it opens (the owner, 2026-10-24: keep chain
-- from 38). Below that it is not for this character yet.
Compare.LATER_ARMOR_WITHIN = 2

Compare.SLOTS = SLOTS

-- The backpack and the four bags beside it.
local FIRST_BAG, LAST_BAG = 0, 4

-- Scores already worked out, by weights table and then by link. Every
-- verdict scores what is worn in that slot again, so the same few links are
-- scored over and over. A change of weights makes new weights tables
-- (Weights:Changed), so old scores are never read again, and the weak keys
-- let them go.
local scores = setmetatable({}, { __mode = "k" })

--------------------------------------------------------------------------------
-- Count My Enchants (issue 722, 2027-01-01)
--
-- Off to start, and gear is judged with no enchant at all. On, each piece
-- counts with the enchant written in its own link, so an enchanted piece is
-- weighed for all it gives, worn or not. The piece's own stats are then read
-- from its link with the enchant taken out, so an enchant can't count twice
-- whatever the client says of an enchanted link. One that stats can't weigh
-- (a proc) counts as nothing. Saved as BlackthornesEquipmentDB.countEnchants,
-- for all characters (never rename it).
--------------------------------------------------------------------------------

--- Is Count My Enchants on?
function Compare.CountsEnchants()
    return type(ns.db) == "table" and ns.db.countEnchants == true
end

--- Turn it on or off, and judge everything again.
function Compare:SetCountEnchants(on)
    if type(ns.db) ~= "table" then return end
    ns.db.countEnchants = on and true or false
    self:ForgetScores()
    Weights:Changed()
end

--- A link with its enchant taken out while Count My Enchants is on, so the
--- piece is judged for itself alone. The same link while it is off.
function Compare.WithoutEnchant(link)
    if not Compare.CountsEnchants() or not ns.Enchants then return link end
    -- A link the game won't let an addon read (in an instance) raises when
    -- searched: it is handed back as it came.
    local plain = Items.PlainLink(link)
    if not plain or not ns.Enchants.EnchantOf(plain) then return link end
    return (plain:gsub("(item:%-?%d+:)%d+", "%1", 1))
end

--- The link to read a piece's own stats from, and what its enchant adds to
--- them: nil with the switch off, no enchant, or one the data doesn't know.
local function EnchantOn(link, info)
    local bare = Compare.WithoutEnchant(link)
    if bare == link then return link, nil end
    return bare, (ns.Enchants:StatsOf(ns.Enchants.EnchantOf(link), info and info.equipLoc))
end

--- Lay an enchant's stats over a piece's own (`stats` is changed).
local function AddEnchant(stats, extra)
    for name, value in pairs(extra or {}) do stats[name] = (stats[name] or 0) + value end
end

--- One item's score for these weights, or nil if its stats cannot be read.
-- The second and third returns are its hit (percent, the kind the spec
-- cares about) and what that hit adds to the score, for the hit cap.
function Compare:ScoreOf(link, weights)
    local kept = type(weights) == "table" and type(link) == "string" and scores[weights]
    local held = kept and kept[link]
    if type(held) == "number" then return held, 0, 0 end
    if held then return held[1], held[2], held[3] end

    local info = Items:Info(link)
    local bare, extra = EnchantOn(link, info)
    local raw = Items:Stats(bare)
    if not raw then return nil end

    local stats = Weights:Normalize(raw)
    local schools = Items:SchoolDamage(bare)
    Weights:AddSchools(stats, schools)
    AddEnchant(stats, extra)
    local score, hit = Weights:Score(stats, weights, info and RANGED[info.equipLoc] or false)
    local _, hitWeight = Weights.HitKind(weights)
    hit = hit or 0
    -- A kind of weapon the player counts for more or less (Weights:FactorFor).
    if info then
        local factor = Weights:FactorFor(weights, info.classID, info.subclassID)
        score, hitWeight = score * factor, hitWeight * factor
    end
    local hitValue = hit * hitWeight

    -- Kept only once everything it read had loaded: the stats, what kind of
    -- item it is, and the tooltip's school damage (nil until it can be read).
    if type(weights) == "table" and type(link) == "string" and info and schools
        and Items:SchoolDamageKnown(bare) then
        kept = scores[weights]
        if not kept then
            kept = {}
            scores[weights] = kept
        end
        -- Most gear has no hit: its score is kept as a plain number.
        kept[link] = (hit == 0 and hitValue == 0) and score or { score, hit, hitValue }
    end
    return score, hit, hitValue
end

--- A weapon in the off hand deals half its damage, as in classic. Its
--- other stats count in full. Used wherever a pair of one-handers meets a
--- two-hander (here and in Logic/BackupWeapons.lua, Logic/Finder.lua).
Compare.OFF_HAND_DAMAGE = 0.5
local OFF_HAND_WEAPONS = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true }

--- How much less a weapon is worth held in the off hand: the half of its
--- damage the game does not deal. 0 for a shield, a book or an orb.
function Compare:OffHandCut(link, weights)
    if type(link) ~= "string" or type(weights) ~= "table" then return 0 end
    local info = Items:Info(link)
    if not (info and OFF_HAND_WEAPONS[info.equipLoc]) then return 0 end
    local bare, extra = EnchantOn(link, info)
    local raw = Items:Stats(bare)
    if not raw then return 0 end
    local stats = Weights:Normalize(raw)
    AddEnchant(stats, extra)
    local dps = stats.dps
    local weight = Weights.WeightOf("dps", weights, false)
    if type(dps) ~= "number" or type(weight) ~= "number" then return 0 end
    local factor = Weights:FactorFor(weights, info.classID, info.subclassID) or 1
    return dps * weight * factor * (1 - Compare.OFF_HAND_DAMAGE)
end

--- A piece's score held in the off hand (Compare:ScoreOf less the cut).
function Compare:OffHandScore(link, weights)
    local score = self:ScoreOf(link, weights)
    if type(score) ~= "number" then return nil end
    return score - self:OffHandCut(link, weights)
end

--- Forget every kept score: what rating gives moves with the level, and
--- Count My Enchants changes what a link is worth.
function Compare:ForgetScores()
    scores = setmetatable({}, { __mode = "k" })
    if Weights.ForgetRatings then Weights:ForgetRatings() end
end

function Compare:OnEnable()
    ns.RegisterEvent(self, "PLAYER_LEVEL_UP", self.ForgetScores)
end

--------------------------------------------------------------------------------
-- The hit cap
--
-- Past a point, more hit does nothing: against a mob of your own level,
-- 5% hit stops weapon attacks missing and 4% stops spells missing (Forever's
-- numbers; Classic's spell cap was 3%). Someone swinging two weapons still misses with plain swings
-- until 24%, so for them hit past 5% counts for half, up to 24%. The hit the
-- character has now comes from the client (talents, racials and gear all
-- in it); when it cannot be read, hit counts in full as before.
--
-- Hit Cap: in Settings picks the target. Same Level (the default) uses the
-- numbers above; Raid Bosses, three levels higher, need 8% for weapons
-- and 17% for spells. Kept per character in
-- BlackthornesEquipmentCharDB.hitCap ("raid", or nil for Same Level).
--------------------------------------------------------------------------------

Compare.HIT_CAP = { melee = 5, spell = 4 }
Compare.RAID_HIT_CAP = { melee = 8, spell = 17 }

--- "raid" when this character aims at raid bosses, else "same".
function Compare.HitTarget()
    return type(ns.charDB) == "table" and ns.charDB.hitCap == "raid" and "raid" or "same"
end

--- Pick the target ("raid" or "same"), and judge everything again.
function Compare:SetHitTarget(target)
    if type(ns.charDB) ~= "table" then return end
    ns.charDB.hitCap = target == "raid" and "raid" or nil
    Weights:Changed()
end

--- The hit cap in percent for "melee" or "spell", for the target picked.
function Compare:HitCap(kind)
    local caps = self.HitTarget() == "raid" and self.RAID_HIT_CAP or self.HIT_CAP
    return caps[kind]
end
Compare.DUAL_WIELD_CAP = 24
Compare.DUAL_WIELD_PAST_CAP = 0.5

local HIT_CALLS = {
    melee = { modifier = "GetHitModifier", cr = "CR_HIT_MELEE", index = 6 },
    spell = { modifier = "GetSpellHitModifier", cr = "CR_HIT_SPELL", index = 8 },
}

local hitRead, hitReadAt = {}, {}

-- A number the client gave, or nil, read inside a pcall.
local function Number(value)
    local ok, answer = pcall(function()
        if type(value) == "number" and value == value and value > -100 and value < 100 then return value end
        return nil
    end)
    return ok and answer or nil
end

--- The hit the character has now, in percent, for "melee" or "spell", or
--- nil when the client will not say. Read at most once a second.
function Compare:CurrentHit(kind)
    local calls = HIT_CALLS[kind]
    if not calls then return nil end
    local now = (type(GetTime) == "function" and GetTime()) or 0
    if hitReadAt[kind] and now - hitReadAt[kind] < 1 then return hitRead[kind] or nil end

    local index = _G[calls.cr]
    if type(index) ~= "number" then index = calls.index end
    local modifier = Number((Items.Call({ calls.modifier })))
    local rating = Number((Items.Call({ "GetCombatRatingBonus" }, index)))
    local hit = nil
    if modifier or rating then hit = math.max(0, (modifier or 0) + (rating or 0)) end
    hitRead[kind], hitReadAt[kind] = hit or false, now
    return hit
end

--- Is the character swinging a weapon in each hand?
local function DualWielding()
    for _, slot in ipairs({ 16, 17 }) do
        local link = Items:Equipped(slot)
        local info = link and Items:Info(link)
        local loc = info and info.equipLoc
        if not (loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONMAINHAND" or loc == "INVTYPE_WEAPONOFFHAND") then
            return false
        end
    end
    return true
end

--- How much of `hit` (percent) counts, added on top of `base`.
function Compare.HitThatCounts(hit, base, cap, dualCap, past)
    local function Worth(total)
        local worth = math.min(total, cap)
        if dualCap and total > cap then worth = worth + (math.min(total, dualCap) - cap) * past end
        return worth
    end
    base = math.max(0, base)
    return Worth(base + hit) - Worth(base)
end

-- While gear is judged for the Off Spec (Logic/OffSpec.lua), Items:Equipped
-- answers with its outfit (or, with the Off Spec's gear on, the Main
-- Spec's pieces), but the client's hit is that of the gear really
-- worn. How much more hit (less, when negative) the outfit has than that
-- gear, for these weights; 0 when the Off Spec is not being judged. Kept
-- for the outfit, the weights and the hit the client gave.
local outfitHit = setmetatable({}, { __mode = "k" })

local function OutfitHit(self, weights, current)
    -- The Main Spec's pieces standing in for the Off Spec's gear worn count
    -- the same way (OffSpec:MainStandIns).
    local as = Items.wornAs or (Items.mainStandIns and Items.mainStandIns())
    if type(as) ~= "table" then return 0 end
    local kept = outfitHit[as]
    if kept and kept.weights == weights and kept.current == current then return kept.more end
    local more, whole = 0, true
    for slot = 1, 19 do
        local stand = as[slot]
        local real = Items:WornNow(slot)
        if stand ~= nil and (stand or nil) ~= real then
            for sign, link in pairs({ [1] = stand or nil, [-1] = real }) do
                local score, hit = self:ScoreOf(link, weights)
                if score then more = more + sign * (hit or 0) else whole = false end
            end
        end
    end
    -- Only once every piece could be read.
    if whole then outfitHit[as] = { weights = weights, current = current, more = more } end
    return more
end

--- What the hit cap leaves for these weights once `wornHit` comes off: the
--- hit left without it, the cap, and the cap for two weapons (nil with one).
--- Nil when the spec weighs no hit or the client says nothing.
local function HitRoom(self, weights, wornHit)
    local kind = Weights.HitKind(weights)
    if not kind then return nil end
    local current = self:CurrentHit(kind)
    if not current then return nil end
    current = math.max(0, current + OutfitHit(self, weights, current))
    local cap = self:HitCap(kind)
    return current - (wornHit or 0), cap, kind == "melee" and DualWielding() and self.DUAL_WIELD_CAP or nil
end

--- How much to take off a score for hit past the cap.
local function Lost(self, base, cap, dualCap, hit, hitValue)
    if not hit or hit <= 0 or not hitValue or hitValue <= 0 then return 0 end
    local counts = Compare.HitThatCounts(hit, base, cap, dualCap, self.DUAL_WIELD_PAST_CAP)
    return hitValue * (1 - counts / hit)
end

--- The hit cap, worked out for these weights: a function that takes an
--- item's hit (percent) and what that hit added to its score, and the worn
--- hit it would replace, and gives back how much to take off its score.
--- Nil when the spec weighs no hit or the client says nothing.
function Compare:HitCapFor(weights, wornHit)
    local base, cap, dualCap = HitRoom(self, weights, wornHit)
    if not base then return nil end
    return function(hit, hitValue) return Lost(self, base, cap, dualCap, hit, hitValue) end
end

--- Score and the score to beat with hit past the cap taken off both.
local function Capped(self, weights, score, hit, hitValue, against, wornHit, wornValue)
    local base, cap, dualCap = HitRoom(self, weights, wornHit)
    if not base then return score, against, false end
    local off = Lost(self, base, cap, dualCap, hit, hitValue)
    local wornOff = Lost(self, base, cap, dualCap, wornHit, wornValue)
    return score - off, math.max(0, (against or 0) - wornOff), off > 0 or wornOff > 0, off - wornOff
end

--- What is worn where this item would go, and the score to beat.
-- @return against (number, or nil while what is worn can't be read), empty (true when every slot it could go in is
--         empty), equipped (true when this very item is already worn), and
--         the slot it would go in (the weaker of a pair, or `only` when
--         given and the item fits there)
function Compare:Against(link, equipLoc, weights, shieldTank, only)
    local slots = SLOTS[equipLoc]

    -- A one-handed weapon also fits the off hand, for a character who can
    -- dual wield and is not holding a shield there or swinging a
    -- two-hander. Otherwise an empty off hand would make every dagger look
    -- like an upgrade. A held item there (a book, an orb, a fish) is up
    -- against the weapon too (a Discord report: a rogue holding a fish got
    -- no arrow for a dagger in the bags).
    local heldInOffHand = false
    if equipLoc == "INVTYPE_WEAPON"
        and Weights:CanDualWield(Weights:PlayerClass(), Items:PlayerLevel()) then
        local offHand = Items:Equipped(17)
        local offInfo = offHand and Items:Info(offHand)
        local mainHand = Items:Equipped(16)
        local mainInfo = mainHand and Items:Info(mainHand)
        local offIsWeapon = offInfo and (offInfo.equipLoc == "INVTYPE_WEAPON"
            or offInfo.equipLoc == "INVTYPE_WEAPONOFFHAND")
        heldInOffHand = offInfo and offInfo.equipLoc == "INVTYPE_HOLDABLE" or false
        local mainIsTwoHand = mainInfo and mainInfo.equipLoc == "INVTYPE_2HWEAPON"
        if offIsWeapon or heldInOffHand or (not offHand and mainHand and not mainIsTwoHand) then
            slots = { 16, 17 }
        end
    end

    -- Asked about one slot of a pair: the main hand for a one-hander that
    -- beats the off hand, say. Only where the item fits.
    if only then
        for _, slot in ipairs(slots) do
            if slot == only then slots = { only } break end
        end
    end

    local weakest, weakestSlot, empty = nil, slots[1], true
    local wornHit, wornValue = 0, 0
    -- What the score to beat holds of the new weapon's own lost half.
    local cut = 0
    for _, slot in ipairs(slots) do
        local worn = Items:Equipped(slot)
        if worn == link then return 0, false, true, slot, 0, 0 end

        local score, hit, value, half = 0, 0, 0, 0
        if worn then
            empty = false
            score, hit, value = self:ScoreOf(worn, weights)
            -- What is worn can't be read yet (the client can let a worn
            -- item's stats go for a while). Scoring it as nothing made
            -- anything look like an upgrade, so there's no verdict yet.
            if not score then return nil end
            -- Put in place of a held item, this weapon deals half its
            -- damage, so the held item has that half to beat as well.
            if slot == 17 then half = self:OffHandCut(link, weights) end
            if slot == 17 and heldInOffHand then
                score = score + half
            elseif slot == 17 then
                -- A weapon in the off hand deals half its damage there, the
                -- one worn and the new one alike. At full damage a weapon
                -- that hits harder but has fewer stats read as an upgrade,
                -- and the pair was worse once it went on (bug hunt,
                -- 2026-12-15); a better shield or held item read as a
                -- downgrade (fresh review, 2026-12-22). OffHandCut is 0 for
                -- anything but a weapon.
                score = score - self:OffHandCut(worn, weights) + half
            end
        end
        if not weakest or score < weakest then
            weakest, weakestSlot, wornHit, wornValue, cut = score, slot, hit or 0, value or 0, half
        end
    end

    -- A two-hander replaces the off hand too. A weapon there deals half
    -- its damage, so it counts for that much.
    local pair
    if equipLoc == "INVTYPE_2HWEAPON" then
        local offHand = Items:Equipped(17)
        if offHand then
            empty = false
            local score, hit, value = self:ScoreOf(offHand, weights)
            if not score then return nil end
            score = score - self:OffHandCut(offHand, weights)
            weakest = weakest + score
            wornHit, wornValue = wornHit + (hit or 0), wornValue + (value or 0)
        else
            -- The off hand is empty, but the character can fill it: the best
            -- pair of one-handers owned is what the two-hander has to beat.
            local Backup = ns.BackupWeapons
            pair = Backup and Backup:PairFor(weights) or nil
            if pair and pair.score > (weakest or 0) then
                weakest = pair.score
                -- The worn weapon's hit still comes off, but adds nothing
                -- to beat when the pair is two others.
                if not pair.worn then wornValue = 0 end
            else
                pair = nil
            end
        end
    end

    -- An off-hand item cannot go on beside a two-hander; it is up against
    -- the two-hander itself. A shield tank wants a shield there anyway, so
    -- for it the off hand counts as empty. A weapon there deals half
    -- its damage, so the two-hander has that half to beat as well (bug
    -- pass, 2026-12-01: at full damage a strong off-hand weapon showed as
    -- an upgrade, and once on, the two-hander did).
    if slots[1] == 17 and not shieldTank then
        local mainHand = Items:Equipped(16)
        local mainInfo = mainHand and Items:Info(mainHand)
        if mainInfo and mainInfo.equipLoc == "INVTYPE_2HWEAPON" then
            empty = false
            local score, hit, value = self:ScoreOf(mainHand, weights)
            if not score then return nil end
            cut = self:OffHandCut(link, weights)
            weakest, wornHit, wornValue = score + cut, hit or 0, value or 0
        end
    end

    -- The fifth and sixth returns: the worn hit it would replace, and what
    -- that hit adds to the score to beat (for the hit cap). The seventh: the
    -- pair of one-handers it was weighed against, when not all of it is worn.
    -- The eighth: how much of the score to beat is the new weapon's own half,
    -- lost in the off hand. It comes off both sides for the percent (Judge).
    return weakest or 0, empty, false, weakestSlot, wornHit, wornValue, pair, cut
end

--- Every slot a swap would empty: a two-hander empties the off hand too,
--- and an off-hand item beside a worn two-hander takes the main hand off.
-- The lists are made once and shared by every verdict. Read only.
local ONE_SLOT, WITH_OFF_HAND, WITH_MAIN_HAND = {}, {}, { 17, 16 }

local function ReplacedSlots(equipLoc, slot, shieldTank)
    if equipLoc == "INVTYPE_2HWEAPON" then
        local slots = WITH_OFF_HAND[slot]
        if not slots then
            slots = { slot, 17 }
            WITH_OFF_HAND[slot] = slots
        end
        return slots
    elseif slot == 17 and not shieldTank then
        local mainHand = Items:Equipped(16)
        local mainInfo = mainHand and Items:Info(mainHand)
        if mainInfo and mainInfo.equipLoc == "INVTYPE_2HWEAPON" then return WITH_MAIN_HAND end
    end
    local slots = ONE_SLOT[slot]
    if not slots then
        slots = { slot }
        ONE_SLOT[slot] = slots
    end
    return slots
end
Compare.ReplacedSlots = ReplacedSlots

--- What is worn in those slots now, as links (an empty slot leaves none).
function Compare.WornLinks(slots)
    local links = {}
    for _, slot in ipairs(slots or {}) do
        local worn = Items:Equipped(slot)
        if worn then links[#links + 1] = worn end
    end
    return links
end

-- The last list of worn links made for each list of slots.
local lastLinks = setmetatable({}, { __mode = "k" })

--- WornLinks for a verdict: the list the last verdict on these slots got,
--- while the same gear is in them. A list is never changed once made, so an
--- older verdict keeps what it was judged against. Read only.
local function SharedLinks(slots)
    local kept = lastLinks[slots]
    if kept then
        local count, same = 0, true
        for _, slot in ipairs(slots) do
            local worn = Items:Equipped(slot)
            if worn then
                count = count + 1
                if kept[count] ~= worn then same = false break end
            end
        end
        if same and kept[count + 1] == nil then return kept end
    end
    kept = Compare.WornLinks(slots)
    lastLinks[slots] = kept
    return kept
end

--- Fold in what the worn sets' bonuses gain or lose by the swap
--- (Logic/ItemSets.lua). Nothing changes when no set is touched. The third
--- return is the change, nil when no set was.
local function WithSets(link, slots, weights, score, against)
    local sets = ns.ItemSets
    if not (sets and sets.Apply) then return score, against end
    local ok, newScore, newAgainst, change = pcall(sets.Apply, sets, link, slots, weights, score, against)
    if not ok or type(newScore) ~= "number" or type(newAgainst) ~= "number" then return score, against end
    return newScore, newAgainst, change
end

--- A score against the one to beat: "upgrade", "same" or "downgrade", and
--- the gain in percent. No percent for an empty slot, nor when what is worn
--- scores nothing: any stats at all are better then.
function Compare.Verdict(score, against, empty)
    if empty then return "upgrade" end
    if against <= 0 then return score > against and "upgrade" or "same" end
    local percent = (score - against) / against * 100
    if math.abs(percent) < SAME_WITHIN then return "same", percent end
    return percent > 0 and "upgrade" or "downgrade", percent
end

--- Verdict with `cut` taken off both scores first: the half of its damage
--- the new weapon loses in the off hand, when the score to beat holds it.
function Compare.VerdictLess(score, against, empty, cut)
    if not cut or cut == 0 then return Compare.Verdict(score, against, empty) end
    against = against - cut
    -- Nothing left but rounding is nothing to measure against.
    if against < 1e-6 then against = 0 end
    return Compare.Verdict(score - cut, against, empty)
end

--- The character playing is skipped for upgrades (Alts:SetSkipped, a
--- crafting alt): what would be an upgrade is "skipped" instead, so no
--- arrow, banner, finder row or Tradeskills arrow calls it one, and the
--- tooltip names the other character it helps. The scores stay.
local function Skip(result)
    if result and result.verdict == "upgrade" and ns.Alts and ns.Alts:PlayerSkipped() then
        result.verdict = "skipped"
        result.skipped = true
    end
    return result
end

--- Is Best Armor Only ticked on this character? Kept per character in
--- BlackthornesEquipmentCharDB.bestArmorOnly (off unless ticked).
function Compare.BestArmorOnly()
    return type(ns.charDB) == "table" and ns.charDB.bestArmorOnly == true
end

--- Tick or untick it, and judge everything again.
function Compare:SetBestArmorOnly(on)
    if type(ns.charDB) ~= "table" then return end
    ns.charDB.bestArmorOnly = on and true or nil
    Weights:Changed()
    -- An upgrade quest already picked for lighter armor is let go.
    if ns.UpgradeQuest then pcall(ns.UpgradeQuest.Check, ns.UpgradeQuest) end
end

-- Each class's bit in an item's class mask (Classic's numbers, which the
-- Forever client's tables keep).
local CLASS_BITS = {
    WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16,
    SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024,
}
Compare.CLASS_BITS = CLASS_BITS

local function HasBit(mask, bit)
    return math.floor(mask / bit) % 2 == 1
end

--- The class mask the data gives an item: the Forever client's own first,
--- then Classic's sources, then crafted gear. 0 for all classes, nil when
--- no data knows the item.
function Compare.ClassMask(itemID)
    local forever = ns.ForeverItems and ns.ForeverItems[itemID]
    if forever and tonumber(forever[3]) then return forever[3] end
    local item = ns.Sources and ns.Sources.ITEMS and ns.Sources.ITEMS[itemID]
    if item and tonumber(item[3]) then return item[3] end
    local craft = ns.Crafts and ns.Crafts.ITEMS and ns.Crafts.ITEMS[itemID]
    if craft and tonumber(craft[6]) then return craft[6] end
    return nil
end

--- The names the client gives a class, lower case, for matching an item's
--- "Classes:" line.
local function ClassNames(class)
    local names = {}
    for _, list in ipairs({ _G.LOCALIZED_CLASS_NAMES_MALE, _G.LOCALIZED_CLASS_NAMES_FEMALE }) do
        local name = type(list) == "table" and list[class]
        if type(name) == "string" then names[#names + 1] = name:lower() end
    end
    if class == Weights:PlayerClass() then
        local ok, name = pcall(function() return (_G.UnitClass("player")) .. "" end)
        if ok and name then names[#names + 1] = name:lower() end
    end
    names[#names + 1] = class:lower()
    return names
end

--- May this class wear the item, by the classes it is limited to? Gear
--- marked for other classes only ("Classes: Hunter") is never an upgrade
--- for anyone else. False only when the data or the item's own tooltip
--- says so; anything not known is allowed.
function Compare:ClassAllows(class, link)
    local bit = CLASS_BITS[class]
    local itemID = type(link) == "string" and tonumber(link:match("item:(%d+)")) or tonumber(link)
    if not bit or not itemID then return true end
    local mask = Compare.ClassMask(itemID)
    if mask and mask > 0 then
        -- A mask holding every class (some rows say so outright) limits no one.
        return HasBit(mask, bit)
    end
    if mask == 0 then return true end
    local ok, listed = pcall(Items.ClassesOnTooltip, Items, itemID)
    if not ok or type(listed) ~= "table" then return true end
    for _, name in ipairs(ClassNames(class)) do
        if listed[name] then return true end
    end
    return false
end

-- A verdict grew field by field, each step a bigger table and the old one
-- thrown away: each is made in one go, once all of it is known.
local function CantUse(class, specName, field, value)
    local result = { className = class, specName = specName, verdict = "cantuse" }
    if field then result[field] = value end
    return result
end

--- The verdict on one item for this character.
--
-- @return nil when the item is not gear this addon judges, or its details are
--         not known yet. Otherwise a table:
--   verdict   "upgrade", "downgrade", "same", "equipped" or "cantuse"
--   specName  the spec it was judged for, "Beast Mastery"
--   className the class it was judged for, "HUNTER"
--   percent   how much better or worse, when there is something to measure
--             against
--   empty     true when it would go in an empty slot
--   level     the level it can be worn from, when that is above the player's
--             (an upgrade that has to wait)
-- `only`, when given, judges it in that one slot of a pair (16, the main
-- hand, for a one-hander that would otherwise go in the weaker hand).
function Compare:Judge(link, only)
    link = Items.PlainLink(link)
    if not link then return nil end

    local info = Items:Info(link)
    if not info or not SLOTS[info.equipLoc] then return nil end

    local weights, spec = Weights:ForPlayer()
    if not weights then return nil end

    local class = Weights:PlayerClass()
    local specName = Weights:SpecName(class, spec)
    local train, untrained

    local usable, fromLevel = Weights:CanUse(class, info.classID, info.subclassID, info.equipLoc)
    -- Gear limited to other classes ("Classes: Hunter") is not for it.
    if usable and not self:ClassAllows(class, link) then usable = false end
    -- An off-hand-only weapon needs dual wield, which most classes never
    -- get and the rest learn from a trainer. The client has the last word
    -- when it says this character can.
    if usable and info.equipLoc == "INVTYPE_WEAPONOFFHAND"
        and not Weights:CanDualWield(class, Items:PlayerLevel()) then
        local learns = Weights:DualWieldLevel(class)
        if learns then
            fromLevel = math.max(fromLevel or 0, learns)
            -- Old enough and still the client says no: it has to be
            -- trained first, so it is not an upgrade that can be worn now.
            if (Items:PlayerLevel() or 0) >= learns then train = L["Dual Wield"] end
        else
            usable = false
        end
    end
    if not usable then
        return CantUse(class, specName)
    end

    -- Armor of a kind learned later, far off yet: not for it until close,
    -- so it isn't kept in the bags for many levels.
    if info.classID == 4 and fromLevel
        and (Items:PlayerLevel() or 0) < fromLevel - Compare.LATER_ARMOR_WITHIN then
        return CantUse(class, specName, "laterArmor", fromLevel)
    end

    -- Best Armor Only, ticked on this character: lighter armor than the
    -- heaviest kind it wears is not for it (no tooltip line of its own). A
    -- kind learned later counts in a slot once that slot holds a piece of it.
    if self.BestArmorOnly() and Weights:IsLighterArmor(class, Items:PlayerLevel(),
        info.classID, info.subclassID, info.equipLoc,
        Weights.WornArmorRank(SLOTS[info.equipLoc])) then
        return CantUse(class, specName, "lighterArmor", true)
    end

    -- Judged as a spec that tanks with a one-hander and a shield
    -- (Protection): a two-hander is not for it (no tooltip line of its own).
    local shieldTank = Weights:ShieldTank(class, spec)
    if shieldTank and info.equipLoc == "INVTYPE_2HWEAPON" then
        return CantUse(class, specName, "tankTwoHand", true)
    end

    -- A weapon whose skill is not trained yet is still an upgrade, but one
    -- that can't be put on until it is (`skill`, its name). One of a type
    -- this character ignores until trained, or any while Settings hides
    -- untrained weapons (Logic/WeaponSkills.lua), is not for it at all.
    local skills = ns.WeaponSkills
    if info.classID == 2 and skills then
        local skill, subclassID = skills:Untrained(link)
        if skill then
            if skills:IsHidden(subclassID) then
                local result = CantUse(class, specName, "ignoredSkill", skill)
                result.train = train
                return result
            end
            untrained = skill
        end
    end

    local playerLevel = Items:PlayerLevel()
    local needs = math.max(info.minLevel or 0, fromLevel or 0)
    local later = playerLevel and needs > playerLevel and needs or nil

    local score, hit, hitValue = self:ScoreOf(link, weights)
    if not score then return nil end

    local against, empty, equipped, slot, wornHit, wornValue, pair, cut =
        self:Against(link, info.equipLoc, weights, shieldTank, only)
    if against == nil then return nil end
    if equipped then
        local result = { className = class, specName = specName, slot = slot, verdict = "equipped" }
        if train then result.train = train end
        if untrained then result.skill = untrained end
        if later then result.level = later end
        return result
    end

    -- Hit past the cap counts for less, on this item and on what it replaces.
    local hitCapped, hitLost, setChange
    score, against, hitCapped, hitLost = Capped(self, weights, score, hit, hitValue, against, wornHit, wornValue)
    -- A set bonus the swap would finish counts for it, one it would break
    -- counts against it.
    local replaced = ReplacedSlots(info.equipLoc, slot, shieldTank)
    score, against, setChange = WithSets(link, replaced, weights, score, against)

    -- The percent is of what is worn alone: twice the weapon in the off hand
    -- read +33%, not +100%, with the new one's lost half still in the score
    -- to beat (2026-12-28).
    local verdict, percent = Compare.VerdictLess(score, against, empty, cut)
    local result = {
        className = class, specName = specName, slot = slot, verdict = verdict,
        score = score, against = against, empty = empty, percent = percent, hitCapped = hitCapped,
        -- Kept for Why It's Better (Compare:Why), worked out only when shown.
        weights = weights, replaced = SharedLinks(replaced),
    }
    -- The rest most verdicts have not got: left out, since a field set to
    -- nothing takes room too.
    if hitLost then result.hitLost = hitLost end
    if setChange then result.setChange = setChange end
    if train then result.train = train end
    if untrained then result.skill = untrained end
    if later then result.level = later end
    -- Which of them is the off hand's, going on and coming off.
    if slot == 17 then result.goesOff = "item" end
    if slot == 17 or replaced[2] == 17 then result.comesOff = Items:Equipped(17) or nil end
    -- Weighed against a pair not all worn: Why It's Better counts both.
    if pair then result.replaced, result.comesOff = pair.links, pair.off end

    return Skip(result)
end

-- Rings and trinkets come in pairs: the slot that is not the weaker one.
local PAIRED = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }
-- The two hands a one-handed weapon can go in.
local HANDS = { [16] = 17, [17] = 16 }

local function IDOf(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

--- Can only one of this item be worn at a time? Asked of the client where
--- it can say; otherwise trinkets are taken to be (most are), rings not.
function Compare:IsUnique(link)
    local id = IDOf(link)
    if not id then return false end
    -- Retail: isUnique, limitCategoryName, limitCategoryCount. The older
    -- call: uniqueFamily (-1 for plain Unique), maxEquipped.
    local first, second, third = Items.Call({ "C_Item.GetItemUniquenessByID", "GetItemUniqueness" }, id)
    local ok, answer = pcall(function()
        if first == true or first == -1 then return true end
        if type(second) == "number" and second == 1 then return true end
        if type(third) == "number" and third == 1 then return true end
        if first == false or type(first) == "number" then return false end
        return nil
    end)
    if ok and answer ~= nil then return answer end
    local info = Items:Info(link)
    return info ~= nil and info.equipLoc == "INVTYPE_TRINKET"
end

--- Judge an item known to be carried in the bags, not worn.
--
-- A link alone cannot tell a worn ring from a second copy of it, so Judge
-- calls both "equipped". A copy in the bags is free to go in the other ring
-- or trinket slot, so it is measured against that one instead.
function Compare:JudgeCarried(link)
    -- While the gear you own is read (UI:ReadBags), a piece judged under the
    -- same verdicts keeps its answer (Compare:KeepCarried).
    local kept = self.carriedKept
    -- Never while the Off Spec is judged: a kept answer is the Main Spec's.
    if kept and type(link) == "string" and not (ns.OffSpec and ns.OffSpec:Inside()) then
        local answer = kept.byLink[link]
        if answer then return answer end
        answer = self:JudgeCarriedNow(link)
        -- Only a full answer is kept: a piece still loading is judged again.
        if type(answer) == "table" then kept.byLink[link] = answer end
        return answer
    end
    return self:JudgeCarriedNow(link)
end

--- Read the gear you own with each piece's verdict kept while `key` (what
--- every verdict leans on) stays the same. `fn` runs with the kept answers
--- on; they stay off for everyone else. Opening the character sheet after
--- a scan went old judged the bags, the bank and every other character's
--- spare gear again in one frame, though nothing they are judged by had
--- changed (a Discord report on 2.4.2: big lag each time the sheet opened).
--- Gives back what `fn` gives (its first answer).
function Compare:KeepCarried(key, fn, ...)
    if type(key) ~= "string" then return fn(...) end
    local kept = self.carriedMemo
    if not kept or kept.key ~= key then
        kept = { key = key, byLink = {} }
        self.carriedMemo = kept
    end
    local was = self.carriedKept
    self.carriedKept = kept
    local ok, answer = pcall(fn, ...)
    self.carriedKept = was
    if not ok then error(answer, 0) end
    return answer
end

function Compare:JudgeCarriedNow(link)
    local result = self:Judge(link)
    if not (result and result.verdict == "equipped") then return result end
    -- Not really worn: it stands in for what is worn (the Main Spec's
    -- piece over the Off Spec's gear, or the outfit's piece), so this is
    -- that piece, not a second copy (a Discord report on 2.1.1: the Feral
    -- ring standing in was offered over the other ring, round and round).
    if Items:WornNow(result.slot) ~= link then return result end

    -- A second copy of the one-hander held in one hand can go in the other,
    -- for a character holding two weapons. Judged for that hand alone;
    -- where it does not fit there (a shield, no dual wield) the answer is
    -- "equipped" again and stands.
    local otherHand = HANDS[result.slot]
    if otherHand then
        local info = Items:Info(link)
        if info and info.equipLoc == "INVTYPE_WEAPON" and not self:IsUnique(link) then
            local again = self:Judge(link, otherHand)
            if again and again.verdict ~= "equipped" then return again end
        end
        return result
    end
    if not PAIRED[result.slot] then return result end

    local weights = Weights:ForPlayer()
    if not weights then return result end
    local score, hit, hitValue = self:ScoreOf(link, weights)
    if not score then return result end

    local other = PAIRED[result.slot]
    local worn = Items:Equipped(other)
    if worn == link or self:IsUnique(link) then return result end
    local against, wornHit, wornValue = 0, 0, 0
    if worn then
        against, wornHit, wornValue = self:ScoreOf(worn, weights)
        if not against then return result end
    end
    local hitCapped, hitLost
    score, against, hitCapped, hitLost = Capped(self, weights, score, hit, hitValue, against, wornHit, wornValue)
    score, against = WithSets(link, { other }, weights, score, against)

    local judged = {
        className = result.className, specName = result.specName, slot = other,
        score = score, against = against, empty = not worn,
        hitCapped = hitCapped, hitLost = hitLost,
        weights = weights, replaced = { worn },
    }
    judged.verdict, judged.percent = Compare.Verdict(score, against, not worn)
    return Skip(judged)
end

--- A weapon judged for each hand it fits, for a character who can hold two:
--- a verdict per hand, main hand first, and the one that gains most. Nil
--- where the one verdict already says it all: for a shield tank, for a
--- two-hander looked at or worn, and for a weapon that is worn or can't be
--- used. A second copy of a worn weapon has the other hand only.
--- `result` is the item's verdict from Judge or JudgeCarried. The bag
--- arrows and lists keep to that one.
local HAND_LOCS = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true }

function Compare:JudgeHands(link, result)
    if type(result) ~= "table" or not result.specName then return nil end
    local verdict = result.verdict
    if verdict ~= "upgrade" and verdict ~= "downgrade" and verdict ~= "same" then return nil end
    local info = Items:Info(link)
    if not (info and HAND_LOCS[info.equipLoc]) then return nil end
    local weights, spec = Weights:ForPlayer()
    local class = Weights:PlayerClass()
    if not weights or Weights:ShieldTank(class, spec)
        or not Weights:CanDualWield(class, Items:PlayerLevel()) then return nil end
    local main = Items:Equipped(16)
    local mainInfo = main and Items:Info(main)
    if mainInfo and mainInfo.equipLoc == "INVTYPE_2HWEAPON" then return nil end

    local hands, best, bestGain = {}, nil, nil
    for hand = 16, 17 do
        local judged = self:Judge(link, hand)
        -- Judged for the other hand all the same: it doesn't fit this one.
        if judged and judged.slot == hand and judged.verdict ~= "equipped" and judged.verdict ~= "skipped" then
            hands[#hands + 1] = judged
            local gain = judged.score - judged.against
            if not best or gain > bestGain then best, bestGain = judged, gain end
        end
    end
    if not best then return nil end
    return hands, best
end

--- The biggest upgrade in the bags for each slot, that can be worn now.
--
-- A new ring is judged against the weaker ring, so two good rings in the
-- bags would both land on that one slot. The runner-up is then measured
-- against the other ring, so the second slot shows it too.
-- @return { [inventory slot] = { link, result } }
function Compare:BestInBags()
    local best, paired = {}, {}
    for bag = FIRST_BAG, LAST_BAG do
        for bagSlot = 1, Items:BagSize(bag) do
            local link = Items:InBag(bag, bagSlot)
            local ok, result = pcall(self.JudgeCarried, self, link)
            if ok and Compare.WearableUpgrade(result) and result.slot then
                local gain = (result.score or 0) - (result.against or 0)
                local entry = { link = link, result = result, gain = gain, where = bag * 100 + bagSlot }
                -- A weapon the character can wear now beats one that waits
                -- on training, whatever the gain: the gear window offers it
                -- to put on.
                local held = best[result.slot]
                local trained, heldTrained = not result.skill, held and not held.result.skill
                if not held or (trained and not heldTrained)
                    or (trained == heldTrained and gain > held.gain) then
                    best[result.slot] = entry
                end
                if PAIRED[result.slot] then paired[#paired + 1] = entry end
            end
        end
    end

    local weights = #paired > 1 and Weights:ForPlayer()
    for _, pair in ipairs({ { 11, 12 }, { 13, 14 } }) do
        local taken = best[pair[1]] or best[pair[2]]
        local other = best[pair[1]] and pair[2] or pair[1]
        if weights and taken and not best[other] then
            local worn = Items:Equipped(other)
            local wornScore, wornHit, wornValue = 0, 0, 0
            if worn then
                wornScore, wornHit, wornValue = self:ScoreOf(worn, weights)
            end
            for _, entry in ipairs(wornScore and paired or {}) do
                local result = entry.result
                local twin = IDOf(entry.link) == IDOf(taken.link) and self:IsUnique(entry.link)
                if entry.where ~= taken.where and not twin
                    and (result.slot == pair[1] or result.slot == pair[2]) then
                    -- Scored again against this ring, since the hit cap
                    -- depends on which one it replaces.
                    local raw, hit, hitValue = self:ScoreOf(entry.link, weights)
                    local score, against = Capped(self, weights, raw or result.score or 0, hit, hitValue,
                        wornScore, wornHit, wornValue)
                    score, against = WithSets(entry.link, { other }, weights, score, against)
                    local percent = against > 0 and (score - against) / against * 100 or nil
                    local beats = not worn or (percent and percent >= SAME_WITHIN)
                        or (against <= 0 and score > 0)
                    local gain = score - against
                    if beats and (not best[other] or gain > best[other].gain) then
                        best[other] = {
                            link = entry.link, gain = gain, where = entry.where,
                            result = {
                                verdict = "upgrade", className = result.className,
                                specName = result.specName, slot = other, score = score,
                                against = against, empty = not worn, percent = worn and percent or nil,
                            },
                        }
                    end
                end
            end
        end
    end
    return best
end

--- Is a verdict an upgrade that can be put on right now: not waiting on a
--- level or on training?
function Compare.WearableUpgrade(result)
    return type(result) == "table" and result.verdict == "upgrade"
        and not result.level and not result.train
end

--- How much better, in words: "+14%", "fills an empty slot" or "better stats".
function Compare:HowMuch(result)
    if result.empty then return L["fills an empty slot"] end
    if result.percent then return ("%+d%%"):format(math.floor(result.percent + 0.5)) end
    return L["better stats"]
end

--- Should this item get the upgrade arrow in the bags? Only a real upgrade
--- that can be worn now. `carried` says the link is a copy in the bags.
function Compare:IsUpgradeNow(link, carried)
    local ok, result = pcall(carried and self.JudgeCarried or self.Judge, self, link)
    return ok and Compare.WearableUpgrade(result)
end

--- Is an item with this ID worn anywhere? Rings and trinkets have two
--- slots, so a ring asked about by ID could otherwise be measured against the
--- other ring and called an upgrade over itself.
--- The item IDs worn now, as a set: read once for a long list, where asking
--- IsWornID per item would read all nineteen slots each time.
function Compare:WornIDs()
    local ids = {}
    for slot = 1, 19 do
        local worn = Items:Equipped(slot)
        local id = worn and tonumber(worn:match("item:(%d+)"))
        if id then ids[id] = true end
    end
    return ids
end

function Compare:IsWornID(itemID)
    for slot = 1, 19 do
        local worn = Items:Equipped(slot)
        if worn and tonumber(worn:match("item:(%d+)")) == itemID then return true end
    end
    return false
end

--- The call other addons make (Tradeskills' item lists): true when an item is
--- an upgrade that can be worn now, false otherwise, and it never raises.
--- `item` is an item ID or a link. Keep the name and meaning stable; see
--- CLAUDE.md.
function Compare:IsUpgrade(item)
    if type(item) == "number" then
        local ok, worn = pcall(self.IsWornID, self, item)
        if not ok or worn then return false end
        item = ("item:%d"):format(item)
    end
    return self:IsUpgradeNow(item)
end

--------------------------------------------------------------------------------
-- Words
--------------------------------------------------------------------------------

local CLASS_NAMES = {
    WARRIOR = L["Warriors"], PALADIN = L["Paladins"], HUNTER = L["Hunters"], ROGUE = L["Rogues"],
    PRIEST = L["Priests"], SHAMAN = L["Shamans"], MAGE = L["Mages"], WARLOCK = L["Warlocks"],
    DRUID = L["Druids"],
}

--------------------------------------------------------------------------------
-- Why It's Better (the owner said build it, 2026-11-26)
--------------------------------------------------------------------------------

-- Plain crit and hit rating count with crit and hit, so each shows as one row.
local WHY_SAME = { anyCrit = "crit", anyHit = "hit" }
-- Stats counted per 1%, shown with a percent sign.
local WHY_PER = { crit = true, hit = true, haste = true, spellCrit = true, spellHit = true,
    dodge = true, parry = true, block = true }
-- A stat worth less than this share of the biggest change is left out of
-- the plain line (it still gets its bar).
local WHY_SMALL = 0.1
-- Losses no more than this share of the gains read "a little less".
local WHY_LITTLE = 0.5
-- The gain one stat must hold to be "most of the gain".
local WHY_MOST = 0.5

local whyNames
local function WhyName(key, ranged)
    if key == "dps" then return Weights.Label(ranged and "Ranged weapon dps" or "Melee weapon dps") end
    if not whyNames then
        whyNames = {}
        for _, entry in ipairs(Weights.STAT_ORDER or {}) do whyNames[entry.key] = entry.name end
    end
    return Weights.Label(whyNames[key] or key)
end

local function StatsOf(link)
    local bare, extra = EnchantOn(link, Items:Info(link))
    local raw = Items:Stats(bare)
    if not raw then return nil end
    local stats = Weights:Normalize(raw)
    Weights:AddSchools(stats, Items:SchoolDamage(bare))
    AddEnchant(stats, extra)
    return stats
end

-- A weapon that can be held in the off hand (not a shield or a book).
local function IsOffWeapon(link)
    local info = Items:Info(link)
    return info ~= nil and OFF_HAND_WEAPONS[info.equipLoc] == true
end

--- What changes when the item goes on, for the spec it was judged for:
--- each stat that spec weighs and that goes up or down, with what the
--- change is worth to it. Gains first, then losses, each biggest first.
--- Read from the verdict's kept weights and the pieces it replaces, so it
--- costs nothing until it is shown. Nil when it can't be told yet.
-- Each change: { key, name, amount, worth, per }
function Compare:Why(link, result)
    if type(result) ~= "table" or type(result.weights) ~= "table" or type(link) ~= "string" then return nil end
    local mine = StatsOf(link)
    if not mine then return nil end
    local info = Items:Info(link)
    local ranged = info and RANGED[info.equipLoc] or false
    local weights = result.weights
    local by = {}
    -- `held` is true for a weapon in the off hand, which deals half its damage.
    local function Add(stats, sign, held)
        for name, value in pairs(stats) do
            local weight = type(value) == "number" and Weights.WeightOf(name, weights, ranged)
            if held and name == "dps" and weight then value = value * Compare.OFF_HAND_DAMAGE end
            if type(weight) == "number" and weight > 0 then
                local key = WHY_SAME[name] or name
                local change = by[key] or { key = key, amount = 0, worth = 0 }
                change.amount = change.amount + sign * value
                change.worth = change.worth + sign * value * weight
                by[key] = change
            end
        end
    end
    -- Never by its link: the finder judges one text and shows another.
    Add(mine, 1, result.goesOff == "item" and IsOffWeapon(link))
    -- A partner it is weighed with goes on too (Logic/BackupWeapons.lua).
    for _, other in ipairs(result.added or {}) do
        local stats = StatsOf(other)
        if not stats then return nil end
        Add(stats, 1, result.goesOff == "partner" and IsOffWeapon(other))
    end
    local comesOff = result.comesOff
    for _, worn in ipairs(result.replaced or {}) do
        local stats = StatsOf(worn)
        if not stats then return nil end
        Add(stats, -1, comesOff == worn and IsOffWeapon(worn))
        -- The same weapon in both hands: only one of them is in the off hand.
        if comesOff == worn then comesOff = nil end
    end
    -- Hit past the cap is worth less.
    if by.hit and result.hitLost then by.hit.worth = by.hit.worth - result.hitLost end
    local changes = {}
    for key, change in pairs(by) do
        if math.abs(change.amount) > 1e-6 and math.abs(change.worth) > 1e-6 then
            change.name = WhyName(key, ranged)
            change.per = WHY_PER[key] or false
            changes[#changes + 1] = change
        end
    end
    table.sort(changes, function(a, b)
        if (a.worth > 0) ~= (b.worth > 0) then return a.worth > 0 end
        if math.abs(a.worth) ~= math.abs(b.worth) then return math.abs(a.worth) > math.abs(b.worth) end
        return a.key < b.key
    end)
    return changes
end

--- "+7", "+1%", "-0.5%": a change as its bar's number.
function Compare.WhyAmount(change)
    local amount = change.amount
    local text
    if math.abs(amount) >= 1 then
        text = ("%+d"):format(amount >= 0 and math.floor(amount + 0.5) or -math.floor(-amount + 0.5))
    else
        text = ("%+.1f"):format(amount)
    end
    if change.per then text = text .. "%" end
    return text
end

-- The gains and losses that count for the words, and what all of each add to.
local function WhySides(changes)
    local gains, losses, gainTotal, lossTotal, biggest = {}, {}, 0, 0, 0
    for _, change in ipairs(changes or {}) do
        biggest = math.max(biggest, math.abs(change.worth))
        if change.worth > 0 then gainTotal = gainTotal + change.worth
        else lossTotal = lossTotal - change.worth end
    end
    for _, change in ipairs(changes or {}) do
        if math.abs(change.worth) >= biggest * WHY_SMALL then
            local side = change.worth > 0 and gains or losses
            side[#side + 1] = change
        end
    end
    return gains, losses, gainTotal, lossTotal
end

--- The plain line: "More Strength and Crit. A little less Agility." Two
--- gains and two losses at most. Nil when nothing changes.
function Compare.WhyLine(changes)
    local gains, losses, gainTotal, lossTotal = WhySides(changes)
    local parts = {}
    if #gains >= 2 then
        parts[#parts + 1] = L.Format("More %s and %s.", gains[1].name, gains[2].name)
    elseif #gains == 1 then
        parts[#parts + 1] = L.Format("More %s.", gains[1].name)
    end
    local little = gainTotal > 0 and lossTotal <= gainTotal * WHY_LITTLE
    if #losses >= 2 then
        parts[#parts + 1] = little and L.Format("A little less %s and %s.", losses[1].name, losses[2].name)
            or L.Format("Less %s and %s.", losses[1].name, losses[2].name)
    elseif #losses == 1 then
        parts[#parts + 1] = little and L.Format("A little less %s.", losses[1].name)
            or L.Format("Less %s.", losses[1].name)
    end
    if #parts == 0 then return nil end
    return table.concat(parts, " ")
end

--- What the gain is worth, said plainly: "Most of the gain is Strength.
--- Agility takes a little back." Nil when there is nothing to say.
function Compare.WhyWorth(changes)
    local gains, losses, gainTotal, lossTotal = WhySides(changes)
    local parts = {}
    if gains[1] and gainTotal > 0 and gains[1].worth >= gainTotal * WHY_MOST then
        parts[#parts + 1] = L.Format("Most of the gain is %s.", gains[1].name)
    end
    if losses[1] and gainTotal > 0 and lossTotal <= gainTotal * WHY_LITTLE then
        parts[#parts + 1] = L.Format("%s takes a little back.", losses[1].name)
    end
    if #parts == 0 then return nil end
    return table.concat(parts, " ")
end

--- A weapon skill's name as the player's client says it (result.skill and
--- result.ignoredSkill keep the data's English name as the key).
function Compare.SkillShown(name)
    local skills = ns.WeaponSkills
    return skills and skills.Shown and skills.Shown(name) or name
end

--- The line a tooltip shows for a verdict, and the colour to show it in, or
--- nil when there is nothing worth saying (the item is the one worn).
function Compare:Describe(result)
    if not result then return nil end

    local verdict, spec = result.verdict, result.specName
    local percent = result.percent and ("%+d%%"):format(math.floor(result.percent + 0.5)) or nil

    if verdict == "cantuse" and (result.lighterArmor or result.laterArmor or result.tankTwoHand) then
        return nil
    elseif verdict == "cantuse" and result.ignoredSkill then
        return L.Format("Ignored until you train %s", Compare.SkillShown(result.ignoredSkill)), "muted"
    elseif verdict == "cantuse" then
        return L.Format("%s can't use this", CLASS_NAMES[result.className] or L["Your class"]), "muted"
    elseif verdict == "equipped" or verdict == "skipped" then
        return nil
    elseif verdict == "upgrade" then
        local how = result.empty and L["fills an empty slot"] or percent or L["better stats"]
        if result.level then
            return L.Format("Upgrade for %s at level %d: %s", spec, result.level, how), "warn"
        end
        if result.train or result.skill then
            return L.Format("Upgrade for %s once you train %s: %s", spec,
                result.train or Compare.SkillShown(result.skill), how), "warn"
        end
        return L.Format("Upgrade for %s: %s", spec, how), "upgrade"
    elseif verdict == "downgrade" then
        return L.Format("Worse for %s: %s", spec, percent), "downgrade"
    end
    return L.Format("About the same for %s", spec), "muted"
end

--------------------------------------------------------------------------------
-- /beq bags
--------------------------------------------------------------------------------

function Compare:ReportBags()
    local weights, spec = Weights:ForPlayer()
    if not weights then
        ns.Print(L.Format("no stat weights for %s yet", Weights:PlayerClass() or L["this class"]))
        return
    end

    ns.Print(L.Format("gear in your bags, judged as |c%s%s|r", ns.COLORS.accent,
        Weights:SpecName(Weights:PlayerClass(), spec)))

    local shown = 0
    for bag = FIRST_BAG, LAST_BAG do
        for slot = 1, Items:BagSize(bag) do
            local link = Items:InBag(bag, slot)
            local ok, result = pcall(self.Judge, self, link)
            local text, color = nil, nil
            if ok then text, color = self:Describe(result) end
            if text then
                shown = shown + 1
                ns.PrintRaw(("  %s  |c%s%s|r"):format(link, ns.COLORS[color], text))
            end
        end
    end

    if shown == 0 then
        ns.PrintRaw(L.Format("  |c%snothing in your bags to wear|r", ns.COLORS.muted))
    end
end

ns.RegisterCommand("bags", L["judge every piece of gear in your bags"], function()
    Compare:ReportBags()
end)
