# Codebase status after phase A (2026-11-30)

A short, current map for the agents of phases B-E. The code is DailyDungeonGodot (DD) minus the features the GDD
drops, with BE's naming adopted. It boots to a text title, opens a placeholder start screen and plays **DD's dungeon
run** (a ladder of floors, bosses on their lairs) with the default hero alone. None of BE's own systems exists yet:
phase B builds them (`M3A_PLAN.md`), following the port plan (GDD §18.4). History and numbers of each step:
`BASELINE.md` (A1-A3). The rules for running and checking: `CLAUDE.md`.

**Phase B0 (2026-11-30)** set up the contracts of the module wave: ownership, hook points, enums, fields, BE's data
classes, the content id registry and the WorldBuilder's output, all in `CONTRACTS.md` (its section 12 lists what B0
changed in the code below: `DungeonFloor` is now `WorldMap` in `scripts/core/world/`, DD's set-piece `StructureDef`
is `SetPieceDef`). Each module of the wave keeps its own status in `status/<module>.md`.

## Checks at the end of phase A (A4)

| Check | Result |
|---|---|
| `tools/check_scripts.gd` | **CHECK OK 657 scripts, 20 scenes**, 0 warnings with `-d --ignore-error-breaks` |
| Whole suite, `tests/test_runner.tscn` | **TESTS: 2228 passed, 0 failed** (164 files; A3's 2,227 and A4's armour-id test), 866 s wall (the runner's `TIME` line: 859.2 s) |

## The map

The layers are DD's (CLAUDE.md "Key rules"): `scripts/core` is the pure simulation (no nodes, no autoloads),
`scripts/game` the autoloads and flow, `scripts/view` and `scripts/ui` the presentation. The last column is the GDD
§18.4 verdict and the phase that acts on it.

| Folder | What it holds | Next |
|---|---|---|
| `scripts/core/util/` | `SeededRng`, `SeedService` (the named streams), `Dir8`, line of sight, `Fov`, `Pathfinder`, hooks, `Stat`/`StatModifier`, `GlyphRule` | COPY; stream names change (§18.3), `Fov` box and `Pathfinder` window (B3, B4) |
| `scripts/core/defs/` | The content classes (`Definition`, `StatDef`, `ItemDef`, `SkillDef`, `GameConfig`, `GameRules`...) | B1 adds BE's defs (§18.6) |
| `scripts/core/combat/` (+ `passives/`) | The damage pipeline (`DamageService`, Armor at AT8's stage), `DeathService`, `CombatFormulas`, stats and passives components, DD's ten passive families | ADAPT: death hooks, DeathWard, new passives (B1, B3, B6) |
| `scripts/core/conditions/` | Conditions and their 9 effect classes; Hidden and Taunted are inert (A3) | COPY; B1 adds Nourished, deletes Hidden and Taunted |
| `scripts/core/skills/` | The skill pipeline, AoE, effects, predicates, `skill_circles.gd` | COPY; drop circles and corpse effects, add BE's effects (B1, B2) |
| `scripts/core/ai/` | `EnemyBrain` and 13 behaviours (aims at the hero; no stealth, party or traps since A3) | ADAPT: dispositions, roam, leash, flee (B3) |
| `scripts/core/entity/` | `Entity`, the registry, item piles, `tall_look` | ADAPT (B3, B4) |
| `scripts/core/dungeon/` | BSP generator, `FloorBuilder`, `Spawner`, `Dressing`, `RawMap` (B0 moved `DungeonFloor` → `WorldMap`, `Occupancy` and `EntityFactory` to `scripts/core/world/`) | ADAPT / REWRITE as `scripts/core/world/` (B4) |
| `scripts/core/levels/` | Level rules, monster levels, ranks, floor bands, bosses, lairs, boss themes, hazards | ADAPT; bosses move to `scripts/core/bosses/` (B3, B6) |
| `scripts/core/items/` | Inventory, equipment, forge, quality, rarity, requirements, grades, `GearRules`, facets | ADAPT: 30-slot bag, item level (B1, B2) |
| `scripts/core/heroes/`, `progression/`, `run/player_builder.gd`, `save/` | `HeroClassDef` + `RaceDef`, stat derivation, `Experience`, `SkillPoints`, `PlayerBuilder`, `PlayerProfile` (in memory, `App.dev_profile()`), `StartingKit` | ADAPT into `CharacterDef`, `HeroBuilder` (B2); no saves |
| `scripts/core/party/` | Only the seven lifts (A3): `PointAllocator`, `FocusBuildDef`, `SkillUnlock`, `CompanionArchetypeDef`, `MemberBuilder`, `MemberSkills`, `CompanionBrain.step_away_from` | LIFT to `heroes/` (B2) and `ai/` (B3) |
| `scripts/core/champions/` | Powers, names, the draw, `make_champion`, `xp_of` (no rooms or doors since A2) | LIFT to `creatures/champions.gd` (B3) |
| `scripts/core/encounters/` | The prop + window + 1-turn act skeleton, merchant and fountain | LIFT the pattern to `scripts/core/pois/` (B5) |
| `scripts/core/market/` | The goods core: price book, supply, goods, stock, calendar, news | LIFT 4 files to `pois/trade/`, drop the rest (B5) |
| `scripts/core/smith/` | `PropertyDef`, `SmithRules` (the affix data) | Moves to `items/affixes`, `AffixRules` (B1) |
| `scripts/core/run/` | `RunSession`, `RunQueries`, `RunTracker`, `RunResult`, `RunSelection` | REWRITE slim as `WorldSession` (B7, the largest) |
| `scripts/core/turns/` | `TurnSystem`, scheduler, the actions (move, wait, pickup, drop, interact, use skill or item, equip, descend...) | ADAPT: bubble, world phase, clock (B7) |
| `scripts/core/visual/`, `enums.gd` | `VisualEvent` and its facts; the enums | COPY + ANNOUNCE, CONVERT; enums ADAPT (B1, B7) |
| `scripts/game/` | Autoloads `DB` (content index and validators), `Settings`, `DisplayScale`, `App`, `Audio` (+ `audio/`: cues, music, ambience); `boot.gd`, `dungeon_scene.gd`, `smoke_check.gd` (`BE_SMOKE=1`) | ADAPT: BE validators, 128-px tiles, `world_scene` (B1, B7, C2) |
| `scripts/view/` | `DungeonView`, `EntityView`, `TerrainView`, `FogView`, camera, overlays, bars, FX, floating text, blood, paper doll, `replay_player.gd` + `replay/` | ADAPT / REWRITE for the 128-px world (C2) |
| `scripts/ui/` | `framework/` (38, widgets and springs), `hud/` (26), `windows/` (13), `play/` (11, input and targeting), `tooltips/` (8), `menu/` (11: main menu, the A2 start screen, settings, run summary, help) | C1-C5 |
| `scenes/` | `boot/`, `menu/`, `dungeon/`, `world/` (the view's pieces), `ui/` | C2-C5 |
| `data/` | DD's content: `stats`, `conditions`, `skills`, `items`, `passives`, `entities`, `behaviors`, `bodies`, `champions`, `config`, `dungeon`, `encounters`, `fx/bursts`, `heroes`, `levels`, `market`, `smith`, `audio/{cues, music, ambience}` | SELECT and add BE's content (B1) |
| `assets/` | DD's `audio/`, `dcss/` (32-px tiles, never world art), `fonts/`, `icons/{library, props, skills, stats}`; BE's `sprites/`, `ui/`, `icons/{abilities, map, glyphs}`, `manifest_*.json` | SELECT (B1, C1, C2) |
| `ui/` | `theme/` (`game_theme.tres` built by `tools/build_theme.gd`, `ui_palette.gd`), `skin/` (DD's stone textures) | Regenerated as Kelp & Coral (C1) |
| `tools/` | `dev/` (`godot_locked.sh`, `export.sh`, input writer), `content/` (the TSV tables and `build_tables.gd`; the one-time `build_content.gd`), `audio/`, `theme/`, `screenshot/`, `autoplay/` (bots, balance sweep), `check_scripts.gd`, `ui_gallery` | SELECT (§18.10) |
| `tests/` | `test_runner`, `test_case`, `fakes/`, 164 test files | Each module brings its specs (§18.9) |

## What phase A removed

- **A2** (DD's meta): saves and profiles, the daily dungeon and the weekend dailies, the Guild hall, Library,
  Graveyard, feats, the Abyss, the Colosseum, the Market's and the Smith's screens and state, marriage, champion
  rooms and doors, the home, gear and profile screens; `SaveManager` and `TimeService`.
- **A3**: the guild party (members, brains, orders, stances, roster, payroll), pets and taming, stealth, the traps,
  the prisoner's and the blood altar's encounters.
- **A4** (renames, no rule changed):
  - **Armour → Armor** everywhere outside `docs/`: ids (`stat.armor`, the `*_armor` items and passives,
    `cond.ozocubus_armor`, `skill.ozocubus_armor`), their 43 files, the TSV tables and generators (stat key `armor`,
    slot types `light_armor` and `heavy_armor`), code (`GameConfig.stat_armor`, `GameRules.armor_pct` and
    `armor_cap`, `CombatFormulas.armor_cut`, `Enums.ItemCategory.ARMOR`...), the cues `hit_armor`, `equip_armor`,
    `pickup_armor` and their files, the icons (`assets/icons/stats/armor.png`), UI text ("Armor 3", "Leather
    Armor"). `DB` rejects any id containing "armour", in any case, on any resource with an id
    (`DB.RETIRED_SPELLING`; `test_content.gd::test_validator_rejects_armour_ids`). Three prints that carry item ids or
    names were re-pinned (`test_dungeon_floor.gd`'s floor 20261022:1, `test_encounters_run.gd`'s dailies 20261027
    and 20261029): spelt "armour" again, each hashes to its old pin. The golden simulation did not move.
  - **Environment variables:** `BE_AUTOMATED` (the wrapper exports only this one), `BE_SMOKE`, `BE_SMOKE_SHOT`,
    `BE_APPDATA`, `BE_E2E_CAPTURES`; no `DD_*` variable is read or set any more.
  - **Visible naming:** the window title is `config/name` "Boss Extermination" (A1). The boot splash shows "BOSS
    EXTERMINATION" as text in the display font (GDD §2 S1) in place of DD's painted wordmark, without DD's tagline.
    The hero's description, the project description and the content report's and sound board's headers name BE.

## What remains to adapt (GDD §18.4)

| Phase | DD systems it adapts, lifts or drops |
|---|---|
| B1 content | `data/` selection; the smith's affix data → `AffixRules`; conditions (+ Nourished, − Hidden, Taunted); DD items and skills that apply them; `DB` validators of §18.9 and 128-px tile checks |
| B2 heroes | `HeroClassDef` + `RaceDef` → `CharacterDef`; `PlayerBuilder` → `HeroBuilder`; `Experience` with the hunt XP rate; the party lifts → `LevelUp`, `AbilityBook`; 30-slot bag, item level, hotbar seeding |
| B3 creatures | `EnemyBrain` dispositions, roam, leash, flee (`CompanionBrain.step_away_from` → `Flee`); champions → `creatures/`; `Fov` box, `Pathfinder` window |
| B4 world | `scripts/core/dungeon/` → `scripts/core/world/` (`DungeonFloor` → `WorldMap`, `FloorBuilder` → `WorldBuilder`, `Dressing` → `ObstaclePlacer`, BSP dropped) |
| B5 POIs | the encounters' skeleton → `pois/`; the market's 4 goods files → `pois/trade/` |
| B6 the boss | `levels/` bosses → `bosses/` with `BossDef`; structures (`StructureDef` → `SetPieceDef` for DD's set pieces) |
| B7 integration | `RunSession` → `WorldSession`; `TurnSystem` round steps; `RunResult`, `RunSelection`, `Enums` (`InteractKind`, `RunEnd`) |
| C1-C5 | theme and skin (Kelp & Coral), `DungeonView` → `WorldView`, HUD, windows, menus (the A2 start screen → BE's Main Menu) |

## Known issues and leftovers

- **DD names in code** stay until the module that owns them is adapted: `DungeonScene`, `DungeonView`,
  `DungeonWindow`, `dungeon.basicruins`, `Bosses.daily_boss_floor`, `PlayerProfile`'s `dailies_completed` and
  `last_daily`, the cue `jingle_daily`, `RunSelection.party_level`, `EnemyBrain.party_member_within`, and the
  comments citing DD's DECISIONS and UI_DESIGN ids ("BE phase A2/A3/A4" marks each place phase A changed).
- **Theme leftovers (C1):** `ui/skin/logo.png` (DD's "DAILY DUNGEON" wordmark) is no longer shown but stays as the
  stone painter's output (`test_ui_framework_stone.gd` pins it); `tools/ui_gallery.gd` still samples "DAILY DUNGEON";
  the dropped screens' variations (`BadgeDaily`, `PartyFrame`, `OrderChip`, `SneakChip`...) and `UiPalette`'s tokens
  for them; `flash_white.gdshader`'s unused `sneak` uniform; `icon.svg` is DD's.
- **Provenance kept:** `assets/audio/licenses/*.txt` and the sound board's author line say the sounds were made for
  or used in Daily Dungeon; that is their history, not the game's name.
- The content tables' README says an id is never renamed (saves stored ids); A4 renamed the armour ids once, as GDD
  §18.4 asks: BE has no saves.
- The slowest test files are DD features that B4 and B5 replace (`test_encounters_core` 181 s, `test_dungeon_floor`
  99 s). The whole suite takes about 15 minutes on this machine now (CLAUDE.md's 46 minutes was A1's).
- A headless import rewrites `default_bus_layout.tres` in a mirror; do not copy it back (CLAUDE.md).
