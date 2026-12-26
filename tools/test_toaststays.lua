-- "Banner Stays:" (2026-12-26): how long the upgrade banner waits. The usual
-- 6 seconds stay the default; Until You Act keeps a banner with something to
-- do on it up until the player does it, lets news through, and never leaves
-- one up for a piece that was worn, sold or beaten.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("toaststays")

local function Gear(loc, agility)
    return { loc = loc, class = 4, subclass = 2, bind = 0, stats = { ITEM_MOD_AGILITY_SHORT = agility } }
end
local ns = env.Load()
_G.GetTime = function() return 100 end
_G.UnitClass = function() return "HUNTER", "HUNTER" end
local fighting = false
_G.InCombatLockdown = function() return fighting end

local ITEMS = {
    ["item:1"] = Gear("INVTYPE_CHEST", 10), ["item:2"] = Gear("INVTYPE_LEGS", 10),
    ["item:11"] = Gear("INVTYPE_CHEST", 20), ["item:12"] = Gear("INVTYPE_LEGS", 20),
    ["item:13"] = Gear("INVTYPE_LEGS", 30),
}
env.InstallItems(ITEMS, { [5] = "item:1", [7] = "item:2" }, { [0] = {} })
_G.C_Item = _G.C_Item or {}
_G.C_Item.EquipItemByName = function() end

local Toast = ns.Toast
local function Fire(event, ...) ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, event, ...) end
Toast:OnEnable()

local CHEST = { title = "Upgrade in Your Bags", link = "item:11", wear = true, gain = true, text = "+1% for you" }
local LEGS = { title = "Upgrade in Your Bags", link = "item:12", wear = true, gain = true, text = "+2% for you" }
local NEWS = { title = "New Upgrade Quest", link = "item:13", text = "x" }

local function Copy(banner)
    local out = {}
    for key, value in pairs(banner) do out[key] = value end
    return out
end
local function Reset(stays)
    Toast.queue = {}
    if Toast.frame then Toast:Dismiss() end
    fighting = false
    ns.db.upgradeToastStays = stays
    env.worn[5], env.worn[7] = "item:1", "item:2"
    env.bags[0] = { [1] = "item:500", [2] = "item:11", [3] = "item:12" }
end
local function Show(banner) return Toast:Show(Copy(banner)) end
-- Seconds go by a frame at a time. The frames must be shorter than the bag
-- light's quarter second: some of the work waits for it.
local FRAME = 1 / 20
local function Wait(seconds)
    for _ = 1, seconds / FRAME do
        Toast:Step(FRAME)
        ns.Motion:Step(FRAME)
    end
end
local function Up(link) return Toast.frame:IsShown() and not Toast.fading and Toast.link == link end

suite.check("6 seconds to start with", ns.DEFAULTS == nil or Toast.Stays() == 6, Toast.Stays())
Reset(6)
Show(CHEST)
Wait(5)
suite.check("up for 5 seconds", Up("item:11"))
Wait(2)
suite.check("gone after 6", not Up("item:11"))

Reset(30)
Show(CHEST)
Wait(28)
suite.check("30 Seconds: still up at 28", Up("item:11"))
Wait(3)
suite.check("and gone after 30", not Up("item:11"))

Reset("junk")
suite.check("a value that is no choice reads as 6", Toast.Stays() == 6)

-- Until You Act.
Reset(0)
Show(CHEST)
Wait(600)
suite.check("Until You Act: still up after ten minutes", Up("item:11"))
suite.check("with its Put It On", Toast.wear:IsShown())
Toast:Dismiss()
suite.check("the close gem ends it", not Toast.frame:IsShown())

-- Nothing to do on it: the usual time.
Reset(0)
Show(NEWS)
Wait(7)
suite.check("news with nothing to do on it still fades", not Up("item:13"))
Reset(0)
Toast:Show({ title = "Door", line = "Put on your gear.", always = true, actions = { { text = "Put It On" } } })
Wait(7)
suite.check("a card with its own switch keeps the usual time", not Up(nil))

-- News is not held up behind it, and it comes back after.
Reset(0)
Show(CHEST)
Wait(20)
Show(NEWS)
Wait(1)
suite.check("news shows over a banner kept up", Up("item:13"), Toast.link)
Wait(7)
suite.check("which comes back after it", Up("item:11"), Toast.link)
Wait(60)
suite.check("and stays", Up("item:11"))

-- Two upgrades at once: both seen, neither forgotten, no going back and forth.
Reset(0)
Show(CHEST)
Show(LEGS)
Wait(5)
suite.check("the first has its usual time", Up("item:11"))
Wait(3)
suite.check("then the second shows", Up("item:12"), Toast.link)
Wait(60)
suite.check("and stays, no swapping back", Up("item:12"), Toast.link)
Toast:Dismiss()
suite.check("closed, the first is back", Up("item:11"), Toast.link)
Toast:Dismiss()
suite.check("closed too, none is left", not Toast.frame:IsShown())

-- The mouse on it: it does not change under a click.
Reset(0)
Show(CHEST)
Wait(20)
Toast.hovered = true
Show(LEGS)
Wait(5)
suite.check("no change under the mouse", Up("item:11"))
Toast.hovered = false
-- On a button of the strip, the strip itself hears the mouse leave.
Reset(0)
Show(CHEST)
Wait(20)
Toast.frame.IsMouseOver = function() return true end
Show(LEGS)
Wait(5)
suite.check("nor with the mouse on its button", Up("item:11"))
Toast.frame.IsMouseOver = function() return false end
Wait(1)
suite.check("the mouse gone, the new one shows", Up("item:12"))

-- In a dungeon the game may hide what a slot holds: not a piece gone.
Reset(0)
Show(CHEST)
Wait(3)
local readLink = _G.C_Container.GetContainerItemLink
local reads = 0
_G.C_Container.GetContainerItemLink = function() reads = reads + 1 error("secret") end
Wait(20)
suite.check("bags that can't be read leave it up", Up("item:11"))
reads = 0
Fire("PLAYER_EQUIPMENT_CHANGED", 5)
Wait(10)
suite.check("and are not read every frame", reads > 0 and reads < 200, reads)
_G.C_Container.GetContainerItemLink = readLink

-- 30 Seconds: nothing new waits longer than today, and it gets its time.
Reset(30)
Show(CHEST)
Show(NEWS)
Wait(7)
suite.check("30 Seconds: a new one shows after 6", Up("item:13"), Toast.link)
Toast:Dismiss()
suite.check("then the first is back", Up("item:11"), Toast.link)
Wait(20)
suite.check("for the rest of its time", Up("item:11"))
Wait(6)
suite.check("30 seconds in all", not Up("item:11"))

-- Worn by hand, sold, or beaten meanwhile: it goes.
Reset(0)
Show(CHEST)
Wait(20)
env.bags[0][2] = nil
Wait(1)
suite.check("its piece sold: gone", not Toast.frame:IsShown())
Reset(0)
Show(LEGS)
Wait(20)
env.worn[7] = "item:13"
Fire("PLAYER_EQUIPMENT_CHANGED", 7)
Wait(1)
suite.check("a better piece worn: gone", not Toast.frame:IsShown())

-- Its worth follows the gear worn.
Reset(0)
Show(LEGS)
Wait(20)
Fire("PLAYER_EQUIPMENT_CHANGED", 5)
Wait(1)
suite.check("still an upgrade: its worth is read again", Up("item:12") and Toast.text:GetText() ~= "+2% for you",
    Toast.text:GetText())

-- Looted in a fight: no Put It On yet, and it waits for one.
Reset(0)
fighting = true
Show(CHEST)
Wait(30)
suite.check("in a fight it stays, with no Put It On", Up("item:11") and not Toast.wear:IsShown())
fighting = false
Fire("PLAYER_REGEN_ENABLED")
Wait(1)
suite.check("after the fight it has its Put It On", Up("item:11") and Toast.wear:IsShown())
Reset(0)
fighting = true
Show(CHEST)
Wait(3)
fighting = false
Fire("PLAYER_REGEN_ENABLED")
Wait(30)
suite.check("a fight over within the usual time too", Up("item:11") and Toast.wear:IsShown())

-- News of the same piece takes its place.
Reset(0)
Toast:Show({ title = "Upgrade Once You Train Maces", link = "item:11", text = "x", actions = { { text = "Ignore" } } })
Wait(20)
Show(CHEST)
Wait(1)
suite.check("news of the same piece takes its place", Up("item:11") and Toast.wear:IsShown())
Toast:Dismiss()
suite.check("and the old one does not come back", not Toast.frame:IsShown())

-- The same piece after a level: its link has the new level in it.
local before = "|cff1eff00|Hitem:11::::::::10:253::::::|h[Chest]|h|r"
local after = "|cff1eff00|Hitem:11::::::::11:253::::::|h[Chest]|h|r"
Reset(0)
Toast:Show({ title = "Upgrade Once You Train Maces", link = before, text = "x", actions = { { text = "Ignore" } } })
Wait(20)
Toast:Show({ title = "Ready to Wear", link = after, wear = true, gain = true, text = "x" })
Wait(1)
suite.check("a level later, news of it takes its place", Up(after), Toast.link)
Toast:Dismiss()
suite.check("and the old one stays away", not Toast.frame:IsShown())

-- One that comes back: its worth is read again at once, and it goes at once
-- when the piece just put on beats it, though the game wears it a moment
-- after the click, and though the mouse is still there.
Reset(0)
Show(CHEST)
Show(LEGS)
Wait(20)
Toast:Dismiss()
Wait(1)
suite.check("back, its worth is read again", Up("item:11") and Toast.text:GetText() ~= "+1% for you",
    Toast.text:GetText())
Reset(0)
Show(LEGS)
Show(CHEST)
Wait(20)
Toast.frame.IsMouseOver = function() return true end
Toast:Dismiss()
env.worn[7] = "item:13"
Fire("PLAYER_EQUIPMENT_CHANGED", 7)
Wait(1)
Toast.frame.IsMouseOver = nil
suite.check("back, but beaten by what was just put on: gone", not Toast.frame:IsShown(), Toast.link)

-- Two rolls of one item: the upgrade sold, the other one left.
local tiger = "|cff1eff00|Hitem:11::::::-68:7:10:253::::::|h[Chest]|h|r"
local whale = "|cff1eff00|Hitem:11::::::-20:9:10:253::::::|h[Chest]|h|r"
for _, link in ipairs({ tiger, whale }) do
    env.items[link], env.items[link:match("item:[^|]*")] = Gear("INVTYPE_CHEST", 20), Gear("INVTYPE_CHEST", 20)
end
Reset(0)
env.bags[0][2], env.bags[0][4] = tiger, whale
Toast:Show({ title = "Upgrade in Your Bags", link = tiger, wear = true, gain = true, text = "x" })
Wait(20)
suite.check("the piece carried: up", Up(tiger))
env.bags[0][2] = nil
Wait(1)
suite.check("only another roll of it left: gone", not Toast.frame:IsShown())

-- A tracked hunt keeps the link it was tracked by: any roll of it is it.
Reset(0)
env.bags[0][2] = tiger
Show(NEWS)
Toast:Show({ title = "Tracked Upgrade in Your Bags", link = "item:11", wear = true, text = "x" })
Toast:Dismiss()
suite.check("a tracked piece looted with another roll shows", Up("item:11"))
suite.check("and its bag slot is found", (Toast:SlotOf()) == 0)
Wait(20)
suite.check("and it stays", Up("item:11"))

-- A talent change asks again.
Reset(0)
Show(LEGS)
Wait(20)
local judge = ns.Compare.JudgeCarried
ns.Compare.JudgeCarried = function() return { verdict = "worse" } end
Fire("TRAIT_CONFIG_UPDATED")
Wait(1)
ns.Compare.JudgeCarried = judge
suite.check("no upgrade under the new talents: gone", not Toast.frame:IsShown())

-- The setting changed back, and the banner switched off, while one is up.
Reset(0)
Show(CHEST)
Wait(20)
ns.db.upgradeToastStays = 6
Wait(2)
suite.check("back to 6 Seconds: it fades", not Up("item:11"))
Reset(0)
Show(CHEST)
Show(LEGS)
Wait(10)
ns.db.upgradeToast = false
Toast:SwitchChanged()
suite.check("Upgrade Banner off: none up, none waiting", not Toast.frame:IsShown() and #Toast.queue == 0)
ns.db.upgradeToast = true

-- The Settings row.
local _, rows = env.SettingsRows(ns, "equipment", "general")
local row
for _, page in ipairs(ns.OneSettings.hub.entries["equipment"].pages) do
    local _, list = env.SettingsRows(ns, "equipment", page.key)
    for index, entry in ipairs(list) do
        if entry.label == "Banner Stays:" then
            row = entry.frame
            suite.check("right under Upgrade Banner:", list[index - 1].label == "Upgrade Banner:")
        end
    end
end
suite.check("Settings has the row", row ~= nil)
if row then
    row.control.choose(0)
    suite.check("Until You Act is kept as 0", ns.db.upgradeToastStays == 0)
    row.control.choose(6)
end

suite.done()
