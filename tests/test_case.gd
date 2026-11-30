class_name TestCase
extends RefCounted
## Base class of the headless tests (see res://tests/test_runner.gd).
##
## Put tests in res://tests/test_<area>.gd: [code]extends TestCase[/code] and one method per test named
## [code]test_*[/code] (it may [code]await[/code]). Assertions collect messages; a test passes when it
## records no failure and logs no engine/script error. [method before_each] / [method after_each] run
## around every test. Autoloads are available (the runner is a normal scene).

## The running SceneTree (for awaits, timers, adding nodes).
var tree: SceneTree
## Name of the running test method.
var current_test := ""
## Failure messages of the running test.
var failures: PackedStringArray = []
## Number of engine errors the running test expects (see [method expect_errors]).
var expected_errors := 0


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func assert_true(condition: bool, message := "") -> void:
	if not condition:
		fail(message if not message.is_empty() else "expected true")


func assert_false(condition: bool, message := "") -> void:
	if condition:
		fail(message if not message.is_empty() else "expected false")


func assert_eq(actual: Variant, expected: Variant, message := "") -> void:
	if not _same(actual, expected):
		fail("%sexpected <%s> but got <%s>" % [_prefix(message), var_to_str(expected), var_to_str(actual)])


func assert_ne(actual: Variant, unexpected: Variant, message := "") -> void:
	if _same(actual, unexpected):
		fail("%sexpected anything but <%s>" % [_prefix(message), var_to_str(unexpected)])


func assert_near(actual: float, expected: float, tolerance := 0.0001, message := "") -> void:
	if is_nan(actual) or absf(actual - expected) > tolerance:
		fail("%sexpected %s +/- %s but got %s" % [_prefix(message), expected, tolerance, actual])


func assert_null(value: Variant, message := "") -> void:
	if value != null:
		fail("%sexpected null but got <%s>" % [_prefix(message), var_to_str(value)])


func assert_not_null(value: Variant, message := "") -> void:
	if value == null:
		fail("%sexpected a value but got null" % _prefix(message))


func fail(message: String) -> void:
	failures.append(message)


## Declares that the running test deliberately triggers [param count] engine errors (push_error...).
func expect_errors(count := 1) -> void:
	expected_errors += count


func wait_frames(count := 1) -> void:
	for _i in count:
		await tree.process_frame


## Waits until at least [param seconds] have passed on both clocks: the game's (timers, tweens) and the real one
## ([method Time.get_ticks_msec]: a dialog's confirm grace, the trusted clock). Neither alone is enough on a slow
## computer: a game timer made right after a long synchronous step is credited that step's time with the next frame's
## delta, so it can end at once (docs/status/test_gate.md).
func wait_seconds(seconds: float) -> void:
	var deadline := Time.get_ticks_msec() + ceili(seconds * 1000.0)
	await tree.create_timer(seconds).timeout
	while Time.get_ticks_msec() < deadline:
		await tree.process_frame


## Waits until [param condition] ([code]func() -> bool[/code]) holds, polling every frame for at most
## [param seconds] of real time. Returns whether it held (the caller asserts, with its own message).
func wait_until(condition: Callable, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + ceili(seconds * 1000.0)
	while not bool(condition.call()):
		if Time.get_ticks_msec() > deadline:
			return false
		await tree.process_frame
	return true


func _prefix(message: String) -> String:
	return "" if message.is_empty() else message + ": "


static func _same(a: Variant, b: Variant) -> bool:
	var ta := typeof(a)
	var tb := typeof(b)
	var numeric := [TYPE_INT, TYPE_FLOAT]
	if numeric.has(ta) and numeric.has(tb):
		return float(a) == float(b)
	var stringy := [TYPE_STRING, TYPE_STRING_NAME]
	if stringy.has(ta) and stringy.has(tb):
		return str(a) == str(b)
	if ta != tb:
		return false
	return a == b
