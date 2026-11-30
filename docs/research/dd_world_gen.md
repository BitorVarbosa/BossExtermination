# DD research note: map generation, biomes, spawning, structures and points of interest

Reader topic: how DailyDungeonGodot ("DD") builds a playable map and fills it (layout, terrain, biomes, spawn tables,
monster density and levels, chests, set pieces, points of interest, decorations, traps, boss lairs, terrain drawing),
and what Boss Extermination ("BE", one open map, player at the centre, difficulty growing with distance, biome
regions, per-boss map rules) can take from it.

Conventions:

- Paths are relative to the DD root `C:\Users\vitor\OneDrive\Documentos\Unity\DailyDungeonGodot` unless prefixed
  `DH:` (DyingHero root `C:\Users\vitor\OneDrive\Documentos\Unity\DyingHero`).
- "Code" facts were read in the scripts and `.tres` data (code and data win over docs). Decision ids (G29, CU30, FR3,
  EN5, LV7, BL2...) point into `docs/DECISIONS.md`.
- **(est.)** marks a number I derived, not one stored or measured in DD.
- Sibling notes cover neighbouring topics: monster AI, levels, ranks, champions and bosses in `dd_enemy_ai.md`; chest
  contents, rarity, prices and the merchant's goods in `dd_items.md`; turn order and movement in
  `dd_turns_movement.md`. This note covers *where things are put* and *why*.

---

## 1. How it works in play (player-facing rules)

### 1.1 The shape of a DD run (what this subsystem builds)

- A dungeon run is `floor_count` floors (Basic Ruins: 6 on a weekday, 9 on a weekend daily). A floor is generated when
  the player first enters it (`FloorBuilder.build(run, f)`) and is thrown away on descent; there is no persistent
  world.
- The player arrives on the **spawn** (the centre of room 0, the "entrance room"). The **exit door** is the spawn's
  first walkable neighbour (east, north, west, south). Floor 0 also gets the **stash chest** (shared stash) on the
  first free cell in widening rings around the spawn.
- The **goal room** is the room (never room 0) whose centre is the most walking steps from the spawn (8-way BFS, no
  corner cutting). It holds the **stairs down** on every floor but the last, and the **hoard chest** (2 items,
  Uncommon+) on the last floor (G29, G30).
- Every floor has a **default biome** and some rooms get a **room biome** override (1.3). Then the floor is populated
  in a fixed order: guarded shrines, enemies, loose chests, stairs / exit / hoard / stash, one rolled encounter (25 %),
  a champion room (dropped feature), decorations, hidden traps.

### 1.2 Layout: BSP rooms and corridors

- Dailies and random runs: **40 x 40 cells**, BSP depth 5 (`data/dungeon/generator_bsp_large.tres`; DECISIONS AT26:
  "twice the rooms, twice the enemies and chests"). The Abyss and the Colosseum: 28 x 28, depth 4
  (`generator_bsp.tres`).
- The area inside the 1-cell outer wall is split recursively; each leaf carves one rectangular room; sibling subtrees
  are joined by a 1-cell-wide **L-shaped corridor** (horizontal leg first) between the first room carved in each
  subtree. Corridors cut straight through anything in their way; neighbouring rooms may touch and merge.
- Measured on 120 daily floors: **13.5 rooms a floor, 36 cells a room on average** (most 20 to 50)
  (`docs/proposals/furnished_rooms.md` §2). On the 28 x 28 prototype: 4 to 9 rooms, mean 276 floor cells of 784
  (35 %) (`docs/port_spec/dungeon_ai.md` §4.12).
- Only **two terrain types** exist: wall (blocks movement and sight) and floor. No water, lava, doors-as-terrain,
  cliffs or outdoor ground.
- **Connectivity is guaranteed by construction**: every split joins its two halves, so every room is reachable. Every
  later step (chests, shrines, decorations, immobile monsters, encounter props) is placed so it can never cut a
  passage (2.7).

### 1.3 Biomes

What a biome is for the player: the floor and wall tiles of its cells, the world's colour tint, the floor's name in
the HUD and log ("You enter Basic Ruins, floor 2 of 6."), the drawing of the stairs and exit door, which monsters
appear, which shrine-type structures appear, which decorations furnish the rooms and how densely, and how many traps.

- **Default biome per floor.** On a floor with a level band (the shipped dailies and random runs) the floor draws its
  own default biome among the run config's biome entries whose spawn table **covers the band** (has a minion or
  standard kind whose level range meets it, LV9). Without bands, one pick on the `biome` stream gives every floor of
  the run the same biome. Basic Ruins lists 17 default biomes (2.3).
- **Room overrides.** Every room except room 0 rolls `room_biome_chance` = **0.3**; a hit picks a room biome (9
  candidates in Basic Ruins, filtered to those covering the band) and stamps the room's rectangle **plus its 1-cell
  wall ring**; later rooms overwrite earlier ones. A room biome changes that room's tiles, its enemies (each enemy is
  drawn from the table of the biome under its cell), its structure table and its decorations. It does **not** change
  the floor's enemy count, chest count, ambient tint, traps or name: those come from the default biome.
- The ambient tint is one `CanvasModulate` for the whole world layer, set from the **default** biome only (G31).
- The cell tooltip names the biome of the hovered cell (`RunQueries.describe_cell`: `biome`, `biome_name`).

### 1.4 What populates a floor

All of these are **single entities on single cells**; DD has **no packs, groups or hordes** (the name of
`docs/status/content_hordes.md` refers to the content batch, not to group spawns).

1. **Guarded shrines** (structure `structure.shrine`, "Guarded Shrine"): each non-entrance room rolls its table's
   `structure_chance_per_room` (**0.25** in every shipped table) and, if the 3 x 2 footprint fits inside the room's
   interior inset by 1 cell, places a **chest between two pillars with a STRONG guardian standing north of the
   chest**. The guardian is the band's guardian kind (an Ogre up to band top 11, a Troll up to 33, a Hill Giant past
   it) at the band's top level (LV3; `guardian_offset` 0 in data).
2. **Enemies**: count = `next_int(min_enemies, max_enemies + 1)` of the default table x `spawn_scale` = **4..8 x 2 =
   8 to 16 per 40 x 40 floor**. Each goes on a random open cell **outside room 0** (corridors allowed) and more than
   1 cell from the spawn; its kind is drawn from the table of the biome on that cell, among the kinds whose level range
   meets the floor's band, weighted by rank shares (strong and elite shares grow with depth, 2.10); its level is drawn
   inside the overlap of its range and the band. An immobile kind (plants, statues, `can_move` false) drawn for a
   corridor cell or a chokepoint is replaced by a second pick among kinds that move.
   All enemies are hostile (`MONSTER` faction) and start unaware; perception, wandering and hunting are in
   `dd_enemy_ai.md`.
3. **Loose chests**: `chests_per_floor` (1) x `spawn_scale` (2) = **2 per floor**, on random open cells that are
   neither corridor cells nor chokepoints (room 0 allowed); loot is rolled when the chest spawns. Each chest removes
   from the candidate list the neighbours it turned into chokepoints and the last access cell of any prop it boxed in.
4. Stairs, exit door, hoard chest, stash chest (all dropped in BE).
5. **One encounter** with chance **0.25 per floor** (1.5 per 6-floor run on average): a prisoner, a merchant, a
   fountain or an altar (equal weights), in a room other than room 0 and the goal room, on the free cell nearest the
   room's centre (1.5).
6. Decorations (1.6) and traps (1.7).

Rough totals per 40 x 40 floor: 8 to 16 enemies + about 2 to 3 shrine guardians **(est.)**, 2 loose chests + about 2 to
3 shrine chests **(est.: 12.5 eligible rooms x 0.25 x about 75 % that fit)**, about 45 decorations in a "Furnished"
biome **(est.: 12.5 rooms x 36 cells x 0.10)**, 2 to 4 hidden traps, 0 or 1 encounter. Roughly one enemy per 40 to 80
walkable cells **(est.)**.

### 1.5 Points of interest: the four encounters (DECISIONS EN1 to EN22)

An encounter is a NEUTRAL prop that blocks its cell, never moves and cannot be hurt. Bumping it, clicking it or the
context key `[e]` beside it opens its window for free; doing its act costs 1 turn. The first time it is seen the log
prints its discovery line ("A merchant has set out wares on a blanket.").

| Encounter | Prop | Act | Price | Gives | After use |
|---|---|---|---|---|---|
| A wandering merchant | `prop.merchant` (`monster/halfling_new.png`) | buy one of **3 wares** | **125 %** of the item's value, from the purse | the ware (into the bag) | stays; SOLD per ware; "The merchant has nothing left to sell." |
| A cursed fountain | `prop.fountain` (`dungeon/blood_fountain.png`) | drink | 1 stack of **Cursed** (-2 Attack a stack, max 3, never decays) | **HP and mana refilled in full** | dry (`dry_fountain.png`), single use |
| A blood altar | `prop.altar` (`altar_makhleb_flame_1.png`) | kneel | **30 %** (Rare) or **50 %** (Epic) of max HP, never lethal | one Rare (weight 17) or Epic (3) gear piece from the floor's chest pool | cold (`altar_base.png`), single use |
| A prisoner in chains | `prop.prisoner` (`monster/human_slave.png`) | free | none | a grateful guild applicant after a saved leave (dropped feature) | prop leaves the floor |

Merchant wares and the altar's offer are rolled when the floor is built (rarity pick, then item properties, then the
floor band's quality), so the shop is fixed per floor. Buy only, no selling.

DD has **no NPCs, no quest givers, no persistent traders and no reusable fountains**. Fountains and altars also exist
as pure decorations (`deco.blue_fountain`, `deco.altar_zin`...) that block but cannot be used.

### 1.6 Decorations ("furnished rooms", DECISIONS FR1 to FR5, CU69)

- 128 decoration props (statues, columns, trees, bushes, boulders, moulds, sarcophagi, altars, fountains, vault
  machinery). All are NEUTRAL, block movement, never move, are never targets, give nothing and cannot be destroyed.
  **67 also block sight** ("tall": columns, statues, trees, boulders, ice blocks, mangroves) and act as **cover**; the
  low ones (altars, fountains, sarcophagi, bushes, moulds) are **funnels** that steer paths but let shots through.
- Every room but room 0 takes `round(room area x biome clutter x (0.5 + U[0,1)))` props, laid out by the biome:
  **scatter** (one at a time), **clumps** (a seed prop then 1 to 3 more of the same prop grown orthogonally: groves,
  boulder fields, mould patches) or **colonnade** (rooms at least 5 x 5, 50 % chance: two rows of one tall prop one step
  in from the long walls on every other cell, then the rest scattered).
- Never on a corridor cell, a doorway (a room cell orthogonally beside walkable ground outside the room), a reserved
  cell, a cell holding anything, or beside (8-way) an interactable or an immobile creature; never so that the room's
  open cells (plus its ring) split into more parts than before.

### 1.7 Hidden traps (DECISIONS FR6 to FR18)

- Count per floor = `ceil(default biome's traps x floor area / 1600)`: **2** in natural biomes, **3** in built ones,
  **4** in the Vaults, Tomb, Labyrinth, Dis and Zot (per 40 x 40).
- At most one per room, never in room 0, on a **lane** (a cell on a shortest walk inside the room between two of its
  entrances, or entrance to centre), at least **4** steps from the spawn, not on or beside a feature.
- Five kinds (weights): blade 3 (25 % of the victim's max HP, true damage), net 2 (Entangled 2 rounds, monsters only),
  dart 2 (Poisoned x3), teleport 1 (to a paired cell at least 15 steps away), alarm 2 (every enemy within 12 cells
  notices). One use each.
- A trap is invisible until a **sneaking** party member comes within 2 cells in line of sight (stealth: a dropped
  feature). The party steps over found traps; unaware enemies avoid trap cells; hunting enemies set them off (luring).

### 1.8 Difficulty grows with depth (DECISIONS LV7 to LV14)

- Each floor has a **level band**: floor 1: levels 1 to 5, 2: 7 to 11, 3: 17 to 21, 4: 26 to 30, 5: 29 to 33, 6: 37 to
  41 (weekend 7: 40 to 44, 8: 42 to 46, 9: the boss). A random run follows the party instead: floor 1 = party level
  -3 to +1, floor 2 = -1 to +3.
- Only kinds whose level range meets the band spawn; each spawn's level is drawn inside the overlap; strong kinds take
  0 % of the picks up to band top 5, 8 % at 11, 25 % at 21, 22 % at 30, 15 % at 41, 12 % from 46; elite kinds 0 % up to
  11, 3 % at 21, 6 % at 30, 8 % at 33, 10 % at 41, 12 % from 46.
- Chest gear quality follows the band's lowest level (`ItemQuality.for_band`). Health, damage, XP and gold by level and
  rank are in `dd_enemy_ai.md` §2.7 and `dd_stats_progression.md`.
- Inside one floor every cell shares the band: DD has **no difficulty gradient across a map**.

### 1.9 Boss floors (DECISIONS LV15, BL1 to BL6)

- The weekend's floor 9 (and every 5th Abyss floor from 9) is not generated: it is a fixed **19 x 24 lair**: a 5 x 4
  safe room with the spawn, an 8-cell corridor that bends twice (so the safe room cannot see the arena), a gate, and a
  **17 x 13 arena** with the boss alone on its centre. No other enemy, chest, encounter, decoration or trap.
- The boss's **theme** paints the whole lair in its biome (a crypt for the undead, Cocytus ice, a volcano for
  dragons...), colours its aura, and swaps its kit's summon for a themed one (2.14).
- The boss's first sight reveals the whole lair map, logs "The boss of this dungeon: X!" and shows a banner.
- Some bosses cast **damaging ground** (Hellfire: burning cells for 4 rounds, 8 fire a turn before the boss's damage
  factors). Boss stats, kits and hoards are in `dd_enemy_ai.md` §1.10, §2.9.

### 1.10 Sight, memory and the map

- Field of view: a disc of radius **8** (`dx^2 + dy^2 <= r(r + 1)`), symmetric line of sight; walls bordering what is
  seen are revealed too. Seen cells stay **explored** (dimmed under fog); unexplored cells are black.
- Minimap and map overlay (`scripts/ui/hud/map_painter.gd`): explored terrain (brighter in view), the stairs and exit
  **remembered once seen**, but chests, piles and enemies **only while in view**. There is no map marker memory for
  chests, merchants or fountains.

### 1.11 What DD does not have (gaps against BE)

Open ground and outdoor terrain types; biome *regions* (only per-room stamps) and biome borders/transitions; a
difficulty gradient by distance; group or pack spawns; passive, retaliating or fleeing creatures (see
`dd_enemy_ai.md` §1.12); NPCs and quests; persistent traders; reusable fountains; spawning during play (only summons);
monster item drops (monsters drop **gold only**, `scripts/core/combat/death_service.gd` `_drop_loot`); destructible
map structures and "boss invulnerable until X"; creature conversion; autotiling.

---

## 2. Data & numbers

### 2.1 Generator configs (`scripts/core/defs/generator_config.gd`, `data/dungeon/generator_*.tres`)

| Config | width x height | min_leaf | min_room | max_depth | Used by |
|---|---|---|---|---|---|
| `generator_bsp.tres` (class defaults) | 28 x 28 | 7 | 4 | 4 | the Abyss (`dungeon_abyss.tres`), tests |
| `generator_bsp_large.tres` | **40 x 40** | 7 | 4 | **5** | `dungeon.basicruins` (dailies, random runs) |

### 2.2 BSP algorithm (`scripts/core/dungeon/bsp_generator.gd`, 148 lines)

| Item | Value / rule |
|---|---|
| Split area | `Rect2i(1, 1, w - 2, h - 2)`: the 1-cell border is never carved |
| Split allowed | `depth < max_depth` and (`w >= 2 * min_leaf` or `h >= 2 * min_leaf`) |
| Split axis | across the longer side when it is >= **1.25** x the other (`ELONGATION`), else a coin flip `next_float() < 0.5` (`COIN_FLIP`, true = horizontal cut) |
| Cut position | `next_int(pos + min_leaf, end - min_leaf)`; if `hi <= lo` the node becomes a leaf (a drawn coin flip stays consumed) |
| Room carve (4 draws) | `w = min(area.w, next_int(min_room, max(min_room, area.w - 2) + 1))`, same for h; `x = area.x + next_int(0, max(1, area.w - w + 1))`, same for y. Rooms may touch the leaf edge (neighbouring rooms can merge) |
| Corridor | from the first room centre of subtree A to that of subtree B: along A's row to B's column, then along B's column; no draw |
| Room centre | `(x + w / 2, y + h / 2)` integer division (`RawMap.room_center`) |
| Spawn / exit | spawn = centre of room 0; exit = first floor neighbour in E, N, W, S order |
| Draw count | 4 x rooms + cuts + coin flips (46 for seed 12345, floor 0) |
| Output | `RawMap`: `cells` (0 wall / 1 floor, row-major, y-down), `rooms` (carve order), `room_centers`, `spawn`, `exit` |

### 2.3 Run config `dungeon.basicruins` (`data/config/dungeon_basicruins.tres`)

| Field | Value |
|---|---|
| generator | `generator_bsp_large` (40 x 40, depth 5) |
| wall / floor terrain | `terrain.wall` (walkable false, blocks_sight true) / `terrain.floor` |
| floor_count | 6 (weekend 9) |
| room_biome_chance | **0.3** |
| floor_bands | (1,5) (7,11) (17,21) (26,30) (29,33) (37,41) (40,44) (42,46) (45,48) |
| bands_by_party | true (random runs use `LevelRules.random_bands` (-3,+1), (-1,+3)) |
| spawn_scale | **2** (both ends of the enemy count and the chest count) |
| threat_cap_base / per_floor, hp_percent_per_floor | 0 / 0, 0 (retired by the bands) |
| templates | `prop.stairs`, `prop.exit`, `prop.stash`, `prop.hoard`, `prop.pile` |

Default biomes (17, total weight 9.1): Stone Ruins **1.0** (11 %), Catacombs 0.55 (6 %), Sunken Mire 0.55 (6 %), then
0.5 each (5.5 %): Lair, Orcish Mines, Elven Halls, Snake Pit, Spider Nest, Swamp, Ice Caves, Volcano, Crypt, Vaults,
Marble Halls, Slime Pits, Shoals, Verdant Grove. Room biomes (9, total 5.5): Catacombs **1.0** (18 %), Sunken Mire 1.0
(18 %), then 0.5 each (9 %): Snake Pit, Spider Nest, Hive, Slime Pits, Labyrinth, Ossuary, Verdant Grove.

The Abyss config (`dungeon_abyss.tres`, dropped) lists 22 default biomes whose `min_floor` opens deep ones later
(Crypt, Tomb, Vaults, Marble Halls, Depths from floor 6; the four Hells from 11; Pandemonium 16; the Abyss 21; Zot 26):
DD's only "harder biomes appear further away" mechanism (`BiomeEntry.min_floor`, `BiomeEntry.fitting`).

### 2.4 Biome catalogue (`data/dungeon/biome_*.tres`; rows from `tools/content/tables/biomes.tsv`)

30 biome files: 26 table rows, the port's three hand-owned biomes (Ruins, Catacombs, Mire) and the Colosseum's arena.
"Dungeon" = Basic Ruins weights (default / room); "Abyss" = Abyss default weight (min floor) / room weight.

| id | Name | Spawn word | Dungeon | Abyss | Clutter | Layout | Traps | Tint (r, g, b) |
|---|---|---|---|---|---|---|---|---|
| `biome.ruins` | Stone Ruins | ruins | 1 / - | 1 / - | 0.10 | scatter | 3 | white |
| `biome.catacombs` | Catacombs | catacombs | 0.55 / 1 | 0.55 / 1 | 0.10 | colonnade | 3 | 0.72, 0.76, 0.88 |
| `biome.mire` | Sunken Mire | mire | 0.55 / 1 | 0.55 / 1 | 0.22 | clumps | 2 | 0.72, 0.86, 0.66 |
| `biome.lair` | The Lair | lair | 0.5 / - | 0.5 / - | 0.15 | clumps | 2 | 0.96, 0.92, 0.80 |
| `biome.orc` | The Orcish Mines | orc | 0.5 / - | 0.5 / - | 0.10 | scatter | 3 | 0.95, 0.90, 0.82 |
| `biome.elf` | The Elven Halls | elf | 0.5 / - | 0.5 / - | 0.10 | colonnade | 3 | 0.88, 0.94, 1 |
| `biome.snake` | The Snake Pit | snake | 0.5 / 0.5 | - | 0.06 | scatter | 2 | 0.92, 1, 0.80 |
| `biome.spider` | The Spider Nest | spider | 0.5 / 0.5 | - | 0.15 | clumps | 2 | 0.86, 0.84, 0.92 |
| `biome.hive` | The Hive | hive | - / 0.5 | - | 0.06 | clumps | 2 | 1, 0.94, 0.76 |
| `biome.swamp` | The Swamp | swamp | 0.5 / - | 0.5 / - | 0.15 | clumps | 2 | 0.80, 0.90, 0.74 |
| `biome.ice` | The Ice Caves | ice | 0.5 / - | 0.5 / - | 0.02 | scatter | 2 | 0.84, 0.94, 1 |
| `biome.volcano` | The Volcano | volcano | 0.5 / - | 0.5 / - | 0.06 | scatter | 2 | 1, 0.86, 0.76 |
| `biome.crypt` | The Crypt | crypt | 0.5 / - | 0.5 (6) / - | 0.10 | colonnade | 3 | 0.82, 0.80, 0.92 |
| `biome.tomb` | The Tomb | tomb | - | 0.5 (6) / - | 0.10 | colonnade | 4 | 1, 0.95, 0.82 |
| `biome.vaults` | The Vaults | vaults | 0.5 / - | 0.5 (6) / - | 0.10 | colonnade | 4 | 0.90, 0.90, 0.96 |
| `biome.temple` | The Marble Halls | temple | 0.5 / - | 0.5 (6) / - | 0.10 | colonnade | 3 | 1, 0.97, 0.94 |
| `biome.slime` | The Slime Pits | slime | 0.5 / 0.5 | - | 0.02 | clumps | 2 | 0.84, 1, 0.78 |
| `biome.shoals` | The Shoals | shoals | 0.5 / - | 0.5 / - | 0.06 | scatter | 2 | 0.90, 0.96, 1 |
| `biome.depths` | The Depths | depths | - | 0.5 (6) / - | 0.10 | scatter | 3 | 0.90, 0.88, 0.86 |
| `biome.labyrinth` | The Labyrinth | labyrinth | - / 0.5 | - / 0.5 | 0.15 | scatter | 4 | 0.94, 0.90, 0.84 |
| `biome.ossuary` | The Ossuary | ossuary | - / 0.5 | - / 0.5 | 0.06 | scatter | 3 | 0.82, 0.90, 0.86 |
| `biome.grove` | The Verdant Grove | grove | 0.5 / 0.5 | - | 0.22 | clumps | 2 | 0.90, 1, 0.86 |
| `biome.gehenna` | Gehenna | hells | - | 0.5 (11) / - | 0.06 | scatter | 3 | 1, 0.84, 0.78 |
| `biome.dis` | The Iron City of Dis | hells | - | 0.5 (11) / - | 0.10 | colonnade | 4 | 0.92, 0.86, 0.86 |
| `biome.cocytus` | Cocytus | hells | - | 0.5 (11) / - | 0.02 | scatter | 3 | 0.82, 0.90, 1 |
| `biome.tartarus` | Tartarus | hells | - | 0.5 (11) / - | 0.06 | scatter | 3 | 0.86, 0.84, 0.90 |
| `biome.pandemonium` | Pandemonium | pandemonium | - | 0.5 (16) / - | 0.10 | scatter | 3 | 1, 0.86, 0.90 |
| `biome.zot` | The Realm of Zot | zot | - | 0.5 (26) / - | 0.10 | colonnade | 4 | 0.94, 0.90, 1 |
| `biome.abyss` | The Abyss | abyss | - | 0.5 (21) / - | 0.06 | scatter | 3 | 0.92, 0.86, 1 |
| `biome.arena` | The Colosseum | (arena table) | - | - | 0 | - | 0 | white |

Clutter tiers (FR2): Bare 0.02, Sparse 0.06, Furnished 0.10, Dense 0.15, Overgrown 0.22. Measured shares stayed within
0.6 to 1.25 of target (Bare 0.018 to 0.019, Furnished 0.098 to 0.115, Overgrown 0.215 to 0.225;
`docs/status/rooms_density.md`).

### 2.5 Biome resources and their fields

`BiomeDef` (`scripts/core/defs/biome_def.gd`, extends `Definition`: `id`, `display_name`, `description`, `icon`):

| Field | Type | Meaning |
|---|---|---|
| `tiles` | `BiomeTiles` | floor and wall art |
| `spawn_table` | `SpawnTable` | enemies, chest, structures of the biome |
| `ambient_tint` | Color | world `CanvasModulate` while it is the floor's default biome |
| `stairs_texture`, `exit_texture` | Texture2D | how the stairs / exit look on a floor of this default biome (view only) |
| `decorations` | Array[EntityTemplate] | the decoration props its rooms may take (draw order) |
| `clutter` | float | share of a room's cells that hold a decoration (0 = none) |
| `layout` | enum `SCATTER`, `CLUMPS`, `COLONNADE` | how decorations are laid out |
| `traps` | int | traps on a 40 x 40 floor whose default biome it is |

`BiomeTiles` (`scripts/core/defs/biome_tiles.gd`): `floor_textures`, `wall_textures` (first = main variant),
`wall_set_size` (walls that shift colour by floor index: Abyss sets of 8, Zot sets of 1), `floor_main` / `wall_main`
(how many first variants are the main family when a biome mixes two families), `floor_marks` / `wall_marks`
(transparent overlays on 5 % of cells: sigils, torches, banners, glowing mould). `walls_for(floor_index)`.

`BiomeEntry` (`scripts/core/defs/biome_entry.gd`): `biome`, `weight` (1.0), `min_floor` (0 = every floor);
`fits(floor_number)`, static `fitting(entries, floor_number)`.

`TerrainDef` (`scripts/core/defs/terrain_def.gd`): `walkable`, `blocks_sight`. **Only `walkable` is ever read**:
`DungeonFloor` stores one byte per cell (0 wall, 1 floor) and `terrain_blocks_sight(c)` is `not is_walkable(c)`, so a
"see-through but impassable" terrain (water, chasm) is not supported today.

### 2.6 Spawn tables

`SpawnTable` (`scripts/core/defs/spawn_table.gd`):

| Field | Default | Shipped value (all 26 tables) | Note |
|---|---|---|---|
| `enemies` | [] | 17 to 177 `SpawnEntry` | weighted kinds, list order is part of the data |
| `min_enemies` / `max_enemies` | 4 / 8 | 4 / 8 (never overridden) | read from the **default** biome's table only |
| `chest_template` | null | `prop.chest` | default table only |
| `chests_per_floor` | 1 | 1 | default table only |
| `structures` | [] | one `StructureEntry` -> `structure.shrine` (weight 1) | read from the table at each room's centre |
| `structure_chance_per_room` | 0.0 | **0.25** | per non-entrance room |

`SpawnEntry`: `template`, `weight` (1.0). `StructureEntry`: `structure`, `weight` (1.0).

Entries per table (`data/dungeon/spawns_<word>.tres`): catacombs 177, ruins 174, mire 174, hells 101, abyss 94, lair 93,
crypt 89, ossuary 89, tomb 89, ice 84, grove 61, vaults 56, swamp 55, volcano 51, pandemonium 50, depths 44, orc 43,
zot 31, temple 29, hive 26, spider 26, snake 25, elf 23, slime 22, labyrinth 17, shoals 17. (533 enemy templates exist in
`data/entities/enemy_*.tres`.)

How the tables are filled (`tools/content/tables_spawns.gd`): every kind of `enemies.tsv` joins the table of **each
biome word its family lists** in `tools/content/tables/families.tsv`; every entry's weight = its tier's share divided by
the number of the table's kinds of that tier:

| Tier | T1 | T2 | T3 | T4 | T5 | T6 |
|---|---|---|---|---|---|---|
| Share of a table's weight (CU7, `TIER_SHARES`) | 35 | 45 | 13 | 5 | 1.5 | 0.5 |
| XP band that defines the tier (CU4) | 4-9 | 10-16 | 17-28 | 29-50 | 51-80 | 81-150 |
| Generated level range start (5 levels wide) | 1-2 | 4-8 | 10-18 | 20-28 | 30-40 | 42-54 |

Families and where they live (`families.tsv`, `biomes` column): vermin (ruins, catacombs, mire), hounds (ruins, lair),
snakes (mire, snake, swamp), spiders (mire, spider, catacombs, hive), beasts (lair, mire, ruins, ice, grove), goblinoids
(ruins, orc), orcs (orc, ruins), humans (ruins, catacombs, vaults, temple, depths, labyrinth), elves (elf, ruins),
giants (ruins, orc, ice, volcano, depths), trolls (lair, orc, depths), nagas (mire, snake, swamp), merfolk (mire,
shoals), salamanders (mire, volcano), tengu (lair, ruins), centaurs (lair, depths), minotaurs (ruins, labyrinth),
spriggans (mire, lair, grove, elf), formicids (ruins, spider, hive), fey (mire, lair, grove), undead (catacombs, crypt,
tomb, ossuary), fungi (mire, slime, swamp, grove), constructs (vaults, hells, ice), demons (abyss, hells, pandemonium),
demonspawn (abyss, hells, ruins), dragons (lair, zot, volcano), holy (temple, abyss), eyes (catacombs, abyss),
aberrations (abyss), aquatic (mire, shoals, swamp).

On a floor with a band the table's raw weights are re-weighted by rank (`FloorBands.weighted`): the kinds meeting the
band are grouped into minion+standard / strong / elite(+boss); each group gets its share of the band (2.10) split by the
entries' own weights; a rank absent from the table gives its share to the others.

### 2.7 Placement rules (the "never break the map" toolkit)

| Rule | Definition | Where |
|---|---|---|
| Free cell (G17) | walkable terrain and no living blocking entity (combatants, chests, pillars, decorations); corpses, piles, stairs, exit never block | `DungeonFloor.is_free` |
| No corner cutting (G13) | a diagonal step needs both orthogonal side cells walkable **terrain** (entities ignored) | `DungeonFloor.corner_ok` |
| Corridor cell | walkable, outside every room, and not part of any fully walkable 2 x 2 square (straight runs, bends, forks, dead ends) | `DungeonFloor.is_corridor` |
| Chokepoint | walk the 8 neighbours round the ring in `Dir8.ALL8` order (consecutive ring cells are orthogonal neighbours); passable = walkable and no blocker that never moves; **more than one run of passable cells = choke**. A blocker placed on a non-choke cell can never disconnect anything | `Spawner.is_choke` |
| Reserved | Chebyshev <= 1 from the spawn, the exit, the stairs, the hoard cell, every cell of the boss room | `Spawner.is_reserved` |
| Open (spawner) | free, not claimed by a structure footprint, not reserved | `Spawner._is_open` |
| Enemy cells | open and not in room 0 (corridors allowed); row-major list, one `next_int` per pick, removed when taken | `Spawner._place_enemies_and_chests` |
| Chest cells | open, not corridor, not choke (room 0 allowed); after each prop: drop neighbours that became chokes and the last access cell of any boxed-in fixed prop | `_drop_spoiled_cells`, `_access_cells` |
| Immobile kind | never on a corridor cell or choke: re-pick among movers; when it stands, it spoils chest cells like a chest | CU67 |
| Structure origin | every footprint cell open, footprint inside the room interior inset by 1 cell; origins listed y then x, one `next_int` | `Spawner._try_place_structure` |
| Doorway | a room cell orthogonally beside a walkable cell outside the room's rectangle | `Dressing.is_doorway` |
| Decoration cell | in a room, walkable, empty, not reserved, not a doorway, no interactable and no immobile creature in its 8 neighbours, and closing it does not raise the count of connected parts of the room + its ring | `Dressing.placeable`, `keeps_room_open` |
| Encounter cell | first cell in widening Chebyshev rings from the room centre (8 straight-out cells first, then row-major) that is free, empty, not corridor / choke / reserved, with no fixed prop in its 8 neighbours | `EncounterRoll.placement_cell` |
| Goal cell | centre of the room (not 0) farthest by 8-way BFS steps from the spawn (ties: lower room index); a one-room map: farthest reachable cell | `FloorBuilder.goal_cell` |
| Ring search | cells at Chebyshev radius r: the 8 straight-out cells in `Dir8.ALL8` order, then the rest row-major | `FloorBuilder._ring`, `stash_cell` |

Tests check, over 80 to 320 generated floors, that **no free cell is ever sealed** and every feature and creature stays
reachable (`tests/test_dressing.gd`, `test_encounters_core.gd`, `test_dungeon_floor.gd`).

### 2.8 Counts per floor (formulas)

| What | Formula | Basic Ruins value |
|---|---|---|
| Enemies | `next_int(min, max + 1)`, both ends x `spawn_scale` (Abyss: + depth extras; weekend: + extras, retired) | 8 to 16 |
| Loose chests | `chests_per_floor x spawn_scale` | 2 |
| Shrines | per room 1..n-1: `chance(0.25)` then fit test | about 2 to 3 **(est.)** |
| Encounters | `chance(0.25)` per floor, max 1 | 0 or 1 |
| Decorations per room | `max(0, round(w x h x clutter x (0.5 + next_float())))`; colonnade pillars may exceed it | 0.02 to 0.22 of room cells |
| Traps | `ceil(biome.traps x W x H / 1600)`; max 1 per room | 2 to 4 |
| Room biome overrides | per room 1..n-1: `chance(0.3)` | about 3.8 rooms **(est.: 12.5 x 0.3)** |

### 2.9 Structures (`scripts/core/defs/structure_*.gd`, `data/dungeon/structure_shrine.tres`)

`StructureDef` (Definition) `cells: Array[StructureCell]` in spawn order. `StructureCell`: `offset: Vector2i` (y-down)
and `template` (null = the cell is reserved and kept clear, nothing spawned).

`structure.shrine` "Guarded Shrine" ("A chest between two pillars, watched over by an ogre."):

| Offset | Template | Note |
|---|---|---|
| (0, 0) | `prop.chest` | loot rolled at spawn, 1 item, +10 XP when opened |
| (-1, 0) | `prop.pillar` | blocks movement and sight (crumbled column) |
| (1, 0) | `prop.pillar` | idem |
| (0, -1) | `enemy.ogre2` | replaced on a band floor by `LevelRules.guardian_for(band)`: `enemy.ogre2` (band top <= 11), `enemy.troll` (<= 33), `enemy.hill_giant` (beyond), level = band top + `guardian_offset` (0), rank STRONG |

Footprint 3 x 2 inside an interior inset by 1, so the room must be at least 5 x 4 (73 % of non-entrance rooms on the
28 x 28 prototype, `docs/port_spec/dungeon_ai.md` §4.12). It is the only `StructureDef` in DD.

### 2.10 Levels and bands (`scripts/core/levels/floor_bands.gd`, `level_rules.gd`, `levels.gd`, `monster_levels.gd`;
`data/levels/levels_rules.tres`)

| Item | Value / formula |
|---|---|
| Band | `Vector2i(lowest, highest)`; `NONE = (0, 0)` |
| Floor band | `config.floor_bands[clamp(f, 0, size - 1)]` |
| Random-run bands | party level + (-3, +1), (-1, +3), never below 1 |
| Abyss band (dropped, but the "keeps growing" formula) | floors 1..9 = the ladder; deeper: `bands[7] + abyss_per_floor x (n - 8)` with `abyss_per_floor` = **2** (floor 10: 46-50, floor 20: 66-70) |
| Kind fits band | `level_min <= band.y and level_max >= band.x` |
| Table covers band | one of its MINION or STANDARD kinds fits |
| Spawn level | `next_int(max(level_min, band.x), min(level_max, band.y) + 1)` (no draw for one level) |
| Strong share by band top | anchors (5, 0) (11, 0.08) (21, 0.25) (30, 0.22) (41, 0.15) (46, 0.12), linear between, flat outside |
| Elite share by band top | (11, 0) (21, 0.03) (30, 0.06) (33, 0.08) (41, 0.10) (46, 0.12) |
| Rank factors HP / damage / reward | minion 0.4 / 0.7 / 0.3, standard 1 / 1 / 1, strong 2 / 1.2 / 2, elite 6 / 3 / 5, boss 15 / 3.2 / 20 |
| Kill XP | `6 x 1.06^(level - 1) x rank_reward`; -20 % a level beyond 5 below the party; 0 from 10 below |
| Gold drop | `7.5 x 1.045^(level - 1) x rank_reward` (monsters drop only gold) |
| Gear quality of chests and wares | `band.x / gear.quality_step` (`ItemQuality.for_band`) |
| Champion level (dropped feature) | band top + 12 |

### 2.11 Encounters (`scripts/core/encounters/`, `data/encounters/`)

| Field (`encounters_rules.tres`) | Value |
|---|---|
| `chance` | 0.25 per floor |
| `kinds` | prisoner, merchant, fountain, altar (each `weight` 1.0) |
| `merchant_wares` | 3 (no repeats, rarity pick over `MarketRules.goods_pool` with the run's rarity weights 45/35/17/3/0, then properties, then band quality) |
| `merchant_percent` | 125 (price = `max(1, (value x 125 + 50) / 100)`) |
| `altar_weights` | (0, 0, 17, 3, 0) over the default biome's chest pool, gear only |
| `altar_rare_percent` / `altar_epic_percent` | 30 / 50 (price = `max(1, ceil(maxHP x pct / 100))`, refused if HP <= price) |
| `curse` | `cond.cursed`: max 3 stacks, no decay, -2 Attack per stack |
| `grateful_max` | 3 (guild, dropped) |

`EncounterDef` fields: `kind`, `weight`, `template` (the prop), `title`, `story`, `discovery`, `act_label`,
`used_line`. The rolled `Encounter` holds `room`, `cell`, wares + prices + sold flags, the altar offer + HP percent,
`used`, `discovered`.

### 2.12 Dressing (`scripts/core/dungeon/dressing.gd`, 294 lines)

| Constant | Value |
|---|---|
| `KIND_TAG` | `&"decoration"` (each decoration has its own `EntityKindDef` `kind.deco_<name>`) |
| `COLONNADE_SIDE` | 5 (room's least side for pillars) |
| `COLONNADE_CHANCE` | 0.5 |
| `CLUMP_LEAST` / `CLUMP_MOST` | 1 / 3 extra props grown from a seed |
| Decoration catalogue | 128 rows in `tools/content/tables/decorations.tsv` (`deco.<name>`, `sight` yes/no, the biomes it joins); 67 tall |

Decoration lists per biome run from 3 to 19 props; the arena has none. Each decoration is an `EntityTemplate` with
`faction` NEUTRAL, `can_move` false, `pushable` false, `blocks_movement` true, `blocks_sight` per row, no stats.

### 2.13 Traps (`scripts/core/traps/`, `data/traps/`)

| Rule (`traps_rules.tres`) | Value |
|---|---|
| `spot_range` | 2 (Chebyshev, in LOS, sneaking only) |
| `spawn_steps` | 4 (fewest walking steps from the spawn) |
| `area_basis` | 1600 (40 x 40) |
| Kinds (weight) | blade (3): 25 % max HP true damage; net (2): Entangled 2; dart (2): Poisoned 3; teleport (1): pair >= 15 steps; alarm (2): noise 12 |

### 2.14 Boss lair, themes, hazards (`scripts/core/levels/boss_lair.gd`, `boss_theme.gd`, `hazards.gd`, `hazard.gd`)

| Item | Value |
|---|---|
| Lair size | 19 x 24 (`WIDTH`, `HEIGHT`) |
| Arena | `Rect2i(1, 1, 17, 13)` (room 1), boss on its centre (9, 7) |
| Safe room | `Rect2i(11, 19, 5, 4)` (room 0), spawn on its centre, exit door east of it |
| Gate / corridor | (9, 14); 8 cells down, east, down; the corridor is no room |
| Stairs (Abyss boss floors only) | (9, 2), behind the boss |
| First sight | `BossLair.reveal`: every floor cell and every wall bordering one marked explored |
| Themes (12, `data/levels/boss_theme_*.tres`) | biome + aura colour + summon, by kind then family: undead -> Crypt + Raise Skeletons (aura 0.56, 1, 0.72); dragons -> Volcano + Summon Drakes; giants -> Depths + Summon Golem; holy -> Marble Halls + Call Angels; fungi -> Slime Pits + Summon Spores; hydras -> Swamp + Summon Snakes; demons -> Pandemonium + Summon Demon; Gehenna, Cocytus (+ Summon Ice Beast, aura 0.55, 0.85, 1), Dis, Tartarus, Starless Halls (Zot biome) for named uniques |
| Hazard (`HazardEffect`) | `rounds` 4, `damage` 8 x caster's damage factors, element; Hellfire: range 6, LOS, cooldown 5 |
| Hazard rules | a non-blocking NEUTRAL prop per walkable cell of the area; burns hostiles of the caster's faction that **start a turn** on it; a re-cast refreshes `rounds_left = max(old, new)`; removed at round end when 0; no RNG |

### 2.15 Random streams (`scripts/core/util/seed_service.gd`, `seeded_rng.gd`, `weighted.gd`)

- `SeededRng` = xorshift32 (13, 17, 5); `next_int` by modulo (no draw for an empty range); `chance(p)` draws only for
  0 < p < 1; `pick_weighted` = one draw, strict cumulative comparison, uniform when the total is <= 0.
- Stream seed = FNV-1a 32 over (run seed, stream name). Every call returns a **fresh** stream, so each pipeline step
  owns its draws and adding a step never shifts another.

| Stream | Drawn by |
|---|---|
| `generation:<f>` | BSP layout; with bands also the floor's default biome (after the layout) |
| `biome` / `biome.s<n>` | default biome without bands / an Abyss stretch's |
| `biome.f<f>.r<i>` | room i's override roll and pick |
| `spawn:<f>` | structures, enemy count, enemy cells, kinds and levels, chest cells; on a lair the boss |
| `loot:<f>` / `props:<f>` / `quality:<f>` | chest items / their properties / gear quality, in spawn order |
| `encounter:<f>` | the encounter roll, room, offer |
| `champion:<f>` | champion room (dropped) |
| `dressing:<f>` | decorations |
| `trap:<f>` | traps |
| `combat`, `dodge`, `box` | run-wide, outside generation |

### 2.16 Terrain drawing (`scripts/view/terrain_view.gd`, `dungeon_view.gd`, `entity_view.gd`)

| Item | Value |
|---|---|
| Cell size | **32 px** DCSS tiles at 1:1 in a 960 x 540 logical canvas (T3); BE uses 128 x 128 |
| Draw method | one canvas item, draw commands grouped by texture, rebuilt once per floor (not a `TileMapLayer`: DCSS art is hundreds of single PNGs) |
| Variant pick | pure cell hash (`cell_hash`: multiply-xorshift, 31-bit), never an RNG stream (P5, T4) |
| `MAIN_VARIANT_SHARE` | 50 % of cells take the first (main) variant, the rest share evenly |
| `MAIN_FAMILY_SHARE` | 80 % main family when `floor_main` / `wall_main` > 0 |
| `MARK_SHARE` | 5 % of cells wear a mark overlay (hash of the cell + (7919, 104729)) |
| Walls | full-cell wall tiles per variant; **no autotiling** (the DCSS wall shadows are unused because they need it) |
| Overrides | `DungeonFloor.tile_overrides: Dictionary[Vector2i, Texture2D]` (picture only) |
| Tint | `%BiomeTint` `CanvasModulate` = default biome's `ambient_tint`; overlays and HUD are not tinted |
| Entity z order | feature 0, trap 0, corpse 1, pile 2, prop 3, actor 4, hero 5, lunging 6 (`EntityView.Z_*`) |
| Tall sprites | a kind with `tall_top` / `tall_bottom` draws its top half over the cell above (`%Head` at (0, -32), z +2); only Abyss bosses use it. BE's sprites are all 128 x 128 single cells, so this is not needed |
| Fog | `FogView`: unexplored cells black, explored-but-not-visible cells dimmed (a remembered prop out of sight draws at about 44 % of its lit brightness, the walls around it at 43 %; `docs/status/rooms_traps.md`) |

### 2.17 DyingHero comparison (the distance rule BE wants; `DH:Assets/Scripts/Map/Generators/MapGeneratorClassic.cs`)

DH's map is **21 x 21** (`_mapLimitsX/Y` -10..10) with the player at (0, 0). Placement order: boss, obstacles, items,
strong, weak, average enemies. Its "distance" is **per axis and ANDed** (`GetPositionsBetweenRange`: `abs(x) >= min.x
and abs(y) >= min.y`), so a minimum of (3, 3) means the four corner quadrants only (it excludes the plus-shaped band
through the centre).

| DH setting (the Lich, Dragon and ArmoredLizard generator assets equal `ClassicGenerator.asset` except for one `_requiredBosses` entry) | Value |
|---|---|
| Boss | 1, at `abs(x) >= 3 and abs(y) >= 3` |
| Obstacles | 1 to 5 per row (`Random.Range(1, 6)`), rows -9..8 except 0, columns except 0 |
| Items | 30, within `abs(x) <= 7 and abs(y) <= 7` |
| Strong enemies | 30, at `abs(x) >= 3 and abs(y) >= 3` |
| Weak enemies | 140, at `abs(x) >= 1 and abs(y) >= 1` (everywhere but the centre row and column) |
| Average enemies | 40, anywhere (minimum (0, 0)) |

So DH fills about two cells in three (**est.**: about 290 placements on 441 cells), while a DD floor holds about one
enemy per 40 to 80 walkable cells. `DH:Assets/ScriptableObjects/MapGenerators/LichGenerator.asset`,
`DragonGenerator.asset` and `ArmoredLizardGenerator.asset` already hint at per-boss generators, but differ only in the
required boss.

---

## 3. Code map

### 3.1 The pipeline (`FloorBuilder.build`, `scripts/core/dungeon/floor_builder.gd`, 413 lines)

1. `BspGenerator.generate` on `generation:<f>` -> `RawMap`.
2. `_make_floor`: terrain bytes from `TerrainDef.walkable`, rooms, spawn, exit -> `DungeonFloor`.
3. `_default_biome` -> `dfloor.biomes[0]` (every cell's `biome_index` 0).
4. `_stamp_room_biomes` (per room stream).
5. `goal_cell` -> stairs or hoard flags.
6. `Spawner.populate` on `spawn:<f>` (+ `loot:<f>`, `props:<f>`): structures, enemies, chests.
7. Abyss / AT25 health scaling (dropped).
8. `Spawner.spawn_on` for stairs, exit, hoard, stash.
9. `EncounterRoll.roll` + `place` on `encounter:<f>`.
10. `ChampionRoll.roll` + `place` on `champion:<f>` (dropped).
11. `Dressing.place` on `dressing:<f>`.
12. `TrapRoll.place` on `trap:<f>`.

Boss floors short-circuit to `FloorBuilder.build_lair` (`BossLair.make_floor`, `Bosses.open_room`, `Bosses.populate`,
the theme's biome on `biomes[0]`, stairs on Abyss boss floors, exit). `RunSession.start()` then builds the player on
`current_floor.spawn` (`scripts/core/run/run_session.gd` line ~342) and computes the FOV.

### 3.2 Files

| File | Lines / bytes | Role | Depends on | Port verdict |
|---|---|---|---|---|
| `scripts/core/dungeon/floor_builder.gd` | 413 / 23.4 KB | the per-floor pipeline, goal and stash cells, biome draws | RunSession, BspGenerator, Spawner, Bosses, BossLair, EncounterRoll, ChampionRoll, Dressing, TrapRoll, FloorBands, AbyssOps | **adapt** into a `WorldBuilder` with the same "one stream per step" shape |
| `scripts/core/dungeon/bsp_generator.gd` | 148 / 7.4 KB | BSP layout | GeneratorConfig, SeededRng, RawMap, Dir8 | drop for the overworld (optional: carve walled ruins inside a region) |
| `scripts/core/dungeon/raw_map.gd` | 65 / 2.7 KB | generator output | - | adapt (world generator output) |
| `scripts/core/dungeon/dungeon_floor.gd` | 249 / 11.3 KB | terrain, `biome_index` + `biomes`, rooms, landmarks, occupancy, explored / visible, `tile_overrides`, `carve`, all cell rules | Occupancy, BiomeDef, Dir8 | **reuse** (rename `WorldMap`; drop stairs / hoard / champion fields) |
| `scripts/core/dungeon/occupancy.gd` | 179 / 5.9 KB | entities per cell, blockers, features, interactables | Entity | **reuse as-is** |
| `scripts/core/dungeon/entity_factory.gd` | 159 / 8.1 KB | the one spawn / despawn path | Entity components, MonsterLevels, TurnSystem, recorder | **reuse** |
| `scripts/core/dungeon/spawner.gd` | 519 / 28.6 KB | structures, enemies, chests; `spawn_on`, `roll_loot`, `is_choke`, `is_reserved`, `table_at`, `fitting`, `roll_quality` | FloorBands, LevelRules, RarityPick, ItemForge, ItemQuality, AbyssDepth, WeekendSize | **adapt** (keep helpers as-is; rewrite the population loop for regions, rings, packs) |
| `scripts/core/dungeon/dressing.gd` | 294 / 12.8 KB | decorations: count, scatter / clumps / colonnade, doorway and connectivity rules | Spawner, BiomeDef | **adapt** (clumps -> forests and rock fields on open ground) |
| `scripts/core/defs/biome_def.gd`, `biome_entry.gd`, `biome_tiles.gd` | 33 + 29 + 37 lines | biome data | SpawnTable, EntityTemplate | **reuse + extend** |
| `scripts/core/defs/spawn_table.gd`, `spawn_entry.gd` | 21 + 10 lines | spawn data | EntityTemplate, StructureEntry | **reuse + extend** |
| `scripts/core/defs/structure_def.gd`, `structure_cell.gd`, `structure_entry.gd` | 8 + 10 + 10 lines | multi-cell set pieces | EntityTemplate | **reuse** |
| `scripts/core/defs/terrain_def.gd` | 10 lines | walkable / blocks_sight | - | adapt (per-cell terrain ids if BE wants water etc.) |
| `scripts/core/defs/generator_config.gd` | 16 lines | BSP params | - | drop / replace by `WorldGenConfig` |
| `scripts/core/defs/dungeon_run_config.gd` | 67 lines | run type: generator, terrain, biome lists, floors, templates, bands | many | adapt into `WorldConfig` / per-boss `BossMapRules` |
| `scripts/core/levels/floor_bands.gd` | 228 / 11.6 KB | bands, `covers`, `covering`, `weighted`, `shares`, `overlap`, `raise_of` | LevelRules, Levels | **reuse** if BE keeps DD's monster levels (band per ring instead of per floor) |
| `scripts/core/levels/level_rules.gd`, `levels.gd`, `monster_levels.gd` | 173 + 146 + 210 lines | level numbers and formulas | ReferenceHero, GameConfig | see `dd_enemy_ai.md` / `dd_stats_progression.md` |
| `scripts/core/levels/hazards.gd`, `hazard.gd`, `scripts/core/skills/effects/hazard_effect.gd` | 104 + 21 lines + effect | damaging ground | EntityFactory, DamageService | **reuse** |
| `scripts/core/levels/boss_lair.gd`, `boss_theme.gd`, `boss_room.gd`, `bosses.gd`, `boss_rules.gd` | 88 + 33 + ... + 476 lines | boss floor layout, theme, room, spawn, hoard | Champions, Spawner | adapt theme into BE's per-boss map rules; lair optional (see 5) |
| `scripts/core/encounters/encounter_roll.gd`, `encounters.gd`, `encounter.gd`, `encounter_def.gd`, `encounter_rules.gd`, `encounter_records.gd` | 223 + 265 + 61 + 23 + 46 + ... lines | POI roll, placement, acts, window data | Guild, Market, RarityPick, ItemForge, ItemPiles, Stealth, codex / feats lines | **adapt**: merchant -> trader, fountain -> fountain, prisoner -> NPC pattern; drop records |
| `scripts/core/turns/actions/encounter_action.gd` | - | the 1-turn act after a bump | Encounters | adapt (generic "POI act") |
| `scripts/core/traps/*.gd` | 6 files, about 33 KB | trap roll, firing, spotting | Stealth (spotting), EnemyBrain | optional (visible hazards) |
| `scripts/core/champions/champion_roll.gd` etc. | 6 files, 40 KB | sealed champion rooms behind wall doors | ChampionRules, SpawnTable | drop the room; powers are reusable for elites (`dd_enemy_ai.md` §2.8) |
| `scripts/core/colosseum/arena_layout.gd` | - | ASCII-rows layout parser (`#` wall, `=` gate, `o` column, `@` hero, `e` enemy) | ArenaDef | reusable idea for hand-authored set pieces |
| `scripts/core/util/seed_service.gd`, `seeded_rng.gd`, `weighted.gd` | 116 lines, 4.1 KB, 2.2 KB | named streams, xorshift32, weighted pick | - | **reuse as-is** |
| `scripts/core/util/fov.gd`, `line_of_sight.gd`, `pathfinder.gd`, `dir8.gd` | - | FOV, LOS, A*, directions | DungeonFloor | reuse; A* needs windowing for a big map (5.7) |
| `scripts/view/terrain_view.gd` | 192 / 8.0 KB | terrain drawing | BiomeTiles, DungeonFloor | adapt (128 px, region tints, transitions) |
| `scripts/view/dungeon_view.gd` | 50.6 KB | world root: terrain, blood, entities, fog, tint, light, camera | many | adapt (another reader's scope) |
| `scripts/ui/hud/map_painter.gd`, `minimap.gd`, `scripts/ui/windows/map_overlay.gd` | 5.8 + 10.4 + 18.5 KB | minimap / map rules | RunSession | adapt (POI memory, objective highlights) |
| `scripts/core/run/run_queries.gd` `describe_cell` | - | cell tooltip facts incl. biome name | DungeonFloor | reuse |

### 3.3 Data folders

- `data/dungeon/`: 30 `biome_*.tres`, 30 `tiles_*.tres`, 26 `spawns_*.tres`, `structure_shrine.tres`,
  `terrain_floor.tres`, `terrain_wall.tres`, `generator_bsp.tres`, `generator_bsp_large.tres`.
- `data/config/dungeon_basicruins.tres`, `dungeon_abyss.tres`, `dungeon_colosseum.tres`.
- `data/entities/`: `prop_chest`, `prop_hoard`, `prop_pillar`, `prop_fountain`, `prop_merchant`, `prop_altar`,
  `prop_prisoner`, `prop_trap_*` (5), `prop_hazard_hellfire`, `prop_stairs`, `prop_exit`, `prop_stash`, `prop_pile`,
  `prop_champion_door`; 128 `deco_*.tres` (+ `kind_deco_*.tres`); 533 `enemy_*.tres`.
- `data/encounters/` (4 defs + rules), `data/traps/` (5 kinds + rules), `data/levels/` (`levels_rules.tres`,
  `levels_bosses.tres`, 12 `boss_theme_*.tres`).
- Generated from TSV by `tools/content/build_tables.gd`: `tools/content/tables/biomes.tsv`, `decorations.tsv`,
  `families.tsv`, `enemies.tsv` (+ `tables_spawns.gd` for the spawn tables). The "edit a row, regenerate the .tres"
  workflow (`tools/content/tables/README.md`) is a good pattern for BE's content.

### 3.4 Tests worth porting as specifications

`tests/test_dungeon_gen.gd` (BSP golden layouts), `test_dungeon_floor.gd` (spawner draw order, placement), `test_biomes.gd`,
`test_dressing.gd` (no free cell sealed over 80 floors; shares per tier), `test_encounters_core.gd` (placement over 320
floors), `test_traps_core.gd`, `test_hordes_tables.gd` (tables and shares), `test_levels_bosses.gd`,
`test_terrain_prints.gd`. The "no sealed cell, every feature reachable" property tests are the most valuable to keep.

---

## 4. Coupling to dropped features (and how to cut it)

| Coupling | Where | Dropped feature | How to cut |
|---|---|---|---|
| Floors, stairs, descent, hoard on the last floor, goal room | `FloorBuilder.build` (`has_stairs`, `has_hoard`, `stairs_template`, `hoard_template`, `floor_count`), `DungeonFloor.stairs/has_stairs/hoard_cell/has_hoard`, `Spawner.is_reserved` | multiple floors | one map: remove the fields; keep `goal_cell` as a generic "farthest reachable cell" helper (boss placement) |
| Exit door beside the spawn | `config.exit_template`, `DungeonFloor.exit`, `RawMap.exit`, `is_reserved` | leaving runs / saves | remove; keep the spawn's Chebyshev-1 reservation |
| Stash chest on floor 0 | `stash_template`, `stash_cell` | shared stash / profiles | remove; `stash_cell`'s ring search is a reusable "nearest free cell" helper |
| Weekend extra enemies, chests, hoard rolls | `Spawner.populate(weekend)`, `FloorBuilder` | weekend dailies | delete the parameter |
| Abyss depth, scaling, stretch biome streams, `min_floor` deep biomes, Abyss boss floors | `run.abyss_depth`, `_scale_enemies`, `AbyssOps`, `_biome_stream`, `FloorBands.abyss_band`, `raise_of`, `Bosses.abyss_*` | the Abyss | delete; keep the *idea* of `min_floor` (biomes gated by distance) and `abyss_per_floor` (+2 levels per step) |
| Daily seeds, `daily_biome`, menu-hall preview, Unity parity pins | `FloorBuilder.daily_biome`, golden tests, `SeedService` comments | daily seeded dungeons | keep seeds for debugging / "seeded run" but drop parity constraints |
| Party bands, party level | `FloorBands.follows_party`, `party_bands`, `MonsterLevels.party_level` (guild members) | party members | use the hero's level only |
| Encounter prisoner | `EncounterRoll._roll_prisoner`, `Encounters._free`, `EncounterRecords`, `GameConfig.guild`, bodies, names, `RunSession.freed` | guild | remove the kind; reuse its prop + window + act pattern for NPCs |
| Merchant goods = Market goods pool | `kinds_for` needs `run.game.market.goods_pool` | market | give traders their own goods pool resource |
| Encounter act side effects | `Encounters._take` (codex and feat lines), `Stealth.note_action` (noise of an act), `encounter_log` / run result lines | library / codex, feats, stealth, run summary | drop the lines |
| Champion rooms | `ChampionRoll`, `DungeonFloor.champion`, `carve`, `prop_champion_door` | champion rooms | drop the room; powers can make elites |
| Boss = weekend floor 9 or Abyss floor | `Bosses.level_of`, `boss_floor`, `daily_boss_floor`, `BossLair`, `wears_powers` (hero level > 50), boss bouts | weekend, Abyss, Colosseum | BE's boss lives on the open map in its region; keep theme, kit, hazard; see `dd_enemy_ai.md` §5 |
| Traps found by sneaking | `Traps.spot` from `RunSession.update_fov`, `spot_range`, lurking trap props | stealth | make traps visible hazards or drop them |
| Colosseum arenas | `ArenaBuilder`, `ArenaLayout`, `biome.arena` | colosseum | drop; reuse the ASCII layout idea |
| Shrine guardians by band | `LevelRules.guardian_for`, `guardian_tops` | (none: daily ladder) | map to BE's ring bands |
| `spawn_scale` = 2 because floors doubled | `DungeonRunConfig.spawn_scale` | (none) | replace by density per ring / region |

---

## 5. Recommendations for Boss Extermination

### 5.1 Reuse as-is

1. **Named, independent random streams** (`SeedService`, `SeededRng`, `Weighted.pick_entry`): one fresh stream per
   generation step (`terrain`, `regions`, `obstacles`, `pois`, `spawn`, `loot`, `boss`, `director`...). A seed then
   reproduces a world exactly (bug reports, a "seed" field on the Random boss option), and adding a step never
   reshuffles the others. Unity-parity details (xorshift quirks, golden checksums) need not be kept.
2. **`Occupancy` + `EntityFactory`**: several entities per cell, blockers, interactables, features; one spawn and one
   despawn path. Works unchanged for a large map.
3. **The free-cell and corner rules** (`DungeonFloor.is_free`, `corner_ok`, G13, G17) and the per-cell
   `biome_index` + `biomes[]` array: DD already stores a biome per cell; `Spawner.table_at(cell)` already draws each
   creature from the table of the biome under it. This **is** BE's "biome regions override spawn pools", minus the
   region shapes.
4. **`Spawner.is_choke`** as the acceptance test for every blocking thing placed on open ground (trees, rocks,
   chests, structures, immobile monsters, POI props): placing a never-moving blocker on a non-choke cell provably keeps
   every remaining walkable cell connected (the ring's single run of passable neighbours stays connected by
   orthogonal steps, so the corner rule cannot break it). It is local and O(1), so it scales to a big map where a
   global flood fill per placement would not. Keep `_drop_spoiled_cells` / `_access_cells` so a chest, fountain or
   NPC is never boxed in, and keep DD's property tests ("no free cell sealed, every interactable reachable").
5. **`Spawner.spawn_on`**: loot rolled at spawn, item properties, quality and level options in one call; usable at
   run time by a world director (Lich King's undead, tentacles).
6. **Chest rules**: `prop.chest` (1 roll, +10 XP, rarity weights 45/35/17/3/0, bump to open), never on narrow passages
   or chokepoints (`dd_items.md` for contents).
7. **`Hazards` / `HazardEffect`**: timed damaging ground owned by a caster's faction; fits the Lich's frost, the
   lizard's "cold presence" as a ring of frost cells, the dragon's burning trails, corruption pools.
8. **Placement helpers**: `FloorBuilder._ring` / `stash_cell` ("nearest free cell around X"), `EncounterRoll.
   placement_cell`, `FloorBuilder.goal_cell` (BFS farthest reachable cell: boss lair site), `DungeonFloor.is_corridor`
   (on open ground it flags 1-wide gaps between obstacles, so chests and immobile monsters never plug them).
9. **Terrain hashing** (`TerrainView.cell_hash`, `variant_index`, `family_variant_index`, `mark_index`): stable visual
   variety (50 % main tile, 80 % main family, 5 % marks) without touching gameplay RNG.
10. **FOV + explored memory** (`Fov.compute`, `DungeonFloor.apply_view`, `explored`, `visible`): the base of BE's
    "world map revealed as you explore".

### 5.2 Adapt

1. **`FloorBuilder` -> `WorldBuilder`.** Keep its shape (an ordered list of steps, each on its own stream, each step
   only adding entities so earlier ones never move) and its "registration order = spawn order" discipline. Replace the
   steps (5.5).
2. **Rooms -> clearings.** Most DD placement code is room-based (structures per room, decorations per room, the
   encounter's room, traps on room lanes, "no enemies in room 0"). Cheapest adaptation: the world generator still
   emits a `rooms` list, but of **clearings / sites** (rectangles around POIs, camps, ruins, the boss lair), with
   **room 0 = the central spawn clearing**. Then "no hostile in room 0" becomes BE's safe start zone for free,
   `Dressing` furnishes clearings, `EncounterRoll.placement_cell` places a POI at a clearing's centre, and open ground
   outside clearings is handled by new obstacle and spawn passes.
3. **Biomes as regions.** Keep `BiomeDef`, `BiomeTiles`, `SpawnTable` and the per-cell `biome_index`; replace the
   per-room stamping by a region generator (5.5 step 2). Add to `BiomeDef`: a creature density per 100 cells (DD's
   count comes only from the default table), allowed POI kinds and their weights (traders or NPCs banned in a biome),
   a ring range (`min_ring`/`max_ring`, the generalisation of `BiomeEntry.min_floor`), obstacle list + clutter + layout
   for open ground, an `exclusive_boss` flag, ambience/music ids. Keep `ambient_tint` but blend it by the region the
   player stands in (DD tints the whole world by the floor's one default biome).
4. **Difficulty by distance.** Replace "band of floor f" by "band of cell c": `ring = floor(distance(c, centre) /
   ring_width)` (Chebyshev or octile, not DH's per-axis AND), `band = bands[min(ring, last)]` from a table in a
   `WorldRules` resource, or a formula like the Abyss's `+abyss_per_floor` levels per ring. Then `FloorBands.weighted`
   (strong and elite shares by band top), `FloorBands.overlap` (level draw) and `ItemQuality.for_band` (chest quality)
   work per cell. Code change: `Spawner._choices` caches picks per table; key the cache by (table, band). Keep 5-level
   bands so a ring has a little level spread, as DD does.
5. **Spawn tables.** Add to `SpawnEntry`: `pack_min` / `pack_max` (DD spawns singles only; BE's packs need a group
   placer: the leader on a drawn cell, followers on free cells within 2 to 3 rings, all of one entry or of a
   `pack_table`), `max_per_map`, and the creature's disposition (hostile / passive / timid / skittish, see
   `dd_enemy_ai.md` §5.4). Keep the tier-share weighting idea (T1 35, T2 45, T3 13, T4 5, T5 1.5, T6 0.5) for tables
   built from families.
6. **Encounters -> points of interest.**
   - Merchant -> **trader**: keep the prop + window + 1-turn act + "discovery line" pattern, `RarityPick` over a goods
     pool, properties, band quality and `price_of` (125 %). New: a `TraderDef` (own goods pool, ware count, price
     percent, maybe restock every N turns and selling back at `MarketRules.sell_percent` 40, a dropped-but-reusable
     formula noted in `dd_items.md`).
   - Cursed fountain -> **healing fountain**: keep "refill HP and mana in full"; drop the curse; decide single use
     (dry look already exists: `open_texture`) or a cooldown in turns.
   - Blood altar -> optional POI ("pay HP for a Rare/Epic item", 30 % / 50 %).
   - Prisoner -> **quest NPC** shell: a NEUTRAL, blocking, unhurtable prop whose window offers an act; the quest
     logic itself is new (another reader's topic).
   - Encounter rate (one 25 % roll per floor) becomes counts per ring or region (e.g. at least one fountain per ring
     quadrant), with minimum spacing between POIs of one kind.
7. **Structures.** Keep `StructureDef` / `StructureCell` (offset + template, null = reserved) for every set piece:
   the guarded shrine, trader camps, NPC camps, ruins, and each boss's **required structures**. Replace "origin inside
   a room interior inset by 1" by "footprint + a 1-cell margin all open and not choke" on open ground, which gives the
   same never-blocks guarantee. Optionally parse hand-drawn ASCII layouts (the Colosseum's `ArenaLayout` legend,
   `DungeonFloor.from_text`) so designers can draw lairs and camps.
8. **Dressing -> obstacles.** DD's clutter share and layouts map directly: CLUMPS = forests and boulder fields, SCATTER
   = lone rocks, COLONNADE = ruined colonnades in clearings. On open ground, accept a cell only when it is not a choke
   (5.1.4) instead of `keeps_room_open` (whose flood fill is per room). Tall (sight-blocking) vs low obstacles keep their
   cover / funnel roles.
9. **Boss theme -> per-boss map rules.** `BossTheme` (biome + aura colour + summon) is the seed of a `BossMapRules`
   resource: exclusive biome and its region size, chest multiplier, required structures (StructureDefs + counts +
   ring), extra spawn entries injected into regions, a runtime director, the boss's placement (ring, region, "farthest
   reachable cell" via `goal_cell`), and its gate condition (5.6).
10. **Boss lair.** The lair is a separate floor in DD. On BE's map, reuse only its ideas: a clearing of about 17 x 13
    around the boss in its exclusive biome, approached through a bent path so the boss is not seen from afar, and the
    "first sight reveals the lair and shows the banner" rule.
11. **Traps.** Without stealth, hidden traps are only a tax on the player. Either make them visible hazards on paths
    in some biomes (spike fields, bear traps, alarm totems that wake a pack) reusing `TrapDef` effects, or drop them for
    v1.
12. **Map memory.** `MapPainter` forgets chests and shows no POIs out of view; BE needs remembered markers once seen
    (chests until opened, traders, NPCs, fountains, boss structures) and objective highlights (required structures,
    boss region) even before they are seen, per the design.
13. **Terrain drawing.** 128 px cells; BE's own art fits a `TileMapLayer` with an atlas (DD avoided it only because of
    hundreds of single DCSS PNGs). Keep hashed variants and marks. Add biome-to-biome transition tiles or blending, and
    decide whether obstacles are terrain tiles or entities (5.7).

### 5.3 Drop

BSP rooms-and-corridors for the overworld; stairs, exit, hoard, stash, descent, `floor_count`; weekend, Abyss, daily
seeds and Unity parity pins; party bands; champion rooms; Colosseum arenas; the prisoner's guild link and grateful
applicants; trap spotting by sneaking; `spawn_scale`; threat caps (CU5, already retired); room biome overrides by
`room_biome_chance` (regions replace them).

### 5.4 Must be new (nothing in DD covers it)

- An **open-world terrain and region generator** (ground everywhere, impassable features such as cliffs or lakes if
  wanted, biome regions around the centre, distance rings).
- **Per-cell terrain types** if BE wants water, lava or chasms: DD stores walkable yes/no only and treats every
  unwalkable cell as sight-blocking (`TerrainDef.blocks_sight` is never read).
- **Packs / group spawns** and **creature dispositions** (passive, retaliating, timid, skittish; `dd_enemy_ai.md`
  §5.4).
- **POI placer** (Poisson-disc sites with per-kind spacing, per-biome and per-ring rules) and NPC quest givers.
- **Runtime world director**: spawns during play on the corruption clock (Lich King's undead "more and more"; the
  Lovecraftian tentacles), with live caps and "spawn out of the player's view" rules. DD only spawns at build time and
  through summon skills.
- **Conversion** of creatures into variants (illuminated 22 to 26): despawn + spawn the mapped template on the same
  cell, keeping HP share and awareness (no DD equivalent).
- **Monster drop pools**: DD monsters drop gold only (`DeathService._drop_loot` reads `drop_item` / `drop_count`).
  `Spawner.spawn_on` already rolls a template's `loot_pool` into `Entity.loot` at spawn; BE needs the death service to
  drop `Entity.loot` too (small change), plus per-kind food chances.
- **Destructible structures and boss gates**: model a required structure as an immobile `MONSTER`-faction combatant
  (DD has immobile attacking kinds: `enemy.firespitter_statue`, `enemy.chilling_statue`, plants like
  `enemy.briar_patch`), and the boss's invulnerability as resistance >= 1.0 to every element (DD's damage service
  already shows "Immune" at resistance >= 1.0) removed when the last structure dies; or keep the boss unspawned until
  then.
- **Activity radius**: DD gives every brain a turn every round (`scripts/core/turns/scheduler.gd`); a big map with
  hundreds of creatures needs "only creatures within N cells of the player act" (or act cheaply).
- **World-map UI** with fog memory, POI markers and objective highlights.

### 5.5 Proposed BE world pipeline (sketch, each step on its own stream)

1. `terrain`: the map rectangle, its border, optional impassable features (lakes, cliffs) with guaranteed passes.
2. `regions`: the centre disc = a safe "start" biome; rings by distance; sectors (or jittered Voronoi seeds) inside
   each ring get biomes from a weighted list filtered by `min_ring` / `max_ring`; the chosen boss's **exclusive biome**
   takes one sector of the outer ring(s). Write `biome_index` per cell (DD's array).
3. `sites`: Poisson-disc sample of clearing centres with minimum spacing; site 0 = the centre clearing (DD's room 0);
   assign each site a role (trader, NPC, fountain, shrine, chest cache, boss structure, boss lair) from the region's
   POI table and the boss rules; reserve each footprint + margin.
4. `obstacles`: per region, `clutter` x region area of trees / rocks by layout (clumps / scatter), each cell accepted
   only if not a choke, not reserved, not beside an interactable (DD's `Dressing.placeable` minus the room test).
5. `structures`: stamp the sites' `StructureDef`s (POI props, guardians, required boss structures).
6. `spawn`: per region, creature budget = density x region cells (scaled by ring); draw cells outside the safe disc,
   each from the region's table, levels from the cell's ring band, packs around leaders, immobile kinds never on
   narrow passages.
7. `loot`: loose chests per ring / region (x the boss rule's chest multiplier), DD's chest-cell rules; roll loot at
   spawn on `loot` / `props` / `quality` streams in spawn order.
8. `boss`: place the boss (or its dormant lair) at the farthest reachable site of its region (`goal_cell` logic), apply
   its gate.
9. At play: `director` stream for corruption-timed spawns and conversions.
10. View: terrain tiles by region with transitions, hashed variants and marks, per-region tint, world map memory.

### 5.6 The four bosses mapped to DD building blocks

| Boss | Map rule (design brief) | DD blocks to reuse | New |
|---|---|---|---|
| Lich King (dark blue) | spawns more and more undead across the map over time | undead theme (`boss_theme_undead.tres`: Crypt biome, Raise Skeletons, aura 0.56, 1, 0.72), Crypt / Ossuary tiles and decorations (sarcophagi, Yredelemnul altars, wraith statues), undead family tables, `Spawner.spawn_on` | world director on the corruption clock, spawn rate curve, live cap |
| Armored blue lizard | lots of armour, little life, "cold presence" | Cocytus / Ice Caves biomes (tint 0.82, 0.9, 1; ice blocks, ice statues; clutter 0.02 "Bare"), Cocytus theme (Summon Ice Beast, aura 0.55, 0.85, 1), `Hazards` for frost ground | an aura that re-places frost hazards or applies a slow around the boss each turn |
| Lovecraftian purple creature | tentacles spawn on the world and convert nearby creatures into "illuminated" variants | immobile attacking kinds as tentacles, `Hazards` for corruption pools, `tile_overrides` to paint corrupted ground, Pandemonium / Abyss look | runtime tentacle spawner, conversion effect, illuminated variant mapping |
| Red dragon (proposal) | exclusive biome, more chests | Volcano biome (tint 1, 0.86, 0.76; lava floors; dragon statues), dragon theme ("The Dragon's Hoard", Summon Drakes, aura 1, 0.58, 0.22), Hellfire hazard, hoard chest (2 rolls, Legendary weight 1) | chest multiplier in its region, a hoard clearing guarded by drakes, maybe "required structures" = drake eggs / nests |

### 5.7 Performance notes for one large map (read in DD's code)

- **A\***: `Pathfinder.find_path` allocates about six `width x height` packed arrays per call and stops after
  `MAX_EXPLORED` = 4096 expansions. Fine on 1,600 cells; on 10,000 to 65,000 cells with dozens of hunters per round it
  becomes the hot spot. Search inside a window around mover and target, cap chase distance (leash), or use
  `AStarGrid2D`.
- **FOV**: `Fov.compute` allocates a full-map mask every round and `DungeonFloor.apply_view` loops every cell and every
  entity; acceptable at about 10,000 cells, worth a bounding-box update beyond.
- **Turns**: every creature with a brain acts every round; add an activity radius.
- **Generation**: the spawner scans every cell once and removes picks from arrays (O(n) each): fine up to about
  100,000 cells at build time. A per-placement global flood fill is not; `is_choke` is.
- **Obstacles as entities or terrain**: DD's decorations are entities (simple, tooltips work, can be destroyable);
  thousands of them cost occupancy lookups and per-cell "blocked" callbacks in A*. Static obstacles as terrain (with a
  sight-blocking flag) are cheaper; destructible or interactive ones as entities.
- **Cell size**: at 128 px a 1920 x 1080 view shows 15 x 8.4 cells at 1:1, fewer than DD's FOV disc of radius 8 (17
  cells across); camera zoom and FOV radius must be chosen together.

---

## 6. Open design questions

1. **World size and ring layout.** How many cells (DH: 21 x 21 = 441; DD's 6 floors: 6 x 1,600 with about 40 %
   walkable **(est.)**)? How wide is a ring, how many rings, and how does the corruption timer relate to the walking distance
   from the centre to the boss (crossing 48 cells takes at least 48 turns)?
2. **Distance metric**: Chebyshev, octile or Euclidean rings (DH's per-axis AND is a quirk to avoid)? Should rings be
   perfect circles or noisy blobs so the gradient is not obvious?
3. **Level bands per ring**: keep DD's monster levels and 5-level bands, or per-kind fixed stats with a few "tiers" by
   ring? Strong and elite shares by ring (DD: 0 % strong up to band top 5, 25 % at 21; elites from band top 21)?
4. **Region shapes**: sectors around the centre, Voronoi cells, or noise? How many regions per map, how many biomes per
   run, and may one biome appear twice?
5. **Exclusive boss biome**: always in the outermost ring? One sector or several? Is it visible on the world map from
   the start (objective highlight) or discovered?
6. **Safe start**: radius of the hostile-free centre (DD: room 0 + 1 ring; DH: weak monsters anywhere)? Are passive
   creatures allowed there?
7. **Density**: creatures per 100 cells per ring (DD about 1.3 to 2.5 per 100 walkable cells **(est.)**; DH up to
   about 48 per 100 cells: 210 enemy slots on 441 cells)?
   How much of the map is obstacles (DD clutter 2 % to 22 % of room cells)?
8. **Packs**: which kinds come in groups, of what size, and do pack members share awareness?
9. **POI counts and rules**: how many traders, NPCs, fountains and chests per ring or region; minimum spacing; which
   biomes ban which POIs; do traders restock or buy back?
10. **Fountains**: single use (DD's "dry" look) or reusable with a cooldown? Full refill (DD) or a share?
11. **Obstacles**: terrain or entities? Destructible (trees chopped, rocks smashed) or permanent? Do tall ones block
    sight (DD: 67 of 128 do)?
12. **Terrain variety**: water, lava, chasms, roads? Must the player always be able to walk everywhere, or can regions
    be gated (by a boss structure, a bridge)?
13. **Required boss structures**: how many, where (one per ring? inside the boss region?), what they do while alive
    (spawn minions, shield the boss, spread corruption), and whether the boss is absent or invulnerable until they
    fall.
14. **Runtime spawning**: rate curve and live cap for the Lich King's undead and the tentacles; spawn only out of the
    player's view? Do converted creatures keep their HP share?
15. **Traps**: keep visible hazards in some biomes, or none in v1?
16. **Determinism**: seeded worlds (shareable seeds, reproducible bugs) with DD-style named streams, or plain random?
17. **Activity radius**: do far creatures freeze (cheaper, static world) or keep roaming (a living world, costlier)?
18. **World map**: which POIs are remembered once seen, which are shown before discovery (boss objectives?), and does
    the map reveal by FOV only (DD) or by a larger "discovery" radius like WoW's zones?
