class_name CastGlow
extends Node2D
## The short additive glow of a fire, lightning or holy cast (GDD §17.7 "Light: outdoor daylight, ambient 1.0, no
## torchlight model in v1. Fire and holy casts light their area with a short additive glow"; DD's WorldLight waits
## until night or caves): each flash is a soft radial disc of the element's colour over its area, fading out QUAD in
## (it holds, then goes) on the engine clock. Drawn in the world layer above the entities and under the fog (z 8), so
## the fog still hides what is out of view. Presentation only.

## The glow's colour by element (DD's WorldLight.CAST_COLORS; other elements light nothing).
const COLORS := {
	&"fire": Color(1.0, 0.62, 0.3),
	&"lightning": Color(0.75, 0.85, 1.0),
	&"holy": Color(1.0, 0.9, 0.6),
}
## The glow's strength at its start (its alpha over the additive blend).
const POWER := 0.55
## At most this many glows at once (the oldest goes first).
const MAX_GLOWS := 8

static var _disc: Texture2D = null

var _glows: Array[Dictionary] = []


func _init() -> void:
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive
	set_process(false)


func _process(delta: float) -> void:
	advance(delta)


## Lights [param at] (world px) for [param duration] seconds, [param radius] world px round it, in [param element]'s
## colour. Returns false for an element that lights nothing or a duration of 0. A glow of the same colour just started
## round the same point is the same light (an area's impact and its victims' hits land together).
func flash(at: Vector2, element: StringName, radius: float, duration: float) -> bool:
	if not COLORS.has(element) or duration <= 0.0 or radius <= 0.0:
		return false
	for glow: Dictionary in _glows:
		if glow["color"] == COLORS[element] and float(glow["duration"]) - float(glow["left"]) < 0.05 \
				and (Vector2(glow["pos"]) - at).length() < float(glow["radius"]):
			return false
	if _glows.size() >= MAX_GLOWS:
		_glows.pop_front()
	_glows.append({"pos": at, "radius": radius, "color": COLORS[element], "duration": duration, "left": duration})
	set_process(true)
	queue_redraw()
	return true


## The glows still lighting (tests).
func count() -> int:
	return _glows.size()


## Drops every glow (a rebuild).
func clear() -> void:
	_glows.clear()
	set_process(false)
	queue_redraw()


## Steps the glows [param delta] seconds on.
func advance(delta: float) -> void:
	for i in range(_glows.size() - 1, -1, -1):
		_glows[i]["left"] = float(_glows[i]["left"]) - delta
		if float(_glows[i]["left"]) <= 0.0:
			_glows.remove_at(i)
	set_process(not _glows.is_empty())
	queue_redraw()


func _draw() -> void:
	var disc := _disc_texture()
	for glow: Dictionary in _glows:
		var spent := 1.0 - float(glow["left"]) / maxf(float(glow["duration"]), 0.001)
		var color: Color = glow["color"]
		color.a = POWER * (1.0 - spent * spent)
		var r := float(glow["radius"])
		draw_texture_rect(disc, Rect2(Vector2(glow["pos"]) - Vector2(r, r), Vector2(r, r) * 2.0), false, color)


# A soft white disc (radial, its alpha falling to 0 at the rim), made once.
static func _disc_texture() -> Texture2D:
	if _disc == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
		gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		texture.width = 64
		texture.height = 64
		_disc = texture
	return _disc
