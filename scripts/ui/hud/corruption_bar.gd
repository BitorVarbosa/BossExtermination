class_name CorruptionBar
extends Control
## Sidebar row H1 (GDD §15.2, §16.8; BE phase C3): the corruption bar, the hunt's clock at a glance. "CORRUPTION
## 412/1200" on the left and "STAGE 3/6" on the right in the micro face; the fill is the turns spent in the hunt's
## colour (the theme's CorruptionBar<Boss> variation: the boss colour at 42 % over the trough); six ticks mark the
## stages' ends and two danger notches under the bar mark 75 % and 90 %.
##
## States: a cost ghost (a travel path, a map target or a rest estimate previewed) draws the turns it would spend past
## the fill and the text reads "412 » 435"; a stage change flashes the fill white twice (2 × 0.10 s; an outline with
## Reduce flashing) and pulses the passed tick three times; from 75 % the text turns `warn` and a 1-px frame pulses
## every 1.6 s, from 90 % `danger` (the notch colour) every 0.8 s (held still with Reduce flashing). The bar draws
## itself from its variation's styleboxes and colours (no colour literal); it never moves its rect.

## The bar's size (GDD §15.2 H1).
const BAR_SIZE := Vector2(224, 15)
## The text's inset from each end.
const TEXT_INSET := 4.0
## The flash: two whites of this many seconds, as many apart.
const FLASH_SECONDS := 0.10
## The passed tick's pulses and their period.
const TICK_PULSES := 3
const TICK_PERIOD := 0.24
## The warning pulse periods (GDD §15.2: 1.6 s from 75 %, 0.8 s from 90 %).
const WARN_PERIOD := 1.6
const DANGER_PERIOD := 0.8
## The notches' height under the bar.
const NOTCH_HEIGHT := 2

var _spent: int = 0
var _max_turns: int = 1
var _stage: int = 1
var _stages: int = CorruptionClock.STAGES
var _warning: int = 0
var _warnings := PackedFloat32Array([0.75, 0.9])
var _ghost: int = 0
var _flash: bool = false
var _flash_tween: Tween = null
var _tick_pulse_tick: int = -1
var _tick_pulse_started: float = -1.0


func _init() -> void:
	theme_type_variation = &"CorruptionBar"
	custom_minimum_size = BAR_SIZE
	size = BAR_SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_NONE


## Picks the hunt's per-boss variation (CorruptionBarMorvath ...) from [param boss_id] (a BossDef id such as
## &"boss.morvath"); the plain CorruptionBar when the theme has none.
func set_boss(boss_id: StringName) -> void:
	var key := String(boss_id).trim_prefix("boss.").capitalize().replace(" ", "")
	if key == "GleamingOne":
		key = "Gleaming"
	var variation := StringName("CorruptionBar" + key)
	if has_theme_stylebox(&"fill", variation):
		theme_type_variation = variation
	else:
		theme_type_variation = &"CorruptionBar"
	queue_redraw()


## Shows [param spent] turns of [param max_turns] at [param stage] of [param stages], with the clock's
## [param warning_level] (0, 1 from 75 %, 2 from 90 %) and its warning shares.
func set_clock(spent: int, max_turns: int, stage: int, stages: int, warning_level: int,
		warnings: PackedFloat32Array = PackedFloat32Array([0.75, 0.9])) -> void:
	_spent = maxi(spent, 0)
	_max_turns = maxi(max_turns, 1)
	_stage = stage
	_stages = maxi(stages, 1)
	_warning = warning_level
	_warnings = warnings
	set_process(_warning > 0 or _tick_pulse_started >= 0.0)
	queue_redraw()


## The cost ghost: [param turns] the previewed travel, map target or rest would spend (0 hides it).
func set_ghost(turns: int) -> void:
	if turns == _ghost:
		return
	_ghost = maxi(turns, 0)
	queue_redraw()


## The ghost's turns (tests).
func ghost() -> int:
	return _ghost


## A stage change (GDD §16.8 HUD): the fill flashes white twice (an outline with Reduce flashing) and the tick the
## count just passed pulses three times.
func flash_stage(new_stage: int) -> void:
	_tick_pulse_tick = clampi(new_stage - 1, 1, _stages)
	_tick_pulse_started = UiMotion.now()
	set_process(true)
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_set_flash(true)
	_flash_tween = create_tween()
	_flash_tween.tween_interval(FLASH_SECONDS)
	_flash_tween.tween_callback(_set_flash.bind(false))
	_flash_tween.tween_interval(FLASH_SECONDS)
	_flash_tween.tween_callback(_set_flash.bind(true))
	_flash_tween.tween_interval(FLASH_SECONDS)
	_flash_tween.tween_callback(_set_flash.bind(false))


## Whether the stage flash is drawn now (tests).
func is_flashing() -> bool:
	return _flash


## The left text ("CORRUPTION 412/1200", "CORRUPTION 412 » 435" with a ghost).
func left_text() -> String:
	if _ghost > 0:
		return "CORRUPTION %d » %d" % [_spent, mini(_spent + _ghost, _max_turns)]
	return "CORRUPTION %d/%d" % [_spent, _max_turns]


## The right text ("STAGE 3/6").
func right_text() -> String:
	return "STAGE %d/%d" % [_stage, _stages]


## The theme colour the text draws in now: `warn` from 75 %, `notch` (danger) from 90 %, else the font colour.
func text_color() -> Color:
	if _warning >= 2:
		return get_theme_color(&"notch")
	if _warning >= 1:
		return get_theme_color(&"warn")
	return get_theme_color(&"font_color")


## The x of tick [param index] (1 … stages − 1) inside the bar.
func tick_x(index: int) -> int:
	var inner := _inner()
	return int(inner.position.x + floorf(inner.size.x * float(index) / float(_stages)))


func _process(_delta: float) -> void:
	if _tick_pulse_started >= 0.0 and UiMotion.now() - _tick_pulse_started > TICK_PULSES * TICK_PERIOD:
		_tick_pulse_started = -1.0
		_tick_pulse_tick = -1
	if _warning <= 0 and _tick_pulse_started < 0.0:
		set_process(false)
	queue_redraw()


func _set_flash(on: bool) -> void:
	_flash = on
	queue_redraw()


func _inner() -> Rect2:
	var back := get_theme_stylebox(&"background")
	var rect := Rect2(Vector2.ZERO, size)
	if back == null:
		return rect.grow(-1.0)
	return Rect2(rect.position + Vector2(back.get_margin(SIDE_LEFT), back.get_margin(SIDE_TOP)),
			rect.size - back.get_minimum_size())


func _width_for(turns: int) -> int:
	var inner := _inner()
	if turns <= 0:
		return 0
	return clampi(floori(inner.size.x * clampf(float(turns) / float(_max_turns), 0.0, 1.0)), 1, int(inner.size.x))


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var back := get_theme_stylebox(&"background")
	if back != null:
		draw_style_box(back, rect)
	var inner := _inner()
	var fill_width := _width_for(_spent)
	var fill := get_theme_stylebox(&"fill")
	if fill_width > 0 and fill != null:
		draw_style_box(fill, Rect2(inner.position, Vector2(fill_width, inner.size.y)))
	if _ghost > 0:
		var ghost_width := _width_for(mini(_spent + _ghost, _max_turns))
		if ghost_width > fill_width:
			var ghost_rect := Rect2(inner.position.x + fill_width, inner.position.y, ghost_width - fill_width,
					inner.size.y)
			_draw_stripes(ghost_rect, get_theme_color(&"ghost"))
	var flash_ink := get_theme_color(&"flash")
	if _flash and fill_width > 0:
		if UiMotion.reduce_flashing():
			_outline(Rect2(inner.position, Vector2(fill_width, inner.size.y)), flash_ink)
		else:
			draw_rect(Rect2(inner.position, Vector2(fill_width, inner.size.y)), flash_ink)
	var tick_ink := get_theme_color(&"tick")
	for index in range(1, _stages):
		var x := tick_x(index)
		var ink := tick_ink
		if index == _tick_pulse_tick and _tick_pulse_started >= 0.0 and not UiMotion.reduce_flashing():
			var phase := fmod(UiMotion.now() - _tick_pulse_started, TICK_PERIOD) / TICK_PERIOD
			ink = tick_ink.lerp(flash_ink, 1.0 - phase)
		draw_rect(Rect2(x, inner.position.y, 1, inner.size.y), ink)
	var notch_ink := get_theme_color(&"notch")
	for share: float in _warnings:
		var x := int(inner.position.x + floorf(inner.size.x * share))
		draw_rect(Rect2(x, size.y - NOTCH_HEIGHT, 1, NOTCH_HEIGHT), notch_ink)
	if _warning > 0:
		var period := DANGER_PERIOD if _warning >= 2 else WARN_PERIOD
		var alpha := 1.0 if UiMotion.reduce_flashing() else 0.5 + 0.5 * cos(TAU * UiMotion.now() / period)
		var ink := text_color()
		_outline(rect, Color(ink, ink.a * alpha))
	_draw_text()


func _draw_text() -> void:
	var font := get_theme_font(&"font")
	if font == null:
		return
	var font_size := get_theme_font_size(&"font_size")
	var outline := get_theme_constant(&"outline_size")
	var outline_ink := get_theme_color(&"font_outline_color")
	var ink := text_color()
	var spare := size.y - font.get_height(font_size)
	var baseline := (floorf(spare / 2.0) if spare > 2.0 else 0.0) + floorf(font.get_ascent(font_size))
	var left := left_text()
	var right := right_text()
	var right_width := font.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_text(font, Vector2(TEXT_INSET, baseline), left, font_size, ink, outline_ink, outline)
	_text(font, Vector2(floorf(size.x - TEXT_INSET - right_width), baseline), right, font_size, ink, outline_ink,
			outline)


func _text(font: Font, spot: Vector2, text: String, font_size: int, ink: Color, outline_ink: Color,
		outline: int) -> void:
	if outline > 0:
		draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, outline_ink)
	draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


# Diagonal 1-px stripes every 3 px in [param ink] inside [param rect] (the cost ghost).
func _draw_stripes(rect: Rect2, ink: Color) -> void:
	var r := Rect2(rect.position.floor(), rect.size.floor())
	draw_rect(r, Color(ink, ink.a * 0.35))
	var height := int(r.size.y)
	for x0 in range(int(r.position.x) - height, int(r.end.x), 3):
		for dy in height:
			var x := x0 + dy
			if x >= int(r.position.x) and x < int(r.end.x):
				draw_rect(Rect2(x, r.position.y + dy, 1, 1), ink)


func _outline(rect: Rect2, ink: Color) -> void:
	var r := Rect2(rect.position.floor(), rect.size.floor())
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), ink)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), ink)
	draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), ink)
	draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), ink)
