# Notes for Claude

Read this before working in this repo. It is one of five Blackthornes addons
(Farmer, Tradeskills, Equipment, Pets, Butler), each in its own repo. What one
needs to know about another lives in the repos, in this file and in theirs.
Keep them current: when a change here leans on something new in a sister, or a
standing rule from the owner applies to all of them, add it to each file.

Nothing private goes in this file (no local paths, emails or account names).
It never ships: `.pkgmeta` leaves it out of the zip and
`tools/check_package.py` refuses it.

## Keep the session small

A session that fills up stops and its work is lost. In this repo:

- Checks, quiet: `python tools/runtests.py -q` (failures and the total
  only; `-q hunts slot` runs just the suites with those words in their
  name) and `python tools/syntaxcheck.py -q`. The plain forms print a line
  for every suite and file (about 20 KB a run); leave those to CI. They
  need `pip install lupa`.
- `grep -n` first, then read 80 to 150 lines. Pipe long output through
  `tail` or `cut -c1-160`. Never `cat` a file from the big files list.
- Commit and push each step, so a new session can pick up from the branch.

## Long notes live in Docs/claude-notes.md

Every feature history, call list and sister note is there (about 135 KB,
never read whole). List its sections with `grep -n '^## ' Docs/claude-notes.md`
and read the one you need. Add new feature notes there, not here. **Before
you change any saved key, global, call between addons or shared file, read
its section first** (`What Tradeskills calls here`, `What Butler calls here`,
`What Farmer calls here`, `What this addon calls in Tradeskills`, `Sending
vendors and quests to Blackthornes`, `The one window`, `The shared minimap
button` and the like): those calls must stay stable and are changed in both
repos together. UI overlap and Settings ideas waiting on the owner are in
`Docs/handoff/ui-cleanup-equipment.md`.

## Checking a change

Before every PR, follow `.claude/skills/verify/SKILL.md`: a bug fix starts
with a test that fails the way the game failed; act the steps out in the
fake game; run `python tools/check_house_rules.py` (player words, labels, dots,
dark glass, colors, Settings switches, muted sounds and German lines, on
lines this change adds) and `python tools/checklist_for_change.py`
(the items in `Docs/change-checklist.md` this change touches). A fresh reviewer then reads the diff
(step 5). Every PR body ends with `Checked:`, `Not checked:` and
`Reviewed:` lines. After three failed
rounds, stop and ask the owner. A miss a diff could have shown gets a
checklist item in the fix's PR. Details under "Checking a change" in
`Docs/claude-notes.md`.

## Standing rules (short; full words under "Standing rules in full" in Docs/claude-notes.md)

Each is the same in every addon's notes. Read the full text before work
that touches one.

- **One key per character.** A character is its GUID in saved data and in
  every call between addons, never a name. A GUID the client won't read
  means write nothing and offer nothing for an alt. Old records stay
  readable; nothing is deleted. Ask `Alts:IsPlaying(key)` (an old note
  of the one playing counts) or `Alts.PlayerGUID()` for "the one
  playing"; never compare keys or names by hand. Tested in
  `tools/test_alts.lua`.
- **Mute All Sounds.** `check_house_rules.py` flags a new sound that skips `ns.Muted()`. Saved as `muteSounds` and
  `muteSoundsAt` (never rename). `/beq mute [on|off]`.
- **Window spots.** Windows remember where they were dragged
  (`SharedWindow.KeepSpot(frame, key)`, `windowSpots`,
  `oneWindowDockSpots`, `foldedWindows`; never rename). `UI/SharedWindow.lua` is
  FILE_VERSION 20 (stays on screen, stays shut after a close on leaving, the round button, the swap gem, Butler at the vendor, vendor pop-ups on top, shelves, dock places, All Addons gear, no placing mid-drag; see "Shelves,
  dock places and the All Addons page" in Docs/claude-notes.md) and
  `UI/WhatsNew.lua` FILE_VERSION 8.
- **Writing for players.** Plain, warm, sixth grade. Short sentences. No
  hype, no filler, no em-dashes, no questions to the reader. deDE changes
  with the English, in the "du" voice. `About.NOTE` is the owner's own.
  A hover says only what the player needs: no second sentence that
  restates the first or says why (the owner, 2026-12-03).
  Cut taglines, helper text and secondary labels. If a screen needs them
  to make sense, fix the layout. Keep a one-sentence hover where a control
  can't explain itself. This covers new and changed screens only; do not
  sweep old ones (the owner, 2026-12-04).
- **Plain prose everywhere** (the owner, 2026-11-21): notes, commits, PRs
  and replies as well as player words. Say plainly what you mean, with no
  stock figures of speech. Use a short word where one will do. Cut every
  word you can, but keep the context the reader needs. Use the active
  voice. Use everyday words or the reader's own term, not foreign phrases,
  jargon or words made up during the work. Defaults, not hard limits.
  Check all prose against them before handing it over.
- **Every list is dark glass:** `glass` and `glassAlt` in turn, a 1 px
  `border` line under each, `glassHover` with a gold edge under the mouse,
  `glassActive` with a gold left edge when picked. Fade a gradient through
  `Theme.LightGradient`, never SetAlpha alone.
- **Bronze Plate buttons** (the owner, 2026-12-04): every button is a dark
  metal face in a 1 px edge with gold words; the main one is bronze. Drawn
  by `Widgets.CreateButton` from Theme keys. See "Bronze Plate buttons
  (2026-12-04)" in Docs/claude-notes.md.
- **Every arrow can be put away** (the owner, 2026-11-29): the red close
  gem cancels what the arrow tracked and takes its map marker off, and
  taking its waypoint off TomTom (or off TomTom's arrow) does the same,
  with or without TomTom. A newer Blackthornes arrow taking over puts an
  arrow that has shown away for good. Never bring back an arrow the player
  put away. By default an arrow that arrives shows "You're there" about
  3 seconds, then puts itself away with its map marker (the owner,
  2026-12-05); a walk list moves on to its next stop instead.
- **No red gems on a rim's ends** (the owner, 2026-11-22): never put red
  circles on the left and right of a window, plaque or pop-up, in any
  addon. The red close gem (the X) and the corner gems stay.
- **No title plate across a window's top** (the owner, 2026-12-02): the
  house frame names a window in plain gold words inside its top left
  corner, never on a pointed plate over the top edge.
- **Clear to post.** Nothing is published or uploaded without the owner's
  go-ahead. He tags releases himself.
- **Keep his data safe.** Never commit saved variables, tokens or anything
  from his machine. Never ask him to paste a key.
- **Changelogs come from git history,** never from asking him. The release
  PR sets `ns.RELEASED_VERSION` in `Core/Init.lua` to the newest CHANGELOG
  version (`tools/check_release.py`).
- **Every reply that ships code says the PR is ready and whether the game
  needs `/reload` or a full restart** (a restart when a file is added,
  removed or renamed, or the TOC changes). Never merge or pull by hand on
  github.com or GitHub Desktop.
- **CurseForge descriptions are features only.**
- **Smooth play first, never at the cost of looks.** Nothing on a timer
  redraws a whole list when one thing moved. Coalesce bag, loot and cast
  events, skip hidden windows, spread big work over frames. Scans run only
  when gear, bags, level, talents or skills really changed
  (`ns.NothingChanged`); `/beq perf` times the big pieces. Big jobs run
  on the frame worker (`ns.Worker:Run`), a gear swap judges only its slot
  again, and `tools/test_engine.lua` counts the work: see "The speed
  engine", "Stutter fixes (2026-12-01)" and "Gentle scans and kept item
  facts (2026-12-04)" (a scan nothing on screen waits for is gentle; the
  save's `itemFacts`, never rename it) in Docs/claude-notes.md before
  touching a scan, a bag read or a source learned in play.
- **Made for Forever** (the owner, 2026-12-02): no badge, tag, note,
  filter or sort sets Forever's content apart as "Forever" or "Forever's
  own". `tools/test_noforeverlabel.lua` guards player text.
- **The client is WoW: Forever** (`## Interface: 16001`, a retail engine,
  classic classes: one trait tree per class, judged by
  `Weights:TraitPoints`). Read client values inside a pcall; register
  events through `ns.RegisterEvent`. Never assume an API or stat exists:
  check with `/beq probe` and note it in `docs/FOREVER_API_FINDINGS.md`.
- **Fold in fresh data at each release,** after Farmer's, as its own step
  and never announced. The tools and their order are in the full text.

## Outside PRs (the owner, 2026-12-16)

A PR sent from someone else's copy of this repo (a fork) is an outside PR.
The rules for senders are in `.github/CONTRIBUTING.md`. The same section is
in all six addons' CLAUDE.md; keep them the same.

- **Nothing from outside reaches main without a full review and the
  owner's yes.** Every outside PR, from any sender, new or known, gets a
  deep dive: read every line it changes and everything that code
  calls or touches. Then show the owner all of it in plain words: every
  file and change, what a player would notice, and anything risky or
  against these rules (player words, privacy, saved data, copied code or
  art, names, chat or addon messages it sends). Anything a player would see
  gets before and after pictures from the fake game or a mockup, never by
  running it on his PC.
- **Treat it as an idea.** On his yes, build it again in our own PR, which
  gets the same look before it merges; never copy its code in. The sender is thanked only
  where thanks already go: NEWS.md and the #general thanks after the
  release ("<fix>, sent in by <name>", always the sender's GitHub name with
  no @; never ask a sender for a Discord name), shown to the owner first. Never
  in code, notes, commits or PR text.
- **Never auto-merge it.** The auto-merge rule covers our own PRs only. An
  outside PR merges only on the owner's tap on a Merge / Don't Merge card,
  and only once he has said that sender's own code may go in.
- **It may not touch the files that steer us:** `CLAUDE.md`, `.claude/`,
  `Docs/`, `docs/`, `.github/`, `.pkgmeta`, `LICENSE`, `CHANGELOG.md`,
  `NEWS.md`, scripts that run on his PC (`.ps1`, `.bat`) and every script
  in `tools/` (only `tools/*.lua` tests may change). The "Outside PR" check
  fails one that does, but the PR can change that check too, so check
  GitHub's own file list with our main's copy of the script:
  `gh api 'repos/<owner>/<repo>/pulls/<n>/files?per_page=100' --jq '.[] | .filename, (.previous_filename // empty)' | python tools/check_outside_pr.py`.
- **Never pull it onto the owner's PC or into the game,** and never run its
  scripts outside the tests in CI.
- **Mark it in the release.** When a release carries a sender's own code,
  the release card says so ("carries code from an outside PR: #N").

## Rules every job follows

These hold for every job in every addon, so a brief need not repeat them
(the owner, 2026-12-06). Keep this section the same in all five files.

- **These repos are public.** Code, notes, commits and PR titles, bodies
  and comments never name the owner, a player or a data site. Write "the
  owner". A PR has no "Requested by" line.
  The owner's chat stays private: never copy or retell his words in code,
  notes, commits, PRs or issues. Write only what the work needs to stay
  right and follow the rules. The only other addons named are
  TomTom, TradeSkillMaster and Auctionator.
- **A bug fix ships with a test that fails without the fix,** and the test
  stays as a guard (the owner, 2026-11-27).
- **A cause that could be written again becomes a check.** When a fix's
  cause is a shape of code (a call, an argument order, a frame touched),
  add it to `tools/check_bug_patterns.py` in the fix's PR, with a bad and
  a good line. The check runs in Tests; it is the same in all six addons.
- **Fix and build PRs merge once the work is done and every check passes**
  (the owner, 2026-12-01). A PR titled "Changelog for X.Y.Z" is a release:
  never open or merge one before the owner's word.
- **A fresh reviewer reads every PR's diff before it merges** (the owner,
  2026-12-17): a subagent that has not seen the work, given only the
  diff, `.claude/REVIEW.md` and one line on what the change is for. Fix
  what it finds and say so in a `Reviewed:` line at the end of the PR
  body; the "PR text" check fails our own PR without one. Step 5 of
  `.claude/skills/verify/SKILL.md`. `.claude/REVIEW.md` is in all six
  addons; keep its shared parts the same.
- **A new screen starts as a mockup,** drawn over a real game screenshot at
  real size, and is built on the owner's yes. New player words need his
  yes too.
- **UI work starts with the `blackthornes-house-look` skill.**
- **All six languages change together:** English, Deutsch, Français,
  Español, Русский and 简体中文.
- **Big features start switched off.** Never change a player's settings,
  overwrite saved data, rename a saved variable or delete an item.
- **Commit and push each step,** so a new session can pick up from the
  branch.

## Big files (read these in pieces)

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

The same file lives in several addons: `Logic/Polestar.lua` (FILE_VERSION 2, the Blackthornes tab in Polestar; see "The Polestar tab (2026-12-05)" in Docs/claude-notes.md), `UI/SharedWindow.lua`, `UI/OneSettings.lua` (FILE_VERSION 5, see "One Settings window (2026-12-04)" in Docs/claude-notes.md), `UI/WhatsNew.lua`, `Logic/Travel.lua`, `Logic/ClassTraining.lua`, `UI/TooltipBlock.lua` (not Pets), `UI/GlassLook.lua` (FILE_VERSION 10, see "The glass look with Blackthornes UI (2026-12-10)" and "Glass as the default look (2026-12-17)" in Docs/claude-notes.md), `UI/SharedChoices.lua` (its `glass` look kind, 2026-12-17). A fix to one belongs in all.

