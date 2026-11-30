class_name LevelCurve
extends Resource
## The XP needed per level (combat_stats spec §2.33, §3.11). Computed in float64 with half-to-even rounding:
## DECISIONS T1 drops bit parity with Unity, whose float32 values differ from level 45 upward.

## Level cap.
@export var max_level: int = 99
## XP from level 1 to level 2.
@export var base_xp: int = 100
## Per-level growth factor.
@export var growth: float = 1.15


## XP needed to go from [param level] to the next level: round-half-to-even(base_xp * growth^(level - 1)), with
## [param level] clamped to at least 1 (so every level <= 1 needs [member base_xp]).
func xp_for_next(level: int) -> int:
	var exponent := maxi(1, level) - 1
	return _round_half_even(float(base_xp) * pow(growth, float(exponent)))


# Banker's rounding (Unity's Mathf.RoundToInt): exact halves go to the even neighbour (2.5 -> 2, 3.5 -> 4).
static func _round_half_even(x: float) -> int:
	var whole := floorf(x)
	var remainder := x - whole
	var result := int(whole)
	if remainder > 0.5 or (remainder == 0.5 and result % 2 != 0):
		result += 1
	return result
