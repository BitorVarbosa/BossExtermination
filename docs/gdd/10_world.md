## §10 The World

Every hunt is played on one seeded round island, 96 × 96 (Standard) or 128 × 128 (Expert), with the Hunter's Camp at its center and difficulty rising ring by ring toward the coast. Rings are cut into named regions, each with a biome; one outer region is the chosen boss's exclusive biome and holds its lair. A `WorldBuilder` builds the island in eight seeded steps that only ever add, and every walkable cell, POI and the lair stay reachable by construction (DD `is_choke`).

### 10.1 Island shape and size

| | Standard | Expert |
|---|---|---|
| Grid | 96 × 96 | 128 × 128 |
| Center cell (the campfire) | (48, 48) | (64, 64) |
| Coast radius | 46 ± 1.5 | 62 ± 1.5 |
| Land cells | ≈ 6,650 | ≈ 12,080 |
| Open GROUND cells after obstacles | ≈ 5,450 (82 %) | ≈ 9,900 |
| Rings / regions | R0-R3 / 12 | R0-R4 / 17 |
| Walk from the campfire to the coast (8-way steps) | 33-46 | 44-62 |
| Creatures at start (roaming + fixed + boss) | ≈ 130 | ≈ 290 |

- **Land** = cells whose Euclidean distance `d` from the center is ≤ `R(θ)` = coast radius + coast noise. The coast noise is smooth 1-D value noise over the bearing θ (10 control points on `terrain`, amplitude 1.5, so the coast always stays inside the grid). Everything else is sea: WATER with the sea look. Cells beyond the grid draw as open sea.
- **Bearing θ**: 0° = north (up), clockwise. Sectors, the clue trail and the lair use it.
- **Coves**: 0-2 per map (Expert 0-3). A sea inlet grown 3-5 cells inland from the coast, placed cell by cell through the placement test (§10.6), so it can never cut a coastal path.
- **Cleanup**: after the coast pass, a 4-connected flood fill from the center turns any land speck that is not connected into sea.
- The sheet's "≈ 6,650 walkable cells" is the land area. About 18 % of it becomes obstacles and water (§10.6), and creature density counts only the open cells that remain (§10.10). That is how the map lands at ≈ 110-120 roaming creatures.

### 10.2 Rings

| Ring | Distance `d` (boundary noise) | Levels Standard | Levels Expert | Land cells | Sectors (Std / Exp) | Density per 100 open cells (Std / Exp) | Roaming champions (Std / Exp) | Role |
|---|---|---|---|---|---|---|---|---|
| **R0 Heartland** | < 10 (± 2) | 1-2 | 1-2 | 314 | 1 / 1 | 0.8 / 0.92 | — | Hunter's Camp; Passive, Timid and Skittish creatures only |
| **R1** | 10-22 (± 3) | 1-5 | 1-5 | 1,206 | 3 / 3 | 2.0 / 2.3 | — / — | first hunting grounds |
| **R2** | 22-34 (± 3) | 5-9 | 5-10 | 2,111 | 4 / 4 | 2.2 / 2.53 | 4 % / 6 % | shrines and big chests begin |
| **R3** | 34-46 (± 3; Standard ends at the coast) | 9-13 | 10-15 | 3,016 | 4 / 4 | 2.5 / 2.88 | 8 % / 10 % | Standard: holds the exclusive region |
| **R4** (Expert) | 46-62 (the coast) | — | 15-19 | 5,429 | — / 5 | — / 3.1 | — / 15 % | Expert: holds the exclusive region |

- Each ring boundary `k` has its own smooth noise `n_k(θ)` (12 control points on `regions`). A cell's ring is the number of boundaries `b_k + n_k(θ)` that lie at or below its `d`. R0's boundary wobbles by only ± 2, so the camp clearing (radius 5) never touches R1.
- Expert multiplies every ring density by 1.15, R4's base 2.7 included (2.7 × 1.15 ≈ 3.1), so density keeps rising toward the coast.
- The boss is level 15 (Expert 20). See §12.

### 10.3 Regions

- **Sectors.** R0 is one region, "The Heartland". R1 is cut into 3 sectors of 120°, R2 and R3 into 4 of 90°, and Expert R4 into 5 of 72°. Each ring is rotated by its own random angle φ (`regions`), so borders never line up between rings. Before the sector test, a cell's bearing is offset by `6° × sin(d / 5 + ring)`, so sector borders bend instead of running as straight spokes.
- **Exclusive region.** One sector of the outermost ring (Standard R3, Expert R4) is drawn uniformly on `regions`. It takes the boss's exclusive biome and a fixed name. Its middle bearing θ_b is the **boss bearing** that §10.8 uses.
- **Biomes of the other regions.** Each region draws its biome by the ring weights below. A fix-up follows: every shared biome allowed in a ring must appear at least once in it. If one is missing, the lowest-index region whose biome occurs more than once in that ring switches to it.

| Ring | Heartland Meadow | Whispering Woods | Stonebarrow Highlands |
|---|---|---|---|
| R0 | always | — | — |
| R1 | 2 | 1 | — |
| R2 | — | 1 | 1 |
| R3 (non-exclusive) | — | 1 | 1.5 |
| R4 (Expert, non-exclusive) | — | 1 | 1.5 |

- **Names.** A region's name is a prefix plus a noun. The prefix is drawn without repeats from Elmbrook, Ashford, Thornfield, Greywater, Hollowmere, Mossbank, Redfern, Stonewatch, Brackenridge, Wolfden, Kestrel, Blackthorn, Coldwell, Duskmoor, Fernhollow, Rookhill, Silverbrook, Yarrow, Harrowgate and Lowmarsh. The noun depends on the biome:
  - Meadow: Meadow / Fields / Downs / Vale;
  - Woods: Woods / Wood / Forest / Thicket;
  - Highlands: Highlands / Fells / Crags / Heights.

  Fixed names: R0 is "The Heartland", and the exclusive regions are "The Necropolis", "The Frozen Wastes", "The Ember Peaks" and "The Gleaming Rift". Fountains borrow the prefix (§13.7).
- **Discovery.** A region is discovered the first time the hero ends a step on one of its cells. That shows a banner, "Discovered: Greywater Woods", with the subline "Whispering Woods · Ring 2 · Levels 5-9" (DD floor-banner timings: in 0.20 s, hold 1.20 s, out 0.40 s). It also writes a log line and grants XP worth K, the XP unit, at the ring band's low level (§6.6). Like every XP gain it takes the hunt XP rate in `Experience.grant` (×1.1; Expert ×0.9625, rounded as §6 defines), so Greywater Woods pays round(8 × 1.1) = 9 XP. R0 is discovered at the start without XP.
  - **Lair Intel floor (§12.4).** Entering the exclusive region shows a banner in the boss color, "The Necropolis — Morvath's domain", and sets Lair Intel to at least 1. The first step onto a structure's biome patch (§10.8) and the first sight of a boss structure also set Intel to at least 1, with the usual Intel toast and no banner. A patch keeps its host region, so stepping onto it discovers that region, not the exclusive one.
  - Region names appear on the world map once discovered; the exclusive region's appears at Intel 1 (§14).
- **Data.** Each cell stores a `region_index` (u8) and a `biome_index` (u8); each `Region` stores {id, ring, sector, biome, name, land_cells, open_cells, mid_bearing, discovered}. DD already stores a biome per cell and draws each spawn from the table under the cell (`Spawner.table_at`). BE adds the region layer.

### 10.4 Biomes

A run uses 3 shared biomes plus the chosen boss's exclusive one. A biome overrides tiles, obstacles, the spawn table, POI rules, ambience and tint. The creature column only lists which kinds live there; §11 owns ranks, weights, level ranges and groups. "(Strong)" marks a Strong-rank kind; unmarked kinds are Standard or Minion (the Owlbear is Standard).

| Biome | Rings | Looks: GROUND · TREE · ROCK · BUSH · WATER | Creatures (H Hostile · P Passive · T Timid · S Skittish) | Obstacles: layout · share · mix TREE/ROCK/BUSH · water | POI rules | Ambience · music · tint |
|---|---|---|---|---|---|---|
| **Heartland Meadow** | R0-R1 | grass and wildflowers · lone oaks · mossy stones · hedges · pond | R0: Wild Boar P, Stag S, Pixie Flask S, Coin Goblin T. R1 adds Giant Rat H, Rat King H, Skull Spider H | SCATTER + copses of 1-3 · 6 % · 45/15/40 · 1 pond of 6-14 cells | all; the camp in R0 only | birdsong, wind in grass · "Heartland" theme · (1.00, 1.00, 0.96) |
| **Whispering Woods** | R1-R3 (Exp R4) | moss and leaf litter · beech and pine groves · mossy boulders · ferns · forest pool | Owlbear P, Wild Boar P, Stag S, Pixie Flask S, Coin Goblin T, Skull Spider H, Rat King H. R2+ adds Shadow Wraith H, Ogre Brute H (Strong) | CLUMPS (groves of 4-12) · 22 % · 75/5/20 · 1 pond of 6-14 cells | all | rustling leaves, owls · "Woods" theme · (0.88, 0.96, 0.86) |
| **Stonebarrow Highlands** | R2-R3 (Exp R4) | heather and scree · wind-bent pines · boulder fields · heather tufts · tarn | Troglodyte Miner P, Miner Brute P (Strong), Ogre Brute H (Strong), Red Wizard H, Rat King H, Coin Goblin T. R3+ adds Porcelain Marionette H | CLUMPS (boulder fields of 3-8) · 15 % · 15/70/15 · 1 tarn of 8-20 cells | all | high wind, falling scree · "Highlands" theme · (0.94, 0.92, 0.88) |
| **Necropolis** (Morvath) | exclusive | ash and cracked flagstones · dead trees · mausoleum walls · **headstone rows** · black bog | Skeleton Spearman H, Zombie H, Shadow Wraith H, Porcelain Marionette H; Undead Rising waves (§12) | ROWS (runs of 3-6, rows ≥ 2 apart) · 12 % · 15/25/60 · 1 bog of 6-14 cells | no traders, quest givers, fountains, big chests, shrines or quest sites | low drone, distant bells · Morvath motif · (0.74, 0.82, 0.92) |
| **Frozen Wastes** (Glacius) | exclusive | snow and blue ice · frosted pines · snow-capped rocks · **ice blocks** · icy pools | Frost Owlbear P (Strong), Skull Spider H, Ogre Brute H (Strong), Porcelain Marionette H, Stag S | SCATTER of 1-2 · 6 % · 25/15/60 · 2 icy pools of 6-12 cells | as Necropolis | howling wind, cracking ice · Glacius motif · (0.84, 0.94, 1.00) |
| **Ember Peaks** (Pyraxis) | exclusive | black ash and cinders · charred trunks · basalt crags · ash heaps · **lava** | Fire Imp H, Red Wizard H, Ogre Brute H (Strong), Miner Brute P (Strong), Troglodyte Miner P | CLUMPS of 3-6 · 12 % · 10/75/15 · 2 lava pools of 4-10 cells | as Necropolis; the Dragon's Hoard sits in the lair | rumble, lava bubbling · Pyraxis motif · (1.00, 0.86, 0.76) |
| **The Gleaming Rift** (The Gleaming One) | exclusive | glassy violet ground · — · violet crystals · crystal shards · **glowing fissures** | Porcelain Marionette H, Red Wizard H, Rat King H, Zombie H, Troglodyte Miner P, Miner Brute P; 3-4 pre-placed Illuminated | SCATTER + CLUMPS of 1-4 · 10 % · 0/60/40 · 2 fissures (lines of 4-10 cells) | as Necropolis | crystal hum, chimes · Gleaming One motif · (0.92, 0.84, 1.00) |

- **Tint.** The world `CanvasModulate` tweens over 1 s toward the tint of the biome under the hero (DD tints a whole floor by one default biome). The corruption shift (§3) multiplies on top of it.
- **Music.** Entering a region of another biome crossfades its music bed over 2 s; stage layers stack on top (§3, §17).
- **Region borders** get a 2-cell dithered ground blend (view only; `biome_index` stays exact per cell).
- **BiomeDef additions** (to DD's `BiomeDef`): `ring_weights`, `obstacle_layout` (SCATTER / CLUMPS / ROWS), `obstacle_share`, `obstacle_mix`, `clump_size`, `water_bodies` + `water_size`, `looks` (one look per terrain id), `allowed_pois`, `exclusive_boss`, `name_nouns`, `ambience`, `music`; DD's `ambient_tint` and `spawn_table` are kept.

### 10.5 Terrain types

| Id | Walkable | Blocks sight | Placed by | Notes |
|---|---|---|---|---|
| GROUND | yes | no | default | 2 variants per biome (the main one on 50 % of cells) + marks on 5 % of cells, both picked by cell hash (DD `TerrainView`) |
| TREE | no | **yes** | obstacles | cover |
| ROCK | no | **yes** | obstacles, shrine pillars, the lair wall, camp tents | cover |
| BUSH | no | no | obstacles, camp crates | a funnel: sight and shots pass over it. Headstones, ice blocks, ash heaps and crystal shards are BUSH looks |
| WATER | no | no | water bodies, coves, the sea | no swimming. Lava and fissures are WATER looks: they cannot be entered, so they deal no damage |

- One byte per cell; `biome_index` picks the look. Terrain is static and **permanent in v1** (nothing burns or breaks). Entities only stand on GROUND.
- Diagonal steps need both orthogonal side cells to be walkable terrain (DD G13, no corner cutting).
- Only things that act, change or can be destroyed are entities: POI props, chests, structures and creatures. None of them blocks sight (§4.9), except a landmark flagged `blocks_sight`, such as the Old Watchstone (§13.4).

### 10.6 Obstacles and the connectivity guarantee

**Placement test `can_block(c)`.** Every never-moving blocker passes it one cell at a time: terrain obstacles, water, coves, the lair wall, single-cell POI props, chests and structures. All four conditions must hold:

1. `c` is land GROUND, holds no entity and is not reserved by another site (§10.7). A site's own template cells, such as the lair wall, are allowed.
2. No interactable (POI prop, chest) is among its 8 neighbors. This is DD `Dressing.placeable`, minus the room test.
3. It is not the last access cell of any interactable (DD `Spawner._access_cells` / `_drop_spoiled_cells`).
4. `is_choke(c)` is false. The check walks the 8 neighbors round the ring in `Dir8.ALL8` order. A neighbor is passable when it is walkable terrain with no never-moving blocker on it. More than one run of passable cells means a choke (DD `Spawner.is_choke`).

**Why it guarantees connectivity** (DD's proof). The passable neighbors of a non-choke cell form one run, and consecutive ring cells are orthogonal neighbors. They stay connected around the new blocker, and the corner rule cannot break that. So after every placement, in any order, every open cell still reaches every other one. The check is local and O(1), with no flood fill per placement. Shapes simply skip refused cells: a ring that would close keeps a gap, and a pond that would seal a pocket stays open.

**Layouts.** Each region is processed in id order on `obstacles`:

1. **Water bodies first.** The seed cell is ≥ 3 cells from the region border and ≥ 4 from any site. The body grows by adding a random 4-neighbor frontier cell that passes the test, up to the biome's size.
2. **Obstacles** up to `round(land cells × share × (0.85 + 0.3 × U))`:
   - **SCATTER** places single cells.
   - **CLUMPS** places a seed, then grows it orthogonally to the biome's clump size. This is DD's clumps (1-3 extra cells) widened into groves and boulder fields.
   - **ROWS** places runs of 3-6 cells along a row, with rows at least 2 apart. This is DD's colonnade adapted to open ground.

   Attempts stop at 4 × the target count.
3. The terrain id and look are drawn from the biome mix once per shape: a single cell, a clump or a row.

**Template stamps.** The Hunter's Camp and the guarded shrines are multi-cell templates. They follow DD's structure rule instead of the per-cell test: the whole footprint plus a 1-cell margin must be open GROUND, then the template is stamped at once. The open margin keeps everything around it connected. (A shrine's chest between its two pillars would fail `is_choke` on its own, yet the template is safe.)

**The lair wall** is a ring, so it goes through the per-cell test and can never close. All fixed shapes are stamped before the region pass.

Result on a Standard map: ≈ 18 % of the land is obstacle or water (Meadow ≈ 8 %, Woods ≈ 24 %, Highlands ≈ 17 %, exclusive 8-14 %).

### 10.7 POIs: counts, footprints and spacing

| POI | Total Std / Exp | R0 | R1 | R2 | R3 | R4 (Exp) | Never in |
|---|---|---|---|---|---|---|---|
| Hunter's Camp | 1 / 1 | 1 | | | | | |
| Traders | 4 / 6 | 1 (camp) | 1 | 1 | 1 | 2 | exclusive biome |
| Quest givers | 6 / 9 | 1 (Elder) | 2 | 2 | 1 (Exp 2) | 2 | exclusive biome |
| Fountains | 8 / 12 | 1 (camp) | 2 | 2 | 3 | 4 | exclusive biome |
| Chests | 24 / 40 | — | 6 | 8 | 10 (Exp 11) | 15 | — |
| Chests with Pyraxis (× 1.5) | 36 / 60 | — | 9 | 12 | 15 (Exp 17) | 22 | — |
| Big chests | 2 / 4 | — | — | 1 | 1 | 2 | exclusive biome |
| Guarded shrines | 6 / 9 | — | — | 3 (Exp 2) | 3 | 4 | exclusive biome |
| Mimics | 3 / 5 | — | — | 1 | 2 | 2 | — |
| Clue sites | 3 / 4 | — | 1 | 1 | 1 | 1 | exclusive biome |
| Boss structures | 3 / 4 (Pyraxis: none) | — | — | — | §10.8 | §10.8 | — |
| Boss lair | 1 / 1 | — | — | — | Std | Exp | — |
| Quest sites (SCOUT landmark, SLAY site) | 0-4 | per selected quests (§13.4) | | | | | exclusive biome |

- Chests go to the ring's regions in proportion to their open cells, at least 1 per region; the exclusive region gets its share. "Exclusive biome" includes the patches around outer structures (§10.8).
- Footprints are reserved. Nothing else is placed in them: no obstacle, no other site, no spawn.

| Site | Footprint |
|---|---|
| Hunter's Camp | disc of radius 5 around the campfire (§10.9) |
| Lair | clearing of radius 5 + wall ring at radius 6-7 (§10.8) |
| Boss structure | disc of radius 2 (the structure + its 2 guardians) |
| Trader, quest giver, fountain, clue site, SCOUT landmark | the prop + its 8 neighbors |
| SLAY_CHAMPION site | disc of radius 3 |
| Guarded shrine | the 3 × 2 template (chest at (0,0), ROCK pillars at (±1,0), guardian at (0,−1)) + a 1-cell margin |
| Big chest | the chest + its 8 neighbors |
| Chest, mimic | its cell. DD chest rules: never a corridor cell (`DungeonFloor.is_corridor`) and never a choke |

| Spacing rule (Euclidean, between site centers) | Value |
|---|---|
| Any two sites that are not chests or mimics | ≥ 6 |
| Same kind | traders 24 · big chests 20 · fountains 16 · clue sites 16 · structures 16 · quest givers 14 · shrines 12 · chests and mimics 6 |
| Structure or lair to any site that is not a chest | ≥ 10 |
| Chest or mimic to other sites | ≥ 4; to a structure ≥ 6; to the lair ≥ 8 (Pyraxis's hoard chests excepted) |
| Coast | site centers ≥ 3 cells inside the coast |
| Per-region caps | ≤ 1 trader, ≤ 2 quest givers, ≤ 2 fountains, ≤ 1 big chest, ≤ 2 shrines, ≤ 1 clue site |
| Fountain spread | R1's 2 go in different regions. From R2 out, one per region where possible: Standard R3 = one in each of its 3 non-exclusive regions |
| Camp | nothing but camp props within 10 of the campfire |

**Picking a cell.** Each site is placed in the order of §10.11 on `sites`. The candidates are the land GROUND cells of the allowed regions whose footprint fits on land and keeps every spacing rule. One `next_int` over the candidates, listed row-major, picks the cell. If no candidate is left, the same-kind spacing is relaxed by 2 (at most 3 times). If none is left after that, the attempt fails (§10.12).

### 10.8 The boss's corner: region, lair, structures, clue sites

1. **Exclusive region.** One sector of the outermost ring (§10.3), with boss bearing θ_b.
2. **Lair.**
   - **Position.** The lair center is a cell at bearing θ_b ± 20° whose `d` rounds to 38 (Expert 55); if none qualifies, to 37-39 (Expert 54-56). A cell qualifies when its whole footprint, the radius-5 clearing and the wall ring at radius 6-7, is land and lies inside the exclusive sector's bearings (the §10.3 sector test with the outer ring's rotation and bend), whatever ring each cell is in. The clearing therefore stays ≥ 2 cells from the coast. One `next_int` over the qualifying cells, row-major, picks the center (§10.7).
   - **Fallback.** If no cell qualifies, the lair takes the land cell nearest to the point at bearing θ_b and distance 38 (Expert 55) whose clearing is all land. Wall cells that would fall in the sea are skipped; the sea closes the ring there.
   - **Region.** After placement, every footprint cell takes the exclusive region's `region_index` and `biome_index`, as a structure patch does, except that the region changes too. The lair therefore never straddles a ring or sector border, and the boss's leash and the Intel 1 outline cover all of it (§12, §14). The regions' cell counts are recounted.
   - **Layout.** The radius-5 clearing holds no obstacles. A wall ring at radius 6-7 uses the biome's ROCK look and has 2-3 gaps, each 3-4 cells wide. It is placed through the test, so it can never close, and it hides the boss until the hero reaches a gap. The boss stands on the center cell; dormancy and `ABSENT_UNTIL` are in §12.
   - **Pyraxis.** Its 3 hoard chests sit inside the clearing, at Chebyshev 2-4 from the center (§12).
3. **Boss structures** (Morvath's Cursed Graveyards, Glacius's Frost Obelisks, the Gleaming One's Anchor Eyes). They spread out from the lair, so the hunt crosses the outer ring.
   - **Standard (3):**
     - one inside the exclusive region, ≥ 10 from the lair and ≥ 4 from its border;
     - one in each R3 region on either side of it, 8-20 cells from the exclusive region's border.
   - **Expert (4):**
     - one inside, as above;
     - one in each R4 region on either side, 8-20 cells from the border;
     - one in the R3 region that contains bearing θ_b, 4-14 cells from the R3/R4 boundary.
   - **Biome patch.** A structure outside the exclusive region turns every land cell within radius 5 into the exclusive biome (`biome_index` only; the region keeps its name). Looks, obstacles and the structure's 2 guardians follow the patch, so the boss's land visibly leaks out into the world.
   - **Footprint.** A disc of radius 2. The structure is an immobile entity placed through the test. Its stats and gate are in §12.
4. **Clue sites (a breadcrumb trail).** One clue site goes in each ring, R1, R2 and R3 (Expert adds R4), each within ± 60° of θ_b. The outermost one sits in a region next to the exclusive region, 4-14 cells from its border. No clue site goes inside the exclusive biome. Following the clue sites walks the hero toward the boss. Names, rewards and rules are in §13.8.

### 10.9 Hunter's Camp layout

Offsets from the campfire, which sits on the map's center cell:

```
        -4 -3 -2 -1  0 +1 +2 +3 +4
   -4    .  .  .  .  .  .  .  .  .
   -3    .  ^  .  .  .  .  .  ^  .      *  campfire (Recall anchor)      @  hero start
   -2    .  .  $  .  .  .  F  .  .      $  camp trader                   F  Hunter's Spring (fountain)
   -1    .  .  .  .  .  .  .  .  .      E  Elder Maren (quest giver)
    0    .  .  .  .  *  .  .  .  .      ^  tent (ROCK, camp look)        b  crates (BUSH, camp look)
   +1    .  .  .  .  @  .  .  .  .
   +2    .  .  E  .  .  .  .  .  .
   +3    .  .  .  .  .  .  b  b  .
   +4    .  .  .  .  .  .  .  .  .
```

- The disc of radius 5 is kept free of terrain obstacles and creature spawns. No creature spawns within 6 of the campfire (§10.10).
- Every prop keeps at least 3 open neighbors, so each one can be used from several sides. The trader, the Hunter's Spring and the Elder stand 4 cells apart, so no cell reaches two of them. Only the three cells between one of them and the campfire, (−1, −1), (+1, −1) and (−1, +1), reach two props; there [E] outlines both and asks for a direction (§4.4).
- The camp always lies in R0 (R0's boundary is ≥ 8 from the center). Interactions and the campfire's rules are in §13.9.

### 10.10 Creature placement

**Budget.** Each region gets `round_half_even(density(ring) × open cells / 100)` creatures, where open cells are GROUND cells not reserved by a site. R0 gets at least 2.

| Roaming creatures at start | R0 | R1 | R2 | R3 | R4 | Total |
|---|---|---|---|---|---|---|
| Standard | 2 | ≈ 20 | ≈ 34 | ≈ 56 | — | **≈ 112** |
| Expert | 2-3 | ≈ 23 | ≈ 39 | ≈ 67 | ≈ 129 | **≈ 260** |

**Placing one creature.** Regions are filled in id order on `spawn`:

1. **Cell.** Pick a random open cell of the region (one `next_int` over a row-major list; the cell is removed once taken). It must be ≥ 3 (Chebyshev) from every roaming creature placed so far. In R0 it must also be ≥ 6 from the campfire.
2. **Kind.** Draw a weighted kind from the spawn table of the biome under the cell (§11), keeping only kinds whose level range meets the cell's band (DD `FloorBands.overlap`) and whose lowest level is not above the cell's **depth level**, step 3's level without the jitter [USER, 2026-12-01 balance pass]. A kind is never raised above the depth it stands at: before, L3 Rat Kings with their summons stood 8-12 cells from the camp and L6 Ogre Brutes on R2's inner edge; now the Rat King and the Owlbear (from L3) appear from depth level 3 (d ≥ 14.5 in R1) and the Ogre Brute and the Shadow Wraith (from L6) from depth level 6 (d ≥ 23.5 in R2). R0 keeps only Passive, Timid and Skittish entries.
3. **Level (depth-biased).** Compute `t = (d − ring inner) / (ring outer − ring inner)`. The level is `round(lerp(band low, band high, t))` plus a jitter of −1, 0 or +1 (one draw), clamped to the band and to the kind's range. Deeper cells hold stronger creatures, so the danger reads from the map.
4. **Champion roll.** Hostile, roaming, non-Minion kinds roll the ring's champion chance (§10.2) after the level is set. A champion is a layer on its kind's rank (§6.10), not a rank of its own. Powers and rewards are in §11.
5. **Groups.** For a §11 group entry, the leader takes the cell and the followers take free cells within Chebyshev 2 (`ALL8` ring order). The whole group counts toward the budget.
6. **Start state.** Home = the spawn cell. Everything starts unaware. Roaming and leash are in §11; the activity bubble is in §4.

**Fixed creatures** (outside the budget):

| Who | Where | Level | Std / Exp |
|---|---|---|---|
| Shrine guardian: Living Armor, a Passive sentry. Opening its shrine's chest provokes it (§11) | the shrine's guardian cell | ring band top | 6 / 9 |
| Structure guardians: 2 per structure, from the exclusive biome's table (Frost Owlbears for Glacius) | free cells within Chebyshev 2 of the structure | ring band top | 6 / 8 (Pyraxis 0) |
| Big-chest guard: 1 Hostile Strong kind from the region's table (in v1 always an Ogre Brute) | Chebyshev 2-3 from the big chest | ring band top | 2 / 4 |
| Mimics (§11) | chest cells, in the `loot` step | depth-biased, as above | 3 / 5 |
| SLAY_CHAMPION champions | spawned at their site when the quest is accepted (§13) | ring band top | 0-2 |
| The boss | the lair center (`boss` step) | 15 / 20 (§12) | 1 |

### 10.11 Generation pipeline

| # | Step | Streams | Work | Output |
|---|---|---|---|---|
| 0 | setup | `boss` (draw 1) | Draw 1 resolves a Random pick (§3). It is drawn even when the boss was chosen, so the rest of `boss` never depends on how the boss was picked. Load the BossDef and the mode's `WorldConfig` (sizes, rings, densities, counts, spacing) | config |
| 1 | terrain | `terrain` | coast noise, land mask, coves (through the test), speck cleanup | `terrain[]` |
| 2 | regions | `regions` | ring-boundary noise, sector rotations, exclusive sector, biomes (weights + fix-up), names | `region_index[]`, `biome_index[]`, `regions[]` |
| 3 | sites | `quests`, then `sites` | (a) quest selection on `quests` (§13.4); (b) on `sites`, in this order: camp → lair → structures (+ biome patches) → clue sites → traders → quest givers → quest sites → fountains → big chests → shrines. Footprints are reserved | `sites[]`, `reserved[]` |
| 4 | obstacles | `obstacles` | camp tents and crates, shrine pillars, lair wall; then each region's water and obstacle layout | `terrain[]` |
| 5 | structures | `structures` | spawns the site entities: campfire, traders (name, then stock, on `trade:<i>:0`, §13.6), quest givers, fountains, clue sites, landmarks, boss structures + guardians, shrine guardians, big-chest guards | entities |
| 6 | spawn | `spawn` | roaming creatures per region budget (§10.10) | entities |
| 7 | loot | `loot`, `props` | chest cells per ring × the boss chest multiplier, shrine chests, big chests, mimics. Contents are rolled at spawn (rarity and base on `loot`, affixes on `props`; DD `Spawner.spawn_on`) | entities |
| 8 | boss | `boss` (continued) | the boss at its lair (not spawned under `ABSENT_UNTIL`), dormant; Pyraxis's hoard chests (contents on `boss`); Expert boss extras (§12) | entities |
| 9 | validate | — | §10.12 | pass / retry / re-seed |
| run | director | `director` | WorldDirector at run time (§12) | — |

- **Determinism.** Each stream's seed is FNV-1a over (run seed, stream name) (DD `SeedService`). Every step reads only its own streams, in a fixed order: regions by id, candidate lists row-major, one `next_int` per pick. Adding a step never reshuffles another. The same (seed, boss, mode) always builds the same island, and a test pins the world hash.
- Steps only add. Nothing placed by an earlier step is moved or deleted later, which is DD `FloorBuilder`'s discipline. The lair and the structure patches only relabel cells (`region_index`, `biome_index`) in step 3, before anything is placed on them.

### 10.12 Validation

| Check | Rule |
|---|---|
| Connectivity | An 8-way flood fill (corner rule) from the hero start, over GROUND cells without never-moving blockers, reaches every such cell |
| Access | Every interactable (trader, quest giver, fountain, clue site, campfire, landmark, every chest) has ≥ 1 reachable neighbor it can be used from (no corner squeeze). Every structure has ≥ 1 reachable neighbor, so it can be hit in melee |
| Lair | The clearing is reachable. The walk from the campfire to the lair center is ≥ 26 steps (Expert ≥ 37) and ≤ 1.6 × its Chebyshev distance (no huge detours) |
| Counts | Every row of §10.7 is met exactly; 6 (9) quest givers with exactly 2 clue quests; 3 (4) structures |
| Exclusions | No trader, quest giver, fountain, shrine, big chest or quest site in the exclusive biome (patches included). No Hostile creature in R0. No site but the camp's within 10 of the campfire, and no creature within 6 |
| Spacing | every rule of §10.7 |
| Region size | open cells (§10.10), counted after step 4: R0 ≥ 150 · other R1-R3 regions ≥ 200 · the Standard exclusive region ≥ 380 · Expert R4 regions, the exclusive one included, ≥ 400 |
| Boss | structures ≥ 16 apart and ≥ 10 from the lair; Pyraxis's hoard chests inside the clearing |
| Determinism (test) | two builds of the same (seed, boss, mode) give the same world hash |

- **Retry.** Any failed check rebuilds the island from step 1, with the stream names of steps 1-8 suffixed `#2` … `#5` (`terrain#k`, `regions#k`, `sites#k` …). Region sizes and the lair depend on the land and regions of steps 1-2, so a retry must redraw those too. Step 0 is not repeated, so the boss stays.
- **Re-seed.** If attempt 5 fails, the whole build restarts at step 0 with run seed + 1 (mod 2³²; a Random boss is drawn again), and so on until a build passes. The seed that built the island becomes the run's seed: the Pause header and the Run Summary show it (§3, §15), and typing it rebuilds the same island. The build stays deterministic.
- **Test target.** Over 1,000 seeds per boss and mode, ≥ 98 % of builds pass on the first attempt and none needs a re-seed. A Monte Carlo of §10.1-10.8 puts region-size failures under 1 % of Standard and under 0.5 % of Expert first attempts. The target is checked by a property test in the style of DD `tests/test_dressing.gd` and `test_encounters_core.gd`. The time budget is in §18.

### 10.13 Sample Standard map (ASCII)

This sample shows Morvath on seed 7. One character covers 1.5 × 3 cells; north is up. It was laid out with the rules above. Obstacles are not drawn; the biome letter shows each region's ground.

```
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~hhhhhhhh~~~~~~~~~~~~~~~~~~~~~~~~~~~
~~~~~~~~~~~~~~~~~~~~~~~~hhhhhhhhhh$hhh:hhhh~~~~~~~~~~~~~~~~~~~~~
~~~~~~~~~~~~~~~~~~~~hhhhhhhhhhhhhhhhhh:hhhhhhhh~~~~~~~~~~~~~~~~~
~~~~~~~~~~~~~~~hhhhhhhhhhhhhhh:::::::::hhhhhhchhhh~~~~~~~~~~~~~~
~~~~~~~~~~~hhhhhhhhhhhhhhhhc::hhhhhhhhc::Fhhhhhhhhhh~~~~~~~~~~~~
~~~~~~~~~hhhhShhh!hhhhh::::hhhhhhhhhhhhhh:::hhhhhhhhh~~~~~~~~~~~
~~~~~~~hhhhhchhhh::::::hhhhchhhhhhhhhhhhhhh:::Chhhhhhhh~~~~~~~~~
~~~~~~hhhhhhhh:::hhhhhhhhhhh:::::::hhhhhhhhhh::hhhhhhhhh~~~~~~~~
~~~~~hhhhhhh::ww:::hShhhh:::...F..:::hhhhhhhh::::hhhhhhhhh~~~~~~
~~~~hhhhhhh:wwwwww:::::::...........:::hhhhh:www::hhhhhhhhhh~~~~
~~~hhhhhhh:wSwwwwwwwww:c............:.:::hh:wwwww:::hhhhhhhhh~~~
~~h:F::hh:wwwwwwwwwww:.....c...:::::...!:::::Fwwwww:::hhhhhhhh~~
~~:www::::wwwwwwwww::........::...::........:::wwwwww:nnnnnhhhh~
~wwwwwwcw:wwwwwww::..c..$..::......::.........::wwmwwnnnXnnnhch~
~wwwwwwww::wCwww:........::.........::.........:wwwwwwnnnnnnhhh~
~~wwwwwwww:wwww:...:::..c............:.........:wwwwwwww:hhhhch~
~~wwFwwwww:www:::::ww::::.......@....::........:?wwwwww:hhhhhhh~
~~wwwwwwww:wwww::wwwwcww::::..........:.....c.:wwwwwww:chhhh?h~~
~~~wwwwwww:wwwww::::wwwwwww:::::::::::......::wwwwww:::::hhhhh~~
~~~wwwwSww:wwwwwwww!::wwwwwwwwwwwwww::.F.:::wwwwwww:nnnn:::::~~~
~~~~wwwwww:wwwwwwwww::::wwwwwwwwcwwww::.:wwwwww!ww:nnnnnnnnnn~~~
~~~~wwwwww::wwwwwww:hhh::::wwwwwwwwwww:::::::wwww:nnnnXnnnnn~~~~
~~~~wwwwwww:Fwwww::hhhhhhh::::?wwwwww::chhhh:::w:nnnnnnnnnn~~~~~
~~~~~wwwwcww::c::hhhhhShhhhhh::::::::hhhhh$hhh::cnnnnnnnnn~~~~~~
~~~~~~wwwwwwww:::::hhhhhhchhhhhhhhhhhhhhhhhhh::nnnnnnnmnn~~~~~~~
~~~~~~~wwwwwwwwwww::::::::::::h!hhhchhhhhhhh:nnnnnnnnnn~~~~~~~~~
~~~~~~~~wwwwwSwwwwnnnnnnww::n:::::::hhhhh:::nnLnnnnnnn~~~~~~~~~~
~~~~~~~~~~~wwwwwwwnnnXnnn:nnnnnnnnn::::::nnnnnnnnnnn~~~~~~~~~~~~
~~~~~~~~~~~~~~wwwwwnnnnn:nnncnnnmnnnnnnnnnnnnnnnnn~~~~~~~~~~~~~~
~~~~~~~~~~~~~~~~~~wwwwww:nnnnnnnnnnnnnnnncnnnnnn~~~~~~~~~~~~~~~~
~~~~~~~~~~~~~~~~~~~~~~~w:nnnnnnnnnnnnnnnnnnnn~~~~~~~~~~~~~~~~~~~
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
```

**Legend.**
- Terrain: `~` sea · `.` Heartland Meadow · `w` Whispering Woods · `h` Stonebarrow Highlands · `n` Necropolis (the exclusive region, plus the radius-5 patches around the two outer graveyards) · `:` region border.
- POIs: `@` Hunter's Camp · `$` trader · `!` quest giver · `F` fountain · `c` chest · `C` big chest · `S` guarded shrine · `m` mimic (looks like a chest in play) · `?` clue site · `X` Cursed Graveyard · `L` lair.

**The sample's 12 regions** (land cells):

| Ring | Regions |
|---|---|
| R0 | The Heartland (319) |
| R1 | Elmbrook Meadow, NE-SE (375) · Fernhollow Wood, S-W (414) · Ashford Fields, W-N (419) |
| R2 | Greywater Woods, E (512) · Stonewatch Fells, S (539) · Blackthorn Forest, W (543) · Rookhill Highlands, N (522) |
| R3 | Coldwell Crags, NE-E (740) · **The Necropolis**, SE-S (759) · Duskmoor Thicket, SW-W (762) · Harrowgate Heights, NW-N (748) |

The boss bearing is θ_b = 145°.
- The lair sits at d 38 on the bearing.
- One graveyard stands inside the Necropolis. The other two lie in Coldwell Crags (14 cells past the border) and Duskmoor Thicket (10 cells past).
- The clue trail runs from Fernhollow Wood (R1) through Greywater Woods (R2) to Coldwell Crags (R3, 4 cells from the Necropolis).

Budget example: Greywater Woods has 512 land cells. After 24 % obstacles and 18 reserved cells, 371 open cells remain, and at 2.2 per 100 that makes 8 creatures.

### Built from

- **DD, map building.**
  - `scripts/core/dungeon/floor_builder.gd`: ordered steps, one stream each; `goal_cell`, `_ring`.
  - `scripts/core/dungeon/spawner.gd`: `is_choke`, `_access_cells`, `_drop_spoiled_cells`, `table_at`, `spawn_on`.
  - `scripts/core/dungeon/dressing.gd`: SCATTER / CLUMPS / COLONNADE, clutter tiers 0.02-0.22, `placeable`.
  - `scripts/core/dungeon/dungeon_floor.gd`: per-cell `biome_index`, `is_free`, `corner_ok`, `is_corridor`.
- **DD, data and levels.** `scripts/core/defs/biome_def.gd`, `spawn_table.gd`, `structure_def.gd` (the guarded shrine template); `scripts/core/levels/floor_bands.gd` (`overlap`).
- **DD, seeds and view.** `scripts/core/util/seed_service.gd` (FNV-1a named streams); `scripts/ui/hud/floor_banner.gd` (banner timings); `scripts/view/terrain_view.gd` (hash variants, 50 % main tile, 5 % marks).
- **DH.** `Assets/Scripts/Map/Generators/MapGeneratorClassic.cs` (center start, harder with distance; the per-axis bands become Euclidean rings); `Assets/ScriptableObjects/MapGenerators/*Generator.asset` (the per-boss generator idea, now BossDef map rules).

### Decisions made here

- **Land vs. open cells.**
  - The sheet's "≈ 6,650 walkable cells" is read as land cells. About 18 % become obstacles and water. Density counts the open cells not reserved by sites, which gives ≈ 112 roaming creatures (sheet: 110-120).
  - The coast noise is ± 1.5 so the island stays inside the grid. R0's boundary noise is ± 2 (other rings ± 3).
- **Expert.** The exclusive region is a sector of **R4**, not R3, so the boss region's band (15-19) sits just under the level-20 boss, as R3 (9-13) does under the Standard boss (15). Woods and Highlands extend into R4. The Expert × 1.15 density also applies to R4's 2.7 (→ 3.1).
- **Regions and biomes.**
  - Biome weights per ring, with the "each allowed shared biome at least once" fix-up.
  - Bent sector borders and a separate rotation per ring.
  - Names are a prefix plus a biome noun; R0 and the exclusive regions have fixed names.
  - Discovery happens on the first step into a region. Its XP (K at the ring low) takes the hunt XP rate like every gain (§6). Mirrored from §12.4: the exclusive region, a structure's patch and a structure sighting each set Lair Intel to at least 1; only the exclusive region shows the domain banner.
- **Biome content.**
  - Per-biome looks, obstacle layouts, shares, mixes and water bodies.
  - The new ROWS layout for the Necropolis.
  - Ice blocks, headstones, ash heaps and crystal shards are BUSH looks that don't block sight, so the Frozen Wastes are open with long sight lines.
  - Lava and fissures are WATER looks: impassable, so harmless.
  - The creature column mirrors §11's ranks: the Owlbear is a Standard-rank Passive kind; the Frost Owlbear, Miner Brute and Ogre Brute are Strong.
- **POI layout.**
  - Per-ring POI split: traders camp/R1/R2/R3 (Expert + 2 in R4); quest givers camp + 2/2/1; fountains camp + 2/2/3 (Expert + 4 in R4); chests 6/8/10; big chests and shrines from R2.
  - Chests and mimics are allowed in the exclusive biome; big chests, shrines and quest sites are not.
  - The footprints, the spacing table and the per-region caps.
- **The boss's corner.**
  - Boss structures: 1 inside the exclusive region and the rest in the regions beside it (Expert adds one inward in R3). Each outside structure carries a radius-5 patch of the exclusive biome.
  - The lair center sits at θ_b ± 20° and d 38 (Expert 55), ± 1 when needed. Its whole footprint (a radius-5 clearing and a gapped wall ring at radius 6-7) must be land inside the exclusive sector's bearings; it then joins the exclusive region. A nearest-cell fallback covers an island with no such cell. A 3,000-seed Monte Carlo per mode found a qualifying cell at d 38 on every Standard seed and at 54-56 on every Expert seed; the old rule (d 37-41, clearing inside the region) had none on about 1 Standard seed in 4.
  - The clue-site breadcrumb rule: one per ring, within ± 60° of the boss bearing.
- **Creatures.**
  - Levels are depth-biased inside a ring band; R0 levels are 1-2.
  - Kinds are placed by depth level: a kind's lowest level must not be above the cell's depth level (step 2) [USER, 2026-12-01 balance pass; §20, decision 10].
  - Guardians are at the ring band top.
  - Each big chest has a Hostile Strong guard (an Ogre Brute in v1).
  - Opening a shrine's chest provokes its Living Armor.
  - Roaming creatures spawn ≥ 3 apart and ≥ 6 from the campfire.
- **Pipeline.** Step order and streams, including the extra `quests`, `props` and `trade:<i>:<stage>` streams. The `boss` stream's first draw always resolves Random.
- **Validation.**
  - Retries rebuild from step 1 on suffixed streams, up to 5 attempts. After that the build re-seeds with seed + 1, and the seed shown in play is the one that built the island.
  - Region-size floors in open cells: R0 150, other R1-R3 regions 200, the Standard exclusive region 380, Expert R4 regions 400. The Monte Carlo above puts first attempts that miss a floor under 1 % (Standard) and under 0.5 % (Expert); the old floors (R0 200, exclusive 450) failed about 4 Standard seeds in 10, mostly on R0. Hence the 98 % first-attempt target.

### Open questions

1. **Where boss structures stand (§20 Q10).** Boss structures currently spread into the regions beside the exclusive one, with biome patches, so the hunt sweeps the outer ring. Keeping all of them inside the exclusive region would shorten hunts by roughly 80-120 turns. Which do you prefer?
2. **Expert lair ring (§20 Q2).** Expert puts the boss's exclusive region in the new outer ring R4. The sheet only says "one R3 sector" for Standard. Please confirm.
3. **Fire and terrain (§20 Q11).** Should fire abilities burn BUSH and TREE cells? That would fit the Pyromancer's "sets the world on fire" fantasy. Removing a blocker can never break connectivity, so the cost is only art and re-pathing. v1 keeps all terrain permanent.
