class_name UiSpring
extends RefCounted
## The shared damped spring of milestone 21 (DECISIONS MJ6; ARCHITECTURE §40.2; UI_DESIGN 33.2): one per drawn item and
## channel, x'' = −k (x − target) − c·x' with k = (2πf)² and c = 2ζ·2πf, integrated in fixed 1/240-s steps out of each
## frame's delta (semi-implicit Euler), so every display rate draws the same curve: a 30-Hz frame shows what every
## second 60-Hz frame shows, a 144-Hz frame what the 240-Hz curve holds at its time. The drawn offset is the value
## rounded to whole canvas pixels, so a spring only ever moves a drawing by whole pixels (UI_DESIGN 33.1: no scaling,
## no squash); the owner's [code]apply[/code] callable receives it whenever it changes (a visual offset in the UI,
## the view's own drawing offset in the world). It never moves a click target and nothing waits for it.
##
## Presets (the frames at 60 fps, as drawn): SNAP (10 Hz, ζ 0.45; from 4: 4 2 0 −1 0), HOP (7 Hz, ζ 0.40; a 90 px/s
## kick toward a 1-px lift: 0 −1 −2 −2 −1, held at −1), KNOCK (9 Hz, ζ 0.35; kicks of 90, 180 and 300 px/s for 1, 2 and
## 3 px), BOUNCE (7 Hz, ζ 0.35; from 8: 8 6 2 −1 −2 −2 −1 0 1 1 0). A kick adds velocity to a running spring (two quick
## hits knock harder) up to [constant MAX_KICK]; [method displace] starts the drawing away from its rest.
##
## Clocks. A UI spring ([constant CLOCK_UI]) runs on the screen's clock and follows the Interface motion setting
## (Settings.MOTION, DECISIONS MJ11): Calm draws it at ζ = 1 (no overshoot) with half its kicks, Off draws no offset at
## all. A world spring ([constant CLOCK_WORLD]: the recoil, the numbers, a hovered pile, the enemy bars) runs on the
## replay's clock instead: [member world_held] (the hit-stop, DungeonView.set_held) holds it, [member world_rate] (the
## Animation speed, set by DungeonView) runs it ×1.5 at Fast (f ×1.5 with the kick's reach kept: the same pixels in two
## thirds of the time) and turns it off at Instant (0); Interface motion leaves it alone.
##
## The driver: one stepping of every live spring per frame (SceneTree.process_frame, the frame's process delta); a
## spring at rest is dropped from it (its last offset stays drawn: a hover held at −1 costs nothing); at most
## [constant MAX_LIVE] live at once (the oldest is settled to make room). The fixed steps are linear in (distance,
## velocity), so a frame's n steps are one precomputed matrix (cached by its parameters and step) rather than n
## iterations: the same curve at a fraction of the cost.
##
## Addition (phase C1, GDD §16.2-16.3): DyingHero's springs. A spring made with [method dh] or [method of_dh] runs DH's
## own force and drag (k, c: [code]a = k(target − x) − c·v[/code]) at DH's fixed 1/60-s step, so its curve matches DH
## frame for frame, and draws interpolated between its last two steps (120-144-Hz screens stay smooth). Its
## [member kind] says what it moves: [constant Kind.OFFSET] (pixels, drawn rounded as DD's), [constant Kind.SCALE]
## (a Vector2 resting at (1, 1), drawn unrounded, rest bound 0.002), [constant Kind.ROTATION] (degrees in x, drawn
## unrounded, rest bound 0.05°) or [constant Kind.VALUE] (a float in x: a camera's view size). Kicks are capped per kind
## ([constant KICK_CAPS]: UI offsets 300 px/s, rotation 360 °/s, scale 12 /s; [member max_kick] overrides it: world
## overlay offsets 600, world offsets 1,200). Calm (Interface motion) damps a DH spring critically (c = 2√k), halves
## its kicks and halves its targets' distance from rest; Off draws it at rest. [constant MAX_LIVE] is 128 (GDD §16.1's
## budget), and [method try_kick] gives a drawable a 0.15-s re-kick cooldown (a sweep across a crowd makes one wave);
## targets are never limited. The press of S9 ([constant DH_PRESS], k 300 / c 24, a −3 /s kick on its own channel)
## dips a button about 5 % at 0.05 s and settles in about 0.22 s with no visible rebound.

## The presets (UI_DESIGN 33.2).
enum Preset { SNAP, HOP, KNOCK, BOUNCE }
## Addition (phase C1): what a spring moves (GDD §16.3).
enum Kind { OFFSET, SCALE, ROTATION, VALUE }

## The screen's clock (menus, windows, the HUD).
const CLOCK_UI := 0
## The replay's clock (held by the hit-stop, scaled by the Animation speed).
const CLOCK_WORLD := 1

## The fixed integration step, in seconds.
const STEP := 1.0 / 240.0
## Addition (phase C1): DH's fixed step (GDD §16.3), in seconds.
const DH_STEP := 1.0 / 60.0
## [frequency in Hz, damping ratio ζ] by preset.
const PRESETS: Dictionary = {
	Preset.SNAP: [10.0, 0.45],
	Preset.HOP: [7.0, 0.40],
	Preset.KNOCK: [9.0, 0.35],
	Preset.BOUNCE: [7.0, 0.35],
}
## Addition (phase C1, GDD §16.2): DH's springs as (k, c). HOVER: S1 and S3's tilt and scale, S9's hover, S11's tooltip
## pop, S16-S23's panels and cards (150 / 10); FOLLOW: S2's sprite rotation following the tilt (600 / 16); SLOT: S7's
## slot icon scale and S17's card scale (300 / 10); PRESS: S9's firm press (300 / 24); SLAM: S13-S14's sidebar
## (300 / 1); MENU_BUTTON and MENU_PANEL: S15's main-menu buttons (70 / 6) and panel (100 / 8.21).
const DH_HOVER := Vector2(150.0, 10.0)
const DH_FOLLOW := Vector2(600.0, 16.0)
const DH_SLOT := Vector2(300.0, 10.0)
const DH_PRESS := Vector2(300.0, 24.0)
const DH_SLAM := Vector2(300.0, 1.0)
const DH_MENU_BUTTON := Vector2(70.0, 6.0)
const DH_MENU_PANEL := Vector2(100.0, 8.21)
## Addition (phase C1, GDD §16.2 S9): the press kick (scale per second) and the hover targets of buttons and cards.
const PRESS_KICK := -3.0
const BUTTON_HOVER := 1.1
const CARD_HOVER := 1.2
## HOP's hover: the lift held while hovered (px, upward) and the kick that starts it (px/s).
const HOP_LIFT := 1.0
const HOP_LIFT_KICK := 90.0
## A hop in place with HOP (the gold row, a number, a cooldown's end): 0 −2 −2 −1 0.
const HOP_KICK := 150.0
## A crit number's stronger hop: 0 −3 −3 −2 −1 0 1 1 0.
const HOP_KICK_STRONG := 300.0
## KNOCK's kicks for 0, 1, 2 and 3 px (0 2 1 0 for 2 px; 0 3 2 1 −1 −1 0 for 3).
const KNOCK_KICKS: Array[float] = [0.0, 90.0, 180.0, 300.0]
## The largest kick a UI offset spring takes: a new kick adds to a running one up to this speed.
const MAX_KICK := 300.0
## Addition (phase C1, GDD §16.3): the kick caps by kind (offsets 300 px/s, scale 12 /s, rotation 360 °/s; a value has
## none). World overlay offsets (600 canvas px/s) and world offsets (1,200 world px/s) set [member max_kick].
const KICK_CAPS := {Kind.OFFSET: MAX_KICK, Kind.SCALE: 12.0, Kind.ROTATION: 360.0, Kind.VALUE: INF}
## The world overlays' and the world's offset caps (GDD §16.3).
const WORLD_OVERLAY_KICK := 600.0
const WORLD_KICK := 1200.0
## At most this many springs live at once (GDD §16.1: 128; DD had 64).
const MAX_LIVE := 128
## Calm (Interface motion): the damping and the share of a kick.
const CALM_DAMPING := 1.0
const CALM_KICK := 0.5
## Addition (phase C1): Calm's share of a DH target's distance from rest (slots and cards 1.1, not 1.2).
const CALM_TARGET := 0.5
## A spring rests once its motion can no longer draw away from the rest pixel: the bound on its swing per axis.
const REST := 0.45
## Addition (phase C1, GDD §16.3): the rest bounds of the unrounded kinds (scale 0.002, rotation 0.05°, a value 0.001).
const REST_BOUNDS := {Kind.OFFSET: REST, Kind.SCALE: 0.002, Kind.ROTATION: 0.05, Kind.VALUE: 0.001}
## Addition (phase C1, GDD §16.2): a drawable is not re-kicked within this many seconds ([method try_kick]).
const REKICK_COOLDOWN := 0.15
## The most fixed steps one precomputed matrix covers (a frame of 1/15 s); a longer frame chains them.
const MAX_STEPS := 16
# Tolerance of the step accumulator (1/60 is four 1/240 steps in exact arithmetic).
const _EPSILON := 1e-9
const _META_PREFIX := "_ui_spring_"
const _KICKED_META := &"_ui_spring_kicked"
# The smallest change of an unrounded drawing that is handed to the owner.
const _DRAW_EPSILON := 0.00001

## The hit-stop holds every world spring while true (DungeonView.set_held).
static var world_held: bool = false
## The world springs' time scale: the Animation speed (1 Normal, 1.5 Fast, 0 Instant: off).
static var world_rate: float = 1.0
## Whether the driver steps the live springs every frame (tests may step them by hand with [method advance_all]).
static var driven: bool = true

static var _live: Array[UiSpring] = []
static var _hooked: bool = false
# The transition matrices by their parameters (see _powers), and the Interface motion level read once until the
# setting changes (-1: to read).
static var _matrices: Dictionary = {}
static var _level: int = -1
static var _level_hooked: bool = false

## The preset.
var preset: Preset = Preset.SNAP
## The clock: [constant CLOCK_UI] or [constant CLOCK_WORLD].
var clock: int = CLOCK_UI
## The frequency in Hz and the damping ratio in use (the preset's, or Calm's damping).
var frequency: float = 10.0
var damping: float = 0.45
## The value (px, from the drawing's place) and its velocity (px/s).
var value: Vector2 = Vector2.ZERO
var velocity: Vector2 = Vector2.ZERO
## The rest point (a hover's lift; zero otherwise).
var target: Vector2 = Vector2.ZERO
## Addition (phase C1): what it moves ([enum Kind]).
var kind: Kind = Kind.OFFSET
## Addition (phase C1): a DH spring's force and drag (k, c); zero for a preset spring.
var dh_params: Vector2 = Vector2.ZERO
## Addition (phase C1): the largest kick it takes (its kind's cap unless set).
var max_kick: float = MAX_KICK

var _apply: Callable = Callable()
var _owner: WeakRef = null
var _acc: float = 0.0
var _drawn: Vector2 = Vector2.ZERO
var _is_live: bool = false
var _cached_key: Vector4 = Vector4(-1, -1, -1, -1)
var _cached_powers: Array = []
var _omega: float = 1.0
var _damped: float = 1.0
# A DH spring's value one step before [member value] (the drawing interpolates between them) and its own target as
# given (Calm halves its distance from rest in [member target]).
var _previous: Vector2 = Vector2.ZERO
var _asked: Vector2 = Vector2.ZERO
var _friction: float = 0.0


## A spring of [param spring_preset] that hands its drawn offset to [param apply]
## ([code]func(offset: Vector2)[/code], whole pixels), on [param spring_clock]. [param owner] (optional) is the object
## it moves: once freed the spring stops.
func _init(spring_preset: Preset = Preset.SNAP, apply: Callable = Callable(), owner: Object = null,
		spring_clock: int = CLOCK_UI) -> void:
	preset = spring_preset
	clock = spring_clock
	_apply = apply
	_owner = weakref(owner) if owner != null else null
	var row: Array = PRESETS[spring_preset]
	frequency = float(row[0])
	damping = float(row[1])


## Addition (phase C1, GDD §16.3): a DH spring of force [param k] and drag [param c] (at DH's 1/60-s step) moving
## [param spring_kind], handing its drawing to [param apply] ([code]func(drawn: Vector2)[/code]: whole pixels for an
## offset, unrounded otherwise; a rotation or a value in x), on [param spring_clock]. A scale starts and rests at (1, 1).
static func dh(k: float, c: float, spring_kind: Kind = Kind.SCALE, apply: Callable = Callable(), owner: Object = null,
		spring_clock: int = CLOCK_UI) -> UiSpring:
	var spring := UiSpring.new(Preset.SNAP, apply, owner, spring_clock)
	spring.kind = spring_kind
	spring.dh_params = Vector2(k, c)
	spring._friction = c
	spring.max_kick = float(KICK_CAPS[spring_kind])
	var rest := spring.neutral()
	spring.value = rest
	spring.target = rest
	spring._asked = rest
	spring._previous = rest
	spring._drawn = rest
	return spring


## The spring of [param item]'s [param channel] (one per item and channel, kept in the item's metadata), made on first
## use with [param spring_preset] on [param spring_clock]. Without [param apply] it moves the item's drawing through
## UiMotion.set_visual_offset (never the item itself).
static func of(item: Object, channel: StringName, spring_preset: Preset = Preset.SNAP,
		spring_clock: int = CLOCK_UI, apply: Callable = Callable()) -> UiSpring:
	var key := StringName(_META_PREFIX + String(channel))
	if item.has_meta(key):
		var kept: Variant = item.get_meta(key)
		if kept is UiSpring:
			var spring := kept as UiSpring
			spring.set_preset(spring_preset)
			return spring
	var moves := apply
	if not moves.is_valid() and item is CanvasItem:
		var weak: WeakRef = weakref(item)
		moves = func(drawn: Vector2) -> void:
			var target_item := weak.get_ref() as CanvasItem
			if target_item != null:
				UiMotion.set_visual_offset(target_item, drawn)
	var made := UiSpring.new(spring_preset, moves, item, spring_clock)
	item.set_meta(key, made)
	return made


## Addition (phase C1): the DH spring of [param item]'s [param channel] ([method dh]'s [param k], [param c] and
## [param spring_kind]), made on first use and kept in the item's metadata like [method of]. Without [param apply] it
## moves the item's drawing through UiMotion (set_visual_offset, set_visual_scale or set_visual_rotation under
## [param channel]), never the item itself.
static func of_dh(item: Object, channel: StringName, k: float, c: float, spring_kind: Kind = Kind.SCALE,
		spring_clock: int = CLOCK_UI, apply: Callable = Callable()) -> UiSpring:
	var key := StringName(_META_PREFIX + String(channel))
	if item.has_meta(key):
		var kept: Variant = item.get_meta(key)
		if kept is UiSpring:
			return kept as UiSpring
	var moves := apply
	if not moves.is_valid() and item is CanvasItem:
		var weak: WeakRef = weakref(item)
		moves = func(drawn: Vector2) -> void:
			var drawable := weak.get_ref() as CanvasItem
			if drawable == null:
				return
			match spring_kind:
				Kind.SCALE:
					UiMotion.set_visual_scale(drawable, drawn, channel)
				Kind.ROTATION:
					UiMotion.set_visual_rotation(drawable, drawn.x, channel)
				Kind.OFFSET:
					UiMotion.set_visual_offset(drawable, drawn)
	var made := dh(k, c, spring_kind, moves, item, spring_clock)
	item.set_meta(key, made)
	return made


## [param item]'s spring of [param channel], or null when it has none (tests, a skip).
static func find(item: Object, channel: StringName) -> UiSpring:
	if item == null or not is_instance_valid(item):
		return null
	var key := StringName(_META_PREFIX + String(channel))
	var kept: Variant = item.get_meta(key) if item.has_meta(key) else null
	return kept as UiSpring if kept is UiSpring else null


## Addition (phase C1, GDD §16.2 "Hover rules"): whether [param item] may be kicked now: false within
## [constant REKICK_COOLDOWN] s of its last kick (a metadata timestamp on the screen's clock), true otherwise, and then
## the kick is stamped. One call covers every channel a hover kicks (tilt, rotation, scale). Targets are never limited.
static func try_kick(item: Object) -> bool:
	if item == null or not is_instance_valid(item):
		return false
	var now := Time.get_ticks_usec() / 1000000.0
	var last := float(item.get_meta(_KICKED_META, -INF))
	if now - last < REKICK_COOLDOWN:
		return false
	item.set_meta(_KICKED_META, now)
	return true


## The kick (px/s) that knocks a drawing [param pixels] px with KNOCK (1, 2 or 3; clamped).
static func knock_kick(pixels: int) -> float:
	return KNOCK_KICKS[clampi(pixels, 0, KNOCK_KICKS.size() - 1)]


## The Interface motion level now (Settings.MOTION_OFF, _CALM or _FULL); read from Settings once and again after each
## change of the key (the springs ask it every frame).
static func motion_level() -> int:
	if not _level_hooked:
		_level_hooked = true
		Settings.changed.connect(func(key: StringName) -> void:
			if key == Settings.MOTION or not String(key).contains("/"):
				_level = -1)
	if _level < 0:
		_level = int(Settings.get_value(Settings.MOTION))
	return _level


## Addition (phase C1): whether it runs DH's (k, c) at the 1/60-s step ([method dh]).
func is_dh() -> bool:
	return dh_params != Vector2.ZERO


## Addition (phase C1): its kind's rest: (1, 1) for a scale, zero otherwise.
func neutral() -> Vector2:
	return Vector2.ONE if kind == Kind.SCALE else Vector2.ZERO


## Switches to [param spring_preset] (its frequency and damping; the value and velocity stay). A DH spring keeps its
## (k, c).
func set_preset(spring_preset: Preset) -> void:
	if spring_preset == preset or is_dh():
		return
	preset = spring_preset
	var row: Array = PRESETS[spring_preset]
	frequency = float(row[0])
	damping = float(row[1])


## Adds [param impulse] (px/s, or the kind's unit per second) to the velocity, up to [member max_kick] in all: two quick
## kicks knock harder instead of restarting. A UI spring takes half the kick at Calm and none at Off; a world spring
## none at the Instant speed.
func kick(impulse: Vector2) -> void:
	if not _moves():
		_settle()
		return
	_prepare()
	var scaled := impulse * (CALM_KICK if _calm() else 1.0)
	velocity = (velocity + scaled).limit_length(max_kick)
	_wake()


## Starts the drawing [param away] from its rest (a window rising from 4 px below, a tab page from 6 px to the
## side): SNAP and BOUNCE arrivals. Off (or Instant for a world spring) draws it at rest at once.
func displace(away: Vector2) -> void:
	velocity = Vector2.ZERO
	_acc = 0.0
	if not _moves():
		_settle()
		return
	_prepare()
	value = target + away
	_previous = value
	_wake()


## Moves the rest point to [param rest] (a hover's lift, a card's 1.2; zero, or (1, 1) for a scale, to drop back),
## springing there from where it is. Calm halves a DH spring's distance from its kind's rest.
func set_target(rest: Vector2) -> void:
	_asked = rest
	target = rest
	if not _moves():
		_settle()
		return
	_prepare()
	_wake()


## Ends the motion at once at the rest point (a skip, a stop).
func settle() -> void:
	_settle()


## Advances the spring [param delta] seconds of its clock in fixed steps (1/240 s, or 1/60 s for a DH spring: the
## driver calls it; tests may), hands the new drawing to its owner and leaves the driver once at rest.
func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	if _owner != null and _owner.get_ref() == null:
		_drop()
		return
	var step := _step()
	_acc += delta
	var steps := floori((_acc + _EPSILON) / step)
	var powers := _powers()
	var dx := value.x - target.x
	var dy := value.y - target.y
	var vx := velocity.x
	var vy := velocity.y
	if steps > 0:
		_acc = maxf(0.0, _acc - steps * step)
		# The fixed steps are linear in (distance, velocity): one precomputed matrix per step count does them at once.
		# A DH spring keeps the value one step before the last, for its drawing's interpolation.
		var before := steps - 1 if is_dh() else steps
		while before > 0:
			var chunk := mini(before, MAX_STEPS)
			before -= chunk
			var m: PackedFloat64Array = powers[chunk]
			var nx := m[0] * dx + m[1] * vx
			vx = m[2] * dx + m[3] * vx
			dx = nx
			var ny := m[0] * dy + m[1] * vy
			vy = m[2] * dy + m[3] * vy
			dy = ny
		if is_dh():
			_previous = Vector2(target.x + dx, target.y + dy)
			var one: PackedFloat64Array = powers[1]
			var mx := one[0] * dx + one[1] * vx
			vx = one[2] * dx + one[3] * vx
			dx = mx
			var my := one[0] * dy + one[1] * vy
			vy = one[2] * dy + one[3] * vy
			dy = my
		value = Vector2(target.x + dx, target.y + dy)
		velocity = Vector2(vx, vy)
	# At rest (is_at_rest, inlined: the driver asks it of every live spring every frame).
	var lead := damping * _omega
	var bound := _rest_bound()
	if absf(dx) + absf(vx + lead * dx) / _damped < bound and absf(dy) + absf(vy + lead * dy) / _damped < bound:
		value = target
		velocity = Vector2.ZERO
		_previous = target
		_acc = 0.0
		_drop()
	_draw()


## The offset drawn now: the value on whole pixels (zero for a UI spring at Interface motion Off). Addition (phase C1):
## an unrounded kind's drawing (its kind's rest at Off).
func offset() -> Vector2:
	return _drawn


## Addition (phase C1): the drawing now, for any kind (the same as [method offset]).
func drawing() -> Vector2:
	return _drawn


## Whether its motion can no longer draw away from the rest point (it is dropped from the driver then).
func is_at_rest() -> bool:
	var bound := _rest_bound()
	return _swing(value.x - target.x, velocity.x) < bound and _swing(value.y - target.y, velocity.y) < bound


## Whether the driver steps it now.
func is_live() -> bool:
	return _is_live


## Steps every live spring once: UI springs by [param delta], world springs by [param delta] × [member world_rate]
## (nothing while [member world_held]). The driver calls it each frame; tests may call it with [member driven] off.
static func advance_all(delta: float) -> void:
	if _live.is_empty():
		return
	var world := 0.0 if world_held else delta * world_rate
	# Backwards, so a spring leaving the driver as it rests does not shift the ones still to step.
	var i := _live.size() - 1
	while i >= 0:
		if i < _live.size():
			var spring := _live[i]
			spring.advance(world if spring.clock == CLOCK_WORLD else delta)
		i -= 1


## How many springs live now (tests, the budget).
static func live_count() -> int:
	return _live.size()


## Settles every live spring at its rest (tests; a scene change).
static func settle_all() -> void:
	for spring: UiSpring in _live.duplicate():
		spring._settle()


# Whether a kick or a displacement moves anything now: a UI spring unless Interface motion is Off, a world spring
# unless the Animation speed is Instant.
func _moves() -> bool:
	if clock == CLOCK_WORLD:
		return world_rate > 0.0
	return motion_level() != Settings.MOTION_OFF


func _calm() -> bool:
	return clock == CLOCK_UI and motion_level() == Settings.MOTION_CALM


# Takes the damping of the motion level (Calm: no overshoot) before a new motion; a DH spring takes critical damping
# (c = 2√k) and half its target's distance from rest at Calm.
func _prepare() -> void:
	if is_dh():
		var calm := _calm()
		_friction = 2.0 * sqrt(dh_params.x) if calm else dh_params.y
		var rest := neutral()
		target = rest + (_asked - rest) * CALM_TARGET if calm else _asked
		return
	var row: Array = PRESETS[preset]
	damping = CALM_DAMPING if _calm() else float(row[1])


# The fixed step: DD's 1/240 s, or DH's 1/60 s.
func _step() -> float:
	return DH_STEP if is_dh() else STEP


# The rest bound of its kind.
func _rest_bound() -> float:
	return float(REST_BOUNDS[kind])


# The largest distance from the rest this axis can still swing to (|d| plus the velocity's reach), an upper bound for
# every damping.
func _swing(distance: float, speed: float) -> float:
	_powers()
	return absf(distance) + absf(speed + damping * _omega * distance) / _damped


# The transition matrices of 1 to MAX_STEPS fixed steps of this spring's parameters (index 0 holds ω and ω_d), cached
# by them: [code][[ω, ω_d], [a, b, c, d] for 1 step, ...][/code], where one semi-implicit Euler step takes (distance,
# velocity) to (a·d + b·v, c·d + d·v). A preset spring's stiffness and friction come from its frequency and damping; a
# DH spring's are its k and c (its damping ratio, for the rest test, c / 2√k).
func _powers() -> Array:
	var stiffness: float
	var friction: float
	if is_dh():
		stiffness = dh_params.x
		friction = _friction
		damping = friction / (2.0 * sqrt(stiffness))
	else:
		var omega_p := TAU * frequency
		stiffness = omega_p * omega_p
		friction = 2.0 * damping * omega_p
	var step := _step()
	var key := Vector4(stiffness, friction, step, 0.0)
	if key == _cached_key and not _cached_powers.is_empty():
		return _cached_powers
	if not _matrices.has(key):
		var omega := sqrt(stiffness)
		var ratio := friction / (2.0 * omega)
		var damped := omega if ratio >= 1.0 else omega * sqrt(1.0 - ratio * ratio)
		var one := PackedFloat64Array([1.0 - step * step * stiffness, step * (1.0 - step * friction),
				-step * stiffness, 1.0 - step * friction])
		var table: Array = [PackedFloat64Array([omega, maxf(damped, 0.001)]), one]
		var power := one
		for _k in range(2, MAX_STEPS + 1):
			power = PackedFloat64Array([
				one[0] * power[0] + one[1] * power[2], one[0] * power[1] + one[1] * power[3],
				one[2] * power[0] + one[3] * power[2], one[2] * power[1] + one[3] * power[3]])
			table.append(power)
		_matrices[key] = table
	_cached_key = key
	_cached_powers = _matrices[key]
	var head: PackedFloat64Array = _cached_powers[0]
	_omega = head[0]
	_damped = head[1]
	return _cached_powers


func _wake() -> void:
	_draw()
	if is_at_rest():
		value = target
		velocity = Vector2.ZERO
		_previous = target
		_draw()
		_drop()
		return
	if _is_live:
		return
	_is_live = true
	_live.append(self)
	while _live.size() > MAX_LIVE:
		var oldest: UiSpring = _live[0]
		oldest._settle()
	_hook()


func _settle() -> void:
	value = target
	velocity = Vector2.ZERO
	_previous = target
	_acc = 0.0
	_draw()
	_drop()


func _drop() -> void:
	if not _is_live:
		return
	_is_live = false
	_live.erase(self)


func _draw() -> void:
	if kind == Kind.OFFSET:
		var whole := value.round()
		if clock == CLOCK_UI and motion_level() == Settings.MOTION_OFF:
			whole = Vector2.ZERO
		if whole == _drawn:
			return
		_drawn = whole
		if _apply.is_valid():
			_apply.call(whole)
		return
	# The unrounded kinds: a DH spring draws between its last two steps (the share of the next step elapsed).
	var shown := value
	if is_dh() and _is_live:
		shown = _previous.lerp(value, clampf(_acc / DH_STEP, 0.0, 1.0))
	if clock == CLOCK_UI and motion_level() == Settings.MOTION_OFF:
		shown = neutral()
	if shown.is_equal_approx(_drawn) or (shown - _drawn).length() < _DRAW_EPSILON:
		return
	_drawn = shown
	if _apply.is_valid():
		_apply.call(shown)


# Connects the driver to the tree's frames once.
static func _hook() -> void:
	if _hooked:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_hooked = true
	tree.process_frame.connect(func() -> void:
		# The motion level is read again each frame (a settings file loaded whole emits no change).
		_level = -1
		if not driven:
			return
		var loop := Engine.get_main_loop() as SceneTree
		if loop != null and loop.root != null:
			advance_all(loop.root.get_process_delta_time()))
