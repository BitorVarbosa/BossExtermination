class_name HudFlights
extends CanvasLayer
## BE phase C3 (GDD §15.1 layer 11 "flights", §16.7): the HUD's own flights on the canvas, over the HUD and under the
## windows: a newly learned ability's 32-px icon flies from the hero to its hotbar slot in 0.45 s (lifting 20 canvas px
## on its arc, QUAD in-out), where the slot knocks 2 px and sparkles (DD's "New"); a passive's flies to the SKILL
## button. Several flights queue 0.4 s apart (GDD §16.7 "several at once"). The world's own flights (coins, items, XP
## orbs) stay the replay's (ReplayPlayer); these never touch game state. Interface motion Off lands them at once.

## The flight's time, its lift and the gap between queued flights (GDD §16.7, §16.6).
const FLIGHT_SECONDS := 0.45
const LIFT := 20.0
const QUEUE_GAP := 0.4
## The icon's size on the canvas (GDD §15.1: 32 px).
const ICON := 32

var _root: Control
var _next_start: float = 0.0
var _live: int = 0


func _init() -> void:
	layer = 11
	_root = Control.new()
	_root.name = "Flights"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)


## Flies [param icon] from [param from] to [param to] (canvas points, the icon's centre) and calls [param on_land] on
## landing. Queued 0.4 s after the previous flight still to start. Returns the icon (null without one).
func fly(icon: Texture2D, from: Vector2, to: Vector2, on_land: Callable = Callable()) -> TextureRect:
	if icon == null:
		if on_land.is_valid():
			on_land.call()
		return null
	var now := UiMotion.now()
	var delay := maxf(_next_start - now, 0.0)
	_next_start = maxf(now, _next_start) + QUEUE_GAP
	var rect := TextureRect.new()
	rect.texture = icon
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.size = Vector2(ICON, ICON)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.position = (from - rect.size / 2.0).round()
	rect.visible = delay <= 0.0
	_root.add_child(rect)
	_live += 1
	if UiMotion.motion_off():
		_land(rect, on_land)
		return rect
	var tween := rect.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
		tween.tween_callback(rect.show)
	var start := rect.position
	var finish := (to - rect.size / 2.0).round()
	tween.tween_method(func(t: float) -> void:
		var spot := start.lerp(finish, t)
		spot.y -= LIFT * sin(PI * t)
		rect.position = spot.round(), 0.0, 1.0, FLIGHT_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_land.bind(rect, on_land))
	return rect


## How many flights are in the air (tests).
func live_count() -> int:
	return _live


func _land(rect: TextureRect, on_land: Callable) -> void:
	_live = maxi(_live - 1, 0)
	if is_instance_valid(rect):
		rect.queue_free()
	if on_land.is_valid():
		on_land.call()
