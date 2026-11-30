extends Node
## The screenshot tool (ARCHITECTURE §13, M17; root of tools/screenshot.tscn): deterministic windowed captures of the
## game's screens and states for visual review and for the wave-5 audit. Every state builds its picture from the real
## scenes (the boot, the main menu, the dungeon) through their public APIs and real input events, on a fixed world
## (tools/screenshot/shot_fixture.gd: a memory save, the online daily of 2026-10-23, a fixed menu clock), then the
## frame is saved as <out>/<state>_<W>x<H>.png, W×H being the canvas size (the image itself has the window's pixels;
## --native saves the canvas pixels).
##
## Usage (windowed only: rendering is needed; through tools/dev/godot_locked.sh from Git Bash):
##   godot --path <project> --resolution 1920x1080 --position -10000,-10000 res://tools/screenshot.tscn --
##       --out=<absolute folder outside the project> [--states=a,b|all] [--list] [--canvas=WxH] [--window=WxH]
##       [--scale=N] [--native]
## The project starts maximised, so the tool restores the window itself and moves it off screen: the window takes the
## --resolution size when it fits the screen (the engine does not tell the game that value, it reads the restored
## size), --window=WxH sets it explicitly, and --canvas=WxH picks the window and a UI scale (--scale, default 2)
## that give exactly that canvas (--canvas=1280x720 is a 2560×1440 window at ×2). It prints one "SHOT OK|FAIL
## <state> ..." line per state, then "SCREENSHOT OK <n>" or "SCREENSHOT FAIL <reasons>", and quits with 0 or 1. A
## state fails when it cannot build its picture, the capture cannot be written, or an engine error is logged while it
## runs.
##
## Determinism: a scratch settings file (user://screenshot_settings.cfg: defaults, project key bindings, tips off,
## screen shake off, particles off; the torch flicker, the glints and the logo's shine held still through
## UiMotion.motion_held, milestone 20 step 5), the fixture's save and clock, fixed seeds, the Instant replay speed
## except where motion is the subject, carets that do not blink, and captures taken at the same phase of the UI's
## blink cycle. Motion states
## (floating texts, the level-up beat, the death darkening) are timed from the replay's events, so they can differ by
## a frame between runs.

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const MenuStates := preload("res://tools/screenshot/menu_states.gd")
const DungeonStates := preload("res://tools/screenshot/dungeon_states.gd")
const GuildStates := preload("res://tools/screenshot/guild_states.gd")
const MarketStates := preload("res://tools/screenshot/market_states.gd")
## The Colosseum's states (added with its slice 3).
const ColosseumStates := preload("res://tools/screenshot/colosseum_states.gd")
## The Abyss's states (added with its slice 2).
const AbyssStates := preload("res://tools/screenshot/abyss_states.gd")
const LibraryStates := preload("res://tools/screenshot/library_states.gd")
## The graveyard's states (added with milestone 15's slice 2).
const GraveyardStates := preload("res://tools/screenshot/graveyard_states.gd")
## The hit feel's motion strips (milestone 20 step 3); run them with --fixed-fps 60.
const FeelStates := preload("res://tools/screenshot/feel_states.gd")
## The particles' motion strips and the budget's performance check (milestone 20 step 4).
const BurstStates := preload("res://tools/screenshot/burst_states.gd")
## The light's and the shaders' stills and strips and the light's performance check (milestone 20 step 5).
const LightStates := preload("res://tools/screenshot/light_states.gd")
## The cursor's and the UI motion's strips (milestone 20 step 6); run them with --fixed-fps 60.
const MotionStates := preload("res://tools/screenshot/motion_states.gd")
## The tuning's scenes at real speed, recorded with Movie Maker (milestone 20 step 8), and the busy scene's
## performance check.
const TuneStates := preload("res://tools/screenshot/tune_states.gd")
## Milestone 21's strips (step 1: the springs, `springs_*`); run them with --fixed-fps 60.
const Juice2States := preload("res://tools/screenshot/juice2_states.gd")
## Milestone 22's states (step 1, levels: UI_DESIGN 34.12).
const LevelsStates := preload("res://tools/screenshot/levels_states.gd")
## Milestone 22 step 2's ladder states (UI_DESIGN 34.12).
const LadderStates := preload("res://tools/screenshot/ladder_states.gd")
## Milestone 22 step 3's boss states (UI_DESIGN 34.12).
const BossStates := preload("res://tools/screenshot/boss_states.gd")
## Milestone 22 step 4's gear states (UI_DESIGN 34.12).
const GearStates := preload("res://tools/screenshot/gear_states.gd")
## Milestone 22 step 5's spell states (UI_DESIGN 34.12).
const SpellStates := preload("res://tools/screenshot/spell_states.gd")
## Milestone 22 step 6's states (the Colosseum's difficulty and boss bouts, the Abyss's ladder).
const ModesStates := preload("res://tools/screenshot/modes_states.gd")
## Milestone 23's states (tall monsters, UI_DESIGN 35).
const TallStates := preload("res://tools/screenshot/tall_states.gd")
## The scratch settings file the tool runs on (deleted at the end).
const SETTINGS_FILE := "user://screenshot_settings.cfg"
## A scene path that does not exist: App never changes scenes while the tool runs.
const NO_SCENE := "res://tools/screenshot/__no_scene__.tscn"
## The longest one state may take (seconds of real time), unless its registry entry gives a "timeout" of its own
## (milestone 20 step 8: the tuning's scenes run for tens of seconds of game time under Movie Maker).
const STATE_TIMEOUT := 60.0
## The longest the whole run may take.
const RUN_TIMEOUT := 1800.0
## The default window when neither --resolution (restored) nor an option gives one.
const DEFAULT_WINDOW := Vector2i(1920, 1080)
## Where the window is put while capturing (off every screen, so the OS pointer never rests on it).
const OFF_SCREEN := Vector2i(-10000, -10000)


## Records the engine errors (and, separately, the warnings) logged while a state runs.
class ErrorCapture extends Logger:
	var errors: PackedStringArray = []
	var warnings: PackedStringArray = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		var text := rationale if not rationale.is_empty() else code
		_mutex.lock()
		if error_type == ERROR_TYPE_WARNING:
			warnings.append("%s (%s:%d)" % [text, file, line])
		else:
			errors.append("%s (%s:%d %s)" % [text, file, line, function])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	## The errors and warnings recorded since the last call: [code][errors, warnings][/code].
	func take() -> Array[PackedStringArray]:
		_mutex.lock()
		var out: Array[PackedStringArray] = [errors.duplicate(), warnings.duplicate()]
		errors.clear()
		warnings.clear()
		_mutex.unlock()
		return out


var _capture: ErrorCapture = null
var _session: ShotSession = null
var _stage: Node = null
var _failures: PackedStringArray = PackedStringArray()
var _written: int = 0
var _finished: bool = false
var _canvas: Vector2i = Vector2i.ZERO
var _factor: int = 1
var _old_settings_file: String = ""
var _old_menu_path: String = ""
var _old_dungeon_path: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var watchdog := get_tree().create_timer(RUN_TIMEOUT, true, false, true)
	watchdog.timeout.connect(_on_watchdog)
	_main.call_deferred()


## The registry of every state: [code]{id, about, owner, method}[/code], menus first, in capture order.
static func registry() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for holder: Object in [MenuStates.new(), GuildStates.new(), MarketStates.new(), ColosseumStates.new(),
			AbyssStates.new(), LibraryStates.new(), GraveyardStates.new(), DungeonStates.new(), FeelStates.new(),
			BurstStates.new(), LightStates.new(), MotionStates.new(), TuneStates.new(), Juice2States.new(),
			LevelsStates.new(), LadderStates.new(), BossStates.new(), GearStates.new(), SpellStates.new(),
			ModesStates.new(), TallStates.new()]:
		for entry: Dictionary in holder.call(&"registry"):
			var item := entry.duplicate()
			item["owner"] = holder
			out.append(item)
	return out


func _main() -> void:
	var options := _parse(OS.get_cmdline_user_args())
	var states := registry()
	if bool(options.get("list", false)):
		for entry: Dictionary in states:
			print("%-24s %s" % [entry["id"], entry["about"]])
		print("SCREENSHOT LIST %d" % states.size())
		_quit(0)
		return
	var problem := _check_out(str(options.get("out", "")))
	if not problem.is_empty():
		_fail_now(problem)
		return
	var chosen := _choose(states, str(options.get("states", "all")))
	if chosen.is_empty():
		_fail_now(_failures[0] if not _failures.is_empty() else "no state chosen")
		return
	_capture = ErrorCapture.new()
	OS.add_logger(_capture)
	_setup_world()
	await _setup_window(options)
	if not is_inside_tree():
		return
	print("SCREENSHOT canvas %dx%d factor %d window %s, %d states" % [_canvas.x, _canvas.y, _factor,
			get_window().size, chosen.size()])
	var pointer := get_viewport().get_mouse_position()
	if Rect2(Vector2.ZERO, Vector2(_canvas)).has_point(pointer):
		print("SCREENSHOT note: the OS pointer is over the window; world hovers may differ")
	var out_dir := ProjectSettings.globalize_path(str(options.get("out", "")))
	_session.out_dir = out_dir
	_session.canvas = _canvas
	_session.factor = _factor
	for entry: Dictionary in chosen:
		await _run_state(entry, out_dir, bool(options.get("native", false)))
		if not is_inside_tree():
			return
	_teardown_world()
	OS.remove_logger(_capture)
	_finish()


# Runs one state, captures it and checks the log; prints its result line.
func _run_state(entry: Dictionary, out_dir: String, native: bool) -> void:
	var id := StringName(entry["id"])
	_session.begin(id)
	_capture.take()
	var box := {"done": false, "result": ""}
	_call_state.call_deferred(entry, box)
	var limit := float(entry.get("timeout", STATE_TIMEOUT))
	var finished := await ShotUtil.until(get_tree(), func() -> bool: return bool(box["done"]), limit)
	var reason := str(box["result"]) if finished else "timed out after %d s" % int(limit)
	var file := ""
	if reason.is_empty():
		ShotUtil.steady_carets(_stage)
		ShotUtil.steady_carets(Overlay)
		# Milestone 21 step 2: a menu opened just before the capture is shown settled (its staged opening finished, as
		# a player who waited 0.35 s sees it); the menus_* states record the openings themselves.
		UiOpening.finish_all()
		await ShotUtil.blink_phase(get_tree(), _session.blink_period)
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		if native and _factor > 1:
			image.resize(_canvas.x, _canvas.y, Image.INTERPOLATE_NEAREST)
		file = out_dir.path_join("%s_%dx%d.png" % [id, _canvas.x, _canvas.y])
		var error := image.save_png(file)
		if error != OK:
			reason = "could not write %s (%s)" % [file, error_string(error)]
	await _session.end()
	var logged := _capture.take()
	var errors: PackedStringArray = logged[0]
	if not errors.is_empty():
		var shown := errors.slice(0, 3)
		reason = ("%s; " % reason if not reason.is_empty() else "") + "%d engine error(s): %s" % [errors.size(),
				" | ".join(shown)]
	if reason.is_empty():
		_written += 1
		print("SHOT OK %s %s" % [id, file.get_file()])
	else:
		_failures.append("%s: %s" % [id, reason])
		print("SHOT FAIL %s: %s" % [id, reason])
	for text: String in _session.notes:
		print("    note: %s" % text)
	var warnings: PackedStringArray = logged[1]
	for text: String in warnings.slice(0, 5):
		print("    warning: %s" % text)


func _call_state(entry: Dictionary, box: Dictionary) -> void:
	var holder: Object = entry["owner"]
	var result: Variant = await holder.call(StringName(entry["method"]), _session)
	box["result"] = "" if result == null else str(result)
	box["done"] = true


# --- Options --------------------------------------------------------------------------------------------------------


func _parse(args: PackedStringArray) -> Dictionary:
	var options := {}
	for arg: String in args:
		if not arg.begins_with("--"):
			continue
		var body := arg.substr(2)
		var eq := body.find("=")
		if eq < 0:
			options[body] = true
		else:
			options[body.substr(0, eq)] = body.substr(eq + 1)
	return options


# "" when [param out] is an absolute folder outside the project, else the reason.
func _check_out(out: String) -> String:
	if out.is_empty():
		return "--out=<absolute folder> is required"
	if out.begins_with("res://") or out.begins_with("user://"):
		return "--out must be an absolute folder outside the project, not %s" % out
	if not out.is_absolute_path():
		return "--out must be an absolute path: %s" % out
	var project := _norm(ProjectSettings.globalize_path("res://"))
	var target := _norm(out)
	if target == project.trim_suffix("/") or target.begins_with(project):
		return "--out is inside the project (%s): choose a folder outside it" % out
	var error := DirAccess.make_dir_recursive_absolute(out)
	if error != OK:
		return "--out cannot be created: %s (%s)" % [out, error_string(error)]
	return ""


func _norm(path: String) -> String:
	var text := path.replace("\\", "/").to_lower()
	if not text.ends_with("/"):
		text += "/"
	return text


func _choose(states: Array[Dictionary], wanted: String) -> Array[Dictionary]:
	if wanted.is_empty() or wanted == "all":
		return states
	var by_id := {}
	for entry: Dictionary in states:
		by_id[str(entry["id"])] = entry
	var chosen: Array[Dictionary] = []
	for id: String in wanted.split(",", false):
		var key := id.strip_edges()
		if by_id.has(key):
			chosen.append(by_id[key])
		else:
			_failures.append("unknown state '%s' (see --list)" % key)
	if not _failures.is_empty():
		return []
	return chosen


func _vector(text: String) -> Vector2i:
	var parts := text.to_lower().split("x", false)
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return Vector2i.ZERO
	return Vector2i(int(parts[0]), int(parts[1]))


# --- World and window -----------------------------------------------------------------------------------------------


# The scratch settings, the hooks that keep App on this scene, the stage and the session.
func _setup_world() -> void:
	_old_settings_file = Settings.file_path
	_old_menu_path = App.menu_scene_path
	_old_dungeon_path = App.dungeon_scene_path
	Settings.file_path = SETTINGS_FILE
	if FileAccess.file_exists(SETTINGS_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_FILE))
	Settings.load_settings()
	Settings.reset_controls()
	Settings.set_value(Settings.SHOW_TIPS, false)
	# Milestone 20: the trauma shake draws on an unseeded RNG, so it is off for repeatable captures.
	Settings.set_value(Settings.SCREEN_SHAKE, Settings.SCREEN_SHAKE_OFF)
	# Milestone 20 step 4: so do the particles (the burst states turn them on and seed them).
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_OFF)
	# Milestone 20 step 5: the torch flicker, the glints and the logo's shine run on an unseeded clock or RNG, so they
	# are held still (the light states let them move where motion is the subject). The light itself stays on.
	UiMotion.motion_held = true
	App.menu_scene_path = NO_SCENE
	App.dungeon_scene_path = NO_SCENE
	if not DB.is_loaded():
		DB.load_all()
	_stage = Node.new()
	_stage.name = "Stage"
	add_child(_stage)
	_session = ShotSession.new(get_tree(), _stage)


func _setup_window(options: Dictionary) -> void:
	var window := get_window()
	var maximised := window.size
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	await ShotUtil.frames(get_tree(), 3)
	var restored := window.size
	var canvas := _vector(str(options.get("canvas", "")))
	var explicit := _vector(str(options.get("window", "")))
	var scale := int(str(options.get("scale", "0"))) if str(options.get("scale", "0")).is_valid_int() else 0
	var target := DEFAULT_WINDOW
	if canvas != Vector2i.ZERO:
		if scale <= 0:
			scale = 2
		target = canvas * scale
	elif explicit != Vector2i.ZERO:
		target = explicit
	elif restored != maximised and restored.x >= DisplayScale.MIN_LOGICAL_SIZE.x:
		target = restored
	Settings.set_value(Settings.UI_SCALE, maxi(scale, 0))
	window.size = target
	window.position = OFF_SCREEN
	await ShotUtil.frames(get_tree(), 4)
	DisplayScale.refresh()
	await ShotUtil.until(get_tree(), func() -> bool: return window.size == target, 2.0)
	await ShotUtil.frames(get_tree(), 2)
	_canvas = get_tree().root.content_scale_size
	_factor = DisplayScale.current_factor
	if canvas != Vector2i.ZERO and _canvas != canvas:
		print("SCREENSHOT note: asked for a %dx%d canvas, got %dx%d (window %s)" % [canvas.x, canvas.y, _canvas.x,
				_canvas.y, window.size])


func _teardown_world() -> void:
	UiMotion.motion_held = false
	SaveManager.use_store(UserFileStore.new(SaveManager.SAVE_DIR))
	App.menu_scene_path = _old_menu_path
	App.dungeon_scene_path = _old_dungeon_path
	if FileAccess.file_exists(SETTINGS_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_FILE))
	Settings.file_path = _old_settings_file
	Settings.load_settings()
	Settings.apply_controls()


# --- Ending ---------------------------------------------------------------------------------------------------------


func _finish() -> void:
	if _finished:
		return
	if _failures.is_empty():
		print("SCREENSHOT OK %d" % _written)
		_quit(0)
	else:
		print("SCREENSHOT FAIL %s" % " ; ".join(_failures))
		_quit(1)


func _fail_now(reason: String) -> void:
	_failures = PackedStringArray([reason])
	_finish()


func _quit(code: int) -> void:
	_finished = true
	get_tree().quit(code)


func _on_watchdog() -> void:
	if _finished:
		return
	_failures.append("the run exceeded %d s" % int(RUN_TIMEOUT))
	_finish()
