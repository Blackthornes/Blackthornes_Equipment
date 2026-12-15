-- The Off Spec's set in the bank counts as owned (a Discord report on 2.1.1).
--
-- With the Off Spec's set kept in the bank to free bag space, the Off Spec
-- measured gear against what the Main Spec wears: the banked shield read
-- as a huge upgrade, and a shield in the bags a little better than the
-- banked one read as huge too, where it read "+15%" with the set carried.
-- What must hold:
--   1. A piece of the Off Spec's set in this character's bank is no Off
--      Spec upgrade: it is the set.
--   2. Shields are measured against the banked one: one on offer a little
--      better reads a little better, a worse one in the bags is no upgrade.
--   3. Switch Gear puts on only what the bags carry: no step for a banked
--      piece.
--   4. A piece in the bank note that is also carried (moved out while the
--      bank was open) counts once.
--   5. Another character's bank is not this character's gear.
--   6. When the bank note changes, the outfit follows without a reload.
--   7. With the bank open, gear moved between the bags and the bank is
--      kept on the note at once, not only at the next visit.

local lfs_cwd = os.getenv("PWD") or "."
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("offspecbank")

local ARMOR, WEAPON = 4, 2
local SHIELD, PLATE = 6, 4
local SWORD1H, SWORD2H = 7, 8

local function Tank(n) return { ITEM_MOD_STAMINA_SHORT = n, ITEM_MOD_STRENGTH_SHORT = math.floor(n / 4) } end
local function Ret(n) return { ITEM_MOD_STRENGTH_SHORT = n } end

local ITEMS = {
    ["item:1"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = SWORD2H, stats = Ret(30) },
    ["item:10"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = PLATE, stats = Ret(2) },
    ["item:3"] = { loc = "INVTYPE_WEAPON", class = WEAPON, subclass = SWORD1H, stats = Tank(10) },
    ["item:4"] = { loc = "INVTYPE_SHIELD", class = ARMOR, subclass = SHIELD, stats = Tank(20) },
    ["item:5"] = { loc = "INVTYPE_SHIELD", class = ARMOR, subclass = SHIELD, stats = Tank(23) },
    ["item:6"] = { loc = "INVTYPE_SHIELD", class = ARMOR, subclass = SHIELD, stats = Tank(12) },
}

local ns = env.Load()
_G.UnitClass = function() return "Paladin", "PALADIN", 2 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
_G.UnitGUID = function() return "Player-1-00000001" end
-- The Main Spec's gear on, nothing of the tank set in the bags.
env.InstallItems(ITEMS, { [16] = "item:1", [5] = "item:10" }, { [0] = {} }, 40)

local S = ns.Sources
ns.Crafts.ITEMS = {}
ns.RollData.ITEMS = {}
S.ZONES = { [12] = "Elwynn Forest" }
S.NPCS = { [1] = { "Corina Steele", 12, 41.5, 65.9, "A" } }
S.QUESTS, S.DUNGEONS, S.BOSSES, S.FOREVER = {}, {}, {}, {}
S.ITEMS = {}
for _, id in ipairs({ 1, 3, 4, 5, 6 }) do S.ITEMS[id] = { 30, 30, 0, 0, 100, v = { 1, 0 } } end

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

local OffSpec, SwitchGear = ns.OffSpec, ns.SwitchGear
ns.charDB.spec = "ret"
ns.charDB.offSpec = "prot"

local notes = ns.Alts:Notes()
-- The tank set sits in this character's bank.
notes["Player-1-00000001"] = { name = "Tester", bank = {
    { link = "item:3", bound = true }, { link = "item:4", bound = true } } }
OffSpec:Forget()

local function Verdict(result) return type(result) == "table" and result.verdict or tostring(result) end
local function Percent(result) return type(result) == "table" and tonumber(result.percent) or nil end

-- 1.
local banked = OffSpec:Judge("item:4")
suite.check("the banked tank shield is no Off Spec upgrade", Verdict(banked) ~= "upgrade",
    Verdict(banked) .. " " .. tostring(Percent(banked)))
suite.check("it is in the Off Spec's outfit", OffSpec:InOutfit("item:4"))
suite.check("so is the banked one-hander", OffSpec:InOutfit("item:3"))

-- 2.
env.bags = { [0] = { [1] = "item:6" } }
OffSpec:Forget()
local little = OffSpec:Judge("item:5")
suite.check("a shield on offer a little better than the banked one reads a little better",
    Verdict(little) == "upgrade" and Percent(little) and Percent(little) > 0 and Percent(little) < 50,
    Verdict(little) .. " " .. tostring(Percent(little)))
local worse = OffSpec:Judge("item:6", true)
suite.check("a worse shield in the bags is no Off Spec upgrade", Verdict(worse) ~= "upgrade",
    Verdict(worse) .. " " .. tostring(Percent(worse)))
suite.check("and gets no blue arrow", OffSpec:OnlyUpgrade("item:6", true) == nil)

-- 3.
env.bags = { [0] = {} }
OffSpec:Forget()
local steps = SwitchGear.Steps(SwitchGear:OffTarget())
local toBank = false
for _, step in ipairs(steps) do
    if step.to == "item:3" or step.to == "item:4" then toBank = true end
end
suite.check("Switch Gear has no step to put on a banked piece", not toBank)

-- 4. The shield was taken out while the bank was open: the note still
-- lists it.
env.bags = { [0] = { [1] = "item:4" } }
OffSpec:Forget()
suite.check("a carried piece still in the bank note is in the outfit once",
    OffSpec:InOutfit("item:4") and Verdict(OffSpec:Judge("item:4", true)) ~= "upgrade")
local outfit = OffSpec:Outfit() or {}
suite.check("Switch Gear puts that carried shield on",
    outfit[17] == "item:4")

-- 5.
env.bags = { [0] = {} }
notes["Player-1-00000001"].bank = nil
notes["Player-2-00000002"] = { name = "Alt", bank = { { link = "item:4", bound = true } } }
OffSpec:Forget()
suite.check("another character's banked shield is not this character's",
    not OffSpec:InOutfit("item:4"))
notes["Player-2-00000002"] = nil

-- 6. No Forget: the note alone changes.
local before = OffSpec:Judge("item:6")
notes["Player-1-00000001"].bank = { { link = "item:4", bound = true } }
local after = OffSpec:Judge("item:6")
suite.check("with no shield owned, a shield on offer is an Off Spec upgrade", Verdict(before) == "upgrade",
    Verdict(before))
suite.check("once the bank holds a better one, the outfit follows", Verdict(after) ~= "upgrade",
    Verdict(after) .. " " .. tostring(Percent(after)))

-- 7.
local function Fire(event, ...) ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, event, ...) end
local bankBag = ns.Alts.BankBags()[1]
env.bags = { [0] = {}, [bankBag] = { [1] = "item:3", [2] = "item:5" } }
Fire("BANKFRAME_OPENED")
suite.check("opening the bank reads the set in it", OffSpec:InOutfit("item:5") and OffSpec:InOutfit("item:3"))
-- Take the shield out and put the old one in, the bank still open.
env.bags = { [0] = { [1] = "item:5" }, [bankBag] = { [1] = "item:3", [2] = "item:4" } }
Fire("BAG_UPDATE_DELAYED")
local kept = {}
for _, entry in ipairs(notes["Player-1-00000001"].bank or {}) do kept[entry.link] = true end
suite.check("a piece taken out while the bank is open leaves the note", not kept["item:5"] and kept["item:4"])
Fire("BANKFRAME_CLOSED")
env.bags = { [0] = {}, [bankBag] = {} }
Fire("BAG_UPDATE_DELAYED")
kept = {}
for _, entry in ipairs(notes["Player-1-00000001"].bank or {}) do kept[entry.link] = true end
suite.check("with the bank shut, the note keeps what was last seen", kept["item:4"] and kept["item:3"])

-- 8. The bank opened and shut again before its first read (bug hunt,
-- 2026-12-15): the late read found no bank slots and wiped the note.
local waiting, after = {}, _G.C_Timer.After
_G.C_Timer.After = function(_, fn) waiting[#waiting + 1] = fn end
env.bags = { [0] = {} }
Fire("BANKFRAME_OPENED")
Fire("BANKFRAME_CLOSED")
for _, fn in ipairs(waiting) do fn() end
_G.C_Timer.After = after
kept = {}
for _, entry in ipairs(notes["Player-1-00000001"].bank or {}) do kept[entry.link] = true end
suite.check("a bank shut within half a second keeps the note", kept["item:4"] and kept["item:3"])
suite.check("and the shield in it still counts", OffSpec:InOutfit("item:4"))

suite.done()
