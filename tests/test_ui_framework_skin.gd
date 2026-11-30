extends TestCase
## The Kelp & Coral skin and the formats (GDD §17.6, §15.1; DD UI_DESIGN 5.5, 9-12): the generated theme defines every
## variation of the theme contract (DD's kept ones and BE's) with the palette's colours and the Doto and Handjet type
## tokens, every StyleBoxFlat is crisp (no anti-aliasing, no corner radius, no shadow), the glyph atlas cells and cursor
## images exist and match the lookup tables, the painter's art has the right dimensions, and UiFormat writes numbers
## the UI_DESIGN way. Phase C1 replaced DD's Torchlit Stone checks (and the pixel-font glyph checks: the fonts are
## vector fonts drawn at the physical resolution now).

const SkinPainter := preload("res://tools/theme/skin_painter.gd")
const Recipes := preload("res://tools/theme/theme_recipes.gd")
const THEME_PATH := "res://ui/theme/game_theme.tres"
## The files of the type tokens (GDD §17.6).
const BODY_FONT_PATH := "res://assets/fonts/handjet_variable.ttf"
const TITLE_FONT_PATH := "res://assets/fonts/doto_variable.ttf"

## Every variation of the theme contract and its base type: DD's kept ones (UI_DESIGN 10) and BE's (phase C1).
const CONTRACT := {
	&"SidebarPanel": &"PanelContainer", &"WindowPanel": &"PanelContainer", &"WindowTitleBar": &"PanelContainer",
	&"WindowTitleBarFocused": &"PanelContainer", &"WindowTabs": &"TabBar", &"WindowTabsFocused": &"TabBar",
	&"WindowBody": &"MarginContainer", &"WindowTitleLabel": &"Label", &"WindowTitleLabelFocused": &"Label",
	&"WindowCloseButton": &"Button", &"InsetPanel": &"PanelContainer", &"CardPanel": &"PanelContainer",
	&"CardTitle": &"Label", &"SectionHeader": &"Label", &"DialogPanel": &"PanelContainer",
	&"DialogPanelDanger": &"PanelContainer", &"ModalScrim": &"Panel", &"ModalScrimDark": &"Panel",
	&"CastPanel": &"PanelContainer", &"TargetCard": &"PanelContainer", &"FloorBannerPanel": &"PanelContainer",
	&"PromptPanel": &"PanelContainer", &"QuantityPanel": &"PanelContainer", &"MinimapFrame": &"PanelContainer",
	&"LogPanel": &"RichTextLabel", &"MainMenuButton": &"Button",
	&"ActionButton": &"Button", &"PrimaryButton": &"Button", &"DangerButton": &"Button", &"HoldButton": &"Button",
	&"CommandButton": &"Button", &"StepperButton": &"Button", &"IconButtonSmall": &"Button", &"FeatureChip": &"Button",
	&"ListRow": &"Button", &"ListRowCompact": &"Button", &"ListRowCapture": &"Button", &"InViewRow": &"Button",
	&"InViewRowAimed": &"Button", &"BodyThumb": &"Button", &"MenuRow": &"Button",
	&"ItemSlot": &"Button", &"EquipSlot": &"Button", &"HotbarSlot": &"Button", &"HotbarSlotEmpty": &"HotbarSlot",
	&"HotbarSlotActive": &"HotbarSlot", &"HotbarSlotValid": &"HotbarSlot", &"HotbarSlotInvalid": &"HotbarSlot",
	&"HotbarWaitButton": &"Button", &"CooldownSweep": &"TextureProgressBar", &"HpBar": &"ProgressBar",
	&"HpBarLow": &"ProgressBar", &"MpBar": &"ProgressBar", &"XpBar": &"ProgressBar", &"MiniHpBar": &"ProgressBar",
	&"RegenStrip": &"Control", &"ListScrollBar": &"VScrollBar", &"PixelScroll": &"ScrollContainer",
	&"BodyLabel": &"Label", &"MutedLabel": &"Label", &"DimLabel": &"Label", &"AccentLabel": &"Label",
	&"SuccessLabel": &"Label", &"WarningLabel": &"Label", &"DangerLabel": &"Label", &"GoldLabel": &"Label",
	&"XpLabel": &"Label", &"MicroLabel": &"Label", &"MicroBoldLabel": &"Label", &"MicroBold2xLabel": &"Label",
	&"HeadingLabel": &"Label", &"TitleLabel": &"Label", &"DisplayLabel": &"Label", &"KeyCap": &"Label",
	&"KeyCapAccent": &"Label", &"KeyCapDim": &"Label", &"BadgeRandom": &"Label", &"BadgeNew": &"Label",
	&"BadgeSummoned": &"Label", &"CountBadge": &"Label",
	&"ConditionChip": &"Label", &"ThreatChip": &"Label", &"ThreatChipMuted": &"Label", &"LethalChip": &"Label",
	&"LethalChipCrit": &"Label", &"HintChip": &"PanelContainer", &"EdgeArrow": &"TextureRect",
	&"TipPanel": &"PanelContainer", &"TipComparePanel": &"PanelContainer", &"TipTitle": &"Label",
	&"TipSubtitle": &"Label", &"TipBody": &"RichTextLabel", &"TipSeparator": &"HSeparator",
	&"MenuSeparator": &"HSeparator", &"TipFooter": &"Label", &"MenuPanel": &"PanelContainer", &"MenuHint": &"Label",
	&"ToastPanel": &"PanelContainer", &"ToastInfo": &"ToastPanel", &"ToastSuccess": &"ToastPanel",
	&"ToastWarning": &"ToastPanel", &"ToastDanger": &"ToastPanel", &"ToastTip": &"ToastPanel",
	&"PixelLineEdit": &"LineEdit", &"PixelLineEditError": &"LineEdit", &"QuantityField": &"LineEdit",
	&"PixelCheckBox": &"CheckBox", &"PixelOptionButton": &"OptionButton", &"SettingsTabs": &"TabBar",
	# Phase C1 (GDD §17.6, §15): BE's parts.
	&"StageBackdrop": &"PanelContainer", &"StageVignette": &"Panel", &"BossCard": &"Button",
	&"BossCardMorvath": &"BossCard", &"BossCardGlacius": &"BossCard", &"BossCardPyraxis": &"BossCard",
	&"BossCardGleaming": &"BossCard", &"BossCardRandom": &"BossCard", &"RosterTile": &"Button",
	&"RosterTileLocked": &"RosterTile", &"RosterTileEmpty": &"RosterTile", &"CharacterCard": &"RosterTile",
	&"SecondaryButton": &"ActionButton", &"KeyCapOnAccent": &"Label", &"EnergyBar": &"ProgressBar",
	&"ManaBar": &"MpBar", &"CorruptionBar": &"ProgressBar", &"CorruptionBarMorvath": &"ProgressBar",
	&"CorruptionBarGlacius": &"ProgressBar", &"CorruptionBarPyraxis": &"ProgressBar",
	&"CorruptionBarGleaming": &"ProgressBar", &"Chip": &"Label", &"ChipDim": &"Label", &"ChipAccent": &"Label",
	&"ChipDanger": &"Label", &"ChipWarn": &"Label", &"ChipPassive": &"Label", &"ChipGood": &"Label",
	&"ChipCold": &"Label", &"ChipGold": &"Label", &"ChipHunt": &"Label", &"GateChip": &"ChipHunt",
	&"HuntChip": &"ChipHunt", &"IntelBadge": &"ChipHunt", &"DispositionChip": &"ChipHunt",
	&"DispositionChipHostile": &"ChipDanger", &"DispositionChipPassive": &"ChipPassive",
	&"DispositionChipFlee": &"ChipGood", &"LevelChip": &"ChipAccent", &"LockedChip": &"ChipDim",
	&"TurnChip": &"Chip", &"HuntLabel": &"Label", &"HuntHeadingLabel": &"Label", &"HuntMicroLabel": &"Label",
	&"QuestGlyph": &"Label", &"QuestGlyphDim": &"Label", &"TileNameLabel": &"Label", &"CooldownLabel": &"Label",
	&"EnergyLabel": &"Label", &"ManaLabel": &"Label", &"HpLabel": &"Label", &"DispositionHostileLabel": &"Label",
	&"DispositionPassiveLabel": &"Label", &"DispositionFleeLabel": &"Label", &"TrackerRow": &"PanelContainer",
	&"TrackerRowHunt": &"PanelContainer", &"IntelPip": &"Control", &"TradeRow": &"Button",
	&"QuestRow": &"ListRowCompact", &"HuntBlock": &"CardPanel", &"DetailPanel": &"CardPanel",
	&"ModalPanel": &"DialogPanel", &"BannerPanel": &"FloorBannerPanel", &"ToastHunt": &"ToastPanel",
	&"TipSection": &"SectionHeader",
}
## The variations of DD's dropped screens (party, guild, market, colosseum, stealth, the graveyard, the daily and
## online badges...; GDD §17.6, §18.4) that phase C1 removed.
const DROPPED: Array[StringName] = [
	&"AllyBadge", &"AllyFrame", &"AllyLabel", &"ApplicantCard", &"BadgeAbyss", &"BadgeBout", &"BadgeChampion",
	&"BadgeDaily", &"BadgeDone", &"BadgeEpic", &"BadgeIronman", &"BadgeNovice", &"BadgeOffline", &"BadgeOnline",
	&"BadgePractice", &"BadgeQuiet", &"BadgeSold", &"BadgeSpouse", &"BadgeVeteran", &"BadgeWeekend", &"BoutStrip",
	&"GoldHeadingLabel", &"GoodsTile", &"GoodsTileDashed", &"InfoLabel", &"LadderCell", &"LadderCellYou",
	&"MainMenuButtonAlly", &"MarketRow", &"OrderChip", &"OrderChipAttack", &"OrderChipFollow", &"OrderChipHold",
	&"OrderChipRegroup", &"OrderChipScout", &"OrderWhoCell", &"PartyCard", &"PartyFrame", &"PartyStripChip",
	&"PayrollBox", &"PayrollBoxShort", &"ProfileCard", &"RosterTileDashed", &"SneakChip", &"SpouseMicroLabel",
	&"StashModeStrip", &"StripeBox", &"StripeBoxDanger", &"SuspiciousLabel", &"ThreatChipSuspicious",
	&"TombstonePanel", &"MutedOutlinedLabel",
]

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


func test_the_dropped_screens_variations_are_gone() -> void:
	assert_true(DROPPED.size() >= 47, "about 47 dropped-feature variations (GDD §17.6)")
	for variation: StringName in DROPPED:
		assert_false(_theme.get_type_list().has(variation), "%s is gone" % variation)
		assert_eq(_theme.get_type_variation_base(variation), &"", "%s is no variation any more" % variation)


func test_the_default_font_is_the_body_token() -> void:
	# GDD §17.6: Handjet for the body, through a FontVariation whose 1 + 1 px of spacing keep DD's 15-px line.
	var body := _theme.default_font as FontVariation
	assert_not_null(body, "the default font is a FontVariation")
	if body != null:
		assert_eq(body.base_font.resource_path, BODY_FONT_PATH)
		assert_eq(body.spacing_top, 1)
		assert_eq(body.spacing_bottom, 1)
	assert_eq(_theme.default_font_size, 11, "GDD §17.6's 10.5 on whole pixels")
	assert_eq(_theme.get_constant(&"line_spacing", &"Label"), 0, "15-px lines, not Godot's 3-px spacing")
	assert_eq(_theme.get_color(&"font_color", &"Label"), UiPalette.TEXT)


func test_fonts_follow_the_17_6_tokens() -> void:
	# [file, size, weight]: Doto 900 for titles, headings, tile names and cooldown digits; Handjet for the body and,
	# at weight 600, micro text.
	var expected := {
		&"BodyLabel": [BODY_FONT_PATH, 11, 400], &"MicroLabel": [BODY_FONT_PATH, 9, 600],
		&"MicroBoldLabel": [BODY_FONT_PATH, 9, 700], &"MicroBold2xLabel": [TITLE_FONT_PATH, 18, 900],
		&"HeadingLabel": [TITLE_FONT_PATH, 13, 900], &"TitleLabel": [TITLE_FONT_PATH, 30, 900],
		&"DisplayLabel": [TITLE_FONT_PATH, 40, 900], &"TileNameLabel": [TITLE_FONT_PATH, 11, 900],
		&"CooldownLabel": [TITLE_FONT_PATH, 16, 900],
	}
	var wght := TextServerManager.get_primary_interface().name_to_tag("wght")
	for variation: StringName in expected:
		var spec: Array = expected[variation]
		var font := _theme.get_font(&"font", variation) as FontVariation
		assert_not_null(font, "%s draws with a FontVariation" % variation)
		if font == null:
			continue
		assert_eq(font.base_font.resource_path, spec[0], "%s font" % variation)
		assert_eq(_theme.get_font_size(&"font_size", variation), spec[1], "%s size" % variation)
		assert_eq(int(font.variation_opentype.get(wght, 0)), spec[2], "%s weight" % variation)
	assert_eq(_theme.get_font(&"font", &"BodyLabel"), _theme.default_font, "every body item shares one variation")
	assert_eq(_theme.get_font(&"cooldown_font", &"HotbarSlot"), _theme.get_font(&"font", &"CooldownLabel"),
			"the hotbar's cooldown digits are Doto 900 at 16")
	assert_eq(_theme.get_font_size(&"cooldown_font_size", &"HotbarSlot"), 16)
	assert_eq(_theme.get_color(&"cooldown_color", &"HotbarSlot"), UiPalette.ACCENT, "in the coral")
	for token: StringName in Recipes.OUTLINE_1PX:
		assert_eq(Recipes.OUTLINE_1PX[token], 2, "%s: a vector font's 1-px outline is 2" % token)
	assert_eq(_theme.get_constant(&"outline_size", &"HpBar"), 2)
	assert_eq(_theme.get_constant(&"cooldown_outline_size", &"HotbarSlot"), 2)


func test_the_line_boxes_keep_dds_layout() -> void:
	# Every token keeps DD's line box through its spacing, so every 15-px row, 21-px button, 13-px chip and bar keeps
	# its text where it was: body 11 + 4, micro 9 + 2, heading 16 + 6, title 30 + 10.
	var boxes := {&"BodyLabel": Vector2(11, 4), &"MicroLabel": Vector2(9, 2), &"MicroBoldLabel": Vector2(9, 2),
			&"MicroBold2xLabel": Vector2(17, 4), &"HeadingLabel": Vector2(16, 6), &"TitleLabel": Vector2(30, 10)}
	for variation: StringName in boxes:
		var font := _theme.get_font(&"font", variation)
		var font_size := _theme.get_font_size(&"font_size", variation)
		var box: Vector2 = boxes[variation]
		assert_eq(font.get_ascent(font_size), box.x, "%s ascent" % variation)
		assert_eq(font.get_descent(font_size), box.y, "%s descent" % variation)
	var label := Label.new()
	label.theme = _theme
	label.theme_type_variation = &"BodyLabel"
	label.text = "Gold 385 · Turn 212"
	tree.root.add_child(label)
	assert_eq(label.get_minimum_size().y, 15.0, "a BodyLabel line is 15 px tall")
	label.text = "Gold 385\nTurn 212"
	assert_eq(label.get_minimum_size().y, 30.0, "two lines, no extra line spacing")
	label.queue_free()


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
	assert_true(textured > 250, "the Kelp & Coral skin is textures by name (%d)" % textured)


func test_sample_recipes_match_the_kelp_and_coral_parts() -> void:
	# The window frame is a 9-slice of the speckled panel (12-px margins: the rounded hairline, the bevel and the inner
	# glow), tiled; its content margin keeps DD's 5 px, and WindowBody's 5 more, so the content keeps its rect.
	var window := _theme.get_stylebox(&"panel", &"WindowPanel") as StyleBoxTexture
	assert_not_null(window, "the window frame is painted")
	assert_eq(window.texture.resource_path, "res://ui/skin/styles/WindowPanel/panel.png")
	assert_eq(window.texture_margin_left, 12.0, "9-slice 12/12/12/12")
	assert_eq(window.axis_stretch_horizontal, StyleBoxTexture.AXIS_STRETCH_MODE_TILE, "the speckles tile")
	assert_eq(window.get_margin(SIDE_LEFT), 5.0)
	assert_eq(window.get_margin(SIDE_BOTTOM), 5.0)
	assert_eq(_theme.get_constant(&"margin_left", &"WindowBody"), 5, "the window content keeps its place")
	var action := _theme.get_stylebox(&"normal", &"ActionButton")
	assert_eq(action.get_minimum_size(), Vector2(16, 6), "content 8/3/8/3: 21-px buttons with a 15-px line")
	var dialog := _theme.get_stylebox(&"panel", &"DialogPanel")
	assert_true(dialog is StyleBoxTexture, "the dialog frame is painted")
	assert_eq(dialog.get_margin(SIDE_LEFT), 12.0)
	assert_eq(dialog.get_margin(SIDE_TOP), 10.0)
	var danger := _theme.get_stylebox(&"panel", &"DialogPanelDanger") as StyleBoxTexture
	assert_eq(danger.texture.resource_path, "res://ui/skin/styles/DialogPanelDanger/panel.png")
	var bar := _theme.get_stylebox(&"background", &"HpBar") as StyleBoxTexture
	assert_eq(Vector4(bar.expand_margin_left, bar.expand_margin_top, bar.expand_margin_right, bar.expand_margin_bottom),
			Vector4.ZERO, "no end caps: the trough is the bar's rect")
	assert_eq(bar.get_margin(SIDE_LEFT), 1.0, "the fill keeps its 1-px inset")
	var fill := _theme.get_stylebox(&"fill", &"HpBar") as StyleBoxTexture
	assert_eq(fill.texture_margin_top, 1.0, "its light top line and dark bottom line stay 1 px")
	var scrim := _theme.get_stylebox(&"panel", &"ModalScrimDark") as StyleBoxFlat
	assert_eq(scrim.bg_color, UiPalette.SCRIM_DARK, "the stage at 85 %")
	var key_cap := _theme.get_stylebox(&"normal", &"KeyCap")
	assert_eq(key_cap.get_minimum_size(), Vector2(6, 2), "content 3/0/3/2: 13-px chips with an 11-px line")
	assert_eq(_theme.get_color(&"stripe", &"ToastWarning"), UiPalette.WARNING)
	assert_eq(_theme.get_constant(&"separation", &"TipSeparator"), 7)
	assert_true(_theme.get_stylebox(&"panel", &"TargetCard") is StyleBoxTexture, "the danger-topped frame is painted")
	var selected := _theme.get_stylebox(&"pressed", &"BossCardGlacius") as StyleBoxTexture
	assert_eq(selected.expand_margin_left, 13.0, "a selected card's outer ring and glow stand outside its rect")
	assert_eq(selected.texture_margin_left, 25.0)
	var card := Button.new()
	card.theme = _theme
	card.theme_type_variation = &"BossCardGlacius"
	tree.root.add_child(card)
	assert_eq(card.get_theme_stylebox(&"normal"), _theme.get_stylebox(&"normal", &"BossCard"),
			"a boss's card takes the base card's other states through the variation chain")
	assert_eq(card.get_theme_stylebox(&"pressed"), selected, "and its own selection")
	card.queue_free()
	assert_eq(_theme.get_color(&"font_color", &"PrimaryButton"), UiPalette.ON_ACCENT, "on_accent text on the coral")
	assert_eq(_theme.get_constant(&"key_cap_on_accent", &"PrimaryButton"), 1)
	assert_eq(_theme.get_color(&"font_color", &"SectionHeader"), UiPalette.ACCENT, "section heads are coral")
	assert_eq(_theme.get_color(&"font_selected_color", &"WindowTabs"), UiPalette.ACCENT_2, "the active tab is mint")
	assert_eq(_theme.get_color(&"font_color", &"TitleLabel"), UiPalette.ACCENT_2, "display titles are mint")
	assert_eq(_theme.get_color(&"font_color", &"ChipHunt"), Color.WHITE, "hunt parts are white, tinted by the code")
	assert_eq(_theme.get_constant(&"ticks", &"CorruptionBarPyraxis"), 6, "six stage ticks")
	assert_eq(_theme.get_color(&"hunt", &"CorruptionBarPyraxis"), UiPalette.BOSS_PYRAXIS)


func test_the_palette_tokens() -> void:
	# GDD §17.6's tokens, by their GDD names.
	var tokens := {&"stage": "#040c08", &"panel": "#08160f", &"inset": "#040d08", &"track": "#020a05",
			&"line": "#1f5236", &"line_2": "#12321f", &"bevel_lo": "#020604", &"text": "#d3eadb",
			&"text_dim": "#6f9880", &"title": "#e6f6ea", &"accent": "#ff6e66", &"on_accent": "#1a0405",
			&"accent_2": "#8ef0a8", &"hp": "#e0606a", &"mana": "#4a86e8", &"xp": "#8fa6ff", &"warn": "#f0c46a",
			&"danger": "#e25544", &"hostile": "#e25544", &"boss_morvath": "#3ba7b5", &"boss_glacius": "#8fe6ff",
			&"boss_pyraxis": "#ff7a1f", &"boss_gleaming": "#f7d25c", &"boss_gleaming_accent": "#9a6bff",
			&"disp_hostile": "#e25544", &"disp_passive": "#e8dc3c", &"disp_flee": "#7bd66a",
			&"energy_back": "#3a2a0e", &"chilled": "#8fd3ff", &"nourished": "#8bd66a", &"illuminated": "#f7d25c"}
	for token: StringName in tokens:
		assert_eq(UiPalette.hex(UiPalette.color(token, Color.MAGENTA)), tokens[token], "%s (GDD §17.6)" % token)
	assert_eq(UiPalette.BEVEL_HI, Color8(130, 240, 160, 41), "bevel_hi: mint at 16 %")
	assert_eq(UiPalette.GLOW, Color8(130, 240, 160, 18), "glow: mint at 7 %")
	assert_eq(UiPalette.VOID, UiPalette.STAGE, "the clear colour is the stage (GDD §15.1)")
	assert_eq(UiPalette.BORDER, UiPalette.LINE, "DD's frame token is the hairline")
	assert_eq(UiPalette.WARNING, UiPalette.WARN)
	assert_eq(UiPalette.color(&"no_such_token", UiPalette.VOID), UiPalette.VOID)
	assert_eq(UiPalette.ACCENT_BG.a8, 46, "the accent at 18 %")
	assert_eq(UiPalette.rarity(2), Color(0.30, 0.55, 0.95))
	assert_eq(UiPalette.rarity(99), UiPalette.rarity(0), "an unknown rarity reads as Common")
	assert_eq(UiPalette.tone(&"loot"), UiPalette.GOLD)
	assert_eq(UiPalette.tone(&"progress"), UiPalette.XP)
	assert_eq(UiPalette.tone(&"quest"), UiPalette.ACCENT, "quest lines in the accent (GDD §15.2 H16)")
	assert_eq(UiPalette.element(&"element.fire"), Color(1.0, 0.5, 0.1))
	assert_eq(UiPalette.MM_ITEM, Color("#E9E5D9"), "the map colours do not change")
	assert_eq(UiPalette.delta(-2), UiPalette.DANGER)
	assert_eq(UiPalette.boss(&"glacius"), UiPalette.BOSS_GLACIUS)


func test_the_hunt_colour_follows_the_hunted_boss() -> void:
	var before := UiPalette.hunt()
	UiPalette.set_hunt(UiPalette.BOSS_PYRAXIS)
	assert_eq(UiPalette.hunt(), UiPalette.BOSS_PYRAXIS)
	assert_eq(UiPalette.color(&"hunt"), UiPalette.BOSS_PYRAXIS, "the token by name")
	assert_eq(UiPalette.tone(UiPalette.TONE_HUNT), UiPalette.BOSS_PYRAXIS, "the hunt's log tone")
	UiPalette.set_hunt(before)


func test_the_coral_reads_apart_from_danger() -> void:
	# GDD §17.6's colour guard: the coral accent sits near the danger and hostile red; M3a checks that the two read
	# apart (CIELAB distance), and danger always comes with a word, stripe or shape besides.
	var normal := _delta_e(UiPalette.ACCENT, UiPalette.DANGER, &"normal")
	assert_true(normal >= 10.0, "coral vs danger: CIELAB distance %.1f, at least 10" % normal)
	assert_ne(UiPalette.ACCENT, UiPalette.DANGER)
	assert_ne(UiPalette.ACCENT, UiPalette.HOSTILE, "the coral never marks a threat")


func test_the_clear_colour_is_the_stage_and_fonts_oversample() -> void:
	var clear: Color = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color")
	assert_true(clear.is_equal_approx(UiPalette.STAGE), "GDD §15.1: the clear colour is stage (%s)" % clear)
	assert_true(bool(ProjectSettings.get_setting("gui/fonts/dynamic_fonts/use_oversampling")),
			"GDD §17.6: the vector fonts render at the physical resolution")
	var overlay_script := load("res://scripts/ui/framework/overlay.gd") as GDScript
	var warmed: int = overlay_script.call(&"warm_theme_fonts")
	assert_true(warmed >= 9, "every type token's font is warmed at boot (%d font and size pairs)" % warmed)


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
	var cut := UiFormat.ellipsize("WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW", font, font_size, 132)
	assert_true(cut.ends_with("…") and font.get_string_size(cut, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= 132.0)



func test_a_pixel_art_skin_replaces_styles_and_icons_by_name() -> void:
	# UI_DESIGN 11.1: a skin's PNGs map to the variations by name and state.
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
	assert_eq(inset.texture_margin_left, 3.0, "9-slice 3/3/3/3: the 2-px corners and the inset bevel")
	assert_eq(inset.texture_margin_bottom, 3.0)
	assert_eq(Vector4(inset.get_margin(SIDE_LEFT), inset.get_margin(SIDE_TOP), inset.get_margin(SIDE_RIGHT),
			inset.get_margin(SIDE_BOTTOM)), Vector4(4, 3, 4, 3), "the recipe's content margins are kept")
	var fill := recipes.theme.get_stylebox(&"fill", &"HpBar") as StyleBoxTexture
	assert_eq(fill.texture_margin_top, 1.0, "bar fills 1/1/1/1")
	var focus := recipes.theme.get_stylebox(&"focus", &"ItemSlot") as StyleBoxTexture
	assert_eq(focus.texture_margin_left, 3.0, "the slots' 2-px rings with 2-px corners: 9-slice 3/3/3/3")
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
	assert_eq(UiFormat.action_text(&"travel_flag"), ">", "Shift+Period reads \">\" (BE: the travel flag)")
	var shift_comma := InputEventKey.new()
	shift_comma.physical_keycode = KEY_COMMA
	shift_comma.shift_pressed = true
	assert_eq(UiFormat.event_text(shift_comma), "<")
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
	cap.action = &"travel_flag"
	assert_eq(cap.text, ">", "key caps read the same names")
	cap.free()
	assert_eq(UiFormat.key_label(KEY_SLASH), "/")
	assert_eq(UiFormat.key_label(KEY_F1), "F1")
	assert_eq(UiFormat.key_label(KEY_NONE), "")


func test_the_error_field_keeps_its_danger_border_while_focused() -> void:
	# The focus boxes are Kelp & Coral rings (transparent inside, drawn over the state box).
	var focus := _theme.get_stylebox(&"focus", &"PixelLineEditError") as StyleBoxTexture
	var ring := focus.texture.get_image()
	assert_eq(ring.get_pixel(0, 4).to_html(), UiPalette.DANGER.to_html(),
			"the focus ring would hide the error border (review R5)")
	assert_eq(ring.get_pixel(1, 4).a, 0.0, "1 px wide")
	assert_eq(focus.get_margin(SIDE_LEFT), 5.0, "content margins unchanged")
	var plain := (_theme.get_stylebox(&"focus", &"PixelLineEdit") as StyleBoxTexture).texture.get_image()
	assert_eq(plain.get_pixel(0, 4).to_html(), UiPalette.ACCENT.to_html())
	var primary := (_theme.get_stylebox(&"focus", &"PrimaryButton") as StyleBoxTexture).texture.get_image()
	assert_eq(primary.get_pixel(1, 5).to_html(), UiPalette.TITLE.to_html(),
			"a filled coral button shows focus as a light ring just inside its edge (a coral ring would vanish)")
	assert_eq(primary.get_pixel(0, 5).a, 0.0, "its own coral edge stays")
	assert_eq(primary.get_pixel(2, 5).a, 0.0, "1 px wide")


# --- Integration fixes (wave 4, 2026-10-26) --------------------------------------------------------------------------


func test_the_stairs_marker_stands_apart_from_every_other_map_colour() -> void:
	# run_map: the legend's "stairs down" (#F2C14E, the accent) and "chest, hoard chest" (#FFE27A) were two close
	# yellows on the map's 16-px and the minimap's 3-px squares; the accent is also the travel cursor's colour.
	var others := {
		&"mm_player": UiPalette.MM_PLAYER, &"mm_enemy": UiPalette.MM_ENEMY, &"mm_exit": UiPalette.MM_EXIT,
		&"mm_chest": UiPalette.MM_CHEST, &"mm_item": UiPalette.MM_ITEM,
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
