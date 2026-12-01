# Codebase status after phase E (2026-12-01)

The current map of the M3a prototype, ready for the user's review (`PLAYTEST.md`). The code is DailyDungeonGodot (DD)
minus the features the GDD drops, with BE's naming adopted (phase A), plus BE's core systems (phase B), BE's
presentation (phase C), phase D's feel and balance (D1 performance, D2 juice tier 1 and audio, D3 the balance hunt bot,
D4 the UI leftovers, gate D) and phase E's verification (E1 the balance pass, E2 the fixes, the windowed playthrough
and the Windows builds). **The game is the hunt, from the boot to the Run Summary**: Boot → Main Menu → Boss Selection
(Morvath; the other three bosses and Random shown, Random drawing Morvath) → Character Selection (the Warden; the
Ranger and the Pyromancer shown locked) → the Hunter's Curtain → the hunt on `WorldSession` in the world scene → the
ending (Victory, YOU DIED, CORRUPTED, or none for an abandon) → the Run Summary → Hunt Again, New Hunt or the Main Menu.
History and numbers of phase A: `BASELINE.md`. The core contracts: `CONTRACTS.md`. Each module's report:
`status/<module>.md` (`integration.md` the session API; `c1_theme.md` … `c5_menus.md` phase C; `d1_perf.md`,
`d2_juice_audio.md`, `d3_balance.md`, `d4_ui.md` phase D; `e1_balance.md` phase E's tuning log). The rules for
running and checking: `CLAUDE.md`.

## Checks at the end of phase E (E2, mirror `mirror_e2`)

| Check | Result |
|---|---|
| `tools/check_scripts.gd` (and with `-d --ignore-error-breaks`) | **CHECK OK 857 scripts, 20 scenes, 0 warnings** |
| Whole suite, `tests/test_runner.tscn` | **TESTS: 2512 passed, 0 failed** (210 files), 543 s (the runner's `TIME` line); the timing tests: the worst-case round (109 in the bubble) 10.26 ms at a 72.0-ms reference, **ratio 0.143** (≤ 0.22), a round at 40 actors 0.051 (≤ 0.11). The run's two SCRIPT ERROR lines are expected (Phase E) |
| Golden pins | unchanged by E2 (`WORLD_HASH` 1048528421, `GOLDEN_CHECKSUM` a69eaae6…, both E1's): E2's core changes are the death line's wording and the log's article for a named boss, which the pinned state does not hold |
| Pacing sweep (E1's final, D3's 50 seeds, the hunt bot) | **6 wins (12 %), 44 DIED, 0 CORRUPTED**; winning turn p50 1,049; level p50 at turns 260 / 560 = 4 / 8 (targets 5 / 9); no death before turn 100; the boss met at level 14 (target 12-13). Details: `status/e1_balance.md` |
| Native ARM64 export (`tools/dev/export.sh`, exported from a scratchpad mirror, copied to `builds/`) | EXPORT OK (115,579,872 bytes, 110.2 MB: template 87.4 MB + PCK 22.8 MB, 363 s), PCK OK, VERSION OK; **SMOKE OK** (the menu in 7.0 s, the dev hunt, 30 rounds, the abandon to the Run Summary, 17 s) **and exit code 0**, five smokes in a row since the fix (the first export of E2, before it, still crashed: 139); **LAUNCH OK** (a normal launch closed by WM_CLOSE, exit code 0). `builds/windows_arm64/BossExtermination.exe` |
| x86_64 export (emulated on this laptop) | EXPORT OK (133,186,016 bytes, 127.0 MB: template 104.2 MB + PCK 22.8 MB, 361 s), PCK OK, VERSION OK; **SMOKE OK** (emulated: the menu in 12.1 s, 23 s in all, exit code 0); **LAUNCH OK** (exit code 0). `builds/windows_x86_64/BossExtermination.exe` |
| Windowed playthrough (real input: InputMap key events through `Input.parse_input_event`; a driver kept in the mirror only; scaffolding logged as such) | six runs in the editor at 1920 × 1080 on random seeds: the menus by Enter, the Elder's quest offer, real fights (a rat pack, boars), Health Potions, a level-up of four levels at once with Bloodthirst and Charge learned, the quest turned in with a reward picked by the arrow keys, a Health Potion bought at the trader, the fountain, the World Map, the Character window, the Quest Log, a region's banner, stage 2's banner, Morvath's first sight, the boss fight by bumping, the victory and the Run Summary (YOU DIED in two runs). Scaffolding: XP to levels 5 and 13, the quest's meat, the hero put at a region's edge and in view of Morvath, the clock moved to turn 199, Morvath cut to 4 % HP, the hero's HP topped up in the fight. 22 captures in the session scratchpad's `review_e2/` |

Phase D ended at 855 scripts and 2,498 tests in 208 files (gate D); E1 at 856 scripts and 2,503 tests in 209 files;
E2 at 857 scripts and 2,512 tests in 210 files.

## Phase E

| Step | What it did (details) |
|---|---|
| E1 balance (`status/e1_balance.md`, commit e2039b30) | The hunt bot became a fair proxy (depth levels, the EVEN band, retreats, potions, refits, structures); rules: the ring leash, roam goals in the home ring, kinds placed by depth level, summons sharing their summoner's home; numbers: `LevelRules.kill_xp_factor` 1.3 on creature kills, the Standard hunt XP rate ×0.8 → ×1.1, Undead Rising (at most 6 hunting, offsets −1/0/0/+1/+1/+2, periods 60/50/45/45/40/40, sizes 2/3/3/3/4/5), Goblin Purses 3 → 2 sacks. 0 → 6 wins of 50; the GDD values it moves (its section 5) are now in the GDD: the user approved them and they were carried in on 2026-12-01 (GDD §20, decision 10) |
| E2 fixes, playthrough, builds | below |

E2, what changed:

- **The exit crash of every build** (the export's SMOKE FAIL since phase C; the editor's "segfault at exit in a quarter of
  the runs"): `UiMotion` connected a GDScript lambda to `RenderingServer.frame_pre_draw` (DD's code). The
  RenderingServer is freed after the scripting language at exit, so the lambda (holding its script) was destroyed
  after GDScript itself: a crash once the menu had used a visual offset. The hook is now the script's static method
  (an object callable) and is disconnected when the root leaves the tree (`UiMotion._unhook_pre_draw`). Probes in the
  editor: quitting from the boot screen was clean, from the Main Menu it crashed 6 of 6 times before the fix.
- **Leaked nodes at exit** (the "3 RIDs of type CanvasItem" and 15 GL textures: their theme caches): the Run Summary's
  empty FOUND icon row (`_found_block` now frees it), Character Selection's Auto-assign toggle while no character is
  shown (freed with the screen, `NOTIFICATION_PREDELETE`), and an unused row in `PoiDialog._add_primary`, made by every
  dialog with a primary button. A windowed hunt now exits with no leaked RID.
- **Floating numbers** (gate D's finding): `FxLayer.OWN_LIFT_CAP` (one overlay cell): past it an entity's older texts fade
  early and the new one starts at the entity, so a burst of hits and heals never climbs more than about a cell and a
  rise above it; a title-size text (a level-up, SECOND WIND) is never faded by numbers.
- **Several levels at once** (GDD §16.7, D4's request 5): the replay shows one pillar and "Level 9! ×2" with the batch's
  last LEVEL_UP (`ReplayPlayer.level_up_line`); the HUD's toast already said the same.
- **Lines seen in play:** a hunt's death line reads "Slain by {cause} on turn {n}." (`WorldSession.SLAIN_LINE`, GDD §2
  S11a; it read "poison from the Rat King." in lower case on the death screen and the summary); `SkillText.subject` and
  `object_name` take no article for a name of its own ("Morvath heals 14.", was "The Morvath heals 14."); the quest
  reward pick names its keys ("Click a reward, or press Left / Right, to choose it.").
- **The suite's two SCRIPT ERROR lines** are expected: `test_combat_pipeline::test_a_failing_stage_leaves_the_service_usable`
  ("Cannot call method 'call' on a null value", a broken hook on purpose) and
  `test_util_stat::test_batch_ends_when_the_callable_fails` ("Out of bounds get index '3'", a failing callable on
  purpose); both call `expect_errors(1)`.
- **Tests:** `tests/test_e2_review.gd` (6: no orphan after the summary and its menu, the toggle freed with its screen,
  the level-up line, one pillar and "×2" in a batch, the death line, the named boss's article); `test_world_view_fx`
  (the cap: the stack test, the later-text test and the four-text test re-read for it, a long burst, a title text);
  `test_c4_hunt_windows` (a POI dialog leaves no orphan).
- **Not done (D4's request 4):** the per-round `RunQueries.incoming_if_wait` cache. Since D4's `HudThreats` the HUD asks
  it once a round (on caught-up; plus once a batch end while a chained walk plays), so a cache keyed on the round saves
  nothing in a normal round; halving the remaining 2.3-2.9 ms (emulated) needs a cheaper `_threat` (a brain refresh,
  CastValidator and a damage preview per visible hostile), a behaviour-sensitive core change left for later. The native
  build holds §18.8's frame budget (D1's p99 13.3 ms against 20 ms).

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
Phase E changed it with E1's rules (`creatures/leash.gd`, `roaming.gd`, `world/creature_placer.gd`,
`skills/effects/spawn_minion_effect.gd`, `levels/level_rules.gd`, `levels.gd`, `monster_levels.gd`, and the data
listed under "Phase E") and E2's two lines (`run/world_session.gd` `SLAIN_LINE`, `skills/skill_text.gd`). The table of
phase B stands:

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
| `ui/theme/`, `tools/theme/`, `scripts/ui/framework/` | C1: the Kelp & Coral theme (`UiPalette`, the variations, Doto and Handjet), DD's window, tooltip, toast, dialog and spring framework with DH's channels; E2: `UiMotion`'s pre-draw hook is an object callable dropped at exit |
| `scripts/view/` | C2: `WorldView` (128-px cells at zoom 0.5, terrain layers, fog, lazy views, plates, shadows, remains), `EntityView`, the replay at 128 px, `WorldMapTexture` + `world_map.gdshader`; D1: `TerrainLayers` from one atlas, the sea only where it shows; D2: the replay's tier-1 juice (`replay_player.gd`, `replay/` cues, bursts, timings, the dash), `data/fx/bursts/` (51 BurstDefs); E2: `FxLayer.OWN_LIFT_CAP`, one pillar and "Level 9! ×2" for several levels in a batch |
| `scripts/ui/hud/` | C3's sidebar, tracker, boss bar, banners, toasts, `CorruptionFx`, `HuntMoments`, `HudFlights`, minimap; D4: `HudThreats` (one threat snapshot a refresh), `TravelFlagMarker`, the In-view stripes, BE's tips, the "×2" toast; gate D: the toll levels and the lair's jingle (`HuntMoments`), the delayed `ability_learned`, `quest_progress` |
| `scripts/ui/play/` | C3: `WorldContext`, `PlayActs`, `TravelGraph` (D4: `nearest_reachable`), `Travel` (D4: the flag's resume, discovery and edge stops, the Rest mode's estimate, confirmation and chips), `RestPlan` (D4), `RunDialogs` |
| `scripts/ui/windows/`, `scripts/ui/tooltips/` | C4: the Character window (BAG with Armor, STATS with "Equips up to item level N", SKILLS, TRADE with D4's flights and gate D's `trade_open` / `rumor_buy`), Inspect, the Quest Log, the World Map (D4: coast, pings, labels), the POI dialogs (gate D: `quest_accept`), Messages; the hunt's tooltips (gate D: the chest XP by ring) |
| `scripts/ui/menu/`, `scripts/ui/endings/` | C5: the menus, the Run Summary, `PauseMenu`, `HunterCurtain`, `RandomReveal`; `Endings` (gate D: no second death cue; the victory's ambience swell) |
| `tools/` | `check_scripts`, the theme and content tables, `dev/` (the wrapper, `export.sh`, `write_project_input.gd`), `audio/` (D2's recipes: `retro_sfx.gd`, `retro_music.gd`), **`balance/` (D3: `hunt_bot.gd`, `hunt_sweep.gd` / `.tscn`)**, `ui_gallery`; the screenshot tool still stages DD's states (phase E rebuilds it) |
| `tests/` | the engine's, the modules', the hunt's, the UI's, `test_gate_c_seams`; phase D's `test_d1_perf`, `test_d2_juice_audio`, `test_balance_hunt_bot`, `test_d4_ui`, `test_gate_d`; phase E's `test_e1_balance`, `test_e2_review` |

## What remains (GDD §18.4, `M3A_PLAN.md`)

| When | Work |
|---|---|
| The user's review (M3a's last "done when") | play the builds (`PLAYTEST.md`); the decision it asks for: the win rate (E1's tuning, `status/e1_balance.md` section 5, was approved and is in the GDD since 2026-12-01) |
| After the review | fold the review's notes into the GDD (E1's values are already in it); the screenshot tool still stages DD's states (`tools/`; not rebuilt on the island in phase E); M3b (`M3A_PLAN.md`, GDD §20.3) |

## Known issues and leftovers

- **Kill XP is rounded twice for summons, director spawns and Illuminated creatures** (`HuntRewards`, B2): the
  ENTITY_DYING factor (×0.5, ×1.5) rounds to an integer before the hunt XP rate applies, where GDD §6.6 rounds once at
  the end. Most values agree; some differ by 1 (the GDD's L10 Illuminated Owlbear grants 21, the code 22).
- **The pacing misses two of §3's targets** (E1's final sweep, `status/e1_balance.md` section 4): the bot wins 6 of 50
  hunts (target at least half) and meets the boss at level 14 (12-13). Stage 4's undead and the lair kill 30 of 50
  (19 and 11); the bot's gear lags (item level 5-7 at hero level 13-14; it rarely sees the R2-R3 traders); quests 1.7
  turned in a hunt (target 4). Four targets are met (the winning turn, the level curve within one level, no early
  deaths, no CORRUPTED). E1's rule and number changes (§3, §6.6, §10.10, §11.3, §12.7, §13.4)
  were approved by the user and are now in the GDD (carried in on 2026-12-01).
- **Early danger in play:** a driver exploring R1's outer half at level 1 still met a Rat King's pack of level-5 rats
  (one run died at turn 50 to its poison, another at turn 83); E1's bot avoids them by the depth level the map shows.
- **Performance margins:** the worst-case round asserts 0.22 (E1 measured 0.141 with the hunt cap of 6); the field
  of view is 0.30-0.38 ms in the loaded editor (§18.8: 0.3 ms; not measured natively); the export holds §18.8's frame
  budget (gate D: p99 13.3 ms). Native frames are GPU-bound on this laptop.
- **The HUD's round** is about 5-6 ms emulated; more than half is `RunQueries.incoming_if_wait` (Phase E: why the round
  cache was not done).
- **Not built:** the quest's COMPLETE stamp (not tier 1); telegraph pulses, the WARDED ripple, gate-opened and
  manifestation effects (nothing in M3a triggers them); Morvath's stage layers L2-L6 (tier 2: the machinery and tests
  exist, the `MusicLayers` has none) and the spot ambience deck (tier 2); the long-rest chip has no tone of its own;
  the fonts lack "≈", so the rest texts write "~71".
- **Audio:** every new sound is an untuned first take and nothing was judged by ear; the stems' levels inside the
  `AudioStreamSynchronized` are checked by state. `BossDef.cues`, `music_bed`, `music_layers`, `battle_stem` and
  `BiomeDef.ambience`, `music`, `footsteps` stay unread (the audio tables carry the links; D2's content request).
  `tools/audio/boards/*.tsv` (DD's listening boards) still name retired cues (history).
- **Art stand-ins:** the Whispering Woods ground (a, b) and rock are the Heartland Meadow tiles recoloured (no PixelLab
  generations were left), the Necropolis bog water is the fresh-water tile recoloured; the hedge and the ash ground
  are weak first attempts (`assets/manifest_terrain.json`); the cursors are DD's.
- **Small on screen:** D2's 4-8-px shards and the victory's motes at 1080p, the hero's 6-canvas-px hops, the floating
  numbers (tuning for the review).
- **The Steam editor binary** may still crash at exit now and then (1 of 3 editor runs after the fix quit from the
  menu with 139; the wrapper takes the result line). The exported builds exit cleanly (five ARM64 smokes, one x86_64 smoke and both launches).
- **Framework and content requests left open:** a native `hunt` toast tone; `Overlay.show_tooltip` and context menus
  over exclusive windows; `BossDef.short_name` and `BossDef.counters`; `WorldMapTexture`'s sea and silhouette colours
  as `UiPalette` tokens; the Pause's Abandon and Quit to Menu confirmations are not `RunDialogs.dialog_of` kinds.
- **DD's leftovers** (`status/integration.md` §6.4): `RunSession` as the arena run's base with DD's hero, DD's dungeon
  type and floor-boss files, the encounter and market data classes, WorldMap's DD members, the stairs and exit
  branches of the HUD tooltips and the map, the retired input actions `descend`, `leave` and `apply` (defined,
  unbound), the screenshot tool's DD states, `WorldLight` and `BloodView` (waiting, GDD §17.7).
- **Placeholders:** BE biomes carry a `BiomeTiles` file only for the frozen `DB._check_biome`; the creature XP rewards
  sit inside their tiers' bands (with E1's kill factor); the camp diorama of the Main Menu is drawn from tiles and
  props in code.
- **Advisory warnings:** `ChecksHeroes` `push_warning`s Charge's and Cleave's cooldowns at every content load.
- A headless import rewrites `default_bus_layout.tres` in a mirror; do not copy it back (CLAUDE.md).
- DD's load-sensitive `test_ui_spring::test_64_live_springs_step_within_their_budget` can fail on a loaded machine;
  so can `test_hunt_timing`'s worst case near its 0.22 limit.
