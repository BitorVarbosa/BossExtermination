extends Node
## Pixel-perfect scaling (autoload DisplayScale): the 960x540 logical canvas is drawn at an integer factor picked
## by rounding instead of Godot's flooring, so a maximized 1080p window is x2 and 4K is x4, unless the UI-scale
## setting forces one (DECISIONS T3, ARCHITECTURE §8). It sets the root window's content_scale_size to
## floor(window size / factor) with integer stretch and the "expand" aspect, so the factor is exact and wider windows
## show more map, and tells the UI when the factor changes.
##
## The factor never makes the logical canvas smaller than [constant MIN_LOGICAL_SIZE], the size the UI is designed to
## fit (DECISIONS T3, UI_DESIGN 2.1): rounding alone would give x2 to a 1536x864 window (768x432 logical), so the
## factor is capped at floor(min(w / 800, h / 450)). The rule is the pure static [method factor_for], tested without a
## window. The OS window itself cannot be made smaller than 800x450 physical pixels (UI_DESIGN 2.1), so shrinking a
## window lowers the factor instead of squeezing the layout; a minimized (zero-sized) window changes nothing.
##
## A change of window mode never shrinks the UI (DECISIONS T3, amended 2026-10-28): every mode change the game makes
## goes through [method change_window_mode], which holds the factor and the canvas while the OS moves the window
## through its in-between sizes (leaving a maximised window passes through the restored 1600x898 one, which alone
## would flash x1), and, when the mode is a normal window, sizes that window so it still shows the factor that was on
## screen (the OS restores the last normal size, far smaller than a fullscreen 4K screen). The factor drops only when
## the screen's usable area cannot hold it. A game started in a normal window gets the same fit for a fixed UI scale.

## Emitted after the factor changed (the window was resized, or the UI-scale setting changed).
signal scale_changed(factor: int)

## Proposed: the reference logical canvas size (DECISIONS T3).
const BASE_SIZE := Vector2i(960, 540)
## Proposed: the smallest logical canvas the UI must fit (DECISIONS T3).
const MIN_LOGICAL_SIZE := Vector2i(800, 450)
## Proposed: frames the window must keep its mode and size before a window-mode change counts as settled.
const SETTLE_FRAMES := 2
## Proposed: the most frames a window-mode change is waited for (half a second at 60 fps).
const MAX_SETTLE_FRAMES := 30

## Proposed: the factor in use (read-only; 1 until the first [method refresh]).
var current_factor: int = 1

# The factor held while a window-mode change settles (0: none), the mode asked for, and the settle counters.
var _held_factor: int = 0
var _held_mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_WINDOWED
var _held_frames: int = 0
var _stable_frames: int = 0
var _last_size := Vector2i.ZERO


func _ready() -> void:
	set_process(_held_factor > 0)
	if DisplayServer.get_name() != "headless":
		# The Window property, not DisplayServer.window_set_min_size: the root Window re-applies its own min_size
		# whenever it updates its size, which would undo a direct DisplayServer call.
		get_tree().root.min_size = MIN_LOGICAL_SIZE
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
			_fit_windowed(int(Settings.get_value(Settings.UI_SCALE)))
	# Deferred: the root emits size_changed from inside its own viewport update, which attaches the canvas to the
	# screen only after the signal. Changing the content scale there re-enters that update, and the outer call then
	# attaches the canvas with the rect of the old scale: the frame is drawn letterboxed in a stale rect while input
	# maps through the new transform, so every click lands off its button after a resize or a maximize.
	get_tree().root.size_changed.connect(refresh, CONNECT_DEFERRED)
	Settings.changed.connect(_on_setting_changed)
	refresh()


func _process(_delta: float) -> void:
	if _held_factor == 0:
		set_process(false)
		return
	_held_frames += 1
	var window_size := DisplayServer.window_get_size()
	if window_size == _last_size and DisplayServer.window_get_mode() == _held_mode:
		_stable_frames += 1
	else:
		_stable_frames = 0
	_last_size = window_size
	if _stable_frames < SETTLE_FRAMES and _held_frames < MAX_SETTLE_FRAMES:
		return
	# Settled: the fit comes before the one refresh, so the restored window's own factor never shows for a frame.
	var keep := _held_factor
	_held_factor = 0
	set_process(false)
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		_fit_windowed(keep)
	refresh()


## Proposed: puts the window in [param mode] without shrinking the UI (the class note): the factor and the canvas are
## held until the window settles, then a normal window is sized to show the factor that was on screen. Settings calls
## it for every window-mode change after startup; nothing happens in a headless run or when the mode is already set.
func change_window_mode(mode: DisplayServer.WindowMode) -> void:
	if DisplayServer.get_name() == "headless" or DisplayServer.window_get_mode() == mode:
		return
	begin_hold()
	_held_mode = mode
	_held_frames = 0
	_stable_frames = 0
	_last_size = Vector2i.ZERO
	DisplayServer.window_set_mode(mode)
	set_process(true)


## Proposed: holds the factor in use and the logical canvas while the window changes: until [method end_hold],
## [method refresh] does nothing and the root window draws its frozen canvas stretched (keep aspect, fractional), so
## no in-between window size re-lays out the UI or emits [signal scale_changed]. A second call keeps the first hold.
func begin_hold() -> void:
	if _held_factor > 0:
		return
	_held_factor = maxi(current_factor, 1)
	var root := get_tree().root
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL


## Proposed: ends [method begin_hold] and refreshes from the window's size now (nothing when no hold is on).
func end_hold() -> void:
	if _held_factor == 0:
		return
	_held_factor = 0
	set_process(false)
	refresh()


## Proposed: whether a window-mode change is being held ([method begin_hold]).
func is_holding() -> bool:
	return _held_factor > 0


## Proposed: recomputes the factor from the window size and the UI-scale setting, applies it to the root window and
## emits [signal scale_changed] when it changed. Nothing happens while the window has no area (minimized), so the
## layout never collapses to a 1x1 canvas, nor while a window-mode change is held ([method begin_hold]).
func refresh() -> void:
	if _held_factor > 0:
		return
	var root := get_tree().root
	var window_size := root.size
	if not is_drawable(window_size):
		return
	var factor := compute_factor(window_size, int(Settings.get_value(Settings.UI_SCALE)))
	var logical := logical_size_for(window_size, factor)
	if root.content_scale_mode != Window.CONTENT_SCALE_MODE_CANVAS_ITEMS:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if root.content_scale_aspect != Window.CONTENT_SCALE_ASPECT_EXPAND:
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if root.content_scale_stretch != Window.CONTENT_SCALE_STRETCH_INTEGER:
		root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
	if root.content_scale_size != logical:
		root.content_scale_size = logical
	if factor != current_factor:
		current_factor = factor
		scale_changed.emit(factor)


## Proposed: the factor rule of [method factor_for] (kept as an instance method for callers of the autoload).
func compute_factor(window_size: Vector2i, ui_scale: int) -> int:
	return factor_for(window_size, ui_scale)


## Proposed: the pure factor rule: [param ui_scale] when it is above 0, else round(min(w / 960, h / 540)); either way
## at least 1 and at most [method max_factor_for] (1920x1080 and 1920x1009 give 2, 1366x768 gives 1, 2560x1440
## gives 3, 3840x2160 gives 4).
static func factor_for(window_size: Vector2i, ui_scale: int) -> int:
	var width := maxi(window_size.x, 1)
	var height := maxi(window_size.y, 1)
	var factor := ui_scale
	if factor <= 0:
		factor = roundi(minf(float(width) / BASE_SIZE.x, float(height) / BASE_SIZE.y))
	return clampi(factor, 1, max_factor_for(window_size))


## Proposed: the largest factor that keeps the logical canvas at least [constant MIN_LOGICAL_SIZE] (at least 1).
static func max_factor_for(window_size: Vector2i) -> int:
	var by_width := floori(float(maxi(window_size.x, 1)) / MIN_LOGICAL_SIZE.x)
	var by_height := floori(float(maxi(window_size.y, 1)) / MIN_LOGICAL_SIZE.y)
	return maxi(1, mini(by_width, by_height))


## Proposed: whether a window of [param window_size] can be laid out (a minimized window reports no area).
static func is_drawable(window_size: Vector2i) -> bool:
	return window_size.x > 0 and window_size.y > 0


## Proposed: the logical canvas a [param window_size] window shows at [param factor]: floor(window size / factor).
static func logical_size_for(window_size: Vector2i, factor: int) -> Vector2i:
	var safe_factor := maxi(factor, 1)
	return Vector2i(maxi(1, floori(float(window_size.x) / safe_factor)),
			maxi(1, floori(float(window_size.y) / safe_factor)))


## Proposed: the size a normal window gets so it still shows [param factor] under [param ui_scale]: [param current]
## when it already does; otherwise factor x BASE_SIZE (the reference canvas at that factor), kept inside
## [param room] (the screen's usable area less the window frame) and never smaller than [param current] or
## MIN_LOGICAL_SIZE. A screen whose room cannot hold the factor gets the largest window that fits.
static func windowed_size_for(factor: int, ui_scale: int, current: Vector2i, room: Vector2i) -> Vector2i:
	if factor_for(current, ui_scale) >= factor:
		return current
	var space := room.max(MIN_LOGICAL_SIZE)
	return (BASE_SIZE * maxi(factor, 1)).min(space).max(current.min(space))


## Proposed: the client-area position that centres a window of [param window_size] in [param usable] (the screen's
## usable area): [param frame] is what the frame adds to the client size, [param frame_offset] the client's offset
## inside the frame; the frame's top-left never leaves the usable area.
static func centered_position(usable: Rect2i, window_size: Vector2i, frame: Vector2i,
		frame_offset: Vector2i) -> Vector2i:
	var free := (usable.size - window_size - frame).max(Vector2i.ZERO)
	return usable.position + Vector2i(floori(free.x / 2.0), floori(free.y / 2.0)) + frame_offset


## Sizes and centres a normal window so it shows [param factor] (windowed_size_for); nothing for x1, headless, or a
## window that already does.
func _fit_windowed(factor: int) -> void:
	if factor <= 1 or DisplayServer.get_name() == "headless":
		return
	var current := DisplayServer.window_get_size()
	var frame := DisplayServer.window_get_size_with_decorations() - current
	var frame_offset := DisplayServer.window_get_position() - DisplayServer.window_get_position_with_decorations()
	var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var target := windowed_size_for(factor, int(Settings.get_value(Settings.UI_SCALE)), current, usable.size - frame)
	if target == current:
		return
	var root := get_tree().root
	root.size = target
	root.position = centered_position(usable, target, frame, frame_offset)


func _on_setting_changed(key: StringName) -> void:
	if key == Settings.UI_SCALE:
		refresh()
