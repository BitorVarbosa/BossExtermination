class_name DailySeed
extends RefCounted
## The daily dungeon's seed: a pure function of the UTC calendar date, so every player gets the same dungeon on the
## same day (ARCHITECTURE §12; saving_menus spec §3.1; DECISIONS S6). The day changes at 00:00 UTC. The date itself
## comes from TimeService (network Date header, else the system UTC clock), never from the core.
## Addition (DECISIONS WE2, WE13; ARCHITECTURE §30.3): the weekday of a seed, so a weekend daily is read from the seed
## alone, with no clock.

## Addition: Sunday in [method weekday].
const SUNDAY := 0
## Addition: Saturday in [method weekday].
const SATURDAY := 6

# Sakamoto's month offsets (January first).
const _MONTH_OFFSETS: Array[int] = [0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4]
# Days in each month of a common year.
const _MONTH_DAYS: Array[int] = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]


## [code]y * 10000 + m * 100 + d[/code] (2026-10-23 gives 20261023).
static func from_date(y: int, m: int, d: int) -> int:
	return y * 10000 + m * 100 + d


## Proposed: [method from_date] of a date dictionary with "year", "month" and "day" (as TimeService and
## [code]Time.get_date_dict_from_system(true)[/code] give it); missing keys count as 0.
static func from_dict(date: Dictionary) -> int:
	return from_date(int(date.get("year", 0)), int(date.get("month", 0)), int(date.get("day", 0)))


## Proposed: the date as [code]"YYYY-MM-DD"[/code] (RunSelection.date_text, the menu and the HUD).
static func format_date(y: int, m: int, d: int) -> String:
	return "%04d-%02d-%02d" % [y, m, d]


## Proposed: [method format_date] of a date dictionary ("year", "month", "day"; missing keys count as 0).
static func format_dict(date: Dictionary) -> String:
	return format_date(int(date.get("year", 0)), int(date.get("month", 0)), int(date.get("day", 0)))


## Addition (DECISIONS WE2, WE13): the weekday of the date [param day_seed] encodes ([method from_date]): 0 Sunday to
## 6 Saturday, by Sakamoto's formula on the Gregorian calendar; -1 for a seed that is no calendar date (year 1 on), so
## a random seed has no weekday. 20261030 gives 5 (a Friday), 20261128 gives 6.
static func weekday(day_seed: int) -> int:
	if day_seed <= 0:
		return -1
	var y := floori(day_seed / 10000.0)
	var m := floori((day_seed % 10000) / 100.0)
	var d := day_seed % 100
	if y < 1 or m < 1 or m > 12 or d < 1 or d > _days_in(y, m):
		return -1
	if m < 3:
		y -= 1
	return (y + floori(y / 4.0) - floori(y / 100.0) + floori(y / 400.0) + _MONTH_OFFSETS[m - 1] + d) % 7


## Addition (WE2): true when [param day_seed] is the date of a Saturday or a Sunday.
static func is_weekend(day_seed: int) -> bool:
	var day := weekday(day_seed)
	return day == SATURDAY or day == SUNDAY


# The days of month [param m] (1-12) of year [param y], leap Februaries included.
static func _days_in(y: int, m: int) -> int:
	if m == 2 and (y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)):
		return 29
	return _MONTH_DAYS[m - 1]
