-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "2.13.0", lines = {
        "With Blackthornes UI, buttons, switches and gems take its new look.",
    } },
    { version = "2.12.0", lines = {
        "Raid Bosses caps spell hit at 17%. Retribution and tank stat weights are tuned. Weights you set yourself still win.",
    } },
    { version = "2.11.0", lines = {
        "A new Hit Cap choice in Settings. Pick Raid Bosses to cap weapon hit at 8%.",
        "Enhancement shamans with Mental Dexterity get their Intellect counted as attack power.",
    } },
}
