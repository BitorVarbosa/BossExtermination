class_name ClickRipple
extends Node2D
## The click ripple (milestone 20 step 6; DECISIONS JU14; ARCHITECTURE §39.7 M15; UI_DESIGN 32.7): a click on the map
## draws a 1-px ring growing out of the clicked cell, coral (the accent; BE phase C3: DD's brass went with Torchlit
## Stone) when the click was taken and danger red when it was refused
## at once, so the player sees where the click landed and whether it did anything. CursorHints owns it and puts it on
## the world's overlay layer (above the cell overlays, under the bursts), in world pixels.
##
## Every ring pixel lies on a whole canvas pixel (32.1): the ring is a list of pixel offsets per whole radius, drawn as
## 1×1 rects with a dark pixel under each (its drop shadow, so the ring reads on bright floors), and it fades by
## dropping its pixels in the 4×4 Bayer order of the world pixel (the dither of the light and the dissolve), never by
## blending. It runs on the frame clock (each frame's delta, so --fixed-fps captures repeat exactly) and blocks
## nothing: it is drawn after the click was handled. With Reduce flashing the ring is drawn still, at its middle
## radius, for its whole time (as step 3's minimap ping), without growing or thinning.

## A ripple's whole time, its first and last radius and the share of its time from which it thins out (CursorHints'
## RIPPLE_* values, UI_DESIGN 32.7: 0.25 s).
var seconds: float = 0.25
var radius_from: float = 12.0
var radius_to: float = 38.0
var fade_from: float = 0.5

# Each ripple: {centre: Vector2 (world pixels, the cell's middle), age: float, rejected: bool}.
var _ripples: Array[Dictionary] = []
# The ring's pixel offsets by whole radius (from the centre of a 2×2 pixel block, the cell's middle).
static var _rings: Dictionary = {}

const _BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


func _init() -> void:
	name = "ClickRipple"
	z_index = 15
	set_process(false)


## Starts a ripple at [param centre] (world pixels: the clicked cell's middle); [param rejected] draws it in danger.
func play(centre: Vector2, rejected: bool) -> void:
	_ripples.append({"centre": centre.round(), "age": 0.0, "rejected": rejected})
	set_process(true)
	queue_redraw()


## Advances every ripple by [param delta] seconds (its _process; tests step it) and drops the finished ones.
func advance(delta: float) -> void:
	for ripple: Dictionary in _ripples:
		ripple["age"] = float(ripple["age"]) + delta
	_ripples = _ripples.filter(func(ripple: Dictionary) -> bool: return float(ripple["age"]) < seconds)
	if _ripples.is_empty():
		set_process(false)
	queue_redraw()


## Removes every ripple at once.
func clear() -> void:
	_ripples.clear()
	set_process(false)
	queue_redraw()


## Test read: the ripples playing, [code]{centre, age, rejected}[/code] each.
func ripples() -> Array[Dictionary]:
	return _ripples.duplicate(true)


## The radius of a ripple [param age] seconds old (QUAD out from [member radius_from] to [member radius_to]; the
## middle radius, still, with [param still]).
func radius_at(age: float, still: bool = false) -> float:
	if still:
		return roundf((radius_from + radius_to) / 2.0)
	var t := clampf(age / maxf(seconds, 0.001), 0.0, 1.0)
	var eased := 1.0 - (1.0 - t) * (1.0 - t)
	return roundf(lerpf(radius_from, radius_to, eased))


## The share of a ripple's ring pixels drawn when it is [param age] seconds old (1 until [member fade_from] of its
## time, then falling to 0; always 1 with [param still]).
func coverage_at(age: float, still: bool = false) -> float:
	if still:
		return 1.0
	var t := clampf(age / maxf(seconds, 0.001), 0.0, 1.0)
	if t <= fade_from:
		return 1.0
	return clampf(1.0 - (t - fade_from) / maxf(1.0 - fade_from, 0.001), 0.0, 1.0)


## The pixel offsets of a 1-px ring of [param radius] round the corner shared by four pixels (a cell's middle): the
## pixels whose centres lie within half a pixel of the circle (cached by radius).
static func ring_pixels(radius: int) -> PackedVector2Array:
	if _rings.has(radius):
		return _rings[radius]
	var out := PackedVector2Array()
	for y in range(-radius - 1, radius + 1):
		for x in range(-radius - 1, radius + 1):
			var distance := Vector2(x + 0.5, y + 0.5).length()
			if absf(distance - radius) < 0.5:
				out.append(Vector2(x, y))
	_rings[radius] = out
	return out


func _process(delta: float) -> void:
	advance(delta)


func _draw() -> void:
	var still := UiMotion.reduce_flashing()
	var shadow := UiPalette.BORDER_LO
	for ripple: Dictionary in _ripples:
		var age := float(ripple["age"])
		var centre: Vector2 = ripple["centre"]
		var ink := UiPalette.DANGER if bool(ripple["rejected"]) else UiPalette.ACCENT
		var ring := ring_pixels(int(radius_at(age, still)))
		var coverage := coverage_at(age, still)
		var shown := {}
		for offset: Vector2 in ring:
			var spot := centre + offset
			if coverage < 1.0 and _threshold(spot) >= coverage:
				continue
			shown[offset] = true
		for offset: Vector2 in shown:
			var below: Vector2 = offset + Vector2(0, 1)
			if not shown.has(below):
				draw_rect(Rect2(centre + below, Vector2.ONE), shadow)
		for offset: Vector2 in shown:
			draw_rect(Rect2(centre + offset, Vector2.ONE), ink)


# The 4×4 Bayer threshold of the world pixel [param spot]: (n + 0.5) / 16.
static func _threshold(spot: Vector2) -> float:
	var x := posmod(int(spot.x), 4)
	var y := posmod(int(spot.y), 4)
	return (_BAYER[y * 4 + x] + 0.5) / 16.0
