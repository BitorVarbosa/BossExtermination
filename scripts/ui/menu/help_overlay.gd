class_name HelpOverlay
extends PanelContainer
## The help overlay (UI_DESIGN 4.24): a KEYS tab generated from the live InputMap (rebinding updates it) and a MOUSE tab
## with the gestures of 6.5 and 6.6 in plain sentences. F1 or ? opens it anywhere (the main menu and the dungeon) as a
## modal over the 85 % scrim; Esc or F1 closes it. Scene: scenes/menu/help_overlay.tscn.
##
## 640 × min(H − 48, 480), centred on the canvas (also in the dungeon, where the Overlay centres other modals in the map
## area: the overlay places itself), framed like a window (WindowPanel, a focused title bar with its F1 key cap and a
## WindowCloseButton) with the WindowTabs bar. KEYS lists the groups of the Controls tab (InputCatalog) in two columns,
## each action with its key caps; the hotbar's nine slots read as "1 … 9". Keys: Left/Right or Ctrl+Tab switch tabs,
## Up/Down and Page Up/Down scroll, Esc, F1 or ? close; the mouse clicks the close button or a tab and scrolls with the
## wheel. In the menu it reads its keys in _input while it is the top modal; in the dungeon the InputRouter reaches it
## through the Overlay ([method handle_input]).
##
## BE phase C5 (GDD §2 S9, §16.12, review change 4): a third tab, THE HUNT (a primer on the clock, Lair Intel,
## dispositions, fountains, resting and the campfire, and the four endings), and the World Map's keys on KEYS (§14.2).
## Help is static: it rises in as DH's popup (S19), its tabs switch at once, nothing inside springs or is staged.

## Proposed: The overlay closed.
signal closed

## Proposed: The overlay's scene (open_modal instantiates it).
const SCENE_PATH := "res://scenes/menu/help_overlay.tscn"

## Proposed: The KEYS tab.
const TAB_KEYS := &"keys"

## Proposed: The MOUSE tab.
const TAB_MOUSE := &"mouse"

## BE phase C5 (GDD §2 S9): THE HUNT tab, a one-page primer.
const TAB_HUNT := &"hunt"

## BE phase C5: the tabs in order.
const TABS: Array[StringName] = [TAB_KEYS, TAB_MOUSE, TAB_HUNT]

## The overlay's width (UI_DESIGN 4.24).
const WIDTH := 640
## Its tallest height.
const MAX_HEIGHT := 480
## Space kept above and below it on short canvases.
const MARGIN := 48
## The width of an action's name in a KEYS row.
const NAME_WIDTH := 132
## Pixels one Up or Down scrolls (a body line).
const LINE := 15
## The close button's side (UI_DESIGN 4.7: the window frame's WindowCloseButton, 12×12).
const CLOSE_SIZE := 12
## The groups placed in the left column of KEYS (the rest go right).
const LEFT_GROUPS: Array[StringName] = [&"movement", &"actions", &"items"]
## The MOUSE tab: group title, then its sentences (UI_DESIGN 6.5, 6.6).
const MOUSE_TEXT: Array[Dictionary] = [
	{"title": "On the island", "lines": [
		"Left click: walk to a cell, attack a creature next to you, open a chest, or travel to a distant cell, "
				+ "creature or place and act on arrival (a trader opens for 1 turn; a dialog opens free).",
		"Shift + left click: travel without acting (next to a creature, onto a pile, beside a place).",
		"Right click: the options of the cell, item, slot or row under the pointer.",
		"Hover: tooltips, the path preview and what a click would do.",
		"Click the minimap: travel there.",
	]},
	{"title": "Items and windows", "lines": [
		"Drag: move items between the bag and the paperdoll, or to a trader's panel; drop an item on the map to drop "
				+ "it at your feet.",
		"Shift + drag a stack onto an empty slot: split it.",
		"Drag a skill or a usable item onto the hotbar to bind it; drag it off the bar to remove it.",
		"Double-click: use or equip an item; cast a skill from the Skills tab.",
		"Hold Shift over an item: compare it with what you wear.",
		"Drag a window by its title bar; click inside a window to give it the keyboard.",
	]},
	{"title": "Aiming", "lines": [
		"Click a target or a cell: cast. Click the same hotbar slot again: quick cast.",
		"Wheel while aiming: next or previous target. Right click or Esc: cancel.",
		"Esc or a right click also cancels a drag.",
	]},
]
## BE phase C5 (GDD §2 S9, §3, §4, §11, §13, §14): THE HUNT tab: the clock (what costs a turn, what is free), Lair
## Intel, dispositions, fountains, resting and the campfire, and the four ways a hunt ends.
const HUNT_TEXT: Array[Dictionary] = [
	{"title": "The clock", "lines": [
		"Every accepted action costs 1 turn of the corruption clock: a step, an attack, a cast, using or eating an item, "
				+ "equipping, dropping, picking up, opening a chest, a place's act, a wait or a round of rest.",
		"Free: refused actions, the windows, the World Map, tooltips, sorting the bag, the hotbar, your attribute "
				+ "points, dialogs, and buying and selling once a trader's stall is open. Real time never moves the clock.",
		"Every 200 turns (400 on Expert) a new stage begins and the boss grows stronger. Warnings come at 75 % and "
				+ "90 %.",
	]},
	{"title": "Lair Intel", "lines": [
		"The boss's lair is hidden. Clue sites, clue quests, rumors from traders and the boss's own structures "
				+ "raise Lair Intel from 0 to 3: first its region, then circles around its structures, then the lair "
				+ "itself. Press M: the World Map marks what you know in the boss's colour.",
	]},
	{"title": "Creatures", "lines": [
		"Hostile creatures hunt you once they notice you. Passive ones fight back if attacked; Timid ones flee if "
				+ "attacked and bite when cornered; Skittish ones bolt when you come close. Hover one to see what it can "
				+ "do to you; V inspects it.",
	]},
	{"title": "Fountains, rest and the camp", "lines": [
		"Fountains restore health and Energy or Mana in full and cleanse harmful conditions; then they cool down.",
		"Resting (Shift+R) refills Energy or Mana and costs turns. It heals only with Health Regen gear, or within 2 "
				+ "cells of the Hunter's Camp campfire (+2 % Max HP a round). Potions, food and fountains are faster.",
	]},
	{"title": "How a hunt ends", "lines": [
		"Victory: the boss dies, from any source. Ties go to the hunter.",
		"Death: your health reaches 0 and nothing saves you.",
		"Corruption: the clock fills before the boss falls.",
		"Abandoned: you give up the hunt from the Pause menu.",
	]},
]
## BE phase C5 (GDD §14.2 "Keyboard"): the World Map's own keys, listed on the KEYS tab: {name, keys}.
const MAP_KEYS: Array[Dictionary] = [
	{"name": "Move the map cursor", "keys": ["Arrows"]},
	{"name": "Zoom in · out", "keys": ["+", "-"]},
	{"name": "Cursor to you", "keys": ["Space"]},
	{"name": "Next · previous marker", "keys": ["Tab", "Shift+Tab"]},
	{"name": "Nearest of a category", "keys": ["H", "Q", "T", "F", "C", "R"]},
	{"name": "Toggle a category", "keys": ["Shift+H"]},
	{"name": "Travel to the cursor", "keys": ["Enter"]},
	{"name": "Travel without acting", "keys": ["Shift+Enter"]},
	{"name": "Clear the flag", "keys": ["Delete"]},
	{"name": "Close the map", "keys": ["M", "Esc"]},
]

var _tab: StringName = TAB_KEYS
var _tabs: TabBar
var _scroll: PixelScroll
var _keys_page: HBoxContainer
var _mouse_page: VBoxContainer
var _hunt_page: VBoxContainer
var _close_button: Button
var _closing: bool = false


func _init() -> void:
	theme_type_variation = &"WindowPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	# BE phase C5 (GDD §16.12, review change 4): Help is static: only the overlay arrives (DH's popup), tabs switch at
	# once and nothing inside springs; it never scales (an information panel).
	UiMotion.make_static(self)
	UiMotion.lock_scale(self)


func _ready() -> void:
	_close_button.icon = get_theme_icon(&"icon", &"WindowCloseButton") \
			if has_theme_icon(&"icon", &"WindowCloseButton") else UiGlyphs.texture(&"cross")
	_fit()
	get_viewport().size_changed.connect(_fit)
	minimum_size_changed.connect(_place)
	Settings.changed.connect(_on_setting_changed)
	rebuild_keys()
	show_tab(_tab)
	_place.call_deferred()
	_focus_tabs.call_deferred()


## Proposed: Instantiates the overlay on the Overlay's modal stack over ModalScrimDark, centred on the canvas (UI_DESIGN
## 4.24; not in the Overlay's modal region, which is the map area in a run and too narrow at 800×450).
static func open_modal() -> HelpOverlay:
	var help := (load(SCENE_PATH) as PackedScene).instantiate() as HelpOverlay
	Overlay.push_modal(help, &"ModalScrimDark", false)
	# BE phase C5 (GDD §16.12 S19): the overlay rises in as DH's popup; its pages are static.
	MenuMotion.popup_rise(help)
	return help


## Addition (milestone 21 step 2): stage 2 of the overlay's staged opening. BE phase C5 (review change 4): Help is
## static, so nothing inside is staged.
func opening_sections() -> Array:
	return []


## Addition: the title bar's close button (tests; a click closes the overlay, the mouse path of DECISIONS U1).
func close_button() -> Button:
	return _close_button


## Proposed: Shows [param tab] (TAB_*).
func show_tab(tab: StringName) -> void:
	_tab = tab if TABS.has(tab) else TAB_KEYS
	_tabs.set_block_signals(true)
	_tabs.current_tab = TABS.find(_tab)
	_tabs.set_block_signals(false)
	_keys_page.visible = _tab == TAB_KEYS
	_mouse_page.visible = _tab == TAB_MOUSE
	_hunt_page.visible = _tab == TAB_HUNT
	# BE phase C5 (GDD §16.12, review change 4): the page switches at once (DD slid it in from the tab's side).
	_scroll.scroll_vertical = 0


## Addition: the tab shown.
func current_tab() -> StringName:
	return _tab


## Proposed: Its keys (the Overlay routes the top modal's input here): Esc, F1 and ? close; Left/Right and Ctrl+Tab
## switch tabs; Up/Down and Page Up/Down scroll. True when the event was used.
func handle_input(event: InputEvent) -> bool:
	if _closing or not (event is InputEventKey) or not event.is_pressed():
		return false
	var key_event := event as InputEventKey
	var code := InputCatalog.key_of(key_event)
	if key_event.is_action_pressed(&"ui_cancel", false, true) or code == KEY_F1 \
			or (not key_event.echo and key_event.is_action_pressed(&"toggle_help", false, true)):
		if not key_event.echo:
			close_overlay()
		return true
	if key_event.is_action_pressed(&"next_tab", false, true) or key_event.is_action_pressed(&"prev_tab", false, true) \
			or key_event.is_action_pressed(&"ui_left", false, true) \
			or key_event.is_action_pressed(&"ui_right", false, true):
		if not key_event.echo:
			var back := key_event.is_action_pressed(&"prev_tab", false, true) \
					or key_event.is_action_pressed(&"ui_left", false, true)
			var index := posmod(TABS.find(_tab) + (-1 if back else 1), TABS.size())
			show_tab(TABS[index])
			Audio.play(&"ui_tab")
		return true
	if key_event.is_action_pressed(&"ui_up", true, true):
		_scroll.scroll_vertical -= LINE
		return true
	if key_event.is_action_pressed(&"ui_down", true, true):
		_scroll.scroll_vertical += LINE
		return true
	if code == KEY_PAGEUP or code == KEY_PAGEDOWN:
		var page := maxi(LINE, int(_scroll.size.y) - LINE)
		_scroll.scroll_vertical += page if code == KEY_PAGEDOWN else -page
		return true
	return false


## Proposed: Pops the overlay and emits closed.
func close_overlay() -> void:
	if _closing:
		return
	_closing = true
	Overlay.pop_modal(self)
	closed.emit()
	queue_free()


## Addition: rebuilds the KEYS tab from the live InputMap (after a rebind).
func rebuild_keys() -> void:
	for column: Node in _keys_page.get_children():
		_keys_page.remove_child(column)
		column.queue_free()
	var left := _column()
	var right := _column()
	_keys_page.add_child(left)
	_keys_page.add_child(right)
	for group: Dictionary in InputCatalog.GROUPS:
		var target := left if LEFT_GROUPS.has(group["id"]) else right
		target.add_child(MenuScreen.make_label(str(group["title"]).to_upper(), &"SectionHeader"))
		if group["id"] == &"hotbar":
			_add_range_row(target, "Cast hotbar slots 1-9", "hotbar_")
			_add_range_row(target, "Put on hotbar slots 1-9", "assign_")
		else:
			for action: StringName in InputCatalog.group_actions(group):
				_add_row(target, InputCatalog.name_of(action), _labels_of(action))
		if group["id"] == &"movement":
			target.add_child(MenuScreen.make_label("Run: Shift or Ctrl + a move key.", &"MutedLabel"))
		elif group["id"] == &"targeting":
			_add_row(target, "Cancel, close, menu", PackedStringArray(["Esc"]))
		target.add_child(_gap(6))
	# BE phase C5 (GDD §14.2): the World Map's own keys (it is a modal: the world's keys do not apply in it).
	right.add_child(MenuScreen.make_label("WORLD MAP", &"SectionHeader"))
	for entry: Dictionary in MAP_KEYS:
		_add_row(right, str(entry["name"]), PackedStringArray(entry["keys"]))


## Addition: the KEYS rows as text, "name: key key" (tests: the help reads the live bindings).
func key_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for column: Node in _keys_page.get_children():
		for row: Node in column.get_children():
			if not (row is HBoxContainer):
				continue
			var parts := PackedStringArray()
			for child: Node in row.get_children():
				if child is Label:
					parts.append((child as Label).text)
			if parts.size() > 0:
				out.append(parts[0] + ": " + " ".join(parts.slice(1)))
	return out


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	var stack := VBoxContainer.new()
	stack.theme_type_variation = &"StackColumn"
	add_child(stack)
	var bar := PanelContainer.new()
	bar.theme_type_variation = &"WindowTitleBarFocused"
	stack.add_child(bar)
	var title_row := HBoxContainer.new()
	title_row.theme_type_variation = &"GapRow"
	bar.add_child(title_row)
	var title := MenuScreen.make_label("Help and controls", &"WindowTitleLabelFocused")
	title.uppercase = true
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	title_row.add_child(KeyCap.new("F1"))
	# The window frame's close button (UI_DESIGN 4.7), so a mouse-only player can leave (DECISIONS U1).
	_close_button = Button.new()
	_close_button.theme_type_variation = &"WindowCloseButton"
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.custom_minimum_size = Vector2(CLOSE_SIZE, CLOSE_SIZE)
	_close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_close_button.pressed.connect(close_overlay)
	title_row.add_child(_close_button)
	var body := MarginContainer.new()
	body.theme_type_variation = &"WindowBody"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(body)
	var column := VBoxContainer.new()
	column.theme_type_variation = &"GapColumn"
	body.add_child(column)
	_tabs = TabBar.new()
	_tabs.theme_type_variation = &"WindowTabsFocused"
	_tabs.focus_mode = Control.FOCUS_ALL
	_tabs.clip_tabs = false
	_tabs.add_tab("KEYS")
	_tabs.add_tab("MOUSE")
	_tabs.add_tab("THE HUNT")
	_tabs.tab_changed.connect(_on_tab_changed)
	column.add_child(_tabs)
	_scroll = PixelScroll.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_scroll)
	var pages := VBoxContainer.new()
	pages.theme_type_variation = &"StackColumn"
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(pages)
	_keys_page = HBoxContainer.new()
	_keys_page.theme_type_variation = &"ButtonRow"
	_keys_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_child(_keys_page)
	_mouse_page = VBoxContainer.new()
	_mouse_page.theme_type_variation = &"StackColumn"
	_mouse_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_child(_mouse_page)
	for group: Dictionary in MOUSE_TEXT:
		_mouse_page.add_child(MenuScreen.make_label(str(group["title"]).to_upper(), &"SectionHeader"))
		for text: String in group["lines"]:
			_mouse_page.add_child(_sentence(text, &"BodyLabel"))
		_mouse_page.add_child(_gap(6))
	_hunt_page = VBoxContainer.new()
	_hunt_page.theme_type_variation = &"StackColumn"
	_hunt_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hunt_page.visible = false
	pages.add_child(_hunt_page)
	for group: Dictionary in HUNT_TEXT:
		_hunt_page.add_child(MenuScreen.make_label(str(group["title"]).to_upper(), &"SectionHeader"))
		for text: String in group["lines"]:
			_hunt_page.add_child(_sentence(text, &"BodyLabel"))
		_hunt_page.add_child(_gap(6))
	var footer := HBoxContainer.new()
	footer.theme_type_variation = &"GapRow"
	column.add_child(footer)
	var rebind := MenuScreen.make_label("Rebind in Settings > Controls", &"MicroLabel")
	rebind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(rebind)
	footer.add_child(MenuScreen.make_label("Esc or F1 closes", &"MicroLabel"))


func _column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return column


func _add_row(column: VBoxContainer, text: String, keys: PackedStringArray) -> void:
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size = Vector2(0, LINE)
	var name_label := MenuScreen.make_label(text, &"BodyLabel")
	name_label.custom_minimum_size = Vector2(NAME_WIDTH, LINE)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_label)
	if keys.is_empty():
		var none := MenuScreen.make_label("-", &"DimLabel")
		row.add_child(none)
	for key_text: String in keys:
		if key_text == UiFormat.ELLIPSIS:
			var dots := MenuScreen.make_label(key_text, &"MutedLabel")
			dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(dots)
			continue
		var cap := KeyCap.new(key_text)
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(cap)
	column.add_child(row)


## One row for nine numbered actions: the first slot's key, "…", the last slot's key.
func _add_range_row(column: VBoxContainer, text: String, prefix: String) -> void:
	var first := UiFormat.action_text(StringName(prefix + "1"))
	var last := UiFormat.action_text(StringName(prefix + "9"))
	var keys := PackedStringArray()
	if not first.is_empty():
		keys.append(first)
	if not last.is_empty():
		if not keys.is_empty():
			keys.append(UiFormat.ELLIPSIS)
		keys.append(last)
	_add_row(column, text, keys)


func _labels_of(action: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	if not InputMap.has_action(action):
		return out
	for event: InputEvent in InputMap.action_get_events(action):
		var text := UiFormat.event_text(event)
		if not text.is_empty():
			out.append(text)
	return out


func _sentence(text: String, variation: StringName) -> Label:
	var label := MenuScreen.make_label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH - 40, 0)
	return label


func _gap(height: int) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


func _fit() -> void:
	if not is_inside_tree():
		return
	var canvas := get_viewport_rect().size
	custom_minimum_size = Vector2(WIDTH, mini(int(canvas.y) - MARGIN, MAX_HEIGHT))
	_place()


## Sizes the overlay to its minimum and centres it on the canvas (whole pixels).
func _place() -> void:
	if not is_inside_tree() or _closing:
		return
	reset_size()
	position = ((get_viewport_rect().size - size) / 2.0).floor()


func _focus_tabs() -> void:
	if is_inside_tree() and Overlay.top_modal() == self:
		_tabs.grab_focus()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or Overlay.top_modal() != self:
		return
	var viewport := get_viewport()
	if handle_input(event):
		viewport.set_input_as_handled()


func _on_tab_changed(index: int) -> void:
	var tab := TABS[clampi(index, 0, TABS.size() - 1)]
	if tab != _tab:
		Audio.play(&"ui_tab")
	show_tab(tab)


func _on_setting_changed(key: StringName) -> void:
	if String(key).begins_with(Settings.CONTROLS_SECTION) and is_inside_tree():
		rebuild_keys()
