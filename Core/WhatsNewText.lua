-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "2.14.0", lines = {
        "Glass is the new default look: smoked glass with a thin gold rim. If you already had a look, a card asks once if you want to try it. You can switch any time with Window Style in Settings.",
        "In the glass look, money shows as coin pictures.",
        "The Put It On banner is one slim strip just above your action bars.",
    } },
    { version = "2.13.0", lines = {
        "With Blackthornes UI, buttons, switches and gems take its new look.",
    } },
    { version = "2.12.0", lines = {
        "Raid Bosses caps spell hit at 17%. Retribution and tank stat weights are tuned. Weights you set yourself still win.",
    } },
}
