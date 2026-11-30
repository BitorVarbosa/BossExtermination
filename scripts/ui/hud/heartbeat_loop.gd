class_name HeartbeatLoop
extends Node
## The low-health heartbeat (DECISIONS JU9; ARCHITECTURE §39.3; UI_DESIGN 32.2 "Low HP"): while the hero's health the
## HUD shows is under a quarter, the heartbeat cue sounds once a beat, faster under a tenth, and stops as soon as the
## health is back up, at zero or gone with the HUD. The cue is one beat (a lub-dub), repeated here rather than looped
## by the mixer, so the pace follows the danger without changing the sound's pitch. A plain Node the HUD owns; it reads
## the displayed health, never the run, so it beats with the picture.
##
## Addition (milestone 20 step 3; DECISIONS JU9): the low-health vignette breathes with it. Hud.bind connects
## [signal rate_changed] and [signal beat_played] to the world's ScreenFx.

## Addition: a beat sounded; [param interval] is the pace (seconds to the next beat).
signal beat_played(interval: float)

## Addition: the pace changed: [param interval] seconds between beats, 0 when the heart stops beating.
signal rate_changed(interval: float)

## The cue of one beat.
const CUE := &"heartbeat"
## Under this fraction of the maximum the heart beats.
const LOW := 0.25
## Under this fraction it beats faster.
const CRITICAL := 0.10
## Seconds between beats under [constant LOW].
const SLOW_INTERVAL := 0.9
## Seconds between beats under [constant CRITICAL].
const FAST_INTERVAL := 0.6

var _interval: float = 0.0
var _wait: float = 0.0


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	if _interval <= 0.0:
		set_process(false)
		return
	_wait -= delta
	if _wait <= 0.0:
		Audio.play(CUE)
		_wait = maxf(_wait + _interval, 0.0)
		beat_played.emit(_interval)


## The health the HUD shows changed to [param current] of [param maximum]: starts (with a beat at once), speeds up,
## slows down or stops the heartbeat.
func set_health(current: float, maximum: float) -> void:
	var fraction := current / maximum if maximum > 0.0 else 1.0
	var beat := 0.0
	if current > 0.0 and fraction < LOW:
		beat = FAST_INTERVAL if fraction < CRITICAL else SLOW_INTERVAL
	if is_equal_approx(beat, _interval):
		return
	var was_beating := _interval > 0.0
	if beat <= 0.0:
		stop()
		return
	_interval = beat
	if not was_beating:
		_wait = 0.0
	else:
		_wait = minf(_wait, _interval)
	set_process(true)
	rate_changed.emit(_interval)


## Stops the heartbeat.
func stop() -> void:
	var was_beating := _interval > 0.0
	_interval = 0.0
	_wait = 0.0
	set_process(false)
	if was_beating:
		rate_changed.emit(0.0)


## Whether the heart beats now.
func is_beating() -> bool:
	return _interval > 0.0


## Seconds between beats now (0 when it does not beat).
func interval() -> float:
	return _interval
