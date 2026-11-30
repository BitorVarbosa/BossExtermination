# B4 world: status (2026-11-30)

Module B4 of the phase B wave (`CONTRACTS.md` §2.3): `WorldMap` filled in, the hero's field of view in its box, the
Standard `WorldConfig`, the three M3a biomes, the set pieces and chests, and the 10-step `WorldBuilder` with its
validator, retries and re-seed, handing out the `BuiltWorld` contract. Nothing is committed: the gate commits the wave.

## 1. What is done

| Part | Files | GDD |
|---|---|---|
| `WorldMap` | `scripts/core/world/world_map.gd`: the five terrain ids (B0), static sight blockers by cell (`sight_blockers`: landmarks flagged `blocks_sight`), site footprints (`site_cells`), `update_view` (the box FOV applied with `apply_view_box`), `bearing_of`, `distance_from_center` | §4.9, §10.5, §18.8 |
| Field of view | `scripts/core/util/fov.gd`: `view_box`, `compute_box` (inside the 13 × 13 box grown by one for the edge reveal; blockers read from the terrain and landmark bytes, never by scanning entities). DD's `compute` keeps its rules; its cache now treats only ROCK and TREE as walls (BUSH and WATER see through; DD's floors only hold ROCK and GROUND, so DD is unchanged) and reads the landmark bytes | §4.9, §18.8 |
| Builder | `scripts/core/world/`: `WorldBuilder` (step 0, the attempt loop, retries, re-seed), `WorldBuildRequest`, `WorldBuildState`, `WorldSitePlan`, `WorldGeometry`, `BlockerMasks`, and the steps `IslandShaper` (1), `RegionCutter` (2), `SitePlanner` (3), `ObstaclePlacer` (4, DD's `Dressing` rewritten for the island), `StructureStamper` (5), `CreaturePlacer` (6), `LootPlacer` (7), `BossPlacer` (8), `WorldValidator` (9) | §10.1-10.12, §18.3 |
| Output | `BuiltWorld` (+ `requested_seed`, `reseeds`, `failures`, `content_problems`, `valid`, `site_of_entity`, `slot_of_entity`), `PlacedSite`, `QuestSlot` filled as CONTRACTS §9 says | §10.11 |
| Factory | `EntityFactory.spawn` options `registry` (the attempt's registry) and `unscheduled` | §10.11 |
| DD helpers | `Spawner.access_cells` (public alias of `_access_cells`); `is_choke`, `spawn_on`, `roll_loot` kept; DD's BSP, `FloorBuilder`, `Spawner.populate`, `Dressing`, `RawMap` untouched for DD's run | §18.4 |
| Defs | `TerrainLook.textures`, `mark_textures`, `main_texture()`; `SetPieceCell.terrain`, `tile`, `role` (+ `ROLE_*`); `WorldConfig` additions (§3 below) | §10.4, §10.9 |
| Content | `data/world/world_standard.tres` (`world.standard`, §3/§4/§6/§10's numbers, the sea look, the 16 shore masks); `data/biomes/biome_{heartland_meadow, whispering_woods, necropolis}.tres` with their `tiles_*.tres`; `data/world/setpiece_hunters_camp.tres`, `setpiece_guarded_shrine.tres`; `chest_standard`, `chest_big`, `pile_loot` with their kinds | §10.4, §10.7, §10.9, §17.4 |
| Checks | `scripts/game/checks/checks_world.gd` (`ChecksWorld`): WorldConfig arrays per ring and per site kind, rising bounds and bands, the island inside its grid, the sea look and 16 shore masks; BE biomes' looks (one per terrain id, 128-px textures), mix, share, shapes, water, ring weights (an exclusive biome weighs none), nouns, allowed sites; BE set pieces' roles and terrain; content-wide: every ring of every WorldConfig has a shared biome that weighs it | §18.9 |
| Tests | new `test_world_builder` (13), `test_world_properties` (6: 50 seeds), `test_world_map` (8), `test_world_geometry` (5), `test_world_content` (5), `test_world_budget` (1); fixture `tests/fakes/world_fixture.gd` (`WorldFixture`); DD's `test_dressing` scoped to DD's biomes (two rules) | §18.9 |

**Results** (mirror, 2026-11-30, every module's current files): CHECK OK, no warning in B4's files; B4's 38 tests and
DD's tests B4 owns (`test_biomes`, `test_dressing`, `test_dungeon_floor`, `test_dungeon_gen`, `test_entities_factory`,
`test_terrain_prints`) plus `test_contracts_hooks` and the six `test_content*` pass. Over the 50 regular seeds: 48
islands pass on their first attempt, none re-seeds, 105 roaming creatures on average (GDD ≈ 112). Build time: median
829 ms on the dev machine (the emulated editor, with the wave's other runs loading it), 7.3-7.9 × the reference
workload (budget 10 ×, GDD §18.8's 1.0 s). Field of view: 0.52 ms a round (the reference 15 × 15 flood: 0.98 ms).
The shipped content (Morvath, B5's POIs and fixed quests, B3's tables) builds seed 12345 on its first attempt.
The full-suite result is in §7.

### The steps (one stream each; `#k` on retry k)

| # | Class | Stream | Draws, in order |
|---|---|---|---|
| 0 | `WorldBuilder.pick_boss` | `boss` | draw 1 (always; picks from `boss_pool` when `boss` is null) |
| 1 | `IslandShaper` | `terrain` | 10 coast-noise points; cove count; per cove its shore cell, depth, one pick per grown cell |
| 2 | `RegionCutter` | `regions` | 12 noise points per ring boundary; each ring's rotation (R1 out); the exclusive sector; each non-exclusive region's biome (id order, R0 too); each named region's prefix (no repeats) and noun |
| 3 | `SitePlanner` | `quests`, `sites` | giver names per look without repeats (one name: no draw); then one pick per site: lair, structures, clue sites, traders, quest givers, quest sites, fountains, big chests, shrines |
| 4 | `ObstaclePlacer` | `obstacles` | lair gaps (count, base bearing, widths); per region: per water body its size, seed, one pick per grown cell; the obstacle target's U; per shape its seed, then (seed passed) its terrain id, size and one pick per grown cell |
| 5 | `StructureStamper` | `structures` | per structure guardian without a fixed kind its kind; per guardian its cell; per big chest its guard's cell |
| 6 | `CreaturePlacer` | `spawn` | per region: per creature its cell, kind, level jitter, champion roll (chance > 0, Hostile, non-Minion, mover), group size, follower count (B3's champion maker draws its powers here too) |
| 7 | `LootPlacer` | `loot`, `props` | per chest its cell, level jitter, contents (B2's roller: rarity and base on `loot`, affixes on `props`); then shrine chests, big chests |
| 8 | `BossPlacer` | `boss` (continued; `boss#k` on retry k) | none for Morvath |
| 9 | `WorldValidator` | — | — |

## 2. Public API

### Building an island (B7)

```gdscript
var request := WorldBuildRequest.standard(DB.get_def, game, boss_or_null, mode, run_seed, session)
request.loot_roller = ...       # B2's chest contents (below)
request.champion_maker = ChampionMaker.new(game.champions).make   # B3
var built := WorldBuilder.build(request)       # null only without a WorldConfig (push_error)
```

- `WorldBuildRequest`: `run_seed`, `mode`, `config`, `boss` (null = Random from `boss_pool`), `boss_pool`, `biomes`
  (shared, draw order), `game`, `host` (the `RunSession` whose factory context the components keep: **pass the
  session**), `quest_rules`, `camp_piece`, `shrine_piece`, `chest_template`, `big_chest_template`, `campfire_poi`,
  `trader_poi`, `fountain_poi`, `giver_pois`, `shrine_guardian`, `big_chest_guard`, `loot_roller`, `champion_maker`,
  `disposition_of`, `max_reseeds` (50), `validation_hook` (tests); `giver_poi_for(npc)`; `static standard(resolver,
  game, boss, mode, seed, session)` resolving `world.standard`/`world.expert`, the biomes, set pieces, chests, POIs
  (`poi.campfire`, `poi.trader`, `poi.fountain`, `poi.giver_*`), `quest.rules` (or `GameConfig.quests`),
  `enemy.living_armor`, `enemy.ogre_brute`.
- Hook signatures:
  - `loot_roller: func(template: EntityTemplate, site_kind: int, item_level: int, loot_rng: SeededRng, props_rng:
    SeededRng) -> Array[ItemStack]`; `site_kind` is `CHEST`, `SHRINE` or `BIG_CHEST` (CHEST, GUARDED, BIG weights).
    Without it, DD's `Spawner.roll_loot` over the template's pool (the placeholder `item.gold`).
  - `champion_maker: func(e: Entity, ring: int, rng: SeededRng) -> Variant` (B3's `ChampionMaker.make` fits).
  - `disposition_of: func(template) -> int` (default: the behaviour's `disposition()`, else PASSIVE when it is not
    `hostile_on_sight()`, else HOSTILE).
- `WorldBuilder`: `static build(request) -> BuiltWorld`, `static pick_boss(request, boss_rng)`, `static
  run_steps(state) -> bool`; `SEED_MASK`.
- `BuiltWorld` (CONTRACTS §9) plus `requested_seed`, `reseeds`, `failures: Array[PackedStringArray]` (one per failed
  attempt), `content_problems` (what could not spawn for lack of content), `valid` (false only when every re-seed
  failed: broken content), `site_of_entity(id)` (main entity first, then members), `slot_of_entity(id)`.
- What the sites hold (`PlacedSite`):
  - `CAMP`: `entity_id` the campfire (with `poi_def`), `member_ids` the camp's trader, spring and quest giver.
  - The camp's `TRADER` (`index` 0), `FOUNTAIN` (`index` 0, "Hunter's Spring") and `QUEST_GIVER` (`index` = its
    slot, 0) follow the CAMP site; then `LAIR` (`entity_id` 0; the boss is `boss_id`), `STRUCTURE` (`member_ids`
    its 2 guardians), `CLUE_SITE` (`index` ring order), `TRADER` (`index` i: its `trade:<i>:<stage>` streams),
    `QUEST_GIVER` (`index` its slot), `QUEST_SITE` (the landmark; `def_id` the landmark's PoiDef, or the quest's id
    for a SLAY site, `entity_id` 0), `FOUNTAIN` (`display_name` "<prefix> Spring", a second in a region "<prefix>
    Well"), `BIG_CHEST` (`entity_id` the chest, `member_ids` its guard), `SHRINE` (`cell` and `entity_id` the chest,
    `member_ids` the Living Armor), then the loot step's `CHEST` sites.
  - Every POI prop carries its `PoiDef` (`Entity.poi_def`); a structure its `StructureDef`; the boss its `BossDef`.
  - Fixed creatures: home on their post; structure guardians roam 2, leash 8, `ward_id` and `group_id` the
    structure; the big-chest guard roam 2, leash 8; the Living Armor roam 0, leash 6; both `ward_id` and `group_id`
    their chest. Levels at the ring band's top. Roamers: home on their cell (B3's `Dispositions.setup` at spawn sets
    roam and leash), `group_id` the leader's id for a group. A chest's `Entity.level` is its item level.
- `QuestSlot`: `ring`, `quest` (M3a: `QuestRules.fixed_quests` in slot order), `giver_id`, `giver_name` (the raw
  name: "Kessa", "Maren"), `site_cell`, `site_id`.

### WorldMap, FOV and helpers

- `WorldMap`: `sight_blockers`, `site_cells`, `static_blocks_sight(c)`, `set_static_sight_blocker(c, on)`,
  `in_site_footprint(c)`, `bearing_of(c)`, `distance_from_center(c)`, `update_view(origin, radius = 6,
  reveal_walls = true) -> Array[Entity]` (first sightings, for `MapMarkers.note_seen`). `blocks_sight(c)` now also
  reads the landmark bytes. B0's `apply_view_box` and `view_box_around` unchanged.
- `Fov`: `view_box(map, origin, radius = 6, reveal_walls = true) -> Rect2i`, `compute_box(map, origin, radius = 6,
  reveal_walls = true) -> PackedByteArray` (the box's row-major mask).
- `WorldGeometry` (static): `bearing`, `distance`, `distance_sq`, `angle_between`, `cell_at_bearing`, `draw_noise`,
  `sample_noise`, `disc`, `ring`, `square`, `chebyshev_band`, `chebyshev_field`, `border_field`; `FAR`.
- `BlockerMasks`: `new(state)`, `occupied`, `fixed`, `interactable`, `add_fixed`, `passable`, `is_choke`,
  `is_last_access`, `can_block`.
- `WorldValidator`: `validate(state)`, `reach_field(map, start)`, `passable(map, c)`, `world_hash(map, registry,
  sites, slots)`.
- `ObstaclePlacer`: `can_block_terrain(state, c, owner)`, `terrain_choke(state, c)`, `can_block(state, c, owner)`,
  `is_interactable(e)`, `count_open(state)`. `SitePlanner`: `biome_allows(biome, kind)`, `shrine_footprint(piece)`.
  `CreaturePlacer`: `budget_of(state, region)`, `round_half_even(x)`. `LootPlacer.allot(state, ring, total)`.
  `StructureStamper.fit_level(template, level)`. `BossPlacer.stream_of(state)`.
- `WorldConfig` additions: `heartland_name`, `region_prefixes` (20), `creature_spacing` 3, `water_border_margin` 3,
  `water_site_margin` 4, `structure_inside_border` 4, `structure_outside_border` (8, 20), `clue_bearing_window` 60,
  `clue_outer_border` (4, 14), `lair_distance_slack` 1, `guardian_roam` 2, `guardian_leash` 8,
  `shrine_guardian_leash` 6, `big_chest_guard_distance` (2, 3), `camp_fountain_name`, `fountain_suffixes`,
  `sea_look`, `shore_masks`; `band_of(ring)`, `ring_count()`, `ring_span(ring)`, `static per_ring(values, ring)`.

### What WorldSession must create and call (B7)

1. Build: the request above with `host` = the session; keep `built.run_seed` as the run's seed (`SeedService`), it
   differs from the requested one after a re-seed (GDD §10.12: the Pause header and the Run Summary show it).
2. Adopt: `run.current_floor = built.map`, `run.registry = built.registry`; schedule every entity with a brain in
   registry order (`turns.scheduler.add(e)`: the builder spawned them unscheduled); follow their feedback signals as
   `RunSession._on_entity_spawned` does (the builder's own factory emitted `entity_spawned` with no listener); the
   builder records no SPAWN event (silent), so the opening batch emits what the view needs.
3. Hand the sites to the modules: B5 `PoiWorld`/`QuestBook` from `built.sites` and `built.quest_slots`, B6
   `BossSpawn.from_world` and `Structures.from_world`; B3's `Dispositions.install(run)`.
4. Spawn the hero at `built.hero_start`; `built.map.update_view(hero.cell)` at the start and at step 8 of every
   round, feeding its first sightings to `MapMarkers.note_seen`.
5. `built.map.regions[i].discovered` is the region-discovery state (R0 starts discovered); `label_anchor` per region;
   `built.map.in_site_footprint(c)` for the director's seed cells.

## 3. Decisions where the GDD was silent

1. **Spawning during the build:** each attempt spawns into its own registry through a factory on the request's host
   (the session), silent and unscheduled; a failed attempt's entities are disposed. The session adopts the registry.
2. **Footprint discs** are dx² + dy² ≤ r²; the lair's wall ring is 5 < d ≤ 7. "Within 10 of the campfire" forbids
   d ≤ 10 (sites and chests); the creature clearance is Chebyshev > 6.
3. **Coast margin:** no sea cell within Chebyshev 2 of a site's center (sea distance ≥ 3; the grid's edge is sea).
4. **Coves** start on a random shore cell and grow one cell a step toward the center (a random 4-neighbour closer to
   it), each through the placement test; a refused step ends the cove.
5. **Region border distance** is the Chebyshev distance to a cell of another region or the grid's edge (1 on the
   border). The regions "beside" the exclusive one are the outer ring's sectors ± 1: they take the outside
   structures, the outermost clue site and SLAY sites.
6. **The exclusive biome always takes its own `biome_index`** (even if a shared biome were the same resource), so the
   exclusive region and the patches are told apart by index.
7. **Quest sites:** ring = giver's ring + offset, clamped to R1..outer. A bearing window that leaves no cell widens by
   15°, at most 3 times (45° → 90°): one ring beyond an R2 giver at θ_b ± 45° is almost all the exclusive sector.
8. **Fountain spread:** each fountain prefers the ring's regions without one, then any region under the cap.
9. **Chests per region:** 1 each, the rest by largest remainder of open cells (ties to the lower id).
10. **Water** seeds stay 4 (Euclidean) from every site center and 3 from the region's border; water and obstacle
    shapes grow only inside their region. SCATTER places copses of `clump_size` (Meadow 1-3); ROWS run east from
    their seed, with the rows above and below kept clear within one column. A shape's terrain id, size and growth
    are drawn only after its seed passes the test.
11. **Lair gaps** are spaced evenly from a random bearing; a gap of w cells is measured at the wall's mid radius 6.5.
12. **Validation** accepts the same-kind spacing down to its last relaxation (spacing − 6) but keeps the Boss row's
    16 between structures strict. Missing content (a null PoiDef or template) is a content problem: the site stays
    empty and nothing retries. After `max_reseeds` (50) failed re-seeds the build returns its last attempt with
    `valid` false and a warning.
13. **World hash:** MD5 over the terrain, region and biome bytes, every entity (registry order: id, template, cell,
    level, group, ward), site, quest slot and region line, folded to 31 bits.
14. **Structure guardians:** `StructureDef.guardians`; with none, 2 drawn from the exclusive biome's table without
    Timid, Skittish or lurking kinds. Structures spawn at the band top, Strong, home on their cell; B6 sets their ×4
    HP.
15. **Chest templates** keep DD's CHEST rule (a loot pool and a roll) with a placeholder pool (`item.gold`); their
    real contents come from B2's roller by site kind. A chest's item level is stored in `Entity.level`.
16. **Looks:** BE terrain art is one PNG per variant, so `TerrainLook.textures` lists them (atlas fields kept);
    shore colours are 60 % of the biome's ground map colour; the sea look and the shore masks live on `WorldConfig`.
    Biome ambience, music, footsteps and weather ids are left empty (the audio content is not B4's).
17. **Followers** stand in their leader's region only (so no Hostile follower strays into R0). The champion roll also
    requires a mover (B3's `may_be_champion`).
18. **Label anchors:** a region's land cell nearest its land centroid. R0 starts discovered.
19. **BE biomes are hand-written** `.tres` (DD's `biomes.tsv` and `tables_biomes.gd` still generate DD's dungeon
    biomes only); they carry a `BiomeTiles` file only because DD's frozen `DB._check_biome` requires one.

## 4. Known issues

- First-attempt rate 48/50 on the fixture (96 %); GDD §10.12's soak (1,000 seeds per boss and mode, ≥ 98 %) has not
  been run. The two retries seen were natural failures (spacing, quest-site room), never a re-seed.
- Not built (M3b or other bosses): Expert (no `world_expert.tres`; the inward R3 structure of §10.8; R4 rules),
  mimics, Pyraxis's hoard chests (step 8 draws nothing), the weighted quest draw (§13.4, B5's), SLAY sites are placed
  but nothing spawns there (B5 on Accept).
- `CreaturePlacer` applies GDD §10.10 itself with the same draws, in the same order, as B3's `CreatureSpawns`
  helpers (pick, depth level, champion roll, group size, follower count); it does not call them, so the build never
  breaks on B3's in-progress API. B7 may switch to them at the gate.
- The budget ratio (10 × the reference) is calibrated on this machine under the wave's load; the timing test prints
  both numbers.
- Region-size floors are met comfortably (R0 ≈ 180-230 open cells, other regions ≥ 210).

## 5. DD leftovers for B7

`FloorBuilder`, `BspGenerator`, `RawMap`, `Spawner.populate` and its floor helpers, `Dressing`, `GeneratorConfig`,
`DungeonRunConfig`, `BiomeEntry`, `TerrainDef`, `data/dungeon/`, `data/config/dungeon_basicruins.tres`, DD's
`apply_view`, `rooms`, `spawn`, `exit`, `stairs`, `hoard_cell`, `encounter`, `boss` on `WorldMap`, and DD's tests
`test_dungeon_floor`, `test_dungeon_gen`, `test_dressing`, `test_biomes`, `test_terrain_prints` go with DD's run.

## 6. Requests

1. **B7 (WorldSession):** §2's "What WorldSession must create and call"; fill `GameConfig.worlds` with
   `world.standard` (index STANDARD) and `hunt_bosses` with Morvath; wire `loot_roller` and `champion_maker`.
2. **B2:** a chest roller for `WorldBuildRequest.loot_roller` (`ItemRolls.roll_gear` at the site kind's weights:
   CHEST, BIG, GUARDED; the supply roll and gold of GDD §9.12), or a `DropTable` per chest template (tell B4 its id
   and B4 sets `drop_table` on `chest.standard` / `chest.big` and drops the placeholder pool).
3. **Gate (frozen `DB`):** `DB._check_biome` requires `tiles` and `spawn_table` on every BiomeDef; BE biomes need no
   `BiomeTiles` (their looks are `TerrainLook`s). Relaxing it for BE biomes lets B4 delete `data/biomes/tiles_*.tres`.
4. **B6:** nothing new: Morvath's `exclusive_biome` is `biome.necropolis`, structures and guardians are taken from
   `BossDef.structure` and `StructureDef.guardians`.

## 7. Full suite

One run in `mirror_world` with every module's current files (2026-11-30, after B4's last change):
`CHECK OK 819 scripts, 20 scenes, 0 warnings` (`-d --ignore-error-breaks`); **TESTS: 2506 passed, 1 failed** (202
files, 1,067 s). In that run: the world build's median 649 ms (ratio 7.07 to the reference 91.8 ms), the field of
view 0.54 ms a round, 48/50 first attempts and no re-seed.

- The one failure is not B4's: `test_tooltips_world::test_every_enemy_behaviour_has_its_sentence` (B7's tooltip
  test of DD) finds no behaviour sentence for B3's and B6's new kinds (`enemy.coin_goblin`, `enemy.giant_rat`,
  `enemy.living_armor`, `enemy.morvath`, `enemy.ogre_brute`, `enemy.owlbear`, `enemy.rat_king`,
  `enemy.shadow_wraith_be`...): their island behaviours need sentences in the tooltips (B3 / B7 at the gate).
- During the wave B4's mirror once had to drop B2's then-unparseable `scripts/core/items/drops/drops.gd` (no committed
  version); B2 fixed it and the final run used every module's files unchanged.
