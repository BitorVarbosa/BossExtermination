class_name Stat
extends RefCounted
## One numeric stat in the Kryzarel model Unity used (foundation spec §2.3, §3.1): a base value plus modifiers sorted by
## order (stable), folded left to right: FLAT adds, adjacent PERCENT_ADD values are summed and applied once,
## PERCENT_MULT compounds, then the result is rounded half-even to [member round_digits] digits and cached. Unlike
## Unity, writing [member base_value] notifies (foundation spec Q-STAT-1) and batch() always ends (Q-STAT-6).
##
## With the default orders the value is (base + sum of FLAT) x (1 + sum of PERCENT_ADD) x product of (1 + PERCENT_MULT).
## A custom [member StatModifier.order] turns it into a strict left-to-right fold, where any other type between two
## PERCENT_ADD modifiers splits their group (Q-STAT-3). The math is float64 (DECISIONS T1); the 4-digit rounding hides
## the last-bit differences from Unity's float32. There is no clamp: StatsComponent clamps to the StatDef's range.

## Emitted after the value may have changed: a base write, an add, a successful remove, or the end of the outermost
## batch() when anything changed inside it. Notify-only (ARCHITECTURE §1 rule 2).
signal changed

## The pre-modifier value. Setting it to a different value marks the stat dirty and emits [signal changed] (deferred
## inside batch()); writing the same value does nothing.
var base_value: float = 0.0:
	set(v):
		if v == base_value:
			return
		base_value = v
		_mark_changed()

## Decimal digits of the final rounding, clamped to 0..15 (Q-STAT-7: a change marks the stat dirty and notifies).
var round_digits: int = 4:
	set(v):
		var clamped := clampi(v, 0, 15)
		if clamped == round_digits:
			return
		round_digits = clamped
		_mark_changed()

## The final value, cached and recomputed only after a change. Read-only: writing it is a programmer error.
var value: float:
	get:
		if _dirty:
			_cached = _compute()
			_dirty = false
		return _cached
	set(_v):
		push_error("Stat.value is read-only: set base_value or add a modifier")

# Modifiers sorted by order; equal orders keep insertion order.
var _modifiers: Array[StatModifier] = []
# The cached final value and whether it must be recomputed.
var _cached: float = 0.0
var _dirty: bool = true
# Nesting depth of batch() and whether something changed inside it.
var _batch_depth: int = 0
var _batch_changed: bool = false


## A stat of base [param base] without modifiers, rounded to [param digits] digits.
func _init(base: float = 0.0, digits: int = 4) -> void:
	base_value = base
	round_digits = digits


## Adds [param m] after every modifier of the same order (stable) and emits [signal changed], even when the value does
## not change; null is ignored (foundation spec Q-STAT-5). Adding the same modifier twice applies it twice.
func add_modifier(m: StatModifier) -> void:
	if m == null:
		return
	_modifiers.insert(_upper_bound(m.order), m)
	_mark_changed()


## Removes [param m] (by identity, its first occurrence). True, with [signal changed], when it was present.
func remove_modifier(m: StatModifier) -> bool:
	if m == null:
		return false
	var index := _modifiers.find(m)
	if index < 0:
		return false
	_modifiers.remove_at(index)
	_mark_changed()
	return true


## Removes every modifier whose source is [param src] (by identity). True, with one [signal changed], when any was
## removed; a null source removes nothing (foundation spec Q-STAT-4).
func remove_all_from_source(src: Object) -> bool:
	if src == null:
		return false
	var removed := false
	for i in range(_modifiers.size() - 1, -1, -1):
		if is_same(_modifiers[i].source, src):
			_modifiers.remove_at(i)
			removed = true
	if removed:
		_mark_changed()
	return removed


## Calls [param fn] with change notifications deferred: one [signal changed] at the end of the outermost batch when
## anything changed (a condition restack's remove + add, foundation spec Q-STAT-8). Batches nest. The batch always
## ends, even when [param fn] fails (GDScript has no exceptions: a failing call returns, then the batch closes) or is
## invalid (a programmer error). [param fn] must not await: the rest of a coroutine would run outside the batch.
func batch(fn: Callable) -> void:
	_batch_depth += 1
	if fn.is_valid():
		fn.call()
	else:
		push_error("Stat.batch: invalid callable")
	_batch_depth -= 1
	if _batch_depth == 0 and _batch_changed:
		_batch_changed = false
		changed.emit()


## Proposed: a copy of the modifiers in application order (tooltip breakdowns, tests).
func modifiers() -> Array[StatModifier]:
	return _modifiers.duplicate()


# Marks the cached value stale and notifies now, or at the end of the outermost batch.
func _mark_changed() -> void:
	_dirty = true
	if _batch_depth > 0:
		_batch_changed = true
		return
	changed.emit()


# The insertion index of a modifier of [param order]: after every modifier whose order is <= it (upper bound), so
# insertion is stable.
func _upper_bound(order: int) -> int:
	var lo := 0
	var hi := _modifiers.size()
	while lo < hi:
		var mid := (lo + hi) >> 1
		if _modifiers[mid].order <= order:
			lo = mid + 1
		else:
			hi = mid
	return lo


# The Kryzarel fold over the sorted modifiers (foundation spec §3.1), rounded half to even.
func _compute() -> float:
	var result := base_value
	var percent_sum := 0.0
	var n := _modifiers.size()
	for i in n:
		var m := _modifiers[i]
		match m.type:
			Enums.StatModType.FLAT:
				result += m.value
			Enums.StatModType.PERCENT_ADD:
				percent_sum += m.value
				if i + 1 >= n or _modifiers[i + 1].type != Enums.StatModType.PERCENT_ADD:
					result *= 1.0 + percent_sum
					percent_sum = 0.0
			Enums.StatModType.PERCENT_MULT:
				result *= 1.0 + m.value
	return Num.round_half_even(result, round_digits)
