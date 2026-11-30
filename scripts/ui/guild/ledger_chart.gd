class_name LedgerChart
extends Control
## The Ledger tab's chart (UI_DESIGN 13.17; DECISIONS GU18): income against payroll for the last ten runs, a pair of
## bars per run with its net above and its day under, the next run's payroll as a dashed bar in an eleventh slot, the
## legend at the top right and the chosen run framed. Custom-drawn from UiPalette's tokens like the other drawn widgets
## (PartyMarks, MapPainter), so the pixel-art skin can recolour it there. Focusable: Left/Right choose a run (and a
## click on a pair), which the Ledger tab's Run panel shows.

## The chosen run changed (an index into [member entries]).
signal run_chosen(index: int)

## The y of the plot's top inside the control (the legend sits above it).
const PLOT_TOP := 18
## The space under the baseline for the day labels.
const BASELINE_GAP := 16
## The axis labels' gutter.
const GUTTER := 26
## A bar's width and the gap between a pair's two bars.
const BAR := 14
const BAR_GAP := 2
## The slots across the plot: ten runs and the next run.
const SLOTS := 11
## The step of the grid lines, in gold.
const GRID_STEP := 50

## The entries shown, oldest first (at most ten).
var entries: Array[Dictionary] = []
## The next run's payroll (the last party's), or -1 for none.
var next_payroll: int = -1
## The chosen entry (-1 = none).
var selected: int = -1


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


## Shows [param shown] (oldest first) with [param next] as the next run's payroll, the newest chosen.
func show_entries(shown: Array[Dictionary], next: int) -> void:
	entries = shown
	next_payroll = next
	selected = entries.size() - 1
	queue_redraw()


## Chooses the entry [param index] (clamped) and says so.
func choose(index: int) -> void:
	if entries.is_empty():
		return
	var wanted := clampi(index, 0, entries.size() - 1)
	if wanted == selected:
		return
	selected = wanted
	queue_redraw()
	run_chosen.emit(selected)


## The gold scale's top: the largest bar rounded up to the next GRID_STEP (at least one step).
func scale_top() -> int:
	var largest := maxi(0, next_payroll)
	for e: Dictionary in entries:
		largest = maxi(largest, maxi(Ledger.income(e), Ledger.payroll(e)))
	@warning_ignore("integer_division")
	return maxi(GRID_STEP, ((largest + GRID_STEP - 1) / GRID_STEP) * GRID_STEP)


## The x of slot [param index]'s pair (its income bar's left edge).
func slot_x(index: int) -> float:
	var pitch := (size.x - GUTTER) / float(SLOTS)
	return floorf(GUTTER + pitch * index + (pitch - (2 * BAR + BAR_GAP)) / 2.0)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_left", true, true):
		choose(selected - 1)
		accept_event()
	elif event.is_action_pressed(&"ui_right", true, true):
		choose(selected + 1)
		accept_event()
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		var pitch := (size.x - GUTTER) / float(SLOTS)
		var index := floori((button.position.x - GUTTER) / pitch)
		if index >= 0 and index < entries.size():
			choose(index)
		grab_focus()
		accept_event()


func _draw() -> void:
	var font := get_theme_font(&"font", &"MicroLabel")
	var font_size := get_theme_font_size(&"font_size", &"MicroLabel")
	_draw_legend(font, font_size)
	if entries.is_empty() and next_payroll < 0:
		return
	var baseline := floorf(size.y - BASELINE_GAP)
	var top := scale_top()
	var per_gold := maxf(0.0, baseline - PLOT_TOP - 12.0) / float(top)
	for step: int in range(0, top + 1, GRID_STEP):
		var y := baseline - floorf(step * per_gold)
		draw_line(Vector2(GUTTER, y + 0.5), Vector2(size.x, y + 0.5), UiPalette.BORDER_HI if step == 0
				else UiPalette.MM_FLOOR)
		draw_string(font, Vector2(0, y + 4), str(step), HORIZONTAL_ALIGNMENT_RIGHT, GUTTER - 4, font_size,
				UiPalette.TEXT_DIM)
	for i: int in entries.size():
		var e := entries[i]
		var x := slot_x(i)
		var income := floorf(Ledger.income(e) * per_gold)
		var payroll := floorf(Ledger.payroll(e) * per_gold)
		if income > 0.0:
			draw_rect(Rect2(x, baseline - income, BAR, income), UiPalette.SUCCESS)
		if payroll > 0.0:
			draw_rect(Rect2(x + BAR + BAR_GAP, baseline - payroll, BAR, payroll), UiPalette.DANGER)
		var net := Ledger.net(e)
		var label_y := baseline - maxf(income, payroll) - 3.0
		draw_string(font, Vector2(x - 8, label_y), ("+%d" % net) if net >= 0 else "-%d" % -net,
				HORIZONTAL_ALIGNMENT_CENTER, 2 * BAR + BAR_GAP + 16, font_size,
				UiPalette.SUCCESS if net >= 0 else UiPalette.DANGER)
		draw_string(font, Vector2(x - 8, baseline + 12), _day(e), HORIZONTAL_ALIGNMENT_CENTER, 2 * BAR + BAR_GAP + 16,
				font_size, UiPalette.TEXT if i == entries.size() - 1 else UiPalette.TEXT_MUTED)
		if i == selected:
			var frame_top := label_y - 10.0
			draw_rect(Rect2(x - 4.5, frame_top + 0.5, 2 * BAR + BAR_GAP + 8, baseline - frame_top + 1), UiPalette.ACCENT,
					false, 1.0)
	if next_payroll >= 0:
		var x := slot_x(SLOTS - 1) + floorf((BAR + BAR_GAP) / 2.0)
		var height := floorf(next_payroll * per_gold)
		_dashed_rect(Rect2(x + 0.5, baseline - height + 0.5, BAR - 1, height - 1), UiPalette.DANGER)
		draw_string(font, Vector2(x - 16, baseline - height - 3), str(next_payroll), HORIZONTAL_ALIGNMENT_CENTER,
				BAR + 32, font_size, UiPalette.DANGER)
		draw_string(font, Vector2(x - 16, baseline + 12), "NEXT", HORIZONTAL_ALIGNMENT_CENTER, BAR + 32, font_size,
				UiPalette.TEXT_MUTED)


# The legend at the top right: an income square, a payroll square, a dashed next-run square, each with its word.
func _draw_legend(font: Font, font_size: int) -> void:
	var items := [["INCOME", 0], ["PAYROLL", 1], ["NEXT RUN", 2]]
	var x := size.x
	for k: int in range(items.size() - 1, -1, -1):
		var word := str(items[k][0])
		var width := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		x -= width
		draw_string(font, Vector2(x, 9), word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UiPalette.TEXT_MUTED)
		x -= 11
		match int(items[k][1]):
			0:
				draw_rect(Rect2(x, 2, 8, 8), UiPalette.SUCCESS)
			1:
				draw_rect(Rect2(x, 2, 8, 8), UiPalette.DANGER)
			_:
				_dashed_rect(Rect2(x + 1.5, 3.5, 5, 5), UiPalette.DANGER)
		x -= 10


# A 1-px dashed outline (3 on, 3 off) of [param rect] in [param color].
func _dashed_rect(rect: Rect2, color: Color) -> void:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for k: int in 4:
		draw_dashed_line(corners[k], corners[(k + 1) % 4], color, 1.0, 3.0, false)


# The day of the month of [param e]'s date ("29"), or "" when it has none.
static func _day(e: Dictionary) -> String:
	var date := str(e.get("date", ""))
	return str(int(date.get_slice("-", 2))) if date.get_slice_count("-") == 3 else ""
