class_name EntityLook
extends RefCounted
## The drawn parts an entity view puts under its sprite (GDD §17.3, §17.8): the dithered shadow and the disposition
## plate, as small cached textures drawn at 1:1 (pixel-exact on the 128-px cell), and the rules that pick them: the
## shadow by the template's size (floaters get a small, faint, detached one), the plate's colour by disposition (red
## hostile or provoked, amber passive, green timid or skittish, bone white the hero, the boss's colour for its
## structures and the boss) and its style by rank (dotted Minion, single Standard, double Strong, the boss's wide
## dashed rim). The idle bob's shape lives here too. Presentation only; never instantiated.

## Plate styles.
const PLATE_NONE := 0
const PLATE_MINION := 1
const PLATE_STANDARD := 2
const PLATE_STRONG := 3
const PLATE_BOSS := 4
## Plate colours (GDD §17.3: DD's level-gap tones and the hero's bone white).
const PLATE_HOSTILE := Color("#E25544")
const PLATE_PASSIVE := Color("#E8DC3C")
const PLATE_FLEE := Color("#7BD66A")
const PLATE_HERO := Color("#F4ECD8")
## The plate's centre, in texels from the cell's top-left, and its rim's thickness.
const PLATE_CENTER := Vector2(64.0, 114.0)
const PLATE_RIM := 4.0
## The Strong plate's inner ring sits this far inside the outer one (edge to edge, GDD §17.3).
const PLATE_INNER := 6.0
## Dotted (Minion) and dashed (boss) segments, in texels along the rim.
const DOT_SEGMENT := 6.0
const DASH_SEGMENT := 12.0
## The shadow's centre (a floater's lower), in texels from the cell's top-left.
const SHADOW_CENTER := Vector2(64.0, 118.0)
const FLOAT_SHADOW_CENTER := Vector2(64.0, 122.0)
## The shadow's ordered-dither density (a floater's lighter).
const SHADOW_DENSITY := 0.5
const FLOAT_SHADOW_DENSITY := 0.3
## The shadow sizes by Enums.ShadowSize (NONE, S, M, L), in texels.
const SHADOW_SIZES: Array[Vector2] = [Vector2.ZERO, Vector2(56.0, 14.0), Vector2(84.0, 18.0), Vector2(112.0, 22.0)]
## The plate sizes by style (none, Minion, Standard, Strong, boss), in texels.
const PLATE_SIZES: Array[Vector2] = [Vector2.ZERO, Vector2(80.0, 24.0), Vector2(104.0, 30.0), Vector2(104.0, 30.0),
		Vector2(124.0, 36.0)]
## Idle bobs by Enums.IdleAnim (NONE, BREATHE, FLOAT, BOSS): [rise in texels, period range in seconds].
const IDLE_RISE: Array[float] = [0.0, 2.0, 6.0, 4.0]
const IDLE_PERIOD: Array[Vector2] = [Vector2.ZERO, Vector2(1.6, 2.4), Vector2(2.0, 2.0), Vector2(3.0, 3.0)]
## The 4 × 4 Bayer matrix, row by row.
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

static var _plates: Dictionary = {}
static var _shadows: Dictionary = {}


## The plate style of [param entity] (PLATE_*): none unless its template asks for a plate, it is not lurking and not a
## pile or a POI; the hunt's boss and DD's floor bosses take the boss rim; else by rank.
static func plate_style(entity: Entity, is_hero: bool = false) -> int:
	# GDD §17.3: the hero always stands on its bone-white Standard rim (its template names no plate).
	if entity != null and is_hero:
		return PLATE_STANDARD
	if entity == null or entity.template == null or not entity.template.plate or entity.lurking or entity.is_poi() \
			or (not entity.pile.is_empty() and entity.stats == null):
		return PLATE_NONE
	if entity.boss_def != null or entity.is_boss():
		return PLATE_BOSS
	match entity.rank:
		Enums.Rank.MINION:
			return PLATE_MINION
		Enums.Rank.STRONG, Enums.Rank.ELITE:
			return PLATE_STRONG
		Enums.Rank.BOSS:
			return PLATE_BOSS
	return PLATE_STANDARD


## The plate colour of [param entity]: the hero's bone white; [param hunt_color] (the hunt boss's colour) for a boss
## structure and the boss; red for a hostile or provoked creature, amber for a passive one, green for a timid or
## skittish one.
static func plate_color(entity: Entity, is_hero: bool, hunt_color: Color) -> Color:
	if is_hero:
		return PLATE_HERO
	if entity == null:
		return PLATE_HOSTILE
	if entity.is_structure() or entity.boss_def != null:
		return hunt_color
	if entity.provoked:
		return PLATE_HOSTILE
	match entity.disposition:
		Enums.Disposition.PASSIVE:
			return PLATE_PASSIVE
		Enums.Disposition.TIMID, Enums.Disposition.SKITTISH:
			return PLATE_FLEE
	return PLATE_HOSTILE


## Whether a plate of [param entity] is dashed (a boss structure's, in the boss colour; the boss's own rim is solid).
static func plate_dashed(entity: Entity) -> bool:
	return entity != null and entity.is_structure()


## The plate texture of [param style] in [param color] ([param dashed]: 12-texel dashes), 128 × 48 texels with the
## plate centred at (64, 24): drawn with its top-left at the cell's (0, 90). Cached; null for PLATE_NONE.
static func plate_texture(style: int, color: Color, dashed: bool = false) -> Texture2D:
	if style <= PLATE_NONE or style >= PLATE_SIZES.size():
		return null
	var key := "%d:%s:%s" % [style, color.to_html(), dashed]
	if _plates.has(key):
		return _plates[key]
	var image := Image.create_empty(128, 48, false, Image.FORMAT_RGBA8)
	var size := PLATE_SIZES[style]
	var center := Vector2(64.0, 24.0)
	_rim(image, center, size, PLATE_RIM, color, style, dashed)
	if style == PLATE_STRONG:
		_rim(image, center, size - Vector2(PLATE_INNER, PLATE_INNER) * 2.0, PLATE_RIM, color, style, dashed)
	var texture := ImageTexture.create_from_image(image)
	_plates[key] = texture
	return texture


## Where the plate texture's top-left goes, relative to the cell's centre (texels).
static func plate_offset() -> Vector2:
	return PLATE_CENTER - Vector2(64.0, 24.0) - Vector2(64.0, 64.0)


## The shadow texture of [param size] (Enums.ShadowSize), a floater's ([param floating]: size S at 30 %) when asked;
## 128 × 32 texels with the ellipse centred at (64, 16). Cached; null for NONE.
static func shadow_texture(size: int, floating: bool = false) -> Texture2D:
	var shown_size := Enums.ShadowSize.S if floating and size != Enums.ShadowSize.NONE else size
	if shown_size <= Enums.ShadowSize.NONE or shown_size >= SHADOW_SIZES.size():
		return null
	var key := "%d:%s" % [shown_size, floating]
	if _shadows.has(key):
		return _shadows[key]
	var image := Image.create_empty(128, 32, false, Image.FORMAT_RGBA8)
	var half := SHADOW_SIZES[shown_size] / 2.0
	var density := FLOAT_SHADOW_DENSITY if floating else SHADOW_DENSITY
	for y in 32:
		for x in 128:
			var d := Vector2((x + 0.5 - 64.0) / half.x, (y + 0.5 - 16.0) / half.y)
			if d.length_squared() > 1.0:
				continue
			if (BAYER[(y % 4) * 4 + (x % 4)] + 0.5) / 16.0 < density:
				image.set_pixel(x, y, Color.BLACK)
	var texture := ImageTexture.create_from_image(image)
	_shadows[key] = texture
	return texture


## Where the shadow texture's top-left goes, relative to the cell's centre (texels).
static func shadow_offset(floating: bool) -> Vector2:
	var center := FLOAT_SHADOW_CENTER if floating else SHADOW_CENTER
	return center - Vector2(64.0, 16.0) - Vector2(64.0, 64.0)


## The idle rise of [param idle] (Enums.IdleAnim) in whole texels at [param t] seconds, its period [param period]
## and phase [param phase] (0-1): 0 at rest, up to IDLE_RISE (negative y is up).
static func idle_offset(idle: int, t: float, period: float, phase: float) -> float:
	if idle <= Enums.IdleAnim.NONE or idle >= IDLE_RISE.size() or period <= 0.0:
		return 0.0
	var wave := 0.5 - 0.5 * cos(TAU * (t / period + phase))
	return -roundf(IDLE_RISE[idle] * wave)


## The period of [param idle] picked by [param pick] (0-1) in its range.
static func idle_period(idle: int, pick: float) -> float:
	if idle <= Enums.IdleAnim.NONE or idle >= IDLE_PERIOD.size():
		return 0.0
	var range_s := IDLE_PERIOD[idle]
	return lerpf(range_s.x, range_s.y, clampf(pick, 0.0, 1.0))


# An ellipse rim of outer [param size] round [param center], [param thick] texels thick, in [param color]; dotted
# (Minion) or dashed along its length.
static func _rim(image: Image, center: Vector2, size: Vector2, thick: float, color: Color, style: int,
		dashed: bool) -> void:
	var outer := size / 2.0
	var inner := outer - Vector2(thick, thick)
	if outer.x <= 0.0 or outer.y <= 0.0:
		return
	var perimeter := PI * (3.0 * (outer.x + outer.y) - sqrt((3.0 * outer.x + outer.y) * (outer.x + 3.0 * outer.y)))
	var segment := 0.0
	if style == PLATE_MINION:
		segment = DOT_SEGMENT
	elif dashed:
		segment = DASH_SEGMENT
	for y in image.get_height():
		for x in image.get_width():
			var p := Vector2(x + 0.5, y + 0.5) - center
			var o := Vector2(p.x / outer.x, p.y / outer.y).length_squared()
			if o > 1.0:
				continue
			if inner.x > 0.0 and inner.y > 0.0 and Vector2(p.x / inner.x, p.y / inner.y).length_squared() < 1.0:
				continue
			if segment > 0.0:
				var along := (atan2(p.y / outer.y, p.x / outer.x) + PI) / TAU * perimeter
				if int(floorf(along / segment)) % 2 == 1:
					continue
			image.set_pixel(x, y, color)
