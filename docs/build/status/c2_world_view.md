# C2 world view: status (2026-11-30)

Step C2 of phase C (`M3A_PLAN.md`; GDD §15.1, §16, §17, §18.3, §18.4, §18.7, §18.8): DD's 32-px dungeon view became
BE's world view. The island is drawn on 128-px cells at camera zoom 0.5 (a cell is 64 canvas px, one texel per
physical pixel at 1080p), the terrain in TileMapLayers, the fog as one shader quad over R8 masks, the entity views
made lazily near the camera from a pool, with plates, shadows, idle bobs, facing and DH's hover springs, and the replay
rescaled to the 128-px world with unseen beats at 0 s. The HUD and the windows are still DD's (C3, C4); they work on
the new view (section 4).

## 1. What is done

| Part | Files | GDD |
|---|---|---|
| The scale | `scripts/view/grid.gd` (`Grid`: `CELL` 128, `ZOOM` 0.5, `OVERLAY_CELL` 64, the foot line, cell and overlay mappings) | §15.1, §17.1, §18.1 |
| World view | `scripts/view/world_view.gd`, `scenes/world/world_view.tscn` (`WorldView`, was `DungeonView` / `dungeon_view.tscn`): the World layer (terrain, remains, entities, casts' glow, fog, tint, camera) and the World-overlays layer (cell overlays, bars, texts, overlay particles) moved by the camera's position but not its zoom | §15.1, §18.7 |
| Lazy views | `WorldView.update_lazy`: views within Chebyshev 14 of the camera's centre cell, freed beyond 18, at most 80 live (the nearest first), from a pool (`EntityView.recycle`); `view_adopted` / `view_released` keep the replay's bookkeeping; a pass at every reconciliation and whenever the camera's cell changes (between reconciliations it makes no view within 8 of the hero, so a summon never shows before its SPAWN) | §18.8 |
| Terrain | `scripts/view/terrain_layers.gd` (`TerrainLayers`): the sea (one repeated tile, 48 cells beyond the grid, `sea.gdshader`'s brightness wave), Ground (2 variants by hash, `flip_h` by hash, also under the sea cells beside the land), Blend (region borders), Water (one layer per water look on a dual grid half a cell off: corner-Wang index NW*1 + NE*2 + SW*4 + SE*8 over the 16 shared masks), Obstacles (TREE, ROCK, BUSH looks; the camp's tent and crates from `tile_overrides`); quadrant culling (16 × 16 cells). `scripts/view/terrain_composer.gd` (`TerrainComposer`): the shore tiles (water through the mask, a 4-px bank in the land biome's shore colour, the sea's 2 px of foam) and the blend tiles (the neighbour's ground through a Bayer 4 × 4 dither, 50 % at the border to 0 a cell in), by native Image blits, cached | §17.4, §18.8 |
| Fog | `scripts/view/fog_layer.gd` (`FogLayer`, was `FogView`), `fog_layer.gdshader`: one multiply quad over the grid and 48 cells beyond; the WorldMap's explored and visible bytes are two R8 textures, uploaded as they are (two pairs, swapped at each cross-fade); 0.12-s cross-fade; divided by the World tint | §4.9, §18.8 |
| Entity views | `scripts/view/entity_view.gd`, `scenes/world/entity_view.tscn`: no paperdoll, tall look, sneak, party, cheer or champion halo; `%Model`'s origin is the sprite's foot (texel 64, 112); `%Under` draws the shadow and the plate (`scripts/view/entity_look.gd`, `EntityLook`); idle BREATHE / FLOAT / BOSS (the shadow stays); facing flips (`template.flips`); hover springs S1-S4 and the hit squash on `scripts/view/world_spring.gd` (`WorldSpring`, DH's k / c at 1/60 s); sharp-bilinear sampling while rotated or scaled (`flash_white.gdshader`'s `sharp` path); DD's recoil, lift and knock springs drawn ×4; coin piles S / M / L | §16.2-16.5, §17.3, §17.8 |
| Remains, glow | `scripts/view/remains_layer.gd` (`RemainsLayer`: blood, bones, shards, embers; 20 turns, 40 at most, dithered away), `scripts/view/cast_glow.gd` (`CastGlow`: fire, lightning and holy casts' short additive glow) | §16.4, §17.7 |
| Camera | `scripts/view/camera_rig.gd`: zoom 0.5, the hero at the free rect's centre on whole world pixels, never clamped; eases after a jump of more than 1.5 cells, snaps after one of more than 12; the shake in canvas px (Gentle 4, Full 8); the intro zoom (S12: 2× the view springing to 1× on k 150 / c 10, Calm a 0.6-s ease, Off none, the first key or click snaps it; not in automated runs); `framed` for the overlays | §4.11, §16.2, §16.4 |
| Overlays | `cell_overlays.gd` (64-px cells, DD's cursors drawn ×2), `entity_bars.gd` (60 × 6 canvas px at (2, 54) of the cell, knock 2 / 4), `fx_layer.gd`, `projectile_fx.gd` (BE's 64-px missiles at 0.5, DD's at 2), the overlay particles on a PixelBurst scaled ×2 and the world's (loot aura, ki) ×4 (particles thrown in DD's units: world px ÷ 4) | §15.1, §16.1, §16.4 |
| Replay | `visual_timings.gd` (world px ×4: lunge 44 / 32 + 32, bump 24, cast recoil 8, recoil 8 / 12 / 4, spawn drop 8, tick shake 8 / 12, missiles 2,304 px/s, boss entrance drop 72; overlay px ×2: rises 32 / 64 / 48, stacking 24 / 40, shake 4 / 8; the chained step 0.14 s; the boss hit's 4-frame hold and 0.65 trauma; DD's bout, stairs and door fields gone), `beat_compiler.gd` (unseen beats, no floor change), `replay_beat.gd` (`unseen`), `replay_player.gd` (unseen beats applied without drawing, sound or log line; lazy views adopted and forgotten; the hunt boss's finale hold and hits; remains on vanishing deaths; DD's floor change stripped), `replay_stage.gd` / `replay_world_stage.gd` (overlay and particle coordinates, `has_views`, remains) | §16.4, §16.5, §18.3, §18.4 |
| Tint | `WorldView.apply_biome_tint`: the biome under the hero (eased 1 s) × the corruption tint (+5 % toward the boss's colour a stage above 1, eased 1.5 s), the fog compensating | §15.1, §16.8 |
| Scene | `scripts/game/world_scene.gd`: the island's views come from the lazy pass (B7b's spawn-every-entity loop is gone); the intro zoom at a hunt's start | §18.7 |
| Renames | `DungeonView` → `WorldView` everywhere (the HUD's and the play nodes' references, tests, tools); `scripts/view/terrain_view.gd` and `fog_view.gd` deleted | §18.4 |
| Tests | new `tests/test_world_view_c2.gd` (22: scale, overlays, camera, intro zoom, lazy views, pool cap and reuse, recycle, fog upload and tint, unseen beats in the compiler and the replay, terrain layer choice, shore masks, blends, plates, shadows, idle, facing and hover springs, remains, glow); DD's view tests ported (section 3) | §18.9 |

## 2. The view API for the HUD and the windows

What the UI reads (unchanged names unless noted; `ctx.world` is the `WorldView`):

| Call | What |
|---|---|
| `cell_canvas_rect(cell)` | a cell's rect in canvas px (64 × 64): tooltips, target card, edge arrows, hint chips |
| `mouse_cell()`, `world_to_cell(p)`, `cell_to_world(c)`, `WorldView.cell_center(c)` | world px (128-px cells) |
| **`cell_to_overlay(c)`, `world_to_overlay(p)`** (new) | overlay px (world × 0.5): anything a UI node draws on the World-overlays layer (the click ripple) |
| `overlays()`, `bars()`, `fx()`, `screen_fx()`, `camera()`, `fog()` (now a `FogLayer`), `terrain()` (now a `TerrainLayers`) | as DD's |
| **`overlay_layer()`** (new) | the World-overlays CanvasLayer (its transform follows the camera) |
| `view_of(id)`, `hero_view()`, `views()`, `displayed_occupant(cell)` | a far entity may have no view (lazy): treat null as "not on screen" |
| **`live_view_count()`, `pool_size()`, `camera_cell()`, `update_lazy(force, settled)`, `refresh_lazy()`, `set_lazy(on)`** (new) | the lazy views (tests, tools) |
| **`world_tint()`, `corruption_tint()`, `apply_biome_tint(at_once)`, `hunt_color()`** (new) | the World tint (C3's stage moments can read it) |
| **`remains()`, `glow()`, `add_remains(id, body, element)`, `flash_light(...)`** | decals and the casts' glow |
| `set_fly_targets`, `fly_target`, `set_held`, `fade_to_void`, `fade_from_void`, `void_amount`, `reconcile`, `rebuild` | as DD's |
| `camera().play_intro()`, `end_intro()`, `is_intro_running()`, `view_size()`; `CameraRig.framed` | the intro zoom; the camera's moves |
| Removed | `light()`, `light_sources()`, `torch_cells()`, `add_blood()`, `blood()`, `blood_bursts()`, `droplet_landed()` (WorldLight and BloodView wait, GDD §17.7); `EntityView.set_tall_look`, `head_texture`, `sink_away`, `cheer_hop`, `uses_doll`; `ReplayStage.sink` |

`ReplayPlayer.forget_view(id)` is new; `floor_entered` stays declared (WorldScene and the HUD connect it) and is never
emitted.

## 3. Decisions where the GDD was silent

1. **Overlay space** (GDD §15.1 "follow the camera's position but not its zoom"): the overlay layer is moved by
   `CameraRig.framed` (its origin is the camera's canvas origin, its scale 1); the overlay drawers place things at
   world × 0.5. During the intro zoom the layer takes the zoom's share of 0.5 as its scale so marks stay on their cells.
2. **Particles in DD's units**: BurstDefs stay DD's; the PixelBurst nodes are scaled (×4 in the world, ×2 on the
   overlays) and thrown at world ÷ 4, which gives GDD §16.4's sizes, speeds and gravity (4-8 world px, ×4 speeds)
   without touching 51 BurstDefs; BossKi reads a 128-px drawing at 32 to find its outline.
3. **Shore tiles on a dual grid**: a mask tile's corners are the four cells it overlaps, so the shore runs on cell
   borders (wobbled up to 7 px) and water fills its cells; one water layer per look (sea, fresh water, bog), so two
   waters meeting keep their own edges with a bank between. The open sea (mask 15) is not tiled: the sea under the
   island shows. The water texture is rolled half a tile so every water tile matches the world's phase.
4. **Blend**: the partner is the neighbour biome met most often among the 8 neighbours; sides and corners (a corner
   only where both adjacent sides are the cell's own biome) set the key of a 4-px Bayer dither, 50 % at the border.
5. **Fog**: multiply blending (one quad) makes the void black, not #0C0B10; hard cell edges as DD's.
6. **Lazy views**: the camera's centre cell (the hero's before its view exists); views are made only in hunts
   (`WorldSession`); DD's arena runs keep views from SPAWN events, which keeps the engine tests' expectations.
   Between reconciliations no view is made within 8 of the hero (see section 1).
7. **Unseen beats**: a beat is unseen when every event in it has `seen` false and none is an ANNOUNCE; an unseen walker
   never joins the move wave, so a round of waiting while the island moves out of sight takes 0 s. Its outcome
   (moves, spawns, deaths, HP, conditions, auras, openings) is applied at once; its LOG lines are not emitted
   (`event_played`), so the HUD never logs them. An entity without a view is unseen unless its cell is in view.
8. **Plates**: Strong's inner ring sits 6 px inside the outer one, edge to edge; boss structures dashed in the boss's
   colour, the boss's own rim solid; DD's floor bosses take the boss rim. The hero always stands on its bone-white
   Standard rim and an M shadow, whatever its template says (the heroes' templates name neither).
9. **Remains**: by the death's body family (bone → bones, armor → shards, else blood) unless the template names its
   `remains` (embers need it: section 5); only vanishing deaths in view leave one (the hero's corpse does not).
10. **Coin piles**: BE's S / M / L drawings at 1-24 / 25-99 / 100+ (GDD §17.5) replace DD's 13 gold drawings; the
    content-coverage floor was lowered on purpose (`test_content_coverage`, 84.4 %).
11. **The chained step**: GDD §16.5's 0.14 s a cell is the move wave's chained base 0.35 s under the ×2.5 fast-forward.
12. **Ported tests**: DD's camera tests now check the unclamped framing at zoom 0.5; the enemy bar, the floating texts'
    rises and stacking, the recoil, the shake, the lunge and the missiles take the ×4 / ×2 values; the paperdoll's map
    tests, the stairs' biome drawings, the descend batch, the tall view and the world-coupled WorldLight and BloodView
    tests went (their features wait or left); the 200-round hunt replay test checks the lazy rule.

## 4. Known issues

- **WorldLight and BloodView wait** (GDD §17.7): their scripts stay, unused by the world; their own unit tests stay.
  The Light setting and the Blood setting's lasting decals do nothing on the island (Blood still turns a vanishing
  death's chunks to dust at Off).
- **DD's paperdoll stays** for the Character window's doll (`scripts/ui/windows/bag_tab.gd` uses `DollView`, which
  uses `PaperDoll` and `MirroredTexture`): they can go when C4 rewrites the window.
- **Mipmaps**: the 128-px sprites are imported without mipmaps (GDD §18.1 asks for them for the 2:1 minification at
  UI factor ×1); at ×2 and ×4 nothing changes.
- **Not drawn yet**: quest givers' glyphs over their heads (§17.3), the telegraph cells, the ki and the WARDED ripple's
  boss-specific parts, ground marks (a polish pass), obstacle springs (tier 2), plate settings (§17 open question 2).
- **BossStorm and BossBackdrop** are DD's floor-boss effects; they stay instanced and idle on the island.
- **The screenshot tool** (`tools/screenshot*`) still stages DD's states; its light states now report that WorldLight
  waits. Phase E rebuilds it on the island.
- **Frame time misses §18.8's p99** in the emulated editor (section 6): idle frames hold 60 fps (p99 18.8 ms), but a
  busy fight's round spikes 3-4 frames to 33-50 ms. The view's own share is small (a reconciliation 1.3 ms, the lazy
  pass 0.07 ms, the fog upload 0.3 ms); the round's simulation (`submit`, about 15 ms) and the HUD's refresh (about
  7 ms) take most of it, and turning particles and numbers off changes nothing. To re-measure on a native machine with
  the export template before any optimisation.
- **Art**: the Necropolis ground tile repeats visibly (a quilted look at 128 px); an art pass, not code.
- **The enemy HP bar covers the plate** while it shows (GDD §16's world HP bar sits at (2, 54) of the cell, where the plate is).

## 5. Requests for other phases

- **C1** (owns `scripts/ui/framework/**`): set `TooltipPresenter.WORLD_CELL` to 64 (GDD §15.1; a world tooltip's
  anchor is still a 32-px square round the view's origin); the `DungeonView` mentions in `ui_spring.gd`'s comments are
  now `WorldView`. GDD §16.3's UiSpring channels (scale, rotation, value, MAX_LIVE 128, the re-kick cooldown) can adopt
  `WorldSpring` (the view's DH channels).
- **C3**: the stage moments can drive the tint through `WorldView.corruption_tint()` (the view eases it at each
  reconciliation); the floor banner's `floor_entered` is never emitted; the click ripple's radii are DD's (a 32-px
  cell) on the 64-px overlay cell.
- **C4**: drop `DollView`, `PaperDoll` and `MirroredTexture` with the Character window's rewrite.
- **Content (B1 owners)**: `EntityTemplate.remains` is empty in every template (the view falls back on the body
  family); the Fire Imp's embers and the Porcelain Marionette's shards want it set.
- **Assets**: mipmaps on `assets/sprites/**` (`mipmaps/generate=true`) with the world's filter set to nearest-mipmap.

## 6. Checks (2026-11-30, in a robocopy mirror)

- `tools/check_scripts.gd` with `-d --ignore-error-breaks`: **CHECK OK 798 scripts, 20 scenes, 0 warnings** (C1's
  unfinished `ui/theme/ui_palette.gd` and `tools/theme/cursor_painter.gd` set back to their committed state in the
  mirror only).
- The full suite: **TESTS: 2362 passed, 0 failed** (195 files, 407 s).
- Windowed captures at 1920 × 1080 (canvas 960 × 540, the real world scene running the dev hunt; kept outside the
  repository): the hero at the Hunter's Camp; the Whispering Woods' edge (dithered blend, the fog's void behind the
  trunks); the Necropolis with undead on their red plates beside the coast; a hit's number over a living Skeleton
  Spearman with its bar; the fog's edge (seen, remembered and void cells); a busy fight (16 undead).
- Frame time (the Steam editor, x86_64 emulated on Windows on ARM, windowed 1920 × 1080, vsync off, a 60-Hz compositor
  rounding frames to 16.7 / 33 / 50 ms):

| Scene | Frames | Mean | Median | p95 | p99 | Max |
|---|---|---|---|---|---|---|
| The island, idle | 181 | 16.6 ms | 16.7 ms | 17.1 ms | 18.8 ms | 19.7 ms |
| 16 undead round the hero (42 live views, about 476 draw calls), 8 rounds | 465 | 17.2 ms | 16.5 ms | 43.1 ms | 52.5 ms | 57.1 ms |
| The same, particles and numbers off, 9 rounds | 464 | 17.3 ms | 16.5 ms | 42.6 ms | 51.7 ms | 59.7 ms |

  Per round, measured alone: the simulation's `submit` 14.8 ms (median), the HUD's `refresh` 6.9 ms, `update_fov`
  0.5 ms, the world's `reconcile` 1.3 ms, the lazy pass 0.07 ms, the fog's upload 0.28 ms. §18.8's 60 fps holds on
  average and idle; its p99 of 20 ms does not hold during fights (section 4).
