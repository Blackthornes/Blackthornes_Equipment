-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "2.18.0", lines = {
        "Boats and Skycutters: Take Me There knows more rides: Stormwind Harbor to Auberdine, Menethil Harbor to Southshore and Feathermoon Stronghold to the Forgotten Coast for the Alliance, and Steamwheedle Port to Powderfuse Port for both sides. It also knows the skycutters to Zephras Isle, from Dalaran for the Alliance and from Mulgore for the Horde.",
    } },
    { version = "2.17.0", lines = {
        "The banner for a finished upgrade quest has an off switch. It is Upgrade Quest Done Banner, on the Gear page in Settings, and it is on to start.",
    } },
    { version = "2.16.0", lines = {
        "Upgrades for Alts: When gear helps more than one alt, Equipment names the same alt Blackthornes Butler will mail it to.",
        "Common Gear: Equipment tells Blackthornes Butler which white gear is no use to you, for Butler's new Sell Common Gear Drops switch.",
    } },
}
