extends RefCounted
## Draws the placeholder skin images (UI_DESIGN 11.4, 12.1) as pixel art, for tools/build_theme.gd: the UiGlyphs
## atlas (white 1-px glyphs on transparency, tinted at runtime), the 16×16 cursor set (baked colours: cursors are not
## tinted), the threat stripes of the health bar, the white cooldown-sweep square, and the two panels whose borders
## mix colours (a StyleBoxFlat has one border colour): the target card and the focused selected tab, and the
## Graveyard's stone with its stepped arch (a StyleBoxFlat keeps square corners, UI_DESIGN 9.6). Each image is
## written as a PNG under res://ui/skin/, where a pixel-art skin replaces it file for file (ui/README.md).
##
## Glyphs and cursors are written as character grids, so the art can be read and edited in this file; the circles
## of the cursor set are computed.
##
## Milestone 20 step 6 (DECISIONS JU14; ARCHITECTURE §39.7): the cursor files are the Torchlit Stone set of
## tools/theme/stone_painter.gd ([method paint_all] writes them through StonePainter.paint_cursors, with the KILL and
## pressed frames); [constant CURSOR_ART] and [method cursor] keep the old placeholder drawings for reference only.

const StonePainter := preload("res://tools/theme/stone_painter.gd")

## Where the images go.
const SKIN_DIR := "res://ui/skin/"
## The cursor images' folder.
const CURSOR_DIR := "res://ui/skin/cursors/"
## The threat-stripe tile of HpBar (white diagonal stripes, tinted by the bar's threat colour).
const STRIPES_PATH := "res://ui/skin/stripes.png"
## The cooldown sweep texture (a white square, tinted by the hotbar veil colour).
const SWEEP_PATH := "res://ui/skin/cooldown_sweep.png"
## The TargetCard panel (9-slice 4/4/4/4).
const TARGET_CARD_PATH := "res://ui/skin/target_card.png"
## The selected tab of a focused window (9-slice 4/4/4/2).
const TAB_FOCUSED_PATH := "res://ui/skin/tab_selected_focused.png"
## Addition (UI_DESIGN 27.6): the Graveyard's stone, a panel whose top corners are a stepped pixel arch (9-slice
## 40/48/40/6): a StyleBoxFlat keeps its corners square (UI_DESIGN 9.6).
const TOMBSTONE_PATH := "res://ui/skin/tombstone.png"
## The stone's size, the arch's radius and the border's width.
const TOMBSTONE_SIZE := Vector2i(88, 60)
const TOMBSTONE_RADIUS := 40
const TOMBSTONE_BORDER := 2

## 7×7 designs (inside 8×8 cells, row and column 7 stay empty) of the glyphs that are not derived by symmetry.
const GLYPH_ART := {
	&"arrow_e": [
		".......",
		"....#..",
		"....##.",
		"#######",
		"....##.",
		"....#..",
		".......",
	],
	&"arrow_ne": [
		"...####",
		".....##",
		"....#.#",
		"...#..#",
		"..#....",
		".#.....",
		"#......",
	],
	&"tri_right": [
		".#.....",
		".##....",
		".###...",
		".####..",
		".###...",
		".##....",
		".#.....",
	],
	&"check": [
		"......#",
		".....##",
		"#...##.",
		"##.##..",
		".###...",
		"..#....",
		".......",
	],
	&"cross": [
		"#.....#",
		".#...#.",
		"..#.#..",
		"...#...",
		"..#.#..",
		".#...#.",
		"#.....#",
	],
	&"plus": [
		".......",
		"...#...",
		"...#...",
		".#####.",
		"...#...",
		"...#...",
		".......",
	],
	&"minus": [
		".......",
		".......",
		".......",
		".#####.",
		".......",
		".......",
		".......",
	],
	&"lock": [
		"..###..",
		".#...#.",
		".#...#.",
		"#######",
		"###.###",
		"###.###",
		"#######",
	],
	&"hourglass": [
		"#######",
		".#...#.",
		"..#.#..",
		"...#...",
		"..#.#..",
		".#.#.#.",
		"#######",
	],
	&"skull": [
		".#####.",
		"#######",
		"#..#..#",
		"#######",
		".##.##.",
		".#####.",
		".#.#.#.",
	],
	&"coin": [
		"..###..",
		".#####.",
		"##.####",
		"##.####",
		"#######",
		".#####.",
		"..###..",
	],
	&"heart": [
		".##.##.",
		"#######",
		"#######",
		".#####.",
		"..###..",
		"...#...",
		".......",
	],
	&"drop": [
		"...#...",
		"...#...",
		"..###..",
		".#####.",
		".#####.",
		".#####.",
		"..###..",
	],
	&"star": [
		"...#...",
		"...#...",
		"#######",
		".#####.",
		"..###..",
		".##.##.",
		".#...#.",
	],
	&"dice": [
		"#######",
		"#.....#",
		"#.#.#.#",
		"#..#..#",
		"#.#.#.#",
		"#.....#",
		"#######",
	],
	&"dot": [
		".......",
		".......",
		"..###..",
		"..###..",
		"..###..",
		".......",
		".......",
	],
}

## 11×11 boxes (checkbox, radio).
const BOX_ART := {
	&"checkbox_off": [
		"###########",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		"###########",
	],
	&"checkbox_on": [
		"###########",
		"#.........#",
		"#.......#.#",
		"#......##.#",
		"#.#...##..#",
		"#.##.##...#",
		"#..###....#",
		"#...#.....#",
		"#.........#",
		"#.........#",
		"###########",
	],
	&"radio_off": [
		"...#####...",
		"..#.....#..",
		".#.......#.",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		".#.......#.",
		"..#.....#..",
		"...#####...",
	],
	&"radio_on": [
		"...#####...",
		"..#.....#..",
		".#.......#.",
		"#...###...#",
		"#..#####..#",
		"#..#####..#",
		"#..#####..#",
		"#...###...#",
		".#.......#.",
		"..#.....#..",
		"...#####...",
	],
}

## Alpha of the disabled checkbox and radio cells (they stay tintable).
const _DISABLED_ALPHA := 0.45

## 16×16 cursor designs. K outline (border_lo), W light (text), A accent, G success, Y gold, B info, R danger,
## D dim; "." transparent. The blocked, no-drop and target cursors are computed (circles).
const CURSOR_ART := {
	&"arrow": [
		"K...............",
		"KK..............",
		"KWK.............",
		"KWWK............",
		"KWWWK...........",
		"KWWWWK..........",
		"KWWWWWK.........",
		"KWWWWWWK........",
		"KWWWWWWWK.......",
		"KWWWWWWWWK......",
		"KWWWWWKKKKK.....",
		"KWWKWWK.........",
		"KWK.KWWK........",
		"KK..KWWK........",
		"K....KWWK.......",
		".....KKK........",
	],
	&"hand": [
		".....KK.........",
		"....KWWK........",
		"....KWWK........",
		"....KWWK........",
		"....KWWKKK......",
		"....KWWKWWKK....",
		".KK.KWWKWWKWK...",
		"KWWKKWWWWWKWWK..",
		"KWWWKWWWWWWWWK..",
		".KWWWWWWWWWWWK..",
		"..KWWWWWWWWWWK..",
		"..KWWWWWWWWWK...",
		"...KWWWWWWWWK...",
		"....KWWWWWWK....",
		"....KWWWWWWK....",
		"....KKKKKKKK....",
	],
	&"interact": [
		".....KK.........",
		"....KBBK........",
		"....KBBK........",
		"....KBBK........",
		"....KBBKKK......",
		"....KBBKBBKK....",
		".KK.KBBKBBKBK...",
		"KBBKKBBBBBKBBK..",
		"KBBBKBBBBBBBBK..",
		".KBBBBBBBBBBBK..",
		"..KBBBBBBBBBBK..",
		"..KBBBBBBBBBK...",
		"...KBBBBBBBBK...",
		"....KBBBBBBK....",
		"....KBBBBBBK....",
		"....KKKKKKKK....",
	],
	&"move": [
		"................",
		"................",
		"................",
		"......KKKK......",
		"......KGGK......",
		"......KGGK......",
		"......KGGK......",
		"......KGGK......",
		"......KGGK......",
		"...KKKKGGKKKK...",
		"...KGGGGGGGGK...",
		"....KGGGGGGK....",
		".....KGGGGK.....",
		"......KGGK......",
		"......KKKK......",
		"................",
	],
	&"attack": [
		"................",
		".KK.............",
		".KWK............",
		"..KWK...........",
		"...KWK..........",
		"....KWK.........",
		".....KWK........",
		"......KWK.......",
		".......KWK.KK...",
		"........KWKRK...",
		".........KRRK...",
		"........KRKKRK..",
		".........K..KRK.",
		".............KK.",
		"................",
		"................",
	],
	&"pickup": [
		"................",
		"................",
		".....KKKKKK.....",
		"......KYYK......",
		".....KKYYKK.....",
		"....KYYYYYYK....",
		"...KYYYYYYYYK...",
		"...KYYYKKYYYK...",
		"...KYYKYYKYYK...",
		"...KYYYYYYYYK...",
		"...KYYYYYYYYK...",
		"....KYYYYYYK....",
		".....KKKKKK.....",
		"................",
		"................",
		"................",
	],
	&"descend": [
		"................",
		"................",
		"..KKKK..........",
		"..KAAK..........",
		"..KAAKKKK.......",
		"..KAAAAAK.......",
		"..KAAAAAKKKK....",
		"..KAAAAAAAAK....",
		"..KAAAAAAAAKKKK.",
		"..KAAAAAAAAAAAK.",
		"..KKKKKKKKKKKKK.",
		"................",
		"................",
		"................",
		"................",
		"................",
	],
	&"exit": [
		"................",
		"....KKKKKKKK....",
		"....KGGGGGGK....",
		"....KGKKKKGK....",
		"....KGK..KGK....",
		"....KGK..KGK....",
		"....KGK..KGK....",
		"....KGK.KKGK....",
		"....KGK.KGGK....",
		"....KGK..KGK....",
		"....KGK..KGK....",
		"....KGKKKKGK....",
		"....KGGGGGGK....",
		"....KKKKKKKK....",
		"................",
		"................",
	],
	&"look": [
		"................",
		"....KKKK........",
		"...KWWWWK.......",
		"..KWK..KWK......",
		".KWK....KWK.....",
		".KWK....KWK.....",
		".KWK....KWK.....",
		".KWK....KWK.....",
		"..KWK..KWK......",
		"...KWWWWKK......",
		"....KKKKKWK.....",
		".........KWK....",
		"..........KWK...",
		"...........KWK..",
		"............KK..",
		"................",
	],
	&"grab": [
		"................",
		"................",
		"................",
		"....KK.KK.KK....",
		"...KWWKWWKWWK...",
		"...KWWKWWKWWKK..",
		".KKKWWWWWWWWWWK.",
		"KWWKWWWWWWWWWWK.",
		"KWWWWWWWWWWWWWK.",
		".KWWWWWWWWWWWWK.",
		"..KWWWWWWWWWWK..",
		"...KWWWWWWWWK...",
		"....KWWWWWWK....",
		"....KKKKKKKK....",
		"................",
		"................",
	],
	&"drop_ok": [
		"................",
		"................",
		"................",
		"....KK.KK.KK....",
		"...KWWKWWKWWK...",
		"...KWWKWWKWWKK..",
		".KKKWWWWWWWWWWK.",
		"KWWKWWWWWWWWWWK.",
		"KWWWWWWWWWKKKWK.",
		".KWWWWWWWWKGKWK.",
		"..KWWWWWKKKGKKK.",
		"...KWWWWKGGGGGK.",
		"....KWWWKKKGKKK.",
		"....KKKKK.KGK...",
		"..........KKK...",
		"................",
	],
	&"busy": [
		"................",
		"...KKKKKKKKKK...",
		"...KYYYYYYYYK...",
		"....KYYYYYYK....",
		".....KYYYYK.....",
		"......KYYK......",
		".......KK.......",
		"......K..K......",
		".....K.YY.K.....",
		"....K.YYYY.K....",
		"...KYYYYYYYYK...",
		"...KKKKKKKKKK...",
		"................",
		"................",
		"................",
		"................",
	],
	&"text": [
		"................",
		".KKK.KKK........",
		".KWWKWWK........",
		"..KKWKK.........",
		"...KWK..........",
		"...KWK..........",
		"...KWK..........",
		"...KWK..........",
		"...KWK..........",
		"...KWK..........",
		"...KWK..........",
		"...KWK..........",
		"..KKWKK.........",
		".KWWKWWK........",
		".KKK.KKK........",
		"................",
	],
}


## Draws every image and writes it under [constant SKIN_DIR]. Returns the written paths by name
## ([code]&"glyphs"[/code], [code]&"stripes"[/code], [code]&"sweep"[/code], [code]&"target_card"[/code],
## [code]&"tab_focused"[/code], [code]&"tombstone"[/code] and [code]&"cursor_<kind>"[/code]); a failed write is
## reported in [code]&"errors"[/code] (a PackedStringArray).
static func paint_all() -> Dictionary:
	var written := {}
	var errors := PackedStringArray()
	DirAccess.make_dir_recursive_absolute(SKIN_DIR)
	DirAccess.make_dir_recursive_absolute(CURSOR_DIR)
	_save(glyph_atlas(), UiGlyphs.ATLAS_PATH, &"glyphs", written, errors)
	_save(stripes(), STRIPES_PATH, &"stripes", written, errors)
	_save(sweep(), SWEEP_PATH, &"sweep", written, errors)
	_save(target_card(), TARGET_CARD_PATH, &"target_card", written, errors)
	_save(tab_focused(), TAB_FOCUSED_PATH, &"tab_focused", written, errors)
	_save(tombstone(), TOMBSTONE_PATH, &"tombstone", written, errors)
	# Milestone 20 step 6: the Torchlit Stone cursors (the kinds and the KILL and pressed frames).
	var cursors := StonePainter.cursors()
	for file_name: String in cursors:
		_save(cursors[file_name], UiCursors.DIR + file_name + ".png", StringName("cursor_" + file_name), written,
				errors)
	written[&"errors"] = errors
	return written


## The UiGlyphs atlas ([constant UiGlyphs.ATLAS_SIZE], white on transparency).
static func glyph_atlas() -> Image:
	var image := Image.create_empty(UiGlyphs.ATLAS_SIZE.x, UiGlyphs.ATLAS_SIZE.y, false, Image.FORMAT_RGBA8)
	var art := _all_glyph_art()
	for glyph: StringName in UiGlyphs.GLYPHS:
		var cell: Rect2i = UiGlyphs.GLYPHS[glyph]
		var rows: PackedStringArray = art.get(glyph, PackedStringArray())
		var alpha := _DISABLED_ALPHA if String(glyph).ends_with("_disabled") else 1.0
		_blit(image, rows, cell.position, {"#": Color(1.0, 1.0, 1.0, alpha)})
	return image


## The threat-stripe tile: a 4×4 white diagonal pattern (two pixels on, two off).
static func stripes() -> Image:
	var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	for y in 4:
		for x in 4:
			if (x + y) % 4 < 2:
				image.set_pixel(x, y, Color.WHITE)
	return image


## The cooldown sweep: a white 32×32 square (UI_DESIGN 10.4 CooldownSweep).
static func sweep() -> Image:
	var image := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	return image


## The TargetCard panel: the tooltip fill, a 1-px border_hi frame and a danger top edge (12×12, 9-slice 4/4/4/4).
static func target_card() -> Image:
	var image := Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
	image.fill(UiPalette.TIP_BG)
	for i in 12:
		image.set_pixel(i, 11, UiPalette.BORDER_HI)
		image.set_pixel(0, i, UiPalette.BORDER_HI)
		image.set_pixel(11, i, UiPalette.BORDER_HI)
	for x in 12:
		image.set_pixel(x, 0, UiPalette.DANGER)
	return image


## The selected tab of a focused window: the panel fill, 1-px border sides, a 2-px accent top and no bottom edge
## (16×20, 9-slice 4/4/4/2).
static func tab_focused() -> Image:
	var image := Image.create_empty(16, 20, false, Image.FORMAT_RGBA8)
	image.fill(UiPalette.PANEL)
	for y in 20:
		image.set_pixel(0, y, UiPalette.BORDER)
		image.set_pixel(15, y, UiPalette.BORDER)
	for x in 16:
		image.set_pixel(x, 0, UiPalette.ACCENT)
		image.set_pixel(x, 1, UiPalette.ACCENT)
	return image


## Addition (UI_DESIGN 27.6): the Graveyard's stone: the raised panel fill inside a 2-px border_hi border, its top
## corners a quarter circle of [constant TOMBSTONE_RADIUS] stepped on whole pixels, transparent outside, the foot
## square ([constant TOMBSTONE_SIZE], 9-slice 40/48/40/6: the corners keep the arch, the middle stretches).
static func tombstone() -> Image:
	var size := TOMBSTONE_SIZE
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			if not _in_stone(x, y, 0):
				continue
			var inner := _in_stone(x, y, TOMBSTONE_BORDER)
			image.set_pixel(x, y, UiPalette.PANEL_RAISED if inner else UiPalette.BORDER_HI)
	return image


# Whether the pixel ([param x], [param y]) lies inside the stone's shape shrunk by [param inset] pixels: a rectangle
# whose top corners are quarter circles (centred [constant TOMBSTONE_RADIUS] in from the top and the sides; the
# pixel's centre decides).
static func _in_stone(x: int, y: int, inset: int) -> bool:
	var size := TOMBSTONE_SIZE
	if x < inset or y < inset or x >= size.x - inset or y >= size.y - inset:
		return false
	var radius := float(TOMBSTONE_RADIUS - inset)
	var top := float(TOMBSTONE_RADIUS)
	if y + 0.5 >= top:
		return true
	var left := x + 0.5 < size.x / 2.0
	var centre_x := float(TOMBSTONE_RADIUS) if left else float(size.x - TOMBSTONE_RADIUS)
	var inside_x := x + 0.5 <= centre_x if left else x + 0.5 >= centre_x
	if not inside_x:
		return y >= inset
	return Vector2(x + 0.5 - centre_x, y + 0.5 - top).length() <= radius


## The 16×16 image of the cursor [param kind].
static func cursor(kind: StringName) -> Image:
	var image := Image.create_empty(UiCursors.SIZE, UiCursors.SIZE, false, Image.FORMAT_RGBA8)
	match kind:
		&"blocked", &"no_drop":
			_forbidden(image)
		&"target":
			_crosshair(image, UiPalette.ACCENT, false)
		&"target_invalid":
			_crosshair(image, UiPalette.DANGER, true)
		_:
			var rows := PackedStringArray(CURSOR_ART.get(kind, CURSOR_ART[&"arrow"]))
			_blit(image, rows, Vector2i.ZERO, _cursor_colors())
	return image


# --- Helpers -------------------------------------------------------------------------------------------------------


static func _save(image: Image, path: String, key: StringName, written: Dictionary, errors: PackedStringArray) -> void:
	var error := image.save_png(path)
	if error != OK:
		errors.append("%s: %s" % [path, error_string(error)])
		return
	written[key] = path


## Every 8×8 and 11×11 design, including the ones derived by symmetry.
static func _all_glyph_art() -> Dictionary:
	var art := {}
	for glyph: StringName in GLYPH_ART:
		art[glyph] = PackedStringArray(GLYPH_ART[glyph])
	for glyph: StringName in BOX_ART:
		art[glyph] = PackedStringArray(BOX_ART[glyph])
	var east: PackedStringArray = art[&"arrow_e"]
	var west := _mirror_x(east)
	var north := _transpose(west)
	art[&"arrow_w"] = west
	art[&"arrow_n"] = north
	art[&"arrow_s"] = _mirror_y(north)
	var north_east: PackedStringArray = art[&"arrow_ne"]
	art[&"arrow_nw"] = _mirror_x(north_east)
	art[&"arrow_se"] = _mirror_y(north_east)
	art[&"arrow_sw"] = _mirror_x(_mirror_y(north_east))
	var right: PackedStringArray = art[&"tri_right"]
	art[&"tri_left"] = _mirror_x(right)
	var down := _transpose(right)
	art[&"tri_down"] = down
	art[&"tri_up"] = _mirror_y(down)
	for glyph: StringName in [&"checkbox_off", &"checkbox_on", &"radio_off", &"radio_on"]:
		art[StringName(String(glyph) + "_disabled")] = art[glyph]
	return art


static func _mirror_x(rows: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for row: String in rows:
		var flipped := ""
		for i in range(row.length() - 1, -1, -1):
			flipped += row[i]
		out.append(flipped)
	return out


static func _mirror_y(rows: PackedStringArray) -> PackedStringArray:
	var out := rows.duplicate()
	out.reverse()
	return out


static func _transpose(rows: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	if rows.is_empty():
		return out
	for x in rows[0].length():
		var column := ""
		for row: String in rows:
			column += row[x]
		out.append(column)
	return out


## Writes the grid [param rows] at [param origin]: each character found in [param colors] becomes that colour.
static func _blit(image: Image, rows: PackedStringArray, origin: Vector2i, colors: Dictionary) -> void:
	for y in rows.size():
		var row := rows[y]
		for x in row.length():
			var key := row[x]
			if colors.has(key):
				image.set_pixel(origin.x + x, origin.y + y, colors[key])


static func _cursor_colors() -> Dictionary:
	return {
		"K": UiPalette.BORDER_LO, "W": UiPalette.TEXT, "A": UiPalette.ACCENT, "G": UiPalette.SUCCESS,
		"Y": UiPalette.GOLD, "B": UiPalette.INFO, "R": UiPalette.DANGER, "D": UiPalette.TEXT_DIM,
	}


## A red ring with a diagonal bar, outlined (the blocked and no-drop cursors), centred on (7.5, 7.5).
static func _forbidden(image: Image) -> void:
	var centre := Vector2(7.5, 7.5)
	for y in 16:
		for x in 16:
			var offset := Vector2(x, y) - centre
			var distance := offset.length()
			var on_bar := absf(offset.x - offset.y) <= 1.1 and distance < 5.5
			if (distance >= 5.0 and distance <= 7.0) or on_bar:
				image.set_pixel(x, y, UiPalette.DANGER)
	_outline(image, UiPalette.BORDER_LO)


## A crosshair: a thin ring with four ticks and an open centre, outlined; [param barred] adds a diagonal bar.
static func _crosshair(image: Image, ink: Color, barred: bool) -> void:
	var centre := Vector2(7.5, 7.5)
	for y in 16:
		for x in 16:
			var offset := Vector2(x, y) - centre
			var distance := offset.length()
			var ring := distance >= 4.6 and distance <= 5.6
			var tick := (absf(offset.x) < 1.0 and absf(offset.y) > 2.0 and absf(offset.y) < 7.6) \
					or (absf(offset.y) < 1.0 and absf(offset.x) > 2.0 and absf(offset.x) < 7.6)
			var bar := barred and absf(offset.x - offset.y) <= 0.8 and distance < 4.6
			if ring or tick or bar:
				image.set_pixel(x, y, ink)
	_outline(image, UiPalette.BORDER_LO)


## Surrounds every opaque pixel with [param ink] on its transparent 4-neighbours.
static func _outline(image: Image, ink: Color) -> void:
	var size := image.get_size()
	var marks: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			if image.get_pixel(x, y).a > 0.0:
				continue
			for direction: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var other := Vector2i(x, y) + direction
				if other.x >= 0 and other.y >= 0 and other.x < size.x and other.y < size.y \
						and image.get_pixel(other.x, other.y).a > 0.0 and image.get_pixel(other.x, other.y) != ink:
					marks.append(Vector2i(x, y))
					break
	for spot: Vector2i in marks:
		image.set_pixel(spot.x, spot.y, ink)
