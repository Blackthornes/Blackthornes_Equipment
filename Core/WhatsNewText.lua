-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "2.22.0", lines = {
        "Count My Enchants: Counts the enchant on each piece of your gear when it picks upgrades. A weapon with a strong enchant can beat a plain one with better stats. It is on the Gear page in Settings, and starts off.",
    } },
    { version = "2.21.0", lines = {
        "BT Gear Sets: Saves your best gear as a gear set on the character sheet when you wear it. Your Main Spec and your Off Spec each get one, named like \"BT - Fury\". Gear sets you made yourself are left alone. It is on the Gear page in Settings, and starts off.",
    } },
    { version = "2.20.0", lines = {
        "Weapon Tooltips: When your spec can hold two weapons and you have no two-hander on, a one-hander's tooltip names the hand, like \"Fury, Main Hand:\" and \"Fury, Off Hand:\". A One-Hand weapon has a line for each hand it fits.",
    } },
}
