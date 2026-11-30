class_name TerrainComposer
extends RefCounted
## Builds the composed 128-px tiles the terrain layers need that no file holds (GDD §17.4): the water tiles cut through
## the 16 shared corner-Wang shore masks with their 4-px bank line in the land biome's shore colour (the sea also gets
## 2 px of foam), and the ground blends of a region border (the neighbour biome's ground through a Bayer 4 × 4 dither
## whose density falls from 50 % at the border to nothing a cell in). Presentation only: every pattern comes from the
## mask files and fixed matrices, never from an RNG. Every operation is a native Image blit (no per-pixel GDScript loop
## over a 128-px tile), and every result is cached for the session, keyed by what it was made from, so a rebuild of the
## same island makes nothing new. Never instantiated.

## The shore masks' folder; mask i is shore_mask_<i, 2 digits>.png (index NW*1 + NE*2 + SW*4 + SE*8, white = water).
const MASKS_DIR := "res://assets/sprites/terrain/shore_masks/"
## The bank line's width in texels on the land side of the water's edge (GDD §17.4).
const BANK := 4
## The sea's foam on the water side of the bank, in texels (GDD §17.4).
const FOAM := 2
## The foam's colour over the sea (a pale, slightly blue white at 70 %, the sea's own glints' tone).
const FOAM_COLOR := Color(0.82, 0.9, 0.96, 0.7)
## The ground blend's dither block, in texels: the Bayer cell (two physical pixels at UI factor ×2, DD's dither
## texel).
const DITHER_BLOCK := 4
## The density of the neighbour's ground at the border (GDD §17.4: a 2-cell blend, one cell on each side).
const BLEND_EDGE := 0.5
## The 4 × 4 Bayer matrix, row by row.
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## The blend key's direction bits: the four sides, then the four corners (a corner only when both sides beside it are
## the cell's own biome).
const SIDE_N := 1
const SIDE_E := 2
const SIDE_S := 4
const SIDE_W := 8
const CORNER_NW := 16
const CORNER_NE := 32
const CORNER_SW := 64
const CORNER_SE := 128

const _SIZE := 128

static var _masks: Array[Image] = []
static var _banks: Array[Image] = []
static var _foams: Array[Image] = []
static var _sources: Dictionary = {}
static var _water: Dictionary = {}
static var _blend_masks: Dictionary = {}
static var _blends: Dictionary = {}


## The shore mask [param index] (0-15) as an RGBA image (white water, transparent land); null when the file is missing.
static func mask(index: int) -> Image:
	_load_masks()
	return _masks[index] if index >= 0 and index < _masks.size() else null


## Whether the 16 mask files load.
static func has_masks() -> bool:
	_load_masks()
	return _masks.size() == 16 and not _masks.has(null)


## The bank band of mask [param index]: the mask's water grown by [constant BANK] texels (a disc), so the band minus
## the water is the bank line.
static func bank(index: int) -> Image:
	_load_masks()
	return _banks[index] if index >= 0 and index < _banks.size() else null


## The water tile of [param water] (a seamless 128-px water texture) through shore mask [param index] with its bank in
## [param shore] and, for the sea ([param foam]), its foam. The water is sampled at the world's phase: the dual grid
## draws mask tiles half a cell off the cells, so the texture is rolled by 64 texels and a full tile (mask 15) matches
## the sea drawn beyond the grid. Cached by its parts; null without the masks or the texture's pixels.
static func water_tile(water: Texture2D, index: int, shore: Color, foam: bool) -> Texture2D:
	if water == null or index <= 0 or index > 15 or not has_masks():
		return null
	var key := "%d:%d:%s:%s" % [water.get_rid().get_id(), index, shore.to_html(), foam]
	if _water.has(key):
		return _water[key]
	var rolled := _rolled(water)
	if rolled == null:
		return null
	var out := Image.create_empty(_SIZE, _SIZE, false, Image.FORMAT_RGBA8)
	var whole := Rect2i(0, 0, _SIZE, _SIZE)
	if index != 15:
		out.blit_rect_mask(_solid(shore), _banks[index], whole, Vector2i.ZERO)
	out.blit_rect_mask(rolled, _masks[index], whole, Vector2i.ZERO)
	if foam and index != 15:
		out.blend_rect_mask(_solid(FOAM_COLOR), _foams[index], whole, Vector2i.ZERO)
	var texture := ImageTexture.create_from_image(out)
	_water[key] = texture
	return texture


## The blend tile of a cell: [param ground] (the neighbour biome's ground texture) through the dither of blend key
## [param key] (SIDE_* and CORNER_* bits: the sides and corners that touch the neighbour biome). Cached; null for key 0
## or without the texture's pixels.
static func blend_tile(ground: Texture2D, key: int) -> Texture2D:
	if ground == null or key <= 0:
		return null
	var cache_key := "%d:%d" % [ground.get_rid().get_id(), key]
	if _blends.has(cache_key):
		return _blends[cache_key]
	var source := _image_of(ground)
	if source == null:
		return null
	var out := Image.create_empty(_SIZE, _SIZE, false, Image.FORMAT_RGBA8)
	out.blit_rect_mask(source, blend_mask(key), Rect2i(0, 0, _SIZE, _SIZE), Vector2i.ZERO)
	var texture := ImageTexture.create_from_image(out)
	_blends[cache_key] = texture
	return texture


## The dither mask of blend key [param key]: opaque on the [constant DITHER_BLOCK]-texel blocks whose Bayer threshold
## is under the neighbour's density there: [constant BLEND_EDGE] at a flagged side, falling linearly to 0 a cell in
## (a flagged corner: by the distance from that corner).
static func blend_mask(key: int) -> Image:
	if _blend_masks.has(key):
		return _blend_masks[key]
	var image := Image.create_empty(_SIZE, _SIZE, false, Image.FORMAT_RGBA8)
	@warning_ignore("integer_division")
	var blocks := _SIZE / DITHER_BLOCK
	for by in blocks:
		for bx in blocks:
			var u := (bx + 0.5) / float(blocks)
			var v := (by + 0.5) / float(blocks)
			var density := blend_density(key, u, v)
			if density <= 0.0:
				continue
			var threshold := (BAYER[(by % 4) * 4 + (bx % 4)] + 0.5) / 16.0
			if threshold < density:
				image.fill_rect(Rect2i(bx * DITHER_BLOCK, by * DITHER_BLOCK, DITHER_BLOCK, DITHER_BLOCK), Color.WHITE)
	_blend_masks[key] = image
	return image


## The neighbour's ground density at ([param u], [param v]) (0-1 across the cell) for blend key [param key]: the
## largest of its flagged sides' and corners' ramps.
static func blend_density(key: int, u: float, v: float) -> float:
	var best := 0.0
	if key & SIDE_N:
		best = maxf(best, 1.0 - v)
	if key & SIDE_S:
		best = maxf(best, v)
	if key & SIDE_W:
		best = maxf(best, 1.0 - u)
	if key & SIDE_E:
		best = maxf(best, u)
	if key & CORNER_NW:
		best = maxf(best, 1.0 - Vector2(u, v).length())
	if key & CORNER_NE:
		best = maxf(best, 1.0 - Vector2(1.0 - u, v).length())
	if key & CORNER_SW:
		best = maxf(best, 1.0 - Vector2(u, 1.0 - v).length())
	if key & CORNER_SE:
		best = maxf(best, 1.0 - Vector2(1.0 - u, 1.0 - v).length())
	return clampf(best, 0.0, 1.0) * BLEND_EDGE


## The number of composed tiles cached (tests).
static func cached_count() -> int:
	return _water.size() + _blends.size()


## Forgets every composed tile (tests; the masks stay).
static func clear_cache() -> void:
	_water.clear()
	_blends.clear()


static func _load_masks() -> void:
	if not _masks.is_empty():
		return
	for i in 16:
		var path := MASKS_DIR + "shore_mask_%02d.png" % i
		var texture := load(path) as Texture2D if ResourceLoader.exists(path) else null
		var image := _image_of(texture)
		if image != null:
			image = image.duplicate() as Image
			image.convert(Image.FORMAT_RGBA8)
		_masks.append(image)
	for i in 16:
		var m := _masks[i]
		_banks.append(_grown(m, BANK) if m != null else null)
		var foam: Image = null
		if m != null:
			# The foam: the water's texels within FOAM of the land (the mask over the land grown by FOAM).
			var land := _solid(Color.WHITE).duplicate() as Image
			land.blit_rect_mask(Image.create_empty(_SIZE, _SIZE, false, Image.FORMAT_RGBA8), m,
					Rect2i(0, 0, _SIZE, _SIZE), Vector2i.ZERO)
			var near_land := _grown(land, FOAM)
			foam = Image.create_empty(_SIZE, _SIZE, false, Image.FORMAT_RGBA8)
			foam.blit_rect_mask(near_land, m, Rect2i(0, 0, _SIZE, _SIZE), Vector2i.ZERO)
		_foams.append(foam)


# [param image]'s opaque texels grown by [param radius] (a disc), by blitting it onto itself at every offset.
static func _grown(image: Image, radius: int) -> Image:
	var out := Image.create_empty(_SIZE, _SIZE, false, Image.FORMAT_RGBA8)
	var whole := Rect2i(0, 0, _SIZE, _SIZE)
	var white := _solid(Color.WHITE)
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if dx * dx + dy * dy > radius * radius + radius:
				continue
			out.blit_rect_mask(white, image, whole, Vector2i(dx, dy))
	return out


# A 128-px image of [param color], cached.
static func _solid(color: Color) -> Image:
	var key := color.to_html()
	if not _sources.has(key):
		var image := Image.create_empty(_SIZE, _SIZE, false, Image.FORMAT_RGBA8)
		image.fill(color)
		_sources[key] = image
	return _sources[key]


# [param texture]'s pixels rolled by half a tile on both axes (the dual grid's phase), cached.
static func _rolled(texture: Texture2D) -> Image:
	var key := "roll:%d" % texture.get_rid().get_id()
	if _sources.has(key):
		return _sources[key]
	var source := _image_of(texture)
	if source == null:
		return null
	var out := Image.create_empty(_SIZE, _SIZE, false, Image.FORMAT_RGBA8)
	@warning_ignore("integer_division")
	var h := _SIZE / 2
	out.blit_rect(source, Rect2i(h, h, h, h), Vector2i(0, 0))
	out.blit_rect(source, Rect2i(0, h, h, h), Vector2i(h, 0))
	out.blit_rect(source, Rect2i(h, 0, h, h), Vector2i(0, h))
	out.blit_rect(source, Rect2i(0, 0, h, h), Vector2i(h, h))
	_sources[key] = out
	return out


# The RGBA8 pixels of [param texture] at 128 px (a copy), or null.
static func _image_of(texture: Texture2D) -> Image:
	if texture == null:
		return null
	var image := texture.get_image()
	if image == null or image.is_empty():
		return null
	if image.is_compressed():
		image.decompress()
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	if image.get_width() != _SIZE or image.get_height() != _SIZE:
		return null
	return image
