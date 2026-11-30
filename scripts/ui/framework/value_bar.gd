class_name ValueBar
extends Control
## The HP, mana and XP bars and the mini HP bars (UI_DESIGN 3.3 S8-S11, 3.6, 8.4, 9.7, 10.4), drawn from the theme
## variation in [member bar_style] (HpBar, MpBar, XpBar, MiniHpBar): the background and fill styleboxes, then the
## ghost segments that show the outcome before the commit (UI_DESIGN 1.3):
## - the recent loss (colour [code]ghost[/code]): when the value drops, the lost part stays drawn for 0.20 s, then
##   shrinks over 0.40 s;
## - health at risk ([method set_threat], colour [code]threat[/code], the [code]stripes[/code] icon tiled): the last
##   part of the fill the visible enemies can take, blinking like the cost ghost, with "-8" before the numbers;
## - the mana a cast spends ([method set_cost], colour [code]cost[/code]): the segment at the fill's end blinks
##   (0.5 s period) and the numbers read "13 » 8"; an unaffordable cost shows "(5)" in the alert colour instead;
## - a heal or gain preview ([method set_gain], colour [code]gain[/code]): the segment beyond the fill and "24 » 30".
## The text is the caption at the left ("HP") and the value right-aligned, or centred ("XP 45/132"), with a 1-px
## outline, its line box at the top of the bar ([method text_baseline]). At or below 25 % health the frame alternates with HpBarLow every 0.4 s (static with Reduce flashing).
## Heals grow the fill over 0.20 s and XP over 0.30 s; a level-up fills the XP bar, flashes it and drops it to the new
## progress ([method play_level_up]). The bar knows nothing about game rules: the HUD feeds it.

## Seconds the loss ghost holds before shrinking.
const GHOST_HOLD := 0.20
## Seconds the loss ghost takes to shrink.
const GHOST_DRAIN := 0.40
## Seconds a heal takes to grow the fill.
const GROW_SECONDS := 0.20
## Seconds the XP fill takes (UI_DESIGN 4.22, 8.4).
const XP_FILL_SECONDS := 0.30
## The cost ghost's blink period (100 % / 40 %).
const COST_BLINK := 0.5
## The low-health pulse period.
const LOW_PERIOD := 0.8
## The fraction at or below which health pulses.
const LOW_FRACTION := 0.25
## Text inset from the bar's ends.
const TEXT_INSET := 4.0
## Seconds of each of the two white flashes of a level-up, and of the pause after each (UI_DESIGN 4.22).
const LEVEL_FLASH := 0.10

## The theme variation (HpBar, MpBar, XpBar, MiniHpBar).
@export var bar_style: StringName = &"HpBar":
	set(value):
		bar_style = value
		theme_type_variation = value
		queue_redraw()
## The label at the left ("HP", "MP"); centred bars put it before the value ("XP 45/132").
@export var caption: String = "":
	set(value):
		caption = value
		queue_redraw()
## Whether the text is centred (XP) rather than caption-left, value-right.
@export var centered_text: bool = false:
	set(value):
		centered_text = value
		queue_redraw()
## Whether any text is drawn (mini bars draw none).
@export var show_text: bool = true:
	set(value):
		show_text = value
		queue_redraw()
## Health semantics: the value rounds up while alive, losses leave a ghost, and low health pulses.
@export var is_health: bool = false
## Whether the fill animates a rise (heals, XP) instead of jumping.
@export var animate_gain: bool = true
## Whether the background draws past the bar's rect (its expand margins: the Torchlit Stone skin's brass end caps,
## UI_DESIGN 31.3). A bar inside a clipping scroll area turns this off, so no cap is cut in half.
@export var end_caps: bool = true:
	set(value):
		end_caps = value
		queue_redraw()
## Addition (milestone 20 step 4; UI_DESIGN 32.6 "Counters count up"): while a gain grows the fill, the value text
## counts up with it (it reads the fill's [member displayed], rounded down) instead of jumping to the new value. The
## sidebar's XP bar sets it.
@export var count_text: bool = false

## The capless copies of the theme's backgrounds, by the theme box (shared, never changed: rule 4's spirit).
static var _capless: Dictionary = {}

## The current value.
var current: float = 0.0
## The maximum.
var maximum: float = 1.0
## The value the fill shows now (it trails [member current] while a gain animates).
var displayed: float = 0.0:
	set(value):
		displayed = value
		queue_redraw()
## The right end of the loss ghost (the value before the loss); equal to [member displayed] when there is none.
var ghost_value: float = 0.0:
	set(value):
		ghost_value = value
		queue_redraw()
## Replaces the value text ("MAX LEVEL"); "" = the numbers.
var text_override: String = "":
	set(value):
		text_override = value
		queue_redraw()

var _threat: float = 0.0
var _cost: float = 0.0
var _cost_affordable: bool = true
var _gain: float = 0.0
var _flash: bool = false
var _fill_tween: Tween = null
var _ghost_tween: Tween = null


func _init() -> void:
	theme_type_variation = bar_style
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_NONE


## Sets the value and the maximum. A drop shows the loss ghost (health); a rise grows the fill when
## [param animate] (and [member animate_gain]); otherwise the fill jumps.
func set_values(value: float, maximum_value: float, animate: bool = true) -> void:
	var before := displayed
	current = value
	maximum = maxf(maximum_value, 0.000001)
	_kill(_fill_tween)
	_flash = false
	if animate and current < before and is_health:
		displayed = current
		_start_ghost(maxf(before, ghost_value))
	elif animate and current > before and animate_gain:
		var seconds := XP_FILL_SECONDS if bar_style == &"XpBar" else GROW_SECONDS
		_fill_tween = create_tween()
		_fill_tween.tween_property(self, ^"displayed", current, seconds).set_trans(Tween.TRANS_QUAD) \
				.set_ease(Tween.EASE_OUT)
		ghost_value = maxf(ghost_value, current)
	else:
		displayed = current
		_kill(_ghost_tween)
		ghost_value = current
	queue_redraw()


## The health the visible enemies can take next turn (0 = none): the last part of the fill is striped and the amount
## precedes the numbers.
func set_threat(amount: float) -> void:
	_threat = maxf(amount, 0.0)
	queue_redraw()


## The mana a hovered or aimed cast would spend (0 = none); [param affordable] false shows "(cost)" in the alert
## colour instead of the ghost.
func set_cost(amount: float, affordable: bool = true) -> void:
	_cost = maxf(amount, 0.0)
	_cost_affordable = affordable
	queue_redraw()


## A previewed gain (a heal: the HP actually restored), drawn beyond the fill with "24 » 30".
func set_gain(amount: float) -> void:
	_gain = maxf(amount, 0.0)
	queue_redraw()


## The level-up beat of the XP bar (UI_DESIGN 4.22): the fill grows to 100 % over 0.30 s, the bar flashes white
## twice (0.10 s each, skipped with Reduce flashing), then it drops to [param next_value] of [param next_maximum] (the
## new level's progress). [method set_values] during the beat ends it at once. Returns the tween (await its
## [code]finished[/code] to chain the next beat).
func play_level_up(next_value: float, next_maximum: float) -> Tween:
	_kill(_fill_tween)
	_kill(_ghost_tween)
	_flash = false
	ghost_value = displayed
	var tween := create_tween()
	_fill_tween = tween
	tween.tween_property(self, ^"displayed", maximum, XP_FILL_SECONDS).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)
	if not _reduce_flashing():
		for _flash_index in 2:
			tween.tween_callback(_set_flash.bind(true))
			tween.tween_interval(LEVEL_FLASH)
			tween.tween_callback(_set_flash.bind(false))
			tween.tween_interval(LEVEL_FLASH)
	tween.tween_callback(_finish_level_up.bind(next_value, next_maximum))
	return tween


## Whether the level-up flash is drawn now.
func is_flashing() -> bool:
	return _flash


## Draws the loss ghost from [param from_value] down to the current value and keeps it (the UI gallery, screenshots).
func preview_ghost(from_value: float) -> void:
	_kill(_ghost_tween)
	ghost_value = maxf(from_value, displayed)


## Removes the threat, cost and gain previews.
func clear_previews() -> void:
	_threat = 0.0
	_cost = 0.0
	_gain = 0.0
	queue_redraw()


## The threat amount shown.
func threat() -> float:
	return _threat


## The cost shown.
func cost() -> float:
	return _cost


## The gain shown.
func gain() -> float:
	return _gain


## Whether the low-health pulse applies now.
func is_low() -> bool:
	return is_health and maximum > 0.0 and current > 0.0 and current / maximum <= LOW_FRACTION


## The rect inside the background frame (where the fill goes).
func inner_rect() -> Rect2:
	var back := get_theme_stylebox(&"background")
	var rect := Rect2(Vector2.ZERO, size)
	if back == null:
		return rect
	return Rect2(rect.position + Vector2(back.get_margin(SIDE_LEFT), back.get_margin(SIDE_TOP)),
			rect.size - back.get_minimum_size())


## The width in pixels the fill takes for [param value] (whole pixels; at least 1 when the value is above 0).
func width_for(value: float) -> int:
	var inner := inner_rect().size.x
	if value <= 0.0 or maximum <= 0.0:
		return 0
	return clampi(floori(inner * clampf(value / maximum, 0.0, 1.0)), 1, int(inner))


## The value text as drawn (without the threat or cost prefix).
func value_text() -> String:
	if not text_override.is_empty():
		return text_override
	var value := current
	if count_text and displayed < current:
		value = floorf(displayed)
	var shown := UiFormat.pair(value, maximum, is_health, current > 0.0)
	if _gain > 0.0:
		var now := UiFormat.health(current) if is_health else UiFormat.number(current, 0)
		var after := UiFormat.health(minf(current + _gain, maximum)) if is_health \
				else UiFormat.number(minf(current + _gain, maximum), 0)
		return UiFormat.becomes(now, after)
	if _cost > 0.0 and _cost_affordable:
		return UiFormat.becomes(UiFormat.number(current, 0), UiFormat.number(maxf(current - _cost, 0.0), 0))
	return shown


## The alert prefix drawn before the value ("-8" for a threat, "(5)" for an unaffordable cost), or "".
func alert_text() -> String:
	if _threat > 0.0 and text_override.is_empty():
		return "-" + UiFormat.amount(_threat)
	if _cost > 0.0 and not _cost_affordable and text_override.is_empty():
		return "(%s)" % UiFormat.number(_cost, 0)
	return ""


func _process(_delta: float) -> void:
	if _cost > 0.0 or _threat > 0.0 or is_low():
		queue_redraw()


## The baseline of the bar's text in its own coordinates (UI_DESIGN 9.4): the font's line box sits at the top of the
## bar, which leaves 3 px above and below the capitals inside the 1-px frame (11 for a 15-px body bar, 9 for the 13-px
## micro XP bar); a bar taller than its line box by more than its frame centres the line box instead.
func text_baseline() -> float:
	var font := get_theme_font(&"font")
	var font_size := get_theme_font_size(&"font_size")
	if font == null:
		return 0.0
	var spare := size.y - font.get_height(font_size)
	var top := floorf(spare / 2.0) if spare > 2.0 else 0.0
	return top + floorf(font.get_ascent(font_size))


## The alpha of the blinking cost and threat ghosts now: 1.0 or 0.4 every half of a 0.5-s period, 1.0 (static) with
## Reduce flashing (UI_DESIGN 8.4).
func ghost_alpha() -> float:
	return 1.0 if _reduce_flashing() or UiMotion.blink(UiMotion.now(), COST_BLINK) else 0.4


func _start_ghost(from_value: float) -> void:
	_kill(_ghost_tween)
	ghost_value = from_value
	_ghost_tween = create_tween()
	_ghost_tween.tween_interval(GHOST_HOLD)
	_ghost_tween.tween_property(self, ^"ghost_value", current, GHOST_DRAIN).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)


func _kill(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()


func _set_flash(on: bool) -> void:
	_flash = on
	queue_redraw()


## The last step of a level-up: the tween is ending by itself, so it is forgotten rather than killed from inside its
## own callback.
func _finish_level_up(next_value: float, next_maximum: float) -> void:
	_fill_tween = null
	set_values(next_value, next_maximum, false)


func _reduce_flashing() -> bool:
	return bool(Settings.get_value(Settings.REDUCE_FLASHING))


## [param back] without what it draws past the bar's rect: a textured box whose expand margins hold the end caps
## becomes a copy showing only the bar's own part of the texture (its region inside the expand margins, the 9-slice
## margins reduced by them). Cached per theme box; other boxes are returned as they are.
static func without_caps(back: StyleBox) -> StyleBox:
	var skin := back as StyleBoxTexture
	if skin == null or skin.texture == null:
		return back
	var expand := Vector4(skin.expand_margin_left, skin.expand_margin_top, skin.expand_margin_right,
			skin.expand_margin_bottom)
	if expand == Vector4.ZERO:
		return back
	var key := skin.get_instance_id()
	if _capless.has(key):
		return _capless[key]
	var copy := skin.duplicate() as StyleBoxTexture
	var whole := Vector2(skin.texture.get_size())
	copy.region_rect = Rect2(expand.x, expand.y, whole.x - expand.x - expand.z, whole.y - expand.y - expand.w)
	copy.texture_margin_left = maxf(skin.texture_margin_left - expand.x, 0.0)
	copy.texture_margin_top = maxf(skin.texture_margin_top - expand.y, 0.0)
	copy.texture_margin_right = maxf(skin.texture_margin_right - expand.z, 0.0)
	copy.texture_margin_bottom = maxf(skin.texture_margin_bottom - expand.w, 0.0)
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		copy.set_expand_margin(side, 0.0)
	_capless[key] = copy
	return copy


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var back := get_theme_stylebox(&"background")
	if is_low() and (_reduce_flashing() or UiMotion.blink(UiMotion.now(), LOW_PERIOD)):
		back = get_theme_stylebox(&"background", &"HpBarLow")
	if back != null:
		draw_style_box(back if end_caps else without_caps(back), rect)
	var inner := inner_rect()
	var fill_width := width_for(displayed)
	var fill := get_theme_stylebox(&"fill")
	if fill_width > 0 and fill != null:
		draw_style_box(fill, Rect2(inner.position, Vector2(fill_width, inner.size.y)))
	var ghost_width := width_for(ghost_value)
	if ghost_width > fill_width:
		draw_rect(Rect2(inner.position.x + fill_width, inner.position.y, ghost_width - fill_width, inner.size.y),
				get_theme_color(&"ghost"))
	if _gain > 0.0:
		var gain_width := width_for(minf(current + _gain, maximum))
		if gain_width > fill_width:
			draw_rect(Rect2(inner.position.x + fill_width, inner.position.y, gain_width - fill_width, inner.size.y),
					get_theme_color(&"gain"))
	if _threat > 0.0 and fill_width > 0:
		# The threat ghost blinks like the cost ghost (UI_DESIGN 8.4: 100 / 40 %, static with Reduce flashing).
		var start := width_for(maxf(displayed - _threat, 0.0)) if displayed > _threat else 0
		var stripe_rect := Rect2(inner.position.x + start, inner.position.y, fill_width - start, inner.size.y)
		var stripes := get_theme_icon(&"stripes") if has_theme_icon(&"stripes") else null
		var threat_tint := get_theme_color(&"threat")
		if stripes != null:
			draw_texture_rect(stripes, stripe_rect, true, Color(threat_tint, threat_tint.a * ghost_alpha()))
		else:
			draw_rect(stripe_rect, Color(threat_tint, 0.6 * ghost_alpha()))
	if _cost > 0.0 and _cost_affordable and fill_width > 0:
		var cost_start := width_for(maxf(displayed - _cost, 0.0)) if displayed > _cost else 0
		var tone := get_theme_color(&"cost")
		draw_rect(Rect2(inner.position.x + cost_start, inner.position.y, fill_width - cost_start, inner.size.y),
				Color(tone, ghost_alpha()))
	if _flash and fill_width > 0:
		draw_rect(Rect2(inner.position, Vector2(fill_width, inner.size.y)), get_theme_color(&"flash"))
	if show_text:
		_draw_text(rect)


func _draw_text(rect: Rect2) -> void:
	var font := get_theme_font(&"font")
	var font_size := get_theme_font_size(&"font_size")
	if font == null:
		return
	var ink := get_theme_color(&"font_color")
	var outline_ink := get_theme_color(&"font_outline_color")
	var alert_ink := get_theme_color(&"alert")
	var outline := get_theme_constant(&"outline_size")
	var baseline := text_baseline()
	var value := value_text()
	var alert := alert_text()
	if centered_text:
		var whole := (caption + " " + value).strip_edges() if text_override.is_empty() else value
		var width := font.get_string_size(whole, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_text(font, Vector2(floorf((rect.size.x - width) / 2.0), baseline), whole, font_size, ink, outline_ink, outline)
		return
	if not caption.is_empty():
		_text(font, Vector2(TEXT_INSET, baseline), caption, font_size, ink, outline_ink, outline)
	var value_width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var right := rect.size.x - TEXT_INSET
	_text(font, Vector2(floorf(right - value_width), baseline), value, font_size, ink, outline_ink, outline)
	if not alert.is_empty():
		var gap := font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 2.0
		var alert_width := font.get_string_size(alert, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_text(font, Vector2(floorf(right - value_width - gap - alert_width), baseline), alert, font_size, alert_ink,
				outline_ink, outline)


func _text(font: Font, spot: Vector2, text: String, font_size: int, ink: Color, outline_ink: Color,
		outline: int) -> void:
	if outline > 0:
		draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, outline_ink)
	draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
