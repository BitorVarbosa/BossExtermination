extends TestCase
## DisplayScale (DECISIONS T3): the integer factor is round(min(w / 960, h / 540)) or the UI-scale setting, capped so
## the logical canvas never drops below 800x450, and the root window shows floor(window / factor) logical pixels. A
## window-mode change never shrinks the UI: the factor is held while the window changes, and a normal window is sized
## to show the factor that was on screen.

const DisplayScaleScript := preload("res://scripts/game/display_scale.gd")

## A 1920x1200 screen's usable area less a normal window's frame (measured on the second computer, 2026-10-28).
const ROOM_1200 := Vector2i(1898, 1072)
## A 3840x2160 screen's usable area less the frame.
const ROOM_4K := Vector2i(3818, 2032)

var _saved_size := Vector2i.ZERO


func before_each() -> void:
	_saved_size = tree.root.size


func after_each() -> void:
	DisplayScale.end_hold()
	tree.root.size = _saved_size
	DisplayScale.refresh()


func test_the_factor_table() -> void:
	var table := {
		Vector2i(1920, 1080): 2,
		Vector2i(1920, 1009): 2,
		Vector2i(1600, 900): 2,
		Vector2i(1366, 768): 1,
		Vector2i(2560, 1440): 3,
		Vector2i(3840, 2160): 4,
		Vector2i(3840, 2066): 4,
		Vector2i(1280, 720): 1,
		Vector2i(960, 540): 1,
		Vector2i(800, 450): 1,
		Vector2i(640, 360): 1,
	}
	for window_size: Vector2i in table:
		assert_eq(DisplayScaleScript.factor_for(window_size, 0), table[window_size], "%s" % window_size)


func test_the_ui_scale_setting_overrides_the_automatic_factor() -> void:
	assert_eq(DisplayScaleScript.factor_for(Vector2i(1920, 1080), 1), 1)
	assert_eq(DisplayScaleScript.factor_for(Vector2i(3840, 2160), 2), 2)
	assert_eq(DisplayScaleScript.factor_for(Vector2i(3840, 2160), 3), 3)
	assert_eq(DisplayScaleScript.factor_for(Vector2i(2560, 1440), 1), 1)


func test_no_factor_shrinks_the_canvas_below_800x450() -> void:
	assert_eq(DisplayScaleScript.factor_for(Vector2i(1536, 864), 0), 1, "rounding alone would give x2 (768x432)")
	assert_eq(DisplayScaleScript.factor_for(Vector2i(1366, 768), 3), 1, "an override is capped too")
	assert_eq(DisplayScaleScript.factor_for(Vector2i(1920, 1080), 4), 2)
	assert_eq(DisplayScaleScript.max_factor_for(Vector2i(1600, 900)), 2)
	assert_eq(DisplayScaleScript.max_factor_for(Vector2i(100, 100)), 1)
	for width: int in range(800, 4000, 37):
		var window_size := Vector2i(width, floori(width * 9.0 / 16.0))
		var factor := DisplayScaleScript.factor_for(window_size, 0)
		var logical := DisplayScaleScript.logical_size_for(window_size, factor)
		assert_true(logical.x >= 800 and logical.y >= 450, "%s at x%d shows %s" % [window_size, factor, logical])


func test_the_logical_size_is_the_window_divided_by_the_factor() -> void:
	assert_eq(DisplayScaleScript.logical_size_for(Vector2i(1920, 1009), 2), Vector2i(960, 504))
	assert_eq(DisplayScaleScript.logical_size_for(Vector2i(2560, 1440), 3), Vector2i(853, 480))
	assert_eq(DisplayScaleScript.logical_size_for(Vector2i(3840, 2160), 4), Vector2i(960, 540))
	assert_eq(DisplayScaleScript.logical_size_for(Vector2i(1366, 768), 1), Vector2i(1366, 768))
	assert_eq(DisplayScaleScript.logical_size_for(Vector2i(5, 5), 0), Vector2i(5, 5), "a factor below 1 counts as 1")


func test_the_design_table() -> void:
	# UI_DESIGN 2.1: window (physical) -> factor and canvas.
	var table := [
		[Vector2i(1920, 1080), 2, Vector2i(960, 540)], [Vector2i(1920, 1009), 2, Vector2i(960, 504)],
		[Vector2i(1600, 900), 2, Vector2i(800, 450)], [Vector2i(1440, 900), 1, Vector2i(1440, 900)],
		[Vector2i(1366, 768), 1, Vector2i(1366, 768)], [Vector2i(1280, 720), 1, Vector2i(1280, 720)],
		[Vector2i(2560, 1440), 3, Vector2i(853, 480)], [Vector2i(3440, 1440), 3, Vector2i(1146, 480)],
		[Vector2i(2560, 1080), 2, Vector2i(1280, 540)], [Vector2i(1920, 1200), 2, Vector2i(960, 600)],
		[Vector2i(3840, 2160), 4, Vector2i(960, 540)],
	]
	for row: Array in table:
		var factor := DisplayScaleScript.factor_for(row[0], 0)
		assert_eq(factor, row[1], "%s factor" % row[0])
		assert_eq(DisplayScaleScript.logical_size_for(row[0], factor), row[2], "%s canvas" % row[0])


func test_a_window_without_area_is_not_laid_out() -> void:
	assert_false(DisplayScaleScript.is_drawable(Vector2i(0, 0)), "a minimized window")
	assert_false(DisplayScaleScript.is_drawable(Vector2i(1920, 0)))
	assert_true(DisplayScaleScript.is_drawable(Vector2i(1, 1)))
	assert_eq(DisplayScaleScript.MIN_LOGICAL_SIZE, Vector2i(800, 450), "also the OS minimum window size")


func test_the_autoload_applies_its_factor_to_the_root_window() -> void:
	DisplayScale.refresh()
	var root := tree.root
	var ui_scale := int(Settings.get_value(Settings.UI_SCALE))
	assert_eq(DisplayScale.current_factor, DisplayScale.compute_factor(root.size, ui_scale))
	assert_eq(root.content_scale_size, DisplayScaleScript.logical_size_for(root.size, DisplayScale.current_factor))
	assert_eq(root.content_scale_stretch, Window.CONTENT_SCALE_STRETCH_INTEGER)
	assert_eq(root.content_scale_aspect, Window.CONTENT_SCALE_ASPECT_EXPAND)


# A content-scale change inside the root's size_changed re-enters its viewport update, whose outer call then attaches
# the canvas with the old scale's rect: a resized or maximized window drew the UI letterboxed while clicks mapped
# through the new transform (2026-11-03). A headless root never resizes, so this checks the connection is deferred.
func test_the_resize_refresh_runs_after_the_root_updates_its_viewport() -> void:
	var found := false
	for connection: Dictionary in tree.root.get_signal_connection_list(&"size_changed"):
		var callable: Callable = connection["callable"]
		if callable.get_object() == DisplayScale and callable.get_method() == &"refresh":
			found = true
			assert_true(int(connection["flags"]) & CONNECT_DEFERRED != 0, "the refresh is deferred")
	assert_true(found, "DisplayScale listens to the root's size_changed")


func test_a_normal_window_is_sized_to_keep_the_factor_on_screen() -> void:
	# [factor on screen before the change, UI scale, the window the OS restored, room, the window it gets]
	var table := [
		[2, 0, Vector2i(1600, 900), ROOM_1200, Vector2i(1600, 900), "already x2: the player's size is kept"],
		[2, 0, Vector2i(1600, 898), ROOM_1200, ROOM_1200, "2 px short of x2 (leaving a maximised window)"],
		[2, 2, Vector2i(1000, 600), ROOM_1200, ROOM_1200, "a fixed x2 in a x1 window"],
		[1, 0, Vector2i(1000, 600), ROOM_1200, Vector2i(1000, 600), "x1 fits any window"],
		[3, 0, Vector2i(1600, 900), ROOM_4K, Vector2i(2880, 1620), "a 4K screen's x3: the reference canvas at x3"],
		[4, 0, Vector2i(1600, 900), ROOM_4K, ROOM_4K, "x4 takes the whole room"],
		[4, 4, Vector2i(1600, 900), ROOM_4K, ROOM_4K, "a fixed x4 too"],
		[2, 0, Vector2i(2000, 700), ROOM_1200, ROOM_1200, "never wider than the room"],
		[3, 3, Vector2i(1600, 900), Vector2i(2538, 1328), Vector2i(2538, 1328),
				"a screen too small for x3 in a window: the largest window it holds"],
	]
	for row: Array in table:
		var got := DisplayScaleScript.windowed_size_for(row[0], row[1], row[2], row[3])
		assert_eq(got, row[4], str(row[5]))
		if DisplayScaleScript.factor_for(row[3], row[1]) >= row[0]:
			assert_true(DisplayScaleScript.factor_for(got, row[1]) >= row[0], "%s: shows x%d" % [row[5], row[0]])
	assert_eq(DisplayScaleScript.factor_for(Vector2i(2538, 1328), 3), 2, "only there does the factor drop")


func test_a_fitted_window_holds_the_factor_whenever_the_screen_can() -> void:
	var rooms: Array[Vector2i] = [ROOM_1200, ROOM_4K, Vector2i(1346, 705), Vector2i(2538, 1328),
			Vector2i(3418, 1370), Vector2i(1898, 1009), Vector2i(700, 400)]
	var restored: Array[Vector2i] = [Vector2i(800, 450), Vector2i(1600, 898), Vector2i(1600, 900),
			Vector2i(1000, 600), Vector2i(2200, 700), Vector2i(3000, 1700)]
	for room: Vector2i in rooms:
		var space := room.max(DisplayScaleScript.MIN_LOGICAL_SIZE)
		for current: Vector2i in restored:
			for factor in range(1, 5):
				for ui_scale: int in [0, factor]:
					var got := DisplayScaleScript.windowed_size_for(factor, ui_scale, current, room)
					var label := "x%d (ui %d) from %s in %s: %s" % [factor, ui_scale, current, room, got]
					if DisplayScaleScript.factor_for(current, ui_scale) >= factor:
						assert_eq(got, current, label + " (already shows it)")
						continue
					assert_true(got.x >= DisplayScaleScript.MIN_LOGICAL_SIZE.x
							and got.y >= DisplayScaleScript.MIN_LOGICAL_SIZE.y, label + " (at least the minimum)")
					assert_true(got.x <= space.x and got.y <= space.y, label + " (inside the screen)")
					assert_true(got.x >= mini(current.x, space.x) and got.y >= mini(current.y, space.y),
							label + " (never shrinks)")
					if DisplayScaleScript.factor_for(space, ui_scale) >= factor:
						assert_true(DisplayScaleScript.factor_for(got, ui_scale) >= factor, label + " (keeps the factor)")


func test_a_fitted_window_is_centred_with_its_frame_on_the_usable_area() -> void:
	var usable := Rect2i(0, 0, 1920, 1128)
	var frame := Vector2i(22, 56)
	var offset := Vector2i(11, 45)
	assert_eq(DisplayScaleScript.centered_position(usable, ROOM_1200, frame, offset), Vector2i(11, 45),
			"a window filling the room: its frame at the usable area's corner (the probe's 1898x1072 at (11, 45))")
	assert_eq(DisplayScaleScript.centered_position(usable, Vector2i(1600, 900), frame, offset), Vector2i(160, 131))
	assert_eq(DisplayScaleScript.centered_position(Rect2i(1920, 0, 2560, 1400), Vector2i(1600, 900), Vector2i(16, 39),
			Vector2i(8, 31)), Vector2i(2400, 261), "on a second screen, beside the first")
	assert_eq(DisplayScaleScript.centered_position(usable, Vector2i(2000, 1200), frame, offset), Vector2i(11, 45),
			"a window larger than the usable area keeps its frame's top-left on it")


func test_a_held_window_change_keeps_the_factor_and_the_canvas() -> void:
	var root := tree.root
	root.size = Vector2i(1920, 1080)
	DisplayScale.refresh()
	assert_eq(DisplayScale.current_factor, 2)
	var canvas := root.content_scale_size
	var factors: Array[int] = []
	var on_scale := func(factor: int) -> void: factors.append(factor)
	DisplayScale.scale_changed.connect(on_scale)
	DisplayScale.begin_hold()
	assert_true(DisplayScale.is_holding())
	# The window a maximised one passes through on its way to fullscreen: alone it would be x1.
	root.size = Vector2i(1600, 898)
	DisplayScale.refresh()
	assert_eq(DisplayScale.current_factor, 2, "held: no x1 for the in-between window")
	assert_eq(root.content_scale_size, canvas, "held: the canvas does not change, so nothing re-lays out")
	assert_eq(root.content_scale_aspect, Window.CONTENT_SCALE_ASPECT_KEEP, "held: the canvas is drawn stretched")
	assert_eq(root.content_scale_stretch, Window.CONTENT_SCALE_STRETCH_FRACTIONAL)
	DisplayScale.begin_hold()
	root.size = Vector2i(1920, 1200)
	DisplayScale.end_hold()
	assert_false(DisplayScale.is_holding(), "a second begin_hold kept the first, and one end_hold ends it")
	assert_eq(DisplayScale.current_factor, 2)
	assert_eq(root.content_scale_size, Vector2i(960, 600), "settled: the canvas of the final window")
	assert_eq(root.content_scale_aspect, Window.CONTENT_SCALE_ASPECT_EXPAND)
	assert_eq(root.content_scale_stretch, Window.CONTENT_SCALE_STRETCH_INTEGER)
	DisplayScale.scale_changed.disconnect(on_scale)
	assert_eq(factors, [] as Array[int], "the factor never changed on screen")
