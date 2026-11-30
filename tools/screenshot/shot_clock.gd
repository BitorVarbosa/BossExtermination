extends MenuClock
## The menu clock of the screenshot tool (tools/screenshot.tscn, M17): a finished online lookup on a fixed UTC date
## and time, so the home screen's daily card, its countdown and the run summary's "Try the daily again" are the same on
## every capture (MainMenu.clock is injected before the menu enters the tree). It never reads TimeService.

## The fixed UTC date and time the menu sees.
var date: Dictionary = {"year": 2026, "month": 10, "day": 23, "hour": 10, "minute": 17, "second": 55}
## Seconds to the next daily (13:42:05, from the fixed time to 00:00 UTC).
var seconds_left: int = 13 * 3600 + 42 * 60 + 5
## Whether the date came from the network (the online daily, XP ×10).
var online: bool = true


## No lookup is ever in flight.
func is_busy() -> bool:
	return false


## The fixed date is always known.
func has_today() -> bool:
	return true


## [member online].
func from_network() -> bool:
	return online


## A copy of [member date].
func current_date() -> Dictionary:
	return date.duplicate()


## [member seconds_left].
func seconds_to_next_daily() -> int:
	return seconds_left


## Does nothing: the date is fixed.
func fetch() -> void:
	pass
