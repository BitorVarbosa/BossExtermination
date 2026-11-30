# Baseline: DailyDungeonGodot imported (phase A1, 2026-11-29)

The starting point of the subtractive port (M3A_PLAN.md, phase A): DailyDungeonGodot's code copied into BE unchanged
except for the renames below, imported, checked and tested in a mirror on this machine (Windows 11 on ARM, the
x86_64 Steam editor of Godot 4.7.2 running emulated).

## Results

| Check | Result |
|---|---|
| `tools/check_scripts.gd` | **CHECK OK 911 scripts, 31 scenes** (with `-d --ignore-error-breaks`: 0 warnings) |
| Whole suite, `tests/test_runner.tscn` | **TESTS: 3349 passed, 1 failed** (3,350 tests in 260 files) |
| First import of a fresh mirror (no `.godot/`) | **390 s** (a second fresh import: 416 s). It logs about 940 `ERROR` lines (textures and fonts the theme reaches before their own import), all gone on the next import (15 s, 0 errors) |
| Import of a fresh mirror with the project's `.godot/` cache | 122 s, 0 errors |
| `check_scripts.gd` | 50-75 s |
| Whole suite | **2,786 s** wall (46 min; the runner's `TIME` line: 2,759.4 s). Use `--timeout 7200`: the 3600 s limit is too close on this machine. The editor binary crashed at exit after the result line, as expected (the wrapper took the exit code from `TESTS:`) |

Slowest files (the runner's `TIME` line): `test_champions_core` 433.8 s, `test_encounters_core` 400.3 s,
`test_levels_scenarios` 280.9 s, `test_dungeon_floor` 210.1 s, `test_integration` 83.9 s, `test_dressing` 57.2 s,
`test_hud_world` 38.7 s, `test_hordes_named` 32.8 s. Slowest test: `test_encounters_core::test_a_floor_without_its_prop_is_the_floor_without_encounters`,
164.7 s. Most of the four slowest files are DD features the GDD drops (champion rooms, encounters, floors), so A2-A3
should shorten the suite a lot.

## Failing tests

| Test | Why | Environmental? |
|---|---|---|
| `test_integration::test_the_shared_stash_carries_an_item_from_one_character_to_another` | "the click on the stash chest opens it: timed out after 12.0 s" during the whole-suite run | **Yes**: a real-time wait under the long suite on the slow emulated editor. The file rerun alone passed twice (11 passed, 0 failed, 58-60 s each). It also tests the shared stash, which A2 removes |

Nothing failed because of the copy: the bash-based tests of `tools/dev/godot_locked.sh` and `export.sh`
(`test_integration_tools`) ran (Git Bash on PATH) and passed with the renamed wrapper.

## What was copied

DailyDungeonGodot `develop` at `d90868d6` (2026-11-14; DD's own last record: 3,350 passed, 0 failed), working tree
clean: `project.godot`, `export_presets.cfg`, `default_bus_layout.tres`, `icon.svg` (+ `.import`) and `scenes/`,
`scripts/`, `tests/`, `tools/`, `ui/`, `data/`, `assets/` with every `.import` and `.uid` file (19,541 files). Not
copied: DD's `docs/`, `reference/`, `builds/`, `.godot/`, `.git/`, `.claude/`, `CLAUDE.md`.

- **assets/ merge:** DD brought `assets/{audio, dcss, fonts}` and `assets/icons/{library, props, skills, stats}`.
  BE's own `assets/{sprites, ui}`, `assets/icons/{abilities, map, glyphs}` and `manifest_*.json` were untouched:
  **no file or folder collided**. The first import wrote `.import` files for BE's 159 PNGs (Godot's default texture
  settings); they were copied back so their uids stay fixed.

## What changed from DD

- `project.godot`: `config/name="Boss Extermination"`, `config/custom_user_dir_name="BossExtermination"` (still
  `use_custom_user_dir=true`). Everything else as DD (main scene, autoloads, input, display, description, version).
- `tools/dev/godot_locked.sh`: lock, log and APPDATA prefixes `bossext_` (were `dailydungeon_`); exports
  `BE_AUTOMATED=1` and still `DD_AUTOMATED=1` (read by `TimeService` and `boot.gd` until a rename step); `BE_APPDATA`
  overrides the APPDATA folder (`DD_APPDATA` still works, the tooling test uses it); the C: Steam path is the first
  candidate.
- `tools/dev/export.sh` and `export_presets.cfg`: the C: Steam path first; the builds are
  `BossExtermination.exe`, product name and file description "Boss Extermination" (the export's VERSION check compares
  the exe with `config/name`), and the smoke check looks for `user://` under `%APPDATA%\BossExtermination`.
- `tools/content/README.md`, `tools/content/tables/README.md`: the example commands named DD's project path on another
  machine (`D:/Development/Godot/DailyDungeonGodot`); they now say `<project>` / the project mirror.
- No other absolute path of DD's machines exists in the copied code (`D:/...`, `/d/...` remain only as the second
  Steam candidate in the two scripts).

## Notes for the next steps

- The project's `.godot/` (git-ignored) now holds a copy of the mirror's import cache, so a mirror made with the
  CLAUDE.md robocopy line imports in about 2 minutes instead of 7. Without it, `/MIR` deletes a mirror's cache on each
  re-sync.
- A headless editor import rewrites `default_bus_layout.tres` in the mirror (adds a uid, drops default values). The
  project keeps DD's version; the rewrite is harmless.
- The inherited code still uses DD's names and texts (`DD_AUTOMATED`, `DD_SMOKE`, `stat.armour`, the project
  description "a new seeded dungeon every day", DD's logo and menus, "Daily Dungeon" in three tool files); A4 renames
  them.

# Phase A2: DD's meta features pruned (2026-11-30)

Subtractive, in rounds: everything that belonged only to DD's saves and profiles, the daily dungeon and its ladder
card, the weekend dailies, the Guild hall, the Library (bestiary, codex), the Graveyard, the feats, the Abyss, the
Colosseum (bouts), the Market's screens and state, marriage, the Smith's screens and state, champion rooms and their
runed doors, the home screen, the profile cards and previews, the gear screen, the random-dungeon dialog, the menu
clock and the weekend texts went, with their core, game, view and UI scripts, scenes, data, tools and tests. The game
still boots, opens a simple main menu and plays a run with the default hero.

## Results

| Check | Result |
|---|---|
| `tools/check_scripts.gd` | **CHECK OK 732 scripts, 20 scenes** (A1: 911 scripts, 31 scenes) |
| Whole suite, `tests/test_runner.tscn` | **TESTS: 2443 passed, 0 failed** (184 files) |
| Whole suite wall time | **778 s** (13 min; the runner's `TIME` line: 772.3 s; A1: 2,786 s). Slowest files: `test_encounters_core` 150.7 s, `test_dungeon_floor` 80.6 s, `test_play_targeting` 29.9 s. The editor binary crashed at exit after the result line, as in A1 (the wrapper took the exit code from `TESTS:`) |

No test fails. A1's one failure (`test_integration::test_the_shared_stash_carries_an_item_from_one_character_to_another`, environmental) went with the shared stash. The suite went from 3,350 tests in 260 files to 2,443 in 184: the deleted files' tests and the removed cases (each removal is marked "BE phase A2" where a kept file lost or changed a case).

## What was removed

| Kind | Removed |
|---|---|
| Scripts (`scripts/`, `.gd`) | **89** (plus `scripts/core/save/glyph_rule.gd` moved to `scripts/core/util/`) |
| Tool scripts (`tools/`, `.gd`) | **13** (the screenshot states of the removed screens and `shot_clock.gd`) |
| Test files | **76** `tests/test_*.gd` (plus `test_save_glyphs.gd` moved to `test_glyphs.gd`) and 2 fakes (`fake_save_sink.gd`, `menus_fake_clock.gd`) |
| Data | **40** `.tres` (`data/feats` 21, `hall` 5, `colosseum` 5, `abyss` 1, `library` 1, `weekend` 1, `config/dungeon_abyss.tres` and `dungeon_colosseum.tres`, `entities/prop_stash.tres`, `kind_stash.tres`, `prop_champion_door.tres`, `kind_champion_door.tres`) |
| Scenes | **12** (home, gear, character create and select, menu hall; the Abyss, Colosseum, Graveyard, Guild, party select, Library and Market screens) |
| Other | 1 shader (`menu_hall_light.gdshader`), 1 asset (`assets/icons/library/mastery_medal.png`), the matching `.uid`/`.import` files (184) |
| Autoloads | `SaveManager`, `TimeService` |

In all 420 paths (`git status`). Added: `scripts/ui/menu/start_screen.gd` and `scenes/menu/start_screen.tscn`, the
simple main menu (title, Start run N, Settings S, Quit Q).

## What stays, and why

- **The hero record**: `PlayerProfile` (in memory now: `App.dev_profile()`) and `StartingKit` (it grants into it);
  `test_save_kit.gd` keeps its content fixtures (`tests/test_save_fixtures.gd`, its save-service parts removed).
- **The guild, party and pets core** (rosters, members, payroll, pets) for A3; their save-backed screens went. The
  guild's `RosterOps` still takes the shared stash's records and `InventoryLimits.stash_slots`: A3 decides.
- **The Market's goods core** (`price_book`, `supply_def`, `market_good`, `market_stock` with `MarketRules`,
  `MarketNewsDef`, `MarketCalendar`) and its data and tests; the Smith's `SmithRules` (affix data), `PropertyDef` and
  the affix data.
- **Champions' powers, names and XP**: `ChampionPowerDef`, `ChampionNameDef`, `ChampionRules` (without the room's
  chance, sizes and door), `ChampionRoll.draw_powers` (the bosses draw them), `Champions.make_champion`,
  `grant_powers`, `xp_of` and the champion's record (`ChampionRoom`, its door fields gone); no floor rolls a champion
  room any more. The bosses, their lairs and floor 9 stay (a ladder run of nine floors).
- **The floor bands' ladder** stays a dungeon type's property (`bands_by_party = false`): a run with a selection
  follows the party, a built floor without one climbs the ladder (as DD's dailies did; `FloorBands.follows_party`
  asks the selection again). `RunFixture.ladder_game(game, floors)` and `daily_floors(day)` give the tests DD's
  weekday (6) and weekend (9) ladders.
- **Content kept as data**: the deep biomes (the boss themes draw their tiles), the arena biome and its music, the
  Abyss's boss-only kinds, the theme's variations of the removed screens.

## What changed

- `RunSession`: no save sink, commits, stash, dailies, weekend, bouts, Abyss, codex, feats, contracts or champion log;
  a leave syncs the hero, banks the purse and grants its XP; `RunResult` and `RunSelection` lost their daily, bout,
  ironman and save fields; `Enums` lost `DungeonKind`, `BoutTier`, `FeatKind`, `RunEnd.LEFT_UNSAVED`, `WON`,
  `YIELDED`, `InteractKind.STASH` (2) and `CHAMPION_DOOR` (6), `VisualKind.TERRAIN`.
- `App`, `boot.gd`, `MainMenu` (Home = the start screen, Settings, Summary), the run summary (KEPT card, Replay seed
  starts the same seed at once), the HUD, windows, dialogs and tooltips lost every removed feature's part.
- Tools: the balance sweep plays random runs only (no `--scenarios`: `tests/test_levels_scenarios.gd` went with the
  Colosseum and the daily ladder); the tables' builder joins no Abyss list, Colosseum pool or bestiary (biomes.tsv
  lost its `abyss`, `abyss_rooms` and `min_floor` columns; `tables_spawns.gd` freezes the port's kinds' order); the
  autoplay drivers and the screenshot registry lost their stash, daily and removed-screen parts.
- Re-pinned with their reason in the files: `test_golden_sim.gd` (all three checksums: no stash chest on floor 0, no
  champion rooms) and `test_dungeon_floor.gd`'s three floor 0 prints (the stash chest); `test_content_coverage.gd`
  lowers its per-folder floors by the 22 DCSS drawings only the removed features wore (`A2_RETIRED_BY_FOLDER`);
  `test_core_integration.gd` plays seed 5151 for 5150 (its explorer, DD's offline daily, now a random run, ran out of
  rounds) and starts 10 XP short of level 2 (DD's explorers levelled on the online daily's ×10).

## Notes for the next steps

- A3 prunes the guild, party and pets (and the stash parameters `RosterOps` still carries); A4 renames DD's names and
  texts (the GDD lifts the run summary's and the bout fanfare's victory pieces from DD later).
- The inherited docs and DECISIONS ids in comments still describe DD's features where a kept system names them;
  "BE phase A2" marks each place where a removal changed a rule or a test.
