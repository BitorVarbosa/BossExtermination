class_name UiSpinner
extends Control
## The busy indicator (UI_DESIGN 4.1, 4.25, 8.4): three 2×2 squares lit in turn, one step every 0.15 s, in the
## Spinner variation's [code]lit[/code] and [code]unlit[/code] colours. Shown beside "Saving…" in a busy dialog and
## beside the boot status. Mouse-transparent.

## Seconds per step.
const STEP_SECONDS := 0.15
## Side of one square.
const DOT := 2
## Space between squares.
const GAP := 2

var _step: int = 0
var _elapsed: float = 0.0


func _init() -> void:
	theme_type_variation = &"Spinner"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(DOT * 3 + GAP * 2, 13)


## The lit square (0..2).
func step_index() -> int:
	return _step


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_elapsed += delta
	if _elapsed >= STEP_SECONDS:
		_elapsed = fmod(_elapsed, STEP_SECONDS)
		_step = (_step + 1) % 3
		queue_redraw()


func _draw() -> void:
	var lit := get_theme_color(&"lit")
	var unlit := get_theme_color(&"unlit")
	var top := floorf((size.y - DOT) / 2.0)
	for i in 3:
		draw_rect(Rect2(i * (DOT + GAP), top, DOT, DOT), lit if i == _step else unlit)
