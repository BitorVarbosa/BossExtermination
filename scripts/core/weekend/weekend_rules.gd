class_name WeekendRules
extends Definition
## The numbers of weekend dailies (DECISIONS WE3 to WE7, WE13; ARCHITECTURE §30.2), data/weekend/weekend_rules.tres,
## referenced by GameConfig.weekend: Saturday's and Sunday's floor counts, what every extra floor adds (enemies on
## every floor, the hoard's items, the leave reward), the extra chest of every floor, and the contract goals whose
## count grows with the size. Content: shared and never changed at run time; a day's numbers live in WeekendSize.
## Amended (milestone 22 step 2, DECISIONS LV8, WE3 to WE6 as amended): the content has 9 floors on both days against a
## weekday's 6, and the extras (enemies, chests, hoard rolls, the per-floor leave bonus) are retired at 0: the extra
## floors are the extra, each at its band of the ladder. The contracts' factor (9 ÷ 6) stays (WE7 as amended).

## The rules' stable id.
const ID := &"weekend.rules"

## A Saturday daily's floors (WE3).
@export var saturday_floors: int = 3
## A Sunday daily's floors (WE3).
@export var sunday_floors: int = 4
## The enemies each extra floor adds to both ends of every floor's count range (WE4).
@export var enemies_per_extra_floor: int = 1
## The loose chests every floor of a weekend daily adds (WE5).
@export var extra_chests: int = 1
## The items each extra floor adds to the hoard (WE5).
@export var hoard_rolls_per_extra_floor: int = 1
## The leave XP each floor reached past the dungeon type's count adds, before the multiplier (WE6).
@export var leave_xp_per_extra_floor: int = 25
## The contract goals whose count is multiplied by the day's factor (WE7); every contract's pay always is.
@export var scaled_goals: Array[StringName] = [&"kills", &"member_kills", &"items_at_least", &"gold_at_least",
		&"turns_under", &"damage_under"]


## The floors of a daily on [param weekday] (DailySeed.weekday's 0 to 6): Saturday's or Sunday's count, 0 on a weekday.
func floors_on(weekday: int) -> int:
	match weekday:
		DailySeed.SATURDAY:
			return saturday_floors
		DailySeed.SUNDAY:
			return sunday_floors
	return 0


## The size of the daily of [param day_seed] on a dungeon type of [param base_floors] floors, or null when the seed is
## no Saturday or Sunday, or when the day's floors are not above the base (WE13).
func size_for(day_seed: int, base_floors: int) -> WeekendSize:
	var day := DailySeed.weekday(day_seed)
	var floors := floors_on(day)
	var base := maxi(1, base_floors)
	if floors <= base:
		return null
	var size := WeekendSize.new()
	size.weekday = day
	size.day_name = "Saturday" if day == DailySeed.SATURDAY else "Sunday"
	size.floor_count = floors
	size.base_floors = base
	size.extra = floors - base
	size.extra_enemies = maxi(0, enemies_per_extra_floor) * size.extra
	size.extra_chests = maxi(0, extra_chests)
	size.hoard_rolls = maxi(0, hoard_rolls_per_extra_floor) * size.extra
	size.leave_xp_per_floor = maxi(0, leave_xp_per_extra_floor)
	size.scaled_goals.assign(scaled_goals)
	return size
