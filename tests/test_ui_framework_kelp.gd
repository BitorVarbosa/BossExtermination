extends TestCase
## The Kelp & Coral skin (phase C1; GDD §17.6; mockups/themes/theme-dark.css with theme-dark3.css's .theme-abyssgr):
## the painter names only real theme items, draws the same bytes on every run, honours its keep-list and --only, the
## committed textures are its output, its parts are drawn as the GDD says (the 64-px speckled texture, the 1-px
## hairline with 4-px corners, the bevel, the inner glow that fades out inside the 9-slice margin, the coral primary
## button, the 2-px chips, the selected card's outer ring and glow), DD's cursors are kept to the pixel, and the two
## variable fonts import for the physical resolution.

const KelpPainter := preload("res://tools/theme/kelp_painter.gd")
const CursorPainter := preload("res://tools/theme/cursor_painter.gd")
const Recipes := preload("res://tools/theme/theme_recipes.gd")

static var _parts: Dictionary = {}


func before_each() -> void:
	if _parts.is_empty():
		_parts = KelpPainter.images()


func test_every_part_names_a_real_item_of_the_theme() -> void:
	var recipes := Recipes.new()
	recipes.build()
	assert_true(_parts.size() > 250, "every variation is drawn (%d parts)" % _parts.size())
	for key: String in _parts:
		var type := StringName(key.get_slice("/", 0))
		var item := StringName(key.get_slice("/", 1))
		assert_true(recipes.theme.get_type_list().has(type), "%s: a variation of the theme" % key)
		assert_true(recipes.theme.has_stylebox(item, type), "%s: an item its recipe has" % key)
	var built := load("res://ui/theme/game_theme.tres") as Theme
	for key: String in KelpPainter.icons():
		var type := StringName(key.get_slice("/", 0))
		assert_true(built.has_icon(StringName(key.get_slice("/", 1)), type), "%s: an icon of the theme" % key)


func test_every_part_is_bigger_than_its_9_slice_margins() -> void:
	for key: String in _parts:
		var image: Image = _parts[key]
		var margins := Recipes.nine_slice_for(StringName(key.get_slice("/", 0)), StringName(key.get_slice("/", 1)))
		assert_true(image.get_width() > margins.x + margins.z, "%s: a middle column to stretch or tile" % key)
		assert_true(image.get_height() > margins.y + margins.w, "%s: a middle row to stretch or tile" % key)
		assert_eq(image.get_format(), Image.FORMAT_RGBA8, "%s: RGBA8" % key)


func test_the_painter_is_reproducible() -> void:
	var again := KelpPainter.images()
	assert_eq(again.size(), _parts.size())
	for key: String in _parts:
		assert_eq((again[key] as Image).get_data(), (_parts[key] as Image).get_data(), "%s: the same pixels" % key)


func test_the_committed_skin_is_the_painters_output() -> void:
	# A recipe changed without a repaint (build_theme.gd -- --paint=kelp) fails here; KEEP files are hand-finished.
	var keep := PackedStringArray(KelpPainter.KEEP)
	var sets := [[_parts, Recipes.SKIN_STYLES_DIR], [KelpPainter.icons(), Recipes.SKIN_ICONS_DIR]]
	for spec: Array in sets:
		var parts: Dictionary = spec[0]
		var directory: String = spec[1]
		for key: String in parts:
			var relative := key + ".png"
			if keep.has(relative):
				continue
			var on_disk := Image.load_from_file(ProjectSettings.globalize_path(directory.path_join(relative)))
			assert_not_null(on_disk, "%s exists" % relative)
			if on_disk == null:
				continue
			on_disk.convert(Image.FORMAT_RGBA8)
			assert_eq(on_disk.get_data(), (parts[key] as Image).get_data(), "%s is the painter's drawing" % relative)
		var stray := PackedStringArray()
		for folder: String in DirAccess.get_directories_at(directory):
			for file: String in DirAccess.get_files_at(directory.path_join(folder)):
				if file.get_extension() == "png" and not parts.has("%s/%s" % [folder, file.get_basename()]) \
						and not keep.has("%s/%s" % [folder, file]):
					stray.append("%s/%s" % [folder, file])
		assert_eq(stray, PackedStringArray(), "every file under %s is the painter's or kept" % directory)
	for spec: Array in [[KelpPainter.PANEL_TILE_PATH, KelpPainter.panel_tile()],
			[KelpPainter.STAGE_TILE_PATH, KelpPainter.stage_tile()]]:
		var tile := Image.load_from_file(ProjectSettings.globalize_path(spec[0]))
		assert_not_null(tile, "%s exists" % spec[0])
		if tile != null:
			tile.convert(Image.FORMAT_RGBA8)
			assert_eq(tile.get_data(), (spec[1] as Image).get_data(), "%s is the painter's texture" % spec[0])


func test_paint_honours_the_keep_list_and_only() -> void:
	var root := "user://kelp_test"
	var written := KelpPainter.paint(root, PackedStringArray(["CardPanel/panel.png"]),
			PackedStringArray(["CardPanel", "KeyCap"]))
	assert_eq(written, PackedStringArray([root.path_join("KeyCap/normal.png")]),
			"--only draws those variations, and a kept file is never overwritten")
	assert_eq(written, KelpPainter.planned(root, PackedStringArray(["CardPanel/panel.png"]),
			PackedStringArray(["CardPanel", "KeyCap"])), "planned() lists what paint() writes")
	assert_false(FileAccess.file_exists(root.path_join("CardPanel/panel.png")))
	var bytes := FileAccess.get_file_as_bytes(written[0])
	KelpPainter.paint(root, PackedStringArray(), PackedStringArray(["KeyCap"]))
	assert_eq(FileAccess.get_file_as_bytes(written[0]), bytes, "a second run writes the same bytes")
	DirAccess.remove_absolute(written[0])
	for folder: String in ["KeyCap", "CardPanel"]:
		DirAccess.remove_absolute(root.path_join(folder))
	DirAccess.remove_absolute(root)


func test_the_panel_texture_is_speckled_deep_water() -> void:
	# GDD §17.6: a 64 × 64 texture over panel with ±2 brightness noise, 70 faint specks and 8 bright ones.
	var tile := KelpPainter.panel_tile()
	assert_eq(tile.get_size(), Vector2i(64, 64))
	var base := UiPalette.PANEL
	var noise := 0
	var faint := 0
	var bright := 0
	for y in 64:
		for x in 64:
			var pixel := tile.get_pixel(x, y)
			var step := pixel.g8 - base.g8
			assert_eq(pixel.r8 - base.r8, step, "a grey step: every channel moves together")
			if absi(step) <= 2:
				noise += 1
			elif step <= 11:
				faint += 1
			else:
				bright += 1
	assert_true(noise >= 64 * 64 - 78, "the noise of ±2 (%d px)" % noise)
	assert_true(faint >= 55 and faint <= 78, "about 70 faint specks (%d)" % faint)
	assert_true(bright >= 4 and bright <= 12, "about 8 bright specks (%d)" % bright)
	var stage := KelpPainter.stage_tile()
	assert_eq(stage.get_pixel(0, 0).g8 - UiPalette.STAGE.g8, stage.get_pixel(0, 0).r8 - UiPalette.STAGE.r8,
			"the stage is the same construction, darker")


func test_a_frame_has_the_hairline_corners_bevel_and_glow() -> void:
	var frame: Image = _parts["WindowPanel/panel"]
	var size := frame.get_size()
	assert_eq(size, Vector2i(88, 88), "12 + a 64-px tile + 12")
	for spot: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		assert_eq(frame.get_pixel(spot.x, spot.y).a, 0.0, "%s: the 4-px rounded corner is clear" % spot)
	assert_eq(frame.get_pixel(2, 0), UiPalette.LINE, "the hairline starts its arc")
	assert_eq(frame.get_pixel(1, 1), UiPalette.LINE, "a stepped arc")
	assert_eq(frame.get_pixel(44, 0), UiPalette.LINE, "the 1-px hairline")
	assert_eq(frame.get_pixel(44, 87), UiPalette.LINE)
	assert_eq(frame.get_pixel(44, 86), UiPalette.BEVEL_LO, "the shadowed bevel at the bottom")
	assert_eq(frame.get_pixel(86, 44), UiPalette.BEVEL_LO, "and at the right")
	assert_true(frame.get_pixel(44, 1).g8 > frame.get_pixel(44, 44).g8 + 10, "the lit bevel at the top")
	# The glow fades inward and has gone at the margin's edge: the middle repeats the texture exactly.
	var tile := KelpPainter.panel_tile()
	var near := 0
	var far := 0
	for x in range(12, 76):
		near += frame.get_pixel(x, 2).g8 - tile.get_pixel(x - 12, 2 - 12 + 64).g8
		far += frame.get_pixel(x, 9).g8 - tile.get_pixel(x - 12, 9 - 12 + 64).g8
	assert_true(near > far and far >= 0, "the inner glow is strongest at the frame (%d > %d)" % [near, far])
	for y in range(11, 77):
		for x in range(12, 76):
			assert_eq(frame.get_pixel(x, y), tile.get_pixel(posmod(x - 12, 64), posmod(y - 12, 64)),
					"(%d, %d): the tiled middle is the texture" % [x, y])
			if frame.get_pixel(x, y) != tile.get_pixel(posmod(x - 12, 64), posmod(y - 12, 64)):
				return


func test_the_primary_button_is_filled_coral() -> void:
	var normal: Image = _parts["PrimaryButton/normal"]
	var middle := Vector2i(normal.get_width() >> 1, normal.get_height() >> 1)
	assert_eq(normal.get_pixel(middle.x, middle.y), UiPalette.ACCENT, "filled with the accent")
	assert_eq(normal.get_pixel(middle.x, 0), UiPalette.ACCENT, "its own coral edge")
	assert_eq(normal.get_pixel(0, 0).a, 0.0, "rounded")
	assert_true(normal.get_pixel(middle.x, 1).g8 > UiPalette.ACCENT.g8, "the lit bevel")
	var held: Image = _parts["PrimaryButton/pressed"]
	assert_true(held.get_pixel(middle.x, 1).v < held.get_pixel(middle.x, held.get_height() - 2).v,
			"pressed: the bevel turned round")


func test_chips_and_slots_have_2_px_corners() -> void:
	var chip: Image = _parts["ChipDanger/normal"]
	assert_eq(chip.get_size(), Vector2i(6, 6))
	assert_eq(chip.get_pixel(0, 0).a, 0.0, "the corner pixel is clear")
	assert_eq(chip.get_pixel(1, 0), UiPalette.DANGER, "a 1-px border in the chip's colour")
	assert_eq(chip.get_pixel(3, 3).to_html(), Color(UiPalette.DANGER, UiPalette.CHIP_TINT).to_html(),
			"over its 16 % tint")
	var hover: Image = _parts["ItemSlot/hover"]
	assert_eq(hover.get_pixel(1, 3), UiPalette.ACCENT, "the hovered slot: a 2-px coral ring")
	assert_eq(hover.get_pixel(3, 3).a, 0.0, "no fill over the icon")
	var well: Image = _parts["ItemSlot/empty"]
	assert_eq(well.get_pixel(4, 4), UiPalette.INSET, "the inset well")
	assert_eq(well.get_pixel(4, 0), UiPalette.LINE_2, "its inner rule")


func test_a_selected_card_has_an_outer_ring_and_glow() -> void:
	var card: Image = _parts["BossCardGlacius/pressed"]
	var middle := card.get_height() >> 1
	var outer := KelpPainter.OUTER
	assert_eq(card.get_pixel(outer, middle), UiPalette.BOSS_GLACIUS, "the card's hairline in the boss's colour")
	assert_eq(card.get_pixel(outer - 1, middle), UiPalette.BOSS_GLACIUS, "a 1-px outer ring")
	var near := card.get_pixel(outer - 2, middle).a
	var far := card.get_pixel(outer - 9, middle).a
	assert_true(near > far and far > 0.0, "the outer glow fades outward (%.3f > %.3f)" % [near, far])
	assert_eq(card.get_pixel(0, middle).a, 0.0, "and has gone at the expand margin's edge")
	assert_true(near <= UiPalette.SELECTED_GLOW, "at most 30 %")


func test_the_screens_parts() -> void:
	var sidebar: Image = _parts["SidebarPanel/panel"]
	assert_eq(sidebar.get_pixel(0, 10), UiPalette.LINE, "the sidebar's edge: the hairline")
	var vignette: Image = _parts["StageVignette/panel"]
	assert_eq(vignette.get_pixel(120, 54).a, 0.0, "clear in the middle")
	assert_true(vignette.get_pixel(0, 134).a > 0.5, "dark at the corners")
	var row: Image = _parts["TrackerRow/panel"]
	assert_eq(row.get_pixel(0, 0), UiPalette.LINE, "the tracker row's 2-px rule")
	assert_true(row.get_pixel(2, 0).a > row.get_pixel(40, 0).a, "its fill fades to the right")
	assert_eq((_parts["TrackerRowHunt/panel"] as Image).get_pixel(1, 0), Color.WHITE, "the Hunt row's rule is tinted")


func test_the_check_boxes_carry_their_colours() -> void:
	var icons := KelpPainter.icons()
	var on: Image = icons["CheckBox/checked"]
	assert_eq(on.get_size(), Vector2i(11, 11))
	assert_eq(on.get_pixel(5, 5), UiPalette.ACCENT, "a coral square inside")
	assert_eq(on.get_pixel(2, 5), UiPalette.INSET, "a 2-px gap")
	assert_eq(on.get_pixel(0, 5), UiPalette.LINE, "the hairline box")
	assert_true((icons["CheckBox/checked_disabled"] as Image).get_pixel(5, 5).a < 0.5, "disabled: faded")


func test_dds_cursors_are_kept_to_the_pixel() -> void:
	var drawn := CursorPainter.cursors()
	assert_eq(drawn.size(), UiCursors.kinds().size() + 2, "the 17 kinds and the KILL and pressed frames")
	for file_name: String in drawn:
		var on_disk := Image.load_from_file(ProjectSettings.globalize_path(UiCursors.DIR + file_name + ".png"))
		assert_not_null(on_disk, "%s exists" % file_name)
		if on_disk != null:
			on_disk.convert(Image.FORMAT_RGBA8)
			assert_eq(on_disk.get_data(), (drawn[file_name] as Image).get_data(), "%s is DD's cursor" % file_name)


func test_the_fonts_import_for_the_physical_resolution() -> void:
	# GDD §17.6, §18.1: vector fonts rendered at the screen's resolution through the viewport's oversampling, grey
	# anti-aliasing, no hinting, whole-pixel glyph positions, no mipmaps or signed distance fields, no system fallback.
	for path: String in ["res://assets/fonts/doto_variable.ttf", "res://assets/fonts/handjet_variable.ttf"]:
		var config := ConfigFile.new()
		assert_eq(config.load(path + ".import"), OK, "%s is imported" % path)
		assert_eq(int(config.get_value("params", "antialiasing", -1)), 1, "%s: grey anti-aliasing" % path)
		assert_eq(int(config.get_value("params", "hinting", -1)), 0, "%s: no hinting (no autohinter cost)" % path)
		assert_eq(int(config.get_value("params", "subpixel_positioning", -1)), 0, "%s: whole-pixel glyphs" % path)
		assert_eq(float(config.get_value("params", "oversampling", -1.0)), 0.0, "%s: the viewport's oversampling" % path)
		assert_false(bool(config.get_value("params", "generate_mipmaps", true)), "%s: no mipmaps" % path)
		assert_false(bool(config.get_value("params", "multichannel_signed_distance_field", true)), "%s: no MSDF" % path)
		assert_false(bool(config.get_value("params", "allow_system_fallback", true)), "%s: no system fallback" % path)
		assert_not_null(load(path) as FontFile, "%s loads" % path)
