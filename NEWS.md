# News

What each release says in the Discord server's #general channel: a few
short bullets per version, in plain words for players, saying what they'll
notice, then one line thanking, by their Discord name, everyone whose
feedback or report led to the changes (each name once; no line when nobody
asked). Each release PR writes the new version's section here next to its
CHANGELOG.md section, and after the upload `tools/post_general.py` posts it
under a line with the addon's name and version that points players to
#announcements for the full list. No link or addon card goes with it. This
is the only report that names players. A version with no section here posts
nothing in #general.
This file does not ship in the addon, but its newest sections do, without
the thanks line: `python tools/make_whatsnew.py` writes them into
Core/WhatsNewText.lua for the in-game What's New window. Run it after
writing a section; the release check refuses a tag while it is behind.

The window shows new features only. Write a section's features first, then
a "Fixes and changes:" line with the fixes and other changes under it: those
go to Discord but stay out of the window, and a section of only fixes puts
nothing in it. Say what each feature does in a few plain words, the way you'd
tell a friend: no hype, no questions to the reader, no exclamation marks
outside the thanks line, no dashes as punctuation, no "now you can". The
tool prints a note for a shipped line that reads like an advert.

## 2.22.0

- Count My Enchants: Counts the enchant on each piece of your gear when it picks upgrades. A weapon with a strong enchant can beat a plain one with better stats. It is on the Gear page in Settings, and starts off.

## 2.21.0

- BT Gear Sets: Saves your best gear as a gear set on the character sheet when you wear it. Your Main Spec and your Off Spec each get one, named like "BT - Fury". Gear sets you made yourself are left alone. It is on the Gear page in Settings, and starts off.

Fixes and changes:
- The Put On Gear button on My Gear puts on the whole set in one press. A weapon that had to move to your other hand was left behind before.
- The pieces go on together. A piece that fails to go on is tried again.
- The button and the gear slots on My Gear change as soon as your gear does, for pieces you swap by hand too.

## 2.20.1

Fixes and changes:
- The percent for an off hand weapon shows the real gain or loss. It was too small before.
- With Backup Weapon Set on and a one-hander and off hand worn, a two-hander 25% or more behind them is no longer kept for your backup set.

## 2.20.0

- Weapon Tooltips: When your spec can hold two weapons and you have no two-hander on, a one-hander's tooltip names the hand, like "Fury, Main Hand:" and "Fury, Off Hand:". A One-Hand weapon has a line for each hand it fits.

Fixes and changes:
- If you can hold two weapons and your off hand is empty, a two-hander shows as an upgrade only if it beats the best two one-handers you own, bags and bank included.
- With Main Spec on Auto, your spec stays the one your talents last showed. A Fury warrior could be judged as Arms before.

## 2.19.0

- Your Bags: My Gear shows your bags, how many slots each has and an arrow on the smallest. Click them for bigger bags you can put on or go and get, and where each one comes from. Show My Bags, on the Gear page in Settings, turns this off.
- Professions: Crafted gear says which profession makes it and at what skill. Gear that needs a profession to wear says the skill it needs, in amber while yours is too low.
- Banner Stays: Pick how long the upgrade banner stays up: 6 Seconds, 30 Seconds or Until You Act. It is under Upgrade Banner in Settings, and starts at 6 Seconds.

Fixes and changes:
- The upgrade banner stays while your mouse is on one of its buttons.
- An upgrade you loot in a fight gets its Put It On button when the fight ends, if its banner is still up.

## 2.18.2

Fixes and changes:
- Other Players' Gear scrolls to every upgrade it counts.
- Gear that needs a crafting skill you don't have can't be followed from a list.
- Also Good changes at once when you use the Reputation box or a filter, or ignore a piece. The gear rating changes at once when you ignore a piece.
- The Done list shows each finished upgrade once.
- Put Them On finishes your backup weapon set after a fight stops it.
- The reasons shown for a second copy of a ring leave out hit past the cap.
- Weapon trainers' cities and ignored weapon types show in your game's language.
- Find Upgrades goes back to the biggest gain first when the OFF column goes away.
- The character sheet's lists leave out gear you ignored and auctions you can't pay for. The level a piece waits on shows in amber.
- A second copy of a ring you wear gets its arrow at a vendor and in loot.
- The step box goes away with the quest arrow.
- Show on Map keeps the item's icon.
- A weight you are still typing stays with the spec you typed it for.
- The "Upgrade Hunts:" See-Through row is gone from Settings, along with the old panel it was for.
- Class training no longer marks spells as not taught after a visit to a starter trainer.
- Class training reads every spell at a trainer, even with the Available filter off.
- Class training names the nearest level with a new spell.
- Find a Setting leaves out Colors: when your Window Style hides it.
- Floating panels close the gap when the step box moves off their shelf.
- What's New uses the font you picked.

## 2.18.1

**This round of updates is all about making the Blackthornes addons faster and lighter on memory.** Here is what got better, along with a few fixes.

- Memory: With every tab opened, Equipment uses about 20% less memory.
- Window: Equipment's window and the Quest tab open for the first time in about 50% less time.
- Farming: Equipment does about 33% less work while you kill and loot.
- Leveling up: The gear check after a new level takes about 20% less time.
- Less stutter: A short hitch that came back now and then is gone.

Fixes and changes:
- The upgrade banner shows when Upgrades in Chat is off.

## 2.18.0

- Boats and Skycutters: Take Me There knows more rides: Stormwind Harbor to Auberdine, Menethil Harbor to Southshore and Feathermoon Stronghold to the Forgotten Coast for the Alliance, and Steamwheedle Port to Powderfuse Port for both sides. It also knows the skycutters to Zephras Isle, from Dalaran for the Alliance and from Mulgore for the Horde.

Fixes and changes:
- The wait shown for a boat or zeppelin goes by how long the ship's round trip really takes.
- A trip from Orgrimmar to Undercity takes the zeppelin that goes straight there, not the one to Grom'gol.
- Take Me There keeps your trip and its steps while you are out at sea.

## 2.17.0

- The banner for a finished upgrade quest has an off switch. It is Upgrade Quest Done Banner, on the Gear page in Settings, and it is on to start.

## 2.16.1

Fixes and changes:
- Equipment no longer saves or shares a player's name, or where they stood, as the giver of a quest. This could happen with a quest started from an item or shared in a group.

## 2.16.0

- Upgrades for Alts: When gear helps more than one alt, Equipment names the same alt Blackthornes Butler will mail it to.
- Common Gear: Equipment tells Blackthornes Butler which white gear is no use to you, for Butler's new Sell Common Gear Drops switch.

## 2.15.1

Fixes and changes:
- The 4-piece bonus counts for 11 more gear sets, such as Manaflare Regalia and Battlegear of Glory.
- Arcanum of Rapidity reads Haste +1%, as it does in the game.
- Class training matches the spells trainers teach now. Death Mark, Prayer of Mending, Arcane Wrath and the new ranks of Lacerate, Ferocious Bite and Mana Tide Totem are in the list.
- Class training no longer lists spells the game took out, such as Binding Heal, Lava Burst, Blessing of Light and Blessing of Salvation.
- Class training shows the right level for Mutilate, Shred, Primal Bite, Righteous Fury and other spells whose level changed.
- Ranks of Immolation Trap and Touch of Weakness you already know are no longer listed to train.
- A spell you skip stays skipped when the game changes its ranks.

## 2.15.0

- Swap Your Weapons: My Gear tells you when your harder hitter is in your off hand. Swap Them trades the two.
- My Gear: The List view has In Bags, To Get and Enchant columns.
- Dungeons: Drops that are not from bosses sit in one Other Mobs row, and Find looks inside it.
- Upgrade Quest: While it is off, First Up shows the upgrade it would start with.
- Speed: The window opens faster the first time and uses less memory.

Fixes and changes:
- The Off Spec outfit picks the best pair of weapons.
- Weapon damage enchants count at half in the off hand.
- The numbers in Why It's Better add up to the gain shown.
- An Off Spec Upgrade Quest finishes when its item is on.
- Two bosses in Krol'dok Stronghold show their loot.
- Bosses with no known loot share one Loot Not Seen Yet list.
- An ignored piece leaves Also Good at once.
- A soulbound copy no longer hides a copy you can mail to an alt.
- A shield or held item is compared with half of an off-hand weapon's damage.

## 2.14.6

Fixes and changes:
- The marks on the round window buttons (close, fold, swap) are drawn in one matching style, and read better over a bright world.
- Better gear has its own up arrow in My Gear, Gear Road, Find Upgrades and on your bags.
- Drop-down arrows, the search box, right-click menus and done checks have new marks to match.
- In the Blizzard window style, a check box you can't use is greyed out.

## 2.14.5

Fixes and changes:
- The quest panel comes back when the upgrade quest does, after you turned off Panel: Show.
- How You Gear Up shows the right style after you turn off Solo Quests Only.
- With Put On Upgrades on, a fishing pole stays in your hand. A better weapon waits for your click.
- The Dungeons tab remembers Upgrades Only.
- Switches have the same names in Settings, on the welcome card and on the quest tab, in every language.
- What's New: Open in Settings only opens the window. A second click no longer closes it.

## 2.14.4

Fixes and changes:
- Gear already in your bags no longer pops up as a new upgrade after you level up or change spec.
- An upgrade banner no longer shows for gear you already put on.
- The quest tab keeps a quest the giver showed you, even if you read the list for a while.

## 2.14.3

Fixes and changes:
- In the glass look, words have a soft shadow.
- In the glass look, lists are a step darker, and filter and heading rows a step lighter.
- In the glass look, a soft light runs just inside the window's edge.

## 2.14.2

Fixes and changes:
- In the glass look, grey words and red numbers are easier to read.
- In the glass look, grey, blue and purple item names are easier to read. Shaman names take the same lighter blue.
- In the glass look, words on the picked row and on the row under the mouse are easier to read.

## 2.14.1

Fixes and changes:
- Try Glass on the new look card, and the Reload buttons in Settings, reload your game again.
- Upgrades no longer suggests enchants and kits that aren't in the game, such as Glowing Chitin Armor Kit.

## 2.14.0

- Glass is the new default look: smoked glass with a thin gold rim. If you already had a look, a card asks once if you want to try it. You can switch any time with Window Style in Settings.
- In the glass look, money shows as coin pictures.
- The Put It On banner is one slim strip just above your action bars.

Fixes and changes:
- Put It On keeps the game's "this will bind to you" box open when the mouse passes over an NPC.
- No more error when a quest giver shows its list of quests.

## 2.13.3

Fixes and changes:
- The game's quest log no longer stays invisible after you use the Quest Log tab.

## 2.13.2

Fixes and changes:
- The window no longer opens again on Butler after you leave a vendor.

## 2.13.1

Fixes and changes:
- Each addon now has its own section, with its name, on the Key Bindings page.

## 2.13.0

- With Blackthornes UI, buttons, switches and gems take its new look.

Fixes and changes:
- With Polestar picked under Arrow:, Take Me There no longer opens a place already checked off.
- After you change stat weights, the upgrade quest picks again with the new weights.
- The Stat Weights page follows the spec you are using.
- Class training waits for the level the trainer teaches each rank at.
- Find Upgrades keeps asking about items after a quest or gossip window closes.
- Opening and closing the bank fast no longer clears the bank gear Equipment knows about.
- An off-hand weapon is weighed at half damage for your alts too.
- A one-hander for your off hand is weighed at half damage against the off-hand weapon you wear.
- Show the Trainer names the weapon skill in your game's language.

## 2.12.0

- Raid Bosses caps spell hit at 17%. Retribution and tank stat weights are tuned. Weights you set yourself still win.

Fixes and changes:
- At a quest hand-in, every reward you can choose from shows.
- A level-up no longer makes Equipment read every item again.
- Gear scans keep the places they found between scans, and finish sooner.
- Selling many items at a vendor no longer stutters.
- Windows with buttons the game guards in a fight wait for the fight to end before they move below Blackthornes UI's bar.

## 2.11.10

Fixes and changes:
- With Blackthornes UI, windows stay below its bar only while the bar is along the top of the screen.

## 2.11.9

Fixes and changes:
- A quest open to both sides stays open to all your characters, with its gear.
- A tracked upgrade leaves the hunt when you put it on, even with your Off Spec gear on.
- Your Main Spec gear is no longer marked to sell while your Off Spec gear or a fishing pole is on.
- Weapon skill names show in your game's language.
- Spell damage for one school, like Frost, counts on every language's game.
- Set Default puts the "Arrow:" pick back.
- Faded game windows take no clicks.

## 2.11.8

Fixes and changes:
- The pickers on the Stat Weights page wrap to a new line instead of running over the reset button or off the page.

## 2.11.7

Fixes and changes:
- Quest rewards and crafted gear from raids that aren't open yet no longer show as upgrades.
- Set bonuses are counted from the right gear for Main Spec and Off Spec.
- Gear Road's "Best gear before raids" goal no longer lists raid gear.
- A raid that isn't open yet no longer marks upgrades on the Raids list.

## 2.11.6

Fixes and changes:
- Gear from raids that aren't open yet no longer shows as an upgrade or changes your enchant picks.

## 2.11.5

Fixes and changes:
- The mouse wheel no longer scrolls a window that is hidden from view.

## 2.11.4

Fixes and changes:
- A small update. Nothing changes in how you play.

## 2.11.3

Fixes and changes:
- Alliance can see the Mount Hyjal quests again.
- Enchant hovers on Find Upgrades show in your game's language.
- Looking at another player's gear in a dungeon no longer shows a Lua error.
- Trips keep the right spot for where your Hearthstone lands.

## 2.11.2

Fixes and changes:
- The Lesser Deflection bracer enchant counts as +5 Defense.
- With Farmer on, a middle-click on the minimap button brings back Kills & Loot.

## 2.11.1

Fixes and changes:
- With Polestar picked under Arrow:, our route lines stay off the minimap.

## 2.11.0

- A new Hit Cap choice in Settings. Pick Raid Bosses to cap weapon hit at 8%.
- Enhancement shamans with Mental Dexterity get their Intellect counted as attack power.

Fixes and changes:
- Dungeon quests taken by both sides stay open to both sides.
- Dungeon quests no longer go missing for one side on an account with both.
- A two-handed weapon in a backup set no longer gets the sell coin.

## 2.10.3

Fixes and changes:
- Quests no longer wait for a level above their own before they show.
- Quests open to both sides show for both sides.
- Random roll names like "of the Monkey" show only in English. Other languages show the stats and the Random Roll label.

## 2.10.2

Fixes and changes:
- Buttons that start an arrow say Take Me There.
- With My Level Only on, dungeon quests show from the level they open at.

## 2.10.1

Fixes and changes:
- Item loading is fast again. The server is asked for the next batch of items as soon as the last one is in, and items it does not have are not asked about again.
- A spell skipped from Coming Soon has a row to bring it back.
- Bring Back clears a rank that was skipped the old way, in one click.
- The quest arrow puts itself away about 3 seconds after you arrive when TomTom or Polestar shows the way.
- With Polestar picked and then turned off, TomTom gets the place.

## 2.10.0

- A right-click on a spell in the Training tab skips every rank of it, now and later.
- Equipment can hand its arrow to Polestar. To turn it on: 1. Open Equipment. 2. Click Settings. 3. Open All Addons, then Every Arrow. 4. Pick Polestar in Arrow:. The row shows only when Polestar is installed.
- The quest arrow shows "You're there" for about 3 seconds after you arrive, then moves on to the next step or puts itself away.

## 2.9.2

- Dungeon quests match the latest game build.

Fixes and changes:
- The lists in Stat Weights and Characters in Settings scroll all the way down.

## 2.9.1

Fixes and changes:
- An upgrade you can have crafted names only the characters on your realm and side as makers.

## 2.9.0

- Settings for all five addons open in one window. To open it: 1. Open Equipment. 2. Click Settings.
- Buttons are dark metal plates with gold words, and the main button is bronze.
- See-through panels get a thin black outline on their words and lighter grey words while the mouse is off them.
- Find Upgrades, Upgrade Quest, Dungeons, Training, the small panel, the Level Up card and Gear Road show fewer extra lines.

Fixes and changes:
- Level-ups and hovers over gear cause less stutter.

## 2.8.0

- Tooltip lines name each spec, Main Spec first. With a Restoration Main Spec and a Feral Combat Off Spec they read "Restoration: +97%" and "Feral Combat: +42%".

Fixes and changes:
- Each spec is weighed against its own set of gear, whichever set you have on.
- Gear you wore before a level-up still counts as worn.
- A better Off Spec piece waiting in your bags no longer makes every Main Spec piece for that slot show better stats.
- Gear you are wearing no longer shows spec lines for the spec it belongs to.
- Who Makes It shows every step of a long trip.

## 2.7.0

- Gear an alt makes shows a Who Makes It list on the Find Upgrades sheet, with each step from the Tradeskills queue to your bags. Queue It says Queued once Tradeskills holds the craft. It needs the new Tradeskills.

## 2.6.3

Fixes and changes:
- A Druid with Main Spec on Auto sees both spec lines after talents move into the Off Spec's tree.

## 2.6.2

Fixes and changes:
- Pieces of your Off Spec outfit no longer show as Look at It in Butler.

## 2.6.1

Fixes and changes:
- Windows no longer have the pointed name plate on top. The name sits in the top left corner.

## 2.6.0

- The Dungeons tab has a Dungeons or Raids pick. Raids have their own list and their own tab in Upgrade Quest.
- You only see quests your side can do.
- To pick: 1. Open Equipment. 2. Click Dungeons. 3. Click Dungeons or Raids at the left of the bar.

Fixes and changes:
- Gear sources and Upgrade Quest steps all show the same way.

## 2.5.0

- The arrow keeps the way you are on unless a new one is clearly quicker, takes the Deeprun Tram, starts with a Mage or Druid teleport you know, and goes around zones far above your level and the other side's towns.
- Boat and zeppelin steps tell you when the next one leaves, after your first ride. Walks over a zone line follow the roads and tunnels you have walked.
- When you die, the arrow points to your body, and gold dots on the minimap show the walk ahead.
- To change any of these: 1. Open Equipment. 2. Click Settings. 3. Open the Upgrade Quest page. 4. Find Use Teleports:, Walk Around Danger:, Trail on Minimap: and Lead Me to My Body: next to Guide Me:.

Fixes and changes:
- The one window stays on screen when a page makes it taller, and after a change of screen size or UI scale.
- Less stutter when bags or worn gear change and when an auction scan finishes.

## 2.4.4

Fixes and changes:
- With an Off Spec picked, a new piece that helps only your Main Spec shows its bag arrow and goes on with Put On Upgrades.
- An off-hand weapon beside a two-hander in your bags counts at half its damage.
- A two-hander no longer shows as a big Main Spec upgrade while your Off Spec's two-hander is on.

## 2.4.3

Fixes and changes:
- Opening the character sheet no longer lags.

## 2.4.2

Fixes and changes:
- Closing the quest arrow with the red X also takes off the big map marker.
- Taking Equipment's waypoint off TomTom, or clearing it from TomTom's arrow, puts the arrow away for good.
- A newer Blackthornes arrow puts this one away for good once it has shown.

## 2.4.1

- Nothing new to try in this one.

## 2.4.0

- Better or Worse and the lines under it now sit at the bottom of an item's tooltip.
- The boss drop line is gone from tooltips. The Equipment window still shows drops.
- Settings use switches in place of check boxes, and short lists show each choice side by side. Click anywhere on a row to flip its switch.

Fixes and changes:
- A one-hand weapon in your bags now gets an arrow when you hold an item in your off hand, if your class can dual wield.

## 2.3.1

Fixes and changes:
- The Upgrade Quest no longer ticks the skill, travel and recipe steps just because you have the materials.

## 2.3.0

- Colors has a third pick, Blue, the cool blue look from before. To turn it on: 1. Open the addon. 2. Click Settings. 3. Open the All Addons page. 4. Click Colors until it reads Blue. 5. Type /reload.

## 2.2.2

Fixes and changes:
- The Off Spec counts the gear you keep in the bank.
- Switch Gear puts your shield back on after a two-hander from the Off Spec.
- Put On Upgrades waits for your click while your Off Spec gear is on, and no longer puts a Main Spec upgrade over an Off Spec piece.
- The Off Spec counts an off-hand weapon at its real damage.
- The quest Take button picks an upgrade that waits on a level, or one for your Off Spec, over the piece that sells for most.
- Pointing at a slot on your character sheet no longer makes the tooltip lines refresh without end or lag the game.
- The upgrade list on a slot tooltip shows at once. Tooltip Line: Off on the Tooltips page takes it off.
- A fold gem on a window set to a round button no longer reads "Expand this window" at the wrong time.
- The vendor window sits under the stack split pop-up and other buy pop-ups.

## 2.2.1

Fixes and changes:
- With your Off Spec gear on, My Gear and Ready Now follow the Off Spec.
- Ready Now no longer tells you to swap a ring that both specs share.
- Upgrades Only no longer sits on top of Find on the Dungeons tab.

## 2.2.0

- My Gear shows your backup weapon set in a strip under the figure or the list. It is off unless ticked.
- Backup set pieces wear blue crossed swords in your bags.
- Butler keeps backup pieces and does not suggest selling them.

## 2.1.2

Fixes and changes:
- 153 more Forever quests that give gear show as upgrades.
- Upgrade Quest names the quests you need first for 27 more quests.

## 2.1.1

- Off hand damage counts at half when a pair of one-handers is weighed against a two-hander.
- Hunters and warriors always keep their best pair of one-handers for the backup set.

## 2.1.0

- Backup Weapon Set shows the best one-hander and off hand beside a worn two-hander.
- Show My Character puts your character in My Gear and lets you try an upgrade on.
- A new Gear Road view shows the best gear each level opens from now to 60.
- A Level Up card shows what to wear and train after each level.
- One button switches to your Off Spec's gear and back.
- Find Upgrades shows auction house gear and says why a piece is better.

Fixes and changes:
- The Off Spec's set in your bags no longer shows blue arrows.
- The Main Spec is judged against its own gear while the Off Spec's gear is on.
- A new main hand or off hand is weighed with the best partner you own.
- The rating ring is big again with Show My Character on.
- The minimap button stays where a button drawer puts it.
- Shift tooltip lines sit at the bottom of the tooltip.

## 2.0.3

Fixes and changes:
- Various bug fixes for Equipment.

## 2.0.2

Fixes and changes:
- Various bug fixes for Equipment.

## 2.0.1

Fixes and changes:
- Upgrade Quest names the quests you need first, like Stonetalon Standstill before the Befouled Water Globe.
- Gear you already own in your bags or bank no longer shows as an upgrade.

## 2.0.0

- You can pick an Off Spec as well as your Main Spec. The lists show upgrades for both.
- Find Upgrades has a column for each spec, and you can show both or just one.
- My Gear marks a slot blue when only your Off Spec has something to get.
- Tooltips and arrows show your Off Spec gains in blue.

## 1.23.2

Fixes and changes:
- The guide arrow is now a slim bar that takes less room.

## 1.23.1

Fixes and changes:
- Various bug fixes.

## 1.23.0

- The Upgrade Quest for Warsong Boots lists the Deadly Blunderbuss that Pixel asks for.

## 1.22.0

- Your Way There is now a small see-through box with only your current step and a dial that points the way. It hangs under the small panel.

## 1.21.1

Fixes and changes:
- Items you can make with a favor recipe no longer show as dungeon boss drops.

## 1.21.0

- My Gear follows the filters on Find Upgrades.

Fixes and changes:
- The upgrade count no longer starts short and grows after item details load.

## 1.20.0

- The All Addons page in Settings has a Set Default button. Click Confirm and this addon's settings go back to how they started.

Fixes and changes:
- Hunters are no longer offered thrown weapons.

## 1.19.0

- The small Upgrade Quest panel has a Search Again magnifying glass.
- The panel's Options menu is shorter: Current Zone Only, Update on Zone Change, Solo Quests Only and Open Equipment.
- Worn gear names show in their rarity color on My Gear.

Fixes and changes:
- Upgrade Quest shows another source's upgrade when the one you picked has none.

## 1.18.0

- A new Biggest Upgrade First box on the Upgrade Quest page of Settings makes each tab pick the biggest gain first. It starts off.

Fixes and changes:
- The New Upgrade pop-up no longer covers the small Upgrade Quest panel.
- Solo Quests Only no longer suggests dungeon quests.

## 1.17.0

- I was not happy with the overall quality of Equipment and did a full rework of the Addon. Feedback is appreciated.
- Equipment opens in one new window. My Gear shows your character with a green mark on every slot that has an upgrade. Find Upgrades lists every upgrade in one place. Upgrade Quest, Dungeons and Training have their own tabs.
- Your character sheet shows green arrows on slots with an upgrade. Alt-click a slot to see it in My Gear.
- Arrows on bags, bank, vendor and loot say how much better the item is, like +14%.
- Four dungeons were missing and are in now: Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold and The Shaper's Terrace.
- This Zone Only keeps dungeon and raid drops in the list when you are not in that zone.

## 1.16.2

Fixes and changes:
- Old copies of the character you play no longer get upgrade tips.
- Beta characters stay out when the realm name is blank.
- The character list in Settings shows the realm for names from another realm.

## 1.16.1

Fixes and changes:
- A second copy of a one-hander you hold gets its off hand arrow in your bags.

## 1.16.0

- Settings has a Forget button for characters you deleted.

## 1.15.0

- Windows fold into a round button with the Equipment badge.

Fixes and changes:
- Folding the One Window no longer shuts it for good.
- The Upgrade quest starts the Gnomish Zapper chain at Land Ho!.

## 1.14.0

- Panels and rows have a warm brown-black look.
- Item rows link in chat and try on gear.
- Equipment has its own key in Key Bindings.
Fixes and changes:
- Rogues can use one-handed axes.

## 1.13.5

Fixes and changes:
- The gear finder and upgrade quest stall less while they look for upgrades.

## 1.13.4

Fixes and changes:
- Hunters get the attack power from Careful Aim counted when Intellect is weighed.

## 1.13.3

Fixes and changes:
- Each character keeps its own saved realm.

## 1.13.2

Fixes and changes:
- Horde characters are no longer offered Alliance quests that don't name their side.
- A quest with no giver named no longer shows a blank line.

## 1.13.1

Fixes and changes:
- The trip line and stop dots now draw on the world map.
- Upgrades for an alt wait until the alt's gear has loaded.
- Show the way to a class trainer no longer gives an error.
- The upgrade quest percent follows the gear you wear now.

## 1.13.0

- Every window has a gold gem on its title bar. Click it to switch between the one window and separate windows.
- The Weights window lists Spirit and Health every 5 sec for every class. Both start at 0.

## 1.12.3

Fixes and changes:
- Swapping a fishing pole and a weapon no longer freezes the game.

## 1.12.2

Fixes and changes:
- Upgrade picks no longer show the other side's quest rewards.

## 1.12.1

Fixes and changes:
- Hovering gear no longer makes the game stutter.

## 1.12.0

- A one-handed weapon that beats your main hand now shows under Main hand too.
- Spell power scores fairer for casters.
- The Drowned City is in Dungeon Loot.
- Settings pages sit in the same order in every Blackthornes addon.
- Various bug fixes for Equipment.

## 1.11.1

Fixes and changes:
- The window stays where you drag it.

## 1.11.0

- Settings has one grid for what shows on screen, and an All Addons page.
- You can scroll the Upgrade Tracker past eight hunts.
- The window can dock in more places and you can resize it by hand.
Fixes and changes:
- Game pop-ups no longer hide behind our windows.
- Slot upgrade buttons no longer run over the gain.

## 1.10.3

Fixes and changes:
- Tool gear your class can never wear no longer counts as a tool in tooltips.

## 1.10.2

Fixes and changes:
- Upgrade arrows no longer show by mistake while your worn gear is still loading.

## 1.10.1

Fixes and changes:
- Words on the upgrade quest panel wrap now, so nothing gets cut off.
- Show the way skips class trainers who stop teaching too early.

## 1.10.0

- The upgrade quest panel tells you how your gear is doing and why it picked each upgrade.
- You can choose how you like to gear up, like quick and close, or vendors first.
- A gold card pops up when you finish an upgrade.
- Clicking the upgrade's marker on the map aims your arrow at it.
- The quest log shows how much a quest reward would help you.
Fixes and changes:
- The Upgrades window stops refreshing on its own.
- The controller bag button setting is gone.

## 1.9.2

Fixes and changes:
- Various bug fixes for Equipment.

## 1.9.1

Fixes and changes:
- The Upgrades window no longer keeps asking the server, so it stops stuttering.

## 1.9.0

- Windows now remember where you drag them, so they come back in the same spot.
- A new button on the General page puts every window back where it started.

## 1.8.0

- There is a new box that mutes every sound from all the Blackthornes addons at once. It starts off, so nothing changes until you tick it.
- Gear with both damage and healing now counts for both, so healers and casters get better upgrade picks.

## 1.7.2

Fixes and changes:

- Butler can now tell which gear your class can never wear.

## 1.7.1

Fixes and changes:

- Holding Shift over a tooltip no longer causes an error.

## 1.7.0

- Set bonuses now count. If a piece is part of a set you're wearing, Equipment thinks about the bonus before it tells you to swap it out.

## 1.6.4

Fixes and changes:

- The game no longer hitches every few seconds while Equipment looks for upgrades.

## 1.6.3

Fixes and changes:

- Equipment now uses much less CPU and memory. It only looks for upgrades when something changes.

## 1.6.2

Fixes and changes:

- Queue It now works for a pattern you learn after your first click.

## 1.6.1

Fixes and changes:

- Soulbound gear on a skipped character now shows the sell coin. It can't be mailed, so it no longer just sits in your bags.
- If you share your data, it now goes to one more of our characters. It is still off until you turn it on.

## 1.6.0

- Druids have a new Bear Tank spec, so tanks and cats get the right gear.
- Haste and expertise on gear now count when Equipment looks for upgrades.
- Destruction, Retribution and Shadow get new stat weights, and the spell hit cap is fixed.

## 1.5.2

Fixes and changes:

- Soulbound gear is no longer shown as an upgrade for your other characters.

## 1.5.1

Fixes and changes:

- Characters on your second account now count as this realm.

## 1.5.0

- You can drag the upgrade popup where you want it. Right-click puts it back.

## 1.4.5

Fixes and changes:

- One Window keeps its size when it docks while folded.

## 1.4.4

Fixes and changes:

- Various bug fixes for Equipment.

## 1.4.3

Fixes and changes:

- Various bug fixes for Equipment.

## 1.4.2

Fixes and changes:

- Various bug fixes for Equipment.

## 1.4.1

Fixes and changes:

- Settings in the one window now fit all their text.
- Various bug fixes for Equipment.

## 1.4.0

- The one window now stays next to the auction house.
- Item icons get a soft ring for their quality.

Fixes and changes:

- Various bug fixes for Equipment.

## 1.3.0

- All your Blackthornes addons share one window. A strip down the left has a button for each addon you have, and the tabs of the one you pick sit beside it. At the auction house, mailbox, vendor and trainer it sits next to the game's window, and it goes back when you close that one. Turn it off with One Window on the General page.

Fixes and changes:

- Various bug fixes for Equipment.

## 1.2.0

- Gear in the finder takes one line, so you see more at once. Judge Gear As is at the top.
- Upgrade Hunts has Hunts and Done tabs.
- The Upgrade quest panel keeps its options behind one Options button.
- You can make Upgrade Hunts and the Upgrade quest see-through on the General page. It starts Off.
- Show the Way now does the job Follow did.

Fixes and changes:

- Various bug fixes for Equipment.

## 1.1.0

- One minimap button now covers every Blackthornes addon you have. Click it to pick one. Turn it off with Combine Addon Buttons on the General page.
- Show on Map puts a bigger gold marker with the upgrade's name on the spot.
- Quest and zone names show in your game's language.

Fixes and changes:

- Several bug fixes for text that wrapped over the line under it.

## 1.0.1

- The Take reward button has the gold plaque look.

Fixes and changes:

- Various UI improvements.

## 1.0.0

- Arrow Size picks 50%, 75% or 100% for the guide arrow.
- A small gem beside the close button folds a window down to its title.
- Mail and plate show as upgrades for later only from level 38.

Fixes and changes:

- Word choices in Settings are now drop-downs.

## 0.35.0

- Dungeon Quests lists quests known to the addon done inside dungeons or raids, and which ones you've done.
- Dungeon Loot shows what each dungeon's bosses drop, with the upgrades for you marked.
- The gear window has tabs now: Upgrades, Enchants, Dungeon Quests, Dungeon Loot and Settings.
- An item's tooltip can say which boss drops it. You pick under Boss Drops on the Gear page of Settings.
- Every window has a size grip, and the General page has an Effects choice.

Fixes and changes:

- Gear made for other classes isn't called an upgrade anymore.
- The headings in Where to Get Upgrades sort the list.
- Right-click a spell in the Training drawer to skip it.
- Several bug fixes for stat weights and Settings.

## 0.34.0

- Where to Get Upgrades now lists your slots down the left. Pick a slot to see every upgrade for it, and tick which sources to show. "Only what I can get now" hides what you can't get yet.
- Untrained Weapons on the Gear page of Settings is now Show or Hide, set for each character.

Fixes and changes:

- Several bug fixes for the upgrade quest and class training.

## 0.33.0

- Each tooltip line Equipment adds can be Off, Shift or Always. You pick in Settings.

Fixes and changes:

- The Training drawer lists only characters on your realm and side.

## 0.32.0

- Equipment speaks Simplified Chinese, French, Spanish and Russian now if your game is in one of those.
- Best Armor Only is under Put On Upgrades on the Gear page of Settings. It stops Equipment from offering lighter armor in a slot once you wear the heavier kind there. It's off until you turn it on.

## 0.31.2

Fixes and changes:

- Item names use their rarity color.
- Various fixes to Equipment.

## 0.31.1

Fixes and changes:

- Various fixes to Equipment.

## 0.31.0

- Gear with hit or crit ratings now counts for the percent it really gives, so it doesn't look better than it is.
- Casters count hit and crit on their gear.
- Hit you don't need past the cap isn't counted.
- Racial stat bonuses count when Equipment compares gear.
- Gear from recipes you've learned shows under Crafted in the upgrade finder, even the new ones Forever added.

Fixes and changes:

- Various fixes to Equipment.

## 0.30.0

- The upgrade finder has an Enchants view. It shows the best enchant for each piece you wear.
- Worn gear's tooltip shows its best enchant.

Fixes and changes:

- Various fixes to Equipment.

Thanks MagnusBabbage for the ideas and feedback!

## 0.29.0

- Equipment can put an upgrade on for you as soon as it lands in your bags. It's off until you turn it on in Settings.

## 0.28.0

- You can mark a character, such as a crafting alt, to skip upgrades, so it never gets gear offered or arrows.
- Upgrade quests and vendor gear are learned as you play, which helps most in zones the data doesn't cover.

Fixes and changes:

- Skyborne characters only see their own side's quests and gear.
- Several bug fixes for the training drawer and the gear window.

## 0.27.1

Fixes and changes:

- A few more starting-area quests and their gear rewards show up in upgrade searches.

## 0.27.0

- This is the largest AddOn update so far across the whole suite of Blackthornes addons.
- Equipment can show which class spells you can train, what they cost, and what your other characters can train too.
- The upgrade quest is easy to close and bring back, and it can show just the step you're on.
- The step you're on shows your quest's goals and counts, like the game's tracker.
- The arrow is a compass that lies on the ground now, and it stays out of the way of the XP bar.
- Your alts only get armor of the kind they actually wear.

## 0.26.1

Fixes and changes:

- Weapons you haven't trained are never picked as the one to wear.
- The trainer arrow stays on until you get there.
- The upgrade quest's map pin goes right to the vendor.

## 0.26.0

- The upgrade finder uses Forever's own levels and prices for gear Forever changed.

Fixes and changes:

- More lists use the dark list look.

## 0.25.0

- Equipment is in Deutsch on a German client.

## 0.24.0

- One line at login names the Blackthornes addons you don't have yet. It says it once.

Fixes and changes:

- Fixes for German game clients.

## 0.23.0

- Weapons you can't use yet now offer to show you the trainer, or let you ignore that weapon type.
- Learn the skill and the weapon pops up ready to wear.

## 0.22.1

- Less stutter when you gain a skill point while crafting or gathering.
- Fixed the alt upgrade line sometimes naming the character you're playing.

## 0.22.0

- New upgrade? Hit Put it on and you're wearing it.
- Quest rewards get a Take button that grabs the best one for you.
- Upgrades sitting in your bank or on an alt show up now.
- Fixed alts losing their saved gear after a reload.

## 0.21.2

- The upgrade quest and the upgrade finder are a lot lighter while you play.
- The quest arrow is calmer and doesn't get lost after a loading screen.
- A bunch of small fixes to the finder and the quest panel.

## 0.21.1

- When an alt can craft an upgrade, it now shows their full name.

## 0.21.0

- The upgrade quest shows a yellow ? when a quest is ready to turn in, just like the game does.

## 0.20.1

- Your mining pick, skinning knife and other profession tools don't get the sell coin anymore.

## 0.20.0

- Gear in your bags that's worth selling now gets a gold coin. You can turn it off in Settings.
- Dragging the quest arrow won't count as a click anymore.
- An empty upgrade tab now looks again when you reach a new zone.

## 0.19.0

- Quest rewards you get without picking are now checked for upgrades too.
- When no reward is an upgrade, a gold coin shows the one that sells for the most.

## 0.18.1

- Fixed an error that could pop up when the game's quest tracker or bag button was hidden.
- The quest arrow now moves on to the hand-in by itself when you finish a step.

## 0.18.0

- The upgrade quest window has a new Quest log tab with all your quests in one place.
- Weapons you haven't trained yet now say "Train" in red, so you know before you chase them.
- You can pick a new window look that matches the game's own windows. The gold look is still the default.
- Lists are calmer now, and the arrow comes back if TomTom drops your waypoint.

## 0.17.0

Hey everyone! A small Equipment update just went up.

Crafted upgrades have a Queue it button now. If you use Tradeskills too, one click puts the craft in your queue, or puts what you need on your shopping list.

Restart the game fully after you update. Have fun!

## 0.16.0

Hey everyone! A new Equipment update just went up.

When two upgrades are just as good, the closer one comes first now, and the zone you're in shows up in green. Clicking an upgrade tells you it becomes your quest. And you can see which version you have at the bottom of the gear window.

Hovering over gear doesn't lag anymore.

The sort button on your combined bags is back. Forever's new controller button was sitting on top of it. Settings got a makeover too, with pages, a search box and bigger text if you want it. And everything runs lighter.

Restart the game fully after you update. Have fun!

## 0.15.0

Hey everyone! Equipment just got an update.

You can tell Equipment which weapon types you like best. If you love daggers, bump them up and they'll count for more.

Where to get upgrades has a "This zone only" box now, so you only see gear from where you are.

The upgrade quest stays in your zone when you ask it to, instead of sending you somewhere else.

If you use TomTom, the quest arrow hands its spot to TomTom so you only see one arrow.

Quest reward choices shouldn't show up blank anymore when you turn in a quest.

Restart the game fully after you update. Good luck with the upgrades!
