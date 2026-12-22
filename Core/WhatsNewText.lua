-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "2.15.0", lines = {
        "Swap Your Weapons: My Gear tells you when your harder hitter is in your off hand. Swap Them trades the two.",
        "My Gear: The List view has In Bags, To Get and Enchant columns.",
        "Dungeons: Drops that are not from bosses sit in one Other Mobs row, and Find looks inside it.",
        "Upgrade Quest: While it is off, First Up shows the upgrade it would start with.",
        "Speed: The window opens faster the first time and uses less memory.",
    } },
    { version = "2.14.0", lines = {
        "Glass is the new default look: smoked glass with a thin gold rim. If you already had a look, a card asks once if you want to try it. You can switch any time with Window Style in Settings.",
        "In the glass look, money shows as coin pictures.",
        "The Put It On banner is one slim strip just above your action bars.",
    } },
    { version = "2.13.0", lines = {
        "With Blackthornes UI, buttons, switches and gems take its new look.",
    } },
}
