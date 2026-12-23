-- Several characters an item helps: Butler's "Mail Upgrades Within:"
-- (2026-12-23) says which of them it goes to, and Equipment names the same
-- one everywhere (Alts:BestFor), so the tooltip and Butler never disagree.
--
-- What must hold:
--   1. Without Butler, or with an older one: the one it helps most, as before.
--   2. Butler is handed every one of them, best first, each with its gain,
--      needed level and level now, and is asked once.
--   3. Its answer is the one named, on the tooltip and to Butler too.
--   4. An answer that is nil, wrong or raises changes nothing.
--   5. Each alt is judged once an item.
--   6. With one alt there is nothing to ask.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("altpick")

local function Leather(n, minLevel)
    return { loc = "INVTYPE_CHEST", class = 4, subclass = 2, stats = { ITEM_MOD_AGILITY_SHORT = n }, minLevel = minLevel }
end
local ns = env.Load()
_G.UnitClass = function() return "ROGUE", "ROGUE" end
_G.UnitGUID = function() return "Player-1" end
_G.GetRealmName = function() return "Here" end
_G.UnitFactionGroup = function() return "Horde", "Horde" end
env.InstallItems({ ["item:1"] = Leather(40), ["item:2"] = Leather(2), ["item:7"] = Leather(8, 30) },
    { [5] = "item:1" }, { [0] = { [7] = "item:7" } })
_G.C_Container.GetContainerItemInfo = function() return { quality = 2, isBound = false, stackCount = 1 } end
ns.Alts:Record()
local notes = ns.db.characterGear
-- Level 5 with an empty chest slot, and level 24 who gains 300 percent.
notes["Player-5"] = { class = "ROGUE", level = 5, realm = "Here", faction = "Horde", name = "Ann", worn = { [1] = "item:2" } }
notes["Player-24"] = { class = "ROGUE", level = 24, realm = "Here", faction = "Horde", name = "Bea", worn = { [5] = "item:2" } }

local Alts = ns.Alts
local judged = 0
local judge = Alts.Judge
Alts.Judge = function(...) judged = judged + 1; return judge(...) end

-- 1.
local alt = Alts:BestFor("item:7", 0, 7)
suite.check("without Butler, the one it helps most", alt and alt.key == "Player-5")
suite.check("with the level it needs and the level it is", alt.level == 30 and alt.have == 5)
_G.BlackthornesButler = { Verdicts = {} }
suite.check("the same with an older Butler", Alts:BestFor("item:7", 0, 7).key == "Player-5")

-- 2, 3 and 5.
local asked, seen, seenID, answer = 0, nil, nil, "Player-24"
_G.BlackthornesButler = { Verdicts = { PickAlt = function(_, list, itemID)
    asked, seen, seenID = asked + 1, list, itemID
    return answer
end } }
judged = 0
alt = Alts:BestFor("item:7", 0, 7)
suite.check("Butler's pick is the one named", alt and alt.key == "Player-24" and alt.gain == 300 and alt.have == 24,
    alt and alt.key)
suite.check("asked once, by item ID", asked == 1 and seenID == 7)
suite.check("handed both, the best first", #seen == 2 and seen[1].key == "Player-5" and seen[1].gain == nil
    and seen[2].key == "Player-24" and seen[2].level == 30)
suite.check("each alt judged once", judged == 2, judged)
local advice = ns.Butler:Advise("item:7", 0, 7)
suite.check("Butler is told the same one, and its level", advice.alt.key == "Player-24" and advice.alt.gain == 300
    and advice.alt.level == 30 and advice.alt.have == 24)
local line = ns.Tooltip:AltLine("item:7", ns.Compare:Judge("item:7"), 0, 7)
suite.check("the tooltip names that one too", type(line) == "string" and line:find("Bea", 1, true) ~= nil, line)

-- 4.
for name, bad in pairs({ ["no answer"] = false, ["a key nobody has"] = "Player-99", ["a number"] = 3 }) do
    answer = bad or nil
    suite.check(name .. " changes nothing", Alts:BestFor("item:7", 0, 7).key == "Player-5")
end
_G.BlackthornesButler.Verdicts.PickAlt = function() error("renamed inside") end
suite.check("nor does one that raises", Alts:BestFor("item:7", 0, 7).key == "Player-5")

-- 6.
_G.BlackthornesButler.Verdicts.PickAlt = function() asked = asked + 1 end
asked = 0
notes["Player-24"] = nil
suite.check("one alt: named without asking", Alts:BestFor("item:7", 0, 7).key == "Player-5" and asked == 0)

_G.BlackthornesButler = nil
suite.done()
