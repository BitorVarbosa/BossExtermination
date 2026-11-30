# Content generator (one-time)

`build_content.gd` built every `.tres` under `res://data` on 2026-10-23, from the Unity tables in
`docs/port_spec/content.md` plus the port's decisions (`docs/DECISIONS.md` C1-C4, G3, G7, G8, G11, G28, G30, S6).
The adversarial review of the same day changed the scripts (the UI_DESIGN requests of ARCHITECTURE §16: item type
words, the condition colours and icons, flavour-only descriptions, the UI's prop names; one unique projectile per
skill) and re-ran them with `--force` before anything had been edited by hand: every id and file stayed the same,
and the scripts still describe the shipped data exactly.

**The `.tres` files under `data/` are now the source of truth.** Edit content in the Godot Inspector (or by hand in
the text files), not in these scripts. Do not re-run the generator unless the user explicitly asks for it: a re-run
deletes `data/` and every hand edit made since. These scripts are kept as documentation of where each value came
from (Unity table, decision, or new content) and as a fallback.

## Layout

| File | Role |
|---|---|
| `build_content.gd` | Entry point (`extends SceneTree`). Runs the phases in dependency order and reports. |
| `content_context.gd` | Shared state: definitions by id, the checked DCSS texture loader, the saver (file = id with dots replaced by underscores, ARCHITECTURE §4.8) and a check that no definition is ever embedded twice. |
| `content_factory.gd` | One-line constructors for effects, facets, stat lines, entries. |
| `content_base.gd` | Stats, elements, conditions, terrain. |
| `content_skills.gd` | Every skill (Raise Dead comes from the bestiary phase). |
| `content_items.gd` | Gold, the Gold Fire Ward, the starting kit and the 33-item catalog. |
| `content_bestiary.gd` | The nine behaviours and the 24 enemies (kind, stat block, template each). |
| `content_world.gd` | Player and prop templates, the shrine, biomes, tiles, spawn tables, the run config, progression, rules, bodies, the loadout and `config/game_config.tres`. |

## Running it (only when asked)

Never in the main project folder while other agents work; in a mirror (ARCHITECTURE §15), from Git Bash:

```bash
G="bash <project>/tools/dev/godot_locked.sh"
$G --headless --path "<project>" --import 2>&1 | cat
$G --headless --path "<project>" --script res://tools/content/build_content.gd -- --force 2>&1 | cat
```

Without `--force` it refuses to touch an existing `data/` folder (exit code 2). It prints `CONTENT OK <n> files` or
one `CONTENT ERROR` line per problem (a missing texture, a duplicate id, a reference saved out of order) and exits 1.
Afterwards run `tests/test_content*.gd`: they pin every value the generator writes.

## Conventions it established

- One resource per file, named after its id; folders per type (ARCHITECTURE §4.8). Non-definition resources:
  `behaviors/behavior_<name>.tres`, `dungeon/spawns_<biome>.tres`, `dungeon/tiles_<biome>.tres`,
  `dungeon/generator_bsp.tres`, `config/{curve, progression, combat_rules, limits, rarity, game_config}.tres`
  (`combat_rules.tres` is the name DECISIONS G7 and G9 use).
- A skill's targeting profile, AoE shape and effects, an item's facets and a condition's effects are sub-resources
  of their owner's file; definitions, behaviours, tables and tiles are always referenced by path.
- Every texture is an explicit path under `res://assets/dcss/` that exists and is 32x32 (no fuzzy fallback).
- Projectile sprites point east when unrotated (frame `_2` of DCSS's 8-way sets); the view rotates them. No two
  skills share one.
- Texts follow UI_DESIGN: only the glyphs of 9.5 (the DB rejects others at load), descriptions are flavour without
  digits (the tooltips of 5.6 print every number from the effects and facets), every item has a `type_name`.
- Godot stores only non-default values: a value equal to the script default (for example Guarded's 1 per stack,
  the offline multiplier 1, the generator's 28x28) lives in the script, and the tests pin it.

## Sprite coverage (roadmap milestone 16)

`sprite_coverage.gd` reports how many of the DCSS sprites under `res://assets/dcss/` the game gives a use to, per
folder and sub-folder, raw and "usable" (`docs/proposals/content_update.md` §4). A sprite is **used** when a `.tres`,
`.tscn` or `.gd` file under `data/`, `scenes/`, `scripts/` or `ui/` (or `project.godot`) names its exact path (tools
and tests do not count); it is **excluded** when it cannot sensibly be used: the groups of `sprite_exclusions.txt`
(each a reason and its globs or `re:` regular expressions) and the computed group "superseded" (two drawings of one
thing, `foo_old` / `foo` / `foo_new`, the newer kept). A used sprite is never excluded. No autoloads are needed:

```bash
P="<the project mirror, CLAUDE.md>"; GL="bash $P/tools/dev/godot_locked.sh"
$GL --headless --path "$P" --script res://tools/content/sprite_coverage.gd 2>&1 | cat                       # the table
$GL --headless --path "$P" --script res://tools/content/sprite_coverage.gd -- --folder=monster --list=unused 2>&1 | cat
$GL --headless --path "$P" --script res://tools/content/sprite_coverage.gd -- --out=C:/tmp/coverage.md 2>&1 | cat
```

Options: `--depth=N` (folder rows down to N segments, default 2), `--folder=PREFIX`, `--list=unused|excluded|used|all`,
`--out=PATH` (a Markdown report with the unused list; write it outside the project). The last line reads `COVERAGE
<used>/<usable> usable (<pct>%), <used>/<total> raw (<pct>%)`; a named sprite path that does not exist prints
`MISSING …` and the exit code is the number of them. At the start of milestone 16 (2026-10-31): 368 of 4,091 usable
(9.0 %), 368 of 6,029 raw (6.1 %); 305 are named by files, the other 63 are the frames of the nine 8-way projectile
sets the view loads by name (`ProjectileFx.directional_frames`), which the tool counts as used.
At the end of milestone 16 (2026-11-03, step 8): **3,571 of 4,184 usable (85.3 %)**, 3,571 of 6,029 raw (59.2 %;
`docs/status/content_coverage.md` has the table and what stays unused). The counting lives in `sprite_census.gd` (a
RefCounted the tool prints and `tests/test_content_coverage.gd` checks: the coverage never drops below that result).

## The content tables (roadmap milestone 16)

The content update's entries are rows of the tab-separated tables in `tables/`, and `build_tables.gd` writes their
`.tres` (DECISIONS CU29, ARCHITECTURE §35.7). Unlike `build_content.gd`, it is meant to be re-run: it rewrites only
the files of its own rows whose text changed (a generated file says so on its second line), never touches a
hand-owned file, never deletes one, and appends new ids to the pools in table order; `-- --check` reports any drift
without writing, and `tests/test_content_tables.gd` runs that check. The tables, their columns and the effect
syntax: `tables/README.md`.

| File | Role |
|---|---|
| `build_tables.gd` | Entry point (`extends SceneTree`): runs `tables_build.gd`, prints the drifts and the result line. |
| `tables_build.gd` | One run: loads the data index, builds the tables in dependency order, writes or checks. |
| `tables_context.gd` | Shared state: every definition by id, the builds and their files, pool appends, the checked texture loader (`content_context.gd`'s), the icon rule, the number and colour cells. |
| `tables_reader.gd` | Reads a table (header, comments, `-` cells) and splits compound cells. |
| `tables_writer.gd` | Writes a resource as text with stable ids, so an unchanged row writes the same bytes. |
| `tables_conditions.gd`, `tables_spells.gd` | One builder per table (and `tables_elements.gd`, `tables_properties.gd`, `tables_items.gd`, `tables_enemies.gd`, `tables_named.gd`, `tables_biomes.gd`, `tables_decorations.gd` from the later steps). |
| `tables_spawns.gd` | The pools that draw on the kinds: the biomes' spawn tables (the port's appended to, step 7's filled whole), the windows of the caps, the Colosseum, the bestiary, the named forms. |

## The balance sweep (roadmap milestone 16, step 8)

**BE phase A2:** the sweep plays random runs only: DD's dailies and Abyss descents went (and with them `--kinds`,
`--abyss-floors`, the pacing's daily groups, now every group's), and LV31's scenario table went with the Colosseum and
the daily ladder (`--scenarios`, `--seeds`, `--floors`, `--offsets`, `tests/test_levels_scenarios.gd`);
`levels_scenario.gd` keeps the on-level heroes, gear and members of `--onlevel` and `--full`. The text and commands
below are DD's.

**BE phase A3:** the guild's parties went: `--party`, `--full`, the scenario harness's members and the sweep bot's swap
with a member are gone, the GOLD line's wages are 0, and `levels_scenario.gd` keeps the on-level heroes and gear of
`--onlevel`.

`balance_sweep.tscn` (`balance_sweep.gd`; a scene, since it needs the DB autoload) plays many whole runs headless
through `RunSession` alone, with `RunPlayBot` (the core integration test's loop: no scene, no view, a second or two a
run): online dailies of consecutive dates, random runs and Abyss descents, for heroes of several levels (the starting
kit with one attribute point a level), alone or with a Guardian and a Cleric; and it rolls the Market for many days.
It prints per group the deaths and their floors, the floors reached, rounds, kills, XP, gold and finds a run, the
killers by kind and tier, the biomes' death rates, the deaths per enemy met by tier, family and kind (against their
tier's rate), the Abyss's depths and the Market's prices by rarity (DECISIONS CU70). It changes nothing and is not a
gate; run it in the project or a mirror:

```bash
P="<the project mirror, CLAUDE.md>"; GL="bash $P/tools/dev/godot_locked.sh"
$GL --timeout 3000 --headless --path "$P" res://tools/content/balance_sweep.tscn -- --runs=24 --levels=1,5,10 2>&1 | cat
$GL --timeout 3000 --headless --path "$P" res://tools/content/balance_sweep.tscn -- --runs=200 --levels=1 --kinds=daily,random --market=0 2>&1 | cat
```

Options: `--runs=N` (runs per kind and level, default 24), `--levels=1,5,10`, `--kinds=daily,random,abyss`,
`--party`, `--abyss-floors=N` (a descent's last floor, 30), `--market=DAYS` (56; 0 = none), `--out=PATH` (one TSV
row per run; write it outside the project). 216 runs take about three minutes. The bot fights whatever it sees,
sentries included, so it overstates what a still shooter costs a player who can walk away; compare kinds, tiers and
biomes with each other and with a baseline of the same seeds, not with a death rate a player would have. The sweep
also runs on the code before milestone 16 (copy the two files into a worktree of that commit): it reads tiers and
families by name.

Milestone 17 step 4 (DECISIONS AT23) extended it: `--classes=all|warrior,mage,..` plays each class (the part after
`class.`; `all` = the six offered and the Adventurer; default the Adventurer), `--bodies=body.elf_f,..` each body's
race (default `body.human_f`), and a SUMMARY line a group closes the output. A hero of level L is its class's kit with
(L − 1) × 2 points spent by its class's focus (`CLASS_FOCUS`), played by the class bot, `sweep_bot.gd` (RunPlayBot
plus its points by focus, the class's attack skills at range and point-blank when they out-damage the weapon, and mana
potions); `--plain-bot` plays CU70's RunPlayBot with its random points instead (the baseline's terms). A floor's round
budgets follow its area (the 40 × 40 floors of AT26 get twice CU70's). The class sweep of a commit before milestone 17
needs the old two files (it has no classes).

```bash
$GL --timeout 3000 --headless --path "$P" res://tools/content/balance_sweep.tscn -- --runs=48 --levels=1,5,10 --kinds=daily --classes=all --market=0 2>&1 | cat
$GL --timeout 3000 --headless --path "$P" res://tools/content/balance_sweep.tscn -- --runs=24 --levels=1 --kinds=daily --classes=all --bodies=body.human_f,body.elf_f,body.dwarf_m,body.halfling_m,body.orc_m --market=0 2>&1 | cat
```

Milestone 22 step 7 (DECISIONS LV31, `docs/status/rebalance_balance.md`) extended it to levels 1 to 60 with on-level
gear, full parties and LV31's scenarios. The harness is `levels_scenario.gd` (no `class_name`; the scenario test
`tests/test_levels_scenarios.gd` preloads it too): heroes and members dressed in **on-level gear** (the class's weapon
and a full armour set of its attribute, Uncommon, at the level's quality stepped down until wearable, its affixes
rolled, the smith at half the levels past the quality, at most +5), a fight in a Colosseum arena (the arenas in their
order by seed, no board rolled, so a rules change never moves the arena), a floor of the daily ladder (the run goes
straight down to it, the class bot explores and leaves by the exit door) and the parties' three extra Health Potions.
`sweep_bot.gd` now swaps places with a member in its way (GU22), or a party's bout never began, and with `keep_gear`
(the harness's bots and `--onlevel`) keeps the gear it started with: of the test bot's chores it only picks up and
learns (putting on lower chests' finds, taking gear off and dropping items wore a long daily's hero down).

- `--onlevel` dresses the hero (and members) in on-level gear; `--full` brings the full party (a Guardian, a Cleric and
  a Ranger of the hero's level, LV24's party of four); `--to=recommended` leaves a daily on the party's recommended
  floor (LV10). A daily group then also prints `GOLD` (the gold kept a day against the members' wages, LV30) and, over
  its levels, `PACING` (the days to each level on the shipped curve, LV5).
- `--scenarios=all|hydra,legendary,technique,bout,boards,ladder` plays LV31's table instead of the groups: the Hydra
  cases, the best Basic Legendary +5 against a Common +5 (levels 8 and 50), a fighter with Intellect 5's techniques,
  the Champion bouts at their difficulty (and 10 under, 5 over), 120 days of boards (each tier's difficulties, the
  boss bouts) and the ladder's floors (`--floors=2,3,..`) for parties at each floor's recommended level plus
  `--offsets=0,-5,-10,10`, with `--seeds=N` a case; `--trace=N` prints the fighters every N rounds (and a floor's
  deaths).

```bash
$GL --timeout 3000 --headless --path "$P" res://tools/content/balance_sweep.tscn -- --scenarios=hydra,legendary,technique,bout,boards --seeds=24 2>&1 | cat
$GL --timeout 3000 --headless --path "$P" res://tools/content/balance_sweep.tscn -- --scenarios=ladder --seeds=24 --floors=2,3,4,5,6,7,8 --offsets=0,-5,-10,10 2>&1 | cat
$GL --timeout 3000 --headless --path "$P" res://tools/content/balance_sweep.tscn -- --kinds=daily --classes=warrior --onlevel --full --to=recommended --levels=1,5,10,15,20,25,30,35,40,45,50,55,60 --runs=4 --market=0 2>&1 | cat
```

A floor of the ladder takes 3 to 6 s, so the step-7 tables ran split over scratch mirrors of the project (one Godot
process each).

## The content reports (the user's request of 2026-11-11)

`content_report.tscn` (`content_report.gd`; a scene, since the tooltip helpers it reuses read the DB autoload) writes
three HTML pages for reading the content outside the game, built from the loaded resources (hand-made and generated
alike) and the shell, style and scripts in `report/`:

| Page | What it shows |
|---|---|
| `enemies.html` | Every enemy kind: rank, tier, level range, Max Health and attack damage at both ends of the range (MonsterLevels), Armour, Evasion, resists, behaviour, passives, XP and gold, and where it appears (the biomes' spawn tables with its share of the weight, the Colosseum's pools, the boss kinds, the shrine guardians, pets, summons); the named champion forms; the champion powers, the ranks' factors and the boss rules |
| `skills.html` | Every SkillDef by category (spells, techniques, basic attacks, weapon skills, item uses, enemy attacks and skills), with its school, circle, elements (physical or magical), mana, cooldown, reach, effects and every content that uses it |
| `sprites.html` | Every drawing under `assets/dcss/`: used, unused or excluded (`sprite_census.gd`'s rules, so the counts are the coverage report's), the exclusion group's reason, and each use (the definition and property naming it, or the script line) |

```bash
P="<the project mirror, CLAUDE.md>"; GL="bash $P/tools/dev/godot_locked.sh"
$GL --headless --path "$P" res://tools/content/content_report.tscn 2>&1 | cat                  # into docs/reports/
$GL --headless --path "$P" res://tools/content/content_report.tscn -- --out=C:/tmp/r 2>&1 | cat # elsewhere
```

It prints `REPORT OK <n> enemies, <n> skills, <n> sprites -> <folder>`. The pages read the drawings by relative paths
(`../../assets/dcss/` from `docs/reports/`; a folder outside the project gets absolute file URLs), so open them from
the project folder in a browser. They link to each other (`enemies.html#enemy.goblin`, `skills.html#skill.fireball`,
`sprites.html#monster/goblin_new.png`).
