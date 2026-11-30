class_name SummaryClockBar
extends Control
## The Run Summary's miniature corruption bar (GDD §3 "Run Summary: Clock"; phase C5): the turns spent of the maximum
## as a fill in the boss's colour over the trough, the 6 stage ticks, and a marker above the bar for each key moment of
## RunResult.clock_marks: every 5th level (`xp`), each Lair Intel gain and each structure destroyed (the boss's colour),
## the boss first seen (`danger`), the ending (`gold`). Drawn with UiPalette tokens and the BossDef's colour. It
## takes no input.

## The bar's height and the markers' size (px).
const BAR := 8
const MARK := Vector2(3.0, 6.0)

var _spent: int = 0
var _max_turns: int = 1200
var _stages: int = 6
var _colour: Color = UiPalette.BOSS_MORVATH
var _marks: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(120, BAR + MARK.y + 4)


## Shows [param spent] of [param max_turns] turns in [param colour], [param stages] ticks and [param mark_list]
## ({round, kind, text}).
func show_clock(spent: int, max_turns: int, colour: Color, mark_list: Array[Dictionary], stages: int = 6) -> void:
	_spent = spent
	_max_turns = maxi(1, max_turns)
	_stages = maxi(1, stages)
	_colour = colour
	_marks = mark_list.duplicate()
	queue_redraw()


## The markers shown (tests).
func marks() -> Array[Dictionary]:
	return _marks.duplicate()


## A marker's colour by its kind.
static func mark_color(kind: StringName, boss_colour: Color) -> Color:
	match kind:
		&"level":
			return UiPalette.XP
		&"intel", &"structure":
			return boss_colour
		&"boss_seen":
			return UiPalette.DANGER
		&"ending":
			return UiPalette.GOLD
	return UiPalette.TEXT_DIM


func _draw() -> void:
	var top := MARK.y + 4.0
	var bar := Rect2(0.0, top, size.x, BAR)
	draw_rect(bar, UiPalette.TRACK)
	var fill := clampf(float(_spent) / _max_turns, 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(floorf(bar.size.x * fill), BAR)), Color(_colour, 0.75))
	draw_rect(bar, UiPalette.LINE_2, false, 1.0)
	for i: int in range(1, _stages):
		var x := floorf(bar.size.x * i / _stages)
		draw_rect(Rect2(x, top, 1.0, BAR), UiPalette.STAGE)
	for mark: Dictionary in _marks:
		var x := floorf(bar.size.x * clampf(float(mark.get("round", 0)) / _max_turns, 0.0, 1.0))
		draw_rect(Rect2(x - 1.0, 0.0, MARK.x, MARK.y), mark_color(StringName(mark.get("kind", &"")), _colour))

