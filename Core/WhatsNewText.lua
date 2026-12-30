-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "2.21.0", lines = {
        "BT Gear Sets: Saves your best gear as a gear set on the character sheet when you wear it. Your Main Spec and your Off Spec each get one, named like \"BT - Fury\". Gear sets you made yourself are left alone. It is on the Gear page in Settings, and starts off.",
    } },
    { version = "2.20.0", lines = {
        "Weapon Tooltips: When your spec can hold two weapons and you have no two-hander on, a one-hander's tooltip names the hand, like \"Fury, Main Hand:\" and \"Fury, Off Hand:\". A One-Hand weapon has a line for each hand it fits.",
    } },
    { version = "2.19.0", lines = {
        "Your Bags: My Gear shows your bags, how many slots each has and an arrow on the smallest. Click them for bigger bags you can put on or go and get, and where each one comes from. Show My Bags, on the Gear page in Settings, turns this off.",
        "Professions: Crafted gear says which profession makes it and at what skill. Gear that needs a profession to wear says the skill it needs, in amber while yours is too low.",
        "Banner Stays: Pick how long the upgrade banner stays up: 6 Seconds, 30 Seconds or Until You Act. It is under Upgrade Banner in Settings, and starts at 6 Seconds.",
    } },
}
