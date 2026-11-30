class_name ConfettiBurst
extends Control
## The Run Summary's confetti (GDD §16.10 "Run Summary": a won hunt rains 60 confetti in the boss's colour and gold, in
## 2 waves; phase C5): small rects falling from above the canvas with a sideways sway and a spin, drawn in the boss's
## colour and UiPalette.GOLD, fading as they land. Presentation only (the menus' unseeded RNG); none at Interface motion
## Off or with Reduce flashing. It takes no input.

## Confetti per wave and the waves' gap (s).
const PER_WAVE := 30
const WAVE_GAP := 0.4
## How long a piece falls (s), its fall speed range (px/s), its sway (px) and its size (px).
const LIFE := 2.2
const FALL := Vector2(90.0, 170.0)
const SWAY := 14.0
const PIECE := Vector2(3.0, 2.0)

var _pieces: Array[Dictionary] = []
var _clock: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


## Rains two waves of confetti in [param colour] and gold. Returns how many pieces fell (0 at Off).
func rain(colour: Color) -> int:
	_pieces.clear()
	_clock = 0.0
	if UiMotion.motion_off() or UiMotion.reduce_flashing():
		queue_redraw()
		return 0
	var rng := MenuMotion.rng()
	for wave: int in 2:
		for i: int in PER_WAVE:
			_pieces.append({
				"x": rng.randf_range(0.0, maxf(1.0, size.x)),
				"y": rng.randf_range(-60.0, -8.0),
				"speed": rng.randf_range(FALL.x, FALL.y),
				"phase": rng.randf() * TAU,
				"born": wave * WAVE_GAP,
				"gold": i % 2 == 1,
				"colour": colour,
			})
	queue_redraw()
	return _pieces.size()


## How many pieces fall now (tests).
func count() -> int:
	return _pieces.size()


## Ends the rain at once.
func clear() -> void:
	_pieces.clear()
	queue_redraw()


func _process(delta: float) -> void:
	if _pieces.is_empty():
		return
	_clock += delta
	if _clock > LIFE + WAVE_GAP:
		_pieces.clear()
	queue_redraw()


func _draw() -> void:
	for piece: Dictionary in _pieces:
		var t := _clock - float(piece["born"])
		if t < 0.0:
			continue
		var fade := clampf(1.0 - t / LIFE, 0.0, 1.0)
		if fade <= 0.0:
			continue
		var x := float(piece["x"]) + sin(t * 3.0 + float(piece["phase"])) * SWAY
		var y := float(piece["y"]) + t * float(piece["speed"])
		var colour: Color = UiPalette.GOLD if bool(piece["gold"]) else piece["colour"] as Color
		var flip := absf(sin(t * 6.0 + float(piece["phase"])))
		draw_rect(Rect2(Vector2(x, y).floor(), Vector2(PIECE.x * maxf(0.34, flip), PIECE.y)), Color(colour, fade))
