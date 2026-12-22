-- Swap Your Weapons (2026-12-22): the off hand deals half damage, so the
-- harder hitter belongs in the main hand. My Gear says so when a swap is
-- worth it, and Swap Them does it.
--
-- What must hold:
--   1. Only two weapons that fit either hand, only a gain of 1% or more,
--      never when the off hand's is the faster one.
--   2. Upgrades in the bags come first; the card shows when there are none.
--   3. A click swaps the two; never in a fight (the button is grey) and
--      never with something on the cursor.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("swapweapons")

local function Weapon(loc, dps, agility)
    return { loc = loc or "INVTYPE_WEAPON", class = 2, subclass = 7, bind = 0,
        stats = { ITEM_MOD_AGILITY_SHORT = agility or 5, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps } }
end
local ITEMS = {
    ["item:1"] = Weapon(nil, 30), ["item:2"] = Weapon(nil, 40), ["item:3"] = Weapon("INVTYPE_WEAPONOFFHAND", 40),
    ["item:4"] = Weapon("INVTYPE_WEAPONMAINHAND", 30), ["item:5"] = Weapon(nil, 30.2), ["item:6"] = Weapon(nil, 80, 60),
}
local ns = env.Load()
_G.UnitClass = function() return "Rogue", "ROGUE", 4 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems(ITEMS, { [16] = "item:1", [17] = "item:2" }, { [0] = {} }, 60)
local S = ns.Sources
S.QUESTS, S.DUNGEONS, S.BOSSES, S.FOREVER, S.ITEMS = {}, {}, {}, {}, {}
ns.Crafts.ITEMS, ns.RollData.ITEMS = {}, {}
local fighting, cursor, speeds, picked = false, nil, { 2.6, 2.6 }, {}
_G.InCombatLockdown = function() return fighting end
_G.GetCursorInfo = function() return cursor end
_G.UnitAttackSpeed = function() return speeds[1], speeds[2] end
_G.PickupInventoryItem = function(slot) picked[#picked + 1] = slot end
for _, module in ipairs(ns.moduleOrder) do if module.OnEnable then module:OnEnable() end end
ns.charDB.spec = "combat"
ns.Weights:Changed()
local MyGear = ns.MyGear
local function Fire(event) ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, event) end

local function With(main, off)
    env.worn[16], env.worn[17] = main, off
    return MyGear.SwapGain()
end

-- 1.
local weights = ns.Weights:ForPlayer()
local a, b = ns.Compare:ScoreOf("item:1", weights), ns.Compare:ScoreOf("item:2", weights)
local cutA, cutB = ns.Compare:OffHandCut("item:1", weights), ns.Compare:OffHandCut("item:2", weights)
local gain = With("item:1", "item:2")
suite.check("the harder hitter in the off hand: a gain", gain == math.floor((cutB - cutA) / (a + b - cutB) * 100 + 0.5)
    and gain >= 1, gain)
suite.check("already the right way round: none", With("item:2", "item:1") == nil)
suite.check("a weapon only the off hand takes: none", With("item:1", "item:3") == nil)
suite.check("a weapon only the main hand takes: none", With("item:4", "item:2") == nil)
suite.check("next to nothing to gain: none", With("item:1", "item:5") == nil)
suite.check("one weapon: none", With("item:1", nil) == nil)
speeds = { 2.6, 1.8 }
suite.check("a faster one in the off hand stays there", With("item:1", "item:2") == nil)
speeds = { 2.6, nil }
suite.check("a speed the game won't say: none", With("item:1", "item:2") == nil)
speeds = { 2.6, 2.6 }

-- 2.
With("item:1", "item:2")
ns.GearWindow:Open("gear")
MyGear:Refresh()
local card = MyGear.cards.ready
suite.check("the card says it", card:IsShown() and card.heading:GetText() == "Swap Your Weapons"
    and card.line:GetText():find("Your harder hitter is in your off hand.", 1, true) == 1
    and card.line:GetText():find("+" .. gain .. "%", 1, true) ~= nil, card.line:GetText())
suite.check("with its button", card.button.label:GetText() == "Swap Them" and rawget(card.button, "dimmed") ~= true)
env.bags[0][1] = "item:6"
ns.Finder:MarkStale()
MyGear:Refresh()
suite.check("an upgrade in the bags comes first", card.heading:GetText() == "Ready Now", card.heading:GetText())
env.bags[0][1] = nil
ns.Finder:MarkStale()
MyGear:Refresh()
suite.check("then the swap again", card.heading:GetText() == "Swap Your Weapons", card.heading:GetText())

-- 3.
card.run()
suite.check("a click picks up the off hand's and puts it in the main hand", table.concat(picked, ",") == "17,16",
    table.concat(picked, ","))
picked = {}
cursor = "item"
card.run()
suite.check("nothing moves with something on the cursor", #picked == 0)
cursor, fighting = nil, true
Fire("PLAYER_REGEN_DISABLED")
card.run()
suite.check("nor in a fight, and the button is grey", #picked == 0 and rawget(card.button, "dimmed") == true)
fighting = false
Fire("PLAYER_REGEN_ENABLED")
suite.check("after it the button is back", rawget(card.button, "dimmed") ~= true)
env.worn[16], env.worn[17] = "item:2", "item:1"
ns.Finder:MarkStale()
MyGear:Refresh()
suite.check("once swapped the card is gone", not (card:IsShown() and card.heading:GetText() == "Swap Your Weapons"))

suite.done()
