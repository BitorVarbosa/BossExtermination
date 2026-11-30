extends RefCounted
## The Torchlit Stone skin (DECISIONS SK5, SK6; UI_DESIGN 31.2, 31.3): draws every stylebox texture of the skin at 1×
## from the part recipes of UI_DESIGN 31.3 into [code]<styles_dir>/<Variation>/<item>.png[/code], the texture route of
## ui/README.md. tools/build_theme.gd runs it with [code]-- --paint=stone[/code]; the theme build then turns each file
## into a StyleBoxTexture with the 9-slice margins, stretch modes and expand margins of tools/theme/theme_recipes.gd.
##
## Reproducible: the stone grain comes from a hash of the pixel and the part's name, never from an RNG, and every
## colour is mixed in whole 8-bit steps, so two runs write the same bytes. The colours are UiPalette's (the tokens of
## 31.2 and the literal fills of 31.2 and 31.3), so a colours-only reskin reaches every texture.
##
## A pixel artist may hand-finish any file: list it in [constant KEEP] and the painter never overwrites it again.
## Parts the skin leaves to their flat recipe (scrims, drop targets, the queued frame, rows' selection bars...) are not
## drawn here. No class_name: a tool loaded by path (ARCHITECTURE §38.3).
##
## Milestone 18 step 3 (the finishing touches, docs/status/ui_touches.md; ARCHITECTURE §38.4): the windows' and
## dialogs' hard 3-px shadow is part of their frame texture (drawn outside the rect through expand margins); the
## focused main-menu button's texture carries the gold pointer and the warm glow ([method menu_focus]); the
## separators' centred brass diamond, which a 9-slice cannot place, is a theme icon ([method icons], drawn by
## RuleOrnament); and [method paint_logo] draws the wordmark, [code]ui/skin/logo.png[/code].

const Recipes := preload("res://tools/theme/theme_recipes.gd")

## Hand-finished files the painter never overwrites, as paths relative to the styles folder
## ([code]"WindowPanel/panel.png"[/code]), to the icons folder, or as full paths. Empty until an artist finishes one.
const KEEP: Array[String] = []

## The carved window and dialog frame's texture side (8 + a 32-px grain tile + 8), without its shadow.
const FRAME_SIZE := 48
## The hard shadow under windows and dialogs (UI_DESIGN 31.3): its offset to the bottom right, in px.
const SHADOW := 3
## The frames that drop the shadow (UI_DESIGN 31.3's first row).
const SHADOWED := [&"WindowPanel", &"DialogPanel", &"DialogPanelDanger", &"PromptPanel", &"QuantityPanel"]
## The main-menu focus texture (UI_DESIGN 31.5): how far left of the button it starts (the pointer and its outline),
## where the glow starts on the button (the carved divider's column) and how far it fades.
const POINTER_SPAN := 10
const GLOW_FROM := 36
const GLOW_LENGTH := 160
## The glow's strongest alpha (UI_DESIGN 31.5: up to 16 %).
const GLOW_ALPHA := 0.16
## The 4×4 Bayer matrix of the dithers (UI_DESIGN 31.6), thresholds (n + 0.5) / 16.
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## The logo's text and the variation whose font and size it is drawn from (UI_DESIGN 31.5: Jersey 10 at 56).
const LOGO_WORDS := ["DAILY", "DUNGEON"]
const LOGO_TOKEN := &"display"
## The box the DisplayLabel logo took (UI_DESIGN 4.2, 4.1: 285×60); logo.png is that box with a 1-px border all
## round ([constant LOGO_BORDER]), so the letters keep their pixels when it is placed 1 px up and left of the box.
const LOGO_BOX := Vector2i(285, 60)
const LOGO_BORDER := 1
## The letters' extrusion, straight down, in px (UI_DESIGN 31.5).
const LOGO_DEPTH := 3
## A card's texture side (4 + a 24-px grain tile + 4).
const CARD_SIZE := 32
## The tick spacing of the bar fills (UI_DESIGN 31.3: a tick every 22 px).
const TICK_EVERY := 22
## The tombstone's arch radius (as the placeholder's, tools/theme/skin_painter.gd).
const TOMBSTONE_RADIUS := 40
## Grain specks per thousand pixels (light and dark each); half the specks run 2 px wide.
const GRAIN_PER_MILLE := 45

## The buttons drawn with the default stone states, by variation: texture size.
const ACTION_BUTTONS := {
	&"Button": Vector2i(16, 21), &"ActionButton": Vector2i(16, 21), &"FeatureChip": Vector2i(16, 21),
	&"OptionButton": Vector2i(24, 21), &"PixelOptionButton": Vector2i(24, 21), &"CommandButton": Vector2i(40, 28),
	&"StepperButton": Vector2i(16, 16), &"IconButtonSmall": Vector2i(16, 16),
}
## The card-like toggles (selected = pressed) drawn as cards.
const CARD_TOGGLES := [&"ProfileCard", &"ApplicantCard", &"PartyCard", &"RosterTile", &"GoodsTile"]
## Their dashed counterparts (the reserved slot, the applicants and Go solo tiles).
const DASHED_TOGGLES := [&"RosterTileDashed", &"GoodsTileDashed"]


## Draws every part into [code]<styles_dir>/<Variation>/<item>.png[/code] and returns the paths written. A path in
## [param keep] (full, or relative to [param styles_dir]) is skipped; with [param only], only those variations are
## drawn. A file that cannot be written is reported with push_warning and left out of the result
## ([method planned] lists what a run should write).
static func paint(styles_dir: String, keep: PackedStringArray,
		only: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var written := PackedStringArray()
	var parts := images()
	for relative: String in _selected(parts, styles_dir, keep, only):
		var path := styles_dir.path_join(relative)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var image: Image = parts[relative.get_basename()]
		var error := image.save_png(path)
		if error != OK:
			push_warning("stone_painter: %s could not be written (%s)." % [path, error_string(error)])
			continue
		written.append(path)
	return written


## The paths [method paint] writes for the same arguments, without writing anything.
static func planned(styles_dir: String, keep: PackedStringArray,
		only: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var out := PackedStringArray()
	for relative: String in _selected(images(), styles_dir, keep, only):
		out.append(styles_dir.path_join(relative))
	return out


## Addition (step 3): draws every icon of [method icons] into [code]<icons_dir>/<Variation>/<item>.png[/code] (the
## icon route of ui/README.md) and returns the paths written, with [method paint]'s keep and only rules.
static func paint_icons(icons_dir: String, keep: PackedStringArray,
		only: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var written := PackedStringArray()
	var parts := icons()
	for relative: String in _selected(parts, icons_dir, keep, only):
		var path := icons_dir.path_join(relative)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var image: Image = parts[relative.get_basename()]
		var error := image.save_png(path)
		if error != OK:
			push_warning("stone_painter: %s could not be written (%s)." % [path, error_string(error)])
			continue
		written.append(path)
	return written


## Addition (step 3): the paths [method paint_icons] writes for the same arguments.
static func planned_icons(icons_dir: String, keep: PackedStringArray,
		only: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var out := PackedStringArray()
	for relative: String in _selected(icons(), icons_dir, keep, only):
		out.append(icons_dir.path_join(relative))
	return out


## Addition (step 3, UI_DESIGN 31.3): the skin's icons, [code]"Variation/item"[/code] -> its Image (RGBA8, 1×): the
## 3×3 brass diamond a separator's groove carries in its middle (the theme icon [code]ornament[/code] of
## TipSeparator, MenuSeparator and HSeparator, drawn by RuleOrnament: a 9-slice cannot keep it centred).
static func icons() -> Dictionary:
	var parts := {}
	var diamond := _canvas(3, 3, Color(0, 0, 0, 0))
	_diamond(diamond, Vector2i.ZERO)
	for type: StringName in [&"TipSeparator", &"MenuSeparator", &"HSeparator"]:
		parts["%s/ornament" % type] = diamond
	return parts


## Addition (step 3, UI_DESIGN 31.5, DECISIONS SK10): the focused main-menu button's texture, for a button
## [param height] px tall: the 1-px [code]accent[/code] frame of the button, drawn from [constant POINTER_SPAN] px left
## of it (the theme's expand margin), with the pointer there, a 5×9 gold arrow (its top half [code]brass_hi[/code],
## the rest [code]accent[/code], outlined in [code]border_lo[/code]) whose tip stands 4 px left of the button, centred
## on it; and the warm [code]glow[/code] over the button's face from the carved divider (x [constant GLOW_FROM]) to
## the right, each pixel lit at [constant GLOW_ALPHA] or left alone by the 4×4 Bayer dither, the lit share falling
## with the square of the distance over [constant GLOW_LENGTH] px. Its 9-slice left margin
## (theme_recipes.MENU_FOCUS_LEFT) covers the pointer and the glow, so they are drawn 1:1; an 8-px middle and a 4-px
## right edge follow.
static func menu_focus(height: int) -> Image:
	var left := Recipes.MENU_FOCUS_LEFT
	var image := _canvas(left + 8 + 4, height, Color(0, 0, 0, 0))
	var lit := Color8(UiPalette.GLOW.r8, UiPalette.GLOW.g8, UiPalette.GLOW.b8, roundi(GLOW_ALPHA * 255.0))
	for y in range(2, height - 2):
		for d in range(1, GLOW_LENGTH + 1):
			var x := GLOW_FROM + d
			var share := pow(1.0 - float(d) / GLOW_LENGTH, 2.0)
			if share > _threshold(x, y):
				image.set_pixel(POINTER_SPAN + x, y, lit)
	var last := image.get_width() - 1
	_hline(image, POINTER_SPAN, last, 0, UiPalette.ACCENT)
	_hline(image, POINTER_SPAN, last, height - 1, UiPalette.ACCENT)
	_vline(image, POINTER_SPAN, 0, height - 1, UiPalette.ACCENT)
	_vline(image, last, 0, height - 1, UiPalette.ACCENT)
	var keys := {"K": UiPalette.BORDER_LO, "H": UiPalette.BRASS_HI, "A": UiPalette.ACCENT}
	_blit(image, [
		"KK.....",
		"KHK....",
		"KHHK...",
		"KHHHK..",
		"KHHHHK.",
		"KAAAAAK",
		"KAAAAK.",
		"KAAAK..",
		"KAAK...",
		"KAK....",
		"KK.....",
	], Vector2i(0, floori((height - 9) / 2.0) - 1), keys)
	return image


## Addition (step 3, UI_DESIGN 31.5, DECISIONS SK9): draws the logo into [param path] (a PNG): [method logo].
static func paint_logo(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var error := logo().save_png(path)
	if error != OK:
		push_warning("stone_painter: %s could not be written (%s)." % [path, error_string(error)])


## The wordmark of UI_DESIGN 31.5, from the glyph bitmaps of the [code]display[/code] font (Jersey 10 at 56, drawn
## without anti-aliasing as the DisplayLabel drew it) laid out as the label laid them out, so each letter keeps its
## pixels: "DAILY" in the gold ramp, "DUNGEON" in the stone ramp, each ramp cut into 2 dithered bands from the top of
## the letters to the bottom (the 4×4 Bayer matrix), the top edge's pixels 35 % lighter and the left edge's 10 %; a
## 3-px extrusion straight down in the word's three depth colours; a 1-px [code]border_lo[/code] outline around
## letters and extrusion. The image is the label's [constant LOGO_BOX] with a [constant LOGO_BORDER]-px border all
## round.
static func logo() -> Image:
	var size := LOGO_BOX + Vector2i(2 * LOGO_BORDER, 2 * LOGO_BORDER)
	var image := _canvas(size.x, size.y, Color(0, 0, 0, 0))
	var token: Array = Recipes.TYPE_TOKENS[LOGO_TOKEN]
	var file := load(Recipes.FONT_FILES[token[0]]) as FontFile
	if file == null:
		push_error("stone_painter: the logo's font %s cannot be loaded." % Recipes.FONT_FILES[token[0]])
		return image
	var font_size: int = token[1]
	# word[pixel] = the index of the word the letter pixel belongs to.
	var word := {}
	var pen := 0.0
	var baseline := roundi(file.get_ascent(font_size)) + LOGO_BORDER
	var text := " ".join(LOGO_WORDS)
	var index := 0
	for i in text.length():
		if text[i] == " ":
			index += 1
		var glyph := file.get_glyph_index(font_size, text.unicode_at(i), 0)
		_letter_pixels(file, font_size, glyph, Vector2i(roundi(pen) + LOGO_BORDER, baseline), index, word, size)
		pen += file.get_glyph_advance(0, font_size, glyph).x
		if i + 1 < text.length():
			var after := file.get_glyph_index(font_size, text.unicode_at(i + 1), 0)
			pen += file.get_kerning(0, font_size, Vector2i(glyph, after)).x
	var ramps: Array = [UiPalette.LOGO_GOLD, UiPalette.LOGO_STONE]
	var depths: Array = [UiPalette.LOGO_GOLD_DEPTH, UiPalette.LOGO_STONE_DEPTH]
	var tops := {}
	var bottoms := {}
	for spot: Vector2i in word:
		var w: int = word[spot]
		tops[w] = mini(int(tops.get(w, spot.y)), spot.y)
		bottoms[w] = maxi(int(bottoms.get(w, spot.y)), spot.y)
	for spot: Vector2i in word:
		var w: int = word[spot]
		var ramp: Array = ramps[w]
		var rows := maxi(1, int(bottoms[w]) - int(tops[w]))
		var level := 2.0 * float(spot.y - int(tops[w])) / rows
		var band := mini(floori(level), 1)
		var ink: Color = ramp[band + 1] if level - band > _threshold(spot.x, spot.y) else ramp[band]
		if not word.has(spot + Vector2i.UP):
			ink = _lit(ink, 0.35)
		elif not word.has(spot + Vector2i.LEFT):
			ink = _lit(ink, 0.1)
		image.set_pixelv(spot, ink)
	var depth := {}
	for k in range(1, LOGO_DEPTH + 1):
		for spot: Vector2i in word:
			var below := spot + Vector2i(0, k)
			if word.has(below) or depth.has(below) or not Rect2i(Vector2i.ZERO, size).has_point(below):
				continue
			depth[below] = true
			var shades: Array = depths[word[spot]]
			image.set_pixelv(below, shades[k - 1])
	for y in size.y:
		for x in size.x:
			var spot := Vector2i(x, y)
			if word.has(spot) or depth.has(spot):
				continue
			for n: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0),
					Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
				if word.has(spot + n) or depth.has(spot + n):
					image.set_pixelv(spot, UiPalette.BORDER_LO)
					break
	return image


# Adds the ink of [param glyph] at [param origin] (the pen on the baseline, in the image) to [param word] as word
# [param index]; pixels outside [param size] are dropped with a warning.
static func _letter_pixels(file: FontFile, font_size: int, glyph: int, origin: Vector2i, index: int, word: Dictionary,
		size: Vector2i) -> void:
	var key := Vector2i(font_size, 0)
	file.render_glyph(0, key, glyph)
	var texture_index := file.get_glyph_texture_idx(0, key, glyph)
	if texture_index < 0:
		return
	var atlas := file.get_texture_image(0, key, texture_index)
	if atlas == null or atlas.is_empty():
		return
	var uv := file.get_glyph_uv_rect(0, key, glyph)
	var offset := file.get_glyph_offset(0, key, glyph)
	for py in int(uv.size.y):
		for px in int(uv.size.x):
			if atlas.get_pixel(int(uv.position.x) + px, int(uv.position.y) + py).a <= 0.5:
				continue
			var spot := origin + Vector2i(int(offset.x) + px, int(offset.y) + py)
			if Rect2i(Vector2i.ONE, size - 2 * Vector2i.ONE).has_point(spot):
				word[spot] = index
			else:
				push_warning("stone_painter: the logo's letters leave its box at %s." % spot)


# The 4×4 Bayer threshold at canvas pixel ([param x], [param y]): (n + 0.5) / 16.
static func _threshold(x: int, y: int) -> float:
	return (BAYER[posmod(y, 4) * 4 + posmod(x, 4)] + 0.5) / 16.0


# --- Cursors (milestone 20 step 6; DECISIONS JU14; UI_DESIGN 12.1, 32.7) -------------------------------------------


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
			push_warning("stone_painter: %s could not be written (%s)." % [path, error_string(error)])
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
	out["attack_kill"] = _glowing(_brighter(out["attack"], CURSOR_KILL_LIGHT), UiPalette.BRASS_HI)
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
	"B": [UiPalette.BRASS_HI, UiPalette.BRASS, UiPalette.BRASS_LO],
	"S": [UiPalette.TEXT, UiPalette.TEXT_MUTED, UiPalette.TEXT_DIM],
	"M": [Color("#C79262"), Color("#A06E42"), Color("#6E4824")],
	"R": [Color("#F2826F"), UiPalette.DANGER, Color("#9A3127")],
	"G": [Color("#A8EB9B"), UiPalette.SUCCESS, Color("#4C9A40")],
}
## The flat colours of the cursor art (never shaded): K the outline, W the eye's white, I its iris, A gold sand, w the
## hourglass's empty glass, n the door's dark plank lines, h a brass rivet or handle.
const CURSOR_FLATS := {
	"K": UiPalette.BORDER_LO, "W": UiPalette.TEXT, "I": UiPalette.INFO, "A": UiPalette.ACCENT,
	"w": Color("#4E4757"), "n": Color("#3B2412"), "h": UiPalette.BRASS_HI,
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
				image.set_pixel(x, y, UiPalette.TEXT if x - y == 1 or x + y <= 5 else UiPalette.TEXT_MUTED)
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
			if pixel.a > 0.0 and pixel != UiPalette.BORDER_LO:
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
				if image.get_pixel(other.x, other.y) == UiPalette.BORDER_LO:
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
			push_error("stone_painter: a cursor row is %d wide, not %d: '%s'." % [row.length(), CURSOR_SIDE, row])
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
				if pixel.a > 0.0 and pixel != UiPalette.BORDER_LO:
					marks.append(Vector2i(x, y))
					break
	for spot: Vector2i in marks:
		image.set_pixel(spot.x, spot.y, UiPalette.BORDER_LO)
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
		return 1 if pixel.a <= 0.0 or pixel == UiPalette.BORDER_LO else 0
	var lit: int = open.call(x - 1, y) + open.call(x, y - 1)
	var shade: int = open.call(x + 1, y) + open.call(x, y + 1)
	if lit > shade:
		return ramp[0]
	if shade > lit:
		return ramp[2]
	return ramp[1]


## Every part of the skin: [code]"Variation/item"[/code] -> its Image (RGBA8, at 1×).
static func images() -> Dictionary:
	var parts := {}
	_frames(parts)
	_title_bars(parts)
	_tab_sets(parts)
	_close_button(parts)
	_cards(parts)
	_wells(parts)
	_sidebar(parts)
	_rules(parts)
	_buttons(parts)
	_main_menu(parts)
	_rows_and_tiles(parts)
	_slots(parts)
	_bars(parts)
	_scrollbars(parts)
	_chips(parts)
	return parts


# The relative file names ("Variation/item.png") of [param parts] a run writes, sorted.
static func _selected(parts: Dictionary, styles_dir: String, keep: PackedStringArray,
		only: PackedStringArray) -> PackedStringArray:
	var keys := PackedStringArray(parts.keys())
	keys.sort()
	var out := PackedStringArray()
	for key: String in keys:
		if not only.is_empty() and not only.has(key.get_slice("/", 0)):
			continue
		var relative := key + ".png"
		if keep.has(relative) or keep.has(styles_dir.path_join(relative)):
			continue
		out.append(relative)
	return out


# --- 31.3 Windows, dialogs, title bars, tabs -----------------------------------------------------------------------


static func _frames(parts: Dictionary) -> void:
	var stone := with_shadow(carved_frame(UiPalette.BORDER, UiPalette.BORDER_HI, UiPalette.STONE_LO, 1))
	for type: StringName in [&"WindowPanel", &"DialogPanel", &"PromptPanel", &"QuantityPanel"]:
		parts["%s/panel" % type] = stone
	parts["DialogPanelDanger/panel"] = with_shadow(carved_frame(_shade(UiPalette.DANGER, 0.55), UiPalette.DANGER,
			_shade(UiPalette.DANGER, 0.3), 2))
	parts["TombstonePanel/panel"] = tombstone()


## Addition (step 3, UI_DESIGN 31.3): [param frame] with the hard shadow of windows and dialogs, [constant SHADOW]
## px wider and taller: [constant UiPalette.WINDOW_SHADOW] wherever the frame, moved [constant SHADOW] px right and
## down, covers a pixel the frame leaves clear (the rounded corners follow). The theme build draws it outside the
## control's rect through expand margins (0/0/3/3), so no layout moves.
static func with_shadow(frame: Image) -> Image:
	var size := frame.get_size()
	var image := _canvas(size.x + SHADOW, size.y + SHADOW, Color(0, 0, 0, 0))
	image.blit_rect(frame, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
	var bounds := Rect2i(Vector2i.ZERO, size)
	for y in image.get_height():
		for x in image.get_width():
			var own := Vector2i(x, y)
			var cast := own - Vector2i(SHADOW, SHADOW)
			if bounds.has_point(own) and frame.get_pixelv(own).a > 0.0:
				continue
			if bounds.has_point(cast) and frame.get_pixelv(cast).a > 0.0:
				image.set_pixelv(own, UiPalette.WINDOW_SHADOW)
	return image


## Addition (UI_DESIGN 27.6, the Graveyard's stone): the placeholder's arched panel (its top corners quarter circles
## of [constant TOMBSTONE_RADIUS], 9-slice 40/48/40/6) carved in Torchlit Stone: an outline, a bevel lit on the left
## and the arch, shadowed on the right and the foot, the stone's body, then the grained raised fill. 112×86, so the
## tiled middle is a 32×32 grain.
static func tombstone() -> Image:
	var size := Vector2i(112, 86)
	var grained := _canvas(size.x, size.y, UiPalette.PANEL_RAISED)
	_grain(grained, Rect2i(Vector2i.ZERO, size), UiPalette.PANEL_RAISED, 51)
	var image := _canvas(size.x, size.y, Color(0, 0, 0, 0))
	for y in size.y:
		for x in size.x:
			if not _in_arch(x, y, 0, size):
				continue
			var ink := grained.get_pixel(x, y)
			if not _in_arch(x, y, 1, size):
				ink = UiPalette.BORDER_LO
			elif not _in_arch(x, y, 2, size):
				var lit := y < TOMBSTONE_RADIUS or (x < size.x / 2.0 and y < size.y - 2)
				ink = UiPalette.BORDER_HI if lit else UiPalette.STONE_LO
			elif not _in_arch(x, y, 3, size):
				ink = UiPalette.BORDER
			image.set_pixel(x, y, ink)
	return image


# Whether (x, y) lies in the tombstone's shape of [param size] shrunk by [param inset] px: a rectangle whose top
# corners are quarter circles centred [constant TOMBSTONE_RADIUS] in from the top and the sides (the pixel's centre
# decides), as tools/theme/skin_painter.gd draws the placeholder.
static func _in_arch(x: int, y: int, inset: int, size: Vector2i) -> bool:
	if x < inset or y < inset or x >= size.x - inset or y >= size.y - inset:
		return false
	var top := float(TOMBSTONE_RADIUS)
	if y + 0.5 >= top:
		return true
	var left := x + 0.5 < size.x / 2.0
	var centre_x := top if left else float(size.x - TOMBSTONE_RADIUS)
	var beside := x + 0.5 > centre_x if left else x + 0.5 < centre_x
	if beside:
		return true
	return Vector2(x + 0.5 - centre_x, y + 0.5 - top).length() <= float(TOMBSTONE_RADIUS - inset)


## The 5-px carved frame (UI_DESIGN 31.3): ring 0 [code]border_lo[/code]; ring 1 the bevel ([param lit] top and left,
## [param shade] bottom and right); ring 2 [param body]; ring 3 the bevel reversed (a groove); ring 4
## [constant UiPalette.FRAME_INNER]; the grained panel inside; an 8×8 brass rivet plate in each corner, the window's
## outermost corner pixel left clear (rounded).
static func carved_frame(body: Color, lit: Color, shade: Color, salt: int) -> Image:
	var side := FRAME_SIZE
	var image := _canvas(side, side, body)
	_ring(image, 0, UiPalette.BORDER_LO)
	_bevel(image, 1, lit, shade)
	_bevel(image, 3, shade, lit)
	_ring(image, 4, UiPalette.FRAME_INNER)
	_grain(image, Rect2i(5, 5, side - 10, side - 10), UiPalette.PANEL, salt)
	var far := side - 8
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(far, 0), Vector2i(0, far), Vector2i(far, far)]:
		_rivet_plate(image, corner)
	var last := side - 1
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(last, 0), Vector2i(0, last), Vector2i(last, last)]:
		image.set_pixelv(corner, Color(0, 0, 0, 0))
	return image


# An 8×8 brass plate, lit at the top left, its corners rounded; "." keeps the frame's pixel.
static func _rivet_plate(image: Image, origin: Vector2i) -> void:
	var rows := [
		".KKKKKK.",
		"KHHHHHBK",
		"KHBBBBLK",
		"KHBHBBLK",
		"KHBBLBLK",
		"KHBBBBLK",
		"KBLLLLLK",
		".KKKKKK.",
	]
	_blit(image, rows, origin, _brass_keys())


static func _title_bars(parts: Dictionary) -> void:
	parts["WindowTitleBar/panel"] = title_bar(UiPalette.BORDER_LO)
	parts["WindowTitleBarFocused/panel"] = title_bar(UiPalette.ACCENT)


## The 16-px title slab (UI_DESIGN 31.3): a lit top line, a 3-step dither from
## [constant UiPalette.TITLE_SLAB_TOP] to [constant UiPalette.TITLE_SLAB_BOTTOM], and a [param bottom] line
## ([code]border_lo[/code]; the focused window's [code]accent[/code]). 16×16, 9-slice 4/4/4/4, tiled across.
static func title_bar(bottom: Color) -> Image:
	var top := UiPalette.TITLE_SLAB_TOP
	var low := UiPalette.TITLE_SLAB_BOTTOM
	var steps: Array[Color] = [top, _mix(top, low, 1.0 / 3.0), _mix(top, low, 2.0 / 3.0), low]
	# Each row: [upper step, lower step]; a row with two different steps is a checkerboard dither.
	var rows: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 1),
			Vector2i(1, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2),
			Vector2i(2, 3), Vector2i(2, 3), Vector2i(3, 3)]
	var image := _canvas(16, 16, top)
	_hline(image, 0, 15, 0, UiPalette.TITLE_SLAB_LIGHT)
	for i in rows.size():
		var pair := rows[i]
		for x in 16:
			var upper := (x + i) % 2 == 0
			image.set_pixel(x, 1 + i, steps[pair.x] if upper else steps[pair.y])
	_hline(image, 0, 15, 15, bottom)
	return image


static func _tab_sets(parts: Dictionary) -> void:
	var plain := {
		&"tab_selected": tab_selected(UiPalette.BRASS_HI, UiPalette.BRASS_LO),
		&"tab_unselected": tab_slab(UiPalette.BUTTON_BEVEL_LO),
		&"tab_hovered": tab_slab(UiPalette.BUTTON_FILL),
		&"tab_disabled": tab_slab(_shade(UiPalette.PANEL, 0.7)),
		&"tab_focus": _frame_only(16, 20, UiPalette.ACCENT, 1),
	}
	for type: StringName in [&"WindowTabs", &"SettingsTabs", &"TabBar"]:
		_put(parts, type, plain)
	var focused := plain.duplicate()
	focused[&"tab_selected"] = tab_selected(UiPalette.ACCENT, UiPalette.BRASS)
	_put(parts, &"WindowTabsFocused", focused)


## The selected tab (UI_DESIGN 31.3): the grained panel fill, a [param top] line over a [param under] line
## ([code]brass_hi[/code] over [code]brass_lo[/code]; the focused window's [code]accent[/code] over [code]brass[/code]),
## lit and shadowed sides, open at the bottom so it joins the panel below. 16×20, 9-slice 4/4/4/2.
static func tab_selected(top: Color, under: Color) -> Image:
	var image := _canvas(16, 20, UiPalette.PANEL)
	_grain(image, Rect2i(2, 3, 12, 17), UiPalette.PANEL, 3)
	_hline(image, 0, 15, 0, UiPalette.BORDER_LO)
	_hline(image, 1, 14, 1, top)
	_hline(image, 1, 14, 2, under)
	_vline(image, 0, 0, 19, UiPalette.BORDER_LO)
	_vline(image, 15, 0, 19, UiPalette.BORDER_LO)
	_vline(image, 1, 3, 19, UiPalette.BORDER_HI)
	_vline(image, 14, 3, 19, UiPalette.STONE_LO)
	return image


## An unselected tab (UI_DESIGN 31.3): a darker slab of [param fill] whose top sits 2 px lower than the selected
## tab's, outlined, a lit line under its top. 16×20, 9-slice 4/4/4/2.
static func tab_slab(fill: Color) -> Image:
	var image := _canvas(16, 20, Color(0, 0, 0, 0))
	_box(image, Rect2i(0, 2, 16, 18), fill)
	_hline(image, 1, 14, 3, _lit(fill, 0.1))
	_hline(image, 0, 15, 2, UiPalette.BORDER_LO)
	_hline(image, 0, 15, 19, UiPalette.BORDER_LO)
	_vline(image, 0, 2, 19, UiPalette.BORDER_LO)
	_vline(image, 15, 2, 19, UiPalette.BORDER_LO)
	return image


static func _close_button(parts: Dictionary) -> void:
	var rest := _well(12, 12, UiPalette.INSET, UiPalette.BORDER_LO)
	var hot := _well(12, 12, UiPalette.INSET, UiPalette.DANGER)
	var held := _well(12, 12, UiPalette.PANEL, UiPalette.DANGER)
	_put(parts, &"WindowCloseButton", {&"normal": rest, &"hover": hot, &"pressed": held, &"hover_pressed": held,
			&"disabled": rest})


# --- 31.3 Cards, tooltips, toasts, menus ---------------------------------------------------------------------------


static func _cards(parts: Dictionary) -> void:
	var raised := card(CARD_SIZE, CARD_SIZE, UiPalette.PANEL_RAISED, UiPalette.BORDER_LO, 11)
	for type: StringName in [&"CardPanel", &"PayrollBox"]:
		parts["%s/panel" % type] = raised
	# Panels that float over other panels (tooltips, menus) take the lit stone on their bevel, so their edge reads
	# against the stone beneath (the placeholder framed them in border_hi).
	var floating := card(CARD_SIZE, CARD_SIZE, UiPalette.PANEL_RAISED, UiPalette.BORDER_LO, 11, UiPalette.BORDER_HI)
	for type: StringName in [&"TipPanel", &"TipComparePanel", &"TooltipPanel"]:
		parts["%s/panel" % type] = floating
	parts["PayrollBoxShort/panel"] = card(CARD_SIZE, CARD_SIZE, UiPalette.PANEL_RAISED, UiPalette.DANGER, 12)
	parts["CastPanel/panel"] = card(CARD_SIZE, CARD_SIZE, UiPalette.PANEL_RAISED, UiPalette.ACCENT, 13)
	parts["BoutStrip/panel"] = card(CARD_SIZE, CARD_SIZE, Color(UiPalette.PANEL, 0.92), UiPalette.BORDER_LO, 14)
	var target := card(CARD_SIZE, CARD_SIZE, UiPalette.PANEL_RAISED, UiPalette.BORDER_LO, 15)
	_hline(target, 2, CARD_SIZE - 3, 0, UiPalette.DANGER)
	parts["TargetCard/panel"] = target
	# Toasts: 9-slice 6/3/3/3; the code draws the kind's 3-px stripe over the left edge.
	parts["ToastPanel/panel"] = card(33, 21, UiPalette.TOAST_BG, UiPalette.BORDER_LO, 16)
	var menu := card(30, 30, UiPalette.MENU_BG, UiPalette.BORDER_LO, 17, UiPalette.BORDER_HI)
	parts["MenuPanel/panel"] = menu
	parts["PopupMenu/panel"] = menu
	var banner := _canvas(8, 8, UiPalette.HINT_BG)
	for spec: Vector2i in [Vector2i(0, 7), Vector2i(1, 6)]:
		var ink := UiPalette.BRASS_LO if spec.x == 0 else UiPalette.BORDER
		_hline(banner, 0, 7, spec.x, ink)
		_hline(banner, 0, 7, spec.y, ink)
	parts["FloorBannerPanel/panel"] = banner


## A card (UI_DESIGN 31.3): ring 0 [param outline] ([code]border_lo[/code], or a state colour); ring 1 the bevel
## ([param lit], [code]border[/code] by default, top and left; [code]stone_lo[/code] bottom and right); the grained
## [param fill]; a 2×2 brass dot in each corner, its top-left pixel [code]brass_hi[/code].
static func card(width: int, height: int, fill: Color, outline: Color, salt: int,
		lit: Color = UiPalette.BORDER) -> Image:
	var image := _canvas(width, height, fill)
	_grain(image, Rect2i(2, 2, width - 4, height - 4), fill, salt)
	_ring(image, 0, outline)
	_bevel(image, 1, lit, UiPalette.STONE_LO)
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(width - 2, 0), Vector2i(0, height - 2),
			Vector2i(width - 2, height - 2)]:
		_blit(image, ["HB", "BL"], corner, _brass_keys())
	return image


# --- 31.3 Wells, fields, the sidebar, rules ------------------------------------------------------------------------


static func _wells(parts: Dictionary) -> void:
	parts["InsetPanel/panel"] = _well(9, 9, UiPalette.INSET, Color(0, 0, 0, 0))
	var field := {
		&"normal": _well(9, 9, UiPalette.INSET, Color(0, 0, 0, 0)),
		&"focus": _frame_only(9, 9, UiPalette.ACCENT, 1),
		&"read_only": _well(9, 9, UiPalette.PANEL, Color(0, 0, 0, 0)),
	}
	for type: StringName in [&"LineEdit", &"PixelLineEdit", &"QuantityField"]:
		_put(parts, type, field)
	_put(parts, &"PixelLineEditError", {
		&"normal": _well(9, 9, UiPalette.INSET, UiPalette.DANGER),
		&"focus": _frame_only(9, 9, UiPalette.DANGER, 1),
		&"read_only": _well(9, 9, UiPalette.PANEL, UiPalette.DANGER),
	})
	parts["MinimapFrame/panel"] = _well(8, 8, UiPalette.VOID, Color(0, 0, 0, 0))
	for spec: Array in [[&"StripeBox", UiPalette.WARNING], [&"StripeBoxDanger", UiPalette.DANGER]]:
		var box := _well(12, 9, UiPalette.INSET, Color(0, 0, 0, 0))
		_box(box, Rect2i(0, 0, 3, 9), spec[1])
		parts["%s/panel" % spec[0]] = box


## A recessed well of [param fill] (UI_DESIGN 31.3 InsetPanel): dark top and left, light bottom and right; with an
## opaque [param outline], ring 0 is that colour instead (a field's error, the close button's hover).
static func _well(width: int, height: int, fill: Color, outline: Color) -> Image:
	var image := _canvas(width, height, fill)
	if outline.a > 0.0:
		_ring(image, 0, outline)
		_bevel(image, 1, UiPalette.INSET_SHADOW, UiPalette.INSET_LIGHT)
	else:
		_bevel(image, 0, UiPalette.INSET_SHADOW, UiPalette.INSET_LIGHT)
	return image


static func _sidebar(parts: Dictionary) -> void:
	# A 5-px stone edge on the left, a 5×5 brass rivet every 120 px, the grained fill (9-slice 5/0/0/0, tiled).
	var image := _canvas(37, 120, UiPalette.PANEL)
	_grain(image, Rect2i(5, 0, 32, 120), UiPalette.PANEL, 21)
	var edge: Array[Color] = [UiPalette.BORDER_LO, UiPalette.BORDER_HI, UiPalette.BORDER, UiPalette.STONE_LO,
			UiPalette.FRAME_INNER]
	for x in edge.size():
		_vline(image, x, 0, 119, edge[x])
	_blit(image, [".KKK.", "KHHBK", "KHBLK", "KBLLK", ".KKK."], Vector2i(0, 57), _brass_keys())
	parts["SidebarPanel/panel"] = image


static func _rules(parts: Dictionary) -> void:
	# SectionHeader: the groove (border_lo over border) under the 11-px text line, closed by a 3×3 brass diamond at
	# the right end (9-slice 0/0/8/0).
	var header := _canvas(16, 13, Color(0, 0, 0, 0))
	_hline(header, 0, 12, 11, UiPalette.BORDER_LO)
	_hline(header, 0, 12, 12, UiPalette.BORDER)
	_diamond(header, Vector2i(13, 10))
	parts["SectionHeader/normal"] = header
	# Separators: the same groove the whole width (9-slice 0/0/0/0); its brass diamond in the middle is the theme icon
	# `ornament` (step 3: [method icons], drawn by RuleOrnament; a 9-slice cannot centre one).
	var rule := _canvas(16, 3, Color(0, 0, 0, 0))
	_hline(rule, 0, 15, 1, UiPalette.BORDER_LO)
	_hline(rule, 0, 15, 2, UiPalette.BORDER)
	for type: StringName in [&"TipSeparator", &"MenuSeparator", &"HSeparator"]:
		parts["%s/separator" % type] = rule


static func _diamond(image: Image, origin: Vector2i) -> void:
	_blit(image, [".H.", "HBL", ".L."], origin, _brass_keys())


# --- 31.2 / 31.3 Buttons --------------------------------------------------------------------------------------------


static func _buttons(parts: Dictionary) -> void:
	for type: StringName in ACTION_BUTTONS:
		var face: Vector2i = ACTION_BUTTONS[type]
		var states := stone_states(face)
		if type == &"CommandButton":
			# Pressed is a lasting state here, "its window is open" (UI_DESIGN 10.3): the pressed face keeps the
			# accent outline the placeholder had, so the open window's button still reads in gold.
			var open := button(face, UiPalette.BUTTON_PRESSED, UiPalette.BUTTON_BEVEL_LO, UiPalette.BUTTON_BEVEL_HI,
					UiPalette.ACCENT)
			states[&"pressed"] = open
			states[&"hover_pressed"] = open
		if type == &"OptionButton" or type == &"PixelOptionButton":
			for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
				states[StringName(String(state) + "_mirrored")] = states[state]
		_put(parts, type, states)
	var size := Vector2i(16, 21)
	# The filled buttons keep an outline in their own colour (the placeholder's accent and danger borders), so the
	# default and the destructive action still read apart from the stone ones; their focus frame is 2 px.
	_put(parts, &"PrimaryButton", filled_states(size, UiPalette.PRIMARY_BG, UiPalette.PRIMARY_HOVER,
			UiPalette.PRIMARY_PRESSED, UiPalette.BRASS_LO, UiPalette.BRASS, UiPalette.BRASS))
	var danger := filled_states(size, UiPalette.DANGER_BG, UiPalette.DANGER_HOVER, UiPalette.DANGER_PRESSED,
			_mix(UiPalette.DANGER_BG, UiPalette.DANGER, 0.4), _mix(UiPalette.DANGER_BG, UiPalette.DANGER, 0.55),
			_shade(UiPalette.DANGER, 0.8))
	_put(parts, &"DangerButton", danger)
	_put(parts, &"HoldButton", danger)
	_put(parts, &"HotbarWaitButton", {
		&"normal": hotbar_well(), &"hover": _hotbar_frame(hotbar_well(), UiPalette.BUTTON_HOVER_BEVEL),
		&"pressed": _hotbar_frame(hotbar_well(), UiPalette.BORDER_HI),
		&"hover_pressed": _hotbar_frame(hotbar_well(), UiPalette.BORDER_HI), &"disabled": hotbar_well(),
		&"focus": _frame_only(40, 40, UiPalette.ACCENT, 2),
	})


## The six states of a stone button of [param size] (UI_DESIGN 31.2): normal, hover, pressed (the bevel reversed),
## hover_pressed, disabled and the 1-px [code]accent[/code] focus frame.
static func stone_states(size: Vector2i) -> Dictionary:
	var held := button(size, UiPalette.BUTTON_PRESSED, UiPalette.BUTTON_BEVEL_LO, UiPalette.BUTTON_BEVEL_HI)
	return {
		&"normal": button(size, UiPalette.BUTTON_FILL, UiPalette.BUTTON_BEVEL_HI, UiPalette.BUTTON_BEVEL_LO),
		&"hover": button(size, UiPalette.PANEL_HOVER, UiPalette.BUTTON_HOVER_BEVEL, UiPalette.BUTTON_BEVEL_LO),
		&"pressed": held,
		&"hover_pressed": held,
		&"disabled": _disabled_button(size),
		&"focus": _frame_only(size.x, size.y, UiPalette.ACCENT, 1),
	}


## The states of a filled button (PrimaryButton, DangerButton, HoldButton): its own fills with the stone bevel shape,
## lit by [param lit] ([param lit_hover] when hovered), outlined in [param outline]; the 2-px focus frame of 10.3
## (review R4).
static func filled_states(size: Vector2i, fill: Color, hover: Color, pressed: Color, lit: Color,
		lit_hover: Color, outline: Color) -> Dictionary:
	var held := button(size, pressed, _shade(pressed, 0.5), lit, outline)
	return {
		&"normal": button(size, fill, lit, _shade(fill, 0.5), outline),
		&"hover": button(size, hover, lit_hover, _shade(fill, 0.5), outline),
		&"pressed": held,
		&"hover_pressed": held,
		&"disabled": _disabled_button(size),
		&"focus": _frame_only(size.x, size.y, UiPalette.ACCENT, 2),
	}


## A button face (UI_DESIGN 31.2): ring 0 [param outline]; ring 1 the bevel ([param lit] top and left, [param shade]
## bottom and right); the [param fill] with its lower half 8 % darker.
static func button(size: Vector2i, fill: Color, lit: Color, shade: Color,
		outline: Color = UiPalette.BORDER_LO) -> Image:
	var image := _canvas(size.x, size.y, fill)
	var half := floori(size.y / 2.0)
	_box(image, Rect2i(0, half, size.x, size.y - half), _shade(fill, 0.92))
	_ring(image, 0, outline)
	_bevel(image, 1, lit, shade)
	return image


static func _disabled_button(size: Vector2i) -> Image:
	var fill := _shade(UiPalette.PANEL, 0.85)
	return button(size, fill, _lit(fill, 0.06), _shade(fill, 0.6))


static func _main_menu(parts: Dictionary) -> void:
	for type: StringName in [&"MainMenuButton", &"MainMenuButtonAlly"]:
		var edge := UiPalette.ALLY if type == &"MainMenuButtonAlly" else UiPalette.BORDER_LO
		var held := tablet(UiPalette.BUTTON_PRESSED, UiPalette.BUTTON_BEVEL_LO, UiPalette.BUTTON_BEVEL_HI,
				UiPalette.BORDER_LO)
		var dim := _shade(UiPalette.PANEL, 0.85)
		_put(parts, type, {
			&"normal": tablet(UiPalette.BUTTON_FILL, UiPalette.BUTTON_BEVEL_HI, UiPalette.BUTTON_BEVEL_LO, edge),
			&"hover": tablet(UiPalette.PANEL_HOVER, UiPalette.BUTTON_HOVER_BEVEL, UiPalette.BUTTON_BEVEL_LO, edge),
			&"pressed": held,
			&"hover_pressed": held,
			&"disabled": tablet(dim, _lit(dim, 0.06), _shade(dim, 0.6), UiPalette.BORDER_LO),
			&"focus": menu_focus(36),
		})


## The main-menu tablet (UI_DESIGN 31.3; 9-slice 40/4/4/4, tiled across): a grained button face, the 32×32 icon's
## recessed well at (2, 2), a carved divider at x 35 and 36; the label starts at x 40 (its content margin).
static func tablet(fill: Color, lit: Color, shade: Color, outline: Color) -> Image:
	var image := button(Vector2i(76, 36), fill, lit, shade, outline)
	_grain(image, Rect2i(2, 2, 72, 16), fill, 31)
	_grain(image, Rect2i(2, 18, 72, 16), _shade(fill, 0.92), 32)
	var well := _well(32, 32, UiPalette.INSET, Color(0, 0, 0, 0))
	image.blit_rect(well, Rect2i(0, 0, 32, 32), Vector2i(2, 2))
	_vline(image, 35, 2, 33, UiPalette.BORDER_LO)
	_vline(image, 36, 2, 33, lit)
	return image


# --- Rows, cards that toggle, tiles --------------------------------------------------------------------------------


static func _rows_and_tiles(parts: Dictionary) -> void:
	for spec: Array in [[&"ListRow", 34], [&"ListRowCompact", 21]]:
		var hover := _canvas(16, spec[1], UiPalette.PANEL_HOVER)
		_hline(hover, 0, 15, 0, _lit(UiPalette.PANEL_HOVER, 0.08))
		_hline(hover, 0, 15, int(spec[1]) - 1, UiPalette.BUTTON_BEVEL_LO)
		parts["%s/hover" % spec[0]] = hover
	for type: StringName in CARD_TOGGLES:
		_put(parts, type, toggle_card_states(false))
	for type: StringName in DASHED_TOGGLES:
		_put(parts, type, toggle_card_states(true))
	var cell := stone_states(Vector2i(16, 21))
	var chosen := button(Vector2i(16, 21), UiPalette.ACCENT_TILE, UiPalette.BRASS_LO, UiPalette.BUTTON_BEVEL_LO,
			UiPalette.ACCENT)
	cell[&"pressed"] = chosen
	cell[&"hover_pressed"] = chosen
	for type: StringName in [&"PartyStripChip", &"OrderWhoCell"]:
		_put(parts, type, cell)
	var thumb := slot_well(36)
	_put(parts, &"BodyThumb", {
		&"normal": thumb, &"hover": _with_ring(thumb, UiPalette.BORDER_HI, 1),
		&"pressed": _with_ring(thumb, UiPalette.ACCENT, 2), &"hover_pressed": _with_ring(thumb, UiPalette.ACCENT, 2),
		&"disabled": thumb, &"focus": _frame_only(36, 36, UiPalette.ACCENT, 1),
	})


## The states of a card that toggles (ProfileCard, the Guild's cards and tiles, the Market's goods tiles): the card
## of [code]panel_raised[/code]; hover lighter; selected (pressed) with a 2-px [code]accent[/code] frame on
## [code]accent_tile[/code]; disabled keeps the rest look (the text dims), as the placeholder did; [param dashed] draws
## the reserved and Go-solo look, a well with a dashed frame.
static func toggle_card_states(dashed: bool) -> Dictionary:
	var side := CARD_SIZE
	var rest := _dashed(side) if dashed else card(side, side, UiPalette.PANEL_RAISED, UiPalette.BORDER_LO, 41)
	var hover := card(side, side, UiPalette.PANEL_HOVER, UiPalette.BORDER_LO, 42)
	var chosen := _with_ring(card(side, side, UiPalette.ACCENT_TILE, UiPalette.ACCENT, 43), UiPalette.ACCENT, 2)
	var chosen_hover := _with_ring(card(side, side, _lit(UiPalette.ACCENT_TILE, 0.06), UiPalette.ACCENT, 44),
			UiPalette.ACCENT, 2)
	return {
		&"normal": rest, &"hover": hover, &"pressed": chosen, &"hover_pressed": chosen_hover,
		&"disabled": rest, &"focus": _frame_only(side, side, UiPalette.ACCENT, 1),
	}


# A well with a dashed 1-px frame (2 on, 2 off; the 24-px tiled middle keeps the period).
static func _dashed(side: int) -> Image:
	var image := _well(side, side, UiPalette.INSET, Color(0, 0, 0, 0))
	for i in side:
		if i % 4 < 2:
			for spot: Vector2i in [Vector2i(i, 0), Vector2i(i, side - 1), Vector2i(0, i), Vector2i(side - 1, i)]:
				image.set_pixelv(spot, UiPalette.BORDER_HI)
	return image


# --- 31.3 Slots ----------------------------------------------------------------------------------------------------


static func _slots(parts: Dictionary) -> void:
	for type: StringName in [&"ItemSlot", &"EquipSlot"]:
		parts["%s/empty" % type] = slot_well(36)
		parts["%s/normal" % type] = rarity_frame(36)
	parts["HotbarSlot/empty"] = hotbar_well()
	var frame := _hotbar_frame(_canvas(40, 40, Color(0, 0, 0, 0)), UiPalette.BORDER_HI)
	parts["HotbarSlot/normal"] = frame
	parts["HotbarSlotEmpty/normal"] = frame


## A slot's recessed well (UI_DESIGN 31.3): the inset, dark top and left, light bottom and right, an inner shadow.
static func slot_well(side: int) -> Image:
	var image := _well(side, side, UiPalette.INSET, Color(0, 0, 0, 0))
	_hline(image, 1, side - 3, 1, _shade(UiPalette.INSET, 0.6))
	_vline(image, 1, 1, side - 3, _shade(UiPalette.INSET, 0.6))
	return image


## A filled slot's rarity frame, drawn white and tinted at runtime (DECISIONS SK8): ring 0 at 45 % with 6-px corner
## brackets at full strength; transparent inside, so it never hides the icon.
static func rarity_frame(side: int) -> Image:
	var image := _canvas(side, side, Color(0, 0, 0, 0))
	_ring(image, 0, Color(1, 1, 1, 0.45))
	for i in 6:
		for spot: Vector2i in [Vector2i(i, 0), Vector2i(0, i), Vector2i(side - 1 - i, 0), Vector2i(side - 1, i),
				Vector2i(i, side - 1), Vector2i(0, side - 1 - i), Vector2i(side - 1 - i, side - 1),
				Vector2i(side - 1, side - 1 - i)]:
			image.set_pixelv(spot, Color.WHITE)
	return image


## The hotbar slot's well (UI_DESIGN 31.3): a raised 2-px stone frame (outline, bevel) around the recessed gap and
## the inset under the 32×32 icon at (4, 4).
static func hotbar_well() -> Image:
	var image := _canvas(40, 40, UiPalette.INSET)
	_bevel(image, 2, UiPalette.INSET_SHADOW, UiPalette.INSET_LIGHT)
	return _hotbar_frame(image, UiPalette.BORDER_HI)


# The hotbar's 2-px stone frame over [param image]: ring 0 border_lo, ring 1 lit by [param lit], shadowed stone_lo.
static func _hotbar_frame(image: Image, lit: Color) -> Image:
	var out := image.duplicate() as Image
	_ring(out, 0, UiPalette.BORDER_LO)
	_ring(out, 1, UiPalette.BORDER)
	_bevel(out, 1, lit, UiPalette.STONE_LO)
	return out


# --- 31.3 Bars -----------------------------------------------------------------------------------------------------


static func _bars(parts: Dictionary) -> void:
	var specs := [[&"HpBar", UiPalette.HP_BACK, UiPalette.HP, UiPalette.BORDER_LO, 15],
			[&"HpBarLow", UiPalette.HP_BACK, UiPalette.HP, UiPalette.DANGER, 15],
			[&"MpBar", UiPalette.MANA_BACK, UiPalette.MANA, UiPalette.BORDER_LO, 15],
			[&"XpBar", UiPalette.XP_BACK, UiPalette.XP, UiPalette.BORDER_LO, 13]]
	for spec: Array in specs:
		parts["%s/background" % spec[0]] = bar_back(spec[1], spec[3], spec[4])
		parts["%s/fill" % spec[0]] = bar_fill(spec[2], int(spec[4]) - 2)
	var thin := _canvas(4, 3, UiPalette.HP)
	_hline(thin, 0, 3, 0, _lit(UiPalette.HP, 0.38))
	_hline(thin, 0, 3, 2, _shade(UiPalette.HP, 0.68))
	parts["MiniHpBar/fill"] = thin


## A bar's background with its brass end caps (UI_DESIGN 31.3): drawn over the bar's rect grown by the expand
## margins 3/1/3/1 (theme_recipes EXPAND_MARGINS), so the bar's own rect is the [param frame] ring and the
## [param back] inside, with a 1-px inner shadow under the top; each cap is an outlined brass bar 3 px wide and 2 px
## taller than the bar. [param height] is the bar's own height (15 or 13). 16 × (height + 2), 9-slice 4/2/4/2.
static func bar_back(back: Color, frame: Color, height: int) -> Image:
	var width := 16
	var rows := height + 2
	var image := _canvas(width, rows, Color(0, 0, 0, 0))
	_box(image, Rect2i(3, 1, width - 6, height), frame)
	_box(image, Rect2i(4, 2, width - 8, height - 2), back)
	_hline(image, 4, width - 5, 2, _shade(back, 0.54))
	for left: int in [0, width - 3]:
		_box(image, Rect2i(left, 0, 3, rows), UiPalette.BORDER_LO)
		_vline(image, left + (1 if left == 0 else 0), 1, height, UiPalette.BRASS_HI)
		_vline(image, left + (2 if left == 0 else 1), 1, height, UiPalette.BRASS)
		image.set_pixel(left + (2 if left == 0 else 1), height, UiPalette.BRASS_LO)
	# The caps' outline closes over the bar's frame column at the top and bottom rows.
	for x: int in [3, width - 4]:
		image.set_pixel(x, 0, UiPalette.BORDER_LO)
		image.set_pixel(x, rows - 1, UiPalette.BORDER_LO)
	return image


## A bar's fill of [param tint], [param height] rows (UI_DESIGN 31.3): lit in rows (+38 %, +14 %, the colour, -12 %,
## -32 %), a darker tick every [constant TICK_EVERY] px (the tiled middle) and a bright 1-px leading edge (the right
## margin). (1 + 22 + 1) × height, 9-slice 1/1/1/1, tiled across.
static func bar_fill(tint: Color, height: int) -> Image:
	var width := TICK_EVERY + 2
	var image := _canvas(width, height, tint)
	var tones: Array[Color] = []
	for row in height:
		var tone := tint
		if row == 0:
			tone = _lit(tint, 0.38)
		elif row == 1:
			tone = _lit(tint, 0.14)
		elif row == height - 1:
			tone = _shade(tint, 0.68)
		elif row == height - 2:
			tone = _shade(tint, 0.88)
		tones.append(tone)
		_hline(image, 0, width - 1, row, tone)
	for row in range(1, height - 1):
		image.set_pixel(TICK_EVERY, row, _shade(tones[row], 0.75))
	_vline(image, width - 1, 0, height - 1, _lit(tint, 0.45))
	return image


# --- Scrollbars ----------------------------------------------------------------------------------------------------


static func _scrollbars(parts: Dictionary) -> void:
	for vertical: bool in [true, false]:
		var size := Vector2i(6, 16) if vertical else Vector2i(16, 6)
		var track := _well(size.x, size.y, UiPalette.INSET, Color(0, 0, 0, 0))
		var hot := UiPalette.BUTTON_HOVER_BEVEL
		var states := {
			&"scroll": track, &"scroll_focus": track,
			&"grabber": grabber(vertical, UiPalette.BORDER, UiPalette.BORDER_HI),
			&"grabber_highlight": grabber(vertical, hot, _lit(hot, 0.15)),
			&"grabber_pressed": grabber(vertical, UiPalette.BORDER_HI, _lit(UiPalette.BORDER_HI, 0.15)),
		}
		for type: StringName in ([&"ListScrollBar", &"VScrollBar"] if vertical else [&"ListScrollBarH", &"HScrollBar"]):
			_put(parts, type, states)


## A scrollbar grabber (UI_DESIGN 31.3): a small stone slab of [param body], lit by [param lit], with a 2×2 brass stud
## in the middle of its 8-px tiled centre (9-slice 2/4/2/4), so a long grabber carries a stud every 8 px instead of a
## stretched gold line (gold stays the focus colour).
static func grabber(vertical: bool, body: Color, lit: Color) -> Image:
	var size := Vector2i(6, 16) if vertical else Vector2i(16, 6)
	var image := _canvas(size.x, size.y, body)
	_ring(image, 0, UiPalette.BORDER_LO)
	_bevel(image, 1, lit, UiPalette.STONE_LO)
	_blit(image, ["BL", "LL"], Vector2i(2, 7) if vertical else Vector2i(7, 2), _brass_keys())
	return image


# --- 31.3 Key caps, badges, chips ----------------------------------------------------------------------------------


static func _chips(parts: Dictionary) -> void:
	parts["KeyCap/normal"] = key_cap(UiPalette.BUTTON_FILL, UiPalette.BORDER_LO)
	parts["KeyCapAccent/normal"] = key_cap(UiPalette.BUTTON_FILL, UiPalette.ACCENT)
	parts["KeyCapDim/normal"] = key_cap(_shade(UiPalette.BUTTON_FILL, 0.7), UiPalette.BORDER_LO)
	for table: Dictionary in [Recipes.BADGES, Recipes.ORDER_CHIPS]:
		for type: StringName in table:
			var spec: Array = table[type]
			var fill: Color = spec[0]
			var edge: Color = spec[1]
			parts["%s/normal" % type] = chip(fill, UiPalette.BORDER_LO if edge == fill else edge)
	parts["ConditionChip/normal"] = chip(UiPalette.INSET, Color.WHITE)
	parts["ThreatChip/normal"] = chip(UiPalette.INSET, UiPalette.DANGER)
	parts["ThreatChipMuted/normal"] = chip(UiPalette.INSET, UiPalette.BORDER)
	parts["ThreatChipSuspicious/normal"] = chip(UiPalette.INSET, UiPalette.BORDER)
	parts["SneakChip/normal"] = chip(UiPalette.INSET, UiPalette.SNEAK)
	# (added) UI_DESIGN 34.1: the level badges, a stone chip framed in the gap's colour.
	for type: StringName in Recipes.LEVEL_BADGES:
		parts["%s/normal" % type] = chip(UiPalette.INSET, Recipes.LEVEL_BADGES[type] as Color)
	parts["LethalChip/normal"] = chip(UiPalette.DANGER, UiPalette.BORDER_LO)
	parts["LethalChipCrit/normal"] = chip(UiPalette.WARNING, UiPalette.BORDER_LO)
	parts["HintChip/panel"] = chip(UiPalette.HINT_BG, UiPalette.BORDER_HI)


## A small raised key (UI_DESIGN 31.3): ring 0 [param outline], a lit top row, two darker bottom rows. 9×13.
static func key_cap(fill: Color, outline: Color) -> Image:
	var image := _canvas(9, 13, fill)
	_hline(image, 1, 7, 1, _lit(fill, 0.2))
	_hline(image, 1, 7, 10, _shade(fill, 0.75))
	_hline(image, 1, 7, 11, _shade(fill, 0.55))
	_ring(image, 0, outline)
	return image


## A badge or chip (UI_DESIGN 31.3): the [param fill] of 9.1, ring 0 [param outline], a lighter line under the top
## edge. 9×13, 9-slice 3/3/3/3.
static func chip(fill: Color, outline: Color) -> Image:
	var image := _canvas(9, 13, fill)
	_hline(image, 1, 7, 1, _lit(fill, 0.12))
	_ring(image, 0, outline)
	return image


# --- Drawing helpers (whole pixels, 8-bit colour steps) ------------------------------------------------------------


static func _canvas(width: int, height: int, fill: Color) -> Image:
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	image.fill(fill)
	return image


static func _put(parts: Dictionary, type: StringName, states: Dictionary) -> void:
	for state: StringName in states:
		parts["%s/%s" % [type, state]] = states[state]


static func _box(image: Image, area: Rect2i, ink: Color) -> void:
	image.fill_rect(area, ink)


static func _hline(image: Image, x0: int, x1: int, y: int, ink: Color) -> void:
	for x in range(x0, x1 + 1):
		image.set_pixel(x, y, ink)


static func _vline(image: Image, x: int, y0: int, y1: int, ink: Color) -> void:
	for y in range(y0, y1 + 1):
		image.set_pixel(x, y, ink)


# A 1-px ring [param inset] pixels in from the edges.
static func _ring(image: Image, inset: int, ink: Color) -> void:
	var last := image.get_size() - Vector2i(1 + inset, 1 + inset)
	_hline(image, inset, last.x, inset, ink)
	_hline(image, inset, last.x, last.y, ink)
	_vline(image, inset, inset, last.y, ink)
	_vline(image, last.x, inset, last.y, ink)


# A bevel ring [param inset] pixels in: [param lit] on the top and left, [param shade] on the bottom and right; the
# top-right and bottom-left corners keep what was there (the classic bevel).
static func _bevel(image: Image, inset: int, lit: Color, shade: Color) -> void:
	var last := image.get_size() - Vector2i(1 + inset, 1 + inset)
	_hline(image, inset, last.x - 1, inset, lit)
	_vline(image, inset, inset, last.y - 1, lit)
	_hline(image, inset + 1, last.x, last.y, shade)
	_vline(image, last.x, inset + 1, last.y, shade)


# [param image] with every pixel of a ring of [param width] px replaced by [param ink] (a copy).
static func _with_ring(image: Image, ink: Color, width: int) -> Image:
	var out := image.duplicate() as Image
	for i in width:
		_ring(out, i, ink)
	return out


# A transparent [param width]×[param height] image with a [param thickness]-px frame of [param ink] (focus frames).
static func _frame_only(width: int, height: int, ink: Color, thickness: int) -> Image:
	return _with_ring(_canvas(width, height, Color(0, 0, 0, 0)), ink, thickness)


# Writes the character grid [param rows] at [param origin]: each character found in [param keys] becomes that colour,
# any other leaves the pixel.
static func _blit(image: Image, rows: Array, origin: Vector2i, keys: Dictionary) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var key := row[x]
			if keys.has(key):
				image.set_pixel(origin.x + x, origin.y + y, keys[key])


static func _brass_keys() -> Dictionary:
	return {"K": UiPalette.BORDER_LO, "H": UiPalette.BRASS_HI, "B": UiPalette.BRASS, "L": UiPalette.BRASS_LO}


## Fine stone grain over [param area] of [param base]: light and dark specks (the offsets of
## [constant UiPalette.GRAIN_LIGHT] and [constant UiPalette.GRAIN_DARK] from [constant UiPalette.PANEL]), half of them
## 2 px wide, placed by a hash of the pixel and [param salt]; the pattern wraps at the area's edges, so it tiles.
static func _grain(image: Image, area: Rect2i, base: Color, salt: int) -> void:
	var light := _offset(base, UiPalette.GRAIN_LIGHT, UiPalette.PANEL)
	var dark := _offset(base, UiPalette.GRAIN_DARK, UiPalette.PANEL)
	image.fill_rect(area, base)
	for y in area.size.y:
		for x in area.size.x:
			var tone := _speck(x, y, area.size.x, salt)
			if tone == 0:
				continue
			image.set_pixel(area.position.x + x, area.position.y + y, light if tone > 0 else dark)


# +1 light, -1 dark, 0 none at (x, y) of a grain [param width] px wide (a speck may start one pixel to the left).
static func _speck(x: int, y: int, width: int, salt: int) -> int:
	var own := _noise(x, y, salt)
	var tone := _tone(own)
	if tone != 0:
		return tone
	var left := _noise(posmod(x - 1, width), y, salt)
	if (left >> 11) & 1 == 1:
		return _tone(left)
	return 0


static func _tone(noise: int) -> int:
	var roll := noise % 1000
	if roll < GRAIN_PER_MILLE:
		return 1
	if roll >= 1000 - GRAIN_PER_MILLE:
		return -1
	return 0


# A non-negative 31-bit hash of (x, y, salt): integer mixing only, the same on every run and machine.
static func _noise(x: int, y: int, salt: int) -> int:
	var n: int = (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	n &= 0x7FFFFFFF
	n = (((n >> 16) ^ n) * 0x45D9F3B) & 0x7FFFFFFF
	n = (((n >> 16) ^ n) * 0x45D9F3B) & 0x7FFFFFFF
	return (n >> 16) ^ n


# [param base] moved by (to - from) in whole 8-bit steps, alpha kept.
static func _offset(base: Color, to: Color, from: Color) -> Color:
	return Color8(clampi(base.r8 + to.r8 - from.r8, 0, 255), clampi(base.g8 + to.g8 - from.g8, 0, 255),
			clampi(base.b8 + to.b8 - from.b8, 0, 255), base.a8)


# [param base] mixed toward white by [param amount] (0..1), in whole 8-bit steps, alpha kept.
static func _lit(base: Color, amount: float) -> Color:
	return _mix(base, Color(1, 1, 1, base.a), amount)


# [param base] with its colour scaled by [param factor], in whole 8-bit steps, alpha kept.
static func _shade(base: Color, factor: float) -> Color:
	return Color8(roundi(base.r8 * factor), roundi(base.g8 * factor), roundi(base.b8 * factor), base.a8)


# [param from] mixed toward [param to] by [param amount], in whole 8-bit steps; the alpha is [param from]'s.
static func _mix(from: Color, to: Color, amount: float) -> Color:
	return Color8(roundi(lerpf(from.r8, to.r8, amount)), roundi(lerpf(from.g8, to.g8, amount)),
			roundi(lerpf(from.b8, to.b8, amount)), from.a8)
