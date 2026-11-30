class_name WeekendSize
extends RefCounted
## One weekend daily's numbers (DECISIONS WE3 to WE7, WE13, WE14; ARCHITECTURE §30.3), built by WeekendRules.size_for
## from the daily's seed alone: its floors against the dungeon type's, the enemies and chests every floor gains, the
## hoard's extra items, the leave reward's bonus and the contracts' factor. Pure numbers: it draws nothing, so a
## weekday daily (no size) builds exactly as before.

## The day, as DailySeed.weekday gives it (DailySeed.SATURDAY or DailySeed.SUNDAY).
var weekday: int = DailySeed.SATURDAY
## "Saturday" or "Sunday".
var day_name: String = ""
## The day's floors (3 on Saturday, 4 on Sunday).
var floor_count: int = 1
## The dungeon type's own floors, a weekday's count (2).
var base_floors: int = 1
## The day's floors past the base (WE3).
var extra: int = 0
## The enemies every floor adds to both ends of its count range (WE4).
var extra_enemies: int = 0
## The loose chests every floor adds (WE5).
var extra_chests: int = 0
## The items the hoard rolls past its template's (WE5).
var hoard_rolls: int = 0
## The leave XP each floor reached past the base adds, before the multiplier (WE6).
var leave_xp_per_floor: int = 0
## The contract goals whose count grows with the size (WE7).
var scaled_goals: Array[StringName] = []


## The size of [param game]'s daily of [param day_seed] (the menu's question: the default dungeon type is the daily's),
## or null without weekend rules, without a default run, or on a weekday.
static func of_daily(game: GameConfig, day_seed: int) -> WeekendSize:
	if game == null or game.weekend == null or game.default_run == null:
		return null
	return game.weekend.size_for(day_seed, game.default_run.floor_count)


## The day's floors over the base (1.5 on Saturday, 2.0 on Sunday): the contracts' factor (WE7).
func factor() -> float:
	return float(floor_count) / float(maxi(1, base_floors))


## The leave XP bonus of a leave whose deepest floor is [param reached] (1-based): [member leave_xp_per_floor] for each
## floor past the base, so floors 1 and 2 add nothing (WE6).
func leave_bonus(reached: int) -> int:
	return leave_xp_per_floor * maxi(0, reached - base_floors)


## True when a contract of [param goal] asks for a count that grows with the size (WE7).
func scales(goal: StringName) -> bool:
	return scaled_goals.has(goal)


## [param amount] × the factor, rounded up (WE14): a contract's sized count.
func scale_count(amount: int) -> int:
	return _ceil_scaled(amount)


## [param amount] × the factor, rounded up (WE14): a contract's sized pay.
func scale_pay(amount: int) -> int:
	return _ceil_scaled(amount)


# ceil(amount × floor_count ÷ base_floors): the quotient of two small integers is exact in a float64 (22.5 stays 22.5).
func _ceil_scaled(amount: int) -> int:
	return ceili(float(amount * floor_count) / float(maxi(1, base_floors)))
