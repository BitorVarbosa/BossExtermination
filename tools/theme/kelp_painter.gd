extends RefCounted
## The Kelp & Coral skin (GDD §17.6; the user's theme R; reference implementation mockups/themes/theme-dark.css with
## theme-dark3.css's .theme-abyssgr): draws every stylebox texture of the skin at 1× into
## [code]<styles_dir>/<Variation>/<item>.png[/code] and its icons into [code]<icons_dir>/<Variation>/<item>.png[/code],
## the texture route of DD's ui/README.md. tools/build_theme.gd runs it with [code]-- --paint=kelp[/code]; the theme
## build then turns each file into a StyleBoxTexture with the 9-slice margins, stretch modes and expand margins of
## tools/theme/theme_recipes.gd.
##
## The parts (GDD §17.6): panels are a 64 × 64 speckled deep-water texture ([method panel_tile]: ±2 brightness noise,
## 70 faint specks and 8 bright ones over [constant UiPalette.PANEL]) inside a 1-px [code]line[/code] hairline with
## 4-px rounded corners (2 px on chips, slots, tabs and bars), a 1-px pixel bevel ([code]bevel_hi[/code] top-left,
## [code]bevel_lo[/code] bottom-right) and a 16-px inner glow (CSS's blur, a Gaussian of σ 8 px reaching 12 px into the
## frame: it reaches zero at the 9-slice margin, so the tiled middle stays seamless). Insets are flat [code]inset[/code]
## with a [code]line_2[/code] edge and an inset bevel; buttons are the panel texture with the bevel (the primary
## button filled coral); bars a [code]track[/code] trough with a [code]line_2[/code] edge and fills with a 1-px light
## top line and dark bottom line; chips a 1-px border in their colour. Corners are stepped on whole canvas pixels: the
## UI is drawn at 1× and scaled by an integer factor, so a "4-px radius" is the pixel arc of a 4-px circle. There are
## no ornaments. The screen background ([method stage_tile]) is the same texture, darker, under a soft dark vignette.
##
## Reproducible: the speckles come from an integer hash of the pixel and a salt, never from an RNG, and every colour is
## rounded to whole 8-bit steps, so two runs write the same bytes. The colours are UiPalette's, so a colours-only reskin
## reaches every texture. A file listed in [constant KEEP] is never overwritten (a hand-finished texture). No
## class_name: a tool loaded by path.

const Recipes := preload("res://tools/theme/theme_recipes.gd")

## Hand-finished files the painter never overwrites, as paths relative to the styles or icons folder
## ([code]"WindowPanel/panel.png"[/code]) or as full paths. Empty until an artist finishes one.
const KEEP: Array[String] = []

## The speckled texture's side (GDD §17.6: 64 × 64, tiled at UI scale).
const TILE_SIDE := 64
## The rounded corners' radius: panels, cards, buttons (GDD §17.6: 4 px), and chips, slots, tabs, bars (2 px).
const RADIUS := 4
const RADIUS_SMALL := 2
## The inner glow's Gaussian (CSS inset 0 0 16px: σ = 8 px) and the outer glow of a selected card (0 0 12px: σ = 6).
const GLOW_SIGMA := 8.0
const OUTER_SIGMA := 6.0
## How far a selected card's outer ring and glow reach beyond its frame (theme_recipes' expand margins).
const OUTER := 13
## The speckles of the two textures: [faint count, faint brightness range, bright count, bright range] (the reference
## textures mockups/themes/tex/abyssg_panel.png and abyssg_stage.png, measured: ±2 noise, specks of +3 to +9 and +10
## to +20 on the panel, dimmer and fewer on the stage).
const PANEL_SPECKS := [70, Vector2i(3, 9), 8, Vector2i(10, 20)]
const STAGE_SPECKS := [60, Vector2i(3, 7), 6, Vector2i(8, 16)]
## The panel and stage textures as files beside the styles (the gallery shows them; code may tile them).
const PANEL_TILE_PATH := "res://ui/skin/textures/panel_tile.png"
const STAGE_TILE_PATH := "res://ui/skin/textures/stage_tile.png"
## The vignette's texture size: a quarter of the canvas, stretched over the screen (a soft gradient, so its blocks
## never show).
const VIGNETTE_SIZE := Vector2i(240, 135)
## The tracker rows' fade: its texels (stretched across the row).
const TRACKER_FADE := 64
## A disabled check box's opacity (UiGlyphs' disabled glyphs).
const DISABLED_ALPHA := 0.45

const _CLEAR := Color(0, 0, 0, 0)


## Draws every part into [code]<styles_dir>/<Variation>/<item>.png[/code] and returns the paths written. A path in
## [param keep] (full, or relative to [param styles_dir]) is skipped; with [param only], only those variations are
## drawn. A file that cannot be written is reported with push_warning and left out of the result
## ([method planned] lists what a run should write).
static func paint(styles_dir: String, keep: PackedStringArray,
		only: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	return _write(images(), styles_dir, keep, only)


## The paths [method paint] writes for the same arguments, without writing anything.
static func planned(styles_dir: String, keep: PackedStringArray,
		only: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var out := PackedStringArray()
	for relative: String in _selected(images(), styles_dir, keep, only):
		out.append(styles_dir.path_join(relative))
	return out


## Draws every icon of [method icons] into [code]<icons_dir>/<Variation>/<item>.png[/code] and returns the paths
## written, with [method paint]'s keep and only rules.
static func paint_icons(icons_dir: String, keep: PackedStringArray,
		only: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	return _write(icons(), icons_dir, keep, only)


## The paths [method paint_icons] writes for the same arguments.
static func planned_icons(icons_dir: String, keep: PackedStringArray,
		only: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var out := PackedStringArray()
	for relative: String in _selected(icons(), icons_dir, keep, only):
		out.append(icons_dir.path_join(relative))
	return out


## Writes the two 64-px textures ([constant PANEL_TILE_PATH], [constant STAGE_TILE_PATH]) and returns the paths
## written.
static func paint_tiles() -> PackedStringArray:
	var written := PackedStringArray()
	for spec: Array in [[PANEL_TILE_PATH, panel_tile()], [STAGE_TILE_PATH, stage_tile()]]:
		var path: String = spec[0]
		if KEEP.has(path):
			continue
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var error := (spec[1] as Image).save_png(path)
		if error != OK:
			push_warning("kelp_painter: %s could not be written (%s)." % [path, error_string(error)])
			continue
		written.append(path)
	return written


## Every part of the skin: [code]"Variation/item"[/code] -> its Image (RGBA8, at 1×).
static func images() -> Dictionary:
	var parts := {}
	_frames(parts)
	_cards(parts)
	_buttons(parts)
	_small_buttons(parts)
	_filled_buttons(parts)
	_insets(parts)
	_slots(parts)
	_tabs(parts)
	_bars(parts)
	_scrollbars(parts)
	_chips(parts)
	_screens(parts)
	return parts


## The skin's icons, [code]"Variation/item"[/code] -> its Image: the check boxes and radio buttons of CheckBox and
## PixelCheckBox (theme-dark.css .toggle: a hairline box on the inset, a coral square inside when checked), drawn in
## their own colours (the recipes leave them untinted).
static func icons() -> Dictionary:
	var parts := {}
	var art := {
		&"unchecked": check_box(false, false), &"checked": check_box(true, false),
		&"unchecked_disabled": check_box(false, true), &"checked_disabled": check_box(true, true),
		&"radio_unchecked": radio(false, false), &"radio_checked": radio(true, false),
		&"radio_unchecked_disabled": radio(false, true), &"radio_checked_disabled": radio(true, true),
	}
	for type: StringName in [&"CheckBox", &"PixelCheckBox"]:
		for item: StringName in art:
			parts["%s/%s" % [type, item]] = art[item]
	return parts


# --- The textures (GDD §17.6) --------------------------------------------------------------------------------------


## The 64 × 64 speckled deep-water texture of every panel ([constant UiPalette.PANEL] with ±2 brightness noise, 70
## faint specks and 8 bright ones).
static func panel_tile() -> Image:
	return speckle(UiPalette.PANEL, PANEL_SPECKS, 1)


## The screen background's texture: the same construction, darker ([constant UiPalette.STAGE], fewer and dimmer specks).
static func stage_tile() -> Image:
	return speckle(UiPalette.STAGE, STAGE_SPECKS, 2)


## A 64 × 64 speckled texture over [param base] (opaque or not): every pixel's brightness moved by −2 to +2, then
## [param specks]' faint and bright specks added (a speck may land on another), all from hashes salted by
## [param salt]. The same salt gives the same pattern over any base (a hovered button's lighter tile, a pressed one's
## darker tile).
static func speckle(base: Color, specks: Array, salt: int) -> Image:
	var shift := PackedInt32Array()
	shift.resize(TILE_SIDE * TILE_SIDE)
	for y in TILE_SIDE:
		for x in TILE_SIDE:
			shift[y * TILE_SIDE + x] = _hash(x, y, salt) % 5 - 2
	for group: int in 2:
		var count: int = specks[group * 2]
		var reach: Vector2i = specks[group * 2 + 1]
		for i in count:
			var key := 1000 + group * 500 + i
			var spot := Vector2i(_hash(key, 1, salt) % TILE_SIDE, _hash(key, 2, salt) % TILE_SIDE)
			shift[spot.y * TILE_SIDE + spot.x] += reach.x + _hash(key, 3, salt) % (reach.y - reach.x + 1)
	var image := Image.create_empty(TILE_SIDE, TILE_SIDE, false, Image.FORMAT_RGBA8)
	for y in TILE_SIDE:
		for x in TILE_SIDE:
			var step := shift[y * TILE_SIDE + x]
			image.set_pixel(x, y, Color8(clampi(base.r8 + step, 0, 255), clampi(base.g8 + step, 0, 255),
					clampi(base.b8 + step, 0, 255), base.a8))
	return image


# --- The parts -----------------------------------------------------------------------------------------------------


static func _frames(parts: Dictionary) -> void:
	var line := _frame(UiPalette.LINE, UiPalette.PANEL)
	for type: StringName in [&"WindowPanel", &"DialogPanel", &"PromptPanel", &"QuantityPanel", &"CardPanel"]:
		parts["%s/panel" % type] = line
	var tip := _frame(UiPalette.LINE, UiPalette.TIP_BG)
	for type: StringName in [&"TipPanel", &"TooltipPanel"]:
		parts["%s/panel" % type] = tip
	parts["TipComparePanel/panel"] = _frame(UiPalette.LINE_2, UiPalette.TIP_BG)
	var menu := _frame(UiPalette.LINE, UiPalette.MENU_BG)
	parts["MenuPanel/panel"] = menu
	parts["PopupMenu/panel"] = menu
	parts["DialogPanelDanger/panel"] = _frame(UiPalette.DANGER, UiPalette.PANEL)
	# The target card keeps DD's danger top edge (the threat it names), on the tooltip's frame.
	parts["TargetCard/panel"] = frame(_slice_size(Recipes.FRAME_SLICE), {
		&"fill": UiPalette.TIP_BG, &"origin": _origin(Recipes.FRAME_SLICE), &"border": UiPalette.LINE,
		&"border_top": UiPalette.DANGER, &"bevel": true, &"glow": Recipes.FRAME_SLICE,
	})
	# The toast: a plain frame (no glow: a 21-px strip), the kind's stripe drawn over its left edge by the toast.
	parts["ToastPanel/panel"] = frame(_slice_size(Recipes.BUTTON_SLICE), {
		&"fill": UiPalette.TOAST_BG, &"origin": _origin(Recipes.BUTTON_SLICE), &"border": UiPalette.LINE,
		&"bevel": true,
	})


static func _cards(parts: Dictionary) -> void:
	var states := card_states(UiPalette.ACCENT)
	for type: StringName in [&"BossCard", &"RosterTile"]:
		for state: StringName in states:
			parts["%s/%s" % [type, state]] = states[state]
	for boss: StringName in Recipes.BOSSES:
		var chosen := selected_card(Recipes.BOSSES[boss])
		parts["BossCard%s/pressed" % boss] = chosen
		parts["BossCard%s/hover_pressed" % boss] = chosen
	var random := selected_card(UiPalette.ACCENT)
	parts["BossCardRandom/pressed"] = random
	parts["BossCardRandom/hover_pressed"] = random
	var dim := _frame(UiPalette.LINE_2, UiPalette.PANEL)
	parts["RosterTileLocked/normal"] = dim
	parts["RosterTileLocked/disabled"] = dim
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		parts["RosterTileEmpty/%s" % state] = dim


## A card's states (a boss card, a roster tile): the glowing frame, its edge in [code]text_dim[/code] on hover, the
## selection in [param selected]'s colour with its outer ring and glow, a dimmer frame disabled, a 1-px focus ring.
static func card_states(selected: Color) -> Dictionary:
	var chosen := selected_card(selected)
	return {
		&"normal": _frame(UiPalette.LINE, UiPalette.PANEL),
		&"hover": _frame(UiPalette.TEXT_DIM, UiPalette.PANEL),
		&"pressed": chosen,
		&"hover_pressed": chosen,
		&"disabled": _frame(UiPalette.LINE_2, UiPalette.PANEL),
		&"focus": ring_image(Recipes.FILLED_SLICE, RADIUS, 1, UiPalette.ACCENT, 0),
	}


## A selected card (theme-dark.css .card.selected): the glowing frame with its hairline in [param ink], a 1-px outer
## ring in [param ink] and a 12-px outer glow of [param ink] at 30 %, drawn [constant OUTER] px beyond the card
## (theme_recipes' expand margins).
static func selected_card(ink: Color) -> Image:
	return frame(_slice_size(Recipes.SELECTED_SLICE), {
		&"fill": UiPalette.PANEL, &"origin": _origin(Recipes.SELECTED_SLICE), &"border": ink, &"bevel": true,
		&"glow": Recipes.FRAME_SLICE, &"outer": ink, &"inset": OUTER,
	})


static func _buttons(parts: Dictionary) -> void:
	var states := button_states(Recipes.BUTTON_SLICE, RADIUS, UiPalette.PANEL)
	for type: StringName in [&"Button", &"ActionButton", &"MainMenuButton", &"CommandButton"]:
		for state: StringName in states:
			parts["%s/%s" % [type, state]] = states[state]
	for type: StringName in [&"OptionButton", &"PixelOptionButton"]:
		for state: StringName in states:
			parts["%s/%s" % [type, state]] = states[state]
			if state != &"focus" and state != &"hover_pressed":
				parts["%s/%s_mirrored" % [type, state]] = states[state]


## A textured button's six states (theme-dark.css .btn: the panel texture, the hairline and the bevel): the hairline
## lit and the texture a step lighter on hover; pressed, the texture of the inset with the bevel turned round; disabled,
## the dimmer rule and no bevel; focus, a 1-px coral ring over the hairline. [param slice] and [param radius] size it;
## [param base] is its fill.
static func button_states(slice: Vector4i, radius: int, base: Color) -> Dictionary:
	var size := _slice_size(slice)
	var origin := _origin(slice)
	var pressed := frame(size, {&"fill": _lifted(UiPalette.INSET, base), &"origin": origin, &"radius": radius,
			&"border": UiPalette.BORDER_HI, &"bevel": true, &"bevel_flip": true})
	return {
		&"normal": frame(size, {&"fill": base, &"origin": origin, &"radius": radius, &"border": UiPalette.LINE,
				&"bevel": true}),
		&"hover": frame(size, {&"fill": _lifted(UiPalette.PANEL_HOVER, base), &"origin": origin, &"radius": radius,
				&"border": UiPalette.BORDER_HI, &"bevel": true}),
		&"pressed": pressed,
		&"hover_pressed": pressed,
		&"disabled": frame(size, {&"fill": base, &"origin": origin, &"radius": radius, &"border": UiPalette.LINE_2}),
		&"focus": ring_image(Recipes.FILLED_SLICE if radius == RADIUS else Recipes.INSET_SLICE, radius, 1,
				UiPalette.ACCENT, 0),
	}


static func _small_buttons(parts: Dictionary) -> void:
	var states := button_states(Recipes.INSET_SLICE, RADIUS_SMALL, UiPalette.PANEL)
	for type: StringName in [&"StepperButton", &"IconButtonSmall"]:
		for state: StringName in states:
			parts["%s/%s" % [type, state]] = states[state]
	# The feature chip (theme-dark.css .feature): the panel texture at 92 % over the map, a hairline, 2-px corners.
	var chip := button_states(Recipes.INSET_SLICE, RADIUS_SMALL, UiPalette.CHIP_BG)
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		parts["FeatureChip/%s" % state] = chip[state]
	# The close button: a bare cross (theme-dark.css .win-x) that takes a danger ring when hovered or held.
	parts["WindowCloseButton/hover"] = ring_image(Recipes.INSET_SLICE, RADIUS_SMALL, 1, UiPalette.DANGER, 0)
	var held := inset_image(Color(UiPalette.DANGER, UiPalette.CHIP_TINT), UiPalette.DANGER, false)
	parts["WindowCloseButton/pressed"] = held
	parts["WindowCloseButton/hover_pressed"] = held
	# The Wait slot: an inset well like the hotbar's.
	var well := inset_image(UiPalette.INSET, UiPalette.LINE_2, true)
	parts["HotbarWaitButton/normal"] = well
	parts["HotbarWaitButton/disabled"] = well
	parts["HotbarWaitButton/hover"] = inset_image(UiPalette.INSET, UiPalette.BORDER_HI, true)
	var wait_held := inset_image(UiPalette.INSET, UiPalette.ACCENT, true)
	parts["HotbarWaitButton/pressed"] = wait_held
	parts["HotbarWaitButton/hover_pressed"] = wait_held
	parts["HotbarWaitButton/focus"] = ring_image(Recipes.INSET_SLICE, RADIUS_SMALL, 2, UiPalette.ACCENT, 0)


static func _filled_buttons(parts: Dictionary) -> void:
	var size := _slice_size(Recipes.FILLED_SLICE, 2)
	var primary_bevel := [UiPalette.PRIMARY_BEVEL_HI, UiPalette.PRIMARY_BEVEL_LO]
	var specs := {
		&"PrimaryButton": [UiPalette.PRIMARY_BG, UiPalette.PRIMARY_HOVER, UiPalette.PRIMARY_PRESSED, UiPalette.ACCENT,
				primary_bevel],
		&"DangerButton": [UiPalette.DANGER_BG, UiPalette.DANGER_HOVER, UiPalette.DANGER_PRESSED, UiPalette.DANGER,
				[UiPalette.BEVEL_HI, UiPalette.BEVEL_LO]],
		&"HoldButton": [UiPalette.DANGER_BG, UiPalette.DANGER_HOVER, UiPalette.DANGER_PRESSED, UiPalette.DANGER,
				[UiPalette.BEVEL_HI, UiPalette.BEVEL_LO]],
	}
	var disabled := frame(size, {&"fill": UiPalette.PANEL, &"border": UiPalette.LINE_2})
	# A coral focus ring would vanish on the coral fill: the filled buttons' focus is a title-coloured ring just
	# inside their edge.
	var focus := ring_image(Recipes.FILLED_SLICE, RADIUS, 1, UiPalette.TITLE, 1)
	for type: StringName in specs:
		var spec: Array = specs[type]
		var bevel: Array = spec[4]
		var held := frame(size, {&"fill": spec[2], &"border": spec[3], &"bevel_colors": bevel, &"bevel_flip": true})
		parts["%s/normal" % type] = frame(size, {&"fill": spec[0], &"border": spec[3], &"bevel_colors": bevel})
		parts["%s/hover" % type] = frame(size, {&"fill": spec[1], &"border": spec[3], &"bevel_colors": bevel})
		parts["%s/pressed" % type] = held
		parts["%s/hover_pressed" % type] = held
		parts["%s/disabled" % type] = disabled
		parts["%s/focus" % type] = focus


static func _insets(parts: Dictionary) -> void:
	parts["InsetPanel/panel"] = inset_image(UiPalette.INSET, UiPalette.LINE_2, true)
	parts["MinimapFrame/panel"] = inset_image(UiPalette.STAGE, UiPalette.LINE, true)
	parts["CastPanel/panel"] = inset_image(UiPalette.INSET, UiPalette.ACCENT, true)
	parts["HintChip/panel"] = inset_image(UiPalette.HINT_BG, UiPalette.LINE_2, false)
	for type: StringName in [&"LineEdit", &"PixelLineEdit", &"QuantityField", &"PixelLineEditError"]:
		var error := type == &"PixelLineEditError"
		parts["%s/normal" % type] = inset_image(UiPalette.INSET, UiPalette.DANGER if error else UiPalette.LINE_2, true)
		parts["%s/read_only" % type] = inset_image(UiPalette.PANEL, UiPalette.LINE_2, false)
		parts["%s/focus" % type] = ring_image(Recipes.INSET_SLICE, RADIUS_SMALL, 1,
				UiPalette.DANGER if error else UiPalette.ACCENT, 0)


static func _slots(parts: Dictionary) -> void:
	var well := inset_image(UiPalette.INSET, UiPalette.LINE_2, true)
	var thin := func(ink: Color) -> Image: return ring_image(Recipes.CHIP_SLICE, RADIUS_SMALL, 1, ink, 0)
	var thick := func(ink: Color) -> Image: return ring_image(Recipes.INSET_SLICE, RADIUS_SMALL, 2, ink, 0)
	var valid := _drop(UiPalette.DROP_VALID_BG, UiPalette.SUCCESS)
	var invalid := _drop(UiPalette.DROP_INVALID_BG, UiPalette.DANGER)
	for type: StringName in [&"ItemSlot", &"EquipSlot"]:
		parts["%s/empty" % type] = well
		parts["%s/normal" % type] = thin.call(Color.WHITE)
		parts["%s/hover" % type] = thick.call(UiPalette.ACCENT)
		parts["%s/pressed" % type] = thick.call(UiPalette.ACCENT)
		parts["%s/disabled" % type] = thin.call(UiPalette.LINE_2)
		parts["%s/focus" % type] = thick.call(UiPalette.ACCENT)
		parts["%s/drop_valid" % type] = valid
		parts["%s/drop_invalid" % type] = invalid
	parts["EquipSlot/blocked"] = inset_image(UiPalette.PANEL, UiPalette.LINE, false)
	parts["HotbarSlot/empty"] = well
	parts["HotbarSlot/normal"] = thin.call(UiPalette.LINE_2)
	parts["HotbarSlot/hover"] = thin.call(UiPalette.BORDER_HI)
	parts["HotbarSlot/pressed"] = thin.call(UiPalette.BORDER_HI)
	parts["HotbarSlot/disabled"] = thin.call(UiPalette.LINE_2)
	parts["HotbarSlot/active"] = thick.call(UiPalette.ACCENT)
	parts["HotbarSlot/queued"] = thin.call(UiPalette.ACCENT)
	parts["HotbarSlot/focus"] = thick.call(UiPalette.ACCENT)
	parts["HotbarSlot/drop_valid"] = valid
	parts["HotbarSlot/drop_invalid"] = invalid
	parts["HotbarSlotEmpty/normal"] = thin.call(UiPalette.LINE_2)
	parts["HotbarSlotActive/normal"] = thick.call(UiPalette.ACCENT)
	parts["HotbarSlotValid/normal"] = valid
	parts["HotbarSlotInvalid/normal"] = invalid


# A drop target's frame: [param fill] inside a 2-px [param ink] ring with 2-px corners.
static func _drop(fill: Color, ink: Color) -> Image:
	var size := _slice_size(Recipes.INSET_SLICE, 2)
	var image := ring_image(Recipes.INSET_SLICE, RADIUS_SMALL, 2, ink, 0)
	for y in size.y:
		for x in size.x:
			if _inside(x, y, size, RADIUS_SMALL, 2):
				image.set_pixel(x, y, _quantize(fill))
	return image


static func _tabs(parts: Dictionary) -> void:
	var slice := Recipes.TAB_SLICE
	var size := _slice_size(slice)
	var flat_size := _slice_size(slice, 1)
	# theme-dark.css .tab.on: the panel texture, the hairline on three sides and the lit bevel; .tab: the inset with
	# the inner rule. Tabs are open at the bottom, where they meet the window's rule.
	var selected := frame(size, {&"fill": UiPalette.PANEL, &"origin": _origin(slice), &"radius": RADIUS_SMALL,
			&"border": UiPalette.LINE, &"bevel_colors": [UiPalette.BEVEL_HI, _CLEAR], &"open_bottom": true})
	var unselected := frame(flat_size, {&"fill": UiPalette.INSET, &"radius": RADIUS_SMALL, &"border": UiPalette.LINE_2,
			&"open_bottom": true})
	var hovered := frame(flat_size, {&"fill": UiPalette.PANEL_HOVER, &"radius": RADIUS_SMALL,
			&"border": UiPalette.LINE, &"open_bottom": true})
	var focus := frame(flat_size, {&"fill": _CLEAR, &"radius": RADIUS_SMALL, &"border": UiPalette.ACCENT,
			&"open_bottom": true})
	for type: StringName in [&"WindowTabs", &"WindowTabsFocused", &"SettingsTabs", &"TabBar"]:
		parts["%s/tab_selected" % type] = selected
		parts["%s/tab_unselected" % type] = unselected
		parts["%s/tab_hovered" % type] = hovered
		parts["%s/tab_disabled" % type] = unselected
		parts["%s/tab_focus" % type] = focus


static func _bars(parts: Dictionary) -> void:
	var trough := bar_back(UiPalette.TRACK, UiPalette.LINE_2)
	var fills := {
		&"HpBar": UiPalette.HP, &"HpBarLow": UiPalette.HP, &"MpBar": UiPalette.MANA, &"XpBar": UiPalette.XP,
		&"EnergyBar": UiPalette.ENERGY, &"MiniHpBar": UiPalette.HP,
		&"CorruptionBar": Recipes.corruption_fill(UiPalette.BOSS_MORVATH),
	}
	for boss: StringName in Recipes.BOSSES:
		fills[StringName("CorruptionBar%s" % boss)] = Recipes.corruption_fill(Recipes.BOSSES[boss])
	for type: StringName in fills:
		parts["%s/background" % type] = trough
		parts["%s/fill" % type] = bar_fill(fills[type])
	parts["HpBarLow/background"] = bar_back(UiPalette.TRACK, UiPalette.DANGER)
	parts["MiniHpBar/background"] = bar_back(UiPalette.BAR_BACK, UiPalette.BORDER_LO)


## A bar's trough: [param fill] inside a 1-px [param edge] with 2-px corners (theme-dark.css .bar).
static func bar_back(fill: Color, edge: Color) -> Image:
	return frame(_slice_size(Recipes.CHIP_SLICE, 2), {&"fill": fill, &"radius": RADIUS_SMALL, &"border": edge})


## A bar's fill: [param tint] with a 1-px light top line and a dark bottom line (theme-dark.css .bar > b).
static func bar_fill(tint: Color) -> Image:
	var image := _canvas(3, 3, tint)
	for x in 3:
		image.set_pixel(x, 0, _over(tint, UiPalette.BAR_LIGHT))
		image.set_pixel(x, 2, _over(tint, UiPalette.BAR_SHADE))
	return image


static func _scrollbars(parts: Dictionary) -> void:
	var inks := {&"grabber": UiPalette.LINE, &"grabber_highlight": UiPalette.BORDER_HI,
			&"grabber_pressed": UiPalette.ACCENT}
	for item: StringName in inks:
		var vertical := frame(Vector2i(6, 12), {&"fill": inks[item], &"radius": RADIUS_SMALL})
		var horizontal := frame(Vector2i(12, 6), {&"fill": inks[item], &"radius": RADIUS_SMALL})
		for type: StringName in [&"VScrollBar", &"ListScrollBar"]:
			parts["%s/%s" % [type, item]] = vertical
		for type: StringName in [&"HScrollBar", &"ListScrollBarH"]:
			parts["%s/%s" % [type, item]] = horizontal


static func _chips(parts: Dictionary) -> void:
	parts["KeyCap/normal"] = chip_image(UiPalette.LINE, _CLEAR)
	parts["KeyCapAccent/normal"] = chip_image(UiPalette.ACCENT, _CLEAR)
	parts["KeyCapDim/normal"] = chip_image(UiPalette.LINE_2, _CLEAR)
	parts["KeyCapOnAccent/normal"] = chip_image(UiPalette.ON_ACCENT, _CLEAR)
	for type: StringName in Recipes.BADGES:
		var tone: Color = Recipes.BADGES[type]
		parts["%s/normal" % type] = chip_image(tone, Color(tone, UiPalette.CHIP_TINT))
	parts["ConditionChip/normal"] = chip_image(Color.WHITE, _CLEAR)
	parts["ThreatChip/normal"] = chip_image(UiPalette.DANGER, Color(UiPalette.DANGER, UiPalette.CHIP_TINT))
	parts["ThreatChipMuted/normal"] = chip_image(UiPalette.LINE, _CLEAR)
	for type: StringName in Recipes.LEVEL_BADGES:
		parts["%s/normal" % type] = chip_image(Recipes.LEVEL_BADGES[type], _CLEAR)
	parts["QualityPip/normal"] = chip_image(UiPalette.LINE, UiPalette.INSET)
	parts["LethalChip/normal"] = chip_image(UiPalette.DANGER, UiPalette.DANGER)
	parts["LethalChipCrit/normal"] = chip_image(UiPalette.WARNING, UiPalette.WARNING)
	for type: StringName in Recipes.CHIPS:
		var spec: Array = Recipes.CHIPS[type]
		var ink: Color = spec[0]
		parts["%s/normal" % type] = chip_image(ink, Color(ink, UiPalette.CHIP_TINT) if bool(spec[1]) else _CLEAR)


## A chip (theme-dark.css .chip): a 1-px [param ink] border with 2-px corners over [param fill].
static func chip_image(ink: Color, fill: Color) -> Image:
	return frame(_slice_size(Recipes.CHIP_SLICE, 2), {&"fill": fill, &"radius": RADIUS_SMALL, &"border": ink})


static func _screens(parts: Dictionary) -> void:
	parts["SidebarPanel/panel"] = sidebar()
	parts["StageBackdrop/panel"] = stage_tile()
	parts["StageVignette/panel"] = vignette()
	parts["TrackerRow/panel"] = tracker_row(UiPalette.LINE)
	parts["TrackerRowHunt/panel"] = tracker_row(Color.WHITE)


## The sidebar (theme-dark.css .sidebar): the panel texture darkened by [constant UiPalette.SIDEBAR_SHADE], and a
## 3-px left edge: the hairline, a dark line, the lit bevel (9-slice 3/0/0/0, tiled).
static func sidebar() -> Image:
	var tile := panel_tile()
	var image := _canvas(3 + TILE_SIDE, TILE_SIDE, _CLEAR)
	for y in TILE_SIDE:
		for x in 3 + TILE_SIDE:
			var under := _over(tile.get_pixel(posmod(x - 3, TILE_SIDE), y), UiPalette.SIDEBAR_SHADE)
			match x:
				0:
					under = UiPalette.LINE
				1:
					under = _over(under, UiPalette.SIDEBAR_EDGE)
				2:
					under = _over(under, UiPalette.BEVEL_HI)
			image.set_pixel(x, y, _quantize(under))
	return image


## The screens' vignette (theme-dark.css #stage: an ellipse centred at 50 % across and 40 % down, clear inside 30 % of
## the way to the farthest corner, [constant UiPalette.VIGNETTE] at the corner), [constant VIGNETTE_SIZE], stretched.
static func vignette() -> Image:
	var size := VIGNETTE_SIZE
	var image := _canvas(size.x, size.y, _CLEAR)
	var centre := Vector2(size.x * 0.5, size.y * 0.4)
	var reach := Vector2(size.x * 0.5, size.y * 0.6)
	for y in size.y:
		for x in size.x:
			var d := (Vector2(x + 0.5, y + 0.5) - centre) / reach
			var t := clampf((d.length() / sqrt(2.0) - 0.3) / 0.7, 0.0, 1.0)
			image.set_pixel(x, y, _quantize(Color(UiPalette.VIGNETTE, UiPalette.VIGNETTE.a * t)))
	return image


## An objective tracker row (theme-dark.css .tr-row): a 2-px [param rule] at the left, then the tracker fill fading to
## clear across [constant TRACKER_FADE] texels (stretched across the row).
static func tracker_row(rule: Color) -> Image:
	var image := _canvas(2 + TRACKER_FADE, 1, _CLEAR)
	image.set_pixel(0, 0, rule)
	image.set_pixel(1, 0, rule)
	var fill := UiPalette.TRACKER_BG
	for x in TRACKER_FADE:
		var share := 1.0 - (x + 0.5) / float(TRACKER_FADE)
		image.set_pixel(2 + x, 0, _quantize(Color(fill, fill.a * share)))
	return image


## An 11 × 11 check box: the hairline with 2-px corners on the inset, and when [param checked] a coral square inside a
## 2-px gap; [param disabled] draws it at [constant DISABLED_ALPHA].
static func check_box(checked: bool, disabled: bool) -> Image:
	var size := Vector2i(11, 11)
	var image := frame(size, {&"fill": UiPalette.INSET, &"radius": RADIUS_SMALL, &"border": UiPalette.LINE})
	if checked:
		for y in range(3, 8):
			for x in range(3, 8):
				image.set_pixel(x, y, UiPalette.ACCENT)
	return _faded(image, DISABLED_ALPHA) if disabled else image


## An 11 × 11 radio button: a hairline circle on the inset, a coral dot when [param checked].
static func radio(checked: bool, disabled: bool) -> Image:
	var image := _canvas(11, 11, _CLEAR)
	var centre := Vector2(5.5, 5.5)
	for y in 11:
		for x in 11:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(centre)
			if d <= 5.4:
				image.set_pixel(x, y, UiPalette.LINE if d > 4.4 else UiPalette.INSET)
			if checked and d <= 2.6:
				image.set_pixel(x, y, UiPalette.ACCENT)
	return _faded(image, DISABLED_ALPHA) if disabled else image


# --- The frame painter ---------------------------------------------------------------------------------------------


## A glowing frame for a 9-slice of [constant Recipes.FRAME_SLICE] with the hairline [param border] over [param fill]
## (the panel texture at the fill's colour and opacity).
static func _frame(border: Color, fill: Color) -> Image:
	return frame(_slice_size(Recipes.FRAME_SLICE), {&"fill": fill, &"origin": _origin(Recipes.FRAME_SLICE),
			&"border": border, &"bevel": true, &"glow": Recipes.FRAME_SLICE})


## Paints a rounded frame of [param size], from the bottom up (theme-dark.css's layers):
## - [code]fill[/code]: a Color; with [code]origin[/code] (Vector2i) the speckled texture at that colour, its (0, 0)
##   texel at [code]origin[/code] (the 9-slice's top-left margin, so the tiled middle repeats the texture exactly);
## - [code]glow[/code]: the inner glow, given as the 9-slice margins (Vector4i) it is drawn within;
## - [code]bevel[/code] (the palette's bevel) or [code]bevel_colors[/code] ([lit, shadowed]): the 1-px pixel bevel just
##   inside the hairline, lit at the top and left; [code]bevel_flip[/code] turns it round (pressed);
## - [code]border[/code] (and [code]border_top[/code]): the 1-px hairline;
## - [code]outer[/code] with [code]inset[/code]: a selected card's 1-px outer ring and outer glow in that colour, the
##   frame drawn [code]inset[/code] px inside the image.
## [code]radius[/code] (4 by default) rounds the corners; [code]open_bottom[/code] leaves the bottom edge and corners
## off (tabs). Every pixel is rounded to whole 8-bit steps.
static func frame(size: Vector2i, spec: Dictionary) -> Image:
	var radius: int = spec.get(&"radius", RADIUS)
	var inset: int = spec.get(&"inset", 0)
	var shape := size - Vector2i(inset, inset) * 2
	var box := Vector2i(shape.x, shape.y + (radius + 2 if spec.get(&"open_bottom", false) else 0))
	var fill: Color = spec.get(&"fill", _CLEAR)
	var tile: Image = null
	if spec.has(&"origin"):
		tile = speckle(fill, PANEL_SPECKS, 1)
	var origin: Vector2i = spec.get(&"origin", Vector2i.ZERO)
	var border: Color = spec.get(&"border", _CLEAR)
	var border_top: Color = spec.get(&"border_top", border)
	var bevel: Array = spec.get(&"bevel_colors", [UiPalette.BEVEL_HI, UiPalette.BEVEL_LO] if spec.get(&"bevel", false)
			else [])
	if spec.get(&"bevel_flip", false) and not bevel.is_empty():
		bevel = [bevel[1], bevel[0]]
	var glow: Vector4i = spec.get(&"glow", Vector4i.ZERO)
	var outer: Color = spec.get(&"outer", _CLEAR)
	var image := _canvas(size.x, size.y, _CLEAR)
	for y in size.y:
		for x in size.x:
			var p := Vector2i(x - inset, y - inset)
			if not _inside(p.x, p.y, box, radius, 0):
				if outer.a > 0.0:
					image.set_pixel(x, y, _quantize(_outer_at(p, box, radius, outer, inset)))
				continue
			var ink: Color
			if tile != null:
				ink = tile.get_pixel(posmod(x - origin.x, TILE_SIDE), posmod(y - origin.y, TILE_SIDE))
			else:
				ink = fill
			var edge := border.a > 0.0
			var inner := 1 if edge else 0
			if edge and not _inside(p.x, p.y, box, radius, 1):
				ink = border_top if p.y == 0 else border
			else:
				if glow != Vector4i.ZERO:
					ink = _over(ink, Color(UiPalette.GLOW, UiPalette.GLOW.a * _glow_at(p.x, p.y, shape, glow, inner)))
				if not bevel.is_empty():
					var lit := not _inside(p.x - 1, p.y - 1, box, radius, inner)
					var shaded := not _inside(p.x + 1, p.y + 1, box, radius, inner)
					if lit:
						ink = _over(ink, bevel[0])
					elif shaded:
						ink = _over(ink, bevel[1])
			image.set_pixel(x, y, _quantize(ink))
	return image


## A ring of [param width] px in [param ink] with corners of [param radius], [param inset] px inside the edge of a
## 9-slice image for [param slice], transparent elsewhere (focus rings, slot frames).
static func ring_image(slice: Vector4i, radius: int, width: int, ink: Color, inset: int) -> Image:
	var size := _slice_size(slice, 2)
	var image := _canvas(size.x, size.y, _CLEAR)
	for y in size.y:
		for x in size.x:
			if _inside(x, y, size, radius, inset) and not _inside(x, y, size, radius, inset + width):
				image.set_pixel(x, y, _quantize(ink))
	return image


## An inset (theme-dark.css .frame-inset): [param fill] inside a 1-px [param edge] with 2-px corners, with the inset
## bevel (black at 55 % at the top and left, the lit bevel at the bottom and right) when [param bevelled].
static func inset_image(fill: Color, edge: Color, bevelled: bool) -> Image:
	var spec := {&"fill": fill, &"radius": RADIUS_SMALL, &"border": edge}
	if bevelled:
		spec[&"bevel_colors"] = [UiPalette.INSET_SHADE, UiPalette.BEVEL_HI]
	return frame(_slice_size(Recipes.INSET_SLICE, 2), spec)


## Whether the pixel ([param x], [param y]) lies inside the rectangle of [param size] shrunk by [param inset] px,
## whose corners are quarter circles of [param radius] − [param inset] px (the pixel's centre decides).
static func _inside(x: int, y: int, size: Vector2i, radius: int, inset: int) -> bool:
	if x < inset or y < inset or x >= size.x - inset or y >= size.y - inset:
		return false
	var r := maxi(radius - inset, 0)
	if r == 0:
		return true
	var cx := x + 0.5
	var cy := y + 0.5
	var left := float(inset + r)
	var right := float(size.x - inset - r)
	var top := float(inset + r)
	var bottom := float(size.y - inset - r)
	var corner := Vector2(clampf(cx, left, right), clampf(cy, top, bottom))
	return Vector2(cx, cy).distance_to(corner) <= float(r)


## The inner glow's strength (0..1) at ([param x], [param y]) of an image of [param size] whose 9-slice margins are
## [param margins] (CSS inset 0 0 16px: the Gaussian-blurred outside of the padding box, which begins [param inner] px
## in). Each side counts only inside its margin, and each side's share is scaled to reach zero at the margin's edge, so
## the tiled middle meets the edges without a seam.
static func _glow_at(x: int, y: int, size: Vector2i, margins: Vector4i, inner: int) -> float:
	var keep := 1.0
	var sides := [
		[x < margins.x, x + 0.5 - inner, margins.x - 0.5 - inner],
		[y < margins.y, y + 0.5 - inner, margins.y - 0.5 - inner],
		[x >= size.x - margins.z, size.x - inner - (x + 0.5), margins.z - 0.5 - inner],
		[y >= size.y - margins.w, size.y - inner - (y + 0.5), margins.w - 0.5 - inner],
	]
	for side: Array in sides:
		if not bool(side[0]):
			continue
		var edge := 1.0 - _phi(float(side[2]) / GLOW_SIGMA)
		var share := maxf((1.0 - _phi(float(side[1]) / GLOW_SIGMA)) - edge, 0.0) / (1.0 - edge)
		keep *= 1.0 - share
	return 1.0 - keep


## A selected card's outer ring and glow at the pixel [param p] outside the frame [param box] (theme-dark.css: a 1-px
## spread ring in [param ink] and a 12-px blur of [param ink] at 30 %, reaching zero [param reach] px out).
static func _outer_at(p: Vector2i, box: Vector2i, radius: int, ink: Color, reach: int) -> Color:
	if _inside(p.x + 1, p.y + 1, box + Vector2i(2, 2), radius + 1, 0):
		return ink
	var cx := p.x + 0.5
	var cy := p.y + 0.5
	var edge := 1.0 - _phi((reach - 0.5) / OUTER_SIGMA)
	# Per axis, the blurred box's coverage (1 beside the box, a half at its edge, fading out); a corner takes both.
	var strength := 1.0
	for d: float in [maxf(-cx, cx - box.x), maxf(-cy, cy - box.y)]:
		if d > 0.0:
			strength *= maxf((1.0 - _phi(d / OUTER_SIGMA)) - edge, 0.0) / (1.0 - edge)
	return Color(ink, UiPalette.SELECTED_GLOW * strength)


# --- Helpers -------------------------------------------------------------------------------------------------------


## The image size of a 9-slice part with [param slice] margins: the margins around a [constant TILE_SIDE]-texel
## middle for a textured part, or around a [param middle]-texel one for a flat part.
static func _slice_size(slice: Vector4i, middle: int = TILE_SIDE) -> Vector2i:
	return Vector2i(slice.x + middle + slice.z, slice.y + middle + slice.w)


## Where a textured part's texture starts: its 9-slice's top-left margin.
static func _origin(slice: Vector4i) -> Vector2i:
	return Vector2i(slice.x, slice.y)


## A fill colour [param to] with [param like]'s opacity (a hovered or pressed button's texture over the same alpha).
static func _lifted(to: Color, like: Color) -> Color:
	return Color(to, like.a)


## The standard normal CDF Φ([param z]) (Abramowitz and Stegun 7.1.26's erf, error below 1.5e-7).
static func _phi(z: float) -> float:
	var t := 1.0 / (1.0 + 0.3275911 * absf(z) / sqrt(2.0))
	var poly := t * (0.254829592 + t * (-0.284496736 + t * (1.421413741 + t * (-1.453152027 + t * 1.061405429))))
	var erf := 1.0 - poly * exp(-z * z / 2.0)
	return 0.5 * (1.0 + (erf if z >= 0.0 else -erf))


## [param top] laid over [param under] (straight alpha, "over").
static func _over(under: Color, top: Color) -> Color:
	var alpha := top.a + under.a * (1.0 - top.a)
	if alpha <= 0.0:
		return _CLEAR
	var mix := func(a: float, b: float) -> float: return (b * top.a + a * under.a * (1.0 - top.a)) / alpha
	return Color(mix.call(under.r, top.r), mix.call(under.g, top.g), mix.call(under.b, top.b), alpha)


## [param c] rounded to whole 8-bit steps (two runs write the same bytes).
static func _quantize(c: Color) -> Color:
	return Color8(roundi(c.r * 255.0), roundi(c.g * 255.0), roundi(c.b * 255.0), roundi(c.a * 255.0))


## A copy of [param image] at [param share] of its opacity.
static func _faded(image: Image, share: float) -> Image:
	var out := image.duplicate() as Image
	for y in out.get_height():
		for x in out.get_width():
			var pixel := out.get_pixel(x, y)
			out.set_pixel(x, y, _quantize(Color(pixel, pixel.a * share)))
	return out


## A 32-bit integer hash of ([param x], [param y], [param salt]): deterministic, no RNG (the speckles).
static func _hash(x: int, y: int, salt: int) -> int:
	var h := (x * 374761393 + y * 668265263 + salt * 1274126177) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1103515245) & 0xFFFFFFFF
	h = (h ^ (h >> 16)) & 0x7FFFFFFF
	return h


static func _canvas(width: int, height: int, fill: Color) -> Image:
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	image.fill(fill)
	return image


static func _write(parts: Dictionary, directory: String, keep: PackedStringArray,
		only: PackedStringArray) -> PackedStringArray:
	var written := PackedStringArray()
	for relative: String in _selected(parts, directory, keep, only):
		var path := directory.path_join(relative)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var image: Image = parts[relative.get_basename()]
		var error := image.save_png(path)
		if error != OK:
			push_warning("kelp_painter: %s could not be written (%s)." % [path, error_string(error)])
			continue
		written.append(path)
	return written


# The relative file names ("Variation/item.png") of [param parts] a run writes, sorted.
static func _selected(parts: Dictionary, directory: String, keep: PackedStringArray,
		only: PackedStringArray) -> PackedStringArray:
	var keys := PackedStringArray(parts.keys())
	keys.sort()
	var out := PackedStringArray()
	for key: String in keys:
		if not only.is_empty() and not only.has(key.get_slice("/", 0)):
			continue
		var relative := key + ".png"
		if keep.has(relative) or keep.has(directory.path_join(relative)) or KEEP.has(relative):
			continue
		out.append(relative)
	return out
