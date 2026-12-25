# Change checklist

Things we got wrong before, each with what sets it off. Before a PR, run
`python tools/checklist_for_change.py` and it prints only the items this
change touches (usually a handful). Make sure of each one, or say in the PR
why it does not apply.

When something slips through anyway (a fix that passed the tests but not the
game, a reviewer's catch), add an item here in the same PR as the fix, if the
miss can be spotted from a diff. Take an item out when the code it guards is
gone. Keep each item short: the full story lives in Docs/claude-notes.md.

Fields: `Files` is matched against each changed path, `Lines` against each
added or removed line (both are regular expressions; either one matching is
enough). `Check` is what to make sure of. `Why` is the miss behind it.

## A file shared by all five addons
Files: ^(UI/(SharedWindow|WhatsNew|SharedMinimap|About|HouseKit|TooltipShift|FoldWindow|BlizzardLook|SharedChoices|TravelMap|GlassLook|OneSettings|TravelCard|TooltipBlock)|Logic/(Travel|ClassTraining|Polestar)|Core/SisterNote)\.lua$
Check: Make the same change in each sister addon that has this file, and bump
  FILE_VERSION when the file has one. The number lives in the file only.
Why: Fixes landed in one addon only, and the newest copy loaded first won.

## Dragging or placing a window
Lines: StartMoving|StopMovingOrSizing|ClearAllPoints|KeepSpot|SetUserPlaced|OnDragStart|OnDragStop
Check: Nothing places the window while it is dragged, a spot is saved only
  on the drop, and it stays on screen. The fake game cannot show a drag, so
  the PR says "Not checked: dragging in game".
Why: The one window snapped back under the cursor mid-drag (2026-11-16),
  with every test green.

## The one window's size or place
Files: ^tools/test_windowonscreen\.lua$
Lines: SharedWindow\.(Fit|Room|Reach|KeepOnScreen|Settle)|one:SetHeight|one:SetWidth|OnSizeChanged
Check: All of the one window stays on screen: its height is capped to
  `SharedWindow.Room` and `KeepOnScreen` moves it up when its bottom would
  leave the screen. Keep the `OnSizeChanged` hook and the move in `Fit`;
  `tools/test_windowonscreen.lua` must pass.
Why: The window hung off the bottom four times (last 2026-12-01). Each
  fix capped only the height, so a low saved top, or an addon that grew it
  without asking, ran it off the screen again.

## A saved key
Lines: muteSounds|muteSoundsAt|windowSpots|oneWindowDockSpots|formerCharacters|retiredInto|SavedVariables
Check: Never rename or drop a saved key. Old saves must still load: read the
  old shape, write the new one, delete nothing.
Why: Renamed keys lost players' data; old records are kept on purpose.

## Who is playing
Lines: UnitName\(\s*"player"|GetUnitName|GetRealmName|UnitGUID
Check: A character is its GUID, never a name. A GUID that will not read
  means write nothing and offer nothing for an alt. Use the one test for
  "same character" in this addon, and refuse an errand aimed at the one
  playing.
Why: Errands were sent to the character playing, and a reload wiped alts'
  saved gear (2026-10-11).

## A sound
Lines: PlaySound
Check: Every PlaySound and PlaySoundFile asks ns.Muted() first, fallbacks too.
Why: Mute All Sounds must quiet every sound in all five addons.

## Reading the client
Lines: \bC_[A-Za-z]+\.[A-Za-z]+\(|\bGet[A-Z][A-Za-z]+Info\(
Check: Client values are read inside a pcall. Inside an instance some come
  back as secret values that raise when touched. Never assume an API exists
  on Forever: note what the probe shows in docs/FOREVER_API_FINDINGS.md.
Why: Forever is a retail engine with classic rules; several calls are
  missing or locked in dungeons.

## Events, timers and redraws
Lines: RegisterEvent|OnUpdate|C_Timer\.(After|NewTicker|NewTimer)
Check: Register through ns.RegisterEvent. Coalesce bag, loot, cast and skill
  bursts. Nothing on a timer rebuilds a whole list when one thing moved, and
  hidden windows skip the work.
Why: Hitches while crafting and a once-a-second minimap redraw (2026-10-09).

## Walking a table that may change
Lines: \bpairs\(
Check: If anything inside the loop can add to or clear the table being
  walked, walk a copy instead.
Why: "invalid key to next" when a worker started another worker (2026-11).

## Player words
Lines: L\[\s*"|L\.Format\(
Check: Plain, warm, sixth grade, no em-dashes, hype or questions
  (`python tools/check_house_rules.py`). New words need the owner's yes. deDE and
  the other locales change with the English.
Why: The writing rule holds for every word a player reads.

## A call between the addons
Lines: _G\.Blackthornes|BlackthornesTS_API
Check: Calls between addons stay stable and run inside a pcall. A change to
  one is made in both repos together, after reading its section in
  Docs/claude-notes.md.
Why: A sister addon reading an old name breaks silently.

## The TOC, or a file added, removed or renamed
Files: \.toc$
Check: The reply says the game needs a full restart, not /reload. A new
  file is listed in the TOC in the right load order.
Why: A /reload does not pick up new files.

## A release version
Lines: RELEASED_VERSION|^## \d+\.\d+\.\d+
Check: ns.RELEASED_VERSION in Core/Init.lua matches the newest version in
  CHANGELOG.md (`python tools/check_release.py`).
Why: A checkout must show the real version number.

## Generated data
Files: ^Data/
Check: Data files are written by their tools/ script, never by hand.
Why: Hand edits were lost at the next fold-in.

## Recipes read from the client tables
Files: ^tools/make_(forever_recipes|enchants)\.py$|^Data/(ForeverRecipes|Enchants)\.lua$
Check: Every recipe kept makes and takes only items with an ItemSparse row, read after the server updates are laid in (the private `apply_hotfixes.py`, which looks up recipe items one by one).
Why: The tables hold recipes from other seasons; Glowing Chitin Armor Kit, whose items the game lacks, was offered as an upgrade (2026-12-18).

## Defaults and settings
Lines: [Dd]efaults?\s*=|DEFAULTS
Check: Big new features start off. Never change a setting the player
  already chose.
Why: Standing rule from the owner.

## Scans (Equipment)
Lines: NothingChanged|Scan\(|:Rescan|RefreshAll
Check: Scans run only when gear, bags, level, talents or skills really
  changed (ns.NothingChanged). Time it with /beq perf.
Why: The Upgrades window kept refreshing after a restart.

## Who can wear it (Equipment)
Lines: CanWear|armorType|IsUsable|classes\s*=
Check: Gear another class wears is never an upgrade. Mail or plate only
  after 38. Protection paladins and warriors get no two-handers.
Why: Standing rules from the owner.

## Same character (Equipment)
Lines: PlayerGUID|Alts[.:]
Check: Ask Alts.PlayerGUID() for the one playing, never compare by hand
  (tools/test_alts.lua).
Why: A reload wiped alts' saved gear (2026-10-11).

## Sharing lists (Equipment)
Files: ^Logic/Contribute\.lua$
Check: The recipient lists match Farmer's and Tradeskills'.
Why: The three lists are kept the same.

## Two values from one call
Lines: local \w+, \w+ = [^,]+ and [\w.:]+\(
Check: `local x, y = thing and Call()` keeps only the first value, so `y` is
  always nil. Declare the locals, then `if thing then x, y = Call() end`.
Why: The trip line never drew on the world map: y was nil and the draw
  raised inside its pcall, in all five addons (2026-11-20).

## Something new a verdict reads
Files: ^Logic/(Compare|ItemSets|Weights)\.lua$
Lines: Items:Equipped|CurrentHit|PlayerLevel
Check: A verdict that reads worn gear outside its own slot, or anything
  else that can change in play, must be in what the finder's kept verdicts
  lean on (`Entry`, `Stamp` and `Finder:VerdictKey` in Logic/Finder.lua),
  with a count for it in tools/test_engine.lua.
Why: Verdicts are kept across gear swaps since 2026-11-23; one that reads
  something new and is not dropped when it changes would show a stale
  upgrade.

## Something hung under a panel
Lines: "BOTTOMLEFT", 0, 1\)|CreateSizeGrip|\.Hang\b|Hang = function
Check: A box hung under a window's bottom edge, as wide as it, covers a
  size grip hung under its bottom right corner. Hang the grip beside the
  corner (`CreateSizeGrip(frame, { beside = true })`) or leave room for it.
Why: The step box hid the small panel's size grip (2026-11-25).

## A reason to keep gear
Files: ^UI/BagIcons\.lua$
Lines: Sells|sell =
Check: A reason to keep gear goes in `BagIcons:NoUse` (which `BagIcons:Sells` asks), not only where the
  coin is drawn (`BagIcons:UpdateButton`). Butler asks both through
  `Butler:Advise` and must give the same answer as the bags.
Why: Butler said to sell the Off Spec's pieces while the bags kept them
  (2026-11-26).

## Lines on a game tooltip
Lines: tooltip:Add(Double)?Line|GameTooltip:Add(Double)?Line|GET_ITEM_INFO_RECEIVED
Check: A line added to an item's tooltip goes off with "Tooltip Line:" on
  the Tooltips page, and goes on in the same pass as the game's draw. The
  game draws a hovered item's tooltip five times a second and says
  GET_ITEM_INFO_RECEIVED for that item each time: nothing that event does
  may throw away work the next draw redoes.
Why: Hovering a slot on the character sheet judged its gear on every draw
  and the Tooltips page did not turn the slot's list off (2026-11-28).

## A source learned while the game runs
Files: ^Logic/(QuestLearn|NPCSpots|Finder)\.lua$
Lines: Sources\.[A-Z]+\[|SourcesFor|NoSources
Check: Anything that adds or takes away a place to get gear while the
  game runs (a quest or vendor learned, a quest handed in, a filter that
  hides sources) calls `Finder:SourcesMoved()`. The finder remembers gear
  with nowhere to get it, and the places found for the rest
  (`Finder:KeptPlaces`), until that call. A vendor place field read from
  the save is laid on in `FreshVendor`, not kept.
Why: Scans worked out sources for about 2,400 items with none on every
  scan; the memo that skips them goes stale without the call (2026-12-01).

## A quest listed or counted
Lines: DUNGEON_QUESTS|ForeverQuests|Sources\.QUESTS|QUEST_SIDES|QuestOpenTo|ForMe
Check: Every quest shown or counted asks `Finder.SideOpenTo` (through
  `Finder:QuestOpenTo` or `DungeonQuests.ForMe`), so a character never sees
  a quest only the other side can take. A data row with no side is not a
  quest for both: Data/QuestSides.lua and the quests before it may say one.
Why: Horde characters were shown and counted Alliance quests whose row
  named no side (Victory for the Alliance, one of the two Krol'dok No
  More quests) (2026-12-02).

## An item link kept or matched
Lines: charDB\.[A-Za-z]+\[[a-z]*[Ll]ink|\[link\] = true|wornOnce|swapBack|known\[
Check: A link kept in the save, or matched against one read at another
  time, is keyed by `Items.SteadyKey` (the link without the level and spec
  number), never by the whole link. Test it with links that carry a level
  and a level-up in between.
Why: The game writes the character's level into every item link, so the
  list of pieces worn before missed every piece after a level-up, and the
  Main Spec's set showed as upgrades over the Off Spec's set (2026-12-04).

## A scan or big job started
Lines: Worker:Run|ScanInBackground|ScanSliced|ScanOff|GetItemStats|C_TooltipInfo
Check: Work started by an event, a hover or a timer, with no Equipment
  page open and waiting for it, runs on the worker as a gentle job
  (`Worker:Run(..., true)`, `Finder:ScanInBackground(done, true)`). Nothing
  reads a tooltip or an item's stats from the game for every item on every
  scan: ask `Items:Stats`, `Items:SchoolDamage` and
  `Items:ClassesOnTooltip`, which keep their answers.
Why: A level-up or a hover started a scan that took a quarter of every
  frame for seconds, and each session's first scan read about 1,400
  tooltips (2026-12-04).

## Reaching the one Settings window from an addon
Lines: OneSettings\.Window|OneSettings and ns\.OneSettings
Check: The window belongs to the copy of OneSettings.lua that draws it
  (`OneSettings.Drawer().api`), often another addon's. Ask that copy's
  Window, never this addon's own, and test it with another copy drawing.
Why: A page that grew while it showed did not grow the scroll when Butler
  drew the window, so its last rows could not be reached (Discord,
  2026-12-05). Tests had only one copy loaded.

## A count that runs across draws of the arrow
Lines: arrivedSeen|ARRIVED_GAP|ARRIVED_HOLD
Check: Test it with the pill hidden too (TomTom's arrow or the tab in
  Polestar showing the way), where the driver draws once a second and a
  hair over, not only with the pill up.
Why: The moment at "You're there" started again on every draw, so the
  arrow never put itself away behind TomTom or Polestar (2026-12-06).

## A value learned in play folded into shipped data
Lines: learnedDungeonQuests|learnedQuests|sharedData|def merge|rec\.min|OpensAt|"both"|dungeon_sides|checked_both|side = "
Check: Ask what the learned value means before it replaces one read from
  the client. A learned lowest level is the level of whoever took the
  quest, so it can lower a shipped one and never raise it, and never sits
  above the quest's own level. A learned side is the side of whoever took
  it, never proof the other side can't: a quest checked by hand with no
  side, or seen offered to both, stays open to both. Takers on both sides
  prove both, and the game's own lists (Logic/DungeonQuests.lua) follow the
  same rule as the tools. After a refresh, read the diff of the levels and
  sides, not only the new rows.
Why: A refresh wrote takers' levels over the client's lowest levels on 56
  dungeon quests, and nine never showed with My Level Only (2026-12-07).
  The same day 420 quests in Data/ForeverQuests.lua opened above their own
  level, and both-sides quests (Willix the Importer, Extinguishing the
  Idol) were hidden from the Alliance. On 2026-12-08 the Sparklematic 5200, sent by an
  Alliance player and a Horde one, kept the first sender's side. On
  2026-12-10 a refresh let a Horde save narrow ten Mount Hyjal quests the
  facts' rewards part lists with no side, and the diff's sides went unread.

## A name read off a unit and kept
Lines: UnitName|giver|own_names|keep_npcs
Check: The "npc" unit can be the player (a quest started from an item) or
  another player (a quest shared in a group). Before a name or spot is
  saved, sent or shipped, make sure the game said the unit is no player
  (`QuestLearn.GiverIsNPC`; `keep_npcs` in the tools). When it can't be
  told, keep neither.
Why: Three shipped quests carried a player's name as their giver
  (2026-12-23).

## A list made from fields that may be missing
Lines: ipairs\(\{
Check: `ipairs({ a, b, c })` stops at the first nil, so every field after a
  missing one is skipped. Build the list from the fields that are there, or
  walk the names.
Why: A backup two-hander set has no main hand, so `ipairs({ set.main,
  set.off, set.two })` saw nothing: the two-hander got the sell coin and
  Butler said sell it, and Put Them On showed with it in the bank
  (2026-12-08).

## Something in a window's top right corner
Lines: "TOPRIGHT"|SetRoom\(
Check: In the glass look the gems sit inside the window's top right
  corner, not on its rim. A button or tab there starts
  `Glass.GemRoom(frame)` in from the right edge (in line with the gems at
  `Glass.GEM_Y` for a button), and goes back where it was when the gems
  are put away inside the one window.
Why: The glass gems sat over Butler's Bags button and Equipment's Settings
  tab (2026-12-10).

## A see-through color out over the world
Lines: "header"|hanging
Check: In the glass look `header`, rows and hovers are faint tints made to
  lie on a window. A piece that hangs outside the window (a hanging tab)
  needs a solid key such as `window` under any tint.
Why: The picked hanging tab was painted `header`, and the world showed
  through Butler's Your Bags tab (2026-12-10).

## A wrapper over a game call
Lines: \.SetClampRectInsets = |\.Set[A-Z][A-Za-z]+ = function
Check: Code that wraps a frame's Set call so it changes what the game gets
  also wraps the matching Get, so the Get answers what the Set was given.
  Read, changed and set back, the value must stay the same.
Why: The glass look added the bar's room to every clamp inset set, but
  the game's GetClampRectInsets answered with the bar in it. Butler reads
  the insets and sets them back, so each visit to Butler moved the one
  window's highest spot one bar further down (2026-12-10).

## A place or source shut off
Lines: RAIDS_NOT_OPEN|RAID_QUESTS|RAID_MATERIALS
Check: Gear from a place that is shut reaches the player four ways: its
  drops, the quests that need it, the quests after those, and gear crafted
  from what drops there. Shut all four, and every list that marks or
  counts upgrades on its own (the Raids list).
Why: Raids not open yet lost their drops as upgrades, but their quest
  rewards and crafted gear still showed and held the enchant pick back
  (2026-12-12).

## A kept list of what is worn
Lines: Items\.wornAs|mainStandIns|OffSpec:(Run|Enter)
Check: Anything kept from worn gear between judgments is kept apart for
  the real gear, the Off Spec's outfit and the Main Spec's stand-ins.
Why: Set bonuses kept one worn list, filled by whichever spec was judged
  first, so the other spec's bonuses came from the wrong gear
  (2026-12-12).

## Words that promise what a list holds
Lines: before raids|L\["Best gear
Check: A card or head that says what its list holds ("before raids") is
  backed by the code that fills it, not by a box the player may tick.
Why: Gear Road's goal said "Best gear before raids" and listed raid drops
  (2026-12-12).

## Something of Blackthornes UI's read as a frame shows
Lines: rawget\(_G, Glass\.BAR\)|BlackthornesUIBar
Check: Blackthornes UI loads after the five, so its bar is not built when
  a panel open at login is. What is read from the bar is read again once
  the world comes in, and when the bar shows, hides, changes size or is
  moved (Unlock Bar: a drag ends in SetPoint and fires no OnSizeChanged).
  Only a bar along the screen's top keeps windows below it.
Why: Panels open at login were built before the bar, so nothing held them
  below it until they were closed and opened again (2026-12-12).

## What is really on
Lines: Items:Equipped\(|:WornNow\(
Check: `Items:Equipped` is the gear a spec is judged against (the Main
  Spec's own pieces while the Off Spec's gear is on). Anything about what
  is really on (a hunt done, a piece to sell, a worn list) reads
  `Items:WornNow`. tools/test_wornreads.lua lists every reader; a new one
  goes there with why.
Why: A tracked hunt never finished with the Off Spec's gear on, and the
  Main Spec's set got the sell coin while it sat in the bags (2026-12-14).

## Words read off the client
Lines: :match\(|:find\(|:gmatch\(|SkillShown|WeaponSkills\.Shown|skill\.name|result\.skill|ignoredSkill
Check: A tooltip line or other client text is read in all six languages,
  never with one English sentence. A name the data keeps in English is
  shown through its helper (`WeaponSkills.Shown`, `Compare.SkillShown`),
  or only on English clients. tools/test_anylanguage.lua flags both.
Why: School spell damage counted for nothing on other clients, and weapon
  skill names showed in English inside German lines (2026-12-14), after
  roll names (2026-12-07) and enchant names (2026-12-10).

## A taker's side
Lines: \bside\b.*=|SideRaces|OfferedToBoth|ShippedToBoth
Check: The side of the character who met a quest never narrows one the
  shipped data opens to both ("AH", or no side: checked by hand as both).
  tools/test_sidesstayboth.lua walks every such quest.
Why: The fifth time: a Horde alt seeing Willix the Importer took it from
  the account's Alliance characters (2026-12-14).

## Set Default and the All Addons pages
Files: UI/Settings\.lua|UI/OneSettings\.lua
Check: Set Default puts back every key a control writes, on the All
  Addons pages too, with the rows drawn only when TomTom or Polestar is
  there (tools/test_restoredefaults.lua draws them).
Why: Set Default put the Every Arrow rows back but kept `arrowBy`, so the
  arrow stayed ours (2026-12-14, found in Pets first).

## Item reads that ask the server
Lines: GetItemInfo|GetItemStats|RequestLoadItemDataByID
Check: A read that can ask the server about an item the client lacks goes
  through `Items:Info`, `Items:Stats` or `Finder:Request`, which wait while
  a quest or gossip window is open (`Items.Hold`). A new direct call on
  many items checks `Items.Hold` itself. tools/test_talkhold.lua.
Why: A scan's thousands of asks queued ahead of the rewards the quest
  window was loading, and it showed reward choices missing (2026-12-14). A
  batch held then was taken off the queue and lost, so asks held while
  talking go out on GOSSIP_CLOSED or QUEST_FINISHED (`Finder:OnTalkDone`,
  tools/test_talkresume.lua, 2026-12-15).

## A late read of a window
Lines: BANKFRAME_OPENED|MAIL_SHOW|MERCHANT_SHOW|C_Timer\.After
Check: A read put off until after a window opens checks the window is
  still open before it writes, and never writes empty over saved data on
  a read that did not finish.
Why: The bank opened and shut within half a second wiped the bank gear
  kept on the character's note (2026-12-15, tools/test_offspecbank.lua).

## A number guessed once and used for hours
Files: ^(Logic/Travel\.lua|Data/Travel\.lua|tools/make_travel\.py)$
Check: A guessed length (a ship's loop, a respawn) is never run forward for
  hours, since a small miss grows each time round. Take it from the client's
  tables, or stop using it after a while. A spot that stands for a thing (a
  sign for its ship) is checked against where the thing itself is.
Why: A zeppelin's loop was guessed at 270 seconds for 356, so its wait was
  wrong within the hour and sent a player the long way round (2026-12-23).

## A switch that turns off more than it names
Lines: IsEnabled\(\)|ns\.db\.\w+ == false
Check: The switch guards only its own output. Anything else the same code
  brings (a banner, a sound, a mark) still comes with this switch off.
Why: With Upgrades in Chat off, the bags were never looked at, so the
  Upgrade Banner never showed either (2026-12-25).

## A row's own copy of a pick
Lines: row\.pick = |RowPick|copy\.sources
Check: A list row that holds a pick for later clicks gets it from
  `FinderUI.RowPick`, which copies every field `UpgradeQuest.CanFollow` and
  the hovers read. A field added to a pick goes there too.
Why: Three lists copied a pick by hand without `wear`, so gear that needs a
  crafting skill you lack could be followed (2026-12-24).

## An answer kept under a key
Lines: [kK]ept\.key|[kK]ey = table\.concat|FiltersKey
Check: The key names everything the answer reads: the boxes on and off, the
  ignored gear, the chain steps left. An answer read from a tooltip is kept
  only when every line could be read.
Why: Also Good, the gear rating, the quest chain chip and a school damage
  read all showed an old answer until something else changed (2026-12-24).
