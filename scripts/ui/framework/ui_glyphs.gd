class_name UiGlyphs
extends RefCounted
## The symbols the pixel fonts lack (UI_DESIGN 9.5, 11.4): the 8 arrows, the menu triangles, check, cross, plus, minus,
## lock, hourglass, skull, coin, heart, drop, star, dice and dot as 8×8 cells, and the checkbox and radio boxes as
## 11×11 cells, all in one white atlas ([constant ATLAS_PATH]) that is tinted at runtime ([code]modulate[/code],
## [code]self_modulate[/code] or a BBCode [code]color[/code]). This class maps a glyph name to its cell, so a skin can
## redraw the atlas without touching code as long as the cells keep their places (ui/README.md). The placeholder
## atlas is drawn by tools/build_theme.gd. Never instantiated.

## The atlas (white 1-px pixel art on transparency).
const ATLAS_PATH := "res://ui/skin/ui_glyphs.png"
## The atlas size in pixels.
const ATLAS_SIZE := Vector2i(128, 32)
## Side of a small glyph cell.
const CELL := 8
## Side of a checkbox or radio cell.
const BOX := 11

## Every glyph and its cell in the atlas. Small glyphs: two rows of 16 cells (y 0 and 8); boxes: one row at y 16.
const GLYPHS := {
	&"arrow_n": Rect2i(0, 0, 8, 8),
	&"arrow_ne": Rect2i(8, 0, 8, 8),
	&"arrow_e": Rect2i(16, 0, 8, 8),
	&"arrow_se": Rect2i(24, 0, 8, 8),
	&"arrow_s": Rect2i(32, 0, 8, 8),
	&"arrow_sw": Rect2i(40, 0, 8, 8),
	&"arrow_w": Rect2i(48, 0, 8, 8),
	&"arrow_nw": Rect2i(56, 0, 8, 8),
	&"tri_right": Rect2i(64, 0, 8, 8),
	&"tri_down": Rect2i(72, 0, 8, 8),
	&"tri_left": Rect2i(80, 0, 8, 8),
	&"tri_up": Rect2i(88, 0, 8, 8),
	&"check": Rect2i(96, 0, 8, 8),
	&"cross": Rect2i(104, 0, 8, 8),
	&"plus": Rect2i(112, 0, 8, 8),
	&"minus": Rect2i(120, 0, 8, 8),
	&"lock": Rect2i(0, 8, 8, 8),
	&"hourglass": Rect2i(8, 8, 8, 8),
	&"skull": Rect2i(16, 8, 8, 8),
	&"coin": Rect2i(24, 8, 8, 8),
	&"heart": Rect2i(32, 8, 8, 8),
	&"drop": Rect2i(40, 8, 8, 8),
	&"star": Rect2i(48, 8, 8, 8),
	&"dice": Rect2i(56, 8, 8, 8),
	&"dot": Rect2i(64, 8, 8, 8),
	&"checkbox_off": Rect2i(0, 16, 11, 11),
	&"checkbox_on": Rect2i(11, 16, 11, 11),
	&"checkbox_off_disabled": Rect2i(22, 16, 11, 11),
	&"checkbox_on_disabled": Rect2i(33, 16, 11, 11),
	&"radio_off": Rect2i(44, 16, 11, 11),
	&"radio_on": Rect2i(55, 16, 11, 11),
	&"radio_off_disabled": Rect2i(66, 16, 11, 11),
	&"radio_on_disabled": Rect2i(77, 16, 11, 11),
}

## The arrow glyph of each grid direction in Dir8.ALL8 order (E, NE, N, NW, W, SW, S, SE; y-down, DECISIONS T2).
const ARROWS: Array[StringName] = [
	&"arrow_e", &"arrow_ne", &"arrow_n", &"arrow_nw", &"arrow_w", &"arrow_sw", &"arrow_s", &"arrow_se",
]

static var _atlas: Texture2D = null
static var _textures: Dictionary = {}


## Whether [param glyph] names a cell of the atlas.
static func has_glyph(glyph: StringName) -> bool:
	return GLYPHS.has(glyph)


## Every glyph name, in atlas order.
static func names() -> Array[StringName]:
	var out: Array[StringName] = []
	for key: StringName in GLYPHS:
		out.append(key)
	return out


## The cell of [param glyph] in the atlas (an empty rect for an unknown name).
static func region(glyph: StringName) -> Rect2i:
	return GLYPHS.get(glyph, Rect2i())


## The glyph as a texture (an AtlasTexture of the atlas, shared and cached), or null for an unknown name or when the
## atlas is not imported yet.
static func texture(glyph: StringName) -> Texture2D:
	if _textures.has(glyph):
		return _textures[glyph]
	if not GLYPHS.has(glyph):
		push_warning("UiGlyphs: there is no glyph named '%s'." % glyph)
		return null
	var atlas := atlas_texture()
	if atlas == null:
		return null
	var cell := AtlasTexture.new()
	cell.atlas = atlas
	cell.region = Rect2(GLYPHS[glyph])
	cell.filter_clip = true
	_textures[glyph] = cell
	return cell


## The whole atlas texture, or null when it does not exist (run tools/build_theme.gd, then --import).
static func atlas_texture() -> Texture2D:
	if _atlas == null and ResourceLoader.exists(ATLAS_PATH):
		_atlas = load(ATLAS_PATH) as Texture2D
	return _atlas


## The arrow glyph pointing along [param direction] (any non-zero grid offset, y-down): the nearest of the 8 arrows.
static func arrow_for(direction: Vector2) -> StringName:
	if direction.is_zero_approx():
		return &"arrow_e"
	# The angle measured counter-clockwise on screen (y-down, so y is negated), in 8 sectors of 45 degrees.
	var angle := atan2(-direction.y, direction.x)
	var sector := posmod(roundi(angle / (PI / 4.0)), 8)
	return ARROWS[sector]


## A BBCode image tag drawing [param glyph] tinted [param tint] in a RichTextLabel ("" for an unknown name). The image's
## bottom sits on the text baseline ([code]img=bottom,baseline[/code]): centred, an 8-px cell on a 15-px line would
## land on a half pixel, one physical row off at ×2 (UI_DESIGN 2.1: nothing at a non-integer position).
static func bbcode(glyph: StringName, tint: Color = Color.WHITE) -> String:
	if not GLYPHS.has(glyph):
		return ""
	var cell: Rect2i = GLYPHS[glyph]
	return "[img=bottom,baseline region=%d,%d,%d,%d color=%s]%s[/img]" % [cell.position.x, cell.position.y,
			cell.size.x, cell.size.y, UiPalette.hex(tint), ATLAS_PATH]
