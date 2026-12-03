-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "2.7.0", lines = {
        "Gear an alt makes shows a Who Makes It list on the Find Upgrades sheet, with each step from the Tradeskills queue to your bags. Queue It says Queued once Tradeskills holds the craft. It needs the new Tradeskills.",
    } },
    { version = "2.6.0", lines = {
        "The Dungeons tab has a Dungeons or Raids pick. Raids have their own list and their own tab in Upgrade Quest.",
        "You only see quests your side can do.",
        "To pick: 1. Open Equipment. 2. Click Dungeons. 3. Click Dungeons or Raids at the left of the bar.",
    } },
    { version = "2.5.0", lines = {
        "The arrow keeps the way you are on unless a new one is clearly quicker, takes the Deeprun Tram, starts with a Mage or Druid teleport you know, and goes around zones far above your level and the other side's towns.",
        "Boat and zeppelin steps tell you when the next one leaves, after your first ride. Walks over a zone line follow the roads and tunnels you have walked.",
        "When you die, the arrow points to your body, and gold dots on the minimap show the walk ahead.",
        "To change any of these: 1. Open Equipment. 2. Click Settings. 3. Open the Upgrade Quest page. 4. Find Use Teleports:, Walk Around Danger:, Trail on Minimap: and Lead Me to My Body: next to Guide Me:.",
    } },
}
