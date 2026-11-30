# Codebase status after phase B's module wave (2026-11-30)

A short, current map for B7 (integration) and the phases after it. The code is DailyDungeonGodot (DD) minus the
features the GDD drops, with BE's naming adopted (phase A), plus BE's core systems built beside DD's run by the five
modules of phase B's wave (B2 heroes, B3 creatures, B4 world, B5 POIs, B6 bosses) and the slice art. The game still
boots to a text title, opens a placeholder start screen and plays **DD's dungeon run** (rule 6 of `CONTRACTS.md`: DD's
run and its tests stay green until B7 retires them): nothing calls BE's systems yet. B7 writes `WorldSession`, which
builds the island and wires the modules (`CONTRACTS.md` "Amendments after the wave" lists every call, adapter and
request). History and numbers of phase A: `BASELINE.md`. The contracts of the wave: `CONTRACTS.md`. Each module's own
report (what is done, its API, its decisions, its requests): `status/<module>.md`. The rules for running and checking:
`CLAUDE.md`.

## Checks at the gate (the wave's combined tree)

| Check | Result |
|---|---|
| `tools/check_scripts.gd` | **CHECK OK 819 scripts, 20 scenes**, 0 warnings with `-d --ignore-error-breaks` |
| `build_tables.gd -- --check` (in-process: `test_content_tables`) | no drift |
| Whole suite, `tests/test_runner.tscn` | **TESTS: 2507 passed, 0 failed** (202 files), 969 s (the runner's `TIME` line) |

Phase A ended at 657 scripts and 2,228 tests in 164 files; B0 (contracts) and the wave brought them to 819 scripts and
202 test files (the wave: 37 new test files). The world build's median in that run: 678 ms (7.1 × the reference
workload, budget 10 ×); the field of view: 0.64 ms a round.

The gate's only fix to reach green: `EntityTooltips.behaviour_text` (B7's file) now reads BE's disposition layers, so
`test_tooltips_world::test_every_enemy_behaviour_has_its_sentence` passes (`CONTRACTS.md` 13.9). No id or path
differed between modules and no table had drifted. Two later full runs (with a bubble change since taken back, see
`CONTRACTS.md` 13.9) fell on a machine about three times slower than usual (the world build's reference workload 234-285
ms instead of 96 ms; 1,665 and 2,734 s): every test passed except DD's load-sensitive
`test_ui_spring::test_64_live_springs_step_within_their_budget` (0.83-0.87 ms a frame for its 0.5 ms margin), which
failed the same way on the committed HEAD before the wave (0.86 ms). A slow machine can fail it again.

## The map

The layers are DD's (CLAUDE.md "Key rules"): `scripts/core` is the pure simulation (no nodes, no autoloads),
`scripts/game` the autoloads and flow, `scripts/view` and `scripts/ui` the presentation. "BE" marks what the wave
built; "DD" what stays for DD's run until B7 retires it.

### Core (`scripts/core/`)

| Folder | What it holds | Owner, next |
|---|---|---|
| `heroes/` | **BE:** `CharacterDef`, `AbilityUnlock`, `KitEntry`, `HeroState` (level, XP, points, focus, hotbar), `HeroBuilder`, `LevelUp`, `AbilityBook`, `HuntRewards` (kill-XP factors); the lifts from `party/` (`PointAllocator`, `FocusBuildDef`, `SkillUnlock`, `CompanionArchetypeDef`, `MemberBuilder`, `MemberSkills`). **DD:** `HeroClassDef`, `RaceDef`, `HeroRules`, `StatDerivation` | B2; DD's classes and races go with DD's run (B7) |
| `progression/` | `Experience` and `SkillPoints`, each with a BE mode (`for_hero`) beside DD's | B2 |
| `items/` (+ `affixes/`, `drops/`, `facets/`) | DD's inventory, equipment, forge, rarity, requirements; **BE:** `ItemLevel`, `ItemRolls`, `PickupRules`, `affixes/` (`AffixRules`; DD's `PropertyDef`, `SmithRules` moved here from `smith/`), `drops/` (`DropTable`, `DropEntry`, `LootPool`, `LootPoolEntry`, `CreatureDrops`) | B2 |
| `skills/`, `conditions/` | DD's pipeline; **BE:** `DashEffect`, `RecallEffect`, `RecallPredicate`, `NourishEffect`, `HealPoolConditionEffect`, BlinkEffect's leap, "No enemy in reach."; stun immunity of hunt bosses and structures | B2 |
| `combat/` (+ `passives/`) | DD's damage pipeline with B0's hooks (`WILL_TAKE_LETHAL`, `VICTIM_ALERTED`, `ENTITY_DYING`, `ENTITY_DIED`, `DID_KILL`); passives: DD's ten families extended (Vampiric `percent`, brands and on-hit `trigger` and `element_filter`, Thorns `condition`), **BE:** `StatPassive`, `OnKillPassive`, `DeathWardPassive` (implemented), `AuraPassive`, `BossWardPassive`, `PhasePassive` | frozen except the passives (B2, B6) |
| `ai/` | `EnemyBrain` with BE's layer (active only for island creatures: a home is set), DD's 13 behaviours, **BE:** `BruteBehavior`, `SummonerBehavior.max_summons`; `party_member_within` is now `hero_within` | B3 |
| `creatures/` (**new**) | **BE:** the disposition layers (`RoamIdle`, `PassiveBehavior`, `TimidBehavior`, `SkittishBehavior`), `Dispositions`, `Leash`, `Roaming`, `Flee`, `FarMover`, `CreatureSpawns`, `ChampionMaker`; the champions lifted from `champions/` (`Champions`, `ChampionRoll`, `ChampionRoom`, `ChampionRules`, `ChampionPowerDef`, `ChampionNameDef`) with BE's layer | B3 |
| `entity/` | `Entity` (B0's BE fields), registry, item piles (never on a POI), `tall_look` | B3 |
| `levels/` | Level rules (+ `LevelRules.ID_BE`), `RingBands` (**BE**), monster levels, ranks; DD's floor bands, hazards and boss files (`bosses`, `boss_lair`, `boss_room`, `boss_rules`, `boss_theme`) | B3; DD's boss files go with DD's run |
| `world/` | **BE:** `WorldMap` (terrain, regions, biomes, sight blockers, site footprints, `update_view`), `WorldConfig`, `WorldRegion`, `BuiltWorld`, `PlacedSite`, `QuestSlot`, the `WorldBuilder` and its steps (`IslandShaper`, `RegionCutter`, `SitePlanner`, `ObstaclePlacer`, `StructureStamper`, `CreaturePlacer`, `LootPlacer`, `BossPlacer`, `WorldValidator`), `WorldBuildRequest`, `WorldBuildState`, `WorldSitePlan`, `WorldGeometry`, `BlockerMasks`; `Occupancy` (8 × 8 buckets), `EntityFactory` | B4 (`occupancy.gd` B3) |
| `dungeon/` | **DD:** BSP generator, `FloorBuilder`, `Spawner` (+ `access_cells`), `Dressing`, `RawMap` | DD's run; B7 retires |
| `pois/` (**new**, + `trade/`) | **BE:** `Pois`, `PoiSite`, `FountainState`, `ClueSiteState`, `PoiAction`, `PoiWorld` (the module's entry object), `PoiSetup`, `HuntText`, `PoiDef`, `NpcDef`; `trade/`: `PriceBook` (lifted from `market/`), `TraderDef`, `TraderSupply`, `TraderWare`, `TraderStock`, `TraderState`, `TradeSession` | B5 |
| `quests/` (**new**) | **BE:** `QuestBook` (the GDD's `Quests`), `QuestState`, `QuestRewards`, B0's quest data classes | B5 |
| `map/` (**new**) | **BE:** `LairIntel`, `MapMarkers`, `MapMarker` | B5 |
| `bosses/` | **BE:** `BossDef`, `BossKitEntry`, `BossPhase`, `StructureDef`, `GuardianEntry`, `BossState`, `BossSpawn`, `BossGate`, `BossPhaseContext`, `Lair`, `HuntBossBehavior`, `Structures` | B6 |
| `director/` (**new**) | **BE:** `DirectorRule`, `UndeadRisingRule`, `DirectorRunner`, `UndeadRising`, `WorldDirector` | B6 |
| `turns/` | DD's `TurnSystem`, scheduler and actions; **BE:** `ActivityBubble` (B3; the boss structures must still become members, B6's request) | B7 (`activity_bubble.gd` B3) |
| `util/` | `SeededRng`, `SeedService`, `Dir8`, LOS, `Fov` (+ `view_box`, `compute_box`; its cache counts only ROCK and TREE as walls), `Pathfinder` (+ the search window), hooks, `Stat` | frozen except `fov.gd` (B4), `pathfinder.gd` (B3) |
| `defs/` | The content classes; B0's BE additions (`BiomeDef`, `TerrainLook`, `SetPieceDef`, `SetPieceCell` (+ `terrain`, `tile`, `role`), `SpawnEntry` (+ `min_ring`, groups, followers)) | frozen except B3's and B4's files |
| `run/` | **DD:** `RunSession`, `RunQueries`, `RunTracker`, `RunResult`, `RunSelection`, `PlayerBuilder` | B7: `WorldSession` |
| `party/` | Only `CompanionBrain` (`RunSession.fraction_of` and `test_party_lifts` still use it) | B7 retires |
| `encounters/`, `market/` | **DD:** the encounters (FloorBuilder, RunSession, the encounter window) and the Market's goods (`GameConfig.market`, DD's tests and tools) | B7 retires with DD's run |
| `save/` | **DD:** `PlayerProfile`, `StartingKit` | B7 retires |
| `visual/`, `enums.gd` | `VisualEvent` (+ `announce`, `convert_beat`), the enums (B0's BE values) | B7 |

Retired by the wave: `scripts/core/champions/` (→ `creatures/`), `scripts/core/smith/` (→ `items/affixes/`), six of
`party/`'s seven lifts (→ `heroes/`), `market/price_book.gd` (→ `pois/trade/`).

### Game, presentation, content

| Folder | What it holds | Next |
|---|---|---|
| `scripts/game/` | DD's autoloads (`DB`, `Settings`, `DisplayScale`, `App`, `Audio`), boot and the dungeon scene; `checks/`: B0's `ContentChecks` and the modules' plug-ins `ChecksHeroes`, `ChecksCreatures`, `ChecksWorld`, `ChecksPois`, `ChecksBosses` | B7, C2 |
| `scripts/view/`, `scripts/ui/`, `scenes/` | DD's presentation; `EntityTooltips.behaviour_text` reads BE's disposition layers (the gate) | C1-C5 |
| `data/` (DD) | `stats`, `conditions`, `skills`, `items`, `passives`, `entities`, `behaviors`, `bodies`, `champions` (+ BE's power fields and name pools), `config`, `dungeon`, `encounters`, `fx`, `heroes`, `levels`, `market`, `smith`, `audio` | DD's content stays for DD's run |
| `data/` (**BE**) | `characters/` (the Warden), `affixes/` (12 affixes and `affix.rules`), `drops/` (11 creature drop tables, the graveyard's, `pool.supplies`, `pool.rations`), `creatures/` (behaviours, stat blocks, the three spawn tables), `world/` (`world.standard`, the camp and guarded-shrine set pieces, chests, the loot pile), `biomes/` (Heartland Meadow, Whispering Woods, Necropolis), `pois/`, `npcs/`, `traders/`, `quests/` (`quest.rules`, 6 quests), `bosses/` (Morvath and the three locked cards), `structures/` (the Cursed Graveyard), `director/` (Undead Rising), `levels/levels_rules_be.tres`; BE ids in DD's folders: `gear.*` (40 bases), `consumable.*`, `food.*`, `valuable.coin_sack`, `questitem.grave_dust` (`data/items/`), `skill.warden.*`, `skill.use.*`, `skill.creature.*`, `skill.morvath.*`, `passive.warden.*`, `passive.affix.*`, `passive.creature.*`, `passive.morvath.*`, `passive.structure.*`, `cond.nourished`, `cond.chilled`, `cond.evading`, the 11 creature kinds in `data/entities/` | B7 fills `game_config.tres`'s BE roots |
| `assets/` | DD's `audio/`, `dcss/`, `fonts/`, `icons/`; BE's `sprites/` (characters, creatures, bosses, npcs, props, structures, items, terrain, and the slice's new `decals/`, `projectiles/`, `terrain/shore_masks/`), `ui/`, `icons/{abilities, map, glyphs}`, `manifest_*.json` | C1, C2 |
| `tools/content/` | DD's table pipeline (frozen core) plus BE's `tables_be_items.gd` and the tables `be_affixes.tsv`, `be_gear.tsv`, `be_supplies.tsv`, `be_pools.tsv` (documented in the tables README since the gate); `tables_drops.gd` builds the pools; `tables_quests.gd` builds nothing | — |
| `tests/` | DD's suite plus the wave's 37 files (`test_heroes_*`, `test_items_*`, `test_progression_*`, `test_drops_*`, `test_skills_warden`, `test_conditions_nourished`, `test_creatures_*`, `test_ai_pathing`, `test_bubble_activity`, `test_levels_rings`, `test_world_*`, `test_pois_*`, `test_trade_*`, `test_quests_*`, `test_intel_core`, `test_markers_core`, `test_bosses_*`, `test_structures_runtime`, `test_director_undead`) and the fixtures `heroes_fixture`, `world_fixture`, `pois_fixture`, `bosses_fixture` | B7: the golden simulation and timing tests of the hunt |

## The slice art (the art agent, wave of phase B)

45 new files under `assets/sprites/` with their `.import` files (imported at the gate) and manifest entries
(`manifest_figures.json` +3, `manifest_extra.json` +6, `manifest_props.json` +13, `manifest_terrain.json` +23): the
Wild Boar, Stag and Giant Rat; the Cursed Graveyard and its rubble; the three clue sites, Tamsin's Camp, Grave Dust;
open chests, coin piles; the Whispering Woods and Necropolis terrain; 16 shore masks (index NW·1 + NE·2 + SW·4 + SE·8,
white = water); remains decals; projectiles (64 × 64). The Woods' ground and rock and the Necropolis bog are recolours
marked for a redraw in the manifests; `open_grave.png`, `tamsins_camp.png` and `grave_dust.png` are weak results that
could not be retried (PixelLab's generations ran out; they refill on 2026-12-07).

## What remains (GDD §18.4, `M3A_PLAN.md`)

| Phase | Work |
|---|---|
| B7 integration | `WorldSession` (build the island, adopt it, the hero, the modules' installers and per-round calls: `CONTRACTS.md` "Amendments after the wave"), the round steps (bubble, world phase, clock and end checks), `CorruptionClock`, `RunResult`, `game_config.tres`'s BE roots, the adapters between modules, the golden simulation and timing tests of a hunt; then retire DD's run and its leftovers (each module's status file lists them) |
| C1-C5 | theme and skin (Kelp & Coral), `DungeonView` → `WorldView`, HUD, windows, menus |
| D, E | feel, balance, the hunt bot's pacing run; verification |

## Known issues and leftovers

- **DD's run is still the game**: everything BE built is reachable only from tests until B7.
- **DD names in code** stay until their owners are adapted: `DungeonScene`, `DungeonView`, `DungeonWindow`,
  `dungeon.basicruins`, `Bosses.daily_boss_floor`, `PlayerProfile`'s daily fields, the cue `jingle_daily`,
  `RunSelection.party_level`, and comments citing DD's DECISIONS and UI_DESIGN ids.
- **Theme leftovers (C1):** `ui/skin/logo.png` (DD's wordmark, pinned by `test_ui_framework_stone.gd`), DD's samples
  in `tools/ui_gallery.gd`, the dropped screens' variations, `icon.svg`.
- **Placeholders the wave left:** BE biomes carry a `BiomeTiles` file only for the frozen `DB._check_biome`; the chest
  templates keep a placeholder pool (`item.gold`) until B7 wires B2's roller into `WorldBuildRequest.loot_roller`; the
  creature XP rewards are placeholders inside their tiers' bands (BE's kill XP comes from the level rules).
- **Advisory warnings:** `ChecksHeroes` `push_warning`s Charge's and Cleave's cooldowns at every content load (GDD
  §8.10: cooldowns only warn).
- A headless import rewrites `default_bus_layout.tres` in a mirror; do not copy it back (CLAUDE.md).
