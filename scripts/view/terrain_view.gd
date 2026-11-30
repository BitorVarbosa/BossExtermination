class_name TerrainView
extends Node2D
## Draws the walls and floors of one floor from its biomes' BiomeTiles (ARCHITECTURE §9; DECISIONS P5, G31): the variant
## of each cell comes from a hash of the cell, never from an RNG stream, so the picture is stable and the simulation
## untouched (T4). Static once built: a floor never changes its terrain.
##
## Drawing choice: one canvas item with batched draw commands rather than a TileMapLayer. A floor uses a few dozen
## individual DCSS PNGs across up to three biomes; a TileSet would need one atlas source per PNG built at run time,
## while _draw records each tile once (the renderer replays the cached command list every frame, and nothing is
## redrawn until the next build). The commands are grouped by texture so the 2D batcher merges consecutive tiles.

## Pixels per cell (DungeonView.CELL_SIZE).
const CELL := 32
## The share of cells (out of 100) that use a list's first, main variant (content status: the Ruins floor variants
## 5-8 carry faint glyphs, so the main tile dominates and the others sprinkle).
const MAIN_VARIANT_SHARE := 50
## Addition (DECISIONS CU71): the share of cells (out of 100) that use a mixed biome's main tile family
## (BiomeTiles.floor_main, wall_main); the other family sprinkles the rest.
const MAIN_FAMILY_SHARE := 80
## Addition (DECISIONS CU75): the share of a biome's floor (wall) cells (out of 100) that wear one of its marks
## (BiomeTiles.floor_marks, wall_marks) over their tile.
const MARK_SHARE := 5
## Addition (DECISIONS CU75): the shift of a cell before its mark's hash (any fixed cell far from a floor's).
const MARK_OFFSET := Vector2i(7919, 104729)

var _textures: Array[Texture2D] = []
var _positions: Array[PackedVector2Array] = []
var _cells_drawn: int = 0
# DECISIONS CU75: the marks, drawn after every tile (grouped by texture like the tiles).
var _mark_textures: Array[Texture2D] = []
var _mark_positions: Array[PackedVector2Array] = []


## Proposed: Draws every cell of [param dfloor] with its biome's floor or wall texture, or the cell's tile override (an
## arena's gate, ARCHITECTURE §22.4); the fog covers unexplored cells, nothing is skipped here.
func build(dfloor: DungeonFloor) -> void:
	clear()
	if dfloor == null:
		return
	var index_of: Dictionary = {}
	var mark_of: Dictionary = {}
	var walls_of: Dictionary = {}
	var fallback: BiomeDef = dfloor.biomes[0] if not dfloor.biomes.is_empty() else null
	for y in dfloor.height:
		for x in dfloor.width:
			var c := Vector2i(x, y)
			var tex: Texture2D = dfloor.tile_overrides.get(c)
			if tex == null:
				var biome := dfloor.biome_at(c)
				if biome == null:
					biome = fallback
				if biome == null or biome.tiles == null:
					continue
				# DECISIONS CU68: shifting walls draw the floor's own set (BiomeTiles.walls_for), taken once a biome.
				if not walls_of.has(biome):
					walls_of[biome] = biome.tiles.walls_for(dfloor.index)
				var walkable := dfloor.is_walkable(c)
				var list: Array[Texture2D] = biome.tiles.floor_textures if walkable else walls_of[biome]
				if list.is_empty():
					continue
				var main := biome.tiles.floor_main if walkable else biome.tiles.wall_main
				tex = list[family_variant_index(c, list.size(), main)]
				var marks: Array[Texture2D] = biome.tiles.floor_marks if walkable else biome.tiles.wall_marks
				var mark := mark_index(c, marks.size())
				if mark >= 0:
					var mark_slot: int = mark_of.get(marks[mark], -1)
					if mark_slot < 0:
						mark_slot = _mark_textures.size()
						mark_of[marks[mark]] = mark_slot
						_mark_textures.append(marks[mark])
						_mark_positions.append(PackedVector2Array())
					_mark_positions[mark_slot].append(Vector2(x * CELL, y * CELL))
			if tex == null:
				continue
			var slot: int = index_of.get(tex, -1)
			if slot < 0:
				slot = _textures.size()
				index_of[tex] = slot
				_textures.append(tex)
				_positions.append(PackedVector2Array())
			_positions[slot].append(Vector2(x * CELL, y * CELL))
			_cells_drawn += 1
	queue_redraw()


## Proposed: Removes every tile.
func clear() -> void:
	_textures.clear()
	_positions.clear()
	_mark_textures.clear()
	_mark_positions.clear()
	_cells_drawn = 0
	queue_redraw()


## Addition: the number of cells drawn (tests).
func cell_count() -> int:
	return _cells_drawn


## Addition: the number of distinct textures (draw groups) of the floor (tests).
func texture_count() -> int:
	return _textures.size()


## Addition (DECISIONS CU68, tests): the distinct textures the floor draws, in first-drawn order.
func drawn_textures() -> Array[Texture2D]:
	return _textures.duplicate()


## Addition (DECISIONS CU75, tests): the marks drawn over the tiles: {texture: the number of cells wearing it}.
func drawn_marks() -> Dictionary:
	var out := {}
	for i in _mark_textures.size():
		out[_mark_textures[i]] = _mark_positions[i].size()
	return out


## Addition (milestone 20 step 4; UI_DESIGN 32.5 "torch_embers"): the cells whose wall mark is a torch (a
## `dungeon/wall/torches/` drawing, DECISIONS CU75), in drawing order; step 5's light reads them too.
func torch_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in _mark_textures.size():
		var texture := _mark_textures[i]
		if texture == null or not texture.resource_path.contains("/torches/"):
			continue
		for at: Vector2 in _mark_positions[i]:
			out.append(Vector2i(floori(at.x / CELL), floori(at.y / CELL)))
	return out


## Proposed: The texture variant of [param cell] among [param variant_count] (0 when there is one): a pure hash of the
## cell (DECISIONS P5), tested for stability. The first variant is the main one and takes MAIN_VARIANT_SHARE % of the
## cells; the others share the rest evenly.
static func variant_index(cell: Vector2i, variant_count: int) -> int:
	if variant_count <= 1:
		return 0
	var mixed := cell_hash(cell)
	if mixed % 100 < MAIN_VARIANT_SHARE:
		return 0
	@warning_ignore("integer_division")
	var rest := mixed / 100
	return 1 + rest % (variant_count - 1)


## Addition (DECISIONS CU75): the mark [param cell] wears among [param mark_count] (-1: none): [constant MARK_SHARE] %
## of the cells, picked by a hash of the cell apart from the tile's ([method cell_hash] of a shifted cell), so the
## marks fall on every variant alike. Presentation only, like the tiles (P5).
static func mark_index(cell: Vector2i, mark_count: int) -> int:
	if mark_count <= 0:
		return -1
	var mixed := cell_hash(cell + MARK_OFFSET)
	if mixed % 100 >= MARK_SHARE:
		return -1
	@warning_ignore("integer_division")
	var rest := mixed / 100
	return rest % mark_count


## Addition (DECISIONS CU71): the variant of [param cell] among [param variant_count] whose first [param main_count]
## are the biome's main tile family: [constant MAIN_FAMILY_SHARE] % of the cells take one of those
## ([method variant_index] among them), the rest one of the others, evenly; [param main_count] 0 (or the whole list)
## is [method variant_index]. A pure hash of the cell, like it.
static func family_variant_index(cell: Vector2i, variant_count: int, main_count: int) -> int:
	if main_count <= 0 or main_count >= variant_count:
		return variant_index(cell, variant_count)
	var mixed := cell_hash(cell)
	if mixed % 100 < MAIN_FAMILY_SHARE:
		return variant_index(cell, main_count)
	@warning_ignore("integer_division")
	var rest := mixed / 100
	return main_count + rest % (variant_count - main_count)


## Addition: a well-mixed non-negative 31-bit hash of [param cell] (visual only, T4): integer multiply-xorshift steps
## masked to 32 bits, so it is identical on every platform and run.
static func cell_hash(cell: Vector2i) -> int:
	var h := (cell.x * 374761393 + cell.y * 668265263 + 1442695041) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return h & 0x7FFFFFFF


func _draw() -> void:
	for i in _textures.size():
		var tex := _textures[i]
		for p: Vector2 in _positions[i]:
			draw_texture(tex, p)
	for i in _mark_textures.size():
		for p: Vector2 in _mark_positions[i]:
			draw_texture(_mark_textures[i], p)
