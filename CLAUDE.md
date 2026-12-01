# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

**Boss Extermination** (BE) is a turn-based, grid-based 2D roguelike boss hunt for Windows (mouse and keyboard): pick a
world-ending boss and a hero, grow from level 1 on one seeded open island and kill the boss before its corruption
swallows the world. It remakes DyingHero's hunt on DailyDungeon's systems, in Godot **4.7.2** and **GDScript**.

- **Design authority:** the condensed GDD `docs/GDD.md` (its "Changes from the mockup review" are the user's own
  decisions, including the Kelp & Coral theme) and the full spec `docs/gdd/*.md`, the authority on every rule and
  number. §18 is the technical design (§18.4 the port plan), §20.3 the milestones: **M3a**, the lean prototype (one
  Standard hunt, the Warden against Morvath), is the current scope. The build plan and its phases:
  `docs/build/M3A_PLAN.md`; the imported baseline: `docs/build/BASELINE.md`. The M2 mockups in `mockups/` are not
  updated after the review: where they differ from the GDD, the GDD wins.
- **The systems donor:** DailyDungeonGodot (DD) at `C:\Users\vitor\OneDrive\Documentos\Unity\DailyDungeonGodot`, a
  finished Godot 4.7.2 roguelike with the same architecture. It is **read-only: never modify anything there.** Its
  `docs/ARCHITECTURE.md` (structure, APIs, signals, event order, §15 parallel work) and `docs/UI_DESIGN.md` (layout,
  interaction, timing) remain the reference for the inherited code wherever the GDD says nothing else.
- **Method: a subtractive port.** DD's code was copied in as-is (phase A1), then the features the GDD drops are
  removed while the suite stays green (A2-A3), BE's naming is adopted (A4: Armor, never "armour", which `DB`
  rejects in ids; `BE_*` environment variables; "Boss Extermination" wherever the player reads the name), then BE's
  systems are built on top (phases B-E). `docs/build/STATUS.md` maps the code after phase A.
- **Not part of the game:** `docs/` and `mockups/` hold `.gdignore` files, so Godot never imports them.
  `docs/sprites/` is source art and is never edited.

## Running and checking

The editor is the user's **Steam edition of Godot 4.7.2**
(`C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe`, no .NET, so GDScript
only; the x86_64 editor runs emulated on this Windows-on-ARM machine, so everything is slower than on DD's computers).
Every CLI run goes through `tools/dev/godot_locked.sh` from **Git Bash** (PowerShell has no `bash` on its PATH), output
piped through `cat`. The wrapper serialises runs per project path (a concurrent `--import` corrupts `.godot/`), locks
`$TEMP/bossext_godot_<hash>.lock`, isolates `user://` (`APPDATA` = `$TEMP/bossext_appdata_<hash>`, override with
`BE_APPDATA`), sets `BE_AUTOMATED=1` (the boot then prints content errors instead of waiting on its dialog) and
applies a time limit (`--timeout N`, default 600 s).

**Never run Godot in this folder.** Every run, even a single agent's, happens in a robocopy mirror in the session
scratchpad (`<scratchpad>` below), re-synced before each test round:

```powershell
robocopy "C:\Users\vitor\OneDrive\Documentos\Unity\BossExtermination" "<scratchpad>\mirror_<name>" /MIR /XD .git builds mockups docs /NFL /NDL /NJH /NJS /NP
```

```bash
M="<scratchpad>/mirror_<name>"; GL="bash $M/tools/dev/godot_locked.sh"
$GL --timeout 2400 --headless --path "$M" --import 2>&1 | cat                    # after every sync
$GL --headless --path "$M" --script res://tools/check_scripts.gd 2>&1 | cat      # must print CHECK OK
$GL --headless --path "$M" -d --ignore-error-breaks --script res://tools/check_scripts.gd 2>&1 | cat   # + warnings
$GL --timeout 7200 --headless --path "$M" res://tests/test_runner.tscn 2>&1 | cat  # all tests; exit code = failures
$GL --headless --path "$M" res://tests/test_runner.tscn -- --tests=test_grid,test_rng 2>&1 | cat
```

- **The import cache.** The project's `.godot/` (git-ignored) is a copy of a mirror's cache, so a fresh mirror skips
  the full first import (about 2 min instead of 7). Without it (a fresh clone), `/MIR` deletes the mirror's own cache
  on every re-sync: add `/XD .godot` to the re-syncs, or copy a mirror's `.godot/` back into the project after a full
  import. An import in a mirror writes `.import` files for new assets and `.uid` files for new scripts and shaders:
  copy those back into the project with the files they belong to and commit them, or every new mirror re-imports them
  with new uids. Tools that write into `res://` (content tables, the theme) write into the mirror too: copy their
  output back the same way. A headless import also rewrites `default_bus_layout.tres` in the mirror (a uid, no
  default values): do not copy that one back.
- Tests must run as a **scene** (`res://tests/test_runner.tscn`): autoloads are missing under `--script`. A test fails
  on an assertion **or any engine error** logged while it runs (unless it calls `expect_errors(n)`). The whole suite
  runs in one call (about 15 min on this machine after phase A; keep `--timeout 7200` as headroom, since DD's full
  suite took 46 min); the runner's watchdog is per test (120 s),
  and its `TIME` line names the slowest files. Tests wait with `wait_seconds` (both clocks) or `wait_until` (a
  condition), never a bare `create_timer`.
- Never pass `-d` without `--ignore-error-breaks`: the first script error stops in the interactive debugger and the
  run hangs.
- Runs may end with "N ObjectDB instances were leaked" / "resources still in use at exit". These are harmless; only
  the tool's own result line (CHECK OK, `TESTS: n passed, 0 failed`) counts.
- **The Steam editor binary segfaults at exit in about 25 % of runs that loaded many textures** (exit code 139, after
  the result line was printed); the wrapper then takes the exit code from the result line. The official export
  templates exit cleanly. Trust the result line, not exit code 139.
- Shaders compile only in windowed runs: check them with a windowed screenshot run, never `--headless`.
- Long runs (the first import, the full suite) can outlast a tool call's limit: run them in the background and wait.

## Key rules

1. **Layers.** `scripts/core/**` is the pure simulation: `RefCounted` and `Resource` only, no nodes, no autoloads,
   no UI, so it runs and is tested headless. Game flow and settings (`scripts/game/**`, autoloads) sit above it.
   Presentation (`scripts/view/**`, `scripts/ui/**`) sits on top. Core never references a higher layer.
2. **Synchronous simulation, recorded visuals.** A submitted player action resolves the whole round at once and
   records `VisualEvent`s; the view replays them and has **no authority over game state**. Never make the
   simulation wait for an animation.
3. **Determinism.** Gameplay randomness comes only from the run's named `SeededRng` streams, never from
   `randi()`/`randf()`/`RandomNumberGenerator` defaults or the global RNG. Presentation randomness (screen shake,
   particles) may use its own unseeded RNG because it never feeds back into the simulation.
4. **Content** is `Resource` definitions in `data/**/*.tres` with stable string ids, validated at boot by `DB`.
   Content resources are shared, cached instances: **never mutate them at runtime**. Per-run state lives in core
   objects.
5. **Presentation never mutates game state** except through the public APIs (submitting actions and the run
   session's command methods).
6. **One owner per file.** Each step of a workflow names the files its agent owns. `project.godot`, the docs and
   frozen files change only on purpose.

## GDScript conventions

- Tabs; static typing everywhere (typed vars, params, returns, typed arrays); `class_name` for reusable types (the
  file name is the snake_case of the class name); autoloads have no `class_name`.
- `##` doc comments on every script (explaining *why* it exists) and every public member. Private members start with
  `_`. Signals are named in the past tense (`round_resolved`, `item_equipped`).
- Never name a variable, parameter or member after a GDScript global function or type (`floor`, `range`, `round`,
  `min`, `max`, `abs`, `sign`, `clamp`, `step`, `wrap`, `print`, `load`, `str`, `char`, `len`, `Time`...): it shadows
  the global (a warning) and breaks calls to it. Use `current_floor`, `max_range`, `round_index`, ...
- After every `await` in gameplay or UI code, guard with `if not is_inside_tree(): return` (plus a state check where
  the state may have changed).
- `push_error` only for programmer errors (it fails tests); `push_warning` for runtime conditions; no `assert` for
  runtime checks.
- Tweens: every step sets `set_trans()` and `set_ease()`; one tween per channel (kill the previous one).
- Scenes are text `format=3`, `ext_resource` without `uid=`, unique names (`%Name`) for nodes scripts reach.
- UI styling comes from the project Theme (`ui/theme/`, generated by `tools/build_theme.gd`) and its type variations,
  never from per-node colour literals, so the skin (Kelp & Coral, GDD §17.6) is replaced without touching scripts.

## Art

- Everything that can occupy a cell is a **128 × 128 px RGBA PNG**, drawn natively at 128 px: never upscaled from
  smaller art and never rescaled after generation (a result of another size is re-framed by crop or pad). The world
  is built on 128-px cells (`Grid.CELL`, camera zoom 0.5); the full rules are GDD §17.1.
- Game art lives in `assets/sprites/<category>/` (characters, creatures, bosses, npcs, props, structures, items,
  terrain) and `assets/icons/`, with the `assets/manifest_*.json` records. DD's DCSS tiles are not world art.
- PixelLab may generate any art **except the logo**: the title stays text (Doto) until a logo is supplied.

## Multi-agent work

When several agents work, one after another or in parallel, each writes only its own files, never runs Godot in this
folder, tests in its own mirror (above) and deletes the mirror when done. API changes are additive only and reported;
requests to change `project.godot` or another module's files go in the agent's report. If another module's file breaks
a mirror's parse, restore that file's last committed version in the mirror only (`git show HEAD:<path>`) and say so.
Keep files parseable at every moment (write whole files; stubs keep their public signatures).

- **Delete temporary files** (screenshots, videos, mirrors, test exports) as soon as they are no longer needed. Never
  leave them in the project folder, and never write outside this folder and the session scratchpad.

## Git

The repository is on `main`, with the public GitHub remote `origin` (https://github.com/BitorVarbosa/BossExtermination).
**Push only when the user asks**, never force-push, never rewrite history, never touch other branches. Commit each
finished step (CHECK OK and the suite green) with a summary line, a details paragraph and the trailer
`Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. A step that cannot reach green is not committed: report
what fails. `.gitattributes` keeps LF everywhere (CRLF for `.ps1`, `.bat`, `.cmd`); `.godot/` and `builds/*` are
ignored.
