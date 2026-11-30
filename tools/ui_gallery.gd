extends Control
## The UI gallery (DD UI_DESIGN 11.5; ARCHITECTURE §14 M4): one scene that shows every theme variation and framework
## component in every state at 1×, so a skin can be judged in a few screenshots. Seven pages: 1 type and panels, 2
## buttons and rows, 3 slots and bars, 4 tooltips, the context menu, the hint chip and the drag ghost, 5 dialogs, the
## quantity picker, a verb prompt of list rows and toasts, 6 chips, fields, tabs, glyphs and cursors, 7 (phase C1) Boss
## Extermination's parts: the title in Doto 900, the boss cards with their boss-colour selections, the roster tiles
## and their locked and empty states, the chips of every meaning colour, the hunt's tinted labels, the Energy and
## corruption bars, the objective tracker's rows, Lair Intel's pips and the screen backdrop. States that need the
## pointer (hover, pressed) are shown as swatches drawn from the theme; timed states (the ready ping, the loss ghost,
## the hold fill) are frozen with the widgets' preview calls. Every page lies on the screens' backdrop (StageBackdrop
## under StageVignette).
##
## Keys: 1-7 or Tab switch pages. Command line (after "--"):
##   --page=N              open page N
##   --capture=DIR         save every page as DIR/gallery_<n>_<W>x<H>.png (the window's physical size), then quit
##   --window=WxH          with --capture: the physical size to render (1920x1080 gives factor 2, 960x540 factor 1)
## Windowed runs only for captures (rendering is needed): godot --path . --position -10000,-10000
## res://tools/ui_gallery.tscn -- --capture=DIR --window=1920x1080
## Phase C1 retired DD's --font-spike (UI_DESIGN Appendix B's pixel-font check: the fonts are vector fonts drawn at the
## physical resolution now, GDD §17.6).

const THEME_PATH := "res://ui/theme/game_theme.tres"
# The DisplayScale autoload's script, for its static factor rule (static calls must name the type).
const _DisplayScaleScript := preload("res://scripts/game/display_scale.gd")
# The theme recipes, for the boss colours of the per-boss variations.
const _Recipes := preload("res://tools/theme/theme_recipes.gd")
const PAGE_NAMES: Array[String] = ["Type & panels", "Buttons & rows", "Slots & bars", "Tooltips & menu",
		"Modals & toasts", "Chips & glyphs", "Hunt & cards"]
## DCSS art the gallery shows in slots and tooltips.
const ICONS := {
	&"sword": "res://assets/dcss/item/weapon/long_sword_1_new.png",
	&"potion": "res://assets/dcss/item/potion/ruby_new.png",
	&"staff": "res://assets/dcss/item/staff/staff_9.png",
	&"ring": "res://assets/dcss/item/ring/ring_ruby.png",
	&"scroll": "res://assets/dcss/item/scroll/scroll-red.png",
	&"fireball": "res://assets/dcss/gui/spells/fire/fireball_new.png",
	&"guard": "res://assets/dcss/gui/spells/earth/stoneskin_new.png",
	&"heal": "res://assets/dcss/gui/spells/necromancy/regeneration_new.png",
	&"frost": "res://assets/dcss/gui/spells/ice/bolt_of_cold_new.png",
	&"goblin": "res://assets/dcss/monster/goblin_new.png",
}

## A theme stylebox in one state, with a label in that state's font colour (hover and pressed without a pointer);
## the variation's [code]icon[/code] item is drawn centred when it has one (the close button's cross).
class StateSwatch extends Control:
	var variation: StringName
	var state: StringName
	var label: String
	var color_item: StringName
	var overlay_state: StringName
	var centered: bool

	func _init(type_name: StringName, state_name: StringName, text: String, swatch_size: Vector2,
			font_color_item: StringName = &"font_color", over: StringName = &"", centre_text: bool = false) -> void:
		variation = type_name
		state = state_name
		label = text
		color_item = font_color_item
		overlay_state = over
		centered = centre_text
		custom_minimum_size = swatch_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		if has_theme_stylebox(state, variation):
			draw_style_box(get_theme_stylebox(state, variation), rect)
		if overlay_state != &"" and has_theme_stylebox(overlay_state, variation):
			draw_style_box(get_theme_stylebox(overlay_state, variation), rect)
		if has_theme_icon(&"icon", variation):
			var glyph := get_theme_icon(&"icon", variation)
			var ink_item := &"icon_hover_color" if state == &"hover" else &"icon_normal_color"
			draw_texture(glyph, ((size - glyph.get_size()) / 2.0).floor(), get_theme_color(ink_item, variation))
		if label.is_empty():
			return
		# Phase C1: a variation that keeps only some items (a boss card's selection, a locked roster tile) takes the
		# rest from its base, as a control wearing it would.
		var font := get_theme_font(&"font", _owning(variation, Theme.DATA_TYPE_FONT, &"font"))
		var font_size := get_theme_font_size(&"font_size", _owning(variation, Theme.DATA_TYPE_FONT_SIZE, &"font_size"))
		var box := get_theme_stylebox(state, variation) if has_theme_stylebox(state, variation) else null
		var left := box.get_margin(SIDE_LEFT) if box != null else 4.0
		var top := box.get_margin(SIDE_TOP) if box != null else 0.0
		var spot := Vector2(left, top + font.get_ascent(font_size))
		if centered:
			var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			spot = Vector2(floorf((size.x - text_size.x) / 2.0),
					floorf((size.y - font.get_height(font_size)) / 2.0 + font.get_ascent(font_size)))
		draw_string(font, spot, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
				get_theme_color(color_item, _owning(variation, Theme.DATA_TYPE_COLOR, color_item)))

	# The first type of [param type]'s variation chain in the project theme that has the [param item] of
	# [param data_type] ([param type] itself when none has).
	func _owning(type: StringName, data_type: Theme.DataType, item: StringName) -> StringName:
		var project := ThemeDB.get_project_theme()
		var at := type
		while project != null and at != &"":
			if project.has_theme_item(data_type, item, at):
				return at
			at = project.get_type_variation_base(at)
		return type


var _pages: Array[Control] = []
var _tabs: TabBar
var _icons: Dictionary = {}
var _inventory: Inventory = null


func _ready() -> void:
	if str(ProjectSettings.get_setting("gui/theme/custom", "")).is_empty() and ResourceLoader.exists(THEME_PATH):
		theme = load(THEME_PATH) as Theme
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for key: StringName in ICONS:
		if ResourceLoader.exists(ICONS[key]):
			_icons[key] = load(ICONS[key]) as Texture2D
	_build_backdrop()
	_build_header()
	_pages = [_page_type_and_panels(), _page_buttons(), _page_slots_and_bars(), _page_tooltips(), _page_modals(),
			_page_chips(), _page_hunt()]
	var args := _args()
	show_page(clampi(int(args.get("page", "1")) - 1, 0, _pages.size() - 1))
	if bool(get_meta(&"gallery_inner", false)):
		return
	if args.has("capture"):
		_capture.call_deferred(str(args["capture"]))


## Shows page [param index] (0-based).
func show_page(index: int) -> void:
	for i in _pages.size():
		_pages[i].visible = i == index
	if _tabs != null and _tabs.current_tab != index:
		_tabs.current_tab = index


## The number of pages.
func page_count() -> int:
	return _pages.size()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
	var key := (event as InputEventKey).keycode
	if key >= KEY_1 and key < KEY_1 + _pages.size():
		show_page(key - KEY_1)
	elif key == KEY_TAB:
		show_page((_tabs.current_tab + 1) % _pages.size())


# --- Header --------------------------------------------------------------------------------------------------------


func _build_header() -> void:
	_tabs = TabBar.new()
	_tabs.theme_type_variation = &"SettingsTabs"
	_tabs.focus_mode = Control.FOCUS_NONE
	_tabs.clip_tabs = false
	_tabs.position = Vector2(8, 4)
	for i in PAGE_NAMES.size():
		_tabs.add_tab("%d · %s" % [i + 1, PAGE_NAMES[i]])
	_tabs.tab_changed.connect(show_page)
	add_child(_tabs)
	var hint := _label("UI GALLERY · 1-7 OR TAB: PAGE · KELP & CORAL", &"MicroLabel")
	hint.position = Vector2(640, 10)
	add_child(hint)


## A new page, already in the tree (menus, chips and the ghost measure themselves against the viewport).
func _page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.visible = false
	add_child(page)
	return page


## A column of sections at [param x] on [param page].
func _column(page: Control, x: float, width: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.theme_type_variation = &"GapColumn"
	column.position = Vector2(x, 30)
	column.custom_minimum_size = Vector2(width, 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(column)
	return column


func _section(column: VBoxContainer, title: String) -> HFlowContainer:
	var header := _label(title, &"SectionHeader")
	header.uppercase = true
	header.custom_minimum_size = Vector2(column.custom_minimum_size.x, 0)
	column.add_child(header)
	var flow := HFlowContainer.new()
	flow.custom_minimum_size = Vector2(column.custom_minimum_size.x, 0)
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(flow)
	return flow


func _label(text: String, variation: StringName = &"BodyLabel") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _panel(variation: StringName, text: String, panel_size: Vector2 = Vector2.ZERO) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = variation
	panel.custom_minimum_size = panel_size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := _label(text, &"MicroLabel")
	label.uppercase = true
	panel.add_child(label)
	return panel


# --- Page 1: type and panels ---------------------------------------------------------------------------------------


func _page_type_and_panels() -> Control:
	var page := _page()
	var left := _column(page, 8, 300)
	var type_flow := _section(left, "Type tokens (UI_DESIGN 9.4)")
	type_flow.add_child(_stack([
		_label("Body · Handjet 11 · Gold 385 · 5 S 8 B 0 O", &"BodyLabel"),
		_label("Muted · summaries and hints", &"MutedLabel"),
		_label("Dim · disabled and placeholders", &"DimLabel"),
		_label("Accent · points to spend", &"AccentLabel"),
		_label("Success · saved +4", &"SuccessLabel"),
		_label("Warning · rejections", &"WarningLabel"),
		_label("Danger · errors -8", &"DangerLabel"),
		_label("Gold 37 · XP 45/132", &"GoldLabel"),
		_label("Xp · Level 4!", &"XpLabel"),
		_label("MICRO · HANDJET 600 · 0123456789", &"MicroLabel"),
		_label("MICRO DIM · LOADING CONTENT", &"MicroDimLabel"),
		_label("MICRO BOLD · WINDOW TITLES", &"MicroBoldLabel"),
		_label("STAGE 3 OF 6", &"MicroBold2xLabel"),
		_label("Heading · Doto 13 · Glacius", &"HeadingLabel"),
		_label("Your Quarry", &"TitleLabel"),
		_label("BOSS", &"DisplayLabel"),
	]))
	var log_flow := _section(left, "LogPanel (tones)")
	var log_well := PanelContainer.new()
	log_well.theme_type_variation = &"InsetPanel"
	log_well.custom_minimum_size = Vector2(224, 0)
	var log_text := RichTextLabel.new()
	log_text.theme_type_variation = &"LogPanel"
	log_text.bbcode_enabled = true
	log_text.fit_content = true
	log_text.custom_minimum_size = Vector2(216, 0)
	var lines := PackedStringArray()
	for spec: Array in [["You hit the Goblin for 12.", &"combat"], ["The Goblin's Claw hits you for 4.", &"danger"],
			["You pick up: Scroll of Frost.", &"loot"], ["There are stairs down here (>).", &"info"],
			["You reach level 4. (+1 attribute point)", &"progress"], ["You stop: a Goblin comes into view.",
			&"warning"]]:
		lines.append("[color=%s]%s[/color]" % [UiPalette.hex(UiPalette.tone(spec[1])), spec[0]])
	log_text.text = "\n".join(lines)
	log_well.add_child(log_text)
	log_flow.add_child(log_well)
	var middle := _column(page, 320, 300)
	var panels := _section(middle, "Panels and frames (10.2)")
	for spec: Array in [[&"SidebarPanel", "Sidebar", Vector2(90, 34)], [&"InsetPanel", "Inset", Vector2(90, 34)],
			[&"CardPanel", "Card", Vector2(90, 34)], [&"DialogPanel", "Dialog", Vector2(90, 34)],
			[&"DialogPanelDanger", "Danger dialog", Vector2(90, 34)], [&"PromptPanel", "Prompt", Vector2(90, 34)],
			[&"QuantityPanel", "Quantity", Vector2(90, 34)], [&"CastPanel", "Cast panel", Vector2(90, 34)],
			[&"TargetCard", "Target card", Vector2(90, 34)], [&"FloorBannerPanel", "Floor banner", Vector2(90, 34)],
			[&"MinimapFrame", "Minimap", Vector2(90, 34)], [&"TrackerRow", "Tracker row", Vector2(90, 34)],
			[&"TipPanel", "Tooltip", Vector2(90, 34)], [&"TipComparePanel", "Compare", Vector2(90, 34)],
			[&"MenuPanel", "Menu panel", Vector2(90, 34)], [&"HintChip", "Hint chip", Vector2(90, 34)]]:
		panels.add_child(_panel(spec[0], spec[1], spec[2]))
	var card := _section(middle, "Card title, section header, scrims")
	var card_panel := PanelContainer.new()
	card_panel.theme_type_variation = &"CardPanel"
	card_panel.custom_minimum_size = Vector2(190, 0)
	card_panel.add_child(_stack([_label("STANDARD HUNT", &"CardTitle"), _label("1,200 turns · 6 stages", &"BodyLabel"),
			_label("THE HUNT", &"SectionHeader")]))
	card.add_child(card_panel)
	for variation: StringName in [&"ModalScrim", &"ModalScrimDark"]:
		card.add_child(_scrim_swatch(variation))
	var right := _column(page, 632, 320)
	var windows := _section(right, "GameWindow: focused, unfocused, tabs")
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(320, 440)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	windows.add_child(holder)
	var focused := _window("Inspect", "V", Vector2(150, 120), false)
	focused.position = Vector2(0, 0)
	holder.add_child(focused)
	focused.set_keyboard_focused(true)
	var unfocused := _window("Messages", "P", Vector2(150, 120), false)
	unfocused.position = Vector2(162, 0)
	holder.add_child(unfocused)
	var tabbed := _window("", "", Vector2(312, 150), true)
	tabbed.position = Vector2(0, 132)
	holder.add_child(tabbed)
	tabbed.set_keyboard_focused(true)
	var tabbed_plain := _window("", "", Vector2(312, 120), true)
	tabbed_plain.position = Vector2(0, 294)
	holder.add_child(tabbed_plain)
	return page


## A scrim over a backdrop (a card with text and an HP bar), covering its right half, with the variation's name under
## it: void at 70 or 85 % over the void page would be invisible (UI_DESIGN 11.5: one screenshot judges a skin).
func _scrim_swatch(variation: StringName) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(56, 34)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backdrop := PanelContainer.new()
	backdrop.theme_type_variation = &"CardPanel"
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bar := _bar(&"MiniHpBar", "", 7, 10, true)
	bar.custom_minimum_size = Vector2(40, 5)
	bar.show_text = false
	backdrop.add_child(_stack([_label("Aa 12", &"BodyLabel"), bar]))
	holder.add_child(backdrop)
	var scrim := Panel.new()
	scrim.theme_type_variation = variation
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.anchor_left = 0.5
	scrim.anchor_right = 1.0
	scrim.anchor_bottom = 1.0
	holder.add_child(scrim)
	var caption := _label(String(variation), &"MicroLabel")
	return _stack([holder, caption])


func _window(title: String, key: String, window_size: Vector2, with_tabs: bool) -> GameWindow:
	var window := GameWindow.new()
	window.window_size = window_size
	window.title = title
	window.key_hint = key
	window.use_tabs = with_tabs
	window.dock = GameWindow.Dock.NONE
	window.footer_keys = "Enter use · Del drop"
	window.footer_mouse = "Double-click use · drag to move"
	if with_tabs:
		window.tabs.add_tab("Bag · I")
		window.tabs.add_tab("Stats · C (1)")
		window.tabs.add_tab("Skills · S")
	window.visible = true
	var body := _label("Content area", &"MutedLabel")
	window.content.add_child(body)
	return window


func _stack(children: Array) -> VBoxContainer:
	var stack := VBoxContainer.new()
	stack.theme_type_variation = &"StackColumn"
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Control in children:
		stack.add_child(child)
	return stack


# --- Page 2: buttons and rows --------------------------------------------------------------------------------------


func _page_buttons() -> Control:
	var page := _page()
	var left := _column(page, 8, 470)
	var states := [&"normal", &"hover", &"pressed", &"disabled"]
	for spec: Array in [[&"MainMenuButton", Vector2(110, 36)], [&"ActionButton", Vector2(70, 21)],
			[&"PrimaryButton", Vector2(70, 21)], [&"DangerButton", Vector2(70, 21)], [&"HoldButton", Vector2(70, 21)],
			[&"CommandButton", Vector2(40, 28)], [&"FeatureChip", Vector2(90, 21)],
			[&"PixelOptionButton", Vector2(80, 21)]]:
		var flow := _section(left, String(spec[0]))
		var narrow: bool = spec[0] == &"CommandButton"
		for state: StringName in states:
			var color := &"font_disabled_color" if state == &"disabled" else &"font_color"
			var text := "Bag" if narrow else String(state).capitalize()
			flow.add_child(StateSwatch.new(spec[0], state, text, spec[1], color, &"", narrow))
		if spec[0] == &"MainMenuButton":
			# Milestone 18 step 3 (UI_DESIGN 31.5): the focused main-menu button at its real 260×36, its gold pointer
			# hanging 10 px left of it (the texture's 9-slice holds the pointer and the 160-px glow 1:1).
			var room := MarginContainer.new()
			room.add_theme_constant_override(&"margin_left", 12)
			room.add_child(StateSwatch.new(spec[0], &"normal", "Focus", Vector2(260, 36), &"font_color", &"focus"))
			flow.add_child(room)
			continue
		flow.add_child(StateSwatch.new(spec[0], &"normal", "Bag" if narrow else "Focus", spec[1], &"font_color",
				&"focus", narrow))
	var live := _section(left, "PixelButton: key caps, hold fill at 55 %, disabled")
	live.add_child(PixelButton.new("Stay", &"ActionButton", "Esc"))
	live.add_child(PixelButton.new("Leave", &"PrimaryButton", "Enter"))
	var hold := PixelButton.new("Hold to delete", &"HoldButton")
	hold.hold_seconds = 1.0
	live.add_child(hold)
	hold.preview_hold(0.55)
	var off := PixelButton.new("Apply", &"PrimaryButton")
	off.disabled = true
	live.add_child(off)
	for glyph: StringName in [&"minus", &"plus"]:
		var stepper := Button.new()
		stepper.theme_type_variation = &"StepperButton"
		stepper.custom_minimum_size = Vector2(16, 16)
		stepper.icon = UiGlyphs.texture(glyph)
		stepper.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		live.add_child(stepper)
	for glyph: StringName in [&"plus", &"dice"]:
		var small := Button.new()
		small.theme_type_variation = &"IconButtonSmall"
		small.custom_minimum_size = Vector2(13, 13) if glyph == &"plus" else Vector2(21, 21)
		small.icon = UiGlyphs.texture(glyph)
		small.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		live.add_child(small)
	var close_flow := _section(left, "WindowCloseButton: normal, hover, pressed")
	var close := Button.new()
	close.theme_type_variation = &"WindowCloseButton"
	close.custom_minimum_size = Vector2(12, 12)
	close.icon = UiGlyphs.texture(&"cross")
	close.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.focus_mode = Control.FOCUS_NONE
	close_flow.add_child(close)
	for state: StringName in [&"hover", &"pressed"]:
		close_flow.add_child(StateSwatch.new(&"WindowCloseButton", state, "", Vector2(12, 12)))
	var right := _column(page, 490, 460)
	for spec: Array in [[&"ListRow", Vector2(100, 34)], [&"ListRowCompact", Vector2(100, 21)],
			[&"ListRowCapture", Vector2(100, 21)], [&"MenuRow", Vector2(100, 19)], [&"MenuRowSelected", Vector2(100, 19)],
			[&"InViewRow", Vector2(100, 16)], [&"InViewRowAimed", Vector2(100, 16)],
			[&"TradeRow", Vector2(100, 21)], [&"BodyThumb", Vector2(36, 36)], [&"HotbarWaitButton", Vector2(40, 40)]]:
		var flow := _section(right, String(spec[0]))
		var wait: bool = spec[0] == &"HotbarWaitButton"
		for state: StringName in states:
			var color := &"font_disabled_color" if state == &"disabled" else &"font_color"
			var text := "" if spec[0] == &"BodyThumb" else String(state).capitalize()
			if wait:
				text = "WAIT"
			flow.add_child(StateSwatch.new(spec[0], state, text, spec[1], color, &"", wait))
	return page


# --- Page 3: slots and bars ----------------------------------------------------------------------------------------


func _page_slots_and_bars() -> Control:
	var page := _page()
	var left := _column(page, 8, 470)
	var item_flow := _section(left, "ItemSlot: empty, rarities, letter, count, new, pips")
	item_flow.add_child(_slot(&"ItemSlot", null))
	for rarity in 5:
		var slot := _slot(&"ItemSlot", _icon(&"sword"))
		slot.rarity_color = UiPalette.rarity(rarity)
		slot.key_text = ItemGrid.letter_for(rarity)
		item_flow.add_child(slot)
	var counted := _slot(&"ItemSlot", _icon(&"potion"))
	counted.count = 5
	counted.is_new = true
	counted.rarity_color = UiPalette.rarity(0)
	item_flow.add_child(counted)
	var pips := _slot(&"ItemSlot", _icon(&"ring"))
	pips.rarity_color = UiPalette.rarity(3)
	pips.rarity_pips = 4
	item_flow.add_child(pips)
	var state_flow := _section(left, "ItemSlot states: focus, valid, invalid, drag source, hover, disabled")
	var focus := _slot(&"ItemSlot", _icon(&"scroll"))
	focus.selected = true
	state_flow.add_child(focus)
	var valid := _slot(&"ItemSlot", null)
	valid.drop_state = SlotView.DropState.VALID
	state_flow.add_child(valid)
	var invalid := _slot(&"ItemSlot", _icon(&"staff"))
	invalid.drop_state = SlotView.DropState.INVALID
	state_flow.add_child(invalid)
	var source := _slot(&"ItemSlot", _icon(&"staff"))
	source.rarity_color = UiPalette.rarity(2)
	source.preview_drag_source = true
	state_flow.add_child(source)
	state_flow.add_child(StateSwatch.new(&"ItemSlot", &"empty", "", Vector2(36, 36), &"font_color", &"hover"))
	state_flow.add_child(StateSwatch.new(&"ItemSlot", &"empty", "", Vector2(36, 36), &"font_color", &"disabled"))
	var equip_flow := _section(left, "EquipSlot: captions, filled, blocked")
	for caption: String in ["HEAD", "RIGHT\nHAND", "GLOVE", "LEFT\nRING", "BOOTS"]:
		var empty_slot := _slot(&"EquipSlot", null)
		empty_slot.caption = caption
		equip_flow.add_child(empty_slot)
	var worn := _slot(&"EquipSlot", _icon(&"sword"))
	worn.rarity_color = UiPalette.rarity(1)
	equip_flow.add_child(worn)
	var blocked_hand := _slot(&"EquipSlot", null)
	blocked_hand.blocking_icon = _icon(&"staff")
	equip_flow.add_child(blocked_hand)
	var hotbar_flow := _section(left, "HotbarSlot: empty, ready, cooldown, no mana, blocked, unavailable")
	var empty_hot := _slot(&"HotbarSlot", null)
	empty_hot.key_text = "4"
	hotbar_flow.add_child(empty_hot)
	var hot_states := [["1", &"fireball", "5"], ["2", &"guard", "3"], ["3", &"heal", "4"], ["5", &"frost", "4"],
			["6", &"fireball", "5"], ["7", &"potion", ""], ["8", &"scroll", ""]]
	for i in hot_states.size():
		var spec: Array = hot_states[i]
		var hot := _slot(&"HotbarSlot", _icon(spec[1]))
		hot.key_text = spec[0]
		hot.cost_text = spec[2]
		match i:
			1:
				hot.cooldown_turns = 2
				hot.cooldown_fraction = 0.6
			2:
				hot.no_mana = true
			3:
				hot.blocked = true
			4:
				hot.unavailable = true
			5:
				hot.count = 2
		hotbar_flow.add_child(hot)
	var hot_more := _section(left, "HotbarSlot: active, queued, valid, invalid, new sparkle, ready ping, wait")
	for i in 6:
		var hot := _slot(&"HotbarSlot", _icon(&"fireball"))
		hot.key_text = str(i + 1)
		hot.cost_text = "5"
		match i:
			0:
				hot.active = true
			1:
				hot.queued = true
			2:
				hot.drop_state = SlotView.DropState.VALID
			3:
				hot.drop_state = SlotView.DropState.INVALID
			4:
				hot.sparkle()
			5:
				hot.preview_ping = true
		hot_more.add_child(hot)
	var wait := Button.new()
	wait.theme_type_variation = &"HotbarWaitButton"
	wait.text = "Wait"
	wait.custom_minimum_size = Vector2(40, 40)
	wait.focus_mode = Control.FOCUS_NONE
	hot_more.add_child(wait)
	var right := _column(page, 490, 460)
	var bars := _section(right, "Hp (ghost, threat, heal, low), Mp (cost), RegenStrip, Xp, MiniHp bars")
	var bar_box := VBoxContainer.new()
	bar_box.theme_type_variation = &"GapColumn"
	bars.add_child(bar_box)
	bar_box.add_child(_bar(&"HpBar", "HP", 24, 30, true))
	var threat := _bar(&"HpBar", "HP", 24, 30, true)
	threat.set_threat(8)
	bar_box.add_child(threat)
	var ghost := _bar(&"HpBar", "HP", 18, 30, true)
	ghost.preview_ghost(30)
	bar_box.add_child(ghost)
	var heal := _bar(&"HpBar", "HP", 24, 30, true)
	heal.set_gain(6)
	bar_box.add_child(heal)
	bar_box.add_child(_bar(&"HpBar", "HP", 6, 30, true))
	var mana := _bar(&"MpBar", "MP", 13, 20, false)
	mana.set_cost(5, true)
	bar_box.add_child(mana)
	var poor := _bar(&"MpBar", "MP", 3, 20, false)
	poor.set_cost(5, false)
	bar_box.add_child(poor)
	var regen := RegenStrip.new()
	regen.set_progress(2, 4)
	bar_box.add_child(regen)
	var xp := _bar(&"XpBar", "XP", 45, 132, false)
	xp.centered_text = true
	xp.custom_minimum_size = Vector2(224, 13)
	bar_box.add_child(xp)
	var max_level := _bar(&"XpBar", "XP", 1, 1, false)
	max_level.centered_text = true
	max_level.text_override = "MAX LEVEL"
	max_level.custom_minimum_size = Vector2(224, 13)
	bar_box.add_child(max_level)
	var minis := HBoxContainer.new()
	minis.theme_type_variation = &"GapRow"
	for value: float in [14.0, 9.0, 2.0]:
		var small_bar := _bar(&"MiniHpBar", "", value, 14, true)
		small_bar.show_text = false
		small_bar.custom_minimum_size = Vector2(44, 5)
		minis.add_child(small_bar)
	var tip_mini := _bar(&"MiniHpBar", "", 9, 14, true)
	tip_mini.show_text = false
	tip_mini.custom_minimum_size = Vector2(120, 5)
	minis.add_child(tip_mini)
	bar_box.add_child(minis)
	var grid_flow := _section(right, "ItemGrid bound to an Inventory (5 × 5, letters)")
	var grid := ItemGrid.new()
	grid.show_letters = true
	_inventory = _sample_inventory()
	grid.bind(_inventory)
	grid_flow.add_child(grid)
	var scroll_flow := _section(left, "PixelScroll with ListScrollBar")
	var scroll := PixelScroll.new()
	scroll.custom_minimum_size = Vector2(180, 80)
	var list := VBoxContainer.new()
	list.theme_type_variation = &"StackColumn"
	for i in 12:
		var row := Button.new()
		row.theme_type_variation = &"ListRowCompact"
		row.text = "Row %d" % (i + 1)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.focus_mode = Control.FOCUS_NONE
		row.custom_minimum_size = Vector2(170, 21)
		list.add_child(row)
	scroll.add_child(list)
	scroll_flow.add_child(scroll)
	return page


func _slot(style: StringName, texture: Texture2D) -> SlotView:
	var slot := SlotView.new(style)
	slot.item_icon = texture
	return slot


func _bar(style: StringName, caption: String, value: float, maximum: float, health: bool) -> ValueBar:
	var bar := ValueBar.new()
	bar.bar_style = style
	bar.caption = caption
	bar.is_health = health
	bar.custom_minimum_size = Vector2(224, 15)
	bar.set_values(value, maximum, false)
	return bar


func _icon(key: StringName) -> Texture2D:
	return _icons.get(key) as Texture2D


func _sample_inventory() -> Inventory:
	var inventory := Inventory.new(25)
	var picks := [[&"sword", 1, 1], [&"potion", 3, 0], [&"scroll", 2, 0], [&"ring", 1, 3], [&"staff", 1, 2]]
	for i in picks.size():
		var spec: Array = picks[i]
		var item := ItemDef.new()
		item.id = StringName("gallery.%s" % spec[0])
		item.icon = _icon(spec[0])
		item.rarity = int(spec[2]) as Enums.Rarity
		inventory.slots[i * 2] = ItemStack.new(item, int(spec[1]))
	return inventory


# --- Page 4: tooltips, the context menu, the hint chip and the drag ghost -------------------------------------------


## Page 4 in three columns stacked by containers (so wrapped tooltips never overlap): an item and an enemy tooltip
## (x 8); the comparison panel, a skill tooltip with its Shift rows and a stack's header (x 264); the context menu
## with its submenu, the hint chip, the drag ghost, a condition and a stat tooltip (x 520). Everything stays inside
## 960×508.
func _page_tooltips() -> Control:
	var page := _page()
	var first := _stack_at(page, Vector2(8, 30))
	_tip_view(first, _item_tip())
	_tip_view(first, _enemy_tip())
	var second := _stack_at(page, Vector2(264, 30))
	_tip_view(second, _equipped_tip(), "Equipped · right hand")
	_tip_view(second, _skill_tip())
	_tip_view(second, _stack_tip())
	var menu := ContextMenu.new()
	page.add_child(menu)
	menu.open(Vector2(520, 30), _menu_entries())
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.set_process_input(false)
	menu.set_process(false)
	menu.select_row(1)
	var hint := HintChip.new()
	page.add_child(hint)
	hint.show_text("Travel 7")
	hint.set_process(false)
	hint.position = Vector2(520, 170)
	var ghost := DragGhost.new()
	page.add_child(ghost)
	ghost.begin(_icon(&"potion"), "×5")
	ghost.set_process(false)
	ghost.position = Vector2(600, 164)
	var third := _stack_at(page, Vector2(520, 206))
	_tip_view(third, _condition_tip())
	_tip_view(third, _stat_tip())
	return page


## A stack's header (UI_DESIGN 5.6.1): the name in its rarity colour, then " ×5" in text_muted (a title suffix).
func _stack_tip() -> TooltipContent:
	var tip := TooltipContent.new().titled("Health Potion", UiPalette.rarity(0), "Common potion · stack 5/10",
			_icon(&"potion")).with_title_suffix(" " + UiFormat.TIMES + "5")
	tip.section().row("Drink: heals 15 HP (you would gain 6)", UiPalette.TIP_USE)
	return tip


## A container column at [param at] on [param page] (8-px gaps).
func _stack_at(page: Control, at: Vector2) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.theme_type_variation = &"DialogColumn"
	column.position = at
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(column)
	return column


# --- Page 5: dialogs, the quantity picker, a verb prompt, list rows and toasts --------------------------------------


## Page 5 in three columns: two dialogs and a notice (x 8), the quantity picker and a verb prompt of ListRowViews
## (x 340), the toast kinds and the Skills-tab rows (x 612).
func _page_modals() -> Control:
	var page := _page()
	var first := _stack_at(page, Vector2(8, 30))
	var dialog_spec := DialogSpec.new("Leave the dungeon?")
	dialog_spec.line("Your progress will be saved.", &"success")
	dialog_spec.line("Kept: level and XP, bag, equipment, learned skills and your stash changes.")
	dialog_spec.line("Leaving earns +500 XP (online daily ×10).", &"muted")
	dialog_spec.button(&"stay", "Stay", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	dialog_spec.button(&"leave", "Leave", DialogSpec.STYLE_PRIMARY, Callable(), "Enter", true)
	dialog_spec.cancelled_by(&"stay").focused(&"leave")
	_still(first, GameDialog.new(dialog_spec))
	var danger_spec := DialogSpec.new("Delete Aria?")
	danger_spec.danger = true
	danger_spec.line("This cannot be undone.", &"danger")
	danger_spec.button(&"keep", "Keep", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	danger_spec.button(&"delete", "Hold to delete", DialogSpec.STYLE_HOLD)
	var danger := _still(first, GameDialog.new(danger_spec)) as GameDialog
	danger.set_error("Could not save: the disk is full.")
	danger.set_busy(true)
	var notice := DialogSpec.notice("Save recovered", "The last save was damaged: the backup was loaded.", &"warning")
	_still(first, GameDialog.new(notice))
	var second := _stack_at(page, Vector2(340, 30))
	_still(second, QuantityPicker.new(5, {"title": "Drop how many?", "label": "Health Potion ×5",
			"icon": _icon(&"potion"), "initial": 2}))
	second.add_child(_verb_prompt())
	var third := _stack_at(page, Vector2(612, 30))
	var toasts := VBoxContainer.new()
	toasts.theme_type_variation = &"GapColumn"
	third.add_child(toasts)
	for spec: Array in [["Heal added to slot 3.", &"info"], ["Progress saved.", &"success"],
			["Not enough mana: Fireball needs 5, you have 3.", &"warning"], ["Could not save: the disk is full.",
			&"danger"], ["Aim with the mouse or the arrow keys.", &"tip"]]:
		var toast := ToastView.new(spec[0], spec[1])
		toast.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		toasts.add_child(toast)
		if spec[1] == &"warning":
			toast.set_count(2)
		toast.fit_width(120, 340)
	third.add_child(_skill_rows())
	return page


## [param modal] added to [param column] with its input and timers off (a still picture of a modal).
func _still(column: Control, modal: Control) -> Control:
	modal.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(modal)
	modal.set_process_input(false)
	return modal


## A verb prompt (UI_DESIGN 4.19): a PromptPanel of 34-px ListRowViews with letters, one selected and one refused.
func _verb_prompt() -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"PromptPanel"
	panel.custom_minimum_size = Vector2(260, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	panel.add_child(column)
	var heading := _label("Drink or eat which?", &"MicroBoldLabel")
	heading.uppercase = true
	column.add_child(heading)
	for spec: Array in [["a", &"potion", "Health Potion ×2", "Potion · heals 15 HP", false, true],
			["b", &"scroll", "Bread Ration", "Food · heals 5 HP", false, false],
			["f", &"potion", "Respec Potion", "Nothing to refund.", true, false]]:
		var row := ListRowView.new()
		row.letter = spec[0]
		row.row_icon = _icon(spec[1])
		row.title = spec[2]
		row.summary = spec[3]
		row.refused = spec[4]
		row.selected = spec[5]
		column.add_child(row)
	var footer := _label("Letter or Enter · Q again: heal · Esc cancel", &"MicroLabel")
	footer.uppercase = true
	column.add_child(footer)
	return panel


## Skills-tab rows (UI_DESIGN 4.11): key caps on the title line, a state at the right, compact rows under them.
func _skill_rows() -> Control:
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	column.custom_minimum_size = Vector2(340, 0)
	column.add_child(_label("Skills", &"SectionHeader"))
	for spec: Array in [[&"fireball", "Fireball", "1", "READY", &"SuccessLabel", "5 MP · cooldown 2 · range 6"],
			[&"guard", "Guard", "2", "READY IN 2", &"WarningLabel", "3 MP · cooldown 4 · self · starting skill"],
			[&"heal", "Heal", "3", "NO MANA", &"DangerLabel", "4 MP · cooldown 3 · self · learned"]]:
		var row := ListRowView.new()
		row.row_icon = _icon(spec[0])
		row.title = spec[1]
		row.key_text = spec[2]
		row.trailing = spec[3]
		row.trailing_variation = spec[4]
		row.summary = spec[5]
		row.selected = spec[1] == "Guard"
		column.add_child(row)
	for spec: Array in [["Tooltip delay", "0.40 s"], ["Show tips", "On"]]:
		var compact := ListRowView.new()
		compact.row_style = &"ListRowCompact"
		compact.title = spec[0]
		compact.trailing = spec[1]
		compact.trailing_variation = &"MutedLabel"
		column.add_child(compact)
	return column


## A tooltip panel in [param column] (it sizes itself as its wrapped text settles).
func _tip_view(column: Control, tip: TooltipContent, compare_header: String = "") -> TooltipView:
	var view := TooltipView.new()
	view.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(view)
	view.show_content(tip, true, compare_header)
	return view


func _item_tip() -> TooltipContent:
	var tip := TooltipContent.new().titled("Long Sword", UiPalette.rarity(1), "Uncommon sword · right hand",
			_icon(&"sword"))
	tip.section().row("+4 Attack", UiPalette.TIP_STAT).row("Basic attack: Sword Strike", UiPalette.TIP_SKILL) \
			.row("6 Slashing · crit 5%", UiPalette.TEXT_MUTED)
	# UI_DESIGN 5.6.1: label and values in text, the delta in success (one line, two colours: row_parts).
	var attack: Array[Dictionary] = [{"text": "Attack  4 » 8  "}, {"text": "+4", "color": UiPalette.SUCCESS}]
	tip.section("If equipped (replaces Sword)").row_parts(attack).row("Max Health  30 » 42  (heals 12)",
			UiPalette.SUCCESS)
	tip.described("A long, well-balanced blade.")
	tip.with_footer("Double-click/Enter: equip (1 turn) · right-click: more · Shift: compare")
	return tip


func _equipped_tip() -> TooltipContent:
	var tip := TooltipContent.new().titled("Sword", UiPalette.rarity(0), "Common sword · right hand", _icon(&"sword"))
	tip.section().row("Basic attack: Sword Strike", UiPalette.TIP_SKILL).row("6 Slashing · crit 5%",
			UiPalette.TEXT_MUTED)
	tip.described("A plain soldier's blade.")
	return tip


func _skill_tip() -> TooltipContent:
	var tip := TooltipContent.new().titled("Fireball", UiPalette.element(&"element.fire"),
			"Fire · aimed blast · Fire Staff", _icon(&"fireball"))
	tip.section().row("10 Fire to each enemy in a 3×3 area.").row("Applies Burn ×2.") \
			.row("Crit 16.6%: 20.").row("8 base × (1 + 27% Intellect) = 10.2", UiPalette.TEXT_DIM, true)
	tip.section().row("5 MP · cooldown 2 turns · range 6").row("Needs line of sight.", UiPalette.TEXT_MUTED) \
			.row("Ready.", UiPalette.SUCCESS)
	tip.with_footer("1 or click: aim · again: cast")
	return tip


func _enemy_tip() -> TooltipContent:
	var tip := TooltipContent.new().titled("Goblin", TooltipContent.DEFAULT_COLOR, "Hunting you · 3 cells")
	var chips: Array[Dictionary] = [{"text": "Burn 2", "color": UiPalette.condition(&"cond.burn")},
			{"text": "Weakened 1", "color": UiPalette.condition(&"cond.weakened")}]
	# UI_DESIGN 5.6.4: "Resists: Cold 40% · Shadow 50%" in the element colours.
	var resists: Array[Dictionary] = [{"text": "Resists: "},
			{"text": "Cold 40%", "color": UiPalette.element(&"element.cold")}, {"text": UiFormat.SEPARATOR},
			{"text": "Shadow 50%", "color": UiPalette.element(&"element.shadow")}]
	tip.section().bar_row(9.0 / 14.0, "9/14").row("Can hit you for 5 next turn (Claw).", UiPalette.DANGER) \
			.row("Claw: melee · 5 Slashing").row_parts(resists).chips_row(chips)
	tip.with_footer("Click: travel and attack · right-click: more · V: details")
	return tip


func _menu_entries() -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for i in 3:
		slots.append({"text": "Slot %d" % (i + 1), "hint": "empty" if i > 0 else "Fireball"})
	return [
		{"text": "Drink", "hint": "1 turn"},
		{"text": "Put on hotbar", "hint": "free", "submenu": slots},
		{"text": "Split…", "hint": "free"},
		{"separator": true},
		{"text": "Drop…", "hint": "1 turn"},
		{"text": "Unequip", "hint": "bag full", "disabled": true},
		{"text": "Sort bag", "hint": "free"},
	]


func _condition_tip() -> TooltipContent:
	var tip := TooltipContent.new().titled("Burn", UiPalette.condition(&"cond.burn"), "2 stacks · loses 1 per turn")
	tip.section().row("Takes 2 Fire per stack at the start of each turn: 4 next turn, 6 in all.") \
			.row("From: your Fireball.", UiPalette.TEXT_MUTED)
	return tip


func _stat_tip() -> TooltipContent:
	var tip := TooltipContent.new().titled("Strength 7.2", TooltipContent.DEFAULT_COLOR, "Attribute")
	tip.section().row("6 base + 0 allocated = 6").row("×1.2 from Ironweave Vest (+20%)", UiPalette.TIP_STAT) \
			.row("Each point: +3% Slashing damage.").row("Now: Slashing damage +21.6%.", UiPalette.SUCCESS)
	tip.with_footer("Left/Right: plan · Enter: apply")
	return tip


# --- Page 6: chips, fields, tabs, glyphs, cursors ------------------------------------------------------------------


func _page_chips() -> Control:
	var page := _page()
	var left := _column(page, 8, 470)
	var caps := _section(left, "KeyCap, KeyCapAccent, KeyCapDim")
	for spec: Array in [["Esc", &"KeyCap"], ["Enter", &"KeyCap"], ["I", &"KeyCapAccent"], ["Shift+R", &"KeyCapDim"]]:
		caps.add_child(KeyCap.new(spec[0], spec[1]))
	var bound := KeyCap.new()
	bound.action = &"cancel"
	caps.add_child(bound)
	var badges := _section(left, "Badges")
	for spec: Array in [["New", &"BadgeNew"], ["Random", &"BadgeRandom"], ["Summoned", &"BadgeSummoned"],
			["+1", &"CountBadge"], ["Boss", &"BossBadge"], ["Danger", &"DangerBadge"]]:
		badges.add_child(UiChip.new(spec[0], spec[1]))
	var chips := _section(left, "ConditionChip (tinted), ThreatChip, LethalChip")
	for spec: Array in [["Burn 2", &"cond.burn"], ["Poisoned 3", &"cond.poisoned"], ["Weakened 1", &"cond.weakened"],
			["Guarded 5", &"cond.shield"], ["Enraged", &"cond.enraged"]]:
		var chip := UiChip.new(spec[0], &"ConditionChip")
		chip.tint = UiPalette.condition(spec[1])
		chips.add_child(chip)
	for spec: Array in [["Atk 5", &"ThreatChip"], ["Move", &"ThreatChipMuted"], ["Kill", &"LethalChip"],
			["Kill?", &"LethalChipCrit"]]:
		chips.add_child(UiChip.new(spec[0], spec[1]))
	var fields := _section(left, "PixelLineEdit: normal, focus, error, error focused, read only · QuantityField")
	var normal_field := _field("Aria", &"PixelLineEdit")
	fields.add_child(normal_field)
	var focus_field := _field("Typing…", &"PixelLineEdit")
	fields.add_child(focus_field)
	focus_field.grab_focus.call_deferred()
	fields.add_child(_field("aria", &"PixelLineEditError"))
	# Only one field can hold the focus: the error field's focus look is drawn as a swatch (its focus box over normal).
	fields.add_child(StateSwatch.new(&"PixelLineEditError", &"normal", "ari", Vector2(80, 21), &"font_color", &"focus"))
	var read_only := _field("Read only", &"PixelLineEdit")
	read_only.editable = false
	fields.add_child(read_only)
	var placeholder := _field("", &"PixelLineEdit")
	placeholder.placeholder_text = "Placeholder"
	fields.add_child(placeholder)
	var quantity := _field("2", &"QuantityField")
	quantity.custom_minimum_size = Vector2(48, 21)
	quantity.alignment = HORIZONTAL_ALIGNMENT_CENTER
	fields.add_child(quantity)
	var toggles := _section(left, "PixelCheckBox, PixelOptionButton, Spinner")
	for spec: Array in [["Expert Hunt", true, false], ["Show tips", false, false], ["Disabled", true, true]]:
		var box := CheckBox.new()
		box.theme_type_variation = &"PixelCheckBox"
		box.text = spec[0]
		box.button_pressed = spec[1]
		box.disabled = spec[2]
		box.focus_mode = Control.FOCUS_NONE
		toggles.add_child(box)
	var option := OptionButton.new()
	option.theme_type_variation = &"PixelOptionButton"
	option.add_item("Normal 0.40 s")
	option.add_item("Short 0.20 s")
	option.focus_mode = Control.FOCUS_NONE
	toggles.add_child(option)
	toggles.add_child(UiSpinner.new())
	var tab_flow := _section(left, "WindowTabs, WindowTabsFocused, SettingsTabs")
	for variation: StringName in [&"WindowTabs", &"WindowTabsFocused", &"SettingsTabs"]:
		var bar := TabBar.new()
		bar.theme_type_variation = variation
		bar.focus_mode = Control.FOCUS_NONE
		bar.clip_tabs = false
		for title: String in ["Bag · I", "Stats · C", "Skills · S"]:
			bar.add_tab(title)
		bar.set_tab_disabled(2, variation == &"SettingsTabs")
		tab_flow.add_child(bar)
	var right := _column(page, 490, 460)
	var glyphs := _section(right, "UiGlyphs atlas (11.4), tinted text and accent")
	for glyph: StringName in UiGlyphs.names():
		var cell := TextureRect.new()
		cell.texture = UiGlyphs.texture(glyph)
		cell.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		# Centred on whole pixels: an 8-px glyph in a 12-px cell, an 11-px box in a 13-px one, each cell kept at its
		# own height in the flow line (a 13-px cell would put an 8-px glyph 2.5 px in: off by a physical pixel at ×2).
		var side := 12 if UiGlyphs.region(glyph).size.x == UiGlyphs.CELL else 13
		cell.custom_minimum_size = Vector2(side, side)
		cell.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glyphs.add_child(cell)
	for glyph: StringName in UiGlyphs.ARROWS:
		var arrow := TextureRect.new()
		arrow.texture = UiGlyphs.texture(glyph)
		arrow.theme_type_variation = &"EdgeArrow"
		arrow.custom_minimum_size = Vector2(10, 10)
		arrow.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		arrow.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		arrow.self_modulate = UiPalette.DANGER if glyph in [&"arrow_e", &"arrow_s"] else UiPalette.WARNING
		glyphs.add_child(arrow)
	var rich := RichTextLabel.new()
	rich.bbcode_enabled = true
	rich.fit_content = true
	rich.custom_minimum_size = Vector2(440, 0)
	rich.text = "In rich text: %s sort %s · %s Kill · %s Ready · %s 1 turn" % [UiGlyphs.bbcode(&"arrow_n",
			UiPalette.TEXT), UiGlyphs.bbcode(&"arrow_s", UiPalette.TEXT), UiGlyphs.bbcode(&"skull", UiPalette.DANGER),
			UiGlyphs.bbcode(&"check", UiPalette.SUCCESS), UiGlyphs.bbcode(&"hourglass", UiPalette.ACCENT)]
	glyphs.add_child(rich)
	var cursors := _section(right, "Cursor set (12.1) at 16 px, with the kind")
	for kind: StringName in UiCursors.kinds():
		var tile := VBoxContainer.new()
		tile.theme_type_variation = &"StackColumn"
		tile.custom_minimum_size = Vector2(88, 0)
		var picture := TextureRect.new()
		picture.custom_minimum_size = Vector2(16, 16)
		picture.stretch_mode = TextureRect.STRETCH_KEEP
		picture.texture = load(UiCursors.path_for(kind)) as Texture2D if ResourceLoader.exists(UiCursors.path_for(kind)) \
				else null
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(picture)
		var name_label := _label(String(kind), &"MicroLabel")
		tile.add_child(name_label)
		cursors.add_child(tile)
	return page


func _field(text: String, variation: StringName) -> LineEdit:
	var field := LineEdit.new()
	field.theme_type_variation = variation
	field.text = text
	field.custom_minimum_size = Vector2(80, 21)
	return field


# --- Capture and font spike ----------------------------------------------------------------------------------------


func _args() -> Dictionary:
	var out := {}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var parts := arg.trim_prefix("--").split("=", true, 1)
			out[parts[0]] = parts[1]
		elif arg.begins_with("--"):
			out[arg.trim_prefix("--")] = "1"
	return out


## Saves every page at the physical size of [code]--window=WxH[/code] (default: the window's size). The pages are
## rendered by a second gallery inside a SubViewport of exactly that size, stretched from the logical canvas with the
## DisplayScale factor (the canvas_items stretch of the root window), so the capture does not depend on where the OS
## put the window or how big it let it be.
func _capture(directory: String) -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	var physical := get_tree().root.size
	var parts := str(_args().get("window", "")).split("x")
	if parts.size() == 2:
		physical = Vector2i(int(parts[0]), int(parts[1]))
	var factor := _DisplayScaleScript.factor_for(physical, 0)
	var canvas := _DisplayScaleScript.logical_size_for(physical, factor)
	var view := SubViewport.new()
	view.size = physical
	view.size_2d_override = canvas
	view.size_2d_override_stretch = true
	view.transparent_bg = false
	view.set(&"oversampling", true)
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var inner := (load(scene_file_path if not scene_file_path.is_empty() else "res://tools/ui_gallery.tscn") \
			as PackedScene).instantiate()
	inner.set_meta(&"gallery_inner", true)
	view.add_child(inner)
	for i in _pages.size():
		inner.call(&"show_page", i)
		for _frame in 4:
			await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		var image := view.get_texture().get_image()
		var path := directory.path_join("gallery_%d_%dx%d.png" % [i + 1, physical.x, physical.y])
		var error := image.save_png(path)
		print("CAPTURE %s %s (factor %d, canvas %s, image %s)" % [path, error_string(error), factor, canvas,
				image.get_size()])
	get_tree().quit()



# --- The screens' backdrop (phase C1) -------------------------------------------------------------------------------


# The stage texture under its vignette (GDD §17.6 "Screen background"), behind every page and the header.
func _build_backdrop() -> void:
	var backdrop := PanelContainer.new()
	backdrop.name = "Backdrop"
	backdrop.theme_type_variation = &"StageBackdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vignette := Panel.new()
	vignette.theme_type_variation = &"StageVignette"
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(vignette)
	add_child(backdrop)


# --- Page 7: Boss Extermination's parts (phase C1) -----------------------------------------------------------------


func _page_hunt() -> Control:
	var page := _page()
	var top := _column(page, 8, 944)
	var title := _label("BOSS EXTERMINATION", &"DisplayLabel")
	top.add_child(title)
	top.add_child(_label("THE TITLE IN DOTO 900 (GDD §17.6) · KELP & CORAL", &"MicroDimLabel"))
	var left := _column(page, 8, 470)
	left.position.y = 100
	var cards := _section(left, "BossCard: normal, hover, selected in each boss's colour, Random")
	cards.add_child(_padded(StateSwatch.new(&"BossCard", &"normal", "Boss", Vector2(44, 40))))
	cards.add_child(_padded(StateSwatch.new(&"BossCard", &"hover", "Hover", Vector2(44, 40))))
	for boss: StringName in _Recipes.BOSSES:
		cards.add_child(_padded(StateSwatch.new(StringName("BossCard%s" % boss), &"pressed", String(boss).left(5),
				Vector2(44, 40))))
	cards.add_child(_padded(StateSwatch.new(&"BossCardRandom", &"pressed", "Rand", Vector2(44, 40))))
	var tiles := _section(left, "RosterTile: normal, hover, selected, focus, locked, empty")
	tiles.add_child(_padded(StateSwatch.new(&"RosterTile", &"normal", "Warden", Vector2(48, 40))))
	tiles.add_child(_padded(StateSwatch.new(&"RosterTile", &"hover", "Ranger", Vector2(48, 40))))
	tiles.add_child(_padded(StateSwatch.new(&"RosterTile", &"pressed", "Pyro", Vector2(48, 40))))
	tiles.add_child(_padded(StateSwatch.new(&"RosterTile", &"normal", "Focus", Vector2(48, 40), &"font_color",
			&"focus")))
	tiles.add_child(_padded(StateSwatch.new(&"RosterTileLocked", &"normal", "Locked", Vector2(48, 40))))
	tiles.add_child(_padded(StateSwatch.new(&"RosterTileEmpty", &"normal", "???", Vector2(48, 40))))
	var chips := _section(left, "Chips: neutral, dim, level, danger, warn, passive, good, cold, gold")
	for spec: Array in [["Active", &"Chip"], ["Locked", &"ChipDim"], ["Lv 3", &"LevelChip"],
			["Hard matchup", &"ChipDanger"], ["Evading", &"ChipWarn"], ["Passive", &"DispositionChipPassive"],
			["Nourished 3", &"ChipGood"], ["Chilled 2", &"ChipCold"], ["Second wind", &"ChipGold"],
			["1 turn", &"TurnChip"]]:
		chips.add_child(UiChip.new(spec[0], spec[1]))
	var gates := _section(left, "Gate chips and labels in the hunt's colour (white, tinted)")
	var gate_words := {&"Morvath": "Unseen", &"Glacius": "Warded", &"Pyraxis": "Asleep", &"Gleaming": "Absent"}
	for boss: StringName in _Recipes.BOSSES:
		var gate := UiChip.new(gate_words[boss], &"GateChip")
		gate.tint = _Recipes.BOSSES[boss]
		gates.add_child(gate)
	for boss: StringName in _Recipes.BOSSES:
		var hunt_name := _label(String(boss), &"HuntHeadingLabel")
		hunt_name.self_modulate = _Recipes.BOSSES[boss]
		gates.add_child(hunt_name)
	var type_flow := _section(left, "Tile names, cooldowns, quest marks, pools, dispositions")
	for spec: Array in [["Pyromancer", &"TileNameLabel"], ["3", &"CooldownLabel"], ["!", &"QuestGlyph"],
			["?", &"QuestGlyphDim"], ["Energy 9/18", &"EnergyLabel"], ["Mana 23/31", &"ManaLabel"],
			["Hostile", &"DispositionHostileLabel"], ["Passive", &"DispositionPassiveLabel"],
			["Timid", &"DispositionFleeLabel"]]:
		type_flow.add_child(_label(spec[0], spec[1]))
	var right := _column(page, 490, 460)
	right.position.y = 100
	var bars := _section(right, "HpBar, EnergyBar, MpBar, XpBar, CorruptionBar<Boss>")
	bars.add_child(_stack([_bar(&"HpBar", "HP", 71, 108, true), _bar(&"EnergyBar", "ENERGY", 9, 18, false),
			_bar(&"MpBar", "MANA", 23, 31, false), _corruption_bars()]))
	var rows := _section(right, "Objective tracker rows: the Hunt (tinted), a quest ready, a quest")
	rows.add_child(_stack([_tracker(&"TrackerRowHunt", "Shatter the Frost Obelisks 1/3", &"HuntLabel"),
			_tracker(&"TrackerRow", "? Return to Huntmaster Kessa", &"GoldLabel"),
			_tracker(&"TrackerRow", "Wolves of Fernhollow 2/5", &"BodyLabel")]))
	var pips := _section(right, "IntelPip 0-3 (white, tinted) · stage backdrop and vignette")
	for lit: int in 4:
		pips.add_child(_intel_pips(lit))
	var stage := PanelContainer.new()
	stage.theme_type_variation = &"StageBackdrop"
	stage.custom_minimum_size = Vector2(120, 40)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := Panel.new()
	shade.theme_type_variation = &"StageVignette"
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(shade)
	pips.add_child(stage)
	return page


# [param control] with room around it for a selected card's outer glow (13 px).
func _padded(control: Control) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	margin.add_child(control)
	return margin


# The corruption bar in each boss's colour (412 of 1,200 turns, stage 3 of 6).
func _corruption_bars() -> VBoxContainer:
	var list: Array = []
	for boss: StringName in _Recipes.BOSSES:
		var bar := _bar(StringName("CorruptionBar%s" % boss), "CORRUPTION", 412, 1200, false)
		bar.custom_minimum_size = Vector2(224, 13)
		list.append(bar)
	return _stack(list)


# An objective tracker row of [param variation] (184 wide, 16 tall) with [param text] in [param label_variation]; the
# Hunt row and its words are tinted with Glacius's colour.
func _tracker(variation: StringName, text: String, label_variation: StringName) -> PanelContainer:
	var row := PanelContainer.new()
	row.theme_type_variation = variation
	row.custom_minimum_size = Vector2(184, 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := _label(text, label_variation)
	row.add_child(words)
	if variation == &"TrackerRowHunt":
		row.self_modulate = UiPalette.BOSS_GLACIUS
		words.self_modulate = UiPalette.BOSS_GLACIUS
	return row


# Lair Intel's three pips with [param lit] lit (the IntelPip variation's colours and sizes), in Glacius's colour.
func _intel_pips(lit: int) -> Control:
	var pips := Control.new()
	pips.theme_type_variation = &"IntelPip"
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips.custom_minimum_size = Vector2(30, 12)
	pips.draw.connect(func() -> void:
		var side := float(pips.get_theme_constant(&"size"))
		var gap := float(pips.get_theme_constant(&"gap"))
		for i in 3:
			var ink := pips.get_theme_color(&"lit") * UiPalette.BOSS_GLACIUS if i < lit \
					else pips.get_theme_color(&"unlit")
			var centre := Vector2(1.0 + i * (side + gap) + side / 2.0, 6.0)
			var half := side / 2.0
			pips.draw_colored_polygon(PackedVector2Array([centre + Vector2(0, -half), centre + Vector2(half, 0),
					centre + Vector2(0, half), centre + Vector2(-half, 0)]), ink))
	return pips
