class_name SmithState
extends RefCounted
## The profile's smith record, [code]profile.smith[/code] (DECISIONS SM12, SM13; ARCHITECTURE §26.4): the scrap it
## holds (a counter like the treasury, never an item) and how many upgrades it has tried (the n of the smith's
## [code]smith:<n>[/code] stream). Empty until the first scrap or attempt, and written only then. Never instantiated.

## The scrap key.
const KEY_SCRAP := "scrap"
## The upgrade attempts key.
const KEY_TRIES := "tries"


## [param source] as a valid record: both keys as non-negative ints; [code]{}[/code] when both are 0, so an untouched
## profile writes nothing.
static func normalized(source: Dictionary) -> Dictionary:
	var scrap_count := maxi(0, _int(source.get(KEY_SCRAP, 0)))
	var tries_count := maxi(0, _int(source.get(KEY_TRIES, 0)))
	if scrap_count == 0 and tries_count == 0:
		return {}
	return {KEY_SCRAP: scrap_count, KEY_TRIES: tries_count}


## [param profile]'s record, both keys present (created on the profile).
static func ensure(profile: PlayerProfile) -> Dictionary:
	if not profile.smith.has(KEY_SCRAP):
		profile.smith[KEY_SCRAP] = 0
	if not profile.smith.has(KEY_TRIES):
		profile.smith[KEY_TRIES] = 0
	return profile.smith


## The scrap [param profile] holds.
static func scrap(profile: PlayerProfile) -> int:
	return maxi(0, _int(profile.smith.get(KEY_SCRAP, 0))) if profile != null else 0


## The upgrades [param profile] has tried.
static func tries(profile: PlayerProfile) -> int:
	return maxi(0, _int(profile.smith.get(KEY_TRIES, 0))) if profile != null else 0


## Adds [param amount] scrap (a negative amount spends, never below 0).
static func add_scrap(profile: PlayerProfile, amount: int) -> void:
	var record := ensure(profile)
	record[KEY_SCRAP] = maxi(0, scrap(profile) + amount)


## Counts one more upgrade attempt.
static func add_try(profile: PlayerProfile) -> void:
	var record := ensure(profile)
	record[KEY_TRIES] = tries(profile) + 1


static func _int(value: Variant) -> int:
	if value is int:
		return value
	if value is float and is_finite(value):
		return int(value)
	return 0
