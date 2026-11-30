extends RefCounted
## Draws the placeholder skin images (UI_DESIGN 11.4, 12.1) as pixel art, for tools/build_theme.gd: the UiGlyphs
## atlas (white 1-px glyphs on transparency, tinted at runtime), the 16×16 cursor set (baked colours: cursors are not
## tinted), the threat stripes of the health bar and the white cooldown-sweep square. Each image is written as a PNG
## under res://ui/skin/, where a pixel-art skin replaces it file for file.
##
## Glyphs and cursors are written as character grids, so the art can be read and edited in this file; the circles
## of the cursor set are computed.
##
## The cursor files are DD's Torchlit Stone set (GDD §17.6 reuses DD's 17 cursors), drawn by
## tools/theme/cursor_painter.gd ([method paint_all] writes them with the KILL and pressed frames); [constant CURSOR_ART]
## and [method cursor] keep DD's older placeholder drawings for reference only. Phase C1 retired the stone-only images
## (the target card, the focused tab, the Graveyard's stone): the Kelp & Coral painter draws those parts.

const CursorPainter := preload("res://tools/theme/cursor_painter.gd")

## Where the images go.
const SKIN_DIR := "res://ui/skin/"
## The cursor images' folder.
const CURSOR_DIR := "res://ui/skin/cursors/"
## The threat-stripe tile of HpBar (white diagonal stripes, tinted by the bar's threat colour).
const STRIPES_PATH := "res://ui/skin/stripes.png"
## The cooldown sweep texture (a white square, tinted by the hotbar veil colour).
const SWEEP_PATH := "res://ui/skin/cooldown_sweep.png"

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
## ([code]&"glyphs"[/code], [code]&"stripes"[/code], [code]&"sweep"[/code] and [code]&"cursor_<kind>"[/code]); a
## failed write is reported in [code]&"errors"[/code] (a PackedStringArray).
static func paint_all() -> Dictionary:
	var written := {}
	var errors := PackedStringArray()
	DirAccess.make_dir_recursive_absolute(SKIN_DIR)
	DirAccess.make_dir_recursive_absolute(CURSOR_DIR)
	_save(glyph_atlas(), UiGlyphs.ATLAS_PATH, &"glyphs", written, errors)
	_save(stripes(), STRIPES_PATH, &"stripes", written, errors)
	_save(sweep(), SWEEP_PATH, &"sweep", written, errors)
	# DD's Torchlit Stone cursors (the kinds and the KILL and pressed frames), kept by GDD §17.6.
	var cursors := CursorPainter.cursors()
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
