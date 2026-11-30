extends RefCounted
## The per-state toolbox of the screenshot tool (tools/screenshot.tscn, M17), handed to every state function.
##
## Why it exists: each capture must start from the same world and leave nothing behind, whatever ran before it (so
## "--states=a" and "--states=all" give the same picture of a). [method begin] reinstalls the fixture's memory save
## and clears App's run state; [method end] frees what the state built, resets the Overlay, releases held keys and
## restores the settings the state changed. In between, the state builds its picture through [method dungeon],
## [method open_menu] and the real input helpers of ShotUtil, and may set [member blink_period] (the blink cycle the
## capture waits for) and [method note] what a reviewer should know.
## Addition (milestone 18 step 4): [method open_menu] holds the menu hall still (MenuHall.set_still), as Reduce
## flashing does, so the main menu's captures compare pixel for pixel between runs; a state that shows the hall's
## motion sets [member hall_moving] first.

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")
const ShotClock := preload("res://tools/screenshot/shot_clock.gd")
const ShotDungeon := preload("res://tools/screenshot/shot_dungeon.gd")
## The main menu scene.
const MENU_PATH := "res://scenes/menu/main_menu.tscn"
## The boot scene.
const BOOT_PATH := "res://scenes/boot/boot.tscn"

## The tree.
var tree: SceneTree = null
## The node every state builds its scenes under (emptied by [method end]).
var stage: Node = null
## The id of the state running.
var state_id: StringName = &""
## What a reviewer should know about this capture (printed with its result line).
var notes: PackedStringArray = PackedStringArray()
## The blink cycle (seconds) the capture waits for: 1.0 covers every UiMotion blink of 0.25, 0.5 and 1.0 s; the
## Controls capture blinks every 1.2 s.
var blink_period: float = 1.0
## Why the last [method dungeon] call failed ("" when it did not).
var failure: String = ""
## The selections the menu asked to start (a menu never leaves the tool).
var started: Array[RunSelection] = []
## The menu clock of the last [method open_menu].
var clock: ShotClock = null
## The memory store behind SaveManager (the fixture's save).
var store: MemoryFileStore = null
## Addition (milestone 18 step 4): whether [method open_menu] lets the menu hall move (its torch flicker, breath and
## dust differ from run to run); false holds it still.
var hall_moving: bool = false
## Addition (milestone 20 step 3): where the captures go (--out), the canvas and the UI factor of the window, for the
## states that save frame strips of their own (FeelStates).
var out_dir: String = ""
var canvas: Vector2i = Vector2i.ZERO
var factor: int = 1

var _restore: Dictionary = {}
var _held: Array[Key] = []


func _init(scene_tree: SceneTree, stage_node: Node) -> void:
	tree = scene_tree
	stage = stage_node


## Starts state [param id]: a fresh fixture save, no run selection or result in App, no notices.
func begin(id: StringName) -> void:
	state_id = id
	notes = PackedStringArray()
	blink_period = 1.0
	failure = ""
	started.clear()
	clock = null
	hall_moving = false
	store = ShotFixture.install()
	App.last_result = null
	App.selection = null
	App.take_notices()


## Ends the state: releases held keys, frees what it built, resets the Overlay and restores its settings.
func end() -> void:
	for keycode: Key in _held:
		Input.parse_input_event(ShotUtil.key_event(keycode, false))
	_held.clear()
	await ShotUtil.frames(tree, 1)
	for child: Node in stage.get_children():
		stage.remove_child(child)
		child.free()
	Overlay.reset()
	if Overlay.hint_chip() != null:
		Overlay.hint_chip().process_mode = Node.PROCESS_MODE_INHERIT
	for key: StringName in _restore:
		Settings.set_value(key, _restore[key])
	_restore.clear()
	App.last_result = null
	App.selection = null
	App.take_notices()
	await ShotUtil.frames(tree, 2)


## Changes a setting for this state only (restored by [method end]).
func set_setting(key: StringName, value: Variant) -> void:
	if not _restore.has(key):
		_restore[key] = Settings.get_value(key)
	Settings.set_value(key, value)


## Presses and holds a modifier key until the state ends.
func hold(keycode: Key) -> void:
	await ShotUtil.hold_key(tree, keycode, true)
	_held.append(keycode)


## Records a note for the reviewer.
func note(text: String) -> void:
	notes.append(text)


## Starts the fixture's daily in the real dungeon scene at replay [param speed] (0 = Instant); null on failure
## ([member failure] says why). Addition (the Colosseum, slice 4): [param selection] starts another run (a bout).
func dungeon(speed: float = 0.0, selection: RunSelection = null) -> ShotDungeon:
	var stage_run := ShotDungeon.new()
	var error: String = await stage_run.start(stage, speed, selection)
	if not error.is_empty():
		failure = error
		return null
	return stage_run


## Opens the real main menu with the fixed clock (App.last_result decides whether the summary shows first) and waits
## for its fades.
func open_menu() -> MainMenu:
	var packed := load(MENU_PATH) as PackedScene
	var menu := packed.instantiate() as MainMenu
	clock = ShotClock.new()
	menu.clock = clock
	menu.run_starter = func(selection: RunSelection) -> void: started.append(selection)
	menu.quit_handler = func() -> void: pass
	menu.folder_opener = func(_folder: String) -> void: pass
	stage.add_child(menu)
	var home := menu.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	if home != null and home.hall() != null and not hall_moving:
		home.hall().set_still(true)
	await ShotUtil.seconds(tree, 0.45)
	return menu


## The result of the hero leaving the daily by the exit door on a first visit (the real flow: the leave key, the
## leave dialog's Enter, the commit into the fixture's save, the fade); the fixture is reinstalled afterwards. Null
## when the run did not end that way ([member failure] says why).
func leave_result() -> RunResult:
	var run_stage := await dungeon(0.0)
	if run_stage == null:
		return null
	var presses := await run_stage.open_leave_dialog()
	if presses == 0:
		failure = "the leave key did not open the leave dialog"
		return null
	if presses > 1:
		note(("the leave key had to be pressed %d times (the travel onto the door stopped when a hostile came "
				+ "into view)") % presses)
	await ShotUtil.seconds(tree, 0.35)
	await ShotUtil.tap_key(tree, KEY_ENTER)
	if not await ShotUtil.until(tree, func() -> bool: return not run_stage.results.is_empty(), 6.0):
		failure = "the leave did not end the run"
		return null
	var result := run_stage.results[0]
	_free_stage()
	store = ShotFixture.install()
	return result


## The result of the hero dying on the daily (a Goblin beside a 1-HP hero; waits until it strikes); the fixture is
## reinstalled afterwards. Null when the run did not end that way.
func death_result() -> RunResult:
	var run_stage := await dungeon(0.0)
	if run_stage == null:
		return null
	var cells := run_stage.free_cells(1, 1)
	if cells.is_empty():
		failure = "no free cell beside the hero"
		return null
	await run_stage.spawn(&"enemy.goblin", cells[0])
	await run_stage.set_hp(run_stage.hero(), 1.0)
	await run_stage.wait_rounds_until(func() -> bool: return run_stage.run == null or run_stage.run.ended, 12)
	if not await ShotUtil.until(tree, func() -> bool: return not run_stage.results.is_empty(), 6.0):
		failure = "the hero did not die"
		return null
	var result := run_stage.results[0]
	_free_stage()
	store = ShotFixture.install()
	return result


func _free_stage() -> void:
	for child: Node in stage.get_children():
		stage.remove_child(child)
		child.free()
	Overlay.reset()
