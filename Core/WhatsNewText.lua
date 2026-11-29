-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "2.4.0", lines = {
        "Better or Worse and the lines under it now sit at the bottom of an item's tooltip.",
        "The boss drop line is gone from tooltips. The Equipment window still shows drops.",
        "Settings use switches in place of check boxes, and short lists show each choice side by side. Click anywhere on a row to flip its switch.",
    } },
    { version = "2.3.0", lines = {
        "Colors has a third pick, Blue, the cool blue look from before. To turn it on: 1. Open the addon. 2. Click Settings. 3. Open the All Addons page. 4. Click Colors until it reads Blue. 5. Type /reload.",
    } },
    { version = "2.2.0", lines = {
        "My Gear shows your backup weapon set in a strip under the figure or the list. It is off unless ticked.",
        "Backup set pieces wear blue crossed swords in your bags.",
        "Butler keeps backup pieces and does not suggest selling them.",
    } },
}
