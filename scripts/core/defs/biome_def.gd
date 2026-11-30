class_name BiomeDef
extends Definition
## A dungeon region: its art, its spawn table and its ambient tint (dungeon_ai spec §2.8). A run rolls one default
## biome plus per-room overrides, and the tint and the name are finally used (DECISIONS G31: CanvasModulate, the HUD).

## How a room's decorations are laid out (DECISIONS FR3): one at a time, in clumps grown from a seed, or as a
## colonnade (two rows of one tall decoration) and the rest scattered.
enum Layout { SCATTER, CLUMPS, COLONNADE }

## Floor and wall art.
@export var tiles: BiomeTiles
## Enemies, chests and structures of this biome.
@export var spawn_table: SpawnTable
## Ambient tint of the map while this is the floor's default biome.
@export var ambient_tint: Color = Color.WHITE
## Addition (DECISIONS CU30; ARCHITECTURE §35.3): the drawing of the stairs down while this is the floor's default
## biome (the view's only; the stairs stay the run config's template); null = the template's.
@export var stairs_texture: Texture2D
## Addition (DECISIONS CU30): the drawing of the exit door while this is the floor's default biome; null = the
## template's.
@export var exit_texture: Texture2D
## Addition (DECISIONS CU30, CU31; ARCHITECTURE §35.3): the decoration props a room of this biome may take (Dressing,
## the floor builder's last step), in draw order; empty = none.
@export var decorations: Array[EntityTemplate] = []
## Addition (DECISIONS FR2; ARCHITECTURE §37.2): the share of a room's cells that hold a decoration (Dressing.count_for:
## the room's area x this x a factor of 0.5 to 1.5); 0 = none.
@export var clutter: float = 0.0
## Addition (DECISIONS FR3): how a room's decorations are laid out (Dressing).
@export var layout: Layout = Layout.SCATTER

# --- BE phase B0 (GDD §10.4 "BiomeDef additions", §17, §18.6). DD's floors never read them; the world module (B4)
# owns this file from here on. BE's biomes live in data/biomes/ (biome_<id>.tres).

@export_group("BE island")
## BE (GDD §10.3): the biome's weight in each ring's region draw, indexed by ring (0 = R0); 0 = not in that ring.
## Heartland Meadow (1, 2, 0, 0) with R0's "always"; an exclusive biome's are all 0.
@export var ring_weights: PackedFloat32Array = PackedFloat32Array()
## BE (GDD §10.6): how its obstacles are laid out (an Enums.ObstacleLayout value).
@export var obstacle_layout: Enums.ObstacleLayout = Enums.ObstacleLayout.SCATTER
## BE (GDD §10.6): the share of a region's land cells its obstacles target (Meadow 0.06, Woods 0.22...).
@export var obstacle_share: float = 0.0
## BE (GDD §10.4): the obstacle mix TREE / ROCK / BUSH as weights (Meadow 45 / 15 / 40).
@export var obstacle_mix: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
## BE (GDD §10.4): a shape's size in cells (min, max): a SCATTER copse, a CLUMPS grove, a ROWS run.
@export var clump_size: Vector2i = Vector2i(1, 1)
## BE (GDD §10.4): its water bodies per region (ponds, the bog, icy pools).
@export var water_bodies: int = 0
## BE (GDD §10.4): a water body's size in cells (min, max).
@export var water_size: Vector2i = Vector2i(6, 14)
## BE (GDD §10.4, §17): one look per terrain id, indexed by Enums.Terrain (ROCK, GROUND, TREE, BUSH, WATER).
@export var looks: Array[TerrainLook] = []
## BE (GDD §10.4, §10.7): the site kinds (Enums.SiteKind values) it may hold; empty = all. An exclusive biome holds no
## traders, quest givers, fountains, big chests, shrines or quest sites.
@export var allowed_sites: PackedInt32Array = PackedInt32Array()
## BE (GDD §10.3): the boss id whose exclusive biome it is ([code]&"boss.morvath"[/code]); &"" for a shared biome. An
## id, not the BossDef, because the BossDef references its biome.
@export var exclusive_boss: StringName = &""
## BE (GDD §10.3): the nouns its region names draw from (Woods / Wood / Forest / Thicket).
@export var name_nouns: PackedStringArray = PackedStringArray()

@export_group("BE presentation")
## BE (GDD §10.4, §17.9): its ambience loop's id (data/audio/ambience; the game layer resolves it).
@export var ambience: StringName = &""
## BE (GDD §10.4, §17.9): its music bed's id (data/audio/music).
@export var music: StringName = &""
## BE (GDD §17): its footstep cue's id (data/audio/cues).
@export var footsteps: StringName = &""
## BE (GDD §17.7): its weather burst's id (data/fx/bursts); &"" = none.
@export var weather: StringName = &""
@export_group("")


## BE phase B0: true for a boss's exclusive biome.
func is_exclusive() -> bool:
	return exclusive_boss != &""


## BE phase B0: the look of terrain id [param terrain_id] (an Enums.Terrain value), or null when it has none.
func look_of(terrain_id: int) -> TerrainLook:
	if terrain_id < 0 or terrain_id >= looks.size():
		return null
	return looks[terrain_id]
