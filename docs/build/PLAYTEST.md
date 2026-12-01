# Playtest: the M3a prototype (2026-12-01)

One Standard hunt, the Warden against Morvath, from the Main Menu to the Run Summary (GDD §20.3 M3a). This page is
for your review.

## Launch it

- **Windows on ARM (this laptop):** `builds/windows_arm64/BossExtermination.exe` (native, 110.2 MB).
- **Windows x86_64 (any other PC):** `builds/windows_x86_64/BossExtermination.exe` (127.0 MB; runs emulated on this
  laptop).
- **From the editor:** open the project in the Steam Godot 4.7.2 and press F5.

Each build is one self-contained exe (the game's data is embedded). It opens maximised; F11 toggles fullscreen. Nothing
is saved but the settings (`%APPDATA%\BossExtermination`).

## The flow

Main Menu → Play → **Boss Selection** (Morvath; the other three bosses and Random are shown locked or draw Morvath) →
**Character Selection** (the Warden; Ranger and Pyromancer shown locked) → the Hunter's Curtain → **the hunt** on one
seeded island → the ending (Victory, YOU DIED, CORRUPTED) → **Run Summary** → Hunt Again, New Hunt or Main Menu.

The hunt: every accepted action is one turn of Morvath's 1,200-turn corruption clock (6 stages of 200). Start at the
Hunter's Camp (Elder Maren's quest, the trader, the fountain, the campfire), grow from level 1 ring by ring toward the
coast, raise Lair Intel (rumors, clue sites, clue quests, Cursed Graveyards) to find the Necropolis lair, and kill
Morvath. From stage 4 the undead rise in waves and hunt you.

## Controls in brief

| | Keys | Mouse |
|---|---|---|
| Move, attack (bump) | arrows, Home/PgUp/End/PgDn, numpad | click a cell or a creature (far: travel there) |
| Run · wait · rest until full | Shift+move · `.` or Space · Shift+R | right-click your cell |
| Talk, trade, drink, inspect a POI | E (or bump it) | click it |
| Abilities and items | hotbar 1-9 | click the slot |
| Bag · Stats · Skills · Quests · World Map | I · C · S · L · M | the sidebar's buttons |
| Look · inspect · danger map | X · V · F | hover for tooltips |
| Pause (Resume, Settings, Abandon, Quit) | Esc | |
| Help (every key, the mouse, the hunt's rules) | F1 | |

All keys are rebindable in Settings → Controls.

## What M3a contains

- **The hunt:** one Standard hunt (Warden vs Morvath); Expert, Random's other draws and the other heroes and bosses are
  M3b.
- **The island:** a seeded open island of three biomes (Heartland Meadow, Whispering Woods, the Necropolis) in rings
  0-3 plus Morvath's exclusive region.
- **Creatures:** 11 kinds with the four dispositions (Passive, Timid, Skittish, Hostile), roaming, leash and evade,
  champions, shrine guardians.
- **Morvath:** his kit and phases, three Cursed Graveyards with guardians, Undead Rising, Lair Intel from every source,
  his entrance, the boss fight and his death sequence.
- **Loot:** 10 item types, 12 affixes, 5 consumables, 3 foods, the Coin Sack and Grave Dust, auto-pickup.
- **POIs:** traders with rumors, fountains, clue sites, the campfire; 6 quests in fixed slots.
- **The Warden:** all 5 abilities (Shield Bash at 1, Bloodthirst 3, Charge 5, Second Wind 8, Cleave 11), auto or manual
  attribute points.
- **Interface:** every screen of a hunt.
- **Feel:** juice tier 1, the cues and music beds.

## What to look at

| Change | Where it shows |
|---|---|
| 1. Boss tracker: only the boss's name and gate chip | the sidebar's top right (Morvath · UNSEEN / ASLEEP / AWAKE); hover it for Lair Intel and the counts; the World Map's HUNT block holds every detail; the quest tracker keeps "Intel n/3" |
| 2. Button presses: a firm ≈ 5 % dip, no loose bounce | any button: the menus, dialogs, the sidebar's commands |
| 3. No scale animation on information panels | boss and character details, windows, tooltips' content, the Run Summary's blocks (they slide and fade; cards, buttons, slots and the result stamp still spring) |
| 4. Settings and Help are static | Main Menu → Settings, F1: only the screen's own arrival moves; tabs switch at once |
| 5. Character Selection is a roster | the scrolling grid of hunters, with the Ranger and the Pyromancer locked |
| 6. The Kelp & Coral theme | everywhere: green deep-water panels, coral highlights (selection, section heads, primary buttons), mint titles in Doto, text in Handjet |

## Balance today (phase E1)

The hunt bot played 50 seeded hunts:

- **Results:** 6 wins (12 %), 44 deaths, no CORRUPTED. The target is at least half won.
- **Winning turn:** about 1,050 of the 1,200 (median), on target.
- **Level by turn:** level 4 at turn 260 and level 8 at turn 560, within one level of the targets (5 and 9). The bot
  meets Morvath at level 14 (target 12-13).
- **Early deaths:** none before turn 100. Before E1 there were 3, and 16 before turn 400.
- **What still kills:** stage 4's undead waves (19 of the deaths) and the lair (11). The bot fights the waves where it
  stands and rarely shops at the deeper traders, so its gear lags.

E1's tuning, in plain words:

- Creatures give 30 % more XP for kills, and the Standard hunt's XP rate went from ×0.8 to ×1.1.
- Creatures stay in their own ring: they give up a chase toward the camp, never roam inward, and the strong kinds (Rat
  Kings, Owlbears, Ogre Brutes, Wraiths) are placed only in the outer part of their ring. A summoner's rats share its
  home.
- Undead Rising is gentler: at most 6 undead hunt at once (was 16), smaller and slower waves, lower levels in stages
  3-6.
- Goblin Purses asks for 2 Coin Sacks instead of 3.

You approved these on 2026-12-01 and they are now in the GDD (§20 decision 10; §3, §6.6, §10.10, §11.3, §12.7,
§13.4); `status/e1_balance.md` keeps each change with its old value.

## Known issues and placeholders

- **Art:** the Whispering Woods ground and rock are the Meadow tiles recoloured (PixelLab had no generations left);
  the Necropolis bog water is the fresh-water tile recoloured; a few props are weak first attempts (the hedge, the
  ash ground). The title is text (Doto) until a logo is supplied. Cursors are DailyDungeon's.
- **Audio:** every new sound and the music beds are untuned first takes, never judged by ear; Morvath's stage layers
  2-6 are not made yet (the stage layer machinery is in).
- **Not built:** the quest's COMPLETE stamp; telegraph pulses and the WARDED ripple (nothing in M3a triggers them);
  the spot ambience deck; achievements (the locked heroes have no unlock yet).
- **Balance:** see above. A player who explores for the R2-R3 traders should do better than the bot, but early fights
  in R1's outer half can still be deadly at level 1-3 (a Rat King's pack).
- **Small on screen:** some particles (4-8-px shards, the victory's motes) at 1080p; the hero's small hops.
- **Fonts:** "≈" is written "~" in the rest texts.
- **Fixed for this review (phase E2):** the builds crashed when you quit; a burst of hits stacked the numbers three
  cells above the hero; several levels at once showed one "Level N!" per level; the death line read in lower case;
  "The Morvath heals".

## Feedback

Play a hunt or two, then note what you would change: anything that confuses, looks wrong, feels slow or unfair, plus
the five review changes and the theme. Screenshots help (Win+Shift+S); the seed is on the Run Summary ("Copy") and in
the Pause menu, and Boss Selection's "Seed" plays the same island again. Send the notes in the chat, in any order; I fold
them into the GDD and the M3b plan.
