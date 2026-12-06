-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "2.10.0", lines = {
        "A right-click on a spell in the Training tab skips every rank of it, now and later.",
        "Equipment can hand its arrow to Polestar. To turn it on: 1. Open Equipment. 2. Click Settings. 3. Open All Addons, then Every Arrow. 4. Pick Polestar in Arrow:. The row shows only when Polestar is installed.",
        "The quest arrow shows \"You're there\" for about 3 seconds after you arrive, then moves on to the next step or puts itself away.",
    } },
    { version = "2.9.2", lines = {
        "Dungeon quests match the latest game build.",
    } },
    { version = "2.9.0", lines = {
        "Settings for all five addons open in one window. To open it: 1. Open Equipment. 2. Click Settings.",
        "Buttons are dark metal plates with gold words, and the main button is bronze.",
        "See-through panels get a thin black outline on their words and lighter grey words while the mouse is off them.",
        "Find Upgrades, Upgrade Quest, Dungeons, Training, the small panel, the Level Up card and Gear Road show fewer extra lines.",
    } },
}
