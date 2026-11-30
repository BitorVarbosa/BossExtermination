class_name MenusTestCase
extends UiTestCase
## Shared setup of the menu tests (tests/test_menus_*.gd, M16): a memory save behind the SaveManager autoload (restored
## to the user save afterwards), App's run state saved and restored (no scene ever changes: the menu's run starter,
## quit handler and folder opener are recorders), queued notices cleared, a fake clock, and helpers that make stored
## characters, open the real menu scene (App.MENU_SCENE) at a chosen canvas size and drive it as a player would (keys,
## Alt+keys, typed text, held keys, clicks and held clicks). This file has no tests.

## The menu scene under test.
const MENU_SCENE := "res://scenes/menu/main_menu.tscn"
## A scene path that does not exist (App never leaves the test runner).
const MISSING_SCENE := "res://tests/__missing_scene__.tscn"

## The memory save behind SaveManager during a test.
var store: MemoryFileStore = null
## The menu opened by [method open_menu] (freed after each test).
var menu: MainMenu = null
## The fake clock the menu reads.
var clock: MenusFakeClock = null
## The selections the menu asked to start, in order.
var started: Array[RunSelection] = []
## How many times the menu asked to quit.
var quits: int = 0
## The folders the menu asked to open.
var opened_folders: PackedStringArray = PackedStringArray()

var _saved_selection: RunSelection = null
var _saved_result: RunResult = null
var _saved_dungeon: String = ""
var _saved_menu_path: String = ""
var _saved_canvas: Vector2i = Vector2i.ZERO
# The root window size before the test: open_menu() and set_canvas() change it (a menu test at 800×450 left the
# window at that size, and the UI framework tests after it failed in one whole-suite run; docs/status/test_gate.md).
var _saved_window: Vector2i = Vector2i.ZERO


func before_each() -> void:
	await super()
	_saved_canvas = tree.root.content_scale_size
	_saved_window = tree.root.size
	_saved_selection = App.selection
	_saved_result = App.last_result
	_saved_dungeon = App.dungeon_scene_path
	_saved_menu_path = App.menu_scene_path
	App.dungeon_scene_path = MISSING_SCENE
	App.menu_scene_path = MISSING_SCENE
	App.selection = null
	App.last_result = null
	App.take_notices()
	store = MemoryFileStore.new()
	SaveManager.use_store(store)
	clock = MenusFakeClock.new()
	started.clear()
	quits = 0
	opened_folders = PackedStringArray()


func after_each() -> void:
	if is_instance_valid(menu):
		menu.queue_free()
	menu = null
	App.selection = _saved_selection
	App.last_result = _saved_result
	App.dungeon_scene_path = _saved_dungeon
	App.menu_scene_path = _saved_menu_path
	App.take_notices()
	SaveManager.use_store(UserFileStore.new(SaveManager.SAVE_DIR))
	await super()
	if _saved_window != Vector2i.ZERO:
		tree.root.size = _saved_window
		DisplayScale.refresh()
	tree.root.content_scale_size = _saved_canvas


## Opens the real menu scene on a canvas of [param canvas] (the root window's size at factor 1) with the fake clock.
## A menu this test opened before is freed first: only [member menu] is freed after the test, and a second menu left
## in the tree kept taking Esc from every later test file (docs/status/test_gate.md).
func open_menu(canvas: Vector2i = Vector2i(960, 540)) -> MainMenu:
	if is_instance_valid(menu):
		menu.queue_free()
		menu = null
	set_canvas(canvas)
	await wait_frames(1)
	menu = (load(MENU_SCENE) as PackedScene).instantiate() as MainMenu
	menu.clock = clock
	menu.run_starter = func(selection: RunSelection) -> void: started.append(selection)
	menu.quit_handler = func() -> void: quits += 1
	menu.folder_opener = func(folder: String) -> void: opened_folders.append(folder)
	tree.root.add_child(menu)
	await wait_frames(3)
	return menu


## Stores a character made by SaveManager.create_profile (the kit granted), then gives it [param level], the dungeon
## ids in [param visited], [param dailies] completed dailies (the last on [param last_daily]) and the UTC unix time
## [param last_played] of its last run (0 = never played).
func make_profile(profile_name: String, body_id: StringName = &"body.human_f", ironman: bool = false,
		level: int = 1, visited: Array[String] = [], dailies: int = 0, last_daily: String = "",
		last_played: int = 0) -> PlayerProfile:
	assert_eq(SaveManager.create_profile(profile_name, body_id, ironman), "", "created " + profile_name)
	var profile := SaveManager.get_profile(profile_name)
	profile.level = level
	for id: String in visited:
		profile.visited.append(id)
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	if dailies > 0 or last_played > 0:
		var record := PlayerProfile.default_record()
		record["dailies_completed"] = dailies
		record["last_daily"] = last_daily
		record["last_played"] = last_played
		var service := SaveService.new(store)
		service.reload()
		assert_eq(service.save_record(profile_name, record), "")
		SaveManager.reload()
	return SaveManager.get_profile(profile_name)


## The daily id of the fake clock's date ("dungeon.basicruins#20261023", "@offline" when [param online] is false).
func daily_id(online: bool = true) -> String:
	return MenuText.daily_id(DB.config.default_run.id, clock.current_date(), online)


## The home screen of the open menu.
func home() -> HomeScreen:
	return menu.screen_node(MainMenu.SCREEN_HOME) as HomeScreen


## The focus owner of the root viewport.
func focus_owner() -> Control:
	return tree.root.gui_get_focus_owner()


## Presses and releases [param keycode] with modifiers, then waits a frame.
func press_key(keycode: Key, shift: bool = false, ctrl: bool = false) -> void:
	key(keycode, true, shift, ctrl)
	key(keycode, false, shift, ctrl)
	await wait_frames(1)


## Presses and releases [param keycode] with Alt held (Alt+Enter), then waits a frame.
func press_alt_key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.alt_pressed = true
		event.pressed = pressed
		tree.root.push_input(event)
	await wait_frames(1)


## Types [param text] into the focused control, one key press (with its unicode, Shift for capitals) per character.
func type_text(text: String) -> void:
	for i in text.length():
		var ch := text[i]
		var keycode := OS.find_keycode_from_string(ch.to_upper())
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = keycode
			event.physical_keycode = keycode
			event.unicode = ch.unicode_at(0) if pressed else 0
			event.shift_pressed = ch != ch.to_lower()
			event.pressed = pressed
			tree.root.push_input(event)
		await wait_frames(1)


## Holds [param keycode] down for [param seconds] of real time, then releases it (a keyboard hold-to-confirm).
func hold_key(keycode: Key, seconds: float) -> void:
	key(keycode, true)
	await wait_seconds(seconds)
	key(keycode, false)
	await wait_frames(1)


## Moves the mouse over [param control] and clicks its centre with the left button, then waits a frame.
func click_control(control: Control) -> void:
	var centre := control.get_global_rect().get_center()
	mouse_motion(centre, Vector2(1, 1), 0)
	click(centre)
	await wait_frames(1)


## Holds the left mouse button on [param control]'s centre for [param seconds] of real time, then releases it.
func hold_click(control: Control, seconds: float) -> void:
	var centre := control.get_global_rect().get_center()
	mouse_motion(centre, Vector2(1, 1), 0)
	mouse_button(centre, MOUSE_BUTTON_LEFT, true)
	await wait_seconds(seconds)
	mouse_button(centre, MOUSE_BUTTON_LEFT, false)
	await wait_frames(1)


## Lets a dialog's confirm grace (0.25 s of real time) pass: waits until the top modal says its grace is over (a
## GameDialog, the quantity picker, the random dungeon dialog), else 0.3 s. Waiting on the dialog itself, not a fixed
## time, holds on a slow computer (docs/status/test_gate.md).
func pass_grace() -> void:
	var top := Overlay.top_modal()
	if top != null and top.has_method(&"in_grace"):
		await wait_until(func() -> bool: return not is_instance_valid(top) or not bool(top.call(&"in_grace")), 3.0)
		return
	await wait_seconds(0.3)


## Gives the root window [param canvas] physical pixels and lets DisplayScale apply it at once (a headless root emits no
## size_changed, so the canvas would otherwise keep its 960×540 content scale).
func set_canvas(canvas: Vector2i) -> void:
	tree.root.size = canvas
	DisplayScale.refresh()
