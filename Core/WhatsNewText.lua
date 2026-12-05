-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "2.9.0", lines = {
        "Settings for all five addons open in one window. To open it: 1. Open Equipment. 2. Click Settings.",
        "Buttons are dark metal plates with gold words, and the main button is bronze.",
        "See-through panels get a thin black outline on their words and lighter grey words while the mouse is off them.",
        "Find Upgrades, Upgrade Quest, Dungeons, Training, the small panel, the Level Up card and Gear Road show fewer extra lines.",
    } },
    { version = "2.8.0", lines = {
        "Tooltip lines name each spec, Main Spec first. With a Restoration Main Spec and a Feral Combat Off Spec they read \"Restoration: +97%\" and \"Feral Combat: +42%\".",
    } },
    { version = "2.7.0", lines = {
        "Gear an alt makes shows a Who Makes It list on the Find Upgrades sheet, with each step from the Tradeskills queue to your bags. Queue It says Queued once Tradeskills holds the craft. It needs the new Tradeskills.",
    } },
}
