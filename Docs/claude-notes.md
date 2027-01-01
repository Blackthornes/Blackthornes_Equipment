# Long notes moved out of CLAUDE.md

Moved word for word, nothing deleted. CLAUDE.md lists each heading; grep it here with `grep -n '^## ' Docs/claude-notes.md`, then read about 150 lines at a time. Add new feature notes here, not in CLAUDE.md.

## How this repo was set up

It copies its sisters on purpose, so check them before inventing a
convention:

- **Layout** `Core/ Data/ Logic/ UI/ tools/`, one module per file through
  `ns.NewModule`, no Ace3 or LibStub. `Core/Init.lua` is Farmer's, renamed.
  The global is `_G.BlackthornesEquipment`, the commands `/beq` and
  `/equipment`, the saved data `BlackthornesEquipmentDB` (account) and
  `BlackthornesEquipmentCharDB` (per character: the picked spec lives there).
- **Palette** is Tradeskills' and Farmer's (`ns.COLORS`), with `upgrade` and
  `downgrade` in Tradeskills' profit green and loss red. `UI/Theme.lua` and
  `UI/Widgets.lua` are Farmer's (Widgets trimmed to button, checkbox and
  stepper); the minimap button and settings window copy Farmer's too. The
  button starts at 230 degrees, clear of Farmer's at 200, Tradeskills' at
  170 and Pets' at 260.
- **Tools** (`syntaxcheck`, `lintcalls`, `runtests`, `check_release`,
  `check_package` and their tests) are Tradeskills' with the names changed.
  If one of them gets a fix in either sister repo, bring it here too.
- **Tests** are `tools/test_*.lua`, found by name. `tools/testenv.lua` loads
  the files the TOC lists, so there is no second list to keep.
- **PRs** follow the sisters' habit: a "Before:" and an "After:" paragraph
  in plain words, then a short "How" naming the functions and tests touched,
  that the checks pass, and whether `/reload` is enough. Release PRs are
  `release/X.Y.Z` branches titled "Changelog for X.Y.Z".
- **Tradeskills' `docs/FOREVER_API_FINDINGS.md`** records what the Forever
  client actually does. Read it before relying on an API.

## What Tradeskills calls here

Tradeskills draws the green upgrade arrow on item icons across its windows
(`Logic/Upgrades.lua`, `Theme.SetItemIcon` there). It shows only when this
addon is loaded (`## OptionalDeps: Blackthornes_Equipment` in its TOC) and
calls, inside a pcall:

```lua
_G.BlackthornesEquipment.Compare:IsUpgrade(item)   -- item ID or link; true or false
```

`IsUpgrade` answers exactly what the bag arrow answers (`IsUpgradeNow`: an
upgrade that can be worn now), and by item ID it says false for anything
already worn, so a worn ring is never an upgrade over the other ring. It never
raises. Keep the global, `Compare` and `IsUpgrade(item)` stable; if one has to
change, change Tradeskills' `Logic/Upgrades.lua` too.

Blackthornes UI asks the same call (2026-12-17) for the "Upgrades Only"
switch in its Buy tab's Filter menu (`Read/Equipment.lua` and
`Logic/BuyUpgrades.lua` there), by item ID or, for a random suffix, by that
suffix's link. The switch shows only while `Compare.IsUpgrade` is there. A
change to it goes to that repo too.

Its Level Up tab also puts the arrow, and "For you: Chest +3%", on an
enchanting recipe that beats what is on the gear worn (2026-10-16; see
"Enchants for your gear"):

```lua
_G.BlackthornesEquipment.Enchants:ForRecipe(recipeID)
  -- { slot (shown name), slotID, gain (whole percent, nil for an empty
  --   slot's), current (enchant on it now), best (the top pick) }, or nil
```

A fresh table, never raises, laid out once per gear or weights change. Keep
it stable; if it changes, change Tradeskills' `Upgrades:EnchantFor` too.

The CurseForge project ID is **1720051** (the owner created it 2026-09-30), on the
TOC's `X-Curse-Project-ID` line. The first release is 0.1.0.

## What Butler calls here

Blackthornes Butler (`Blackthornes/Blackthornes_Butler`) tells the player
what to do with each item in the bags. When this addon is loaded it asks,
once per carried item, inside a pcall and read only (its
`Logic/Sisters.lua`):

```lua
_G.BlackthornesEquipment.Butler:Advise(link, bag, slot)   -- link or item ID; bag and slot optional
```

`Logic/Butler.lua` answers nil for anything that is not gear (or not
loaded yet) after two cheap item calls, unless it is a known tool, and
otherwise a table:

- `upgrade`: "now" when the bag arrow shows (`Compare:JudgeCarried`,
  `Compare.WearableUpgrade`), "later" for an upgrade waiting on a level or
  on training, nil otherwise.
- `gain`: the upgrade's size as a whole percent, nil when there is none to
  give (an empty slot) or it is no upgrade.
- `sell`: true when the bag's sell coin would show on it (`BagIcons:Sells`,
  so false while "Sell coins" is unticked). Soulbound can only be told from
  the bag slot, so without `bag` and `slot` green and better gear is never
  `sell`.
- `noUse`: true when the gear was judged and is no use to the character
  playing (`BagIcons:NoUse`, 2026-12-23): what `sell` says of the gear
  itself, whatever Sell Coins is set to and whatever its quality or price.
  Missing means it is useful, was not judged yet, or can't be told now;
  never read a missing one as "no use". Stricter than the coin (`Sure` in
  `Logic/Butler.lua`), as Butler sells the gear: nothing while the GUID
  can't be read, no weapon, shield or held piece while a fishing pole is
  in hand or an owned one is still loading (`Backup:Unsure`), nothing
  the Off Spec may want, now or at a later level (`OffSpec:MayWant`),
  nothing Switch Gear will put back on (`swapBack`), and nothing another
  character may need whose gear is still loading (`Alts:BestFor`'s second
  answer). Loading means the client lacks the item (`Items:Whole`), so
  loaded gear with no stats holds nothing up. While loading is the only
  reason, `loading` is true instead, and Butler asks again. `alt` can stand beside it. `Butler.SAYS_NO_USE` is true
  so Butler can tell an older Equipment, which never says it. Butler's
  "Sell Common Gear Drops:" sells on it. Tested in `tools/test_butler.lua`.
- `never`: true when this class can never wear it (gear for other
  classes, an armor or weapon kind it never learns, an off-hand without
  dual wield ever); never for mail or plate learned later, Best Armor
  Only or a hidden untrained weapon. Butler sells soulbound green gear
  on it (2026-11-10, a player's report). Tested in `tools/test_butler.lua`.
- `backup`: true for a piece of the backup weapon set (`Backup:InSet`,
  the owner, 2026-11-27: Butler said Disenchant for his backup off hand).
  Butler keeps it: never sell, auction, disenchant or mail, and `alt` is
  never set with it. Also `sell` is false.
- `offSpec`: true for a piece of the Off Spec's outfit (`OffSpec:InOutfit`,
  while an Off Spec is picked; 2026-12-02, a Discord report on 2.5.0: Off
  Spec boots taken as a quest reward went under Butler's Look at it).
  Kept like `backup`: `sell` false, never `alt`. Tested in
  `tools/test_offspec.lua`.
- `tool`: true for gathering and profession tools (`BagIcons.IsTool`,
  `BagIcons.TOOLS`) and fishing poles; a tool is never `sell`.
  Gear that is a tool only by its tooltip counts while this class
  could wear it (`BagIcons.KeptTool`): a plate helm with Mining on a
  mage is gear, so `never` and `sell` apply (2026-11-16, a player's
  report).
- `alt`: only when it is no upgrade here, `{ key, gain, level, have }` for
  the other character it helps most (`Alts:BestFor`, the owner asked
  2026-10-11; `have`, its level when last played, since 2026-12-23): `key` that character's GUID (Butler names it from
  Tradeskills' record), `gain` a whole percent (nil for an empty slot),
  `level` when it waits on that character's level. Butler mails it there.
  Armor goes only to a character whose heaviest kind it is
  (`Weights:IsBestArmor`, the owner asked 2026-10-13: no cloth for a
  leather wearer); cloaks, rings, necks, trinkets and shields are not
  asked. Soulbound gear is never offered to an alt (a player's report,
  2026-11-07): gear that binds on pickup or is a quest item
  (`Items:BindsOnPickup`), or a copy whose bag slot is soulbound
  (`Alts:BestFor(link, bag, slot)`; the tooltip passes its slot,
  `Tooltip:BagSlot`). Tested in `tools/test_alts.lua`.

Each character keeps a note of itself when it plays (`Logic/Alts.lua`,
account wide in `BlackthornesEquipmentDB.characterGear[guid]` = `{ class,
level, spec, realm, faction, worn = { [slot] = link }, at, name, spare,
bank, bankAt }`; never rename it or its fields), written 1 second after a
burst of gear, level or talent events and at logout. Only characters on the
same realm and side are judged, with their own class, spec, level and worn
gear, through `Compare:ScoreOf`; a character counts once it has logged in
with this version. A read that finds nothing worn (the client can answer
nil for every slot on a /reload or logout) keeps the last note's `worn`
and, when the bags read empty too, its `spare`; and `Alts:Judge` answers
nil for a note with no worn gear, so nothing is called an upgrade (and
mailed by Butler) for "an empty slot" it only looks empty because of a
blank record (2026-10-11).

Upgrades you already own (the owner, 2026-10-11): the note also keeps `name` (`UnitName`), `spare` (links of gear
in bags 0 to 4 that is not soulbound, `Alts.GearIn`, at most
`Alts.SPARE_MOST`) and, read 0.5 s after `BANKFRAME_OPENED`, `bank` (`{
link, bound }` each, `Alts:ReadBank`, kept by later notes) with `bankAt`.
`Alts:BetterElsewhere` judges, only while the gear window draws, the
character's own bank and the other characters' unbound spare and bank gear
for the character playing; a slot the bags leave without an upgrade then
shows it with "(in your bank)" or "(on NAME)", and the footer counts them.
`Alts:NameOf(key)` gives the whole name, Tradeskills' record first. The
tooltip adds "Upgrade for NAME: +N%" (`Tooltip:AltLine`, `Alts:BestFor`,
the answer Butler mails by) on gear that is no upgrade here; "Upgrades for
your alts" in Settings (`altTooltipLine`, account wide, on unless unticked,
never rename it). Tested in `tools/test_alts.lua`.

Characters skipped for upgrades (a player asked, the owner agreed
2026-10-14, for crafting alts): `Alts:SetSkipped(guid, on)`, kept account
wide in `BlackthornesEquipmentDB.skipUpgrades[guid] = true` and, for the
character playing, `BlackthornesEquipmentCharDB.skipUpgrades` (read when a
dungeon keeps the GUID back; copied from the account's answer at each
note). Never rename either. On a skipped character `Compare:Judge` and
`JudgeCarried` say `verdict = "skipped"` (with `skipped = true`) where
they would say "upgrade", so no bag arrow, banner, finder row, upgrade
quest pick, Butler "now" or Tradeskills arrow; the tooltip then shows the
alt line instead, and `BagIcons:Sells` puts no coin on gear another
character wants. `Alts:BestFor` never names a skipped character. Settings,
Gear page, YOUR CHARACTERS (a picker by whole name and a tick), and `/beq
skip [on|off|list]`. Tested in `tools/test_skipupgrades.lua`.

Forget a character (a player's deleted alt kept being offered gear; the
owner said build it 2026-11-22): `Alts:Forget(guid)` drops that one
character's `characterGear[guid]` and `skipUpgrades[guid]`, then judges
everything again (`Weights.Changed`). Nothing else is touched (class
training notes stay). `Alts:CanForget` refuses the character playing and
every character while `Alts.PlayerGUID()` can't be read. One that logs in
again writes a new note. Settings, Gear page, YOUR CHARACTERS, "Forget
Character:" under Skip Upgrades: the first click turns Forget to Confirm
for `SettingsUI.FORGET_ARMED` (4) seconds, a second click on the same
character forgets it, and chat says "Equipment forgot NAME." Greyed for
the one playing. No slash command. Tested in `tools/test_forgetalt.lua`.


Advise never raises, scans no bags and, past the notes above, keeps nothing new: scores, sell prices
and tools are the per-link caches the bag icons already keep, since Butler
asks a hundred times in a burst. Keep the global, `Butler:Advise` and these
fields stable; if one has to change, change Butler's `Logic/Sisters.lua`
too.


Butler's search that knows words (2026-11-26) also asks, once each time
its All Characters list is built, inside a pcall and read only:

```lua
_G.BlackthornesEquipment.Butler:Worn()
  -- { { key (GUID), worn = { [itemID] = count }, at } } from each
  --   character's note (Alts, characterGear), or nil on an error
```

Butler keeps only the characters on its realm and side and counts the
pieces as "worn". Tested in `tools/test_butler.lua`. Keep it stable; if
it changes, change Butler's `Logic/Everyone.lua` too.
## What this addon calls in Butler

The Put It On strip (`UI/Toast.lua`, 2026-12-17) lights its item's bag
slot gold while the bags are open. It asks Butler's Bags window first:
`_G.BlackthornesButler.BagWindow:ButtonFor(bag, slot)` (the shown square
for that slot, or nil), read only, inside a pcall; then the game's bags
through `BagIcons:Frames/Buttons/Location`. The light is our own frame laid
over the square; nothing of Butler's or the game's is changed. Keep the
call's name and shape; if it changes, change Butler's notes too.

`Alts:BestFor` asks `_G.BlackthornesButler.Verdicts:PickAlt(list, itemID)`
(2026-12-23) when an item helps more than one alt: `list` is `{ { key,
gain, level, have } }`, best first, and the answer is a key from it, or nil.
Butler's "Mail Upgrades Within:" may pass over the best alt for one closer
in level, so the tooltip, the bag icons, Butler and Tradeskills all name
the same one. Read only, inside a pcall; without Butler, or with an older
one, the best alt stands. Each alt is still judged once. Tested in
`tools/test_altpick.lua`. If it changes, change Butler's notes too ("Mail
Upgrades Within").

## The Put It On strip (2026-12-17)

The upgrade banner is one slim strip, 40 tall, sized to what it holds
(the owner's pick of the mockup in Docs/mockups/equipment-put-it-on in
the project files): icon, name in quality color, a second line (a
banner's `gain` text in green, else its title in gold; its `text` then
goes on the hover), Put It On or the banner's own buttons, the close gem
inside the top right. No title line, rim or glow. In the glass look
`Titanforged:Dress` gives it a glass body and gem; in the house look a
fill, a `borderLit` edge and Titanforged's close gem. Never dragged, it
sits centered 12 above the highest shown game action bar
(`Toast.BarsTop`), 160 up when none is seen; it is off the top shelf.
`toastSpot` and right-click reset are unchanged. Tested in
`tools/test_toaststrip.lua` and `tools/test_toastspot.lua`.

## How long the banner stays (2026-12-26)

"Banner Stays:" under Upgrade Banner: in Settings (`upgradeToastStays`,
account wide, seconds, 0 for Until You Act; never rename it): 6 Seconds (the
default, as before), 30 Seconds or Until You Act (`Toast.STAYS`).

- Until You Act keeps up only a banner with something to do on it: Put It On
  or its own buttons, or an upgrade looted in a fight, which gets its Put It
  On when the fight ends. News with no button keeps 6 seconds.
- Cards with a switch of their own (`always`: Ask at Dungeon Doors, Backup
  Weapon Set) keep 6 seconds whatever is picked.
- After its first 6 seconds a banner that stays longer (30 Seconds too)
  makes way for a new one (`Toast:MakeWay`) and comes back after it for the
  time it has left, with no sound (`banner.seen`, `banner.had`). Never while
  the mouse is on it or on a button of it.
  News of the same piece takes its place for good.
- Past 6 seconds `Toast:KeepTrue` closes it when its piece left the bags
  (`Toast.Gone`: never when a slot can't be read). It
  judges the piece again only after a gear, level, talent or weight change
  or a fight's end (`Toast:LookAgain`), not on a timer. It also follows the
  action bars when a row comes or goes.
- Tested in `tools/test_toaststays.lua`.

## What this addon calls in Tradeskills

When a player changes a stat weight or picks a spec (`Weights:Changed` in
`Logic/Weights.lua`, which the Settings spec stepper and `/beq spec` call
too), Tradeskills' kept upgrade answers are stale, so it calls, inside a
pcall and only when Tradeskills is loaded:

```lua
_G.BlackthornesTS.Upgrades:RedrawSoon()   -- forget kept answers, redraw what shows arrows
```

If Tradeskills renames `Upgrades:RedrawSoon`, its arrows only catch up on
the next gear or talent change; change `Weights:Changed` too.

Crafted upgrades (`Logic/Crafting.lua`) read Tradeskills too, inside a
pcall, read only, and only when it is loaded:

```lua
ts.Recipes:GetAccountWide(true)        -- [recipeID] = { knownBy = { charKey, ... } }; recipe ID = spell ID
ts.Recipes:GetCharacterName(key)       -- "Bob Wither", for "Bob Wither can make this"
ts.Recipes:GetShortCharacterName(key)  -- only when GetCharacterName is missing
ts.Config:GetCharacterKey()            -- the character playing
ts.db.characters[key].faction          -- alts of the other faction are left out
ts.Characters:InReach(key)             -- same realm and side as the one playing (since 2026-12-05;
                                       -- an alt on another realm can't make gear for this one)
ts.Prices:GetValue(itemID)             -- material and auction prices, copper
ts.RecipeBook:GetSkill(recipeID)       -- the skill a recipe needs on Forever, or nil
```

Character names are always shown whole, first and last (the owner,
2026-10-11: Forever characters have last names), so never "Bob" or
"Bob B.".

Recipes Forever added (Merchant's Favor ones among them, a player found
2026-10-16) are not in `Data/Crafts.lua`, so `Crafting:LayLearned` (asked
by `Finder:Candidates` and the tooltip) lays a learned one into
`Crafts.ITEMS` at runtime, never saved, from the `GetAccountWide` record's
`outputItemID`, `skillLineID` and `reagents` (`{ itemID, quantity }`),
with level, item level and bind type from the client. Such a row has
`learned = true` and is offered only as "known" or "alt"; nothing here
says how to learn it. If Tradeskills renames those fields, change
`Logic/Crafting.lua` too.

`GetSkill` (2026-10-09): Forever moved some recipes to other skill levels,
and Tradeskills reads the right one from the recipe item's tooltip.
`Crafting:Skill` uses it over `Data/Crafts.lua`'s Classic skill.

Without Tradeskills, crafted gear is still listed, known recipes are read
from the spellbook, and materials are priced at vendor only. If one of these
changes in Tradeskills, change `Logic/Crafting.lua` too.

Queue it (a player asked on Discord, the owner agreeing 2026-10-10): crafted
rows in Where to get upgrades and a crafted upgrade on the Upgrade quest
panel get a **Queue it** button while Tradeskills is loaded with these
calls. `Logic/TradeskillsQueue.lua` calls, inside a pcall:

```lua
ts.Queue:Ensure(recipeID, quantity)         -- at least that many queued; true, or nil and why
ts.Queue:EnsureBuy(itemID, count, forItem, forRecipe)  -- that many on the list to buy for forItem; true, or nil and why
ts.Queue:ForUpgrade(itemID, recipeID)       -- "craft", "buy" or nil; the button then reads Queued
ts.Queue:ShowQueue()                        -- a click on Queued opens the Queue tab
```

Gear the character or an alt can make (`known`, `alt`) is queued as a
craft; gear still to learn (`learn`, `skill`) has its `Data/Crafts.lua`
materials put on the list; gear nobody makes (`other`) goes on the list
itself. A craft Tradeskills has not read yet falls back to its materials.
The source is read again on each click (`TradeskillsQueue.Fresh`), since
the upgrade quest keeps one from when it was picked. If these change in
Tradeskills, change `Logic/TradeskillsQueue.lua` too.
Materials for a pattern still to learn go on the list tied to its recipe
(`forRecipe = { recipeID, name, crafts = 1 }`, 2026-11-07, a player found
nothing in the queue after learning one), so Tradeskills queues the craft
when it is learned (`Queue:QueueLearned`) and drops those lines when the
craft is queued (`Queue:DropBoughtFor`). `ForUpgrade` is asked with the
recipe ID too; while only materials are listed and the craft can now be
made, the button reads Queue It again and a click queues the craft
(`TradeskillsQueue:Label(itemID, source)`). Tested in `tools/test_tsqueue.lua`.

Since 2026-12-03 the Find Upgrades sheet also reads, inside a pcall, for
gear an alt makes (see "Who Makes It steps"):

```lua
ts.Queue:TripFor(itemID, recipeID)          -- a table, or nil: the trip from the alt's queue to your bags
```

The Enchants view (see "Enchants for your gear") uses the same `Ensure`
and `EnsureBuy` for its Queue it, and asks where a recipe is learned:

```lua
ts.LearnNext:WhereFor(recipeID)       -- { kind, name, zone, x, y, price }, or nil
ts.LearnNext:ShowTheWayFor(recipeID)  -- the Level Up tab's pin and chat line; true when set
```

If these change in Tradeskills, change `Logic/Enchants.lua` too.

Auction house upgrades (2026-11-26, see "More in Find Upgrades"):
`Logic/AuctionGear.lua` reads, inside a pcall and read only,
`ts.Prices:OnSale()` (`{ [itemID] = { price, count, seen, rolls } }` and
the last scan's time) and listens with `ts.Prices:WatchScans(fn)`; Find
Upgrades' Search the Auction House calls the existing
`ts.Butler:SearchAuctions({ { itemID, count } })`. If these change in
Tradeskills, change `Logic/AuctionGear.lua` and `UI/FindUpgrades.lua` too.
Nothing else here calls the other addons, apart from the shared arrow table (see
the quest arrow below) and the whispers of "Sending vendors and quests to
Blackthornes", which only talk to Equipment.

## Enchants for your gear

A player asked (2026-10-15, the owner said build it) for the best enchant
for each worn piece, by spec and level, and a way into Tradeskills for an
enchanter. `Data/Enchants.lua` is written by `tools/make_enchants.py
<tables folder> --build <build> [--skills <Tradeskills'
Data/LearnSpots.lua>]` from the Forever client's game tables
(SpellItemEnchantment, SpellEquippedItems, SpellEffect, SpellReagents,
SkillLineAbility, ItemEffect, ItemXItemEffect, Item, ItemSparse); never
edit it by hand, never commit the tables.
It holds Enchanting recipes, armor kits and scopes (oils and stones left
for later), each with its slots, materials and skill, and what each
enchant gives; a resistance or a proc alone is never offered.

`Logic/Enchants.lua` reads each worn piece's enchant from its link, weighs
every enchant that fits with the gear's own stat weights (`Weights:Score`)
and keeps those more than `MIN_PERCENT` better (`Enchants:Plans`, laid out
again when the gear or weights move). Who can get it is read as crafted
gear's is (`known`, `alt`, `learn`, `skill`, `other`); when a better piece
is coming for a slot, the cheapest good enchant is offered instead. Gear
upgrades are judged without enchants unless "Count My Enchants:" is on.

It shows as an Enchants filter in Where to get upgrades (`FinderUI:
PresentEnchants`; the gear controls hide there), with Queue it and Show
the way (the calls above), and as "Best enchant: NAME (+3%)" on the
tooltip of a piece you wear ("Best Enchant" on the Gear page,
`enchantTooltip`, on unless unticked, never rename it). `/beq probe` has a
"worn enchants" line. Tested in `tools/test_enchants.lua` and
`tools/test_make_enchants.py`.

## Count My Enchants (2027-01-01)

Issue 722: a grey staff with a strong enchant lost to a plain better staff,
since gear was scored with no enchant. "Count My Enchants:" on the Gear page
of Settings, off to start, saved for all characters as
`BlackthornesEquipmentDB.countEnchants` (never rename it;
`Compare.CountsEnchants`, `Compare:SetCountEnchants`).

On, `Compare:ScoreOf`, `Compare:OffHandCut` and Why It's Better add what the
enchant in the link gives (`Enchants:StatsOf`) to the piece's own stats. The
piece's stats are read from the link with the enchant taken out
(`Compare.WithoutEnchant`), so it can't count twice even if the client adds
enchants to an item's stats. All that scores gear goes through those, so the Off
Spec, backup set, gear sets, alts and Butler's advice follow. Weapon damage
counts half in the off hand, and a hit enchant goes through the hit cap. A
proc counts as nothing. Best Enchant's percents stay of the piece alone.
Another player's gear is judged without their enchants in the list of what
to go and get (`InspectGear.Upgrades`), since those don't come with it.
Tested in `tools/test_countenchants.lua`.

## Where to get upgrades (the finder)

`Logic/Finder.lua` and `UI/FinderWindow.lua` (`/beq find`, `/beq`) list gear from vendors, quest rewards and
dungeon drops that `Compare:Judge` calls an upgrade now. Where gear comes
from is `Data/Sources.lua`, generated by `tools/make_sources.py` from the
Classic world database (items, quest rewards, creature maps, loot tables)
and the Classic spawn database (vendors, NPC and object positions); never edit it by
hand, rerun the script. The game supplies each item's stats: an item the
client has not seen is asked for (`C_Item.RequestLoadItemDataByID`, 40 per
scan) and the window scans again on `GET_ITEM_INFO_RECEIVED`. Defaults the owner's
project chose (2026-10-03): own faction only, nothing above the player's
level (a dungeon counts from its lowest recommended level). The owner then asked
for raid drops (open at 60) and reputation gear: gear whose standing the
character has not reached is still listed, after the rest, in amber with the
standing it needs (`Finder:Needs`, read through
`C_Reputation.GetFactionDataByID` or `GetFactionInfoByID`).


One window (a player asked for fewer windows, the owner approved the
mockup, 2026-10-22): the gear window and Where to get upgrades are one
window, `UI/FinderWindow.lua`, with hanging tabs (Upgrades, Enchants,
Dungeon Quests, Dungeon Loot, Settings; `FinderUI:HangTabs`; the owner
picked the two dungeon tabs 2026-10-23). Dungeon Quests, Dungeon Loot and
Settings are their own windows that wear the same tabs and open in its
place at the same spot (`FinderUI.STAND_INS`, `FinderUI:ShowTab`, their
`asTab`); `/beq dungeons`, `/beq loot` and the Settings buttons open them
the same way. Upgrade quest and Training are in the header. The slot list shows YOU WEAR and UP; the slot picked lists IN
YOUR BAGS first (`UI:ReadBags`: the best in the bags, else your bank or
another character, `FinderUI.OwnedWhere`; Put it on only for bag gear
that needs no training, `FinderUI.CanPutOn`), then TO GO AND GET. A gear
line you follow shows a Following tag. `UI/MainWindow.lua` keeps the old
names (`UI:Show`, `UI:Refresh`, `UI.frame`) as a facade. The place is
`finderPoint`, else the old gear window's. Every tab is one size and one scale
(the owner, 2026-10-23: the window jumped as the tabs were clicked): the
gear window's `FinderUI.WIDTH` by `HEIGHT`, or more when a tab says it
needs it (`FinderUI:Need`, Settings' fullest page), set on each tab as it
shows (`FinderUI:FitTab`); Dungeon Quests and Dungeon Loot lay out as many
rows as that height holds, and Settings' two columns span the width.
Every tab's size grip saves `finderScale` and scales the others
(`FinderUI:ScaleChanged`); `dungeonQuestsScale`, `dungeonLootScale` and
`settingsScale` stay in the save, unread. Dungeon Quests opens from
Settings and `/beq dungeons`. The Stat Weights window picks class and
spec from dropdowns. Tested in `tools/test_mainwindow.lua`.

Slot by slot (a player asked, the owner said build it from a mockup,
2026-10-20): the window lists the slots down the left
(`FinderUI.SLOT_GROUPS`, 15 lines; both rings are one line and both
trinkets another, `GROUP_OF`), each with how many upgrades it has, and the
slot picked shows every upgrade for it from `found.all`, best first
(`Finder.Order`: gear waiting on a standing last, then the shown percent,
then nearest), with "You wear:" and, when filters hide some, "Your
filters hide N more." Headings over the rows (ITEM, LEVEL, WHERE, GAIN;
`FinderUI.COLUMNS`, the owner approved the mockup 2026-10-21) sort it as
Pets' compendium does: a click sorts, a second flips, a third goes back to
best first (`FinderUI:SortBy`, `SortLines` on a copy, kept for the session
only, nothing saved); the Sort line and the heading carry a small arrow
(`Media/Frame/SortArrow.tga`, `tools/make_frame_art.py`). Level is
`FinderUI.LevelOf` (the level waited for, else the client's, else the
data's), Where is `WhereOf` (a drop's dungeon, a craft's profession, else
the zone). The Enchants view hides the headings.
`FinderUI:Groups` builds the lines once a scan; the tick boxes only
re-present it. One scan covers every source: tick boxes for Vendor, Quest,
Dungeons, Raids and Crafted (`FinderUI.SOURCE_BOXES`, a raid told by its
dungeon row's 6th field) keep what is unticked in `finderSourcesOff`
(`{ [kind] = true }`, nil until one is unticked), "Only what I can get
now" (`finderGetNow`, off unless ticked; `FinderUI.GetsNow`) leaves out
gear waiting on a standing, a level or a craft nobody of yours makes yet,
and the slot last clicked is `finderSlot` (on open, an empty one gives way
to the first slot with upgrades). `finderShow` is now "all" or "enchant";
an older one-source value reads as gear. Enchants use the same slot
column. All account wide; never rename them. Tested in
`tools/test_finderslots.lua`.

Scanning only when it matters (the owner said build it, 2026-11-08, after
Equipment showed 30% CPU with the upgrade quest up, then again the same day
when it still hitched every few seconds): the full search runs only on a new
zone, gear worn, a level, talents, a recipe or skill learned, or a setting
(`Finder:MarkStale`); a single item is judged when it lands in the bags
(`UpgradeChat`) or a quest offers it (`QuestRewards`). No clock makes a
scan old (`Finder:Latest` keeps it until `stale` or `JudgeKey` moves) and
the bags never start a search. Item answers the finder asked for
(`Finder:OnItemAnswer`) wait until none have come for `ANSWER_SETTLE` (2)
seconds; only the first burst after a real change lets the scan be made
once more (`followUp`, `AnswersSettled` returns it and passes it to the
`WatchAnswers` listeners), since each scan asks about more items and the
answers used to start another scan forever. Weapon skill events
(`SPELLS_CHANGED` and the rest) settle `WeaponSkills.SETTLE` (1) second,
and the verdicts are thrown away only when the known skills changed
(`WeaponSkills:Look`, by `Signature`). The upgrade quest's level-up look
(`LookForBetter`) and its wait for items (`WAIT_FOR_ITEMS`) stay, both
bounded. The quest arrow reads its state every `REST_STEP` (0.5 s) while
it has nowhere to point ("nowhere", "blind"); the glow still breathes every
step. Tested in `tools/test_speed.lua` and `tools/test_upgradequest.lua`.

One frame's share for every scan (the owner, 2026-11-21: stalls while it
checked for upgrades). Timed in the fake game with the real data
(`tools/testenv.lua`, every item answered): with the finder window open,
new gear or a level started the upgrade quest's scan and the window's own
at once, each taking a whole slice of every frame, and the frame a scan
ended in also sorted every slot and drew the window. Now every sliced scan
shares one `SLICE_MS` (4) a frame (`Pump` in `Logic/Finder.lua`, the scans
in turn; `ns.Worker.Count()` for the tests), a scan's first slice waits
for the next frame, and a finished scan is handed to whoever asked at the
start of the frame after, with no slice on top. `Build` rests before each
slot is sorted and keeps each pick's percent on it (`shown`, `shownFor`;
`Finder.Order` reads them). `Items:Info` keeps a link's kind once the
client has the whole item and `LinkFor` an item's whole link (both read
only, both for the session). `UpgradeQuest:JudgeQuest` judges each tab's
item once per look (`judgedThisLook`, set by `Update`), where a look
asked four or five times, on every bag and quest log change.
`FinderUI:DrawSoon` draws once for a burst of `PLAYER_MONEY`. No verdict,
pick or order changed: a dump of every scan, quest pick, slot list and
bag verdict on the real data matched `main` byte for byte. Tested in
`tools/test_speed.lua`.

Asking for the rest (a player's report, 2026-11-13: "Still querying the
server" went up and down and never finished, with stutters, since the
window scanned again after every burst of answers): a scan asks about
`ASK_PER_SCAN` (40) items and keeps the rest in `Finder.queue`. While the
window is open (`Finder.keepAsking`, set by `FinderUI`), each settled burst
asks the next batch with no scan (`Finder:AskMore`), also after
`ANSWER_WAIT` (5) seconds with no answer at all (`WaitForAnswers`).
`WatchAnswers` listeners get `(again, done)`, and the window scans once
more only on `again` or `done` (the queue is empty). An item asked
`ASK_TRIES` times with no answer is given up on (`Finder:GaveUp`) and no
longer counted as waiting, so the count reaches 0. No new words for
players. Tested in `tools/test_speed.lua`.

Worn gear the game lets go (a player's report, 2026-11-13: the window
cycled, counts flipping and "You wear:" names blank): a worn link can read
with no name and its stats nil. `JudgeKey` uses `Finder:WornState()`, a
name-free key (`WornKey`) and the most worn stats ever read for that gear,
so the verdicts stay. An item judged before keeps its verdict and is never
asked about again; while fewer worn stats read than that most
(`wornShort`), nothing new is judged and the worn items are asked for
again. Tested in `tools/test_speed.lua`.

Nothing scans itself again (the owner's report, 2026-11-13: the window
still refreshed without end). The rule: a scan
starts only on a real change, and nothing a scan does may start the next
one. What holds it:

- Only an answer the finder is waiting on counts (`Finder.pending`), never
  one about an item it asked long ago; the client says the same event
  whenever it loads an item for anyone. An item is not asked again while
  its answer is due (`Finder:Awaited`, `ANSWER_WAIT`), so a layout that asks
  as it draws (Dungeon Loot's `DL:Rows`) spends no tries.
- A whole scan clears `stale` unless something changed while it ran
  (`Finder.changes`, counted by `MarkStale`).
- An upgrade a tab of the upgrade quest let go (the live judge says no, the
  kept verdict yes) is not picked back until `Finder:JudgeKey` moves
  (`UpgradeQuest:LetGo`, `LetGoNow`), and an answer about a tab's own
  upgrade is looked at once per gear, level and weights
  (`UpgradeQuest:OwnItemHeard`).
- Events that say nothing new are dropped for every listener
  (`ns.NothingChanged`, `QUIET` in `Core/Init.lua`): bags, worn gear, skills
  and talents each pass only when their signature moved. Worn and bag
  signatures leave the item's name out (`Items.LinkKey`), since a link can
  read with no name; `TRAIT_CONFIG_UPDATED` is said for any trait tree, so
  it passes only when the active config or a bought node moved
  (`Weights:TalentSignature`, `Items:TalentSignature`; talents that can't
  be read hold nothing back). A new quiet event needs a signature that
  answers nil when it can't tell.

A new listener for `GET_ITEM_INFO_RECEIVED` only redraws, debounced and
while its window shows; it never calls `MarkStale`. Forever says that event each
time a tooltip reads gear it already knows, so a listener acts only on an
item it was waiting on: the bag arrows keep `waiting[itemID]` for bag and
worn items the client had not loaded (`BagIcons:OnItemInfo`), and the
tooltip drops its kept lines only when the item shown arrives
(`Tooltip.OnItemInfo`). Before (2026-11-18, a player's report), every
hover judged every bag item again, tooltip line on or off, and the game
stuttered. No new words for
players. Tested in `tools/test_refreshloop.lua`, `tools/test_quietgear.lua`,
`tools/test_speed.lua`, `tools/test_upgradequest.lua` and
`tools/test_weights.lua`.

Solo quests (a player asked, the owner agreed 2026-10-06): a quest's
11th field in `Sources.QUESTS` says what it needs besides the player
("group", "dungeon", "raid", "battleground", or nothing), worked out by
`make_sources.py` from Classic's quest type, suggested players, and
objectives inside an instance or on an elite. A quest with no mark there
that is on `DUNGEON_QUESTS` or `FOREVER_DUNGEON_QUESTS` needs a dungeon
(a raid when its place is one): `Finder.QuestNeed` (2026-11-23, after the
owner saw a dungeon quest line's reward with Solo Quests Only ticked; most
of Forever's own dungeon quests are learned in game with no mark).
"Solo quests only"
(`soloQuestsOnly`, account wide, off by default; `Finder:SetSoloOnly`) is a
tick box in the finder and a Settings row; `Finder:SourcesFor` leaves out
quests that need others or come after one, and the upgrade quest lets such
a quest go (not skipped) when it is ticked. Asked the same day, the
finder's "Quest level" stepper (`questLevelsAbove`, 0 to 10 levels above
the character, 11 for any, default 4; `Finder:QuestAllowed`) works the same
way. The upgrade quest panel (asked 2026-10-07) shows both under its tabs,
sharing the same saved values, beside "This zone only"
(`upgradeQuestZoneOnly`, account wide, off by default;
`UpgradeQuest:SetZoneOnly`): `Choose` then looks only at sources in the
zone the character is in (`UpgradeQuest.InZone`; a dungeon counts from its
entrance's zone and inside, a craft with no place anywhere), across every
pick (`found.all`, not the finder's top three per slot), and
`ZONE_CHANGED_NEW_AREA` lets go of tabs' quests elsewhere (not on a
flight, which waits for `PLAYER_CONTROL_GAINED` at the landing, and not
inside a dungeon or raid: `UpgradeQuest.Passing`). A quest followed
from the finder (`quest.followed`) stays; quests picked while ticked
(`quest.here`) are let go when it is unticked. A Settings button sits
beside them. "Change on a new zone" (`upgradeQuestZoneSwap`, account wide,
on unless unticked; `UpgradeQuest:ZoneSwap`, the owner asked 2026-10-08) is
a third tick box there and "Zone swap" in Settings: unticked, a zone change
lets nothing go, though an empty tab still picks from the zone it is in.
A player found it stale (2026-10-09), so: a quest that starts from an item
is in the zone where the item is got (`UpgradeQuest.SourceZone`, from
`Sources.STARTS`), and one whose start is not known is in none; a flight's
landing is also caught by the next event or a ticker (`WatchLanding`) in
case `PLAYER_CONTROL_GAINED` never comes; and `PLAYER_ENTERING_WORLD`
(login, reload, loading screen) counts as a new zone.
The finder has its own "This zone only" (a player asked, 2026-10-09;
`finderZoneOnly`, account wide, off by default; `FinderUI:ZoneOnly`), kept
apart from the panel's so ticking it never lets a quest go:
`FinderUI:Groups` then reads `found.all` through `UpgradeQuest.InZone`, and
`ZONE_CHANGED_NEW_AREA` refreshes the window.
Dungeon and raid drops pass `UpgradeQuest.InZone` from any zone (the owner,
2026-11-22). Before, a drop counted only in its door's zone or
inside, so a player rarely saw one. The Dungeons and Raids boxes still
hide them. Tested in `tools/test_zonequest.lua`.
The upgrade quest follows the window's filters too (a player's report,
2026-11-13: the window kept to the zone and the quest did not):
`UpgradeQuest:KeepsToZone` is true while either zone box is ticked, and
`Choose` passes only sources `UpgradeQuest.WindowAllows` (the source boxes,
`finderSourcesOff`, and "Only what I can get now", `finderGetNow`, read
from the save). A change to any of them (`FinderUI.TellQuest`) calls
`UpgradeQuest:WindowFiltersChanged`, which lets go of the tabs' quests they
now leave out (not skipped; a followed quest stays) and picks again.
Tested in `tools/test_zonequest.lua`.
Asked the same day: picks that show the same whole percent sort nearest
first (`Finder.Nearness`: in the zone, by map distance when
`Finder.Spot` can read where the character stands on that zone's own
map, never a guessed spot), and `FinderUI.MarkZone` names the zone the
character is in green on every row, tooltip and the character sheet's list.
Weapons the character has not trained (a player asked, the owner agreed
2026-10-10) show a red "Train" where the gain shows, in the finder, the
character sheet's list and the upgrade quest panel
(`WeaponSkills:NeedsTraining`, true only when the client says the skill is
unknown). `WeaponSkills:Known` is kept and forgotten on
`SKILL_LINES_CHANGED`, `LEARNED_SPELL_IN_TAB` and `SPELLS_CHANGED`, so a
list asks the client once, not once a row.
Such a weapon is still an upgrade (the owner's call, 2026-10-02), but
`Compare:Judge` marks it `skill` (the skill's name), so its tooltip says
"once you train Staves", Put it on refuses it and Butler hears "later".
Its banner (a player found a staff offered to a warrior without Staves;
the owner asked 2026-10-11 for a choice) has no Put it on but **Show the
trainer** (`WeaponSkills:ShowMaster`: the quest arrow, through
`QuestArrow:AimAtQuest` with no quest ID, at the weapon master in the city
the character is in, else the first listed; `Data/WeaponTrainers.lua`
carries Classic's NPC IDs and spots from the spawn database, a Forever spot learned
by `NPCSpots` winning) and **Ignore Staves** (`WeaponSkills:Ignore`, per
character in `BlackthornesEquipmentCharDB.ignoredWeaponTypes[subclassID]`,
never rename it): `Judge` then answers "cantuse" with `ignoredSkill`, so
it is no upgrade anywhere until the skill is learned. Learning a skill
(`WeaponSkills:Learned` on `SKILL_LINES_CHANGED` or `LEARNED_SPELL_IN_TAB`)
judges again only the untrained upgrades the banner announced
(`UpgradeChat:SkillsChanged`, a second later) and shows "Ready to wear"
with Put it on. "Untrained Weapons:" on the Gear page of Settings is a
Show or Hide stepper (a player's report, 2026-10-20): Hide keeps every
untrained weapon out of the upgrades for this character
(`BlackthornesEquipmentCharDB.hideUntrainedWeapons`, never rename it;
`WeaponSkills:HidesAll`, `IsHidden`, `HideAll`), and reads Hide too while a
type is ignored from a banner; Show clears both (`ShowAll`). `/beq weapons
[show|hide]` does the same. Tested in `tools/test_untrained.lua`.


Forever's own boss drops: `tools/forever_drops.py` reads Farmer's
`Data/Data_Harvested.lua` (no player names in it) and writes
`Data/ForeverDrops.lua`, rows looted inside a known dungeon or raid by mob
name. The finder tags them [Forever] and prefers their rate. The owner asked
(2026-10-03) for this to be refreshed at least once a week: bring Farmer's
harvest up to date from his saved data first (he attaches it; see Farmer's
`tools/harvest_import.py`), then rerun this. Stats always come from the
game, never from data, so a Forever stat change needs nothing.

Facts known before anyone here loots them (the owner said pull them in,
2026-10-22): `tools/forever_facts.json` holds Forever dungeons' level
ranges, which boss drops which new gear (by item ID) and dungeon quests
(by quest ID, with side, giver, spot and reward). Each was looked up by
hand, one at a time, and kept only when the Forever client's game tables
have its ID (`--tables` checks items again; `forever_dungeon_quests.py`
checks quests against QuestV2). `forever_drops.py` lays the
loot in at rate 0 (Farmer's own rate always wins; at Classic's
dungeons only gear Classic never listed as a drop) and the ranges on the
`Sources.DUNGEONS` row; `forever_dungeon_quests.py` reads the quests
first, so the game's own readings win. `DQ.Dungeon` takes a Forever
dungeon's levels, and a door its place lacks, from that row. Hall of
Thanes' door is Ironforge and City of Dalaran's Alterac Mountains
(`FOREVER_DUNGEONS`). Tested in `tools/test_forever_drops.py`,
`tools/test_forever_dungeon_quests.py` and `tools/test_dungeonquests.lua`.

Crafted gear is never a fact's drop (a player found 2026-11-24): 91 pieces
made by Forever's new Blacksmithing, Leatherworking and Tailoring recipes
(the ones sold for Merchant's Favor) had been typed in as boss loot, so
Find Upgrades sent players to The Deadmines and other dungeons for them.
They were taken out of `forever_facts.json`, and `--tables` now also leaves
out any fact item a recipe in the client's tables makes (`table_crafted`:
SpellEffect effect 24 on a SkillLineAbility spell). Run the import with
`--tables` so the check holds. Tested in `tools/test_forever_drops.py`.

Forever's own dungeons and raids (the owner asked 2026-10-14): Classic's list in
`Sources.DUNGEONS` lacks them, so their drops used to be thrown away.
`FOREVER_DUNGEONS` in `tools/forever_drops.py` names them by the
instance's map ID from the Forever client's game tables (what
`GetInstanceInfo` gives inside, as Classic's are keyed), with the zone the
door is in when known (else the dungeon's own name, so nobody is sent
anywhere) and a raid flag. One Farmer saw drops in is written into
`Data/ForeverDrops.lua` as a `Sources.DUNGEONS` row, its levels from the
mobs looted there (1 to 60 when none were read). Still only at each
release's fold-in; a new Forever dungeon needs one line there. Tested in
`tools/test_forever_drops.py`.

Adding one (The Drowned City, map 2970, a player's report 2026-11-17):
its line in `FOREVER_DUNGEONS`, then `python tools/make_dungeon_quests.py
--places-only` (rewrites only `ns.FOREVER_DUNGEON_PLACES`, no Classic
databases needed), `tools/make_forever_bosses.py <tables>` and
`tools/forever_drops.py`. Levels go in `forever_facts.json` `dungeons`.
Its door is Stranglethorn Vale: the client's AreaTable has an outside
"Sunken Hollow" there under the dungeon's own zone folder. Its zone
name had kept Farmer's drops there out until it was listed. Tested in
`tools/test_dungeonloot.lua`.

Gear Forever changed (the owner said "do it all", 2026-10-12, to using
the Forever client's game tables in every addon): `tools/forever_items.py
<tables folder> --build <build>` reads only the client's `ItemSparse.csv`
(required level, item level, classes, races, vendor price) and writes
`Data/ForeverItems.lua` (`ns.ForeverItems[itemID] = { req, ilvl, classes,
races, price }`), only items that differ from `Sources.ITEMS` or
`Crafts.ITEMS`. `Finder.LayForeverItems` lays them over the Classic rows
once at load, so the finder's level, class and race checks and its vendor
price read Forever's; the price only for gear a vendor sells.
Reputations are left alone (the vendor asks for the standing, not the
item), and so are items the client's table lacks. Stats still come from
the game. Never commit the tables. Rerun it after
`make_sources.py` or `make_crafts.py` and when the client tables are
pulled again; it touches no other data file, so the weekly drops refresh
(`forever_drops.py`) is unaffected. Tested in `tools/test_foreveritems.lua`
and `tools/test_forever_items.py`.

Quests the Forever client does not have (the owner said yes,
2026-10-16): `tools/forever_gone_quests.py <tables folder> --build <build>`
reads only the client's `QuestV2.csv` and writes
`Data/ForeverGoneQuests.lua`, the Classic quests in `Sources.QUESTS` it
lacks (95 at build 70338, all level 55 to 60). `Finder.DropGoneQuests`
takes them out of `Sources.QUESTS` and the items' `q`/`g` lists once at
load, before `QuestLearn:LayAll`, so a quest learned in game still shows.
Never by hand; rerun it after `make_sources.py` and when the tables are
pulled again. Tested in `tools/test_gonequests.lua` and
`tools/test_forever_gone_quests.py`.

Vendor and trainer spots on Forever (the owner asked 2026-10-07, after Varg
Windwhisper turned out to stand elsewhere): `Logic/NPCSpots.lua` keeps,
whenever a merchant or trainer window opens, the NPC ID from
`UnitGUID("npc")`, the map name and the character's spot, account wide in
`BlackthornesEquipmentDB.npcSpots[npcID] = { name, map, x, y }` (never
rename it). `NPCSpots:Place` lays a learned spot, then the shipped
`Data/ForeverNPCs.lua`, over the Classic one wherever the finder and
`Logic/Crafting.lua` make a place from an NPC ID. Before a release, fold
the owner's learned spots in: he attaches his account save
(`Blackthornes_Equipment.lua`), and `tools/forever_npcs.py <save>` reads
only `npcSpots` and rewrites `Data/ForeverNPCs.lua`; never hand-edit it
(`--spot ID "Map" x y` adds one he reads off the map). Quest givers have
no NPC ID in the data, so their spots are not learned.
`/beq probe` shows the target's NPC ID and the spot it would keep.

Mulgore's spots (2026-11-17, after Tradeskills found Thunder Bluff's
trainers pinned just north of the city): Forever's Mulgore map covers more
ground than the one Classic's numbers were measured on, and Classic keeps
Thunder Bluff's NPCs on Mulgore's map (zone 215), so every Classic spot
there landed north and west of the NPC. Every other zone matched,
Thunder Bluff's own map too. `tools/classic_maps.py` (the same bounds as
Tradeskills') moved the Mulgore spots in `Data/Sources.lua`,
`Data/Crafts.lua`, `Data/DungeonQuests.lua`, `Data/QuestStarts.lua` and
`Data/QuestEnds.lua` once (a moved file carries its mark in the header);
a QuestEnds or QuestStarts spot Farmer saw on Forever was kept. The mover is
gone since; the bounds stay. `make_sources.py`'s `place` and
`make_quest_starts.py`'s `spot` call its `forever_spot`, so every generator
writes Forever's numbers, and each writes the mark. The Forever files
(`ForeverNPCs`, `ForeverQuests`, `ForeverVendors`,
`ForeverDungeonQuests`) were already right. Tested in
`tools/test_bluffspots.lua`.

Vendor prices on Forever (the owner asked 2026-10-08): the same merchant
window keeps the gold price of gear the finder knows a vendor for, account
wide in `BlackthornesEquipmentDB.vendorPrices[itemID]` = copper (never
rename it; token and honor items are skipped). `NPCSpots:Price` beats the
Classic price in `Finder:SourcesFor` and the upgrade quest's Buy step.
When the character's money (`Finder.Short`, `GetMoney`) falls short, the
Buy step's note and the finder row say how much more is needed; it never
changes which upgrade is picked. `PLAYER_MONEY` only redraws (the finder)
or refreshes a shown vendor quest.

Crafted gear and random rolls (the owner asked 2026-10-03 for crafted gear as
upgrades): `Data/Crafts.lua` and
`Data/Rolls.lua` are generated by `tools/make_crafts.py` from the Classic
world dump and the spawn database; never edit them by hand. The
finder lists crafted gear in four states (you can make it, an alt can, you
can learn it, someone else makes it), never bind on pickup gear from a
profession the player lacks, and judges random-roll gear at its best roll.
The house rule (2026-10-03): never name other addons in this repo, its PRs or
its commits; `tools/check_package.py` refuses a package
that names the one these features were asked to match.

Upgrade hunts, kept per character in `BlackthornesEquipmentCharDB.tracked`
and `.trackedDone` (never rename them): `Logic/Tracking.lua`,
`UI/TrackerPanel.lua`, `UI/MapPins.lua`, `UI/Toast.lua`,
`Logic/Waypoints.lua` (map IDs found by zone name at runtime; on a
client in another language, Classic's map IDs in `Waypoints.ZONE_MAPS`,
and `Waypoints:DataZone` turns the client's zone name into the data's for
every "zone you are in" check),
`UI/SlotUpgrades.lua` (character sheet; Alt-click opens My Gear on the slot since rework step 7) and `UI/MoreMarks.lua` (vendor and
loot arrows). None of it has been seen in game yet; `/beq probe` reports the
calls they need.

One-handers under Main hand too (the owner said list it, 2026-11-17, after a
player missed Thrash Blade): `Compare:Against` judges a one-hander against
the weaker hand, so a rogue's better sword showed only under Off hand. When
that verdict is an upgrade in the off hand, `Finder:MainHandToo` judges it
again in the main hand (`Compare:Judge(link, 16)`, kept as `main` beside the
item's verdict) and, when it beats the main hand weapon, adds a copy of the
pick to slot 16 marked `mainToo`, left out of `count`. Tested in
`tools/test_findermainhand.lua`.

## Quests learned in game

The owner asked (2026-10-13) for the upgrade quest to learn quests and
their rewards as they are met, and for what the client shows to be rolled
into the updates. `Logic/QuestLearn.lua`: at `QUEST_DETAIL` and
`QUEST_COMPLETE` it reads the quest window (ID, title, level, the gear
offered or given, and for an offer who stands in front of the player and
where) and keeps what Classic's data lacks, account wide, in
`BlackthornesEquipmentDB.learnedQuests[questID]` (never rename it). For a
quest Classic's data has, only gear it lacks is kept; a quest the data
lacks is kept whole (the owner, 2026-10-20), its gear in `rewards` and also its other reward items with
counts (`items = { { itemID, count, given } }`), `money` and `xp`, read as
first seen. Only gear is laid over the data. The
records are laid over `Sources.QUESTS` and `Sources.ITEMS` at login and as
each is learned, so the finder and the upgrade quest offer them; nothing
Classic says is replaced. Nothing is shared with other players.
Each record notes the side it was offered to (`side`: "A", "H" or "AH";
an older record without it is offered to both), and a quest seen by one
side only is laid with that side's Classic race bits (2026-10-14).
A record with no side (some shipped ones, from tools/forever_facts.json)
takes one from `QuestLearn.SideOf`: Forever's dungeon quest list
(`ns.FOREVER_DUNGEON_QUESTS`), else the zone it is given in when only one
side lives there (`QuestLearn.HOME_SIDES`: the six capitals and six
starting zones). Remember That I Love You (92415, Stormwind City) and its
second part were offered to a Horde hunter before this (2026-11-20).
`tools/forever_quests.py` also fills a missing `side` from the facts'
`quests` part. Tested in `tools/test_questhomeside.lua`.
A quest the facts' `rewards` part lists with no side that already ships
with no side stays open to both when a save sees it: a save shows only the
taker's side (bug pass, 2026-12-10: a Horde save narrowed ten Mount Hyjal
quests to Horde in a fold-in; `checked_both`, tested in
`tools/test_forever_quests.py`, which CI now runs). One already shipped for
one side keeps it.
Forever's Skyborne (High Order, race ID 95, Alliance; Windshapers, 96,
Horde) share the race name "Skyborne", which Classic's race bits lack:
`Finder.Side` reads the side from `UnitFactionGroup`, else the race ID,
and gives a race Classic never had every race bit of its side, so
race-limited quests and gear stay on that side.
Before a release, `tools/forever_quests.py <save>` reads only
`learnedQuests` from the owner's account save and rewrites
`Data/ForeverQuests.lua` (never by hand; no names, IDs of players or
characters), keeping what is there and dropping what Classic already has.
Tested in `tools/test_questlearn.lua` and `tools/test_forever_quests.py`.

Givers are never players (2026-12-23). A quest started from an item names
the player as its giver, and one shared in a group the player who shared
it. `QuestLearn.GiverIsNPC` keeps a giver and its spot only when the game
says it is no player, and marks the record `npc = true` (never rename).
Records from before have no mark, so their giver may be a player's name:
`DQ:Learn` does not copy it, `Contribute:Payload` does not send it, and
`keep_npcs` in `tools/forever_quests.py` (used by
`tools/forever_dungeon_quests.py` too) drops it unless the addon's own data
or tools/forever_facts.json names that giver. A table from
a sender on an older version is kept as it came (`sharedData`), so the
tool can still save the givers our data names. The save itself is left as
it is; a marked giver takes the old one's place when the NPC offers the
quest again. `drop_own_givers` also takes the save's own character names out of
what already ships.

Quests Forever asks for first (2026-11-22, the owner at Faldir's Cove):
Professor Phizzlethorpe offers Sunken Treasure (665) only after Land Ho!
(663) is handed in, which Classic's data does not say, so the upgrade
quest for the Gnomish Zapper sent a level 39 warlock to the Professor
first. A shipped or learned record's `prev` now also sets the quest before
a Classic quest that names none (`QuestLearn:Lay`; one Classic names is
kept), and `tools/forever_quests.py` keeps a record whose `prev` Classic
lacks. 665's `prev` is in the facts' `rewards` part. The same change let
the facts' Broken Tears (1369) and Stealing Supplies (1370) chains into
the shipped file. Tested in `tools/test_faldirscove.lua`.

Learning more (the owner said build it, 2026-10-14, for Zephras Isle,
where Classic's data has nothing): `QuestLearn:LearnLog` reads every quest
in the log the same way, a few a frame, 6 and 30 seconds after login and
one second after `QUEST_ACCEPTED` (`ReadLogQuest` picks the quest through
`QuestLog.Pick` and puts the old pick back; no giver). And when a merchant
window opens, `NPCSpots:LearnStock` keeps gear the data does not list for
that vendor, account wide, in `BlackthornesEquipmentDB.learnedVendors[npcID]
= { name, zone, x, y, side, items = { [itemID] = { price, req, ilvl,
limited } }, at }` (never rename it; `side` from `UnitFactionGroup("npc")`,
"AH" for a vendor of neither side; `ilvl` 0 until the item loads, laid as
999 so it is judged at any level). `NPCSpots:LayVendor` lays it, and
`Data/ForeverVendors.lua`, over `Sources.NPCS` and `Sources.ITEMS` at
login and as each is learned. Before a release, `tools/forever_vendors.py
<save>` reads only `learnedVendors` and rewrites `Data/ForeverVendors.lua`
(never by hand), the same way as the quests. Tested in
`tools/test_learnmore.lua` and `tools/test_forever_vendors.py`.

## Names in the client's language, and Show on Map

A German player asked (2026-10-28, the owner said build it from a
mockup): the upgrade quest's steps named quests and zones in English, and
Show on Map's pin was hard to see. The data stays English for every
comparison and saved text; only what is shown asks the game.
`Waypoints.ShowZone(zone)` gives a zone's name from `C_Map.GetMapInfo`
(by `Waypoints.ZONE_MAPS`) or a dungeon's from `GetRealZoneText` (by its
`Sources.DUNGEONS` key), kept per name, the English on an English client
or when the game won't say. Quest titles come from `DQ:TitleOf`.
`Finder.ShownZone`/`ShownTitle`
wrap them; `Finder:Describe(source, plain)` keeps the data's names when
`plain` (Tracking's saved text). NPC and objective item names stay the
data's. Show on Map (`Waypoints:Show`) also lays a big marker
(`MapPins:Spotlight(place, icon, name)`): a gold ring with the upgrade's
icon and its name under it, two waves going out for `WAVE_FOR` seconds
then a breathing glow (`MapPins.SpotLook`; Effects Subtle a still glow,
Off still), shown whatever "Map pins" says, gone when the game's pin is
removed (`PinStillSet`) or another place is pinned. Tested in
`tools/test_shownnames.lua`.

Forever turns the game's own pin down (a German player found nothing at
the Crossroads, 2026-10-29; the owner said do all six fixes, in every
addon), so the marker is ours every time and the game's pin is only a
bonus: `Waypoints:Show` lays the marker first (`opts.gamePin` when the
game's pin also went on), and with no game pin aims the quest arrow there
(`QuestArrow:AimAtQuest(nil, ...)`, TomTom through it) and the marker goes
when you stand within `QuestArrow.ARRIVED` of it (`MapPins:SpotlightDone`,
`MapPins.Reached`, looked at every `ARRIVE_LOOK` seconds). A zone-only
step lays it in the zone's middle as "Somewhere in ZONE" (`opts.area`,
kept until the next Show). The upgrade quest panel, the quest log tab and
a hunt's map pin all go through `Show`. `Waypoints.ZONE_MAPS` has
Forever's own zones (Mount Hyjal, Zephras Isle, Riverglades,
Shen'dralas), the same in Pets and Tradeskills. Tested in
`tools/test_showonmap.lua` and `tools/test_hunts.lua`.

## Sending vendors and quests to Blackthornes

The owner said do it (2026-10-18), as Farmer's "Sending drops to
Blackthornes" and Tradeskills' "Sending data to Blackthornes": players can
opt in to send the vendors, quests and rewards their Equipment learned
(`learnedVendors`, `learnedQuests`, and since 2026-10-20 every quest the
data lacks and `learnedDungeonQuests`, see "Quests learned in game" and
"Dungeon Quests") to his
characters, for the shipped data. Off by default (`shareData`, never
rename it), never announced: one tick box on the About page of Settings,
"Share your data with Blackthornes to improve the Equipment AddOn.", no
hover, only on North American clients (`Contribute:InRegion`,
`GetCurrentRegion` 1 or 110, else `GetCurrentRegionName` "US"), and
`/beq share on|off|log` (typed only, set straight in `ns.commands`, so it
is not in the help line or Settings' command list). Only English clients
send (names come in the client's language). `Logic/Contribute.lua`
whispers a hello (`Q<id>:<hash>`) to each name in `Contribute.RECIPIENTS`
(full names, only in code, never shown; the same seven names as Farmer's and
Tradeskills' lists, change all three together) 30 s after login and every
five minutes (the owner, 2026-10-26). Only those characters ask (`R<id>`),
one sender at a time, the next as soon as one is done (or given up after
`SYNC_TIMEOUT`), each at most every five minutes (`SYNC_GAP`, `SEND_GAP`),
and the sender answers only a recipient asking for its own id. The sender
builds and hashes its table at most every `PAYLOAD_KEEP` (`Contribute:Built`,
kept per id; the hello and the answer send the same build, so a hash a
recipient heard always matches what it then keeps). The table (`K`, `{ q, v, d }` in the saved shapes; an
older sender's has no `d`) is checked field by field (`CleanQuest`,
`CleanVendor`, `CleanDungeonQuest`: plain text, spots 0 to 100, whole
numbers in range) and kept apart on the receiver in `sharedData[id] = {
at, hash, quests, vendors, dungeons }`, each sender's newest replacing the last
(at most `MAX_SENDERS`); it never joins the receiver's own learned lists
and nothing in the windows reads it. A chat line, a sound and a screen
line say "Got 3 vendors and 5 quests from NAME." (dungeon quests counted
as quests), and `sharedDataLog`
(`/beq share log`, the newest `LOG_KEEP`) keeps who sent. Never rename
`shareDataId`, `sharedData` or `sharedDataLog`. At a release,
`tools/forever_quests.py --shared`, `tools/forever_vendors.py --shared`
and `tools/forever_dungeon_quests.py --shared` fold `sharedData` in before
the save's own records (the save is never
changed, sender ids never read as names). Never announce the fold-in.
A table is kept under `Contribute.BUDGET` bytes (the lowest quest IDs
left out first, Forever's own being the highest) and a transfer may take
up to `SYNC_TIMEOUT` (30 minutes) at Comm's pace.
`Core/Comm.lua` (prefix `BEQshare`) and `Core/Serialize.lua` are Farmer's
copies of Tradeskills' files; a fix to the wire or the serializer belongs
in all three. Tested in `tools/test_contribute.lua`,
`tools/test_forever_quests.py`, `tools/test_forever_vendors.py` and
`tools/test_forever_dungeon_quests.py`. Not
yet seen in game.

## The upgrade quest

`Logic/UpgradeQuest.lua` and `UI/QuestPanel.lua` (`/beq quest`, a setting
under Upgrade hunts): the owner asked (2026-10-04) for an optional quest for the
next upgrade with a guide to get it. Off by default (`upgradeQuest`). It
picks from `Finder:Scan()` by gain times how easy the source is, keeps that
pick until it is worn, and works out the steps live from the saved source
and the game (zone, quest log, bags). Gear tied to a reputation (`Finder.Rep`,
the item's `r` or the craft's `f`, reached or not; picks carry `rep`)
comes last (the owner asked 2026-10-08): `Choose` takes it only when nothing
else on the tab will do, and looks past the finder's short list in a slot
that reputation gear filled. Gear whose standing is not reached is never
picked; reached gear can still be followed from the finder by hand. Kept per character in
`BlackthornesEquipmentCharDB.upgradeQuest`, `.upgradeQuestTabs`, `.upgradeQuestTab`, `.upgradeQuestSkipped` and
`.upgradeQuestsDone` (never rename them). Completed quests: the finder asks
`C_QuestLog.IsQuestFlaggedCompleted` (unverified on Forever) and also
remembers hand-ins it sees (`QUEST_TURNED_IN`) in `.questsTurnedIn`; an
upgrade quest whose quest was handed in without its reward is dropped and
skipped. Quest chains (the owner asked 2026-10-04): `Sources.QUESTS` also
carries the quests before a reward quest (`p` = the quest before), and
`Finder:Chain` walks back past what is done; the upgrade quest lists them
as steps first and counts each as extra work when it picks. When something
as good or better is worn first, the quest closes with a "You already beat
this one" banner (not counted as done) and the next one is picked. On a level up the quest stays
(the owner asked 2026-10-04): `UpgradeQuest:LookForBetter` rescans for a short
while and, when an upgrade is worth 1.5 times the quest's (gain times
ease), offers it in a box on the panel (Switch, Keep current; kept past
ones are not offered again that session).
`/beq probe` lists the quest log calls it reads. Tabs (asked
2026-10-04): one quest per kind of source (Vendor, Quest, Dungeons and
Raids, Crafted) in `.upgradeQuestTabs[tab]`, the tab shown in
`.upgradeQuestTab`; `.upgradeQuest` is kept as a copy of the shown tab's
quest, and a quest saved there before the tabs is read once onto its tab.
The panel wears the Titanforged plate and close gem (the close gem turns
the quest off). A plain click on a finder row (asked 2026-10-06, a player's
request) follows that upgrade: `UpgradeQuest:Follow` puts it on its source's
tab, shows that tab and turns the quest on; `UpgradeQuest.CanFollow` says why
not for gear that waits on a reputation, a level or another player's craft.
Right-click still tracks and Alt-click still pins. Settings has the quest's Open and Ignored; Ignore, Switch and the tab are on the panel and typed (the owner, 2026-10-15).
Quests that start from an item (the owner asked 2026-10-08; naming
only the item did not help): `Data/QuestStarts.lua`
(`Sources.STARTS`), generated by `tools/make_quest_starts.py <spawn database>
[Farmer]` after `make_sources.py`, never by hand, lists for each such
quest the mobs, objects, dungeon bosses or vendors with the item, Farmer's
Forever drops first, each with a real spawn spot; `UpgradeQuest.Starter`
reads it and the steps say "Get X from Mob (level, rare) in Zone (x, y)",
then "Right-click X in your bags". Rerun it with `forever_drops.py`.
Where a quest is done and handed in (the owner asked 2026-10-08, when the
arrow sent him back to The Ravaged Caravan's giver): `Data/QuestEnds.lua`
(`Sources.ENDS`), generated by `tools/make_quest_ends.py <spawn database>
[Farmer]` the same way and rerun with it, gives each quest's hand-in NPC or
object and one objective place (a mob, an object, or where an objective
item drops, Forever's drops first), real spawns in the quest's own zone
first. `UpgradeQuest.Ender` reads it: a quest in the log points at its
objective, else its hand-in, and the hand-in once it is ready, never at
its giver; with nothing known it has no place.
A quest with several objectives carries a place for each (`m` beside `o`,
2026-10-19, after the arrow stayed on Logging Rope once Warsong Supplies
had it): `UpgradeQuest.OpenGoal` reads the log's objectives
(`LogObjectives`, `QuestLog:Find`) and picks the first place whose item or
mob name a line marked done does not name, so the step, arrow and pin move
on; a line it can't match (another language) counts as not done. The
quest log tab's `QuestLog.Place` uses the same. An item objective prefers
a source in the quest's own zone, Forever's before Classic's. Tested in
`tools/test_questobjectives.lua`.
Items traded for a quest item (the owner asked 2026-11-24, Warsong Boots):
`UpgradeQuest.TRADES[questID]` is a hand-checked list of quest items a
person gives only for another item (Pixel gives the Warsong Saw Blades
for a Deadly Blunderbuss, her quest 6581). The data has no list of what a
side quest asks for, so a quest like it takes one line there. Each entry
joins the quest's places last (`Ender`, "bring a X to Pixel ... for the
Warsong Saw Blades"), and `UpgradeQuest:TradeStep` adds a step to get the
item: make it when the recipe is known (`Crafts.ITEMS`, `Crafting:Knows`),
else buy it or ask the crafter (`CRAFTERS` by skill line), with the
auction price as its note. That step is `aside`: never the step to do now,
never marking the steps before it done. Done once the item or the quest
item is in hand. Tested in `tools/test_questobjectives.lua`.
A hand-in step whose quest is ready (`QuestReady`) carries `turnIn`, and
the panel then shows the game's yellow ? (`ActiveQuestIcon`) on that step
and in its header instead of the ! (the owner asked 2026-10-10), read on
the same debounced quest log refresh as the steps.
Closing and bringing it back (the owner asked 2026-10-13):
`UpgradeQuest:TurnOn`, `:TurnOff` and `:Toggle` are the one way to do
either, its quests always kept. The panel's close gem says how to bring it
back (`QuestPanel:ExplainClose`, a hook, so the shared Titanforged file is
untouched), the gear window's header has an Upgrade quest button (green
while it is up, `UI:OnUpgradeQuestToggled`), and Shift-click on the
minimap button toggles it. Tested in `tools/test_questtoggle.lua`.
Quests a giver leaves out (a player's report, 2026-11-13: Deathguard
Burgess showed a level 6 Undead nothing, though Classic's data has him
give Proof of Demise): when a giver's window opens (`GOSSIP_SHOW`,
`QUEST_GREETING`, or a lone `QUEST_DETAIL` not picked from a list in the
last `PICKED_FROM_LIST` seconds) and the first quest of a tab's chain
(`Finder:FirstPickup`) is from that giver by name, should show
(`UpgradeQuest.ShouldOffer`: level reached, not grey, not in the log or
done) and is not offered, `UpgradeQuest:OnGiverWindow` notes it per
character in `BlackthornesEquipmentCharDB.questsNotOffered[questID] =
level` (never rename it). At that level the finder leaves it out
(`Finder:NotOffered`) and the tab lets it go without skipping it; a new
level or any hand-in asks again. No new words. Tested in
`tools/test_questnotoffered.lua`.
Ignore (the owner asked 2026-10-08) is the old Skip renamed: the same
`.upgradeQuestSkipped` list, never offered again until restored.
`UI/IgnoredWindow.lua` (Settings > Upgrade quest > Ignored, `/beq quest
ignored`) lists it with Restore on each (`UpgradeQuest:Restore`) and Restore
all (`RestoreAll`, `/beq quest restore`); `skip` and `reset` still work.

The quest arrow (the owner asked 2026-10-08 for Farmer's goal arrow here):
`Logic/QuestArrow.lua` and `UI/QuestArrow.lua` are Farmer's
`Logic/Arrow.lua` and `UI/Arrow.lua` brought over as a copy (no call into
Farmer), and `tools/make_arrow_art.py` is Farmer's tool, drawing the same
`Media/Arrow/*.tga`. It follows the quest on the tab shown and points at
the places its steps carry (`UpgradeQuest:Steps`), from the step to do now
on, a spot beating a zone-only step for the same zone; a zone with no spot
gets its middle, labelled so; it never makes up a coordinate. Off by default
(`questArrow`, account wide; spot `questArrowX`/`questArrowY`); the panel's
Arrow button, a click on a step with a place (`QuestArrow:Aim`), `/beq
arrow` and a Settings row turn it on. A fix to the dial in one addon belongs
in the other. `/beq arrow check` reports the calls it
reads (`GetWorldPosFromMapPos`, `GetMapWorldSize`, `GetPlayerFacing`).
Pets has the same dial (its beast arrow).

The dial lies back like a compass on the ground (the owner picked it
2026-10-13 from `previews/arrow-3d/` in the project files). A tilted view
cannot be turned with SetRotation, so `tools/make_arrow_art.py` (numpy)
draws `Ring.tga` once and the blade with its shadow at 64 headings in
`Blade.tga` (8 a row, frame 0 straight ahead, then anticlockwise), its
glow in `BladeGlow.tga`; the dial shows the nearest frame with
SetTexCoord (`ArrowUI.FrameFor`), only when the frame changes. The blade
carries its own gold, so only its glow is tinted.

The slim pill (the owner picked "A. Slim Pill" 2026-11-25 from
`Docs/mockups/arrow-redesign/index.html` in the project files, in place of
the dial above, in all five addons): one thin dark glass pill, 26 tall at
100% Arrow Size and 140 to 300 wide by its words (taller only when a long
name wraps), a gold hairline edge, a round dark well at the left end, the
red close gem inside the right end. The name on top in gilt, the distance
under it in white; the place and note lines are gone. The chevron is flat,
so it turns with SetRotation in 180 steps (`ArrowUI.FrameFor`, `TURNS`),
touched only on a new step. There: a green check in the well, the edge and
rim green, "You're there". Can't point (a boat, a Hearthstone, far away):
a gold dot that pulses on Full only, and the second line says "Step N of
M" (`ArrowUI.StepText`) on a trip. `make_arrow_art.py` now draws
`Pill`/`PillEdge` (white, three slices), `Well`, `WellEdge` (white),
`Chevron`, `ChevronGlow` (white), `Dot` (white) and `Check`; Ring, Blade
and BladeGlow are gone, and the step box's small dial (`UI/TravelCard.lua`)
uses the same Well, Chevron and Dot. `ArrowUI.dial` is the pill itself, so
the step box hangs under it. No clicks, no hover card, as before. The
build code is the same in all five arrow files apart from names.

TomTom (a player asked, the owner agreed 2026-10-09, then asked for it in
every addon with an arrow): with TomTom installed, each arrow hands its
place to TomTom (`Logic/TomTom.lua` in Farmer, Equipment and Pets, read
through `_G.TomTom:AddWaypoint`/`RemoveWaypoint` inside a pcall, waypoints
never persistent). "Use TomTom" (`useTomTom`, account wide, on unless
unticked; `arrow tomtom` on each addon's command) hides the dial while
TomTom shows the way, and the waypoint goes whenever the dial would hide,
so the one-arrow rule holds. The files are the same apart from names
(Farmer's reads the goal arrow's `x`/`y`, the others `mx`/`my`); a fix to
one belongs in all three.

The dial takes no clicks and shows no hover text (the owner,
2026-10-23: the clicks confused players): drag moves it, the red gem
closes it, and nothing else. Never add a click or tooltip to it again
unasked; the same in every addon with an arrow.

Arrow Size (the owner, 2026-10-26, in every addon with an arrow): "Arrow
Size:" under "Guide Me:" picks 50%, 75% or 100% for the whole dial,
plate and words (`ArrowUI.SIZES`, `Scale`, `Size`, `SetSize`; `questArrowSize`,
account wide, nil for 100, never rename it). The saved spot is kept in
the screen's own units (stored times the scale), so a new size keeps the
arrow where it was. No hover. Tested in `tools/test_arrowsize.lua`. A fix
belongs in all five.

Only one Blackthornes arrow is on screen at a time (the owner asked
2026-10-08): Farmer's goal arrow, Equipment's quest arrow and Pets' beast
arrow agree through one global table, `_G.BlackthornesArrows`
(`wants[addon]` while that arrow has something to show, `claims[addon]` the
`GetTime()` it was last turned on or aimed). The one wanting to show with
the latest claim is drawn; the others wait hidden. The lines are the same
in each dial's file (`ArrowUI:Claim`, `ArrowUI.Wins`); a change to them
belongs in all three.

## The way there (arrows across zones and the sea)

The owner said build it (2026-10-21, from a mockup) in every addon with an
arrow: a quest arrow aimed at a place in another zone or on the other
continent leads the way step by step (flights this character knows, the
boats and zeppelins of its side, its Hearthstone, walks through the zones
between) instead of pointing straight over mountains and sea. On unless
unticked: "Guide Me:" on the Upgrade quest page (`arrowRoute`, account wide,
never rename it) and `/beq arrow route [on|off]`. `Logic/Travel.lua`,
`Data/Travel.lua`, `Data/TravelZones.lua`, `UI/TravelCard.lua`,
`UI/TravelMap.lua`, `Media/Frame/TravelDot.tga`, `tools/make_travel.py`
and `tools/make_travel_zones.py` are Farmer's files, the same in every
addon (a fix to one belongs in all; Farmer's `CLAUDE.md` has the details).
What differs is `ns.TravelHost` at the end of `Logic/QuestArrow.lua`;
`QuestArrow:TripState` turns a trip into the dial's words and gives
`trip.point` its `mx`/`my`, which TomTom gets (`TomTomLink.Point`). Every
copy reads the flights, crossings and Hearthstone spot the others saved
(`travelFlights`, `travelCrossings`, `travelHearth`, never renamed).
Tested in `tools/test_travel.lua`.

Tabs follow the gear window's boxes (the owner said build it 2026-11-17,
from a mockup): a source tab whose boxes are all unticked in Where to get
upgrades (`finderSourcesOff`) is left out of the panel and the rest
widen (`UpgradeQuest:TabShown`; Dungeons and Raids stays
while Dungeons or Raids is ticked). The Quest log tab always stays. A
picked tab left out gives way to the first one shown (`UpgradeQuest:Tab`,
saved by `WindowFiltersChanged`). With every box unticked every tab shows.
`QuestPanel:LayoutTabs` lays out only the tabs shown, and `FillTabs` lays
the row out again only when one came or went. Tested in
`tools/test_questtabs.lua`.

The dial rests while you stand still (the owner saw memory climb while idle
in town, 2026-11-23). Each read of the dial makes new tables, 33 a second.
While `IsPlayerMoving()` says no, `GetPlayerFacing()` is the same as at the
last read and that read changed nothing on the dial (`ArrowUI:Quiet`,
`settled`, `aimFrame` for a swing still under way), it is read only every
`REST_STEP` (0.5 s). A client that won't say keeps up every step. In
Farmer's `UI/Arrow.lua`, Equipment's `UI/QuestArrow.lua`, Pets'
`UI/BeastArrow.lua` and Tradeskills' `UI/WayArrow.lua`; a fix to one
belongs in all four. Strings cost nothing here: Lua 5.1 keeps one copy of
each, so text that comes out the same each tick makes no garbage.

## Dungeon Quests

The owner said build it (2026-10-20, from a mockup): every quest done
inside a dungeon or raid, and which this character has done.
`Data/DungeonQuests.lua` (`ns.DUNGEON_QUESTS[questID] = { dungeon key,
title, min, level, side, classes, giver, zone, x, y, reward, prev }`, and
`ns.FOREVER_DUNGEON_PLACES` from `forever_drops.py`'s `FOREVER_DUNGEONS`)
is written by `tools/make_dungeon_quests.py <world database> <spawn database>
--tables <tables folder>`, never by hand: Classic's quests filed under a
dungeon's zone (AreaTable's ContinentID is the instance) or whose
objectives are inside one, kept only when the Forever client's QuestV2
table has them. The tables hold IDs only, no names, so Forever's own
dungeon quests are learned in game (`Logic/DungeonQuests.lua`,
`DQ:LearnLog`): a quest in the log under a heading naming a dungeon, or
accepted while inside one, is kept account wide in
`learnedDungeonQuests[questID]`. At each release
`tools/forever_dungeon_quests.py --tables <tables folder> --cache
<questcache.wdb> [save]` folds them into `Data/ForeverDungeonQuests.lua`
(`ns.FOREVER_DUNGEON_QUESTS`, the same row shape; never by hand), so every
player gets them: from the game's English quest cache on the owner's PC
(`Cache\WDB\enUS\questcache.wdb` beside `WTF`, read only: ID, title,
levels, the area it is filed under, which counts when AreaTable puts it
inside a dungeon the addon knows, and the quest after it), and from
`learnedDungeonQuests` in his account save (side, giver, spot). Never
commit the cache or name it in public. `DQ:All` reads Classic's, then the
shipped Forever ones, then what this account learned (which fills in a
shipped quest's giver). Tested in `tools/test_forever_dungeon_quests.py`. Other authors' Forever quest pages may be
read as a checklist only, never copied into the data or named.
Status is Done (`Finder:QuestDone`), In Log or To Do. `UI/DungeonQuestsWindow.lua`
(`/beq dungeons`, the gear window's Dungeon Quests tab, Settings >
Upgrade quest) lists the dungeons and the picked one's quests; Follow aims
the quest arrow, Show the Way the game's map pin. Saved, account wide,
never rename them: `learnedDungeonQuests`, `dungeonQuestsHideDone` (off
unless ticked), `dungeonQuestsMyLevel` (read by nothing now, left as saved),
`dungeonQuestsPick` and the window's `dungeonQuestsPoint`,
`dungeonQuestsRelPoint`, `dungeonQuestsX`, `dungeonQuestsY`. `/beq probe`
has a "dungeon quests" line. Tested in `tools/test_dungeonquests.lua` and
`tools/test_make_dungeon_quests.py`.

A save's or a sender's lowest level is the level of the character who took
the quest (`rec.min` in Logic/QuestLearn.lua), so `merge(old, new,
taken=True)` lets it bring a row's lowest level down, never up, and never
past the quest's own level. The 2026-12-06 refresh wrote those levels over
the client's on 56 rows; nine then never showed with My Level Only. They
were put back from the commit before it (2026-12-07), and
`tools/test_dungeonquests.lua` checks every shipped quest shows at some
level.

Names and doors from the game (the owner picked them, 2026-10-22): a
quest's row and the arrow show the game's own title
(`DQ:TitleOf`: `C_QuestLog.GetTitleForQuestID`, kept for the session,
else the data's; one the game has not loaded is asked for once with
`RequestLoadQuestByID`, and `QUEST_DATA_LOAD_RESULT` redraws a shown
window). Sorting still uses the data's title. `Logic/DungeonDoors.lua`
learns where each door stands: the spot outside, noted on zone changes,
as a loading screen starts and every `NOTE_EVERY` seconds (`Doors:Note`,
on the zone's own map; the loading screen alone kept nothing on Forever,
2026-10-23), is kept when `PLAYER_ENTERING_WORLD`, or a look again
`RETRIES` seconds later, finds a dungeon the addon knows
(`DQ.Inside`), account wide in `dungeonDoors[key].spots` (at most
`KEEP`; never rename it). A spot counts only in the door zone the data
names, or, with none named, once two agree (`NEAR`), so a hearth or a
summon is never taken for a door. `DungeonDoors:Fill` lays it on the
upgrade quest's door places (a dungeon drop, a boss that starts or ends
a quest), which were a zone's middle. `/beq probe` has "quest names" and
"dungeon doors" lines. Nothing new is shown to players in words. Before
any walk in, the door comes from `Data/DungeonDoorSpots.lua`
(`ns.DUNGEON_DOOR_SPOTS[key] = { zone, x, y }`, `DungeonDoors.Shipped`),
written by `tools/make_dungeon_doors.py <tables folder> --build <build>`
from the Forever client's game tables (Map's entrance spot, AreaPOI's
label first, UiMapAssignment for the zone map); never by hand, rerun when
the tables are pulled again. A spot is kept only in the door's own zone
(Blackrock Mountain's in Searing Gorge, else Burning Steppes, and a
shipped spot brings its zone to `Fill`). A walked-in spot always wins.
Tested in `tools/test_dungeonquests.lua` and
`tools/test_make_dungeon_doors.py`.

Boss drops on the tooltip (the owner approved the words, 2026-10-22):
"Drops from BOSS in DUNGEON" under the item's other lines
(`Tooltip.DropLine`: Forever's own drop with the best rate from
`Sources.FOREVER`, else the Classic boss most likely to drop it from the
item's `d`, the dungeon named by `DQ.Dungeon`). "Boss Drops:" on the
Gear page, Off, Shift or Always (`dropsTooltip`, on unless unticked,
never rename it; Shift key "drops"). Tested in `tools/test_tooltip.lua`.
Taken off tooltips 2026-11-29: see "Better or worse at the tooltip's bottom".

Dungeon Loot (the owner said build it, 2026-10-22, from a mockup whose
words he approved): what each dungeon's bosses drop, upgrades marked.
`Logic/DungeonLoot.lua` lays a dungeon's drops out once, when its list is
first asked for (`DungeonLoot:Drops`, Classic's from each item's `d`, Forever's own from
`Sources.FOREVER`, which wins) and judges each piece through the finder's
kept verdicts (`Finder:JudgeOnce`, `Compare.WearableUpgrade`), asking the
server for items not loaded (`ASK` a list). `UI/DungeonLootWindow.lua`
(`/beq loot`, the gear window's Dungeon Loot tab, Settings > Upgrade
quest) lists the dungeons for this side on the left; the picked one shows
its door and levels, Armor: and Stat: chips (cloth, leather and mail chips
leave out other body armor only), Upgrades Only, sortable ITEM, SLOT,
BOSS, GAIN heads (a third click is best first), "N shown. M are upgrades
for you.", Follow (the quest arrow to the door, `DungeonDoors` spot when
learned) and Show the Way (the map pin). Chips, the tick box and the sort
last the session. Saved, account wide, never rename them:
`dungeonLootPick`, `dungeonLootScale`, `dungeonLootPoint`,
`dungeonLootRelPoint`, `dungeonLootX`, `dungeonLootY`. Tested in
`tools/test_dungeonloot.lua`.

Every Forever boss in Dungeon Loot (the owner said yes, 2026-10-28):
`Data/ForeverBosses.lua` (`ns.FOREVER_BOSSES[key] = { name, ... }` in the
game's order, by `FOREVER_DUNGEON_PLACES`' key) is written by
`tools/make_forever_bosses.py <tables folder> --build <build>` from the
Forever client's DungeonEncounter table (normal difficulty, test bosses
left out); never by hand, rerun when the tables are pulled again. A name
the game shows otherwise in play goes in its `RENAMES` (Infurnus is
Magmatus). `DL:Dungeons` lists a Forever dungeon with bosses but no drops
seen, and with no chip or Upgrades Only picked `DL:Rows` adds a row for
each boss no drop names yet (`bossOnly`, after the loot in the game's
order, matched by `DL.BossKey`), shown with a dim skull and "Loot not
seen yet"; the foot counts only the loot (`shown`). Tested in
`tools/test_dungeonloot.lua` and `tools/test_make_forever_bosses.py`.

## The upgrade quest cards

The owner said build it (2026-11-13, from the upgrade quest mockups, cards
A to J; his yes approved their words). Every piece reads only what
`UpgradeQuest` already kept for the finder's last scan (kept per
`finder.latest`), so a redraw works nothing out and nothing is scanned.

- On the panel (`UI/QuestPanelMore.lua`, built and placed by
  `UI/QuestPanel.lua`): Your Gear with its rating Poor, Fair, Good or Great
  and how many upgrades wait (I, `UpgradeQuest:GearRating`,
  `UpgradeQuest.RATINGS`); why this one was picked (A, `UpgradeQuest.Why`
  gives "biggest", "easiest" or "mix", kept on the quest as `why`;
  `WhyText` adds the zones away, "You picked this one" for a followed one);
  what it asks of you as chips (C, `UpgradeQuest:Chips`: level, dungeon,
  chain, standing, each green once met); Also good with the next picks on
  the tab, a click switches (E); the Options count "Filters on:" (B) and
  the Ignored and Done foot (G).
- How You Gear Up (D): Anything, Quick and Close, No Dungeons, Dungeons
  Please, Vendors First (`UpgradeQuest.STYLES`, `:Style`, `:Sets`,
  `:SetStyle`, `StyleLines`). A style only ticks the boxes the panel has
  (This Zone Only, Solo Quests Only), puts a tab first, or is read where
  the quest picks ("easy", "noDungeon"); unticking a box it needs reads
  Anything again (`BoxChanged`). Saved account wide as `upgradeQuestStyle`
  (nil for Anything, the default; never rename it). A drop-down in the
  panel's Options and "How You Gear Up:" on the Upgrade quest page of
  Settings (`controls.questStyle`, its hover "This sets: ...").
- Upgrade Done! (F, `UI/UpgradeDone.lua`): when the quest's gear goes on, a
  gold plaque rises near the top of the screen with the item and its gain,
  sparks fly and "Done: N" ticks up; a click puts it away, else it fades
  after `HOLD`. Effects Full shows it all, Subtle no sparks or rise, Off the
  plaque alone; the chime asks `ns.Muted()`. Nothing saved.
- The map marker (H): `MapPins:Spotlight` keeps the quest ID; left-click
  aims the quest arrow there, right-click opens the quest
  (`MapPins:SpotClick`, `SpotTip`).
- The quest log tab (J): a quest whose reward is an upgrade shows "+6% Head"
  in green on its row (`UpgradeQuest:RewardMark`, `QuestLogUI.MarkText`;
  an empty slot shows the slot name alone).

Tested in `tools/test_upgradecards.lua` and `tools/test_upgradequest.lua`.


## The Quest log tab

The owner asked (2026-10-10) for the game's quest tracker inside the
upgrade quest panel, picked the mockup
(`previews/equipment-quest-log-tab-mockup.png` in the project files) and
the wider panel: `QuestPanel.WIDTH` is 384 (was 340) so a fifth tab fits. `Logic/QuestLog.lua` reads the log
(retail `C_QuestLog` calls first, classic ones after, all in a pcall) and
does the actions: track, share, abandon (only through the game's own
`ABANDON_QUEST` box), open in the log, show on map, aim the arrow
(`QuestArrow:AimAtQuest`, a quest log quest the arrow follows until a step
is aimed at, the next tab is picked, or the quest leaves the
log). `UI/QuestLogTab.lua` draws it. The tab is not one of
`UpgradeQuest.TABS`: it shows while the character's `questLogTab` is set,
and `UpgradeQuest:SelectTab` clears it. Folded zones are per character in
`questLogFolded`; "Tracked only" (`questLogTrackedOnly`) and "Hide the
game's quest tracker" (`hideQuestTracker`, hidden only while the panel is
up) are account wide and off by default. Never rename them.

The game's tracker is never moved, re-parented, hidden or shown: while
the setting is on it is made see-through and its lines stop taking the
mouse (`ns.Veil:Cover`, `UI/Veil.lua`), caught again 0.2 s after a burst
of quest events, and put back as it was when the panel closes; a
protected line waits for combat to end. Quest item buttons are secure buttons parented to
UIParent and placed over their row by screen position (Pets' Feed button
does the same), so the panel stays free to move and close in combat; in
combat a button whose row moved fades (alpha 0) until
`PLAYER_REGEN_ENABLED` puts it back; a faded button shows no tooltip but
can still be clicked until the fight ends, since nothing insecure can
hide it then. Quest events only mark the log stale;
it is read once, 0.2 s later, and only while the tab shows, and rows are
filled again only when their key (title, objectives, tracked, item) changed.
The probe (2026-10-10) found the C_QuestLog calls on Forever and none of
the classic globals, so the tab reads the retail way (see
`docs/FOREVER_API_FINDINGS.md`); the tab itself.

The step to do now (the owner asked 2026-10-13): when it is a quest in the
log (a chain quest's or the reward quest's Complete or Hand in step,
`step.questID`), `UpgradeQuest:Steps` reads that one quest
(`QuestLog:Find`, by `GetLogIndexForQuestID`, else by reading the log)
into `step.progress`, and the panel shows it as the tracker does
(`QuestPanel:FillProgress`): a tick box that tracks it, its title (a click
opens it in the quest log, shift-click links it) and its objectives with
their counts (`QuestLog.ObjectiveLines`, shared with the tab). The counts
are in `UpgradeQuest:Shows`, so the debounced quest log update draws the
panel again only when one moves. Tested in `tools/test_questprogress.lua`.


"Current step only" (the owner asked 2026-10-13): a tick box on the panel
beside "Change on a new zone", and "Steps shown" on the Upgrade quest page
of Settings (`upgradeQuestStepOnly`, account wide, off unless ticked, never
rename it; `UpgradeQuest:StepOnly`/`SetStepOnly`). Ticked, `FillBody` lays
out only the step to do now (the last when none is left), the item row and
buttons stay, and the panel shrinks to fit. It only redraws the panel and
Settings, never scans. Tested in `tools/test_queststeponly.lua`.

## Class training

The owner said build it (2026-10-13), in Equipment and Butler: which class
spells the character (and the other characters) can train now and soon,
and what they cost. `Logic/ClassTraining.lua`, `Data/ClassSpells.lua` and
`tools/make_class_spells.py` are the same files in both addons (a fix to
one belongs in both); neither calls the other for it. The data is
generated from the Forever client's game tables (`make_class_spells.py
<tables folder> --build <build>`; never edit it by hand, never commit the
tables): each class's trainable spells with level, rank, races and the rank
before. With `--prices <Classic world database dump> --learn <a Classic
client's SpellEffect table>` it also writes `CLASS_SPELL_PRICES`,
Classic's trainer prices (the full price where Classic had a discount),
which stand in until a trainer shows its own (`ClassTraining.PriceOf`,
`spell.guess`). Real prices, which spells no trainer teaches and where the trainer
stands are kept the first time a class trainer's window opens, account
wide, in `classTrainingData` (never rename it). "Class training" on the
Gear page (`classTraining`, on unless unticked, never rename it) and `/beq
training [on|off]`.

Here it is the gear window's Training button ("Training (4)" while spells
wait) and `UI/TrainingDrawer.lua`, a drawer against the window's right
edge (left open in `trainingDrawer`): READY NOW and AT LEVEL N with each
spell's cost, WEAPON SKILLS for untrained weapon upgrades in the bags
(`UI.untrained`, a click shows the weapon master), and the other
characters' on this realm and side (`ClassTraining.SameSide`: each note
keeps its `realm` and `faction`, an older one takes them from
`characterGear` or Tradeskills' `Holdings`, else it waits until that
character logs in; a player saw the other side's, 2026-10-18). Once both
are known they are kept for the session (`keptSides`, 2026-12-25), so
`Holdings` is not read on every draw. The drawer wears the gold rim and red close gem (`Titanforged:Dress` with no plate; the owner, 2026-10-27). Show the way aims the quest arrow at the class trainer
(`ClassTraining.Guide` = `TrainingDrawer.Guide`). Tested in
`tools/test_classtraining.lua`.
A spell is known when the client says so, when a class trainer showed it
as learned (kept by GUID in `classTrainingData.learned`, never rename it),
or when a higher rank of the same name is known (the data skips a rank now
and then; a player was told to train spells known a long time,
2026-10-19). A trainer line in another language matches by name and the
rank's number.
Starter trainers stop early (a level 8 warlock was sent to Northshire's,
which teaches nothing past 6, 2026-11-14): a trainer's window keeps
`teaches`, the highest level it lists, and `CT:Nearest` passes by one
that can't teach the highest level ready (`CT:NeedLevel`); an old record
without it in a starting valley (`CT.STARTER_AREAS`) counts as teaching
to `STARTER_TEACHES` (6). With none far enough, Show the way says the
ones seen teach only up to level N. A trainer that stops early no longer
marks later spells as taught by no trainer, also when it lists a spell or
two for later: nothing past the highest level it lists is marked
(2026-12-25). The read turns on the trainer's Available filter as well as
its Unavailable one, since a hidden spell would be marked too. Tested in
`tools/test_classtraining.lua` and `tools/test_trainerlist.lua`.
Skipping a spell (a player asked, the owner said build it,
2026-10-22): right-click a spell in Equipment's Training drawer to skip
it, and again to bring it back. Kept account wide in
`classTrainingData.skipped[guid][spellID] = time` (minus the time when
brought back; never rename it); the newest change wins between
Equipment's and Butler's saves (`CT.SISTERS`). A skipped spell leaves the
plan, Train all and the gold goal. Tested in
`tools/test_classtraining.lua`.

Skips by spell line (a player asked, the owner said yes from a mockup,
2026-12-06): a skip now covers every rank, now and later. Kept as
`classTrainingData.skippedLines[guid][first rank's ID] = time` (never
rename), the first rank found by walking the rank before back and by name
past a gap in the data (`CT.LinesOf`, `CT:LineOf`). Each addon tells the
other through `KeepLineSkip` and reads it through `OwnLineSkips`, inside a
pcall (change both repos together). Old one-rank records in `skipped`
still count; `SetLineSkipped(id, false)` clears them for that line.
`CT:ByLine(spells)` and `CT:SkippedLines()` give one entry a spell, by its
name. Butler: a right-click on the Train row or the "At level N" row opens
"Skip a Spell" (`UI:ShowSpellMenu`, its own frame), with "Skipped:" and
Bring Back; the Gold page has "Skipped Spells:" rows under Training in
Jobs, hidden when none. Equipment: the Training tab's right-click skips the
whole spell (`SetLineSkipped`).

## What Farmer calls here

Farmer's XP bar (2026-10-13) reads class training for its level-up cheer,
inside a pcall, read only, after Butler's copy when Butler is loaded:

```lua
_G.BlackthornesEquipment.ClassTraining:IsOn()
_G.BlackthornesEquipment.ClassTraining:Plan()   -- ready, cost, unknown
```

Keep these names and fields stable (they are the shared
`Logic/ClassTraining.lua`'s, so Butler's too); if one has to change,
change Farmer's XP bar in the same breath.

## Put it on, and Take the reward

The owner's goal (2026-10-11): the addons should do the work for the
player. `Logic/Wear.lua` puts an upgrade on in one click: the upgrade
banner's **Put it on** button (`UI/Toast.lua`, which wears the gold rim and
red close gem with no plate since 2026-10-27, its buttons in a row below
the text; shown when the banner was
made with `wear = true` and `Wear:Can` says yes) and a click on the gear
window's best-in-bags cell. `Wear:Can` checks combat, that the client has
`C_Item.EquipItemByName` or `EquipItemByName`, that the item is still in
the bags (`Wear.Find`, bags 0 to 4) and that `Compare:JudgeCarried` still
calls it a wearable upgrade; the slot it was judged for is passed on, so a
ring goes over the weaker one. Gear that binds when worn still shows the
game's own box. On the hand-in page a **Take** button under the quest
window (`QuestRewards:UpdateTake`, our own button on UIParent placed by
screen position, never on the quest frame) names the biggest upgrade, or
with none what sells for the most, and calls `GetQuestReward(choice)`.
"Take reward button" in Settings (`rewardButton`, account wide, on unless
unticked; never rename it). `/beq probe` lists the calls.


Put on upgrades (the owner asked 2026-10-15): with "Put on upgrades"
ticked (`autoEquip`, account wide, off unless ticked, never rename it;
Settings > Gear, `/beq autoequip [on|off]`), an upgrade that
`UpgradeChat:Consider` finds new in the bags goes on through `Wear:Auto`,
the same `Wear:Can` as Put it on. Held back to the usual line and banner
(`Wear:HoldBack`): gear not soulbound that would bind when worn (bind type
not 0), gear a Farmer goal names (`Goals:Find`) and gear Tradeskills'
`Butler:Advise` says a queued craft needs (`need` or `mailTo`), all read in
a pcall. Never in a fight (waits for `PLAYER_REGEN_ENABLED`); one piece at
a time, each judged again once the one before is worn (`Wear.SETTLE`), and
a piece the game would not put on falls back to the banner. A What's New
card (`autoEquip`) offers to turn it on once. Tested in
`tools/test_autoequip.lua`.

The chat line (`upgradeChat`) and the banner (`upgradeToast`) each have
their own switch (2026-12-25). `UpgradeChat:ScanNow` looks for new upgrades
when either is on or Put On Upgrades is (`UpgradeChat:Wanted`); chat lines
go through `UpgradeChat:Say` and the banner through `Toast:Show`, which each
ask their own switch. Tested in `tools/test_upgradebanneralone.lua`.

The banner can be dragged (a player asked, the owner said build it,
2026-11-05): it is no guarded button, so it moves in a fight too. Its top
left is kept per character in `BlackthornesEquipmentCharDB.toastSpot`
(`{ left, top }` on UIParent, never rename it; `Toast:Place`, `SaveSpot`),
right-click puts it back at the top middle (`ResetSpot`), and the mouse
going up at the end of a drag never opens the finder (`droppedAt`). Hover
line "Drag to move it. Right-click to put it back." Tested in
`tools/test_toastspot.lua`.

## Sell coins in the bags

The owner asked (2026-10-10) for a gold coin on bag gear worth selling:
`BagIcons:Sells` puts the quest reward coin's look on gear judged and found
no upgrade, now or later (`Compare:JudgeCarried`), that a vendor pays for
(`Items:SellPrice`, kept per link): white gear, and soulbound green or
better gear when the character cannot disenchant (`BagIcons:CanDisenchant`:
the Disenchant spell, the profession list or classic's skill list, kept
until a skill or spell event). Greys, shirts, tabards, fishing poles and
gathering or profession tools (`BagIcons.IsTool`: known tool IDs, and gear
whose tooltip adds to Mining, Skinning, Herbalism or Fishing; the owner
asked 2026-10-10) get none. "Sell coins" in Settings (`bagSellCoins`, account wide, on unless
unticked).

A second copy of the one-hander held in one hand (2026-11-22): its link is
the worn one's, so `Judge` said "equipped" and a white copy got the coin
and no arrow. `Compare:JudgeCarried` now judges it for the other hand
(`Judge(link, otherHand)`), as it does a ring or trinket, where the
character holds two weapons and the weapon is not unique. Tested in
`tools/test_secondweapon.lua`.

## The controller bag button (taken out)

Forever's beta client drew a controller bag button (`GamepadBackpackButton`)
over the combined backpack's sort button, and Equipment veiled it from 0.16.0
("Hide Controller Bag Button:", `hideGamepadBag`). The owner had it taken out
(2026-11-13): it was only for that beta bug. `hideGamepadBag` stays in
players' saves, unread; never rename it or reuse the name.

Why never Hide or Show (0.18.0, 2026-10-10): calling them on a game frame
runs the game's OnHide/OnShow code as this addon. The tracker and the bag
bar are Edit Mode frames, so the taint stayed in Edit Mode's layout and its
next update read auras as Equipment: "GetAuraDataByIndex(): Auras cannot
be accessed when secret while tainted by 'Blackthornes_Equipment'". Calling
the game's update functions (`ObjectiveTracker_Update`) does the same. To
put a game frame out of sight, use `ns.Veil`: SetAlpha and the mouse calls
run no game code. The same holds in every addon.

## Best Armor Only

A player-facing choice the owner asked for (2026-10-18): a character that
wears a heavier armor can stop being offered lighter kinds. "Best Armor
Only:" on the Gear page under JUDGING GEAR, kept per character in
`BlackthornesEquipmentCharDB.bestArmorOnly` (off unless ticked, never
rename it; `Compare.BestArmorOnly`, `Compare:SetBestArmorOnly`). Ticked,
`Compare:Judge` answers "cantuse" with `lighterArmor` (no tooltip line) for
cloth, leather or mail lighter than `Weights:IsLighterArmor` allows: the
heaviest kind open at the character's level, where a kind learned later
(plate or mail at 40) counts in a slot only once that slot holds a piece
of it (`Weights.WornArmorRank(slots)`, the owner 2026-10-18), so a warrior
past 40 still sees mail for every slot plate has not replaced yet.
Cloaks, rings, necks, trinkets, shields and weapons are never touched.
Everything that judges through `Judge` follows (arrows, gear window,
finder, quest rewards, Butler, Tradeskills' arrows); an upgrade quest
picked for lighter armor is let go quietly (`UpgradeQuest:LighterArmor`).
Alts keep `Weights:IsBestArmor` as before. Tested in
`tools/test_bestarmor.lua`.

## Mail and plate from 38

The owner (2026-10-24): Butler kept chain for a level 12 hunter as "an
upgrade at a later level". A body armor kind the class learns later (mail
or plate at 40, `Weights:CanUse`'s level) is now "cantuse" with
`laterArmor` (no tooltip line) until the character is within
`Compare.LATER_ARMOR_WITHIN` (2) levels of it, so from 38 it is an upgrade
for later as before. `Alts:Judge` uses the same rule by the alt's level.
Gear that only needs a higher item level is untouched. Tested in
`tools/test_laterarmor.lua`.

## Gear for other classes only

A player's report (2026-10-22): a druid was told Hunter-only shoulders
were an upgrade. `Compare:ClassAllows(class, link)` reads the item's class
mask (`Compare.ClassMask`: `ForeverItems`, then `Sources.ITEMS`, then
`Crafts.ITEMS`), else, for gear no data knows, the item's own "Classes:"
tooltip line (`Items:ClassesOnTooltip`, by `ITEM_CLASSES_ALLOWED`, kept per
item ID), and lets anything unknown through. `Judge` answers "cantuse" for
gear limited to other classes (so the tooltip, bag arrows, finder, Butler
and Tradeskills follow), `Alts:Judge` never offers it to an alt of another
class, and `Finder.Wearable` leaves it out. Tested in
`tools/test_classonly.lua`.

## Ratings, the hit cap and racials

Asked 2026-10-16, after the 10-15 patch changed the racials. Forever gear
gives hit and crit as ratings: `Weights.RATINGS` and `Weights:RatingPer`
turn them into the percent they give (the client's rate first, else the
usual table scaled by level), so the weights stay per 1%; plain hit and
crit rating count as spell hit and crit too (`EITHER`). `Weights:Score`
returns the score and the hit it holds; `Compare:ScoreOf` returns score,
hit and what the hit adds, and `Against` the hit worn there. Hit past the
cap (`Compare.HIT_CAP`: 5 weapons, 4 spells; with two weapons half up to
`DUAL_WIELD_CAP` 24) is taken off both sides in `Judge`, `JudgeCarried`
and `BestInBags` (`Capped`, `result.hitCapped`), from the hit the client
says the character has (`Compare:CurrentHit`); unread, nothing is capped.
Racials (`Weights.RACIALS`: Tauren Stamina, Human Spirit, Gnome Intellect,
5% unless the spell text says otherwise) are laid on in
`Weights:ForPlayer` through `WithRacials`, a copy; `Get`, the weights
window and `customWeights` are untouched. Alts get neither. Since the patch
no racial favours a weapon kind. Tested in `tools/test_ratingsandcap.lua`.
Haste and expertise (2026-11-07): haste rating turns into percent and
expertise rating into points through `Weights.RATINGS`, like hit and crit.
No spec lists them; `Weights.FillDerived` gives each spec haste equal to
its crit weight (none for a spec that weighs no crit) and, for melee
weapon specs that care about weapon hit more than spell hit, expertise at
`EXPERTISE_PER_HIT` (a quarter) of its hit weight. A player's own weight
in `customWeights` still wins. `/beq probe` has a "haste and expertise"
line saying whether the client names them. Tested in
`tools/test_statweights.lua`.
A weekly patch check looks for racial, rating and cap changes.

## Set bonuses

The owner asked (2026-11-08): when the character wears enough pieces of a set
for a bonus, that bonus counts when judging what would replace a piece.
`Data/ItemSets.lua` (`ns.ItemSetData.SETS[setID] = { items, b = { [pieces]
= { stat = value } }, skill, rank, name }`) is written by
`tools/make_item_sets.py <tables folder> --build <build>` from the Forever
client's game tables (ItemSet, ItemSetSpell, SpellEffect); never by hand,
rerun when the tables are pulled again. Only bonuses that give plain stats
are kept (read as `make_enchants.py` reads an enchant); a bonus that changes
a spell or procs gives nothing, and a set with none is left out.
`Logic/ItemSets.lua` works out a swap: the worn sets' bonuses before and
after (`ItemSets:Change(link, slots, weights)`, distinct item IDs counted,
every slot the swap empties: `Compare.ReplacedSlots`, a two-hander takes
the off hand too), scored with the gear's own weights. A gain is added to
the new item's score, a loss to the score it has to beat
(`ItemSets:Apply`, through `WithSets` in `Judge`, `JudgeCarried`
and `BestInBags`' second ring; `result.setChange`, nil when no set is
touched). A set that asks for a profession counts only once
`Crafting:Professions` reads the skill high enough. Only the character
playing: alts are judged without sets. Nothing is scanned: the worn sets
are read again only after `PLAYER_EQUIPMENT_CHANGED` or a loading screen,
and bonus values are kept per weights table until a skill or level moves.
No new words for players. Tested in `tools/test_itemsets.lua` and
`tools/test_make_item_sets.py`.

The worn list is kept once for each set of stand-ins (2026-12-12): the
real gear, the Off Spec's outfit (`Items.wornAs`) and the Main Spec's
pieces while the Off Spec's gear is on (`Items.mainStandIns()`). Kept as
one list, the spec judged first after a gear change filled it, and the
other spec's set bonuses were counted from the wrong gear. Tested in
`tools/test_itemsetsoffspec.lua`.

## White gear for casters

The owner's report (2026-11-05): a warlock was never offered plain white
weapons or armor. Caster specs (priest, mage, warlock, balance and resto
druid, resto shaman, holy paladin) weighed neither melee weapon dps nor
armor, so a white staff or cloth boots scored 0 and tied with what was
worn. Each now has `meleeDps = 0.05` and `armor = 0.005` as a tie-breaker,
far below a point of intellect, so real caster stats always win. Tested in
`tools/test_casterweapons.lua`.

## Cat and Bear for druids

The owner asked (2026-11-07) for feral tanks and feral damage to be weighed
apart. `SPECS.DRUID.feral` ("Feral Combat") is the cat set; its key never
changes, so saved `customWeights.DRUID.feral` and `weaponTypeWeights` stay
with it. `SPECS.DRUID.bear` ("Bear Tank") is last in `order`: talents fill
only the first three places and can't tell cat from bear, so they pick
feral, and a bear picks Bear Tank from "Judge Gear As:" or `/beq spec
bear` (or `tank`, which stays Protection for warriors and paladins:
`CLASS_ALIASES`, `Weights:ResolveSpec(text, class)`). Tested in
`tools/test_bearweights.lua`.

## Careful Aim (hunter talent)

A player's report (2026-11-20): a hunter with points in Careful Aim saw
Intellect on gear scored as if it gave no attack power. Forever's Careful
Aim (Marksmanship, five ranks, new in Forever) gives melee and ranged
attack power equal to 20/40/60/80/100% of Intellect. `Weights:WithTalents`
(called by `ForPlayer` before the racials) adds `share * max(attackPower,
rangedAttackPower)` to the intellect weight, only for a hunter with ranks
bought (`Weights:CarefulAimRanks`, `IntellectToAttackPower`, kept like the
spent points and cleared by `ForgetPoints`). The talent is found by its
English name or by its spell text naming both `ITEM_MOD_INTELLECT_SHORT`
and `ITEM_MOD_ATTACK_POWER_SHORT`, so other clients find it; the share
comes from ranks bought (`Weights.CAREFUL_AIM.perRank` 20), not the text.
The Weights window still shows the set numbers. `/beq probe` prints a
"careful aim" line. Not yet seen in game. Tested in
`tools/test_carefulaim.lua`.

## Hit Cap choice and Mental Dexterity (2026-12-08)

From a Discord request; the owner said build ideas 1 and 2 (weapon speed
and players' own specs wait for his word). Words approved: "Hit Cap:",
"Same Level", "Raid Bosses".

- **Hit Cap:** a pick on the Gear page under Off Spec. Same Level (the
  default) keeps `Compare.HIT_CAP`; Raid Bosses uses
  `Compare.RAID_HIT_CAP` (8 weapons, 17 spells since 2026-12-15). Kept per character as `charDB.hitCap` ("raid" or nil, never
  rename; in `CHAR_SETTING_KEYS`). `Compare:HitCap(kind)` gives the number
  and `HitCapFor` reads it; `SetHitTarget` calls `Weights:Changed()`, which
  also drops the finder's kept verdicts. Tested in
  `tools/test_ratingsandcap.lua`.
- **Mental Dexterity** (Enhancement, three ranks): attack power equal to
  33/67/100% of Intellect. Read like Careful Aim through
  `Weights.IntellectTalent(class)`, `TalentRanks(talent)` and
  `TalentShare` (a `shares` list instead of `perRank`);
  `MentalDexterityRanks` and a "mental dexterity" probe line. The built-in
  Enhancement weights gained spell power 0.2, spirit 0.05 and mp5 0.5, and
  Stamina went from 0.5 to 0.4 (our own numbers). Players' own weights
  still win, with the talent laid on top. Not yet seen in game. Tested in
  `tools/test_mentaldexterity.lua`.

## Players' own stat weights

Kept in `BlackthornesEquipmentDB.customWeights[CLASS][spec][stat]`, account
wide, only for stats the player changed (`Weights:Get` lays them over
`SPECS`). The house rule: saved data is never lost or renamed in an update, so
never rename that key, never reshape it without keeping the old values, and
never delete a value the code cannot read (it is skipped instead).

Weapon types (a player asked, the owner agreed 2026-10-09): one number per
kind of weapon, by class and spec, multiplying that weapon's whole score in
`Compare:ScoreOf` (`Weights:FactorFor`), 1 for no change. Kept apart in
`BlackthornesEquipmentDB.weaponTypeWeights[CLASS][spec][subclassID]` (never
rename it), only for kinds changed, so `customWeights` never holds a table.
The weights window lists the kinds the class can hold (`SPECS.<CLASS>.weapons`)
under its stats; its reset clears both.

Spell power against school damage (a player's report, 2026-11-17): as
Affliction (Shadow 1.2, Fire 0.3, spell power 1.2) a staff with +36 spell
power showed 12% worse than one with +34 Fire and +34 Shadow, though +36 is
more on every spell a warlock casts. Spell power adds to every school at
once, so `Weights:Score` counts it at `Weights.SpellPowerWeight`: the larger
of the spec's (or the player's) spell power weight and all the school
weights added up. The weights window still shows the number set. Tested in
`tools/test_weights.lua`.

Health every 5 sec and Spirit for everyone (a player asked, the owner said
add both for every class at 0, 2026-11-19): `hp5` is a weight
("Health every 5 sec", after Mana every 5 sec), read from
`ITEM_MOD_HEALTH_REGEN_SHORT` or `ITEM_MOD_HEALTH_REGENERATION_SHORT`, else
the tooltip's "Restores X health per 5 sec." line (`Items.HealthLine`, read
with the school lines in `Items:SchoolDamage`, in the client's words through
`ITEM_MOD_HEALTH_REGEN`). No spec weighs it built in. `Weights.ALWAYS_LISTED`
(`spirit`, `hp5`) makes the weights window list both for every class and
spec without Every stat, so warriors see Spirit at 0. Tested in
`tools/test_hp5spirit.lua`. Not yet seen in game.

## The one window

The owner approved the mockups and said build it (2026-10-30): one
house-look window with a rail down its left side, a button for each
Blackthornes addon loaded (Farmer, Tradeskills, Equipment, Pets, Butler),
and the picked addon's own tabs beside it; one size, one size grip, one
fold gem, one place. It was built first in the Classic Era copies and
copied here by hand for Forever; nothing here reads or changes the Classic
repos. `UI/SharedWindow.lua` is the same file in all five Forever addons
(a fix to it belongs in all five), and so is `tools/test_sharedwindow.lua`;
like the shared minimap button, every copy signs up in
`_G.BlackthornesWindow`, each addon joins with `SharedWindow:Join` (beside
its `SharedMinimap:Join`), and the copy with the highest `FILE_VERSION`
builds the window. Forever counts its own `FILE_VERSION` from 1. An addon
whose pages have moved in gives `host = { enter(area), leave() }`; until
then its rail button opens its own window, so every addon works as before.
On unless unticked ("One Window:" on the General page; nil reads as on,
and a player who ticked or unticked it keeps that). Saved in every loaded
addon's account save, account wide, never rename them: `oneWindow`,
`oneWindowAt` (the newest wins), `oneWindowPick`, `oneWindowLeft`,
`oneWindowTop`, `oneWindowScale`. Floating pieces (Kills & Loot, arrows,
plaques, the loot feed, the XP bar, Feed buttons, the upgrade quest panel
and the like) stay their own.

Docking: while the game's auction house, mailbox, vendor or trainer window
is open and the one window is up, it sits beside it
(`SharedWindow.PLACES`, `Arrived`, `Dock`, by screen position only, never
in a fight), its rail a row of emblems along the top. Moving it there
saves nothing. When the game's window closes it goes back to its own place
(`Undock`) and to the addon open before (`Left`, `hub.back`). Forever's
client can close those windows through the interaction manager without
the old close event, so `PLAYER_INTERACTION_MANAGER_FRAME_HIDE` undocks
too (`SharedWindow.InteractionPlace`: `Enum.PlayerInteractionType`'s
MailInfo, Merchant, Trainer and Auctioneer, else 17, 5, 7 and 21); a later
close event for the same place changes nothing. At the auction house only
Tradeskills is needed (`PLACES.auction.only`). Tested in
`tools/test_sharedwindow.lua`.

Kept beside (2026-10-31, FILE_VERSION 3): while a game window is open, a
watcher on the one window (`SharedWindow.Keep`, every `KEEP_EVERY`
seconds, only while shown, never in a fight) docks it once the game shows
its window late, and places it beside again when the game's window moves
or the one window changes width or scale (`hub.spot`). A window too wide
for the room left was pulled back over the auction house by the screen's
edge, then narrowed to the Auction House tab where it stood. Dragged by
hand while docked, it stays. Tested in `tools/test_sharedwindow.lua`.

Closed by the player (2026-11-01, FILE_VERSION 4): closed while a game
window is open (its close gem, or Escape, which closes the vendor too),
it stays closed when that window goes; it never comes back by itself. Only
an addon closing it on leaving a place, `SharedWindow.Close(true)`, lets it
go back to the addon open before (`hub.byItself`, read in OnHide). Butler
passes it from `UI:LeftVendor` and `LeftPlace` (`ButlerTabs:Closed(frame,
byItself)`). Tested in `tools/test_sharedwindow.lua`. Docked or undocked while folded with the fold gem (2026-11-05, FILE_VERSION 6: a player found it squashed after unfolding), the sizes are worked from the size it opens back up to (`SharedWindow.FullSize`, FoldWindow's `state.width`/`state.full`), never the folded strip's, so it opens at the right size.

Equipment's tabs have moved in (2026-10-30): `UI/FinderWindow.lua` is the
host (`FinderUI.host`, given to `SharedWindow:Join` in `UI/Minimap.lua`).
With One Window on, opening the gear window, Dungeon Quests, Dungeon Loot
or Settings opens the one window on Equipment (`FinderUI:Route`), each tab
laid into its area bare of its own rim and grip, its tabs hung under the
one window. A tab hiding only closes the one window when it is an
Equipment tab in the area and no tab change or swap is under way
(`FinderUI:Closed`, `switching`, `leaving`), so picking another addon on
the rail never drops Equipment back to its own window. "One Window:" sits
on the General page. Tested in `tools/test_onewindow.lua`.


Each addon gets its own height (the owner, 2026-11-16, after Butler's tall
page with gold goals left every addon after it stretched to the screen's
foot with empty room). Every addon's host only grows the window
(`Grow`), so `SharedWindow.Pick` first puts it back to its own size
(`SharedWindow.Settle`, `SharedWindow.BaseSize`: the usual size, or
docked less the rail and plus the row), its top left corner kept, and the
addon shown next grows it only as far as it needs. Butler's gold goals add
at most `UI.GOALS_MAX_EXTRA` (200) and scroll past it, and
`ButlerTabs:Grow` gives room back when they shrink, never below
`BaseSize`. FILE_VERSION 10. Tested in `tools/test_sharedwindow.lua`
(and Butler's `tools/test_onewindow.lua`).

Butler at the vendor (a player's report in #bug-reports, the owner pressed
Start Fix, 2026-11-17; `UI/SharedWindow.lua` FILE_VERSION 13, in all five):
`PLACES.vendor.prefer = "butler"`. Up on another addon as a vendor opens,
`SharedWindow.Arrived` turns the window to Butler (`SharedWindow.Preferred`)
when Butler has moved in and its host's `wants("vendor")` says yes ("Vendors"
ticked, the Butler Bar off; a failing answer counts as no). Unlike `only`, the
row of addon buttons stays. `hub.back` is kept first, so closing the vendor
goes back to the addon open before. Before, the window kept the addon picked
last, and the next vendor after `Left` reopened it came up on that addon.
Butler's own open (`UI:AtVendor`) then finds itself shown and does nothing,
in either order. Without Butler nothing changes. Tested in
`tools/test_sharedwindow.lua` (all five) and Butler's `tools/test_onewindow.lua`.


## The window stays on screen (2026-12-01)

The owner saw the one window hang off the bottom of the screen again
(Farmer tab, 1.40.1), after fixes on 2026-11-01 (`SharedWindow.Fit`),
2026-11-16 (`Settle`) and Butler's 2026-11-18 (`ButlerTabs.MostHeight`).
Why each came back: `Fit` only capped the height. A window whose saved
top sat low kept that top, so a page that grew it pushed the bottom off;
the game's clamp to the screen acts only while the window is dragged.
The cap's 60 pixel margin also left out the rim, plate and size grip, a
host that grew the window without calling `Fit` was never held, and a
new UI scale or screen size was never looked at.

Now (`UI/SharedWindow.lua` FILE_VERSION 19, the same in all five):
`SharedWindow.Room` takes the screen less what reaches past the edges
(`SharedWindow.Reach`: Titanforged's rim and plate, `GRIP_ROOM` below);
`Fit` caps the height (folded, the size it opens to) and then calls
`SharedWindow.KeepOnScreen`, which moves the window so all of it is on
screen, top first, never while dragged or folded, and never writes the
saved place. The window calls `Fit` itself on `OnSizeChanged` and
`OnShow`, after `Dock` places it beside a game window, and on
`DISPLAY_SIZE_CHANGED` and `UI_SCALE_CHANGED`, so no host can skip it.
Guard: `tools/test_windowonscreen.lua` (the same in all five) fails if
the size hook, the move, the dock fit, the screen events or the rim's
room is taken out. Never remove those; a host may still call `Fit`.

## The shared minimap button

A player asked, the owner said build it from a mockup (2026-10-28), in all
five addons: one minimap button for every Blackthornes addon loaded, whose
click opens a small menu (the house frame, "BLACKTHORNES" on the plate, a
dark glass row for each addon with its icon and name; since 2026-10-29 no line under the name, and the menu is as wide as its longest name, measured). A
row's left-click opens the addon, right-click its settings; Farmer's
middle-click brings back its panels and Equipment's Shift-click toggles
the upgrade quest. `UI/SharedMinimap.lua` is the same file in all five (a
fix to it belongs in all five), and so is `tools/test_sharedminimap.lua`.
There is no shared core addon: every copy signs up in
`_G.BlackthornesMinimap`, each addon joins with its own button
(`SharedMinimap:Join`), and the copy with the highest `FILE_VERSION` draws
the shared button and menu. It is on by default (the owner, 2026-10-28):
"Combine Addon Buttons:" in each addon's Settings, ticked unless unticked;
unticked, every addon keeps its own button. Only our own buttons are hidden
or shown, never the game's. Saved in every loaded addon's account save,
account wide, never rename them: `minimapButton` ("shared" or "each", nil
reads as shared), `minimapButtonAt` (the newest answer wins) and
`minimapSharedAngle`. Never call it "One for All" (another addon's name).
Every addon's own button also takes left-click to open and right-click for
settings. Its face is the Blackthornes sign, a gold B in a ring of thorns on
a dark round face (the owner picked it over the anvil, 2026-10-28):
`Media/Frame/MinimapBadge.tga`, drawn by `tools/make_minimap_art.py` (the
same tool in all five; rerun it, never edit the TGA).

The launcher for addon bars (asked 2026-11-17, the owner said build it;
`UI/SharedMinimap.lua` FILE_VERSION 4, the same in all five): when another
addon has already loaded LibDataBroker-1.1, the copy that draws signs up one
launcher named "Blackthornes" with it, once (`SharedMinimap.Launcher`,
`hub.launcher`; tried again at each Apply and at PLAYER_LOGIN, since a bar
may load after us). LibStub is read with `rawget` and the library asked for
quietly (`silent = true`) inside a pcall; we never ship LibStub or the
library, so without them nothing changes. Icon `Media/Frame/MinimapBadge`,
label "Blackthornes AddOns". Clicks (`SharedMinimap.LauncherClick`): left
opens the shared menu beside the bar's frame (`ToggleMenu(anchor)`,
`hub.menuAnchor`), right opens the All Addons settings
(`SharedWindow.OpenAllAddons`, else the first addon's settings), middle runs
Farmer's `middle` (brings back its panels). The tooltip reuses the shared
button's lines, no new words. Never name the bar addon that asked. Tested in
`tools/test_sharedminimap.lua` (part 7).

Left where a button drawer puts it (FILE_VERSION 5, 2026-11-27; a player's
button went missing in a minimap button drawer, the owner said build it):
a drawer takes a button by giving it a new parent. `SharedMinimap.TakenAway(button)`
is true once a button's parent is no longer the minimap; then
`SharedMinimap.Reposition` and each addon's own `UpdatePosition` leave it
alone instead of pinning it back on the ring, where it ended up out of
sight. Show and Hide still follow "Combine Addon Buttons:". Tested in
`tools/test_sharedminimap.lua` (and Farmer's `tools/test_minimap.lua`).

Middle-click for Kills & Loot (FILE_VERSION 6, 2026-12-09, the owner said
yes): with Farmer loaded, a middle-click on the shared button runs Farmer's
`middle` (brings back its closed panels) and the hover shows Farmer's own
`middleTip` line ("Middle-click for Kills & Loot.", from Farmer's language
files). Without Farmer, no line, and a middle-click opens the menu. Farmer's
close line now says "Kills & Loot is closed. Middle-click the minimap button
to bring it back."

## The settings pages (from Tradeskills)

**The shared layout (the owner said build it, 2026-11-17, all five
addons):** own pages first, then the shared ones in the same order
(TOOLTIPS, SOUNDS, WINDOWS, SHARING, ALL ADDONS, ABOUT; a page shows only
when the addon has rows for it). General reads WINDOWS and sits before
ALL ADDONS; its key stays `general`, so a saved page still opens.

The owner asked (2026-10-09) for Tradeskills' Settings upgrade in Pets,
Equipment and Farmer. `UI/SettingsPages.lua` is the same file in all three
(a fix to it belongs in all three): category pages along the top
(`settingsPage`, the one left on: Gear, Upgrade hunts, Upgrade quest,
General), two columns a page, what a setting does as the row's tooltip
("Show descriptions", `settingsDescriptions`, off by default, puts it back
under the rows), "Find a setting" (`Widgets.CreateSearchBox`, Pets' copy of
Farmer's), and Text size (`textSize` normal/large/larger adds 0/1/2 to
`Theme.sizes`, now a lookup over `Theme.BASE_SIZES`; read once, so it waits
for /reload). The window fits its fullest page, so no page scrolls. Add a
setting with `pages:Row(page, column, label, description)` and
`pages:Section(page, column, "HEADING")` in `UI/Settings.lua`; a row whose
words change (the spec row, the panel size row) calls
`row:SetDescription(text)`. Every `/beq` command has a button there,
but for those that only list things in chat (`bags`, `tracked`, `help`,
`training` with no word) or do what a panel already has a button for: those
are typed only (the owner, 2026-10-15; `tools/test_settings.lua` keeps the
list). Labels are Title Case ending in ":" ("Text Size:"), tick boxes say
"On" or "Show", buttons one word ("Open"), and a row has a hover only
when it needs one (an empty description shows nothing). The minimap button
always shows; there is no `/beq minimap`, and a saved `minimapHidden` is
kept but not read.
Word choices are drop-downs, never < > pickers or word steppers (the
owner, 2026-10-23): `Widgets.CreateChoice` takes a stepper's opts
(min, max, step, value, format, onChange) on Pets' `Widgets.CreateDropdown`
and answers `SetValue(value, silent)`, `GetValue()`, `.text` and
`:Pick(value)` (what a menu click does); only numbers keep a +/- stepper.

## Off, Shift or Always for tooltip lines

A player asked, the owner said yes (2026-10-18), in all five addons: each
tooltip line gets Off, Shift or Always in Settings, Shift showing it only
while Shift is held. `UI/TooltipShift.lua` is the same file in all five (a
fix to it belongs in all five). No one's settings change: whether a line is
on stays in its own key, so a line that was on reads Always and one that
was off reads Off; only a Shift pick is new, kept account wide in
`tooltipShift[key] = true` (never rename it). Equipment's keys
(`TooltipShift.KEYS` in `UI/Tooltip.lua`): "upgrade" (Tooltip Line,
`tooltipLine`: the verdict and the weapon master line), "suffix" (Random
Roll Names, `suffixLine`), "alt" (Upgrades for Alts, `altTooltipLine`),
"enchant" (Best Enchant, `enchantTooltip`) and "drops" (Boss Drops,
`dropsTooltip`). Each line carries `line.key`;
`Tooltip:Decorate` asks `TooltipShift:Shows` as it adds them, so the kept
lines (`LinesFor`) never hold the Shift answer, and a line held back adds
"Hold Shift for more." once (`TooltipShift:Held`). The shared frame redraws
the tooltip when Shift moves, only while some line is on Shift. The
Settings rows are steppers (`ShiftStepper` in `UI/Settings.lua`, synced on
Refresh). Tested in `tools/test_tooltipshift.lua`.

## German translation

The owner said yes (2026-10-12) to German in Equipment, after Pets' pilot
and Farmer. Players are told the language as "Deutsch"; the code names
stay `deDE` and `Locale/deDE.lua`.

- **English is the key and the fallback.** `Locale/Locale.lua` (first in
  the TOC, Pets' file) makes `ns.L`, whose missing keys answer the key
  itself; `L.Format(key, ...)` is `string.format` on the translation and
  puts values named by place (`%2$s ... %1$d`) in order.
- **Adding a string:** `L["English text"]` or `L.Format("English %s",
  value)`, a literal where it is written, one whole sentence a key (never
  pieces joined with `..`), both forms for a plural; add its line to
  `Locale/deDE.lua` (informal "du" and the game's words: Verbesserung,
  Ausrüstung, Händler, Quest, Dungeon, Schlachtzug, Ruf, Stufe, Gebiet)
  and run `python tools/check_locale.py` (warns only; keep it at 0
  missing). `tools/test_locale.lua` loads Equipment as a German client.
- **Spec and stat names stay English inside** (`SPECS`, saved weights,
  `customWeights`); only `Weights.Label(name)` and `Weights:SpecName(class,
  spec)` show them. `result.specName` is for showing only.
- **Left in English on purpose:** slash command words, saved and internal
  keys (verdicts, kinds, `Finder.NEEDS`), anything compared against data or
  the client, data names (items, zones, NPCs, professions, trainers),
  random-roll suffixes ("of the Monkey", from the data), "[Forever]",
  debug lines and the checks players run for a report (`/beq probe`,
  `/beq arrow check`).
- German runs about 30% longer: buttons grow to fit, settings rows wrap,
  and a new fixed width must wrap or grow, never end in "...".

## Simplified Chinese, French, Spanish and Russian

The owner said yes (2026-10-18) to these four in every addon, after Pets'
Simplified Chinese pilot. They are written by us from the English keys:
never take a translation file or text from a player or anyone outside.
Talk to the owner about the languages by name ("Simplified Chinese",
"French"); the code names are `zhCN`, `frFR`, `esES` and `ruRU`, each a
`Locale/` file that works like `Locale/deDE.lua` and loads only on its own
client. One Spanish file serves both Spanish clients (`esES` and `esMX`).
The voice is informal (tu, tú, ты), the game's own words, metres in French,
Spanish and Russian and 码 in Chinese. Every new string gets a line in each
of the five files; `tools/check_locale.py` checks them all. Tested in
`tools/test_locale.lua`.

## The house frame (Titanforged)

The owner picked this look for all four addons on 2026-10-04 from two mockups
(the other was "Arcane Glass"). It's the game's own window shape with the
light turned up: a gold metal rim with corner gems, a round portrait with
the addon's emblem, the name on a plate across the top edge, a red close
gem, and gold-edged metal buttons. The main action is solid gold with dark
"ink" lettering; a primary button given its own dark face (`baseColor`)
keeps a gold label, so it never reads as an empty box
(`tools/test_titanforged.lua` checks every button's contrast).

`UI/Titanforged.lua` (`Titanforged:Dress(frame, opts)`, `:Opened(frame)`)
and `tools/make_frame_art.py` are Tradeskills' copies; the art is
`Media/Frame/*.tga`, which the tool writes. Equipment's emblem is the
shield: a rimmed heater shield with the upgrade arrow
cut out, redrawn here (`heater_shield`, `EMBLEM_RIM`) so it reads at the
36 pixels the portrait shows it at. The Lua differs from Tradeskills' only
where Equipment's differs: `Theme.TextWidth(size, text)`, and optional
pieces read with `rawget`, because this repo's test frames answer any
missing field with a function. A fix to the frame in one addon belongs in
all four.

The gear window and the finder wear the whole frame (portrait, plate,
close gem), with their lists sunk in a well (`Theme.Recess`); settings and
the stat weights get the plate and close gem only, and so does the upgrade
quest panel (asked 2026-10-04; its quest sits in a well too). The other
panels that stay on screen while playing (tracker, toasts, the character
sheet's slot list) keep `Theme.Window` and only share the restyled
buttons. "Effects:" under EFFECTS on the General page (2026-10-21, as
Farmer's) picks Full, Subtle or Off: `effectsLevel` (nil for Full, so
nobody's windows changed; account wide, never rename it), read by
`Motion.Level()`. Subtle drops the glint and the rise, Off holds still.

Every window wears the house size grip (2026-10-21, as Farmer's):
`Widgets.WindowGrip(frame, key, done)` scales it 50% to 150% from its top
left, right-click is normal size. Saved in percent, account wide, never
renamed: `windowScale`, `finderScale`, `weightsScale`,
`dungeonQuestsScale`, `ignoredScale`, `settingsScale` (the quest panel
had its own before). A new window gets one too. The finder's rows show every line in full: each
grows to fit (`FinderUI:FitRow`, at least `ROW_HEIGHT`) and `Draw`
stacks them until the list is full; how far it scrolls is measured on a
row kept out of sight (`MostOffset`). `FinderUI.Fit` (cut at a whole
word, no "...") is left for the tracker and the character sheet's list.

List rows in the gear window and the finder are dark glass (the owner
picked it 2026-10-10 over a gold glow that lit every row; Tradeskills'
lists have the same): `glass`/`glassAlt` bands in the well with a fine
line under each, `glassHover` and the gold wash only under the mouse. A
gradient that fades goes through `Theme.LightGradient`, which hides it at
0; faded with SetAlpha alone it stayed lit on Forever.

## The gold plaque

Buttons that sit out on the screen on their own wear the gold plaque (the
owner picked it from a mockup, 2026-10-27, "Option B"): a gold rim with a
red gem at each end round dark glass, the item's icon in a small gold
frame, a first line saying what the click does and a second under it, and
a soft glow that breathes while it waits (Effects Full; still on Subtle,
none on Off). `UI/Plaque.lua` is the same file in Pets, Equipment and
Farmer (a fix to it belongs in all three): `Plaque.Create(parent, { name,
template, width })` and `:SetLines`, `:SetIcon`, `:SetGlowing`, `:Flash`.
Here it is the Take button under the quest window: "Take NAME", then
"+N% over what you wear" in green, or "Sells for X" (`QuestRewards:Pick`).
Tested in `tools/test_questrewards.lua`.

## The fold gem

A player asked, the owner picked the mockup (2026-10-24), in all five
addons: a small gold gem left of a window's red close gem folds the window
down to its plate and opens it back up. `UI/FoldWindow.lua` is the same
file in all five (a fix to it belongs in all five), and so are
`tools/make_fold_art.py` (draws `Media/Frame/FoldGem.tga`; rerun it, never
edit the TGA) and `tools/test_foldwindow.lua`. `FoldWindow:Add(frame,
{ onToggle, canFold })` after `Titanforged:Dress`; it sits on the trim, so
`Titanforged.lua` and `BlizzardLook.lua` are untouched. Folded, the window
keeps its place and width and is `FoldWindow.HEIGHT` tall: the rim, fill
and halo stay (`FoldWindow.Keeps`, by where each lies), the bottom corners
and everything else on it hide and stay hidden while folded, and it can
still be dragged. The gem again, closing it, or opening it by a command or
the minimap button opens it full (`Unfold`). In a fight it will not fold
over a button the game guards. With the Blizzard style it is the game's
own minimize and maximize art when the client has it. Tooltips "Collapse
this window" and "Expand this window"; nothing is saved. Here: the gear window and its stand-in tabs (`UI/FinderWindow.lua`, `UI/DungeonQuestsWindow.lua`, `UI/DungeonLootWindow.lua`, `UI/Settings.lua`); the upgrade quest panel keeps its own fold button.


The round button (the owner tapped Build it on the mockup, 2026-11-22, in
all five): the fold gem now folds a window into a round button, the
addon's `Media/Frame/Portrait.tga` ring with its `Emblem.tga` inside
(`FoldWindow.SIZE` 46), on the window's top right corner where the
fold gem is (`FoldWindow.OUT` 8 past it; the owner, 2026-11-22). Opened
from a dragged button, the window's top right corner meets it. The strip and `FoldWindow.HEIGHT` are gone.
Folded, the window stays shown but empty: every region and child hides
(kept hidden by the same hooks as before), it takes no clicks or wheel,
and its name leaves `UISpecialFrames` so Escape leaves it alone. A click
on the button opens it (`Unfold`), at the same size; dragged, the window
opens where the button is and hears its own `OnDragStop`, so it keeps that
spot. The button stays on screen, and a newer one steps down off an older
one it would cover (`FoldWindow.Unstack`, across all five through
`_G.BlackthornesFoldHub`). Saved account wide as `foldedWindows[key] =
true` and the button's spot as `windowSpots["fold:" .. key]` (screen
pixels, like `KeepSpot`; never rename either), through
`SharedWindow.ReadSave`/`WriteSave` (FILE_VERSION 16). Keys are the
addon's folder name, ":" and the `key` given (else the frame's name); the
one window's is `BlackthornesOneWindow` (shared). After a /reload a window
up at login folds again with its button where it was left (the first show
since login only); one not up comes back as a button `RESTORE_AFTER` (2)
seconds after login when an opener was given with `FoldWindow:Opener(key,
{ open })` at load time, else it opens full next time. Opened by a command
while that button waits, it opens full and the button goes. Closing a
folded window (a `Hide` call) opens it full next time. Panels that stay up
(HouseKit `CreatePanelGems`) pass `round = { frame, key, title, pill,
line, onToggle }` and fold the same way (`FoldWindow:Join`). Tooltip: the
window's name in gold (the plate's words or `title`), its own `line`,
"Click to open it again." and grey "Drag to move it."; `pill` is the small
number under it, `FoldWindow:Refresh(frame)` updates both. The one window
uses `MinimapBadge.tga` and "Opens to %s." (the addon picked last); only
the copy that draws it brings its button back. While it folds,
`state.folding` is true and `SharedWindow.Close` does nothing: hiding the
one window's area made each addon's page ask for a close, so the one
window shut and never came back from its button (2026-11-22). A window
closed anyway as it folds opens full instead. Tested in
`tools/test_foldwindow.lua` (the same in all five).

Folded, the window hears no mouse at all (a player, 2026-11-25: the
game's ping said "Can't ping this." over the whole empty one window).
`Deafen` turns off `EnableMouse`, `SetMouseClickEnabled`,
`SetMouseMotionEnabled` and the wheel, and sets `SetHitRectInsets` so no
part of the frame hears the mouse; `Hear` puts each back as it was when it
opens. SharedWindow went to FILE_VERSION 17 so a fixed copy draws the one
window. Tested in `tools/test_foldwindow.lua` (`Catches`).

Here, the gear window (`Finder`), Settings, Dungeon Loot, Dungeon Quests
(each with an opener), the quest panel (`Quest`) and Upgrade Hunts
(`round` key `Hunts`).

## The Blizzard window style

The owner asked (2026-10-10) for a choice of the game's own look beside
Titanforged, in all four addons. "Window style" in Settings (`windowStyle`,
`titanforged` or `blizzard`, Titanforged by default; read once at login,
so a change waits for /reload, as Text size does). `UI/BlizzardLook.lua`
is the same file in all four (a fix to it belongs in all four): picked, it
lays the game's colours over `Theme.colors` (grey metal, the game's gold,
plain rows with a blue bar for the one picked) and puts out the halos;
`Titanforged:Dress` hands the window to `BlizzardLook.Dress` (silver rim,
a title tab where the plate sits, a silver-ringed portrait and the game's
`UIPanelCloseButton`, with the same trim fields); and the widgets call
`BlizzardLook.Button`, `.Checkbox` and `.Thumb` (the finder's scroll
thumb) to wear the game's own texture files. Equipment's Settings have no
hanging tabs, so `.Tab`/`.SelectTab` go unused there, and the setting is
a drop-down on the General page beside a Reload button. It never touches a
Blizzard frame. Each file is checked once (`BlizzardLook.HasArt`); a
client without one keeps that widget in the house look, and `/beq probe`
lists what is missing. New widgets should look right
in both styles.

## Reading the probe

The owner asked (2026-10-10) for check results without screenshots, in all
four addons. `ns.KeepCheck(name, fn)` in `Core/Init.lua` runs a check that
prints to chat, keeps every line it prints (colours and links taken out, a
secret value kept as "(secret)") and saves them in the account save as
`lastProbe = { check, at, version, lines }`, replacing the last one; chat
adds "Saved. /reload to write it." It wraps `/bts probe`
(Tradeskills, saved under `BlackthornesTSDB.global`), `/beq probe` and
`/beq arrow check` (Equipment), `/bpet probe` and `/bpet arrow check`
(Pets), and `/farm arrow check` and `/farm gathering check` (Farmer, which
has no probe). None has a Settings button (the owner, 2026-10-23: checks and debug are typed only, so players never see them; `RegisterHiddenCommand` keeps them out of help, Tradeskills' short help leaves them out). Never rename `lastProbe`; a new
check that players run for a report goes through `ns.KeepCheck` too, and a
fix to it belongs in all four.

When the owner says "read the probe": he has run the check and typed
`/reload` (or logged out). Read the addon's account save, read only, from
`WTF\Account\<account>\SavedVariables\` (`Blackthornes_TS.lua`,
`Blackthornes_Farmer.lua`, `Blackthornes_Equipment.lua` or
`Blackthornes_Pets.lua`), read only. Read its `lastProbe`: `check` says
which one ran and `at` when; one older than his message means the save was
not written yet, so ask him to `/reload`. Use only the probe lines; never
commit the save or copy anything else out of it.

## Discord

The addons share a Discord server, Blackthornes AddOns (public invite
https://discord.gg/f2geDecrw2, set up 2026-10-05). After a release uploads,
`release.yml` runs `tools/announce_discord.py`, which posts the version's
CHANGELOG section to the server's #announcements through a channel webhook
kept in the `DISCORD_WEBHOOK_URL` repository secret. The owner sets that secret
himself; never ask him to paste the webhook address anywhere. Without it the
step does nothing, and a failed post never undoes the upload. The tool is the
same in all four repos; a fix to it belongs in all four.

Release notes go only to #announcements (the owner, 2026-10-30): the
release workflow no longer posts in #general. `tools/post_general.py` stays
in the repo unused, and the #general paragraph below is history.

The owner asked (2026-10-09) for one post in #general per release too,
and (2026-10-10) for it to be short: a few bullets in plain words, a
sixth-grade reading level, warm, in his voice (short, contractions, no
jargon, no file or setting names, never his name), saying what players will
notice. Each release PR writes the new version's section in `NEWS.md`
(`## X.Y.Z`, like CHANGELOG.md; it never ships) next to the CHANGELOG
section: the bullets, then one line of thanks. After the upload
`tools/post_general.py` scans it with `check_package.py`'s PRIVATE list and
posts it through the `DISCORD_GENERAL_WEBHOOK_URL` secret, which the owner
sets himself, under a line with the addon's name and version (so each
addon's bullets are their own group) and "(full list of changes in
#announcements)". It carries no CurseForge link and no card (link previews
are turned off). No section or no secret means no post.
A player's name never goes in a report (the owner, 2026-10-09): no
CHANGELOG, #announcements post, commit or PR text names a player, and
`check_release.py` refuses a CHANGELOG section that credits one
(`names_a_player` in `post_general.py`). The #general post is the one
exception: its last line thanks, by their Discord name, everyone who asked
for or reported the changes, each name once ("Thanks Ana and Bob for the
ideas and reports!"); leave it out when nobody asked.
The thanks line no longer goes out with the webhook post (the owner,
2026-10-13: thank each player with a real @mention, so they get a
notification): `post_general.py` leaves out the paragraph that starts
"Thanks" (`without_thanks`), and it is posted under the release post
with the mentions once the owner approves the wording. Discord IDs never go in a repo. NEWS.md keeps
the thanks line, by Discord name, as before; ask the owner for any name
that isn't known.
This tool is also the same in all four repos.
Changes to the release posting tools
(like this one) never go in a CHANGELOG, #announcements or #general
section (the owner, 2026-10-10): they are not changes to the addon.

The language is "Deutsch" in every post (the owner, 2026-10-11): a
CHANGELOG.md or NEWS.md section about the German translation or German
clients says "Deutsch", or "Deutsch (German)" where English readers need
the hint, never "German" alone. `tools/check_release.py` warns (it does
not refuse) when this version's CHANGELOG.md or NEWS.md section says
German without Deutsch. This rule is in every addon's notes; keep them
the same.

## What's New

The owner asked (2026-10-12) for the Discord #general post to show in game,
the first time it loads after an update, in one window for every addon.
`UI/WhatsNew.lua` is the same file in all five (a fix to it belongs in all
five), and so are `tools/test_whatsnew.lua`, `tools/make_whatsnew.py` and
`tools/test_make_whatsnew.py`. There is no shared core addon: every copy
signs up in `_G.BlackthornesWhatsNew` as it loads, the first to reach
PLAYER_LOGIN starts the only timer (`WhatsNew.DELAY`, 5 s, never in a
fight), and that one check gathers what is new in all of them. The copy
with the highest `FILE_VERSION` draws the window (first in
`WhatsNew.ADDONS` on a tie); raise it when a change needs the newer copy.

The words are NEWS.md's: it never ships, so `tools/make_whatsnew.py` writes
its newest three sections, bullets only (the thanks line names players and
never ships), into `Core/WhatsNewText.lua` (`ns.WHATS_NEW`; never edit it by
hand). The window shows new features only (the owner,
2026-10-13): a section's
fixes and other changes go under a "Fixes and changes:" line, which go to
Discord but not the window, and every line is plain words with no hype,
no questions to the reader, no exclamation marks and no dashes as
punctuation (the tool notes one that trips `STYLE`). **Every release PR that writes a NEWS.md section runs
`python tools/make_whatsnew.py` too**; `check_release.py` refuses a tag
while the file is behind, and `tools/test_make_whatsnew.py` fails on every
push. The bullets stay in English, also on a German client.

Shown once a version: each addon keeps the newest version shown in its own
account save (`whatsNewSeen`); after an update the sections newer than that
(at most three) show, and an addon that never kept one shows its newest.
"After an update" (`whatsNewPopup`) and "What's New motion"
(`whatsNewMotion`) are on unless unticked, off in all when off in any;
`whatsNewScale` is the size grip's, where the addon has one. Never rename
them. The `whatsnew` command and a Settings button open it any time, with
each addon's newest. It rises in, its divider draws out, each addon's card
slides up with its icon popping and a light crossing it, and the Got it
button glows (one looping animation the game plays, only while it shows);
Motion off lands it all at once.


FILE_VERSION 8 (2026-12-04, the owner's less-clutter pass): no kicker, line
or divider at the top (built but hidden, so older calls still land); the
version is plain grey words after the name, no pill; no glow behind the
icon; the two check boxes are switches after "Show After Updates:" and
"Motion:" labels. The About page (`UI/About.lua`, same in all five):
headings in Title Case one size up, the Ctrl+C help on the Discord box's
hover, each sister's line on its name's hover.

## The About page and the note

The owner asked (2026-10-13) for a note on how the addons are made, once at
the top of What's New and kept on an About page in every addon's Settings.
`UI/About.lua` is the same file in all five (a fix to it belongs in all
five): `About.NOTE` is the owner's wording, a paragraph a key; change it
only when he asks, in all five, with each `Locale/deDE.lua`. `About:Note`
and `About:Info` build the page's two columns (the version, the Discord in
a box to copy, how to report a bug, a thank-you that names no player, a
What's New button and the other Blackthornes addons from
`SisterNote.ADDONS`); each addon's Settings places them on its "about"
page. `UI/WhatsNew.lua` (FILE_VERSION 3) puts the note at the top of the
next window that comes up by itself, alone when nothing is new, then sets
`aboutNoteSeen` in every sister's account save (never rename it); with the
window turned off it waits. Tested in `tools/test_whatsnew.lua`.

One-time cards (the owner, 2026-10-13): an addon can put cards in
`ns.WHATS_NEW_TIPS`, each `{ key, title, icon, paragraphs, hint, button,
run, due }`. The next window that comes up by itself shows each one after
the note, only when `due()` says so (in a pcall), with a button that calls
`run()` and closes the window. Looked at once either way: the key goes in
that addon's account save as `whatsNewTipsSeen[key]` (never rename it), so
a card never comes back; with the window turned off it waits.
`UI/WhatsNew.lua` is at FILE_VERSION 4 for it. Equipment's
`Logic/UpgradeQuest.lua` has the first, for the upgrade quest, due while
it is off.

## The sister note

The owner asked (2026-10-11) for the addons to say, once, which of the
others a player does not have. `Core/SisterNote.lua` is the same file in
all five (a fix to it belongs in all five), and so is
`tools/test_sisternote.lua`. Every copy signs up in `_G.BlackthornesSisterNote`
as it loads; the first to reach PLAYER_LOGIN starts the only timer
(`SisterNote.DELAY`, 8 s, no ticker), and that one check prints one line for
all of them: the sisters not installed (`C_AddOns.DoesAddOnExist`, else
`GetAddOnInfo`'s "MISSING"), each with what it adds. One installed but
turned off is never named. Once per account: what it named is kept in every
loaded addon's account save as `sisterNoteTold[folder] = true`, so only a
sister never named before (one released later) brings it back. "Sister
addons" in Settings (`sisterNote`, on unless unticked) and the `sisters`
command on each addon: off in any is off in all, and changing it writes all.
Never rename `sisterNote` or `sisterNoteTold`. A new addon goes in
`SisterNote.ADDONS` in all the copies. It names only our own addons.

## One look across the addons (the house kit)

The owner said build all of it (2026-10-29), from the unified look's
mockups (22 cards and 9 fixes, `reviews/unified-ui/` in the project
files). These files are the same in all five addons; a fix to one
belongs in all five:

- `UI/HouseKit.lua`: `Widgets.CreateViewTabs(parent, tabs, onSelect,
  opts)` (small tabs on top of a list, one a view: Tradeskills' My Crafts
  and Your Time, Farmer's This Session and Overall; each as wide as its
  words, never cut), `Widgets.CreateChip` (the filter chip),
  `Widgets.CreateEmpty` (the emblem faint, one short line, a gold button
  when there is a next step: "Clear Search", "Show All") and
  `Widgets.CreatePanelGems(header, { onFold, onClose })` (the gold fold
  gem and red close gem for panels that stay up while you play; folded,
  only the header shows; nothing saved).
- `UI/RowMenu.lua`: a right-click on any row opens its menu, what a click
  does first, then the rest. Shift-click and Alt-click still work; what
  the game guards (a craft, a cast, a sale) stays a button.
- `UI/Notice.lua`: one note slot under the top of the screen for every
  addon (`ns.Notice:Show(text, { icon, hold, key })`, signed up in
  `_G.BlackthornesNotice`), so two notes never land on each other.
- `UI/SharedChoices.lua`: Text Size, Window Style, Effects, Use TomTom,
  Guide Me and Arrow Size, changed in one addon, are written to every
  loaded addon (`_G.BlackthornesSharedChoices`); each keeps its own saved
  key and name, and nothing moves until the player changes one.

The rules that came with it:

- A list's footer is a count or a result on the left and the version on
  the right, nothing else. What a click does is the last line, dim, of
  the row's hover. Settings' footer reads "Changes save as you make them."
- Settings: the General page holds the look (Window Style, Text Size,
  Effects, Combine Addon Buttons), TRANSPARENT and ADDONS; Settings is
  the last tab, flush right.
- Rows are one line: a second line under a name moves to the hover.
- A sort picked by a column heading lasts the session; nothing is saved.
- Buttons are Title Case ("Show the Way", "Queue It", "Got It"), and
  "Show the Way" is our map marker and the arrow (TomTom when picked).
- Buttons out on the screen on their own wear the gold plaque
  (`UI/Plaque.lua`).

Equipment's part (2026-10-29): Upgrade Hunts has Hunts and Done as view
tabs, a count chip and the panel gems, and a row menu; the Upgrade quest
panel folds with the house gem and its tick boxes and Quest level sit
behind one Options button (a row menu). Both panels have Transparent
("Upgrade Quest:" on Settings' Panels page; the hunts panel and its row
are gone, its saved key stays;
`UI/SeeThrough.lua`, Off unless picked: `huntsSeeThrough`,
`questPanelSeeThrough`, never rename them). The finder's rows are one
line, its filters one row, and "Judge Gear As:" is a drop-down in its
header (the same saved spec). Show the Way does what Follow did too.

## Shield tanks

The owner's report (2026-11-13): a Protection paladin was offered two-handers.
`SPECS.WARRIOR.prot` and `SPECS.PALADIN.prot` carry `shieldTank = true`
(`Weights:ShieldTank(class, spec)`). For them `Compare:Judge` answers
"cantuse" with `tankTwoHand` (no tooltip line, no bag arrow, Butler's
`never` stays unset) for any two-hander, and a shield fills the off hand
even while a two-hander is worn (`Against`, `ReplacedSlots`). The upgrade
quest lets such a pick go quietly (`UpgradeQuest:TankTwoHand`) and
`Alts:Judge` never offers one to a Protection alt. Bear Tank is left
alone (no shield). No new words. Tested in `tools/test_tanktwohand.lua`.

## Standing rules in full

Moved here word for word from CLAUDE.md (2026-11-16), which keeps a short
form of each. These are the same in every addon's notes; keep them the same.

### No red gems on a rim's ends

The owner (2026-11-22, on the Farmer unlock placard mockup): no red circles on a window's left and right ends, in any addon. The gold plaque (`UI/Plaque.lua`, the same file in Farmer,
Pets, Equipment and Tradeskills) lost its two end gems that day; its
`button.gems` stays as an empty list. The red close gem (the X) and the
house frame's corner gems are not end gems and stay. Tested in
`tools/test_housekit.lua`. This rule is in every addon's notes; keep them
the same.

### No title plate across a window's top

The owner (2026-12-02, on the Zone Board): the diamond title plate was not needed; the Kills & Loot panel looks better without one, and the same for every window
with that bar. He picked "Take it off everywhere". `Titanforged:Dress`
(`UI/Titanforged.lua`) no longer draws the pointed plate: `title` is now
plain gold words in the top left corner, as Kills & Loot names itself,
kept as `trim.plate` (`.label`, `:SetTitle`) so callers and the folded bar
read it as before. With the portrait, or `unnamed = true` for a window
whose own contents fill the top, the name is kept unseen for the folded
bar only. `tools/test_titanforged.lua` refuses the plate art coming back.
This rule is in every addon's notes; keep them the same.

### One key per character

The owner asked (2026-10-11) that a character can never be mistaken for
another again. Old records had sent errands to the character playing:
Butler filled a mail to itself and told a player to mail Medium Leather to,
and log out for, the character they were on (an old "Name-Realm" record of
Tradeskills' beside the GUID one), and a reload wiped alts' saved gear in
Equipment. The rule, in every addon:

- **A character is its GUID** (`UnitGUID("player")`) in saved data and in
  every call between the addons. Never a first name, "Name-Realm" or a
  short name: Forever lets characters share a first name. Names are for
  showing and for a mail's To line only, always first and last.
- **A GUID the client won't read (a dungeon) means "not sure who's
  playing":** write nothing under another key, and offer nothing for an
  alt. Tradeskills remembers each character's GUID in its own file
  (`BlackthornesTSCharDB.guid`) for that case.
- **Old records stay readable and count as the same character; nothing is
  deleted.** Tradeskills folds an old "Name-Realm" record into the GUID one
  at login, once (`Config:AdoptLegacyCharacter`): it is kept whole in
  `formerCharacters[old key]` with `retiredInto` (never rename either), what
  the GUID record lacks is filled from it when it carries that GUID, and
  the queue's references to the old key follow. Farmer reads a goal tagged
  "Name-Realm" as the character's and tags it with the GUID once the
  character gathers toward it or changes it.
- **One test per addon answers "the same character?" and "the one
  playing?"; never compare keys or names by hand.** Tradeskills:
  `Characters:Same`, `:IsPlaying` and `:Canonical` (`Core/Characters.lua`),
  and `playing` on each `Butler:Holdings()` entry. Butler:
  `Errands:IsMe(name)` (full name, first name alone, any old record's name,
  any case, with or without a realm). Farmer: `Goals:IsOwner`. Equipment:
  `Alts.PlayerGUID()`.
- **Every errand that targets a character asks that test right before it
  acts and refuses the character playing:** a mail, a gold top-up, a Log
  out, an alt's upgrade, a learned habit, the disenchanter.
- Tested in Tradeskills' `tools/test_onecharacter.lua`, Butler's
  `tools/test_notme.lua`, Farmer's `tools/test_goals.lua` and Equipment's
  `tools/test_alts.lua`. This rule is in every addon's notes; keep them the
  same.

### Mute All Sounds

A player asked, the owner said build it (2026-11-12), in all five addons:
one box quiets every sound every Blackthornes addon plays. "Mute All
Sounds:" on the General page under Effects and `/beq mute [on|off]`; off unless ticked. It lives on
the shared choices board (`UI/SharedChoices.lua`, the same file in all
five): `SharedChoices:SetMute(on)` sets it and tells the others,
`ns.Muted()` answers every play call, and each addon keeps it in its own
account save as `muteSounds` and `muteSoundsAt` (never rename them). Each
joins with a reader of those two (`Join(name, write, readMute)`), read at
the first sound after its save loads, the newest winning, so an addon that
was off when the box was ticked still goes quiet. Every `PlaySound` and
`PlaySoundFile` asks `ns.Muted()` first, fallbacks too; a new sound must
as well. Warnings still show on screen and in chat. Tested in
`tools/test_housekit.lua`.

### Writing for players

Every word a player reads (labels, buttons, tooltips, Settings rows and
their descriptions, empty lists, chat lines, slash command help) reads the
way a friend who plays would say it: plain, warm and human. Write it at a sixth grade reading level. Short
sentences in everyday words, contractions welcome. Say what the player
sees or does, not how the addon works inside. No hype or sales words
("seamlessly", "effortlessly", "now you can", "powerful"), no filler, no
em-dashes, and no questions to the reader. The German in
`Locale/deDE.lua` changes with the English, in the same informal "du"
voice. Farmer's play cheers keep their "!" (drop-quality cheers, goal
marks, streaks, "Up to #N!", "Goal done: X!"), and `About.NOTE` is the
owner's own wording. This rule is in every addon's notes; keep them the
same.

### The owner's standing rules (all the addons)

- **Every list is dark glass** (the owner, 2026-10-12, after Farmer's Kills & Loot
  panel was given the look of Tradeskills' queue). Rows or lines take
  `glass` and `glassAlt` in turn, by place, with a 1 px `border` line
  (alpha 0.6) under each; under the mouse `glassHover` and a gold edge,
  only on that row; the row picked or open is `glassActive` with a bright
  gold edge down its left. Never the older `row`/`rowAlt` bands for a
  list, a panel's lines or cards. A gradient fades through
  `Theme.LightGradient` or is hidden, never with SetAlpha alone (it stayed
  lit on Forever). This rule is in every addon's notes; keep them the same.
- **Check that it's clear to post.** Anything that goes public (a
  release, a CurseForge page, a post) is checked for private or unexpected
  content first, and nothing is published or uploaded without the owner's
  go-ahead. Merging a release PR tags and
  uploads it, so it waits for his word.
- **Keep his data safe.** Never commit saved variables, tokens or anything
  from his machine; the upload keys are repository secrets he sets himself,
  so never ask him to paste one anywhere.
- **Changelogs come from git history.** Work out what changed since the last
  tag from the merged PRs and commits (`git log vX.Y.Z..origin/main --merges`);
  never ask the owner what went in. Claude drafts the CHANGELOG section in a PR;
  On the owner's word the PR merges, and GitHub tags and uploads it.
- **A checkout shows the real version number** (the owner,
  2026-10-12). `ns.RELEASED_VERSION` in `Core/Init.lua` is the newest
  `## X.Y.Z` in CHANGELOG.md, shown when the packager has not filled in the
  TOC's `@project-version@` (he plays from a clone). The release PR that
  writes the CHANGELOG section changes it too; `tools/check_release.py`
  refuses a tag it does not match, and `tools/test_check_release.py` fails
  while the two disagree. This rule is in every addon's notes.
- **Every reply that ships code says the PR is ready and whether the game
  needs `/reload` or a full restart** (a full restart when a file is added,
  removed or renamed, or the TOC changes). Merging, pulling and tagging go
  through the project's own steps, never by hand on github.com or in
  GitHub Desktop.
- **CurseForge descriptions are features only.** Leave out privacy notes and
  any explanation of public emotes or their switches. Those belong in the
  README and CHANGELOG.
- **Forever is not retail for classes either.** The owner: Forever is its own game. Hunters have classic-style talent trees (Beast Mastery,
  Marksmanship, Survival; Survival fights in melee), not a spec picked from a
  menu, so `Logic/Weights.lua` judges by the spec with the most points. Never
  assume a retail API or stat exists: check with `/beq probe` and record what
  it finds in `docs/FOREVER_API_FINDINGS.md`. Forever has no classic
  talent-tab calls: each class has one trait tree (`C_ClassTalents`,
  `C_Traits`) holding all its specs side by side, so `Weights:TraitPoints`
  counts ranks by column, split where `SPECS.<CLASS>.columns` says. All nine
  classes' layouts have been probed (2026-09-30): the same split
  (`CLASSIC_COLUMNS`) in classic's tab order.
- **Smooth play comes first, but never at the cost of looks** (the owner,
  2026-10-09, after a hitch while crafting). Nothing on a timer or
  OnUpdate rebuilds or re-places a whole list, map or set of markers when
  only one thing moved: keep what is drawn, and redo only rows or pins
  whose inputs changed (a per-row key, a version number). Bag, loot,
  cast, skill and profession-list events arrive in bursts, several per
  craft or loot: coalesce them, read only what they changed, and skip
  work for windows that are hidden. Work over hundreds of items (recipes,
  sources, saved spots) is spread over frames (a worker with a small
  per-frame budget) rather than done in one frame, and shown when done.
  Clicks and typing still answer at once. The two causes found: Farmer's
  minimap markers gathered, sorted and re-placed every saved spot once a
  second because the clock second was in their redraw key (now only the
  fade moves, `MapMarkers:FadeMinimap`); and on every craft Tradeskills
  re-read every recipe in the profession window and repriced the whole
  craft pane in one frame (now `Recipes:NothingNewMidCraft` skips the
  re-read mid-run and `CraftPanel:RefreshInSlices` spreads the pane over
  frames). Visuals and usability are never traded away for speed. This
  rule is in every addon's notes; keep them the same.
- **The client is WoW: Forever, a retail engine** (`## Interface: 16001`,
  modern Lua), not 1.12. Instances hand addons secret values that raise when
  compared, concatenated or formatted, so read client values inside a pcall.
  Registering an event the client does not know raises too, which is why
  `ns.RegisterEvent` wraps it.

### Fold in fresh data at each release

Every release of this addon starts with a fold-in of fresh data from the
live game (the owner, 2026-11-07), even when nothing else about the data
changed: the release stages the owner's account save and the game's
English caches, read only, from his live Forever folder (the path is in the
project's release steps), runs the tools below, runs the tests and commits
the data in the release PR as "Refresh shipped data". Never announced (no
CHANGELOG, NEWS, What's New or post), never the save or caches committed,
nothing else copied out of them. A release whose only change is new data
does not ship on its own. If his PC can't be reached, the release asks him
once (Try again or Skip it); it never skips without saying. If the game
patched since the client tables were last pulled, those are refreshed
first.

After Farmer's fold-in (its `Data/Data_Harvested.lua` feeds the boss drops):

- `tools/forever_npcs.py <Blackthornes_Equipment.lua>`
- `tools/forever_quests.py --shared <save>`
- `tools/forever_vendors.py --shared <save>`
- `tools/forever_dungeon_quests.py --shared --tables <tables> --cache
  <questcache.wdb> <save>`
- then `tools/forever_drops.py <Blackthornes_Farmer folder>`.

When the client tables or Tradeskills' recipes were refreshed:
`tools/make_bags.py <tables folder> --build <build>`, and look again at its
`DROPS` when Farmer's drops changed (see "Your bags on My Gear").

### Window spots

A player asked, the owner said build it (2026-11-12), in all five
addons: windows remember where they were dragged. `UI/SharedWindow.lua`
(FILE_VERSION 8; `UI/WhatsNew.lua` FILE_VERSION 7) keeps the one
window's spot beside each game window it docks to, once the player drags
it there (`SharedWindow.Dropped`, account wide in every save as
`oneWindowDockSpots[place]`), and small windows signed up with
`SharedWindow.KeepSpot(frame, key)` keep their top left in
`windowSpots[key] = { x, y }`, kept on screen when placed again. Never
rename either. Tradeskills' sell list drawer can be dragged too
(`PostPanel:MakeDraggable`, `SaveSpot`, `ns.db.postPanelSpot`). "Window
Spots:" Set Default on the General page (Tradeskills: its look page) and
`windows reset` on each addon's command run `SharedWindow.ResetAllSpots`,
which clears both keys and calls each addon's own reset
(`SharedWindow.AddSpotReset(name, fn)`); sizes, settings and data stay.
Chat says "Every window is back in its first spot." Tested in
`tools/test_sharedwindow.lua` and each addon's settings test
(Tradeskills: `tools/test_resetwindows.lua`).

### Plain prose everywhere (the owner, 2026-11-21)

The owner shared these six rules for writing and asked that they be kept
from now on, in every addon's notes. They cover every piece of prose:
player words, notes, commits, PR text, release notes, Discord drafts and
replies to him.

1. Say plainly what you mean, without stock metaphors, similes or other
   figures of speech.
2. Use a short word wherever a short one will do.
3. Cut every word you can, but keep the context the reader needs.
4. Use the active voice wherever you can: say who did what.
5. Use an everyday English word, or the reader's own term, instead of a
   foreign phrase, a scientific word, jargon, or a word or abbreviation
   you made up during the work.
6. These are defaults, not hard limits. Break any of them sooner than say
   anything outright barbarous.

Review every prose output against these rules before delivering. They sit
beside "Writing for players" (sixth grade, warm, no em-dashes), which still
holds for every word a player reads.


## Shelves, dock places and the All Addons page (2026-11-16)

The owner said "build them all" for the UI cleanup ideas (2026-11-16). What
landed in `UI/SharedWindow.lua` (FILE_VERSION 8, the same file in all five;
`UI/WhatsNew.lua` stays FILE_VERSION 7):

- **More dock places.** `PLACES` adds `bank`, `stable`, `character` (the
  character sheet, hooked once by `SharedWindow.HookPlaces`) and
  `profession`. The newest place open wins; closing it falls back to the
  one still open. Never Hide/Show a game frame: they are only read.
- **The free side.** `SharedWindow.PickSide` measures room right and left
  of the game's window (bags count) and picks the side that fits; if
  neither does, the one window shrinks to the gap, never below its
  smallest size. A spot dragged by hand (`oneWindowDockSpots`) still wins.
- **Shelves.** One board for floating pieces, `_G.BlackthornesShelves`,
  so no two start on the same spot. `top` runs down the screen's top
  middle (gold bar, arrows, XP bar, shards, sell marked, mail tally, gold
  goal, upgrade banner, notes last); `right` runs down the right side, left
  of the quest list (auctions, Guide Me, Upgrade Tracker, upgrade quest).
  Order is `SHELF_ORDER` by kind; an unknown kind gets 80. Call
  `SharedWindow.ShelfPlace(frame, shelf, piece)` only when the piece has
  no saved spot: a dragged piece keeps its spot and leaves the shelf.
  Re-laid after a fight, never on a timer.
  Pieces: Farmer arrow, recap, rank-up; Equipment quest arrow, banner,
  Upgrade Done, Upgrade Tracker, quest panel; Pets arrow, Pet XP bar,
  Shard Tracker; Tradeskills gold bar, auctions, mail tally, arrow;
  Butler arrow; the shared Guide Me card and `UI/Notice.lua`.
- **The gear on the rail** opens the All Addons settings page of the
  addon showing (each joins with `allAddons = function() ... end`).
- **All Addons page.** The rows every General page repeated moved to one
  page, `all`, first in the switch: Window Style, Text Size, Effects, Mute
  All Sounds, Combine Addon Buttons, One Window, Window Spots, Sister
  Addons, and What's New with one "After Updates:" drop-down (Show With
  Motion, Show, Off; `SettingsPages.AfterUpdatesControl`) in place of its
  two boxes. Same saved keys, nothing renamed, no saved choice changed.
  Window Size stays on General: it is per addon. The page hides from the
  switch while One Window is on (the gear reaches it). Farmer's page is
  left to the Farmer settings work.
- **SettingsPages** (Farmer, Equipment, Pets, Butler): the page switch
  wraps to a second line, and `opts.barCap` caps `BarWidth` (Farmer
  passes 724). `Page:SetHidden(key, hidden)` hides a page from the switch.
- **Tradeskills only:** at the profession window the craft pane is the
  one window's Crafting tab (`UI.DOCK_TABS`, `TSTabs:AtDock`,
  `CraftPanel:IntoOne/OutOfOne/BackBeside`), with Queue, Profit, Prices
  and Settings beside it. At the mailbox the mail list is its Mail tab
  while it has something on it (`QueueMailPanel:HasWork`). Off One
  Window, or in a fight, both hang beside the game's window as before.
- The new words (All Addons, ALL BLACKTHORNES ADDONS, WHAT'S NEW, After
  Updates:, Show With Motion, Show, Off, Crafting, Mail) wait for the
  owner's yes; change them in all six languages if he picks others.
- Tested in `tools/test_sharedwindow.lua` (sections 13 to 16),
  `tools/test_settingsscroll.lua`, each addon's settings test and
  Tradeskills' `tools/test_onewindow.lua` (section 7).

## Checking a change

The owner said yes (2026-11-16) to five ideas from the Claude Code team's
writeup on verification, in all five addons, after fixes kept passing the
tests and then needing a fix in game (the one window snapping back mid-drag,
TSM Sold a Day). The same in every addon; keep them the same.

- **The verify recipe** (`.claude/skills/verify/SKILL.md`), followed before
  every PR. A bug fix starts with a test that fails the way the game failed,
  then passes with the fix. The steps are acted out in the fake game
  (`tools/testenv.lua`, or Tradeskills' module stubs), and when the fake game
  allowed something Forever does not, it is fixed in the same PR.
- **The change checklist** (`Docs/change-checklist.md`,
  `tools/checklist_for_change.py`). Past misses, each with a trigger read
  from the diff (`Files:` a path pattern, `Lines:` a pattern on changed
  lines), a `Check:` and a `Why:`. The tool prints only the items a change
  touches. A miss a diff could have shown gets an item in its fix's PR; an
  item goes when the code it guards does. `tools/test_checklist_for_change.py`
  checks every item is whole.
- **How it was checked.** Every PR body ends with `Checked: tests | fake
  game | in game | none yet` (each that is true) and `Not checked:` (what
  only the real game shows). "in game" only after the owner saw it.
- **House rules** (`tools/check_house_rules.py`, tested by
  `tools/test_check_house_rules.py`). Looks at lines a change adds, against
  origin/main: em-dashes, hype words and questions in `L["..."]` and
  `L.Format("...")`, and the old `row`/`rowAlt` list bands. A line kept on
  purpose ends with `-- house-ok`. `--all` reports the whole addon (older
  lines still use the old bands in a few places) and never fails. CI runs it
  on each change as warn only.
- **Stray colors** (the owner said yes, 2026-12-02, from the design review):
  the same check flags color numbers written outside `UI/Theme.lua` in
  added lines: `SetColorTexture`, `SetTextColor`, `SetVertexColor`,
  `SetBackdropColor`, `SetBackdropBorderColor`, `SetStatusBarColor`,
  `SetShadowColor` or `CreateColor` given three plain numbers, and a
  `|cffRRGGBB` or `"#RRGGBB"` in a string. Take the color from a Theme key,
  or add a key to Theme.lua. Colors the game sets pass (`STOCK_COLORS`:
  white, black, item quality colors, gold, silver and copper coin colors,
  the game's yellow `1, 0.82, 0`). Older lines are left as they are; `--all`
  lists them.
- **Always-true tests** (property tests): `tools/test_properties_window.lua`
  (the same in all five: a window's spot comes back at any UI scale, the
  size setting stays in range), `tools/test_properties_serialize.lua`
  (Farmer and Tradeskills: shared data comes back the same, broken text
  never raises), and `tools/test_properties.lua` (Tradeskills: Characters:Same;
  Butler: Errands:IsMe). Fixed seeds, so a failure repeats. The window test
  found that `SharedWindow.Clamp` let not-a-number through (2026-11-17); the
  owner said fix it, and a bad size in a save now reads as 100
  (`UI/SharedWindow.lua` FILE_VERSION 12, in all five).
- **Three tries, then ask.** A check still failing after three rounds stops
  the work. Never skip, loosen or rerun a test to get green.

## A fishing pole in hand

A player's report (2026-11-18, on 1.12.2): swapping between a fishing pole
and a weapon froze the game for 3 to 10 seconds every time. A pole is no
weapon to measure by, so with it in hand every weapon looked like an
upgrade, and each swap passed on PLAYER_EQUIPMENT_CHANGED and
BAG_UPDATE_DELAYED, threw every verdict away and looked at all the gear
again, both ways. Now while a pole is in the main hand the weapons worn
before it stand in for it (`Data/Items.lua`): `Items:Equipped(16/17)`
answers with them, `WornSignature` and `BagSignature` read as before the
swap (the pole as still in the bag slot its weapon now fills, the off hand
as still worn), so `ns.NothingChanged` holds the swap back. `Items:WornNow`
reads what is really worn (`Wear.IsWorn` uses it). The weapons are kept per
character as `weaponsUnderPole = { main, off }` (never rename it), learned
whenever a real weapon is in hand; with none known the pole is what is
worn. Tested in `tools/test_gearswap.lua`. Not yet seen in game.

## The swap gem (One Window toggle, 2026-11-19)

The owner asked for a toggle on each window to swap between the one window
and each addon's own windows, and said build it from the mockup
(2026-11-19). A gold gem sits left of the fold gem on every real
Blackthornes window, so the gems run swap, fold, close. On the one window it
shows two panes and splits ("Split Into Own Windows"); on an own window it
shows one pane with a rail line and joins ("Join Into One Window"). Floating
arrows, bars, trackers, the Zone Board and similar pieces get none.

- `UI/SharedWindow.lua` (FILE_VERSION 17 since the fold stopped catching the mouse, the same in all five):
  `SharedWindow.AddSwap(frame, key)` puts the gem on a dressed window's
  trim (so it hides with the trim inside the one window); `key` nil is the
  one window. `SharedWindow.Swap(key, join)` is its click. Split: the
  addon showing is asked its tab, `SetOn(false)` closes the one window,
  then the addon opens on its own on that tab. Join: every addon closes its
  own windows, `SetOn(true)`, then the clicked addon opens in the one
  window on the same tab. In a fight nothing moves; it runs at
  PLAYER_REGEN_ENABLED (`hub.swapAfterFight`).
- Same `oneWindow` / `oneWindowAt` keys, no new setting or key. The "One
  Window:" box reads `On()` as Settings refreshes, so it follows.
- Each host gives three optional calls beside `enter` and `leave`:
  `tab()`, `show(tab)` (opens in the one window or its own as the choice
  now stands, through its Route) and `hide()`. Without them a split falls
  back to `open` and a join to `SharedWindow.Open(key)`, so an older
  copy still works.
- Here: the gear window, Dungeon Quests, Dungeon Loot and Settings (`FinderUI` in `UI/FinderWindow.lua`) carry the join gem.
- Words: the six tooltip strings in every locale (deDE from the mockup).
- Tested in `tools/test_swapgem.lua` (the same in all five) and
  `tools/test_swapwindows.lua` (this addon's windows in the fake game).
  Not yet seen in game.

## An empty realm name (Forever 1.60.1)

Forever 1.60.1 (a hotfix, announced 2026-11-20) makes GetRealmName, GetRealmID and the C_BattleNet realm fields hand back "" or 0, and scrambles the realm, server and spawn parts of Creature, Vehicle, Pet and GameObject GUIDs (player GUIDs are not named). Every reader of a mob, vendor or trainer ID from a GUID takes any text in parts 2 to 5 (`[^%-]+`), never `%d+`; a new one must too. The gear note and the class training note are rewritten at each login, so a blank realm would have wiped the saved one: `Alts.Realm()` and `ClassTraining`'s `CT.Player()` fall back on this character's saved note. `Logic/ClassTraining.lua` is the same in Butler. Tested in `tools/test_alts.lua` and `tools/test_classtraining.lua`.

Old records (a player's report, 2026-11-22): a player's save held notes from the beta realm ("Classic Beta PvE", copied over with the save) and an older note of the character playing under another key. Once the realm read empty, and the playing note had kept no realm, every note passed the realm test, and the old note of the one playing was judged as an alt (an upgrade line for the character at level 12, while the player was on it at 21). Now `Alts.Realm()` falls back on the newest note of an alt sharing the key's server part (`Player-<server>-`), never a beta realm's; `Alts.SameRealm(note, realm)` is the one realm test and, when either side is unknown, still leaves out a beta realm's note; and `Alts:IsPlaying(key)` is the one test for "the one playing": the GUID, or a note with the same name, class, side and realm (unless Tradeskills knows both by whole names that differ). `BestFor` and `BetterElsewhere` skip it. Nothing is deleted: the Settings picker shows a note's realm when it is not this one ("NAME (Classic Beta PvE)"), and Forget clears old notes (it still refuses only the GUID playing). Tested in `tools/test_alts.lua`.

## The tooltip block (shared item tooltip lines)

The owner said build it (2026-11-21, from the UI pass mockup), in Farmer, Tradeskills, Equipment and Butler. Every Blackthornes line on an item tooltip goes on in one block: a blank row with a thin gold line of our own on it (a texture, hidden when the tooltip clears), then each line as a yellow name ending ":" on the left and a white answer on the right, no blank rows between addons, "Hold Shift for more." last and once. `UI/TooltipBlock.lua` is the same file in the four (FILE_VERSION 2; a fix belongs in all four). `_G.BlackthornesTooltipBlock` holds the parts and the one hook (the item post call, else OnTooltipSetItem on GameTooltip, ItemRefTooltip and the shopping tooltips); the newest copy's writer wins. Each addon works out its own lines and hands them over with `TooltipBlock:Provide(part, section, order, fn)`, `fn(tooltip, data)` returning lines and whether one was held for Shift; it no longer writes item lines itself.

Order: price (Tradeskills `Tradeskills:price` 1, Butler vendor prices `Butler:price` 2), source (Farmer `Farmer:source` 1 "Farm At:", Equipment `Equipment:source` 2 "Drops From:"), advice (Equipment `Equipment:advice` 1 "For <spec>:", "For <alt>:", "Best Enchant:", "Weapon Master:", the suffix name or "Random Roll:", "Crafting:"; Butler `Butler:advice` 2 "Butler Says:"), holders (Butler `Butler:holders` 1 "You Have:", "Your Characters:"). Tradeskills maps its line names to the block's at write time (`ItemTooltip.BLOCK_LABELS`), so other windows keep "Demand" and the like; the stack count is read from the tooltip owner's bag slot. Pets' taming lines, Farmer's kill lines and Tradeskills' enchant spell lines are not item tooltips and are left alone. Tested in each addon's `tools/test_tooltipblock.lua`.

Shift lines open at the bottom (the owner said build it, 2026-11-26, Tradeskills idea 8, a player asked). A line that shows only because Shift is held carries `shift = true`; the board writes every other line first, then a second blank row with its own thin gold line (`shared.shiftRules`, hidden on clear and at each write), then the Shift lines, each group in the block's order. Holding Shift adds to the bottom and nothing above moves. Each line keeps its Off, Shift or Always choice; a line on Always never gets `shift`. Detail lines that show only while Shift is held whatever the choice (Tradeskills' crate extras, Average Paid, Used In recipes) are always `shift`. The hook on OnTooltipCleared calls the newest copy's `Forget` (`shared.handlers.Forget`). No setting of its own: the hint shows only while a line is on Shift, so setting every line to Off or Always on the Tooltips page takes it away.
## The window key (2026-11-21)

The owner said build it (UI pass, keys and Options line): every addon has
one entry on the game's Key Bindings page, "Open or close the window", under
its own header. It is the first binding in `Bindings.xml`
(`<ADDON>_TOGGLE`, the header moved onto it) and runs `UI:Toggle()`, the
same call as the slash command on its own, so with the one window on it
opens or closes this addon's tab. No key is set for the player. The words
are Tradeskills' (`BLACKTHORNESTS_TOGGLE`), the same in six languages.
Tested in `tools/test_windowkey.lua`.
## Warm glass (2026-11-21)

The owner said build it from the UI pass mockup (ui-pass-1-warm-glass): the
house palette moved from blue-black to warm brown-black in every addon's
`UI/Theme.lua`, the same values in all five. `panel` #1A1611, `glass`
#17130E, `glassAlt` and `well` #0F0C08, `glassHover` #201A12, `border`
#4A3C24 (row lines at 0.6), `borderLit` #6B5A3A, `window`, `header` and
the old `row` keys warmed to match; `glassActive` #241F14 is unchanged.
Plain text (`text`) is white, `muted` #9B927C and `dim` #7A715E, and
`ns.COLORS.muted` and `text` follow. A new key, `heading` (#FFD100, the
game's yellow), colours column headings; the heading that sorts the list
is `text` (white) with its arrow. Gold rim, buttons and gems are untouched,
and so are the Blizzard window style (`UI/BlizzardLook.lua`) and the shared
files' fallback palettes. New lists use these keys, never numbers.
## Item rows answer the game's clicks

The owner said build it (2026-11-21, from the UI pass mockup 5): every item
row in all five addons answers the clicks the game's bags do.
`Widgets.ItemClick(itemID, link)` in `UI/Widgets.lua` (the same helper as
the sisters): Shift-click (`IsModifiedClick("CHATLINK")`) puts the link in
the chat box only while one is open (`Widgets.ChatBoxOpen`); Ctrl-click
(`DRESSUP`) tries gear on, by `item:ID` while it loads. The game's
`HandleModifiedItemClick` does the work where it is there, else
`ChatEdit_InsertLink` / `DressUpItemLink`, in pcall. `Widgets.ItemTryOn`
is Ctrl alone, for rows that already linked with Shift (the Finder's owned
and upgrade rows, the hunts panel, the ignored list); `ItemClick` is used
where rows had neither (the Finder's slot buttons for the worn piece,
dungeon loot rows, the upgrade quest's offer, its other picks and the slot
upgrades list). Quest rows still link the quest. Tested in
`tools/test_itemclicks.lua`.

## The speed engine (rework step 1, 2026-11-23)

The owner approved a full rework of this addon (2026-11-22) in seven
steps, engine first. This is the engine. Nothing a player sees changed;
the old windows read it through the same finder calls as before.

- **The frame worker** (`Core/Worker.lua`, `ns.Worker:Run(build, finish,
  calm)`): `build(pause)` runs a few milliseconds a frame
  (`Worker.SLICE_MS`, 4) and rests at `pause()` once the frame's share is
  used. Every job shares the one share. A `calm` job rests while the
  character fights and goes on at PLAYER_REGEN_ENABLED. It is the
  finder's old slicing moved out. Only the gear list's login job is calm.
  The finder's scans still run in a fight: the upgrade quest's panel says
  "Looking for your next upgrade..." and looks again every few seconds
  until its scan is in, and that must not last a whole fight. Making
  scans calm belongs with the new panel (step 4). `/beq perf` still
  times the worker as "Finder:background slice".
- **The gear list** (`Logic/GearList.lua`): each item is sorted once a
  session as never for this character (`false`: the data's class or race
  limit, armor the class can't wear, not gear), `"skill"` (a weapon or
  off-hand piece with no skill for it; sorted again on
  `Finder:ForgetVerdicts`) or its slot kind (`"INVTYPE_HEAD"`). Only the
  data and the client's instant item table are read (`Items:Kind`), so
  nothing is asked of the server. At login `GearList:Make` sorts every
  row on the worker; a row met earlier or learned in play is sorted when a
  scan reaches it. Level, sources, quests done and a tooltip's
  "Classes:" line stay the finder's to check, so the list never hides
  gear the finder would show. Not saved.
- **Verdicts kept by slot** (`Logic/Finder.lua`): a kept verdict records
  the slots it leans on (its own; both hands for anything held; both
  rings; both trinkets) and whether it leans on hit or on a set.
  `Finder:LookAtWorn` compares the worn gear with the last look, slot by
  slot, read from the gear and not from an event. A changed slot bumps
  `slotLooks[slot]` and sets `toLook[slot]` (cleared
  when a whole scan finishes). A piece with hit taken off or put
  on, or any change to a hand, bumps `hitLooks`; a set piece bumps
  `setLooks`. `Finder:Kept` drops a verdict whose stamp (the sum of what
  it leans on) moved. So a helm swap judges the heads again and nothing
  else. Level, weights, talents, weapon skills, the skip setting and
  dual wield (`Finder:VerdictKey`) still start every verdict afresh.
  `Finder:JudgeKey` is unchanged: it still says when a scan is out of
  date.
- **Sources only for upgrades**: `Finder:Build` passes by an item whose
  kept verdict is no upgrade without working out where it comes from
  (`Finder:Candidate` does that for the rest). `found.checked` may count
  such an item whose sources have since closed; nothing reads it.
- **Clocks**: the minimap button hooks the minimap's OnSizeChanged in
  place of a look every 5 seconds (the ticker stays as the fallback when
  the hook fails). Two tickers were left on purpose: the upgrade quest's
  landing watch runs only during a flight that crossed a zone and covers
  a client that sends no PLAYER_CONTROL_GAINED (a player was sent to the
  wrong zone, 2026-10-09), and the dungeon door note every 2 seconds is
  what learns a door's spot on Forever (a zone event is too far from the
  door, and the loading screen noted nothing, 2026-10-23). Both are a
  read or two, not a scan. Replacing them needs an event seen in game
  first (`/beq probe`).
- **Not done yet**: a level still judges everything again (in slices);
  the plan's "only the gear that level opens" waits for a later step.
  Tooltips and bag arrows still judge through `Compare:JudgeCarried`.
- Tested in `tools/test_engine.lua`, which counts items sorted, items
  judged, sources worked out and timers made for a set of events. A
  change that brings the old cost back fails there.

## The Equipment window and My Gear (rework step 2, 2026-11-23)

Step 2 of the rework: the new window, its tab bar and the My Gear tab.
The mockup the owner approved is the plan's `my-gear.html`.

- **The window** (`UI/GearWindow.lua`, `ns.GearWindow`, the frame
  "BlackthornesEquipmentWindow"): one frame with a tab bar along its top
  and a page area under it. `Gear.TABS` is gear (My Gear), upgrades,
  enchant, dungeons, loot and settings (on the right, through the tab
  strip's new `spread` choice in `UI/Widgets.lua`). A tab is either a new
  page (`Gear:AddPage(key, module)`: the module has `Build(area)`, `Show`,
  `Hide`, and may have `Refresh`) or an old window. The old windows are
  laid into the page area the way they were laid into the one window
  (`FinderUI.oneArea`, `LayIn`), so every old tab works as before until
  its step replaces it. The old keys keep their names; steps 3 to 6 swap
  each for a page.
- **Who opens what**: `ns.UI:Show/Hide/IsShown` (`UI/MainWindow.lua`),
  `FinderUI:ShowTab`, `FinderUI:Route` and the minimap button all go
  through `Gear:Open(key)` and `Gear:Close()`. `Gear:Open()` with no key
  opens My Gear. `Gear.driving` is set while the window itself asks the
  old finder for a tab, so the two never call each other in a ring.
- **The one window**: Equipment's host is now `ns.GearWindow.host`
  (`enter`, `leave`, `tab`, `show`, `hide`), joined in `UI/Minimap.lua`.
  Inside the one window the frame is laid bare over the area and keeps
  its tab bar. `UI/SharedWindow.lua` did not change.
- **Saved keys**: the window reuses `finderPoint`, `finderRelativePoint`,
  `finderX`, `finderY`, `finderScale` and `finderMoved`, so it opens
  where the old window stood. New: `myGearView` ("figure" or "list") and
  the fold key "Gear" in `foldedWindows`. Nothing was renamed or removed.
- **My Gear** (`UI/MyGear.lua`, `ns.MyGear`): `MyGear:Read(found)` turns
  one whole scan into what the page shows: per slot the worn piece, the
  bag pieces that beat it, the best enchant (`Enchants:Line`) and up to
  three pieces to go and get (those to wear now before those for later:
  `MyGear.Later` is a level, a reputation or a far crafter), then the
  three cards (ready in the bags, next to go and get, at the trainer).
  Every draw reads that state. A click on a slot, a sort or a view change
  judges nothing. The bag pieces are judged once for each scan
  (`bagsFor`), so opening the page again judges nothing either.
- **When it looks**: `MyGear:Refresh` takes `Finder:Fresh()`, else asks
  `Finder:ScanInBackground` and draws when it is in. If the scan went out
  of date while it ran (gear changed, or the item answers settled), it
  looks once more; each scan clears the mark, so that stops. Events go
  through `RefreshSoon` (once per half second), and nothing runs while
  the page is hidden or the window is folded.
- **Buttons**: Put Them On hands every ready bag piece to
  `Wear:PutOnAll(links)` (new, `Logic/Wear.lua`): pieces the player asked
  for go on whatever "Put on upgrades" says, one at a time, after the
  fight when in one. Show Me How follows the next piece as the upgrade
  quest. See All opens the Upgrades tab on the slot.
- The "next to go and get" card takes the piece the finder shows first
  among those wearable now; an empty slot's piece comes first.
- Tested in `tools/test_mygear.lua`, `tools/test_mainwindow.lua`,
  `tools/test_onewindow.lua` and `tools/test_swapwindows.lua`. Not yet
  seen in game.
- Follows Find Upgrades' filters (a player's report on 1.18.0, 2026-11-24):
  `MyGear.Picks` keeps only picks with a source that
  `FinderUI:SourceFilter` lets through (From boxes, Only What I Can Get
  Now, This Zone Only), with only those sources, so the figure, the list,
  the cards and the sheet's arrows (`GreenSlots`) show what that list
  shows. Bag pieces still show. Tested in `tools/test_mygear.lua` (9).
- One more scan once every item answer is in (same report: My Gear showed
  4 upgrades, then 14 after Judge Gear As changed). While a page asks for
  more (`Finder:KeepsAsking`), the batches come in with no scan between;
  when the last settles, `Finder:AnswersSettled` marks the scan stale if
  any answer came after it began (`latestAnswers`), so the page looks
  again. The scan after that asks for nothing, so it stops. Tested in
  `tools/test_speed.lua`.


### Try It On (2026-11-26)

The owner said build it (improvement 7, from the mockup). "Show My
Character:" on the Gear page (`showMyCharacter`, off unless ticked; never
rename it) puts a `DressUpModel` of the player in the middle of My Gear in
place of the big ring (`MyGear:BuildModel`, `PlaceMiddle`). Under it Now
and With Upgrade, and "Drag to turn" (OnUpdate only while the mouse is
held). The rating moves to a small ring under the level, and the colour
key moves to the top row in place of "Click a slot". With Upgrade puts on
`MyGear:TryLink()`: the side row last clicked (a click still follows or
puts on as before), else the slot's bag piece, else its best pick.
`DressModel` dresses only when the scan or the link changed, never while
hidden or in List. `/beq probe looks` found the model works on Forever.
Tested in `tools/test_mygear.lua` (10).

Bigger (the owner, 2026-11-26, the figure and "Fair" ring were too small):
with the character on, the name, level and rating (large word in an
11-pixel ring) sit at the top, the figure takes 262 high and reaches 24
past the middle on each side under the slot buttons (`MODEL_REACH`,
frame level of the figure), and Main Spec and Off Spec sit side by side
on a row under the foot slots. Unticked, everything goes back.
Still too small (the owner): the
ring is back to a big one, 34 across the radius with the rating word
inside in the title font and the upgrade count under it, at the top of
the middle. The name and level sit under the ring, over the empty top of
the figure (`MODEL_TOP` 96, 234 high).

### Another Player's Gear (2026-11-26)

The owner said build it (improvement 8, from the mockup). `UI/InspectGear.lua`:
inspect a player of your class and a house window beside `InspectFrame`
(hooked on `ADDON_LOADED` Blizzard_InspectUI) lists what they wear that
`Compare:Judge` calls an upgrade for you and that you can get (the
finder's scan pick, else `Finder:SourcesFor`; none means left out, so
other faction quest gear goes), biggest gain first, with the source line
and Track (`FinderUI:Follow`). Green arrows (`BagIcons:Arrow`) on those
`Inspect*Slot` buttons. The foot puts their rating
(`InspectGear.TheirRating`, your weights, each slot against the best you
know of) beside yours. Forever sends item IDs at INSPECT_READY and links
about a second later, so `Look` reads again up to `TRIES` (6) times,
`WAIT` (1) second apart, while an ID has no link. Nothing about the other
player is saved; all goes when the inspect window shuts. "Other Players'
Gear:" on the Gear page (`otherPlayersGear`, off unless ticked; never
rename it). Tested in `tools/test_inspectgear.lua`.
In a dungeon the game hands out GUIDs that raise when compared, so the
INSPECT_READY GUID and the last one read are compared only inside a pcall
(`InspectGear.Answers`, `InspectGear.IsOther`; bug pass, 2026-12-10).
More than ten pieces scroll under the mouse wheel (`InspectGear:ScrollBy`,
the owner's pick, 2026-12-25); the window never grows past ten.

## Find Upgrades (rework step 3, 2026-11-23)

Step 3 of the rework: the Find Upgrades tab and its side sheet. The mockup
the owner approved is the plan's `find-upgrades.html`.

- **The tab** (`UI/FindUpgrades.lua`, `ns.FindUpgrades`, the page key
  "find"): every slot's upgrades in one list, the biggest gain first. The
  filters stay down the left (FROM, SLOT, NARROW IT DOWN), Judge Gear As
  and Find run along the top, and the sheet on the right shows the row
  picked. It took the tab bar's place of the old Upgrades tab.
- **The old gear list** (`UI/FinderWindow.lua`) has no tab any more. Its
  window still holds the Enchants tab, so the code stays until step 6, and
  the key "upgrades" still shows the old list when code asks
  (`Gear:ShowTab("upgrades")`, `FinderUI:Show()`): the old suites test the
  filters through it. Nothing a player clicks opens it. What used to open
  it (the upgrade banner, the quest panel's Change, the slot pop-up's All
  Upgrades, `/beq find`, an old folded "Finder" button) calls
  `FinderUI.OpenFind()`. My Gear's See All calls `Find:SetSlot`.
- **One set of filters.** The page sets the old list's saved choices
  through the old list's own calls (`FinderUI:SetSource`, `SetZoneOnly`,
  `SetGetNowOnly`, `Finder:SetSoloOnly`, `SetQuestLevelsAbove`,
  `finderAhead`), so `FinderUI:SourceFilter`, the upgrade quest and the
  character sheet still agree with it. "Only What I Can Get Now" is not
  on the mockup; it stays, under NARROW IT DOWN, since the upgrade quest
  reads it. New saved key: `findSlot` (a slot group's first slot, nil for
  All Slots). Nothing was renamed or removed.
- **How it reads**: `Find:Read(found)` lays a scan out as one line an
  upgrade (ignored ones left out; a one-hander under both hands keeps a
  line for each). `Find:Filtered` applies the filters and counts each
  kind of source (the count ignores the source boxes, the slot and Find,
  so an unticked source still shows what it holds). `Find:Sorted` sorts.
  `Find:Narrow` runs those and draws; every tick box, slot, heading and
  letter typed calls it. None of them judges gear or starts a scan.
- **When it looks**: for now it takes `Finder:Fresh()`, else
  `Finder:ScanInBackground`, as My Gear does. Planning ahead needs a scan
  of its own (`Finder:ScanSliced`), kept as `aheadFound` until
  `Find:AheadKey` moves (the plan, `Finder:JudgeKey()` or
  `Finder.changes`). It never calls `Finder:Scan`: the old list scanned
  in one go on every click, which was the hitch. Events go through
  `RefreshSoon`; nothing runs while the page is hidden or folded.
- **Rows** are pooled (22) and only those in view are filled
  (`Find:Draw`); a row grows to wrap its words. The wheel moves three
  lines and stops at the last row. The upgrade quest says it changed
  often, so `Find:OnUpgradeQuestChanged` moves only when the quests
  followed or the ignored count did.
- **The sheet** (`Find:PaintSheet`): the item, its slot and kind, its
  gain, what you wear there, what it waits on, then WHERE TO GET IT:
  every place (`Find.Places`, the ones in your zone first, whatever the
  tick boxes say), as many as fit above the buttons, then "and N more".
  Buttons (`Find:Actions`): Make It My Quest (the old Follow; greyed with
  "Not a quest yet: ..." when it can't be), Track or Stop Tracking, Show
  on Map, Queue It, Ignore. They share one width, the longest label's.
- **Ignore for any item**: `UpgradeQuest:Ignore(itemID)` (new) adds to
  the same `upgradeQuestSkipped` list the quest panel's Ignore fills, and
  a tab whose quest it was picks another. Settings' Ignored list brings
  it back.
- A row's click picks it for the sheet (it used to follow it). Shift,
  Ctrl and Alt clicks and the right-click menu are as before.
- `Tracking:Changed`, `UpgradeQuest:Changed` and
  `Finder:QuestFilterChanged` now tell `FindUpgrades` (and the first two
  `MyGear`, whose handlers were never called).
- Tested in `tools/test_findupgrades.lua` (it counts judging, sources and
  scans for clicks, filters, typing, sorting and opening again). Not yet
  seen in game.

## Upgrade Quest tab and the small panel (rework step 4, 2026-11-23)

Step 4 of the rework. The mockups the owner approved are the plan's
`upgrade-quest.html` and `mini-panel.html`.

- **The tab** (`UI/UpgradeQuestTab.lua`, `ns.QuestTab`, the page key
  "quest", third on the tab bar). Four views as chips: Quest, Tracking,
  Done and Ignored (`Tab.view`, kept for the session). Quest shows each
  source's own pick down the left (a click runs `UpgradeQuest:SelectTab`)
  and the one being worked on at the right: gain, what it asks, steps,
  Also Good with Switch. The boxes along the top write the same saved
  choices Settings and the old panel wrote. `QuestTab:Open(view)` opens the
  window on a view; `/beq quest ignored` and Settings' Ignored button open
  the Ignored view.
- **The small panel** (`UI/SmallPanel.lua`, `ns.SmallPanel`, the frame
  `BlackthornesEquipmentPanel`): one thin bar with the tabs Quest,
  Tracking and Log. Quest shows the upgrade, the step to do now and five
  marks; a click on the step opens every step. The fold gem makes it one
  line (right-click: the round button, FoldWindow key "Panel"). The red gem
  turns the upgrade quest off and keeps its quests. Right-click opens the
  menu the old panel's buttons and Options held. The New Upgrade Unlocked
  pop-up (`BlackthornesEquipmentOffer`) sits above it and needs the panel
  on screen.
- **It stands in for the old panels.** While `SmallPanel.standsIn` is true,
  `QuestPanel:IsEnabled` and `TrackerPanel:IsEnabled` answer false, so the
  old quest panel and Tracking panel never show. Their code, the old
  Ignored window and their tests stay until step 6. A suite that tests
  them sets `env.OLD_PANELS = true` before `env.Load()`. Many helpers still
  live in `UI/QuestPanel.lua` (`ScaleOf`, `PositionFactor`, `OptionLines`,
  `ShowOnMap`, the size words); step 6 must move them before it removes
  that file. `QuestPanel:Unfold`, `ShowLog` and `SetPanelScale` pass on to
  the small panel.
- **The Log** reads `ns.QuestLog` and uses the quest log tab's secure item
  buttons: `QuestLogUI:PlaceItems` asks `SmallPanel:ItemSpots` where its
  rows are, and `WantsTrackerHidden` looks at the small panel's frame.
- **Saved keys, added only.** Account: `questPanelOff` ("Panel: Show"
  unticked), `questPanelLine` (one line), `questPanelSteps` (every step
  open). Character: `panelTab` ("tracking"), `upgradeQuestDoneList` (the
  newest 30 finished quests, written by `UpgradeQuest:NoteDone`). The panel
  reuses `questPoint`, `questRelativePoint`, `questX`, `questY`,
  `questScaleAt`, `questScale`, `questPanelSeeThrough` (SeeThrough id
  "panel" shares the key), `questLogTab` and `showTracker`. Never rename
  any of them. `upgradeQuestStepOnly` (Current Step Only) is not read by
  the new panel.
- **Scans rest in a fight.** The shared scan (`Finder:ScanInBackground`) is
  a calm job on the frame worker now: it waits out a fight and goes on when
  it ends, and the panel says "Your next upgrade comes after the fight."
  `UpgradeQuest:RetrySoon` puts its look off the same way
  (`retryAfterFight`). A window's own scan (`Finder:ScanSliced`) still
  runs, since the player opened that window. Counted in
  `tools/test_engine.lua`.
- A click on a source looks at the kept picks again (a judge each, as
  `SelectTab` always did) and starts no scan. Other clicks judge nothing.
- Tested in `tools/test_smallpanel.lua` and `tools/test_questtab.lua`.
- Not yet seen in game: dragging, the round button, the see-through level,
  the Log's item buttons, the pop-up's place, and how the right side fits
  a quest with many steps.

The small gold button after the tabs (the owner said build it, 2026-11-23,
from a mockup): `Panel.openTab`, 18 by 18, a scroll icon on a gold rim,
placed right after the last tab in `Panel:FillBar`, so it moves with
"Tracking N" and longer words. A click runs `Panel:OpenTab()` (the
Upgrade Quest tab). Tooltip: "Upgrade Quest" and "Opens the Upgrade Quest
tab." Hidden with the bar when folded. Tested in `tools/test_smallpanel.lua`.

The Search Again glass (the owner said build it, 2026-11-23, from a
mockup): `Panel.searchButton`, the same 18 by 18 gold button with the
game's `UI-Searchbox-Icon`, 4 pixels right of the scroll. A click runs
`UpgradeQuest:SearchAgain()`: `Finder:ForgetVerdicts()`, `rescan`, then
`Update()`, which starts a background scan when a tab wants a pick.
With a quest on every tab, or with the upgrade quest off, `Update()`
starts none, so `SearchAgain` starts the scan itself
(`Finder:ScanInBackground`) and calls `Changed()` when it ends, so the
glass lights again (fixed 2026-11-24). Nothing happens while
`Finder:Scanning()`; the glass dims then (`search.dimmed`). Tooltip:
"Search Again" and "Looks for upgrades again now." Tested in
`tools/test_smallpanel.lua`.

An empty source never hides an upgrade (the owner's report, 2026-11-24:
Quest was the picked source and had nothing, while Crafted held
Shadoweave Pants, so the panel and the tab said "No quest reward is an
upgrade right now."). `UpgradeQuest:Tab()` is the source on show: the
picked one (`PickedTab()`, the old `Tab()`), unless it has no quest, is
not still looking, and another shown source has one; then the first such
source shows. The saved `upgradeQuestTab` is not changed, so the pick
comes back once it has an upgrade. A source picked by hand this session
(`SelectTab` sets `handPicked`, `Follow` clears it) shows even when
empty. Tested in `tools/test_emptytab.lua`.

## Dungeons and Training tabs (rework step 5, 2026-11-23)

Step 5 of the rework. The mockups the owner approved are the plan's
`dungeons.html` and `training.html`. The tab bar is now My Gear, Find
Upgrades, Upgrade Quest, Dungeons, Training, Enchants, then Settings.

- **Dungeons** (`UI/DungeonsTab.lua`, `ns.DungeonsTab`, the page key
  "instances"). It took the bar's place of Dungeon Quests and Dungeon
  Loot. The left lists every dungeon and raid for this side (those with
  drops from `DungeonLoot:Dungeons`, those with only quests from
  `DungeonQuests:Build(true)`), with levels, upgrades and quests done; a
  heading sorts, a second click flips, a third goes back to levels. The
  right shows the one picked: each boss with its drops, the drop chance
  and the gain, then QUESTS INSIDE with where each starts, its reward and
  Show the Way. A wing ("189Library") shows the quests of its dungeon
  ("189").
- **Its counts cost nothing.** UPGRADES beside each dungeon is read from
  the finder's last whole scan (`Dungeons.Counts`: every upgrade to wear
  now whose places name a boss there). Only the dungeon picked has its
  drops judged (`DungeonLoot:Rows`, through the kept verdicts), and once
  they are all in its count is the list's own. A dungeon whose lowest
  level is above the character's reads Later. The wheel lays the same
  lines out again and reads nothing. Nothing runs while the page is
  hidden.
- **This Zone Only does not touch it.** The page reads the shared scan,
  which no zone box narrows, so dungeon and raid gear from any zone shows.
- **The old keys stay.** "dungeons" and "loot" still show the old windows
  when code asks (`Gear:ShowTab("loot")`), as "upgrades" does; nothing a
  player clicks opens them. `/beq loot`, `/beq dungeons` and Settings' two
  Open buttons open the new tab while `DungeonsTab.standsIn`. A suite
  that tests the old tabs sets `env.OLD_PANELS`, which clears it.
- **Saved keys.** None new. The dungeon picked is the old tab's
  `dungeonLootPick`, Hide Finished Quests is `dungeonQuestsHideDone`.
  Upgrades Only is for the session. `DungeonQuests:Build()` counts every
  quest the character can ever take.
- A click on a drop the finder holds a line for opens the upgrade lists'
  menu (`FinderUI.PickMenu`: Follow, Track, Show on Map, Queue It). Shift
  and Ctrl clicks are the game's own.
- **Training** (`UI/TrainingTab.lua`, `ns.TrainingTab`, the page key
  "training"). TRAIN NOW and COMING SOON are class training's plan
  (`ClassTraining:Plan`: the next level with spells, as the drawer showed
  it; `Logic/ClassTraining.lua` is shared with Butler and did not change).
  A right-click skips a spell; Show Skipped lists the skipped ones.
  Character: shows what another character has waiting, from its noted
  spell IDs (`TrainingTab.OtherPlan`); nothing there can be skipped or
  shown the way. The tab's name carries the count ("Training (4)",
  `Gear:SetTabText`; the tab is built wide enough for it).
- **Weapon skills.** `WeaponSkills:All()` (new) lists every skill the
  class can learn, known ones first, each with this side's cities;
  `WeaponSkills:MasterOf(subclassID)` and `ShowMasterOf` point the arrow
  at a weapon master without an item in hand. A skill an upgrade waits on
  (the bags' `ns.UI.untrained`, or a pick in the last scan with
  `result.skill`) says so. Skill names are the client's own spell names,
  else the data's English.
- **It stands in for the drawer.** While `TrainingTab.standsIn` the old
  header's Training button (it shows only on the Enchants tab) opens the
  tab and `TrainingDrawer:WindowShown` no longer brings the drawer back.
  The drawer's code and `tools/test_classtraining.lua` stay until step 6.
  `TrainingDrawer.Guide` and its `ClassTraining.OnChanged` hook still
  live in `UI/TrainingDrawer.lua` (the hook now also tells the tab): step
  6 must move both before it removes that file.
- The tab hears of a spell learned, a price or a skip through class
  training's own change call, and of a weapon skill through
  `WeaponSkills:Look`; it listens to no spell event itself. Nothing on it
  judges gear or starts a scan.
- Tested in `tools/test_dungeonstab.lua`, `tools/test_trainingtab.lua`
  and `tools/test_engine.lua` (the tabs start no scan and no ticker).
- Not yet seen in game: how the columns fit long names in other
  languages, the weapon masters' spots on Forever, the spell icons, and
  the Training tab's width with a two-digit count.

## Settings pages and the old windows removed (rework step 6, 2026-11-23)

Step 6 of the rework. The mockup the owner approved is the plan's
`settings.html`.

- **Settings is a tab of the Equipment window** (`UI/Settings.lua`,
  `ns.SettingsUI`, the page key "settings"). It has no window, rim or
  saved spot of its own. `SettingsUI:Show(page)` opens the window on the
  tab and then the page; `Toggle` closes the window when Settings shows.
  `/beq settings` and the game's Options panel go through them.
- **The page list** runs down the left, 150 px of dark glass under the
  Find a Setting bar: GEAR, STAT WEIGHTS, UPGRADE QUEST, CHARACTERS,
  TOOLTIPS, WINDOWS, ALL ADDONS, ABOUT. Keys: `gear`, `weights`, `quest`,
  `characters`, `tooltips`, `general`, `all`, `about` (`settingsPage`
  keeps its old values). `UI/SettingsPages.lua` is shared and was not
  changed: `SettingsUI:Rail(pages)` overrides `LayoutSwitch`, `BarWidth`,
  `Paint` and `Show` on Equipment's own pages object. Change the shared
  file in all addons together, or keep changes in `Rail`.
- Settings asks the window for width only. A tall page scrolls.
- **Stat Weights** (`UI/WeightsPage.lua`, `ns.WeightsPage`, `/beq
  weights`) is the old weights window as a page: Class and Spec
  drop-downs, the Every stat box, Use the Built-in Weights, stats and
  weapon types as dark glass rows. It saves what the window saved
  (`customWeights`, `weaponTypeWeights`). Tested in
  `tools/test_weightspage.lua` and `tools/test_weapontypes.lua`.
- **Characters** (`UI/CharactersPage.lua`, `ns.CharactersPage`): every
  character with its whole name, level and class, a Skip tick
  (`Alts:SetSkipped`) and Forget. Forget turns into "Forget this one" with
  Confirm for 4 seconds. The character playing has no Forget. Headings
  sort. Tested in `tools/test_forgetalt.lua`.
- **Tooltips** holds the five Off, Shift or Always rows that were on Gear.
  Gear keeps Show on Screen (12 boxes, Class Training and Auto Equip
  joined it) and Judging Gear.
- **Left out on purpose:** the OPEN buttons (the tabs do that), the Stat
  Weights row, Your Characters, and Current Step Only (its saved value
  stays; the small panel opens steps by a click).
- **Removed files:** `UI/FinderWindow.lua`, `QuestPanel.lua`,
  `QuestPanelMore.lua`, `TrackerPanel.lua`, `WeightsWindow.lua`,
  `IgnoredWindow.lua`, `TrainingDrawer.lua`, `DungeonQuestsWindow.lua`,
  `DungeonLootWindow.lua`. What the tabs still use from the old Upgrades
  list lives in `UI/FinderShared.lua` (still `ns.FinderUI`: source lines,
  row menus, the source and zone choices, `Follow`). `UI/MainWindow.lua`
  is a small `ns.UI` kept for callers (`Show`, `Toggle`, `RefreshSoon`,
  `ReadBags`, `/beq window`). `UI/QuestLogTab.lua` keeps only what the
  small panel's Log needs (menu, item buttons, the game's tracker). The
  Enchants tab is gone; its old key opens My Gear (`Gear.FORMER`).
- `Panel:ForgetGone` in `UI/SmallPanel.lua` lets the arrow go when its
  quest has left the log, as the old Quest log tab did.
- No saved key was renamed or dropped. Old spots (`settingsX`, the
  weights window's) are no longer read; Window Spots' Set Default still
  clears them, as before.
- `env.OLD_PANELS` and `standsIn` are gone from the tests and the code.
- Translations no code reads any more were taken out of the five
  language files (`tools/check_locale.py` lists them).
- **Left for step 7:** the sheet's arrows, docking, the banner stack.

## Out in the world (rework step 7, 2026-11-23)

Step 7, the last of the rework. The mockup the owner approved is the
plan's `in-the-world.html`.

- **Arrows on the character sheet** (`UI/SlotUpgrades.lua`): with the
  sheet open, a slot wears the bags' green arrow (`BagIcons:Arrow`) when
  My Gear's figure marks it green: a better piece you own, or one to get
  and wear now (`MyGear:GreenSlots(found)`, built on `MyGear:Owned`,
  `MyGear.Picks` and `MyGear.Mark`, which `MyGear:Read` uses too, so the
  two cannot differ). `SlotUpgrades:Mark` reads `Finder:Fresh()`, else
  shows the last scan and asks for one in the background.
  `MarkSoon` folds a burst into one look half a second later. Nothing
  runs while the sheet is shut (`SlotUpgrades.SheetShown`, read only).
  "Character Sheet:" (`slotUpgrades`) switches the arrows and the
  tooltip lines together.
- **Alt-click a slot** opens My Gear on that slot beside the sheet
  (`Gear:OpenBeside(slot, sheet)`, `MyGear:Ask(slot)`). The small
  floating slot panel is gone (its frame, rows, Track and Map buttons;
  My Gear's side has them). The window stands right of the sheet, or
  left when the right has no room (`Gear:PlaceBeside`), clear of its
  gold rim. A window already open stays put and only turns to the slot.
  In the one window, that window stands by the sheet itself (its
  `character` dock place). While `Gear.beside`, a drag or a resize saves
  the new key `gearSheetSpot = { left, top }` (UIParent units) and
  leaves `finderPoint` and `finderMoved` alone, so the window opened by
  itself stands where it always did. `Gear:Closed` ends `beside`.
  Window Spots' Set Default clears `gearSheetSpot`.
- **The percent under an arrow**: `BagIcons:Percent(button, result)`
  writes "+14%" under the arrow on bags, the bank, a vendor's wares and
  the loot window, with the loot roll's label (`LootRolls:Label`,
  `FitLabel`, `ExistingLabel`). An empty slot or a piece with no percent
  shows the arrow alone. Quest rewards keep the arrow alone: their
  button is the whole row, not an icon.
- **One stack at the top**: the banner, Upgrade Done! and note cards
  already took places on the shared top shelf (`UI/SharedWindow.lua`,
  2026-11-16). The gap found: Upgrade Done! joined the shelf after its
  first `Show`, so the shelf never heard the first plaque come and it
  stood on the banner. `Done.Join` now runs before the frame shows. A
  dragged banner keeps its spot (`toastSpot`) and takes no room. No
  shared file changed.
- Words: "Alt-click to see this slot in My Gear" replaces "Alt-click for
  upgrades you can track". Gone with the panel: "All upgrades", "Map",
  "Upgrades: %s", "this slot".
- Tested in `tools/test_sheet.lua` (counts scans and judging) and
  `tools/test_hunts.lua`. `tools/test_listlight.lua` went with the last
  window it checked. Not yet seen in game.
- **Resting on a slot** (a player's report, 2026-11-28): the game draws a
  hovered slot's tooltip five times a second and Forever says
  GET_ITEM_INFO_RECEIVED for the item shown on each draw. The kept tooltip
  lines (`Tooltip:LinesFor`) now stay through that (`kept.known`: only
  lines judged before the item's details loaded go when it arrives), the
  slot's list goes back on in the same pass as the draw
  (`SlotUpgrades:OnRedraw`, a tooltip post-call that writes the shared
  block first; `Keep` on OnUpdate stays for a client without the
  post-call), and "Tooltip Line:" on Off takes the list off too
  (`SlotUpgrades:ListShown`; the arrows stay with "Character Sheet:").
  Tested in `tools/test_tooltiploop.lua`. Not yet seen in game.

## Biggest Upgrade First (2026-11-23)

The owner asked for a setting that makes the Upgrade Quest pick the
biggest % gain first. "Biggest Upgrade First:" on the Upgrade Quest page
of Settings, under How You Gear Up, off unless ticked; saved account wide
as `upgradeQuestBiggest` (never rename it). While ticked, `Worth` in
`Logic/UpgradeQuest.lua` scores a pick by `UpgradeQuest.PercentWorth`
(the whole percent the player sees; an empty slot above all, gain over a
worn piece worth nothing next) plus ease / 10, so ease only breaks a tie.
Each tab still picks on its own, and every filter and gear rule stays
(This Zone Only, Solo, How You Gear Up, levels, reputation, Ignored). The
level-up offer (`LookForBetter`) uses the same score. Ticking or unticking
(`UpgradeQuest:SetBiggestFirst`) lets go of each tab's quest the player
did not follow by hand, so the tabs pick again in the new order; the
pick's why line reads "Biggest gain on this tab". Tested in
`tools/test_biggestfirst.lua`.

## Restore Defaults (Equipment Settings: Set Default)

The owner said build it, 2026-11-23 (a player asked how to reset settings),
in all five addons, from `Docs/mockups/restore-defaults.html` in the project
files. A row on the ALL ADDONS page under Window Locations (renamed from
Window Spots the same day): "Equipment Settings:" with Set Default. The
first click turns the words red and says Confirm; a second within
`SettingsUI.CONFIRM_WAIT` (4 s) runs `SettingsUI:RestoreDefaults()`: every
key in `SettingsUI.SETTING_KEYS` back to `ns.DEFAULTS` (else nil), every key
in `CHAR_SETTING_KEYS` back to `ns.CHAR_DEFAULTS` for the character playing,
then `settingsRestored` is set and the interface reloads;
`SettingsUI:SayRestored()` at login says "Every Equipment setting is back to
how it started." once. Never touched: gear, alts, stat weights, quests on
the Upgrade Quest tabs, window spots and the ALL ADDONS choices (text size,
window style, effects, mute, combined buttons, One Window, sister note).
`tools/test_restoredefaults.lua` clicks every Settings control twice and
fails if one writes a key that is in neither list nor its kept list: a new
setting must join the list.

## The step box (Your Way There, 2026-11-24)

The owner said build it, from the mockup `Docs/mockups/way-there-step-box.html`
(project files). `UI/TravelCard.lua` (the same file in all five) is no longer
a window of every step: it is one small row with the step you are on, its
small line with how far (the arrow's `state.note`), and "Step 2 of 4 · About
10 minutes". A small dial at the row's end uses the arrow's own art
(`Media/Arrow/Blade`, frame by `state.turn`); with no way to point (mode
`trip`: a Hearthstone or a ride) it shows a still gold dot. Stop and Show on
Map show while the mouse is on it.

It hangs under `Travel.Host.Hang()` when that frame shows (Equipment's small
panel, as wide as it, no gem of its own), else under `Travel.Host.Dial()`'s
`dial` (the arrow module: `frame` and `dial`), else where it was dragged
(`travelCardX`/`travelCardY`, never rename) or on the right shelf; the red
close gem sits in its corner whenever it is not under a panel (the owner
asked). The gem hides it for this place only. Always see-through (the owner
asked): glass at `GLASS_CLEAR`, solid on the mouse, every word outlined and
shadowed. While it shows, each arrow's `ArrowUI.Words` asks
`TravelCard:Words(state)` and keeps only its name. `travelCardScale` is no
longer read (left in saves). Tested in `tools/test_stepbox.lua` (the same in
all five). Not yet seen in game.

## Main Spec and Off Spec (2026-11-25)

The owner said build it from the mockup (`Docs/mockups/equipment-dual-spec.html`
in the project files). A player picks a Main Spec and an Off Spec, and the
lists show upgrades for both.

- **Saved keys**: Main Spec is the old pick, `charDB.spec` (never rename).
  Off Spec is `charDB.offSpec` (never rename), per character, nil for None,
  the start. The same spec as Main counts as None (`OffSpec:Key`). Set
  Default clears both (`CHAR_SETTING_KEYS`).
- **Where it is picked**: Settings' Gear page ("Main Spec:" was "Judge Gear
  As:", then "Off Spec:"), and the two drop-downs on My Gear, Find Upgrades
  and Dungeons (`FinderUI.MainSpecChoice`, `OffSpecChoice`,
  `SyncSpecChoices`; `SettingsUI:SetOffSpec`, `OffSpecChoices`). Auto reads
  "Auto (Retribution)" (`Weights:AutoSpec`). `/beq spec off <name|none>`.
- **How it judges** (`Logic/OffSpec.lua`): `OffSpec:Enter` sets
  `Weights.judgeAs` (so `Weights:CurrentSpec` answers the Off Spec, with
  why "offspec") and `Items.wornAs`, which `Items:Equipped` answers with:
  the best piece owned for the Off Spec in each slot, worn or in the bags
  (the outfit; hands are the best two-hander or best main and off hand
  pair, two-handers left out for a shield tank). So Off Spec gains are
  measured against that, and a piece carried is never offered again.
  `Weights:MainSpec` is the Main Spec whatever is judged. `Leave` puts all
  back. `Run` wraps one call. The worker calls
  `OffSpec:Settle` after every slice, so an error mid-scan leaves nothing
  entered.
- **The finder**: `Finder:SwapJudging` swaps the kept verdicts and what
  they lean on (`OFF_STATE`) with the Off Spec's set while entered
  (`Finder.offPass`). `VerdictKey` holds `judgeAs`. An Off Spec scan never
  writes `latest`, `stale` or `queue`. `Finder:ScanOff(ahead, done)` runs
  one on the worker (calm for now, not for Plan Ahead), kept per `ahead`
  in `offKept` until `OffKey` moves (outfit, level, weights, pick,
  `changes`). `OffFound`, `OffLatest`. Nothing runs with
  None.
- **What shows it**: Find Upgrades gets MAIN and OFF columns (`LayColumns`,
  sortable, key "off"), "Main only"/"Off only" tags, Show: Both, Main Spec,
  Off Spec (session only, `Find.show`), the footer "%d upgrades for %s, %d
  for %s.", and the sheet's "Main Spec:"/"Off Spec:" gains. My Gear marks
  a slot blue when only the Off Spec has a piece to get, lists those under
  OFF SPEC, and shows the blue key. Dungeons shows Off Spec gains in blue
  after the Main Spec's. Tooltips say "Main Spec: +97%" and "Off Spec: +42%"
  when either gains (`Tooltip.SpecLines`). Bags (outfit pieces), the bank,
  vendors (`MoreMarks`) and loot rolls get the arrow in blue
  (`BagIcons:Tint`, `OffSpec:OnlyUpgrade`); an outfit piece never gets the
  sell coin. Colour key `offSpec` (#58A6FF) in `UI/Theme.lua`, `offspec` in
  `ns.COLORS`.
- **What stays on Main**: putting gear on (`Logic/Wear.lua`), the upgrade
  quest, the small panel, Upgrade Done!, the character sheet's green
  arrows, quest reward arrows, Tradeskills and Butler (`Logic/Butler.lua`).
  Make It My Quest on an Off only row follows it like any pick.
- **Fixed 2026-11-26** (a bug pass):
  - The sell rule itself (`BagIcons:Sells`) leaves an outfit piece alone,
    so `Butler:Advise` never says `sell` for it. Before, only the bag coin
    skipped it and Butler said Sell for the tank set.
  - The hit cap for the Off Spec counts the outfit's hit
    (`OutfitHit` in Logic/Compare.lua): the client gives the hit of the
    gear really worn, so the difference between that gear and the outfit
    is added before the cap.
  - A quest followed by hand for the Off Spec is kept
    (`UpgradeQuest:OffWanted`, asked by `StillWanted` and `TankTwoHand`):
    while its item is an Off Spec upgrade, or is carried as the outfit's
    piece and not put on. Before, the next look dropped it with "you're
    already wearing something as good", since the Main Spec had no use for
    it. A quest the upgrade quest picks by itself is still the Main Spec's.
- **Fixed 2026-11-27** (a Discord report on 2.0.2: "+186%" on Resto
  shoulders in the bags over the Enhancement ones worn, and nine Main Spec
  upgrades in the bags with the Off Spec's gear on):
  - A carried outfit piece is judged against the outfit like anything
    else, so the Off Spec's set in the bags shows no blue arrow and no
    tooltip line (`RunReal` is gone). The mockup said so too: "a shield
    you already carry is not shown again".
  - With the Off Spec's gear on, the Main Spec is judged against its own
    gear: `OffSpec:MainStandIns` gives, for each slot where an outfit piece
    is worn and the Main Spec wants another, the piece Switch Gear noted
    in `swapBack` (while carried), else the Main Spec outfit's.
    `Items:Equipped` answers with it when `Items.wornAs` is not set, like
    the weapons under a fishing pole, and `OutfitHit` counts its hit. The
    finder sees it through `LookAtWorn`. Outfits and stand-ins are made
    with `making` set, so they read the gear really worn. Without a note,
    a better Main Spec piece that lands in the bags joins the Main Spec
    outfit and shows no arrow until the Main Spec's gear is back on.
  - Tested in `tools/test_offspecworn.lua`.
- **Fixed 2026-11-27** (a Discord report on 2.1.1: a Feral druid in a
  healing set put on by hand was told to swap the ring both sets share for
  the Feral ring; that flipped the page to Feral and offered "Put On
  Restoration Gear", which swapped it back, round and round; and My Gear
  showed the Feral gear while the healing set was on):
  - `Compare:JudgeCarried` no longer weighs a carried ring or one-hander
    against the other ring or hand when it is only "equipped" as a stand-in
    or outfit piece (not really worn in that slot): it is that piece, not a
    second copy.
  - `SwitchGear:State` calls the gear on the spec's whose gear is fewer
    pieces away (a tie is the Main Spec's), so one piece swapped by hand
    never flips it. With the Off Spec's gear on, `fill` holds the steps to
    its last pieces, and `SwitchGear:Go("off")` puts them on.
  - `OffSpec:MainStandIns` only stands in while the Off Spec's gear counts
    as on. With the Main Spec's gear on, what is worn is what counts.
  - My Gear follows the gear on (`MyGear.OffWorn`): with the Off Spec's on,
    it reads the Off Spec's scan, slots show what is worn, no Main Spec
    piece is offered, and Ready Now lists `fill`, put on through Switch
    Gear (`MyGear.PutOnReady`, the Level Up card too).
  - Tested in `tools/test_offspecloop.lua`.
- The outfit counts an off-hand weapon less `Compare:OffHandCut`, as
  Logic/BackupWeapons.lua does, so a pair of one-handers no longer beats a
  better two-hander (bug pass, 2026-11-28; `tools/test_offspecdual.lua`).
- The outfit counts this character's bank too (a Discord report on 2.1.1:
  with the Off Spec's set banked, a banked piece read "+654%" and a bag
  piece was measured against the Main Spec's gear). It reads the bank note
  (`Alts:Notes()[me].bank`, `BankLinks`), skips a link already worn or
  carried, and `OutfitKey` holds the note so a change shows at once.
  Switch Gear still only puts on carried pieces: a slot whose best piece is
  banked stays as it is. Alts reads the bank again on each
  `BAG_UPDATE_DELAYED` while it is open (`Alts.bankOpen`, set after the
  first read), so gear moved in or out counts before the next visit.
  Tested in `tools/test_offspecbank.lua`.
- Tested in `tools/test_offspec.lua` and `tools/test_ratingsandcap.lua`.
  Not yet seen in game.
- **Auto on the Off Spec's tree** (a Discord report, 2026-12-02): with
  Main on Auto, talents moved into the Off Spec's tree made the two the
  same and the Off Spec quietly went to None, so a Resto and Feral druid
  saw one spec. Now `OffSpec:Key` judges the spec the Main Spec judged as
  last instead (`charDB.lastMainSpec`, per character, never rename; written
  by `OffSpec:Key` whenever the two differ). The saved pick is unchanged,
  so Settings still shows it; `OffSpec:Name` names the spec judged. A Main
  Spec picked by hand as the same spec, or no earlier one known, still
  counts as None. Tested in `tools/test_offspecauto.lua`, with a guard over
  every class, pick and tree.
- **Talents that go quiet** (2026-12-28): Auto fell back to the class's
  default spec whenever the talents gave no answer, and wrote it down as
  the last Main Spec, so a Fury warrior read as Arms. `Weights:AutoSpec`
  now keeps the spec the talents last gave (`charDB.talentSpec`, per
  character, never rename) while they don't answer, show nothing spent or
  tie. Tested in `tools/test_weights.lua`.
- **Each spec against its own set, whichever is on** (a Discord report on
  2.7.0, a Resto and Feral druid who swaps with the game's gear sets): with
  the Feral set on a Resto chest showed "Main Spec: +62%", and with the
  Resto set on it was 2% worse with no Off Spec line. Three changes:
  `MakeStandIns` takes the Main Spec's piece in each slot from the best it
  owns that was worn before (`SwitchGear:WornOnce`, outfit `"known:" ..
  main`, `MakeOutfit(weights, only)`), never from `charDB.swapBack` alone,
  so an old note can't hold an old piece and a new piece in the bags is
  still an upgrade. `SwitchGear:State` lets the note go once the Main
  Spec's gear is on and no swap is under way (`SwitchGear:Where` is the old
  State). And `Tooltip.SpecLines` shows both lines when either spec finds
  the item better or worse ("Worse, -2%", "About the same", "Can't use
  this", from `VerdictPair`). Tested in `tools/test_offspecbothsets.lua`,
  with a guard that every piece gets the same verdicts with either set on.
- Spec names on the tooltip (Discord, 2026-12-04; the owner said build
  it): every spec line names its spec, "Restoration: +97%" and "Feral
  Combat: +42%", Main first, and the one line says "Restoration: Upgrade,
  +12%" where it said "For Restoration:". `Tooltip.SpecLabel(name)`
  (locale key `"%s:"`), `Tooltip.MainSpecName` and `OffSpecName` (falling
  back to "Main Spec" and "Off Spec"); the backup weapon line
  (`PartnerLine`) names the Main Spec too. A verdict with no spec name
  keeps "For %s:" (class or "You"). Settings, My Gear, Find Upgrades and
  Dungeons keep their "Main Spec:" and "Off Spec:" pickers. Tested in
  `tools/test_offspec.lua`.

- **Switch Gear follows what is on, at once** (2026-12-30):
  - A weapon wanted in one hand and held in the other is a step
    (`step.hand`). Before, only carried pieces counted: a Fury pair whose
    off hand is Protection's main hand put on the shield alone, and the
    button still offered Protection.
  - Pieces go on together; the hands take turns (`HandReady`). `Next` runs
    again on the game's own events, with `SETTLE` as the fallback. A piece
    is tried `TRIES` times. The "this will bind" box holds the rest and is
    raised once. Ten pieces: 3.6 s before, 0.3 s after (fake game, 0.15 s
    server).
  - `cutShort` keeps `swapBack` when a swap ended with pieces left.
  - With one hand noted, `MainTarget` takes the other from the Main Spec's
    outfit.
  - `ns.OnWornMoved(owner, fn)` hears every gear change.
    `PLAYER_EQUIPMENT_CHANGED` through `ns.RegisterEvent` is passed over
    when `Items:WornSignature` reads the same, which it does for the Main
    Spec's gear put back by hand (the stand-ins answered with it already).
  - My Gear draws the new gear from the last scan (`MyGear:WornSoon`), not
    after the next scan.
  - Tested in `tools/test_switchgearhands.lua`.

## Quests needed first (2026-11-25)

The owner found two Upgrade Quest gaps in Ashenvale: Tideress drops the
Befouled Water Globe only while Stonetalon Standstill is in the log, and
The Hunt Completed (Wildhunter Cloak) opens only once Sharptalon's Claw,
Ursangous's Paw and Shadumbra's Head are all handed in. His rule: a quest needed first is named first.

- `Data/QuestNeeds.lua`, written by `tools/quest_needs.py <spawn database>
  <classicQuestDB.lua>` (run after make_sources.py and forever_quests.py,
  before make_quest_starts.py): `Sources.NEEDS[quest]` every quest to hand
  in first, `Sources.HOLD[quest]` a quest to keep in the log for its
  starting item to drop, `Sources.NEEDED` rows for quests needed first
  that Sources.QUESTS lacks or names no giver for. HOLD comes only from the
  "needs" part of `tools/forever_facts.json`, checked by hand.
- The quest file says which quests must all be done and which are "any
  one of". Only a lone "any one of" quest open to the same races and
  classes is kept. A quest with a `p` and one different quest before it
  keeps its `p`.
- `Finder:Chain` walks every quest needed (`Finder.QuestsFirst`, not
  `Finder:Needs`, which is about gear), each once, and adds a HOLD quest
  until it is in the log. `Finder.QuestRow` reads NEEDED where QUESTS has
  no row or no giver. The globe's step says "It only drops while %s is in
  your quest log." `make_quest_starts.py` covers NEEDED quests that start
  from an item (the three beasts' drops).
- `make_sources.py`'s `load_spawn_db` reads the spawn database as data
  (`tools/lua_literal.py`) and never runs it.
- Tested in `tools/test_questneeds.lua`. Not yet seen in game.
- 2026-11-27: the "needs" part of `tools/forever_facts.json` also takes
  `first`, every quest Forever asks to hand in first (lead-in quests that
  aren't needed, and quests that stand in for each other, are left out).
  `quest_needs.py` puts them in `Sources.NEEDS` with the quest database's
  list when it names more than one or agrees; Sources.lua's `p` then counts
  only when `first` names it too. A hand-checked `hold` is never given a
  `first`.

## Quests the game names (2026-11-27)

The owner asked for every gear-reward quest the Forever client has that
the data lacked (153 added to the "rewards" part of
`tools/forever_facts.json`; event, profession and reputation quests left
out, as `make_sources.py` does). Most have no title in any data we hold, so
a record in `Data/ForeverQuests.lua` may leave `title` out (it then needs
gear or a `prev`). `QuestLearn:Lay` gives such a quest the game's title
(`QuestLearn.GameTitle`, `C_QuestLog.GetTitleForQuestID`) or "" and marks
the row `fromGame`; `DQ:TitleOf` asks the game as the quest is shown and
`QuestLearn.NameFromGame` fills the row once it answers, as does a reading
of the quest in game. A record's `classes` and `races` (the game's bits)
go on the row; `races` wins over `side`. Tested in
`tools/test_questlearn.lua` and `tools/test_forever_quests.py`.

## Owned gear is no upgrade to go get (2026-11-25)

A player's report: the Dungeons tab listed drops already in their bags as
upgrades. `Finder:Owned()` gives the gear the character playing owns
(`{ [itemID] = "bags" or "bank" }`: carried bags, and its own bank note from
`Alts:ReadBank`, by `Alts.PlayerGUID()`; no GUID means bags only). The
finder scan (Find Upgrades, Upgrade Quest, the Dungeons count) leaves it
out; before, only the bags were left out. `DL:Rows` marks such a drop
`owned` and never an upgrade, so Upgrades Only hides it and its gain cell
reads "in your bags" or "in your bank"; a quest reward you own says the
same. A bank whose gear changed marks the finder stale. New word "in your
bags" (six languages) waits for the owner's OK. Tested in
`tools/test_dungeonstab.lua` section 9.

## Look choices (Font, Colors, Fold Gem, 2026-11-26)

The owner said build it (Equipment improvement idea 9, words from its
mockup). Three rows on the All Addons page of every addon, picked once for
all five: "Font:" House (the game's own, as before), Game (the game's plain
chat font) or Clear (Liberation Sans, SIL Open Font License 1.1, shipped
unchanged in `Media/Fonts` with its license; Chinese and Korean clients
draw the house font for it, since it has no such letters); "Colors:" Warm
(as before) or Darker (the warm tint taken out of the glass, gold kept);
"Fold Gem:" Round Button (as before) or Small Bar (badge, title and the
window's small number, along the window's top right corner).

The logic is in `UI/SharedChoices.lua` (the same in all five): `Look`,
`SetLook`, `Drawn`, `NeedsReload`, `FontPath`, `Recolor`. Picks are kept in
every loaded addon's save as `lookChoices = { font, colors, fold, at }`
(never rename it), the newest `at` winning, and Restore Defaults leaves it.
Font and Colors are read once, the first time the addon draws after its
save is in, so they wait for /reload (Settings shows Reload). `Theme.FONT`
is looked up as read (`Theme.Font()`), and `Theme.Unpack`/`Theme.Font` put
Darker into the palette in place, once. The fold pick counts from the next
fold (`FoldWindow.Style`, `FoldWindow.Bar`, `FoldWindow.FitBar`). Font names
use the keys `House##font`, `Game##font`, `Clear##font`, since "Clear" is a
button's word elsewhere. Tested in `tools/test_housekit.lua` and
`tools/test_foldwindow.lua`. Not yet seen in game.

Blue (2026-11-28): a player asked for the old blue look back, and the owner
said build it from `Docs/mockups/blue-colors-choice.html` in the project
files, with its words. "Colors:" now steps Warm, Darker, Blue; Warm stays
the default. `Shared.BLUE` is the cool blue grey every addon drew before
the warm look went in on 2026-11-21 (read from Theme.lua's history), and it
also recolors `border`, `borderLit`, `muted` and `dim`; the gold, white
text and yellow headings stay. `Shared.PALETTES` maps each pick to its
palette for `Recolor`. The pick's name uses the key `Blue##colors`, since
"Blue" is a word elsewhere. No new save key. Tested in
`tools/test_housekit.lua`. Not yet seen in game.

## Why It's Better (2026-11-26)

The owner said build it (mockup equipment-improve-3-why-better). A percent says
an item is better; this says why.

- `Compare:Judge` keeps `result.weights` and `result.replaced` (links of what
  the swap takes off, `Compare.WornLinks`), so nothing extra runs until the
  answer is shown. `JudgeCarried` keeps them too.
- `Compare:Why(link, result)` lists each stat the judged spec weighs that
  changes: `{ key, name, amount, worth, per }`, gains first, biggest first.
  Plain crit and hit rating fold into crit and hit. It does not count the
  hit cap or set bonuses, so the bars can differ a little from the percent.
- `Compare.WhyLine` ("More %s and %s. A little less %s.") and
  `Compare.WhyWorth` ("Most of the gain is %s. %s takes a little back.").
  Losses at or under half the gains read "a little less", else "less".
  `Weights.WeightOf` is the one place a stat's weight is read (Score uses it).
- The tooltip line sits under the verdict, key `why`, saved `whyTooltip`
  (never rename), Settings "Why It's Better:" on the Tooltips page, Always by
  default. Only on better or worse gear; with an Off Spec it speaks for the
  Main Spec unless only the Off Spec gains.
- The Find Upgrades sheet shows the line, WHAT CHANGES with up to five bars
  (gains right of the middle, losses left, the biggest the longest) and the
  worth line (`Find:BuildWhy`, `Find:PaintWhy`). My Gear shows it through the
  row tooltip. The mockup's stacked worth bar was left out for room.
- Tested in `tools/test_whybetter.lua`. Not yet seen in game.
## Gear Road (My Gear's third view, 2026-11-26)

The owner said build it from the mockup `equipment-improve-4-gear-road`
(2026-11-26; his yes covers the mockup's words). My Gear's View row has
Figure, List and Road; `myGearView` (never rename) now also takes "road".

- **The view** (`UI/GearRoad.lua`, `ns.GearRoad`): built into My Gear's
  body under the View row. In Road the cards and the slot side step aside
  and the road takes the whole body. Levels ahead sit on one gold line:
  Now, at most four stops, then the goal at 60. Each card
  shows its best two pieces and "%d more pieces"; a click lists every piece
  under the line in dark glass rows with a gain bar and Make It My Quest
  (dimmed for gear that waits, with "Not a quest yet: ..." in chat). The
  goal card says "Best gear before raids", "%d of %d slots done" and a bar.
  Alt-click on a sheet slot (`MyGear:Ask`) goes back to the figure.
- **The scan**: one `Finder:Build(nil, 60 - level, pause, true)` on the
  frame worker. The new `wide` argument keeps the candidate floor at today's
  level (`Finder:CandidateIDs(player, from)`), so gear from now to 60 is
  seen, not only gear near 60. Kept by `GearRoad:Key` (the key Plan Ahead
  uses) until gear, level or a setting changes. Verdicts are the finder's
  kept ones; the gear list passes by what the class can never use.
- **Reading** (`GearRoad.Read`, pure): per slot, pieces lowest level first,
  kept only when they beat every piece before them (`GearRoad.Steps`). The
  middle stops are the levels whose steps add up to the most percent, the
  level a heavier armor opens always among them when it has steps
  (`GearRoad.ArmorAhead` from `Weights:CanUse`). A step joins the first
  stop at or after its level, one per slot. Heads: "NOW", "%s OPENS" (the
  armor), the dungeon of the best piece, else "LEVEL %d", and "YOUR GOAL".
  A slot with no step at all counts as done. A level 60 character sees Now
  alone.
- **Filters**: only Find Upgrades' From boxes (`FinderUI:KindFilter`, new);
  Only What I Can Get Now and This Zone Only don't apply, since the road is
  gear for later. Ignored pieces (`UpgradeQuest:Skipped`) stay out. Main
  Spec only.
- Gear that would be plate or mail for a class that learns it later is
  still "cantuse" until two levels before (see "Mail and plate from 38"),
  so a "PLATE OPENS" stop shows only once that gear counts.
- Tested in `tools/test_gearroad.lua`. Not seen in game: the look, card
  heights, wide-scan time on a real data set.
- **The goal is gear before raids** (2026-12-12): the goal card says "Best
  gear before raids", so its steps leave out every raid source
  (`GearRoad.RaidSource`: a raid's drop, or a quest that needs a raid),
  whatever the From boxes say. A piece with another source keeps that one;
  a slot only a raid betters counts as done. The stops before the goal are
  as before. Tested in `tools/test_gearroadraids.lua`.

## First Time Setup (2026-11-26)

The owner said build it, from the mockup
`Docs/mockups/equipment-improve-6-first-time.html` (project files); his yes
covers its words. `UI/Welcome.lua` (`ns.Welcome`): the first time a new
player opens the Equipment window, a card lies over its page area
(`Welcome:Offer`, called at the end of `Gear:ShowTab`, so it shows over any
tab and inside the one window too). Three parts: the Main Spec and Off Spec
drop-downs every page shows (`FinderUI.MainSpecChoice`, they set the spec at
once), then Upgrade Quest, Quest Arrow and Put On Upgrades (unticked, as they
start), then Upgrade Arrows (`bagArrows`) and Tooltip Line (`tooltipLine`,
on, as they start; Settings' own names since 2026-12-21). The boxes change nothing until Done; Done sets each
box that moved through the same calls Settings uses (`UpgradeQuest:TurnOn`
or `SetEnabled`, `QuestArrow:SetOn`, `SettingsUI.RedrawArrows`,
`TooltipShift:Apply`, which keeps the Shift or Always choice). Skip changes
nothing more. Both set `welcomeSeen`.

- **Saved key**: `welcomeSeen`, account wide (never rename). Set in
  `LoadSavedVariables` before the defaults: false for an empty save (a new
  player), true for any save that already held something, so current players
  never see it. Not in `SETTING_KEYS`, so Set Default leaves it.
  `tools/testenv.lua` sets it true so other suites see their pages bare.
- Closing the window without Skip or Done leaves it for the next open.
- `/beq welcome` opens it again (typed only).
- Tested in `tools/test_welcome.lua`. Not yet seen in game.

## Switch Gear (2026-11-26)

The owner said build it from the mockup (`equipment-improve-2-switch-gear`).
One button on My Gear puts the Off Spec's gear on and the Main Spec's back.
`Logic/SwitchGear.lua` (new file, so a full restart).

- Shows only while an Off Spec is picked (Off Spec starts on None). The row
  sits above My Gear's cards (`MyGear:BuildSwitch`, `PaintSwitch`,
  `SwitchRoom`): "Wearing:" with both specs, the count of pieces and the
  button. The list of pieces is the button's tooltip, since the page has no
  room for it under the cards and the figure.
- The Off Spec's pieces are `OffSpec:Outfit()`. On the way there what came
  off is noted per character in `charDB.swapBack` (`{ [slot] = link }`,
  never rename it); the way back puts those on again and lets the note go.
  Without a note the way back is `OffSpec:MainOutfit()` (the same outfit
  maker, judged as the Main Spec; outfits are now kept by spec).
- Which gear is on is worked out, never saved (`SwitchGear:State`).
- One piece at a time through EquipItemByName, `SETTLE` seconds apart. In a
  fight nothing is tried: it waits for PLAYER_REGEN_ENABLED, and a fight
  that starts mid-swap holds the rest (`waiting`, `FightOver`). A slot is
  never emptied; rings and trinkets count as pairs; a fishing pole keeps the
  hands. Only the carried bags, never the bank or the game's gear sets.
- Also `/beq swap` and a key (`BLACKTHORNESEQUIPMENT_SWITCHGEAR` in
  Bindings.xml).
- The dungeon door card: "Ask at Dungeon Doors:" (`swapAtDoors`, account
  wide, off unless ticked; never rename it). `DungeonDoors:Note` hands each
  spot outside to `SwitchGear:NoteSpot`; within `DOOR_NEAR` of a door with
  the Main Spec's gear on, a banner asks once (Put It On, Not Now; Not Now
  keeps that door quiet `QUIET` seconds). The banner takes `line`, `icon`
  and `always` (shows with the upgrade banner switched off).
- Tested in `tools/test_switchgear.lua`. Not yet seen in game.
- Bug pass fixes (2026-11-28):
  - A two-hander pushes the off hand into the bags with no step of its
    own, so `SwitchGear:Go` notes the worn off hand in `swapBack[17]`
    too; the way back puts the shield on again
    (`tools/test_switchgearshield.lua`).
  - Put On Upgrades waits while the Off Spec's gear is on or a swap runs:
    `Wear:CanAuto` answers false, "offspec", and the upgrade gets the
    usual line and banner (`tools/test_autoequipoffspec.lua`).
- Bug pass fixes (2026-12-01):
  - With an Off Spec picked and no Off Spec piece of its own in the bags,
    a new piece that only helped the Main Spec made `SwitchGear:State`
    say the Off Spec's gear was on. The piece then stood in for itself:
    no arrow, no chat line, not put on, and a soulbound one was marked to
    sell. Only Main Spec pieces worn before count as away now
    (`SwitchGear:WornOnce`, kept per character in `charDB.wornOnce`,
    `{ [link] = true }`, never rename it; the first time, what is carried
    and both outfits count too). With only new pieces waiting, the state
    is the Main Spec's with nothing to switch
    (`tools/test_offspecnewupgrade.lua`).
  - With the Off Spec's two-hander on and a one-hander standing in for
    the Main Spec, the Main Spec's off-hand piece stands in too
    (`MakeStandIns` in Logic/OffSpec.lua). Left out, any two-hander in
    the bags showed as a big Main Spec upgrade
    (`tools/test_standinoffhand.lua`).
  - An off-hand weapon in the bags beside a worn two-hander is weighed at
    half its damage (`Compare:Against` adds `OffHandCut` to the score to
    beat), as it is once worn (`tools/test_offhandbesidetwohander.lua`).

## The Level Up card (2026-11-26)

The owner said build it from the mockup `equipment-improve-5-level-up`
(2026-11-26; his yes covers the mockup's words).

- `UI/LevelUpCard.lua` (`ns.LevelUpCard`): once per level, after the fight
  ends, one card: "LEVEL UP", "Level %d", "You can wear %s now." when a
  heavier armor opens (`Weights:CanUse`'s level), then numbered lines, each
  only when it has something to say: bag upgrades (`MyGear:Read`'s ready,
  Put It On / Put Them On through `Wear:PutOnAll`), the upgrades the new
  level opened ("%d new upgrades to go and get.", "Best: %s", Show Me opens
  Find Upgrades), and spells to train (the Training tab's plan, Show the
  Way). Nothing to say, no card.
- New upgrades are picks you can wear now whose required level
  (`FinderUI.LevelOf`) is in the levels just gained, through Find Upgrades'
  filters and never an ignored piece. Best is an empty slot first, then
  the biggest percent.
- Waits: `PLAYER_LEVEL_UP` sets `pending` (levels gained before it shows
  add up), looks after `Card.SETTLE` (1 s), and in a fight waits for
  `PLAYER_REGEN_ENABLED`. Reads `Finder:Fresh`, else `ScanInBackground`.
- Saved: `levelUpCard` (account, on unless switched off; "Level Up Card:"
  on the Gear page's grid, in `SETTING_KEYS`), `levelUpCardShown` (per
  character, the last level it looked at; never shows twice, even after a
  reload), and its spot `windowSpots["equipment.levelup"]` via
  `SharedWindow.KeepSpot`. Until dragged it stands on the top shelf as
  "upgrade.levelup". Never rename these.
- A click anywhere else fades it (`GLOBAL_MOUSE_DOWN`, asked only while it
  shows); the red close gem shuts it. No sound. Effects: Full fades in
  slower, Subtle quicker, Off just shows.
- Tested in `tools/test_levelupcard.lua` and `tools/test_settings.lua`.
  Not seen in game: the look, the drag, and the event on Forever.
## More in Find Upgrades (2026-11-26)

The owner said "build 1-9" on the improvement mockups (2026-11-26); this is
#1, `equipment-improve-1-find-upgrades`. His yes covers the mockup's words.

- **Reputation box** (FROM, after Crafted): ticked until unticked, saved
  as `finderSourcesOff.rep` (`FinderUI.REP`; the same table as the source
  boxes, nothing renamed). It is a kind of gear, not of place, so it hides
  whole rows (`pick.rep`). Its count is the rows a faction sells. While it
  hides any, a strip under the list says "N upgrades from reputation
  vendors are hidden." with "Show them" (`Find:PaintRepStrip`,
  `Find:ShowReputation`). `FinderUI:SourceFilter`,
  `UpgradeQuest.WindowAllows` and `UpgradeQuest:Choose` leave such gear out
  too, so the old list, the character sheet and the upgrade quest agree.
  Show All ticks it again (it clears `finderSourcesOff`).
- **Gear only a crafter can wear** (goggles): `Crafting:SourceFor` used to
  drop it when the skill was short. Now it stays, and every pick carries
  `wear = { profession, rank, have, met }` (`Crafting:Wear`, from
  `Data/Crafts.lua`'s `w`). The row and sheet say "Needs Engineering 245 to
  wear" (`Crafting.WearText`), amber while `Crafting.WearWaits(pick)`,
  muted once met. Waiting gear is amber gear: not a quest yet
  (`UpgradeQuest.CanFollow` gives the same words), hidden by Only What I
  Can Get Now (`FinderUI.GetsNow`), skipped by `Choose` and My Gear's
  "later". A bind on pickup piece still needs the profession to be listed.
- **Find on the Dungeons tab**: a search box after Off Spec. It narrows the
  picked dungeon's lines (`Dungeons.Match`: a drop's item, slot and boss, a
  quest's title and reward; a boss's name keeps all its drops; notes drop
  out) and the foot adds "N of M shown." Typing reads the kept lines
  (`allLines`), so it judges nothing. Session only; it stays while another
  dungeon is picked.
- **A pair against a worn two-hander**: before, only a two-hander was
  weighed against both hands. Now, while the main hand holds a two-hander,
  the Main Spec's scan of today notes every one-hander and off-hand piece
  it judges (`Finder.NotePair`; main: one-hand and main-hand weapons; off:
  shields, held items, off-hand weapons, and one-handers for a class that
  dual wields) and `Finder:MakePairs` keeps up to `PAIRS_KEPT` (3): each
  strong main hand with its best partner, each item in one pair at most,
  only when the two scores beat the two-hander's by 1% or more. Pieces that
  wait on a level, training or a weapon skill, and gear owned or ignored,
  are left out. Sources are worked out for those few only. `found.pairs`
  holds them (a pick of the main hand with `pair = { itemID, link,
  sources, result }`); nothing else reads it, so the upgrade quest, My
  Gear and the small panel are unchanged. Find Upgrades shows each as one
  line, "A + B", tagged Pair, slot Both Hands, under the Main Hand slot
  filter, with where each comes from; the partner needs a source the
  filters let through too. The sheet lists both items' places; its buttons
  act on the main hand. Off-hand weapons count at their full score, as the
  two-hander check already did.
- **Auction house gear** (`Logic/AuctionGear.lua`, a new file): read from
  Tradeskills' recent scans, never a scan of its own (see "What this addon
  calls in Tradeskills"). Kept until Tradeskills says a scan finished,
  which marks the finder stale and refreshes the page. `CandidateIDs` adds
  gear on sale that no other place offers (client class 2 or 4, a worn
  slot); `SourcesFor` adds `{ kind = "auction", price, count, seen, at }`.
  Random suffix gear is left out: the best roll the finder judges is not
  the roll on sale. The upgrade quest never picks an auction source
  (`UpgradeQuest.BestSource` skips it), so a piece only on sale has no
  Make It My Quest; Search the Auction House leads its sheet. FROM gets
  an Auction House box (`finderSourcesOff.auction`; only while Tradeskills
  answers), and AUCTION PRICE a stepper (Any, Up to 1g, 5g, 20g; saved as
  `findAuctionMost`, copper, nil for Any; Show All clears it) with "Prices
  are from your last scan, N ago." A source shows only within that price
  and the gold carried (`AuctionGear:Affords`). The sheet says the lowest
  price, how many and when, and the gold you have. The footer adds "N are
  on the auction house."
- **Gain bars**: a thin bar under each row's gain, its length the gain
  against the biggest shown (`Find.BarShare`; an empty slot fills it).
- Tested in `tools/test_findmore.lua`, `tools/test_finderpairs.lua` and
  `tools/test_auctiongear.lua`. Not yet seen in game. Full restart (a new
  file and the TOC).

## The note stack's own spot (2026-11-26)

`UI/Notice.lua` (shared by all five) reads `windowSpots["shared.notice"]`
through `Notice.Spot`: the middle of the stack's top, in screen pixels.
Farmer's Move Windows writes it when the player drags the Notes box. While
it is set, every addon's notes stack there and leave the top shelf free.
Window Locations: Set Default clears it with the other window spots. Never
rename it.

## Backup Weapon Set (2026-11-26)

The owner said build it from `equipment-weapon-set` (his tap covers the
mockup's words). Casters keep a one-hander and off hand in case the pair
beats their staff. `Logic/BackupWeapons.lua` (a new file, full restart).

- **The backup set** is worked out, never saved: while a two-hander is worn,
  the best main hand plus the best off hand owned (bags, and the bank as
  last seen, `Alts:Notes()[guid].bank`); while a pair is worn, the best
  two-hander owned. Only gear that can go on now (no level, training or
  skill). Main Spec only; none for a shield tank or with a fishing pole in
  hand. `Backup:Pieces(weights)` keeps the top three of each kind, dropped
  by `Backup:Forget` on gear, bag, level and talent events.
- **Fixed for everyone, no switch:** `Backup:WithPartner(link, result)`
  weighs a new main hand or off hand with the best owned partner against
  the two-hander. Only the tooltip uses it ("Main Spec: +5% with X", then
  "Your backup set beats your two-hander."); `Compare:Judge` is unchanged,
  so bag arrows, auto-equip, the upgrade quest and kept verdicts still act
  on one piece. `Compare:Why` adds `result.added` (the partner's stats).
  `Finder:MakePairs` pairs new pieces with owned ones first
  (`pair.owned` = "bags" or "bank", up to `PAIRS_KEPT`), listed under the
  new piece's hand with "with X, in your bags".
- **Never sold:** `BagIcons:Sells` asks `Backup:InSet(link)`, true while
  the switch is on or the set beats what is worn.
- **Behind "Backup Weapon Set:"** (Gear page grid, `backupWeapons`, account
  wide, off unless ticked; never rename it): My Gear's card at the foot of
  the slot side while a hand is picked (`MyGear:PaintBackup`; the rows stop
  above it), with both bars, the "now beats ... by" line and Put Them On
  (both pieces carried, the set wins; waits for a fight's end); the banner
  (`Backup:Check`, through `Toast:Show` with `always`) once when the set
  starts to win, never on the first look after login, Not Now quiets that
  set for the session; and the owner's follow-up (2026-11-26): a new main
  hand or off hand that beats the backup set's piece for its hand, even
  while the pair still loses (`Finder:BackupUps` into `found.backup`,
  `BACKUP_KEPT` per hand, tagged Backup in Find Upgrades with "Beats X in
  your backup set"; tooltip "Backup Set: +12% over X").
- Words not on the mockup (need his yes): "Your pair:", "Your backup set
  now beats your pair by %s", "Backup", "Beats %s in your backup set",
  "Backup Set:", "%s over %s".
- Tested in `tools/test_backupweapons.lua`. Not yet seen in game.
- **Two weapons** (the owner said build it from `equipment-weapon-set-dual`,
  2026-11-27). Hunters and warriors from level 20 already got the backup
  set (`Weights:CanDualWield`); rogues can't use a two-hander, so have none.
  A weapon in the off hand counts its damage at half
  (`Compare.OFF_HAND_DAMAGE`, `Compare:OffHandCut`, `Compare:OffHandScore`),
  wherever a pair meets a two-hander: `Backup:Pieces`' `offs`, the worn pair
  (`Worn`), `Backup:WithPartner` (a one-hander goes in whichever hand makes
  the better pair), `BeatsPiece`, `Finder.NotePair`'s `offs`
  (`pairNotes.weights`), and `Compare:Against`'s two-hander against a worn
  off hand. Its other stats count in full. `Backup:InSet` keeps the pair's
  weapons for someone who swings two even with the switch off and the
  two-hander winning (a shield still sells). Tooltip "Kept for your backup
  set." (`Tooltip.KeptLine`, carried, no upgrade); card "Your two-hander
  wins for now. The pair stays in your bags." Tested in
  `tools/test_backupdual.lua`. Not yet seen in game; half is classic's rule,
  not yet checked on Forever.
- **A two-hander against the pair you own** (2026-12-28). With one
  one-hander worn, the off hand empty and Dual Wield learned,
  `Compare:Against` weighs a two-hander against the best pair of
  one-handers owned (`Backup:PairFor`: the worn weapon, the bags and the
  bank as last seen; only what can go on now), not the lone weapon. The
  same for every spec. A shield or held item is no pair. With no second
  weapon owned nothing changes. `result.replaced` and `comesOff` then name
  the pair for Why It's Better. The finder's keys carry the pair
  (`PairKey`), since it changes with the bags. `set.beatsWorn` keeps the
  two-hander from the sell coin while it still beats the lone weapon. Off
  hand misses and Dual Wield Specialization are not counted. Tested in
  `tools/test_twohandvspair.lua`.
- **A two-hander far behind is no backup** (2026-12-29). With the switch on,
  the best two-hander owned was kept however poor it was. While a pair is
  worn, one 25% or more behind it (`Backup.TOO_FAR`) is no backup set:
  `Backup:Set` is nil, so no swords, no "Kept" line, no `backup` for Butler,
  and My Gear's strip hides (`Backup:Missing` is nil too). One that beats the
  lone weapon worn is still kept, and so is Off Spec gear. A pair kept while
  a two-hander is worn has no such limit. Tested in
  `tools/test_backupdual.lua`.
- **Shown on My Gear and marked in the bags** (the owner said build it from
  `equipment-backup-set-shown`, 2026-11-27; his tap covers the mockup's
  words). With "Backup Weapon Set:" ticked: a strip under the figure or the
  list whatever slot is picked (`MyGear:BuildStrip`, `PaintStrip`,
  `StripTop`; hidden on the road or with no room under the figure), "Backup
  Set:", "Your two-hander wins for now." or "Beats your two-hander by %s"
  (pair words when a pair is worn), both scores or Put Them On, the pieces
  with where they are; a click picks the main hand. With nothing to switch
  to, `Backup:Missing` gives "You carry no main hand and off hand to switch
  to yet." The game's bag squares of the pieces wear blue crossed swords
  (`BagIcons:Swords`, `BagIcons.IsBackup`) when no arrow or coin shows.
  Butler hears `backup = true` (see "What Butler calls here") and keeps
  them, with its own swords mark. Tested in `tools/test_backupshown.lua`.
  Not yet seen in game.

## Vendor pop-ups on top (2026-11-28)

Two players saw the one window cover the game's stack split pop-up
(shift-click an item at a vendor) and another addon's buy pop-up. The owner
picked plan A from the mockup: no new words, no setting, no saved key
changed. `UI/SharedWindow.lua` is FILE_VERSION 18, the same in all five.
The window is still built at `HIGH` with toplevel. Docked at a place marked
`below` (only the vendor), `SharedWindow.Strata()` gives the vendor
window's own layer, read in a pcall: `MEDIUM` when it won't say or says one
not under `HIGH` (the stack split pop-up is `HIGH`). A local `Stack` sets it
from `Dock` and `Undock`, only when it changed (`frame.blackthornesStrata`),
so leaving the vendor, or moving beside the mailbox or the character sheet,
puts it back at `HIGH`. Clicking still brings it to the front of its layer.
Tested in `tools/test_sharedwindow.lua` (18). Not yet seen in game.

## Better or worse at the tooltip's bottom (2026-11-29)

The owner asked: Equipment's better or worse lines go at the very bottom of
an item's tooltip, so they are easy to find, and the boss drop line comes
off tooltips (the Equipment window still shows it).

- Lines from `Tooltip:WorkOutLines` that say better or worse carry
  `bottom = true`: the verdict, Main Spec and Off Spec, the backup set lines,
  Why It's Better and the weapon master under the verdict. Best Enchant,
  Random Roll, Upgrades for Alts, Kept and Crafting stay in the shared block
  (`Equipment:advice`).
- `Tooltip:InstallBottom` hooks item tooltips a frame after login
  (`C_Timer.After(0)` from `OnEnable`), so its post-call runs after the
  shared block's and after the hooks other addons made as they loaded.
  `Tooltip:WriteBottom` puts the bottom lines on last: straight on from the
  block when nothing came after it, else under a blank row with its own gold
  line (`TooltipBlock.PlaceRule(tooltip, row, Tooltip.bottomRules)`). Lines
  on Shift come last within it. Once a showing, like the block.
- No change to `UI/TooltipBlock.lua`; the order holds with Farmer,
  Tradeskills and Butler loaded, since their lines all sit in the block.
- The drop line is gone: no `Equipment:source` part, no "Boss Drops:" row on
  the Tooltips page, "drops" out of `TooltipShift.KEYS`. `dropsTooltip` stays
  in old saves, read by nothing (never reuse the name).
- Tested in `tools/test_tooltip.lua`.
## Both hands on weapon tooltips (2026-12-28)

For a spec that can hold two weapons, a weapon's better or worse line names
its hand: "Fury, Main Hand:" and "Fury, Off Hand:", one line for each hand it
fits, Main Hand first.

- `Compare:JudgeHands(link, result)` takes the item's one verdict and gives
  back a verdict per hand and the better of them (the biggest gain). Nil
  keeps the one plain "Fury:" line: a shield tank, no Dual Wield, a
  two-hander looked at or worn, a weapon that is worn or can't be used. A
  second copy of a worn weapon gets the other hand only.
- `OffSpec:JudgeHands` does the same against the Off Spec's own gear.
- The better hand speaks for the item in the rest of the tooltip (Why It's
  Better, the line for an alt).
- `Tooltip.HandName` uses the game's `INVTYPE_WEAPONMAINHAND` and
  `INVTYPE_WEAPONOFFHAND`, so the words match the weapon's own hand line,
  with ours when the client has none.
- Bag arrows, lists and `Compare:Judge` are unchanged: one verdict an item.
- The off hand's percent is of what the worn weapon gives there, at half its
  damage. `Compare:Against` keeps the new weapon's lost half in the score to
  beat and gives it back as its eighth return (`cut`); `Compare.VerdictLess`
  takes it off both sides before the percent. `Alts:Judge` does the same.
  `result.score` and `result.against` still hold it, so a gain (their
  difference) is right, but never work a percent out from the two.
- Tested in `tools/test_bothhands.lua`.

## Settings switches (2026-11-29)

The owner said yes to the Settings makeover (mockups
`settings-improve-1` to `5` in the project files); this is step 1, in all
five addons. Every check box on the Settings pages is a switch
(`Widgets.CreateSwitch`, the same calls as `CreateCheckbox`: SetChecked,
GetChecked, SetDisabled, `.checked`, onToggle). Settings passes no word
beside it (the old "On" and "Show" went). A settings row flips the first
switch made on it when clicked anywhere (`row.flipsSwitch`, `rowSwitch`,
OnMouseUp; right click does nothing). Rows that pick several things are
chips (`Widgets.CreateToggleChip`, same calls).
Two to four short choices show side by side in a pick bar:
`Widgets.CreatePickBar` takes CreateChoice's opts and calls,
`Widgets.CreatePickDropdown` takes CreateDropdown's; both keep the
drop-down for more choices, headers, a multi pick or words wider than
`Widgets.PICK_BAR_MAX` (150). A pick bar is as wide as its words and
ignores SetWidth, so even-width checks skip `isPickBar`. The art is the
goal arrow's `Media/Arrow/Pill*.tga` and the game's round mask; no file
was added. The widget block is the same in all five `UI/Widgets.lua`
files ("Switch, pick bar and toggle chips"); a fix to one belongs in all.
Steps 2 to 5 (page list, one switch a group, changed marks, fewer words)
build on these. Tested in `tools/test_switches.lua` (Tradeskills:
`tools/test_uifit.lua`).

## Every arrow can be put away

The owner, 2026-11-29, after a player clicked Butler's Show the Way and could
not make the arrow go away: every arrow must always have a way to go away.
Butler was fixed first (its PR 414); this is the same fix. With TomTom,
taking our waypoint off TomTom more than `TomTomLink.ARRIVED` (40) yards from
it puts the arrow away (`Take` returns a second true and `ArrowUI:Draw` calls
`ArrowUI:Close`, as the close gem does), where before the pill came back in its
place. Closer than that, TomTom cleared it on arrival and the pill still
shows the last steps. Never bring back an arrow the player put away.
Files: `Logic/TomTom.lua`, `UI/QuestArrow.lua`. Tested in `tools/test_questarrow.lua`.

More of the same rule (2026-11-30, from Butler's PR 416). TomTom's "Clear
waypoint from crazy arrow" leaves our waypoint on its list, so it came back
at a reload or dungeon: `TomTomLink:Listen` hears TomTom's public
`ArrowTargetChanged` callback inside a pcall, `ArrowMoved` marks when its
arrow goes from our waypoint to nothing, and `Take` then forgets the arrow.
Another waypoint taking TomTom's arrow is not a clearing. This arrow walks a list of places (`TomTomLink.LIST = true`), so a waypoint TomTom clears on arrival within `ARRIVED` moves the arrow on to the next place.
The close gem cancels what the arrow tracked, not only hides it (the owner,
2026-11-30): it turns the arrow off and forgets a quest log place it was aimed at (`QuestArrow:SetOn(false)` clears `free`), and takes off the big map marker laid with it (`MapPins.spotlight.arrow`); a marker that came with the game's own pin stays with that pin. The Upgrade Quest itself stays. Nothing brings it back but the player.

A newer Blackthornes arrow takes over for good (the owner, 2026-11-30, same
as Butler's PR 417): once this arrow has shown (`ArrowUI.shown`), another
arrow aimed later puts it away and cancels what it tracked, in the "not
Wins" branch of `ArrowUI:Draw`, where before it waited hidden and came back
when the newer one went. One that never showed yet (another arrow already
up at login) still waits, hidden.

Put away on arrival (the owner, 2026-12-05). `ArrowUI:PutAwayOnArrival` (UI/QuestArrow.lua) times how long
the pill has said "You're there" at the same place (`ArrowUI.ARRIVED_HOLD`,
3 seconds; a gap of over `ArrowUI.ARRIVED_GAP`, 2.5 seconds, between draws starts the
count again: hidden behind TomTom or Polestar the pill is drawn once a
second and a hair over, and a 1 second gap never let it count, 2026-12-06),
then calls `QuestArrow:Arrived(state)`. The places are a walk: with one
after this, the arrow moves on to it (`NextPlace`). At the last it puts
itself away with `SetOn(false)`, as the close gem does, map marker too.
It works with TomTom's arrow too. No setting and no chat line. Tested in
`tools/test_questarrow.lua`.

## Opening the character sheet (2026-11-30)

A Discord report on 2.4.2: opening the character sheet lagged hard every
time, and stopped with Equipment off. The sheet's arrows read the gear you
own (`UI:ReadBags`: `Compare:BestInBags` and `Alts:BetterElsewhere`, so the
bags, your bank and other characters' spare gear). `MyGear:Owned` read it
again for every new scan, and most things that make a scan old (a quest
handed in, item answers) change no verdict, so each open after one judged
hundreds of pieces in one frame.

Now `UI:ReadBags` runs through `Compare:KeepCarried(UI.CarriedKey(), ...)`:
while the key is the same, `Compare:JudgeCarried` gives back the answer it
gave before for that link. The key is the finder's own `JudgeKey` and
`VerdictKey`, `offPass`, the spec, and `Items:WornNow` for every slot, so a
gear swap, level, weights, talents or skills judge it all again. A nil
answer (a piece still loading) is never kept. Only `ReadBags` uses the kept
answers; bag icons and the minimap read fresh. In the fake game, 842 judges
(34 ms in one frame) on an open after a stale scan became 2.

Still one frame: the first open after a real change (gear, level, weights)
judges everything you own at once, as before. Tested in
`tools/test_sheetopen.lua`.

## Stutter fixes (2026-12-01)

Players still reported stutter on 2.4.4. The owner asked for a look, then
said build every fix. Nothing a player sees changed, but one thing: at
frame rates over 60 a scan takes more frames, so lists fill in a little
later. Measured in the fake game with the shipped data
(`Docs/handoff/equipment-stutter/README.md` in the project files has the
scripts). Wrapping every function to time it made times about four times
too high; trust call counts, and time only with the wrappers off.

- **Shared reads** (`Data/Items.lua`): `Items.Scoped(fn, ...)`, or
  `Items.Open()` and `Items.Close()` around a pcall, starts a piece of
  work in which a bag slot's link, a bag's size, a worn slot's link and
  "have this link's stats loaded" (`Items:HasStats`) are each read once.
  The event dispatcher (`Core/Init.lua`), the worker's frame share, the
  upgrade quest's check, the tooltip, bag redraws and a few timer jobs
  each run inside one. Outside one every read asks the game, as before.
  Nothing is kept past the work. Code that puts gear on calls
  `Items.Forget()` right after, so the next read is fresh. Never wrap a
  job that calls the worker's `pause()` in `Items.Scoped`: Lua 5.1 can't
  yield across a pcall, and the worker opens its own. `Items.Held()` is
  the shared table; a module may keep its own answer there under its own
  key (`wornState`, `backupSet`). One bag event went from 68 slot reads
  to 17 in the test, one upgrade quest look from 129 worn reads to 19.
  Tested in `tools/test_sharedreads.lua`.
- **Gear with nowhere to get it** (`Finder:NoSources`,
  `Finder:SourcesMoved`): about 2,400 items in the data have no source
  for this character, and every scan worked that out again. The finder
  now remembers them until something sources lean on changes: level,
  side, class, race, Solo Only, Quest Levels Above, or a source learned.
  **Anything that adds or takes away a source while the game runs must
  call `Finder:SourcesMoved()`** (a quest handed in or not offered, a
  quest or vendor learned, the quest filter). An item blocked only by a
  done quest is never remembered (dailies come back). Gear with a
  crafted or auction source skips the memo. `Finder:CandidateIDs` rests
  every 200 rows, so a scan's first frame no longer walks the whole list.
  Tested in `tools/test_nosources.lua`.
- **Auction scans** (`Logic/AuctionGear.lua`): `ScanFinished` reads
  Tradeskills' list on the worker while the old list stays in use, and
  marks the finder's scan old only when a piece, a price or a count
  changed (`Signature`). With the same gear on sale only the words for
  how long ago the scan was are drawn again (`Find:ScanAgeMoved`). The
  sheet's "for sale at your last scan" line asks `AuctionGear:LastScan()`
  now, since a kept pick carries the older scan's time. Tested in
  `tools/test_auctiongear.lua` (7).
- **The worker's share** (`Worker.Share`): a quarter of a frame at the
  frame rate the game reports (`GetFramerate`, in a pcall), between
  `SLICE_MIN` (1.5 ms) and `SLICE_MS` (4 ms). So 4 ms at 60 a second and
  below, as before, and about 1.7 ms at 144. Tested in
  `tools/test_workershare.lua`.
- **The Level Up card** (`Card:Present`): My Gear's read of the scan in
  one frame, what the level opened and the card in the next (about 5 ms
  together before). A newer level's card on its way wins
  (`Card.presenting`). Tested in `tools/test_levelupcard.lua` (8).
- **Bag redraws** (`BagIcons:RefreshFrame`): the game draws an open bag
  window again for every item looted. A redraw now runs inside
  `Items.Scoped` and `Compare:KeepCarried(UI.CarriedKey(), ...)`, the
  kept verdicts My Gear reads, so a piece is judged again only when the
  gear worn, level, weights, talents or skills changed. `Backup:Set` is
  worked out once per piece of work (`Backup:SetNow` does the work).
  `Compare:JudgeCarried` never hands a kept answer out while the Off
  Spec is judged (`OffSpec:Inside`). One redraw of 100 slots went from
  about 1.4 ms to 0.6 ms in the fake game. Tested in
  `tools/test_bagredraw.lua`.
- Not built: skipping the upgrade quest's check when nothing it reads
  moved. Too many things feed it to be sure of, and the shared reads
  took most of its cost.
- Not seen in game. `/beq perf` from a player would give real times.

## Steady routes (2026-12-01)

Guided travel step 1 (the owner said build it, 2026-12-01, from the guided
travel mockup). `Logic/Travel.lua` FILE_VERSION 3, the same file in all
five. A plan worked out on the clock (every `REPLAN` seconds) keeps the way
you are on unless the new one saves a tenth of the trip or 30 seconds
(`Travel.SWITCH_SHARE`, `Travel.SWITCH_SECONDS`, `Travel.ClearlyFaster`).
The kept way is costed from where you stand (`Travel.FromHere`: its first
walk or the Hearthstone starts here, the rest as it was; each leg from
`Search` carries its `cost`, and the plan keeps `legs`). A zone change, a
landing, a new place or the first plan still plan fresh (`Travel.due`). No
new words, no new saved keys. Tested in `tools/test_travelsteady.lua`, the
same file in all five, which loads `Logic/Travel.lua` by itself.

## The tram and teleports on a trip (2026-12-01)

Guided travel step 2 (the owner said build it, 2026-12-01, from the guided
travel mockup and its words). `Logic/Travel.lua` FILE_VERSION 4, the same
file in all five, with `Data/Travel.lua`, `UI/TravelCard.lua` and
`UI/TravelMap.lua` (a teleport, like the Hearthstone, draws no line).

- The Deeprun Tram: `tools/make_travel.py` writes `tram = { map, ends }`.
  The Stormwind door is the tram map's corpse spot in the Map table (where
  a ghost who died on the tram is put, the door you go in by). The tables
  place no Ironforge door, so where you come out of the tram is kept,
  account wide, in `travelTram[end]` (never rename), and the tram joins
  trips once both doors are placed (`Travel:TramEnds`). Coming off it is
  never a crossing on foot. A plan holds while you ride (`Travel.OnTram`).
  `TRAM_COST` 150 seconds. Words "Take the tram to NAME", "Get on at the
  NAME station".
- Mage and Druid teleports: `teleports[spell] = { town, side, continent,
  north, west, zone }`, the "Teleport:" spells on the Arcane and Balance
  lines (SpellName, SkillLineAbility), side from the race mask, spot the
  town's flight master until the landing is seen (Darnassus has none and
  waits). Only spells known (`IsPlayerSpell`/`IsSpellKnown`) and castable
  now (usable, so the rune is in the bags, no cooldown), the side's own,
  read in a pcall. Where one really lands is kept in
  `travelTeleports[spell]` (never rename), seen after
  UNIT_SPELLCAST_SUCCEEDED like the Hearthstone. `TELEPORT_COST` 40. A
  kept plan that starts with a Hearthstone or teleport the new search no
  longer offers gives way at once (`Travel.StillOffered`). Words "Cast
  SPELL" (the client's spell name), "It takes you to NAME".
- Use Teleports: (`arrowTeleports`, on unless switched off, never rename)
  on the Map page under Guide Me, shared through `UI/SharedChoices.lua`
  (`Travel:SetTeleports`).
- Lifts are not in yet: the client tables place no lift, only road signs
  near some.

Tested in `tools/test_travelways.lua`, the same file in all five.

Where a Hearthstone or teleport lands (bug pass, 2026-12-10,
`Logic/Travel.lua` FILE_VERSION 9): the next zone change within
`LAND_WAIT` (15 s) of the cast, or of the end of the loading screen it
brought (`Travel:LoadingDone` on PLAYER_ENTERING_WORLD, for a screen up to
`LOAD_LONGEST`, 60 s, after the cast). A Hearthstone into the zone it was
cast in brings no zone change; before, the next one (a ride into the next
zone up to a minute later) was kept as where it lands. Tested in
`tools/test_travelhearth.lua`, the same file in all five.

## Walking around danger (2026-12-01)

Guided travel step 3 (the owner said build it, 2026-12-01, from the guided
travel mockup and its words). `Logic/Travel.lua` FILE_VERSION 5, the same
file in all five, with `Data/TravelZones.lua`, `UI/TravelCard.lua` and
`UI/SharedChoices.lua`.

- Zone levels: `tools/make_travel_zones.py` writes `levels[zone] = { low,
  high }` from the mobs in Farmer's `Data/Data_Harvested.lua` and
  `Data/Data_ClassicDrops.lua` (a tenth of the mobs at or under the low
  end, a tenth at or over the high end; zones with fewer than 4 mobs and
  the capitals get none), and `sides[city]` for the six capitals.
- A zone whose low level is 5 or more above yours counts twice as slow to
  walk through, 6 times at 10 above (`DANGER_LEVELS`, `DANGER_FULL`,
  `DANGER_MOST`). The zone path is a cheapest-path search over the borders,
  zone middle to zone middle (`ZONE_HOP` yards when the client won't place
  them); the zone you start in and the zone you walk to never count. A walk
  between two zones costs its straight line times how much longer the safe
  way is than the plain one (`Travel.ZoneWalk`: `ratio`, `path`, `around`),
  so with no way round a flight or boat wins. The arrow follows the safe
  path (`Travel:Toward`).
- The other side's towns: its flight masters (`TOWN_YARDS` round) and its
  capitals (round to the nearer edge of their map, the flight master inside
  left out). The part of a walk inside one counts `TOWN_COST` times
  (`Travel.TownsOnWalk`), and the arrow aims `PAST_TOWN` times its size
  past its edge, on the side nearer the straight line (`Travel.PastTown`).
  One you start or end in never counts.
- Worked out per level and side (`Travel:Danger`, kept in
  `Travel.dangerNow`), one zone's routes at a time; walks between flight
  masters and docks are kept until your level changes. Nothing new on a
  timer.
- The step box's grey line, between the small line and the step count
  (`trip.around`): "Goes around NAME (level X to Y)" when the safe path
  left out a zone the plain one crossed and is really longer, "Goes around
  NAME (other side's town)" while the arrow aims past a town.
- Walk Around Danger: (`arrowDanger`, on unless switched off, never rename)
  under Guide Me in Settings, in all five, shared through
  `UI/SharedChoices.lua` (`Travel:SetDanger`).

Tested in `tools/test_traveldanger.lua` (the same file in all five, loads
`Logic/Travel.lua` by itself) and `tools/test_stepbox.lua`.

## The corpse run and the minimap trail (2026-12-01)

Guided travel step 4 (the owner approved the plan and mockup 2026-12-01:
`Docs/handoff/guided-travel-plan.md`, `Docs/mockups/guided-travel-steps-1-6.html`).
Shared files: `Logic/Travel.lua` (FILE_VERSION 6), `UI/TravelCard.lua`,
new `UI/TravelTrail.lua` (in the TOC after `UI\TravelMap.lua`), test
`tools/test_travelcorpse.lua`, the same in all five.

- **Lead Me to My Body:** (`arrowCorpse`, on unless switched off, never
  rename). As a ghost, `Travel:Use` returns a trip with `corpse = true`,
  `line = "Your body"`, aimed at the body and with no `plan`, before
  anything else, even with Guide Me: off. Each addon's arrow `TripState`
  shows how far as the second line, and its pill takes the title "Your
  body" with a ghostly blue edge and rim (`COLORS.edgeGhost`, `rimGhost`).
  The step box hides (no plan). The body's spot: `C_DeathInfo.GetCorpseMapPosition`
  in a pcall, else the older `GetCorpseMapPosition`, on the continent's map
  then the map you stand on (`Travel.Corpse`). Nothing given, 0,0, or the
  other continent: no corpse run, the arrow carries on. `PLAYER_UNGHOST`
  and the corpse run itself set `due`, so the trip is worked out fresh the
  moment you are alive. `Travel:Guide` gives nothing for a corpse run.
  Not yet seen in game: the arrow check (`/farm arrow check`, `/beq arrow
  check` and the like) prints a "body's spot:" line from
  `Travel.CorpseCheck` to probe it.
- **Trail on Minimap:** (`arrowTrail`, on unless switched off, never
  rename). Pale gold dots with a dark ring on the minimap, every 25 yards
  (`TravelTrail.GAP`) for 200 yards ahead (`AHEAD`), while the arrow points
  (`state.mode == "point"`): at a trip's stop, else from `state.yards` and
  `state.bearing`. The dots lie on a line laid from where you stood to the
  aim, laid again when the aim moves 20 yards, you stray 40 off it or pass
  its end. Dots behind you fade over 30 yards; none within 6 yards of you.
  Placed again only when where you stand, the minimap's turn, zoom or
  shape changed (10 looks a second, at most 11 dots made once). Only one
  copy draws: `_G.BlackthornesTravel.trail = { by, at }`, held 0.5 s. No
  dots on a flight, in a dungeon, or while the addon's pill (or Equipment's
  small panel) is hidden.
- Settings rows on the Map page under Guide Me, after Walk Around Danger:,
  as switches; both in `SETTING_KEYS` and on the shared choices board
  (`UI/SharedChoices.lua`).

## Boat and zeppelin waits (2026-12-01, new timetable 2026-12-23)

Shared, the same in all five: `Logic/Travel.lua` (FILE_VERSION 11),
`Data/Travel.lua`, `tools/make_travel.py`, `tools/test_travelboats.lua`.

What was wrong: the loop was guessed from one ride (both rides plus a
minute at each dock) and never put right. A real save had 270 seconds after 11
rides for a loop of 356, so an hour after a ride the wait was random. The
search believed it and sent a player from Orgrimmar to Undercity by way of
Grom'gol. The docks were signs and flight masters, up to 320 yards from the
ship, so most boats could not be learned at all.

- **The loop comes from the client's tables.** `make_travel.py` works out
  each ship's loop from its path in TaxiPathNode: 30 yards a second, gaining
  1 yard a second each second (the game's own object cache gives these for
  both Orgrimmar zeppelins), along the smooth curve through the points, plus
  its waits. A path is cut at each jump or change of continent, and
  the first and last point of a piece only bend the curve. In
  `Data/Travel.lua` a ride is `{ a, b, kind, side, loop, there, back, turn }`:
  on board each way, and from leaving a until it leaves b.
- **Each ride has a dock of its own at each end**, where the ship stops
  (`undercity` and `undercitygromgol`), so the arrow leads to the right
  platform. A harbor's docks share its name.
- **A ride only says where in its loop the ship is.** Dock to dock must take
  what the tables say, within 20 seconds (`RIDE_SLACK`), or it was another way
  there. Kept in `travelBoats["a>b@realm"]` (never rename; realm is the number
  in your GUID): `leave`, `ride`, `loop`, `seen`, `at`. Read for 6 hours
  (`RIDE_FRESH`), since a server restart starts every ship anew. Rows with no
  realm are from older versions: never read, never deleted.
- With no fresh ride the step gives no time ("Wait times show after your
  first ride" only before the first), and a trip counts half a loop.
- **Never two ships in a row to a harbor one ship sails to**
  (`Travel.OneShip` in `Search`), even when the clock says it is sooner.
- **On board** (`Travel:RideTick`): carried with no speed of your own soon
  after standing at a dock. The trip holds, the step gives no time,
  no walk or border crossing is learned, and the trip is worked out
  afresh when it docks.
- Out at sea the client may name no zone. The trip used to be dropped there
  and its steps counted from 1 again; it is kept for 2 minutes
  (`NO_ZONE_KEEP`).
- **The newer ships** (FILE_VERSION 11): boats Stormwind Harbor to Auberdine,
  Feathermoon to the Forgotten Coast (Alliance) and Steamwheedle Port to
  Powderfuse Port (both sides), and a skycutter for each side to Zephras Isle
  (from Dalaran, and from Mulgore). A skycutter is a ship like the rest
  (`Travel.SHIPS`), with the words "Fly to ...".
- **One boat, three stops:** Menethil Harbor, Southshore, Auberdine and
  straight back to Menethil Harbor (path 11167), so it is three rides. The tables
  also hold its old path, 295, without Southshore; 11167 was made for this
  game and has the same two docks, so that is the one used.
  Its minute at the stop in between does not end the ride (`AtStopBetween`).
- **An island on its own continent** (`DATA.islands`, `ISLANDS` in the tool):
  a walk on or off costs `SWIM_COST` more, or the straight line over the
  water beats Feathermoon's boat every time.
- The newer ships, their docks and who may ride them come from the tables. None
  has been ridden to check yet.
- Not yet seen in game: whether `GetUnitSpeed` is 0 on a moving ship, and
  whether all layers of a realm share one loop. The arrow check prints "boat
  and zeppelin times known: N of 14".

## Learned paths (2026-12-01)

Guided travel step 6, the last approved one (plan and mockup as for step 5).
Shared: `Logic/Travel.lua` (FILE_VERSION 8), new `Data/TravelPaths.lua`
(in every TOC after `Data\TravelZones.lua`; full restart), test
`tools/test_travelpaths.lua` and tool `tools/make_travel_paths.py`, the
same in all five. No switch.

- Kept: `Travel:WalkTick` runs on the dock ticker's beat (2 s). While you
  walk (not on a flight, the tram, as a ghost or in a dungeon) it keeps a
  spot every 20 yards, the last 30; crossing into a bordering zone starts
  `overLine`, which takes 8 spots more. A move faster than 40 yards a
  second, a Hearthstone or a teleport ends the walk. `Travel:NotePath`
  thins each side of the line (6 yards), and keeps it account wide in
  `travelPaths["From|To"]` (never rename): `c`, `x` (first spot past the
  line), `t` (tunnel: the subzone name when 2 or more spots were
  `IsIndoors`), `r` (length against straight), `w` (walks), `a`, `p`
  (north, west, ...). Only 150+ yards end to end and at most 1.6 times
  straight; a straighter walk takes the place of the one kept.
- Only one copy keeps paths (`Travel.KeepsPaths`: newest FILE_VERSION,
  then first addon by name); the others read it through `Travel:Kept`.
- Followed: `Travel:Path(from, to)` reads that way or the other way back,
  the straightest of the saves and `ns.TRAVEL_PATHS`. `Travel:FollowPath`
  (from `Toward`) takes a path within 300 yards when going by it costs at
  most 1.5 times the straight way, and aims 40 yards ahead along it. Just
  past a line, the end of the path that brought you is followed too.
  Lookups are cached 5 s (`PathTries`).
- A walk into the next zone used to get no trip at all; now
  `WorthATrip` gives it one when a path is near and on the way, so the
  step box shows "Walk to NAME".
- Words: "Through the tunnel at NAME" (the subzone name as the client
  wrote it, so a shipped name is English) or "Along the road to NAME"
  (no second "toward NAME"). The arrow check prints "walking paths known".
- `UI/TravelMap.lua` was left alone: the world map line stays straight.
- Not yet seen in game: whether `IsIndoors` is true in Forever's tunnels.

## Tags from a merged release PR (2026-12-02)

The owner asked for a release to take one go-ahead. A merged release PR is
now the release: `.github/workflows/tag-release.yml` runs when a pull
request from this repository titled exactly "Changelog for X.Y.Z" merges
into main. It names the tag with `tools/release_tag.py` (the title matched
whole, anything else refused), runs `tools/check_release.py` (CHANGELOG.md
and `ns.RELEASED_VERSION` must say that version) and
`tools/check_private_files.py`, tags the merge commit `vX.Y.Z` and starts
`release.yml` for that tag (`workflow_dispatch`, since a tag pushed from a
workflow starts nothing by itself). `release.yml` is otherwise unchanged
and runs only for a `v` tag: the tests and the clear-to-post check still
come before any upload. A tag that exists is never moved. A tag pushed by
hand still works. So never title a PR "Changelog for X.Y.Z", or merge
one, before the owner's go-ahead. The same files are in all five addons; a
fix belongs in all. Tested in `tools/test_release_tag.py`.

## No Forever labels (2026-12-02)

The owner, 2026-12-02: the addons are made for Forever, so nothing is
tagged, labeled or sorted apart as "Forever" or "Forever's own". Source
lines lost the green "[Forever]" tag, and Upgrade Quest steps lost the
note "Seen dropping on Forever." (its locale key is gone too). The
Dungeons tab's "Forever's own last" sort was taken out in its own PR.
`tools/test_noforeverlabel.lua` fails on any quoted string in Core, UI or
Logic that holds "Forever", outside comments and the About note. The same
rule and test are in every addon.

## Quests of the other side (2026-12-02)

The owner asked: a Horde character never sees or counts an Alliance-only
quest, and the reverse, in the upgrade lists and the dungeon quest lists.
`Finder.QuestSide(questID)` gives a quest's side from Classic's race bits
(not a learned row's), the dungeon quest lists, then `ns.QUEST_SIDES`
(Data/QuestSides.lua). `Finder.SideOpenTo(questID, "A"|"H")` also walks the
quests before it (`Sources.NEEDS`, `p`, a dungeon row's prev), so a quest
after an Alliance quest is the Alliance's. `Finder:QuestOpenTo` (gear
sources, Upgrade Quest, small panel) and `DungeonQuests.ForMe` (lists and
counts) both ask it. A quest nothing gives a side stays for both.

`tools/quest_sides.py <quest facts .json>` writes Data/QuestSides.lua from
the facts' `r` (1 Horde, 2 Alliance) for quests whose rows are silent; a
side seen in game in Data/ForeverQuests.lua that disagrees wins and the
quest is left out. Rerun it after the other quest data tools. Tested in
`tools/test_questsides.lua` and `tools/test_quest_sides.py`. Pretend
quests in tests that take real IDs must clear `Sources.NEEDS` and
`QUEST_SIDES` for those IDs.

## Dungeons and raids apart (2026-12-02)

The owner asked: raids are much harder than dungeons, so they never share a
list or a pick. The Dungeons tab has a Dungeons or Raids pick bar first on
its bar (`Dungeons:ShowRaids`, saved account wide as `dungeonsShowRaids`,
true for Raids, never rename it). On Raids a line under the bar says they
need a big group, and the name heading reads RAID (DUNGEON on Dungeons).
Switching picks again when the one picked is on the other list
(`Dungeons:FillView`). Upgrade Quest has a Raids tab after Dungeons
(`UpgradeQuest.TabOf` puts a raid's drop there; `BestSource` keeps each tab
to its own kind; the Raids box in Find Upgrades hides only Raids). A raid's
quest saved on Dungeons before moves to Raids once (`MoveRaidOff`). A raid
reads "Needs a raid group". Raids have their own colour, `raid` (#FF7AD9),
through `FinderUI.KindColor` wherever a source is tagged.

He also said (same day): the addons are made for Forever, so nothing is
set apart for being Forever's own. The dungeon lists sort by level, then
name (raids after dungeons in the loot and quest lists), with no
"Forever's own last". Tested in `tools/test_dungeonstab.lua` (part 10) and
`tools/test_raidtab.lua`.

## Who Makes It steps (2026-12-03)

A player asked, the owner said build it from the mockup: gear an alt makes
(`Crafting:SourceFor` state `alt`) gets a **Who Makes It:** block on the
Find Upgrades sheet, over the buttons, with each step from the queue to
your bags. `TradeskillsQueue:Trip(source)` reads Tradeskills'
`Queue:TripFor(itemID, recipeID)` (its fields are in Tradeskills'
`Logic/Butler.lua`, "One piece of gear an alt makes"); `TripSteps(trip,
source, butler)` turns it into `{ kind = "done" | "now" | "next", text,
when }`, and `TripTitle` names the crafter, profession and skill.

Steps: queued in Tradeskills; who mails the materials to the crafter (sent
ones tick off, "In X's mail"); materials nobody has, to buy or gather; the
crafter makes it; the crafter mails it back; take it from the mailbox and
put it on. With Butler loaded the mail and craft steps say Butler fills the
mail and shows the craft; without it they say what to do by hand. Before
the click every step waits; after it the first step not done is the one
waiting now. `Find:BuildTrip` and `Find:PaintTrip` in `UI/FindUpgrades.lua`
draw it: a well with dark glass rows in turn, the one waiting now
`glassActive` with a gold left edge and arrow, done steps muted with a gold
tick, later ones dim with a small dot. The sheet's Queue It button reads
Queued through `TradeskillsQueue:Label`, like the Upgrade Quest's.

Hidden when you make it yourself (`mine`), when Tradeskills is off or has
no TripFor, and whenever Tradeskills answers nil: an alt on the other side
or another realm, one left out in Butler, gear that binds on pickup. No
setting. Tested in `tools/test_tsqueue.lua` and `tools/test_findupgrades.lua`.

## Bug pass fixes (2026-12-04)

Four fixes, each with a test that fails without it.

- **Links carry the level.** Forever writes the character's level and a
  spec number into every item link (the ninth and tenth numbers after
  "item:"), so the same piece has a new link after each level-up.
  `Items.SteadyKey(link)` (Data/Items.lua) is the link without them.
  `charDB.wornOnce` is now `{ [key] = true }` by `Items.SteadyKey`
  (never rename it); a list kept by whole link is read once and kept by
  the new keys (`Steady` in Logic/SwitchGear.lua). Ask
  `SwitchGear.WasWorn(known, link)`, never index the list with a link.
  Anything else kept by link across a level-up should use the same key.
  `tools/test_wornoncelevel.lua` plays links with a level in them.
- **A new Off Spec piece waiting.** With the Off Spec's gear on,
  `MakeStandIns` (Logic/OffSpec.lua) lets the Main Spec's piece stand in
  for every worn piece the Main Spec would swap, not only pieces of the
  Off Spec's outfit: a better Off Spec piece in the bags takes the worn
  one out of the outfit. `tools/test_offpiecewaiting.lua`.
- **A spec's own piece has no spec lines.** `Tooltip.SpecLines` gives
  nothing when either verdict is "equipped" unless the other spec gains.
  `tools/test_ownpiecelines.lua`.
- **Who Makes It rows.** `Find:TripRow(index)` makes a row when a trip
  has more steps than the eight made at the start
  (`tools/test_findupgrades.lua`). A very long trip on a short sheet has
  not been seen in game.

## Gentle scans and kept item facts (2026-12-04)

The owner still felt a few seconds of stutter at a level-up and on
hovering gear, and players reported the same. Nothing a player sees
changed, but a scan nobody waits on ends later (about three times as many
frames), so the Level Up card and the character sheet's marks come a
little later. The scripts are in the project files under
`Docs/handoff/equipment-stutter/` (`run4.lua` plays a real save). The
fake game's times are far too low for a scan; trust its counts of what is
asked of the game. Real times need `/beq perf` from the game.

What was found: a level-up (the Level Up card), a hover over a character
sheet slot (`Finder:Latest`) and the upgrade quest's own look each start a
full scan, which took a quarter of every frame until it ended. The first
scan of a session read about 1,400 tooltips, and every scan asked the
game for each item's stats again.

- **Gentle jobs** (`Core/Worker.lua`): `Worker:Run(build, finish, calm,
  gentle)` gives back the job. A gentle job is one nothing on screen waits
  for. While every job under way is gentle, a share is `GENTLE_PART`
  (0.08) of a frame, at most `GENTLE_MS` (1.5 ms), never under
  `GENTLE_MIN` (0.5): about 1.3 ms at 60 frames a second, where it was 4.
  `Worker.Hurry(job)` makes one full again.
  `Finder:ScanInBackground(done, gentle)` passes it on; a caller without
  it (an open page) hurries a gentle scan under way. Gentle today: the
  Level Up card, `Finder:Latest` (a hover), the character sheet's marks,
  `UpgradeQuest:FreshScan`, and the login gear list when nothing waits on
  it. The Equipment window's pages, Search Again and the Off Spec's scans
  keep the full share. **A new caller with nothing on screen waiting must
  pass `true`.**
- **Stats kept for the session** (`Items:Stats`): by item ID then link,
  once the client has the whole item. Dropped for an item when the game
  says it loaded again (GET_ITEM_INFO_RECEIVED) and for all at a level-up
  (`Items.ForgetStats`). Read only: never change a table it hands back.
- **Tooltip facts kept between sessions** (`Items.Facts`, the account
  save's `itemFacts`, never rename it): `classes[itemID]` is false or the
  "Classes:" names joined by commas, `schools[itemID]` is false or the
  school damage table, for a plain "item:ID" link only. Dropped when the
  game's build or language changes and after `Items.FACTS_DAYS` (7), since
  a hotfix can change an item with no new build. A tooltip with a line
  that can't be read (an instance) is never kept. A second session's
  first scan read 18 tooltips where the first read 1,416; the save grows
  by about 20 KB.
- `FinderUI.LevelOf` reads the level `Items:Info` kept before it asks the
  game (the Level Up card asked 198 times in one frame).
- `/beq perf` keeps 30 rows and counts worker shares over 8 ms as
  "Finder:long slice".
- Tested in `tools/test_smoothness.lua`.
- Not done: a level-up still judges everything again; the first bag
  open of a session reads a tooltip for each piece of gear in the bags.
  Stats over a level-up and places between scans: see "Level-up and
  scan garbage (2026-12-15)".
- Not seen in game.

## Cleaner screens (2026-12-04)

The owner approved before and after mockups for every Equipment screen on
2026-12-04 and asked for all of them to be built. What changed, so a later
change keeps it:

- Section names are Title Case, one size up (`small`); column headings stay
  caps (`tiny`). Find Upgrades filters, Upgrade Quest, Dungeons' Quests
  Inside (a `section` line kind, a heading for Find too), Training, Gear Road
  stops and list head, Welcome.
- Rows are one line. What used to sit on a grey second line is on the row's
  hover: Find Upgrades (`row.notes`), Dungeons quests (`line.sub`, gain in
  GAIN), Training weapon skills (`line.tip`, "Level 20" or the city on the
  right, amber when an upgrade waits).
- Footers say counts only, no paging words or helpers: Find Upgrades "12
  upgrades. 3 on the auction house. 2 hidden by your filters.", Upgrade Quest
  "1 to 8 of 20", Dungeons "3 upgrades. 4 quests left.", Training "3 to train
  now. 2 more at level 18."
- Upgrade Quest pills are one line, `QuestTab.NeedsText` ("Needs: Level 18,
  part of a 3 quest chain", amber for what you lack; chips carry `short`).
- Training top line is Label: Value (`costLead`, `haveLead`); the skip count
  is on the button, "Show Skipped (2)".
- Small panel: the New Upgrade box has no plate and no repeat line; its glow
  flares then fades to 0. The menu uses the tab's words. Bar hovers are names
  only.
- Level Up card: no LEVEL UP word, no number boxes. Banners are Title Case.
- Stat Weights and Characters lose their footers (`FOOT = 0`); what a weight
  is sits on the WEIGHT heading's hover, Forget has its own hover.
- Welcome: switches with a colon, one line each, what each does on the row's
  hover; "You can change them later in Settings." is the Skip hover.
## Bronze Plate buttons (2026-12-04)

The owner picked style 4 of the button mockups for every button in all five
addons. `Widgets.CreateButton` draws it; the colors and painting live in
`UI/Theme.lua` (`bronzeTop`, `bronzeBottom`, `bronzeLitTop`,
`bronzeLitBottom`, `plateTop`, `plateBottom`, `plateShadow`;
`Theme.PaintPlate`, `Theme.PlateLabel`, `Theme.PlateSheen`), the same in
every addon.

- Main button (`opts.primary`): face fades from `bronzeTop` to
  `bronzeBottom`, 1 px `metal` edge with an `accent` top edge, a faint
  `accentHi` line inside the top, words `accentHi` with a black shadow.
  Under the mouse the face goes to `bronzeLit*`, the edge to `accent` and
  the top edge to `accentHi`. No glow, at rest or under the mouse.
- Other buttons: face `plateTop` to `plateBottom`, `border` edge, `accent`
  words; under the mouse the edge goes `accent` and the words `accentHi`.
- Held: the face drops a step darker (`Theme.PLATE_PRESSED`) and the words
  move down 1 px. Disabled words stay in their dim key.
- Danger buttons keep `loss` words and edge on the plain plate.
- A button with `opts.baseColor` (over the game world) keeps its flat face.
- The Blizzard window style still dresses buttons in the game's red with a
  gold label; nothing there changed.
- The old solid gold face with dark "ink" words, the bevel and the halo are
  gone from buttons. Switches and picked segments still use gold and ink:
  they are not buttons.

## Brighter words on see-through panels (2026-12-04)

The owner picked "Brighter Words, Thin Outline". While a panel in
`UI/SeeThrough.lua` (hunts, quest, the small panel) is see-through and the
mouse is off it, every word gets the font's OUTLINE flag and the greys
(`muted`, `dim`) turn `mutedSeeThrough` (#EFE6CF). `Theme.WordsOverWorld(frame, on)`
in `UI/Theme.lua` does it, the same as in Farmer, and keeps each word's own
flags and color; it wraps that word's `SetTextColor` and `SetFont` once, so a
redraw while see-through keeps the look and still updates what comes back.
Words that already have OUTLINE or THICKOUTLINE are left alone. The shadow
keeps its old rule. The step box (`UI/TravelCard.lua`, the same in all five)
colors its grey lines parchment as it makes them. Tested in
`tools/test_seethroughwords.lua` and `tools/test_stepbox.lua`.


## One Settings window (2026-12-04)

The owner said build it (2026-12-04), from the one-settings mockups and
word tables. One window for every Blackthornes addon, 940 by 580, in the
house look: the name "Settings" in the top left corner (no plate), Find a
Setting in the title row, the minimize and close gems. Three columns:
All Addons and each loaded addon on the left, with the owner's emblem
under them; the picked addon's pages in the middle; that page's rows on
the right, one setting a row on dark glass, the control at the row's
right end, with the hand-drawn scroll bar.

- `UI/OneSettings.lua`, FILE_VERSION 2, is the same file in all five (a
  fix to it belongs in all five). Every copy signs up in
  `_G.BlackthornesOneSettings`; the highest FILE_VERSION builds the window
  (the first loaded on a tie). `ns.OneSettings:Join(key, entry)`,
  `:Open(addonKey, pageKey)`, `:Toggle()`, `:IsShown()`. The entry fields
  are listed at the top of the file.
- A page's rows are built by the addon that owns them, with its own
  widgets and words, the first time the page shows, through a kit:
  `kit:Section`, `:Row`, `:Switch`, `:Pick` (a pick bar for two to four
  short words, else a drop-down; `control.choose(value)` picks one),
  `:Button`, `:Confirm`, `:Stepper`, `:Box`, `:Note`, `:Custom`,
  `:Reload`. Each control reads its value again every time its page shows
  (`kit:OnSync`), so no Refresh list is needed.
- All Addons pages: Visual Styles, Panels, Arrows, Tooltips, Sounds,
  Sharing, What's New, About. A page with nothing on it is left out. The
  shared rows set every addon at once: each addon's `write` (the quiet
  writer it gives UI/SharedChoices.lua) and `set` (windowScale,
  oneWindow, resetWindows), the look choices through
  `SharedChoices:SetLook`, Mute All Sounds through `SharedChoices:SetMute`.
  One Window and Window Locations are written once
  (`OneSettings.ONCE`). Each addon adds its own section to Tooltips,
  Sounds and Sharing (`entry.parts`) and its "<Addon> Settings:" Set
  Default on Panels (`entry.restore`).
- Equipment's rows read its own saved names through `entry.get`:
  `finderScale` for Window Size, `questArrowSize` for Arrow Size. No
  saved key changed name.
- The emblem: `Media/OneSettings/Disc.tga`, `Ring.tga` and `Center.tga`,
  made by `tools/make_emblem_art.py` from the owner's two pictures
  (never redrawn, only scaled). The ring turns once about every 50
  seconds by the game's Rotation animation, only while the window shows
  and Motion is Full (`OneSettings.MayTurn`).
- The one window's gear opens the All Addons pages here. Until an addon's
  own pages move in (steps 2 to 4 of the build), its entry in the left
  column holds one row that opens its old Settings. Step 5 takes the old
  pages out.
- Tested in `tools/test_onesettings.lua`, which also checks that every row
  of the old Tooltips, Sounds and Sharing pages has a place on the new
  ones.

### Equipment's own pages (step 4, 2026-12-04)

`UI/SettingsOnePages.lua` builds Equipment's five pages in the one
window: Gear, Stat Weights, Upgrade Quest, Characters and Panels
(`ns.OnePages.PAGES`, `ns.OnePages.Build(key, kit)`). It loads before
`UI/Settings.lua`, whose Join passes `pages` and `page`. Words are the
Equipment word table's; the old Settings pages stay until step 5.

- Every row writes the key the old page writes (`ns.db`, `ns.charDB.spec`,
  the modules' own setters). The old Show on Screen grid became one switch
  a row under On Screen.
- Stat Weights and Characters are lists, not rows: a copy of
  `ns.WeightsPage` / `ns.CharactersPage` (`setmetatable({ frame = false },
  { __index = module })`) builds into the page through a small stand-in
  for the old pages object, and grows the page in `UpdateScroll`. The two
  modules' click handlers now call the copy that drew them (`page:` in
  place of the module name), so both copies answer their own clicks.
- Tested in `tools/test_onesettings.lua`: each page builds to its last
  row, the list pages draw their lists, every old row has a place, and
  rows write their keys.

### The old pages out (step 5, 2026-12-04)

The old Settings tab's pages are gone: `UI/SettingsPages.lua` (and its
TOC line) and the page code in `UI/Settings.lua`. What stays there: the
spec picks (`SpecChoices`, `SetSpec`, `OffSpecChoices`, `SetOffSpec`,
`SpecHint`), `WeaponsHint`, `RedrawArrows`, `StyleDescription`, Window
Locations, `SETTING_KEYS` (now with `huntsSeeThrough` and
`questPanelSeeThrough`, written by the Panels page since step 4),
`RestoreDefaults`, the game's AddOns options entry, the slash commands,
`WriteShared` and the Join.

- The Equipment window's Settings tab (`Gear:ShowTab("settings")`,
  `Gear:Open("settings")`) opens the one Settings window and leaves the
  tab showing lit. Settings is no page of the window (`Gear.pages.settings`
  is nil).
- `SettingsUI:Show(page)` opens Equipment's pages; old page names map
  through `SettingsUI.OLD_PAGES` (`general` is Panels, `tooltips` is All
  Addons' Tooltips, `all` and `about` open All Addons). `Hide`, `IsShown`,
  `Toggle` ask the one window; `Refresh` calls `OneSettings:Refresh()`.
- The share switch (`shareData`, North America only) moved from About to
  All Addons' Sharing page: `OneSettingsParts.sharing` is answered through
  a metatable only in the region, so elsewhere no empty Sharing page shows.
- `UI/OneSettings.lua` is FILE_VERSION 3 in all five (2: Sister Addons on
  What's New, `OneSettings:Refresh()`; 3: `Window:Open` shows the window
  before it picks a page, so a page that skips a hidden window is drawn
  on the first open).
- Tests reach rows through `env.SettingsRows` and `env.SettingsControl`
  in `tools/testenv.lua`; the list pages through `ns.OnePages.weights` and
  `ns.OnePages.characters`. `tools/test_settingsscroll.lua` went with the
  old pages.
- A page that grows while it shows (Stat Weights, Characters) fits the
  scroll through `FitScroll(kit)` in `UI/SettingsOnePages.lua`, which asks
  the drawing copy (`OneSettings.Drawer().api.Window`), not this addon's
  own Window, and keeps the scroll where it was (Discord, 2026-12-05).

## The Polestar tab (2026-12-05)

The owner asked for it and said build it (2026-12-05). `Logic/Polestar.lua`
is the same file in all five addons (FILE_VERSION 1); a fix to one belongs
in all.

- Settings: All Addons > Every Arrow > "Arrow:" (deDE "Pfeil:") replaced
  "Use TomTom:". It lists Blackthornes and whichever of TomTom and Polestar
  are installed, and is hidden when neither is. Saved as `arrowBy`
  ("ours", "tomtom", "polestar"; shared through `UI/SharedChoices.lua`,
  written by each addon's WriteShared through `ns.Polestar:SetBy`). Unset
  keeps the old rule: TomTom when installed and `useTomTom` is not false.
  Polestar is never picked by default. `useTomTom` stays (never rename) and
  in step: `TomTomLink.IsOn` reads `arrowBy` once it is set, and
  `TomTom:SetOn` (the slash command) moves `arrowBy` too.
- With Polestar picked, each arrow driver calls `ns.Polestar:Take(state)`
  in place of `ns.TomTom:Take(state)` (same returns: shown, put away) and
  `ns.Polestar:Clear()` in place of `ns.TomTom:Clear()`. The place goes to
  one shared "Blackthornes" tab in Polestar's guide panel, one `goto` step
  per addon's place, newest first. Polestar plans the trip, draws its own
  arrow, and follows our tab only while it is the open tab.
- The arrow state skips our trip while Polestar wants the place
  (`ns.Polestar.Wants(target)` before `ns.Travel:Use`), so our step box,
  world map line and minimap trail stay away. `UI/TravelMap.lua` and
  `Logic/Travel.lua` did not change.
- Put away: the player closing our tab forgets the arrow (seen through
  `Polestar.Engine.TabIds()`). Our arrow put away (X, arrival, a newer
  Blackthornes arrow, a dungeon) takes its step out; the last step out
  closes the tab. A tab Polestar will not open (six tabs, logging in)
  leaves our pill and trip, and is asked again after 10 seconds.
- Polestar calls (GPL, nothing copied, all inside a pcall):
  `Polestar.Lookup.RegisterPlanner("blackthornes", build)`,
  `Polestar.Lookup.Guide("blackthornes", "1")` (opens tab
  `lookup/blackthornes/1`), `Polestar.API.ReplaceSteps` (API.version 1;
  another version counts as not installed), and `Polestar.Engine.TabIds`,
  `GetTabs`, `CloseTab`. Step coordinates are 0 to 100.
- The five copies share `_G.BlackthornesPolestar` (sources by addon folder
  name, `putAway`, `open`); the highest FILE_VERSION's functions run it.
- Read against Polestar 0.4.3.1. Tested with a fake Polestar in
  `tools/test_polestar.lua` (the same file in all five).
- Each place gets its own step key (FILE_VERSION 2, 2026-12-15). Polestar
  knows a step by its goals' verbs and ids: a goto's `location`, else its
  map. With the map alone, every place in one zone was the same step, so a
  place reached left the next one there checked off at once (Take Me There
  showed Polestar's check mark and 100%). `Board.Offer` names each new
  place (`source.place`: key, `time()`, count) and `Board.Steps` passes it
  as the goal's `location`. Read against Polestar 0.5.0.2
  (`Own.stepParts`, `Engine.ReplaceSteps` in Core/Engine.lua). Farmer's own
  Goals, Grind and Route tabs still key their gotos by map.

No doubled minimap line (the owner, 2026-12-08): while `arrowBy` is "polestar", `UI/TravelTrail.lua` (shared) lays no trail dots (`TravelTrail.PolestarGuides`), since Polestar draws its own minimap line. Another pick brings them back. Tested in `tools/test_travelcorpse.lua`.

## Fast item asks (2026-12-06)

A player on 2.10.0 saw "Still asking the server about 2740 items." take ten
minutes to reach 1860. Two causes in `Logic/Finder.lua`: each batch of 40
waited ANSWER_SETTLE (2 s of quiet) before the next, and an item the server
answered with success false (it does not have it) was asked again on each
full scan, three scans in all, and counted as waiting meanwhile.

Now: once every item of a batch has answered, `AskNextSoon` asks the next
on the next frame (not for the first burst after a real change, which still
settles and rescans). An answer with success false gives the item up at once
and keeps it in `itemFacts.missing` (inside the existing save key, per build,
7 days), so later sessions skip it; `GaveUp` reads it. A nil success is an
answer, never a "lacks". Test `tools/test_askfast.lua`: 2,740 items with a
0.3 s server went from 159 s to 23 s, each asked once.

## The glass look with Blackthornes UI (2026-12-10)

Blackthornes UI is the sixth addon (its own repo): a glass bar along the
top of the screen and its own auction house. When it is loaded, or on and
loadable (it loads after the five), this addon draws in its smoked glass
look. Without it, nothing changes. The owner asked for this to be easy to
undo. It merged to main on his word (2026-12-11); to take it out, revert
that merge in each of the five.

- Round See-Through buttons (Farmer's `SeeThrough.Round`, Tradeskills'
  `GoldGoalUI.MakeRound`; the owner, 2026-12-10) turn into glass gems
  (`Glass.RestyleRound`): a grey disc in a thin ring, with a small ring
  whose left half is the house gold. A no-op in an addon without one.
- `UI/GlassLook.lua` (FILE_VERSION 9, the same in all five) loads right
  after `UI/HouseKit.lua`. `Glass.On()` decides once
  per session, the first time it is asked after the saved data loads. The
  player's pick of the Blizzard window style wins over glass.
- It works like `UI/BlizzardLook.lua`: it changes `Theme.colors` in place
  to the glass values (each with its own alpha, which `Theme.Unpack`
  multiplies into the caller's) and wraps the house pieces (`Titanforged`
  `Dress`, `Reach`, `Opened`, `StartGlint`; `Theme` `PaintPlate`,
  `PlateSheen`, `SetHalo`, `HeaderGlow`, `Bevel`, `HouseHeader`, `Recess`,
  `Fill`; `Widgets` `CreateTabStrip`; later `SharedWindow.AddSwap` and
  `FoldWindow.Add`).
  Each wrapper asks `Glass.On()` as it runs, so with the look off the house
  function runs as before.
- A window or panel on its own on the screen (parented to UIParent) gets
  its glass body when its flat `window` fill is made. The fill stays in the
  house code but paints nothing; its alpha and shown state go to the body
  (`Glass.Follow`), so Kills & Loot's See-Through still fades it. Its square
  `Theme.Border` lines go out. Panel gems (`Widgets.CreatePanelGems`) and
  Farmer's lock gem turn into glass gems.
- See-through palette keys (rows, hovers, borders, button faces) are mixed
  toward the glass body's middle with a raised alpha (`Tint`), so house code
  that paints a key's red, green and blue solid gets a dark grey, never
  solid white.
- Buttons are Bronze Plate in glass (the owner, 2026-12-10; follow the Bronze Plate pattern): a solid
  face, lighter at the top, smoked glass for plain buttons and bronze for
  the main one and for anything painted "on" through `PaintPlate` (a
  switch, a picked chip), lit under the mouse, a step darker held
  (`Glass.COLORS` `plateTop`, `plateBottom`, `bronze*`, laid over the same
  palette keys). The house paints the edges and the gold words with their
  black shadow (`plateShadow`). Never solid gold with dark words. Picked
  pick bar segments call `Glass.PaintPicked`.
- Below the bar (2026-12-10: the Your Run card sat over it): a window or
  panel on its own (any `Theme.Fill` on a frame parented to UIParent, and
  `Titanforged:Dress`) goes through `Glass.KeepBelowBar`. It adds
  `Glass.BarDrop(frame)` (how far Blackthornes UI's `BlackthornesUIBar`
  reaches down, plus `BAR_GAP`, 0 while it is hidden) to the top of the
  frame's clamp insets, now and on each show, keeping the house's own
  insets (it wraps the frame's `SetClampRectInsets`). Only frames clamped
  to the screen are held; anchors and saved spots are untouched.
  The frame's `GetClampRectInsets` answers the house's own insets, the
  ones `SetClampRectInsets` takes, and what the house asked for is kept on
  the frame (`frame.glassBelowBar`), shared by the five copies, so a frame
  two of them keep counts the bar once (FILE_VERSION 5, 2026-12-10).
  Before, it answered the game's insets with the bar in them, and Butler's
  tabs (`ButlerTabs:HoldTabsOnScreen` reads the one window's insets,
  `LetTabsGo` sets them back) added the bar once more on every visit:
  after seven the one window stopped a third of the way down the screen.
  Tested in `tools/test_glasslook.lua` (section 8b).
- The bar built after a panel (FILE_VERSION 6, 2026-12-12): a panel open
  at login (Kills & Loot, Goblin Gold) is built and shown before
  Blackthornes UI builds its bar, because that addon loads after the
  five. Read only as a frame showed, the bar was never counted for such a
  panel until it was closed and opened again. Each copy now keeps its
  frames in a weak list. `Glass.BarCame` runs once on
  `PLAYER_ENTERING_WORLD` (`Glass.barWatcher`): it hooks the bar's OnShow,
  OnHide and OnSizeChanged (`Glass.WatchBar`) and holds every kept frame
  again (`Glass.BarMoved`, which does nothing while the bar is where it
  was). Nothing is hooked without the glass look. The watcher is its own
  frame, as the file's `ADDON_LOADED` one is, because `ns.RegisterEvent`
  takes different arguments in the five addons.
- The bar moved (FILE_VERSION 7, 2026-12-14): Blackthornes UI's Unlock
  Bar lets the player drag the bar anywhere and leave it there. Only a bar
  whose top is at the screen's top (within `Glass.BAR_TOP_SLACK`, 2 units)
  counts in `Glass.BarDrop`: one left lower down holds no window under it.
  A drag fires no OnSizeChanged, so `Glass.WatchBar` also hears the bar's
  SetPoint (`hooksecurefunc`; Blackthornes UI sets it again at each drop),
  reads it then and once more on the next frame, and `BarAt` counts the
  bar's top too. Tested in `tools/test_glasslook.lua` (Unlock Bar section).
- In a fight (FILE_VERSION 8, 2026-12-15, from the speed and save
  check): a window holding a secure button (Pets' Feed button and Pet
  Strip, Butler's Bags, Farmer's fishing bars) is protected, and the game
  blocks an addon changing it in a fight. The bar can move in a fight
  (Blackthornes UI fits it again on UNIT_AURA), so `Glass.BarMoved`, a
  kept frame's OnShow and the house's own `SetClampRectInsets` skip a
  frame whose `IsProtected` answers true while `InCombatLockdown` does,
  and keep it in a weak list. `Glass.fightWatcher` (its own frame)
  listens for PLAYER_REGEN_ENABLED only while something waits;
  `Glass.FightOver` then holds each one below the bar as it is. A frame
  that isn't protected follows at once, as before. Tested in
  `tools/test_glasslook.lua` (in a fight). Not seen in game: whether
  Forever blocks SetClampRectInsets on a protected frame at all.
- The gems sit inside the window's top right corner (close at `GEM_X` in,
  middle at `GEM_Y` down; fold and swap left of it), where the house frame
  has them on its rim (2026-12-10: they sat over Butler's Bags button and
  Equipment's Settings tab). A window with a button or tab up there asks
  `Glass.GemRoom(frame)`: how far in from the right edge a button beside
  the gems starts, clear of all three plus `BESIDE_GAP`; 0 with the look
  off. Butler's Bags (`UI:PlaceBagsButton`) moves up beside the gems, in
  line with them, as mockup 11's Scan button sits; inside the one window
  the gems are put away, so `ButlerTabs` Bare calls `window:OnBare(bare)`
  and Bags goes back to the header row. Equipment's tab bar (`Gear:Lay`)
  stops its tabs `GemRoom` short of the right edge. Tradeskills' Scan
  Auctions (`UI:PlaceScanButton`) starts at least `GemRoom` in, at `GEM_Y`.
- A hanging tab strip's picked tab (2026-12-10: Your Bags looked
  see-through): the house paints it `header`, a faint tint meant to lie on
  a window, but a hanging tab is out over the world. `Glass.PaintTabs`
  runs after each `Select` and gives it the `window` glass the tabs at rest
  have, with a gold tint brighter at the top. Tabs inside a window keep the
  house paint.
- Corner, shadow and gem pictures are read from Blackthornes UI's own
  `Media` folder by path (`corner_fill`, `corner_edge10`, `shadow_corner`,
  `disc`, `ring`, `close_x`, `cross`). Without them the frame falls back to
  square corners and no shadow.
- The close gem (the owner's pick, 2026-12-10): a bold X from Blackthornes
  UI's `close_x` picture, drawn at `Glass.CLOSE_MARK` (0.66) of the gem so
  it spans 46% of it, on a calm red (`closeFill` 168, 62, 54 at 0.92) with
  no edge at rest and a gold edge under the mouse. With an older
  Blackthornes UI that has no `close_x`, its `cross` is drawn at 1.05 of
  the gem instead. Blackthornes UI's own close gem matches.
- The new look (2026-12-15, FILE_VERSION 9, with Blackthornes UI's new
  kit): buttons are square Bronze Plate in a thin gold edge with a bevel
  lit from above. `PaintPlate` gives a plain face a step lighter under the
  mouse and sinks it while held (darker at the top); the `PlateSheen` is
  the bevel's light line (warm on the main button); the
  `Widgets.CreateButton` wrap adds a dark line along the foot
  (`glassBevel`, faded with the face) and `Glass.OwnEdges` takes over the
  edges' `SetColorTexture`, so whenever the house paints them they come
  out gold at rest, brighter under the mouse (as far as the house's
  hover has got, `Motion:Value`), bronze's own round a bronze face and
  faded on a button that can't be pressed. A danger button, one waiting
  for its second click, one with an outline and one with a face of its
  own keep the house's edges. The `Widgets.CreateSwitch` wrap
  (`Glass.Switch`) puts out the pill and draws a groove with a diamond
  knob (Blackthornes UI's `knob_off` and `knob_on`), gold up to the knob
  when on; the house still moves the knob and says when it changes. With
  an older Blackthornes UI that has no knob art the house switch stays.
  The switch keeps Blackthornes UI's proportions: the groove a third of
  the track's height (a shade fading down inside its top), the gold a
  fifth, the diamond's art four thirds.
- A button that can't be pressed (the house's `disabled` or the game's
  `IsEnabled`, `Glass.Off`) fades its face, edge, top light line and gold
  words together to `Glass.DIM` (0.42), as Blackthornes UI's: `PaintPlate` keeps the
  main one bronze (`glassBronze` on the face), `Glass.DimWords` takes
  over the label's `SetTextColor` (the house would grey it), and the
  game's own Disable and Enable repaint through `Glass.Repaint`.
- The gems, with Blackthornes UI's `gem_light` and `gem_shine` art: a
  disc in the rim's color with the light in its body over it, a light
  inside the top, round the red one a thin dark ring two pixels out, and
  round a glass one its ring, two pixels wide, just outside it. Gems sit
  `Glass.GEM_GAP` (S(16)) apart, as the mockups', and `Glass.GemRoom`
  follows it.
  Without that art the disc is one flat color, as before.
- No new player words. No saved keys.
- Tested in `tools/test_glasslook.lua` (the same in all five): without
  Blackthornes UI nothing changes; loaded or loadable turns glass on; off,
  not loadable or missing leaves it off; the Blizzard style wins; the
  choice is read once; buttons are Bronze Plate; frames on their own keep
  below the bar; the picked hanging tab is solid; `GemRoom` clears all
  three gems. `tools/test_glasssettings.lua` checks the Settings tab ends
  left of the gems, and where it always did without glass. Butler's
  `tools/test_glassbags.lua` checks its Bags button.

## Raids not open on Forever yet (2026-12-11)

A player was shown bracers from a raid not out on Forever yet, and the
enchant pick changed for it (`Enchants:UpgradeWaits` sees any upgrade in
the slot). `Finder.RAIDS_NOT_OPEN` (Logic/Finder.lua) lists the Classic
raids not open yet, by `Sources.DUNGEONS` key: Zul'Gurub, Molten Core,
Blackwing Lair, both Ahn'Qiraj and Naxxramas. Their drops give no Finder
source, from Classic's tables or from drops seen on Forever. Open on
2026-12-09: Onyxia's Lair, Barrow Deeps and Hyjal Summit (the last two
have no drops in our data yet). Take a raid off the list the day it opens.
The Dungeons tab's Raids list still shows every raid's loot to browse.
An upgrade quest saved before the fix is kept. Tested in
`tools/test_raidsnotopen.lua`.

Quests and crafts too (2026-12-12). The first fix shut boss drops only, so
quest rewards that need one of these raids and gear crafted from their
drops still showed as upgrades. Now:
- `Finder.QuestInClosedRaid(questID)`: a quest named in
  `Finder.RAID_QUESTS` (Zul'Gurub's class quests and its heads quest,
  which are on no dungeon quest list), a quest on a closed raid's dungeon
  quest list (`ns.DUNGEON_QUESTS`, `ns.FOREVER_DUNGEON_QUESTS`), or a quest
  that comes after one of those. Such a quest gives no Finder source.
- `Finder.CraftInClosedRaid(itemID)`: a craft with a material in
  `Finder.RAID_MATERIALS` (the material's item, to the raid it drops in)
  whose raid is closed gives no craft source.
- The Raids list (`DL:Rows`, `Dungeons:Lines`) still lists a closed raid's
  loot and quests, but marks and counts no upgrade there.
Both lists follow `RAIDS_NOT_OPEN`: when a raid comes off it, its quests
and crafts come back by themselves. Left alone, because our data does not
say they need a raid: the "Armaments of War" quests and a few one-off
quests, and enchants whose formulas dropped in these raids. Tested in
`tools/test_raidsnotopenquests.lua` and `tools/test_raidsnotopenlist.lua`.

## Bug pass panel (2026-12-14)

One pass by two reviewers apart (Opus and Fable). Five bugs, each with a
test that failed first, plus one from the Pets pass:

- Quest sides: `QuestLearn:Lay` let a taker's side narrow a quest
  Data/ForeverQuests.lua ships open to both, so a Horde alt seeing Willix
  the Importer took it from the account's Alliance characters.
  `QuestLearn.ShippedToBoth` ("AH", or no side SideOf can find: 84 of the 86
  shipped with no side are checked by hand as both) now stops it, and
  `OfferedToBoth` in Logic/DungeonQuests.lua asks it too (The Twin Bears,
  Tome of Twilight). Saves narrowed before heal at the next login.
- `Tracking:Holding` reads `Items:WornNow`: with the Off Spec's gear on, a
  hunt put on never finished, and a Main Spec piece in the bags counted as
  worn.
- `BagIcons:Sells`: a piece judged "equipped" that is not on (a Main Spec
  stand-in, a weapon put away for a fishing pole) is kept. Butler gets
  sell = false and says Look at It for these; keeping them outright in
  Butler would need a new Butler line and the owner's yes.
- Weapon skill names: `WeaponSkills.Shown(name)` and `Compare.SkillShown`
  give the client's own name. `result.skill`, `result.ignoredSkill` and
  `skill.name` stay English: Training tab rows key on them.
- School spell damage: `Items.SCHOOL_WORDS` reads the Equip: line in
  deDE, frFR, esES/esMX, ruRU and zhCN by its words (school word, words
  every such line has, no healing word, no %, the Equip: word first when
  the client names it). The wording is the Classic clients'; not seen on a
  Forever client in another language. Tooltip facts kept on those clients
  are read again once (the stamp gains ".2"); English keeps its stamp.
- Set Default: `arrowBy` joined `SETTING_KEYS`; the test draws the All
  Addons Arrows page with TomTom and Polestar faked.

Guards for kinds that came back: tools/test_sidesstayboth.lua (every quest
open to both stays so, every path), tools/test_wornreads.lua (every
`Items:Equipped` reader listed with why), tools/test_anylanguage.lua
(English patterns on client text, English skill names in player words).
Not proven, left: `Items:WornSignature` and `UpgradeChat:Worn` read the
stand-ins; `Alts` `Against` has no off-hand cut; `SwitchGear:State()`
swapBack count.

## Quest rewards missing at a hand-in (2026-12-14)

A player (and the owner) saw the hand-in window show the reward a quest
gives outright but none of the rewards to choose from; Complete then failed
("You don't meet the requirements for that quest") and talking to the giver
again showed them all. It began with Equipment installed. The game loads a
reward it has not seen (Forever's own items most of all) from the server
as the window opens, on the same line as every other item read. A full
read of an item the client lacks (`GetItemInfo`, `GetItemStats`) asks the
server for it, and a finder scan reads thousands through `Items:Info`
(`Wearable`), around the guard `Finder:Request` already had for the quest
window. So the scan's asks queued ahead of the rewards.

Now `Items.Hold(link)` (`Data/Items.lua`) says to wait while a quest or
gossip window is open (`Items.Talking`) and the client says it lacks the
item (`C_Item.IsItemDataCachedByID` false). `Items:Info` then reads the kind
only (no level) and `Items:Stats` returns nil, the same as for an item not
loaded. `Finder.QuestWindowOpen` is `Items.Talking`, so gossip windows hold
`Finder:Request` too. A client without the cache call reads as before.
Not proven in game: that the client leaves out choices it has not loaded
in time. Test `tools/test_talkhold.lua`.

## Level-up and scan garbage (2026-12-15)

From the speed and save check of all six addons. The rig is in the
project files under `Docs/handoff/speed-save-audit-2026-12-15/rigs/eq/`,
run like the real-save rig in `Docs/handoff/equipment-stutter/`.

- **Stats kept over a level-up.** `Items.ForgetScaling` (PLAYER_LEVEL_UP)
  drops only heirlooms (`Items.HEIRLOOM`, quality 7),
  links with the old level written in them, and links whose quality is
  not known. `Items:Info` keeps `quality`. A second level-up in the rig
  read 11 stats where it read 1,011. Scores are still forgotten at a level
  (`Compare:ForgetScores`): what a rating gives moves with it.
- **Rolled links kept** like plain ones (`RolledLink` in Logic/Finder.lua):
  about 600 item info reads a scan.
- **Places kept between scans** (`Finder:KeptPlaces`, `Finder:PlacesFor`):
  the vendor, quest and dungeon places for each item, kept in the same
  record as the nowhere list (`Finder:NoSources`), so the same things let
  them go: the level, side, class, race, quest filters, `SourcesMoved`,
  a new `Sources` table, `RAIDS_NOT_OPEN`, `LayForeverItems`. A vendor's
  spot and price seen in game are laid on the kept place at each ask
  (`FreshVendor`). Crafts, the auction house and the zone order are fresh
  at each ask. An item with a done quest left out is not kept. Picking up
  or dropping a quest a drop needs (`Sources.HOLD`) calls `SourcesMoved`
  (`Finder:OnQuestLog`). `SourcesFor` may hand back the kept list: read
  only. A gear swap scan in the rig made 1.3 MB of garbage where it made
  2.9; a level-up still works places out again, since the level moves them.
- **The vendor list read once a burst** (`NPCSpots:UpdateSoon`):
  MERCHANT_UPDATE comes for every item sold; the list is read
  `NPCSpots.UPDATE_WAIT` (0.3 s) after the last one, and not after
  MERCHANT_CLOSED. MERCHANT_SHOW still reads at once.
- Tested in `tools/test_smoothness.lua`, `tools/test_nosources.lua` and
  `tools/test_npcspots.lua`. Not seen in game.

## Stat weights tuned (2026-12-15)

Our own rounded numbers. Raid Bosses spell hit cap is 17. Retribution: spell power and holy damage 0.9, agility 0.7, hit 20, crit 15. Tanks: Protection warrior dodge 6, parry 6, block 2, crit 5, hit 9; Protection paladin dodge 6, parry 6, block 2, spell power 0.8; Bear dodge 6, crit 5. Players' own weights still win. Pinned in `tools/test_statweights.lua` and `tools/test_ratingsandcap.lua`.

## The upgrade quest follows changed weights (2026-12-15)

A player changed their own stat weights and the suggestions stayed the
same. Two causes, both fixed and tested in `tools/test_questweights.lua`:

- `UpgradeQuest:FollowWeights` (called from `Check` before `PickEmpty`)
  keeps `weightsKey`, `Weights.generation` plus the Main Spec. When it
  moves (a weight, the hit cap, Best Armor Only, the spec picked, or new
  talents that move Auto), each tab whose quest was picked by the upgrade
  quest itself picks again from a scan under the new weights. A quest
  followed by hand (`quest.followed`) stays, and nothing is skipped. It
  waits for the finder's scan (`recheck`) when there is none yet.
  `Weights:Changed` calls `UpgradeQuest:UpdateSoon`.
- The Stat Weights page kept the spec it first opened on for the whole
  session. `WeightsPage:Start` now remembers the spec in use (`inUse`) and
  moves to the new one when it changes; a spec picked on the page stays
  until then. Weights for a spec not in use still change nothing, as meant.

## Key Bindings sections (2026-12-16)

The game's Key Bindings page (a retail engine) makes one titled section per
binding `category`, titled with `_G[category]`, and draws a `header="..."`
line as a blank spacer, never as words. So with every addon on
`category="ADDONS"`, five rows read "Open or close the window" with no name
over them (a player's report). Each Blackthornes addon's Bindings.xml now puts
every key in `category="BINDING_CATEGORY_BLACKTHORNESEQUIPMENT"`, with no `header`, and the
Lua sets `_G.BINDING_CATEGORY_BLACKTHORNESEQUIPMENT` to the addon's name beside
`BINDING_HEADER_BLACKTHORNESEQUIPMENT` (kept). A new key takes the same category.
`tools/test_keysections.lua` builds the page as the client does and checks
it. The same in all five addons; Blackthornes UI has no keys.

## Stays shut after a close on leaving (2026-12-17)

A player's video: the one window up on Butler, a vendor opened, Tradeskills
("Open By Itself At: Vendors") turned the window to itself, and when the
vendor closed the window came back on Butler. `SharedWindow.Left` kept
"go back to Butler" and Tradeskills' close came after it, so the go-back
ran anyway. Now any close that is not an addon's own close on leaving
(`Close(true)`) counts up `hub.closes`, and the go-back does nothing when
the count moved since `Left`. `UI/SharedWindow.lua` FILE_VERSION 20, the
same in all five; section 19 of `tools/test_sharedwindow.lua`. In
Tradeskills, `UI:OpenWithShop` also leaves the one window alone when it is
already up (`tools/test_stayclosed.lua`).

## Glass as the default look (2026-12-17)

The owner approved the mockups and the new words. Shared files: `UI/GlassLook.lua` FILE_VERSION 10, `UI/OneSettings.lua` FILE_VERSION 5 and `UI/SharedChoices.lua` (a `glass` look kind). The other four addons copy them as they are.

- **Window Style** is Glass (`"glass"`, the default for a new save), Gold Frame (`"titanforged"`, the house frame) or Game (`"blizzard"`). A saved Gold Frame or Game pick is never changed. Gold Frame with Blackthornes UI loaded drew glass before Glass was a pick, so it still does until the player keeps their look (`Glass.Wanted`). Init copies the defaults into the save, so a Gold Frame pick and the old default look alike: that is why an old save keeps Gold Frame and gets the card.
- **The one-time card** ("A New Look", Try Glass / Keep My Look, the close gem keeps the look): shown a few seconds after the world loads, out of a fight, for a save that holds Gold Frame or Game, by whichever addon gets there first (`board.glassCard` on the shared choices board stops the rest that session). The answer is a look kind, `lookChoices.glass` = ask, kept or tried, written to every loaded addon's save. A Window Style pick in Settings answers it too. Try Glass writes Glass to every addon (`OneSettings.WriteAll`) and reloads.
- **Settings:** Colors shows only with Gold Frame (it is the Visual Styles page's last row, so nothing moves).
- **Art** ships in `Media/Glass` (14 files from Blackthornes UI's Media, coins included); Blackthornes UI's copies are the fallback (`Glass.FindArt`). Never rename them.
- **Colors:** Blackthornes UI's neutral smoke (body 46,48,52 / 22,23,26 / 19,20,23; text #ECE7DE; muted #9C968B).
- **Glass pieces any addon can use:** view tabs (`Widgets.CreateViewTabs`) and top tab strips are words with a gold line under the open one (`opts.quiet` for a thinner, dimmer line); a check box is a switch named first with a ":" (`L["%s:"]`; "On" and "Show" are left off; a fifth argument is the room its name may take); `Glass.Money(copper)` draws coins as pictures; `CreatePanelGems(header, { smallGems = true })`; `Dress(frame, { portrait = true, cornerName = "Equipment", cornerAt = { x, y } })` shows the short name where the emblem was.
- **Equipment:** the window names itself "Equipment" in its corner and the tabs start past it; My Gear's cards lose their boxes and numbers, with a faint line between; the row Put It On buttons are plain, so each screen has one bronze button; the Upgrade Quest panel's gems are smaller. Old capital headings are Title Case in every look (German in normal German case); "Turn it on" is "Turn It On". MAIN and OFF over Find Upgrades' two gain columns stay as they were: "Off" is already a key that means a switch is off.
- **Tests:** `tools/test_glassdefault.lua`. `tools/testenv.lua` sets Gold Frame for every suite and keeps the card shut, so suites test the house look unless they pick Glass.
- Left to tidy (from the mockups): the picked View button could stand out more, the trainer line's coins wrap, and "Click a slot" is helper text.

## Big files map (moved from CLAUDE.md, 2026-12-17)

Reading a huge file whole runs the session out of room. Sizes are
from 2026-11-16 and only grow. Find more with `find . -name '*.lua' | xargs wc -lc | sort -n`.

- Never read a file below whole. Use `grep -n` to find the spot, then read
  about 150 lines at a time (Read with `offset` and `limit`).
- Never read data tables or locale files whole. Grep them for one key.
- CLAUDE.md is big too. Grep it for a heading, then read that part only.
- Generated files (`Data/`) are written by their `tools/` script. Never edit
  them by hand, and never open them to see what they hold.

Data tables (generated, grep only): `Data/Sources.lua` 6265 lines, 479 KB; `Data/QuestEnds.lua` 1857 lines, 233 KB; `Data/Crafts.lua` 1675 lines, 127 KB; `Data/ForeverQuests.lua` 664 lines, 106 KB; `Data/ClassSpells.lua` 1538 lines, 84 KB; `Data/ForeverDrops.lua` 943 lines, 72 KB; `Data/ItemSets.lua`, `Data/Enchants.lua` and `Data/DungeonQuests.lua` are 36 to 55 KB. Some lines run past 1000 characters (`Data/ForeverVendors.lua`, `Data/ForeverDrops.lua`, `Data/Sources.lua`): grep them with `-o` or cut the output (`| cut -c1-200`).

Locale (grep one key, never read): `Locale/ruRU` 1206 lines, 99 KB; `frFR`, `deDE`, `esES`, `zhCN` are each about 1207 lines, 73 to 79 KB.

Code:
- `UI/FindUpgrades.lua` 1570 lines, 60 KB: the Find Upgrades tab and its side sheet (see "Find Upgrades" in Docs/claude-notes.md).
- `UI/SmallPanel.lua` 1580 lines, 60 KB and `UI/UpgradeQuestTab.lua` 1169 lines, 45 KB: the small panel and the Upgrade Quest tab (see "Upgrade Quest tab and the small panel" in Docs/claude-notes.md).
- `UI/DungeonsTab.lua` 1102 lines, 45 KB and `UI/TrainingTab.lua` 786 lines, 30 KB: the Dungeons and Training tabs (see "Dungeons and Training tabs" in Docs/claude-notes.md).
- `UI/MyGear.lua` 1453 lines, 54 KB: the My Gear tab (`UI/GearWindow.lua` is the window and tab bar; see "The Equipment window and My Gear" in Docs/claude-notes.md).
- `Logic/UpgradeQuest.lua` 2532 lines, 108 KB: the upgrade quest.
- `Logic/Weights.lua` 1667 lines, 69 KB: stat weights.
- `UI/Widgets.lua` 1683 lines, 62 KB: shared widgets.
- `Logic/Finder.lua` 1572 lines, 64 KB: upgrade finder.
- `UI/SettingsOnePages.lua`: Equipment's pages in the one Settings window; `UI/WeightsPage.lua` and `UI/CharactersPage.lua` draw its Stat Weights and Characters lists. `UI/Settings.lua` keeps the spec picks, saved keys, Set Default and slash commands (see "One Settings window (2026-12-04)" in Docs/claude-notes.md).
- `UI/WhatsNew.lua` 1245 lines, 46 KB: the What's New window.
- `Logic/ClassTraining.lua` 1085 lines, 43 KB: class training.
- `UI/SharedWindow.lua` 1082 lines, 41 KB: the one window.

Over 800 lines or 30 KB, same rule: `Logic/QuestArrow.lua`, `Logic/Travel.lua`, `Logic/Compare.lua`, `UI/FinderShared.lua` (what the tabs share from the old Upgrades list), `Docs/claude-notes.md` (120 KB), `CHANGELOG.md` (1069 lines), `README.md`, `docs/FOREVER_API_FINDINGS.md`.

The same file lives in several addons: `Logic/Polestar.lua` (FILE_VERSION 2, the Blackthornes tab in Polestar; see "The Polestar tab (2026-12-05)" in Docs/claude-notes.md), `UI/SharedWindow.lua`, `UI/OneSettings.lua` (FILE_VERSION 6, see "One Settings window (2026-12-04)" in Docs/claude-notes.md), `UI/WhatsNew.lua`, `Logic/Travel.lua`, `Logic/ClassTraining.lua`, `UI/TooltipBlock.lua` (not Pets), `UI/GlassLook.lua` (FILE_VERSION 12, the gold rim with cut corners; see "The glass look with Blackthornes UI (2026-12-10)" and "Glass as the default look (2026-12-17)" in Docs/claude-notes.md), `UI/SharedChoices.lua` (its `glass` look kind, 2026-12-17). A fix to one belongs in all.
## Settings polish in glass (2026-12-17)

GlassLook FILE_VERSION 14 and OneSettings FILE_VERSION 7, the same in all
five addons, from the approved glass mockups:

- The Settings window's three columns are wells of their own (`wellDeep`,
  a color only the glass look has, added by `Glass.Apply`). Rows are a
  shade lighter than the well; a picked row has the warm `glassActive`
  fill and its gold edge. A small B (the emblem's `Center` art) sits
  before "Settings", level with the name.
- A pick bar's picked choice has a thin gold line along its foot
  (`Glass.MarkPicked`, wrapped over `CreatePickDropdown` and
  `CreatePickBar`). Hidden when greyed out or when nothing is picked.
- The gold line under an open tab is as wide as its words plus
  `Glass.TAB_LINE_PAD` each side (`Glass.LineUnder`). A strip's gliding
  line (`Glass.ShortLine`) blends the gap it takes off from the old tab's
  to the new one's as the slide goes, so a slide never jumps at its start.
- `Glass.EMBLEM` is 20 (was 26), centred on `Glass.GEM_Y`.
- `Glass.TuckGrip` hides every BACKGROUND and BORDER region of a grip, so
  only its dots stay (the grip's `Theme.TopSheen` line read as a dash).
  Words at a window's foot keep `Glass.GripRoom()` clear of the right
  edge (Pets' version text).

## Easier to read glass (2026-12-18)

`UI/GlassLook.lua` FILE_VERSION 17, the same file in all five, with
Blackthornes UI's `UI/Theme.lua` to match. Every word in glass reads at
4.5 to 1 or more against what is behind it; `tools/test_glassread.lua`
holds that (its first part is the same in all five).

- Darker smoke (`bodyMid` 15,16,18), lighter greys (`muted` 190,183,170,
  `dim` 164,158,147, `mutedSeeThrough` 206,199,186), lighter red (`loss`
  255,124,110), a clearer stripe (`glassAlt` 0.06) and a softer picked
  fill (`glassActive` 0.12).
- The row under the mouse is one near-solid shade (`glassHover` and
  `rowHover` 43,44,46 at 0.95). Its gold wash is `Glass.HOVER_WASH` (0.05)
  in glass, 0.10 in the other looks. A picked row gets no hover light.
  A tint drawn under a row's hover is covered while the mouse is on it.
- Poor, rare and epic item names take a lighter shade (`Glass.QUALITY`)
  only on labels made by `Theme.CreateLabel` in glass: `Glass.LiftLabel`
  wraps SetText (color codes, Forever's named link colors `|cnIQ3:`, and
  the grey codes in `Glass.GREY_CODE`) and SetTextColor (the game's poor,
  rare and epic colors). GetText and GetTextColor answer what was given.
  A label made with CreateFontString directly does not lift. Icon rings,
  game tooltips and chat keep the game's colors.

## Clearer glass: word shadows, lit layers, rim light (2026-12-19)

`UI/GlassLook.lua` FILE_VERSION 18, the same file in all five, with
Blackthornes UI's `UI/Glass.lua` to match. Nothing changes without the
glass look. No new file, so `/reload` is enough.

- Every word from `Theme.CreateLabel` gets a soft black shadow 1 px down
  and right (`Glass.WORD_SHADOW` 0.6; the window's name and gold words
  `Glass.WORD_SHADOW_GOLD` 0.7). Words an addon makes its own way (an edit
  box, a hint) take it through `Glass.ShadeWords(label)`, which does
  nothing outside glass.
- Three steps of glass. `Glass.Sink(frame, opts)` sinks a list or well a
  step (`sunk` black 0.27, a soft shadow inside its top, a faint light at
  its foot unless `opts.lip = false`); every `Theme.Recess` and (where it
  exists) `Widgets.CreateScrollList` sinks; a scroll list's well is drawn
  on its parent (`opts.host`; it shows, hides and moves with the list, and
  sits on the list itself while the list is on a window's own glass), so
  words the parent shows over an empty list stay on top. Rows in a sunk scroll list take
  `sunkAlt`, `sunkHover` and `sunkActive` (`Glass.SinkRows`), and the well
  ends at the last row shown (`Glass.FitWell`). `Glass.Raise(frame, opts)`
  lifts a filter row or a heading row a step (`raised` white 0.036, a light
  line on top, a dark one at its foot unless `opts.foot = false`;
  `opts.to` runs it down to a list's top, `opts.rules` puts out the lines it
  stands in for). `Glass.Bands(toolbar, headings, list, rule, tight)` does
  both for a tab. `Glass.RaiseShown` puts a band out and back (a filter row
  that wrapped beside a pane). A tab strip's hairline is put out while a
  band shows right under it (`Glass.TidyRules`).
- The glass between is a shade darker (`bodyUpper` 17,18,21) under a short
  top fade (`Glass.BODY_FADE`, at most a fifth of the window).
- The gold rim lights the glass just inside it (`rimGlow`, `rimGlowSide`,
  `rimGlowFoot`); at a cut corner the two lights meet on the slant.
- Every new piece joins the window's body (`Glass.Follow2`), so See-Through
  fades it with the glass, and the rim light goes out with the rim inside
  the one window. Each walk up a frame's parents stops after 16 steps. A
  frame's own SetScript drops hooks on it, so the top fade and the bands
  hook through `KeepHook`, which hooks again after each SetScript.
- `tools/test_glassread.lua` holds every word at 4.5 to 1 inside a sunk
  list and on a band too, the sunk stripe at 1.14 and the picked row at
  1.2 against both neighbours. `tools/test_glasslook.lua` checks the new
  pieces, their fade and the tab line.
- Here: the wells sink through `Theme.Recess` and the search box shades its words. No heading rows, so no bands.

## Bug pass (2026-12-19)

- The bag scan (UI/UpgradeChat.lua) keeps its counts, worn set, waiting
  items and untrained upgrades by `Items.SteadyKey`, with the link each key
  has now in `UpgradeChat.links`. Keyed by link, a level-up or spec change
  made every carried piece look newly looted, so a piece that became
  wearable at the new level was announced, and with Put on upgrades on,
  put on. `tools/test_upgradechat_levelup.lua`.
- A banner that waited in the Toast queue is judged again before it shows
  (`Toast.Stale`): a "put it on" banner whose piece left the bags is
  skipped, and an upgrade banner (`gain`) no longer a wearable upgrade
  too. A tracked hunt's banner may be gear for a later level, so only the
  bags count for it. `tools/test_toaststale.lua`.
- A quest page (QUEST_DETAIL) from the giver whose list showed within
  `UpgradeQuest.PICKED_FROM_LIST` (now 600 s, was 10) is read together with
  that list's quests, so a player who reads the list a while before picking
  no longer has the upgrade's quest noted as not offered.

## Bug pass (2026-12-21)

Three bugs and the switch names that missed the standard.

- **The quest panel comes back.** `Panel:Unfold` (every way that asks the
  upgrade quest back) clears `questPanelOff`, the Upgrade Quest tab's
  "Panel: Show". With it off the quest said to follow the panel and no
  panel showed. `questPanelOff` is in `SETTING_KEYS`, so Set Default turns
  the panel's switch on again. `tools/test_panelback.lua`.
- **How You Gear Up and Solo Quests Only.** `Finder:SetSoloOnly(false)`
  calls `UpgradeQuest:BoxChanged("solo", false)` itself, so Settings' chip
  and Find Upgrades' switch take a style's name off as the quest tab and
  the panel's menu do. `SetStyle` writes `soloQuestsOnly` directly and
  never goes through it.
- **A fishing pole in hand.** `Wear:CanAuto` holds a main hand or off hand
  piece back ("pole") while `Items:WornNow(16)` is a fishing pole, so Put
  On Upgrades never takes the pole off. It is offered the usual way; armor
  still goes on. Nothing puts it on when the pole comes off: a pole swap
  passes no event on (`ns.NothingChanged`). `tools/test_polewaits.lua`.
- **One switch, one name.** Settings' Quest Filters chips are "Solo Quests
  Only" and "Change on a New Zone", as on the quest tab. The welcome card's
  rows use Settings' own keys with their ":" ("Upgrade Arrows:", "Tooltip
  Line:"), so each language writes its own colon; a hover's heading drops
  it. Stat Weights' "Every Stat:" is a label before a switch with no words
  (`allStatsLabel`). The backup card's labels are Title Case. "Upgrade
  Hunts:" is no longer in capitals in German, French, Spanish and Russian.
  `tools/test_switchnames.lua`.
- **Dungeons, "Upgrades Only"** is kept as `dungeonsUpgradesOnly` (never
  rename it), true or nil, as Hide Finished Quests is kept.
- Gold Frame and Game keep their square check boxes on Find Upgrades, the
  Upgrade Quest tab and the Dungeons tab; only Glass draws them as
  switches (the owner's pick, 2026-12-21).

## Gem marks (2026-12-21)

One family of marks on every small round gem, the same in all five
addons and in Blackthornes UI. Each mark is a white picture over the whole
gem, drawn on a grid of 24 squares with one stroke (the close X's weight,
3 squares) and round ends, and tinted by the code: the gem's own dark ink
in the house look, the close X's white (`gemMark`) in the glass look.

- **The art** is written by `tools/make_gem_marks.py` (the same file in
  all five) into `Media/Frame/`: `MarkFold` (the fold bar; stood on its
  end with `HouseKit.Upright` it is the plus's upright), `MarkRing` (the
  See-Through ring), `MarkLockOpen` and `MarkLockShut` (Farmer's panel
  lock: one body, keyhole cut clear, the open shackle lifted with its right
  leg free). Blackthornes UI's `tools/make_glass_art.py` draws its own
  copies from the same numbers. Never draw them by hand, and never give an
  old file name a new meaning: a new state gets a new file.
- **Gaps were measured** at the gem's smallest size: the shut shackle's
  hole stays clear down to a gem 14 px across (`LEG` 3.25), and the open
  lock's gap is clear at every size. Change a number there only after
  measuring again.
- **`HouseKit.HasArt(name)`** asks once whether the client has a file. A
  client not restarted since the art came lacks it, and every caller then
  draws the mark it drew before (the plain bar, the padlock of blocks, the
  half that brightens, the one eye). `HouseKit.Mark(button, name, r, g, b)`
  draws a mark or answers nil.
- **State, not the click.** The lock shows how it is now (shut while
  locked). The See-Through button is an empty ring while off and the ring
  with its left half in `accent` (never `accentHi`; dark ink on the gold
  gem, see the next section) while on
  (`HouseKit.SeeMark` and `HouseKit.PaintSee`; the ring is
  `round.seeRing`, never `round.ring`, which is the glass gem's own edge).
- **In glass** (`UI/GlassLook.lua` FILE_VERSION 19 on) every grey gem gets a
  smoky dark disc just under it (`foldBacking`, black at 0.45, 1 px wider
  each side) so it reads over bright ground; the red close gem has none.
  Old See-Through buttons without `seeRing` keep the thin glass ring.
- **Tests:** `tools/test_gemmarks.lua` (with the art, without it, and in
  glass). The test runner shares one Lua state: a suite that stops halfway
  leaves its fakes behind and others fail after it.

## The next marks in the family (2026-12-21)

Look only: every mark keeps its box, its spot, its clicks and its colors,
unless a line here says otherwise. The art is written by
`tools/make_gem_marks.py` (the same file in all five) into `Media/Frame/`.
Every caller asks `HouseKit.HasArt` and draws the old mark on a client not
restarted since the art came.

- **`ChevronDown`, `ChevronRight`:** an open V at the family's stroke. The
  down one is every drop-down's arrow (`Widgets.CreateDropdown`, 12 across,
  its middle where the four bars' middle was). Sort and trend triangles stay
  triangles.
- **`MarkSwapJoin`, `MarkSwapSplit`:** the swap gem (`UI/SharedWindow.lua`
  FILE_VERSION 21): one window with its rail filled in, two tall windows.
  Their edges are 2 squares, not 3: at 3 the insides close up at the
  smallest size and the pair reads as 00. No corner is more than 8.5 squares
  from the middle: the mark is 22 across, and the glass gem under it only
  16.3.
- **`MarkLockShutSmall`, `MarkLockOpenSmall`:** the padlock with no keyhole,
  for a gem 17 across or less (Farmer's `PanelLock.SMALL`): the gold gem 16
  across, and every glass gem, 16.3 across. `UI/GlassLook.lua` (FILE_VERSION
  20) asks for the padlock again after it sizes the gem.
- **`UpgradeArrow`:** better gear, or a gain. Never use it for a sorted
  column, and never use the sort triangle for a gain.
- **Open and shut** is one mark in all five: the family's bar in gold while
  open, the same bar stood across it while shut (`HouseKit.FoldMark(parent,
  colorKey)`: a 14 across frame with `:SetFolded(folded)`, nil without the
  art). Every heading or row that folds uses it. A side panel's or a strip's
  arrow, which slides something out, is a chevron, not this.
- **A typed "+", "-" or "x" on a button** is drawn by `HouseKit.Sign`, which
  `Widgets.CreateButton` and the search box's clear x call. The label stays
  and holds the spot and color; give it another word and the word shows. So a
  new button still types the sign, and never measures the label for one.
- **`MarkSearch`** is every search box's glass (`HouseKit.SearchArt`), from
  the same numbers as Blackthornes UI's. **`MarkCheck`** marks a picked line
  in the right-click menu (`UI/RowMenu.lua`). A done check in words is the
  travel arrow's `Media/Arrow/Check`, never the game's.
- **`UpgradeBadge`** is `UpgradeArrow` in a dark edge, for an item's icon
  (`HouseKit.UpgradeBadge(texture, colorKey)`; false without the art).
- **See-Through in the gold look:** a button beside the gold lock and fold
  gems is a gold gem too (`HouseKit.SeeMark(round, size, { gem = true })`,
  `HouseKit.LightSee` for the mouse), its ring and half in their dark ink.
  The half reaches a little under the ring so no light line shows between
  them. The glass look draws its own gem and quiets this one
  (`round.seeGem`).
- **Tests:** `tools/test_iconfixes.lua` pins the new pictures, the old names
  and each fallback; `tools/test_gemmarks.lua` the gems.
- Here a gain's arrow is `Widgets.CreateGainArrow(parent, size)`: My Gear's
  slots, color key and rows, Gear Road, and Find Upgrades' sheet. Sorted
  headings and the step a list is on keep `SortArrow`. The arrow on bag,
  loot and reward icons is `UpgradeBadge` (`UI/BagIcons.lua`), tinted `good`,
  or `offSpec` for the other spec. `tools/test_gainarrow.lua` tells them apart.

## Deep review: fixes, speed, screens (2026-12-22)

**Fixes**, each in `tools/test_deepreviewbugs.lua`:

- `MakeOutfit` (`Logic/OffSpec.lua`) tries every main hand with its best
  partner and keeps the best pair. The best main hand alone could take the
  one weapon the off hand needed.
- `Enchants:StatsOf` and `ScoreOf` take the slot: weapon damage counts half
  in slot 17. That enchants are halved there like the weapon is assumed for
  Forever, not seen.
- `Compare:Why` takes off what the hit cap took (`result.hitLost`) and halves
  the damage of the weapon going into the off hand (`result.goesOff`, "item"
  or its "partner") and the one coming out of it (`comesOff`), so the words
  add up to the verdict's gain. A verdict made from another
  (`Backup:WithPartner`) sets all three.
- A shield or held item in place of an off-hand weapon has that weapon's half
  damage to beat, not all of it (`Compare:Against`, `Alts`).
- `UpgradeQuest.Worn` asks `Items:WornNow` as well as `Equipped`, which
  answers with the Main Spec's pieces while the Off Spec's gear is on.
- Also Good is kept by the count of ignored pieces too.
- `Alts.GearIn` passes over a soulbound copy without calling the piece seen.
- `DungeonLoot.SAME_BOSS`: a boss whose drops are noted under another name
  than the game's list has. A new such pair is one line there.

**Speed and memory**, in `tools/test_firstopen.lua`:

- `Gear:BuildPage(key)` builds a tab's page when it is first shown. Code that
  reaches into another tab's frames must allow for a page not built yet.
- `Data/ForeverDrops.lua` leaves out what nobody can wear. Always run
  `tools/forever_drops.py` with `--tables`, or those rows come back.
- `QuestLearn.LetGo`: after `LayAll`, `ns.ForeverQuests` says only `side`,
  `races` and a home `zone` for each quest, one record shared by many. Read
  anything else from `Sources.QUESTS`, and never write to a record.
- `DungeonLoot:Drops(key)` rows are `Sources.FOREVER`'s own: `{ mob, dungeon,
  chance }`, with `classic = true` on one made from Classic's data. Never
  write to them.
- `MyGear:LetGo()` and `Find:LetGo()` drop a page's old scan when a new one
  is in and the page is out of sight (`Finder:Build`).
- In the fake game: first open 696 frames and 73 ms, now 226 and 25 ms; held
  after load 19.8 MB, now 17.7; after the first open 52.5, now 34.8; after
  every tab, a swap and a level 59.0, now 53.8.

**Dungeons.** `Dungeons:Lines` shows the bosses on the game's list
(`ns.FOREVER_BOSSES`) first, then "Loot Not Seen Yet" with their names on one
line, then one "Other Mobs" row that opens on a click (`othersOpen`, not
saved), then the quests. What is inside it is always read, marked `inside`;
`Dungeons.Match` leaves it out while folded and looks through it for Find. Never tell a boss by its
drop rate: a few kills read as 100%. Upgrades Only and a dungeon with no
list fold nothing.

**My Gear.** The list's gains are three columns (`MyGear.ListGains`), each as
wide as its heading with the sort mark in the player's language. Best Upgrade
names the bigger of the bags' piece and the one to get (`ListBest`). The
figure's color key is one line along the top (`PlaceKeys`). The hint is Gear
Road's only.

**Swap Your Weapons.** `MyGear.SwapGain()` is the gain, in percent, of
holding the two worn weapons the other way round: both fit either hand, 1% or
more, never when the off hand's is the faster. Its card stands where Ready
Now does when nothing is ready. `MyGear:SwapHands()` picks up slot 17 and
then 16; the button is grey in a fight. Not yet tried in the real game.
Tested in `tools/test_swapweapons.lua`.

**Find Upgrades** in glass: `LineUp` puts the rail's switches in one column
with the counts left of them. **Upgrade Quest** while off: `Tab:PaintOffer`
shows `Tab.FirstUp()`: the quest kept on the tab it was left on, else what
`UpgradeQuest:Choose` picks for it from the last scan, else the next tab's.
Each is asked `UpgradeQuest:Keeps` first, the questions `Check` asks, so a
new reason to drop a quest goes in both. It starts no scan.

## An off switch for every window that opens by itself (2026-12-23)

Anything that comes up by itself has a switch in Settings, on to start with
so nothing changed for players. A new pop-up needs one too.

- `upgradeDoneBanner`: the Upgrade Done! plaque when an upgrade quest is
  finished. Off, the plain Upgrade Quest Complete banner that stands in for
  it stays away too.
- One-time cards (First Time Setup, A New Look) have no switch: they end for
  good once answered.

## Sharing a slice at a time (2026-12-25)

`Core/Serialize.lua` and `Comm.Hash` are the same work in Farmer,
Tradeskills and Equipment; a fix belongs in all three. The text and the
checksum must never change, since other players' copies compare them.
`tools/test_shareslices.lua` (the same file in all three) holds both against
a plain version.

- The encoder makes no function a table and needs no pcall for a plain whole
  number. `Comm.Hash` takes four bytes a round, the same sum.
- `Serialize.InSteps(work, per, wait, done)` runs work over frames;
  `DecodeInSteps` (Farmer, Tradeskills) uses it. Nothing inside the work may
  encode, decode, hash or `Rest` inside a pcall: Lua 5.1 can't stop there.
- Tradeskills and Equipment build the table they offer with
  `Contribute:WithBuilt(done)`: a copy in the first slice, then the encoding
  and the checksum over the next frames. A hello or an ask that comes
  meanwhile waits for the same build. Farmer's records were spread over
  frames already (`Share:Build`).

## Shared speed savings (2026-12-25)

Shared, the same in all five: `Logic/Travel.lua` (FILE_VERSION 13),
`UI/TravelTrail.lua`, `UI/GlassLook.lua` (FILE_VERSION 21) and
`tools/test_sharedspeed.lua`.

- **One copy of the travel tables.** Each addon ships the same
  `TRAVEL_DATA`, `TRAVEL_ZONES` and `TRAVEL_PATHS`. As `Logic/Travel.lua`
  loads, `OneCopy` compares its own with the first loaded addon's (kept in
  `_G.BlackthornesTravel.data`) and takes that one when every value is the
  same, which frees about 77 KB in each addon after the first. An addon with
  other values keeps its own. Read these tables, never write to them.
- **The minimap trail makes nothing to throw away at rest.** It looks ten
  times a second. `TravelTrail:Step` reads the clock only once there is an
  arrow to draw for. `Read` in both travel files passes on the answers of
  pcall without a table, and `Travel.Number` and `Travel.Readable` run
  functions made once. A minute with no arrow up went from 108 KB to clean up
  to none in each addon (fake game).
- **No throwaway functions in glass labels.** Every label in the glass look
  passes through `Glass.LiftColor` and `Glass.LiftText`. The small functions
  they run inside a pcall are now made once, when the file loads. One redraw
  of Pets' Pet tab leaves 90 KB to clean up instead of 142 KB (fake game).

## Less work, less memory (2026-12-25)

Nothing a player sees changed. Measured in the fake game on a real-sized
save, not in the real game. The scripts are in the project files under
`Docs/handoff/equipment-speed-2026-12-25/`; its README says how to compare
two versions word for word.

- **Bags.** `Items:BagSignature` reads again only the bags BAG_UPDATE named
  since the last look. It reads all of them when none was named, when one
  could not be read, while a fishing pole is in hand, and every
  `Items.ALL_BAGS_EVERY` seconds. `Items` asks for a slot's count, quality
  and bound state once for each piece of work.
- **Scans.** `Finder.DropPlace` hands one table to every item a boss drops
  at one rate, items with nowhere share one empty list, and `Items:Info`
  hands one table to every item of a kind, level and quality. All of these
  are read only: copy one before you change it.
- **Pages** make rows, cards and views when something first goes in them.
  Code that reaches into another page's frames must allow for one not made
  yet (`MyGear.list`, `MyGear.strip`, `MyGear.backupCard`,
  `Find.sheetTrip`, `UpgradeQuestTab.listView`).
- **Shipped data.** `Data/QuestEnds.lua` holds its rows as text and
  `Sources.ENDS[quest]` makes a quest's table when it is asked for, so
  `pairs(Sources.ENDS)` lists only those already asked for.
  `Data/Sources.lua` (an item's `v`, `q`, `g` and `d` lists) and
  `Data/ForeverDrops.lua` write what more than one item has once and share
  it. Never write into one: put a new list on the row (`QuestLearn.With`).
  Their tools write this shape.
- **Dungeon drops.** `DungeonLoot:Index()` only counts each dungeon's items;
  `DungeonLoot:Drops(key)` lays out one dungeon.
- **The quest arrow** reuses its tables from one draw to the next.
- Tested in `tools/test_scanmemory.lua`, `test_bagwork.lua`,
  `test_loginwork.lua`, `test_buildlater.lua`, `test_findlines.lua` and
  `test_lightdata.lua`, which count work and tables, not time.

## The profession and skill an item needs (2026-12-26)

An item's tooltip and its Where to get it lines name the profession and its
skill (the upgrade quest's steps still name the profession alone):
`Crafting.ProfessionSkill(source)` gives "Tailoring 245", or the profession
alone when the skill is not known (a recipe laid in by `LayLearned` carries
0, and three late recipes carry 1 without the `s = 1` mark). `Crafting:Describe`, `Crafting:TooltipLine` and
`Enchants:Describe` use it. The tooltip's Crafting line shows for every
crafted item, bind on pickup ones from another profession and ones for
another class too; the finder still never offers those.

`source.profession` and `wear.profession` are in the player's language
(`Crafting.ProfessionName`), so never compare them with an English name;
compare the skill line (`Crafts.ITEMS[id][1]`).

Gear only a crafter can wear says "Needs Engineering 245 to wear" on My
Gear and Gear Road too, on a line of its own while the skill is short, under
the level when it waits on both (`FinderUI.WaitsFor`), and on a slot's hover. For
such gear the skill to make it reads "Made with", not "Needs", so the two
are not mixed up. A Gear Road row grows with its words (`Road:PaintRows`);
`Road.more` says a piece is left below, and scrolling stops there.

The hover on a My Gear or Gear Road row lists the craft under Where to get
it, so it sets `Tooltip.craftBelow` while the game draws the item and the
Crafting line stays off. The Find Upgrades list keeps its Where column
short: the skill is in the item's details beside it and on the hover.
Tested in `tools/test_professionneeded.lua`.

## Your bags on My Gear (2026-12-26)

A row at the foot of My Gear's figure shows the four bags with their sizes,
an arrow on the smallest and the slots in all; a click lists the bigger bags
to put on or go and get. "Bags" is the last line of the List view too.
"Show My Bags:" on the Gear page turns it off (`showMyBags`, account wide,
on to start; never rename it).

- **Files:** `Logic/Bags.lua` (what is carried, what is bigger, Put It On),
  `UI/MyGearBags.lua` (drawing), `Data/Bags.lua`, written by
  `tools/make_bags.py` from the client's Item and ItemSparse, Tradeskills'
  `RecipeBook.lua`, `ForeverRecipes.lua` and `LearnSpots.lua`, and
  `Data/Crafts.lua`. Its `DROPS` are typed in by hand from Farmer's drops.
- **Nothing new is called in a sister.** Prices come through
  `Logic/AuctionGear.lua` and `Crafting:SourceFor`, as for gear.
- **A bag is no gear.** Crafted bags stay out of `Crafts.ITEMS`, because the
  gear scans walk it: `Crafting.Row(itemID)` finds a recipe's row in either
  table. Quests that give a bag are noted in `Sources.BAGS` by
  `QuestLearn:Lay`. Bags add nothing to the upgrades counted or to Next to
  Go Get.
- **What is compared:** the smallest ordinary bag; an empty slot is 0.
  Quivers, ammo pouches, soul bags and bags for one trade have no row in
  `BagData.ITEMS`; they are dimmed and left out of the total.
- **What is listed:** bags with an item level up to 2 over the player's, by
  size, then the easiest. `Trim` leaves out one that gives no reason to pick
  it. With none for this level, the nearest few with a higher item level:
  the game asks no level to wear them. Only with none of those does a quest
  to come show, in amber with the level it needs. A bag dropped all over the
  world shows only when the last auction scan saw one. A bag a vendor sells
  is not listed: the shipped vendor data has gear only.
- **Put It On** puts the bag in the smallest one's place
  (`Wear.Equip(link, invSlot)`) and looks again a second later. Not proven
  in the real game: whether a bag that still holds things comes off this
  way. If it does not, chat says so and nothing is lost.
- **Room:** with a backup set on and the character or Switch Gear's row
  showing, the slots stand 46 apart, not 50, and the character is as much
  shorter (`MyGear:SlotHeight`).
  In the List view the lines close up by at most 2 each when the bags' line
  would cost the backup set its room (`MyGear:StripOver`).

Tested in `tools/test_bags.lua` and `tools/test_make_bags.py`.

## BT Gear Sets (2026-12-30)

`Logic/GearSets.lua` (a new file, full restart). One of the game's own gear
sets for the Main Spec and one for the Off Spec, "BT - Fury", behind "BT Gear
Sets:" on the Gear page (`gearSets`, account wide, off unless ticked; never
rename it).

- The game saves only what is worn (`C_EquipmentSet.SaveEquipmentSet` takes no
  list). The owner's pick: save a spec's set while its best gear is on, never
  swap gear to save one. "Best gear" is the outfit Logic/OffSpec.lua makes
  (`Outfit`, `MainOutfit`; both now also answer whether gear is loading). A
  best piece left in the bank doesn't hold it up unless the other spec's
  piece is in that slot, but most of the best pieces must be on.
- Ours are noted per character in `charDB.gearSetsMade` (`{ [spec] = { id,
  name, sign } }`, never rename). Any other set is the player's and is never
  saved, renamed or deleted, even with our name. One of ours the player
  renames becomes theirs. One they delete is made again only when the gear
  changes.
- Sets the game has not shown yet after a login are waited for (`WAIT`
  seconds), so no second one is made.
- Left out of a save: shirt, tabard and empty slots, so putting a set on takes
  nothing off. The slots the player left out by hand are put back.
- Never in a fight, mid-swap, with a fishing pole, or while gear is loading.
- The game's window allows 10 sets and 16 letters a name (`MOST`, `LETTERS`);
  "BT-Beast Mastery" drops the spaces to fit. Read in the client's interface
  code, build 1.60.1.71619; saving from an addon is not yet seen in game.
- `GearSets:LetsGo(setID, itemID)` is called by Butler (`Logic/Verdicts.lua`)
  and Tradeskills (`Logic/SisterKeeps.lua`): true for a piece one of our sets
  still holds after a better one took its place, so it no longer counts as
  kept. Never for a set whose spec is no longer the Main or Off Spec, or one
  with a best piece in the bank.
  `TellButler` calls `BlackthornesButler.Verdicts:SetsChanged()` when the
  answers change. Keep both names stable; a change goes in all three repos.
- `GearSets:Wearing()` says which spec's whole set is on, from the note and
  the gear worn; `SwitchGear:Where` asks it before it counts pieces.
- Never call `GetItemLocations` (it closed the game on a Mac).
- Tested in `tools/test_gearsets.lua`.
