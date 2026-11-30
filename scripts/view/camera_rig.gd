class_name CameraRig
extends Camera2D
## The dungeon camera (DECISIONS P3; UI_DESIGN 3.8): it follows the hero's view node rigidly (the view's tween is
## already smooth), keeps the hero centred in the free rect left by docked windows, centres a map smaller than the free
## rect, clamps so no empty band shows, rounds to whole pixels, snaps on spawn and floor change, eases 0.25 s when the
## free rect changes and 0.20 s after a blink. No Camera2D smoothing or limits are used.
##
## Smoothness: the position is recomputed in _process and also from the hero view's [signal EntityView.moved], which
## the view emits from inside its walk tween; tweens run after every node's _process, so without that call the camera
## would draw one frame behind the hero and the hero would shiver on screen while walking (Unity's choppy movement).
## The Camera2D is anchored at its top-left corner and placed on whole pixels in that space, and the hero's view stands
## on whole pixels too (EntityView rounds its walk), so the hero's screen position is exactly the anchor at any canvas
## size, odd widths included, and only the world scrolls.
##
## Changed (milestone 20 step 3; DECISIONS JU8; UI_DESIGN 32.4): the 2-px screen kick became a trauma shake. Events add
## trauma (at most 1), which decays at VisualTimings.trauma_decay a second; the offset is trauma² × the Screen shake
## level's maximum (Gentle 2 px, Full 4 px) in a random direction biased along the blow, resampled 30 times a second on
## the rig's own unseeded RNG (presentation randomness: rule 3), and always whole canvas pixels, so the camera stays
## pixel-snapped. The hit-stop never holds the rig: the shake plays through the frozen frames.

## The sidebar's width: the map area is the canvas minus it (UI_DESIGN 2.3).
const SIDEBAR_WIDTH := 240
## A target that jumps farther than this in one update (a blink, a teleport) eases the camera.
const BLINK_DISTANCE := 48.0
## Addition: the shake picks a new offset this often (30 times a second: a 60-Hz jitter reads as noise, not a shake).
const SHAKE_SAMPLE := 1.0 / 30.0
## Addition: the weight of the blow's direction against the random one (1: the offset stays within 90° of the blow).
const SHAKE_BIAS := 1.0

var _target: Node2D = null
var _map_px: Vector2 = Vector2.ZERO
var _has_free_rect: bool = false
# The free rect shown now (eased) and the one it eases to.
var _frame: Rect2 = Rect2()
var _frame_goal: Rect2 = Rect2()
var _frame_tween: Tween = null
var _frame_hero: bool = true
var _blink_offset: Vector2 = Vector2.ZERO
var _blink_tween: Tween = null
# The trauma shake: its level (Settings.SCREEN_SHAKE), trauma, the blow's direction, the whole-pixel offset applied
# and the time until the next sample.
var _shake_level: int = 2
var _trauma: float = 0.0
var _shake_bias: Vector2 = Vector2.ZERO
var _shake_offset: Vector2 = Vector2.ZERO
var _shake_wait: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_target: Vector2 = Vector2.ZERO
var _has_last: bool = false
var _timings: VisualTimings = VisualTimings.defaults()


func _ready() -> void:
	anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	position_smoothing_enabled = false
	rotation_smoothing_enabled = false
	ignore_rotation = true
	enabled = true
	process_priority = 100
	_rng.randomize()
	_update(true)


func _process(delta: float) -> void:
	advance_shake(delta)
	_update(false)


## Proposed: Follows [param target_node] (the hero's EntityView) and snaps to it.
func follow(target_node: Node2D) -> void:
	if _target != null and is_instance_valid(_target) and _target.has_signal(&"moved") \
			and _target.is_connected(&"moved", _on_target_moved):
		_target.disconnect(&"moved", _on_target_moved)
	_target = target_node
	if _target != null and _target.has_signal(&"moved"):
		_target.connect(&"moved", _on_target_moved)
	snap()


## Addition: the node followed, or null.
func followed_node() -> Node2D:
	if _target == null or not is_instance_valid(_target) or not _target.is_inside_tree():
		return null
	return _target


## Proposed: The floor's extent in world pixels (DungeonView.rebuild).
func set_map_size(map_px: Vector2) -> void:
	_map_px = map_px
	_update(false)


## Proposed: The free rect in canvas coordinates (WindowManager.free_rect_changed, wired by DungeonScene); the framing
## eases over VisualTimings.camera_framing (0.25 s, QUAD out) when [param animate].
func set_free_rect(rect: Rect2, animate: bool = true) -> void:
	var start := _current_frame()
	_has_free_rect = true
	_frame_goal = rect
	_kill(_frame_tween)
	if not animate or not is_inside_tree() or start == rect:
		_frame = rect
		_update(false)
		return
	_frame = start
	_frame_tween = create_tween()
	_frame_tween.tween_method(_set_frame_progress.bind(start, rect), 0.0, 1.0, _timings.camera_framing) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Addition: the free rect the camera frames the hero in (the eased one while it eases).
func framing_rect() -> Rect2:
	return _current_frame()


## Proposed: The setting "Keep the hero visible beside windows" (off: the anchor stays at the map area's centre).
func set_frame_hero(on: bool) -> void:
	_frame_hero = on
	_update(false)


## Addition: the durations of the framing, blink and kick (DungeonView passes the replay's resource).
func set_timings(visual_timings: VisualTimings) -> void:
	if visual_timings != null:
		_timings = visual_timings


## Proposed: Jumps to the framed position at once (run start, spawn, floor change).
func snap() -> void:
	_kill(_blink_tween)
	_blink_offset = Vector2.ZERO
	if _frame_tween != null and _frame_tween.is_valid():
		_kill(_frame_tween)
		_frame = _frame_goal
	_update(true)


## Proposed: The screen kick, now a thin wrapper (DECISIONS JU8): a crit's trauma (VisualTimings.trauma_crit) along
## [param direction], the hit's direction, attacker to hero.
func kick(direction: Vector2) -> void:
	add_trauma(_timings.trauma_crit, direction)


## Addition (DECISIONS JU8; ARCHITECTURE §39.4): adds [param amount] of trauma (the total stays at most 1). The shake
## leans along [param from], the blow's direction (attacker to victim: the picture is pushed along it); zero for no
## direction (an area blast, a roar). Nothing while Screen shake is Off.
func add_trauma(amount: float, from: Vector2) -> void:
	if amount <= 0.0 or _shake_level <= 0:
		return
	_trauma = minf(1.0, _trauma + amount)
	# The camera moves against the blow, so the picture moves with it.
	_shake_bias = -from.normalized() if from != Vector2.ZERO else Vector2.ZERO
	_shake_wait = 0.0


## Addition (ARCHITECTURE §39.4): the Screen shake level (Settings.SCREEN_SHAKE: 0 Off, 1 Gentle, 2 Full), applied by
## DungeonView. Off ends a shake at once.
func set_shake_strength(level: int) -> void:
	_shake_level = clampi(level, 0, 2)
	if _shake_level == 0:
		_trauma = 0.0
		_set_shake(Vector2.ZERO)


## Addition: the Screen shake level.
func shake_strength() -> int:
	return _shake_level


## Addition: the trauma left (0 to 1; tests).
func trauma() -> float:
	return _trauma


## Addition: the shake's offset now, whole canvas pixels (zero at rest; tests).
func shake_offset() -> Vector2:
	return _shake_offset


## Addition: advances the shake by [param delta] seconds: the trauma decays, and every SHAKE_SAMPLE a new offset of
## trauma² × the level's maximum is drawn (CameraRig._process calls it; tests step it by hand).
func advance_shake(delta: float) -> void:
	if _trauma <= 0.0:
		if _shake_offset != Vector2.ZERO:
			_set_shake(Vector2.ZERO)
		return
	_trauma = maxf(0.0, _trauma - _timings.trauma_decay * maxf(delta, 0.0))
	if _trauma <= 0.0:
		_set_shake(Vector2.ZERO)
		return
	_shake_wait -= delta
	if _shake_wait > 0.0:
		return
	_shake_wait = SHAKE_SAMPLE
	var amplitude := _trauma * _trauma * _timings.shake_max(_shake_level)
	var angle := _rng.randf() * TAU
	var direction := Vector2.from_angle(angle) + _shake_bias * SHAKE_BIAS
	if direction.length_squared() < 0.0001:
		# The random direction met the bias head on: lean along the bias (milestone 20 step 6's fix: the raw angle
		# pointed toward the blow, which test_hit_feel caught about once in thirty runs).
		direction = _shake_bias if _shake_bias != Vector2.ZERO else Vector2.from_angle(angle)
	_set_shake((direction.normalized() * amplitude).round())


## Addition: the screen position of world point [param world_pos] (canvas pixels).
func world_to_canvas(world_pos: Vector2) -> Vector2:
	return world_pos - position


## Proposed: The camera position of the UI_DESIGN 3.8 formula, rounded: a pure function for tests. [param target] is
## the hero's world position, [param anchor] where it should appear on the canvas, [param canvas] the canvas size,
## [param map_px] the map's extent and [param free_rect] the free rect (canvas coordinates). Returns the camera's
## centre in world space.
static func framed_position(target: Vector2, anchor: Vector2, canvas: Vector2, map_px: Vector2,
		free_rect: Rect2) -> Vector2:
	var cam := target - anchor + canvas / 2.0
	cam.x = _framed_axis(cam.x, canvas.x, map_px.x, free_rect.position.x, free_rect.size.x)
	cam.y = _framed_axis(cam.y, canvas.y, map_px.y, free_rect.position.y, free_rect.size.y)
	return cam.round()


## Addition: the same framing as the camera's top-left corner on whole pixels (what the rig applies: it equals
## framed_position - canvas / 2 on even canvases, and keeps the hero exactly on the anchor on odd ones).
static func framed_top_left(target: Vector2, anchor: Vector2, map_px: Vector2, free_rect: Rect2) -> Vector2:
	var top_left := target - anchor
	top_left.x = _top_left_axis(top_left.x, map_px.x, free_rect.position.x, free_rect.size.x)
	top_left.y = _top_left_axis(top_left.y, map_px.y, free_rect.position.y, free_rect.size.y)
	return top_left.round()


## Addition: where the hero should appear in [param frame] (UI_DESIGN 3.8: the free rect's centre, floored).
static func anchor_of(frame: Rect2) -> Vector2:
	return Vector2(floorf(frame.position.x + frame.size.x / 2.0), floorf(frame.position.y + frame.size.y / 2.0))


## Addition: the map area of a [param canvas]: the canvas minus the 240-px sidebar (UI_DESIGN 2.3).
static func map_area_of(canvas: Vector2) -> Rect2:
	var width := canvas.x - SIDEBAR_WIDTH
	if width < 32.0:
		width = canvas.x
	return Rect2(0.0, 0.0, width, canvas.y)


static func _framed_axis(cam: float, canvas_extent: float, map_extent: float, free_start: float,
		free_extent: float) -> float:
	if map_extent <= free_extent:
		return map_extent / 2.0 + canvas_extent / 2.0 - free_start - free_extent / 2.0
	return clampf(cam, canvas_extent / 2.0 - free_start, map_extent + canvas_extent / 2.0 - free_start - free_extent)


static func _top_left_axis(top_left: float, map_extent: float, free_start: float, free_extent: float) -> float:
	if map_extent <= free_extent:
		return map_extent / 2.0 - free_start - free_extent / 2.0
	return clampf(top_left, -free_start, map_extent - free_start - free_extent)


func _canvas() -> Vector2:
	if not is_inside_tree():
		return Vector2(960.0, 540.0)
	return get_viewport().get_visible_rect().size


func _current_frame() -> Rect2:
	if _has_free_rect:
		return _frame
	return map_area_of(_canvas())


func _update(snapping: bool) -> void:
	if not is_inside_tree():
		return
	var canvas := _canvas()
	var frame := _current_frame() if _frame_hero else map_area_of(canvas)
	# Without a followed node (the hero's view is freed behind a floor change's curtain) the camera stays put.
	var target_pos := _last_target if _has_last else _map_px / 2.0
	var followed := followed_node()
	if followed != null:
		target_pos = followed.global_position
	var framed := framed_top_left(target_pos, anchor_of(frame), _map_px, frame)
	if snapping:
		_kill(_blink_tween)
		_blink_offset = Vector2.ZERO
	elif _has_last and followed != null and target_pos.distance_to(_last_target) > BLINK_DISTANCE:
		# A blink: keep the picture where it was and ease to the new framing.
		_kill(_blink_tween)
		_blink_offset = (position - _shake_offset) - framed
		_blink_tween = create_tween()
		_blink_tween.tween_method(_set_blink, _blink_offset, Vector2.ZERO, _timings.camera_blink) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_last_target = target_pos
	_has_last = _has_last or followed != null
	var top_left := (framed + _blink_offset).round() + _shake_offset
	if position != top_left:
		position = top_left


func _on_target_moved() -> void:
	_update(false)


func _set_frame_progress(progress: float, start: Rect2, goal: Rect2) -> void:
	_frame = Rect2(start.position.lerp(goal.position, progress), start.size.lerp(goal.size, progress))
	_update(false)


func _set_blink(offset_px: Vector2) -> void:
	_blink_offset = offset_px
	_update(false)


func _set_shake(offset_px: Vector2) -> void:
	_shake_offset = offset_px.round()
	_update(false)


static func _kill(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
