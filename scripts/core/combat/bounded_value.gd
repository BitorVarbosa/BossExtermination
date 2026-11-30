class_name BoundedValue
extends RefCounted
## A resource between 0 and a maximum that is a Stat (HP, mana), so gear and conditions move the maximum through
## ordinary modifiers (combat_stats spec §2.16). Unlike Unity's clamp-only rule, a rising maximum adds its delta to the
## current value and a falling one clamps it, never below 1 for a living health pool, so equipping +12 max HP armour
## heals 12 (DECISIONS G10, README D15). A maximum change made inside Stat.batch() is seen once, as its net result, so
## a condition re-stack never drains a full pool (README E9).
##
## [signal changed] fires on every actual change of the current value or of the maximum, and only then: the run
## records the HP and MANA visual events from it (ARCHITECTURE §6.2), so it must be reliable and never spurious.

## Emitted after the current value or the maximum changed.
signal changed

## The current amount, 0..maximum(). Writing it clamps to that range and emits [signal changed] when it changes; the
## methods below are the usual way to change it.
var current: float:
	get:
		return _current
	set(v):
		if is_nan(v):
			return
		_assign(clampf(v, 0.0, maximum()))
## Proposed: the stat whose value is the maximum (null = maximum 0).
var max_stat: Stat
## Proposed: true for HP: a falling maximum never takes a positive current below 1 (G10), and a rising one never
## raises a pool that is already at 0.
var is_health: bool = false

var _current: float = 0.0
# The maximum seen at the last update: the reference of the next delta (G10).
var _last_max: float = 0.0
# Clamp range applied to the stat's value (the StatDef's min_value..max_value, README E20).
var _max_floor: float = -INF
var _max_ceil: float = INF


## Proposed: binds the maximum to [param stat_for_max] (listening to its [signal Stat.changed]) and starts full when
## [param start_full]; [param health] sets [member is_health].
func _init(stat_for_max: Stat = null, start_full: bool = true, health: bool = false) -> void:
	is_health = health
	bind_max(stat_for_max, start_full)


## Proposed: rebinds the maximum to [param stat_for_max] (StatsComponent.build_from reuses its pools so the run's
## signal connections survive a rebuild), clamped to [param lo]..[param hi] (the StatDef's range), and refills the pool
## when [param fill], else clamps it. Emits [signal changed] when anything changed.
func bind_max(stat_for_max: Stat, fill: bool = true, lo: float = -INF, hi: float = INF) -> void:
	_disconnect()
	max_stat = stat_for_max
	_max_floor = lo
	_max_ceil = hi
	if max_stat != null:
		max_stat.changed.connect(_on_max_changed)
	var old_max := _last_max
	_last_max = maximum()
	var target := _last_max if fill else clampf(_current, 0.0, _last_max)
	if target != _current:
		_current = target
		changed.emit()
	elif _last_max != old_max:
		changed.emit()


## The maximum, [code]max(0, max_stat.value)[/code] clamped to the bound StatDef range, read live.
func maximum() -> float:
	if max_stat == null:
		return 0.0
	var m := clampf(max_stat.value, _max_floor, _max_ceil)
	if is_nan(m):
		return 0.0
	return maxf(0.0, m)


## Removes up to [param amount] (> 0) and returns what was actually lost (current never goes below 0).
func damage(amount: float) -> float:
	if not (amount > 0.0) or _current <= 0.0:
		return 0.0
	var before := _current
	_assign(maxf(0.0, _current - amount))
	return before - _current


## Adds up to [param amount] (> 0) without exceeding the maximum; returns the actual gain (DECISIONS G12).
func heal(amount: float) -> float:
	if not (amount > 0.0):
		return 0.0
	var before := _current
	_assign(minf(maximum(), _current + amount))
	return maxf(0.0, _current - before)


## Spends [param amount] and returns true when current >= amount; false, with nothing spent, otherwise. An amount
## <= 0 succeeds without change.
func try_spend(amount: float) -> bool:
	if not (amount > 0.0):
		return true
	if _current < amount:
		return false
	_assign(_current - amount)
	return true


## Sets current to the maximum.
func refill() -> void:
	_assign(maximum())


## Proposed: sets current to [param value] clamped to 0..maximum() (a restored run state, tests).
func set_current(value: float) -> void:
	current = value


## current / maximum() in 0..1 (0 when the maximum is <= 0).
func fraction() -> float:
	var m := maximum()
	if m <= 0.0:
		return 0.0
	return clampf(_current / m, 0.0, 1.0)


## Proposed: true when current <= 0 (the death check of the damage pipeline).
func is_depleted() -> bool:
	return _current <= 0.0


## Disconnects from [member max_stat] (Entity.dispose()).
func dispose() -> void:
	_disconnect()
	max_stat = null


# Sets the current value and emits when it actually changed.
func _assign(value: float) -> void:
	if value == _current:
		return
	_current = value
	changed.emit()


# G10: a rising maximum adds its delta (never to a health pool at 0), a falling one clamps, and a living health pool
# keeps at least min(1, its current) unless the maximum itself is lower.
func _on_max_changed() -> void:
	var new_max := maximum()
	var old_max := _last_max
	if new_max == old_max:
		return
	_last_max = new_max
	var target := _current
	if new_max > old_max:
		if not (is_health and _current <= 0.0):
			target = minf(_current + (new_max - old_max), new_max)
	else:
		var keep := minf(_current, 1.0) if is_health and _current > 0.0 else 0.0
		target = minf(maxf(minf(_current, new_max), keep), new_max)
	if target != _current:
		_current = target
	changed.emit()


func _disconnect() -> void:
	if max_stat != null and max_stat.changed.is_connected(_on_max_changed):
		max_stat.changed.disconnect(_on_max_changed)
