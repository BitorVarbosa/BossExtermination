# Codebase status after phase B (2026-11-30)

A short, current map for phase C and the phases after it. The code is DailyDungeonGodot (DD) minus the features the GDD
drops, with BE's naming adopted (phase A), plus BE's core systems built by phase B: the five modules of the wave (B2
heroes, B3 creatures, B4 world, B5 POIs, B6 bosses), the slice art and the integration (B7a `WorldSession`, the round
and the corruption clock; B7b the golden simulation, the timing tests and the switch). **The game is the hunt**: the
boot opens the start screen, Start plays the default hunt (`App.dev_selection()`: the Warden against Morvath on
Standard) in the world scene on `WorldSession`, and its end opens the Run Summary. DD's dungeon run is retired; the
view, the HUD and the windows are still DD's, adapted only as far as drawing and playing the island needs (phase C
rewrites them at 128 px). History and numbers of phase A: `BASELINE.md`. The contracts of the wave: `CONTRACTS.md`.
Each module's report: `status/<module>.md`; the integration's (the API phase C builds on, B7b's decisions and
leftovers): `status/integration.md`. The rules for running and checking: `CLAUDE.md`.

## Checks at the end of phase B (B7b, mirror `mirror_b7b`)

| Check | Result |
|---|---|
| `tools/check_scripts.gd` | **CHECK OK 791 scripts, 20 scenes**, 0 warnings with `-d --ignore-error-breaks` |
| Whole suite, `tests/test_runner.tscn` | **TESTS: 2364 passed, 0 failed** (194 files), 414 s (the runner's `TIME` line) |
| Smoke run (`BE_SMOKE=1`, headless and windowed) | **SMOKE OK**: the island loads, 30 rounds play through the input with the views and the HUD checked, the capture, the abandon, the Run Summary |

Phase A ended at 657 scripts and 2,228 tests in 164 files; the wave brought 819 scripts and 2,507 tests in 202 files;
B7a 828 scripts and 2,560 tests in 207 files. B7b retired DD's dungeon run (17 test files and the test functions of
floors, the descend, the stairs and the leave in 20 others; DD's autoplay and balance-sweep tools) and added 5 test
files, so the suite runs in about 7 minutes instead of about 20 (DD's generated floors were its slow part).

The hunt's numbers (`status/integration.md` §6): the golden simulation pins seed 12345's world hash (1813619889) and its
300-round state; the headless hunt ends DIED after 640 turns; a round at 40 actors takes 0.071 of the reference
workload (budget 0.11, about 8 ms), the island's build and adoption 7.0 × (budget 10 ×), and the worst case (stage 6,
68 director undead and 40 roamers in the bubble) 0.25 of it, **over GDD §18.8's 16 ms (0.22)**: about 18.5 ms on the dev
machine after B7b's speed work (34.5 ms before). The test guards 0.32 and reports the miss.

## The map

The layers are DD's (CLAUDE.md "Key rules"): `scripts/core` is the pure simulation (no nodes, no autoloads),
`scripts/game` the autoloads and flow, `scripts/view` and `scripts/ui` the presentation. "BE" marks what phase B built;
"DD" what stays of DD's code until its owner replaces it.

### Core (`scripts/core/`)

| Folder | What it holds | Next |
|---|---|---|
| `heroes/` | **BE:** `CharacterDef`, `AbilityUnlock`, `KitEntry`, `HeroState` (level, XP, points, focus, hotbar), `HeroBuilder`, `LevelUp`, `AbilityBook`, `HuntRewards`; the lifts from `party/`. **DD:** `HeroClassDef`, `RaceDef`, `HeroRules`, `StatDerivation` (the engine tests' arena hero) | — |
| `progression/` | `Experience` and `SkillPoints`, each with a BE mode (`for_hero`) beside DD's | — |
| `items/` (+ `affixes/`, `drops/`, `facets/`) | DD's inventory, equipment, forge, rarity, requirements; **BE:** `ItemLevel`, `ItemRolls`, `PickupRules`, `AffixRules`, the drop tables and pools, `CreatureDrops` | — |
| `skills/`, `conditions/` | DD's pipeline; **BE:** Dash, Recall, Nourish, the heal pool, Blink's leap | — |
| `combat/` (+ `passives/`) | DD's damage pipeline with B0's hooks; the passives (DD's ten families extended, BE's `StatPassive`, `OnKillPassive`, `DeathWardPassive`, `AuraPassive`, `BossWardPassive`, `PhasePassive`) | — |
| `ai/` | `EnemyBrain` with BE's layer (island creatures), DD's 13 behaviours, `BruteBehavior`, `SummonerBehavior.max_summons`; **B7b:** windowed paths with blocker masks, kept roam and chase paths | D (tuning) |
| `creatures/` | **BE:** the dispositions, `RoamIdle`, `Dispositions`, `Leash`, `Roaming`, `Flee`, `FarMover`, `CreatureSpawns`, `ChampionMaker`, the champions | — |
| `entity/` | `Entity`, `EntityRegistry` (**B7b:** the summons index), item piles, `tall_look` | — |
| `levels/` | Level rules (+ `levels.rules_be`), `RingBands`, monster levels, ranks, hazards; **DD:** floor bands and the floor-boss files (`bosses`, `boss_lair`, `boss_room`, `boss_rules`, `boss_theme`), still referenced by the AI, the entity, death and the view | DD's boss files go when nothing reads them |
| `world/` | **BE:** `WorldMap`, `WorldConfig`, `WorldRegion`, `BuiltWorld`, the `WorldBuilder` and its steps, `Occupancy` (8 × 8 buckets; **B7b:** `hazard_at`), `EntityFactory` | — |
| `dungeon/` | **DD leftovers:** `Spawner`'s helpers (GDD §18.4: `is_choke`, `access_cells`, `spawn_on`, `roll_loot`, the chest weights) and `RawMap` (`room_center`). B7b retired the BSP generator, `FloorBuilder`, `Dressing` and the population loop | — |
| `pois/` (+ `trade/`), `quests/`, `map/` | **BE:** POIs, trade, quests, Lair Intel, map markers | — |
| `bosses/`, `director/` | **BE:** Morvath's spawn, phases, structures, gate, the Undead Rising director (**B7b:** `UndeadRising.raise`) | — |
| `turns/` | `TurnSystem` (the hunt's round; the bare round of the engine tests' arenas), `Scheduler` (**B7b:** a membership set), `ActivityBubble` (**B7b:** packed sort keys), the actions (B7b retired `DescendAction` and `EncounterAction`) | — |
| `util/` | `SeededRng`, `SeedService`, `Dir8`, LOS, `Fov`, `Pathfinder` (**B7b:** the windowed search inlined, `mask_of`), hooks (**B7b:** the lone-handler dispatch), `Stat` | — |
| `run/` | **BE:** `WorldSession` (the hunt), `CorruptionClock`, `RunSelection`, `RunResult`, `RunTracker`, `RunQueries`; `RunSession`, the base every run shares and the engine tests' bare arena run (B7b retired its dungeon: floors, descend, leave, encounters); **DD:** `PlayerBuilder` (the arena hero) | fold `RunSession` into `WorldSession` when the arena tests no longer need DD's hero |
| `encounters/`, `market/` | **DD leftovers:** the data classes `GameConfig` and `DB` still type (`Encounter`, `EncounterDef`, `EncounterRules`; `MarketStock`, `MarketRules` and the goods B5's trade types). B7b retired the encounter runtime (`Encounters`, `EncounterRoll`) | — |
| `party/`, `save/` | **DD:** `CompanionBrain` (`test_party_lifts`); `PlayerProfile`, `StartingKit` (the arena hero) | — |
| `visual/`, `enums.gd` | `VisualEvent` (+ `announce`, `convert_beat`, the seen stamp), the enums | — |

### Game, presentation, content

| Folder | What it holds | Next |
|---|---|---|
| `scripts/game/` | `DB`, `Settings`, `DisplayScale`, `App` (the start screen → the hunt → the Run Summary), `Audio`, boot, **`WorldScene`** (`scenes/world/world.tscn`, was DD's dungeon scene: it runs `WorldSession`), `SmokeCheck`; `checks/` | C5 |
| `scripts/view/`, `scripts/ui/`, `scenes/` | DD's presentation, adapted for the island: the scene builds the island's views (`ReplayPlayer.adopt_views`), `HeroProgress` feeds the HUD from `HeroState`, a bodiless hero is drawn from its template; `RunDialogs` (escape menu, abandon, quit). DD's header lines, floor banner, stairs and exit branches remain | C1-C5 |
| `data/` | DD's content (the engine tests' arena runs and DD's monsters, items and skills); BE's content of M3a (`characters/`, `affixes/`, `drops/`, `creatures/`, `world/`, `biomes/`, `pois/`, `npcs/`, `traders/`, `quests/`, `bosses/`, `structures/`, `director/`, BE ids in DD's folders) | — |
| `assets/` | DD's `audio/`, `dcss/`, `fonts/`, `icons/`; BE's `sprites/`, `ui/`, `icons/`, `manifest_*.json` | C1, C2 |
| `tools/` | `check_scripts`, the theme and the content tables, the screenshot tool (still DD's states), `ui_gallery`; B7b removed DD's autoplay and balance sweep | C, D (`tools/balance/hunt_bot.gd`) |
| `tests/` | The engine's tests (DD's on bare arenas, the modules'), the hunt's (`test_run_world_*`, `test_turns_hunt_round`, `test_run_clock`, **B7b:** `test_golden_hunt`, `test_hunt_timing`, `test_hunt_headless`, `test_hunt_paths`); fixtures `RunFixture` (bare arena; `RunFixture.hunt`), `HuntFixture` (+ `HuntBot`) | — |

## What remains (GDD §18.4, `M3A_PLAN.md`)

| Phase | Work |
|---|---|
| C1-C5 | theme and skin (Kelp & Coral), `DungeonView` → `WorldView` (128 px, lazy views, unseen beats at 0 s), HUD, windows, menus (Boss and Character Selection, the endings, the Run Summary's blocks) |
| D, E | feel, balance, the hunt bot's pacing run (and the worst-case round budget), verification |

## Known issues and leftovers

- **The worst-case round misses GDD §18.8's 16 ms** (about 18.5 ms on the dev machine): `status/integration.md` §6.2 has
  the profile; phase D tunes it.
- **DD's leftovers** (`status/integration.md` §6.4): `RunSession` as the arena run's base with DD's hero
  (`PlayerBuilder`, `PlayerProfile`, classes and races), DD's dungeon type and floor-boss files, the encounter and
  market data classes, WorldMap's DD members, the stairs and exit branches of the HUD and the map, the floor banner,
  `DungeonContext` and `DungeonView`, the screenshot tool's DD states; `game_config.tres`'s `levels` (DD's; the hunt
  plays a copy with BE's rules).
- **Theme leftovers (C1):** `ui/skin/logo.png`, DD's samples in `tools/ui_gallery.gd`, the dropped screens'
  variations, `icon.svg`.
- **Placeholders the wave left:** BE biomes carry a `BiomeTiles` file only for the frozen `DB._check_biome` (the DD view
  draws the island with them); the creature XP rewards are placeholders inside their tiers' bands.
- **Advisory warnings:** `ChecksHeroes` `push_warning`s Charge's and Cleave's cooldowns at every content load.
- A headless import rewrites `default_bus_layout.tres` in a mirror; do not copy it back (CLAUDE.md).
- DD's load-sensitive `test_ui_spring::test_64_live_springs_step_within_their_budget` can fail on a loaded machine
  (it did on the committed HEAD before the wave too).
