extends TestCase
## The Torchlit Stone skin (DECISIONS SK5 to SK8; UI_DESIGN 31.2, 31.3; ARCHITECTURE §38.3): the painter names only
## real theme items, draws the same bytes on every run, honours its keep-list and --only, the committed textures are
## its output, and the theme build slices, tiles and expands them as the recipes say.

const StonePainter := preload("res://tools/theme/stone_painter.gd")
const Recipes := preload("res://tools/theme/theme_recipes.gd")
const THEME_PATH := "res://ui/theme/game_theme.tres"

var _parts: Dictionary


func before_each() -> void:
	_parts = StonePainter.images()


func test_every_part_names_a_real_item_of_the_theme() -> void:
	var recipes := Recipes.new()
	recipes.build()
	assert_true(_parts.size() > 250, "every variation of UI_DESIGN 11 is drawn (%d parts)" % _parts.size())
	for key: String in _parts:
		var type := StringName(key.get_slice("/", 0))
		var item := StringName(key.get_slice("/", 1))
		assert_true(recipes.theme.get_type_list().has(type), "%s: a variation of the theme" % key)
		assert_true(recipes.theme.has_stylebox(item, type), "%s: an item its recipe has" % key)


func test_every_part_is_bigger_than_its_9_slice_margins() -> void:
	for key: String in _parts:
		var image: Image = _parts[key]
		var margins := Recipes.nine_slice_for(StringName(key.get_slice("/", 0)), StringName(key.get_slice("/", 1)))
		assert_true(image.get_width() > margins.x + margins.z, "%s: a middle column to stretch or tile" % key)
		assert_true(image.get_height() > margins.y + margins.w, "%s: a middle row to stretch or tile" % key)
		assert_eq(image.get_format(), Image.FORMAT_RGBA8, "%s: RGBA8" % key)


func test_the_painter_is_reproducible() -> void:
	var again := StonePainter.images()
	assert_eq(again.size(), _parts.size())
	for key: String in _parts:
		assert_eq((again[key] as Image).get_data(), (_parts[key] as Image).get_data(), "%s: the same pixels" % key)


func test_the_committed_skin_is_the_painters_output() -> void:
	# A recipe changed without a repaint (build_theme.gd -- --paint=stone) fails here; KEEP files are hand-finished.
	var keep := PackedStringArray(StonePainter.KEEP)
	for key: String in _parts:
		var relative := key + ".png"
		if keep.has(relative):
			continue
		var path := Recipes.SKIN_STYLES_DIR.path_join(relative)
		var on_disk := Image.load_from_file(ProjectSettings.globalize_path(path))
		assert_not_null(on_disk, "%s exists" % path)
		if on_disk == null:
			continue
		on_disk.convert(Image.FORMAT_RGBA8)
		assert_eq(on_disk.get_data(), (_parts[key] as Image).get_data(), "%s is the painter's drawing" % path)
	var stray := PackedStringArray()
	for folder: String in DirAccess.get_directories_at(Recipes.SKIN_STYLES_DIR):
		for file: String in DirAccess.get_files_at(Recipes.SKIN_STYLES_DIR.path_join(folder)):
			if file.get_extension() == "png" and not _parts.has("%s/%s" % [folder, file.get_basename()]) \
					and not keep.has("%s/%s" % [folder, file]):
				stray.append("%s/%s" % [folder, file])
	assert_eq(stray, PackedStringArray(), "every file under ui/skin/styles is the painter's or on its keep-list")


func test_paint_honours_the_keep_list_and_only() -> void:
	var root := "user://stone_test"
	var written := StonePainter.paint(root, PackedStringArray(["CardPanel/panel.png"]),
			PackedStringArray(["CardPanel", "KeyCap"]))
	assert_eq(written, PackedStringArray([root.path_join("KeyCap/normal.png")]),
			"--only draws those variations, and a kept file is never overwritten")
	assert_eq(written, StonePainter.planned(root, PackedStringArray(["CardPanel/panel.png"]),
			PackedStringArray(["CardPanel", "KeyCap"])), "planned() lists what paint() writes")
	assert_false(FileAccess.file_exists(root.path_join("CardPanel/panel.png")))
	var bytes := FileAccess.get_file_as_bytes(written[0])
	StonePainter.paint(root, PackedStringArray(), PackedStringArray(["KeyCap"]))
	assert_eq(FileAccess.get_file_as_bytes(written[0]), bytes, "a second run writes the same bytes")
	DirAccess.remove_absolute(written[0])
	for folder: String in ["KeyCap", "CardPanel"]:
		DirAccess.remove_absolute(root.path_join(folder))
	DirAccess.remove_absolute(root)


func test_the_window_frame_is_carved_5_px_deep() -> void:
	var frame: Image = _parts["WindowPanel/panel"]
	var middle := floori(frame.get_height() / 2.0)
	var rings: Array[Color] = [UiPalette.BORDER_LO, UiPalette.BORDER_HI, UiPalette.BORDER, UiPalette.STONE_LO,
			UiPalette.FRAME_INNER]
	for x in rings.size():
		assert_eq(frame.get_pixel(x, middle).to_html(), rings[x].to_html(), "left edge, ring %d (UI_DESIGN 31.3)" % x)
	# Step 3: the frame's own pixels end at FRAME_SIZE; its 3-px shadow lies beyond (test below).
	var right := StonePainter.FRAME_SIZE - 1
	assert_eq(frame.get_pixel(right - 1, middle).to_html(), UiPalette.STONE_LO.to_html(), "ring 1, shadowed at right")
	assert_eq(frame.get_pixel(right - 3, middle).to_html(), UiPalette.BORDER_HI.to_html(), "ring 3, the groove, lit")
	assert_eq(frame.get_pixel(0, 0).a, 0.0, "the outer corner is rounded")
	assert_eq(frame.get_pixel(1, 1).to_html(), UiPalette.BRASS_HI.to_html(), "a brass rivet plate in each corner")
	assert_eq(frame.get_pixel(right - 1, right - 1).to_html(), UiPalette.BRASS_LO.to_html(), "lit from the top left")


func test_rarity_shows_as_a_dim_frame_with_bright_brackets() -> void:
	# DECISIONS SK8: a frame at 45 % plus 6-px corner brackets at full strength, white (tinted at runtime).
	var frame: Image = _parts["ItemSlot/normal"]
	assert_eq(frame.get_size(), Vector2i(36, 36))
	for spot: Vector2i in [Vector2i(0, 0), Vector2i(5, 0), Vector2i(0, 5), Vector2i(30, 35), Vector2i(35, 30)]:
		assert_eq(frame.get_pixelv(spot), Color.WHITE, "%s: a bracket" % spot)
	for spot: Vector2i in [Vector2i(6, 0), Vector2i(18, 0), Vector2i(0, 18), Vector2i(35, 18), Vector2i(18, 35)]:
		assert_near(frame.get_pixelv(spot).a, 0.45, 0.01, "%s: the frame at 45 %%" % spot)
		assert_eq(frame.get_pixelv(spot).r, 1.0, "drawn white")
	for spot: Vector2i in [Vector2i(1, 1), Vector2i(18, 18), Vector2i(34, 34)]:
		assert_eq(frame.get_pixelv(spot).a, 0.0, "%s: the icon stays uncovered" % spot)
	assert_eq((_parts["EquipSlot/normal"] as Image).get_data(), frame.get_data(), "the paperdoll slots look the same")


func test_the_bars_carry_ticks_end_caps_and_a_leading_edge() -> void:
	var fill: Image = _parts["HpBar/fill"]
	assert_eq(fill.get_size(), Vector2i(24, 13), "1 + a 22-px tile + 1, the 15-px bar's inner height")
	var row := 6
	assert_ne(fill.get_pixel(StonePainter.TICK_EVERY, row), fill.get_pixel(5, row), "a tick at the tile's end")
	assert_true(fill.get_pixel(23, row).get_luminance() > fill.get_pixel(5, row).get_luminance(), "a bright edge")
	assert_true(fill.get_pixel(5, 0).get_luminance() > fill.get_pixel(5, row).get_luminance(), "lit from above")
	var back: Image = _parts["HpBar/background"]
	assert_eq(back.get_size(), Vector2i(16, 17), "the bar's 15 rows plus the caps' 1-px overhang")
	assert_eq(back.get_pixel(1, 8).to_html(), UiPalette.BRASS_HI.to_html(), "a brass cap at the left")
	assert_eq(back.get_pixel(14, 8).to_html(), UiPalette.BRASS.to_html(), "and at the right")
	assert_eq(back.get_pixel(8, 0).a, 0.0, "nothing above the bar but the caps")
	assert_eq(Recipes.expand_for(&"HpBar", &"background"), Vector4i(3, 1, 3, 1))
	assert_eq(Recipes.expand_for(&"MiniHpBar", &"background"), Vector4i.ZERO, "mini bars keep 1-px shading only")


func test_a_bar_in_a_clipping_area_draws_without_its_caps() -> void:
	var theme := load(THEME_PATH) as Theme
	var back := theme.get_stylebox(&"background", &"HpBar") as StyleBoxTexture
	var bare := ValueBar.without_caps(back) as StyleBoxTexture
	assert_ne(bare, back, "a copy: the theme's box is never changed")
	assert_eq(back.expand_margin_left, 3.0, "the theme's box keeps its caps")
	assert_eq(bare.expand_margin_left, 0.0)
	assert_eq(bare.expand_margin_top, 0.0)
	assert_eq(bare.region_rect, Rect2(3, 1, 10, 15), "only the bar's own part of the texture")
	assert_eq(Vector4(bare.texture_margin_left, bare.texture_margin_top, bare.texture_margin_right,
			bare.texture_margin_bottom), Vector4(1, 1, 1, 1), "its 1-px frame stays whole")
	assert_eq(bare.get_margin(SIDE_LEFT), back.get_margin(SIDE_LEFT), "the fill keeps its place")
	assert_eq(ValueBar.without_caps(back), bare, "cached")
	var flat := theme.get_stylebox(&"background", &"MiniHpBar")
	assert_eq(ValueBar.without_caps(flat), flat, "a box without caps is drawn as it is")


func test_the_theme_uses_the_painted_skin() -> void:
	var theme := load(THEME_PATH) as Theme
	var used := 0
	for key: String in _parts:
		var type := StringName(key.get_slice("/", 0))
		var item := StringName(key.get_slice("/", 1))
		var box := theme.get_stylebox(item, type) as StyleBoxTexture
		assert_not_null(box, "%s is a StyleBoxTexture in the theme" % key)
		if box == null:
			continue
		used += 1
		assert_eq(box.texture.resource_path, Recipes.SKIN_STYLES_DIR.path_join(key + ".png"), "%s: its file" % key)
		var stretch := Recipes.stretch_for(type, item)
		assert_eq(Vector2i(box.axis_stretch_horizontal, box.axis_stretch_vertical), stretch, "%s: stretch modes" % key)
	assert_eq(used, _parts.size())
	assert_eq(Recipes.stretch_for(&"SidebarPanel", &"panel"), Vector2i(Recipes.TILE, Recipes.TILE),
			"the sidebar's rivets repeat down")
	assert_eq(Recipes.stretch_for(&"ActionButton", &"normal"), Vector2i(Recipes.STRETCH, Recipes.STRETCH))
	assert_eq(theme.get_color(&"font_color", &"SectionHeader"), UiPalette.TITLE_TEXT, "section headers in title_text")
	assert_eq(theme.get_color(&"font_color", &"WindowTitleLabelFocused"), UiPalette.TITLE_TEXT)


# --- Milestone 18 step 3: the finishing touches (docs/status/ui_touches.md; ARCHITECTURE §38.4) ----------------------


func test_windows_and_dialogs_drop_a_hard_3_px_shadow() -> void:
	# UI_DESIGN 31.3: black at 55 %, 3 px to the bottom right, outside the rect through expand margins.
	var side := StonePainter.FRAME_SIZE
	var half := floori(side / 2.0)
	var theme := load(THEME_PATH) as Theme
	for type: StringName in StonePainter.SHADOWED:
		var frame: Image = _parts["%s/panel" % type]
		assert_eq(frame.get_size(), Vector2i(side + 3, side + 3), "%s: the frame and its shadow" % type)
		assert_eq(frame.get_pixel(side + 1, half), UiPalette.WINDOW_SHADOW, "%s: the shadow at the right" % type)
		assert_eq(frame.get_pixel(half, side + 2), UiPalette.WINDOW_SHADOW, "%s: and at the bottom" % type)
		assert_eq(frame.get_pixel(side + 1, 1).a, 0.0, "%s: offset 3 px down" % type)
		assert_eq(frame.get_pixel(1, side + 1).a, 0.0, "%s: and 3 px right" % type)
		assert_eq(frame.get_pixel(side - 1, side - 1), UiPalette.WINDOW_SHADOW,
				"%s: the rounded corner shows the shadow through" % type)
		var box := theme.get_stylebox(&"panel", type) as StyleBoxTexture
		assert_eq(Vector4(box.expand_margin_left, box.expand_margin_top, box.expand_margin_right,
				box.expand_margin_bottom), Vector4(0, 0, 3, 3), "%s: drawn outside its rect" % type)
		assert_eq(Vector4(box.texture_margin_left, box.texture_margin_top, box.texture_margin_right,
				box.texture_margin_bottom), Vector4(8, 8, 11, 11), "%s: a 9-slice of 8 + the shadow" % type)
	assert_eq(UiPalette.WINDOW_SHADOW.a8, 140, "black at 55 %")
	assert_eq((theme.get_stylebox(&"panel", &"WindowPanel") as StyleBoxTexture).get_margin(SIDE_RIGHT), 5.0,
			"the content margin is untouched (SK7)")


func test_the_main_menu_focus_carries_the_pointer_and_the_glow() -> void:
	# UI_DESIGN 31.5, DECISIONS SK10: the accent outline, a 5×9 gold arrow 9 px left of the button (its tip 4 px left,
	# centred), a warm glow over the first 160 px from the divider, dithered, at most 16 %.
	var focus: Image = _parts["MainMenuButton/focus"]
	assert_eq(focus.get_size(), Vector2i(Recipes.MENU_FOCUS_LEFT + 12, 36))
	assert_eq((_parts["MainMenuButtonAlly/focus"] as Image).get_data(), focus.get_data(), "the Guild button's too")
	var at := StonePainter.POINTER_SPAN
	# The pointer: columns -9 to -5 of the button, rows 13 to 21; the tip on row 17.
	for y in range(13, 22):
		assert_ne(focus.get_pixel(at - 9, y).a, 0.0, "the arrow's back, row %d" % y)
	assert_eq(focus.get_pixel(at - 5, 17), UiPalette.ACCENT, "the tip")
	assert_eq(focus.get_pixel(at - 4, 17), UiPalette.BORDER_LO, "outlined, 4 px from the button")
	assert_eq(focus.get_pixel(at - 3, 17).a, 0.0, "then clear to the button")
	assert_eq(focus.get_pixel(at - 9, 13), UiPalette.BRASS_HI, "its top half lit")
	assert_eq(focus.get_pixel(at - 9, 21), UiPalette.ACCENT)
	assert_eq(focus.get_pixel(at - 10, 17), UiPalette.BORDER_LO)
	assert_eq(focus.get_pixel(at - 9, 12), UiPalette.BORDER_LO, "outlined above")
	# The frame.
	assert_eq(focus.get_pixel(at, 17), UiPalette.ACCENT, "the button's accent outline")
	assert_eq(focus.get_pixel(focus.get_width() - 1, 17), UiPalette.ACCENT)
	assert_eq(focus.get_pixel(at + 100, 0), UiPalette.ACCENT)
	# The glow: lit pixels are the glow at 16 %; the lit share falls with the distance and ends at 160 px.
	var near := 0
	var far := 0
	for y in range(2, 34):
		for x in range(1, 11):
			var spot := focus.get_pixel(at + StonePainter.GLOW_FROM + x, y)
			if spot.a > 0.0:
				near += 1
				assert_eq(spot.a8, 41, "16 %")
				assert_eq(Color(spot, 1.0).to_html(false), UiPalette.GLOW.to_html(false))
		for x in range(140, 161):
			if focus.get_pixel(at + StonePainter.GLOW_FROM + x, y).a > 0.0:
				far += 1
		assert_eq(focus.get_pixel(at + StonePainter.GLOW_FROM, y).a, 0.0, "nothing over the divider")
	assert_true(near > 280, "nearly every pixel lit by the divider (%d of 320)" % near)
	assert_true(far < 10, "almost none 140 px on (%d of 672)" % far)
	assert_eq(focus.get_pixel(at + 60, 1).a, 0.0, "the bevel row stays clear")
	assert_eq(Recipes.expand_for(&"MainMenuButton", &"focus"), Vector4i(10, 0, 0, 0))
	assert_eq(Recipes.nine_slice_for(&"MainMenuButton", &"focus"), Vector4i(Recipes.MENU_FOCUS_LEFT, 4, 4, 4))


func test_separators_carry_a_brass_diamond_in_their_middle() -> void:
	# UI_DESIGN 31.3: the groove runs the whole width; the 3×3 diamond is the theme icon RuleOrnament centres on it.
	var icons := StonePainter.icons()
	var groove: Image = _parts["TipSeparator/separator"]
	assert_eq(groove.get_size(), Vector2i(16, 3))
	assert_eq(groove.get_pixel(0, 1), UiPalette.BORDER_LO, "the groove reaches the ends")
	assert_eq(groove.get_pixel(15, 2), UiPalette.BORDER)
	assert_eq(groove.get_pixel(0, 0).a, 0.0, "no diamond at the ends any more")
	var theme := load(THEME_PATH) as Theme
	for type: StringName in [&"TipSeparator", &"MenuSeparator", &"HSeparator"]:
		var diamond: Image = icons["%s/ornament" % type]
		assert_eq(diamond.get_size(), Vector2i(3, 3))
		assert_eq(diamond.get_pixel(1, 0), UiPalette.BRASS_HI, "%s: lit at the top" % type)
		assert_eq(diamond.get_pixel(1, 1), UiPalette.BRASS)
		assert_eq(diamond.get_pixel(0, 0).a, 0.0, "a diamond, not a square")
		assert_true(theme.has_icon(RuleOrnament.ICON, type), "%s: the theme carries it" % type)
		assert_eq(theme.get_icon(RuleOrnament.ICON, type).resource_path,
				Recipes.SKIN_ICONS_DIR.path_join("%s/ornament.png" % type))
		assert_eq(Recipes.nine_slice_for(type, &"separator"), Vector4i.ZERO)
	assert_eq(RuleOrnament.spot(Vector2(200, 7), Vector2(3, 3)), Vector2(98, 2), "centred on the separator's groove")
	assert_eq(RuleOrnament.spot(Vector2(201, 7), Vector2(3, 3)), Vector2(99, 2))
	# The committed icons are the painter's drawing.
	for key: String in icons:
		var path := Recipes.SKIN_ICONS_DIR.path_join(key + ".png")
		var on_disk := Image.load_from_file(ProjectSettings.globalize_path(path))
		assert_not_null(on_disk, "%s exists" % path)
		if on_disk != null:
			on_disk.convert(Image.FORMAT_RGBA8)
			assert_eq(on_disk.get_data(), (icons[key] as Image).get_data(), "%s is the painter's drawing" % path)


func test_every_separator_is_dressed_once() -> void:
	var rule := HSeparator.new()
	rule.theme_type_variation = &"TipSeparator"
	tree.root.add_child(rule)
	var count := rule.draw.get_connections().size()
	assert_true(count >= 1, "the Overlay dresses every separator the tree adds")
	RuleOrnament.dress(rule)
	assert_eq(rule.draw.get_connections().size(), count, "once")
	rule.queue_free()


func test_the_logo_is_painted_from_the_display_font() -> void:
	# DECISIONS SK9, UI_DESIGN 31.5: "DAILY" in the gold ramp, "DUNGEON" in stone, extruded 3 px, outlined 1 px; the
	# label's 285×60 box with a 1-px border; the same bytes every run; the committed file is the painter's drawing.
	var logo := StonePainter.logo()
	assert_eq(logo.get_size(), StonePainter.LOGO_BOX + Vector2i(2, 2))
	assert_eq(StonePainter.logo().get_data(), logo.get_data(), "reproducible")
	var on_disk := Image.load_from_file(ProjectSettings.globalize_path("res://ui/skin/logo.png"))
	assert_not_null(on_disk)
	if on_disk != null:
		on_disk.convert(Image.FORMAT_RGBA8)
		assert_eq(on_disk.get_data(), logo.get_data(), "ui/skin/logo.png is the painter's drawing")
	var gold := _shades(UiPalette.LOGO_GOLD)
	var stone := _shades(UiPalette.LOGO_STONE)
	var depth := {}
	for ink: Color in UiPalette.LOGO_GOLD_DEPTH + UiPalette.LOGO_STONE_DEPTH:
		depth[ink.to_html()] = true
	var counts := {"gold": 0, "stone": 0, "depth": 0, "outline": 0, "other": 0}
	for y in logo.get_height():
		for x in logo.get_width():
			var ink := logo.get_pixel(x, y)
			if ink.a == 0.0:
				continue
			var html := ink.to_html()
			if gold.has(html):
				counts["gold"] += 1
				assert_true(x < 110, "gold only in DAILY (%d, %d)" % [x, y])
			elif stone.has(html):
				counts["stone"] += 1
				assert_true(x > 110, "stone only in DUNGEON (%d, %d)" % [x, y])
			elif depth.has(html):
				counts["depth"] += 1
			elif ink == UiPalette.BORDER_LO:
				counts["outline"] += 1
			else:
				counts["other"] += 1
	assert_eq(counts["other"], 0, "only the ramps, their lit edges, the extrusion and the outline: %s" % counts)
	assert_eq(counts["gold"] + counts["stone"], 4887, "every ink pixel of Jersey 10 at 56, as the label drew it")
	assert_true(counts["depth"] > 0 and counts["outline"] > 0)
	# The extrusion runs straight down 3 px under a letter's foot (the D's stem: column 2, its last row 45).
	assert_eq(logo.get_pixel(2, 46), UiPalette.LOGO_GOLD_DEPTH[0])
	assert_eq(logo.get_pixel(2, 48), UiPalette.LOGO_GOLD_DEPTH[2])
	assert_eq(logo.get_pixel(2, 49), UiPalette.BORDER_LO, "then the outline")
	assert_eq(logo.get_pixel(0, 30), UiPalette.BORDER_LO, "the D's left outline in the border column")


# The ramp's colours and their lit versions (35 % and 10 % toward white), as html.
func _shades(ramp: Array[Color]) -> Dictionary:
	var out := {}
	for ink: Color in ramp:
		for amount: float in [0.0, 0.1, 0.35]:
			var lit := Color8(roundi(lerpf(ink.r8, 255, amount)), roundi(lerpf(ink.g8, 255, amount)),
					roundi(lerpf(ink.b8, 255, amount)), 255)
			out[lit.to_html()] = true
	return out
