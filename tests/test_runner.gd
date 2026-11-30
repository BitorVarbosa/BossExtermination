extends Node
## Headless test runner. Discovers res://tests/test_*.gd scripts that extend [TestCase] and runs every
## method named [code]test_*[/code] (awaiting coroutines), printing one PASS/FAIL line per test and
## "TESTS: <passed> passed, <failed> failed"; the process exit code is the number of failures.
## A test fails when it records an assertion failure or when an engine/script error is logged while it
## runs (beyond [method TestCase.expect_errors]).
##
## Usage: godot --headless --path . res://tests/test_runner.tscn
## Optional user argument to run only some scripts: -- --tests=test_core,test_board
## Adapted from UltraCrack tests/test_runner.gd.
##
## Two clock rules (2026-10-30, docs/status/test_gate.md):
## - The watchdog is per test and counts real time: a whole-run limit had to grow with the suite and stopped a
##   healthy run on a slower computer, while a hung test is what it is there to catch. A test that runs longer than
##   [constant TEST_TIMEOUT] real seconds fails and ends the run (its coroutine can't be cancelled). The whole run's
##   limit is the wrapper's --timeout. Before the result line, a TIME line lists the slowest files and test.
## - The game clock follows the real one. Godot advances a frame's game time by at most max_physics_steps_per_frame
##   physics ticks (8, 133 ms) and repays the rest over the next frames at up to 133 ms of game time per frame, so
##   after the suite's long synchronous tests every timer and tween ran many times faster than real time for minutes:
##   a 0.3 s wait ended inside a dialog's real-time grace, a 1.2 s wait before the real clock had moved a second. No
##   game script uses physics processing, so the runner lifts the cap.

const TESTS_DIR := "res://tests/"
const SKIPPED_FILES: Array[String] = ["test_runner.gd", "test_case.gd"]
## Per-test watchdog in real seconds.
const TEST_TIMEOUT := 120.0
## How many of the slowest files the TIME line lists.
const SLOWEST_LISTED := 8
## The physics steps a frame may run, so a long frame's whole delta is game time at once (see above).
const MAX_PHYSICS_STEPS := 1000000


class ErrorCapture extends Logger:
	var messages: PackedStringArray = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var text := rationale if not rationale.is_empty() else code
		_mutex.lock()
		messages.append("%s (%s:%d %s)" % [text, file, line, function])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> PackedStringArray:
		_mutex.lock()
		var out := messages.duplicate()
		messages.clear()
		_mutex.unlock()
		return out


var _passed := 0
var _failed := 0
var _finished := false
## The running test, "file::method", and when it started (real milliseconds), for the watchdog.
var _running := ""
var _test_started_ms := 0
## Real milliseconds spent per file, and the slowest test so far, for the TIME line.
var _file_ms: Dictionary[String, int] = {}
var _slowest_test := ""
var _slowest_test_ms := 0
var _run_started_ms := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.max_physics_steps_per_frame = MAX_PHYSICS_STEPS
	_run_started_ms = Time.get_ticks_msec()
	var watchdog := Timer.new()
	watchdog.wait_time = 1.0
	watchdog.process_mode = Node.PROCESS_MODE_ALWAYS
	watchdog.timeout.connect(_on_watchdog)
	add_child(watchdog)
	watchdog.start()
	_run.call_deferred()


func _run() -> void:
	var capture := ErrorCapture.new()
	OS.add_logger(capture)
	var filter := _filter_from_args()
	for file in _test_files():
		if not filter.is_empty() and not filter.has(file.get_basename()):
			continue
		var started := Time.get_ticks_msec()
		await _run_file(file, capture)
		if _finished:
			return
		_file_ms[file.get_basename()] = Time.get_ticks_msec() - started
	OS.remove_logger(capture)
	_finish()


func _run_file(file: String, capture: ErrorCapture) -> void:
	capture.take()
	var script := load(TESTS_DIR + file) as GDScript
	if script == null or not script.can_instantiate():
		_report(false, file, "<load>", capture.take())
		return
	var instance: Variant = script.new()
	if not instance is TestCase:
		return
	var test_case := instance as TestCase
	test_case.tree = get_tree()
	var seen := {}
	for method in script.get_script_method_list():
		var method_name: String = method["name"]
		if not method_name.begins_with("test_") or seen.has(method_name):
			continue
		seen[method_name] = true
		test_case.current_test = method_name
		test_case.failures = PackedStringArray()
		test_case.expected_errors = 0
		capture.take()
		_running = "%s::%s" % [file.get_basename(), method_name]
		_test_started_ms = Time.get_ticks_msec()
		# Overrides of before_each() / after_each() may be coroutines: the awaits are needed.
		@warning_ignore("redundant_await")
		await test_case.before_each()
		await test_case.call(method_name)
		@warning_ignore("redundant_await")
		await test_case.after_each()
		if _finished:
			return
		var spent := Time.get_ticks_msec() - _test_started_ms
		if spent > _slowest_test_ms:
			_slowest_test_ms = spent
			_slowest_test = _running
		var errors := capture.take()
		var problems := test_case.failures.duplicate()
		if errors.size() > test_case.expected_errors:
			for e in errors:
				problems.append("engine error: " + e)
		elif errors.size() < test_case.expected_errors:
			problems.append("expected %d engine error(s), got %d" % [test_case.expected_errors, errors.size()])
		_report(problems.is_empty(), file, method_name, problems)


func _report(ok: bool, file: String, test_name: String, problems: PackedStringArray) -> void:
	if ok:
		_passed += 1
		print("PASS %s::%s" % [file.get_basename(), test_name])
		return
	_failed += 1
	print("FAIL %s::%s" % [file.get_basename(), test_name])
	for p in problems:
		print("    " + p)


func _finish() -> void:
	if _finished:
		return
	_finished = true
	_print_time()
	print("TESTS: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(_failed)


## Once a second (a check, not a measure: the decision reads the real clock): ends the run when the running test has
## taken longer than [constant TEST_TIMEOUT] real seconds.
func _on_watchdog() -> void:
	if _finished or _running.is_empty() or Time.get_ticks_msec() - _test_started_ms <= int(TEST_TIMEOUT * 1000.0):
		return
	print("FAIL %s" % _running)
	print("    watchdog: the test ran longer than %d s; the run stops here" % int(TEST_TIMEOUT))
	_failed += 1
	_finish()


## Prints the run's real time, its slowest files and its slowest test on one line (never a result line).
func _print_time() -> void:
	var names: Array[String] = []
	names.assign(_file_ms.keys())
	names.sort_custom(func(a: String, b: String) -> bool: return _file_ms[a] > _file_ms[b])
	var parts: PackedStringArray = []
	for i in mini(SLOWEST_LISTED, names.size()):
		parts.append("%s %.1f s" % [names[i], _file_ms[names[i]] / 1000.0])
	print("TIME %.1f s for %d files; slowest: %s; slowest test: %s %.1f s" % [
			(Time.get_ticks_msec() - _run_started_ms) / 1000.0, _file_ms.size(), ", ".join(parts), _slowest_test,
			_slowest_test_ms / 1000.0])


func _test_files() -> PackedStringArray:
	var files: PackedStringArray = []
	var dir := DirAccess.open(TESTS_DIR)
	if dir == null:
		return files
	for file in dir.get_files():
		if file.begins_with("test_") and file.get_extension() == "gd" and not SKIPPED_FILES.has(file):
			files.append(file)
	files.sort()
	return files


func _filter_from_args() -> PackedStringArray:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tests="):
			return arg.trim_prefix("--tests=").split(",", false)
	return PackedStringArray()
