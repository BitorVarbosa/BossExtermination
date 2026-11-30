class_name SeededRng
extends RefCounted
## A deterministic xorshift32 stream (shifts 13, 17, 5, integer math masked to uint32): the only source of gameplay
## randomness (CLAUDE.md rule 3; DECISIONS T1, T4; foundation spec §2.28, §3.3). Streams come from SeedService. Which
## draws a consumer makes, and in which order, is part of the daily dungeon's identity, so the no-draw rules of
## [method next_int] and [method chance] are load-bearing (foundation spec Q-RNG-2).
##
## GDScript ints are 64-bit, so every left shift is masked back to 32 bits; the outputs are exactly Unity's
## XorShiftRandom outputs (the golden sequences of foundation spec §3.3 are pinned by tests/test_util_rng.gd).
## [method next_float] is exact in float64. [method next_int] keeps Unity's modulo (and its tiny modulo bias, Q-RNG-1).

## Proposed: the mask of the uint32 arithmetic (GDScript ints are 64-bit).
const MASK32 := 0xFFFFFFFF
## Proposed: the state used for a zero seed (0 is the fixed point of xorshift).
const ZERO_SEED_STATE := 0x9E3779B9

# 2^24: next_float() divides the top 24 bits of a draw by it.
const _FLOAT_SCALE := 16777216.0

# Current uint32 state, never 0.
var _state: int = ZERO_SEED_STATE


## Starts the stream at the low 32 bits of [param seed_value] (two's complement for a negative seed; 0 becomes
## [constant ZERO_SEED_STATE]).
func _init(seed_value: int = 0) -> void:
	_state = seed_value & MASK32
	if _state == 0:
		_state = ZERO_SEED_STATE


## The next raw 32-bit output, 0..4294967295 (one draw).
func next_u32() -> int:
	var x := _state
	x = (x ^ (x << 13)) & MASK32
	x = x ^ (x >> 17)
	x = (x ^ (x << 5)) & MASK32
	_state = x
	return x


## A float with 0 <= x < 1: (next_u32() >> 8) / 2^24, exact in float64 (one draw). The largest value is 1 - 2^-24.
func next_float() -> float:
	return float(next_u32() >> 8) / _FLOAT_SCALE


## A uniform int with [param min_inclusive] <= x < [param max_exclusive], by modulo: min + next_u32() % (max - min)
## (one draw). Returns [param min_inclusive] WITHOUT drawing when [param max_exclusive] <= [param min_inclusive]. The
## math is 64-bit, so every int32 range gives Unity's exact result; a range wider than 2^32 stays in bounds but only
## reaches its first 2^32 values.
func next_int(min_inclusive: int, max_exclusive: int) -> int:
	if max_exclusive <= min_inclusive:
		return min_inclusive
	return min_inclusive + next_u32() % (max_exclusive - min_inclusive)


## True with probability [param p] (next_float() < p, one draw). p <= 0 is false and p >= 1 is true WITHOUT drawing;
## a NaN p draws once and is false (Unity). Thresholds are compared in float64 (no float32 rounding: DECISIONS T1).
func chance(p: float) -> bool:
	if p <= 0.0:
		return false
	if p >= 1.0:
		return true
	return next_float() < p


## A weighted index (one draw): roll = next_float() * total, then the first index whose cumulative weight exceeds the
## roll (a strict comparison, so a zero weight is never picked; DECISIONS G29, README H4). Negative, NaN and infinite
## weights count as 0, a total <= 0 picks uniformly with next_int (still one draw), and an empty array returns -1
## without drawing.
func pick_weighted(weights: PackedFloat64Array) -> int:
	var n := weights.size()
	if n == 0:
		return -1
	var total := 0.0
	for w in weights:
		total += _usable_weight(w)
	if total <= 0.0:
		return next_int(0, n)
	var roll := next_float() * total
	var cumulative := 0.0
	for i in n:
		cumulative += _usable_weight(weights[i])
		if cumulative > roll:
			return i
	# Unreachable: the final cumulative sum equals total, and roll < total. Kept as a guard: the last weighted index.
	for i in range(n - 1, -1, -1):
		if _usable_weight(weights[i]) > 0.0:
			return i
	return n - 1


## Proposed: the current uint32 state (never 0). Two streams with the same state produce the same draws, so tests
## and golden checksums use it to prove that a call drew nothing.
func get_state() -> int:
	return _state


# A weight as the pick sees it: negative, NaN and infinite weights count as 0.
static func _usable_weight(w: float) -> float:
	if w > 0.0 and is_finite(w):
		return w
	return 0.0
