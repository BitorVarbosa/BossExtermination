class_name ProjectileFx
extends Sprite2D
## One missile in flight (UI_DESIGN 8.2; DECISIONS C2): the skill's projectile sprite moving linearly from cell to cell.
## Pooled by FxLayer. Scene: scenes/world/projectile_fx.tscn.
##
## Orientation (UI_DESIGN 8.2, binding: "DCSS sets of 8 directional frames pick the flight's octant; single sprites
## rotate to the nearest 45°"; every directional sprite of the content faces east): a single sprite is rotated to the
## nearest multiple of 45° of its flight angle; a sprite that belongs to a DCSS set of eight directional frames
## (crystal_spear_0..7, icicle_0..7, poison_arrow_0..7: 0 = N, then clockwise) swaps to the frame of the flight's
## octant, hand-drawn and pixel-exact, and is never rotated (a turned frame would crawl under nearest filtering).
## Amended (DECISIONS CU54): a single sprite from DCSS's item folder (the blowgun's needle) is drawn pointing north-east,
## as every DCSS item drawing is, so it turns 45° further to face its flight.

## Proposed: The missile reached its target (the impacts play now).
signal arrived

## Addition: DCSS frame index (0 = N, clockwise) of each Dir8.ALL8 octant (E, NE, N, NW, W, SW, S, SE).
const DCSS_FRAME_OF_OCTANT: Array[int] = [2, 1, 0, 7, 6, 5, 4, 3]
## Addition (CU54): single sprites under this folder are item drawings, which point north-east.
const ITEM_ART_ROOT := "res://assets/dcss/item/"

static var _sets: Dictionary = {}

var _tween: Tween = null
var _in_flight: bool = false


func _init() -> void:
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _exit_tree() -> void:
	# A missile freed in flight still releases whoever awaits its arrival.
	if _in_flight:
		_in_flight = false
		arrived.emit()


## BE: the scale a missile's drawing takes on the overlays' 64-px cell: 0.5 for BE's world art (assets/sprites/, drawn
## for a 128-px cell), 2 for DD's 32-px DCSS drawings.
static func art_scale(sprite: Texture2D) -> float:
	if sprite == null:
		return 1.0
	if sprite.resource_path.begins_with("res://assets/sprites/"):
		return float(Grid.OVERLAY_CELL) / float(Grid.CELL)
	return float(Grid.OVERLAY_CELL) / 32.0


## Proposed: Flies [param sprite] from [param from_pos] to [param to_pos] over [param duration] (LINEAR). The arrival
## is signalled on a later frame, never inside this call, so an await on the returned signal always resumes.
func launch(from_pos: Vector2, to_pos: Vector2, sprite: Texture2D, duration: float) -> void:
	_kill()
	var direction := to_pos - from_pos
	var frames := directional_frames(sprite)
	var flight_angle := atan2(direction.y, direction.x) if direction != Vector2.ZERO else 0.0
	if frames.is_empty():
		texture = sprite
		var drawn_angle := -PI / 4.0 if faces_north_east(sprite) else 0.0
		rotation = wrapf(snappedf(flight_angle - drawn_angle, PI / 4.0), -PI, PI)
	else:
		texture = frames[DCSS_FRAME_OF_OCTANT[octant_of(direction)]]
		rotation = 0.0
	# BE (GDD §17.7): a 64-px BE missile is world art (half a cell): drawn at 0.5 on the overlays' 64-px cell, and
	# smoothed when it turns off the axes (sharp at whole quarter turns); DD's 32-px DCSS missiles are drawn ×2.
	var art := art_scale(texture)
	scale = Vector2(art, art)
	var diagonal := absf(fmod(absf(rotation), PI / 2.0)) > 0.01
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if art < 1.0 and diagonal else CanvasItem.TEXTURE_FILTER_NEAREST
	position = from_pos.round()
	visible = texture != null
	_in_flight = true
	if not is_inside_tree():
		position = to_pos.round()
		_arrive.call_deferred()
		return
	_tween = create_tween()
	_tween.tween_method(_fly, from_pos, to_pos, maxf(duration, 0.0)).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_arrive)


## Addition: lands at once (a floor change, FxLayer.clear): hidden, and [signal arrived] emitted.
func abort() -> void:
	if not _in_flight:
		return
	_kill()
	_arrive()


## Addition: whether it is in flight.
func is_in_flight() -> bool:
	return _in_flight


## Proposed: The octant of [param direction], 0..7 in Dir8.ALL8 order (E, NE, N, NW, W, SW, S, SE; y-down).
static func octant_of(direction: Vector2) -> int:
	if direction == Vector2.ZERO:
		return 0
	var math_angle := atan2(-direction.y, direction.x)
	return posmod(roundi(math_angle / (PI / 4.0)), 8)


## Addition (CU54): true when the single sprite [param sprite] is a DCSS item drawing, which points north-east; every
## other single sprite of the content faces east.
static func faces_north_east(sprite: Texture2D) -> bool:
	return sprite != null and sprite.resource_path.begins_with(ITEM_ART_ROOT)


## Addition: the eight DCSS directional frames (0 = N, clockwise) of the set [param sprite] belongs to, or an empty
## array when it is a single sprite: its path ends in "_<0-7>.png" and the seven siblings exist. Cached per path.
static func directional_frames(sprite: Texture2D) -> Array[Texture2D]:
	var empty: Array[Texture2D] = []
	if sprite == null:
		return empty
	var path := sprite.resource_path
	if path.is_empty():
		return empty
	if _sets.has(path):
		return _sets[path]
	var frames: Array[Texture2D] = []
	var stem := path.get_basename()
	var cut := stem.rfind("_")
	if cut > 0 and path.get_extension() == "png":
		var suffix := stem.substr(cut + 1)
		if suffix.length() == 1 and suffix.is_valid_int() and int(suffix) <= 7:
			var base := stem.substr(0, cut + 1)
			for i in 8:
				var frame_path := "%s%d.png" % [base, i]
				if not ResourceLoader.exists(frame_path):
					frames.clear()
					break
				frames.append(load(frame_path) as Texture2D)
	_sets[path] = frames
	return frames


func _fly(at: Vector2) -> void:
	position = at.round()


func _arrive() -> void:
	if not _in_flight:
		return
	_in_flight = false
	visible = false
	_tween = null
	arrived.emit()


func _kill() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
