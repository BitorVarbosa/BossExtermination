class_name BossStorm
extends Node2D
## The boss floor's storm (milestone 22 step 3, the user's change of 2026-11-09 to DECISIONS LV15: "make sure boss
## floors are really dramatic [...] thunder particles with flashes once in a while"; UI_DESIGN 34.4): while the floor
## shown holds a living boss, every [constant MIN_GAP] to [constant MAX_GAP] seconds lightning strikes a cell in view:
## a jagged bolt of whole pixels drops from above the view onto it, the screen flashes pale blue, the cell lights up,
## sparks fly, and thunder rolls a moment later. Once the boss falls the storm calms. Presentation only: its timing
## comes from its own unseeded RNG and nothing it does reaches the run (CLAUDE.md rule 3).
##
## Reduce flashing (EntityView.reduce_flashing) keeps the thunder and the sparks but drops the screen flash and the
## bolt's flicker (the bolt still draws, dimmer); the Particles setting thins the sparks as every burst. DungeonView owns
## it (a child over the entities) and gives it itself ([method bind]).

## The shortest and longest wait between two strikes, in seconds.
const MIN_GAP := 6.0
const MAX_GAP := 13.0
## The first strike comes this soon after the storm starts (a boss floor's arrival).
const FIRST_GAP := 2.5
## How long the bolt shows, and how long the screen's flash fades.
const BOLT_SECONDS := 0.22
const FLASH_SECONDS := 0.35
## The flash's peak strength over the map (a pale blue sheet).
const FLASH_ALPHA := 0.28
const FLASH_COLOR := Color(0.78, 0.86, 1.0)
## The bolt's colours: its core and its glow.
const BOLT_CORE := Color(1.0, 1.0, 1.0)
const BOLT_GLOW := Color(0.6, 0.75, 1.0, 0.7)
## How far above its cell the bolt starts, in pixels, and its zigzag's step and reach.
const BOLT_HEIGHT := 200.0
const BOLT_STEP := 6.0
const BOLT_SWAY := 4
## The thunder follows the flash after this delay (sound is slower than light).
const THUNDER_DELAY := 0.35
## The strike's cell is within this many cells of the hero.
const REACH := 5
## The cue it plays.
const THUNDER_CUE := &"thunder"

var _view: DungeonView = null
var _rng := RandomNumberGenerator.new()
var _wait: float = FIRST_GAP
var _active: bool = false
var _bolt: PackedVector2Array = PackedVector2Array()
var _bolt_left: float = 0.0
var _flash: ColorRect = null
var _flash_left: float = 0.0
var _thunder_left: float = -1.0
var _strikes: int = 0

## Captures (tools/screenshot): while true the storm stands still, its last strike's bolt and flash held on screen.
var held: bool = false


func _init() -> void:
	z_index = 200
	_rng.randomize()


## Binds the storm to [param view] (its floor, hero, fog, lights and bursts) and puts its flash over the map.
func bind(view: DungeonView) -> void:
	_view = view
	if _flash == null and view != null and view.screen_fx() != null:
		_flash = ColorRect.new()
		_flash.name = "StormFlash"
		_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flash.color = Color(FLASH_COLOR, 0.0)
		_flash.visible = false
		view.screen_fx().add_child(_flash)


## True while the floor shown holds a living boss (the storm rages).
func is_active() -> bool:
	return _active


## The strikes so far (tests).
func strikes() -> int:
	return _strikes


## The bolt's points now (empty when none shows; tests).
func bolt() -> PackedVector2Array:
	return _bolt


func _process(delta: float) -> void:
	advance(delta)


## Advances the storm by [param delta] seconds (its _process; tests step it by hand).
func advance(delta: float) -> void:
	var active := _rages()
	if active and not _active:
		_wait = FIRST_GAP
	_active = active
	if held:
		return
	if _bolt_left > 0.0:
		_bolt_left -= delta
		if _bolt_left <= 0.0:
			_bolt = PackedVector2Array()
		queue_redraw()
	if _flash != null and _flash_left > 0.0:
		_flash_left = maxf(_flash_left - delta, 0.0)
		var t := _flash_left / FLASH_SECONDS
		_flash.color = Color(FLASH_COLOR, FLASH_ALPHA * t * t)
		_flash.visible = _flash_left > 0.0
	if _thunder_left >= 0.0:
		_thunder_left -= delta
		if _thunder_left < 0.0:
			Audio.play(THUNDER_CUE)
	if not _active:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = _rng.randf_range(MIN_GAP, MAX_GAP)
		strike()


## Strikes now: a cell near the hero in view (else the hero's own), the bolt, the flash, the light, the sparks and,
## a moment later, the thunder.
func strike() -> void:
	if _view == null:
		return
	var cell := _target_cell()
	var at := _view.cell_to_world(cell)
	_strikes += 1
	_bolt = _zigzag(at)
	_bolt_left = BOLT_SECONDS
	queue_redraw()
	if _flash != null and not EntityView.reduce_flashing:
		var area := CameraRig.map_area_of(get_viewport().get_visible_rect().size) if is_inside_tree() else Rect2()
		_flash.position = area.position
		_flash.size = area.size
		_flash_left = FLASH_SECONDS
		_flash.color = Color(FLASH_COLOR, FLASH_ALPHA)
		_flash.visible = true
	_view.flash_light(cell, &"lightning", 3.0, FLASH_SECONDS)
	if _view.bursts() != null:
		_view.bursts().emit(_view.burst_for(ReplayBursts.SPARK_ARC), at, Vector2.ZERO, Color.WHITE, 1.5)
	_thunder_left = THUNDER_DELAY


func _draw() -> void:
	if _bolt.size() < 2:
		return
	var dim := EntityView.reduce_flashing
	var flicker := 1.0 if dim or _bolt_left > BOLT_SECONDS * 0.5 else 0.6
	var core := Color(BOLT_CORE, (0.6 if dim else 1.0) * flicker)
	var glow := Color(BOLT_GLOW, BOLT_GLOW.a * (0.5 if dim else 1.0) * flicker)
	for i in range(_bolt.size() - 1):
		_segment(_bolt[i], _bolt[i + 1], glow, 3.0)
	for i in range(_bolt.size() - 1):
		_segment(_bolt[i], _bolt[i + 1], core, 1.0)


# A straight run of whole pixels from [param a] to [param b] (axis-aligned rects, so the pixel art stays crisp).
func _segment(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var steps := maxi(1, ceili(maxf(absf(b.x - a.x), absf(b.y - a.y))))
	for s in steps + 1:
		var p := a.lerp(b, float(s) / float(steps)).floor()
		draw_rect(Rect2(p - Vector2(floorf(width / 2.0), 0.0), Vector2(width, 1.0)), color)


# The bolt's points from BOLT_HEIGHT above [param at] down onto it, swaying sideways a few pixels a step.
func _zigzag(at: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	var y := at.y - BOLT_HEIGHT
	var x := at.x
	while y < at.y:
		points.append(Vector2(x, y).floor())
		y += BOLT_STEP
		x += float(_rng.randi_range(-BOLT_SWAY, BOLT_SWAY))
	points.append(at.floor())
	return points


# A walkable cell in view within REACH of the hero, drawn by the storm's own RNG; the hero's cell when none.
func _target_cell() -> Vector2i:
	var dfloor := _view.current_floor()
	var hero := _view.hero_view()
	var origin := hero.cell if hero != null else Vector2i.ZERO
	if dfloor == null:
		return origin
	var cells: Array[Vector2i] = []
	for y in range(origin.y - REACH, origin.y + REACH + 1):
		for x in range(origin.x - REACH, origin.x + REACH + 1):
			var c := Vector2i(x, y)
			if c != origin and dfloor.is_walkable(c) and _view.fog().is_shown_visible(c):
				cells.append(c)
	if cells.is_empty():
		return origin
	return cells[_rng.randi_range(0, cells.size() - 1)]


# True while the floor shown holds a living boss.
func _rages() -> bool:
	if _view == null:
		return false
	var dfloor := _view.current_floor()
	return dfloor != null and dfloor.boss != null and dfloor.boss.boss_id != 0 and not dfloor.boss.slain
