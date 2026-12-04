-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "2.8.0", lines = {
        "Tooltip lines name each spec, Main Spec first. With a Restoration Main Spec and a Feral Combat Off Spec they read \"Restoration: +97%\" and \"Feral Combat: +42%\".",
    } },
    { version = "2.7.0", lines = {
        "Gear an alt makes shows a Who Makes It list on the Find Upgrades sheet, with each step from the Tradeskills queue to your bags. Queue It says Queued once Tradeskills holds the craft. It needs the new Tradeskills.",
    } },
    { version = "2.6.0", lines = {
        "The Dungeons tab has a Dungeons or Raids pick. Raids have their own list and their own tab in Upgrade Quest.",
        "You only see quests your side can do.",
        "To pick: 1. Open Equipment. 2. Click Dungeons. 3. Click Dungeons or Raids at the left of the bar.",
    } },
}
