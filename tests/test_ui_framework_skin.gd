extends TestCase
## The placeholder skin and the formats (UI_DESIGN 5.5, 9-12): the generated theme defines every variation of the
## theme contract with the 9.1 colours and the 9.4 fonts, every StyleBoxFlat is crisp (no anti-aliasing, no corner
## radius, no shadow), the glyph atlas cells and cursor images exist and match the lookup tables, the painter's art has
## the right dimensions, and UiFormat writes numbers the UI_DESIGN way.

const SkinPainter := preload("res://tools/theme/skin_painter.gd")
const Recipes := preload("res://tools/theme/theme_recipes.gd")
const THEME_PATH := "res://ui/theme/game_theme.tres"
## The file of the body token (UI_DESIGN 31.4).
const BODY_FONT_PATH := "res://assets/fonts/pixeloid_sans.ttf"

## Every variation of UI_DESIGN 10 and its base type.
const CONTRACT := {
	&"SidebarPanel": &"PanelContainer", &"WindowPanel": &"PanelContainer", &"WindowTitleBar": &"PanelContainer",
	&"WindowTitleBarFocused": &"PanelContainer", &"WindowTabs": &"TabBar", &"WindowTabsFocused": &"TabBar",
	&"WindowBody": &"MarginContainer", &"WindowTitleLabel": &"Label", &"WindowTitleLabelFocused": &"Label",
	&"WindowCloseButton": &"Button", &"InsetPanel": &"PanelContainer", &"CardPanel": &"PanelContainer",
	&"CardTitle": &"Label", &"SectionHeader": &"Label", &"DialogPanel": &"PanelContainer",
	&"DialogPanelDanger": &"PanelContainer", &"ModalScrim": &"Panel", &"ModalScrimDark": &"Panel",
	&"CastPanel": &"PanelContainer", &"TargetCard": &"PanelContainer", &"FloorBannerPanel": &"PanelContainer",
	&"PromptPanel": &"PanelContainer", &"QuantityPanel": &"PanelContainer", &"MinimapFrame": &"PanelContainer",
	&"StashModeStrip": &"PanelContainer", &"LogPanel": &"RichTextLabel", &"MainMenuButton": &"Button",
	&"ActionButton": &"Button", &"PrimaryButton": &"Button", &"DangerButton": &"Button", &"HoldButton": &"Button",
	&"CommandButton": &"Button", &"StepperButton": &"Button", &"IconButtonSmall": &"Button", &"FeatureChip": &"Button",
	&"ListRow": &"Button", &"ListRowCompact": &"Button", &"ListRowCapture": &"Button", &"InViewRow": &"Button",
	&"InViewRowAimed": &"Button", &"ProfileCard": &"Button", &"BodyThumb": &"Button", &"MenuRow": &"Button",
	&"ItemSlot": &"Button", &"EquipSlot": &"Button", &"HotbarSlot": &"Button", &"HotbarSlotEmpty": &"HotbarSlot",
	&"HotbarSlotActive": &"HotbarSlot", &"HotbarSlotValid": &"HotbarSlot", &"HotbarSlotInvalid": &"HotbarSlot",
	&"HotbarWaitButton": &"Button", &"CooldownSweep": &"TextureProgressBar", &"HpBar": &"ProgressBar",
	&"HpBarLow": &"ProgressBar", &"MpBar": &"ProgressBar", &"XpBar": &"ProgressBar", &"MiniHpBar": &"ProgressBar",
	&"RegenStrip": &"Control", &"ListScrollBar": &"VScrollBar", &"PixelScroll": &"ScrollContainer",
	&"BodyLabel": &"Label", &"MutedLabel": &"Label", &"DimLabel": &"Label", &"AccentLabel": &"Label",
	&"SuccessLabel": &"Label", &"WarningLabel": &"Label", &"DangerLabel": &"Label", &"GoldLabel": &"Label",
	&"XpLabel": &"Label", &"MicroLabel": &"Label", &"MicroBoldLabel": &"Label", &"MicroBold2xLabel": &"Label",
	&"HeadingLabel": &"Label", &"TitleLabel": &"Label", &"DisplayLabel": &"Label", &"KeyCap": &"Label",
	&"KeyCapAccent": &"Label", &"KeyCapDim": &"Label", &"BadgeDaily": &"Label", &"BadgeOnline": &"Label",
	&"BadgeOffline": &"Label", &"BadgeRandom": &"Label", &"BadgeIronman": &"Label", &"BadgeDone": &"Label",
	&"BadgeNew": &"Label", &"BadgePractice": &"Label", &"BadgeSummoned": &"Label", &"CountBadge": &"Label",
	&"ConditionChip": &"Label", &"ThreatChip": &"Label", &"ThreatChipMuted": &"Label", &"LethalChip": &"Label",
	&"LethalChipCrit": &"Label", &"HintChip": &"PanelContainer", &"EdgeArrow": &"TextureRect",
	&"TipPanel": &"PanelContainer", &"TipComparePanel": &"PanelContainer", &"TipTitle": &"Label",
	&"TipSubtitle": &"Label", &"TipBody": &"RichTextLabel", &"TipSeparator": &"HSeparator",
	&"MenuSeparator": &"HSeparator", &"TipFooter": &"Label", &"MenuPanel": &"PanelContainer", &"MenuHint": &"Label",
	&"ToastPanel": &"PanelContainer", &"ToastInfo": &"ToastPanel", &"ToastSuccess": &"ToastPanel",
	&"ToastWarning": &"ToastPanel", &"ToastDanger": &"ToastPanel", &"ToastTip": &"ToastPanel",
	&"PixelLineEdit": &"LineEdit", &"PixelLineEditError": &"LineEdit", &"QuantityField": &"LineEdit",
	&"PixelCheckBox": &"CheckBox", &"PixelOptionButton": &"OptionButton", &"SettingsTabs": &"TabBar",
}

var _theme: Theme


func before_each() -> void:
	_theme = load(THEME_PATH) as Theme


func test_the_theme_has_every_variation_of_the_contract() -> void:
	assert_not_null(_theme, "ui/theme/game_theme.tres loads")
	for variation: StringName in CONTRACT:
		assert_eq(_theme.get_type_variation_base(variation), CONTRACT[variation], "%s is a variation of %s" % [
				variation, CONTRACT[variation]])
	for base: StringName in [&"PopupMenu", &"TooltipPanel", &"TooltipLabel", &"Label", &"Button", &"LineEdit"]:
		assert_true(_theme.get_type_list().has(base), "the base type %s is styled" % base)


func test_the_default_font_is_the_body_token() -> void:
	# UI_DESIGN 9.4 and 31.4 (DECISIONS SK2): Pixeloid Sans at 9 through a FontVariation with 2 px above and below.
	var body := _theme.default_font as FontVariation
	assert_not_null(body, "the default font is a FontVariation")
	if body != null:
		assert_eq(body.base_font.resource_path, BODY_FONT_PATH)
		assert_eq(body.spacing_top, 2)
		assert_eq(body.spacing_bottom, 2)
	assert_eq(_theme.default_font_size, 9)
	assert_eq(_theme.get_constant(&"line_spacing", &"Label"), 0, "15-px lines, not Godot's 3-px spacing")
	assert_eq(_theme.get_color(&"font_color", &"Label"), UiPalette.TEXT)


func test_fonts_follow_the_9_4_tokens() -> void:
	var expected := {
		&"MicroLabel": ["silkscreen_regular.ttf", 8], &"MicroBoldLabel": ["silkscreen_bold.ttf", 8],
		&"MicroBold2xLabel": ["silkscreen_bold.ttf", 16], &"HeadingLabel": ["jersey10_regular.ttf", 19],
		&"TitleLabel": ["jersey10_regular.ttf", 37], &"DisplayLabel": ["jersey10_regular.ttf", 56],
		&"BodyLabel": ["pixeloid_sans.ttf", 9],
	}
	for variation: StringName in expected:
		var spec: Array = expected[variation]
		assert_eq(_file_of(_theme.get_font(&"font", variation)).get_file(), spec[0], "%s font" % variation)
		assert_eq(_theme.get_font_size(&"font_size", variation), spec[1], "%s size" % variation)
	assert_eq(_theme.get_font(&"font", &"BodyLabel"), _theme.default_font, "every body item shares one variation")
	assert_eq(_theme.get_constant(&"outline_size", &"HpBar"), 3, "Pixeloid 9 outlines need 3 for 1 px")
	assert_eq(_theme.get_constant(&"outline_size", &"XpBar"), 2, "Silkscreen 8 outlines need 2")
	assert_eq(_theme.get_constant(&"cooldown_outline_size", &"HotbarSlot"), 3,
			"Jersey 19 needs 3 to outline the inside of its counters too (the font spike)")


func test_every_flat_stylebox_is_crisp() -> void:
	var count := 0
	var textured := 0
	for type: StringName in _theme.get_type_list():
		for item: StringName in _theme.get_stylebox_list(type):
			var box := _theme.get_stylebox(item, type)
			if box is StyleBoxTexture:
				textured += 1
				var skin := box as StyleBoxTexture
				for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
					var margin := skin.get_texture_margin(side)
					assert_eq(margin, floorf(margin), "%s/%s: whole-pixel 9-slice margins" % [type, item])
			if box is StyleBoxFlat:
				var flat := box as StyleBoxFlat
				count += 1
				assert_false(flat.anti_aliasing, "%s/%s anti-aliasing" % [type, item])
				assert_eq(flat.shadow_size, 0, "%s/%s shadow" % [type, item])
				for corner in 4:
					assert_eq(flat.get_corner_radius(corner as Corner), 0, "%s/%s corner" % [type, item])
	assert_true(count > 60, "the recipes' flat boxes remain where the skin draws nothing (%d)" % count)
	assert_true(textured > 250, "the Torchlit Stone skin is textures by name (%d)" % textured)


func test_sample_recipes_match_ui_design_10() -> void:
	# The Torchlit Stone skin (DECISIONS SK6, SK7; UI_DESIGN 31.3): the window frame is a tiled 9-slice texture whose
	# content margin clears the 5-px carved frame; WindowBody gives the 3 px back, so the content keeps its rect.
	var window := _theme.get_stylebox(&"panel", &"WindowPanel") as StyleBoxTexture
	assert_not_null(window, "the window frame is painted")
	assert_eq(window.texture.resource_path, "res://ui/skin/styles/WindowPanel/panel.png")
	assert_eq(window.texture_margin_left, 8.0, "9-slice 8/8/8/8")
	assert_eq(window.axis_stretch_horizontal, StyleBoxTexture.AXIS_STRETCH_MODE_TILE, "the grain tiles")
	assert_eq(window.get_margin(SIDE_LEFT), 5.0, "SK7: WindowPanel's content margin 2 became 5")
	assert_eq(window.get_margin(SIDE_BOTTOM), 5.0)
	assert_eq(_theme.get_constant(&"margin_left", &"WindowBody"), 5, "the window content keeps its place")
	var action := _theme.get_stylebox(&"normal", &"ActionButton")
	assert_eq(action.get_minimum_size(), Vector2(16, 6), "content 8/3/8/3: 21-px buttons with a 15-px line")
	var dialog := _theme.get_stylebox(&"panel", &"DialogPanel")
	assert_true(dialog is StyleBoxTexture, "the dialog frame is painted")
	assert_eq(dialog.get_margin(SIDE_LEFT), 12.0, "the dialogs' 12/10 already clear the frame (SK7)")
	assert_eq(dialog.get_margin(SIDE_TOP), 10.0)
	var danger := _theme.get_stylebox(&"panel", &"DialogPanelDanger") as StyleBoxTexture
	assert_eq(danger.texture.resource_path, "res://ui/skin/styles/DialogPanelDanger/panel.png")
	var bar := _theme.get_stylebox(&"background", &"HpBar") as StyleBoxTexture
	assert_eq(Vector4(bar.expand_margin_left, bar.expand_margin_top, bar.expand_margin_right, bar.expand_margin_bottom),
			Vector4(3, 1, 3, 1), "the brass end caps stand outside the bar's rect")
	assert_eq(bar.get_margin(SIDE_LEFT), 1.0, "the fill keeps its 1-px inset")
	var fill := _theme.get_stylebox(&"fill", &"HpBar") as StyleBoxTexture
	assert_eq(fill.axis_stretch_horizontal, StyleBoxTexture.AXIS_STRETCH_MODE_TILE, "a tick every 22 px")
	var scrim := _theme.get_stylebox(&"panel", &"ModalScrimDark") as StyleBoxFlat
	assert_eq(scrim.bg_color, UiPalette.SCRIM_DARK, "void at 85 %")
	var key_cap := _theme.get_stylebox(&"normal", &"KeyCap")
	assert_eq(key_cap.get_minimum_size(), Vector2(6, 2), "content 3/0/3/2: 13-px chips with an 11-px line")
	assert_eq(_theme.get_color(&"stripe", &"ToastWarning"), UiPalette.WARNING)
	assert_eq(_theme.get_constant(&"separation", &"TipSeparator"), 7)
	assert_true(_theme.get_stylebox(&"panel", &"TargetCard") is StyleBoxTexture, "the two-colour frame is painted")


func test_the_palette_tokens() -> void:
	assert_eq(UiPalette.color(&"accent"), Color("#F2C14E"))
	assert_eq(UiPalette.color(&"no_such_token", UiPalette.VOID), UiPalette.VOID)
	assert_eq(UiPalette.ACCENT_BG.a8, 46, "the accent at 18 %")
	assert_eq(UiPalette.rarity(2), Color(0.30, 0.55, 0.95))
	assert_eq(UiPalette.rarity(99), UiPalette.rarity(0), "an unknown rarity reads as Common")
	assert_eq(UiPalette.tone(&"loot"), UiPalette.GOLD)
	assert_eq(UiPalette.tone(&"progress"), UiPalette.XP)
	assert_eq(UiPalette.element(&"element.fire"), Color(1.0, 0.5, 0.1))
	assert_eq(UiPalette.hex(UiPalette.TEXT), "#ede4d0", "parchment (UI_DESIGN 31.2)")
	var stone := {&"panel": "#1b181f", &"panel_raised": "#1d1a22", &"panel_hover": "#37313f", &"inset": "#0f0d12",
			&"border": "#3a3443", &"border_hi": "#5b5363", &"border_lo": "#07060a", &"stone_lo": "#24202a",
			&"brass": "#b88a3e", &"brass_hi": "#f0cf7c", &"brass_lo": "#6a4719", &"title_text": "#e9c97e",
			&"text_muted": "#a89f92", &"text_dim": "#6e665f", &"glow": "#ff9a3c", &"void": "#0c0b10",
			&"accent": "#f2c14e"}
	for token: StringName in stone:
		assert_eq(UiPalette.hex(UiPalette.color(token, Color.MAGENTA)), stone[token], "%s (UI_DESIGN 31.2)" % token)
	assert_eq(UiPalette.MM_ITEM, Color("#E9E5D9"), "the map colours do not change (SK5)")
	assert_eq(UiPalette.delta(-2), UiPalette.DANGER)


func test_the_glyph_atlas_matches_its_table() -> void:
	var atlas := UiGlyphs.atlas_texture()
	assert_not_null(atlas, "ui/skin/ui_glyphs.png is imported")
	assert_eq(Vector2i(atlas.get_size()), UiGlyphs.ATLAS_SIZE)
	var image := atlas.get_image()
	var used: Array[Rect2i] = []
	for glyph: StringName in UiGlyphs.GLYPHS:
		var cell: Rect2i = UiGlyphs.GLYPHS[glyph]
		assert_true(Rect2i(Vector2i.ZERO, UiGlyphs.ATLAS_SIZE).encloses(cell), "%s inside the atlas" % glyph)
		for other: Rect2i in used:
			assert_false(cell.intersects(other), "%s overlaps another cell" % glyph)
		used.append(cell)
		var opaque := 0
		for y in range(cell.position.y, cell.end.y):
			for x in range(cell.position.x, cell.end.x):
				if image.get_pixel(x, y).a > 0.0:
					opaque += 1
		assert_true(opaque > 0, "%s has art" % glyph)
		assert_not_null(UiGlyphs.texture(glyph))
	assert_eq(UiGlyphs.arrow_for(Vector2(1, 0)), &"arrow_e")
	assert_eq(UiGlyphs.arrow_for(Vector2(0, -1)), &"arrow_n", "y-down: north is up")
	assert_eq(UiGlyphs.arrow_for(Vector2(-1, 1)), &"arrow_sw")
	assert_eq(UiGlyphs.arrow_for(Vector2(3, 2)), &"arrow_se")
	assert_true(UiGlyphs.bbcode(&"check").begins_with("[img=bottom,baseline region=96,0,8,8"),
			"the glyph's bottom on the baseline: whole pixels at ×2 (UI_DESIGN 2.1)")
	assert_eq(UiGlyphs.bbcode(&"no_glyph"), "")


func test_the_cursor_set_matches_its_table() -> void:
	for kind: StringName in UiCursors.kinds():
		var image := UiCursors.image_for(kind, 1)
		assert_not_null(image, "%s exists" % kind)
		assert_eq(image.get_size(), Vector2i(16, 16), "%s is 16×16" % kind)
		var spot: Vector2i = UiCursors.KINDS[kind]["hotspot"]
		assert_true(Rect2i(0, 0, 16, 16).has_point(spot), "%s hotspot inside" % kind)
	assert_eq(UiCursors.image_for(&"attack", 2).get_size(), Vector2i(32, 32), "enlarged ×2 with nearest filtering")
	assert_eq(UiCursors.hotspot_for(&"move", 3), Vector2(24, 42), "the hotspot scales too")
	assert_true(UiCursors.is_world_kind(&"attack"))
	assert_false(UiCursors.is_world_kind(&"text"))
	assert_eq(UiCursors.shape_for(&"text"), Input.CURSOR_IBEAM)


func test_the_painter_art_has_the_right_dimensions() -> void:
	for glyph: StringName in SkinPainter.GLYPH_ART:
		var rows: Array = SkinPainter.GLYPH_ART[glyph]
		assert_eq(rows.size(), 7, "%s rows" % glyph)
		for row: String in rows:
			assert_eq(row.length(), 7, "%s columns" % glyph)
	for glyph: StringName in SkinPainter.BOX_ART:
		for row: String in SkinPainter.BOX_ART[glyph]:
			assert_eq(row.length(), 11, "%s columns" % glyph)
	for kind: StringName in SkinPainter.CURSOR_ART:
		var rows: Array = SkinPainter.CURSOR_ART[kind]
		assert_eq(rows.size(), 16, "%s rows" % kind)
		for row: String in rows:
			assert_eq(row.length(), 16, "%s columns" % kind)
	var atlas := SkinPainter.glyph_atlas()
	assert_eq(atlas.get_size(), UiGlyphs.ATLAS_SIZE)


func test_ui_format_numbers() -> void:
	assert_eq(UiFormat.number(12.0), "12", "integers without .0")
	assert_eq(UiFormat.number(7.25), "7.2", "at most one decimal (half-even like the stats)")
	assert_eq(UiFormat.percent(0.166), "16.6%")
	assert_eq(UiFormat.signed(4), "+4")
	assert_eq(UiFormat.signed(-1.5), "-1.5", "ASCII minus")
	assert_eq(UiFormat.amount(2.5), "3", "damage rounds half up")
	assert_eq(UiFormat.amount(0.3), "<1", "a non-zero value below 0.5")
	assert_eq(UiFormat.amount(0.0), "0")
	assert_eq(UiFormat.health(0.2), "1", "a living hero never shows 0")
	assert_eq(UiFormat.health(23.1), "24", "health rounds up while alive")
	assert_eq(UiFormat.health(24.0), "24")
	assert_eq(UiFormat.health(-3.0, false), "0")
	assert_eq(UiFormat.pair(23.1, 30, true), "24/30")
	assert_eq(UiFormat.turns(1), "1 turn")
	assert_eq(UiFormat.turns(2), "2 turns")
	assert_eq(UiFormat.count_noun(3, "point"), "3 points")


func test_ui_format_texts() -> void:
	assert_eq(UiFormat.modifier(4, Enums.StatModType.FLAT, "Attack"), "+4 Attack")
	assert_eq(UiFormat.modifier(0.2, Enums.StatModType.PERCENT_ADD, "Strength"), "+20% Strength")
	assert_eq(UiFormat.modifier(0.2, Enums.StatModType.PERCENT_MULT, "Strength"), "×1.2 Strength")
	assert_eq(UiFormat.becomes("24", "30"), "24 » 30")
	assert_eq(UiFormat.with_count("Health Potion", 2), "Health Potion ×2")
	assert_eq(UiFormat.with_count("Sword", 1), "Sword")
	assert_eq(UiFormat.join(PackedStringArray(["Sword", "", "right hand"])), "Sword · right hand")
	assert_eq(UiFormat.escape_bbcode("[b]x"), "[lb]b]x", "content names cannot inject BBCode")
	assert_eq(UiFormat.clock(49325), "13:42:05")
	assert_eq(UiFormat.clock(65), "1:05")
	var shift_r := InputEventKey.new()
	shift_r.physical_keycode = KEY_R
	shift_r.shift_pressed = true
	assert_eq(UiFormat.event_text(shift_r), "Shift+R")
	var numpad := InputEventKey.new()
	numpad.physical_keycode = KEY_KP_5
	assert_eq(UiFormat.event_text(numpad), "Num 5")
	assert_eq(UiFormat.action_text(&"cancel"), "Esc")
	assert_eq(UiFormat.action_text(&"no_such_action"), "")
	var font := _theme.default_font
	var font_size := _theme.default_font_size
	var cut := UiFormat.ellipsize("WWWWWWWWWWWWWWWWWWWW", font, font_size, 132)
	assert_true(cut.ends_with("…") and font.get_string_size(cut, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= 132.0)


# --- Milestone 18, step 1: the body font (DECISIONS SK2, UI_DESIGN 9.4, 31.4) -----------------------------------------


func test_the_body_line_keeps_its_15_pixels() -> void:
	# The FontVariation's 2 + 2 px of spacing give Pixeloid Sans 9 (ascent 9, descent 2) the line box Pixelify Sans 11
	# had, so every 15-px row, 21-px button and bar keeps its text where it was (9.4's vertical centring).
	var body := _theme.default_font
	var font_size := _theme.default_font_size
	assert_eq(body.get_ascent(font_size), 11.0, "ascent")
	assert_eq(body.get_descent(font_size), 4.0, "descent")
	assert_eq(body.get_height(font_size), 15.0, "line box")
	var label := Label.new()
	label.theme = _theme
	label.theme_type_variation = &"BodyLabel"
	label.text = "Gold 385 · Turn 212"
	tree.root.add_child(label)
	assert_eq(label.get_minimum_size().y, 15.0, "a BodyLabel line is 15 px tall")
	label.text = "Gold 385\nTurn 212"
	assert_eq(label.get_minimum_size().y, 30.0, "two lines, no extra line spacing")
	label.queue_free()
	var file := (body as FontVariation).base_font as FontFile
	for capital: String in ["H", "E", "B", "S", "0", "5", "8", "M", "W"]:
		assert_eq(_rows(file, font_size, capital, 11), Vector2i(4, 10),
				"%s: the 7-px capitals on rows 4 to 10" % capital)
	for small: String in ["x", "o", "a", "e", "s"]:
		assert_eq(_rows(file, font_size, small, 11), Vector2i(6, 10), "%s: the 5-px x-height on rows 6 to 10" % small)
	for descender: String in ["g", "p", "y"]:
		assert_eq(_rows(file, font_size, descender, 11).y, 12, "%s: descenders end inside the line" % descender)


func test_the_body_outline_is_exactly_one_pixel() -> void:
	# The outline_size of the body text (bars, popups) draws the whole 1-px ring around every glyph of printable
	# ASCII and the 9.5 punctuation, corners included, and nothing farther (measured 2026-11-05: 2 leaves the
	# diagonal corners open, 4 draws the same pixels as 3).
	var file := (_theme.default_font as FontVariation).base_font as FontFile
	var font_size := _theme.default_font_size
	var outline := _theme.get_constant(&"outline_size", &"HpBar")
	assert_eq(outline, int(Recipes.OUTLINE_1PX[&"body"]), "the bars use the body token's outline")
	assert_eq(WorldFonts.outline_size(WorldFonts.BODY), outline, "the world texts use the same value")
	var sample := "‹›…—–‘’“”•×·»«°"
	for code in range(33, 127):
		sample += String.chr(code)
	var missing := 0
	var farther := 0
	var drawn := 0
	for i in sample.length():
		var glyph := _mask(file, font_size, 0, sample.unicode_at(i))
		var ring := _mask(file, font_size, outline, sample.unicode_at(i))
		for spot: Vector2i in glyph:
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var near: Vector2i = spot + Vector2i(dx, dy)
					if not glyph.has(near) and not ring.has(near):
						missing += 1
		for spot: Vector2i in ring:
			if glyph.has(spot):
				continue
			drawn += 1
			var touches := false
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					touches = touches or glyph.has(spot + Vector2i(dx, dy))
			if not touches:
				farther += 1
	assert_true(drawn > 3000, "the outline was drawn (%d px)" % drawn)
	assert_eq(missing, 0, "every pixel next to a glyph (corners too) is outline")
	assert_eq(farther, 0, "no outline pixel is farther than 1 px from its glyph")


## The file a theme font draws with: its own path, or its base font's for a FontVariation.
func _file_of(font: Font) -> String:
	if font is FontVariation:
		return _file_of((font as FontVariation).base_font)
	return font.resource_path if font != null else ""


## The set pixels of the glyph [param code] at [param font_size] with [param outline], from the font's glyph cache,
## in pen coordinates (x from the pen, y from the baseline, negative above it).
func _mask(file: FontFile, font_size: int, outline: int, code: int) -> Dictionary:
	var key := Vector2i(font_size, outline)
	var glyph := file.get_glyph_index(font_size, code, 0)
	file.render_glyph(0, key, glyph)
	var out := {}
	var texture_index := file.get_glyph_texture_idx(0, key, glyph)
	if texture_index < 0:
		return out
	var image := file.get_texture_image(0, key, texture_index)
	if image == null or image.is_empty():
		return out
	var uv := file.get_glyph_uv_rect(0, key, glyph)
	var offset := file.get_glyph_offset(0, key, glyph)
	for py in int(uv.size.y):
		for px in int(uv.size.x):
			if image.get_pixel(int(uv.position.x) + px, int(uv.position.y) + py).a > 0.5:
				out[Vector2i(int(offset.x) + px, int(offset.y) + py)] = true
	return out


## The first and last rows of a [param ascent]-px-high line box that the glyph of [param text] covers.
func _rows(file: FontFile, font_size: int, text: String, ascent: int) -> Vector2i:
	var mask := _mask(file, font_size, 0, text.unicode_at(0))
	var first := 999
	var last := -999
	for spot: Vector2i in mask:
		first = mini(first, spot.y)
		last = maxi(last, spot.y)
	return Vector2i(ascent + first, ascent + last)


func test_a_pixel_art_skin_replaces_styles_and_icons_by_name() -> void:
	# UI_DESIGN 11.1: the designer's PNGs map to the variations by name and state.
	var root := "user://skin_test"
	var styles := root.path_join("styles")
	var icons := root.path_join("icons")
	var files: Array[String] = [styles.path_join("InsetPanel/panel.png"), styles.path_join("HpBar/fill.png"),
			styles.path_join("ItemSlot/focus.png"), icons.path_join("EquipSlot/silhouette_head.png")]
	var image := Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	for path: String in files:
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		assert_eq(image.save_png(path), OK)
	var recipes := Recipes.new()
	recipes.build()
	var loader := func(path: String) -> Texture2D: return ImageTexture.create_from_image(Image.load_from_file(path))
	var result: Dictionary = recipes.apply_skin(styles, icons, loader)
	assert_eq((result["used"] as PackedStringArray).size(), 4, "every file applied")
	assert_eq((result["unknown"] as PackedStringArray).size(), 0)
	var inset := recipes.theme.get_stylebox(&"panel", &"InsetPanel") as StyleBoxTexture
	assert_not_null(inset, "the panel became a texture")
	assert_eq(inset.texture_margin_left, 3.0, "9-slice 3/3/3/3 (UI_DESIGN 11.2)")
	assert_eq(inset.texture_margin_bottom, 3.0)
	assert_eq(Vector4(inset.get_margin(SIDE_LEFT), inset.get_margin(SIDE_TOP), inset.get_margin(SIDE_RIGHT),
			inset.get_margin(SIDE_BOTTOM)), Vector4(4, 3, 4, 3), "the recipe's content margins are kept")
	var fill := recipes.theme.get_stylebox(&"fill", &"HpBar") as StyleBoxTexture
	assert_eq(fill.texture_margin_top, 1.0, "bar fills 1/1/1/1")
	var focus := recipes.theme.get_stylebox(&"focus", &"ItemSlot") as StyleBoxTexture
	assert_eq(focus.texture_margin_left, 0.0, "fixed-size slot art is drawn whole")
	assert_true(recipes.theme.has_icon(&"silhouette_head", &"EquipSlot"), "icons too (the paperdoll silhouettes)")
	var typo := styles.path_join("InsetPanl/panel.png")
	DirAccess.make_dir_recursive_absolute(typo.get_base_dir())
	image.save_png(typo)
	files.append(typo)
	var fresh := Recipes.new()
	fresh.build()
	var again: Dictionary = fresh.apply_skin(styles, icons, loader)
	assert_eq(again["unknown"], PackedStringArray([typo]), "a file naming no variation is reported")
	for path: String in files:
		DirAccess.remove_absolute(path)
	for folder: String in ["InsetPanel", "HpBar", "ItemSlot", "InsetPanl"]:
		DirAccess.remove_absolute(styles.path_join(folder))
	DirAccess.remove_absolute(icons.path_join("EquipSlot"))
	for folder: String in [styles, icons, root]:
		DirAccess.remove_absolute(folder)


# --- Review 2026-10-25 -----------------------------------------------------------------------------------------------


func test_misnamed_skin_items_fail_the_build_too() -> void:
	# ui/README.md: "a typo never goes unnoticed" holds for item names (and their case) and icon folders as well.
	var root := "user://skin_typos"
	var styles := root.path_join("styles")
	var icons := root.path_join("icons")
	var good: Array[String] = [styles.path_join("ActionButton/hover.png"), styles.path_join("RegenStrip/lit.png"),
			icons.path_join("EquipSlot/silhouette_lring.png"), icons.path_join("HpBar/stripes.png")]
	var typos: Array[String] = [styles.path_join("ActionButton/hovered.png"), styles.path_join("HpBar/Fill.png"),
			icons.path_join("EquipSlt/silhouette_head.png"), icons.path_join("EquipSlot/silhuette_head.png")]
	var image := Image.create_empty(4, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	for path: String in good + typos:
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		assert_eq(image.save_png(path), OK)
	var recipes := Recipes.new()
	recipes.build()
	var loader := func(path: String) -> Texture2D: return ImageTexture.create_from_image(Image.load_from_file(path))
	var result: Dictionary = recipes.apply_skin(styles, icons, loader)
	var unknown: PackedStringArray = result["unknown"]
	for path: String in typos:
		assert_true(unknown.has(path), "%s is reported" % path)
	for path: String in good:
		assert_true((result["used"] as PackedStringArray).has(path), "%s is applied" % path)
	assert_eq(unknown.size(), typos.size())
	assert_false(recipes.theme.has_stylebox(&"hovered", &"ActionButton"), "no dead stylebox is left behind")
	assert_true(recipes.theme.get_stylebox(&"lit", &"RegenStrip") is StyleBoxTexture, "the regen pips are skinnable")
	for path: String in good + typos:
		DirAccess.remove_absolute(path)
	for folder: String in ["ActionButton", "RegenStrip", "HpBar"]:
		DirAccess.remove_absolute(styles.path_join(folder))
	for folder: String in ["EquipSlot", "HpBar", "EquipSlt"]:
		DirAccess.remove_absolute(icons.path_join(folder))
	for folder: String in [styles, icons, root]:
		DirAccess.remove_absolute(folder)


func test_key_names_show_characters_not_word_names() -> void:
	# UI_DESIGN 6.3 and the 4.6 / 4.24 mockups: ".", ">", "<", "?", "/", "," (headless runs name the US keys).
	assert_eq(UiFormat.action_text(&"wait", 0), ".", "not \"Period\"")
	assert_eq(UiFormat.action_text(&"wait", 1), "Num 5")
	assert_eq(UiFormat.action_text(&"wait", 2), "Space")
	assert_eq(UiFormat.action_text(&"descend"), ">", "Shift+Period reads \">\"")
	assert_eq(UiFormat.action_text(&"leave"), "<")
	assert_eq(UiFormat.action_text(&"toggle_help", 0), "F1")
	assert_eq(UiFormat.action_text(&"toggle_help", 1), "?")
	assert_eq(UiFormat.action_text(&"slot_split"), "/")
	assert_eq(UiFormat.action_text(&"pick_up", 0), "G")
	assert_eq(UiFormat.action_text(&"pick_up", 1), ",")
	assert_eq(UiFormat.action_text(&"rest"), "Shift+R", "letters keep the Shift+ form")
	var ctrl_one := InputEventKey.new()
	ctrl_one.physical_keycode = KEY_1
	ctrl_one.ctrl_pressed = true
	assert_eq(UiFormat.event_text(ctrl_one), "Ctrl+1")
	var cap := KeyCap.new()
	cap.action = &"descend"
	assert_eq(cap.text, ">", "key caps read the same names")
	cap.free()
	assert_eq(UiFormat.key_label(KEY_SLASH), "/")
	assert_eq(UiFormat.key_label(KEY_F1), "F1")
	assert_eq(UiFormat.key_label(KEY_NONE), "")


func test_the_error_field_keeps_its_danger_border_while_focused() -> void:
	# The focus boxes are Torchlit Stone frames (transparent inside, drawn over the state box).
	var focus := _theme.get_stylebox(&"focus", &"PixelLineEditError") as StyleBoxTexture
	var ring := focus.texture.get_image()
	assert_eq(ring.get_pixel(0, 4).to_html(), UiPalette.DANGER.to_html(),
			"the focus ring would hide the error border (review R5)")
	assert_eq(ring.get_pixel(1, 4).a, 0.0, "1 px wide")
	assert_eq(focus.get_margin(SIDE_LEFT), 5.0, "content margins unchanged")
	var plain := (_theme.get_stylebox(&"focus", &"PixelLineEdit") as StyleBoxTexture).texture.get_image()
	assert_eq(plain.get_pixel(0, 4).to_html(), UiPalette.ACCENT.to_html())
	var primary := (_theme.get_stylebox(&"focus", &"PrimaryButton") as StyleBoxTexture).texture.get_image()
	assert_eq(primary.get_pixel(1, 10).to_html(), UiPalette.ACCENT.to_html(),
			"filled buttons keep a 2-px ring, so their focus reads apart from their own frame (review R4)")
	assert_eq(primary.get_pixel(2, 10).a, 0.0)


# --- Integration fixes (wave 4, 2026-10-26) --------------------------------------------------------------------------


func test_the_stairs_marker_stands_apart_from_every_other_map_colour() -> void:
	# run_map: the legend's "stairs down" (#F2C14E, the accent) and "chest, hoard chest" (#FFE27A) were two close
	# yellows on the map's 16-px and the minimap's 3-px squares; the accent is also the travel cursor's colour.
	var others := {
		&"mm_player": UiPalette.MM_PLAYER, &"mm_enemy": UiPalette.MM_ENEMY, &"mm_exit": UiPalette.MM_EXIT,
		&"mm_chest": UiPalette.MM_CHEST, &"mm_stash": UiPalette.MM_STASH, &"mm_item": UiPalette.MM_ITEM,
		&"mm_floor": UiPalette.MM_FLOOR, &"mm_floor_lit": UiPalette.MM_FLOOR_LIT, &"mm_wall": UiPalette.MM_WALL,
		&"mm_wall_lit": UiPalette.MM_WALL_LIT, &"accent (the travel cursor)": UiPalette.ACCENT,
	}
	for vision: StringName in [&"normal", &"deuteranopia", &"protanopia"]:
		var least := 40.0 if vision == &"normal" else 25.0
		for token: StringName in others:
			var distance := _delta_e(UiPalette.MM_STAIRS, others[token], vision)
			assert_true(distance >= least, "stairs vs %s (%s): CIELAB distance %.1f, at least %.0f" % [token, vision,
					distance, least])
	assert_eq(UiPalette.color(&"mm_stairs"), UiPalette.MM_STAIRS, "the map legend reads the same token")


# The CIE76 distance between two colours in CIELAB (D65), as seen with [param vision]: normal, or a red-green
# deficiency simulated in linear RGB (Viénot, Brettel and Mollon 1999).
func _delta_e(a: Color, b: Color, vision: StringName) -> float:
	var lab_a := _lab(_simulate(_linear(a), vision))
	var lab_b := _lab(_simulate(_linear(b), vision))
	return lab_a.distance_to(lab_b)


func _linear(c: Color) -> Vector3:
	return Vector3(_channel(c.r), _channel(c.g), _channel(c.b))


func _channel(value: float) -> float:
	return value / 12.92 if value <= 0.04045 else pow((value + 0.055) / 1.055, 2.4)


func _simulate(rgb: Vector3, vision: StringName) -> Vector3:
	match vision:
		&"deuteranopia":
			var rg := 0.29275 * rgb.x + 0.70725 * rgb.y
			return Vector3(rg, rg, -0.02234 * rgb.x + 0.02234 * rgb.y + rgb.z)
		&"protanopia":
			var pg := 0.11238 * rgb.x + 0.88762 * rgb.y
			return Vector3(pg, pg, 0.00401 * rgb.x - 0.00401 * rgb.y + rgb.z)
	return rgb


func _lab(rgb: Vector3) -> Vector3:
	var x := (0.4124 * rgb.x + 0.3576 * rgb.y + 0.1805 * rgb.z) / 0.95047
	var y := 0.2126 * rgb.x + 0.7152 * rgb.y + 0.0722 * rgb.z
	var z := (0.0193 * rgb.x + 0.1192 * rgb.y + 0.9505 * rgb.z) / 1.08883
	var fx := _lab_f(x)
	var fy := _lab_f(y)
	var fz := _lab_f(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


func _lab_f(t: float) -> float:
	return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
