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
