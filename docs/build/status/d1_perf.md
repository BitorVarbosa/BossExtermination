# D1 performance: status (2026-11-30)

Step D1 of phase D (`M3A_PLAN.md`; GDD §18.8 "Budgets" and "Techniques", §18.9 "Timing"): the worst-case round brought
under GDD §18.8's 16 ms and asserted, the typical round and the world build kept, and the frames of the busiest scene
measured natively (an ARM64 export) and brought under §18.8's p99 of 20 ms. Every core change keeps every answer the
same: the golden pins do not move (section 4). Not committed (the gate commits the wave).

## 1. What is done

### 1.1 The core round (`scripts/core/**`, behaviour-preserving)

The profile came from a replica of `TurnSystem._resolve_hunt_round` with every segment timed (a probe kept outside the
repository, `review_d1_perf/d1_round_probe.gd.txt`) on `test_hunt_timing`'s worst case (rounds 1-20, the ones the
test times), plus mirror-only counters in the A*, the roaming and `EnemyBrain.step_toward`.

| Part | Files | What changed (same answers) |
|---|---|---|
| Crowd chases | `util/pathfinder.gd` (`goal_ring_closed`, new), `ai/enemy_brain.gd` (`_chase_windowed`) | a goal whose eight neighbours are all blocked, cut corners or outside the window (the hero ringed by the crowd) is `NO_PATH` at once: the search would have said so at its sealed-goal check after 24 expansions; the brain skips that search and its mask and goes straight to the entity-ignoring fallback. `find_path_in` applies the same check for caps ≥ 24 (a smaller cap keeps its `CAPPED`) |
| Windowed A* | `util/pathfinder.gd` (`find_path_in`, `_goal_sealed_in`, `_reconstruct_padded`) | the arrays cover the window padded by one closed cell on every side (a neighbour is the cell's index plus a fixed delta, no bounds test), the best cost kept as a float beside the step counts (the same expression, evaluated once), the sealed-goal flood over window bytes with the caches read inline (it ran in most roam searches and was a quarter of their cost). The heap, the neighbour order and every pop are B7b's, so every path is |
| Blocker masks | `world/occupancy.gd` (`blocker_mask`, new), `EnemyBrain.blocker_mask` | written straight from the buckets (no cell list, `has_point` and `blocks_cell` inline): the bytes `Pathfinder.mask_of` gave |
| Perception | `util/line_of_sight.gd` (`_trace_map`), `EnemyBrain.refresh`, `update_perception`, `decide`, `_hearing` | a plain WorldMap's `blocks_sight` read inline along the Bresenham walk (terrain, landmark bytes, `Occupancy.sight_blocker_at`) instead of a Callable per cell; the distance computed once; `is_be`, `is_lurking`, `is_dormant` read inline |
| Cell questions | `world/world_map.gd` (`cell_index`, `is_walkable`, `is_free`, `can_step`) | on a plain WorldMap (`get_script() == WorldMap`, cached) the terrain bytes are read inline; a subclass that overrides `in_bounds` or `is_walkable` (the spatial tests' `GridFloor`) is still asked |
| Leash and Recovering | `creatures/leash.gd` (`prelude`, `turn_handler`, `recover`), `EnemyBrain.kind_lurks` (new) | the prelude's leash test and the calm lurker's re-hiding inline (`_rehide` folded in), the template's `lurks()` read once per brain; Recovering's full-HP exit first (a calm creature at full HP, nearly every one every turn, leaves at once) |
| Roaming | `creatures/roaming.gd` (`mix`, `is_goal_ok`), `Occupancy.has_site_near` (new) | the hash unrolled (no array per call); a goal's cheap tests first (R0 rejects most goals of a Hostile near the camp) and the keep-clear scan from the buckets without the list `within` builds |
| The tick | `util/hook_registry.gd` (`dispatch`), `levels/hazards.gd` (`on_turn_start`), `turns/turn_system.gd` (`_regenerate`), `combat/stats_component.gd` (`value_of`, new), `conditions/conditions_component.gd` (`is_empty`, new), `conditions/effects/stun_condition_effect.gd` (`holds`), `Leash.has_harmful` | a lone handler dispatched inline; the hazard under an actor looked up first; the regeneration's two stats read without the key's type checks; the stun and harmful checks skip an empty condition list without copying it |
| The bubble | `turns/activity_bubble.gd` (`snapshot`, `members_of`, `_members_unsorted`), `turns/scheduler.gd` (`takers`, new) | the members scanned from the scheduler's list (about 180 takers) instead of every entity of the 49 buckets, then sorted as before; a snapshot whose members equal the last one's keeps its order (the order is a pure function of the set) and skips the sort |
| The close | `visual/seen_stamp.gd`, `visual/visual_recorder.gd` (`begin_turn`), `world/world_map.gd` (`apply_view_box`), `util/fov.gd` (`compute_box`, `_disc_table`, `_trace_deltas`) | the stamp reads the map's visible bytes inline and works out each event's own place once for both passes; the view pass skips empty cells instead of copying their (empty) lists; the field of view's two traces per disc cell come precomputed as index deltas (per radius and box width, built once), checked in `_clear`'s order |
| Occupancy moves | `world/occupancy.gd` (`_put_in`, `_take_out`) | one dictionary lookup each, no membership scans (`add` and `move` only put in an entity that is on no list) |

### 1.2 The world drawing (`scripts/view/terrain_layers.gd`)

The frame driver (section 2.3) hid each part of the world scene in turn: on this machine's GPU (Adreno X1-45, GL
Compatibility over ANGLE/D3D12) **every full-screen layer costs about 3 ms a frame**, natively as in the editor, whatever
its filter or shader; the terrain (sea, ground, blend, obstacles) was about 8 of the 11 ms of a frame, the HUD 2.4 ms.

| Part | What changed |
|---|---|
| One terrain atlas | a build sets its tiles at its end (`_commit`): every 128-px texture of the build is packed into one atlas (`ATLAS_COLUMNS` 16 wide, each tile on its own 128-px square, so no mipmap level mixes two tiles; mipmaps generated; the source pads tiles against seams as before), so a layer draws a rendering quadrant in one batch instead of one per texture change (the ground's variants alternate cell by cell). Any other texture (a DD arena's 32-px tiles, an override of another size) keeps its own source. The queries (`ground_texture_at`, `blend_texture_at`, `obstacle_texture_at`, `water_texture_at`, `texture_count`) answer as before. Draw calls: 740 → 125 at the camp, 446 → 122 in the crowd |
| The sea only where it shows | the one sprite under the whole island and its margin (a full-screen layer under the land, about 3 ms a frame) became four margin strips round the grid (`_sea` the top one, `SeaBottom`, `SeaLeft`, `SeaRight`) and a `SeaCells` layer with a sea tile on every grid cell the ground does not cover (no ground, or a ground texture with alpha), on the same sea shader (it reads world positions, so its wave is unchanged). The tile meets the grid on cell borders as before |

The picture is the same: the windowed captures at the camp and in the crowd are byte-identical before and after
(`review_d1_perf/camp_*.png`, `crowd_*.png`); at the coast only the sea's time-based wave differs (`coast_*.png`).
The terrain build takes about 40 ms more in the editor (430 against 390 ms, behind the Hunter's Curtain).

### 1.3 Tests

| File | Tests |
|---|---|
| `tests/test_hunt_timing.gd` | the worst case now **asserts** GDD §18.8's 0.22 of the reference (the 0.32 guard and the "MISSED" report are gone); the doc says what D1 did |
| `tests/test_d1_perf.gd` (new, 6) | the padded search finds what B7b's search finds (kept verbatim in the file as `RefWindowed`, fresh arrays instead of the static scratch) in small windows at the map's edges, with caps 16-512, masks, callables and none; a closed ring is a goal that search cannot reach; `Occupancy.blocker_mask` is `Pathfinder.mask_of` of the blocking cells; a plain map's inline line of sight is the Callable's (with pillars); `has_site_near` is the `within` scan; the bubble's kept order is `members_of`'s |

`tests/test_d1_perf.gd.uid` was copied back. No other new scripts or assets.

## 2. Numbers

### 2.1 The core round, in the emulated editor (GDD §18.9: against `test_hunt_timing`'s reference workload)

The reference work measured 72-113 ms through the day (the other agents' runs loading the machine); the ratio is what
the tests assert.

| Budget | Before (HEAD, B7b) | After (D1) | Budget ratio | Verdict |
|---|---|---|---|---|
| Worst case: stage 6, 68 director undead + 40 roamers (109 in the bubble) | mean 18.50 ms, ref 72.6, **0.255** (B7b's whole suite 0.255) | **whole suite: mean 13.14 ms, ref 72.0, 0.182** (median 13.92, max 16.06); alone under load: 15.23 ms at 72.3 (0.211), 16.13 at 82.0 (0.197), 19.16 at 98.6 (0.194), 22.37 at 113.0 (0.198) | 0.22 (16 ms at 72) | **held**, now asserted |
| A round at 40 actors | mean 5.03 ms, ref 72.0, 0.070 | whole suite: 3.74 ms, ref 71.9, **0.052**; alone 0.055-0.064 | 0.11 (8 ms) | held |
| A hunt's start (build and adoption), median | 500 ms, ref 72.4, 6.92 × | whole suite: 504 ms, ref 71.8, **7.01 ×**; alone 6.95-7.12 × | 10 × (1.0 s) | held (unchanged) |
| The field of view (`WorldMap.update_view` at the crowd, loaded editor) | 528 µs (`Fov.compute_box` 401) | 381 µs (`compute_box` 250); `test_world_map`'s budget test 0.366 ms at a 1.085-ms reference (0.34) | §18.8: ≤ 0.3 ms | the test's ratio holds; in absolute terms the loaded editor is still over 0.3 ms (not measured natively) |

Where the worst case's time went (the probe, rounds 1-20, ref about 82 ms, so about 13 % above a quiet machine's
numbers): decisions 9.4 ms (calm roaming 4.4: of it the roam path searches about 2.0; chases 2.7; perception and
prelude 1.9), the ticks 2.4 (the lone TURN_STARTED handler 1.2), actions 2.4 (moves 1.2, two attacks 1.1), the seen
stamp 0.6, the view 0.5, the bubble 0.45, validation 0.6, the world phase 0.45. Before D1 the same rounds measured
decisions 12.2 (at a 91-ms reference), ticks 2.9, the stamp 1.0, the bubble 0.74, the view 0.74 (at 72-82 ms), and in
the rounds after them, once the crowd rings the hero, the hunters blocked by it took 3.3 ms alone. The windowed A* is
**about 11 µs an expansion** in the emulated editor (285 expansions in 15.6 searches a round, 3.2 ms with its setup and
sealed-goal floods before the padded rewrite).

Natively (the ARM64 export, the frame driver's busy fight below: the same crowd, the core's part of each round from the
submit to `round_resolved`): **before mean 9.72 ms (median 10.10, max 12.30), after 7.32 ms (median 7.41, max 9.03)**.

### 2.2 Frames, native (ARM64 export, window 1920 × 1166, vsync off)

The busiest scene is the worst-case crowd round the hero (84 live views, 109 in the bubble), the hero waiting round
after round (40 rounds), each round submitted two frames after the last replay ended, as a key press would.

| Scene | Before (HEAD) | After (D1) |
|---|---|---|
| Idle at the camp: mean / p99 / draw calls | 10.44 / 11.09 ms / 740 | **6.86 / 7.53 ms / 125** |
| Idle in the crowd | 11.02 / 11.72 ms / 446 | **7.57 / 8.27 ms / 122** |
| Busy fight, every frame: mean / p95 / **p99** / max | 11.72 / 12.41 / **22.00** / 25.49 ms (36 of 2,999 frames over 20 ms) | 8.39 / 9.02 / **15.12** / 50.65 ms (2 of 4,115 over 20 ms) |
| — between rounds: mean / p99 | 11.56 / 12.60 ms | 8.27 / 9.22 ms |
| — the frame of a round's submit (core + `ReplayPlayer.play`): mean / p99 | 22.44 / 25.24 ms | 16.67 / 18.82 ms |
| — the frame after a replay's end (the reconcile, the HUD's refresh): mean / p99 | 13.06 / 18.62 ms | 12.16 / 17.53 ms |
| Per round: core / `ReplayPlayer.play` / `request_action` in all / the HUD's refresh (an extra call) | 9.72 / 1.14 / 10.87 / 5.52 ms | 7.32 / 1.16 / 8.49 / 5.50 ms |

**GDD §18.8's frame budget holds natively: p99 15.1 ms ≤ 20 ms** (it missed at 22.0 before). The one 50.65-ms frame
was a lone frame between rounds, not a round's (no pattern in the other 4,114).

What a frame costs natively now (idle in the crowd, 7.57 ms, each part hidden in turn): the ground 3.2 ms, the HUD
2.4 ms, the blend 0.85, the obstacles 0.5, the fog 0.16, the entities 0.14, the overlays 0, the sea about 0 where the
land covers it (it was 3.1 ms).

### 2.3 Frames, in the emulated editor (the same driver, windowed 1920 × 1080)

| Scene | Before (HEAD) | After (D1) |
|---|---|---|
| Idle at the camp: mean / p99 / draw calls | 10.06 / 11.06 ms / 738 | 6.78 / 7.52 ms / 122 |
| Idle in the crowd | 10.69 / 11.82 ms / 447 | 7.57 / 8.32 ms / 122 |
| Busy fight, every frame: mean / p99 / max | 11.83 / 34.21 / 40.91 ms (82 of 2,977 frames over 20 ms) | 8.58 / 25.22 / 29.28 ms (76 of 4,059) |
| — between rounds: mean / p99 | 11.28 / 12.53 ms | 8.26 / 9.45 ms |
| — a round's submit frame: mean / p99 | 35.20 / 40.91 ms | 25.13 / 28.15 ms |
| — a replay's end frame: mean / p99 | 28.74 / 39.03 ms | 24.10 / 28.82 ms |
| Per round: core / `ReplayPlayer.play` / `request_action` / the HUD's refresh | 20.00 / 3.88 / 23.90 / 11.77 ms | 14.70 / 2.35 / 17.07 / 11.22 ms |

The editor cannot meet a 20-ms p99 while a round's core takes about 15 ms emulated (and the HUD's refresh 11 ms);
GDD §18.8 counts the emulation against us, and the export holds it. C2's earlier editor measure of a 16-undead fight
was p99 52.5 ms.

The frame driver is a mirror-only autoload-free node started by the boot under `BE_D1_FRAMES=1`
(`review_d1_perf/d1_frames_driver.gd.txt`, with its boot hook in the file's header); its logs are
`review_d1_perf/frames_native_before.txt` and `frames_native_after.txt`.

## 3. Decisions

1. **Behaviour-preserving only.** Every core change gives the same answers in the same order (the golden pins hold on
   HEAD plus D1's files, section 4); the GDD's numbers (windows, caps, the far-mover range, the bubble's radius) are
   untouched. No change of rules was needed for the budget.
2. **The worst case is asserted at the GDD's ratio** (0.22 of the reference, 16 ms at 72 ms). Measured 0.182 in the
   whole suite on a quiet machine and 0.194-0.211 alone under loads of 72 to 113 ms of reference: a margin of about
   5-17 %.
3. **The windowed A* keeps its public contract.** `find_path_in`'s mask is still window-sized (B7b's API and
   `test_hunt_paths`); the padding is internal. `mask_of` stays.
4. **The terrain atlas is built at the end of each `TerrainLayers.build`** from the build's own textures (122 on the
   dev hunt), not baked offline: the composed shore and blend tiles exist only at run time.
5. **The sea is drawn where no opaque ground covers it.** A ground texture with alpha (none today) keeps the sea under
   its cells, so the picture never changes. `TerrainLayers.sea()` now returns the top margin strip (nothing outside
   the class used it).
6. **Additive APIs only:** `Pathfinder.goal_ring_closed`, `Occupancy.blocker_mask`, `has_site_near`, `is_empty_at`,
   `Scheduler.takers`, `StatsComponent.value_of`, `ConditionsComponent.is_empty`, `EnemyBrain.kind_lurks`,
   `TerrainLayers.ATLAS_COLUMNS`. Private helpers changed or went: `Pathfinder._reconstruct_in` (now
   `_reconstruct_padded`), `_goal_sealed_in`'s parameters, `Leash._rehide` (inlined into `prelude`).

## 4. The golden pins

**D1 does not move them.** `tests/test_golden_hunt.gd` (the world hash, the bot hunt's md5, the visual log) passes on
HEAD with only D1's files over it (a `git archive HEAD` mirror, checked after every core change), and the A* counters
of the profile were identical before and after each change (15.6 searches, 285.3 expansions, 0.80 capped a round).
In the mirror with every agent's current files, `test_the_bot_hunt_is_pinned_and_reproducible` failed at one point
(20:00) while D3's `data/world/chest_standard.tres` and `chest_big.tres` were changed; that is D3's tuning, not D1.

## 5. Checks (mirror `mirror_d1_perf`, every agent's current files)

| Check | Result |
|---|---|
| `tools/check_scripts.gd` with `-d --ignore-error-breaks` | **CHECK OK 854 scripts, 20 scenes, 0 warnings** |
| Whole suite (`tests/test_runner.tscn`, `--timeout 7200`) | **TESTS: 2488 passed, 1 failed** (207 files, 519 s): `test_golden_hunt::test_the_bot_hunt_is_pinned_and_reproducible`, **not D1's**: D3's current `data/world/chest_standard.tres` and `chest_big.tres` move the pinned hunt (with HEAD's two chest files and every D1 file the test passes; with D3's two files over the same mirror it fails), the expected tuning move the gate re-pins. The timing tests in this run: the worst case 13.14 ms at a 72.0-ms reference (0.182), 40 actors 3.74 ms (0.052), the hunt start 504 ms (7.01 ×) |
| HEAD + D1's files only (`mirror_d1_pins`) | CHECK OK 845 scripts, 0 warnings in D1's files; `test_golden_hunt`, `test_hunt_paths`, `test_util_spatial`, `test_world_map`, `test_world_view_c2`, `test_world_view_scene`, `test_biomes`, `test_d1_perf`, `test_hunt_timing` pass |

During the work, other agents' in-progress files broke the mirror's parse for a while (`scripts/game/audio.gd` and
`scripts/game/audio/sound_cue.gd`, D2's): their HEAD versions were restored in the mirror only for those runs. The
final check and suite ran with every file as the agents left it.

## 6. Known issues

- **The margin of the worst case is thinner on a loaded machine** (0.182 quiet, up to 0.211 loaded, for 0.22). What
  is left is spread over every creature's turn (about 40-60 µs a creature in the emulated editor): the roam path
  searches (the A* at about
  11 µs an expansion), the attacks (a monster's attack is validated twice, in its decision and by the turn system,
  about 50 µs each, and costs about 280 µs to execute with its combat text), a `VisualEvent` about 8.5 µs to create
  (its typed arrays), and the per-turn checks. Natively the worst case's core takes 7.3 ms.
- **The native frame budget is GPU-bound** on this machine: each full-screen layer costs about 3 ms (the ground, and
  before D1 the sea), so a scene with more layered full-screen effects will need the same care.
- The exported build segfaults when the frame driver quits it (both HEAD and D1 builds, after "Texture ... leaked"
  lines): the driver quits from a coroutine with the hunt still open. The export's smoke check (`export.sh --smoke`)
  was not run in this step.
- The terrain build is about 40 ms slower in the editor (the atlas and the sea cells), behind the curtain.

## 7. Requests

- **D4 (the HUD):** the per-round refresh measured **5.5 ms natively** (5.35-6.30) and **11-13 ms in the emulated
  editor** (the extra call of the frame driver, in the crowd); it lands in the frame after each replay ends (natively
  that frame is 12.2 ms on average, p99 17.5). The HUD's canvas also costs **2.4 ms of GPU every frame** natively
  (idle in the crowd 7.57 ms, 5.21 with the HUD hidden) and draws 109 of the world scene's 122 draw calls once the
  terrain is batched. Refreshing only the rows that changed, and fewer stacked translucent panels, would help both.
- **D2 (the replay):** `ReplayPlayer.play` takes 1.16 ms natively (2.35 in the editor) in a round's submit frame;
  nothing needed, for the record.
- **The gate:** nothing to re-pin for D1; the timing test now asserts the worst case.
