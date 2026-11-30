class_name TerrainLayers
extends Node2D
## The island's terrain in TileMapLayers (GDD §17.4, §18.8 "Terrain in 4 TileMapLayers"; §18.4 TerrainView →
## TerrainLayers), bottom to top:
## - **Sea**: one seamless deep-water tile repeated over the grid and far beyond it (the camera never clamps, §4.11),
##   with the sea shader's slow brightness wave.
## - **Ground**: each land cell's biome GROUND look (2 variants, the main one on 50 % of the cells, flipped by a cell
##   hash, never rotated), and under the sea cells next to the land (the shore's wobble shows land there).
## - **Blend**: at a region border the neighbour biome's ground through a Bayer dither (TerrainComposer.blend_tile).
## - **Water**: one layer per water look (the sea, each biome's fresh water or bog), a dual grid half a cell off the
##   cells: each tile's 4 corners are the 4 cells it overlaps, its corner-Wang index NW*1 + NE*2 + SW*4 + SE*8 picks
##   one of the 16 shared shore masks, and its bank line takes the land biome's shore colour (the sea adds its foam).
##   The water's edge runs on the cell borders (wobbled up to 7 px by the masks), so water fills its cells.
## - **Obstacles**: TREE, ROCK and BUSH looks (or the cell's tile override: the camp's tent and crates), transparent
##   128-px tiles drawn over the ground.
## The variant and flip of each cell come from a hash of the cell, never an RNG stream (presentation, rule 3), so the
## picture is stable. The layers cull by rendering quadrant (16 × 16 cells each), so only the quadrants on screen
## draw. A biome without BE looks (DD's arena biome of the engine tests) falls back to its BiomeTiles' floor and wall
## textures. Static once built: the island never changes its terrain.

## The share of cells (out of 100) that use a look's main variant (GDD §10.5, §17.4: 50 %).
const MAIN_VARIANT_SHARE := 50
## Addition (DD's DECISIONS CU71): the share of a mixed DD biome's cells that use its main tile family.
const MAIN_FAMILY_SHARE := 80
## Addition (DD's DECISIONS CU75): the share of cells (out of 100) that wear a mark.
const MARK_SHARE := 5
## Addition (DD's DECISIONS CU75): the shift of a cell before its mark's hash.
const MARK_OFFSET := Vector2i(7919, 104729)
## The sea drawn beyond the grid on every side, in cells (more than half the widest view, GDD §4.11).
const SEA_MARGIN := 48
## The flip's hash bit (independent of the variant's low digits).
const FLIP_BIT := 1 << 20
## The sea's texture (GDD §17.4: one seamless deep-water tile).
const SEA_TEXTURE := preload("res://assets/sprites/terrain/sea.png")
## The fallback water look of a land WATER cell whose biome has none.
const FRESH_WATER := preload("res://assets/sprites/terrain/water_fresh.png")
const _SEA_SHADER := preload("res://scripts/view/sea.gdshader")

var _map: WorldMap = null
var _tile_set: TileSet = null
var _sources: Dictionary = {}
var _sea: Sprite2D = null
var _ground: TileMapLayer = null
var _blend: TileMapLayer = null
var _water_root: Node2D = null
var _water: Dictionary = {}
var _obstacles: TileMapLayer = null
var _sea_material: ShaderMaterial = null
var _cells_drawn: int = 0
# The build's per-cell lookups, on the grid grown by one cell each side (row stride _stride): the land biome's index
# in the map's biomes (-1: not land) and the water look's index in _looks (-1: no water).
var _stride: int = 0
var _land := PackedInt32Array()
var _wlook := PackedInt32Array()
var _looks: Array[Texture2D] = []


func _ready() -> void:
	_ensure_nodes()


## Draws every layer of [param map] (a WorldMap; null clears).
func build(map: WorldMap) -> void:
	_ensure_nodes()
	clear()
	_map = map
	if map == null:
		return
	_index_cells(map)
	_place_sea(map)
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			_draw_ground(c)
			_draw_obstacle(c)
	_draw_water(map)
	_draw_blends(map)


## Removes every tile (the sea stays where it was, hidden).
func clear() -> void:
	_ensure_nodes()
	_map = null
	_ground.clear()
	_blend.clear()
	_obstacles.clear()
	for layer: TileMapLayer in _water.values():
		layer.queue_free()
	_water.clear()
	_sources.clear()
	_tile_set = TileSet.new()
	_tile_set.tile_size = Vector2i(Grid.CELL, Grid.CELL)
	_ground.tile_set = _tile_set
	_blend.tile_set = _tile_set
	_obstacles.tile_set = _tile_set
	_sea.visible = false
	_cells_drawn = 0
	_stride = 0
	_land = PackedInt32Array()
	_wlook = PackedInt32Array()
	_looks.clear()


## The ground layer (tests).
func ground_layer() -> TileMapLayer:
	return _ground


## The blend layer (tests).
func blend_layer() -> TileMapLayer:
	return _blend


## The obstacle layer (tests).
func obstacle_layer() -> TileMapLayer:
	return _obstacles


## The water layers, one per water look: {water texture: TileMapLayer} (tests).
func water_layers() -> Dictionary:
	return _water.duplicate()


## The sea drawn under everything (tests, captures).
func sea() -> Sprite2D:
	return _sea


## The number of ground cells drawn (tests).
func cell_count() -> int:
	return _cells_drawn


## The number of distinct tile textures in use (tests).
func texture_count() -> int:
	return _sources.size()


## The texture the ground layer draws on [param cell], or null.
func ground_texture_at(cell: Vector2i) -> Texture2D:
	return _texture_on(_ground, cell)


## Whether the ground of [param cell] is flipped horizontally.
func ground_flipped(cell: Vector2i) -> bool:
	return (_ground.get_cell_alternative_tile(cell) & TileSetAtlasSource.TRANSFORM_FLIP_H) != 0


## The texture the blend layer draws on [param cell], or null.
func blend_texture_at(cell: Vector2i) -> Texture2D:
	return _texture_on(_blend, cell)


## The texture the obstacle layer draws on [param cell], or null.
func obstacle_texture_at(cell: Vector2i) -> Texture2D:
	return _texture_on(_obstacles, cell)


## The texture the water layer of [param look] draws on the dual-grid tile [param corner] (the tile whose NW corner is
## cell [param corner]), or null.
func water_texture_at(look: Texture2D, corner: Vector2i) -> Texture2D:
	var layer: TileMapLayer = _water.get(look)
	return _texture_on(layer, corner) if layer != null else null


## The layer that draws [param cell] by its terrain: &"water" (a WATER cell, the sea included), &"obstacle" (TREE,
## ROCK, BUSH) or &"ground"; &"" off the map or before a build.
func layer_name_at(cell: Vector2i) -> StringName:
	if _map == null or not _map.in_bounds(cell):
		return &""
	if not _map.regions.is_empty() and not _map.is_land(cell):
		return &"water"
	match _map.terrain_at(cell):
		Enums.Terrain.WATER:
			return &"water"
		Enums.Terrain.TREE, Enums.Terrain.ROCK, Enums.Terrain.BUSH:
			return &"obstacle"
	return &"ground"


## The water look (texture) of [param cell]: the sea off the island (and off the grid), its biome's WATER look on a
## land WATER cell, null for any other cell.
func water_look_of(cell: Vector2i) -> Texture2D:
	if _map == null:
		return null
	var i := _lookup(cell)
	if i >= 0:
		return _looks[_wlook[i]] if _wlook[i] >= 0 else null
	return _water_look_computed(cell)


# water_look_of without the build's lookups.
func _water_look_computed(cell: Vector2i) -> Texture2D:
	if _map.regions.size() > 0 and (not _map.in_bounds(cell) or not _map.is_land(cell)):
		return SEA_TEXTURE
	if _map.terrain_at(cell) != Enums.Terrain.WATER:
		return null
	var biome := _biome_of(cell)
	var look := biome.look_of(Enums.Terrain.WATER) if biome != null else null
	if look != null and look.main_texture() != null:
		return look.main_texture()
	return FRESH_WATER


## The corner-Wang index of the dual-grid tile whose NW corner is [param corner], for [param look]: NW*1 + NE*2 +
## SW*4 + SE*8, a bit set when that cell is water of that look.
func water_index(corner: Vector2i, look: Texture2D) -> int:
	var index := 0
	var bit := 1
	for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		if water_look_of(corner + offset) == look:
			index |= bit
		bit <<= 1
	return index


## The blend key of [param cell] (TerrainComposer.SIDE_* and CORNER_* bits) against [param other], the neighbour
## biome it blends with; 0 for none.
func blend_key(cell: Vector2i, other: BiomeDef) -> int:
	if _map == null or other == null:
		return 0
	var own := _biome_of(cell)
	var key := 0
	var sides := [[Vector2i(0, -1), TerrainComposer.SIDE_N], [Vector2i(1, 0), TerrainComposer.SIDE_E],
			[Vector2i(0, 1), TerrainComposer.SIDE_S], [Vector2i(-1, 0), TerrainComposer.SIDE_W]]
	for side: Array in sides:
		if _land_biome(cell + side[0]) == other:
			key |= side[1]
	var corners := [[Vector2i(-1, -1), TerrainComposer.CORNER_NW, TerrainComposer.SIDE_N | TerrainComposer.SIDE_W],
			[Vector2i(1, -1), TerrainComposer.CORNER_NE, TerrainComposer.SIDE_N | TerrainComposer.SIDE_E],
			[Vector2i(-1, 1), TerrainComposer.CORNER_SW, TerrainComposer.SIDE_S | TerrainComposer.SIDE_W],
			[Vector2i(1, 1), TerrainComposer.CORNER_SE, TerrainComposer.SIDE_S | TerrainComposer.SIDE_E]]
	for corner: Array in corners:
		if key & int(corner[2]) == 0 and _land_biome(cell + corner[0]) == other:
			key |= corner[1]
	return key if own != other else 0


## The biome [param cell] blends with: the neighbour biome (8 neighbours, land only) met most often, the first met on a
## tie; null when every land neighbour shares its biome or the cell is not land.
func blend_partner(cell: Vector2i) -> BiomeDef:
	if _map == null or not _map.is_land(cell):
		return null
	var own := _biome_of(cell)
	var counts: Dictionary = {}
	var order: Array[BiomeDef] = []
	for offset: Vector2i in Dir8.ALL8:
		var other := _land_biome(cell + offset)
		if other == null or other == own:
			continue
		if not counts.has(other):
			counts[other] = 0
			order.append(other)
		counts[other] = int(counts[other]) + 1
	var best: BiomeDef = null
	for other: BiomeDef in order:
		if best == null or int(counts[other]) > int(counts[best]):
			best = other
	return best


## The texture variant of [param cell] among [param variant_count] (0 when there is one): a pure hash of the cell. The
## first variant is the main one and takes MAIN_VARIANT_SHARE % of the cells; the others share the rest evenly.
static func variant_index(cell: Vector2i, variant_count: int) -> int:
	if variant_count <= 1:
		return 0
	var mixed := cell_hash(cell)
	if mixed % 100 < MAIN_VARIANT_SHARE:
		return 0
	@warning_ignore("integer_division")
	var rest := mixed / 100
	return 1 + rest % (variant_count - 1)


## DD's mark pick (CU75): the mark [param cell] wears among [param mark_count] (-1: none).
static func mark_index(cell: Vector2i, mark_count: int) -> int:
	if mark_count <= 0:
		return -1
	var mixed := cell_hash(cell + MARK_OFFSET)
	if mixed % 100 >= MARK_SHARE:
		return -1
	@warning_ignore("integer_division")
	var rest := mixed / 100
	return rest % mark_count


## DD's family pick (CU71): the variant of [param cell] among [param variant_count] whose first [param main_count] are
## the main family.
static func family_variant_index(cell: Vector2i, variant_count: int, main_count: int) -> int:
	if main_count <= 0 or main_count >= variant_count:
		return variant_index(cell, variant_count)
	var mixed := cell_hash(cell)
	if mixed % 100 < MAIN_FAMILY_SHARE:
		return variant_index(cell, main_count)
	@warning_ignore("integer_division")
	var rest := mixed / 100
	return main_count + rest % (variant_count - main_count)


## Whether the ground of [param cell] is drawn flipped horizontally (a hash bit, GDD §17.4).
static func flips(cell: Vector2i) -> bool:
	return (cell_hash(cell + MARK_OFFSET * 3) & FLIP_BIT) != 0


## A well-mixed non-negative 31-bit hash of [param cell] (visual only): integer multiply-xorshift steps masked to 32
## bits, identical on every platform and run.
static func cell_hash(cell: Vector2i) -> int:
	var h := (cell.x * 374761393 + cell.y * 668265263 + 1442695041) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return h & 0x7FFFFFFF


func _ensure_nodes() -> void:
	if _ground != null:
		return
	_sea_material = ShaderMaterial.new()
	_sea_material.shader = _SEA_SHADER
	_sea = Sprite2D.new()
	_sea.name = "Sea"
	_sea.texture = SEA_TEXTURE
	_sea.centered = false
	_sea.region_enabled = true
	_sea.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_sea.material = _sea_material
	_sea.visible = false
	add_child(_sea)
	_ground = _new_layer("Ground")
	_blend = _new_layer("Blend")
	_water_root = Node2D.new()
	_water_root.name = "Water"
	_water_root.position = Vector2(Grid.HALF, Grid.HALF)
	add_child(_water_root)
	_obstacles = _new_layer("Obstacles")
	_tile_set = TileSet.new()
	_tile_set.tile_size = Vector2i(Grid.CELL, Grid.CELL)


func _new_layer(layer_name: String) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.collision_enabled = false
	layer.navigation_enabled = false
	layer.occlusion_enabled = false
	layer.rendering_quadrant_size = 16
	add_child(layer)
	return layer


func _place_sea(map: WorldMap) -> void:
	var margin := SEA_MARGIN * Grid.CELL
	_sea.position = Vector2(-margin, -margin)
	_sea.region_rect = Rect2(0.0, 0.0, map.width * Grid.CELL + 2 * margin, map.height * Grid.CELL + 2 * margin)
	_sea.visible = map.regions.size() > 0


# The ground of [param c]: its biome's GROUND look on land (a DD floor's floor or wall tile), the nearest land biome's
# under a sea cell beside the land, nothing far out at sea.
func _draw_ground(c: Vector2i) -> void:
	var biome: BiomeDef = null
	if _map.is_land(c) or _map.regions.is_empty():
		biome = _biome_of(c)
	else:
		for offset: Vector2i in Dir8.ALL8:
			biome = _land_biome(c + offset)
			if biome != null:
				break
	if biome == null:
		return
	var texture: Texture2D = null
	var flip := false
	var look := biome.look_of(Enums.Terrain.GROUND)
	if look != null and not look.textures.is_empty():
		texture = look.textures[variant_index(c, look.textures.size())]
		flip = flips(c)
	elif biome.tiles != null:
		texture = _dd_tile(biome, c)
	if texture == null:
		return
	_put(_ground, c, texture, flip)
	_cells_drawn += 1


# The obstacle of [param c]: its tile override (the camp's tent and crates), else its biome's look for its terrain.
func _draw_obstacle(c: Vector2i) -> void:
	var terrain := _map.terrain_at(c)
	if terrain != Enums.Terrain.TREE and terrain != Enums.Terrain.ROCK and terrain != Enums.Terrain.BUSH:
		return
	var texture: Texture2D = _map.tile_overrides.get(c)
	if texture == null:
		var biome := _biome_of(c)
		var look := biome.look_of(terrain) if biome != null else null
		if look != null and not look.textures.is_empty():
			texture = look.textures[variant_index(c, look.textures.size())]
	if texture != null:
		_put(_obstacles, c, texture, false)


# The water: for each water look, every dual-grid tile with at least one corner of that look.
func _draw_water(map: WorldMap) -> void:
	if map.regions.is_empty():
		return
	for y in range(-1, map.height):
		for x in range(-1, map.width):
			var corner := Vector2i(x, y)
			var looks: Array[Texture2D] = []
			for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var look := water_look_of(corner + offset)
				if look != null and not looks.has(look):
					looks.append(look)
			for look: Texture2D in looks:
				var index := water_index(corner, look)
				if index == 0:
					continue
				if index == 15 and look == SEA_TEXTURE and not _grounded(corner):
					# Open sea: the sea under everything already shows it (but not where a sea cell beside the land has
					# ground drawn under it for the shore's wobble).
					continue
				var tile := TerrainComposer.water_tile(look, index, _shore_of(corner), look == SEA_TEXTURE)
				if tile == null:
					tile = look
				_put(_water_layer(look), corner, tile, false)


# Whether the ground layer draws under any of the four cells of the dual-grid tile [param corner].
func _grounded(corner: Vector2i) -> bool:
	for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		if _ground.get_cell_source_id(corner + offset) != -1:
			return true
	return false


# The blends: every land cell whose neighbours include another biome.
func _draw_blends(map: WorldMap) -> void:
	if map.regions.is_empty():
		return
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			var other := blend_partner(c)
			if other == null:
				continue
			var look := other.look_of(Enums.Terrain.GROUND)
			if look == null or look.main_texture() == null:
				continue
			var key := blend_key(c, other)
			var tile := TerrainComposer.blend_tile(look.main_texture(), key)
			if tile != null:
				_put(_blend, c, tile, false)


# The bank's colour of the dual-grid tile [param corner]: the shore colour of its first land cell's biome.
func _shore_of(corner: Vector2i) -> Color:
	for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var biome := _land_biome(corner + offset)
		if biome != null:
			var look := biome.look_of(Enums.Terrain.WATER)
			if look == null:
				look = biome.look_of(Enums.Terrain.GROUND)
			if look != null:
				return look.shore_color
	return Color(0.2, 0.22, 0.18)


func _water_layer(look: Texture2D) -> TileMapLayer:
	if _water.has(look):
		return _water[look]
	var layer := TileMapLayer.new()
	layer.name = "Water%d" % _water.size()
	layer.collision_enabled = false
	layer.navigation_enabled = false
	layer.occlusion_enabled = false
	layer.rendering_quadrant_size = 16
	layer.tile_set = _tile_set
	if look == SEA_TEXTURE:
		layer.material = _sea_material
	_water_root.add_child(layer)
	_water[look] = layer
	return layer


func _put(layer: TileMapLayer, c: Vector2i, texture: Texture2D, flip: bool) -> void:
	var source := _source_of(texture)
	layer.set_cell(c, source, Vector2i.ZERO, TileSetAtlasSource.TRANSFORM_FLIP_H if flip else 0)


func _source_of(texture: Texture2D) -> int:
	if _sources.has(texture):
		return _sources[texture]
	var atlas := TileSetAtlasSource.new()
	atlas.texture = texture
	var size := Vector2i(texture.get_size())
	atlas.texture_region_size = size
	atlas.create_tile(Vector2i.ZERO)
	var id := _tile_set.add_source(atlas)
	_sources[texture] = id
	return id


func _texture_on(layer: TileMapLayer, cell: Vector2i) -> Texture2D:
	if layer == null or _tile_set == null:
		return null
	var id := layer.get_cell_source_id(cell)
	if id < 0 or not _tile_set.has_source(id):
		return null
	var atlas := _tile_set.get_source(id) as TileSetAtlasSource
	return atlas.texture if atlas != null else null


# The biome drawn on [param c]: its own, else the map's first.
func _biome_of(c: Vector2i) -> BiomeDef:
	var biome := _map.biome_at(c)
	if biome == null and not _map.biomes.is_empty():
		biome = _map.biomes[0]
	return biome


# The biome of [param c] when it is land on the map, else null.
func _land_biome(c: Vector2i) -> BiomeDef:
	if _map == null:
		return null
	var i := _lookup(c)
	if i >= 0:
		return _map.biomes[_land[i]] if _land[i] >= 0 else null
	if not _map.in_bounds(c) or not _map.is_land(c):
		return null
	return _biome_of(c)


# The build's lookups of every cell and of a 1-cell border round the grid.
func _index_cells(map: WorldMap) -> void:
	_stride = map.width + 2
	var count := _stride * (map.height + 2)
	_land.resize(count)
	_wlook.resize(count)
	_looks.clear()
	var look_ids: Dictionary = {}
	for y in range(-1, map.height + 1):
		for x in range(-1, map.width + 1):
			var c := Vector2i(x, y)
			var i := (y + 1) * _stride + (x + 1)
			var land := -1
			if map.in_bounds(c) and map.is_land(c):
				land = map.biome_index_at(c)
				if land < 0 or land >= map.biomes.size() or map.biomes[land] == null:
					land = 0 if not map.biomes.is_empty() else -1
			_land[i] = land
			var look := _water_look_computed(c)
			var id := -1
			if look != null:
				if not look_ids.has(look):
					look_ids[look] = _looks.size()
					_looks.append(look)
				id = look_ids[look]
			_wlook[i] = id


# The index of [param c] in the build's lookups, or -1 outside them (or before a build).
func _lookup(c: Vector2i) -> int:
	if _stride <= 0 or c.x < -1 or c.y < -1 or c.x > _stride - 2:
		return -1
	var i := (c.y + 1) * _stride + (c.x + 1)
	return i if i < _land.size() else -1


# A DD floor's tile (the engine tests' arena): its biome's floor or wall texture by DD's family pick.
func _dd_tile(biome: BiomeDef, c: Vector2i) -> Texture2D:
	var walkable := _map.is_walkable(c)
	# DD's shifting walls draw the floor's own set (BiomeTiles.walls_for).
	var list: Array[Texture2D] = biome.tiles.floor_textures if walkable else biome.tiles.walls_for(_map.index)
	if list.is_empty():
		return null
	var main := biome.tiles.floor_main if walkable else biome.tiles.wall_main
	return list[family_variant_index(c, list.size(), main)]
