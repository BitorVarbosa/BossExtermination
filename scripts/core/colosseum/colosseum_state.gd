class_name ColosseumState
extends RefCounted
## A profile's Colosseum record (DECISIONS CO5, CO12, CO15, CO22; ARCHITECTURE §22.4, §22.6): the pure rules over
## [code]profile.colosseum[/code], the dictionary the save keeps: the last Colosseum date the profile saw (which never
## goes back, so setting the clock back can't reroll the bouts), the bouts won and lost on it, its net, and the running
## totals the next ledger entry takes. The day's bouts themselves are never saved: ColosseumBoard rolls them again from
## the date. Never instantiated.
##
## The keys: [code]{"date": "yyyymmdd", "won": {tier_key: bool (clean)}, "lost": {tier_key: int}, "net": int,
## "purses": int, "costs": int, "bouts": int}[/code]. The queries take the date they ask about and answer as for an
## untouched day when the record holds another date.

const KEY_DATE := "date"
const KEY_WON := "won"
const KEY_LOST := "lost"
const KEY_NET := "net"
const KEY_PURSES := "purses"
const KEY_COSTS := "costs"
const KEY_BOUTS := "bouts"


## [param source] read back from a save: every key typed and cleaned (tier keys known, losses above 0, totals at least
## 0; the day's net may be negative); unknown keys are left out. An empty dictionary stays empty (never fought).
static func normalized(source: Dictionary) -> Dictionary:
	if source.is_empty():
		return {}
	var out := blank()
	var date := str(source.get(KEY_DATE, ""))
	out[KEY_DATE] = date if date.length() == 8 and MarketCalendar.is_valid(int(date)) else ""
	var won := {}
	var won_source: Variant = source.get(KEY_WON, {})
	if won_source is Dictionary:
		for key: Variant in won_source:
			if Enums.tier_from_key(StringName(str(key))) >= 0:
				won[str(key)] = bool(won_source[key])
	out[KEY_WON] = won
	var lost := {}
	var lost_source: Variant = source.get(KEY_LOST, {})
	if lost_source is Dictionary:
		for key: Variant in lost_source:
			var count := _int(lost_source[key])
			if Enums.tier_from_key(StringName(str(key))) >= 0 and count > 0:
				lost[str(key)] = count
	out[KEY_LOST] = lost
	out[KEY_NET] = _int(source.get(KEY_NET, 0))
	out[KEY_PURSES] = maxi(0, _int(source.get(KEY_PURSES, 0)))
	out[KEY_COSTS] = maxi(0, _int(source.get(KEY_COSTS, 0)))
	out[KEY_BOUTS] = maxi(0, _int(source.get(KEY_BOUTS, 0)))
	return out


## A record with every key at its empty value.
static func blank() -> Dictionary:
	return {KEY_DATE: "", KEY_WON: {}, KEY_LOST: {}, KEY_NET: 0, KEY_PURSES: 0, KEY_COSTS: 0, KEY_BOUTS: 0}


## [param profile]'s record with every key present (created when it was empty); changes go into it.
static func ensure(profile: PlayerProfile) -> Dictionary:
	if profile.colosseum.is_empty():
		profile.colosseum = blank()
	else:
		for key: String in blank():
			if not profile.colosseum.has(key):
				profile.colosseum[key] = blank()[key]
	return profile.colosseum


## The last Colosseum date [param profile] saw (0 = never).
static func last_date(profile: PlayerProfile) -> int:
	return int(str(profile.colosseum.get(KEY_DATE, "0"))) if profile != null else 0


## The Colosseum date [param profile] fights on today (CO5): the later of [param today_key] and the last date it saw,
## so a clock set back shows the last bouts again.
static func colosseum_date(profile: PlayerProfile, today_key: int) -> int:
	if profile == null:
		return today_key
	return maxi(today_key, last_date(profile))


## Moves [param profile] to its Colosseum date for [param today_key]: on a new date the bouts won and lost and the
## day's net are cleared; the ledger's running totals stay. Returns true when anything changed.
static func settle(profile: PlayerProfile, today_key: int) -> bool:
	if profile == null:
		return false
	var target := colosseum_date(profile, today_key)
	if last_date(profile) == target and not profile.colosseum.is_empty():
		return false
	var record := ensure(profile)
	record[KEY_DATE] = "%08d" % target
	record[KEY_WON] = {}
	record[KEY_LOST] = {}
	record[KEY_NET] = 0
	return true


## True when [param profile] won the bout of [param tier] on [param date_key].
static func is_won(profile: PlayerProfile, tier: int, date_key: int) -> bool:
	return _day(profile, date_key).get(KEY_WON, {}).has(String(Enums.tier_key(tier)))


## True when that win was clean.
static func won_clean(profile: PlayerProfile, tier: int, date_key: int) -> bool:
	return bool(_day(profile, date_key).get(KEY_WON, {}).get(String(Enums.tier_key(tier)), false))


## How many times [param profile] lost or yielded the bout of [param tier] on [param date_key].
static func losses(profile: PlayerProfile, tier: int, date_key: int) -> int:
	return int(_day(profile, date_key).get(KEY_LOST, {}).get(String(Enums.tier_key(tier)), 0))


## How many bouts [param profile] won on [param date_key].
static func won_count(profile: PlayerProfile, date_key: int) -> int:
	return (_day(profile, date_key).get(KEY_WON, {}) as Dictionary).size()


## [param profile]'s net in the Colosseum on [param date_key]: the prizes won minus the fees and pay spent.
static func day_net(profile: PlayerProfile, date_key: int) -> int:
	return int(_day(profile, date_key).get(KEY_NET, 0))


## Records the win of [param tier] on [param date_key] ([param clean] or not) and its [param prize]: the day's net, and
## the purses and bouts the next ledger entry takes (CO12).
static func mark_won(profile: PlayerProfile, tier: int, clean: bool, prize: int, date_key: int) -> void:
	var record := _settled(profile, date_key)
	(record[KEY_WON] as Dictionary)[String(Enums.tier_key(tier))] = clean
	record[KEY_NET] = int(record[KEY_NET]) + maxi(0, prize)
	record[KEY_PURSES] = int(record[KEY_PURSES]) + maxi(0, prize)
	record[KEY_BOUTS] = int(record[KEY_BOUTS]) + 1


## Records a loss or a yield of [param tier] on [param date_key].
static func mark_lost(profile: PlayerProfile, tier: int, date_key: int) -> void:
	var record := _settled(profile, date_key)
	var key := String(Enums.tier_key(tier))
	var lost := record[KEY_LOST] as Dictionary
	lost[key] = int(lost.get(key, 0)) + 1


## Records [param amount] paid to enter a bout on [param date_key] (fee and bout pay): the day's net, and the costs the
## next ledger entry takes.
static func add_cost(profile: PlayerProfile, amount: int, date_key: int) -> void:
	var record := _settled(profile, date_key)
	record[KEY_NET] = int(record[KEY_NET]) - maxi(0, amount)
	record[KEY_COSTS] = int(record[KEY_COSTS]) + maxi(0, amount)


# The record when it holds [param date_key], else an empty dictionary (an untouched day).
static func _day(profile: PlayerProfile, date_key: int) -> Dictionary:
	if profile == null or last_date(profile) != date_key:
		return {}
	return profile.colosseum


# The record moved to [param date_key] first (a later date only: the date never goes back).
static func _settled(profile: PlayerProfile, date_key: int) -> Dictionary:
	settle(profile, date_key)
	return ensure(profile)


static func _int(value: Variant) -> int:
	if value is int or value is float:
		return int(value)
	if value is String and (value as String).is_valid_int():
		return int(value)
	return 0
