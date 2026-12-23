-- When Equipment tells Butler gear is no use (`noUse`, Logic/Butler.lua),
-- with real weapon sets, a real Off Spec and gear still loading. Butler
-- sells common gear on this word, so whatever can't be told now must leave
-- it out:
--   1. a piece of the backup weapon set while a fishing pole is in hand;
--   2. a weapon while another owned one is still loading;
--   3. gear the Off Spec would wear at a later level, or can't judge yet;
--   4. anything while the game won't say who is playing (a dungeon);
--   5. gear another character may need, while what they wear is loading;
--   6. a piece Switch Gear noted to put back on.
-- Loaded gear with no stats is not "still loading" and holds nothing up.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("butlernouse")

local ARMOR, WEAPON = 4, 2
local SHIELD, PLATE = 6, 4
local SWORD1H, SWORD2H, POLE = 7, 8, 20

local function Str(n) return { ITEM_MOD_STRENGTH_SHORT = n } end

local ITEMS = {
    ["item:1"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = SWORD2H, stats = Str(80) },  -- worn
    ["item:2"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = SWORD1H, stats = Str(45) },    -- the backup pair,
    ["item:3"] = { loc = "INVTYPE_SHIELD", class = ARMOR, subclass = SHIELD, stats = Str(40) },      -- better than it
    ["item:4"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = SWORD1H, stats = Str(2) },     -- a poor sword
    ["item:5"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Str(40) },        -- worn
    ["item:6"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Str(1) },         -- a poor chest
    ["item:7"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = { ITEM_MOD_STAMINA_SHORT = 60 }, minLevel = 45 }, -- Prot, later
    ["item:9"] = { loc = "INVTYPE_HEAD", class = ARMOR, subclass = PLATE, stats = Str(1) },             -- comes in late
    ["item:10"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Str(0) },        -- an alt wears it
    ["item:11"] = { loc = "INVTYPE_HOLDABLE", class = ARMOR, subclass = 0 },                         -- loaded, no stats
    ["item:12"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = SWORD2H, stats = Str(1) },  -- a poor two-hander
    ["item:8"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = POLE, stats = {} },
}

local ns = env.Load()
local guid = "Player-1-ME"
_G.UnitClass = function() return "Paladin", "PALADIN", 2 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
_G.UnitGUID = function(unit) return unit == "player" and guid or nil end
local clock = 100
_G.GetTime = function() return clock end
env.InstallItems(ITEMS, { [16] = "item:1", [5] = "item:5" }, { [0] = {
    [1] = "item:2", [2] = "item:3", [3] = "item:4", [4] = "item:6", [5] = "item:7", [6] = "item:8",
} }, 40)

-- One item the client has not loaded: its kind is known, nothing else.
local loading
local C = _G.C_Item
local realStats, realInfo = C.GetItemStats, C.GetItemInfo
C.GetItemStats = function(link) if link ~= loading then return realStats(link) end end
C.GetItemInfo = function(link) if link ~= loading then return realInfo(link) end end

local Butler, Backup, OffSpec, Items, Compare = ns.Butler, ns.BackupWeapons, ns.OffSpec, ns.Items, ns.Compare
ns.charDB.spec = "ret"
local SLOT = { ["item:2"] = 1, ["item:3"] = 2, ["item:4"] = 3, ["item:6"] = 4, ["item:7"] = 5 }

local function Fresh()
    clock = clock + 10
    Items.ForgetStats()
    Compare:ForgetScores()
    Backup:Forget()
    OffSpec:Forget()
    if Items.Forget then Items.Forget() end
end

local function NoUse(link)
    local advice = Butler:Advise(link, 0, SLOT[link])
    return advice ~= nil and advice.noUse == true
end

-- 2. The shield is still loading, so the pair can't be made.
loading = "item:3"
Fresh()
suite.check("the sample: no set without the shield", not Backup:InSet("item:2"))
suite.check("the sword of a set still loading is not no use", not NoUse("item:2"))
suite.check("and says so", Butler:Advise("item:2", 0, 1).loading == true)
suite.check("nor any other weapon meanwhile", not NoUse("item:4"))
suite.check("a chest does not wait for it", NoUse("item:6"))
loading = nil
if Items.Forget then Items.Forget() end
local asked = 0
local owned = Backup.Owned
Backup.Owned = function(...) asked = asked + 1; return owned(...) end
Backup:Pieces(); Backup:Pieces()
suite.check("the pieces are not read again at once", asked == 0, asked)
clock = clock + 3
suite.check("a moment later they are, with nothing else changed", Backup:InSet("item:2") and asked > 0, asked)
asked = 0
clock = clock + 60
Backup:Pieces()
suite.check("and kept once all had loaded", asked == 0, asked)
Backup.Owned = owned

-- The plain case.
Fresh()
local set = Backup:Set()
suite.check("the sample: the sword and shield are the backup set, and beat the two-hander",
    set and set.mode == "pair" and set.beats and Backup:InSet("item:2") and Backup:InSet("item:3"))
suite.check("neither is no use", not NoUse("item:2") and not NoUse("item:3"))
suite.check("the poor sword and chest are", NoUse("item:4") and NoUse("item:6"))

-- 1. A fishing pole goes on; the two-hander goes to the bags.
Items:Equipped(16)
env.worn[16], env.bags[0][6] = "item:8", "item:1"
Fresh()
suite.check("the sample: with the pole in hand the set can't be told", Backup:Set() == nil)
suite.check("the backup set is still not no use", not NoUse("item:2") and not NoUse("item:3"))
suite.check("nor any other weapon", not NoUse("item:4"))
suite.check("with nothing to wait for", Butler:Advise("item:4", 0, 3).loading == nil)
suite.check("a chest does not wait for the pole", NoUse("item:6"))
env.worn[16], env.bags[0][6] = "item:1", "item:8"
Fresh()
suite.check("the pole put away, the poor sword is no use again", NoUse("item:4") and not NoUse("item:2"))

-- 3. The Off Spec.
Fresh()
suite.check("with no Off Spec the tank chest for later is no use", NoUse("item:7"))
OffSpec:Set("prot")
Fresh()
local off = OffSpec:Judge("item:7", true)
suite.check("the sample: Protection wants it at 45", off and off.verdict == "upgrade" and off.level == 45,
    off and off.verdict)
suite.check("so it is not in the outfit yet", not OffSpec:InOutfit("item:7"))
suite.check("and it is not no use", not NoUse("item:7"))
suite.check("the poor chest is, for both specs", NoUse("item:6"))
env.bags[0][7], loading = "item:9", "item:9"
Fresh()
suite.check("nothing is no use while the Off Spec's outfit is loading", not NoUse("item:6"))
loading = nil
Fresh()
suite.check("and it is again once it has loaded", NoUse("item:6"))
env.bags[0][7] = "item:11"
Fresh()
suite.check("the sample: a held piece with no stats can't be scored", Compare:ScoreOf("item:11", ns.Weights:ForPlayer()) == nil)
suite.check("loaded gear with no stats holds nothing up", NoUse("item:6") and NoUse("item:4"))
env.bags[0][7] = nil
OffSpec:Set(nil)
Fresh()
suite.check("nor with no Off Spec", NoUse("item:6") and NoUse("item:4"))

-- 4. A dungeon hides who is playing.
Fresh()
guid = nil
suite.check("nothing is no use while the game won't say who is playing", not NoUse("item:6"))
guid = "Player-1-ME"
suite.check("and it is again after", NoUse("item:6"))

-- 5. An alt wears a chest the client has not loaded.
ns.db.characterGear = { ["Player-1-ALT"] = { name = "Alt", class = "PALADIN", spec = "ret", level = 60,
    realm = ns.Alts.Realm(), faction = "Alliance", worn = { [5] = "item:10" } } }
loading = "item:10"
Fresh()
local advice = Butler:Advise("item:6", 0, 4)
suite.check("what an alt wears is loading: not no use", advice and advice.noUse == nil and advice.alt == nil)
suite.check("and says it is loading", advice.loading == true)
loading = nil
Fresh()
advice = Butler:Advise("item:6", 0, 4)
suite.check("loaded: it is an upgrade for the alt", advice.alt and advice.alt.key == "Player-1-ALT" and advice.noUse == true,
    advice.alt and advice.alt.key)
suite.check("and nothing is loading", advice.loading == nil)
ns.db.characterGear["Player-1-ALT"].worn = { [17] = "item:11" }
env.bags[0][7], SLOT["item:12"] = "item:12", 7
Fresh()
suite.check("an alt's loaded held piece with no stats holds nothing up", NoUse("item:12"))
env.bags[0][7] = nil
ns.db.characterGear = nil

-- 6. Switch Gear took the poor chest off and will put it back on.
Fresh()
ns.charDB.swapBack = { [5] = "item:6", [17] = false }
suite.check("a piece Switch Gear puts back on is not no use", not NoUse("item:6"))
suite.check("other gear still is", NoUse("item:4"))
ns.charDB.swapBack = nil
suite.check("and it is again with nothing to put back", NoUse("item:6"))

-- The next suite has no clock and no GUID unless it sets them.
_G.GetTime, _G.UnitGUID = nil, nil

suite.done()
