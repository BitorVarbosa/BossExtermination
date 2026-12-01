# Codebase status after phase D (2026-11-30)

A short, current map for phase E. The code is DailyDungeonGodot (DD) minus the features the GDD drops, with BE's
naming adopted (phase A), plus BE's core systems (phase B), BE's presentation (phase C) and phase D's feel and balance:
D1 performance, D2 juice tier 1 and audio, D3 the balance hunt bot and the pacing run, D4 the UI leftovers and the
HUD's speed, and gate D, which merged the wave. **The game is the hunt, from the boot to the Run Summary**: Boot → Main
Menu → Boss Selection (Morvath; the other three bosses and Random shown, Random drawing Morvath) → Character Selection
(the Warden; the Ranger and the Pyromancer shown locked) → the Hunter's Curtain → the hunt on `WorldSession` in the
world scene → the ending (Victory, YOU DIED, CORRUPTED, or none for an abandon) → the Run Summary → Hunt Again, New
Hunt or the Main Menu. History and numbers of phase A: `BASELINE.md`. The core contracts: `CONTRACTS.md`. Each
module's report: `status/<module>.md` (`integration.md` the session API; `c1_theme.md` … `c5_menus.md` phase C;
`d1_perf.md`, `d2_juice_audio.md`, `d3_balance.md`, `d4_ui.md` phase D). The rules for running and checking:
`CLAUDE.md`.

## Checks at the end of phase D (gate D, mirror `mirror_gate_d`)

| Check | Result |
|---|---|
| `tools/check_scripts.gd` with `-d --ignore-error-breaks` | **CHECK OK 855 scripts, 20 scenes, 0 warnings** |
| Whole suite, `tests/test_runner.tscn` | **TESTS: 2498 passed, 0 failed** (208 files), 520 s (the runner's `TIME` line) |
| The wave as the agents left it, before the gate's fixes | CHECK OK 854 scripts, 0 warnings; TESTS: 2488 passed, 1 failed (`test_golden_hunt::test_the_bot_hunt_is_pinned_and_reproducible`, moved by D3's chest XP; re-pinned below) |
| Timing tests (GDD §18.8, §18.9; emulated editor, the whole suite) | worst-case round (109 in the bubble) 13.20 ms at a 72.3-ms reference, **ratio 0.183** (asserted ≤ 0.22); a round at 40 actors 3.75 ms, 0.052 (≤ 0.11); a hunt's start 498 ms, 6.87 × (≤ 10 ×); the world build 497 ms, 6.87 ×; the field of view 0.295 ms a round, ratio 0.34 |
| Pacing sweep (D3's bot, the same 50 seeds as D3's "after" run) | **0 wins, 50 DIED, 0 CORRUPTED**; level p50 at turns 150 / 260 / 450 / 560 / 700 = 2 / 3 / 4 / 5 / 7 (targets 3 / 5 / 7 / 9 / 10); advisory (§20 Q41). Report: the session scratchpad's `review_gate_d/pacing_final.md` |
| Native ARM64 export (`tools/dev/export.sh --only arm64 --smoke`, exported from a scratchpad mirror) | EXPORT OK (110.2 MB: template 87.4 MB + PCK 22.8 MB, 578 s), PCK OK, VERSION OK. The smoke check itself passed (**SMOKE OK**: the menu in 6.9 s, the dev hunt, 30 rounds, the capture 1920 × 1166 with 70 colours, the abandon to the Run Summary, 15.3 s), but the process then **segfaulted at exit** (code 139, after "3 RIDs of type CanvasItem were leaked" and 15 GL texture leaks), so `export.sh` reports **SMOKE FAIL**. Not a phase-D regression: HEAD (phase C) exported and smoked the same way fails identically. The export carried the tree before the gate's two text fixes and two env-gated, mirror-only drivers (D1's frame driver, the gate's playthrough driver) |
| Native frames, the busiest scene (D1's frame driver on the export, 1920 × 1166, vsync off) | **busy fight (84 views, 109 in the bubble, 40 rounds): p99 13.30 ms** (mean 8.17, max 24.30; 2 of 4,209 frames over 20 ms; D1 measured 15.12) against §18.8's 20 ms; between rounds 8.07 mean; a round's submit frame 16.69 mean / 18.46 p99; a replay's end frame 10.41 / 18.91; idle at the camp 6.83 / 7.87 ms (127 draw calls), in the crowd 7.41 / 8.46 ms; per round the core 7.43 ms, `ReplayPlayer.play` 1.19 ms, a full `Hud.refresh()` 2.63 ms (D1 measured 5.50 before D4). The driver's process segfaults when it quits (as D1 found) |
| Windowed playthrough (real input: InputMap key events through `Input.parse_input_event`, a driver kept outside the repository) | one run on the native export and three in the editor, each on a random seed through the real menus (Enter), the Elder's quest dialog (E, Enter), fights by bumping, Health Potions from the hotbar, the fountain's dialog, the World Map, the Character window, the Quest Log, the Pause, YOU DIED; **no level-up was reached**: the level-1 Warden died at turns 43-215 in the three editor runs (a Rat King's pack at the camp's edge, an Ogre Brute L11 at turn 78), and the native run lost its fight to a driver bug (a refused diagonal bump repeated). Two text bugs found and fixed (above); no regression from the wave seen in 29 captures (the session scratchpad's `review_gate_d/play/`, `play2/`) |

Phase C ended at 843 scripts and 2,449 tests in 203 files. The wave brought 854 scripts and 2,488 tests in 207 files;
the gate ends at 855 scripts and 2,498 tests in 208 files.

## Phase D, by module

| Module | What it did (details in its status file) |
|---|---|
| D1 performance (`d1_perf.md`) | The worst-case round under §18.8's 16 ms (0.255 → 0.18 of the reference) with behaviour-preserving core changes (the closed-ring chase check, the padded windowed A*, occupancy masks, inline line of sight and cell checks, the bubble from the scheduler, cheaper seen stamp, field of view, leash, roaming, hooks, regeneration, hazards, stun checks); the terrain drawn from one atlas and the sea only where the ground does not cover it (draw calls 446 → 122); `test_hunt_timing` asserts the 0.22 ratio; `test_d1_perf` (6) |
| D2 juice and audio (`d2_juice_audio.md`) | 24 new cues (127 in the table), 10 retired with DD's dropped features; `SoundCue.duck_db`; the music beds of the Meadow, the Woods and the Necropolis and Morvath's battle stem on one 84-BPM grid, `MusicLayers` and `Audio.play_hunt_music` (one `AudioStreamSynchronized`), `HuntSoundscape` (bed and ambience by biome, the battle stem while the boss is engaged, the Necropolis bell); the `meadow` ambience; the replay's tier-1 juice (first-sight hold, the graveyard's shatter, the boss's death beats, Charge's dash, SECOND WIND, school motes, footsteps by biome, the meal, Coin Sack, fountain, clue site, goblin, quest and wave cues); `test_d2_juice_audio` (15) |
| D3 hunt bot and pacing (`d3_balance.md`) | `tools/balance/hunt_bot.gd` (GDD §18.9's policy through the real `WorldSession`), `hunt_sweep.gd` / `.tscn` (`--quick`, `--full`, `--seeds`, `--first`, `--merge`, `--trace`; the report against §3, §6.11, §19.11-19.15); the tuning: chests give XP (§6.6); the finding that the pacing misses §3 and why (section "Known issues"); `test_balance_hunt_bot` (5) |
| D4 UI leftovers (`d4_ui.md`) | The HUD's per-round refresh made incremental (`HudThreats`; about −60 %); the travel flag's pennant and edge arrow, "[>] Resume travel", the discovery and edge-of-the-known-map stops, stops by threats only; GDD §4.6's rest estimate, long-rest confirmation, rest chips and resting waits (`RestPlan`); the In-view stripes and chips; BE's twelve onboarding tips; the level-up "×2"; the World Map's coast, pings and labels; the Bag's Armor row, "Equips up to item level N", BE item tooltips; the inspected clue site; the boss card's tag; the TRADE tab's flights and purse count; the Auto-pickup setting handed to the run; `test_d4_ui` (14) |

## Gate D (the merge of D1-D4)

- **The core side of the UI's settings and rules** (D4's requests 1 and 3, GDD §9.14, §4.6):
  - Auto-pickup: `RunSession.auto_pickup` (a `PickupRules` value, All by default; `WorldScene.apply_auto_pickup`
    writes it at the start and on every Settings change); `MoveAction.arrive` passes it to
    `ItemPiles.pick_up(…, setting)`, which offers the bag only `PickupRules.auto_taken`'s stacks and keeps the rest
    in the pile, in pile order; G (`PickupAction`) still takes everything.
  - Rest rules: `RunQueries.hp_regenerates()` (Health Regen, a Nourished heal left, or the campfire's rest radius) now
    feeds `rest_reason` and `rest_wanted`, so a hero beside the campfire below its Max HP is never refused for a full
    pool; `RunQueries.rest_threats()` leaves out unprovoked Passive, Timid and Skittish creatures and a boss that has
    not woken ("You can't rest with an enemy in view."). D4's interim in `Travel` (`_campfire_rest`) is gone;
    `RestPlan.campfire_heals` stays as a forecast helper. Confirm long rests needs no core side (UI only, D4).
- **Chest XP by ring** (D3's request, GDD §6.6): `EntityTemplate.chest_xp_units` (chest 1, big chest 3; DD's chests
  0) and `InteractAction.chest_base_xp`: round(1.5 × K(the region's ring-band low)) per unit, 9 / 12 / 15 a chest and
  27 / 36 / 45 a big chest in R1 / R2 / R3 (R0 counts as R1, its band starting at 1 too); the flat `interact_xp`
  (D3's 12 / 36) is the fallback off the island. The chest tooltips read the same rule.
- **The fountain's heal numbers** (D2's request, §16.6): `Pois.drink` records the "+N" NUMBER events of HP and the pool
  (the HP and MANA events were already the run's central feedback).
- **D2's requests in the UI's files:** `trade_open` as the TRADE tab appears (`WindowManager.open_trade`);
  `rumor_buy` for a rumor bought (`TradeTab.buy_selected`); `quest_accept` on a quest giver's Accept (`PoiDialog.act`);
  `quest_progress` when a quest row's count moves (`ObjectiveTracker`, not when it turns READY); `ability_learned`
  0.3 s after the level-up's jingle (`Hud.LEARNED_CUE_DELAY`); `jingle_floor_clear` when Lair Intel reaches 3 (the
  Intel announcement now carries its level in `int_value`); the warnings' `toll` at −10 dB for 75 % and twice at
  −4 dB, 0.6 s apart, for 90 % (`Audio.play_at_volume`, new); the Endings no longer replay the boss's death cue (the
  replay plays it at the death beat); `WorldScene.end_audio`: a victory keeps the music and the ambience (the endings
  swell the ambience +6 dB for 3 s at 0.30 s, the fanfare ducks the music), CORRUPTED keeps only the hunt's bed (no
  battle stem, no stage layers) and stops the ambience, anything else stops both.
- **Fixes from the playthrough:** the Warden's rest refusal said "Mana is already full." (GDD §4.6 names the
  character's resource): `RunQueries.REST_FULL_ENERGY_REASON` "Energy is already full." and
  `REST_FULL_BOTH_ENERGY_REASON` "Health and Energy are already full." on a hunt whose character spends Energy (an
  arena run keeps DD's Mana lines); the hero's death line said "You die: the Ogre Brute's Slam on floor 1." (DD's
  floor): on a hunt it reads "You die: the Ogre Brute's Slam." (`CombatText.death_line` with no floor,
  `DeathService` passing none for a `WorldSession`).
- **The golden pin, re-pinned once** (`tests/test_golden_hunt.gd`, its comment says why): `GOLDEN_CHECKSUM`
  `394282cd…` → `03aae539…`. Only the chest XP moved it (the B7b bot opens one R1 chest in its 300 rounds: +7 XP):
  the old pin held on the combined tree with HEAD's two chest files, D1's work is behaviour-preserving (the pin held
  on HEAD plus D1's files), and D2, D4 and the gate's other settlements do not reach the pinned state. The world hash
  did not move.
- **New test file** `tests/test_gate_d.gd` (9): the three Auto-pickup settings, the campfire's rest, calm creatures
  and the rest, the chest XP by ring and in the opening's line, the fountain's numbers, the hunt's death line. `DB`
  refuses a negative `chest_xp_units`.
- **Not settled (recorded below):** D4's request 4 (`RunQueries.incoming_if_wait` is more than half of the HUD's
  round), D4's request 5 (the world side of several level-ups at once), D2's content request (`BossDef.cues` for
  Morvath's accents; `ReplayCues.BOSS_ACCENTS` stays the table).

## The map

The layers are DD's (CLAUDE.md "Key rules"): `scripts/core` is the pure simulation (no nodes, no autoloads),
`scripts/game` the autoloads and flow, `scripts/view` and `scripts/ui` the presentation. "BE" marks what BE built; "DD"
what stays of DD's code until its owner replaces it.

### Core (`scripts/core/`)

Phase D changed the core in two ways only: D1's behaviour-preserving speed-ups (`util/pathfinder.gd`,
`line_of_sight.gd`, `fov.gd`, `hook_registry.gd`; `world/occupancy.gd`, `world_map.gd`; `ai/enemy_brain.gd`;
`creatures/leash.gd`, `roaming.gd`; `turns/activity_bubble.gd`, `scheduler.gd`, `turn_system.gd`; `visual/seen_stamp.gd`,
`visual_recorder.gd`; `combat/stats_component.gd`; `conditions/…`; `levels/hazards.gd`) and the gate's rules above
(`run/run_session.gd` `auto_pickup`, `run/run_queries.gd` the rest rules, `entity/item_piles.gd`,
`turns/actions/move_action.gd`, `interact_action.gd`, `defs/entity_template.gd`, `pois/pois.gd`, `map/lair_intel.gd`).
The table of phase B stands:

| Folder | What it holds | Next |
|---|---|---|
| `heroes/` | **BE:** `CharacterDef`, `AbilityUnlock`, `KitEntry`, `HeroState` (level, XP, points, focus, hotbar), `HeroBuilder`, `LevelUp`, `AbilityBook`, `HuntRewards`; the lifts from `party/`. **DD:** `HeroClassDef`, `RaceDef`, `HeroRules`, `StatDerivation` (the engine tests' arena hero) | — |
| `progression/` | `Experience` and `SkillPoints`, each with a BE mode (`for_hero`) beside DD's | the XP decision (Known issues) |
| `items/` (+ `affixes/`, `drops/`, `facets/`) | DD's inventory, equipment, forge, rarity, requirements; **BE:** `ItemLevel`, `ItemRolls`, `PickupRules` (read by the step since gate D), `AffixRules`, the drop tables and pools, `CreatureDrops` | — |
| `skills/`, `conditions/` | DD's pipeline; **BE:** Dash, Recall, Nourish, the heal pool, Blink's leap | — |
| `combat/` (+ `passives/`) | DD's damage pipeline with B0's hooks; the passives (DD's ten families extended, BE's `StatPassive`, `OnKillPassive`, `DeathWardPassive`, `AuraPassive`, `BossWardPassive`, `PhasePassive`) | — |
| `ai/` | `EnemyBrain` with BE's layer (island creatures), DD's 13 behaviours, `BruteBehavior`, `SummonerBehavior.max_summons`; windowed paths with blocker masks (D1: padded A*, the closed-ring check) | tuning with the XP decision |
| `creatures/` | **BE:** the dispositions, `RoamIdle`, `Dispositions`, `Leash`, `Roaming`, `Flee`, `FarMover`, `CreatureSpawns`, `ChampionMaker`, the champions | — |
| `entity/` | `Entity`, `EntityRegistry` (the summons index), item piles (gate D: the Auto-pickup setting), `tall_look` | — |
| `levels/` | Level rules (+ `levels.rules_be`), `RingBands`, monster levels, ranks, hazards; **DD:** floor bands and the floor-boss files, still referenced by the AI, the entity, death and the view | DD's boss files go when nothing reads them |
| `world/` | **BE:** `WorldMap`, `WorldConfig`, `WorldRegion`, `BuiltWorld`, the `WorldBuilder` and its steps, `Occupancy` (D1: `blocker_mask`, `has_site_near`), `EntityFactory` | — |
| `dungeon/` | **DD leftovers:** `Spawner`'s helpers and `RawMap` (`room_center`) | — |
| `pois/` (+ `trade/`), `quests/`, `map/` | **BE:** POIs (gate D: the drink's heal numbers), trade, quests, Lair Intel (its level on the announcement), map markers | — |
| `bosses/`, `director/` | **BE:** Morvath's spawn, phases, structures, gate, the Undead Rising director | §12.7's stage-4 numbers with the XP decision |
| `turns/` | `TurnSystem` (the hunt's round; the bare round of the engine tests' arenas), `Scheduler` (D1: `takers`), `ActivityBubble`, the actions (gate D: `InteractAction.chest_base_xp`, the step's Auto-pickup) | — |
| `util/` | `SeededRng`, `SeedService`, `Dir8`, LOS, `Fov`, `Pathfinder`, hooks, `Stat` | — |
| `run/` | **BE:** `WorldSession` (the hunt), `CorruptionClock`, `RunSelection`, `RunResult`, `RunTracker`, `RunQueries` (gate D: `hp_regenerates`, `rest_threats`); `RunSession` (the base, and the engine tests' bare arena run; gate D: `auto_pickup`); **DD:** `PlayerBuilder` (the arena hero) | fold `RunSession` into `WorldSession` when the arena tests no longer need DD's hero |
| `encounters/`, `market/`, `party/`, `save/` | **DD leftovers** the content classes and the engine tests still type | — |
| `visual/`, `enums.gd` | `VisualEvent` (+ `announce`, `convert_beat`, the seen stamp), the enums | — |

### Game and flow (`scripts/game/`)

| File | What it does |
|---|---|
| `app.gd` (App) | C5: every scene change runs the Hunter's Curtain with its emblem; `start_run`, `end_run`, `go_to_menu`, `discard_next_result`, the session's last choices, `hunt_again_selection` |
| `boot.gd` | C5: the title in `DisplayLabel`, "LOADING CONTENT…", DD's spinner and error dialog |
| `world_scene.gd` (WorldScene, `scenes/world/world.tscn`) | builds the hunt, the `WorldContext`, binds every part, the arrival, the endings, the window's close request; D4: `apply_auto_pickup`; gate D: `end_audio` (the music and ambience as an ending starts) |
| `audio.gd` (Audio) + `audio/` | DD's service; D2: `SoundCue.duck_db`, `MusicLayers`, the hunt's music (`play_hunt_music`, `set_music_bed`, `set_music_stage`, `set_music_battle`), `HuntSoundscape` (made by `ReplayPlayer.bind` for hunts); gate D: `play_at_volume` |
| `settings.gd` (Settings) | C5's BE rows: Creature plates, Quest tracker, Auto-pickup (read by the core since gate D), Confirm long rests (read by `RestPlan`) |
| `db.gd`, `display_scale.gd`, `smoke_check.gd`, `checks/` | DD's, with BE's validators (phase B; gate D: `chest_xp_units`) |

### Presentation (`scripts/view/`, `scripts/ui/`, `scenes/`, `ui/theme/`)

| Folder | What it holds |
|---|---|
| `ui/theme/`, `tools/theme/`, `scripts/ui/framework/` | C1: the Kelp & Coral theme (`UiPalette`, the variations, Doto and Handjet), DD's window, tooltip, toast, dialog and spring framework with DH's channels |
| `scripts/view/` | C2: `WorldView` (128-px cells at zoom 0.5, terrain layers, fog, lazy views, plates, shadows, remains), `EntityView`, the replay at 128 px, `WorldMapTexture` + `world_map.gdshader`; D1: `TerrainLayers` from one atlas, the sea only where it shows; D2: the replay's tier-1 juice (`replay_player.gd`, `replay/` cues, bursts, timings, the dash), `data/fx/bursts/` (51 BurstDefs) |
| `scripts/ui/hud/` | C3's sidebar, tracker, boss bar, banners, toasts, `CorruptionFx`, `HuntMoments`, `HudFlights`, minimap; D4: `HudThreats` (one threat snapshot a refresh), `TravelFlagMarker`, the In-view stripes, BE's tips, the "×2" toast; gate D: the toll levels and the lair's jingle (`HuntMoments`), the delayed `ability_learned`, `quest_progress` |
| `scripts/ui/play/` | C3: `WorldContext`, `PlayActs`, `TravelGraph` (D4: `nearest_reachable`), `Travel` (D4: the flag's resume, discovery and edge stops, the Rest mode's estimate, confirmation and chips), `RestPlan` (D4), `RunDialogs` |
| `scripts/ui/windows/`, `scripts/ui/tooltips/` | C4: the Character window (BAG with Armor, STATS with "Equips up to item level N", SKILLS, TRADE with D4's flights and gate D's `trade_open` / `rumor_buy`), Inspect, the Quest Log, the World Map (D4: coast, pings, labels), the POI dialogs (gate D: `quest_accept`), Messages; the hunt's tooltips (gate D: the chest XP by ring) |
| `scripts/ui/menu/`, `scripts/ui/endings/` | C5: the menus, the Run Summary, `PauseMenu`, `HunterCurtain`, `RandomReveal`; `Endings` (gate D: no second death cue; the victory's ambience swell) |
| `tools/` | `check_scripts`, the theme and content tables, `dev/` (the wrapper, `export.sh`, `write_project_input.gd`), `audio/` (D2's recipes: `retro_sfx.gd`, `retro_music.gd`), **`balance/` (D3: `hunt_bot.gd`, `hunt_sweep.gd` / `.tscn`)**, `ui_gallery`; the screenshot tool still stages DD's states (phase E rebuilds it) |
| `tests/` | the engine's, the modules', the hunt's, the UI's, `test_gate_c_seams`; phase D's `test_d1_perf`, `test_d2_juice_audio`, `test_balance_hunt_bot`, `test_d4_ui`, `test_gate_d` |

## What remains (GDD §18.4, `M3A_PLAN.md`)

| Phase | Work |
|---|---|
| D (decision) | the XP and stage-4 decision the pacing needs (Known issues); D's "done when" (the pacing near §3's targets) is not met, and §20 Q41 makes the sweep advisory |
| E | windowed playtests, the screenshot tool on the island, fixes, Windows builds, the user's review |

## Known issues and leftovers

- **The pacing misses §3's targets by a wide margin** (D3, confirmed by the gate's sweep): 0 wins in 50 hunts, level
  p50 5 at turn 560 (target 9), 22 of 50 deaths in stage 4. The island supplies about 65 % of §6.11's XP (R1 averages
  4.75 base XP a creature against 5.9, R3 10.8 against 14.0), the bot realises about 0.4 XP a turn against the
  route's 0.84-1.0, and stage 4's director undead (up to 16 at the seed cell's level + 2) kill a hero below the
  curve. D3's diagnostics: about ×1.5 XP (a hunt XP rate near 1.2) puts the bot on §19.12's curve, but it still dies
  in stage 4 or the lair. **A rule-level decision is the user's** (the hunt XP rate ×0.8, §6.6's K and the Minion
  reward, or the creature mix; then §12.7's stage-4 numbers). Also from D3: Ogre Brutes roaming from R2 into R1 and
  L3+ Rat Kings with summons 8-12 cells from the camp kill early (about 15 of 50 deaths before turn 400); Goblin Purses
  and The Rat King's Court stall (4 and 10 of 36 accepted were turned in). The bot is a lower bound on a player
  (about 5 chests and 6 gear pieces by turn 600; it never destroys structures).
- **Performance margins:** the worst-case round asserts 0.22 and measures 0.18-0.21 (thin on a loaded machine); the
  field of view is 0.30-0.38 ms in the loaded editor (§18.8: 0.3 ms; not measured natively); in the emulated editor
  the busiest scene's frame p99 is about 25 ms (a round's core about 15 ms emulated), the export holds §18.8's budget
  (Checks). Native frames are GPU-bound on this laptop (each full-screen layer about 3 ms; the HUD 2.4 ms).
- **The HUD's round** is about 5-6 ms emulated; more than half is `RunQueries.incoming_if_wait` (a brain refresh and
  attack previews per visible hostile): a per-round cache in the core would halve it (D4's request 4, open).
- **Not built (phase D's lists):** the world side of several level-ups at once (one pillar with a "×2" chip; the HUD
  shows its toast); the quest's COMPLETE stamp (not tier 1); telegraph pulses, the WARDED ripple, gate-opened and
  manifestation effects (nothing in M3a triggers them); Morvath's stage layers L2-L6 (tier 2: the machinery and tests
  exist, the `MusicLayers` has none) and the spot ambience deck (tier 2); the long-rest chip has no tone of its own;
  the fonts lack "≈", so the rest texts write "~71".
- **Audio:** every new sound is an untuned first take and nothing was judged by ear; the stems' levels inside the
  `AudioStreamSynchronized` are checked by state. `BossDef.cues`, `music_bed`, `music_layers`, `battle_stem` and
  `BiomeDef.ambience`, `music`, `footsteps` stay unread (the audio tables carry the links; D2's content request).
  `tools/audio/boards/*.tsv` (DD's listening boards) still name retired cues (history).
- **Small on screen:** D2's 4-8-px shards and the victory's motes at 1080p, the hero's 6-canvas-px hops (tuning for
  the review).
- **Seen in the gate's playthrough (phase E):** a burst of hits and heals on the hero stacks its numbers three cells
  and more above it, where they read as another creature's ("+22" over a rat); the early deaths D3 reported happen on
  random seeds in play too (a Rat King's pack of level-3 rats beside the camp at turn 43, level-7 and level-9 rats and
  an Ogre Brute L11 in R1-R2 before turn 100).
- **The exported ARM64 build segfaults at exit** (code 139) after leaking 3 CanvasItem RIDs and 15 GL textures, also
  after the smoke check's own clean SMOKE OK, so `export.sh --smoke` fails; HEAD (phase C) does the same, so it
  predates phase D (D1 saw it with its frame driver). CLAUDE.md's "the official export templates exit cleanly" no
  longer holds for this build: phase E must find what holds the textures at exit.
- **Framework and content requests left open:** a native `hunt` toast tone; `Overlay.show_tooltip` and context menus
  over exclusive windows; `BossDef.short_name` and `BossDef.counters`; `WorldMapTexture`'s sea and silhouette colours
  as `UiPalette` tokens; the Pause's Abandon and Quit to Menu confirmations are not `RunDialogs.dialog_of` kinds.
- **DD's leftovers** (`status/integration.md` §6.4): `RunSession` as the arena run's base with DD's hero, DD's dungeon
  type and floor-boss files, the encounter and market data classes, WorldMap's DD members, the stairs and exit
  branches of the HUD tooltips and the map, the retired input actions `descend`, `leave` and `apply` (defined,
  unbound), the screenshot tool's DD states, `WorldLight` and `BloodView` (waiting, GDD §17.7).
- **Placeholders:** BE biomes carry a `BiomeTiles` file only for the frozen `DB._check_biome`; the creature XP rewards
  are placeholders inside their tiers' bands (part of the XP decision); the camp diorama of the Main Menu is drawn from
  tiles and props in code.
- **Advisory warnings:** `ChecksHeroes` `push_warning`s Charge's and Cleave's cooldowns at every content load.
- A headless import rewrites `default_bus_layout.tres` in a mirror; do not copy it back (CLAUDE.md).
- DD's load-sensitive `test_ui_spring::test_64_live_springs_step_within_their_budget` can fail on a loaded machine;
  so can `test_hunt_timing`'s worst case near its 0.22 limit.
