-- The Off Spec's two-hander is on, and the Main Spec wears a one-hander
-- with an off-hand piece (bug pass, 2026-12-01). The Main Spec is judged
-- against its own pieces in the bags, but the off-hand piece was left out,
-- so any staff in the bags showed as a big Main Spec upgrade.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("standinoffhand")

local ARMOR, WEAPON = 4, 2

local ITEMS = {
    -- The Main Spec's (Fire): a sword and an orb, both with crit.
    ["item:1"] = { loc = "INVTYPE_WEAPONMAINHAND", class = WEAPON, subclass = 7,
        stats = { ITEM_MOD_CRIT_SPELL_RATING_SHORT = 60 }, bind = 1 },
    ["item:2"] = { loc = "INVTYPE_HOLDABLE", class = ARMOR, subclass = 0,
        stats = { ITEM_MOD_CRIT_SPELL_RATING_SHORT = 80 }, bind = 1 },
    -- The Off Spec's (Arcane): a staff with Intellect.
    ["item:3"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = 10,
        stats = { ITEM_MOD_INTELLECT_SHORT = 120 }, bind = 1 },
    -- Lands later: a staff a little worse than the Off Spec's.
    ["item:4"] = { loc = "INVTYPE_2HWEAPON", class = WEAPON, subclass = 10,
        stats = { ITEM_MOD_INTELLECT_SHORT = 110 }, bind = 1 },
}

local ns = env.Load()
_G.UnitClass = function() return "Mage", "MAGE", 8 end
_G.UnitFactionGroup = function() return "Alliance", "Alliance" end
_G.UnitRace = function() return "Human", "Human", 1 end
env.InstallItems(ITEMS, { [16] = "item:1", [17] = "item:2" },
    { [0] = { [1] = "item:3", [2] = false, [3] = false, [4] = false, [5] = false } }, 60)

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end
_G.InCombatLockdown = function() return false end
_G.C_Timer = nil

local function Free()
    for slot = 1, 5 do if not env.bags[0][slot] then return slot end end
end
_G.C_Item.EquipItemByName = function(link, slot)
    for at, held in pairs(env.bags[0]) do
        if held == link then
            local loc = ITEMS[link].loc
            slot = tonumber(slot) or (loc == "INVTYPE_HOLDABLE" and 17 or 16)
            env.bags[0][at] = env.worn[slot] or false
            env.worn[slot] = link
            if loc == "INVTYPE_2HWEAPON" and env.worn[17] then
                env.bags[0][Free()] = env.worn[17]
                env.worn[17] = nil
            end
            return
        end
    end
end

local SwitchGear, OffSpec, Compare = ns.SwitchGear, ns.OffSpec, ns.Compare
ns.charDB.spec = "fire"
OffSpec:Set("arcane")

local weights = ns.Weights:Get("MAGE", "fire")
local pair = Compare:ScoreOf("item:1", weights) + Compare:ScoreOf("item:2", weights)
suite.check("the test's gear is set up: Fire likes the sword and orb better than either staff",
    pair > Compare:ScoreOf("item:3", weights), tostring(pair))

local state = SwitchGear:State()
suite.check("the Main Spec's gear is on, the staff is the way to the Off Spec",
    state and state.on == "main" and state.go == "off", state and state.on)
SwitchGear:Go("off")
OffSpec:Forget()
suite.check("the Off Spec's staff is on", env.worn[16] == "item:3" and env.worn[17] == nil, tostring(env.worn[16]))
state = SwitchGear:State()
suite.check("Switch Gear says so", state and state.on == "off", state and state.on)

-- Another staff lands.
env.bags[0][Free()] = "item:4"
OffSpec:Forget()
local stand = OffSpec:MainStandIns()
suite.check("the Main Spec's sword and orb both stand in",
    stand and stand[16] == "item:1" and stand[17] == "item:2", stand and tostring(stand[17]))
local judged = Compare:JudgeCarried("item:4")
suite.check("the staff is weighed against the sword and the orb together",
    judged and math.abs((judged.against or 0) - pair) < 0.001, judged and tostring(judged.against))
suite.check("so it is no Main Spec upgrade", judged and not Compare.WearableUpgrade(judged),
    judged and (tostring(judged.verdict) .. " " .. tostring(judged.percent)))

suite.done()
