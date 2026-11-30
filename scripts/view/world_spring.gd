class_name WorldSpring
extends RefCounted
## One DH spring channel (GDD §16.2, §16.3): `a = k(target − x) − c·v`, semi-implicit Euler at DH's own fixed 1/60-s
## step, so every curve matches DH frame for frame at any frame rate, drawn interpolated between its last two steps
## (smooth at 120-144 Hz). The world's hover springs (S1-S3: tilt, rotation, scale), the hit squash and the camera's
## intro zoom (S12) run on it. A view-side twin of the DH channels GDD §16.3 asks UiSpring to gain (the UI phases own
## UiSpring); the caller owns the clock (the hit-stop holds it by not advancing it).

## DH's fixed step.
const STEP := 1.0 / 60.0
## At most this many steps per advance (a long frame catches up, a huge one does not stall).
const MAX_STEPS := 16
## Below this distance and speed the channel rests.
const REST := 0.0005

## The stiffness k.
var stiffness: float = 150.0
## The damping c.
var damping: float = 10.0
## The value now (the last step's).
var value: float = 0.0
## The velocity now, per second.
var velocity: float = 0.0
## Where it settles.
var target: float = 0.0

var _prev: float = 0.0
var _acc: float = 0.0


## A channel of stiffness [param k] and damping [param c] resting at [param rest].
func _init(k: float = 150.0, c: float = 10.0, rest: float = 0.0) -> void:
	stiffness = k
	damping = c
	value = rest
	target = rest
	_prev = rest


## Adds [param impulse] to the velocity (kicks add to a running spring, GDD §16.2), capped at [param cap] when it is
## above 0.
func kick(impulse: float, cap: float = 0.0) -> void:
	velocity += impulse
	if cap > 0.0:
		velocity = clampf(velocity, -cap, cap)


## Steps the channel [param delta] seconds on, in whole STEPs (the remainder waits for the next call).
func advance(delta: float) -> void:
	_acc += maxf(delta, 0.0)
	var steps := 0
	while _acc >= STEP and steps < MAX_STEPS:
		step()
		_acc -= STEP
		steps += 1
	if steps >= MAX_STEPS:
		_acc = 0.0


## One fixed step.
func step() -> void:
	_prev = value
	velocity += (stiffness * (target - value) - damping * velocity) * STEP
	value += velocity * STEP


## The value to draw: interpolated between the last two steps by the time waiting for the next one.
func shown() -> float:
	return lerpf(_prev, value, clampf(_acc / STEP, 0.0, 1.0))


## The value to draw [param alpha] (0-1) of the way from the previous step to the last (a caller stepping several
## channels with one clock interpolates them alike).
func shown_at(alpha: float) -> float:
	return lerpf(_prev, value, clampf(alpha, 0.0, 1.0))


## Whether it still moves.
func is_live() -> bool:
	return absf(value - target) > REST or absf(velocity) > REST


## Puts it at rest on its target.
func settle() -> void:
	value = target
	_prev = target
	velocity = 0.0
	_acc = 0.0
