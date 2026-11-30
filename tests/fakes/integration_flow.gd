class_name IntegrationFlow
extends RefCounted
## The end-to-end harness of M17's integration tests (tests/test_integration.gd; ARCHITECTURE §13, §14): it drives the
## REAL game the way a player does, through the App autoload's scene flow (boot -> main menu -> dungeon -> menu and its
## run summary), the real menu screens, the real dungeon scene with its HUD, windows, dialogs and input nodes, and the
## real SaveManager writing real files. Nothing is faked: scenes change with SceneTree.change_scene_to_file exactly as
## in the game; keys are InputEventKey events pushed through the root viewport (built from the InputMap where an action
## is meant); the bot's turns go through PlayerInput.request_action, the presentation's one gate.
##
## Why it exists: the test runner is itself the current scene, and App changes scenes by replacing the current one.
## [method open] parks the runner beside a placeholder scene that App may replace and free, then [method close] puts
## the runner back as the current scene. It also isolates what a player's machine holds: SaveManager is pointed at a
## UserFileStore in [constant SAVE_DIR] and Settings at [constant SETTINGS_PATH] (the same classes the game uses, so
## real files are written and read, but never the player's own save or settings, even when the suite runs from the
## editor). [method close] restores App, SaveManager, Settings, DisplayScale, the Overlay, the root window and the scene
## tree to how [method open] found them and deletes every file it wrote.
##
## Waiting is by real time (scenes fade, the replay plays on the real clock), polled every frame with a deadline, so a
## broken flow fails with a message instead of hanging the suite.

## The folder of every file this harness writes (deleted by [method close]).
const ROOT_DIR := "user://test_integration"
## The save folder the real SaveManager writes to during a test (a UserFileStore, as in the game).
const SAVE_DIR := "user://test_integration/saves"
## The settings file the real Settings autoload writes to during a test.
const SETTINGS_PATH := "user://test_integration/settings.cfg"
## The game's main scene (project.godot).
const BOOT_SCENE := "res://scenes/boot/boot.tscn"
## The canvas the flows run on (the headless root window is 100×100).
const CANVAS := Vector2i(960, 540)
## The longest a scene change, a dialog or a run end may take, in seconds.
const STEP_TIMEOUT := 12.0
## The longest one round may take to resolve and replay, in seconds.
const ROUND_TIMEOUT := 8.0
## How many problems [method check_round] keeps.
const MAX_PROBLEMS := 40
## The environment variable naming the folder [method capture] writes to (windowed runs only).
const CAPTURE_ENV := "DD_E2E_CAPTURES"

## The running SceneTree.
var tree: SceneTree = null
## The test runner's scene (the current scene when [method open] ran).
var runner: Node = null
## Every result a dungeon scene handed on (DungeonScene.run_finished), in order.
var finished: Array[RunResult] = []
## The alpha of the dungeon scene's curtain (%CurtainRect) when each run finished: 1.0 after a saved leave's fade, the
## death darkening's alpha after a death.
var curtain_alphas: Array[float] = []
## Snapshots taken when each run ended (RunSession.run_ended): {"profile": the working profile's to_dict(), "stash":
## the stash commit records ([] when the run was already disposed), "rounds": int, "kills": int, "dungeon_id": String,
## "disposed": bool}.
var ended_runs: Array[Dictionary] = []
## How many runs were already disposed when RunSession.run_ended reached this harness (see [method _on_run_ended]).
var disposed_at_end: int = 0
## Invariant problems seen by [method check_round].
var problems: PackedStringArray = PackedStringArray()
## Failure messages of the flow helpers (a timeout, a missing screen); the test asserts it is empty.
var errors: PackedStringArray = PackedStringArray()

var _placeholder: Node = null
var _watched: Array[DungeonScene] = []
static var _captures: int = 0
var _run_refs: Array[WeakRef] = []
var _scene_refs: Array[WeakRef] = []
var _saved_selection: RunSelection = null
var _saved_result: RunResult = null
var _saved_menu_path: String = ""
var _saved_dungeon_path: String = ""
var _saved_notices: Array[Dictionary] = []
var _saved_root_size: Vector2i = Vector2i.ZERO
var _saved_settings_path: String = ""


## Opens a harness on [param scene_tree]: remembers what it will restore, empties the test folder, points SaveManager
## and Settings at it, clears App's run state and notices and gives the root window the 960×540 canvas.
static func open(scene_tree: SceneTree) -> IntegrationFlow:
	var flow := IntegrationFlow.new()
	flow.tree = scene_tree
	flow._setup()
	return flow


func _setup() -> void:
	runner = tree.current_scene
	_saved_selection = App.selection
	_saved_result = App.last_result
	_saved_menu_path = App.menu_scene_path
	_saved_dungeon_path = App.dungeon_scene_path
	_saved_notices = App.take_notices()
	_saved_root_size = tree.root.size
	_saved_settings_path = Settings.file_path
	App.selection = null
	App.last_result = null
	App.menu_scene_path = App.MENU_SCENE
	App.dungeon_scene_path = App.DUNGEON_SCENE
	delete_folder(ROOT_DIR)
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	Settings.file_path = SETTINGS_PATH
	Settings.load_settings()
	use_save_folder()
	Overlay.reset()
	tree.root.size = CANVAS
	DisplayScale.refresh()


## Points the real SaveManager at a fresh UserFileStore over [constant SAVE_DIR] and loads it, as the game does at
## startup (the next launch after a crash, too).
func use_save_folder() -> void:
	SaveManager.use_store(UserFileStore.new(SAVE_DIR))


## Restores everything [method open] changed and deletes the test folder: waits for a scene change in flight, frees
## the scene App opened, makes the runner the current scene again, resets the Overlay, App's run state and notices,
## SaveManager (the player's save folder), Settings (the player's file) and the root window's canvas.
func close() -> void:
	await wait_until(func() -> bool: return not App.is_changing_scene(), STEP_TIMEOUT, "the last scene change")
	var current := tree.current_scene
	if current != null and current != runner:
		tree.current_scene = runner
		if current.get_parent() != null:
			current.get_parent().remove_child(current)
		current.free()
	elif current == null and is_instance_valid(runner) and runner.is_inside_tree():
		tree.current_scene = runner
	if is_instance_valid(_placeholder):
		if _placeholder.get_parent() != null:
			_placeholder.get_parent().remove_child(_placeholder)
		_placeholder.free()
	_placeholder = null
	for scene: DungeonScene in _watched:
		if is_instance_valid(scene) and scene.run_finished.is_connected(_on_run_finished):
			scene.run_finished.disconnect(_on_run_finished)
	_watched.clear()
	Overlay.reset()
	App.selection = _saved_selection
	App.last_result = _saved_result
	App.menu_scene_path = _saved_menu_path
	App.dungeon_scene_path = _saved_dungeon_path
	App.take_notices()
	for notice: Dictionary in _saved_notices:
		App.push_notice(notice["kind"], str(notice["title"]), str(notice["text"]), notice["tone"],
				str(notice["folder"]))
	SaveManager.use_store(UserFileStore.new(SaveManager.SAVE_DIR))
	Settings.file_path = _saved_settings_path
	Settings.load_settings()
	Settings.apply_controls()
	tree.set_auto_accept_quit(true)
	tree.root.size = _saved_root_size
	DisplayScale.refresh()
	delete_folder(ROOT_DIR)
	await tree.process_frame


# --- Scenes ---------------------------------------------------------------------------------------------------------


## Starts the game as the player does: the boot scene (the main scene) replaces a placeholder, loads the content,
## turns the save's notices and an unclean exit into menu notices, then App opens the main menu. Returns the menu once
## it is shown and no scene change is in flight (null after a timeout, recorded in [member errors]).
func launch() -> MainMenu:
	_park_runner()
	var error := tree.change_scene_to_file(BOOT_SCENE)
	if error != OK:
		errors.append("the boot scene could not be opened: %s" % error_string(error))
		return null
	return await await_menu("the boot scene opens the menu")


## Opens the main menu through App.go_to_menu (from a placeholder scene), as the end of a run does.
func open_menu() -> MainMenu:
	_park_runner()
	App.go_to_menu()
	return await await_menu("App.go_to_menu opens the menu")


## The main menu when it is the current scene, else null.
func menu() -> MainMenu:
	return tree.current_scene as MainMenu


## The dungeon scene when it is the current scene, else null.
func dungeon() -> DungeonScene:
	return tree.current_scene as DungeonScene


## The live run's context, or null.
func ctx() -> DungeonContext:
	var scene := dungeon()
	return scene.context if scene != null else null


## The live run, or null.
func run() -> RunSession:
	var context := ctx()
	return context.run if context != null else null


## The alpha of the dungeon scene's curtain (%CurtainRect: the death darkening, the leave fade), 0 when it is hidden
## or there is no dungeon scene.
func curtain_alpha() -> float:
	var scene := dungeon()
	var curtain := scene.get_node_or_null(^"%CurtainRect") as ColorRect if scene != null else null
	return curtain.color.a if curtain != null and curtain.visible else 0.0


## Waits until the dungeon's curtain reached [param alpha] (or the dungeon scene is gone already).
func await_curtain(alpha: float, what: String) -> void:
	await wait_until(func() -> bool: return dungeon() == null or curtain_alpha() >= alpha - 0.01, STEP_TIMEOUT, what)


## Waits until the main menu is the current scene and no scene change is in flight; [param what] names the step in
## [member errors] on a timeout.
func await_menu(what: String) -> MainMenu:
	var ok := await wait_until(func() -> bool: return menu() != null and not App.is_changing_scene(), STEP_TIMEOUT,
			what)
	if not ok:
		return null
	await tree.process_frame
	return menu()


## Waits until the dungeon scene runs a live run (and no scene change is in flight), then follows its end: the result
## of run_finished and the curtain's alpha go to [member finished] and [member curtain_alphas], and RunSession.run_ended
## snapshots the run into [member ended_runs]. A Saturday's or a Sunday's daily (by the UTC clock the suite runs on)
## first asks "A long dungeon" (DECISIONS WE9, UI_DESIGN 23.3): the flow answers Go in, as a player starting it would,
## so the daily's flows pass on every day of the week (fixed 2026-10-31, milestone 13: the suite ran into a Saturday).
func await_dungeon(what: String) -> DungeonScene:
	var ok := await wait_until(func() -> bool:
		var asking := Overlay.top_modal() as GameDialog
		if asking != null and asking.spec != null and asking.spec.title == WeekendText.TITLE:
			asking.press(WeekendText.GO_ID)
		var shown := dungeon()
		return shown != null and shown.is_running() and shown.context != null and not App.is_changing_scene(),
		STEP_TIMEOUT, what)
	if not ok:
		return null
	var scene := dungeon()
	if not _watched.has(scene):
		_watched.append(scene)
		scene.run_finished.connect(_on_run_finished.bind(scene))
		var live := scene.context.run
		live.run_ended.connect(_on_run_ended.bind(weakref(live)), CONNECT_ONE_SHOT)
		_run_refs.append(weakref(live))
		_scene_refs.append(weakref(scene))
	return scene


## How many of the runs this harness saw are still alive (RunSession objects not freed), and how many of their dungeon
## scenes; a test calls it once it dropped its own references and the menu is back.
func survivors() -> Dictionary:
	var runs := 0
	for ref: WeakRef in _run_refs:
		if ref.get_ref() != null:
			runs += 1
	var scenes := 0
	for ref: WeakRef in _scene_refs:
		if ref.get_ref() != null:
			scenes += 1
	return {"runs": runs, "scenes": scenes}


## Waits until the run of the current dungeon scene was handed on (run_finished) and the menu shows its summary.
func await_summary(what: String) -> RunSummaryScreen:
	var main := await await_menu(what)
	if main == null:
		return null
	if main.current_screen() != MainMenu.SCREEN_SUMMARY:
		errors.append("%s: the menu shows '%s', not the run summary" % [what, main.current_screen()])
		return null
	return main.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen


## Waits until [param condition] holds, polling every frame for at most [param seconds] of real time. On a timeout it
## records "[param what] timed out" in [member errors] and returns false.
func wait_until(condition: Callable, seconds: float, what: String) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not bool(condition.call()):
		if Time.get_ticks_msec() > deadline:
			errors.append("%s: timed out after %.1f s (%s)" % [what, seconds, describe()])
			return false
		await tree.process_frame
	return true


## A one-line picture of where the game is (the current scene, a scene change, the modals, the run's state), for the
## failure messages.
func describe() -> String:
	var parts := PackedStringArray()
	var current := tree.current_scene
	parts.append("scene %s" % (String(current.name) if current != null else "none"))
	if App.is_changing_scene():
		parts.append("changing scene")
	var modals := PackedStringArray()
	for modal: Control in Overlay.modals():
		var title := ""
		if modal is GameDialog:
			title = (modal as GameDialog).spec.title
		modals.append("%s%s" % [modal.get_class() if title.is_empty() else "dialog", "" if title.is_empty() else
				" '%s'" % title])
	if not modals.is_empty():
		parts.append("modals: %s" % ", ".join(modals))
	var main := menu()
	if main != null:
		parts.append("menu screen %s" % main.current_screen())
	var scene := dungeon()
	if scene != null:
		parts.append("dungeon running %s, ending %s" % [scene.is_running(), scene.is_ending()])
		var live := run()
		if live != null and live.turns != null:
			parts.append("round %d, ended %s, phase %d" % [live.turns.round_index, live.ended, live.turns.phase])
		var context := ctx()
		if context != null and context.replay != null:
			parts.append("replay busy %s, pending %d" % [context.replay.is_busy(), context.replay.pending_batches()])
	return "; ".join(parts)


## Waits [param seconds] of wall-clock time (a dialog's confirm grace, a hold), polled every frame. Not a
## SceneTreeTimer: the first frame's delta also counts the time before the timer was created, so a timer made late in
## a long frame fires early, and a confirm grace measured with Time.get_ticks_msec would still be running.
func wait_seconds(seconds: float) -> void:
	var deadline := Time.get_ticks_msec() + int(ceilf(seconds * 1000.0))
	while Time.get_ticks_msec() < deadline:
		await tree.process_frame


## Waits [param count] frames.
func frames(count: int = 1) -> void:
	for _i in count:
		await tree.process_frame


## Replaces the live dungeon scene by a placeholder at once, as if the process had died mid-run: the scene leaves the
## tree (its _exit_tree clears the run marker and disposes the run, as a quit would); the caller restores what a crash
## would have left on disk.
func drop_dungeon() -> void:
	var scene := dungeon()
	if scene == null:
		errors.append("drop_dungeon: no dungeon scene")
		return
	_placeholder = Node.new()
	_placeholder.name = "IntegrationPlaceholder"
	tree.root.add_child(_placeholder)
	tree.current_scene = _placeholder
	tree.root.remove_child(scene)
	scene.free()
	await tree.process_frame


## Saves a PNG of the screen as [code]<DD_E2E_CAPTURES>/<n>_<label>.png[/code] when the environment variable
## [constant CAPTURE_ENV] names a folder and the run is windowed (headless runs draw nothing): a reviewer runs the suite
## windowed with it set to look at the flows' key moments. Does nothing otherwise.
func capture(label: String) -> void:
	var folder := OS.get_environment(CAPTURE_ENV)
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := tree.root.get_texture().get_image()
	if image == null:
		return
	DirAccess.make_dir_recursive_absolute(folder)
	_captures += 1
	image.save_png(folder.path_join("%02d_%s.png" % [_captures, label]))


# Puts a placeholder in as the current scene, so a scene change frees it instead of the test runner.
func _park_runner() -> void:
	if tree.current_scene != null and tree.current_scene != runner:
		return
	_placeholder = Node.new()
	_placeholder.name = "IntegrationPlaceholder"
	tree.root.add_child(_placeholder)
	tree.current_scene = _placeholder


func _on_run_finished(result: RunResult, scene: DungeonScene) -> void:
	finished.append(result)
	var curtain := scene.get_node_or_null(^"%CurtainRect") as ColorRect
	curtain_alphas.append(curtain.color.a if curtain != null and curtain.visible else 0.0)


# Snapshots the run as it ended. [member disposed_at_end] counts the runs that were already disposed when this
# listener (connected after the dungeon scene's own) heard run_ended: the scene ends an abandon or a revisit leave
# synchronously inside the emission. The run is bound weakly: a run that never ends (a dropped scene) must not keep
# itself alive through this connection.
func _on_run_ended(result: RunResult, run_ref: WeakRef) -> void:
	var live := run_ref.get_ref() as RunSession
	if live == null:
		return
	var disposed := live.turns == null
	if disposed:
		disposed_at_end += 1
	ended_runs.append({"profile": live.profile.to_dict() if live.profile != null else {},
		"stash": [] if disposed else live.stash_commit_records(), "rounds": result.rounds,
		"dungeon_id": live.dungeon_id, "kills": result.kills, "disposed": disposed})


# --- Input ----------------------------------------------------------------------------------------------------------


## Pushes a key press and its release through the root viewport ([param keycode] as the logical and physical key;
## [param unicode] for typed text).
func tap(keycode: Key, unicode: int = 0, shift: bool = false, ctrl: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.unicode = unicode if pressed else 0
		event.shift_pressed = shift
		event.ctrl_pressed = ctrl
		event.pressed = pressed
		tree.root.push_input(event)
	await tree.process_frame


## Types [param text] into the focused control, one key event per character.
func type_text(text: String) -> void:
	for i in text.length():
		var ch := text[i]
		var upper := ch.to_upper()
		var keycode := OS.find_keycode_from_string(upper)
		await tap(keycode, ch.unicode_at(0), ch != ch.to_lower())


## Presses and releases the first key bound to the InputMap [param action] (what a player presses for it).
func press_action(action: StringName) -> void:
	var key := action_key(action)
	if key == null:
		errors.append("press_action: '%s' has no key binding" % action)
		return
	for pressed: bool in [true, false]:
		var event := key.duplicate() as InputEventKey
		event.pressed = pressed
		if event.keycode == KEY_NONE:
			event.keycode = event.physical_keycode
		if event.physical_keycode == KEY_NONE:
			event.physical_keycode = event.keycode
		tree.root.push_input(event)
	await tree.process_frame


## The first key event bound to [param action] in the InputMap, or null.
static func action_key(action: StringName) -> InputEventKey:
	if not InputMap.has_action(action):
		return null
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			return event as InputEventKey
	return null


## A left click (press and release) at [param pos] (canvas coordinates) through the root viewport.
func click(pos: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.global_position = pos
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		tree.root.push_input(event)
	await tree.process_frame


## Clicks the centre of [param control].
func click_control(control: Control) -> void:
	if control == null or not control.is_visible_in_tree():
		errors.append("click_control: %s is not shown" % control)
		return
	await click(control.get_global_rect().get_center())


## Drags with the left button from [param from] by [param offset] (canvas coordinates): a press, four motions with the
## button held (their relative steps add up to the offset), a release; a frame after each.
func drag(from: Vector2, offset: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = from
	press.global_position = from
	press.pressed = true
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	tree.root.push_input(press)
	await tree.process_frame
	var at := from
	for _i in 4:
		var motion := InputEventMouseMotion.new()
		at += offset / 4.0
		motion.position = at
		motion.global_position = at
		motion.relative = offset / 4.0
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		tree.root.push_input(motion)
		await tree.process_frame
	var release := press.duplicate() as InputEventMouseButton
	release.position = at
	release.global_position = at
	release.pressed = false
	release.button_mask = 0
	tree.root.push_input(release)
	await tree.process_frame


## Holds the left mouse button on [param control] for [param seconds], then releases it (a hold-to-confirm button).
func hold_control(control: Control, seconds: float) -> void:
	if control == null or not control.is_visible_in_tree():
		errors.append("hold_control: %s is not shown" % control)
		return
	var pos := control.get_global_rect().get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = pos
	press.global_position = pos
	press.pressed = true
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	tree.root.push_input(press)
	await wait_seconds(seconds)
	if not is_instance_valid(control) or not control.is_inside_tree():
		return
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	release.button_mask = 0
	tree.root.push_input(release)
	await tree.process_frame


# --- Playing --------------------------------------------------------------------------------------------------------


## Plays one turn of [param bot] through the presentation: its free commands (RunSession, as the windows call them;
## skipped without [param chores], so a walk never moves the items of an open stash), then its action through
## PlayerInput.request_action, and waits until the round replayed (the gate is idle again) or the run ended. Checks
## the run's invariants after the round. Returns false on a timeout.
func play_turn(bot: RunPlayBot, chores: bool = true) -> bool:
	var context := ctx()
	if context == null or context.run == null or context.run.ended:
		return false
	var live := context.run
	if chores:
		bot.free_commands(live)
	var before := live.turns.round_index
	var action := bot.next_action(live)
	context.input.request_action(action)
	var ok := await wait_until(func() -> bool: return _turn_done(context, live), ROUND_TIMEOUT,
			"round %d (%s)" % [before, (action.get_script() as Script).get_global_name()])
	if ok and is_instance_valid(context) and context.run == live and not live.ended:
		check_round(live, "round %d" % before)
	return ok


## Plays turns of [param bot] until [param stop] says so, the run ends or [param limit] turns passed ([param chores]:
## see [method play_turn]). Returns the number of turns played.
func play_until(bot: RunPlayBot, stop: Callable, limit: int, chores: bool = true) -> int:
	var turns := 0
	while turns < limit:
		var live := run()
		if live == null or live.ended or bool(stop.call()):
			break
		if not await play_turn(bot, chores):
			break
		turns += 1
	return turns


## A stop condition for [method play_until]: [param bot] stands on the exit door ready to leave (RunPlayBot.
## wants_to_leave) in the live run. Bind it ([code]flow.at_exit.bind(bot)[/code]) rather than writing a lambda that
## captures the run: a coroutine's captured locals would keep a finished run alive.
func at_exit(bot: RunPlayBot) -> bool:
	var live := run()
	return live != null and bot.wants_to_leave(live)


## A stop condition for [method play_until]: no live run any more, or it ended (a death).
func run_over() -> bool:
	var live := run()
	return live == null or live.ended


## Appends the state invariants of [param live] (RunInvariants.check_state) to [member problems].
func check_round(live: RunSession, where: String) -> void:
	if problems.size() >= MAX_PROBLEMS:
		return
	RunInvariants.check_state(live, problems, where)


## Plays the replay at the Instant speed from now on (ReplayPlayer.set_animation_speed(0); the Settings value is
## untouched), for long runs.
func instant_replay() -> void:
	var context := ctx()
	if context != null and context.replay != null:
		context.replay.set_animation_speed(0.0)


# Whether the turn just requested has replayed: the gate is idle, or the run ended, or the scene is gone.
func _turn_done(context: DungeonContext, live: RunSession) -> bool:
	if not is_instance_valid(context) or context.run != live or live.ended:
		return true
	return context.input.is_idle()


## Waits until the run dialog [param kind] (&"leave", &"menu", &"abandon"...) is open; returns it (null on a timeout).
func await_run_dialog(kind: StringName, what: String) -> GameDialog:
	var context := ctx()
	if context == null:
		errors.append("%s: no run" % what)
		return null
	var ok := await wait_until(func() -> bool:
		return is_instance_valid(context) and context.dialogs != null and context.dialogs.dialog_of(kind) != null,
		STEP_TIMEOUT, what)
	return context.dialogs.dialog_of(kind) if ok else null


## Waits until the menu's notice dialog is open; returns it (null on a timeout).
func await_notice(what: String) -> GameDialog:
	var ok := await wait_until(func() -> bool: return menu() != null and menu().notice_dialog() != null,
			STEP_TIMEOUT, what)
	return menu().notice_dialog() if ok else null


# --- Files ----------------------------------------------------------------------------------------------------------


## The parsed save.json of [constant SAVE_DIR] (what the next launch reads), or {} when it is missing or invalid.
static func read_save() -> Dictionary:
	var text := FileAccess.get_file_as_string(SAVE_DIR.path_join(SaveService.SAVE_KEY))
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}


## The profile object named [param profile_name] in the save file on disk, or {}.
static func saved_profile(profile_name: String) -> Dictionary:
	var data := read_save()
	for entry: Variant in data.get("profiles", []):
		if entry is Dictionary and str((entry as Dictionary).get("name", "")) == profile_name:
			return entry
	return {}


## The parsed run-in-progress marker on disk, or {} when there is none.
static func read_marker() -> Dictionary:
	var path := SAVE_DIR.path_join(SaveService.MARKER_KEY)
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {"unreadable": true}


## The raw marker file, or "" (an unclean exit leaves exactly this behind).
static func marker_text() -> String:
	var path := SAVE_DIR.path_join(SaveService.MARKER_KEY)
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


## Writes [param text] as the run-in-progress marker (what a crash mid-run leaves on disk).
static func write_marker(text: String) -> void:
	var file := FileAccess.open(SAVE_DIR.path_join(SaveService.MARKER_KEY), FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()


## Deletes [param dir] and everything under it (missing folders are fine).
static func delete_folder(dir: String) -> void:
	var access := DirAccess.open(dir)
	if access == null:
		return
	access.include_hidden = true
	for sub: String in access.get_directories():
		delete_folder(dir.path_join(sub))
	for file: String in access.get_files():
		access.remove(file)
	DirAccess.remove_absolute(dir)


## The JSON-equivalent of [param value] (ints become floats, as JSON.parse_string gives them back), so an in-memory
## dictionary compares with what was read from disk.
static func as_json(value: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(value))
