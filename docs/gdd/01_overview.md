## §1 Overview & Pillars

Boss Extermination (BE) is a turn-based, grid-based roguelike boss hunt for PC: pick one of four world-ending bosses and one of three characters, then grow from level 1 to a full build while you track the boss across one open island before its corruption timer runs out. It rebuilds DyingHero's (DH) hunt on DailyDungeon's (DD) systems.
This section gives the pitch, the four pillars and what each one forces, what changes from DH, what comes from DD, the target player, the three core loops and the shared vocabulary.

### Pitch and player fantasy

> **"Choose a world-ending boss, choose a hero, and hunt it down across a living open world before its corruption swallows everything."**

- **You arrive weak, you leave whole.** The hunt starts at the Hunter's Camp in the island's center with a starter kit and one ability. It ends, about 40 minutes later, with a level 12-13 character, its full kit of 5-7 abilities and a looted build.
- **You track the boss.** Its lair is hidden. Clue quests, rumors, clue sites and its own structures narrow it down from a region to a circle to an exact cell (Lair Intel 1 → 3, §12).
- **You feel the clock.** Every accepted action is one turn of the corruption timer. Every 200 turns the world darkens and the boss gets stronger. The boss also acts on the island before you meet it: undead waves, spreading tendrils, dragon raids.
- **You win one decisive fight you prepared for.** You lose to a fight you should have skipped, to greed, or to the clock.

### The four pillars

| Pillar | Promise | What it forces in the design | What it rules out |
|---|---|---|---|
| **1. The Hunt** | One clear target, one ticking clock, every turn counts. | The boss is named before the run and stays on screen: Boss Selection, the opening banner, the sidebar boss tracker, the World Map's "Hunt" legend (§2, §14, §15). One clock for everything: 1 accepted action = 1 turn (§3, §4). Free actions are really free, and travel and rest show their cost before you commit. Side content pays in power (XP, items) or knowledge (Lair Intel), never in score. A 100 % clear of the island does not fit in the timer (§3), so every detour is a choice. | Hunger, fatigue or durability meters (the clock is the only pressure). Hidden timers. Grinding as a strategy: XP falloff, a finite world and 50 % XP on director spawns (§6, §12). Save-scumming (no mid-run save). |
| **2. A whole hero in 40 minutes** | Levels, abilities, loot and builds inside one run, with time-versus-power choices everywhere. | Level 1 → 12-13 by the boss on a Standard Hunt, about one level every 75-80 turns, with every kit complete at L12; the cap (15) takes thorough play (§3, §6). A new ability every 1-3 levels: 5, 6 and 7 abilities for the v1 characters (§5). Auto-allocation is on by default, so the build grows without menus; manual allocation is one toggle away (§6). DD loot from the first chest: rarity, affixes, item level by source, a 30-slot bag (§9). Every choice is priced in turns: a quest costs 40-80 turns for about half a level plus an item, resting from empty costs 28-87 turns at level 1 where a tonic costs 1, a fountain detour competes with a potion (§3, §13). | Meta-progression, unlocks and profiles (none in v1). Builds that need several runs to come online. Bosses that only grinding beats. |
| **3. A world that reacts** | Every boss rewrites the map and escalates over time. Creatures have temperaments. | The boss shapes generation: exclusive biome, chest multiplier, structures and guardians, clue sites (BossDef, §10, §12). Six stages, each with visible escalation (tint, music layer, banner) and mechanical escalation (WorldDirector rules, trader restock) (§3, §12). Bosses change the island before the fight: waves, conversions, raids, scorched fountains. Four dispositions, so not everything attacks and the hunter chooses fights (§11). POIs keep state: fountains cool down, traders restock, quest givers show !/…/?, opened chests stay open (§13, §14). | DH's stat-wall bosses that never move. A static map. Every creature hostile on sight (DD). |
| **4. Readable, juicy tactics** | DD-grade clarity (tooltips, threat previews) with DH's springy feel. | Deterministic simulation: one round resolves at once and the view replays it, so juice can never change a rule (§4, §18). Everything can be inspected for free: live-number tooltips, enemy tooltips with disposition and "can hit you for N", danger previews, refusals that say why and cost nothing (§15). No hidden dice where they hurt: no accuracy roll, Evasion only against single-target hostile skills (§7). DH hover springs on every world entity, slot, card and button; DD hit feedback scaled to 128-px art; motion settings Full / Calm / Off (§16). 128-px pixel art at exact texels (canvas ×2 at 1080p, ×4 at 4K) (§4, §15, §17). | DH's always-on corner badges on the board. Animations that block input (1-command buffer, ×2.5 fast-forward). Rules that only exist in animation code. |

### What changes from DyingHero

DH proved the structure: choose a boss, choose a hero, start at the center, kill the boss before a turn limit. Its limits came from hard-wired choices. BE replaces each one:

| DH limitation | Where DH hard-wires it | BE answer | See |
|---|---|---|---|
| One skill per character (Healing +20 HP, cooldown 5, free action) | `DH: Assets/Scripts/UI/HUD/PlayerSkillUI.cs`, `Player/PlayerSkill.cs`, one HUD button | 4-8 abilities per character (5 / 6 / 7 in v1), active or passive, learned at unlock levels, used from a 9-slot hotbar; each use costs a turn | §5, §8 |
| No ranged attacks; bump only, 4 neighbor buttons | `DH: Assets/Scripts/Player/PlayerController.cs` (attack = blocked move), `PlayerInput.cs` | The bow is a ranged basic attack; spells have ranges, AoE shapes and line of sight; monsters shoot and cast too | §5, §7, §11 |
| 4-way movement | `DH: Assets/Scripts/Player/PlayerInput.cs` (x wins over y) | 8-way movement, no corner cutting, click-to-travel | §4 |
| Every hit is answered (mutual bump trade) | `PlayerController.ResolveInteraction` | One-sided hits through DD's damage pipeline; retaliation only as Thorns | §7 |
| 3 stats (HP, Armor, Damage), ×5 by level 10 | `DH: Assets/Scripts/Map/MapElementLevel.cs` | DD's 5 attributes and full stat sheet; 2 points per level, auto-allocated by focus | §6 |
| 18 artifacts in 8 slots, choose 1 of 3 from chests | `DH: Assets/Scripts/Artifacts/*` | DD items: 30-slot bag, 10 equipment slots, 5 rarities, affixes, consumables. Artifact ideas live on as passives and Legendary powers (Crown of Survival → Second Wind). Choose-1-of-3 survives as a quest reward | §9, §5, §13 |
| Bosses are stat walls that never move (Armored Lizard: Armor 150) | `DH: Assets/Prefabs/Resources/EnemyBoss/*` | Bosses with kits, gates, structures, Lair Intel and stage escalation | §12 |
| 21 × 21 board, about 66 % occupied, no fog, boss on the minimap from turn 0 | `DH: Assets/Scripts/Map/Generators/MapGeneratorClassic.cs`, `UI/Map/MapPanelUI.cs` | A 96 × 96 island (Expert 128 × 128) with rings, regions and biomes; FOV 6; explored memory; a WoW-like world map; the lair hidden until found | §10, §14 |
| Timer: 300 turns, no warnings, off-by-one rounds | `DH: Assets/Scripts/TurnData.cs`, `UI/HUD/TurnTimerUI.cs` | 1,200 / 2,400 turns, 6 stages at exact multiples, stage events, warnings at 75 % and 90 % | §3 |
| Almost every monster is a passive wanderer; only the Ogre hunts | `DH: Assets/Prefabs/MapElements/Enemy_<Tier>.prefab` (wander actions) | 4 dispositions on DD's AI, with roaming, fleeing and leash | §11 |
| XP: 1 per kill, kills by your own bump only | `MapElementDrops`, `PlayerController.LootElement` | XP from kills (any source), chests, quests, region discovery, clue sites and structures, scaled by the mode's hunt XP rate | §6 |
| Gold collected but never spent | `MapElementWallet` | Traders, rumors, Respec Potions | §13 |
| Potions and the heal skill wasted at full HP | `HealMapAction`, `HealingPlayerSkill` | DD refusals: a heal at full HP is refused and costs nothing | §9, §13 |
| No enemy info besides corner numbers; the pause menu has no Esc and a stub Settings | `MapElementEntityLabels.cs`, `UI/Pause/PausePanelUI.cs` | DD tooltips and Inspect; DD's Esc menu and full Settings | §2, §15 |

**Kept from DH:** the hunt structure, the start at the island's center, the 6-section timer (now stages), the end lines ("Too late! The world is already lost", "You Died"), Hunt Again with the same boss and character, the hover springs on every grid occupant, the intro camera zoom and the HUD slide-in.

### What comes from DailyDungeon

**Kept [USER]:** movement, combat, enemy AI, inventory, items, stats, attributes, affixes, consumables, equipment and tooltips (enemies included). Those systems also bring the spine they run on.

| Kept system | DD source | BE change | See |
|---|---|---|---|
| Turn loop, movement, travel, FOV | `DD: scripts/core/turns/`, `scripts/core/util/{dir8,fov,line_of_sight,pathfinder}.gd`, `scripts/ui/play/travel.gd` | 128-px cells, FOV 6, the corruption timer on `round_index`, an activity bubble, open-world travel stops | §3, §4 |
| Combat and skills | `DD: scripts/core/combat/`, `scripts/core/skills/`, `scripts/core/conditions/` | Bow shot = ranged basic attack; Armor (renamed); BE Boss rank; Chilled, Nourished, Illuminated | §7, §8 |
| Enemy AI | `DD: scripts/core/ai/enemy_brain.gd` and its behaviors | Dispositions, roaming, leash | §11 |
| Items, inventory, equipment, affixes, consumables | `DD: scripts/core/items/` | 30-slot bag, item level, no skill-granting items, food that heals over time | §9 |
| Stats, attributes, progression | `DD: scripts/core/progression/`, `data/config/curve.tres` | Run-scale XP curve with a per-mode hunt XP rate, Mana/Energy, auto-allocation | §6 |
| Tooltips and UI | `DD: scripts/ui/framework/` (Overlay, tooltip presenter, `ui_spring.gd`) (not its skin or fonts: BE has its own Kelp & Coral theme, §17.6 [USER]) | Disposition, gate and Intel lines; DH's pop; unrounded scale and rotation springs | §15, §16 |
| Seeds and determinism | `DD: scripts/core/util/seed_service.gd`, `seeded_rng.gd` | BE stream names; seed shown on the Run Summary | §3, §18 |

**Lifted from DD features that are otherwise dropped** (code reused as building blocks, the features themselves gone): guild `SkillUnlock` and `PointAllocator` (abilities by level and auto-allocation), the Colosseum bout fanfare (victory sequence), encounters (merchant and fountain become POIs), champions (roaming champions), the stash's two-grid panel and the market's `PriceBook` (trader panel and prices).

**Not reused:** guilds, the market as a feature, the Colosseum, party members and companions, pets and taming, skill-granting items (tomes, manuals, wands, rods, spell-granting staves, launcher-granted shots), curios, DH's artifacts. Also gone because the brief did not keep them: floors, stairs and the exit door, stealth (with Sneak Damage and "of the Cat"), the shared stash, profiles and ironman, dailies, Abyss, weekend, library, codex and feats, DD's quality names, meta-progression and mid-run saves.

### Target player and session

| | v1 target |
|---|---|
| Platform | PC (Windows), mouse and keyboard with full parity: every action works from either (DD U1) |
| Player | Fans of tactical roguelikes and Diablo-like loot who want a complete arc (build, hunt, showdown) in one sitting. Comfortable reading tooltips; not expected to know DD or DH |
| Session | **Standard Hunt: 30-45 minutes [USER]**, the boss met at level 12-13 and a win around turn 900-1,100 of 1,200. **Expert Hunt: 60-90 minutes [USER]**, deeper builds (the boss met at level 19-20, level cap 20, item levels to 19, about 1.7 × the gear: §3). The Standard cap is reached only by thorough play; an Expert hero usually reaches L20 about turn 1,700, before the boss. One run per sitting: no mid-run save [USER] |
| Ramp | The Warden (★, easy) is the first-hunt character and Morvath the simplest first boss (no gate, nothing to destroy first). Difficulty is shown on Character Selection (§2). No tutorial level; lightweight tips (§2) |
| Replay driver | 4 bosses × 3 characters × Standard/Expert, Random with the Hunter's Gamble, seeded islands, loot variety. No unlocks in v1: everything is available from the first run, but Character Selection is built for more characters, some unlocked later by achievements [USER, M2 review] (§20 Q47) |

### Reference points

| Reference | What BE takes | What BE avoids |
|---|---|---|
| DailyDungeon | The rules and code: rounds and replay, AI, damage pipeline, items, UI framework, juice spine | Its meta layer (guild, market, Colosseum), floors, everything hostile on sight |
| DyingHero | The hunt structure, the turn budget, the hover springs, the start at the center | One skill, bump-only combat, stat-wall bosses, a fully known map |
| Diablo-like loot | Rarity colors, affixes in tiers, loot beams, Shift-compare tooltips | A footprint grid: BE keeps DD's slot bag [USER] |
| World of Warcraft | Quest givers with ! / … / ?, a world map that reveals as you explore, region discovery banners, the evading leash | Long chains, timed quests, failure states |
| Tactical roguelikes (DCSS, Brogue, Shiren) | One action = one turn, travel and rest conventions, threat readability, seeded runs | Multi-floor descents, food clocks, identification games |
| Monster Hunter (the fantasy) | Gather clues, track, prepare, then one big fight | Multi-session gear grinds |

### Core loops

```
WHOLE HUNT: one sitting (a Standard win ≈ 960 turns, 30-45 min; an Expert win ≈ 1,900 turns, 60-90 min)
│  choose boss + character → Hunter's Camp → R1 → R2 → R3 (exclusive biome) → find the lair (Lair Intel)
│  → break the structures / pass the gate → kill the boss → Run Summary → Hunt Again
│  every 200 turns (Expert 400): a stage change, the boss escalates and the world darkens
│
├─ MINUTE-TO-MINUTE: one goal (1-3 min, 20-80 turns)
│  │  pick a goal (world map, quest tracker, Intel circle) → travel and explore → meet a creature or a POI
│  │  → fight · avoid · interact → loot, XP, Intel → spend it (equip, trade, quest, rest) → next goal
│  │
│  └─ MOMENT-TO-MOMENT: one turn (1-4 s)
│        read the board (hover: threat, disposition, numbers) → choose one action
│        (step · attack · cast · use item) → the round resolves → the replay shows it (springs, hits, numbers)
```

| Loop | The player decides | It produces | It spends |
|---|---|---|---|
| Moment-to-moment | Which action this turn, where to stand | Kills, damage avoided, loot drops | 1 turn, Mana/Energy, cooldowns, consumables |
| Minute-to-minute | Which goal next, which fights to take or skip | Levels, items, gold, Lair Intel, discovered map | 20-80 turns per goal |
| Whole hunt | Boss, character, route through the rings, when to commit to the lair | A boss kill before the timer, or a lesson | The corruption timer (1,200 / 2,400 turns) |

### Glossary

Canonical terms (use them exactly). The owning section holds the rules.

| Term | Definition | Owner |
|---|---|---|
| **Hunt** | One run: one boss, one character, one island, one sitting. Ends in victory (boss slain) or defeat (died, corrupted, abandoned). | §3 |
| **Standard Hunt** | The default mode: 96 × 96 island, 1,200-turn corruption timer, level cap 15, boss level 15; 30-45 min. | §3 |
| **Expert Hunt** | The harder, longer mode toggled on Boss Selection: 128 × 128 island with ring R4, 2,400 turns, cap 20, boss level 20, one Expert rule per boss; 60-90 min. | §3 |
| **hunt XP rate** | The mode's multiplier on every XP gain: ×1.1 on a Standard Hunt, ×0.9625 on an Expert Hunt, applied after the base formula and before the Hunter's Gamble. | §6 |
| **turn** (code: round) | One resolved round: the hero's accepted action plus every other actor's reaction. The unit of the corruption timer. | §4 |
| **corruption timer** | The hunt's clock. Counts turns; reaching its maximum at the end of a round loses the hunt (CORRUPTED). | §3 |
| **stage** | One sixth of the corruption timer (200 turns Standard, 400 Expert). Each stage change escalates the boss and darkens the world. | §3 |
| **boss** | The hunt's target: Morvath, the Lich King; Glacius, the Rimeback; Pyraxis, the Hoard Tyrant; The Gleaming One. One BossDef each. | §12 |
| **lair** | Where the boss lives, inside its exclusive biome. Hidden at the start. | §12 |
| **structure** | An immobile, boss-related MONSTER-faction entity (Cursed Graveyard, Frost Obelisk, Anchor Eye) with Strong rank and 2 guardians. | §12 |
| **gate** | How structures protect the boss: NONE, INVULNERABLE_UNTIL (hits are warded) or ABSENT_UNTIL (the boss is not there yet). | §12 |
| **Lair Intel** | Knowledge of the lair, 0-3: 1 outlines the boss's region, 2 circles its structures (Pyraxis: a wide circle around its hoard), 3 marks the lair. | §12 |
| **clue site** | A boss-themed prop (3 per Standard map). Inspecting it costs 1 turn and gives +1 Lair Intel and a little XP. | §13 |
| **rumor** | A one-off ware every trader sells (40 g) for +1 Lair Intel. | §13 |
| **ring** | A distance band from the island's center: R0 Heartland, R1-R3, Expert R4. Sets creature levels. | §10 |
| **region** | A named sector of a ring with one biome. Discovering it shows a banner and gives XP. | §10 |
| **biome** | A region's environment: terrain look, spawn tables, POI rules, ambience. 3 shared + 4 boss-exclusive in v1. | §10 |
| **disposition** | A creature's temperament: **Hostile** (hunts you once it notices you), **Passive** (fights back once provoked), **Timid** (flees once provoked, bites when cornered), **Skittish** (flees when you come within 4 cells). | §11 |
| **provoked** | The state of a non-hostile creature you attacked or caught in an area attack. | §11 |
| **aggro range** | The distance at which a Hostile notices the hero with line of sight (7; 2 through obstacles). | §4, §11 |
| **leash** | The 14-cell limit from home beyond which a chasing hostile gives up, walks home and heals ("evading"); the ring leash also ends a chase in a ring inward of the creature's home ring. | §11 |
| **activity bubble** | The area within Chebyshev 24 of the hero in which creatures act every round; farther ones are frozen. | §4, §11 |
| **rank** | A power tier: **Minion**, **Standard**, **Strong**, **Boss** (BE's solo boss rank). A **champion** (roaming elite) is a layer on its kind's rank, not a rank of its own. | §6, §11 |
| **Illuminated** | A creature converted by The Gleaming One's tendrils: +1 level, ×1.3 HP, hostile on sight, Holy attacks. | §11, §12 |
| **character** | A playable hero (Warden, Ranger, Pyromancer): one CharacterDef with attributes, resource, abilities, focus, kit and difficulty. | §5 |
| **ability** (active / passive) | A character power learned automatically at its unlock level. Actives are used from the hotbar (cost + cooldown); passives always work. | §5, §8 |
| **unlock level** | The character level at which an ability is learned. | §5 |
| **focus** | A character's attribute ratio used by auto-allocation, e.g. STR 2 : DEX 1 : VIT 2. | §6 |
| **Mana / Energy** | The single ability pool, named Mana (Pyromancer) or Energy (Warden, Ranger: small and fast-regenerating). | §5, §6 |
| **item level** | The level an item was rolled at (its source's level). Sets its numbers; equippable up to hero level + 2. | §9 |
| **rarity** | Common, Uncommon, Rare, Epic, Legendary (gray, green, blue, purple, orange). Sets the affix count. | §9 |
| **affix** | A rolled bonus on an item, in tiers T1-T5. | §9 |
| **Legendary** | One of 6 fixed items with unique powers (never a skill). | §9 |
| **POI** | Point of interest: a NEUTRAL prop you interact with (trader, quest giver, fountain, clue site, campfire). It blocks its cell but never sight (only a landmark flagged `blocks_sight`, such as the Old Watchstone, does; §4.3, §13.4). | §10, §13 |
| **Hunter's Camp** | The safe hub at the island's center where every hunt starts: trader, fountain, Elder quest giver, campfire. | §10, §13 |
| **trader** | A POI with a store panel. Opening it costs 1 turn; buying and selling are then free, and reopening the panel while still adjacent is free. | §13 |
| **quest giver** | An NPC POI offering one WoW-style side quest. | §13 |
| **fountain** | A POI that restores 100 % HP and Mana/Energy and cleanses, then cools down for 150 turns. | §13 |
| **chest** / **big chest** | Loot containers: 1 roll / 2 rolls with a Legendary chance. | §9 |
| **guarded shrine** | A set piece: a chest between rocks, watched by a Living Armor guardian. | §10 |
| **mimic** | A Strong hostile disguised as a chest. | §11 |
| **Hunter's Gamble** | The Random-boss bonus: +10 % XP and gold for that hunt. | §3 |
| **WorldDirector** | The runtime service that applies a boss's escalation rules (waves, tendrils, raids). | §12, §18 |
| **seed** | The number that generates a hunt's island; shown on the Run Summary. | §3 |

### Built from

- DH structure: `DH: Assets/Scripts/GameController.cs` (boss-first win, timer loss), `TurnData.cs` (6 sections), `Map/Generators/MapGeneratorClassic.cs` (center start), `Map/MapElementSprings.cs` (hover springs); research note `dh_gameplay.md` §5.
- DD systems: the modules listed above; research synthesis `00_synthesis.md` §1-§2.

### Decisions made here

- The fantasy states the targets in player terms: level 12-13 at the boss (§3's targets with the hunt XP rate, ×1.1 Standard and ×0.9625 Expert; Expert 19-20; the Standard cap only by thorough play, the Expert cap about turn 1,700), the full kit of 5-7 abilities, about 40 minutes.
- Pillar 1 commits to "a 100 % clear does not fit in the timer" (sized in §3).
- The Warden plus Morvath is the suggested first hunt (simplest rules: no gate, no required structures).
- Monster Hunter is named as the reference for the hunt fantasy (clues, tracking, preparation, one big fight).
- Glossary additions beyond the sheet's list: turn (round), hunt XP rate, Hunter's Gamble, WorldDirector, seed. The rank entry follows §6.10: a champion is a layer on its kind's rank, not a rank.

### Open questions

- None specific to this section. The cross-section questions it touches are §20 Q6 (the Pyromancer against Pyraxis's Fire resistance, §2), §20 Q3 (Hunt Again after a Random hunt, §3) and §20 Q44 (Expert ability depth, §3). XP pacing is decided: the hunt XP rate (§3, §6).
