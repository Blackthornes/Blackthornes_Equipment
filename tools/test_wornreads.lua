-- Every read of Items:Equipped is one somebody chose (bug pass, 2026-12-14).
--
-- While the Off Spec's gear is on, Items:Equipped answers with the Main
-- Spec's own pieces standing in (OffSpec:MainStandIns), and while the Off
-- Spec is judged, with its outfit (Items.wornAs). That is right for judging
-- a spec against its own gear, and wrong for "what is really on", which is
-- Items:WornNow. Code that wanted the second but read the first broke four
-- times: set bonuses (2026-12-12), the Off Spec's own two-hander (2026-12-01),
-- a tracked hunt that never finished, and the Main Spec's set getting the
-- sell coin (both 2026-12-14).
--
-- This guard lists every function that reads Items:Equipped, with why. A
-- new reader fails it until it is added here: pick Items:WornNow for what
-- is really worn, or say why the spec's own gear is meant.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("wornreads")

local SPEC_VIEW = "judges a spec against its own gear"
local REVIEWED = {
    ["Data/Items.lua|Items:WornSignature"] = { 1, "what the Main Spec counts as worn changed" },
    ["Logic/Alts.lua|Alts:Record"] = { 1, "the Main Spec's gear, kept for the alt list" },
    ["Logic/BackupWeapons.lua|Worn"] = { 2, SPEC_VIEW },
    ["Logic/BackupWeapons.lua|Backup:Unsure"] = { 1, SPEC_VIEW },
    ["Logic/BackupWeapons.lua|Backup:PairFor"] = { 2, SPEC_VIEW },
    ["Logic/Compare.lua|DualWielding"] = { 1, SPEC_VIEW },
    ["Logic/Compare.lua|Compare:Against"] = { 5, SPEC_VIEW },
    ["Logic/Compare.lua|ReplacedSlots"] = { 1, SPEC_VIEW },
    ["Logic/Compare.lua|Compare.WornLinks"] = { 1, SPEC_VIEW },
    ["Logic/Compare.lua|SharedLinks"] = { 1, SPEC_VIEW },
    ["Logic/Compare.lua|Compare:Judge"] = { 1, SPEC_VIEW },
    ["Logic/Compare.lua|Compare:JudgeCarriedNow"] = { 1, SPEC_VIEW },
    ["Logic/Compare.lua|Compare:JudgeHands"] = { 1, SPEC_VIEW },
    ["Logic/Compare.lua|Compare:BestInBags"] = { 1, SPEC_VIEW },
    ["Logic/Compare.lua|Compare:WornIDs"] = { 1, "an upgrade over itself, for the spec judged" },
    ["Logic/Compare.lua|Compare:IsWornID"] = { 1, "an upgrade over itself, for the spec judged" },
    ["Logic/Enchants.lua|PlanKey"] = { 1, "enchants planned for the Main Spec's gear" },
    ["Logic/Enchants.lua|Enchants:ForSlot"] = { 1, "enchants planned for the Main Spec's gear" },
    ["Logic/Finder.lua|WornStatsRead"] = { 1, SPEC_VIEW },
    ["Logic/Finder.lua|WornKey"] = { 1, SPEC_VIEW },
    ["Logic/Finder.lua|Finder:LookAtWorn"] = { 1, SPEC_VIEW },
    ["Logic/Finder.lua|Entry"] = { 2, SPEC_VIEW },
    ["Logic/Finder.lua|Finder:PairAgainst"] = { 1, SPEC_VIEW },
    ["Logic/Finder.lua|Finder:Build"] = { 1, SPEC_VIEW },
    ["Logic/ItemSets.lua|ItemSets:Worn"] = { 1, "one list per stand-in table (2026-12-12)" },
    ["Logic/ItemSets.lua|ItemSets:Change"] = { 1, SPEC_VIEW },
    ["Logic/OffSpec.lua|MakeOutfit"] = { 1, "the outfit's own slots, inside OffSpec:Run" },
    ["Logic/OffSpec.lua|Sort"] = { 1, "the outfit's own slots, inside OffSpec:Run" },
    ["Logic/UpgradeQuest.lua|UpgradeQuest.Worn"] = { 1, SPEC_VIEW },
    ["Logic/Weights.lua|Weights.WornArmorRank"] = { 1, SPEC_VIEW },
    ["Probe/Probe.lua|Probe:Run"] = { 1, "/beq probe reads the enchants the Main Spec is judged with" },
    ["UI/FindUpgrades.lua|Find:PaintSheet"] = { 1, "the piece a pick is weighed against" },
    ["UI/MyGear.lua|MyGear:Read"] = { 1, "WornNow when the Off Spec's gear is shown" },
    ["UI/UpgradeChat.lua|UpgradeChat:Worn"] = { 1, "pieces the Main Spec counts as worn are not new loot" },
    ["UI/UpgradeQuestTab.lua|Tab.OverText"] = { 1, "the piece a quest's reward is weighed against" },
}

-- Places that need what is really on, and must never read the stand-ins.
local NEVER = {
    ["Logic/Tracking.lua|Tracking:Holding"] = "a hunt is done when the piece is really worn",
    ["UI/BagIcons.lua|BagIcons:Sells"] = "a piece judged worn that is not on is kept",
}

local CALL = { "Items:Equipped%(", "self:Equipped%(", "Items%.Equipped%(" }
local FUNCTION = {
    "^%s*local%s+function%s+([%w_%.:]+)%s*%(",
    "^%s*function%s+([%w_%.:]+)%s*%(",
    "^%s*local%s+([%w_%.:]+)%s*=%s*function%s*%(",
    "^%s*([%w_%.:]+)%s*=%s*function%s*%(",
}

-- Every file the game loads, as the TOC lists them.
local function Files()
    return env.TocFiles()
end

local found = {}
for _, path in ipairs(Files()) do
    local file = io.open(lfs_cwd .. "/" .. path, "r")
    local current = "(top)"
    for line in file:lines() do
        for _, pattern in ipairs(FUNCTION) do
            local name = line:match(pattern)
            if name then current = name break end
        end
        local code = line:gsub("%-%-.*$", "")
        if not code:find("function Items:Equipped", 1, true) then
            for _, pattern in ipairs(CALL) do
                for _ in code:gmatch(pattern) do
                    local key = path .. "|" .. current
                    found[key] = (found[key] or 0) + 1
                end
            end
        end
    end
    file:close()
end

local new = {}
for key, count in pairs(found) do
    local reviewed = REVIEWED[key]
    if NEVER[key] then
        suite.check("never reads the stand-ins: " .. key .. " (" .. NEVER[key] .. ")", false)
    elseif not reviewed or count > reviewed[1] then
        new[#new + 1] = ("%s (%d)"):format(key, count)
    end
end
table.sort(new)
suite.check("every Items:Equipped read is reviewed (WornNow for what is really on)", #new == 0,
    table.concat(new, ", "))
local gone = {}
for key in pairs(REVIEWED) do
    if not found[key] then gone[#gone + 1] = key end
end
table.sort(gone)
suite.check("the list names no reader that is gone", #gone == 0, table.concat(gone, ", "))
suite.check("the scan reads the code", found["Logic/Compare.lua|Compare:Against"] ~= nil)

suite.done()
