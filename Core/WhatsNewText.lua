-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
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
    { version = "2.17.0", lines = {
        "The banner for a finished upgrade quest has an off switch. It is Upgrade Quest Done Banner, on the Gear page in Settings, and it is on to start.",
    } },
}
