# Codebase status after phase C (2026-11-30)

A short, current map for phases D and E. The code is DailyDungeonGodot (DD) minus the features the GDD drops, with BE's
naming adopted (phase A), plus BE's core systems (phase B: the five modules of the wave, the slice art, `WorldSession`,
the golden simulation) and BE's presentation (phase C: C1 the Kelp & Coral theme, C2 the 128-px world view, the UI
wave C3 HUD and play, C4 windows and tooltips, C5 menus, flow and endings, and gate C, which merged the wave). **The
game is the hunt, from the boot to the Run Summary**: Boot → Main Menu → Boss Selection (Morvath; the other three bosses
and Random shown, Random drawing Morvath) → Character Selection (the Warden; the Ranger and the Pyromancer shown locked)
→ the Hunter's Curtain → the hunt on `WorldSession` in the world scene → the ending (Victory, YOU DIED, CORRUPTED, or
none for an abandon) → the Run Summary → Hunt Again, New Hunt or the Main Menu. History and numbers of phase A:
`BASELINE.md`. The core contracts: `CONTRACTS.md`. Each module's report: `status/<module>.md` (`integration.md` is the
session API; `c1_theme.md` the palette, variations, fonts and springs; `c2_world_view.md` the view;
`c3_hud.md`, `c4_windows.md` and `c5_menus.md` the UI wave). The rules for running and checking: `CLAUDE.md`.

## Checks at the end of phase C (gate C, mirror `mirror_gate_c`)

| Check | Result |
|---|---|
| `tools/check_scripts.gd` with `-d --ignore-error-breaks` | **CHECK OK 843 scripts, 20 scenes, 0 warnings** |
| Whole suite, `tests/test_runner.tscn` | **TESTS: 2449 passed, 0 failed** (203 files), 505 s (the runner's `TIME` line) |
| The wave as the agents left it, before the gate's fixes | CHECK OK 843 scripts; TESTS: 2441 passed, 0 failed (the 12 failures of the agents' own runs had been fixed by them after those runs) |
| Windowed playthrough (1920 × 1080, canvas 960 × 540; one state at 800 × 450) | the flow played through its real scenes and keys by a capture driver kept outside the repository; 102 captures reviewed, kept in the session scratchpad's `review_c/` |

Phase B ended at 791 scripts and 2,364 tests in 194 files (B7b). C1 and C2 brought 798 scripts and 2,362 tests in 195
files; the UI wave and the gate end at 843 scripts and 2,449 tests in 203 files.

## The map

The layers are DD's (CLAUDE.md "Key rules"): `scripts/core` is the pure simulation (no nodes, no autoloads),
`scripts/game` the autoloads and flow, `scripts/view` and `scripts/ui` the presentation. "BE" marks what BE built; "DD"
what stays of DD's code until its owner replaces it.

### Core (`scripts/core/`)

Unchanged in phase C except gate C's alert lines (`EnemyBrain.subject_of`: "Morvath notices you!", no article before a
name of its own). The table of phase B stands:

| Folder | What it holds | Next |
|---|---|---|
| `heroes/` | **BE:** `CharacterDef`, `AbilityUnlock`, `KitEntry`, `HeroState` (level, XP, points, focus, hotbar), `HeroBuilder`, `LevelUp`, `AbilityBook`, `HuntRewards`; the lifts from `party/`. **DD:** `HeroClassDef`, `RaceDef`, `HeroRules`, `StatDerivation` (the engine tests' arena hero) | — |
| `progression/` | `Experience` and `SkillPoints`, each with a BE mode (`for_hero`) beside DD's | — |
| `items/` (+ `affixes/`, `drops/`, `facets/`) | DD's inventory, equipment, forge, rarity, requirements; **BE:** `ItemLevel`, `ItemRolls`, `PickupRules`, `AffixRules`, the drop tables and pools, `CreatureDrops` | — |
| `skills/`, `conditions/` | DD's pipeline; **BE:** Dash, Recall, Nourish, the heal pool, Blink's leap | — |
| `combat/` (+ `passives/`) | DD's damage pipeline with B0's hooks; the passives (DD's ten families extended, BE's `StatPassive`, `OnKillPassive`, `DeathWardPassive`, `AuraPassive`, `BossWardPassive`, `PhasePassive`) | — |
| `ai/` | `EnemyBrain` with BE's layer (island creatures), DD's 13 behaviours, `BruteBehavior`, `SummonerBehavior.max_summons`; windowed paths with blocker masks | D (tuning) |
| `creatures/` | **BE:** the dispositions, `RoamIdle`, `Dispositions`, `Leash`, `Roaming`, `Flee`, `FarMover`, `CreatureSpawns`, `ChampionMaker`, the champions | — |
| `entity/` | `Entity`, `EntityRegistry` (the summons index), item piles, `tall_look` | — |
| `levels/` | Level rules (+ `levels.rules_be`), `RingBands`, monster levels, ranks, hazards; **DD:** floor bands and the floor-boss files, still referenced by the AI, the entity, death and the view | DD's boss files go when nothing reads them |
| `world/` | **BE:** `WorldMap`, `WorldConfig`, `WorldRegion`, `BuiltWorld`, the `WorldBuilder` and its steps, `Occupancy`, `EntityFactory` | — |
| `dungeon/` | **DD leftovers:** `Spawner`'s helpers and `RawMap` (`room_center`) | — |
| `pois/` (+ `trade/`), `quests/`, `map/` | **BE:** POIs, trade, quests, Lair Intel, map markers | — |
| `bosses/`, `director/` | **BE:** Morvath's spawn, phases, structures, gate, the Undead Rising director | — |
| `turns/` | `TurnSystem` (the hunt's round; the bare round of the engine tests' arenas), `Scheduler`, `ActivityBubble`, the actions | — |
| `util/` | `SeededRng`, `SeedService`, `Dir8`, LOS, `Fov`, `Pathfinder`, hooks, `Stat` | — |
| `run/` | **BE:** `WorldSession` (the hunt), `CorruptionClock`, `RunSelection`, `RunResult`, `RunTracker`, `RunQueries`; `RunSession` (the base, and the engine tests' bare arena run); **DD:** `PlayerBuilder` (the arena hero) | fold `RunSession` into `WorldSession` when the arena tests no longer need DD's hero |
| `encounters/`, `market/`, `party/`, `save/` | **DD leftovers** the content classes and the engine tests still type | — |
| `visual/`, `enums.gd` | `VisualEvent` (+ `announce`, `convert_beat`, the seen stamp), the enums | — |

### Game and flow (`scripts/game/`)

| File | What it does |
|---|---|
| `app.gd` (App) | C5: every scene change runs the Hunter's Curtain with its emblem (the title, the boss's portrait over "RAISING THE ISLAND…", a Random hunt's card flipped by `RandomReveal` inside the held curtain, the result word); `start_run`, `end_run`, `go_to_menu`, `discard_next_result` (Quit to Menu), the session's last choices, `hunt_again_selection` |
| `boot.gd` | C5: the title in `DisplayLabel`, "LOADING CONTENT…", DD's spinner and error dialog |
| `world_scene.gd` (WorldScene, `scenes/world/world.tscn`) | builds the hunt (`WorldSession`), the `WorldContext`, binds every part, `UiPalette.set_hunt`, the arrival (`play_arrival`: intro zoom, sidebar slide-in), the endings (`scenes/ui/endings/endings.tscn` on the Curtain layer until its `finished`), the window's close request (C5's quit dialog); a bare arena run keeps DD's curtains |
| `settings.gd` (Settings) | C5's BE rows: Creature plates, Quest tracker, Auto-pickup, Confirm long rests (DD's Light and Confirm descending kept readable as `RETIRED`) |
| `db.gd`, `display_scale.gd`, `audio.gd`, `smoke_check.gd`, `checks/` | DD's, with BE's validators (phase B) |

### Presentation (`scripts/view/`, `scripts/ui/`, `scenes/`, `ui/theme/`)

| Folder | What it holds |
|---|---|
| `ui/theme/`, `tools/theme/`, `scripts/ui/framework/` | C1: the Kelp & Coral theme (`UiPalette`, the variations, Doto and Handjet), DD's window, tooltip, toast, dialog and spring framework with DH's channels (`UiSpring.dh`, `UiMotion.lock_scale`, `panel_rise`, `make_static`…) |
| `scripts/view/` | C2: `WorldView` (128-px cells at zoom 0.5, terrain layers, fog, lazy views, plates, shadows, remains), `EntityView`, the replay at 128 px (unseen beats at 0 s), `WorldMapTexture` + `world_map.gdshader` (C4); gate C: `wash_corruption`, the Creature plates setting, mipmapped sprites drawn Nearest-with-mipmaps |
| `scripts/ui/hud/` | C3: the sidebar (Hunt band: `CorruptionBar`, `BossTracker` with name and gate chip only; the header; the pool bar; six commands), `ObjectiveTracker`, `BossBar`, the banners' queue (`FloorBanner`), `HuntToasts`, `CorruptionFx`, `HuntMoments` (every ANNOUNCE id), `HudFlights` (level-up and ability flights), the 28 × 28 minimap |
| `scripts/ui/play/` | C3: `WorldContext` (gate C retired DD's `DungeonContext` name), `PlayActs` (POI bumps, E, clicks), `TravelGraph` (AStarGrid2D travel), the travel flag (`>`), `RunDialogs` (the hunt's Pause and quit dialog are C5's `PauseMenu`; DD's for arena runs) |
| `scripts/ui/windows/`, `scripts/ui/tooltips/` | C4: the Character window (BAG, STATS with Auto-assign, SKILLS with locked abilities, the TRADE tab), Inspect, the Quest Log, the World Map (Island/Region/Local, Recall mode), the POI dialogs (quest giver, fountain, clue site, campfire), Messages; the hunt's tooltips (`PoiTooltips`, `QuestTooltips`, `MapTooltips`, item levels, dispositions); `WindowManager`'s seams (`interact_poi`, `open_quests`, `open_map_at`, `open_recall`, `map_flag`, `is_exclusive_open`) |
| `scripts/ui/menu/`, `scripts/ui/endings/` | C5: `MainMenu` with `HomeScreen` (title, camp diorama), `BossSelectScreen`, `CharacterSelectScreen` (a scrolling roster), Settings and Help (static), `RunSummaryScreen` (the §3 blocks), `PauseMenu`, `HunterCurtain`, `RandomReveal`, `MenuMotion`, `MenuStage`; `Endings` (Victory, YOU DIED, CORRUPTED, the abandon's fade); display content `data/bosses/bosscard_*.tres`, `data/characters/roster_*.tres` |
| `tools/` | `check_scripts`, the theme and content tables, `dev/write_project_input.gd` (gate C ran it: `travel_flag` `>`, `toggle_quests` L, no vi keys by default), `ui_gallery`; the screenshot tool still stages DD's states (phase E rebuilds it) |
| `tests/` | the engine's, the modules', the hunt's, the UI wave's (`test_hud_hunt`, `test_play_hunt`, `test_c4_hunt_windows`, `test_menus_*`) and gate C's `test_gate_c_seams` |

## Gate C (the merge of C3, C4 and C5)

- **Seams:** the endings scene typed and wired on `run_ended` (no class lookup); `RunDialogs` opens `PauseMenu` and its
  quit dialog directly in a hunt; the HUD calls the windows directly (`toggle_quests`, `open_map_at`, `is_quests_open`,
  `map_flag`, `interact_poi`, `open_trade`, `open_poi`); a quest row's click opens the Quest Log on its quest
  (`ObjectiveTracker.quest_requested`); the Scroll of Recall opens Recall mode from the hotbar too
  (`PlayerInput.request_item`); `WindowManager.is_exclusive_open()` (the World Map or a POI dialog: the banners wait and
  the tracker hides under both); `DungeonContext` retyped to `WorldContext` everywhere and deleted.
- **Frozen-file requests settled:** `project.godot`'s input map rewritten by `write_project_input.gd`;
  `TooltipView`'s header fits 128-px item art in its 32-px well; `WorldView.wash_corruption(seconds)` (the victory's
  wash); the Creature plates setting read by the view (Off, Threats only, On); the 128-px sprites and terrain imported
  with mipmaps and the world drawn Nearest-with-mipmaps (cleaner at UI factor ×1, identical at ×2); GDD §18.1's
  oversampling and clear-colour lines.
- **Fixes from the playthrough:** DD's circle dropped from a hunt's and the menus' ability tooltips, and the pool named
  ("2 Energy") in tooltips, the aiming panel, the hotbar caption and the STATS rows ("+5 Energy"); the Lair Intel pips
  drawn as the theme's IntelPip diamonds (the 12-px glyph read as an arc); "Morvath notices you!" (no article).
- **Not needed:** `EntityTemplate.remains` — every creature of the slice resolves by its body family (flesh → blood,
  the undead → bones, the Living Armor → shards); the Fire Imp and the Porcelain Marionette (M3b) will need it.

## What remains (GDD §18.4, `M3A_PLAN.md`)

| Phase | Work |
|---|---|
| D | juice tier 1 checks (§16.14), audio cues, the hunt bot and the Warden-and-Morvath pacing run, tuning (and the worst-case round budget) |
| E | windowed playtests, the screenshot tool on the island, fixes, Windows builds, the user's review |

## Known issues and leftovers

- **Not built yet (the UI wave's lists):** the travel flag's ground pennant and edge arrow, "[>] Resume travel", the
  discovery and "edge of the known map" stops (C3); GDD §4.6's long-rest confirmation chip and BE rest chips; the
  In-view rows' disposition stripes; BE's onboarding tips (DD's `tips.gd`); the boss bar's GUARD chip (no Guard stat);
  the level-up "×2" chip; the World Map's coast outline and marker pings on reopening; the Bag's Armor stat and "Equips
  up to item level N"; DD's grade and scaling lines in item tooltips (C4).
- **Settings without a reader:** Auto-pickup and Confirm long rests (the core's pickup and rest know no setting yet).
- **Framework and content requests left open:** a native `hunt` toast tone (`HuntToasts` restyles DD's toast);
  `Overlay.show_tooltip` and context menus over exclusive windows (C4's windows call the presenter and draw their own
  menu); `BossDef.short_name` and `BossDef.counters` (`HuntStatus` derives them); `WorldMapTexture`'s sea and silhouette
  colours as `UiPalette` tokens; the audio cues `stage_gong`, `intel_gain`, `region_discovered`, `ability_learned`,
  `quest_ready`, `structure_shatter`, `boss_roar_morvath` (skipped through `Audio.has_cue`); the Pause's own Abandon and
  Quit to Menu confirmations are not `RunDialogs.dialog_of` kinds.
- **The worst-case round misses GDD §18.8's 16 ms** (about 18.5 ms on the dev machine), and a busy fight's frames
  spike in the emulated editor (`status/c2_world_view.md` §6): phase D measures them on the export template.
- **DD's leftovers** (`status/integration.md` §6.4): `RunSession` as the arena run's base with DD's hero, DD's dungeon
  type and floor-boss files, the encounter and market data classes, WorldMap's DD members, the stairs and exit
  branches of the HUD tooltips and the map, the retired input actions `descend`, `leave` and `apply` (defined, unbound),
  the screenshot tool's DD states, `WorldLight` and `BloodView` (waiting, GDD §17.7).
- **Placeholders:** BE biomes carry a `BiomeTiles` file only for the frozen `DB._check_biome`; the creature XP rewards
  are placeholders inside their tiers' bands; the camp diorama of the Main Menu is drawn from tiles and props in code.
- **Advisory warnings:** `ChecksHeroes` `push_warning`s Charge's and Cleave's cooldowns at every content load.
- A headless import rewrites `default_bus_layout.tres` in a mirror; do not copy it back (CLAUDE.md).
- DD's load-sensitive `test_ui_spring::test_64_live_springs_step_within_their_budget` can fail on a loaded machine.
