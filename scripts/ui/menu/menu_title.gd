class_name MenuTitle
extends Control
## The Main Menu's title (GDD §2 S2, §16.2 S18, §16.12 "Main Menu", §17.6 "Title"; phase C5): "BOSS EXTERMINATION" as
## text in Doto 900 at display size (the theme's DisplayLabel: no logo exists, and the logo is never a PixelLab asset),
## drawn letter by letter. The letters fly in one by one from random directions (DH's Febucci typewriter: from 5
## letter widths away with a ±200 °/s spin, one every 0.06 s with a 0.2-s pause at the space, each on its own DH
## 150 / 10 spring), DD's logo shine sweeps once they land and then every 8 s (title_shine.gdshader, the rarity glint's
## technique), and they bob ±1 px on a 2.4-s sine, 0.15 s apart in phase.
##
## The font, size, colour and outline all come from the DisplayLabel variation. Interface motion Calm fades the title
## in over 0.3 s without the flight; Off shows it at once, still. Reduce flashing holds the shine and the bob still. It
## takes no input; the first key or click lands every letter ([method finish]).

## The title.
const TEXT := "BOSS EXTERMINATION"
## S18: one letter every this (s) ...
const LETTER_GAP := 0.06
## ... and this extra pause at a space (s).
const SPACE_PAUSE := 0.2
## S18: a letter starts this many letter widths away.
const FLIGHT_WIDTHS := 5.0
## S18: its spin kick (°/s).
const SPIN_KICK := 200.0
## DH's spring (k / c at 1/60 s).
const K := 150.0
const C := 10.0
const DH_STEP := 1.0 / 60.0
## Calm: the title fades in over this (s).
const CALM_FADE := 0.3
## §16.12: the letters bob this far (px) on this period (s), this far apart in phase (s).
const BOB := 1.0
const BOB_PERIOD := 2.4
const BOB_PHASE := 0.15
## The shine's band (canvas px) and strength.
const SHINE_WIDTH := 6.0
const SHINE_STRENGTH := 0.7
## The shine's shader.
const SHINE_SHADER := preload("res://scripts/ui/menu/title_shine.gdshader")

## The label variation whose font, size, colour and outline the title wears.
@export var variation: StringName = &"DisplayLabel"

var _letters: Array[Dictionary] = []
var _clock: float = 0.0
var _acc: float = 0.0
var _landed: bool = true
var _landed_at: float = 0.0
var _shine: ShaderMaterial


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_shine = ShaderMaterial.new()
	_shine.shader = SHINE_SHADER
	material = _shine


func _ready() -> void:
	_layout_letters()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_layout_letters()


## Plays the letters' flight from the start (the Main Menu opening). Calm fades the title in; Off shows it at once.
func play() -> void:
	_layout_letters()
	_clock = 0.0
	_acc = 0.0
	_landed = false
	var start := 0.0
	var width := _letter_width()
	for letter: Dictionary in _letters:
		var angle := MenuMotion.rng().randf() * TAU
		letter["start"] = start
		letter["offset"] = Vector2(cos(angle), sin(angle)) * width * FLIGHT_WIDTHS
		letter["velocity"] = Vector2.ZERO
		letter["turn"] = 0.0
		letter["spin"] = SPIN_KICK * MenuMotion.random_side()
		letter["flying"] = false
		start += LETTER_GAP + (SPACE_PAUSE if String(letter["char"]) == " " else 0.0)
	if UiMotion.motion_off():
		finish()
	queue_redraw()


## Lands every letter at once (a key or click during the flight; Off).
func finish() -> void:
	for letter: Dictionary in _letters:
		letter["offset"] = Vector2.ZERO
		letter["velocity"] = Vector2.ZERO
		letter["turn"] = 0.0
		letter["spin"] = 0.0
		letter["flying"] = false
		letter["start"] = 0.0
	_clock = maxf(_clock, _total_start())
	if not _landed:
		_landed = true
		_landed_at = _clock
	modulate.a = 1.0
	queue_redraw()


## Whether every letter has landed (the shine runs from then).
func is_landed() -> bool:
	return _landed


## The letters' count (spaces included; tests).
func letter_count() -> int:
	return _letters.size()


## Letter [param index]'s drawn offset from its place now (tests).
func letter_offset(index: int) -> Vector2:
	if index < 0 or index >= _letters.size():
		return Vector2.ZERO
	return _letters[index]["offset"] as Vector2


## The shine's sweep now (-1 between sweeps or before the letters land).
func shine_sweep() -> float:
	if not _landed:
		return -1.0
	return UiMotion.sweep_at(_clock - _landed_at, UiMotion.LOGO_SHINE_PERIOD, UiMotion.LOGO_SHINE_SWEEP)


func _process(delta: float) -> void:
	_clock += delta
	if not _landed:
		if UiMotion.motion_calm():
			modulate.a = clampf(_clock / CALM_FADE, 0.0, 1.0)
			if _clock >= CALM_FADE:
				finish()
		else:
			_step_letters(delta)
	_shine.set_shader_parameter(&"sweep", shine_sweep())
	queue_redraw()


func _input(event: InputEvent) -> void:
	if _landed:
		return
	var press := (event is InputEventKey and event.is_pressed() and not event.is_echo()) \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	if press:
		finish()


# DH's spring at its fixed 1/60-s step: a = k(target − x) − c·v, semi-implicit Euler.
func _step_letters(delta: float) -> void:
	_acc += delta
	var all_rest := true
	while _acc >= DH_STEP:
		_acc -= DH_STEP
		all_rest = true
		for letter: Dictionary in _letters:
			if _clock < float(letter["start"]):
				all_rest = false
				continue
			if not bool(letter["flying"]) and (letter["offset"] as Vector2) != Vector2.ZERO:
				letter["flying"] = true
			var offset: Vector2 = letter["offset"]
			var velocity: Vector2 = letter["velocity"]
			velocity += (-K * offset - C * velocity) * DH_STEP
			offset += velocity * DH_STEP
			var spin: float = letter["spin"]
			var turn: float = letter["turn"]
			spin += (-K * turn - C * spin) * DH_STEP
			turn += spin * DH_STEP
			letter["offset"] = offset
			letter["velocity"] = velocity
			letter["spin"] = spin
			letter["turn"] = turn
			if offset.length() > 0.3 or velocity.length() > 2.0 or absf(turn) > 0.3 or absf(spin) > 2.0:
				all_rest = false
	if all_rest and _clock >= _total_start():
		finish()


func _draw() -> void:
	var font := get_theme_font(&"font", variation)
	if font == null:
		return
	var font_size := get_theme_font_size(&"font_size", variation)
	var ink := get_theme_color(&"font_color", variation)
	var outline := get_theme_constant(&"outline_size", variation)
	var outline_ink := get_theme_color(&"font_outline_color", variation)
	var ascent := font.get_ascent(font_size)
	var still := UiMotion.motion_off() or UiMotion.reduce_flashing()
	for i: int in _letters.size():
		var letter: Dictionary = _letters[i]
		var glyph := String(letter["char"])
		if glyph == " " or _clock < float(letter["start"]) and not _landed:
			continue
		var at := Vector2(float(letter["x"]), ascent)
		if not still and _landed:
			at.y += roundf(sin((_clock - i * BOB_PHASE) * TAU / BOB_PERIOD) * BOB)
		var turn := float(letter["turn"])
		var offset: Vector2 = letter["offset"]
		if _landed or (offset == Vector2.ZERO and is_zero_approx(turn)):
			if outline > 0:
				font.draw_char_outline(get_canvas_item(), at.round(), glyph.unicode_at(0), font_size, outline,
						outline_ink)
			font.draw_char(get_canvas_item(), at.round(), glyph.unicode_at(0), font_size, ink)
			continue
		var pivot := Vector2(float(letter["x"]) + float(letter["width"]) / 2.0, ascent / 2.0)
		draw_set_transform(pivot + offset, deg_to_rad(turn), Vector2.ONE)
		var local := at - pivot
		if outline > 0:
			font.draw_char_outline(get_canvas_item(), local, glyph.unicode_at(0), font_size, outline, outline_ink)
		font.draw_char(get_canvas_item(), local, glyph.unicode_at(0), font_size, ink)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _layout_letters() -> void:
	var font := get_theme_font(&"font", variation)
	if font == null:
		return
	var font_size := get_theme_font_size(&"font_size", variation)
	var kept := _letters
	_letters = []
	for i: int in TEXT.length():
		var glyph := TEXT.substr(i, 1)
		var x := font.get_string_size(TEXT.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var width := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var letter := {"char": glyph, "x": x, "width": width, "start": 0.0, "offset": Vector2.ZERO,
				"velocity": Vector2.ZERO, "turn": 0.0, "spin": 0.0, "flying": false}
		if i < kept.size():
			for key: String in ["start", "offset", "velocity", "turn", "spin", "flying"]:
				letter[key] = kept[i][key]
		_letters.append(letter)
	var whole := font.get_string_size(TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	custom_minimum_size = Vector2(ceilf(whole.x), ceilf(font.get_height(font_size)))
	_shine.set_shader_parameter(&"extent", custom_minimum_size)
	_shine.set_shader_parameter(&"width", SHINE_WIDTH)
	_shine.set_shader_parameter(&"strength", SHINE_STRENGTH)
	_shine.set_shader_parameter(&"glint_color", UiPalette.TITLE)
	queue_redraw()


func _letter_width() -> float:
	if _letters.is_empty():
		return 20.0
	return float(_letters[0]["width"])


func _total_start() -> float:
	return float(_letters.back()["start"]) if not _letters.is_empty() else 0.0
