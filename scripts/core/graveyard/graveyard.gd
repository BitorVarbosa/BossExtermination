class_name Graveyard
extends RefCounted
## The save's graveyard (DECISIONS GY; ARCHITECTURE §34.2): a stone for every ironman hero who ended for good (a death,
## an abandon or an unclean exit, GY2), kept in the save document outside the profiles, because an ironman profile is
## deleted when its hero ends (S5). Static helpers over the document's list of stones: reading it (GY17: GY4's keys
## only, typed, a nameless stone dropped), making a run's stone (GY13) or a loss's (GY15), burying (a copy with the
## dated stone appended, the deletion's own write, GY5) and the newest-first order the Graveyard screen shows (GY9).
## Pure data: no node, no autoload, no draw (GY11).

## The stone's keys (GY4), in the order a stone is written.
const KEY_NAME := "name"
const KEY_TITLE := "title"
const KEY_BODY := "body"
const KEY_LEVEL := "level"
const KEY_BORN := "born"
const KEY_DIED := "died"
const KEY_END := "end"
const KEY_CAUSE := "cause"
const KEY_KIND := "kind"
const KEY_DUNGEON := "dungeon"
const KEY_FLOOR := "floor"
const KEY_FLOORS := "floors"
const KEY_DATE := "date"
const KEY_SEED := "seed"
## Every key of a stone, in GY4's order.
const KEYS: PackedStringArray = [KEY_NAME, KEY_TITLE, KEY_BODY, KEY_LEVEL, KEY_BORN, KEY_DIED, KEY_END, KEY_CAUSE,
	KEY_KIND, KEY_DUNGEON, KEY_FLOOR, KEY_FLOORS, KEY_DATE, KEY_SEED]

## How a hero ended (GY3): a death, an abandon, or an unclean exit found at the next launch.
const END_DIED := "died"
const END_ABANDONED := "abandoned"
const END_LOST := "lost"
## The known ends; any other reads as [constant END_DIED] (GY17).
const ENDS: PackedStringArray = [END_DIED, END_ABANDONED, END_LOST]

## The run a hero ended in (GY4); any other reads as "" (GY17).
const KIND_DAILY := "daily"
const KIND_RANDOM := "random"
const KIND_ABYSS := "abyss"
const KIND_BOUT := "bout"
const KINDS: PackedStringArray = [KIND_DAILY, KIND_RANDOM, KIND_ABYSS, KIND_BOUT]

# The keys that hold whole numbers; the others hold text.
const _INT_KEYS: PackedStringArray = [KEY_LEVEL, KEY_FLOOR, KEY_FLOORS, KEY_SEED]


## The save's stones read from [param source] (GY17): each a dictionary with every key of [constant KEYS], typed; an
## entry that is not a dictionary or has no name is dropped; the order is kept (oldest first, as written).
static func normalized(source: Variant) -> Array[Dictionary]:
	var stones: Array[Dictionary] = []
	if not (source is Array):
		return stones
	for value: Variant in (source as Array):
		var stone := normalized_stone(value)
		if not stone.is_empty():
			stones.append(stone)
	return stones


## One stone read from [param source] (GY17): every key of [constant KEYS], the numbers whole ([code]level[/code],
## [code]floor[/code] and [code]floors[/code] at least 0, [code]seed[/code] any), the rest text, an unknown
## [code]end[/code] as [constant END_DIED] and an unknown [code]kind[/code] as ""; {} when it is no dictionary or its
## name is empty.
static func normalized_stone(source: Variant) -> Dictionary:
	if not (source is Dictionary):
		return {}
	var raw: Dictionary = source
	var stone := {}
	for key: String in KEYS:
		var value: Variant = raw.get(key)
		if _INT_KEYS.has(key):
			stone[key] = _whole(value, key != KEY_SEED)
		else:
			stone[key] = String(value) if value is String or value is StringName else ""
	if str(stone[KEY_NAME]).strip_edges().is_empty():
		return {}
	if not ENDS.has(str(stone[KEY_END])):
		stone[KEY_END] = END_DIED
	if not KINDS.has(str(stone[KEY_KIND])):
		stone[KEY_KIND] = ""
	return stone


## The stone of a death or an abandon (GY4, GY13), from the run's [param result] (its end, name, title, end level,
## cause, kind, dungeon, floors, date and seed) and the run's [param profile] (its body and creation date). Its
## [code]died[/code] is "": [method bury] dates it with the play date (GY14).
static func stone_of_result(result: RunResult, profile: PlayerProfile) -> Dictionary:
	if result == null:
		return {}
	var stone := {
		KEY_NAME: result.profile_name, KEY_TITLE: result.title_text,
		KEY_BODY: profile.body_id if profile != null else "", KEY_LEVEL: result.end_level,
		KEY_BORN: profile.created if profile != null else "", KEY_DIED: "", KEY_END: end_key(result.end),
		KEY_CAUSE: result.cause_of_death if result.end == Enums.RunEnd.DIED else "", KEY_KIND: kind_key(result.kind),
		KEY_DUNGEON: result.dungeon_name, KEY_FLOOR: result.floors_reached, KEY_FLOORS: result.floor_count,
		KEY_DATE: "", KEY_SEED: 0,
	}
	match result.kind:
		Enums.DungeonKind.DAILY:
			stone[KEY_DATE] = result.date_text
		Enums.DungeonKind.RANDOM:
			stone[KEY_SEED] = result.run_seed
		Enums.DungeonKind.ABYSS:
			stone[KEY_FLOOR] = maxi(result.floors_reached, result.abyss_deepest)
			stone[KEY_FLOORS] = 0
		Enums.DungeonKind.BOUT:
			stone[KEY_DUNGEON] = bout_place(result.bout_tier, result.bout_arena)
			stone[KEY_FLOOR] = 0
			stone[KEY_FLOORS] = 0
			stone[KEY_DATE] = date_text_of(result.bout_date)
	return normalized_stone(stone)


## The stone of a loss (GY15): the stored [param profile] (name, body, level, creation date), the [param title] it wore
## (its text, "" without one) and the run's [param place] from the run-in-progress marker, [code]{"kind", "dungeon",
## "date", "seed", "died"}[/code] (missing keys read as empty). No floor and no cause are known.
static func stone_of_profile(profile: PlayerProfile, title: String, place: Dictionary) -> Dictionary:
	if profile == null:
		return {}
	return normalized_stone({
		KEY_NAME: profile.name, KEY_TITLE: title, KEY_BODY: profile.body_id, KEY_LEVEL: profile.level,
		KEY_BORN: profile.created, KEY_DIED: place.get(KEY_DIED, ""), KEY_END: END_LOST, KEY_CAUSE: "",
		KEY_KIND: place.get(KEY_KIND, ""), KEY_DUNGEON: place.get(KEY_DUNGEON, ""), KEY_FLOOR: 0, KEY_FLOORS: 0,
		KEY_DATE: place.get(KEY_DATE, ""), KEY_SEED: place.get(KEY_SEED, 0),
	})


## A copy of [param stones] (read as [method normalized]) with [param stone] appended (GY5), its [code]died[/code]
## set to [param on] when it has none; an unreadable stone (no name) changes nothing.
static func bury(stones: Variant, stone: Dictionary, on: String) -> Array[Dictionary]:
	var result := normalized(stones)
	var entry := normalized_stone(stone)
	if entry.is_empty():
		return result
	if str(entry[KEY_DIED]).is_empty():
		entry[KEY_DIED] = on
	result.append(entry)
	return result


## [param stones] (read as [method normalized]) newest first: the save keeps them oldest first (GY7, GY9).
static func newest_first(stones: Variant) -> Array[Dictionary]:
	var result := normalized(stones)
	result.reverse()
	return result


## The stone's [code]end[/code] of a run that ended as [param end] (GY3): an abandon, else a death.
static func end_key(end: Enums.RunEnd) -> String:
	return END_ABANDONED if end == Enums.RunEnd.ABANDONED else END_DIED


## The stone's [code]kind[/code] of a run of [param kind] (GY4).
static func kind_key(kind: Enums.DungeonKind) -> String:
	match kind:
		Enums.DungeonKind.DAILY:
			return KIND_DAILY
		Enums.DungeonKind.ABYSS:
			return KIND_ABYSS
		Enums.DungeonKind.BOUT:
			return KIND_BOUT
	return KIND_RANDOM


## A bout's place on its stone (GY13, GY15): "Champion bout at The Pillars"; "Champion bout" without an arena; the
## arena alone without a known tier; "" with neither.
static func bout_place(tier: int, arena: String) -> String:
	var tier_name := Enums.tier_name(tier)
	if tier_name.is_empty():
		return arena
	if arena.is_empty():
		return "%s bout" % tier_name
	return "%s bout at %s" % [tier_name, arena]


## The date [param date_key] (yyyymmdd) as "YYYY-MM-DD"; "" for 0 or less.
static func date_text_of(date_key: int) -> String:
	if date_key <= 0:
		return ""
	return DailySeed.format_date(floori(date_key / 10000.0), floori((date_key % 10000) / 100.0), date_key % 100)


# [param value] as a whole number: an int, or a finite whole float (JSON reads numbers as floats); else 0. With
# [param non_negative] a negative number reads as 0.
static func _whole(value: Variant, non_negative: bool) -> int:
	var number := 0
	if value is int:
		number = value
	elif value is float and is_finite(value) and absf(value) < 9.0e18 and value == floorf(value):
		number = int(value)
	return maxi(0, number) if non_negative else number
