class_name StartScreen
extends MenuScreen
## The main menu's home while BE is a prototype (BE phase A2): DD's home screen (the hall diorama, the profile cards,
## the daily and the doors to the Guild, the Market, the Colosseum, the Abyss, the Library and the Graveyard) was
## removed with the saves and the meta features it served. What is left is the shortest path into a run: the title, a
## Start button that plays the default run (App.dev_selection on a fresh seed) with the default hero (App.dev_profile),
## Settings and Quit. Phase C5 replaces it with BE's Main Menu (GDD §2, §15). Keys: Enter or N starts, S opens
## Settings, Q quits; Esc does nothing here, so a stray press never quits (UI_DESIGN 4.2).

## The title, in text until a logo is supplied (CLAUDE.md "Art").
const TITLE := "BOSS EXTERMINATION"
## The line under the title.
const TAGLINE := "Prototype: one dungeon run with the default hero"
## The title's top, in regular canvas pixels (UI_DESIGN 4.2's logo row).
const TITLE_Y := 140
## The gap between the title and the tagline.
const TAGLINE_GAP := 12
## The first button's top below the tagline.
const BUTTONS_GAP := 40
## The buttons' width and the gap between them.
const BUTTON_WIDTH := 220
const BUTTON_GAP := 8
## Button ids, for the focus a screen coming back asks for (show_screen data {"focus": id}).
const BUTTON_START := &"start"
const BUTTON_SETTINGS := &"settings"
const BUTTON_QUIT := &"quit"

## Proposed: the rolls of a new run's seed (presentation randomness: the seed is the menu's choice, as DD's random
## dungeon dialog rolled one; the run itself draws only from its named streams).
var seed_roller := RandomNumberGenerator.new()

var _title: Label
var _tagline: Label
var _start: PixelButton
var _settings: PixelButton
var _quit: PixelButton
var _focus_next: StringName = &""


func _ready() -> void:
	seed_roller.randomize()
	_title = make_label(TITLE, &"HeadingLabel")
	_tagline = make_label(TAGLINE, &"MutedLabel")
	_start = make_button("Start run", &"ActionButton", "N")
	_settings = make_button("Settings", &"ActionButton", "S")
	_quit = make_button("Quit", &"ActionButton", "Q")
	for control: Control in [_title, _tagline, _start, _settings, _quit]:
		add_child(control)
	_start.pressed.connect(start_run)
	_settings.pressed.connect(_open_settings)
	_quit.pressed.connect(_on_quit_pressed)
	chain_focus([_start, _settings, _quit] as Array[Control], false, true)
	layout()


## Starts the default run on a fresh seed with the default hero (MainMenu.start_run, then App.start_run).
func start_run() -> void:
	if main_menu == null:
		return
	main_menu.start_run(App.dev_selection(seed_roller.randi_range(1, 0x7FFFFFFF)))


## The Start button (tests).
func start_button() -> PixelButton:
	return _start


func on_shown(data: Dictionary) -> void:
	_focus_next = StringName(str(data.get("focus", "")))
	super(data)


func default_focus() -> Control:
	match _focus_next:
		BUTTON_SETTINGS:
			return _settings
		BUTTON_QUIT:
			return _quit
	return _start


func handle_key(event: InputEventKey) -> bool:
	if is_letter(event, KEY_N):
		start_run()
		return true
	if is_letter(event, KEY_S):
		_open_settings()
		return true
	if is_letter(event, KEY_Q):
		_on_quit_pressed()
		return true
	return false


func layout() -> void:
	if _title == null:
		return
	var width := size.x
	var top := float(y_offset() + row_y(TITLE_Y, TITLE_Y - 40))
	var title_size := _title.get_combined_minimum_size()
	place(_title, Vector2(floorf((width - title_size.x) / 2.0), top), title_size)
	var tagline_size := _tagline.get_combined_minimum_size()
	top += title_size.y + TAGLINE_GAP
	place(_tagline, Vector2(floorf((width - tagline_size.x) / 2.0), top), tagline_size)
	top += tagline_size.y + BUTTONS_GAP
	for button: PixelButton in [_start, _settings, _quit]:
		var button_size := Vector2(BUTTON_WIDTH, button.get_combined_minimum_size().y)
		place(button, Vector2(floorf((width - BUTTON_WIDTH) / 2.0), top), button_size)
		top += button_size.y + BUTTON_GAP


func _open_settings() -> void:
	if main_menu != null:
		main_menu.show_screen(MainMenu.SCREEN_SETTINGS, {"from": MainMenu.SCREEN_HOME})


func _on_quit_pressed() -> void:
	if main_menu != null:
		main_menu.quit()
