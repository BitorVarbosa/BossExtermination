class_name MarketCalendar
extends RefCounted
## The Market's calendar (DECISIONS MK4, MK5, MK11; ARCHITECTURE §21.4): dates are yyyymmdd ints, DailySeed's form,
## so a market date is also the daily seed of its day. Pure arithmetic on the proleptic Gregorian calendar (the
## days-from-civil algorithm), because the core never reads a clock: reservations count market days, the alchemist
## keeps weekdays and the screens print "Thu 19 Nov". Never instantiated.

const _WEEKDAYS: Array[String] = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const _MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


## The days from 1970-01-01 to [param date_key] (negative before it).
static func day_number(date_key: int) -> int:
	@warning_ignore("integer_division")
	var y := date_key / 10000
	@warning_ignore("integer_division")
	var m := (date_key / 100) % 100
	var d := date_key % 100
	if m <= 2:
		y -= 1
	@warning_ignore("integer_division")
	var era := (y if y >= 0 else y - 399) / 400
	var yoe := y - era * 400
	@warning_ignore("integer_division")
	var doy := (153 * (m + (-3 if m > 2 else 9)) + 2) / 5 + d - 1
	@warning_ignore("integer_division")
	var doe := yoe * 365 + yoe / 4 - yoe / 100 + doy
	return era * 146097 + doe - 719468


## The yyyymmdd of day [param n] (days from 1970-01-01).
static func from_day_number(n: int) -> int:
	var z := n + 719468
	@warning_ignore("integer_division")
	var era := (z if z >= 0 else z - 146096) / 146097
	var doe := z - era * 146097
	@warning_ignore("integer_division")
	var yoe := (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
	var y := yoe + era * 400
	@warning_ignore("integer_division")
	var doy := doe - (365 * yoe + yoe / 4 - yoe / 100)
	@warning_ignore("integer_division")
	var mp := (5 * doy + 2) / 153
	@warning_ignore("integer_division")
	var d := doy - (153 * mp + 2) / 5 + 1
	var m := mp + (3 if mp < 10 else -9)
	if m <= 2:
		y += 1
	return DailySeed.from_date(y, m, d)


## [param date_key] moved by [param days] (negative goes back).
static func add_days(date_key: int, days: int) -> int:
	return from_day_number(day_number(date_key) + days)


## The weekday of [param date_key]: 0 = Sunday … 6 = Saturday (1970-01-01 was a Thursday).
static func weekday(date_key: int) -> int:
	return posmod(day_number(date_key) + 4, 7)


## "Monday" for 1 (0 = Sunday); "" outside 0..6.
static func weekday_name(day: int) -> String:
	return _WEEKDAYS[day] if day >= 0 and day < _WEEKDAYS.size() else ""


## "Thu 19 Nov" ("" for a date that is not valid).
static func short_text(date_key: int) -> String:
	if not is_valid(date_key):
		return ""
	@warning_ignore("integer_division")
	var m := (date_key / 100) % 100
	return "%s %d %s" % [_WEEKDAYS[weekday(date_key)].left(3), date_key % 100, _MONTHS[m - 1]]


## The first date after [param date_key] whose weekday is in [param weekdays] (0 = Sunday); [param date_key] + 1 when
## [param weekdays] is empty (every day is open).
static func next_open(date_key: int, weekdays: PackedInt32Array) -> int:
	for step in range(1, 8):
		var candidate := add_days(date_key, step)
		if weekdays.is_empty() or weekdays.has(weekday(candidate)):
			return candidate
	return add_days(date_key, 1)


## True for a real calendar date written yyyymmdd (year 1 to 9999).
static func is_valid(date_key: int) -> bool:
	if date_key < 10101 or date_key > 99991231:
		return false
	return from_day_number(day_number(date_key)) == date_key
