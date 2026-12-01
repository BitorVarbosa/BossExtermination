# Boss Extermination — Game Design Document

| | |
|---|---|
| Version | 0.4 · prototype scope |
| Date | 2026-12-01 |
| Status | GDD approved and screen mockups (M2) reviewed on 2026-11-24, with 5 changes recorded below instead of in the mockups; UI theme Kelp & Coral chosen on 2026-11-28 (change 6); the juicy prototype (M3a) starts no earlier than Sunday 2026-11-29; the M3a balance pass (10 rule and number changes, change 7) carried into the GDD on 2026-12-01 |
| Engine | Godot 4.7 · GDScript |

## How to read this

- **This file is the design to review:** At a Glance and chapters 1-20, condensed. [USER] marks your own decisions, built in as given; each chapter ends with a "Proposed by us — please review" line listing what we drafted for you to check, then a "Full detail" link. Other tags: [NEW] new in Boss Extermination, [DD] from DailyDungeon, [DH] from DyingHero; Q numbers are the open questions in §20.
- **[docs/gdd/](gdd/) holds the full spec**, one file per chapter: the authority on exact rules and numbers, with every formula, table, source and decision, the [glossary](gdd/01_overview.md#glossary) and the [rulings R1-R18](gdd/20_scope.md#decisions-made-here).
- **[docs/research/](research/) holds the notes on DailyDungeon and DyingHero** that the design builds on.
- **[mockups/](../mockups/README.md) holds the M2 screen mockups.** They are not updated after the review: where they differ from this document, this document wins.

## Changes from the mockup review (2026-11-24) [USER]

Changes 1-5 come from the mockup review; change 6 is the UI theme chosen afterwards; change 7 is the prototype's balance pass.

1. **Boss tracker (§15):** the sidebar shows only the boss's name and its gate chip below it (e.g. ASLEEP). Bosses may have no counter or as many as about six, so Lair Intel and every boss counter move to the tracker's tooltip and the World Map's HUNT block, which holds all the hunt's details. The quest tracker's Hunt row still shows "Intel n/3".
2. **Button presses (§16):** a short, firm dip of about 5 % that settles in about 0.2 s, instead of DH's deep, loose bounce.
3. **No scale animation on information panels (§16):** boss and character details, descriptions, popups, windows and Run Summary blocks move by offset and fade only. Cards, buttons, slots, icons and the result stamp still spring; tooltips keep their small pop.
4. **Settings and Help are static (§16):** the screen arrives with its transition, but nothing inside springs or bounces; tabs switch instantly.
5. **Character Selection is a roster (§2):** a scrolling grid built for any number of characters, where some can be locked until an achievement unlocks them (open question Q47). v1's three characters are unlocked.
6. **UI theme: Kelp & Coral (§15, §17; chosen 2026-11-28 from 19 theme tests in [mockups/themes/](../mockups/themes/index.html), theme R):**
   - **What it replaces:** DailyDungeon's Torchlit Stone skin and its three fonts.
   - **Look:** green deep-water panels with a light speckled texture, 1-px rounded frames with a faint inner glow and no ornaments, coral-red highlights (selection, section heads, primary buttons) and mint titles.
   - **Fonts:** Doto (heavy dot-matrix) for titles, Handjet for text.
   - **Unchanged:** every meaning color (rarity, disposition, boss colors, danger). The coral never marks a threat, and danger red always comes with a word or shape.
7. **M3a balance pass (2026-12-01; §6, §10, §11, §12, §13; full log in [§20](gdd/20_scope.md#decisions-made-here), decision 10, and [docs/build/status/e1_balance.md](build/status/e1_balance.md)):** the hunt bot's Warden-against-Morvath sweep moved ten rules and numbers so the hunt meets §3's targets, which stay as they are:
   - **Creatures:** a chase also ends when the creature stands in a ring inward of its home's (the ring leash); roam goals stay in the home's ring; a kind spawns only where the cell's depth level reaches its lowest level; summons share their summoner's home.
   - **XP:** creature kills pay ×1.3 (the kill XP factor; chests, quests, regions and clue sites keep the unit K); the hunt XP rate is ×1.1 on Standard (was ×0.8) and ×0.9625 on Expert (was ×0.7, provisional).
   - **Morvath's Undead Rising:** at most 6 hunt at once (was 16); level offsets −1 / 0 / 0 / +1 / +1 / +2; waves every 60 / 50 / 45 / 45 / 40 / 40 turns of 2 / 3 / 3 / 3 / 4 / 5.
   - **Goblin Purses** asks for 2 Coin Sacks (was 3).

## Contents

- [Changes from the mockup review](#changes-from-the-mockup-review-2026-11-24-user)
- [At a Glance](#at-a-glance)
- [1. Overview & Pillars](#1-overview--pillars)
- [2. Game Flow & Screens](#2-game-flow--screens)
- [3. Run Structure](#3-run-structure)
- [4. Turns, Movement & Controls](#4-turns-movement--controls)
- [5. Characters](#5-characters)
- [6. Attributes, Stats & Progression](#6-attributes-stats--progression)
- [7. Combat](#7-combat)
- [8. Abilities System](#8-abilities-system)
- [9. Items, Inventory & Loot](#9-items-inventory--loot)
- [10. The World](#10-the-world)
- [11. Creatures & AI](#11-creatures--ai)
- [12. Bosses](#12-bosses)
- [13. NPCs, Quests, Traders & Fountains](#13-npcs-quests-traders--fountains)
- [14. World Map & Exploration](#14-world-map--exploration)
- [15. UI & UX](#15-ui--ux)
- [16. Game Feel & Juice](#16-game-feel--juice)
- [17. Art & Audio Direction](#17-art--audio-direction)
- [18. Technical Design](#18-technical-design)
- [19. Content Summary & Balancing Targets](#19-content-summary--balancing-targets)
- [20. Scope, Milestones, Risks & Questions](#20-scope-milestones-risks--questions)

---

## At a Glance

*A turn-based, grid-based roguelike boss hunt for PC: choose a world-ending boss and a hero, grow from level 1 to a full build on one seeded open island, and kill the boss before its corruption swallows the world.*

Boss Extermination remakes DyingHero's (DH) hunt on DailyDungeon's (DD) systems (movement, combat, AI, items, stats, tooltips), with DH's hover springs on everything. Windows, mouse and keyboard; Godot 4.7.

### The hunt in one paragraph

You arrive at the Hunter's Camp in the island's center with a starter kit and one ability. Every accepted action costs one turn of the corruption timer; bag management, windows, the map and trading at an open trader's panel are free. Creatures get stronger ring by ring toward the coast; some fight back only if provoked, some flee. You kill, open chests, take WoW-style quests, trade, drink at fountains and learn a new ability every 1-3 levels, meeting the boss at about level 12-13 (Expert 19-20) with your whole kit. Rumors, clue sites, clue quests and the boss's structures raise Lair Intel from 0 to 3: the hidden lair's region, then circles around its structures, then the lair. Each stage the boss escalates: undead waves, hardening scales, dragon raids or spreading tendrils. Kill it to win; die, run out of turns or abandon to lose. A typical win takes 30-45 minutes (Expert 60-90), in one sitting.

### Characters

- **Warden** (Easy, 1 skull): sword and shield, the most HP and Armor; heals on basic hits, survives one killing blow; 5 abilities on Energy.
- **Ranger** (Medium, 2 skulls): the bow is a ranged basic attack; a crit engine that leaps clear with Disengage from L3; weak when cornered; 6 abilities on Energy.
- **Pyromancer** (Hard, 3 skulls): the best area damage on the thinnest life bar; 7 abilities on 28 Mana (3.25 per 10 turns).

### Bosses

- **Morvath, the Lich King** [USER: the Lich King, with undead spreading over the map] (SWARM, Necropolis): no gate; undead waves grow every stage, more per standing Cursed Graveyard, and hunt you from stage 4.
- **Glacius, the Rimeback** [USER: the Armored Lizard, with lots of armor, little life and cold presence] (FORTRESS, Frozen Wastes): invulnerable until 3 Frost Obelisks fall; Armor 10, a Guard rising every stage, a chilling aura, half the others' life.
- **Pyraxis, the Hoard Tyrant** [USER: the Red Dragon as the Hoard Dragon] (GREED, Ember Peaks): ×1.5 chests, ×1.25 gold; opening chests feeds its Greed, and at 8, 16 and 24 it raids you; from stage 5 it scorches fountains.
- **The Gleaming One** [USER: the Eldritch Sun, with tentacles and Illuminated conversion] (SPREAD, Gleaming Rift): appears only when 3 Anchor Eyes fall; its Radiant Tendrils turn creatures into Illuminated hunters and shield it (−4 % damage each, at most 16 %).

### Key numbers

| | Standard Hunt | Expert Hunt |
|---|---|---|
| Corruption timer | 1,200 turns, 6 stages of 200 | 2,400 turns, 6 stages of 400 |
| Winning hunt | turn 900-1,100; 30-45 min [USER] | turn 1,800-2,200; 60-90 min [USER] |
| Island · regions · creatures at start | 96 × 96, rings R0-R3 · 12 · ≈ 130 | 128 × 128, rings R0-R4 · 17 · ≈ 290 |
| Creature levels by ring | R1 1-5 · R2 5-9 · R3 9-13 | R1 1-5 · R2 5-10 · R3 10-15 · R4 15-19 |
| Level cap · boss level · hero at the boss | 15 · 15 · 12-13 | 20 · 20 · 19-20 |
| Boss Max HP: Morvath · Glacius · Pyraxis · Gleaming One | 967 · 484 · 1,286 · 967 | 1,264 · 632 · 1,681 · 1,264 |
| Traders · quest givers · fountains | 4 · 6 · 8 | 6 · 9 · 12 |
| Chests · big chests · guarded shrines · mimics | 24 (Pyraxis 36) · 2 · 6 · 3 | 40 (Pyraxis 60) · 4 · 9 · 5 |
| Clue sites · boss structures | 3 · 3 (Pyraxis: none) | 4 · 4 (Pyraxis: none) |
| Quests (pool of 12) | 6, 2 of them clue quests | 9, 2 clue quests |

**Both modes:** view ≈ 11 × 8 cells at 1080p, sight radius 6, aggro range 7; 30-slot bag, 10 equipment slots, hotbar 9 + Wait. **Content:** 3 characters with 18 abilities, 4 bosses + Random, 20 creature kinds + 5 Illuminated variants, 7 biomes, 21 item types + 6 Legendaries, 36 affixes, 12 consumables, 6 foods.

### Decisions to review

**Your answers [USER]**, built in as given: Main Menu → Boss Selection (with Random) → Character Selection (difficulty shown) → the map's center; 30-45-min hunts and harder 60-90-min Expert hunts with deeper builds; no mid-run save; Warden, Ranger and Pyromancer with 4-8 abilities by level and different starting attributes; XP from kills, chests and side quests; DD attributes, stats, items and 30-slot bag, the same slots for all; auto-assign by default with a manual toggle; no artifacts, skill-granting items, curios, party, pets or hunger; food heals over a few turns; chests, traders with a store panel, 4 dispositions, WoW-style quest NPCs, trees, rocks, fountains, biomes overriding spawns, per-boss map rules; DD-style monster and boss abilities (melee, ranged, debuffs, AoE, summons, teleport); your four bosses: the Lich King (undead spreading over the map), the Armored Lizard (lots of armor, little life, cold presence), the Eldritch Sun (tentacles, Illuminated conversion) and the Red Dragon as the Hoard Dragon (extra chests and gold, Greed raids, fire breath, burning ground); a hidden lair revealed by clues; a WoW-like revealing map with boss highlights; DD's right sidebar; DH's hover springs; fancy menu transitions full of animation on DH's springs; 128 × 128 pixel art, PixelLab for all but the logo.

**Our proposals [PROPOSED]**, built on those answers (Q = open question, see §20; ruling = our call where draft chapters disagreed, listed in the [full §20](gdd/20_scope.md#decisions-made-here) and open to your review like the rest):
1. **Clock and island:** the turn and island numbers above; 1 accepted action = 1 turn; Expert's lair in the new ring R4 (Q2).
2. **Level pace (ruling R1, settles Q1):** every XP gain ×1.1 (Expert ×0.9625), and creature kills ×1.3 [USER, 2026-12-01 balance pass; R1 drafted ×0.8 and ×0.7]: L5 about turn 260, L9 about 560, L12-13 at the boss; only the L15 cap needs thorough play (an Expert hero usually reaches L20 about turn 1,700, before the boss).
3. **Kits:** 5 / 6 / 7 abilities over L1-L12. Ruling R2: the Ranger's Disengage at L3, Keen Eye at L7. The Pyromancer's 28 Mana, not our first estimate of ≈ 23 (Q7).
4. **Item level:** level-only requirements (item level ≤ hero level + 2), so auto-assign never locks gear.
5. **Dispositions:** bumping a non-hostile creature attacks it; a chase ends 14 cells from home, or in a ring inward of the creature's home ring [USER, 2026-12-01 balance pass], and the creature walks back immune (Q17); a provoked herd answers together (Q45).
6. **Lair Intel:** clue sites (3 per island, Expert 4; 1 turn to inspect) beside your quests, rumors and structures; 40-g rumors; Pyraxis's survived raids count; reaching the boss's land or seeing a structure gives Intel 1. Ruling R3: Pyraxis's Intel 2 is one radius-10 circle around its hoard.
7. **Bosses:** our names and gates on your four concepts (Glacius warded by 3 Frost Obelisks, The Gleaming One absent until 3 Anchor Eyes fall), Pyraxis scorching fountains from stage 5; a solo Boss rank (×6 HP), two phases, one-turn telegraphs (Q9), 15-25 rounds; Kindling's 50 % Fire cap and Pyraxis's Molten phase (Q6).
8. **Random:** the Hunter's Gamble (+10 % XP and gold); Hunt Again replays the boss without it (Q3).
9. **Trade and quests:** 1 turn to open a trader's panel, then free (reopening it while adjacent too); sales at 40 % (Q25); quests pay 6 × K XP (K, the XP unit, is a Standard kill before the kill XP factor) and 6 kills' gold plus a Rare+ item or a choice of 3.
10. **Interface:** creatures on the map only while in view (Q14); quest tracker and boss bar in the map area (Q30, Q31).
11. **Beyond the brief:** roaming champions, guarded shrines and big chests, mimics, region-discovery XP; two Legendaries with DH artifact powers (§9); no auto-explore.
12. **Content volume:** the first prototype (M3a) is lean, as you asked: 11 creature kinds, 10 item types, no Legendaries; the full v1 set (20 kinds, 21 item types, 6 Legendaries) comes with M3b, and a lean v1 is offered instead (Q43).
13. **Milestones:** the 27 screen mockups (M2) once the M2 questions in §20 are answered; then a lean prototype (M3a: Warden vs Morvath, Standard) and v1 complete (M3b), each closed by your review.

**Proposed by us — please review:** (1) The hunt XP rate (ruling R1; you approved its values ×1.1 and ×0.9625, with the kill XP factor ×1.3, in the M3a balance pass on 2026-12-01). (2) The Lair Intel rules (ruling R3). (3) One-turn telegraphs and 15-25-round boss fights. (4) The full content volume (Q43). (5) The two-build prototype.

Full detail: [docs/gdd/00_at_a_glance.md](gdd/00_at_a_glance.md)

---

## 1. Overview & Pillars

*The pitch, the four pillars every design choice is tested against, what changes from DyingHero (DH), what comes from DailyDungeon (DD), and who plays it for how long.*

### Pitch and fantasy

> "Choose a world-ending boss, choose a hero, and hunt it down across a living open world before its corruption swallows everything."

- **Arrive weak, leave whole:** one ability at the Hunter's Camp in the island's center [USER]; about 40 minutes later, level 12-13, 5-7 abilities and a looted build.
- **Track the boss:** its lair is hidden [USER]; clues narrow it from a region to a circle to a cell (Lair Intel 1 → 3).
- **Feel the clock:** every accepted action costs one corruption turn; every 200 turns the boss grows stronger, and it acts before you meet it (undead waves, spreading tendrils, dragon raids).

### The four pillars

1. **The Hunt** (one target, one clock): 1 accepted action = 1 turn, free actions really free; side content pays in power or Lair Intel; a 100 % clear does not fit the timer.
2. **A whole hero in 40 minutes:** L12-13 by the boss, every kit complete at L12; a new ability every 1-3 levels; auto-assign on by default [USER].
3. **A world that reacts:** each boss shapes the island and escalates over six stages; four dispositions [USER]; POIs keep state.
4. **Readable, juicy tactics:** deterministic rounds (juice never changes a rule); free inspection; no accuracy roll; DH hover springs [USER].

**Ruled out:** hunger [USER], fatigue and durability meters; hidden timers; grinding; save-scumming; a static map; everything hostile on sight.

### What changes from DyingHero

| DyingHero | Boss Extermination |
|---|---|
| One heal skill | 4-8 abilities per character [USER] (5 / 6 / 7 in v1), unlocked by level |
| Bump-only, 4-way | Bow and spells at range, 8-way movement, click-to-travel |
| 3 stats, 18 artifacts | DD's 5 attributes and items [USER]: 30-slot bag, 10 equipment slots, 5 rarities, affixes |
| Stat-wall bosses | Bosses with kits, gates, structures, stage escalation |
| 21 × 21 board, the boss visible from turn 0 | 96 × 96 island (Expert 128 × 128) of rings, regions and biomes; a revealing map [USER] |
| 300 turns | 1,200 / 2,400 turns, 6 stages, warnings at 75 % and 90 % |
| Passive wanderers | 4 dispositions [USER], roaming, leash |
| 1 XP per kill, unspent gold | XP from kills, chests, quests, regions, clue sites and structures; traders [USER] |

**Kept from DH:** the hunt structure, central start, 6-part timer (now stages), end lines, Hunt Again, hover springs, intro zoom, HUD slide-in.

### What comes from DailyDungeon

**Kept [USER]:** movement, combat, enemy AI, inventory, items, stats, attributes, affixes, consumables, equipment, tooltips. **Dropped:** party, pets, skill-granting items, curios, mid-run saves [USER]; also guilds, market, Colosseum, floors, stealth, stash, dailies, meta-progression.

### Player and session

- **Player:** PC, mouse and keyboard with full parity; fans of tactical roguelikes and loot.
- **Standard Hunt 30-45 min [USER]:** the boss at L12-13, a win around turn 900-1,100 of 1,200. **Expert Hunt 60-90 min [USER]:** deeper builds; the boss at L19-20, cap 20, item levels to 19, ≈ 1.7 × the gear.
- **Ramp:** the Warden (Easy) against Morvath (no gate) first. **Replay:** 4 bosses × 3 characters (Warden, Ranger, Pyromancer [USER]) × 2 modes, Random, seeded islands; no unlocks.

**Core loops:** a turn (1-4 s) → a goal (1-3 min, 20-80 turns: where next, which fights) → the hunt (≈ 960 turns, Expert ≈ 1,900: when to commit to the lair).

**Proposed by us — please review:** (1) The four pillars as design tests, above all "a 100 % clear does not fit the timer". (2) No meta-progression or unlocks in v1. (3) The Warden against Morvath as the suggested first hunt. (4) Dropping the other DD features listed above, which your brief did not keep.

Full detail: [docs/gdd/01_overview.md](gdd/01_overview.md)

---

## 2. Game Flow & Screens

*Every screen from launch to the Run Summary, with its contents, inputs and exits. All twelve are among the 27 screens mocked up at the next milestone (§15, §20).*

### Flow

Boot → Main Menu → Boss Selection (with Random) → Character Selection (difficulty shown) → hunt start at the map center [USER] → Run (Esc: Pause) → Victory or Defeat → Run Summary → Hunt Again, New Hunt or Main Menu.

The logo is never made with PixelLab [USER]; until one is supplied, the title is set as text. The Main Menu's backdrop is a demo Hunter's Camp.

### Boss Selection

Five cards (4 bosses + Random). Each boss card, with its detail panel, shows portrait, name, hunt-style tag, lore line, map rule, gate chip, timer, boss level, length and matchups (§12 owns the lines and matchups).

| Boss | Tag | Gate chip | Recommended · hard matchup |
|---|---|---|---|
| Morvath | SWARM | Fight anytime | Warden, Pyromancer |
| Glacius | FORTRESS | Invulnerable until 3 Frost Obelisks fall | Pyromancer, Ranger · hard: Warden (all-physical damage into Armor 10 + Guard) |
| Pyraxis | GREED | Sleeps on its hoard | Warden, Ranger · hard: Pyromancer (Pyraxis resists fire: Kindling lets half through until it turns Molten at 50 % HP) |
| The Gleaming One | SPREAD | Appears when 3 Anchor Eyes fall | Ranger, Pyromancer |

- **Random:** a "?" card; the boss is drawn at Begin Hunt and revealed by a card flip; Hunter's Gamble +10 % XP and gold.
- **Expert toggle (X)** for the Expert Hunt [USER]: off by default and available from the start (our proposal: no unlocks in v1); its tooltip lists the changes (§3).
- A collapsed **seed field** and the hint "First hunt? Try Morvath with the Warden."

### Character Selection

Three characters with their **difficulty shown [USER]** (1-3 skulls: Warden Easy, Ranger Medium, Pyromancer Hard), attributes, vitals, basic attack, every ability with its unlock level (§5), the starting kit, the **Auto-assign attribute points** toggle (on by default [USER], carried into the run) and a matchup chip (hidden for Random). **The characters sit in a scrolling roster built for any number of them [USER, M2 review]**; some may be locked, shown as a dark silhouette with their unlock requirement, until an achievement unlocks them (§20 Q47).

### Hunt start and Run

- **Start:** build behind the curtain → Random's card flip → DH's intro zoom and sidebar slide-in → opening banner (§3) → first tip. Input works from the first frame.
- **Run:** about 11 × 8 cells at 1080p beside DD's right sidebar [USER]; the quest tracker sits at the map area's top left, not in the sidebar (§20 Q30).
- **Windows**, all free to open: Character window (Bag I, Stats C, Skills S), Inspect V, World Map M, Quest Log L, Help F1, and POI dialogs (bump, click or E). Only a trader's panel costs 1 turn to open; reopening it while still adjacent is free (Esc closes the window, not the session).

### Pause and endings

- **Pause (Esc, free):** Resume, Settings, **Abandon Hunt** (→ summary) or **Quit to Menu** (no summary), the last two with a 1.0-s hold-to-confirm; the header shows the turn, stage and seed.
- **Endings:** Victory shows the boss's banner ("MORVATH FALLS" · "The dead lie down again.") and "{N} turns to spare"; death shows "YOU DIED" and the cause; corruption shows "THE WORLD IS CORRUPTED", the boss's loss line and "Too late! The world is already lost." Skippable after 0.6 s (death 0.4 s).
- **Run Summary:** §3's blocks; Hunt Again (same boss, character, mode and Auto-assign; new seed), New Hunt, Main Menu.

### Onboarding and transitions

- **No tutorial level:** 12 one-time tips, a THE HUNT help tab (the clock, Lair Intel, dispositions, fountains, resting, endings) and the first-hunt hint.
- **Menu motion [USER]:** fancy and springy, like DyingHero's menus (§16): the Hunter's Curtain (DH's three-layer slide wipe, restyled) for scene changes; DH's panel swaps between menu screens, with cards landing one by one; title letters flying in; springs on every button and card; DH popups for Pause, Settings and confirmations.

Settled with our drafts: §20 Q5 (the seed field ships, collapsed), Q6 (Kindling's cap + Molten, flagged hard), Q30 (tracker in the map area).

**Proposed by us — please review:** (1) The Hunter's Curtain and the shared-card hand-offs, our take on your springy menus (§16). (2) Hunt-style tags, gate chips and matchup lines on the boss and character cards. (3) Tips and a THE HUNT help tab instead of a tutorial. (4) Hold-to-confirm Abandon Hunt and Quit to Menu; Quit to Menu skips the summary.

Full detail: [docs/gdd/02_flow_screens.md](gdd/02_flow_screens.md)

---

## 3. Run Structure

*A hunt runs from turn 0 at the Hunter's Camp to exactly one ending: boss slain, died, corrupted or abandoned. A typical Standard win meets the boss at level 12-13 and ends around turn 900-1,100 of 1,200, after 30-45 minutes [USER].*

### Opening

The hero starts beside the Hunter's Camp campfire at the island's center [USER], at level 1, with the starting kit on a seeded hotbar and Lair Intel 0. The opening banner names the boss and its turn limit; the log shows the boss's arrival line and the turns left.

### Corruption timer

- **1 turn = 1 accepted action:** a step (travel too), attack, cast, item use (eating included), equip or unequip, drop, pick-up, opening a chest, a POI act (opening a trader included), wait or rest round. Refused actions, bag moves and sorting, hotbar edits, windows, the World Map, attribute points, other POI dialogs and trading at an open panel are free (full list in §4); real time never counts.
- **Maximum** 1,200 turns (Expert 2,400); **stage** = 1 + floor(turns spent / 200), at most 6 (Expert: 400). A level-1 rest from empty costs 28 turns (the Warden's or Ranger's 15 Energy) or 87 (the Pyromancer's 28 Mana).

### Stages

| Stage | Turns (Expert: 400 a stage) | A winning Standard hunt |
|---|---|---|
| 1 | 0-199 | Camp and R1; Lair Intel 1 |
| 2 | 200-399 | R2 at about L5 (turn 260); Intel 2 |
| 3 | 400-599 | Intel 3 (lair marked); R3 at about L9 (turn 560) |
| 4 | 600-799 | R3, the exclusive biome, structures |
| 5 | 800-999 | The boss at L12-13 (turn 850-950) |
| 6 | 1,000-1,199 | Slower hunts fight the boss |

- **Each stage change** (exactly at each multiple, unlike DH): a banner with the boss's stage line, +5 % world tint toward the boss color, a music layer, the boss's next escalation (e.g. Morvath's undead hunt you from stage 4), and every trader restocks 2 ware slots.
- **Warnings:** 75 % (turn 900) "THE WORLD DARKENS"; 90 % (turn 1,080) "THE END IS NEAR", with a pulsing edge vignette in the boss color until the end.

### Win and loss

- **Victory:** the boss dies from any source (a death its own rules cancel, like Morvath's Expert Undying, does not count); nothing else resolves that round, not even reactions to the killing blow.
- **Defeat:** DIED (HP 0 and nothing, such as Second Wind, saves the hero), CORRUPTED (the maximum reached at the end of a round) or ABANDONED (Abandon Hunt, Quit to Menu, quitting).
- Victory is checked first, then death, then corruption: **ties go to the hunter**.

### Expert Hunt [USER]

| | Standard | Expert |
|---|---|---|
| Timer | 1,200 turns | 2,400 turns (warnings at 1,800 and 2,160) |
| Island and ring levels | 96 × 96; R1 1-5, R2 5-9, R3 9-13 | 128 × 128; R1 1-5, R2 5-10, R3 10-15, new R4 15-19 |
| Level cap, boss level | 15, 15 | 20, 20 |
| Hero at the boss | L12-13 | L19-20 (the cap about turn 1,700) |
| Boss structures | 3 | 4 |
| Escalation; boss | Base | 25 % faster; one Expert rule |
| Deeper builds [USER] | 22-24 attribute points at the boss; item level to 13 | 36-38 points; item level to 19; ≈ 1.7 × the gear |
| Typical win | Turn 900-1,100, 30-45 min [USER] | Turn 1,800-2,200, 60-90 min [USER] |

Every kit is complete at L12, so Expert adds no abilities (§20 Q44).

### Random, seeds, saving

- **Random [USER]:** the boss is drawn uniformly at Begin Hunt and revealed by a card flip. The **Hunter's Gamble** adds 10 % to all XP and to gold from kills, chests, Coin Sacks and quests, applied last. Hunt Again replays that boss without it.
- **Seeds** ("7F3A-92C1") can be typed on Boss Selection; the same seed, boss and mode give the same island. Hunt Again takes a new seed.
- **One sitting [USER]:** no mid-run save.
- **Run Summary:** turns to spare (wins), the clock, hero, combat, world, boss objectives, items found, death recap and seed.

### Pacing

- **Hunt XP rate [USER, 2026-12-01 balance pass]:** every XP gain ×1.1 (Standard) or ×0.9625 (Expert, provisional), after the base formula and before the Hunter's Gamble (×1.10).
- **Standard turn budget** (960 turns, ≈ 36.5 min): travel 45 %, fights 24 %, boss objectives 8 %, recovery 4 % (the Pyromancer 11-16 %, so she wins near turn 1,040-1,100). Turns go to walking, minutes to fighting and building.
- **Guardrails:** each character wins inside turns 900-1,100; a 100 % clear (≈ 1,500 turns) must not fit; a focused win takes about 700-850; only the L15 cap needs thorough play (an Expert hero usually caps about turn 1,700, before the boss); CORRUPTED stays ≤ 25 % of losses.

Open: §20 Q2 (Expert lair ring), Q3 (Hunt Again after Random), Q4 (local records), Q44 (Expert ability depth).

**Proposed by us — please review:** (1) The 1,200 / 2,400-turn timer in 6 stages. (2) The hunt XP rate: L12-13 at the boss (Expert 19-20); you approved ×1.1 / ×0.9625 in the M3a balance pass on 2026-12-01. (3) Ties go to the hunter. (4) The Hunter's Gamble; Hunt Again replays a Random boss without it. (5) Expert depth from attributes, item levels and gear, not abilities.

Full detail: [docs/gdd/03_run_structure.md](gdd/03_run_structure.md)

---

## 4. Turns, Movement & Controls

*One accepted hero action resolves a whole round, then the screen replays only what the hero could see. The hero steps 8-way, one cell per turn, sees a radius-6 disc and plays with full keyboard and mouse parity.*

### The round

The hero acts first, then each creature inside the activity bubble, then the WorldDirector; each round is 1 corruption turn. No speed system: everyone acts at most once per round, and the hero never loses a turn (stuns are refused). Refused commands are free. Unseen events replay in 0 s; a buffered command fast-forwards the replay ×2.5.

### What costs a turn

| 1 turn | Free |
|---|---|
| Step, attack, cast, use an item, equip, drop, pick up | Windows, Look, Inspect, maps, bag and hotbar edits, attribute points |
| Open a chest or a trader's panel; quest Accept or Complete; drink at a fountain; inspect a clue site | Other POI dialogs; trading while the panel is open |
| Wait; travel: 1 per step; rest: 1 per round | Abandon Hunt |

Esc closes the trader's window, not the trade session: reopening it while still adjacent is free.

### Movement and bumps

- 8 directions, 1 turn per step; ranges are Chebyshev. A diagonal step or melee attack needs walkable terrain on both side cells (no corner cutting); shots need only line of sight.
- Trees and rocks block movement and sight; bushes and water block only movement. POIs never block sight, except sight-blocking landmarks (the Old Watchstone).
- **Bumping** a creature attacks it (a non-hostile one is provoked, without confirmation); bumping a chest, trader, quest giver, fountain, clue site or campfire opens it. **E** never attacks; with several props in reach it outlines them and asks for a direction. No swapping (no party [USER]).

### Travel and rest

- A **far click** travels over explored cells, 1 turn per step, then performs the arrival act on a POI or chest (a trader opens for 1 turn); **Shift+click** travels only. Travel stops for a new threat, HP loss, a discovery, an announcement or any input.
- **Travel flag [NEW]:** a white pennant at the destination; `>` resumes; a flag in fog leads to the edge of the known map.
- **Rest** (up to 100 rounds, refused with a threat in view) refills Mana / Energy, and HP only from Health Regen gear, Nourished, or +2 % Max HP per round within 2 cells of the Hunter's Camp campfire. Its cost shows first; above 30 turns a second Shift+R confirms.

### Controls

| Keys | Action |
|---|---|
| Arrows, numpad (with Shift or Ctrl: run) | move |
| `.`, Shift+R, E, G, 1-9 | wait, rest, interact, pick up, hotbar |
| Q, R, W, T, D | drink/eat, read, wear, take off, drop |
| X, V, F, `>` | look, inspect, danger map, travel to the flag [NEW] |
| I, C, S, L, M | bag, stats, skills, quests [NEW], World Map [NEW] |

- All rebindable except Esc and F1; vi keys off by default (L = Quests).
- **Mouse:** left click steps, attacks, opens or travels (a bow shoots if in range); right click opens a menu. Hover shows a hint chip (TRAVEL 7, ATTACK 12), the path and DH's hover spring [USER].
- **Abilities:** a self ability casts at once; others aim first, and Esc cancels for free.

### Vision and perception

| Rule | Value |
|---|---|
| Hero sight | disc dx² + dy² ≤ 42 (radius 6, 4 on diagonals): 137 cells |
| Aggro · hearing | 7 with line of sight · 2 through obstacles |
| Forget · pursuit | 10 decisions without perceiving the hero · 1.5 × aggro |
| Activity bubble [NEW] | 24 cells; beyond it creatures freeze, but director hunters still close in |

### Camera

- Fixed zoom 0.5 (128-px art at 64 canvas px; no player zoom): 11.25 × 8.4 cells at 1080p beside the DD right sidebar [USER], with the hero centered.
- The run opens on the Hunter's Camp at the map center [USER], with DH's intro zoom spring.
- Up to 6 edge arrows, the In-view list and the danger map (F) cover threats the view cuts off.

Open: §20 Q12 (peek zoom-out), Q13 (aggro shape).

**Proposed by us — please review:** (1) The 24-cell activity bubble. (2) The travel flag and `>`. (3) Rest cost preview, long-rest confirm and campfire healing. (4) Bumping non-hostile creatures attacks without confirmation. (5) No auto-explore (choosing a direction is the Hunt's core decision) or player zoom in v1.

Full detail: [docs/gdd/04_turns_controls.md](gdd/04_turns_controls.md)

---

## 5. Characters

*Three hand-made characters [USER: Warden, Ranger, Pyromancer] with DailyDungeon attributes, one Mana or Energy pool, a starting kit and 5-7 abilities that unlock by level [USER: 4-8 with unlock levels]. Difficulty comes from survivability, resources and positioning, not from lower damage.*

### 5.1 Roster and starting sheets

| | **Warden** | **Ranger** | **Pyromancer** |
|---|---|---|---|
| Difficulty, shown at selection [USER] | 1 skull, Easy | 2 skulls, Medium | 3 skulls, Hard |
| Selection-screen line | "Forgiving: tough, heals by fighting, survives one killing blow." | "Must keep distance; weak when cornered." | "Lowest HP, mana-starved, must position for area spells." |
| STR, DEX, INT, WIL, VIT (different per character [USER]) | 7, 5, 5, 5, 8 (Attack +4) | 5, 8, 5, 5, 7 | 5, 5, 8, 6, 6 |
| Growth per level | +2.5 Max HP, +0.5 Energy | +1.5 Max HP, +0.5 Energy | +0.5 Max HP, +1 Mana |
| Focus (§6) | Bulwark: STR 2 : DEX 1 : VIT 2 | Sharpshooter: STR 1 : DEX 3 : VIT 1 | Inferno: INT 3 : WIL 1 |
| Basic attack | Sword Strike: 6 base, crit 5 % | Bow shot [NEW]: 5 base, range 5, crit 5 % | Staff bump (Fists): 3 base, crit 0 % |
| Kit | Sword, Round Shield, Scale Mail; Health Potion ×2, Bread ×2 | Short Bow, Leather Armor, Cloak; Health Potion ×2, Raw Meat ×2 | Magic Staff, Robe, Wizard Hat; Mana Tonic ×2, Health Potion ×1 |
| L1 pool, regen per 10 turns | 15 Energy, 5.5 (full after 28 turns of rest) | 15 Energy, 5.5 (28 turns) | 28 Mana, 3.25 (87 turns) |
| On-level standard hits survived | ≈ 20 at every level | ≈ 16 → 14 | ≈ 13 at L1 → 8 at L15 |

Energy characters get Mana Regen +3; the Pyromancer's 28 Mana comes from her starting kit, not the ≈ 23 we first estimated (§20 Q7). Main hits are matched (with gear, a standard monster takes about 1 hit at L1 and 2.3-2.9 from L8 on), but §12's L13 boss model gives **Warden ≈ 49, Ranger ≈ 70, Pyromancer ≈ 45** damage per round: the Ranger pays with HP, no healing and one escape every 6 rounds (§20 Q46).

**Ability rules.** A cast costs 1 turn; cooldown C means usable again C + 1 rounds later; ranges never exceed 6. Technique ×F = F × the weapon strike; spell = (base + Spell Power) × (1 + INT × 5 %), ×0.7 per target in areas. Examples assume the unlock level, auto-allocated attributes and on-level Uncommon gear.

### 5.2 Warden (Easy)

A border-war veteran who outlasts the corruption. No ranged attack; all-physical damage makes Glacius (Armor 10, Guard 3-8) its slowest boss.

| Lvl | Ability | Cost, CD, range | Effect (example) |
|---|---|---|---|
| 1 | **Shield Bash** | 2 Energy, 2, 1 | Strike ×1.0, then **Stunned ×1** (DD pushed instead); bosses are immune. 21.8 |
| 3 | **Bloodthirst** (P) | self | Basic hits heal **15 %** of the HP they remove. +3.9 HP |
| 5 | **Charge** [NEW] | 3 Energy, 4, 1-4 | Dash along a clear straight line to the target's side, then strike **×1.5**, crit 10 %. 44.1 |
| 8 | **Second Wind** (P) [NEW] | self | The first lethal damage leaves you at **1 HP**, and nothing takes you lower that round; drinking at a fountain recharges it. |
| 11 | **Cleave** | 3 Energy, 3, self | Strike **×0.8** on all 8 neighbors (DD's cone hit 3). 35.8 each |

Bloodthirst makes single fights roughly HP-neutral; Second Wind (DyingHero's Crown of Survival) lets the Warden fight far from fountains. At L13-15 it survives 9-10 boss hits and kills a ×1.0 boss in 18-19 strikes.

### 5.3 Ranger (Medium)

A hunter who drops owlbears at five paces; less HP, no healing. Trees and rocks block its shots; POIs don't, except sight-blocking landmarks.

| Lvl | Ability | Cost, CD, range | Effect (example) |
|---|---|---|---|
| 1 | **Aimed Shot** | 2 Energy, 2, 6 (DD 8) | Shot **×1.4**, crit **30 %**. 24.4 |
| 3 | **Disengage** | 2 Energy, 5, 2-3 | Only with an enemy adjacent: leap onto a free cell in sight, then **Agility ×4** (+4 DEX, −1 a turn). Next shot 21.7 → 24.5 |
| 5 | **Poison Arrow** | 3 Energy, 2 (DD 3), 6 | Shot ×0.8, then **Poisoned ×4** (DD ×3), ignoring Armor. 21.8 + 31.2 poison |
| 7 | **Keen Eye** (P) [NEW] | self | Crit Chance +5 %, Crit Damage +0.25. Basic crit 26 % |
| 9 | **Fleet-footed** (P) [NEW] | self | Evasion +8 % (single-target attacks; cap 50 %). |
| 12 | **Volley** | 3 Energy, 4, 6 | Shot ×1.0 to every enemy in a **3×3** area. 50.4 each |

**Disengage at L3, Keen Eye at L7** (swapped from our first draft, which had Keen Eye at L3 and Disengage at L7), so the Ranger kites from about turn 125, once every 6 rounds. At L13-15 it survives about 7 boss hits and kites Glacius from outside its radius-3 cold aura.

### 5.4 Pyromancer (Hard)

A young mage with the strongest area damage on the thinnest life bar; Mana needs fountains, and all damage is Fire.

| Lvl | Ability | Cost, CD, range | Effect (example) |
|---|---|---|---|
| 1 | **Throw Flame** | 3 Mana, 0, 6 | **6 Fire**. 14.0 |
| 2 | **Kindling** (P) [NEW] | self | Fire ability hits add **Burn ×1**; your Fire damage treats Fire resistance above 50 % as 50 %. +3.3 Burn |
| 4 | **Fireball** | 5 Mana, 2, 6 | **3×3**: 8 Fire each, Burn ×2 (×3 with Kindling). 17.6 + 21.6 Burn |
| 6 | **Blink** | 5 Mana, 3, 6 | Teleport onto a free cell in sight. |
| 8 | **Ember Skin** (P) [NEW] | self | Adjacent enemies whose basic attacks hurt you gain **Burn ×2**. 12.6 Burn |
| 10 | **Flame Wall** [NEW] | 7 Mana, 6, 6 | **3×3 burning ground, 4 turns**: 8 Fire × (1 + INT × 5 %) to each enemy starting its turn there. 18 a tick |
| 12 | **Fire Storm** | 11 Mana, 5, 6 | **5×5**: 16 Fire each, Burn ×2 (×3 with Kindling). 52.1 + 28.8 Burn |

Two Throw Flames (6 of 28 Mana) kill an R1 monster; Fire Storm makes it the best pack-clearer. About 4 boss hits kill it at L13-15. Glacius is its best matchup (Fire resistance −0.3); against Pyraxis (Fire resistance 1) Kindling's cap allows 50 % damage until the Molten phase (≤ 50 % HP) drops that resistance to 0 (§20 Q6).

### 5.5 Power arc

Kit only; brackets add on-level Uncommon gear.

| | Warden L1, L8, L15 | Ranger L1, L8, L15 | Pyromancer L1, L8, L15 |
|---|---|---|---|
| Max HP | 73, 111.5 (159.5), 152 (232) | 68, 90.5 (138.5), 110 (190) | 58, 61.5 (92.5), 65 (115) |
| Main hit | 21.8, 25.8 (38.0), 29.2 (55.0) | 17.4, 22.2 (37.0), 27.6 (62.1) | 14.0, 18.9 (35.7), 23.4 (62.4) |
| Crit | 10, 13, 16 % | 14, 27, 36 % | 10, 10, 10 % |

On Standard (§6) unlocks arrive about L3 turn 125, L5 260, L8 475 and L12 795, so the L12 abilities come 50-150 turns before the boss fight (turn 850-950 at L12-13); a hunter who rushes the lair may fight without them.

### 5.6 Art and future passives

- **Sprites (PixelLab, 128×128 [USER]):** one frame, front three-quarter view, readable at 64 px; none may look like an existing monster or use a boss color for a main mass. Ability icons use DD's School Plate style.
- **Future characters:** two of DyingHero's 18 artifacts became Second Wind and Bloodthirst, and two Legendaries carry artifact powers (Crown of Survival, Bloodlust Talisman, §9); the rest are kept as passive ideas (Ember Steps, Momentum, Armor Breaker, Ambush and more).

Open: §20 Q6, Q7, Q44 (Expert ability ranks after L12), Q46.

**Proposed by us — please review:** (1) The Ranger's ≈ 40 % damage lead over the Warden, paid for in HP and safety (§20 Q46). (2) Disengage at L3 and Keen Eye at L7, so the Ranger kites early. (3) Second Wind, a death ward recharged only at fountains. (4) Kindling's 50 % Fire-resistance cap against Pyraxis (§20 Q6). (5) The Pyromancer's 28 Mana (§20 Q7). (6) Shield Bash stuns instead of pushing; bosses are immune.

Full detail: [docs/gdd/05_characters.md](gdd/05_characters.md)

---

## 6. Attributes, Stats & Progression

*DailyDungeon's attributes and stats [USER], a run-scale XP curve capped at L15 (Expert L20, for deeper builds [USER]) and a hunt XP rate that brings the hero to the boss at L12-13 (Expert L19-20). Level-up points auto-assign by the character's focus unless the player opts out [USER].*

### 6.1 Attributes and stats

| Attribute | Each point gives |
|---|---|
| Strength | +4 % STR-scaled damage, +1 Max HP |
| Dexterity | +4 % DEX-scaled damage, +1 % crit chance |
| Intelligence | +5 % spell damage (Burn included), +1 Max Mana |
| Willpower | +5 % healing by abilities (not potions or food), +0.25 Mana Regen |
| Vitality | +3 Max HP |

Weapon hits use the weapon's grade instead (bow DEX A: 5 %). Hero base: attributes 5, Max HP 30, Max Mana 10, Mana Regen 1.25 per 10 turns, Health Regen 0, Attack 4. Stats are DD's, with Armour renamed **Armor** and Sneak Damage dropped.

### 6.2 Resources

One ability pool, **Energy** (Warden, Ranger) or **Mana** (Pyromancer), reaching 22 Energy or 63 Mana at L15. Levels raise maximums without refilling. HP returns through potions, food [USER] (over 5 turns), fountains, Bloodthirst, Health Regen gear and resting within 2 cells of the Hunter's Camp campfire (+2 % Max HP per rest round). Each rest round burns 1 corruption turn.

### 6.3 XP curve

XP to the next level = **50 × 1.07^(L−1)**, rounded half-to-even (DD's curve, base 50). The cap is **L15 on a Standard Hunt, L20 on an Expert Hunt**; XP beyond it is lost.

| Level | 3 | 5 | 7 | 9 | 12 | 13 | **15** | **20** |
|---|---|---|---|---|---|---|---|---|
| Total XP | 104 | 222 | 358 | 513 | 789 | 894 | **1,127** | **1,869** |

A level takes about 6-7 on-level standard kills on Standard, 7-8 on Expert.

### 6.4 XP sources [USER: kills, chests, side quests]

A kill gives **round(1.3 × 6 × 1.06^(L−1) × rank reward)** at the victim's level L, whatever killed it; 1.3 is the kill XP factor [USER, 2026-12-01 balance pass]. That drops 20 % per level beyond 5 below the hero, to 0 from 10 below. K(L) = round(6 × 1.06^(L−1)), DD's Standard kill without the factor, is the unit below.

| Source | Base XP |
|---|---|
| Kill modifiers | champion ×3; Illuminated ×1.5 at its new level; summons and director spawns ×0.5 |
| Chest; big or hoard chest | 1.5 × K at the band's low level; 3 × a chest |
| Quest | 6 × K at the band's middle (L3, 7, 11; Expert 3, 7, 12, 17) |
| Region discovery, clue site | K at the band's low level (none in R0) |
| Boss structure; boss | a Strong kill at its level (the factor included); none (the run ends) |

**Hunt XP rate [USER, 2026-12-01 balance pass].** Every gain is multiplied by **1.1 on a Standard Hunt, 0.9625 on an Expert Hunt** (provisional until M3b's Expert sweep), after its base formula and before the Hunter's Gamble (×1.1 on a Random hunt), then rounded half-to-even once (9 base XP gives 10 on Standard).

### 6.5 Level-up and attribute points

Each level gives **+2 attribute points**, the character's growth (§5) and any ability whose unlock level is reached.

- **Auto-assign, ON by default [USER]:** both points go at once by the character's focus. At L15: Warden STR +11, DEX +6, VIT +11; Ranger STR +6, DEX +17, VIT +5; Pyromancer INT +21, WIL +7.
- **Manual toggle [USER]** (Stats tab, Character Selection): points bank and are spent in DD's Stats tab at no turn cost; switching auto back on feeds lagging attributes first.
- **Respec Potion** (traders only, 60 g, 1 turn) refunds every point; abilities stay.
- **Item requirements are level only** (item level ≤ hero level + 2), so auto-allocation never locks out a drop.

### 6.6 Monster levels and ranks

Ring bands: R0 1-2, R1 1-5, R2 5-9, R3 9-13, boss 15; Expert R2 5-10, R3 10-15, R4 15-19, boss 20. **Level gap:** ±10 % damage per level beyond 3 apart, capped at 40 %, both ways.

| Rank (Standard ×1) | HP | Damage | XP and gold |
|---|---|---|---|
| Minion | ×0.4 | ×0.7 | ×0.3 |
| Strong | ×2 | ×1.2 | ×2 |
| Boss [NEW] | ×6 × its health multiplier | ×2.0 | ×20, unused (the run ends) |

**Champion** is a layer on the kind's rank, not a rank: HP ×2, damage ×1.25, XP ×3. DD's level budget gives an L15 standard monster 161 HP and a 13.9 hit; the L15 boss (×1.0) has 967 HP and hits for 27.7.

### 6.7 Pace

| Standard turn | 150 | ≈ 260 | ≈ 560 | 800 | 850-950 (boss) | ≈ 1,085 |
|---|---|---|---|---|---|---|
| Level | 3 | 5 | 9 | 12 | **12-13** | 15, thorough hunts only |

Expert meets the boss at **L19-20**, with the cap about turn 1,700. Both stay inside the free 3-level gap. L15 needs about 39 % of the island's XP and 150-200 extra turns: the time-versus-power choice.

Open: §20 Q44 (Expert ability ranks after L12).

**Proposed by us — please review:** (1) The hunt XP rate: you approved ×1.1 Standard and ×0.9625 Expert, with the kill XP factor ×1.3, in the M3a balance pass on 2026-12-01. (2) The XP curve and the L15 and L20 caps. (3) Non-kill XP as whole multiples of the unit K; summons ×0.5. (4) Auto catch-up and the 60 g Respec Potion. (5) Level-only item requirements. (6) The solo Boss rank (HP ×6, damage ×2.0). (7) Dropping DD's Sneak Damage stat, which only served DD's stealth (dropped, §1).

Full detail: [docs/gdd/06_progression.md](gdd/06_progression.md)

---

## 7. Combat

*DailyDungeon's deterministic damage pipeline, nearly unchanged: hits land unless dodged, grow with attributes, then shrink through level gap, Guard, Armor and resistance. New: bow shots as basic attacks, a death ward, three conditions, four passive families, and kills paying XP plus drop tables.*

### Rules

- Every attack costs 1 turn; bumping a creature or structure is a basic attack (never a POI). Monsters hurt only the hero; hitting a non-hostile creature provokes it.
- Hits are one-sided (no DyingHero bump trade): only Thorns-type passives strike back.
- **A hit, in order:** damage, crit, attacker damage factors, level gap, boss ward, Guard, Armor, resistance, death ward [NEW], reactions (Thorns, brands, Vampiric, Kindling).

### Damage

- **Weapon strike** (basic attack, bow shots too): (base + Attack) × (1 + attribute × grade), grades S 6 % … E 1 % a point.
- **Technique:** weapon strike × its factor. **Spell:** (base + Spell Power) × (1 + INT × 5 %); areas deal 70 % per target.
- **Monster skill:** base × the creature's damage factor.
- **Burn, Poisoned:** 2 × stacks × (1 + the applier's bonus) a tick; monster DoT scales with its damage factor [NEW]. Ticks never crit and skip Armor.

**Bows [NEW]:** the shot is the basic attack, by click (in range and sight) or point-blank bump. Arrows fly over creatures; only trees, rocks and sight-blocking landmarks stop them.

### Crits, dodges, defenses

| Rule | Value |
|---|---|
| Crit | skill crit + DEX × 1 % + Crit Chance, for every attack (basic attacks, techniques and spells); damage × (2 + Crit Damage); direct hits only |
| Dodge | Evasion (cap 50 %), single-target attacks only; cancels the whole cast on that target |
| Level gap | ×1 within 3 levels; beyond, 10 % a level, cap 40 % (L5 vs L10: ×0.8 dealt, ×1.2 taken) |
| Guard | flat cut on every hit, DoT included; "BLOCKED" at 0 |
| Armor | −5 % a point on physical direct hits, cap 50 % (10 Armor) |
| Resistance | × (1 − r), r from −1 to 1: "IMMUNE" at 1, "WEAK" below 0 [NEW] |

On-curve heroes fight the boss unpenalized (Standard L12-13 vs L15, Expert L19-20 vs L20). v1 elements: Physical, Fire, Cold, Poison, Shadow, Holy.

### Conditions

Each stack acts, then one decays a turn (Burn ×3 ticks 6, 4, 2 before scaling); re-applying adds stacks up to the cap; auras add +1 a turn [NEW].

| Kind | Effect per stack (max) |
|---|---|
| DoT | Burn: 2 Fire (5); Poisoned: 2 Poison (8) |
| Debuff | Weakened: Attack −1 (5); Slowed: DEX −1 (5); Vulnerable: Physical res −5 % (10); **Chilled** [NEW]: DEX −1, Cold res −5 % (5) |
| Control | Stunned: skips a turn (3); never the hero, bosses or structures |
| Buff | Might: Attack +1 (10); Agility: DEX +1 (10); Enraged: Attack +4 (1, no decay) |
| New | **Nourished**: heals over 5 turns; **Illuminated**: Attack +2, Holy res +0.5 |

**Food** [USER: heals over a few turns, no hunger]: Nourished spreads the heal over 5 turns; eating again adds to the rest and restarts them; damage does not interrupt it.

### New and extended passives

- **Kindling:** Fire ability hits add Burn ×1; the victim's Fire resistance counts at most 0.5.
- **Thorns** and **Vampiric**, extended: Ember Skin gives Burn ×2 to adjacent attackers whose basic hit hurts you; Bloodthirst heals 15 % of the HP a basic hit removes.
- **Stat passives** [NEW]: flat stat bonuses (Keen Eye, Fleet-footed).
- **Death ward** [NEW]: lethal damage leaves 1 HP, and nothing drops you lower that round (Second Wind, Crown of Survival); a fountain recharges it.
- **Aura** [NEW]: each turn, hostiles in radius gain stacks or damage (Glacius's Cold Presence).
- **Boss ward** [NEW]: while its structures stand, the boss cancels every hit ("WARDED") and harmful condition.

### Kills and death

- Every kill pays §6's kill XP with its factor ×1.3, whatever killed it (champion ×3, summons and director spawns ×0.5, Illuminated ×1.5), × the hunt XP rate (1.1 Standard, 0.9625 Expert), then Hunter's Gamble ×1.1.
- Summons drop nothing. Remains fade after 20 turns, or once 40 exist.
- **Hero death:** no revive, no save; the recap names the killing blow.
- **Threat preview:** tooltips and the danger map (F) show what hostiles can hit next turn ("Can hit you for 6-14").

Open: §20 Q8 (monster DoT scaling), Q45 (herd alerts).

**Proposed by us — please review:** (1) Bow shots as basic attacks that fly over creatures. (2) One-sided hits: no DyingHero bump trade. (3) Monster Burn and Poison scale with level (§20 Q8). (4) Second Wind's 1-HP floor for the rest of the round. (5) Stun immunity for the hero, bosses and structures.

Full detail: [docs/gdd/07_combat.md](gdd/07_combat.md)

---

## 8. Abilities System

*Hero abilities, item uses and monster attacks share DailyDungeon's deterministic skill pipeline. New: per-character unlock lists replacing item-granted skills [USER], a sight rule capping ranges at 6, dash and leap moves, and boss telegraphs.*

### Costs and targeting

- One pool per character: **Mana** (Pyromancer) or **Energy** (Warden, Ranger). Every cast takes 1 turn; checks, refusals and canceling are free.
- Cooldown C: ready again C + 1 rounds after casting; travel, rest and Wait tick it. Item casts use the item and the turn, never the pool or a cooldown.
- **Sight rule [NEW]:** aims needing line of sight must fall inside the caster's radius-6 sight disc, so ranges stop at 6 and nothing shoots you from off screen. Only trees, rocks and sight-blocking landmarks block sight.
- **Shapes:** single; radius r, a (2r+1)² square reaching behind trees (Fireball 3×3, Fire Storm 5×5); line, stopped by the first sight blocker; cone, a quarter circle. Areas cannot be dodged.

### v1 kits

| Character | Actives (level, band) | Passives (level) |
|---|---|---|
| Warden | Shield Bash (1, Standard), Charge (5, Standard), Cleave (11, Standard) | Bloodthirst (3), Second Wind (8) |
| Ranger | Aimed Shot (1, Minor), Disengage (3, Minor), Poison Arrow (5, Standard), Volley (12, Standard) | Keen Eye (7), Fleet-footed (9) |
| Pyromancer | Throw Flame (1, Minor), Fireball (4, Standard), Blink (6, Standard), Flame Wall (10, Major), Fire Storm (12, Grand) | Kindling (2), Ember Skin (8) |

New moves: Charge dashes a clear line to its target; Disengage leaps onto an empty cell, only with a hostile adjacent, so the Ranger kites from L3; Blink lands on the aimed cell. Numbers: §5.

### Casting

Self abilities cast at once (an attack with no hostile in reach is refused for free). Aimed ones start on the previous target, else the nearest hostile, never an unprovoked non-hostile creature; the preview predicts damage, kills and who would be provoked. Enter, a click or the same digit casts; Esc cancels for free.

### Unlocks and hotbar

- **4-8 abilities per character, any active/passive mix, each with an unlock level** [USER]. Level-ups learn them; locked ones stay visible with live numbers, and Character Selection lists them.
- Kits end at L12, about when a Standard hunt meets its boss (L12-13); Expert's deeper builds [USER] come from attributes and loot unless §20 Q44 adds ranks.
- **Hotbar:** 9 slots + Wait, for actives and consumables; new actives take the first empty slot. Starting bars: 1 = the level-1 active, 9 = Health Potion; 8 = Bread (Warden) or Raw Meat (Ranger); 7 = Mana Tonic (Pyromancer).

### Monsters and bosses

- Kits use DD's monster skills [USER: melee, ranged, debuffs, AoE, summons, teleport], authored in priority order: the first ready skill that reaches the hero wins. No mana: cooldowns pace them (bolts 1-2, breaths 3, summons 4-7, boss signatures 4-5).
- **Telegraphs [NEW]:** a one-turn windup locks the aim and pulses the cells in the boss color ("Pyraxis draws a deep breath…"); the hero gets one action, then it resolves. Recommended for Boss-rank area and cone skills.

### Design budget

| Band | Mana | Energy | Cooldown | Spell base |
|---|---|---|---|---|
| Minor | 3-4 | 1-2 | 0-1 | 5-7 |
| Standard | 5-6 | 2-3 | 1-2 | 7-10 |
| Major | 7-9 | 4 | 2-4 | 10-14 |
| Grand | 11-13 | 6 | 4-6 | 14-18 |

Technique factors: ×1.4-1.5 single target, ×0.8-1.0 with control, DoT or an area. A content test enforces the bands; cooldowns only warn. Future kits: every unlock by L12, at most 3 levels apart.

Open: §20 Q9 (boss telegraphs), Q44 (Expert ability depth), Q46 (Ranger damage parity).

**Proposed by us — please review:** (1) The sight rule: ranges stop at 6. (2) One-turn boss telegraphs (§20 Q9). (3) No ability ranks; kits end at L12 (§20 Q44). (4) Bands with a content test. (5) Auto-aim skips unprovoked non-hostile creatures, and attacks with nobody in reach are refused.

Full detail: [docs/gdd/08_abilities.md](gdd/08_abilities.md)

---

## 9. Items, Inventory & Loot

*DailyDungeon's item engine stays nearly whole: slot bag, equipment, five rarities with tiered affixes, loot piles. New: a numeric item level, level-only requirements, bows as ranged basic attacks, no skill-granting items, and open-world loot from creature drops, chests by ring, traders and quests.*

### 9.1 Bag and equipment

- **30-slot bag** [USER], drawn 6 × 5, one item or stack per slot (stacks: potions and scrolls 5, food 9, Radiant Shard 99, gear 1). Gold goes to the purse; overflow stays on the floor.
- **The same 10 equipment slots for everyone** [USER]: two hands, head, chest, cape, necklace, gloves, boots, two rings. The right-hand weapon sets the basic attack, the left hand takes shields, and two-handers block it.

### 9.2 Rarity and item level

| Rarity | Color | Affixes | Stat factor | Value |
|---|---|---|---|---|
| Common | gray | 0 (25 % chance of 1) | ×1.00 | 20 |
| Uncommon | green | 1 | ×1.05 | 55 |
| Rare | blue | 2 | ×1.10 | 115 |
| Epic | purple | 3 | ×1.15 | 245 |
| Legendary | orange | 3 + own powers | ×1.25 | 500 |

Affix tier = rarity (T1-T5); Epic and Legendary weapons gain one grade letter.

**Item level** (IL) replaces DD's ten named qualities: the source's level (creature, structure, a chest's depth; Dragon's Hoard 13, Expert 19), at most hero level + 2 for quests and traders. Wearing needs hero level ≥ IL − 2. Weapon Attack = (2 + IL) × stat factor (Dagger × 0.8); armor Max HP = basis × stat factor × (5 + IL) / 6, both rounded.

### 9.3 Affixes: 36 of DD's 54

Strike affixes (s) work only through basic attacks (bow shots included); the Magic Staff never rolls them.
- **Prefixes (19):** Sharp, Mighty, Keen (s: Attack; Mighty also STR, Keen DEX); Deadly (s: Crit Damage); Arcane (Max Mana); Mystic (Spell Power); Sturdy (Max HP); Elusive; Guarding; Regenerating; Fireproof, Frostproof, Antivenom, Warded, Blessed (resistances); Flaming, Freezing, Holy (s: brands); Vampiric (s).
- **Suffixes (17):** of the Bear, Fox, Owl, Faith, Ox (attributes); Vigor; Wisdom; Precision; Clarity; Greed (Gold Find); Protection; Thorns; Resistance; Burning, Frost, Venom (s: Burn, Weakened, Poisoned); Slaying (+5-25 % damage).
- **Cut (18):** stealth, Lightning, overlaps, duplicates, two-stat combos.

### 9.4 Gear types (21) and Legendaries (6)

- **Weapons** (base damage/crit): Sword 6/5 %, Axe 7/5 %, Mace 8/0 % (STR B); Spear 6/10 % (STR C, DEX C); Dagger 5/15 % (DEX A). Two-handed: Short Bow 5/5 %, range 5; Long Bow 8/5 %, range 6, Evasion −3 % (both DEX A); Magic Staff, a stat stick (Spell Power, INT, Max Mana).
- **Armor and jewelry:** Round Shield, Buckler, Robe, Leather Armor, Scale Mail, Plate Armor, Helmet, Wizard Hat, Cloak, Gloves, Boots, Ring (STR, DEX, INT or VIT gem), Amulet.
- **No skill-granting items or curios** [USER]; no sets, durability, identification or sockets.

**Legendaries**, unique per run, add their own powers to 3 T5 affixes; never in plain chests or trader stock.
- **Emberheart Staff:** Fire resistance +30 %; Burn ×1 on Fire ability hits and, each turn, on adjacent Hostile or provoked creatures.
- **Frostward Aegis:** Cold resistance +40 %; Guard 2; adjacent attackers that hurt you take 3 damage and Chilled ×2.
- **Crown of Survival** (DH): the first lethal hit leaves you at 1 HP, recharged by a fountain; Health Regen +2.
- **Sunpiercer** (Long Bow): Holy brand (40 % of Attack); +15 % damage; Crit Chance +5 %.
- **Fang of the Wild** (dagger): basic hits heal 40 % of its Attack and add Poisoned ×2; Crit Damage +0.50.
- **Bloodlust Talisman** (DH): each kill heals 5 % of Max HP and adds +1 Max HP (up to +30).

### 9.5 Consumables and food

Each use costs 1 turn (trader prices in brackets).
- **Potions:** Health 30 % of Max HP (12 g); Greater Health 50 %; Mana/Energy Tonic 30 % of the pool (14 g); Restoration Draught 25 % + 25 %; Might/Agility (+5 Attack/DEX, fading); Curing; Cold/Fire Resistance (+40 %, fading over 8 turns); Respec (traders only, 60 g).
- **New scrolls:** Recall (18 g) teleports to the Hunter's Camp or a discovered, unscorched fountain, not while a creature hunting you is in view; Magic Mapping maps radius 20.
- **Food** [USER: heals over a few turns, no hunger] heals over 5 turns; eating again adds to the remainder and restarts them. Heal (% of Max HP): Apple 8, Bread 10, Cheese 12, Raw Meat 15, Honeycomb 18, Meat Ration 25. Beasts drop Raw Meat 90 %+; traders sell Bread (3 g).
- **Other:** Coin Sack (opens for 25 gold), Radiant Shard (sells for 30), quest items.

### 9.6 Gold and loot sources

- **Gold:** uncapped, starts at 0, spent only at traders. Found gold × (1 + Gold Find, "of Greed" only) × Hunter's Gamble 1.10 and Pyraxis 1.25. A Standard kill gives 8 gold at L1, 17 at L20.
- **Rarity weights** (C/U/R/E/L, Expert too): CHEST 45/35/17/3/0; BIG 45/35/17/3/1; GUARDED 0/35/48/15/2; ELITE 0/0/70/25/5; HOARD 0/0/60/30/10; CHOICE (quest pick-1-of-3) 0/0/85/15/0.

| Source | Gear rolls | Gold (× kill gold) |
|---|---|---|
| Chest (35 % supply roll) | 1 CHEST | 1 |
| Big chest (supply roll) | 2 BIG | 3 |
| Guarded-shrine chest (50 % supply roll) | 1 GUARDED | 2 |
| Mimic, boss structure | 1 GUARDED/ELITE | 2 |
| Dragon's Hoard chest (supply roll) | 2 HOARD | 5 |
| Minion/Standard/Strong | 0/8/25 % CHEST | 60 %: 0.3/1/2 |
| Champion (layer on its kind) | 1 ELITE | 60 %: 3 |

Supply rolls give a potion, scroll or food (counter-potion ×3 on Glacius and Pyraxis hunts; traders don't stock it, §20 Q26). Summons drop nothing; director spawns drop half gold.

**Targets** (Standard win, about turn 1,000; Expert about 1.7×): 30-40 gear (Pyraxis 40-50) with 10-14 Rare, 3-4 Epic, ≈ 0.5 Legendary; 10-14 potions and scrolls; 20-30 food; 2,500-3,500 gold, about half from sales.

### 9.7 Piles and trading

- Drops form one pile per cell that stays all run; stepping on it takes all that fits (auto-pickup All/Skip Common gear/Off, default All).
- Traders sell gear at value × 125 % × 90-110 % and buy at 40 % (valuables 100 %). A Rare Sword (item level 9, two T3 affixes) is worth 311: sold for 350-428, bought for 124.

**Proposed by us — please review:** (1) Item level with level-only requirements. (2) Bows as ranged basic attacks; the Magic Staff a two-handed stat stick. (3) 36 of DD's 54 affixes and six run-unique Legendaries; two carry DyingHero artifact powers as ordinary DD items (Crown of Survival, Bloodlust Talisman) although your brief says no artifacts: keep them, or swap in two new Legendaries? (4) Traders as the only gold sink, buying at 40 % (§20 Q25). (5) Loot targets: 30-40 gear and about 0.5 Legendary per Standard run.

Full detail: [docs/gdd/09_items.md](gdd/09_items.md)

---

## 10. The World

*Each hunt is played on one seeded round island: the Hunter's Camp at its center [USER], danger rising ring by ring toward the coast, and named regions with biomes, one of them the boss's exclusive biome hiding its lair [USER]. It keeps DH's center start and distance-based danger and builds the island with DD's seeded map tools.*

### Island and rings

Standard: a 96 × 96 island (≈ 6,650 land cells, 12 regions, 33-46 steps from camp to coast, ≈ 130 creatures at start). Expert: 128 × 128 (≈ 12,080 cells, 17 regions, 44-62 steps, ≈ 290 creatures). Pairs below: Standard / Expert.

| Ring (distance) | Levels | Creatures per 100 open cells | Roaming champions |
|---|---|---|---|
| R0 Heartland (< 10) | 1-2 | 0.8 / 0.92 | — |
| R1 (10-22) | 1-5 | 2.0 / 2.3 | — |
| R2 (22-34) | 5-9 / 5-10 | 2.2 / 2.53 | 4 / 6 % |
| R3 (34-46) | 9-13 / 10-15 | 2.5 / 2.88 | 8 / 10 % |
| R4 (46-62, Expert) | 15-19 | 3.1 | 15 % |

R0 holds only Passive, Timid and Skittish creatures. The boss is level 15 (Expert 20).

### Regions

- **Exclusive region:** one sector of the outermost ring (Standard R3, Expert R4) takes the boss's biome and name. Its middle bearing, the **boss bearing**, places the lair, structures and clue sites.
- Other regions draw a shared biome and a name such as Greywater Woods.
- **Discovery:** a region's first visit shows a banner and pays K, the XP unit, at the ring's low level, hunt XP rate applied (Greywater Woods: 9 XP). Entering the exclusive region sets Lair Intel to at least 1.

### Biomes

| Biome (rings) | Look |
|---|---|
| Heartland Meadow (R0-R1) | grass, oaks, hedges |
| Whispering Woods (R1-R3, Exp R4) | beech and pine groves, ferns |
| Stonebarrow Highlands (R2-R3, Exp R4) | heather, boulder fields |
| Necropolis (Morvath) | ash, dead trees, headstone rows |
| Frozen Wastes (Glacius) | snow, frosted pines, ice blocks |
| Ember Peaks (Pyraxis) | ash, basalt crags, lava |
| The Gleaming Rift (The Gleaming One) | violet glass, crystals, glowing fissures |

- A biome overrides spawns [USER] (§11), tiles, obstacles, POI rules, ambience, music and tint. Exclusive biomes hold no traders, quest givers, fountains, big chests, guarded shrines, clue sites or quest sites.

### Terrain

- TREE and ROCK [USER] block movement and sight; BUSH and WATER block movement only. Headstones, ice blocks and crystal shards are BUSH looks; lava and fissures are WATER looks: impassable, so harmless.
- Terrain is permanent in v1. POIs never block sight, except sight-blocking landmarks (the Old Watchstone).
- Blockers never cut the ground in two, so everything stays reachable; about 18 % of the land is obstacle or water.

### POIs per island

| POI | Std / Exp | Where |
|---|---|---|
| Traders | 4 / 6 | camp, R1, R2, R3 (Exp + 2 in R4) |
| Quest givers | 6 / 9 | camp, R1 ×2, R2 ×2, R3 (Exp R3 ×2, R4 ×2) |
| Fountains | 8 / 12 | camp, R1 ×2, R2 ×2, R3 ×3 (Exp + 4 in R4) |
| Chests (Pyraxis 36 / 60) | 24 / 40 | R1 6, R2 8, R3 10 (Exp 11), R4 15 |
| Big chests · guarded shrines · mimics | 2 / 4 · 6 / 9 · 3 / 5 | from R2 |

**The camp:** a campfire with the camp trader, the Hunter's Spring and Elder Maren; the hero starts just south of it, and no creature spawns within 6 cells.

### The boss's corner

- **Lair:** near the boss bearing, 38 cells from the center (Expert 55): a radius-5 clearing inside a rock wall with 2-3 gaps; the wall hides the boss until the hero reaches a gap. Pyraxis's 3 hoard chests lie in the clearing.
- **Structures** (3, Expert 4; Pyraxis none): one inside the exclusive region and one in each neighboring outer-ring region, 8-20 cells past its border (Expert adds one in R3 on the boss bearing); each outside one carries a radius-5 patch of the boss's biome.
- **Clue sites** (3, Expert 4): one per ring within ± 60° of the boss bearing, a breadcrumb trail toward the lair.

### Creatures

- Each region spawns density × open cells ÷ 100 roaming creatures (≈ 112 Standard), all unaware. Levels are depth-biased inside the ring band, so danger reads from the map, and a kind spawns only where the cell's depth level reaches its lowest level (L3 Rat Kings stay off R1's inner edge, L6 Ogre Brutes off R2's) [USER, 2026-12-01 balance pass].
- Hostile roaming non-Minion kinds roll the ring's champion chance (a layer on the kind's rank).
- Fixed creatures: a Living Armor per guarded shrine (provoked when its chest is opened), 2 guardians per structure, an Ogre Brute per big chest, mimics, quest champions, the boss.

### Generation

The same seed, boss and mode always build the same island. A build that fails validation is retried (up to 5 attempts), then re-seeded with seed + 1; the seed shown is the one that built it.

**Proposed by us — please review:** (1) Expert's boss region and lair in the new ring R4 (§20 Q2). (2) Boss structures outside the exclusive region too, with biome patches (§20 Q10). (3) Permanent terrain: fire burns nothing in v1 (§20 Q11). (4) Levels rising by ring and with depth inside it (kinds placed by depth level: you approved it in the M3a balance pass on 2026-12-01). (5) Guarded shrines, guarded big chests, mimics, roaming champions and region-discovery XP.

Full detail: [docs/gdd/10_world.md](gdd/10_world.md)

---

## 11. Creatures & AI

*Every creature is a monster the hero may attack; its disposition [USER] decides whether it hunts, fights back or flees. Creatures roam near home, alert their group and quit long chases WoW-style; v1 has 20 kinds, roaming champions and Illuminated variants.*

### Dispositions [USER]

| | Hostile | Passive | Timid | Skittish |
|---|---|---|---|---|
| Unprovoked | hunts once it notices the hero | never attacks first | never attacks first | flees when the hero comes within 4 |
| Provoked (hit, harmful effect, group alert, disturbed ward) | — | fights back | flees; bites when cornered | flees from within 7 |
| Leash | 14, or a ring inward of home's | 14, or a ring inward of home's | none | none |

- **Attacking.** Bumping a non-hostile creature attacks it without confirmation ("ATTACK · PROVOKES"; the tooltip names its disposition); targeting never auto-picks an unprovoked one. Monsters never hurt each other.
- **Group alert [NEW].** Noticing or provocation spreads to the group (spawn group, or a ward's guardians) within 8 cells; Timid and Skittish members flee. Passive group-mates joining in is a draft (§20 Q45).

### Home, perception and leash

| Rule | Value |
|---|---|
| Notice | aggro 7 in sight (Zombie 5; Red Wizard, Porcelain Marionette, Fire Imp 8), 2 through cover, or when hurt; forgets after 10 turns unseen |
| Roam [NEW] | within 6 of home (spawn cell; a summon shares its summoner's home), inside the home's ring, pausing 2-6 turns, away from POIs, chests, structures and hazards; Hostiles avoid R0 |
| Leash [NEW] | beyond 14 from home, or in a ring inward of its home's ring (the ring leash), an engaged creature evades: it forgets the hero and walks home immune ("EVADING"), so a retreat toward the camp sheds the outer rings' pursuers. The ring leash, ring-bound roaming and the shared summon home are the M3a balance pass's [USER, 2026-12-01 balance pass] |
| Recovery | evading or calm creatures heal 10 % Max HP a turn; never bosses, structures or tendrils |
| Bubble | only creatures within 24 of the hero act; chases left outside reset (not bosses or director hunters), so a Scroll of Recall ends them |
| Guards | shrine Living Armor (leash 6); 2 guardians per boss structure and an Ogre Brute per big chest (leash 8); opening the chest or hitting the structure provokes them |
| Fleeing [NEW] | steps to the free cell farthest from the hero, else is cornered (bites if adjacent); at equal speed only cornering, shooting or Charge catch it |
| Fighting | DD's behaviors plus NEW Brute (enrages at half HP if able) and Disguised |

### The v1 roster

| Kind | Disposition · AI | Rank | Levels | Found in (group) | Signature |
|---|---|---|---|---|---|
| Wild Boar (NEW) | Passive · Chaser | Standard | 1-8 | Meadow, Woods (1-3) | — |
| Stag (NEW) | Skittish | Minion | 1-19 | Meadow, Woods, Wastes (1-3) | Evasion 10 % |
| Pixie Flask | Skittish | Minion | 1-19 | Meadow, Woods | Flit (teleport up to 6); drops a potion |
| Coin Goblin | Timid | Minion | 1-19 | Meadow, Woods, Highlands | carries a Coin Sack |
| Giant Rat (NEW) | Hostile · Chaser | Minion | 1-19 | Meadow R1 (2-4) | — |
| Rat King | Hostile · Summoner | Standard | 3-19 | Meadow R1, Woods, Highlands, Rift | summons rats (max 4) |
| Skull Spider | Hostile · Skirmisher | Standard | 2-19 | Meadow R1, Woods, Wastes (1-2) | Throw Net, Venom Spit |
| Owlbear | Passive · Brute | Standard | 3-19 | Woods | enrages |
| Frost Owlbear | Passive · Brute | Strong | 9-20 | Wastes; obelisk guards | Cold, Chilled; enrages |
| Troglodyte Miner | Passive · Skirmisher | Standard | 5-19 | Highlands, Peaks, Rift (2-3) | Rock Throw |
| Miner Brute | Passive · Brute | Strong | 7-19 | same, + 0-2 Miners | Smash, Hurl Boulder |
| Living Armor | Passive · Brute | Strong | 5-19 | shrines | Armor 3, Guard 2 |
| Ogre Brute | Hostile · Brute | Strong | 6-19 | Woods R2+, Highlands, Wastes, Peaks; big chests | Slam; enrages |
| Shadow Wraith | Hostile · Lurker | Standard | 6-19 | Woods R2+, Necropolis | invisible until 2 cells; drains |
| Skeleton Spearman | Hostile · Brute | Standard | 1-20 | Necropolis (2-3) | reach 2 |
| Zombie | Hostile · Chaser | Standard | 1-20 | Necropolis, Rift (2-3) | tough, drains |
| Red Wizard | Hostile · Ranged caster | Standard | 6-19 | Highlands, Peaks, Rift | telegraphed 3×3 burst |
| Porcelain Marionette | Hostile · Ranged caster | Standard | 9-19 | Highlands R3, Necropolis, Wastes, Rift | Weakened, Slowed, darts |
| Fire Imp | Hostile · Teleporter | Standard | 5-20 | Peaks (1-3) | blinks in; Burn; Fire res 50 % |
| Mimic | Hostile · Disguised | Strong | 5-19 | chest cells | Tongue Lash pull |

Biomes set the spawns [USER]. A Standard island's ≈ 112 roamers are about 45 % Hostile (a third in R1, over half in R3), 35 % Passive, 20 % Timid or Skittish.

**Drops** (§9): rank gold (60 %) and gear (Standard 8 %, Strong 25 %), plus kind entries. Beasts almost always drop food [USER] (Raw Meat 90-95 %). Critters (Stag, Pixie Flask, Coin Goblin) drop no gold or gear.

### Champions [DD]

| Rule | Value |
|---|---|
| Who | leader of a Hostile non-Minion spawn group: Standard R2 4 %, R3 8 %; Expert 6 %, 10 %, R4 15 %; ≈ 2-3 per Standard island |
| Layer on the kind's rank | HP ×2, damage ×1.25, XP ×3 (Strong champion: ×4, ×1.5, ×6) |
| Powers | 1 (R2) or 2 (R3+), level-scaled: Vampiric, Thorny, Mighty, Stoneskin, Venomous, Frenzied |
| Identity | e.g. "Grishna the Thorned" (family name, first power's epithet); gold rim, aura, map ring |
| Loot | gold 60 % at ×3, one gear roll (70 % Rare, 25 % Epic, 5 % Legendary), plus kind entries |

### Illuminated variants [NEW]

Radiant Tendrils (§12) convert creatures: **+1 level, Max HP ×1.3, Hostile, Attack +2, Holy basic hits, Holy res +50 %, XP ×1.5, Radiant Shard 50 %**. Five kinds get new art, others a gold tint; converted critters fight as Chasers (§20 Q19). Bosses, structures, summons, champions and hidden lurkers or mimics never convert; the Rift's 3 (Expert 4) new-art creatures nearest the lair start converted.

### The mimic

3 (Expert 5) on chest cells, R2-R3 (Expert R2-R4), shown as a "Chest" everywhere; its lid twitches every 10 turns while the hero is within 3 (§20 Q20). Opening or hitting it reveals a Hostile Strong Brute (Armor 2) that acts at once; Tongue Lash pulls the hero 2 cells closer. Never a champion; pays Strong XP, guaranteed gold and a GUARDED gear roll.

### Other rules

Summons are Minions worth ×0.5 XP and nothing else. Every XP gain takes the hunt XP rate (×1.1 Standard, ×0.9625 Expert, §6). No respawns: only summoners and the WorldDirector add creatures.

**Proposed by us — please review:** (1) The leash and evade immunity (§20 Q17); you approved the ring leash, ring-bound roaming and the shared summon home in the M3a balance pass on 2026-12-01. (2) Every calm creature recovers 10 % a turn (§20 Q18). (3) Herd alerts within 8 cells (§20 Q45). (4) Fleeing critters never tire (§20 Q16). (5) Roaming champions. (6) No respawns.

Full detail: [docs/gdd/11_creatures.md](gdd/11_creatures.md)

---

## 12. Bosses

*Four hand-made bosses, level 15 (Expert 20), each fought in two phases with a few telegraphed signature skills. Each one rewrites the island with its own map rules [USER], hides its lair behind Lair Intel [USER] and escalates every stage.*

### The four hunts

| | Morvath, the Lich King | Glacius, the Rimeback | Pyraxis, the Hoard Tyrant | The Gleaming One |
|---|---|---|---|---|
| Color | teal-blue #3BA7B5 | frost cyan #8FE6FF | ember orange #FF7A1F | gold #F7D25C, violet #9A6BFF |
| Style · exclusive biome | SWARM · Necropolis | FORTRESS · Frozen Wastes | GREED · Ember Peaks | SPREAD · Gleaming Rift |
| Gate · structures (Expert 4) | none · 3 optional Cursed Graveyards | invulnerable until its 3 Frost Obelisks fall | none · no structures: the Dragon's Hoard | absent until its 3 Anchor Eyes fall |
| Escalation | Undead Rising waves | Hardened Scales | Greed raids, scorched fountains | Radiant Tendrils convert creatures |
| Max HP L15 (L20) | 967 (1,264) | 484 (632) | 1,286 (1,681) | 967 (1,264) |

### Shared rules

- **Level gap.** A hero at L12-15 (Expert 17-20) fights without one; each level below cuts the hero's hits by 10 % and raises the boss's by 10 %. The hunt XP rate brings the hero to about L12-13 (Expert L19-20).
- **Boss rank [NEW]:** standard HP × 6 × a per-boss health multiplier, damage ×2.0: one boss hit is 27.7 at L15 (34.7 at L20). No XP or drops: its death ends the hunt.
- Immune to Stunned, pushes and conversion. **Damage persists** all hunt (only its own drain heals it). The **leash** is its exclusive region.
- **Telegraphs [NEW]:** Frost Breath, Flame Breath, Cataclysm and Blinding Gaze wind up for one turn, hit harder than DD's (bases 12-14) and leave the hero one action to sidestep, brace, drink or kill.
- **Phase 2** begins at ≤ 50 % Max HP and never reverts.
- **Death** ends the hunt at once, and everything the boss brought crumbles.
- **The WorldDirector [NEW]** runs each boss's escalation once a round, map-wide (Expert periods ×0.8). Its hunters (Morvath's undead from stage 4, Pyraxis raiding or Wrathful) have no leash and move even outside the activity bubble.

### Structures and gates [NEW]

- **Structures:** immobile Strong monsters at level 13 (Expert 15 or 19) with 4 × standard HP (573 at L13), Armor 2, a radius-2 aura and 2 guardians that join in when it is hit. They block movement, not sight, and never heal. Destroying one pays Strong-kill XP, 2 × Strong-kill gold, an ELITE roll and **+1 Lair Intel**.
- **None** (Morvath, Pyraxis): fight any time.
- **Invulnerable until** (Glacius): every hit, damage over time included, is canceled ("WARDED") and harmful conditions are refused, until the last obelisk falls ("Glacius is vulnerable!").
- **Absent until** (The Gleaming One): not spawned, though its tendrils spread. When the last Eye falls it manifests at its lair and Lair Intel becomes 3.

### Lair Intel

The lair starts hidden and clues reveal it [USER]. Intel runs 0-3 and never drops; any 3 sources reveal the lair, so the player picks the price: gold, a detour, a quest or a fight. Standard pace: Intel 1, 2 and 3 by about turn 150, 350 and 550.

| Intel | Added to the maps |
|---|---|
| 1 | the exclusive region's outline and name |
| 2 | a "?" circle (radius 4, center offset ≤ 3) around each unseen structure. Pyraxis: one radius-10 circle around the hoard (offset ≤ 6). The Gleaming One: also every living director tendril, shown exactly |
| 3 | the lair, exact; [NEW] the boss's Inspect page |

- **Sources, +1 each (Standard / Expert):** rumors 4 / 6 (40 g), clue sites 3 / 4 (1 turn), clue quests 2 / 2, boss structures 3 / 4, Pyraxis raids survived 2 / 3.
- Entering the exclusive biome or seeing a structure sets Intel to at least 1; seeing a structure, a hoard chest or the lair always marks it.

### Morvath, the Lich King [USER: undead spreading over the map]

- **Cursed Graveyards** (optional; Weakened aura; guarded by a Skeleton Spearman and a Zombie): each one standing adds +1 undead to every wave, raises 3 undead when Morvath enters phase 2 and, in Expert, keeps Undying alive.
- **Undead Rising:** waves rise out of sight 14-30 cells from the hero, never in R0: 2 Skeleton Spearmen per Zombie, every 5th a Shadow Wraith from stage 3; XP ×0.5, half gold. They pause while Morvath is engaged and from stage 4 **hunt** the hero (at most 6 at once). The hunt cap, the periods, the sizes and the level offsets are the M3a balance pass's [USER, 2026-12-01 balance pass].

| Stage | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|
| Wave every (Expert) | 60 (48) | 50 (40) | 45 (36) | 45 (36) | 40 (32) | 40 (32) |
| Wave size · live cap | 2 · 28 | 3 · 36 | 3 · 44 | 3 · 52 | 4 · 60 | 5 · 68 |
| Level vs. the cell (max 14, Expert 19) | −1 | 0 | 0 | +1 | +1 | +2 |

- **Kit:** Necrotic Bolt (range 6, never point-blank: 27.7 Shadow, drains 50 %) · Grave Step (blinks beside the hero; §20 Q23) · Dark Ascension (Might ×6 on his claw) · Raise Skeletons (2, up to 4) · Grave Touch (basic: 16.6; 30.5 at Might 5). Poison and Shadow immune, Cold 0.5, Holy −0.5.
- **Phase 2 "Lord of the Dead":** Dark Blast (3×3, 24.9), faster raises, 3 undead from each standing graveyard. **Expert "Undying":** once, the first killing blow while any graveyard stands leaves him at 50 % (632).

### Glacius, the Rimeback [USER: the Armored Lizard]

- **Frost Obelisks** (Chilled aura; 2 Frost Owlbear guards, Passive and Strong; whether hitting one provokes both: §20 Q45).
- **Body:** health ×0.5, Armor 10 (50 %), Thorny 2, Cold 1, Fire −0.3. **Hardened Scales** raise its Guard from 3 to 8 over the stages, so Burn and Poison ticks are mostly blocked. **Cold Presence** (radius 3, always on): Chilled ×1 a turn, and 3 Cold a turn to adjacent hostiles. Woken while warded, it hunts anyway.
- **Kit:** Frost Breath (cone 3, windup: 36.0 Cold, Chilled ×2) · Glacial Grip (range 5: 19.4 Cold, Chilled ×3) · Tail Sweep (NEW: 16.6 around it, push 2) · Glaciate (NEW: Guard +5, fading) · Rimefang (basic: 22.2 Cold).
- **Phase 2 "Shatterscale":** Armor 5; Cold Presence radius 4 and 6 Cold; faster breath. **Expert "Rime Shell":** at ≤ 66 % and ≤ 33 % it is shelled for 3 turns (every hit canceled) and summons 2 Frost Owlbears.

### Pyraxis, the Hoard Tyrant [USER: the Red Dragon as the Hoard Dragon]

- **Extra chests and gold [USER]:** chests ×1.5 map-wide (36, Expert 60); found gold ×1.25.
- **The Dragon's Hoard:** 3 rich hoard chests 2-4 cells from the sleeping dragon; opening one wakes it: bait for a lair fight on your terms.
- **Greed [USER]:** +1 per chest opened (not mimics), +3 per hoard chest; it never drops. Raids at Greed 8, 16 and 24 (Expert also 32); the last is the **final raid**.
- **Asleep** (Passive) until hit, a hoard chest opens within 6 cells, or stage 5; then **awake** (aggro 16 in the Ember Peaks). The final raid makes it **Wrathful**: full power, no leash, to the death.
- **Raids [USER]:** at least 40 turns apart; the final raid waits for stage 5. After a 5-turn warning it lands 2-4 cells from the hero and fights 15 turns or until it loses 25 % Max HP (322, Expert 420), at hero level + 2 (at most 15, Expert 20) with ×0.6 damage and no imps; then it flies home (damage persists, +1 Lair Intel).
- **Scorch:** from stage 5, every 60 turns (Expert 48), it dries the known fountain nearest the hero for good, the camp's last. The Scroll of Recall never targets a scorched fountain.
- **Kit [USER: fire breath, burning ground]:** Flame Breath (cone 3, windup: 38.8 Fire, Burn ×2) · Cataclysm (5×5, windup: 33.3 Fire) · Hellfire Ground (3×3 burning ground, 16.6 a tick for 4 turns) · Summon Imps (2 Fire Imps; not in raids) · Wing Buffet (NEW: 16.6, push 2) · Talon Rake (basic: 24.9; Enraged 36.0). Fire res 1 (Kindling caps it at 0.5), Cold −0.3.
- **Phase 2 "Molten":** Fire res 1 → 0, Frenzy (+4 Attack), faster breath and Hellfire, no imps. **Expert:** 4 raids; each hoard chest guarded by 2 Fire Imps.

### The Gleaming One [USER: the Eldritch Sun]

- **Anchor Eyes** (6 Holy aura; guarded by 2 Illuminated Troglodyte Miners).
- **Radiant Tendrils [NEW]:** immobile Sentries (143 HP at L13; a range-2 lash for 10.5 Holy), placed out of sight near prey, never in R0: 2 at turn 0 and +2 a stage, at most 12 (Expert 3, +3, cap 16); cut ones return next stage. Every 5 turns (Expert 4) each turns the nearest creature within 3 (4 from stage 5) into its **Illuminated** variant (§11), for good; never bosses, summons, champions or anything in R0.
- **Radiance [NEW]:** once manifested, it takes 4 % less damage per living tendril, at most 16 % (Expert 24 %).
- **Kit:** Sprout Tendril (NEW: a 64-HP tendril 2 cells from the hero, up to 3) · Doom (Vulnerable ×4 + Weakened ×2) · Blinding Gaze (NEW: line 6, windup: 36.0 Holy) · Annihilating Orb (33.3 Shadow) · Tendril Step (NEW: blinks to a tendril near the hero) · Coiling Lash (basic: 22.2). Holy immune, Shadow 0.5.
- **Phase 2 "Unblinking":** faster Gaze and sprouts (up to 4). **Expert:** 4 Anchor Eyes; conversion radius 4 from the start.

### Matchups and fight length

Target: **15-25 rounds** from the first blow, for a hero at L12-13 (Expert L19-20) with on-level gear, who takes ≈ 18-25 a round when trading blows. The Ranger out-damages the other two (§20 Q46).

| Expected rounds · matchup | Warden | Ranger | Pyromancer |
|---|---|---|---|
| Morvath | 23 · Recommended | 17 · neutral | 25 · Recommended |
| Glacius | 21 · **Hard** | 15 · Recommended | 13 · Recommended (best) |
| Pyraxis, from 75 % after a raid | 23 · Recommended | 16 · Recommended | 31 · **Hard** (16 from 50 %) |
| The Gleaming One, Radiance 16 % | 25 · neutral | 19 · Recommended | 26 · Recommended |

Health Potions per fight: Warden 2-3, Ranger 1-2, Pyromancer 3-5 plus a Mana Tonic. At L15 fights run ≈ 10-15 % shorter; on Expert (boss HP ×1.31, hits ×1.25) 0-15 % shorter (Expert ability ranks: §20 Q44).

**Proposed by us — please review:** (1) One-turn telegraphs (§20 Q9). (2) Two phases per boss, including Pyraxis's Molten phase at Fire res 0 (§20 Q6). (3) Hero-scaled raids; the final raid waits for stage 5 (§20 Q21). (4) Undead hunting from stage 4: you approved 6 at most, the slower, smaller waves and the lower level offsets in the M3a balance pass on 2026-12-01 (§20 Q22). (5) Radiance capped at 16 % (Expert 24 %). (6) A 15-25-round fight target; Glacius at health ×0.5 (§20 Q24). (7) The names Morvath, Glacius, Pyraxis and The Gleaming One for your Lich King, Armored Lizard, Red Dragon and Eldritch Sun. (8) The gates: Glacius invulnerable until its 3 Frost Obelisks fall, The Gleaming One absent until its 3 Anchor Eyes fall; Morvath's graveyards optional. (9) Pyraxis scorching the known fountain nearest you from stage 5.

Full detail: [docs/gdd/12_bosses.md](gdd/12_bosses.md)

---

## 13. NPCs, Quests, Traders & Fountains

*Every friendly thing on the island is a POI built on DD's encounter props and Market: quest givers offer WoW-style quests [USER], traders run a store panel [USER], fountains [USER] refill the hero, and clue sites (our addition) point toward the hidden lair [USER].*

### Using a POI

- A trader's panel costs 1 turn to open (reopening while still adjacent is free); buying, selling, buyback and the rumor are then free. Other POI windows open free; Accept, Complete, Drink and Inspect cost 1 turn each.
- POIs are invulnerable props used from an adjacent cell. They block movement but never sight, except sight-blocking landmarks (the Old Watchstone).
- Clicking a distant POI travels next to it and opens its window (a trader's for 1 turn); Shift+click only travels.
- **The campfire** shows a camp summary and is a Recall destination; resting within 2 cells restores 2 % Max HP per round. No sanctuary: R0 has no Hostile spawns, and leashes do the rest.

### Quests

| Giver | Quests |
|---|---|
| Elder Maren (camp) | Meat for the Camp (collect 5 Raw Meat) · The Elder's Fear (clue: scout the Old Watchstone) |
| Huntmaster (R1+) | Thin the Owlbears (kill 3) · The Rat King's Court (kill 2) · The Missing Scout (clue: find Tamsin's Camp) · The Marked Beast (clue, R2+: slay a champion) |
| Old Miner (R2+) | Rats in the Deep (kill 8 vermin) · Ore for the Forge (collect 4 Iron Ore) · The Brute of Stonebarrow (slay a Miner Brute champion) |
| Priestess (R1+) | Goblin Purses (collect 2 unopened Coin Sacks [USER, 2026-12-01 balance pass]) · Bottled Mischief (kill 2 Pixie Flasks) · Proof of the Shadow (clue, R2+: collect 3 boss relics) |

- 6 quests per island (Expert 9), one per giver, exactly 2 of them clue quests (+1 Lair Intel at turn-in).
- Accept (1 turn) → ACTIVE ⇄ READY → Complete (1 turn). No failure, no abandon, no cap on active quests.
- SLAY champions spawn at their site on Accept; SCOUT completes within 2 cells with line of sight.
- Quest items drop only while needed, cannot be sold and vanish at turn-in.

### Quest rewards

| Giver's ring | XP: base → granted, Std / Exp | Gold | Item level (≤ hero level + 2) |
|---|---|---|---|
| Camp, R1 | 42 → 46 / 40 | 48 | 5 |
| R2 | 54 → 59 / 52 | 60 | 9 / 10 |
| R3 | 66 → 73 / 64 | 72 | 13 / 15 |
| R4 (Expert) | 90 → 87 | 90 | 19 |

- Base = 6 × K XP (§6's unit) and 6 kills' gold at the ring's middle level; XP then takes the hunt XP rate (×1.1, Expert ×0.9625). Hunter's Gamble (×1.1) applies last; Gold Find does not.
- Item: Rare+ (0/0/70/25/5) or a choice of 3 for different slots (0/0/85/15/0), the first from the character's favored types.
- Six Standard quests pay 329 XP (300 before the hunt XP rate) and 336 gold, before the Gamble.

### Traders

Traders (Marta, Bertil, Lisbet, Anselm, Hedda, Jory) show their stock beside the 30-slot bag [USER].

| Stock | Price |
|---|---|
| 6 gear wares | value × 125 % × 90-110 % |
| 5 Health Potions | 12 g |
| 3 Mana/Energy Tonics | 14 g |
| 10 Bread | 3 g |
| 2 Scrolls of Recall | 18 g |
| 1 Respec Potion | 60 g |
| 1 rumor (+1 Lair Intel) | 40 g |

- Esc closes the window, not the session; walking away ends it.
- Gear: chest rarity weights (45/35/17/3/0), 2 wares of the character's favored types, item level from the trader's ring band (≤ hero level + 2).
- Selling pays 40 % of value (valuables 100 %); this visit's sales can be bought back.
- Each stage change restocks 2 gear slots per trader and refills supplies; the rumor (only while Lair Intel is below 3) never restocks.

### Fountains

- Drink (1 turn): HP and Mana/Energy to max, harmful conditions removed, Second Wind recharged; then 150 turns of cooling. Refused (no turn) when already whole.
- Pyraxis scorches the known fountain nearest the hero from stage 5, then every 60 turns (Expert 48), for good; the camp's Hunter's Spring goes last. The Scroll of Recall never targets a scorched fountain.

### Clue sites

Inspect (1 turn, once): +1 Lair Intel (while below 3), a story line and K XP (§6's unit) at the ring's low level (hunt XP rate applied).

| Boss | R1 | R2 | R3 | Expert 4th |
|---|---|---|---|---|
| Morvath | Desecrated Shrine | Open Grave | Bone Cairn | Shattered Phylactery |
| Glacius | Frozen Caravan | Shattered Ice Totem | Frost-bitten Corpse | Shed Rime Scale |
| Pyraxis | Scorched Wagon | Melted Coins | Burnt Watchtower | Charred Knight |
| The Gleaming One | Glowing Fissure | Fallen Star | Mind-touched Hermit | Gilded Idol |

**Proposed by us — please review:** (1) Trading: 1 turn to open, then free; buy at 125 %, sell at 40 %, rumors 40 g (§20 Q27). (2) A 12-quest pool, 6 per hunt (Expert 9: §20 Q28). (3) Rewards worth 6 × K XP and 6 kills' gold plus a Rare+ item or a choice of 3; no failure. (4) Fountains also cleanse and recharge Second Wind; 150-turn cooldown. (5) No camp sanctuary (§20 Q29).

Full detail: [docs/gdd/13_pois_quests.md](gdd/13_pois_quests.md)

---

## 14. World Map & Exploration

*The island starts hidden and is remembered as the hero explores it. The World Map (M) is the WoW-like revealing map with boss highlights [USER].*

### Memory

| What | On the maps |
|---|---|
| Island silhouette (land vs sea) | from turn 0 |
| Explored cells | forever |
| Region names | from the first entry (the boss's region also at Lair Intel 1) |
| POIs, chests, item piles, structures, the lair | once seen or mapped, at the last known state |
| Creatures, the boss included | only while in view |

### The World Map (M)

- Free to open: a modal over the map area (the sidebar stays visible), with three zoom steps (whole island, ×2, ×4).
- **Click** travels there and sets the flag, and on a marker performs its arrival act (a trader opens for 1 turn); **Shift+click** travels only; a click in fog walks to the edge of the known map. Hover counts the steps (corruption turns).
- **Filters** with jump keys: The Hunt (H), Quests (Q), Traders (T), Fountains (F), Chests & loot (C), Regions (R).
- **Recall:** a Scroll of Recall opens the map to pick the Hunter's Camp or any discovered fountain that is not scorched (1 turn; Esc cancels for free).

### Markers

12 × 12 pixel-art icons. Quest givers show ! offered, … accepted, ? ready (clue quests in the boss color); fountains show ready, cooling or scorched; traders get a "new wares" dot after restocks; chests stay until opened (a mimic looks like one). Creatures are dots (red threats, gold-ringed champions, muted non-hostiles); the boss is a crowned skull.

### The Hunt and Lair Intel

The lair is hidden and revealed through clues [USER]. Everything that helps against the boss (structures, clue sites, clue quests, Intel circles, the lair) joins The Hunt category [NEW]: drawn in the boss's color (§12), pulsing while it matters, pinging when new.

| Lair Intel | Added to the maps |
|---|---|
| 1 | the boss region's dashed outline and name |
| 2 | a "?" circle (radius 4, center offset ≤ 3) per structure not yet found; Pyraxis: one radius-10 circle around the Dragon's Hoard (offset ≤ 6); The Gleaming One: also every living director tendril |
| 3 | the lair's exact icon |

Seeing or mapping a structure, a hoard chest or the lair marks it exactly at any Intel. The first step into the boss's region or onto a boss-biome patch, or the first sight of a structure, sets Intel to at least 1.

### Minimap and Magic Mapping

- **Minimap:** a 28 × 28-cell window in the sidebar, following the hero; a click travels.
- **Scroll of Magic Mapping** (1 turn): maps radius 20 (1,257 cells, ≈ 19 % of the Standard island), static things included; never creatures, item piles, a mimic's identity or region names.

**Proposed by us — please review:** (1) The island silhouette from turn 0. (2) The Intel 2 circles (radius 4; Pyraxis radius 10). (3) Free Intel 1 from reaching the boss's land or seeing a structure. (4) No last-seen marks for creatures or the boss (§20 Q14). (5) Magic Mapping also reveals structures and the lair (§20 Q15).

Full detail: [docs/gdd/14_world_map.md](gdd/14_world_map.md)

---

## 15. UI & UX

*Boss Extermination keeps DailyDungeon's pixel UI framework (960 × 540 canvas, docked windows, anchored tooltips, full keyboard and mouse parity) and its right sidebar [USER]; the 128-px world is drawn beside it at zoom 0.5.*

### Canvas and art

- Integer scale, even factors preferred: 1080p and 1440p ×2, 4K ×4; minimum 800 × 450. Bigger windows show more world and log, never bigger widgets.
- Content art appears only at 128, 64 or 32 px (texel-exact); 32-px icons are baked from the 128-px art at 64 texels.
- Boss-related fills, chips and markers use the current boss's color (§12). Dispositions always pair a color with a word: Hostile red, Passive amber, Timid and Skittish green.

### The sidebar

Top to bottom: the **Hunt band** [NEW] (corruption bar "CORRUPTION 412/1200 · STAGE 3/6" with stage ticks, 75 / 90 % notches and a cost ghost "412 » 435" while travel or rest is previewed; boss tracker; character, region, gold and turn; minimap), HP, Mana or Energy, XP, condition chips, hotbar 9 + Wait, caption or cast panel, In view (stripes in color *and* pattern, threat chips "ATK 9"), log, and BAG I · STATS C · SKILL S · QUEST L · MAP M · MENU ESC.

**Boss tracker [USER, M2 review]:** the boss chip, its short name and the gate chip below it, nothing else. Hovering it lists Lair Intel and every counter the boss has (a list of any length; Expert Hunts count to 4 structures). The World Map's HUNT block shows the same in full.

| Boss | Gate chip | Counter |
|---|---|---|
| Morvath | UNSEEN → AWAKE | graveyards destroyed 0/3 |
| Glacius | WARDED → OPEN | obelisks destroyed 1/3 |
| Pyraxis | ASLEEP → RAID → AWAKE → WRATH | Greed / next raid, 9/16 |
| The Gleaming One | ABSENT → RISEN | Anchor Eyes destroyed 2/3 |

### Map-area HUD

- **Quest tracker** [NEW], top-left: the Hunt objective ("◆ Shatter the Frost Obelisks 1/3"), then ≤ 3 quests, READY first.
- **Boss bar** [NEW], top-center while the boss is in view, noticed the hero within 10 turns, or raids: HP, WARDED / GUARD / ASLEEP chips, phase ticks.
- **Feature chip**, bottom-center ("[E] Trade with Marta", "Raid in 3 turns"); with several props in reach, E outlines them and asks for a direction.
- ≤ 3 toasts (new **hunt** kind), ≤ 6 edge arrows (the boss's first), one banner at a time by priority: endings, boss, corruption, structures, regions, "THE HUNT BEGINS".

### Windows

Docked right: the Character window (BAG I, STATS C, SKILLS S, plus TRADE at a trader). Docked left: Inspect (V), the Quest Log (L) [NEW], Messages (P). The World Map (M) and POI dialogs [NEW] take all input yet keep tooltips.

- **BAG:** a 10-slot paperdoll and the 30-slot bag as a 6 × 5 grid [USER]; items above hero level + 2 are refused for free.
- **STATS:** **Auto-assign points** on by default, with a manual toggle [USER].
- **SKILLS:** the whole kit; locked rows dimmed, "Unlocks at level 9 — 2 levels to go".
- **TRADE** (the store panel [USER]): opening the panel takes 1 turn; then buying, selling, buyback and reopening while adjacent are free. Esc closes the window, not the session, which ends when a round ends with the hero not adjacent. Beside the bag: 6 wares, supplies, the rumor (40 g, +1 Lair Intel), ≤ 10 buyback slots.
- **Inspect** adds BOSS, BEHAVIOR and REWARD sections; POI dialogs mark 1-turn buttons "1 TURN".

### Tooltips

Anchored to the owner, **never the pointer**; 0.40-s delay, DH's pop (§16), Shift compares. New lines: a creature's disposition ("Passive: fights back if attacked.") and drops; a boss's gate, Lair Intel and stage; an item's level requirement; what a click on a POI does, from afar too ("GO THERE AND TRADE (1 TURN ON ARRIVAL)"; Shift+click only travels). XP shows as granted, after the hunt XP rate (×1.1 Standard, ×0.9625 Expert).

### Input and settings

Esc closes the topmost thing, else opens Pause. New settings: Quest tracker, Creature plates (On / Threats only / Off), Confirm long rests, Auto-pickup. Accessibility: every key rebindable but Esc and F1; real time never moves the clock; Reduce flashing; color never the only signal; hold-to-confirm on Abandon and Quit.

### Mockups (next milestone)

27 required screens at 960 × 540 ×2, the title as text (until a logo is supplied), drawn from three shared scenarios: a Warden vs Glacius at turn 412, a Ranger in Pyraxis's raid, a Pyromancer losing to corruption.

Open: §20 Q44 (Expert ability ranks would add a rank chip to SKILLS).

**Proposed by us — please review:** (1) The quest tracker in the map area, not the sidebar (§20 Q30). (2) A boss HP bar while the boss is engaged (§20 Q31). (3) The store panel as a TRADE tab of the Character window. (4) Icons baked at 64 texels, drawn at 32 px (§20 Q32). (5) Creature plates on by default (§20 Q33).

Full detail: [docs/gdd/15_ui.md](gdd/15_ui.md)

---

## 16. Game Feel & Juice

*Boss Extermination replays DailyDungeon's combat feedback scaled to 128-px cells and adds DyingHero's hover springs [USER] with DH's exact values. Effects are presentation only: they never change a rule or wait for input.*

### Rules

World distances, sizes and speeds are DD's ×4 in world px (×2 on the canvas); times never change. A key or click finishes any skippable sequence. Off switches: Interface motion, Screen shake, Hit pause, Particles, Blood, Reduce flashing.

### DH hover springs [USER]

| Element | Response |
|---|---|
| World entity | tilts toward the cursor (6.2°) and squashes (0.874), settling in ≈ 0.6 s; bosses ×1.5; trees, rocks and bushes ×0.5 (tier 2) |
| Slot icon · card or button | grows to 1.2 (slots overshoot to 1.275, twisting 3.1°) · a press dips to 0.78 |
| Tooltip | pops to 1.126 from its anchor-facing edge |
| Run start | intro zoom from 2× the view; the sidebar slides in and slams to a stop |

Hovering never kicks the hero; Calm halves the kicks, Off shows DD's 1-px outline.

### Menu motion [USER]

Your direction: fancy menu transitions, full of animation, on springs like DyingHero's menus. All of it is tier 1, and the M2 mockups show it moving.

| Moment | Motion |
|---|---|
| Scene change | **The Hunter's Curtain**: DH's three-layer slide wipe in the theme's colors with stepped pixel edges, covering in 0.6 s and lifting in 0.25 s; while held, an emblem springs in (the title, or the boss portrait over "Raising the island…") |
| Menu screen swap | DH's panel swap: going deeper, the old panel flies up and the new one springs up from below (≈ 23 % overshoot); Back mirrors it. Header, cards and buttons then land one after another with pops and wobbles |
| Choosing | the chosen boss card flies into Character Selection's boss chip while the others tumble away; the chosen hero card flies to the center as the curtain sweeps in |
| Main Menu | title letters fly in from random directions (DH's typewriter), then the panel and buttons spring up (DH); idle letter bob, campfire embers |
| Buttons · cards · tabs | every button springs to 1.1 with a tilt, cards to 1.2; presses give a short, firm 5 % dip [USER, M2 review]; detail panels refresh with a small rise and fade, never scaling; Run Summary tab pages slide in from the new tab's side |
| Pause · Settings · Help · confirmations | DH's popup: rises with an overhead ease (no scale pop), sinks out; Settings and Help contents are static: nothing inside springs and tabs switch instantly [USER, M2 review] |
| Run Summary | blocks slide in one after another, then the result stamp slams down |

**Only cards, buttons, slots, icons, chips and the result stamp scale [USER, M2 review];** information panels move by offset and fade, and tooltips keep their small pop. In-run game windows keep DD's fast motion. Calm shortens and damps all of it; Off cuts.

### Combat

| Feedback | Value |
|---|---|
| Hit-stop | hit 2 frames, crit 4, kill 6, hero death 18; boss hit 4 [NEW] |
| Shake | trauma 0.30 hit, 0.65 crit or boss hit, 0.75 boss entrance, 0.90 death; max 4 (Gentle) / 8 (Full) canvas px |
| **Hit squash** [DH] | the sprite narrows to 63 % width, back by 0.13 s; half for hits under 10 % of Max HP; none on ticks or WARDED hits |
| Ward hit [NEW] | no number or squash: a boss-color ring ripples, "WARDED" |
| Telegraph [NEW] | locked cells pulse in the boss color; "!" over the caster |
| Death | "+N XP" as granted; remains fade after 20 turns or once 40 exist |

### Loot and progress

- **Chests** sparkle in the best item's rarity color; a **mimic**'s lid lifts every 10 turns while the hero is within 3 cells and sees it.
- **Piles** glow by rarity (Legendary: a 192-world-px beam); a first Rare+ sight chimes and stops travel.
- **Level-up:** a golden pillar and "Level 8!"; nothing pauses or refills. **Ability unlock:** the icon flies to its hotbar slot; toast "You learned Charge! — slot 2".

### Corruption

- **Each stage:** banner "STAGE 3 OF 6" + stage line + "800 turns left"; the tint moves 5 % toward the boss color; a low gong; a new layer of the boss's 6-layer music.
- **75 % / 90 %:** "THE WORLD DARKENS" / "THE END IS NEAR" with a bell toll (twice at 90 %); from 90 % the **corruption vignette** stays.

### Boss moments

- **Random reveal** (hunt start, ≈ 1.5 s): a Random boss [USER] is revealed by a card flip before the intro zoom.
- **First sight:** travel stops; hit-stop; banner "BOSS" / name / "Lv 15 · WARDED"; roar; trauma 0.75; the boss bar slides in.
- **Pyraxis's raids** (the Hoard Dragon [USER]): "PYRAXIS IS COMING" / "It lands in 5 turns.", a winged shadow each warning turn, a landing dropping 72 world px; the Wrathful final raid never leaves.
- Structures shatter into 24 shards; Glacius's ward bursts; The Gleaming One manifests in a light column.

### Endings

- **Victory:** **the corruption tint washes away**; "GLACIUS FALLS" · "The thaw begins."; the bar drains while "237 turns to spare" counts up.
- **Died:** "YOU DIED" and the cause. **Corrupted:** the world turns fully boss-colored, three bell tolls, the boss portrait rises; then "THE WORLD IS CORRUPTED", its loss line and "Too late! The world is already lost."

### Prototype tiers

**1:** replay feedback, hover springs on entities and UI, menu motion and the Hunter's Curtain [USER], loot, level-up, stage and boss moments, endings, cues. **2:** obstacle springs, Pyraxis's raid shadow and landing, the Random flip, music layers, blood, remains fading. **3:** light pass, weather.

**Proposed by us — please review:** (1) Hit squash on every hit (§20 Q35). (2) Trees and rocks springing, tier 2 (§20 Q36). (3) Blood in tier 2 (§20 Q37). (4) Remains fading after 20 turns or once 40 exist. (5) Corruption feel: a music layer per stage and a lasting vignette from 90 %.

Full detail: [docs/gdd/16_feel.md](gdd/16_feel.md)

---

## 17. Art & Audio Direction

*Every cell occupant is 128-px pixel art [USER] matching the 30 existing sprites; new art comes from PixelLab [USER], the UI skin and sound engine from DailyDungeon. New: plates showing disposition and rank, and boss music layered by corruption stage.*

### Sprite rules

- **128 × 128 px**, front three-quarter view, top-left light, one static frame, no baked shadow. Bosses stay one cell; rank never shows through size.
- 1-px selective outlines; the three characters keep a full near-black outline.
- UI art: 128 canvas px on selection cards, 64 in tooltips, 32 in slots as a baked 64-texel icon (the answer to §20 Q32).

### Reading the board

A ring **plate** sits under every creature, the hero and each boss structure (DH's rank frames, redrawn):

| Plate | Means |
|---|---|
| Red, amber, green | Hostile or provoked, Passive, Timid or Skittish |
| Bone white; dashed boss color | the hero; boss structures |
| Dotted, single, double rim | Minion, Standard, Strong |
| Boss-size rim plus ki aura | the boss |

Champions keep their kind's plate and add a gold tint, rim and aura. Lurkers, disguised mimics, POIs and piles get none. **Reserved colors:** Morvath #3BA7B5, Glacius #8FE6FF, Pyraxis #FF7A1F, The Gleaming One gold #F7D25C and violet #9A6BFF, plus the rarity, disposition and element colors.

### Assets

The 30 existing sprites cover 17 creatures, 5 Illuminated variants, 2 potions, 2 chests and the 4 bosses. Fixes: a brass-trimmed big chest, and a cobalt Tonic that no longer reads as a Health Potion (§20 Q34).

**143 new PixelLab drawings** (Standard v1): 3 characters, 3 creatures (Wild Boar, Stag, Giant Rat), 5 NPCs, 6 props, 12 clue sites (Expert +4), 5 boss structures, 42 terrain tiles, 27 gear (6 Legendaries), 15 consumables and loot, 18 ability symbols, a card back and 6 ground effects. Plus 29 derived variants and 58 small hand-pixeled images. **The logo is not a PixelLab asset [USER]:** until one is supplied, the title is set in Doto with DD's logo shine.

### UI, VFX and animation

- **UI theme [USER]: Kelp & Coral**, BE's own in place of DD's Torchlit Stone skin and fonts: green deep-water panels with a light speckled texture, thin rounded frames with a faint glow, coral-red highlights and mint titles; fonts Doto (titles) and Handjet (text). Meaning colors (rarity, disposition, boss, danger) are unchanged. The Main Menu shows the Hunter's Camp at night.
- Tweens, DH springs [USER], facing flips and idle bobs animate the static art. Remains fade after 20 turns, or once 40 exist.
- Biome weather (juice tier 3, §16); a storm per boss (Morvath teal lightning, Glacius snow squalls, Pyraxis ash fall, The Gleaming One an aurora). Outdoor daylight, no torchlight in v1.

### Audio

- DD's engine and 81 retro synth sounds, plus about 48 new synth cues; PixelLab only as a fallback (§20 Q38).
- **Music:** one 84-BPM grid in D. The biome plays the bed; stages 2-6 each add a boss layer, the bed's melody drops at stage 5, and battle drums join while the boss is engaged (31 new stems). Boss modes (§20 Q39): Morvath D Phrygian, Glacius D Lydian, Pyraxis D Phrygian dominant, The Gleaming One D whole-tone.
- Ambience per biome; boss roars and cues duck the music −9 dB.

**Proposed by us — please review:** (1) Disposition-and-rank plates under every creature (§20 Q33). (2) Selective outlines, full ones only on the characters. (3) Brass big chest, cobalt Tonic (§20 Q34). (4) 64-texel icons at 32 canvas px (§20 Q32). (5) Chip music layered by stage, in the proposed modes (§20 Q38, Q39).

Full detail: [docs/gdd/17_art_audio.md](gdd/17_art_audio.md)

---

## 18. Technical Design

*A new Godot 4.7.2 GDScript project on DailyDungeon's architecture: a deterministic core resolves each round and the view replays it. About half of DD's core ports as-is or lightly adapted; an open-world layer is added.*

### Engine and platform

| Setting | Value |
|---|---|
| Engine | Godot 4.7.2, GDScript, GL Compatibility renderer (as DD) |
| Screen | DD's 960 × 540 canvas, integer scaling; 128-px cells at zoom 0.5, pixel-exact at 1080p |
| Saved data | settings only: no mid-run save [USER], no profile |
| Builds | Windows x86_64 and ARM64 (§20 Q40) |

### Core rules

- **Rounds:** the hero acts, then the creatures within 24 cells (the activity bubble), then the WorldDirector; the close updates sight, map memory and the corruption timer.
- **Unseen events take 0 s** (no sound or log line) unless they are world announcements such as stages, warnings or raids, so the open world keeps DD's pace.
- **Determinism:** every gameplay draw comes from a named seeded stream, so the same seed, boss, mode, character and inputs give the same hunt. A failed island check rebuilds (up to 5 attempts), then moves to seed + 1.
- **Content** is data validated at boot; balance tables are written as TSV.

### What carries over from DailyDungeon

| Verdict | Systems |
|---|---|
| Copied | RNG, sight, pathfinding, stats, conditions, skills, passives, UI framework, settings, audio, theme |
| Adapted | turns, combat, AI, items (30-slot bag [USER]), levels and ranks, views, HUD, windows, input |
| Lifted | the party's point allocation and ability unlocks; champions; encounters → POIs; market → traders |
| Rewritten | the run session (DD's largest file), WorldBuilder, World Map, selection screens |
| Dropped | saves, meta, party and pets [USER], stealth, traps, Abyss, colosseum, daily ladder |

**New systems:** WorldBuilder, corruption timer, WorldDirector, activity bubble, dispositions, level-unlocked abilities and attribute auto-assign [USER], bosses with structures, gates and Lair Intel, Illuminated conversion, drop tables, POIs and traders, quests, world-map memory and food over time.

### Performance budgets

| Item | Budget |
|---|---|
| One round, 40 active actors | ≤ 8 ms |
| Worst case: Morvath, stage 6, 68 director undead + 40 roamers | ≤ 16 ms |
| World build, median | ≤ 1.0 s Standard, ≤ 2.0 s Expert |
| Frame | 60 fps at 1080p, p99 ≤ 20 ms |
| Memory | ≤ 400 MB RAM, ≤ 150 MB VRAM |

To fit the worst case (and since the M3a balance pass, the hunt's pace), at most 6 director undead hunt the hero at once.

### Testing and balance

- **Every change:** unit tests, content validation (e.g. 4-8 abilities per character [USER]), a golden simulation per boss and timing tests. World generation: 50 seeds per boss and mode; 1,000 before milestones (target ≥ 98 % first-attempt success, no re-seed).
- **Hunt bot:** plays whole hunts (explore, fight what it can beat, heal below 40 % HP, take quests, go for the lair at Intel 3). Full sweep: 1,200 hunts nightly (≈ 4-8 h), the only one that may gate a milestone (§20 Q41); quick sweep: 120 Standard hunts, ≤ 1 h.
- The sweep reports win, DIED and CORRUPTED rates, winning turns, levels against §3's targets at the hunt XP rate (1.1 Standard, 0.9625 Expert), damage by character (the Ranger's lead, §20 Q46), gold flow and deaths.

### Build and risks

A git repository from the first build commit (§20 Q42). Risks: the run-session rewrite (built first, under the golden simulation), hidden whole-map loops (timing tests), layered-music volume control (fallback: DD's decks started together) and the slow emulated editor on the ARM64 dev machine.

**Proposed by us — please review:** (1) Unseen events take 0 s. (2) Windows x86_64 and ARM64 builds only (§20 Q40). (3) The performance budgets. (4) Hunt-bot sweeps, the nightly one able to gate milestones (§20 Q41). (5) A git repository from the first build commit (§20 Q42).

Full detail: [docs/gdd/18_tech.md](gdd/18_tech.md)

---

## 19. Content Summary & Balancing Targets

*The v1 content counts and the balance targets the hunt bot checks; every value mirrors its owning section.*

### v1 content

| Content | Count (Expert) |
|---|---|
| Characters · bosses | 3, with 18 abilities · 4 + Random |
| Creatures | 20 kinds + 5 Illuminated variants; ≈ 130 at start (≈ 290) |
| Biomes · regions | 7 (4 boss-exclusive) · 12 (17) |
| Items | 21 types (84 bases), 6 Legendaries, 36 affixes, 12 consumables, 6 foods |
| Quests | pool of 12 (4 clue quests); 6 per island (9), 2 of them clue quests |
| POIs per island | traders 4 (6), fountains 8 (12), chests 24 (40), big chests 2 (4), guarded shrines 6 (9), mimics 3 (5), clue sites 3 (4), structures 3 (4) |

### Time and turns

- A win: turn 900-1,100 in 30-45 min [USER] (Expert 1,800-2,200, 60-90 min [USER]), for every character. A focused win takes ≈ 700-850; a 100 % clear (≈ 1,500) must not fit; CORRUPTED stays ≤ 25 % of losses.
- A typical 960-turn win (≈ 36.5 min; Pyromancer ≈ 1,040-1,100): travel 45 %, fights 24 %, boss objectives 8 %, quests, interactions and the boss fight 6 % each, recovery 4 %; 20 % slack.

### Levels

- **Standard:** L5 entering R2 (turn ≈ 260), L9 entering R3 (≈ 560), **L12-13 at the boss** (turn 850-950); the L15 cap only by thorough play (≈ 1,085).
- **Expert:** L4 at R2 (≈ 260), L8 at R3 (≈ 600), L13 at R4 (≈ 1,050), **L19-20 at the boss**; the cap about turn 1,700.
- Every XP gain ×1.1 (Expert ×0.9625) before the Hunter's Gamble (ruling R1; values [USER, 2026-12-01 balance pass]); creature kills pay ×1.3 (the kill XP factor).

### Fights

- With on-level gear, standard monsters die in ≈ 1 hit at L1 and 2.3-2.9 from L8; the hero survives 8-20 of their hits.
- Boss fights: **15-25 rounds** at L12-13. Damage per round at L13: Warden ≈ 49, Ranger ≈ 70, Pyromancer ≈ 45 (Q46).

| Rounds | Morvath | Glacius | Pyraxis (from 75 %) | Gleaming One (16 % Radiance) |
|---|---|---|---|---|
| Warden | 23 | 21 | 23 | 25 |
| Ranger | 17 | 15 | 16 | 19 |
| Pyromancer | 25 | 13 | 31 | 26 |

### Gold and prices

- **Income:** 2,500-3,500 gold per Standard win, about half from sales at 40 % (Q25). A Standard kill pays 8 gold at L1, 13 at L13 (60 % chance); chests 1-5 × that; Coin Sack 25; a map's quests 336.
- **Prices:** Health Potion 12, Tonic 14, Bread 3, Scroll of Recall 18, Respec Potion 60, rumor 40; gear 125 % of value ± 10 % (a Rare sword, item level 9: 350-428).

### Sustain

- No base HP regeneration: potions heal 30 % or 50 %, food 8-25 % over 5 turns, fountains all HP and pool (150-turn cooldown, 8 per map), campfire rest 2 % Max HP a round.
- Rest from empty at L1: 28 turns (Energy), 87 (the Pyromancer's Mana). Recovery per win: 40 turns (Pyromancer ≈ 120-180). Boss-fight potions: Warden 2-3, Ranger 1-2, Pyromancer 3-5 plus a Tonic.

**Proposed by us — please review:** (1) 20 % slack in a 960-turn win; a full clear cannot fit. (2) L12-13 at the boss (ruling R1; you approved the rate's values in the M3a balance pass on 2026-12-01). (3) 15-25-round boss fights. (4) Half of all gold from sales (Q25).

Full detail: [docs/gdd/19_content_balance.md](gdd/19_content_balance.md)

---

## 20. Scope, Milestones, Risks & Questions

*v1 is one complete game. The screen mockups (M2), a lean prototype (M3a) and the rest of v1 (M3b) follow, each closed by your review; all 45 open questions were settled on 2026-11-24 with our drafts; Q47 (achievements and character unlocks) was added after the mockup review and is open.*

### In and out of scope

**In v1:** everything §1-§18 describe, with the content counted in §19: 4 bosses + Random, 3 characters, Standard and Expert Hunts, DD's sidebar UI, DH's springs with juice tiers 1-2, and Windows x86_64 and ARM64 builds. It is lighter than it looks: 17 of the 20 kinds reuse existing art, and an item type is a data row plus one drawing (Q43 offers a lean v1).

**Not in v1:** party, pets, skill-granting items, curios, DH's artifact system (two artifact powers live on as Legendaries, §9), mid-run save and hunger [USER]; a PixelLab-made logo [USER] (the title stays text until one is supplied); meta-progression; multiplayer; DD's guilds, market, Colosseum, dailies, stash, floors, stealth and traps; Lightning content; a speed system; durability, identification, sets and sockets; corpse entities; auto-explore and player zoom; changing terrain; quest failure and chains; a tutorial level; juice tier 3; Linux, macOS and Web.

### Milestones

| # | Milestone | Done when |
|---|---|---|
| M1 | This GDD | reviewed; M2 questions answered |
| M2 | Screen mockups: all 27 screens of §15's checklist, none optional, in 3 scenarios; art batch 1 | all 27 reviewed |
| M3a | Lean prototype: one complete Standard hunt, the Warden vs Morvath, juice tier 1 | playable from Main Menu to Run Summary, pacing measured, reviewed |
| M3b | v1 content complete (or Q43's lean set) | content tests, world-generation soak and 1,200-hunt sweep pass (Q41); reviewed |

- **M2 scenarios:** A, Glacius at turn 412, Warden L7; B, Pyraxis's raid at turn 690, Ranger L10; C, Morvath at turn 1,090, Pyromancer L9, heading for CORRUPTED.
- **M3a content:** 3 biomes (Heartland Meadow, Whispering Woods, Necropolis), 11 creature kinds, the 9 kit item types plus the Mace, 12 affixes, 5 consumables, 3 foods, 6 quests in fixed slots, no Legendaries; other bosses and characters shown but locked.
- **M3b adds** the Ranger, the Pyromancer, the other 3 bosses, Expert, Random, the rest of the content (Legendaries included) and juice tier 2.

### Top risks

- **No mid-run save:** a crash loses the hunt. 30-45-min Standard hunts and a quit confirmation; save and resume first after v1.
- **The clock:** over-exploring or over-resting ends CORRUPTED. A full clear cannot fit; Recall, the travel flag and the clue trail cut walking; turn costs show first.
- **Escalation and Random matchups** (Pyromancer vs Pyraxis, Warden vs Glacius): data-driven numbers, hero-scaled raids, hard-matchup flags, the hunt-bot sweep.
- **Difficulty order:** the Ranger deals ≈ 40 % more per round than the Warden; the sweep reports damage and deaths per character (Q46).
- **Expert depth:** kits end at L12; attributes, item levels to 19 and ≈ 1.7 × the gear carry it (Q44).
- **Art volume:** ≈ 143 new drawings, 29 derived variants, 58 hand-pixeled images; a measured spec, an art lint, batches per milestone (Q43).
- **Performance:** ≈ 260 roaming creatures on Expert; a 24-cell activity bubble, at most 6 undead hunters, ≤ 8 ms a round at 40 actors.

### Questions (settled 2026-11-24 with our drafts)

Q1 (XP pacing) is decided by ruling R1, the hunt XP rate (§3, §6), and closed; the M3a balance pass (2026-12-01, change 7) set its values and answered Q22. Its full log is §20's decision 10.

#### Answer before the mockups

| # | Question | Answer (our draft) | Needed by |
|---|---|---|---|
| Q3 | Hunt Again after Random: replay the boss, or redraw with the Gamble? | replay, no Gamble | M2 |
| Q4 | A per-device record (best turns to spare) on the Run Summary? | none | M2 |
| Q5 | Seed field on Boss Selection, or behind a developer flag? | shipped, collapsed | M2 |
| Q6 | Pyromancer vs Pyraxis: Kindling's cap + Molten, Pyraxis at Fire res 0.5, or a long hard fight? | cap + Molten, flagged hard | M2 (matchup chip) |
| Q7 | Pyromancer's starting Mana: keep 28 (her kit), or trim toward our first estimate of ≈ 23 (e.g. 25 without the Wizard Hat)? | 28 | M2 |
| Q14 | "Last seen" map markers for the boss and SLAY champions? | none | M2 |
| Q30 | Quest tracker in the map area, or a sidebar block? | map area (ruling R9) | M2 |
| Q31 | A boss HP bar while the boss is engaged? | yes | M2 |
| Q32 | Mixed skin and icon texel densities, or UI icons redrawn at 32 texels? | ruling R6: content icons baked at 64 texels, drawn at 32 px | M2 |
| Q33 | Creature plates always on, or on hover? | always on | M2 |
| Q34 | Recolor the Tonic cobalt (#3F6FE0)? | cobalt | M2 |
| Q44 | Expert ability depth: ranks after L12 (e.g. +20 % effect or −1 cooldown at L15 and L18), or attributes and loot only? | no ranks | M2 (Skills tab) |

#### Answer before the lean prototype (M3a)

| # | Question | Answer (our draft) | Needed by |
|---|---|---|---|
| Q8 | Monster Burn and Poison: scaled by level, or DD's flat 2? | scaled | M3a |
| Q10 | Boss structures spread into the regions beside the exclusive one (one stays inside; each outside one brings a biome patch), or all inside it (≈ 80-120 turns shorter)? | spread | M3a |
| Q12 | A hold-to-peek zoom-out in v1? | none | M3a |
| Q13 | Aggro as a square (7) or a disc? | square | M3a |
| Q16 | Should fleeing critters tire? | no | M3a |
| Q17 | Are evading creatures immune on the way home? | yes | M3a |
| Q18 | 10 % recovery for every calm creature, or only evading ones? | every calm creature | M3a |
| Q22 | Morvath's undead pressure from stage 4: keep, or shrink? | shrunk by the M3a balance pass [USER, 2026-12-01]: 6 hunters at most, slower and smaller waves, lower level offsets | M3a |
| Q23 | Morvath's Grave Step: to the hero, or away from melee? | to the hero | M3a |
| Q25 | Sell rate 40 %, or less for Common and Uncommon gear? | 40 % | M3a |
| Q27 | Rumors 40 g flat, or rising with Intel? | 40 g flat | M3a |
| Q29 | Keep hostiles out of the Hunter's Camp? | no rule | M3a |
| Q35 | DH's hit squash on 128-px art, or halved? | DH's value | M3a |
| Q38 | Chip synth for all music, or PixelLab biome beds? | chip synth | M3a |
| Q42 | A git repository here, with a remote? | yes: a local repository from the first build commit (§18); a remote only if you name one | M3a |
| Q43 | Full content set, or a lean v1 (15 item types, 5 Legendaries, ≈ 20 affixes, 9 consumables, 3 foods)? M3a's tenth item type depends on it (the Mace, or a Helmet in the lean set) | full set | M3a |
| Q45 | Herd alerts: do a provoked Passive creature's group-mates within 8 cells join in, or only the creature hit? | they join in | M3a |

#### Answer before v1 complete (M3b)

| # | Question | Answer (our draft) | Needed by |
|---|---|---|---|
| Q2 | Expert's lair in the new ring R4, or in R3? | R4 | M3b |
| Q9 | One-turn windups on boss area and cone skills? | yes | M3b |
| Q11 | Does fire burn bushes and trees? | no, terrain is permanent | M3b |
| Q15 | May Magic Mapping reveal structures and the lair? | yes | M3b |
| Q19 | May tendrils convert critters? | yes | M3b |
| Q20 | Mimic lid twitch, or pure surprise? | twitch | M3b |
| Q21 | Hero-scaled earlier raids (×0.6 damage); final raid waiting for stage 5? | scaled; waits | M3b |
| Q24 | Glacius's health ×0.5, or ×0.6? | ×0.5 | M3b |
| Q26 | Resistance potions at the trader nearest the boss? | no: chest rolls, ×3 | M3b |
| Q28 | About 16 quests for Expert variety? | keep 12 | M3b |
| Q36 | Trees and rocks springing on hover in v1? | yes, tier 2 | M3b |
| Q37 | Blood in tier 2, defaulting to Full or Light? | tier 2, Full by default (as DD) | M3b |
| Q39 | Boss moods (D Phrygian, Lydian, Phrygian dominant, whole-tone)? | as listed | M3b |
| Q40 | Platforms beyond Windows x86_64 and ARM64? | Windows only | M3b |
| Q41 | Does the nightly 1,200-hunt sweep gate milestones? | advisory: it reports against §19's bands; your review decides | M3b |
| Q46 | Ranger damage parity: nerf Aimed Shot, or tune with the hunt bot? | keep ×1.4 and crit 30 %; tune with the bot | M3b |

#### Open (added after the mockup review)

| # | Question | Our draft | Needed by |
|---|---|---|---|
| Q47 | Achievements and character unlocks [USER]: which achievements, what they unlock, and do they come in v1? They need a per-device save of earned achievements | build the roster and `CharacterDef.unlock` in M3a with all three characters unlocked; design achievements when the first locked character is added | M3b or later |

**Proposed by us — please review:** (1) Two reviewed builds: M3a (Warden vs Morvath), then M3b. (2) All 27 screens mocked up in 3 scenarios. (3) The full v1 content unless Q43 picks the lean set. (4) Windows-only builds (Q40). (5) Save and resume first after v1.

Full detail: [docs/gdd/20_scope.md](gdd/20_scope.md)
