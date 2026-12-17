-- The upgrade banner as one slim strip (the owner's pick, 2026-12-17): the
-- item's name and what it is worth, or the banner's title in gold; sized to
-- what it holds; the close gem inside its top right corner; and the item's
-- bag slot lit gold while the bags are open, in the game's bags or Butler's.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("toaststrip")

local ns = env.Load()
ns.charDB = ns.charDB or {}
_G.GetTime = function() return 100 end
env.InstallItems({ [901] = { loc = "INVTYPE_WEAPON", quality = 2 } }, {},
    { [0] = { [1] = "item:500", [3] = "item:901" } })

local Toast = ns.Toast
local good = { ns.Theme.Unpack("good") }
local gold = { ns.Theme.Unpack("accent") }
local function Same(color, want)
    return type(color) == "table" and math.abs(color[1] - want[1]) < 0.001
        and math.abs(color[2] - want[2]) < 0.001 and math.abs(color[3] - want[3]) < 0.001
end

-- An upgrade: its worth in green under its name.
Toast:Show({ title = "Upgrade in Your Bags", link = "item:901", gain = true, text = "+12% for you" })
local frame = Toast.frame
suite.check("one line of 40 units", frame:GetHeight() == 40, frame:GetHeight())
suite.check("its worth is the second line", Toast.text:GetText() == "+12% for you", Toast.text:GetText())
suite.check("in green", Same(Toast.text._color, good))
suite.check("no title line", Toast.item:GetText() ~= "Upgrade in Your Bags")
suite.check("the title waits on no hover", Toast.more == nil)
local gem = rawget(frame, "closeButton")
suite.check("the close gem sits inside the top right corner", gem and gem._point
    and gem._point[1] == "CENTER" and gem._point[3] == "TOPRIGHT"
    and gem._point[4] == -13 and gem._point[5] == -13)
local shortWidth = frame:GetWidth()

-- A longer name widens it: sized to what it holds.
Toast:Dismiss()
Toast:Show({ title = "Upgrade in Your Bags", line = "Steinspalterkolben des Waechters der Tiefe",
    gain = true, text = "+12% fuer dich" })
suite.check("a long name widens the strip", frame:GetWidth() > shortWidth, frame:GetWidth() .. " " .. shortWidth)

-- A quest, hunt or trainer banner: its own title in gold, its words on the
-- hover.
Toast:Dismiss()
Toast:Show({ title = "New Upgrade Quest", link = "item:901", text = "Switch to it on the quest panel." })
suite.check("another banner shows its title", Toast.text:GetText() == "New Upgrade Quest")
suite.check("in gold", Same(Toast.text._color, gold))
suite.check("its words go on the hover", Toast.more == "Switch to it on the quest panel.")

-- Two buttons: the first rightmost, beside the gem; the strip fits both.
Toast:Dismiss()
Toast:Show({ title = "Upgrade Once You Train Maces", link = "item:901", text = "+12% for you",
    actions = { { text = "Show the trainer" }, { text = "Ignore Maces" } } })
local first, second = Toast.actions[1], Toast.actions[2]
suite.check("both buttons show", first:IsShown() and second:IsShown())
suite.check("the first stands beside the gem", first._point[1] == "RIGHT" and first._point[4] == -28,
    first._point[4])
suite.check("the second left of it", second._point[4] == -28 - first:GetWidth() - 6, second._point[4])
suite.check("the strip holds the words and both buttons",
    frame:GetWidth() >= 44 + 14 + first:GetWidth() + 6 + second:GetWidth() + 28, frame:GetWidth())
Toast:Dismiss()

-- The bag slot light, in the game's bags.
local bagFrame = CreateFrame("Frame", "ContainerFrame1", UIParent)
_G.ContainerFrame1 = bagFrame
_G.NUM_CONTAINER_FRAMES = 1
local slots = {}
for slot = 1, 4 do
    local button = CreateFrame("Button", nil, bagFrame)
    button.GetBagID = function() return 0 end
    button.GetID = function() return slot end
    button:Show()
    slots[slot] = button
end
bagFrame.EnumerateValidItems = function() return ipairs(slots) end

Toast:Show({ title = "Upgrade in Your Bags", link = "item:901", gain = true, text = "+12% for you" })
suite.check("bags shut: no light", Toast.light == nil or not Toast.light:IsShown())
bagFrame:Show()
Toast:Step(0.3)
suite.check("bags open: the item's slot is lit", Toast.light and Toast.light:IsShown()
    and Toast.litOn == slots[3])
bagFrame:Hide()
Toast:Step(0.3)
suite.check("bags shut again: the light goes", not Toast.light:IsShown())

-- Butler's Bags window, when it shows the slot, comes first.
local butlerButton = CreateFrame("Button", nil, UIParent)
butlerButton:Show()
_G.BlackthornesButler = { BagWindow = { ButtonFor = function(_, bag, slot)
    if bag == 0 and slot == 3 then return butlerButton end
end } }
bagFrame:Show()
Toast:Step(0.3)
suite.check("Butler's Bags slot is lit", Toast.litOn == butlerButton)
-- A broken Butler call leaves the game's bags.
_G.BlackthornesButler = { BagWindow = { ButtonFor = function() error("gone") end } }
Toast:Step(0.3)
suite.check("a broken call falls back to the game's bags", Toast.litOn == slots[3])
_G.BlackthornesButler = nil

-- Moved in the bags: it follows.
env.bags[0][3] = nil
env.bags[0][4] = "item:901"
Toast:Step(0.3)
suite.check("a moved item is followed", Toast.litOn == slots[4])

-- Closed: the light goes with it.
Toast:Dismiss()
suite.check("closing puts the light out", not Toast.light:IsShown())

-- A banner with no item in the bags lights nothing.
Toast:Show({ title = "Hunt Done", link = "item:777", text = "You're wearing it now." })
Toast:Step(0.3)
suite.check("an item not carried lights nothing", not Toast.light:IsShown())
Toast:Dismiss()
bagFrame:Hide()

suite.done()
