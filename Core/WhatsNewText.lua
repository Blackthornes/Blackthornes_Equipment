-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "2.12.0", lines = {
        "Raid Bosses caps spell hit at 17%. Retribution and tank stat weights are tuned. Weights you set yourself still win.",
    } },
    { version = "2.11.0", lines = {
        "A new Hit Cap choice in Settings. Pick Raid Bosses to cap weapon hit at 8%.",
        "Enhancement shamans with Mental Dexterity get their Intellect counted as attack power.",
    } },
    { version = "2.10.0", lines = {
        "A right-click on a spell in the Training tab skips every rank of it, now and later.",
        "Equipment can hand its arrow to Polestar. To turn it on: 1. Open Equipment. 2. Click Settings. 3. Open All Addons, then Every Arrow. 4. Pick Polestar in Arrow:. The row shows only when Polestar is installed.",
        "The quest arrow shows \"You're there\" for about 3 seconds after you arrive, then moves on to the next step or puts itself away.",
    } },
}
