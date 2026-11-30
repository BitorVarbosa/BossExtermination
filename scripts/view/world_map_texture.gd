class_name WorldMapTexture
extends RefCounted
## The island as the World Map draws it (GDD §14.2, §14.9; §17.4's map colours): one colour image of one pixel per
## cell, baked once per island from each cell's terrain look in its biome (TerrainLook.map_color; the sea's colour off
## the land), plus the explored and visible masks, the WorldMap's own bytes uploaded as R8 textures (the fog layer's
## way). One shader quad then draws every cell at a whole pitch with nearest filtering: explored cells in their colour
## (75 % brightness out of view), unexplored land as the island's silhouette, unexplored sea as the stage. The maps are
## UI: the world's corruption tint never reaches them.
##
## The bake is cached per WorldMap (the island's terrain is static after generation, §14.1), so reopening the map
## only uploads the two masks again. The minimap (C3's) can draw the same quad with a source rect.

## The shader that draws the quad (colours, masks, silhouette).
const SHADER := preload("res://scripts/view/world_map.gdshader")
## The brightness of explored cells out of view (GDD §14.2).
const OUT_OF_VIEW := 0.75
## GDD §17.4: the sea's World Map colour (content, like the biome looks' map colours), explored sea cells.
const SEA_COLOR := Color("#20406A")

static var _cache_map: WeakRef = null
static var _cache_image: Image = null

var _map: WorldMap = null
var _colors: ImageTexture = null
var _explored: ImageTexture = null
var _visible: ImageTexture = null
var _material: ShaderMaterial = null


## A texture set for [param map] (null: an empty one).
static func for_map(map: WorldMap) -> WorldMapTexture:
	var out := WorldMapTexture.new()
	out.bind(map)
	return out


## The colour image of [param map] (one pixel per cell; alpha 1 on land, 0 on the sea), baked once per WorldMap.
static func bake(map: WorldMap) -> Image:
	if map == null or map.width <= 0 or map.height <= 0:
		return null
	if _cache_map != null and _cache_map.get_ref() == map and _cache_image != null:
		return _cache_image
	var image := Image.create_empty(map.width, map.height, false, Image.FORMAT_RGBA8)
	var looks := {}
	for y in map.height:
		for x in map.width:
			var cell := Vector2i(x, y)
			var land := map.is_land(cell)
			var color := terrain_color(map, cell, looks)
			color.a = 1.0 if land else 0.0
			image.set_pixel(x, y, color)
	_cache_map = weakref(map)
	_cache_image = image
	return image


## The World Map colour of [param cell] (its biome's look for its terrain; the sea's colour off the land; DD's minimap
## colours on a floor without looks). [param looks] caches each biome's looks by terrain id.
static func terrain_color(map: WorldMap, cell: Vector2i, looks: Dictionary = {}) -> Color:
	var terrain := map.terrain_at(cell)
	if not map.is_land(cell) and (terrain == Enums.Terrain.WATER or map.regions.size() > 0):
		return SEA_COLOR
	var biome := map.biome_at(cell)
	if biome != null:
		var table: Dictionary = looks.get(biome, {})
		if table.is_empty():
			for look: TerrainLook in biome.looks:
				if look != null:
					table[int(look.terrain)] = look.map_color
			looks[biome] = table
		if table.has(terrain):
			return table[terrain]
	return UiPalette.MM_FLOOR if map.is_walkable(cell) else UiPalette.MM_WALL


## Binds the island (bakes or reuses its colours; uploads its masks).
func bind(map: WorldMap) -> void:
	_map = map
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"silhouette", UiPalette.LINE_2)
	_material.set_shader_parameter(&"void_color", UiPalette.STAGE)
	_material.set_shader_parameter(&"out_of_view", OUT_OF_VIEW)
	var image := bake(map)
	if image == null:
		return
	_colors = ImageTexture.create_from_image(image)
	_material.set_shader_parameter(&"colors", _colors)
	update_masks()


## Uploads the island's explored and visible bytes again (after a round, or when the map opens).
func update_masks() -> void:
	if _map == null or _map.width <= 0:
		return
	var n := _map.width * _map.height
	var explored := _map.explored if _map.explored.size() == n else PackedByteArray()
	var seen := _map.visible if _map.visible.size() == n else PackedByteArray()
	if explored.is_empty():
		explored.resize(n)
	if seen.is_empty():
		seen.resize(n)
	var explored_image := Image.create_from_data(_map.width, _map.height, false, Image.FORMAT_R8, explored)
	var seen_image := Image.create_from_data(_map.width, _map.height, false, Image.FORMAT_R8, seen)
	if _explored == null:
		_explored = ImageTexture.create_from_image(explored_image)
		_visible = ImageTexture.create_from_image(seen_image)
	else:
		_explored.update(explored_image)
		_visible.update(seen_image)
	_material.set_shader_parameter(&"explored", _explored)
	_material.set_shader_parameter(&"seen", _visible)


## The material the map's quad is drawn with.
func material() -> ShaderMaterial:
	return _material


## The colour texture (one pixel per cell), or null.
func colors() -> Texture2D:
	return _colors


## The island's size in cells.
func size() -> Vector2i:
	return Vector2i(_map.width, _map.height) if _map != null else Vector2i.ZERO


## What the quad draws on [param cell], computed on the CPU the way the shader does (tests).
func shown_color(cell: Vector2i) -> Color:
	if _map == null or not _map.in_bounds(cell):
		return UiPalette.STAGE
	var image := bake(_map)
	var color := image.get_pixelv(cell)
	if _map.is_explored(cell):
		var factor := 1.0 if _map.is_visible(cell) else OUT_OF_VIEW
		return Color(color.r * factor, color.g * factor, color.b * factor, 1.0)
	return UiPalette.LINE_2 if color.a > 0.5 else UiPalette.STAGE
