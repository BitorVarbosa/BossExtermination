class_name HomeScreen
extends MenuScreen
## The Main Menu (GDD §2 S2, §15.9 screen 1, §16.2 S15 and S18, §16.12 "Main Menu"; phase C5; replaces BE phase A2's
## start screen): the title "BOSS EXTERMINATION" as text in Doto 900 at display size with DD's logo shine (MenuTitle),
## the buttons Play, Settings, Help and Quit, the version at the bottom right, over the night diorama of the Hunter's
## Camp (MenuCamp, drawn by the MainMenu behind every screen).
##
## Keys: Up/Down move the focus (it wraps), Enter activates; F1 = Help (MainMenu); S, H and Q are shortcuts. Quit closes
## the game without a confirmation: nothing can be lost here (GDD §2 S2). Esc does nothing, so a stray press never
## quits. Motion (S15, S18): the title's letters fly in one by one; the button column springs up from twice its height
## below after 0.15 s (DH 100 / 8.21) and each button from half the canvas below 0.10 s later (DH 70 / 6), with DH's
## hover springs and the firm press on every button. Only drawings move: the buttons work from the first frame.

## Button ids, for the focus a screen coming back asks for (show_screen data {"focus": id}).
const BUTTON_PLAY := &"play"
const BUTTON_SETTINGS := &"settings"
const BUTTON_HELP := &"help"
const BUTTON_QUIT := &"quit"
## DD's name of Play, kept for the screens that ask for it.
const BUTTON_START := BUTTON_PLAY
## The title's place (regular, compact y).
const TITLE_X := 64
const TITLE_Y := 96
const TITLE_Y_COMPACT := 40
## The buttons' column: its gap under the title, each button's size and the gap between them.
const BUTTONS_GAP := 36
const BUTTON_SIZE := Vector2(232, 30)
const BUTTON_GAP := 10
## S15: the column springs from twice its height below after this (s) on DH 100 / 8.21 ...
const PANEL_DELAY := 0.15
## ... and each button from half the canvas below this much later (s), on DH 70 / 6, this far apart (s).
const BUTTONS_DELAY := 0.10
const BUTTON_STAGGER := 0.05
## The key hints and the version line.
const KEY_HINTS := "UP / DOWN CHOOSE · ENTER SELECT · F1 HELP"
const VERSION_FALLBACK := "M3A PROTOTYPE"

var _title: MenuTitle
var _column: Control
var _buttons: Array[PixelButton] = []
var _play: PixelButton
var _settings: PixelButton
var _help: PixelButton
var _quit: PixelButton
var _hints: Label
var _version: Label
var _focus_next: StringName = &""
var _opening: Tween = null


func _ready() -> void:
	_title = MenuTitle.new()
	add_child(_title)
	_column = Control.new()
	_column.name = "Column"
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_column)
	_play = _menu_button("Play", "Enter", &"tri_right")
	_settings = _menu_button("Settings", "S", &"plus")
	_help = _menu_button("Help", "F1", &"star")
	_quit = _menu_button("Quit", "Q", &"cross")
	_play.confirmed.connect(open_boss_selection)
	_settings.confirmed.connect(_open_settings)
	_help.confirmed.connect(_open_help)
	_quit.confirmed.connect(_on_quit_pressed)
	_hints = make_label(KEY_HINTS, &"MicroDimLabel")
	add_child(_hints)
	_version = make_label(version_text(), &"MicroDimLabel")
	add_child(_version)
	var order: Array[Control] = []
	order.assign(_buttons)
	chain_focus(order, false, true)
	layout()


## The version line ("BOSS EXTERMINATION V0.3 · M3A PROTOTYPE").
static func version_text() -> String:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	var line := "BOSS EXTERMINATION"
	if not version.is_empty():
		line += " V" + version
	return "%s · %s" % [line, VERSION_FALLBACK]


## Play: Boss Selection (GDD §2 S2 → S3).
func open_boss_selection() -> void:
	if main_menu != null:
		main_menu.show_screen(MainMenu.SCREEN_BOSS)


## The Play button (tests).
func play_button() -> PixelButton:
	return _play


## Every menu button in order (tests).
func buttons() -> Array[PixelButton]:
	return _buttons.duplicate()


## The title (tests, the captures).
func title() -> MenuTitle:
	return _title


func on_shown(data: Dictionary) -> void:
	_focus_next = StringName(str(data.get("focus", "")))
	super(data)


func default_focus() -> Control:
	match _focus_next:
		BUTTON_SETTINGS:
			return _settings
		BUTTON_HELP:
			return _help
		BUTTON_QUIT:
			return _quit
	return _play


func handle_key(event: InputEventKey) -> bool:
	if is_letter(event, KEY_S):
		_open_settings()
		return true
	if is_letter(event, KEY_H):
		_open_help()
		return true
	if is_letter(event, KEY_Q):
		_on_quit_pressed()
		return true
	return false


## The Main Menu's arrival (S15, S18): the letters fly in, the column and its buttons spring up. Returns null (it is no
## DD staged opening).
func play_opening() -> UiOpening:
	play_arrival()
	return null


## S15 and S18, at Full; Calm springs critically damped (UiSpring) and fades the title; Off shows everything at once.
func play_arrival() -> void:
	if _title == null:
		return
	_title.play()
	if _opening != null and _opening.is_valid():
		_opening.kill()
	if UiMotion.motion_off():
		return
	var panel := UiSpring.of_dh(_column, &"home_panel", UiSpring.DH_MENU_PANEL.x, UiSpring.DH_MENU_PANEL.y,
			UiSpring.Kind.OFFSET)
	var height := _column.size.y
	UiMotion.set_visual_offset(_column, Vector2(0.0, height * 2.0))
	for button: PixelButton in _buttons:
		UiMotion.set_visual_offset(button, Vector2(0.0, size.y / 2.0))
	_opening = create_tween()
	_opening.tween_interval(PANEL_DELAY)
	_opening.tween_callback(func() -> void: panel.displace(Vector2(0.0, height * 2.0)))
	_opening.tween_interval(BUTTONS_DELAY)
	for i: int in _buttons.size():
		var button := _buttons[i]
		var spring := UiSpring.of_dh(button, &"home_button", UiSpring.DH_MENU_BUTTON.x, UiSpring.DH_MENU_BUTTON.y,
				UiSpring.Kind.OFFSET)
		var lift := size.y / 2.0
		_opening.tween_callback(func() -> void: spring.displace(Vector2(0.0, lift)))
		if i < _buttons.size() - 1:
			_opening.tween_interval(UiMotion.stagger(BUTTON_STAGGER))


## Ends the arrival at once (a key or click): the letters land, the column and buttons are in place.
func finish_arrival() -> void:
	if _opening != null and _opening.is_valid():
		_opening.kill()
	_opening = null
	if _title != null:
		_title.finish()
	for item: Control in [_column] + (_buttons as Array):
		for channel: StringName in [&"home_panel", &"home_button"]:
			var spring := UiSpring.find(item, channel)
			if spring != null:
				spring.settle()
		UiMotion.set_visual_offset(item, Vector2.ZERO)


func on_hidden() -> void:
	finish_arrival()
	super()


func layout() -> void:
	if _title == null:
		return
	var left := float(TITLE_X if size.x >= WIDE_FROM else MARGIN_NARROW)
	var title_size := _title.get_combined_minimum_size()
	place(_title, Vector2(left, row_y(TITLE_Y, TITLE_Y_COMPACT)), title_size)
	var top := _title.position.y + title_size.y + (BUTTONS_GAP if not is_compact() else 20)
	var column_height := _buttons.size() * (BUTTON_SIZE.y + BUTTON_GAP) - BUTTON_GAP
	place(_column, Vector2(left, top), Vector2(BUTTON_SIZE.x, column_height))
	for i: int in _buttons.size():
		place(_buttons[i], Vector2(0.0, i * (BUTTON_SIZE.y + BUTTON_GAP)), BUTTON_SIZE)
	var hints := _hints.get_combined_minimum_size()
	place(_hints, Vector2(16.0, size.y - hints.y - 10.0), hints)
	var version := _version.get_combined_minimum_size()
	place(_version, Vector2(size.x - version.x - 16.0, size.y - version.y - 10.0), version)


func bottom_row_top() -> float:
	var row: Array[Control] = [_hints, _version]
	return row_top(row)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _opening == null or not _opening.is_valid():
		return
	var press := (event is InputEventKey and event.is_pressed() and not event.is_echo()) \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	if press:
		finish_arrival()


func _menu_button(text: String, key: String, glyph: StringName) -> PixelButton:
	var button := make_button(text, &"MainMenuButton", key)
	button.icon = UiGlyphs.texture(glyph)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.hover_scale = UiSpring.BUTTON_HOVER
	button.hover_tilt = UiMotion.MENU_TILT_KICK
	_column.add_child(button)
	_buttons.append(button)
	return button


func _open_settings() -> void:
	if main_menu != null:
		main_menu.show_screen(MainMenu.SCREEN_SETTINGS, {"from": MainMenu.SCREEN_HOME})


func _open_help() -> void:
	if main_menu != null:
		main_menu.open_help()


func _on_quit_pressed() -> void:
	if main_menu != null:
		main_menu.quit()
