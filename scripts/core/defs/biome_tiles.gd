class_name BiomeTiles
extends Resource
## The floor and wall art of a biome, replacing Unity's single-tile TerrainTileBinding (dungeon_ai spec §2.11). Each
## terrain has several DCSS variants, picked per cell by a hash for visuals only (DECISIONS P5, T4).

## Floor variants; the first is the main one.
@export var floor_textures: Array[Texture2D] = []
## Wall variants; the first is the main one.
@export var wall_textures: Array[Texture2D] = []
## Addition (DECISIONS CU30, CU68; ARCHITECTURE §35.3): the walls that shift colour from floor to floor (the Abyss's,
## the Realm of Zot's): [member wall_textures] is a run of sets of this many variants, and floor index f draws set
## f mod the sets' count. 0 = one set (every wall variant on every floor).
@export var wall_set_size: int = 0
## Addition (DECISIONS CU71): a biome that mixes two tile families (the Vaults' grey slabs and limestone) names how
## many of [member floor_textures]' first variants are its main family; the view gives that family
## TerrainView.MAIN_FAMILY_SHARE % of the cells and the other variants the rest. 0 = one family (every variant by
## TerrainView.variant_index, as before).
@export var floor_main: int = 0
## Addition (DECISIONS CU71): the same for [member wall_textures] (only without wall sets).
@export var wall_main: int = 0
## Addition (DECISIONS CU75): marks drawn over a few of the biome's floor cells (sigils, glowing mould): transparent
## overlays, never a tile of their own; TerrainView.mark_index picks the cells by a hash. Empty = none.
@export var floor_marks: Array[Texture2D] = []
## Addition (DECISIONS CU75): the same over a few wall cells (a torch, a banner).
@export var wall_marks: Array[Texture2D] = []


## Addition (DECISIONS CU68): the wall variants floor [param floor_index] (0-based) draws: the whole list, or its set
## of [member wall_set_size] variants for that floor. Presentation only: no draw, the floor's index picks it.
func walls_for(floor_index: int) -> Array[Texture2D]:
	if wall_set_size <= 0 or wall_textures.size() < wall_set_size * 2:
		return wall_textures
	@warning_ignore("integer_division")
	var sets := wall_textures.size() / wall_set_size
	var first := posmod(floor_index, sets) * wall_set_size
	return wall_textures.slice(first, first + wall_set_size)
