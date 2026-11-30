class_name PixelBurst
extends Node2D
## The world's particles (milestone 20 step 4; DECISIONS JU10, JU11; ARCHITECTURE §39.5; UI_DESIGN 32.5, 32.6): one
## node on the FX layer that draws every particle itself, as squares of 1 or 2 canvas pixels in palette colours on
## whole pixels, opaque and unblended, so the pixel art stays crisp (CPUParticles2D and GPUParticles2D blur sub-pixel
## positions at the game's integer scale and are not used). The bursts are data (BurstDef, data/fx/bursts/<id>.tres).
##
## - [method emit] throws a burst at a world position (a hit's sparks or blood, a death, embers, a level-up's pillar).
## - [method fly] sends a burst to a point of the screen (the HUD's gold row, XP bar or Bag button) on a curve, its
##   particles 0.03 s apart, and calls back when the first one lands: the HUD then counts, fills or bumps. The flights
##   draw on their own canvas layer above the HUD (FLIGHT_LAYER), so a coin reaches the sidebar instead of vanishing
##   under it.
## - At most [constant BUDGET] particles live at once; past that a new burst is trimmed, never the oldest.
## - The Particles setting ([method set_amount]): Full, Reduced (half the counts, no ambient bursts) or Off (none, and
##   no flights: the HUD shows its values at once).
## - The hit-stop holds the world's particles with the entity views ([method set_held]); the flights fly on.
##
## Randomness is presentation only: its own unseeded RandomNumberGenerator, never a run's SeededRng (rule 3), so no
## burst can move a seed, a save or the golden run. Tests seed it ([method set_seed]) and step it by hand
## ([method advance]).
##
## Addition (milestone 21 step 4; DECISIONS MJ5; ARCHITECTURE §40.5; UI_DESIGN 33.5): a floor line per particle
## ([member BurstDef.floor_lines]), particles flying over the floor's plane ([member BurstDef.floor_plane]: their motion
## along a blow moves their point on the floor, their height falls to it), a throw's speed scale ([method emit]'s
## [param speed_scale]), and landing callbacks: a particle of a [member BurstDef.stains] burst that lands is handed to
## [method set_landing]'s callback (DungeonView turns it into a lasting dot) and dropped.
##
## Addition (milestone 21 step 5; ARCHITECTURE §40.6): a swaying particle that lands (a won bout's petals) lies where it
## was drawn, its sway stopped, and a coin that landed lies flat (it turns only while it moves). No burst before this
## step both sways and lands, nor draws a coin that lands. The petal shape (it tumbles while it flies) and the floor
## shadow of [member BurstDef.shadow] (a 1-px dark line under where the particle lies, drawn under every particle).

## The most particles alive at once (UI_DESIGN 32.5).
const BUDGET := 600
## Where the bursts live: data/fx/bursts/<id>.tres.
const BURSTS_ROOT := "res://data/fx/bursts"
## [method set_amount]: no particles (Settings.PARTICLES Off).
const AMOUNT_OFF := 0
## [method set_amount]: half the counts and no ambient bursts.
const AMOUNT_REDUCED := 1
## [method set_amount]: every particle (the default).
const AMOUNT_FULL := 2
## The canvas layer the flights draw on: above the HUD (10), under the windows (20).
const FLIGHT_LAYER := 11
## Seconds between two particles of a flight (UI_DESIGN 32.6).
const FLIGHT_STAGGER := 0.03
## A flight particle's duration, from x to y seconds (UI_DESIGN 32.6), eased QUAD in.
const FLIGHT_TIME := Vector2(0.35, 0.55)
## The side of a flying item icon, in canvas pixels (UI_DESIGN 32.6: "their 16×16 icon").
const ICON_SIZE := 16
## How far up a flight's curve first lifts, in canvas pixels.
const FLIGHT_LIFT := 20.0
## The sway's rate of [member BurstDef.wobble], radians per second.
const WOBBLE_RATE := 9.0
## The share of a bubble's life after which it pops into four dots.
const BUBBLE_POP := 0.85
## A coin turns edge-on every this many seconds.
const COIN_TURN := 0.08
## Addition (milestone 21 step 5): a petal tumbles edge-on every this many seconds.
const PETAL_TURN := 0.12
## Addition (milestone 21 step 5): the colour of a particle's floor shadow (BurstDef.shadow).
const SHADOW := Color(0.0, 0.0, 0.0, 0.45)
## Addition (milestone 21 step 5): the dark rim of a disc (a coin lying on the sand), the palette's brass_lo.
const DISC_RIM := Color("#6A4719")

static var _cache: Dictionary = {}

var _amount: int = AMOUNT_FULL
var _held: bool = false
var _rng := RandomNumberGenerator.new()
var _frame: int = 0
# The world's particles, one entry per particle in each array (swap-removed when they die).
var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _kind := PackedInt32Array()
var _tint := PackedColorArray()
var _pick := PackedInt32Array()
var _ground := PackedFloat32Array()
# Milestone 21 step 4: a floor-plane particle's upward speed (its height's; 0 for the others).
var _lift := PackedFloat32Array()
# Milestone 21 step 4: who is told of a staining particle's landing (func(at: Vector2, size: int, color: Color)).
var _landing: Callable = Callable()
# The definitions the particles use (by _kind) and each one's slot.
var _defs: Array[BurstDef] = []
var _slots: Dictionary = {}
var _emitters: Array[_Emitter] = []
var _flights: Array[_Flight] = []
var _flight_layer: CanvasLayer = null
var _flight_canvas: Node2D = null


# A burst whose particles start over its definition's duration (a pillar).
class _Emitter extends RefCounted:
	var def: BurstDef
	var origin: Vector2
	var direction: Vector2
	var tint: Color
	var speed_scale: float = 1.0
	var total: int = 0
	var spawned: int = 0
	var elapsed: float = 0.0


# A burst flying to a point of the screen; its particles share the target and the landing callback.
class _Flight extends RefCounted:
	var def: BurstDef
	var texture: Texture2D
	var tint: Color = Color.WHITE
	var target: Vector2
	var starts := PackedVector2Array()
	var controls := PackedVector2Array()
	var delays := PackedFloat32Array()
	var times := PackedFloat32Array()
	var picks := PackedInt32Array()
	var arrived := PackedByteArray()
	var left: int = 0
	var elapsed: float = 0.0
	var landed: bool = false
	var on_landed: Callable


func _init() -> void:
	_rng.randomize()
	set_process(false)


func _process(delta: float) -> void:
	advance(delta)


## The burst [param burst_id] (data/fx/bursts/<id>.tres), loaded once and shared: never change it. An unknown id is a
## programmer error (null).
static func burst(burst_id: StringName) -> BurstDef:
	if _cache.has(burst_id):
		return _cache[burst_id]
	var path := "%s/%s.tres" % [BURSTS_ROOT, burst_id]
	var def: BurstDef = null
	if ResourceLoader.exists(path):
		def = load(path) as BurstDef
	if def == null:
		push_error("PixelBurst: unknown burst '%s' (no %s)." % [burst_id, path])
		return null
	_cache[burst_id] = def
	return def


## Whether [param burst_id] names a burst file.
static func has_burst(burst_id: StringName) -> bool:
	return _cache.has(burst_id) or ResourceLoader.exists("%s/%s.tres" % [BURSTS_ROOT, burst_id])


## Every burst id of data/fx/bursts, sorted.
static func burst_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for file: String in DirAccess.get_files_at(BURSTS_ROOT):
		var file_name := file.trim_suffix(".remap")
		if file_name.ends_with(".tres"):
			out.append(StringName(file_name.get_basename()))
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


## The Particles setting: [constant AMOUNT_OFF], [constant AMOUNT_REDUCED] or [constant AMOUNT_FULL] (Settings.PARTICLES,
## applied by DungeonView). Off drops every particle at once and lands the flights.
func set_amount(level: int) -> void:
	_amount = clampi(level, AMOUNT_OFF, AMOUNT_FULL)
	if _amount == AMOUNT_OFF:
		clear()


## The Particles setting in use (AMOUNT_*).
func amount_level() -> int:
	return _amount


## The hit-stop (DungeonView.set_held): while [param on] the world's particles and the bursts still to start hold
## still; the flights to the HUD fly on.
func set_held(on: bool) -> void:
	_held = on


## Whether the hit-stop holds the world's particles now.
func is_held() -> bool:
	return _held


## Seeds the presentation random generator (tests and captures want the same burst twice).
func set_seed(value: int) -> void:
	_rng.seed = value


## Addition (milestone 21 step 4): [param callback] is told of every landing of a particle of a
## [member BurstDef.stains] burst, [code]func(at: Vector2, size: int, color: Color)[/code] (its whole pixel, its side and
## its colour as drawn), once, after the frame's step (never during [method emit]); the particle is then dropped. An
## empty Callable takes it back (the particles then lie where they land, like the others).
func set_landing(callback: Callable) -> void:
	_landing = callback


## Throws the burst [param burst_id] from [param at] (world pixels, before the burst's own offset): along
## [param direction] when given (a hit's), else its own angle; its colours multiplied by [param tint]; its count scaled
## by [param amount] (a crit's 1.5, an area's share per cell). Returns the particles it will make (0 when the setting is
## Off, the burst is ambient and the setting Reduced, or the budget is full), trimmed to the budget. Addition
## (milestone 21 step 4): [param speed_scale] multiplies the throw's speed (blood by the share of health lost).
func emit(burst_id: StringName, at: Vector2, direction: Vector2 = Vector2.ZERO, tint: Color = Color.WHITE,
		amount: float = 1.0, speed_scale: float = 1.0) -> int:
	var def := burst(burst_id)
	if def == null:
		return 0
	var n := mini(count_for(def, amount), maxi(0, BUDGET - live_count()))
	if n <= 0:
		return 0
	var origin := at + def.offset
	if def.duration > 0.0:
		var emitter := _Emitter.new()
		emitter.def = def
		emitter.origin = origin
		emitter.direction = direction
		emitter.tint = tint
		emitter.speed_scale = speed_scale
		emitter.total = n
		_emitters.append(emitter)
	else:
		var slot := _slot_of(def)
		for i in n:
			_spawn(def, slot, origin, direction, tint, i, n, speed_scale)
	set_process(true)
	queue_redraw()
	return n


## Sends the burst [param burst_id] from [param from] (world pixels) to [param to_screen] (canvas pixels, the HUD's
## target: Hud.fly_target) on a curve; [param on_landed] is called once, when its first particle lands (never during
## this call; at once when the flights are dropped by [method clear]). [param count] replaces the burst's own count
## (coins by the amount, halved at Reduced); [param texture] makes it an icon (an item, ICON_SIZE). Returns false when
## nothing flies (the setting is Off, the budget is full): the caller shows its value at once.
func fly(burst_id: StringName, from: Vector2, to_screen: Vector2, on_landed: Callable, count: int = -1,
		texture: Texture2D = null) -> bool:
	if _amount <= AMOUNT_OFF:
		return false
	var def := burst(burst_id)
	if def == null:
		return false
	var n := count_for(def) if count <= 0 else (count if _amount >= AMOUNT_FULL else maxi(1, ceili(count * 0.5)))
	n = mini(n, maxi(0, BUDGET - live_count()))
	if n <= 0:
		return false
	var flight := _Flight.new()
	flight.def = def
	flight.texture = texture
	flight.target = to_screen
	flight.on_landed = on_landed
	flight.left = n
	var start := _to_screen(from + def.offset)
	var half := deg_to_rad(def.spread) * 0.5
	for i in n:
		var jitter := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * def.radius
		var p0 := (start + jitter).floor()
		var out := Vector2.from_angle(deg_to_rad(def.angle) + _rng.randf_range(-half, half))
		var push := out * _rng.randf_range(def.speed.x, def.speed.y) * 0.25
		flight.starts.append(p0)
		flight.controls.append(p0 + push + Vector2(0.0, -FLIGHT_LIFT))
		flight.delays.append(i * FLIGHT_STAGGER)
		flight.times.append(_rng.randf_range(FLIGHT_TIME.x, FLIGHT_TIME.y))
		flight.picks.append(_rng.randi())
		flight.arrived.append(0)
	_ensure_flight_layer()
	_flights.append(flight)
	set_process(true)
	return true


## How many particles [param def] makes now: a random count of its range scaled by [param amount] (at least one while
## [param amount] is above 0), halved at Reduced (at least one), none at Off or for an ambient burst at Reduced.
func count_for(def: BurstDef, amount: float = 1.0) -> int:
	if def == null or _amount <= AMOUNT_OFF or amount <= 0.0:
		return 0
	if def.ambient and _amount < AMOUNT_FULL:
		return 0
	var n := _rng.randi_range(mini(def.count.x, def.count.y), maxi(def.count.x, def.count.y))
	if n <= 0:
		return 0
	n = maxi(1, roundi(n * amount))
	if _amount == AMOUNT_REDUCED:
		n = maxi(1, ceili(n * 0.5))
	return n


## Advances every particle by [param delta] seconds (the node's _process calls it each frame; tests call it by hand):
## the world's particles and the bursts still starting unless held, the flights always.
func advance(delta: float) -> void:
	if not _held:
		_step_world(delta)
		_step_emitters(delta)
	_step_flights(delta)
	_frame += 1
	queue_redraw()
	if _flight_canvas != null:
		_flight_canvas.queue_redraw()
	if is_idle():
		set_process(false)


## Drops every particle and burst at once (a floor change, the Off setting); the flights land now (their callbacks
## run), so the HUD never waits for coins that will not come.
func clear() -> void:
	_pos.clear()
	_vel.clear()
	_age.clear()
	_life.clear()
	_kind.clear()
	_tint.clear()
	_pick.clear()
	_ground.clear()
	_lift.clear()
	_emitters.clear()
	land_flights()
	queue_redraw()


## Lands every flight now: each one's callback runs once (if it has not yet) and its particles go.
func land_flights() -> void:
	var flights := _flights.duplicate()
	_flights.clear()
	for flight: _Flight in flights:
		_land(flight)
	if _flight_canvas != null:
		_flight_canvas.queue_redraw()


## The particles alive now: the world's and the flights' still in the air.
func live_count() -> int:
	var n := _pos.size()
	for flight: _Flight in _flights:
		n += flight.left
	return n


## The world's particles alive now (tests).
func world_count() -> int:
	return _pos.size()


## The particles of bursts that start over time and have not started yet (tests).
func pending_count() -> int:
	var n := 0
	for emitter: _Emitter in _emitters:
		n += emitter.total - emitter.spawned
	return n


## The flights still in the air (tests).
func flights_in_flight() -> int:
	return _flights.size()


## Whether nothing is alive, starting or flying.
func is_idle() -> bool:
	return _pos.is_empty() and _emitters.is_empty() and _flights.is_empty()


## Where the world's particles are drawn now: their whole-pixel positions (tests: never between pixels).
func drawn_positions() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in _pos.size():
		out.append(_draw_point(i))
	return out


## The burst ids of the world's particles, one per particle (tests).
func particle_bursts() -> Array[StringName]:
	var out: Array[StringName] = []
	for i in _kind.size():
		out.append(_defs[_kind[i]].id)
	return out


## Where the particles of the flights in the air are now, in canvas pixels (tests).
func flight_positions() -> PackedVector2Array:
	var out := PackedVector2Array()
	for flight: _Flight in _flights:
		for i in flight.starts.size():
			if flight.arrived[i] == 0 and flight.elapsed >= flight.delays[i]:
				out.append(_flight_point(flight, i))
	return out


# --- Particles -------------------------------------------------------------------------------------------------------


func _slot_of(def: BurstDef) -> int:
	if _slots.has(def):
		return _slots[def]
	var slot := _defs.size()
	_defs.append(def)
	_slots[def] = slot
	return slot


# Particle [param index] of [param total] of [param def] from [param origin], within the budget (a ring spaces its
# particles evenly round the circle); its speed times [param speed_scale].
func _spawn(def: BurstDef, slot: int, origin: Vector2, direction: Vector2, tint: Color, index: int = 0,
		total: int = 1, speed_scale: float = 1.0) -> void:
	if live_count() >= BUDGET:
		return
	var heading := deg_to_rad(def.angle)
	if direction != Vector2.ZERO and not def.keep_angle:
		heading = direction.angle()
	var half := deg_to_rad(def.spread) * 0.5
	# Milestone 21 step 4: a floor-plane burst without a blow (a bleed tick) sprays all round.
	if def.floor_plane and direction == Vector2.ZERO:
		half = PI
	var unit := Vector2.from_angle(heading + _rng.randf_range(-half, half))
	var at := origin
	# Milestone 21 step 3: a ring or a rim lying on the floor is flattened, its outward motion too.
	var stretch := Vector2.ONE
	match def.emit_shape:
		&"ring":
			unit = Vector2.from_angle(heading + TAU * float(index) / float(maxi(total, 1)))
			stretch = Vector2(1.0, def.squash)
			at = origin + unit * def.radius * stretch
		&"rim":
			at = origin + Vector2.from_angle(_rng.randf() * TAU) * def.radius * Vector2(1.0, def.squash)
		&"column":
			at = origin + Vector2(_rng.randf_range(-def.radius, def.radius), 0.0)
		_:
			if def.radius > 0.0:
				at = origin + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * def.radius
	_pos.append(at)
	_vel.append(unit * _rng.randf_range(def.speed.x, def.speed.y) * stretch * maxf(speed_scale, 0.0))
	_age.append(0.0)
	_life.append(maxf(_rng.randf_range(def.life.x, def.life.y), 0.001))
	_kind.append(slot)
	_tint.append(tint)
	_pick.append(_rng.randi() & 0x3FFFFFFF)
	# Milestone 21 step 4: a floor line of its own (a floor-plane particle's moves with it), and a pop upward.
	if def.floor_lines != Vector2.ZERO:
		var lo := minf(def.floor_lines.x, def.floor_lines.y)
		var hi := maxf(def.floor_lines.x, def.floor_lines.y)
		var below := _rng.randf_range(lo, hi)
		_ground.append((at.y if def.floor_plane else origin.y) + below)
	else:
		_ground.append(origin.y + def.ground if def.ground > 0.0 else INF)
	_lift.append(_rng.randf_range(def.pop.x, def.pop.y) if def.floor_plane else 0.0)


func _step_world(delta: float) -> void:
	var landed: Array[Array] = []
	var i := 0
	var n := _pos.size()
	while i < n:
		var age := _age[i] + delta
		if age >= _life[i]:
			_remove_at(i)
			n -= 1
			continue
		_age[i] = age
		var def := _defs[_kind[i]]
		if def.floor_plane:
			if _step_on_floor(i, def, delta) and def.stains and _landing.is_valid():
				var color := def.color_at(age / _life[i], _pick[i]) * _tint[i]
				landed.append([_pos[i].floor(), def.size, color])
				_remove_at(i)
				n -= 1
				continue
			i += 1
			continue
		var v := _vel[i]
		v.y += (-def.gravity if def.rises else def.gravity) * delta
		if def.drag > 0.0:
			v *= maxf(0.0, 1.0 - def.drag * delta)
		var p := _pos[i] + v * delta
		if p.y >= _ground[i] and v.y > 0.0:
			# Milestone 21 step 5: a swaying particle lies where it was drawn as it lands (its sway stops there).
			if def.wobble > 0.0 and _vel[i] != Vector2.ZERO:
				p.x += _sway(i, def)
			p.y = _ground[i]
			v = Vector2.ZERO
			if def.stains and _landing.is_valid():
				var color := def.color_at(age / _life[i], _pick[i]) * _tint[i]
				landed.append([p.floor(), def.size, color])
				_remove_at(i)
				n -= 1
				continue
		_pos[i] = p
		_vel[i] = v
		i += 1
	# The landings are told after the step, so a callback never meets the arrays half stepped.
	for landing: Array in landed:
		_landing.call(landing[0], landing[1], landing[2])


# Milestone 21 step 4: steps the floor-plane particle [param i] of [param def] by [param delta]: its point on the floor
# moves by its velocity (slowed by the drag), its height over that point (its floor line's distance) by its upward
# speed under gravity. True when it lands now (it lies on its floor line from then on).
func _step_on_floor(i: int, def: BurstDef, delta: float) -> bool:
	var floor_y := _ground[i]
	var p := _pos[i]
	var height := floor_y - p.y
	var v := _vel[i]
	var w := _lift[i]
	if height <= 0.0 and v == Vector2.ZERO and w == 0.0:
		return false
	if def.drag > 0.0:
		v *= maxf(0.0, 1.0 - def.drag * delta)
	w -= def.gravity * delta
	height += w * delta
	floor_y += v.y * delta
	p.x += v.x * delta
	var lands := height <= 0.0 and w <= 0.0
	if lands:
		height = 0.0
		v = Vector2.ZERO
		w = 0.0
		# Milestone 21 step 5: a swaying particle (a petal) lies where it was drawn.
		if def.wobble > 0.0:
			p.x += _sway(i, def)
	p.y = floor_y - height
	_pos[i] = p
	_vel[i] = v
	_lift[i] = w
	_ground[i] = floor_y
	return lands


func _step_emitters(delta: float) -> void:
	var k := _emitters.size() - 1
	while k >= 0:
		var emitter := _emitters[k]
		emitter.elapsed += delta
		var due := mini(emitter.total, ceili(emitter.total * clampf(emitter.elapsed / emitter.def.duration, 0.0, 1.0)))
		if due > emitter.spawned:
			var slot := _slot_of(emitter.def)
			for i in range(emitter.spawned, due):
				_spawn(emitter.def, slot, emitter.origin, emitter.direction, emitter.tint, i, emitter.total,
						emitter.speed_scale)
			emitter.spawned = due
		if emitter.spawned >= emitter.total:
			_emitters.remove_at(k)
		k -= 1


# Swap-removes particle [param i].
func _remove_at(i: int) -> void:
	var last := _pos.size() - 1
	if i != last:
		_pos[i] = _pos[last]
		_vel[i] = _vel[last]
		_age[i] = _age[last]
		_life[i] = _life[last]
		_kind[i] = _kind[last]
		_tint[i] = _tint[last]
		_pick[i] = _pick[last]
		_ground[i] = _ground[last]
		_lift[i] = _lift[last]
	_pos.resize(last)
	_vel.resize(last)
	_age.resize(last)
	_life.resize(last)
	_kind.resize(last)
	_tint.resize(last)
	_pick.resize(last)
	_ground.resize(last)
	_lift.resize(last)


# The whole-pixel point particle [param i] is drawn at (its sway included while it moves: milestone 21 step 5, a
# landed petal lies still).
func _draw_point(i: int) -> Vector2:
	var p := _pos[i]
	var def := _defs[_kind[i]]
	if def.wobble > 0.0 and (_vel[i] != Vector2.ZERO or _lift[i] != 0.0):
		p.x += _sway(i, def)
	return p.floor()


# The sideways sway of particle [param i] of [param def] at its age, in pixels.
func _sway(i: int, def: BurstDef) -> float:
	return sin(_age[i] * WOBBLE_RATE + float(_pick[i] & 255)) * def.wobble


func _draw() -> void:
	# Milestone 21 step 5: the shadows first, under every particle.
	for i in _pos.size():
		var def := _defs[_kind[i]]
		if def.shadow and _ground[i] != INF:
			var extent := _extent(def)
			var at := _draw_point(i)
			draw_rect(Rect2(Vector2(at.x + extent.position.x, floorf(_ground[i]) + extent.end.y),
					Vector2(extent.size.x, 1.0)), SHADOW)
	for i in _pos.size():
		var def := _defs[_kind[i]]
		# Reduce flashing (DECISIONS JU17): a flickering particle is drawn steadily.
		if def.flicker > 0.0 and not EntityView.reduce_flashing and _flickers(_pick[i], def.flicker):
			continue
		var t := _age[i] / _life[i]
		var color := def.color_at(t, _pick[i]) * _tint[i]
		_draw_shape(self, def, _draw_point(i), color, t, _vel[i], _age[i], _pick[i])


# Milestone 21 step 5: the pixels a particle of [param def] covers round its point (a square from it; a plus or a disc
# 1 px round it).
static func _extent(def: BurstDef) -> Rect2:
	if def.shape == &"plus" or def.shape == &"disc":
		return Rect2(-1.0, -1.0, 3.0, 3.0)
	return Rect2(0.0, 0.0, float(def.size), float(def.size))


# Whether a flickering particle (its [param pick]) is hidden this frame, for a [param share] of the frames.
func _flickers(pick: int, share: float) -> bool:
	var h := (pick + _frame * 40503) & 0xFFFF
	h = ((h ^ (h >> 7)) * 2654435) & 0xFFFF
	return float(h % 100) < share * 100.0


# Draws one particle of [param def] at the whole pixel [param at] on [param item].
static func _draw_shape(item: CanvasItem, def: BurstDef, at: Vector2, color: Color, t: float, velocity: Vector2,
		age: float, pick: int) -> void:
	var side := float(def.size)
	match def.shape:
		&"plus":
			item.draw_rect(Rect2(at + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), color)
			item.draw_rect(Rect2(at + Vector2(0.0, -1.0), Vector2(1.0, 3.0)), color)
		&"bubble":
			if t < BUBBLE_POP:
				item.draw_rect(Rect2(at, Vector2(side, side)), color)
			else:
				for corner: Vector2 in [Vector2(-1, -1), Vector2(side, -1), Vector2(-1, side), Vector2(side, side)]:
					item.draw_rect(Rect2(at + corner, Vector2.ONE), color)
		&"coin":
			# Milestone 21 step 5: a coin that landed lies flat (it turns while it moves).
			var edge := velocity != Vector2.ZERO and int(age / COIN_TURN) % 2 == 1
			var width := 1.0 if edge and side > 1.0 else side
			item.draw_rect(Rect2(at + Vector2(floorf((side - width) / 2.0), 0.0), Vector2(width, side)), color)
		&"disc":
			# Milestone 21 step 5: a round 3×3 coin (a plus, its corners its dark rim) that turns edge-on (a 1×3 line)
			# while it moves and lies flat.
			if velocity == Vector2.ZERO or int(age / COIN_TURN) % 2 == 0:
				item.draw_rect(Rect2(at + Vector2(-1.0, -1.0), Vector2(3.0, 3.0)), DISC_RIM)
				item.draw_rect(Rect2(at + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), color)
			item.draw_rect(Rect2(at + Vector2(0.0, -1.0), Vector2(1.0, 3.0)), color)
		&"petal":
			# Milestone 21 step 5: a petal tumbles while it flies (flat, then edge-on, each at its own pace) and lies flat.
			var turned := velocity != Vector2.ZERO and int(age / PETAL_TURN + float(pick & 3) * 0.5) % 2 == 1
			item.draw_rect(Rect2(at, Vector2(side, 1.0 if turned and side > 1.0 else side)), color)
		&"arc":
			_draw_arc(item, at, velocity, color, pick)
		&"wisp":
			# Addition (2026-11-14, DECISIONS BL4): a rising streak, the square and a 1-px tail twice its side long
			# trailing behind its motion (a boss's ki: flame tongues, not dots).
			item.draw_rect(Rect2(at, Vector2(side, side)), color)
			var back := -velocity.normalized() if velocity != Vector2.ZERO else Vector2.DOWN
			var root := at + Vector2(floorf(side / 2.0), floorf(side / 2.0))
			for k in int(side) * 2:
				item.draw_rect(Rect2((root + back * (ceilf(side / 2.0) + k)).floor(), Vector2.ONE), color)
		_:
			item.draw_rect(Rect2(at, Vector2(side, side)), color)


# A zig-zag 1-px line from [param at] along [param velocity] (a lightning spark): four steps of 3 px, each bent 1 or
# 2 px to alternate sides, plotted pixel by pixel.
static func _draw_arc(item: CanvasItem, at: Vector2, velocity: Vector2, color: Color, pick: int) -> void:
	var dir := velocity.normalized() if velocity != Vector2.ZERO else Vector2.from_angle(float(pick % 628) / 100.0)
	var side := dir.orthogonal()
	var previous := at
	for k in range(1, 5):
		var bend := (1.5 if (pick >> k) & 1 == 0 else 2.0) * (1.0 if k % 2 == 0 else -1.0)
		var point := (at + dir * (3.0 * k) + side * bend).floor()
		_plot_line(item, previous, point, color)
		previous = point


# The pixels of the line from [param a] to [param b] (whole pixels), one 1-px rect each.
static func _plot_line(item: CanvasItem, a: Vector2, b: Vector2, color: Color) -> void:
	var steps := maxi(absi(int(b.x - a.x)), absi(int(b.y - a.y)))
	if steps == 0:
		item.draw_rect(Rect2(a, Vector2.ONE), color)
		return
	for s in steps + 1:
		item.draw_rect(Rect2(a.lerp(b, float(s) / steps).round(), Vector2.ONE), color)


# --- Flights ---------------------------------------------------------------------------------------------------------


func _step_flights(delta: float) -> void:
	var k := _flights.size() - 1
	while k >= 0:
		var flight := _flights[k]
		flight.elapsed += delta
		for i in flight.starts.size():
			if flight.arrived[i] == 0 and flight.elapsed >= flight.delays[i] + flight.times[i]:
				flight.arrived[i] = 1
				flight.left -= 1
				if not flight.landed:
					_call_landed(flight)
		if flight.left <= 0:
			_flights.remove_at(k)
		k -= 1


func _land(flight: _Flight) -> void:
	flight.left = 0
	for i in flight.arrived.size():
		flight.arrived[i] = 1
	if not flight.landed:
		_call_landed(flight)


func _call_landed(flight: _Flight) -> void:
	flight.landed = true
	if flight.on_landed.is_valid():
		flight.on_landed.call()


# Where particle [param i] of [param flight] is now: on the quadratic curve from its start through its control to the
# target, its progress eased QUAD in (slow off the floor, fast into the HUD), on whole pixels.
func _flight_point(flight: _Flight, i: int) -> Vector2:
	var t := clampf((flight.elapsed - flight.delays[i]) / flight.times[i], 0.0, 1.0)
	var e := t * t
	var u := 1.0 - e
	var p := flight.starts[i] * (u * u) + flight.controls[i] * (2.0 * u * e) + flight.target * (e * e)
	return p.floor()


func _draw_flights() -> void:
	for flight: _Flight in _flights:
		for i in flight.starts.size():
			if flight.arrived[i] == 1 or flight.elapsed < flight.delays[i]:
				continue
			var at := _flight_point(flight, i)
			if flight.texture != null:
				var half := Vector2(ICON_SIZE, ICON_SIZE) / 2.0
				_flight_canvas.draw_texture_rect(flight.texture, Rect2(at - half, Vector2(ICON_SIZE, ICON_SIZE)), false)
				continue
			var t := clampf((flight.elapsed - flight.delays[i]) / flight.times[i], 0.0, 1.0)
			var color := flight.def.color_at(t, flight.picks[i]) * flight.tint
			_draw_shape(_flight_canvas, flight.def, at, color, t, flight.target - at, flight.elapsed - flight.delays[i],
					flight.picks[i])


func _ensure_flight_layer() -> void:
	if _flight_layer != null:
		return
	_flight_layer = CanvasLayer.new()
	_flight_layer.name = "Flights"
	_flight_layer.layer = FLIGHT_LAYER
	add_child(_flight_layer)
	_flight_canvas = Node2D.new()
	_flight_canvas.name = "FlightCanvas"
	_flight_layer.add_child(_flight_canvas)
	_flight_canvas.draw.connect(_draw_flights)


# [param world] (this node's world pixels) on the canvas; unchanged outside the tree.
func _to_screen(world: Vector2) -> Vector2:
	if not is_inside_tree():
		return world
	return get_global_transform_with_canvas() * world
