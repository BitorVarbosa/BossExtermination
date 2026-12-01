## At a Glance

**Boss Extermination** is a turn-based, grid-based roguelike boss hunt for PC (Windows, mouse and keyboard; Godot 4.7, GDScript). You choose one of four world-ending bosses (or Random) and one of three characters. Then you grow from level 1 to a full build while you track the boss across one seeded open island, before its corruption swallows the world. It remakes DyingHero's hunt on DailyDungeon's systems: DD's movement, combat, enemy AI, inventory, items, stats, affixes, consumables and tooltips, with DyingHero's hover springs on everything.

> "Choose a world-ending boss, choose a hero, and hunt it down across a living open world before its corruption swallows everything."

**How to read the GDD:** §1-§18 each own a part of the rules and numbers; §19 mirrors the content and balance targets in one place; §20 sets the scope, the next milestones, the risks, the rulings that settled contradictions between sections (R1-R18) and every open question (Q1-Q46; Q1 is now decided).

### The hunt in one paragraph

You arrive at the Hunter's Camp in the island's center with a starter kit and one ability. Every accepted action costs one turn of the corruption timer: 1,200 turns in 6 stages of 200 (Expert 2,400). Bag management, windows, the map and trading at an open stall are free. Creatures get stronger ring by ring toward the coast (levels 1-5 near the camp, up to 9-13 at the rim), and not all of them attack: some fight back only if provoked, some flee. You kill, open chests, take WoW-style quests, buy from traders and drink at fountains, and learn a new ability every 1-3 levels; every XP gain is scaled by the hunt's XP rate, so you meet the boss at about level 12-13 (Expert 19-20) with your whole kit. The boss's lair is hidden. Rumors, clue sites, clue quests and the boss's own structures raise Lair Intel from 0 to 3: first its region, then circles around its structures, then the lair itself. Meanwhile the boss escalates every stage with undead waves, hardening scales, dragon raids or spreading tendrils. Kill it to win; die, run out of turns, or abandon to lose. A typical win ends around turn 900-1,100, after 30-45 minutes (Expert 60-90). There is no mid-run save.

### The characters

- **Warden** ★ Easy: a sword-and-shield veteran with the most HP and Armor; heals on basic hits (Bloodthirst), survives one killing blow (Second Wind); 5 abilities on Energy.
- **Ranger** ★★ Medium: the bow is a ranged basic attack (range 5); a crit engine that leaps clear with Disengage from level 3; weak when cornered; 6 abilities on Energy.
- **Pyromancer** ★★★ Hard: the best area damage (Fireball, Flame Wall, Fire Storm) on the thinnest life bar; refills Mana at fountains; 7 abilities on Mana.

### The bosses

- **Morvath, the Lich King** (SWARM): the Necropolis; fight him at any time; undead waves grow every stage and hunt you from stage 4; each standing Cursed Graveyard adds to every wave.
- **Glacius, the Rimeback** (FORTRESS): the Frozen Wastes; invulnerable until 3 Frost Obelisks fall; Armor 10 and a Guard that rises every stage, a chilling aura, but half the life of the others.
- **Pyraxis, the Hoard Tyrant** (GREED): the Ember Peaks; ×1.5 chests and ×1.25 gold; every chest opened feeds its Greed, and at 8, 16 and 24 it flies out to raid you; from stage 5 it scorches fountains.
- **The Gleaming One** (SPREAD): the Gleaming Rift; it appears only when 3 Anchor Eyes fall; its Radiant Tendrils turn creatures into Illuminated hunters and shield it (−4 % damage per living tendril, at most 16 %).

### Key numbers

| | Standard Hunt | Expert Hunt |
|---|---|---|
| Corruption timer | 1,200 turns, 6 stages of 200; warnings at turns 900 and 1,080 | 2,400 turns, 6 stages of 400; warnings at 1,800 and 2,160 |
| A winning hunt [USER] | turn 900-1,100, 30-45 minutes | turn 1,800-2,200, 60-90 minutes |
| Island | 96 × 96 round island, ≈ 6,650 land cells | 128 × 128, ≈ 12,080 land cells |
| Rings · regions | R0-R3 · 12 named regions | R0-R4 · 17 |
| Creature levels by ring | R1 1-5 · R2 5-9 · R3 9-13 | R1 1-5 · R2 5-10 · R3 10-15 · R4 15-19 |
| Hero level cap · boss level | 15 · 15 | 20 · 20 |
| Hero level at the boss (typical win) | 12-13: hunt XP rate ×1.1; the cap only by thorough play | 19-20: hunt XP rate ×0.9625 (provisional); the cap about turn 1,700 |
| Boss Max HP (Morvath · Glacius · Pyraxis · Gleaming One) | 967 · 484 · 1,286 · 967 | 1,264 · 632 · 1,681 · 1,264 |
| Creatures at start | ≈ 130 (≈ 112 roaming) | ≈ 290 (≈ 260 roaming) |
| Traders · quest givers · fountains | 4 · 6 · 8 | 6 · 9 · 12 |
| Chests · big chests · guarded shrines · mimics | 24 (Pyraxis 36) · 2 · 6 · 3 | 40 (Pyraxis 60) · 4 · 9 · 5 |
| Clue sites · boss structures | 3 · 3 (Pyraxis: none) | 4 · 4 |
| Quests per island (from a pool of 12) | 6, 2 of them clue quests | 9, 2 clue quests |
| View · field of view · aggro range · active radius | ≈ 11 × 8 cells at 1080p · radius 6 · 7 · 24 | same |
| Content | 3 characters with 18 abilities, 4 bosses + Random, 20 creature kinds + 5 Illuminated variants, 7 biomes (3 shared + 4 boss-exclusive), 21 item types (84 bases) + 6 Legendaries, 36 affixes, 12 consumables, 6 foods | same |
| Inventory | 30-slot bag, 10 equipment slots, hotbar 9 + Wait | same |
| Art | 30 existing sprites + ≈ 143 new drawings, 29 derived variants, 58 small hand-pixeled images; no PixelLab logo [USER], so the title is text until one is supplied | + 4 clue sites |

### Decisions to review

[USER] = from your brief or your answers. [PROPOSED] = drafted by us for your review. R1, R2 and R3 are our rulings on the level pace, the Ranger's unlock order and Pyraxis's Lair Intel circle (§20, Decisions made here): proposals for your review like the rest. The full list of open questions is in §20.5.

1. **Session length.** Standard 30-45 minutes on a 1,200-turn timer in 6 stages; Expert 60-90 minutes on 2,400 turns; 1 accepted action = 1 turn, and windows, the map and the bag are free. [USER] lengths · [PROPOSED] turn numbers · §3
2. **One sitting.** No mid-run save; closing the game ends the hunt (closing the window asks to confirm). [USER] · §3
3. **The roster.** Warden (easy), Ranger (medium, the bow is a ranged basic attack), Pyromancer (hard) with 5 / 6 / 7 abilities unlocked from L1 to L12. **R2:** the Ranger learns Disengage at L3 and Keen Eye at L7, swapped from the sheet, so it can kite from its first fights. The Pyromancer starts with 28 Mana, not the sheet's ≈ 23 (Q7). [USER] roster · [PROPOSED] kits, abilities and the R2 order · §5
4. **Auto-assign.** The 2 points of each level follow the character's focus, on by default, with one toggle to manual mode; a Respec Potion at traders. [USER] · §6
5. **The level curve.** Cap 15 (Expert 20), with XP from kills, chests, quests, regions, clue sites and structures. **R1:** a hunt XP rate multiplies every XP gain by ×1.1 (Expert ×0.9625, provisional), and creature kills pay ×1.3 (the kill XP factor), so the hero reaches L5 about turn 260, L9 about 560 and meets the boss at L12-13 (Expert L19-20); the Standard cap comes only with thorough play, while an Expert hero usually reaches L20 about turn 1,700, before the boss. This settles the former Q1. [PROPOSED] rule · [USER, 2026-12-01 balance pass] values (R1 drafted ×0.8 and ×0.7) · §6, §3
6. **Items.** DD's slot bag with 30 slots and no skill-granting items; DD rarities and affixes; a numeric item level with level-only requirements (item level ≤ hero level + 2), so auto-assign never locks gear. [USER] bag · [PROPOSED] item level · §9
7. **Food.** Heals 8-25 % of Max HP over 5 turns; eating again adds to the heal and restarts the 5 turns; no hunger. [USER] · §9
8. **The screen.** DD's right sidebar with 128-px art drawn pixel-exact, about 11 × 8 cells at 1080p; a quest tracker and a boss HP bar sit in the map area (Q30, Q31). [USER] sidebar · [PROPOSED] HUD additions · §4, §15
9. **The island.** A 96 × 96 round island; creature levels rise ring by ring; 12 named regions, each with a biome; the boss's exclusive region and lair sit in the outer ring, and on Expert in the new ring R4 (Q2). [PROPOSED] · §10
10. **Dispositions.** Hostile, Passive, Timid and Skittish creatures; bumping a non-hostile one attacks it without a prompt (the tooltip warns); a chase ends 14 cells from home, or as soon as the creature stands in a ring inward of its home's, and the creature walks back immune and healing (Q17), and a provoked creature's herd answers as one (§20 Q45). [USER] dispositions · [PROPOSED] rules · [USER, 2026-12-01 balance pass] the ring leash · §11
11. **The hidden lair.** Lair Intel 0-3 from any 3 of: rumors (40 g at traders), clue sites, clue quests, destroyed structures (Pyraxis: survived raids); the first step onto the boss's land or the first sight of a structure gives Intel 1. Intel 2 circles the structures. **R3:** Pyraxis has none, so its Intel 2 is one wide circle of radius 10 around its hoard, and Intel 3 still matters. Seeing the lair always marks it. [USER] concept · [PROPOSED] rules and the R3 circle · §12
12. **Four boss identities.** Morvath SWARM (no gate), Glacius FORTRESS (warded by 3 obelisks), Pyraxis GREED (the Hoard Dragon's raids), The Gleaming One SPREAD (absent until 3 Anchor Eyes fall). [USER] concepts · [PROPOSED] rules · §12
13. **Boss fights.** A level-15 solo Boss rank (×6 HP, a hit of 27.7), two phases, and telegraphed breaths and blasts that give one turn to react (Q9); target 15-25 rounds for a hero at L12-13. [PROPOSED] · §12, §8
14. **Fire against the dragon.** Kindling caps the target's Fire resistance at 50 %, and Pyraxis's Molten phase (≤ 50 % HP) drops it to 0, so the Pyromancer can still win a Random Pyraxis hunt (Q6). [PROPOSED] · §5, §12
15. **The Random boss.** Drawn from the seed and revealed by a card flip; Hunter's Gamble +10 % XP and gold; Hunt Again replays that boss without the Gamble (Q3). [PROPOSED] · §3
16. **Traders.** Opening a stall costs 1 turn, then buying and selling are free, and reopening it while still beside the trader is free; 6 gear wares (2 from your character's favored types), 5 supply rows, a 40-g rumor; sales at 40 % (Q25). [USER] store panel · [PROPOSED] numbers · §13
17. **Quests.** 6 per island (Expert 9) from a 12-quest pool, 2 of them clue quests; rewards are 6 × K XP (K, the XP unit, is a Standard kill before the kill XP factor) and 6 kills' worth of gold plus a Rare+ item or a choice of 3; no failure and no abandon. [USER] WoW-style · [PROPOSED] pool and rewards · §13
18. **The World Map.** It reveals as you explore; the island's outline is known from turn 0; everything that helps against the boss pulses in its color; creatures show only while in view (Q14). [USER] concept · [PROPOSED] rules · §14
19. **Feel.** DyingHero's hover springs, at DH's exact curves, on every creature, prop, slot, card, button and tooltip; DD's hit feedback scaled to 128-px art. [USER] springs · [PROPOSED] implementation · §16
20. **No auto-explore.** On open ground it would spiral around the hero and burn the clock; Run (Shift + direction), map travel and the travel flag cover the need. [PROPOSED] · §4
21. **Prototype in two builds.** M3a, the lean prototype: one Standard hunt, the Warden against Morvath, with 11 creature kinds, 10 item types and 6 quests, and juice tier 1; M3b: everything else (v1 content complete); each ends with your review. [PROPOSED] · §20.3
22. **Map content beyond the brief.** DD's roaming champions (6 powers, 2-3 per island), guarded shrines with Living Armor guardians, big chests guarded by an Ogre Brute, 3 mimics, XP for discovering regions. [PROPOSED] · §6, §10, §11
23. **Content volume.** 21 item types, 6 Legendaries, 36 affixes, 12 consumables, 6 foods and 20 creature kinds, against your "don't need many items and enemies for a first prototype"; M3a is lean either way, and a lean v1 set is offered (Q43). [PROPOSED] · §20

**Next:** after this review, the screen mockups (M2, §20.3): all 27 screens of §15.9's checklist. The open questions marked "M2" in §20.5 change what those screens show, so they come first.
