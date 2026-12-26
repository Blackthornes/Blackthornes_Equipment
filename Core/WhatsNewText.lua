-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "2.19.0", lines = {
        "Your Bags: My Gear shows your bags, how many slots each has and an arrow on the smallest. Click them for bigger bags you can put on or go and get, and where each one comes from. Show My Bags, on the Gear page in Settings, turns this off.",
        "Professions: Crafted gear says which profession makes it and at what skill. Gear that needs a profession to wear says the skill it needs, in amber while yours is too low.",
        "Banner Stays: Pick how long the upgrade banner stays up: 6 Seconds, 30 Seconds or Until You Act. It is under Upgrade Banner in Settings, and starts at 6 Seconds.",
    } },
    { version = "2.18.1", lines = {
        "Memory: With every tab opened, Equipment uses about 20% less memory.",
        "Window: Equipment's window and the Quest tab open for the first time in about 50% less time.",
        "Farming: Equipment does about 33% less work while you kill and loot.",
        "Leveling up: The gear check after a new level takes about 20% less time.",
        "Less stutter: A short hitch that came back now and then is gone.",
    } },
    { version = "2.18.0", lines = {
        "Boats and Skycutters: Take Me There knows more rides: Stormwind Harbor to Auberdine, Menethil Harbor to Southshore and Feathermoon Stronghold to the Forgotten Coast for the Alliance, and Steamwheedle Port to Powderfuse Port for both sides. It also knows the skycutters to Zephras Isle, from Dalaran for the Alliance and from Mulgore for the Horde.",
    } },
}
