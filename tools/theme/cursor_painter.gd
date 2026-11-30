extends RefCounted
## DD's Torchlit Stone cursor set (DD milestone 20 step 6; UI_DESIGN 12.1, 32.7), kept for Boss Extermination: GDD §17.6
## reuses DD's 17 cursors at 16 px. Phase C1 moved the cursor drawing out of DD's stone painter (retired with the
## stone skin) unchanged, with the stone palette's colours it drew with pinned here ([constant DD_BRASS_HI]...), so the
## Kelp & Coral palette does not repaint the cursors: the drawings stay DD's to the pixel. tools/build_theme.gd draws
## them on every build through tools/theme/skin_painter.gd's paint_all.
##
## Reproducible: no RNG, whole 8-bit colour steps; two runs write the same bytes. No class_name: a tool loaded by path.

## Hand-finished cursor files the painter never overwrites (full paths). Empty until an artist finishes one.
const KEEP: Array[String] = []

## DD's Torchlit Stone colours the cursors are drawn with (DD's UiPalette values, UI_DESIGN 31.2): brass, lit and
## shadowed; the parchment text ramp; danger, success, info and the gold accent; the outline.
const DD_BRASS_HI := Color("#F0CF7C")
const DD_BRASS := Color("#B88A3E")
const DD_BRASS_LO := Color("#6A4719")
const DD_TEXT := Color("#EDE4D0")
const DD_TEXT_MUTED := Color("#A89F92")
const DD_TEXT_DIM := Color("#6E665F")
const DD_DANGER := Color("#E25544")
const DD_SUCCESS := Color("#7BD66A")
const DD_INFO := Color("#8FC8FF")
const DD_ACCENT := Color("#F2C14E")
const DD_OUTLINE := Color("#07060A")



## Addition (milestone 20 step 6; ARCHITECTURE §39.7): draws the cursor set of [method cursors] into
## [code]<dir>/<name>.png[/code] (UiCursors.DIR's file names: the 17 kinds and the frames of UiCursors.FRAMES) and
## returns the paths written; a file that cannot be written is reported with push_warning and left out. A path in
## [constant KEEP] is never overwritten. tools/build_theme.gd runs it on every build (skin_painter's paint_all), so a
## rebuild keeps the Torchlit Stone cursors.
static func paint_cursors(dir: String) -> PackedStringArray:
	var written := PackedStringArray()
	DirAccess.make_dir_recursive_absolute(dir)
	var drawn := cursors()
	for file_name: String in drawn:
		var path := dir.path_join(file_name + ".png")
		if KEEP.has(path):
			continue
		var error := (drawn[file_name] as Image).save_png(path)
		if error != OK:
			push_warning("cursor_painter: %s could not be written (%s)." % [path, error_string(error)])
			continue
		written.append(path)
	return written


## Addition (milestone 20 step 6): every cursor image by file name (RGBA8, 16×16): the 17 kinds of UiCursors.KINDS
## and the two extra frames of UiCursors.FRAMES ([code]attack_kill[/code], the KILL hover's brighter sword with a
## 1-px brass glow round its outline;
## [code]arrow_pressed[/code], the arrow 1 px down and right while a mouse button is held). Each is a silhouette of
## [constant CURSOR_ART]'s materials, shaded as lit from the top left ([method _shade_material]) and closed by a 1-px
## [code]border_lo[/code] outline on its open sides, so it reads on any tile. The drawings keep 12.1's hotspots: the
## arrow's tip at (0, 0), the pointing finger's at (5, 0), the boot's sole over (8, 14), the sword's point at (2, 2),
## the open hand's middle finger at (6, 1), the eye's pupil at (6, 6), the I-beam's stem at (4, 8), the rest centred
## on (8, 8).
static func cursors() -> Dictionary:
	var out := {}
	for kind: String in CURSOR_ART:
		out[kind] = cursor_image(StringName(kind))
	out["attack"] = _sword()
	out["blocked"] = _cross_mark(Vector2(7.5, 7.5), 4.5, &"R")
	out["target"] = _crosshair_mark(&"B", false)
	out["target_invalid"] = _crosshair_mark(&"R", true)
	out["attack_kill"] = _glowing(_brighter(out["attack"], CURSOR_KILL_LIGHT), DD_BRASS_HI)
	out["arrow_pressed"] = _shifted(out["arrow"], Vector2i(1, 1))
	return out


## Addition: the cursor [param kind] drawn from [constant CURSOR_ART] (a kind it lacks: an empty image).
static func cursor_image(kind: StringName) -> Image:
	var image := _canvas(CURSOR_SIDE, CURSOR_SIDE, Color(0, 0, 0, 0))
	var rows: Array = CURSOR_ART.get(String(kind), [])
	if rows.is_empty():
		return image
	_paint_rows(image, rows)
	var grid := _material_grid(rows)
	_paint_grid(image, grid)
	return _finish_cursor(image, grid)


## The cursors' side, in pixels (UiCursors.SIZE).
const CURSOR_SIDE := 16
## How far the KILL frame lightens the sword toward white (UI_DESIGN 32.7: "a brighter frame").
const CURSOR_KILL_LIGHT := 0.45
## The materials of the cursor art: a letter → [lit, body, shade]; each pixel takes its body colour, the lit one where
## its left or top neighbour is open (the outline or the outside) and the shade where its right or bottom neighbour is.
## B brass (the gauntlets, frames, the crosshair), S pale stone and steel (blades, stairs, the I-beam), M leather (the
## boot, cuffs, the door's planks), R the danger red, G the success green.
const CURSOR_MATERIALS := {
	"B": [DD_BRASS_HI, DD_BRASS, DD_BRASS_LO],
	"S": [DD_TEXT, DD_TEXT_MUTED, DD_TEXT_DIM],
	"M": [Color("#C79262"), Color("#A06E42"), Color("#6E4824")],
	"R": [Color("#F2826F"), DD_DANGER, Color("#9A3127")],
	"G": [Color("#A8EB9B"), DD_SUCCESS, Color("#4C9A40")],
}
## The flat colours of the cursor art (never shaded): K the outline, W the eye's white, I its iris, A gold sand, w the
## hourglass's empty glass, n the door's dark plank lines, h a brass rivet or handle.
const CURSOR_FLATS := {
	"K": DD_OUTLINE, "W": DD_TEXT, "I": DD_INFO, "A": DD_ACCENT,
	"w": Color("#4E4757"), "n": Color("#3B2412"), "h": DD_BRASS_HI,
}
## The hand-drawn cursors (16 rows of 16): a material letter of [constant CURSOR_MATERIALS], a flat colour of
## [constant CURSOR_FLATS], or "." for transparency. The outline missing round a silhouette is added by
## [method _finish_cursor]; an explicit K draws the inner lines (fingers, planks). The sword, the red cross and the
## crosshairs are computed ([method _sword], [method _cross_mark], [method _crosshair_mark]).
const CURSOR_ART := {
	# The arrow: the classic pointer silhouette in brass, its tip at the hotspot (0, 0); 15 rows, so the pressed
	# frame (1 px down and right) keeps its whole outline.
	"arrow": [
		"K...............",
		"KK..............",
		"KBK.............",
		"KBBK............",
		"KBBBK...........",
		"KBBBBK..........",
		"KBBBBBK.........",
		"KBBBBBBK........",
		"KBBBBBBBK.......",
		"KBBBBBKKKK......",
		"KBBKBBK.........",
		"KBK.KBBK........",
		"KK..KBBK........",
		"K....KBBK.......",
		".....KKK........",
		"................",
	],
	# A brass gauntlet pointing up, the fingertip on the hotspot (5, 0), a leather cuff.
	"hand": [
		".....KK.........",
		"....KBBK........",
		"....KBBK........",
		"....KBBK........",
		"....KBBKKK......",
		"....KBBKBBKKK...",
		".KK.KBBKBBKBBK..",
		"KBBKKBBBBBKBBK..",
		"KBBBKBBBBBBBBK..",
		".KBBBBBBBBBBBK..",
		"..KBBBBBBBBBBK..",
		"..KBBBBBBBBBK...",
		"...KBBBBBBBBK...",
		"....KMMMMMMK....",
		"....KMMMMMMK....",
		"....KKKKKKKK....",
	],
	# An open brass hand, the middle finger's tip on the hotspot (6, 1).
	"interact": [
		"......KK........",
		"...KKKBBKKK.....",
		"..KBBKBBKBBK....",
		"..KBBKBBKBBKKK..",
		"..KBBKBBKBBKBBK.",
		"..KBBKBBKBBKBBK.",
		"..KBBKBBKBBKBBK.",
		"..KBBBBBBBBBBBK.",
		"KKKBBBBBBBBBBBK.",
		"KBBBBBBBBBBBBBK.",
		".KBBBBBBBBBBBBK.",
		"..KBBBBBBBBBBBK.",
		"...KBBBBBBBBBK..",
		"....KMMMMMMMK...",
		"....KMMMMMMMK...",
		"....KKKKKKKKK...",
	],
	# A brass hand reaching down, its fingers curled to grab what lies on the cell (centred on (8, 8)).
	"pickup": [
		"................",
		"......KKKKK.....",
		".....KMMMMMK....",
		"....KBBBBBBBK...",
		"...KBBBBBBBBBK..",
		"..KBBBBBBBBBBBK.",
		"..KBBBBBBBBBBBK.",
		"..KBBKBBKBBKBBK.",
		"..KBBKBBKBBKBBK.",
		"...KBKBBKBBKBK..",
		"....KKBBKBBKK...",
		".....KKKKKKK....",
		"......KAAAK.....",
		".....KAAAAAK....",
		"......KAAAK.....",
		".......KKK......",
	],
	# A leather boot with a brass fold, its sole on the hotspot's row (8, 14).
	"move": [
		"................",
		"................",
		"...KKKKKK.......",
		"...KBBBBK.......",
		"...KMMMMK.......",
		"...KMMMMK.......",
		"...KMMMMK.......",
		"...KMMMMK.......",
		"...KMMMMK.......",
		"...KMMMMMKK.....",
		"...KMMMMMMMKK...",
		"...KMMMMMMMMMK..",
		"...KMMMMMMMMMK..",
		"...KKKKKKKKKKK..",
		"................",
		"................",
	],
	# Pale stone stairs going down to the right, centred on (8, 8).
	"descend": [
		"................",
		"................",
		"................",
		"..KKKK..........",
		"..KSSK..........",
		"..KSSKKKK.......",
		"..KSSSSSK.......",
		"..KSSSSSKKKK....",
		"..KSSSSSSSSK....",
		"..KSSSSSSSSKKKK.",
		"..KSSSSSSSSSSSK.",
		"..KSSSSSSSSSSSK.",
		"..KKKKKKKKKKKKK.",
		"................",
		"................",
		"................",
	],
	# An arched door of leather-dark planks with a brass handle, centred on (8, 8).
	"exit": [
		"................",
		".....KKKKKK.....",
		"....KMMMMMMK....",
		"...KMMMMMMMMK...",
		"...KMMnMMnMMK...",
		"...KMMnMMnMMK...",
		"...KMMnMMnMMK...",
		"...KMMnMMnMMK...",
		"...KMMnMMnhMK...",
		"...KMMnMMnMMK...",
		"...KMMnMMnMMK...",
		"...KMMnMMnMMK...",
		"...KMMMMMMMMK...",
		"...KKKKKKKKKK...",
		"................",
		"................",
	],
	# An eye, its pupil on the hotspot (6, 6).
	"look": [
		"................",
		"................",
		"...KKKKKKK......",
		".KKWWWWWWWKK....",
		"KWWWWKKKWWWWK...",
		"KWWWKIIIKWWWK...",
		"KWWWKIKIKWWWK...",
		"KWWWKIIIKWWWK...",
		".KWWWKKKWWWK....",
		"..KKWWWWWKK.....",
		"....KKKKK.......",
		"................",
		"................",
		"................",
		"................",
		"................",
	],
	# A closed brass fist (dragging), centred on (8, 8).
	"grab": [
		"................",
		"................",
		"................",
		"....KK.KK.KK....",
		"...KBBKBBKBBK...",
		"...KBBKBBKBBKK..",
		".KKKBBBBBBBBBBK.",
		"KBBKBBBBBBBBBBK.",
		"KBBBBBBBBBBBBBK.",
		".KBBBBBBBBBBBBK.",
		"..KBBBBBBBBBBK..",
		"...KBBBBBBBBK...",
		"....KMMMMMMK....",
		"....KKKKKKKK....",
		"................",
		"................",
	],
	# The fist with a green check at its lower right (a drop the target takes).
	"drop_ok": [
		"................",
		"................",
		"................",
		"....KK.KK.KK....",
		"...KBBKBBKBBK...",
		"...KBBKBBKBBKK..",
		".KKKBBBBBBBBBBK.",
		"KBBKBBBBBBBBBBK.",
		"KBBBBBBBBBBBKKKK",
		".KBBBBBBBBBKGGGK",
		"..KBBBBBKK.KGGK.",
		"...KBBBKGGKGGK..",
		"....KMMKGGGGK...",
		"....KKKKKGGK....",
		"........KKK.....",
		"................",
	],
	# The fist with a red cross at its lower right (a drop the target refuses).
	"no_drop": [
		"................",
		"................",
		"................",
		"....KK.KK.KK....",
		"...KBBKBBKBBK...",
		"...KBBKBBKBBKK..",
		".KKKBBBBBBBBBBK.",
		"KBBKBBBBBBBBBBK.",
		"KBBBBBBBBBKK.KK.",
		".KBBBBBBBKRRKRRK",
		"..KBBBBBBKKRRRK.",
		"...KBBBBBBKRRK..",
		"....KMMMMKRRRRK.",
		"....KKKKKRRKKRRK",
		"..........KK..KK",
		"................",
	],
	# A brass-capped hourglass, gold sand running, centred on (8, 8).
	"busy": [
		"................",
		"...KKKKKKKKKK...",
		"...KBBBBBBBBK...",
		"...KKKKKKKKKK...",
		"....KwAAAAwK....",
		"....KwwAAwwK....",
		".....KwAAwK.....",
		"......KAwK......",
		"......KwAK......",
		".....KwwAwK.....",
		"....KwwAAwwK....",
		"....KwAAAAwK....",
		"...KKKKKKKKKK...",
		"...KBBBBBBBBK...",
		"...KKKKKKKKKK...",
		"................",
	],
	# A pale I-beam, its stem on the hotspot's column (4, 8).
	"text": [
		"................",
		".KKK.KKK........",
		".KSSKSSK........",
		"..KKSKK.........",
		"...KSK..........",
		"...KSK..........",
		"...KSK..........",
		"...KSK..........",
		"...KSK..........",
		"...KSK..........",
		"...KSK..........",
		"...KSK..........",
		"..KKSKK.........",
		".KSSKSSK........",
		".KKK.KKK........",
		"................",
	],
}


# The sword of the attack cursor (UI_DESIGN 32.7): its point on the hotspot (2, 2), a 2-px steel blade along the
# diagonal to the brass guard across it, a leather grip and a brass pommel at the lower right.
static func _sword() -> Image:
	var image := _canvas(CURSOR_SIDE, CURSOR_SIDE, Color(0, 0, 0, 0))
	var grid := _empty_grid()
	for y in CURSOR_SIDE:
		for x in CURSOR_SIDE:
			var along := x + y
			var across := x - y
			var material := ""
			if across >= 0 and across <= 1 and along >= 4 and along <= 19:
				material = "S"
			elif along >= 20 and along <= 21 and across >= -5 and across <= 6:
				material = "B"
			elif across >= 0 and across <= 1 and along >= 22 and along <= 24:
				material = "M"
			elif x >= 13 and y >= 13 and x <= 14 and y <= 14:
				material = "B"
			if not material.is_empty():
				grid[y][x] = material
	_paint_grid(image, grid)
	_finish_cursor(image, grid)
	# The blade's two pixel rows: its upper edge catches the light, its lower edge is the steel's body, the point bright.
	for y in CURSOR_SIDE:
		for x in CURSOR_SIDE:
			if String(grid[y][x]) == "S":
				image.set_pixel(x, y, DD_TEXT if x - y == 1 or x + y <= 5 else DD_TEXT_MUTED)
	return image


# A 2-px X of [param material] round [param centre], reaching [param reach] px each way (the blocked cursor).
static func _cross_mark(centre: Vector2, reach: float, material: StringName) -> Image:
	var image := _canvas(CURSOR_SIDE, CURSOR_SIDE, Color(0, 0, 0, 0))
	var grid := _empty_grid()
	for y in CURSOR_SIDE:
		for x in CURSOR_SIDE:
			var offset := Vector2(x, y) - centre
			if absf(offset.x) > reach or absf(offset.y) > reach:
				continue
			if absf(offset.x - offset.y) <= 1.25 or absf(offset.x + offset.y) <= 1.25:
				grid[y][x] = String(material)
	_paint_grid(image, grid)
	return _finish_cursor(image, grid)


# A crosshair of [param material] (UI_DESIGN 32.7: brass, red when the aim is invalid): a ring with four ticks
# outside it and a 2×2 dot in the middle of (8, 8); [param barred] trades the dot for the diagonal bar of an invalid aim.
static func _crosshair_mark(material: StringName, barred: bool) -> Image:
	var image := _canvas(CURSOR_SIDE, CURSOR_SIDE, Color(0, 0, 0, 0))
	var grid := _empty_grid()
	var centre := Vector2(7.5, 7.5)
	for y in CURSOR_SIDE:
		for x in CURSOR_SIDE:
			var offset := Vector2(x, y) - centre
			var distance := offset.length()
			var ring := distance >= 3.9 and distance <= 5.1
			var tick := (absf(offset.x) < 1.0 and absf(offset.y) > 5.0 and absf(offset.y) < 7.0) \
					or (absf(offset.y) < 1.0 and absf(offset.x) > 5.0 and absf(offset.x) < 7.0)
			var middle := not barred and absf(offset.x) < 1.0 and absf(offset.y) < 1.0
			var bar := barred and absf(offset.x + offset.y) <= 0.75 and distance < 3.9
			if ring or tick or middle or bar:
				grid[y][x] = String(material)
	_paint_grid(image, grid)
	return _finish_cursor(image, grid)


# A copy of [param image] whose every pixel but the outline is lightened toward white by [param amount].
static func _brighter(image: Image, amount: float) -> Image:
	var out := image.duplicate() as Image
	for y in out.get_height():
		for x in out.get_width():
			var pixel := out.get_pixel(x, y)
			if pixel.a > 0.0 and pixel != DD_OUTLINE:
				out.set_pixel(x, y, _lit(pixel, amount))
	return out


# A copy of [param image] with a 1-px glow of [param ink] round its outline (every transparent pixel beside an
# outline pixel on a side): the KILL frame's halo, which tells it from the plain sword at a glance.
static func _glowing(image: Image, ink: Color) -> Image:
	var out := image.duplicate() as Image
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				continue
			for side: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var other := Vector2i(x, y) + side
				if other.x < 0 or other.y < 0 or other.x >= image.get_width() or other.y >= image.get_height():
					continue
				if image.get_pixel(other.x, other.y) == DD_OUTLINE:
					out.set_pixel(x, y, ink)
					break
	return out


# A copy of [param image] moved by [param offset] (what leaves the image is cut).
static func _shifted(image: Image, offset: Vector2i) -> Image:
	var out := _canvas(image.get_width(), image.get_height(), Color(0, 0, 0, 0))
	out.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size() - offset), offset)
	return out


static func _empty_grid() -> Array:
	var grid := []
	for y in CURSOR_SIDE:
		var row := []
		row.resize(CURSOR_SIDE)
		row.fill("")
		grid.append(row)
	return grid


# The material letters of [param rows] as a grid ("" where the row has no material).
static func _material_grid(rows: Array) -> Array:
	var grid := _empty_grid()
	for y in mini(rows.size(), CURSOR_SIDE):
		var row: String = rows[y]
		for x in mini(row.length(), CURSOR_SIDE):
			if CURSOR_MATERIALS.has(row[x]):
				grid[y][x] = row[x]
	return grid


# Writes the flat colours of [param rows] (the materials are shaded by [method _finish_cursor]).
static func _paint_rows(image: Image, rows: Array) -> void:
	for y in mini(rows.size(), CURSOR_SIDE):
		var row: String = rows[y]
		if row.length() != CURSOR_SIDE:
			push_error("cursor_painter: a cursor row is %d wide, not %d: '%s'." % [row.length(), CURSOR_SIDE, row])
		for x in mini(row.length(), CURSOR_SIDE):
			var key := row[x]
			if CURSOR_FLATS.has(key):
				image.set_pixel(x, y, CURSOR_FLATS[key])


# Marks [param grid]'s material pixels as opaque in [param image] (their colour comes in [method _finish_cursor]).
static func _paint_grid(image: Image, grid: Array) -> void:
	for y in CURSOR_SIDE:
		for x in CURSOR_SIDE:
			if not String(grid[y][x]).is_empty():
				image.set_pixel(x, y, CURSOR_MATERIALS[grid[y][x]][1])


# Shades every material pixel of [param grid] ([method _shade_material]), then closes the silhouette with the 1-px
# outline wherever a transparent pixel touches a coloured one on a side.
static func _finish_cursor(image: Image, grid: Array) -> Image:
	for y in CURSOR_SIDE:
		for x in CURSOR_SIDE:
			var material := String(grid[y][x])
			if not material.is_empty():
				image.set_pixel(x, y, _shade_material(grid, image, x, y, material))
	var marks: Array[Vector2i] = []
	for y in CURSOR_SIDE:
		for x in CURSOR_SIDE:
			if image.get_pixel(x, y).a > 0.0:
				continue
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var other := Vector2i(x, y) + step
				if other.x < 0 or other.y < 0 or other.x >= CURSOR_SIDE or other.y >= CURSOR_SIDE:
					continue
				var pixel := image.get_pixel(other.x, other.y)
				if pixel.a > 0.0 and pixel != DD_OUTLINE:
					marks.append(Vector2i(x, y))
					break
	for spot: Vector2i in marks:
		image.set_pixel(spot.x, spot.y, DD_OUTLINE)
	return image


# The colour of the material pixel ([param x], [param y]), lit from the top left: lit when more of its left and top
# neighbours are open (the outline or the outside) than of its right and bottom ones, shaded when fewer, else the
# body colour. A box comes out bevelled (its top and left edges lit, its right and bottom ones shaded).
static func _shade_material(grid: Array, image: Image, x: int, y: int, material: String) -> Color:
	var ramp: Array = CURSOR_MATERIALS[material]
	var open := func(px: int, py: int) -> int:
		if px < 0 or py < 0 or px >= CURSOR_SIDE or py >= CURSOR_SIDE:
			return 1
		if String(grid[py][px]) == material:
			return 0
		var pixel := image.get_pixel(px, py)
		return 1 if pixel.a <= 0.0 or pixel == DD_OUTLINE else 0
	var lit: int = open.call(x - 1, y) + open.call(x, y - 1)
	var shade: int = open.call(x + 1, y) + open.call(x, y + 1)
	if lit > shade:
		return ramp[0]
	if shade > lit:
		return ramp[2]
	return ramp[1]


# --- Drawing helpers (whole pixels, 8-bit colour steps) ------------------------------------------------------------


static func _canvas(width: int, height: int, fill: Color) -> Image:
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	image.fill(fill)
	return image


# [param base] mixed toward white by [param amount] (0..1), in whole 8-bit steps, alpha kept.
static func _lit(base: Color, amount: float) -> Color:
	return _mix(base, Color(1, 1, 1, base.a), amount)


# [param from] mixed toward [param to] by [param amount], in whole 8-bit steps; the alpha is [param from]'s.
static func _mix(from: Color, to: Color, amount: float) -> Color:
	return Color8(roundi(lerpf(from.r8, to.r8, amount)), roundi(lerpf(from.g8, to.g8, amount)),
			roundi(lerpf(from.b8, to.b8, amount)), from.a8)
