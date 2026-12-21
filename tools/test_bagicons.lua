-- The upgrade arrow on items in the bags, for both ways a client can draw
-- its bag windows.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("bagicons")

local ITEMS = {
    ["item:1"] = { loc = "INVTYPE_CHEST", class = 4, subclass = 2, stats = { ITEM_MOD_AGILITY_SHORT = 10 } },
    ["item:2"] = { loc = "INVTYPE_CHEST", class = 4, subclass = 2, stats = { ITEM_MOD_AGILITY_SHORT = 15 } },
    ["item:3"] = { loc = "INVTYPE_CHEST", class = 4, subclass = 2, stats = { ITEM_MOD_AGILITY_SHORT = 5 } },
}

--- An item button whose textures the test can look at.
local function Button(bag, slot)
    local button = env.Stub({ _textures = {} })
    button.GetID = function() return slot end
    if bag then button.GetBagID = function() return bag end end
    button.CreateTexture = function(self)
        local texture = env.Stub()
        texture.SetAtlas = function(t, name) t._atlas = name end
        texture.SetTexture = function(t, path) t._path = path end
        self._textures[#self._textures + 1] = texture
        return texture
    end
    return button
end

local function Arrow(button) return button._textures[1] end

local function Load()
    local ns = env.Load()
    _G.UnitClass = function() return "HUNTER", "HUNTER" end
    env.InstallItems(ITEMS, { [5] = "item:1" }, { [0] = { [1] = "item:2", [2] = "item:3" } })
    env.InstallHooks()
    return ns
end

-- Retail's shape: one combined window listing its own buttons.
local ns = Load()
_G.C_Texture = { GetAtlasInfo = function(name) if name == "bags-greenarrow" then return {} end end }
local upgrade, worse = Button(0, 1), Button(0, 2)
_G.ContainerFrameCombinedBags = env.Stub({ _shown = true })
_G.ContainerFrameCombinedBags.EnumerateValidItems = function()
    local list, i = { upgrade, worse }, 0
    return function()
        i = i + 1
        if list[i] then return i, list[i] end
    end
end
local updates = 0
_G.ContainerFrameCombinedBags.UpdateItems = function() updates = updates + 1 end

ns.BagIcons:OnEnable()
suite.check("UpdateItems is hooked", ns.BagIcons.hooked[1] == "UpdateItems", ns.BagIcons.hooked[1])

_G.ContainerFrameCombinedBags:UpdateItems()
suite.check("the game's own update still runs", updates == 1)
suite.check("the upgrade gets an arrow", Arrow(upgrade) and Arrow(upgrade):IsShown())
-- A client not restarted since our own arrow came keeps the game's.
suite.check("without our art, the game's upgrade arrow", Arrow(upgrade)._atlas == "bags-greenarrow")
do
    ns.HouseKit = { UpgradeBadge = function(texture, key)
        texture:SetTexture("UpgradeBadge")
        texture._key = key
        return true
    end }
    local ours = Button(0, 1)
    ns.BagIcons:Arrow(ours)
    suite.check("with it, our own arrow in green", Arrow(ours)._path == "UpgradeBadge" and Arrow(ours)._key == "good")
    suite.check("and not the game's", rawget(Arrow(ours), "_atlas") == nil)
    local tint
    Arrow(ours).SetVertexColor = function(_, r, g, b) tint = { r, g, b } end
    local r, g, b = ns.Theme.Unpack("offSpec")
    ns.BagIcons:Tint(Arrow(ours), true)
    suite.check("the other spec's color as before", tint and tint[1] == r and tint[2] == g and tint[3] == b)
    r, g, b = ns.Theme.Unpack("good")
    ns.BagIcons:Tint(Arrow(ours), false)
    suite.check("and back to green", tint[1] == r and tint[2] == g and tint[3] == b)
    ns.HouseKit = nil
end
suite.check("the worse item gets none", not Arrow(worse))

suite.check("a refresh counts the arrows", ns.BagIcons:Refresh() == 1)
suite.check("and only one texture is made per button", #upgrade._textures == 1)

ns.db.bagArrows = false
ns.BagIcons:Refresh()
suite.check("the setting hides it", not Arrow(upgrade):IsShown())
ns.db.bagArrows = true

-- Wearing the upgrade makes the arrow go.
env.worn[5] = "item:2"
env.bags[0][1] = "item:1"
ns.BagIcons:Refresh()
suite.check("an arrow goes when the item stops being an upgrade", not Arrow(upgrade):IsShown())

-- /beq spec re-judges the bags.
env.worn[5] = "item:1"
env.bags[0][1] = "item:2"
ns.HandleSlash("spec mm")
suite.check("/beq spec refreshes the arrows", Arrow(upgrade):IsShown())

-- Hovering gear: Forever says GET_ITEM_INFO_RECEIVED each time a tooltip
-- reads an item it already knows. Every bag item was judged again on each
-- one, with the tooltip line on or off, and the game stuttered while the
-- mouse sat on gear. Only an item the bags were waiting on is worth a look.
do
    local function Fire(event, ...)
        ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, event, ...)
    end
    local judged = 0
    local realJudge = ns.Compare.JudgeCarried
    ns.Compare.JudgeCarried = function(...) judged = judged + 1 return realJudge(...) end
    ns.db.tooltipLine = false
    ns.BagIcons:Refresh()
    judged = 0
    for _ = 1, 5 do Fire("GET_ITEM_INFO_RECEIVED", 1, true) end
    suite.check("hovering known gear judges no bag item again", judged == 0, judged)

    -- An item the client had not seen yet is judged once it arrives.
    env.bags[0][1] = "item:9"
    ns.BagIcons:Refresh()
    suite.check("an unknown item gets no arrow yet", not Arrow(upgrade):IsShown())
    env.items["item:9"] = { loc = "INVTYPE_CHEST", class = 4, subclass = 2, stats = { ITEM_MOD_AGILITY_SHORT = 20 } }
    judged = 0
    Fire("GET_ITEM_INFO_RECEIVED", 7, true)
    suite.check("another item arriving still judges nothing", judged == 0, judged)
    Fire("GET_ITEM_INFO_RECEIVED", 9, true)
    suite.check("the awaited item arriving looks again", judged > 0, judged)
    suite.check("and it gets its arrow", Arrow(upgrade):IsShown())
    judged = 0
    Fire("GET_ITEM_INFO_RECEIVED", 9, true)
    suite.check("once it is known, it is not waited on again", judged == 0, judged)
    ns.Compare.JudgeCarried = realJudge
    ns.db.tooltipLine = true
    env.bags[0][1] = "item:2"
    ns.BagIcons:Refresh()
end

-- Classic's shape: numbered windows, named buttons, one update function.
ns = Load()
_G.C_Texture = nil
local frame = env.Stub({ _shown = true })
frame.GetName = function() return "ContainerFrame1" end
frame.GetID = function() return 0 end
_G.ContainerFrame1 = frame
local classicUpgrade, classicWorse = Button(nil, 1), Button(nil, 2)
_G.ContainerFrame1Item1 = classicUpgrade
_G.ContainerFrame1Item2 = classicWorse
_G.ContainerFrame_Update = function() end

ns.BagIcons:OnEnable()
suite.check("ContainerFrame_Update is hooked", ns.BagIcons.hooked[1] == "ContainerFrame_Update")
_G.ContainerFrame_Update(frame)
suite.check("a named button gets its arrow", Arrow(classicUpgrade) and Arrow(classicUpgrade):IsShown())
suite.check("from the fallback texture", Arrow(classicUpgrade)._path ~= nil)
suite.check("and the worse one none", not Arrow(classicWorse))

local frames = ns.BagIcons:Describe()
suite.check("the probe names the window", frames:find("ContainerFrame1", 1, true), frames)

-- Closed windows are skipped.
frame._shown = false
suite.check("closed windows are not looked at", ns.BagIcons:Refresh() == 0)

-- A button that raises costs its arrow, not an error.
frame._shown = true
classicUpgrade.GetID = function() error("secret value") end
local ok = pcall(ns.BagIcons.Refresh, ns.BagIcons)
suite.check("a button that raises does not break the rest", ok)

suite.done()
