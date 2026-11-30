class_name MenuClock
extends RefCounted
## The menu's view of the trusted date (DECISIONS S6, UI_DESIGN 4.2): whether a lookup is in flight, whether the date
## came from the network, the current UTC date (which already names the new day after 00:00 UTC, so the daily card
## switches at midnight by itself) and the seconds to the next daily. It forwards to the TimeService autoload; the
## home screen reads time only through it, so tests drive the daily card's states with a fake clock
## (tests/fakes/menus_fake_clock.gd) instead of the real network and system clock.

## The date of a lookup arrived (online or offline); the daily card refreshes.
signal today_ready


func _init() -> void:
	if not TimeService.today_ready.is_connected(_on_today_ready):
		TimeService.today_ready.connect(_on_today_ready)


## Whether a lookup is in flight (the daily card shows "Checking the date…").
func is_busy() -> bool:
	return TimeService.is_busy()


## Whether any lookup has finished, so [method current_date] is trusted.
func has_today() -> bool:
	return not TimeService.today.is_empty()


## Whether the last lookup's date came from the network (online daily, XP ×10).
func from_network() -> bool:
	return TimeService.today_from_network


## The trusted current UTC date and time ({year, month, day, hour, minute, second}).
func current_date() -> Dictionary:
	return TimeService.current_date()


## Seconds until the next daily (00:00 UTC), between 1 and 86400.
func seconds_to_next_daily() -> int:
	return TimeService.seconds_to_next_daily()


## Starts a lookup (ignored while one is in flight); [signal today_ready] follows.
func fetch() -> void:
	TimeService.fetch_today()


## Stops forwarding TimeService's signal (the home screen left the tree).
func dispose() -> void:
	if TimeService.today_ready.is_connected(_on_today_ready):
		TimeService.today_ready.disconnect(_on_today_ready)


func _on_today_ready(_date: Dictionary, _from_network: bool) -> void:
	today_ready.emit()
