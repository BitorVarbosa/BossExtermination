class_name SettingsScreen
extends MenuScreen
## The settings screen (UI_DESIGN 4.6, 6.10, 32.8; DECISIONS U1, T3, JU17): the Video, Audio, Interface, Gameplay and
## Controls tabs over the Settings autoload's keys, applied at once and stored per device, with the keep-display
## countdown, inline reasons for disabled values, the rebinding table and the volume sliders (a test cue on the
## slider's bus when one is let go). Reached from the main menu and, as a modal over ModalScrimDark, from the
## escape menu (open_modal). Scene: scenes/menu/settings_screen.tscn.
##
## Layout: title at (M, 16), the SettingsTabs bar at (M, 60), a PixelScroll (M, 84, W − 2M, H − 132) of 21-px rows
## (SettingRow), the footer at H − 37 with the key hints, [Reset this tab] and [Back Esc]; on canvases wider than 960
## the block keeps its 864 px and is centred (2.3, 3.10). The rows span the canvas height, so the screen takes no y
## offset on tall canvases. Keys: Up/Down rows, Left/Right change, Enter toggles or
## activates, Ctrl+Tab / Ctrl+Shift+Tab switch tabs (Left/Right too on the tab bar), Esc goes back. Focus order: tab
## bar, rows top to bottom, Reset this tab, Back. A change of window mode or UI scale (Reset this tab included) asks
## "Keep this display setting?" and reverts after 10 s unless kept. The UI scale row (Auto's factor, the disabled
## factors, the canvas) follows the window whenever it or the factor changes. In a run the screen draws the menu's
## void background over the scrim, so the escape menu and the HUD under it never show through its rows.
##
## BE phase C5 (GDD §2 S8, §15.8, §16.12, review change 4): BE's rows (Creature plates, Quest tracker, Stop for
## discoveries, Auto-pickup, Confirm long rests); DD's Dungeon light and Confirm descending retired. The screen is
## static (UiMotion.make_static): it arrives with the Main Menu's panel swap or rises as a popup over a hunt, and nothing
## inside springs or slides; tabs switch at once.

## Proposed: The screen was left (Back, Esc).
signal closed

## Proposed: The screen's scene (open_modal instantiates it).
const SCENE_PATH := "res://scenes/menu/settings_screen.tscn"

## Proposed: The Video tab.
const TAB_VIDEO := &"video"

## Addition (milestone 20, UI_DESIGN 32.8): the Audio tab.
const TAB_AUDIO := &"audio"

## Proposed: The Interface tab.
const TAB_INTERFACE := &"interface"

## Proposed: The Gameplay tab.
const TAB_GAMEPLAY := &"gameplay"

## Proposed: The Controls tab.
const TAB_CONTROLS := &"controls"

## The tabs in order.
const TABS: Array[StringName] = [TAB_VIDEO, TAB_AUDIO, TAB_INTERFACE, TAB_GAMEPLAY, TAB_CONTROLS]
## Seconds before a display change reverts by itself.
const KEEP_SECONDS := 10
## The footer's key hints.
const KEY_HINTS := "UP/DOWN ROW · LEFT/RIGHT CHANGE · ENTER TOGGLE"
## The footer's key hints on the Controls tab.
const CONTROLS_HINTS := "ARROWS MOVE · ENTER CAPTURES A KEY · BACKSPACE CLEARS · ESC CANCELS"
## The UI scale factors offered (UI_DESIGN 4.6: Auto, ×1 to ×4; larger windows may offer more).
const SCALE_CHOICES := 4
## The Settings script (the autoload has no class_name).
const SettingsScript := preload("res://scripts/game/settings.gd")
## The DisplayScale script (its static factor rules).
const DisplayScaleScript := preload("res://scripts/game/display_scale.gd")
## Addition: the cue a volume slider plays when let go, on the bus it sets (ARCHITECTURE §39.2).
const TEST_CUES := {
	SettingsScript.AUDIO_MASTER: &"ui_confirm",
	SettingsScript.AUDIO_EFFECTS: &"ui_coin",
	SettingsScript.AUDIO_INTERFACE: &"ui_click",
}

## Addition: the settings this screen edits (the Settings autoload; a test may give its own instance before the screen
## enters the tree).
var settings: SettingsScript = null

var _modal: bool = false
var _tab: StringName = TAB_VIDEO
var _title: Label
var _tabs: TabBar
var _tab_hint: Label
var _scroll: PixelScroll
var _rows_box: VBoxContainer
var _rows: Array[SettingRow] = []
var _extras: Dictionary = {}
var _controls: ControlsPanel
var _hints: Label
var _reset: PixelButton
var _back: PixelButton
var _keep_dialog: GameDialog = null
var _keep_timer: Timer
var _keep_left: int = 0
var _revert_values: Dictionary = {}
var _refocus_key: StringName = &""
var _backdrop: ColorRect = null
var _scale_refresh_queued: bool = false


func _init() -> void:
	super()
	_build()
	# BE phase C5 (GDD §16.12, review change 4): Settings is static: only the screen arrives (the panel swap from the
	# Main Menu, the popup over a hunt); nothing inside springs, tabs switch at once, rows are not staged.
	UiMotion.make_static(self)


func _ready() -> void:
	if settings == null:
		settings = Settings
	_controls.settings = settings
	settings.changed.connect(_on_setting_changed)
	get_tree().root.size_changed.connect(_queue_scale_refresh)
	DisplayScale.scale_changed.connect(_on_scale_changed)
	_keep_timer = Timer.new()
	_keep_timer.wait_time = 1.0
	_keep_timer.timeout.connect(_on_keep_tick)
	add_child(_keep_timer)
	if _rows.is_empty():
		show_tab(_tab)


## Proposed: Instantiates the screen on the Overlay's modal stack over ModalScrimDark (in a run); closed fires when it
## closes. An opaque backdrop in the menu's void colour fills the canvas under its rows (the escape menu stays open
## under it).
static func open_modal() -> SettingsScreen:
	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as SettingsScreen
	screen._modal = true
	screen._add_backdrop()
	Overlay.push_modal(screen, &"ModalScrimDark", false)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.on_shown({})
	# BE phase C5 (GDD §16.12 S19): the modal rises in as DH's popup (no scale); its contents are static.
	MenuMotion.popup_rise(screen)
	return screen


func on_shown(data: Dictionary) -> void:
	var tab: StringName = data.get("tab", _tab)
	show_tab(tab)
	super(data)


func on_hidden() -> void:
	if _controls.is_capturing():
		_controls.cancel_capture()
	super()


func default_focus() -> Control:
	return _tabs


func handle_cancel() -> bool:
	if _controls.is_capturing():
		_controls.cancel_capture()
		return true
	go_back()
	return true


func handle_key(event: InputEventKey) -> bool:
	return _tab_key(event)


## Proposed: Shows [param tab] (TAB_*).
func show_tab(tab: StringName) -> void:
	if not TABS.has(tab):
		tab = TAB_VIDEO
	if _controls.is_capturing():
		_controls.cancel_capture()
	var previous_tab := _tab
	_tab = tab
	_tabs.set_block_signals(true)
	_tabs.current_tab = TABS.find(tab)
	_tabs.set_block_signals(false)
	for row: SettingRow in _rows:
		_rows_box.remove_child(row)
		row.queue_free()
	for extra: Control in _extras.values():
		if is_instance_valid(extra):
			extra.get_parent().remove_child(extra)
			extra.queue_free()
	_rows.clear()
	_extras.clear()
	_controls.visible = tab == TAB_CONTROLS
	_hints.text = CONTROLS_HINTS if tab == TAB_CONTROLS else KEY_HINTS
	match tab:
		TAB_VIDEO:
			_build_video()
		TAB_AUDIO:
			_build_audio()
		TAB_INTERFACE:
			_build_interface()
		TAB_GAMEPLAY:
			_build_gameplay()
		TAB_CONTROLS:
			_controls.refresh()
	_align_labels()
	refresh_values()
	_link_focus()
	_scroll.scroll_vertical = 0
	layout()
	# BE phase C5 (GDD §16.12, review change 4): tabs switch pages instantly (DD slid the page in from the tab's side).
	if previous_tab != tab:
		_scroll.scroll_vertical = 0


## Addition: the tab shown.
func current_tab() -> StringName:
	return _tab


## Proposed: Whether the screen is shown as a modal (in a run).
func is_modal() -> bool:
	return _modal


## Proposed: Its keys while it is a modal (the Overlay routes the top modal's input here): a capture of the Controls tab
## first, then Esc (back), Ctrl+Tab and Ctrl+Shift+Tab. True when the event was used.
func handle_input(event: InputEvent) -> bool:
	if _controls.is_capturing():
		return _controls.handle_input(event)
	if not (event is InputEventKey) or not event.is_pressed():
		return false
	var key_event := event as InputEventKey
	if key_event.is_action_pressed(&"ui_cancel", false, true):
		handle_cancel()
		return true
	return _tab_key(key_event)


## Addition: the rows of the shown tab (tests).
func rows() -> Array[SettingRow]:
	return _rows.duplicate()


## Addition: the row editing [param key], or null.
func row_for(key: StringName) -> SettingRow:
	for row: SettingRow in _rows:
		if row.key == key:
			return row
	return null


## Addition: the Controls tab's panel.
func controls_panel() -> ControlsPanel:
	return _controls


## Addition: the tab bar.
func tab_bar() -> TabBar:
	return _tabs


## Addition: the [Reset this tab] button.
func reset_button() -> PixelButton:
	return _reset


## Addition: the [Back] button.
func back_button() -> PixelButton:
	return _back


## Addition: the keep-display dialog while it is open.
func keep_dialog() -> GameDialog:
	return _keep_dialog if is_instance_valid(_keep_dialog) else null


## Addition: the opaque backdrop of the in-run modal (null in the menu, where the canvas shows the void colour).
func backdrop() -> ColorRect:
	return _backdrop


## Addition: the scroll area of the rows and the Controls table (tests: a focused row or cell lies inside it).
func scroll_area() -> PixelScroll:
	return _scroll


## Addition: re-reads every shown row from Settings (and the UI scale's options and notes from the window).
func refresh_values() -> void:
	if settings == null or not is_instance_valid(settings) or is_queued_for_deletion():
		return
	for row: SettingRow in _rows:
		if row.key == &"":
			continue
		if row.key == SettingsScript.UI_SCALE:
			row.set_options(_scale_options())
		row.set_value(settings.get_value(row.key))
		if row.key == SettingsScript.UI_SCALE:
			row.set_note(_scale_note())


## Addition: back to where the screen came from: the home screen (focus on Settings), or, as a modal, closed.
func go_back() -> void:
	if _modal:
		close_modal()
		return
	closed.emit()
	if main_menu != null:
		main_menu.show_screen(MainMenu.SCREEN_HOME, {"focus": HomeScreen.BUTTON_SETTINGS})


## Addition: closes the modal screen (Back, Esc in a run): pops it from the Overlay and emits closed.
func close_modal() -> void:
	if not _modal:
		return
	if is_instance_valid(_keep_dialog):
		return
	_modal = false
	Overlay.pop_modal(self)
	closed.emit()
	queue_free()


## Addition: restores the shown tab's settings to their defaults (the Controls tab: every binding). When that changes the
## window mode or the UI scale, the keep-display dialog asks as for any display change; Revert restores both.
func reset_tab() -> void:
	if _tab == TAB_CONTROLS:
		_controls.reset_all()
		Overlay.toast("Controls reset to their defaults.", &"system")
		return
	var changed_display: Dictionary = {}
	for row: SettingRow in _rows:
		if row.key == &"":
			continue
		var before: Variant = settings.get_value(row.key)
		settings.set_value(row.key, null)
		if _is_display_key(row.key) and not _same_value(settings.get_value(row.key), before):
			changed_display[row.key] = before
	refresh_values()
	Overlay.toast("%s settings reset to their defaults." % String(_tab).capitalize(), &"system")
	if not changed_display.is_empty():
		_queue_scale_refresh()
		_confirm_display(changed_display, &"")


func layout() -> void:
	if _title == null or size.x <= 0.0:
		return
	var block := content_block()
	var bx := block.x
	var right := bx + block.y
	MenuScreen.place(_title, Vector2(bx, 16), _title.get_combined_minimum_size())
	var bar := _tabs.get_combined_minimum_size()
	MenuScreen.place(_tabs, Vector2(bx, 60), Vector2(bar.x, 20))
	var hint := _tab_hint.get_combined_minimum_size()
	MenuScreen.place(_tab_hint, Vector2(right - hint.x, 64), hint)
	MenuScreen.place(_scroll, Vector2(bx, 84), Vector2(block.y, maxf(21.0, size.y - 132)))
	var footer := size.y - 37
	MenuScreen.place(_hints, Vector2(bx, footer + 4), _hints.get_combined_minimum_size())
	var back := _back.get_combined_minimum_size()
	MenuScreen.place(_back, Vector2(right - back.x, footer), Vector2(back.x, 21))
	var reset := _reset.get_combined_minimum_size()
	MenuScreen.place(_reset, Vector2(right - back.x - 8 - reset.x, footer), Vector2(reset.x, 21))
	if _backdrop != null:
		MenuScreen.place(_backdrop, Vector2.ZERO, size)
	_queue_scale_refresh()


## The footer (H − 37: the key hints, Reset this tab, Back): in the menu, toasts stay above it.
func bottom_row_top() -> float:
	var row: Array[Control] = [_hints, _reset, _back]
	return row_top(row)


## BE phase C5 (GDD §16.12, review change 4): Settings is static, so it has no staged opening: only the screen arrives
## (the MainMenu's panel swap, the popup over a hunt).
func opening_frame() -> Array:
	return []


## BE phase C5: nothing inside is staged.
func opening_sections() -> Array:
	return []


## BE phase C5: nothing inside is staged.
func opening_bottom() -> Array:
	return []


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _modal:
		if Overlay.top_modal() != self:
			return
		var viewport := get_viewport()
		if handle_input(event):
			viewport.set_input_as_handled()
		return
	# In the menu: Ctrl+Tab is read before the GUI's focus keys could see the Tab.
	if Overlay.has_modal() or not (event is InputEventKey) or _controls.is_capturing():
		return
	if _tab_key(event as InputEventKey):
		get_viewport().set_input_as_handled()


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_title = MenuScreen.make_label("SETTINGS", &"TitleLabel")
	add_child(_title)
	_tabs = TabBar.new()
	_tabs.theme_type_variation = &"SettingsTabs"
	_tabs.focus_mode = Control.FOCUS_ALL
	_tabs.clip_tabs = false
	for tab: StringName in TABS:
		_tabs.add_tab(String(tab).to_upper())
	_tabs.tab_changed.connect(_on_tab_changed)
	_tabs.gui_input.connect(_on_tabs_input)
	add_child(_tabs)
	_tab_hint = MenuScreen.make_label("Ctrl+Tab: next tab", &"MicroLabel")
	add_child(_tab_hint)
	_scroll = PixelScroll.new()
	add_child(_scroll)
	var content := VBoxContainer.new()
	content.theme_type_variation = &"StackColumn"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(content)
	_rows_box = VBoxContainer.new()
	_rows_box.theme_type_variation = &"StackColumn"
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_rows_box)
	_controls = ControlsPanel.new()
	_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls.visible = false
	_controls.wants_in_view.connect(_on_control_wants_in_view)
	content.add_child(_controls)
	_hints = MenuScreen.make_label(KEY_HINTS, &"MicroLabel")
	add_child(_hints)
	_reset = MenuScreen.make_button("Reset this tab", &"ActionButton")
	_reset.confirmed.connect(reset_tab)
	add_child(_reset)
	_back = MenuScreen.make_button("Back", &"ActionButton", "Esc")
	_back.confirmed.connect(go_back)
	add_child(_back)


## The in-run modal's background: the menu's void colour (UiPalette.VOID, UI_DESIGN 9.1: the clear colour the menu
## screens stand on), opaque and taking the mouse, as the screen's first child. Without it the transparent screen drew
## its rows over the escape menu and the HUD seen through the 85 % scrim.
func _add_backdrop() -> void:
	if _backdrop != null:
		return
	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.color = UiPalette.VOID
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)
	move_child(_backdrop, 0)


func _choice(key: StringName, label: String, choices: Array[Dictionary], note: String = "") -> SettingRow:
	var row := SettingRow.new().setup_choice(key, label, choices)
	return _add_row(row, note)


func _toggle(key: StringName, label: String, note: String = "") -> SettingRow:
	var row := SettingRow.new().setup_toggle(key, label)
	return _add_row(row, note)


func _slider(key: StringName, label: String, note: String = "") -> SettingRow:
	var row := SettingRow.new().setup_slider(key, label, 0, 100, 10)
	row.value_committed.connect(_on_slider_committed.bind(row))
	return _add_row(row, note)


func _action(label: String, button_text: String, callback: Callable, note: String = "") -> SettingRow:
	var row := SettingRow.new().setup_action(label, button_text)
	row.activated.connect(callback)
	return _add_row(row, note)


func _add_row(row: SettingRow, note: String) -> SettingRow:
	row.set_note(note)
	if row.key != &"":
		row.value_changed.connect(_on_row_changed.bind(row))
	row.focus_entered.connect(_on_row_focused.bind(row))
	_rows_box.add_child(row)
	_rows.append(row)
	return row


func _build_video() -> void:
	_choice(SettingsScript.WINDOW_MODE, "Window mode", [
		{"value": SettingsScript.WINDOW_MAXIMIZED, "text": "Maximised"},
		{"value": SettingsScript.WINDOW_WINDOWED, "text": "Windowed"},
		{"value": SettingsScript.WINDOW_FULLSCREEN, "text": "Fullscreen (borderless)"},
		{"value": SettingsScript.WINDOW_EXCLUSIVE, "text": "Exclusive fullscreen"},
	] as Array[Dictionary])
	_choice(SettingsScript.UI_SCALE, "UI scale", _scale_options())
	_toggle(SettingsScript.VSYNC, "VSync")
	_choice(SettingsScript.MAX_FPS, "Frame rate cap", [
		{"value": 60, "text": "60"}, {"value": 120, "text": "120"}, {"value": 144, "text": "144"},
		{"value": SettingsScript.MAX_FPS_UNLIMITED, "text": "Unlimited"},
	] as Array[Dictionary])


func _build_audio() -> void:
	_slider(SettingsScript.AUDIO_MASTER, "Master volume")
	_slider(SettingsScript.AUDIO_EFFECTS, "Effects volume", "hits, spells, steps and pickups")
	_slider(SettingsScript.AUDIO_INTERFACE, "Interface volume", "clicks, windows and menus")
	# Milestone 20 step 7 (UI_DESIGN 32.8): the music is its own test (it plays on as the slider moves); letting go of
	# the Ambience slider lets the ambience be heard a moment, even under this menu (Audio.preview_ambience).
	_slider(SettingsScript.AUDIO_MUSIC, "Music volume", "the music and the jingles; 0 % plays none")
	_slider(SettingsScript.AUDIO_AMBIENCE, "Ambience volume", "wind, birds and water on the island")
	_toggle(SettingsScript.AUDIO_MUTE_BACKGROUND, "Mute in background", "silent while the game's window is not active")


func _build_interface() -> void:
	_choice(SettingsScript.TOOLTIP_DELAY, "Tooltip delay", [
		{"value": SettingsScript.TOOLTIP_SHORT, "text": "Short 0.20 s"},
		{"value": SettingsScript.TOOLTIP_NORMAL, "text": "Normal 0.40 s"},
		{"value": SettingsScript.TOOLTIP_LONG, "text": "Long 0.80 s"},
	] as Array[Dictionary])
	var tips := _toggle(SettingsScript.SHOW_TIPS, "Show tips", "one-time hints during play")
	var reset_tips := MenuScreen.make_button("Reset tips", &"ActionButton")
	reset_tips.confirmed.connect(_on_reset_tips)
	tips.add_child(reset_tips)
	_extras[&"reset_tips"] = reset_tips
	_toggle(SettingsScript.CURSOR_HINTS, "Cursor hints", "the hint chip; the cursor still changes")
	_toggle(SettingsScript.PATH_PREVIEW, "Path preview on hover", "the travel path under the pointer")
	_choice(SettingsScript.ENEMY_BARS, "Enemy health bars", [
		{"value": SettingsScript.ENEMY_BARS_DAMAGED, "text": "When damaged"},
		{"value": SettingsScript.ENEMY_BARS_ALWAYS, "text": "Always"},
	] as Array[Dictionary], "always shown while aiming")
	_toggle(SettingsScript.DAMAGE_NUMBERS, "Floating combat text",
			"numbers off; IMMUNE, WARDED, BLOCKED stay")
	_toggle(SettingsScript.THREAT_PREVIEW, "Threat preview", "threat chips, the HP threat ghost, arrow numbers")
	# BE phase C5 (GDD §15.8, §17.3, §15.3): the creatures' plates and the objective tracker.
	_choice(SettingsScript.CREATURE_PLATES, "Creature plates", [
		{"value": SettingsScript.PLATES_ON, "text": "On"},
		{"value": SettingsScript.PLATES_THREATS, "text": "Threats only"},
		{"value": SettingsScript.PLATES_OFF, "text": "Off"},
	] as Array[Dictionary], "the coloured rings under creatures")
	_toggle(SettingsScript.QUEST_TRACKER, "Quest tracker", "the Hunt and quest rows at the map's top left")
	_toggle(SettingsScript.MOVE_HIGHLIGHTS, "Move highlights", "marks the cells around the hero")
	_toggle(SettingsScript.SHOW_GRID, "Tile grid", "draws the cell grid on the floor")
	_choice(SettingsScript.SCREEN_SHAKE, "Screen shake", [
		{"value": SettingsScript.SCREEN_SHAKE_OFF, "text": "Off"},
		{"value": SettingsScript.SCREEN_SHAKE_GENTLE, "text": "Gentle"},
		{"value": SettingsScript.SCREEN_SHAKE_FULL, "text": "Full"},
	] as Array[Dictionary], "the camera shakes on heavy hits")
	_choice(SettingsScript.PARTICLES, "Particles", [
		{"value": SettingsScript.PARTICLES_OFF, "text": "Off"},
		{"value": SettingsScript.PARTICLES_REDUCED, "text": "Reduced"},
		{"value": SettingsScript.PARTICLES_FULL, "text": "Full"},
	] as Array[Dictionary], "sparks, blood, coins flying to the sidebar")
	# Milestone 21 step 4 (DECISIONS MJ5, MJ11; UI_DESIGN 33.5, 33.9): the blood, after Particles.
	_choice(SettingsScript.BLOOD, "Blood", [
		{"value": SettingsScript.BLOOD_OFF, "text": "Off"},
		{"value": SettingsScript.BLOOD_LIGHT, "text": "Light"},
		{"value": SettingsScript.BLOOD_FULL, "text": "Full"},
	] as Array[Dictionary], "spray and stains; Light: a pool per corpse")
	# Milestone 21 step 1 (DECISIONS MJ11; UI_DESIGN 33.9): the UI's motion. BE phase C5: Dungeon light is retired
	# (GDD §15.8), so it follows Blood.
	_choice(SettingsScript.MOTION, "Interface motion", [
		{"value": SettingsScript.MOTION_OFF, "text": "Off"},
		{"value": SettingsScript.MOTION_CALM, "text": "Calm"},
		{"value": SettingsScript.MOTION_FULL, "text": "Full"},
	] as Array[Dictionary], "windows, springs and hovers; Calm never overshoots")
	_toggle(SettingsScript.REDUCE_FLASHING, "Reduce flashing", "no white flashes; pulses and blinks held still")
	_toggle(SettingsScript.RARITY_PIPS, "Rarity pips on slots", "1-5 pips on item slots (colour-blind help)")
	_toggle(SettingsScript.FRAME_HERO, "Keep the hero visible beside windows", "camera framing")
	_action("Window layout", "Reset positions", _on_reset_positions, "forgets dragged window positions")


func _build_gameplay() -> void:
	_choice(SettingsScript.ANIMATION_SPEED, "Animation speed", [
		{"value": SettingsScript.ANIMATION_NORMAL, "text": "Normal (×1)"},
		{"value": SettingsScript.ANIMATION_FAST, "text": "Fast (×1.5)"},
		{"value": SettingsScript.ANIMATION_INSTANT, "text": "Instant"},
	] as Array[Dictionary], "Instant still shows numbers and log lines")
	_toggle(SettingsScript.HIT_PAUSE, "Hit pause", "the picture holds a moment when a blow lands")
	_toggle(SettingsScript.WALK_STOPS, "Stop walking when an enemy appears", "travel always stops")
	_toggle(SettingsScript.TRAVEL_ITEM_STOP, "Stop for discoveries", "items, places and regions stop travel")
	_toggle(SettingsScript.TRAVEL_CONFIRM, "Travel needs a second click", "the first click previews the path")
	# BE phase C5 (GDD §9.14, §4.6, §15.8): Auto-pickup and Confirm long rests; Confirm descending is retired.
	_choice(SettingsScript.AUTO_PICKUP, "Auto-pickup", [
		{"value": SettingsScript.AUTO_PICKUP_ALL, "text": "All"},
		{"value": SettingsScript.AUTO_PICKUP_SKIP_COMMON, "text": "Skip Common gear"},
		{"value": SettingsScript.AUTO_PICKUP_OFF, "text": "Off"},
	] as Array[Dictionary], "what a step onto a pile picks up")
	_toggle(SettingsScript.CONFIRM_LONG_RESTS, "Confirm long rests", "a rest of more than 30 turns asks first")
	_toggle(SettingsScript.CONFIRM_DROP_RARE, "Confirm dropping Rare or better items")
	_toggle(SettingsScript.QUICK_CAST, "Quick cast", "the aimed skill's key again casts it")


## Every row of the tab gets the same label column: 220 px, wider when a label needs it.
func _align_labels() -> void:
	var widest := SettingRow.LABEL_WIDTH
	for row: SettingRow in _rows:
		var font := row.get_theme_font(&"font", &"BodyLabel")
		var font_size := row.get_theme_font_size(&"font_size", &"BodyLabel")
		if font != null:
			widest = maxi(widest, ceili(font.get_string_size(row.shown_label(), HORIZONTAL_ALIGNMENT_LEFT, -1,
					font_size).x) + 18)
	for row: SettingRow in _rows:
		row.label_width = widest
	var reset_tips := _extras.get(&"reset_tips") as PixelButton
	if reset_tips != null:
		# [Reset tips] sits at the right end of the Show tips row's value column, clear of "On" and the note.
		var box := reset_tips.get_combined_minimum_size()
		reset_tips.position = Vector2(widest + SettingRow.VALUE_WIDTH - box.x, 0)
		reset_tips.size = Vector2(box.x, SettingRow.ROW_HEIGHT)


func _link_focus() -> void:
	var order: Array[Control] = [_tabs]
	if _tab == TAB_CONTROLS:
		order.append_array(_controls.focus_order())
	else:
		for row: SettingRow in _rows:
			order.append(row)
			if row.key == SettingsScript.SHOW_TIPS and _extras.has(&"reset_tips"):
				order.append(_extras[&"reset_tips"] as Control)
	order.append(_reset)
	order.append(_back)
	if _tab == TAB_CONTROLS:
		_link_controls(order)
		return
	for i in order.size():
		var node := order[i]
		var previous: Control = order[i - 1] if i > 0 else null
		var next: Control = order[i + 1] if i + 1 < order.size() else null
		node.focus_previous = node.get_path_to(previous) if previous != null else NodePath("")
		node.focus_next = node.get_path_to(next) if next != null else NodePath("")
		if node == _reset or node == _back:
			continue
		node.focus_neighbor_top = node.get_path_to(previous) if previous != null else node.get_path_to(node)
		node.focus_neighbor_bottom = node.get_path_to(next) if next != null else node.get_path_to(node)
		if node is SettingRow or node == _tabs:
			node.focus_neighbor_left = node.get_path_to(node)
			node.focus_neighbor_right = node.get_path_to(node)
	var last_row: Control = order[order.size() - 3]
	_reset.focus_neighbor_top = _reset.get_path_to(last_row)
	_back.focus_neighbor_top = _back.get_path_to(last_row)
	_reset.focus_neighbor_right = _reset.get_path_to(_back)
	_back.focus_neighbor_left = _back.get_path_to(_reset)
	_reset.focus_neighbor_bottom = _reset.get_path_to(_reset)
	_back.focus_neighbor_bottom = _back.get_path_to(_back)


## The Controls tab: a grid of key cells (the panel links the arrows inside it, column by column), the tab bar above
## and the footer below; a focused cell scrolls into view (_on_control_wants_in_view).
func _link_controls(order: Array[Control]) -> void:
	for i in order.size():
		var node := order[i]
		if i > 0:
			node.focus_previous = node.get_path_to(order[i - 1])
		if i + 1 < order.size():
			node.focus_next = node.get_path_to(order[i + 1])
	_controls.link_ends(_tabs, _reset)
	var first := _controls.first_focus()
	if first != null:
		_tabs.focus_neighbor_bottom = _tabs.get_path_to(first)
	_tabs.focus_neighbor_left = _tabs.get_path_to(_tabs)
	_tabs.focus_neighbor_right = _tabs.get_path_to(_tabs)
	_reset.focus_neighbor_top = _reset.get_path_to(_controls.reset_button())
	_back.focus_neighbor_top = _back.get_path_to(_controls.reset_button())
	_reset.focus_neighbor_right = _reset.get_path_to(_back)
	_back.focus_neighbor_left = _back.get_path_to(_reset)


# --- UI scale ------------------------------------------------------------------------------------------------------


func _window_size() -> Vector2i:
	return get_tree().root.size if is_inside_tree() else Vector2i(DisplayScaleScript.BASE_SIZE)


func _scale_options() -> Array[Dictionary]:
	var window := _window_size()
	var largest := DisplayScaleScript.max_factor_for(window)
	var auto := DisplayScaleScript.factor_for(window, 0)
	var out: Array[Dictionary] = [{"value": 0, "text": "Auto (×%d)" % auto}]
	for factor in range(1, maxi(SCALE_CHOICES, mini(largest, SettingsScript.MAX_UI_SCALE)) + 1):
		var reason := "too large for this window" if factor > largest else ""
		out.append({"value": factor, "text": "×%d" % factor, "disabled": reason})
	return out


func _scale_note() -> String:
	var canvas := get_viewport_rect().size if is_inside_tree() else Vector2(DisplayScaleScript.BASE_SIZE)
	var parts := PackedStringArray(["canvas %d × %d" % [int(canvas.x), int(canvas.y)]])
	var refused := PackedStringArray()
	for option: Dictionary in _scale_options():
		if not str(option.get("disabled", "")).is_empty():
			refused.append(str(option["text"]))
	if not refused.is_empty():
		parts.append("%s: too large for this window" % ", ".join(refused))
	return UiFormat.join(parts)


# --- Display changes -----------------------------------------------------------------------------------------------


## Asks to keep a display change: [param previous] maps each changed display key to its value before the change (a
## second change while the dialog is open restarts the countdown and keeps the oldest values); [param refocus] is the
## row focused again afterwards (&"" leaves the focus where the Overlay gives it back).
func _confirm_display(previous: Dictionary, refocus: StringName) -> void:
	for key: StringName in previous:
		if not _revert_values.has(key):
			_revert_values[key] = previous[key]
	_refocus_key = refocus
	if is_instance_valid(_keep_dialog):
		_keep_left = KEEP_SECONDS
		_keep_dialog.set_lines([{"text": _keep_line(), "tone": &""}] as Array[Dictionary])
		return
	_keep_left = KEEP_SECONDS
	var spec := DialogSpec.new("Keep this display setting?")
	spec.line(_keep_line())
	spec.button(&"revert", "Revert", DialogSpec.STYLE_ACTION, _revert_display, "Esc")
	spec.button(&"keep", "Keep", DialogSpec.STYLE_PRIMARY, _keep_display, "Enter")
	spec.cancelled_by(&"revert")
	spec.focused(&"keep")
	_keep_dialog = Overlay.dialog(spec)
	_keep_timer.start()


func _keep_line() -> String:
	return "Reverting in %d s." % _keep_left


func _on_keep_tick() -> void:
	if not is_instance_valid(_keep_dialog):
		_keep_timer.stop()
		return
	_keep_left -= 1
	if _keep_left <= 0:
		var dialog := _keep_dialog
		_keep_dialog = null
		dialog.close(&"timeout")
		_revert_display()
		return
	_keep_dialog.set_lines([{"text": _keep_line(), "tone": &""}] as Array[Dictionary])


func _keep_display() -> void:
	_keep_timer.stop()
	_keep_dialog = null
	_revert_values.clear()
	_refocus_row.call_deferred(_refocus_key)


func _revert_display() -> void:
	_keep_timer.stop()
	_keep_dialog = null
	if _revert_values.is_empty():
		return
	var values := _revert_values.duplicate()
	_revert_values.clear()
	for key: StringName in values:
		settings.set_value(key, values[key])
	refresh_values()
	_refocus_row.call_deferred(_refocus_key)


func _refocus_row(key: StringName) -> void:
	if key == &"" or not is_visible_in_tree() or Overlay.has_modal() and not _is_in_modal():
		return
	var row := row_for(key)
	if row != null:
		row.grab_focus()


# --- Events --------------------------------------------------------------------------------------------------------


func _tab_key(event: InputEventKey) -> bool:
	if event == null or not event.pressed or event.echo:
		return false
	if event.is_action_pressed(&"next_tab", false, true):
		_step_tab(1)
		return true
	if event.is_action_pressed(&"prev_tab", false, true):
		_step_tab(-1)
		return true
	return false


func _step_tab(direction: int) -> void:
	var index := posmod(TABS.find(_tab) + direction, TABS.size())
	show_tab(TABS[index])
	Audio.play(&"ui_tab")
	if is_visible_in_tree():
		_tabs.grab_focus()


func _on_tab_changed(index: int) -> void:
	if index >= 0 and index < TABS.size() and TABS[index] != _tab:
		show_tab(TABS[index])
		Audio.play(&"ui_tab")


func _on_tabs_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed(&"ui_left", false, true):
		_tabs.accept_event()
		_step_tab(-1)
	elif event.is_action_pressed(&"ui_right", false, true):
		_tabs.accept_event()
		_step_tab(1)


func _on_row_changed(new_value: Variant, row: SettingRow) -> void:
	var previous: Variant = settings.get_value(row.key)
	settings.set_value(row.key, new_value)
	match row.kind:
		SettingRow.KIND_SLIDER:
			Audio.play(&"ui_slider")
		SettingRow.KIND_TOGGLE:
			Audio.play(&"ui_toggle_on" if bool(new_value) else &"ui_toggle_off")
		_:
			Audio.play(&"ui_select")
	if _is_display_key(row.key):
		refresh_values.call_deferred()
		_confirm_display({row.key: previous}, row.key)


## A volume slider was let go: its bus plays a test cue at the new level.
func _on_slider_committed(row: SettingRow) -> void:
	var cue: StringName = TEST_CUES.get(row.key, &"")
	if cue != &"":
		Audio.play(cue)
	elif row.key == SettingsScript.AUDIO_AMBIENCE:
		Audio.preview_ambience()


func _on_row_focused(row: SettingRow) -> void:
	keep_in_view(_scroll, row)


func _on_control_wants_in_view(control: Control) -> void:
	if is_inside_tree():
		keep_in_view(_scroll, control)


static func _is_display_key(key: StringName) -> bool:
	return key == SettingsScript.WINDOW_MODE or key == SettingsScript.UI_SCALE


static func _same_value(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b


func _on_scale_changed(_factor: int) -> void:
	_queue_scale_refresh()


## Refreshes the UI scale row once, at the end of the frame (the window, the factor or the canvas changed: Auto's
## factor, the disabled factors and the canvas note follow, UI_DESIGN 4.6).
func _queue_scale_refresh() -> void:
	if _scale_refresh_queued or not is_inside_tree():
		return
	_scale_refresh_queued = true
	_refresh_scale_row.call_deferred()


func _refresh_scale_row() -> void:
	_scale_refresh_queued = false
	if settings == null or not is_instance_valid(settings) or is_queued_for_deletion() or not is_inside_tree():
		return
	var row := row_for(SettingsScript.UI_SCALE)
	if row == null:
		return
	row.set_options(_scale_options())
	row.set_value(settings.get_value(SettingsScript.UI_SCALE))
	row.set_note(_scale_note())


func _on_setting_changed(key: StringName) -> void:
	if not is_inside_tree():
		return
	if String(key).begins_with(SettingsScript.CONTROLS_SECTION):
		if _tab == TAB_CONTROLS and not _controls.is_capturing():
			_controls.refresh()
		return
	var row := row_for(key)
	if row != null:
		row.set_value(settings.get_value(key))


func _on_reset_tips() -> void:
	settings.reset_tips()
	Overlay.toast("Tips will show again.", &"system")


func _on_reset_positions() -> void:
	settings.reset_window_positions()
	Overlay.toast("Window positions reset.", &"system")
