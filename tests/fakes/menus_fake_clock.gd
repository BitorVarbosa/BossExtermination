class_name MenusFakeClock
extends MenuClock
## A MenuClock the menu tests drive by hand (M16): a lookup in flight or finished, online or offline, a fixed UTC date
## and a fixed countdown, so the daily card's states (checking, online, offline, completed, countdown, midnight) are
## tested without the network or the system clock. [method finish] plays the end of a lookup.

## Whether a lookup is in flight.
var busy: bool = false
## Whether a lookup has finished.
var ready: bool = true
## Whether the date came from the network.
var online: bool = true
## The current UTC date and time.
var date: Dictionary = {"year": 2026, "month": 10, "day": 23, "hour": 10, "minute": 17, "second": 55}
## Seconds to the next daily.
var seconds_left: int = 13 * 3600 + 42 * 60 + 5
## How many times a lookup was asked for.
var fetches: int = 0


func is_busy() -> bool:
	return busy


func has_today() -> bool:
	return ready


func from_network() -> bool:
	return online


func current_date() -> Dictionary:
	return date.duplicate()


func seconds_to_next_daily() -> int:
	return seconds_left


func fetch() -> void:
	fetches += 1
	busy = true


## Ends the lookup in flight with [param network] and emits today_ready.
func finish(network: bool) -> void:
	busy = false
	ready = true
	online = network
	today_ready.emit()
