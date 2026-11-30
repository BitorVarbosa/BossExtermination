class_name AbyssState
extends RefCounted
## A profile's Abyss record (DECISIONS AB7, AB8, AB13, AB15; ARCHITECTURE §24.4, §24.6): the pure rules over
## [code]profile.abyss[/code], the dictionary the save keeps: the deepest floor any descent arrived on (it never goes
## down), the date it was set, and the deepest landing whose one-time bounty was paid. Never instantiated.
##
## The keys: [code]{"deepest": int, "deepest_on": "YYYY-MM-DD", "paid_to": int}[/code]; an empty dictionary is a
## profile that never descended.

const KEY_DEEPEST := "deepest"
const KEY_DEEPEST_ON := "deepest_on"
const KEY_PAID_TO := "paid_to"


## [param source] read back from a save: every key typed and cleaned (floors at least 0, the date as text); unknown
## keys are left out. An empty dictionary, or one without a descent, stays empty.
static func normalized(source: Dictionary) -> Dictionary:
	if source.is_empty():
		return {}
	var floor_reached := maxi(0, _int(source.get(KEY_DEEPEST, 0)))
	if floor_reached <= 0:
		return {}
	var out := blank()
	out[KEY_DEEPEST] = floor_reached
	out[KEY_DEEPEST_ON] = str(source.get(KEY_DEEPEST_ON, ""))
	out[KEY_PAID_TO] = clampi(_int(source.get(KEY_PAID_TO, 0)), 0, floor_reached)
	return out


## A record with every key at its empty value.
static func blank() -> Dictionary:
	return {KEY_DEEPEST: 0, KEY_DEEPEST_ON: "", KEY_PAID_TO: 0}


## [param profile]'s record with every key present (created when it was empty); changes go into it.
static func ensure(profile: PlayerProfile) -> Dictionary:
	if profile.abyss.is_empty():
		profile.abyss = blank()
	return profile.abyss


## The deepest floor [param profile] has reached (0 = never descended).
static func deepest(profile: PlayerProfile) -> int:
	return maxi(0, _int(profile.abyss.get(KEY_DEEPEST, 0))) if profile != null else 0


## The date the record was set ("" when unknown).
static func deepest_on(profile: PlayerProfile) -> String:
	return str(profile.abyss.get(KEY_DEEPEST_ON, "")) if profile != null else ""


## The deepest landing whose bounty [param profile] was paid (0 = none).
static func paid_to(profile: PlayerProfile) -> int:
	return maxi(0, _int(profile.abyss.get(KEY_PAID_TO, 0))) if profile != null else 0


## Raises [param profile]'s record to [param floor_reached], dated [param date_text], when it is deeper (AB8); true
## when the record rose. A shallower or equal floor changes nothing.
static func record_descent(profile: PlayerProfile, floor_reached: int, date_text: String) -> bool:
	if profile == null or floor_reached <= deepest(profile):
		return false
	var record := ensure(profile)
	record[KEY_DEEPEST] = floor_reached
	record[KEY_DEEPEST_ON] = date_text
	return true


## The landings whose bounty a saved leave of a descent that reached [param floor_reached] pays now: those deeper than
## the profile's paid_to, down to that floor, shallowest first (AB7).
static func bounties_due(profile: PlayerProfile, floor_reached: int, rules: AbyssRules) -> Array[int]:
	if profile == null or rules == null:
		return []
	return rules.landings_through(paid_to(profile), floor_reached)


## Pays [param profile] the bounties due for [param floor_reached] (AB7): the treasury gains their total and paid_to
## moves to the deepest of them. Returns the total (0 when none was due).
static func pay_bounties(profile: PlayerProfile, floor_reached: int, rules: AbyssRules) -> int:
	var due := bounties_due(profile, floor_reached, rules)
	if due.is_empty():
		return 0
	var total := 0
	for landing: int in due:
		total += rules.bounty_of(landing)
	profile.gold += total
	var record := ensure(profile)
	record[KEY_PAID_TO] = due.back()
	if _int(record.get(KEY_DEEPEST, 0)) < due.back():
		record[KEY_DEEPEST] = due.back()
	return total


## The shallowest landing [param profile] has reached whose bounty is not paid yet, or 0 (the menu's BOUNTY WAITS).
static func waiting_bounty(profile: PlayerProfile, rules: AbyssRules) -> int:
	var due := bounties_due(profile, deepest(profile), rules)
	return due[0] if not due.is_empty() else 0


static func _int(value: Variant) -> int:
	if value is int or value is float:
		return int(value)
	if value is String and (value as String).is_valid_int():
		return int(value)
	return 0
