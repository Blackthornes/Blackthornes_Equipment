-- Mental Dexterity: Forever's Enhancement talent gives attack power equal to
-- 33/67/100% of the shaman's Intellect (three ranks). A shaman with points
-- in it gets more from Intellect on gear; one without gets the plain weights.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("mentaldexterity")

local ARMOR, MAIL = 4, 3
local ITEMS = {
    -- 20 Intellect, nothing else.
    ["item:1"] = { loc = "INVTYPE_CHEST", class = ARMOR, subclass = MAIL,
        stats = { ITEM_MOD_INTELLECT_SHORT = 20 } },
}

local DEXTERITY, OTHER = 6101, 6102   -- two Enhancement nodes
local SPELLS = {
    [78001] = { name = "Mental Dexterity", text = "Increases your Attack Power by 33% of your Intellect." },
    [78002] = { name = "Thundering Strikes", text = "Improves your chance to get a critical strike by 1%." },
    -- The same talent on a German client: found by its text.
    [78003] = { name = "Geistige Geschicklichkeit", text = "Erhöht Eure Angriffskraft um 33% Eurer Intelligenz." },
}

--- A shaman with `ranks` in Mental Dexterity (whose spell is `spell`), and 5 in Thundering Strikes.
local function LoadShaman(ranks, spell, opts)
    opts = opts or {}
    local ns = env.Load()
    _G.UnitClass = function() return opts.class or "SHAMAN", opts.class or "SHAMAN" end
    env.InstallItems(ITEMS, {}, {}, 60)
    _G.GetNumTalentTabs, _G.GetTalentTabInfo = nil, nil
    _G.UnitRace = function() return "Orc", "Orc", 2 end
    local layout = {
        [DEXTERITY] = { posX = DEXTERITY, posY = 0, ranksPurchased = ranks, activeEntry = { entryID = 1 } },
        [OTHER] = { posX = OTHER, posY = 0, ranksPurchased = 5, activeEntry = { entryID = 2 } },
    }
    local spellOf = { [1] = spell or 78001, [2] = 78002 }
    _G.C_ClassTalents = { GetActiveConfigID = function() return 9601569 end }
    _G.C_Traits = {
        GetConfigInfo = function() return { type = 4, name = "Shaman", treeIDs = { 1092 } } end,
        GetTreeNodes = function() return { OTHER, DEXTERITY } end,
        GetNodeInfo = function(_, nodeID)
            if opts.raise then error("secret value") end
            return layout[nodeID]
        end,
        GetEntryInfo = function(_, entryID) return { definitionID = entryID + 10 } end,
        GetDefinitionInfo = function(definitionID) return { spellID = spellOf[definitionID - 10] } end,
    }
    _G.C_Spell = {
        GetSpellName = function(id) return SPELLS[id] and SPELLS[id].name end,
        GetSpellDescription = function(id) return SPELLS[id] and SPELLS[id].text end,
    }
    if opts.german then
        _G.ITEM_MOD_INTELLECT_SHORT, _G.ITEM_MOD_ATTACK_POWER_SHORT = "Intelligenz", "Angriffskraft"
    else
        _G.ITEM_MOD_INTELLECT_SHORT, _G.ITEM_MOD_ATTACK_POWER_SHORT = "Intellect", "Attack Power"
    end
    ns.charDB.spec = "enhancement"
    return ns
end

local function Near(a, b) return math.abs((a or 0) - (b or 0)) < 1e-6 end

-- The built-in Enhancement weights: small caster stats, a little less Stamina.
local ns = LoadShaman(0)
local plain = ns.Weights:Get("SHAMAN", "enhancement")
suite.check("Enhancement weighs a little spell power, spirit and mp5",
    (plain.spellPower or 0) > 0 and (plain.spirit or 0) > 0 and (plain.mp5 or 0) > 0)
suite.check("and Stamina a little below 0.5", plain.stamina < 0.5 and plain.stamina > 0.3, plain.stamina)

-- No points: the plain weights, the same table.
suite.check("the spec is Enhancement", ns.Weights:CurrentSpec() == "enhancement", ns.Weights:CurrentSpec())
suite.check("no points in Mental Dexterity leaves the weights alone", ns.Weights:ForPlayer() == plain)
suite.check("Enhancement weighs attack power", (plain.attackPower or 0) > 0)

-- Three ranks: each Intellect also brings one attack power.
ns = LoadShaman(3)
plain = ns.Weights:Get("SHAMAN", "enhancement")
local power = plain.attackPower
local weights = ns.Weights:ForPlayer()
suite.check("three ranks make Intellect worth one attack power more",
    Near(weights.intellect, plain.intellect + power), weights.intellect)
suite.check("the built-in weights are left alone", plain.intellect ~= weights.intellect)
suite.check("other stats are unchanged", weights.strength == plain.strength)
suite.check("and the same table comes back each time", ns.Weights:ForPlayer() == weights)
local score = ns.Compare:ScoreOf("item:1", weights)
suite.check("20 Intellect scores as 20 Intellect and 20 attack power",
    Near(score, 20 * plain.intellect + 20 * power), score)

-- One and two ranks: 33% and 67%, not a straight line.
ns = LoadShaman(1)
suite.check("one rank counts 33% of Intellect",
    Near(ns.Weights:ForPlayer().intellect, plain.intellect + 0.33 * power))
ns = LoadShaman(2)
suite.check("two ranks count 67% of Intellect",
    Near(ns.Weights:ForPlayer().intellect, plain.intellect + 0.67 * power))

-- A German client: the talent is found by its text.
ns = LoadShaman(2, 78003, { german = true })
suite.check("another language finds it by its text",
    Near(ns.Weights:ForPlayer().intellect, plain.intellect + 0.67 * power))

-- A player's own Intellect weight still has the talent laid on it.
ns = LoadShaman(3)
ns.db.customWeights = { SHAMAN = { enhancement = { intellect = 0.5 } } }
ns.Weights:Changed()
suite.check("a player's own weight wins, with the talent on top",
    Near(ns.Weights:ForPlayer().intellect, 0.5 + power), ns.Weights:ForPlayer().intellect)

-- Talents that can't be read change nothing and raise nothing.
ns = LoadShaman(3, nil, { raise = true })
local ok, result = pcall(function() return ns.Weights:ForPlayer() end)
suite.check("a talent tree that raises leaves the weights alone",
    ok and result == ns.Weights:Get("SHAMAN", "enhancement"))

-- Only shamans; a hunter's talent is still Careful Aim.
ns = LoadShaman(3, nil, { class = "MAGE" })
suite.check("a mage is never given Mental Dexterity",
    ns.Weights:ForPlayer() == ns.Weights:Get("MAGE", ns.Weights:CurrentSpec()))
suite.check("hunters keep Careful Aim", ns.Weights.IntellectTalent("HUNTER") == ns.Weights.CAREFUL_AIM)

_G.C_ClassTalents, _G.C_Traits, _G.C_Spell = nil, nil, nil
suite.done()
