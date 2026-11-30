extends SceneTree
## Parse-checks every GDScript under res://scripts, res://tests and res://tools, and load-checks every
## scene under res://scenes and res://tests.
##
## Usage (run --import first so the global class cache knows new class_name scripts):
##   godot --headless --path . --script res://tools/check_scripts.gd
##   godot --headless -d --ignore-error-breaks --path . --script res://tools/check_scripts.gd [-- --strict --extra]
## A script fails when it does not load, does not compile (parse or analyzer error: Godot still returns
## a script object in that case, so validity is checked explicitly) or logs an error while loading.
## A scene fails when it does not load, cannot be instantiated or logs an error while doing so.
## With -d (debugger active) every script is re-analysed and its GDScript warnings are listed as
## "WARN <path>:<line> <CODE>: <message>" (headless runs never show warnings otherwise).
## ALWAYS pass --ignore-error-breaks together with -d: without it the first script error stops in the
## interactive stdout debugger ("debug>") and the run hangs until it is killed.
##   --strict  warnings count as failures.
##   --extra   also reports the opt-in typing warnings ([constant EXTRA_WARNINGS]); needs -d.
## Prints "FAIL <path>" plus the captured errors for each failure, then "CHECK OK ..." or
## "CHECK FAILED <k> ...", and exits with code k.

const SCRIPT_ROOTS: Array[String] = ["res://scripts", "res://tests", "res://tools"]
const SCENE_ROOTS: Array[String] = ["res://scenes", "res://tests"]
const MAX_MESSAGES_PER_FILE := 8
## Logger function name of the GDScript analyzer warnings (only reported when a debugger is active).
const ANALYZER_FUNCTION := "GDScript::reload"
## Warnings that are off by default but matter for a statically typed project (--extra).
const EXTRA_WARNINGS: Array[String] = [
	"untyped_declaration", "unsafe_property_access", "unsafe_method_access", "unsafe_cast",
	"unsafe_call_argument", "missing_await",
]
const WARNING_SETTING_PREFIX := "debug/gdscript/warnings/"


class Capture extends Logger:
	var errors: PackedStringArray = []
	var warnings: PackedStringArray = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		var text := rationale if not rationale.is_empty() else code
		_mutex.lock()
		if error_type != ERROR_TYPE_WARNING:
			errors.append("%s (%s:%d %s)" % [text, file, line, function])
		elif function == ANALYZER_FUNCTION:
			warnings.append("%s:%d %s: %s" % [file, line, code, text])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func clear() -> void:
		_mutex.lock()
		errors.clear()
		warnings.clear()
		_mutex.unlock()

	func take_errors() -> PackedStringArray:
		_mutex.lock()
		var out := errors.duplicate()
		errors.clear()
		_mutex.unlock()
		return out

	func take_warnings() -> PackedStringArray:
		_mutex.lock()
		var out := warnings.duplicate()
		warnings.clear()
		_mutex.unlock()
		return out


var _capture := Capture.new()
var _failed := 0
var _warning_count := 0
var _strict := false
var _done := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_strict = args.has("--strict")
	if args.has("--extra"):
		if not EngineDebugger.is_active():
			print("NOTE --extra needs -d (warnings are only reported while a debugger is active)")
		for warning in EXTRA_WARNINGS:
			ProjectSettings.set_setting(WARNING_SETTING_PREFIX + warning, 1)


# The check runs on the first frame: warning level changes reach the GDScript analyzer through the
# deferred ProjectSettings.settings_changed signal.
func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	quit(_failed)
	return false


func _run() -> void:
	var analyse_warnings := EngineDebugger.is_active()
	var scripts := _collect(SCRIPT_ROOTS, ["gd"])
	var scenes := _collect(SCENE_ROOTS, ["tscn"])
	OS.add_logger(_capture)
	for path in scripts:
		_check_script(path, analyse_warnings)
	for path in scenes:
		_check_scene(path)
	OS.remove_logger(_capture)
	var summary := "%d scripts, %d scenes" % [scripts.size(), scenes.size()]
	if analyse_warnings:
		summary += ", %d warnings" % _warning_count
	if _failed == 0:
		print("CHECK OK %s" % summary)
	else:
		print("CHECK FAILED %d (%s)" % [_failed, summary])


func _check_script(path: String, analyse_warnings: bool) -> void:
	# The running checker must not be recompiled while it executes.
	var is_self := path == (get_script() as Script).resource_path
	# CACHE_MODE_IGNORE re-parses an already loaded script in place, so its warnings and errors are
	# reported again even when an autoload compiled it before this check started.
	var mode := ResourceLoader.CACHE_MODE_REUSE
	if analyse_warnings and not is_self:
		mode = ResourceLoader.CACHE_MODE_IGNORE
	_capture.clear()
	var script := ResourceLoader.load(path, "GDScript", mode) as GDScript
	var errors := _capture.take_errors()
	var warnings := _capture.take_warnings()
	var invalid := script == null or (not script.can_instantiate() and not script.is_abstract())
	if invalid and errors.is_empty() and script != null and not is_self:
		# Compiled (and failed) before this check started: compile it again to capture why.
		script = ResourceLoader.load(path, "GDScript", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
		errors = _capture.take_errors()
		warnings = _capture.take_warnings()
	for warning in warnings:
		print("WARN " + warning)
	_warning_count += warnings.size()
	if invalid or not errors.is_empty() or (_strict and not warnings.is_empty()):
		if errors.is_empty():
			errors = PackedStringArray(["the script is invalid" if invalid else "warnings (--strict)"])
		_report_failure(path, errors)


func _check_scene(path: String) -> void:
	_capture.clear()
	var scene := ResourceLoader.load(path, "PackedScene") as PackedScene
	var invalid := scene == null or not scene.can_instantiate()
	if not invalid:
		var node := scene.instantiate()
		if node == null:
			invalid = true
		else:
			node.free()
	var errors := _capture.take_errors()
	if invalid or not errors.is_empty():
		_report_failure(path, errors if not errors.is_empty() else PackedStringArray(["the scene does not load"]))


func _report_failure(path: String, messages: PackedStringArray) -> void:
	_failed += 1
	print("FAIL %s" % path)
	for i in mini(messages.size(), MAX_MESSAGES_PER_FILE):
		print("    " + messages[i])


func _collect(roots: Array[String], extensions: Array[String]) -> PackedStringArray:
	var paths: PackedStringArray = []
	for root_path in roots:
		_collect_dir(root_path, extensions, paths)
	paths.sort()
	return paths


func _collect_dir(dir_path: String, extensions: Array[String], out: PackedStringArray) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.include_hidden = false
	for file in dir.get_files():
		if extensions.has(file.get_extension()):
			out.append(dir_path.path_join(file))
	for sub in dir.get_directories():
		if not sub.begins_with("."):
			_collect_dir(dir_path.path_join(sub), extensions, out)
