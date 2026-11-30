class_name PlayerProfile
extends RefCounted
## The hero a run is built from (ARCHITECTURE §12; saving_menus spec §2.1): identity, progression, bag and equipment
## records, learned skills, preferences and the play record, every definition stored by its id. A run plays a
## duplicate_deep() copy. Records whose ids no longer resolve stay in [member unknown] (S1).
##
## BE phase A2: nothing is saved any more (DD's SaveService, SaveDocument and profiles are gone): a profile is built in
## memory (App.dev_profile) and dropped with the run. Its dictionary form (to_dict, from_dict) remains for
## duplicate_deep. The visited dungeons and the Market, Colosseum, Abyss, guild hall, smith and feats records were
## removed with their features, and in BE phase A3 the guild's roster, day and ledger, the pets and the grateful
## applicants; B2 replaces this class with HeroState.
##
## [method from_dict] never fails: a missing or mistyped key takes its default, JSON numbers (floats in Godot) become
## ints, counters are clamped to their valid range, and free-form values ([member prefs], [member unknown], extra
## record keys) are normalised to what save.json can hold ([method clean_value]), so a copy in memory always equals
## what a reload from disk gives.

## Display name and save key: 1-20 characters, trimmed, unique case-insensitively (DECISIONS S2).
var name: String = ""
## Proposed name (its JSON key is "body"): id of the chosen BodyDef ([code]"body.human_f"[/code]).
var body_id: String = ""
## Ironman: a death, an abandon or an unclean exit deletes the profile (DECISIONS S5).
var ironman: bool = false
## Creation date, [code]"YYYY-MM-DD"[/code] (UTC).
var created: String = ""
## Character level, from 1.
var level: int = 1
## XP into the current level (it drops on every level-up).
var xp: int = 0
## Unspent attribute points.
var skill_points: int = 0
## Points allocated to Strength.
var strength: int = 0
## Points allocated to Dexterity.
var dexterity: int = 0
## Points allocated to Intellect.
var intellect: int = 0
## Addition (schema version 10, DECISIONS AT3): points allocated to Willpower.
var willpower: int = 0
## Addition (schema version 10, AT3): points allocated to Vitality.
var vitality: int = 0
## Addition (schema version 10, DECISIONS AT18; its JSON key is "class"): the id of the hero's class
## ([code]"class.warrior"[/code]); "" reads as the Adventurer, the class of every hero made before milestone 17 (AT19).
var hero_class: String = ""
## Bag records [code]{"slot": int, "item": String, "count": int}[/code], one per stack (Inventory.to_records()).
var bag: Array[Dictionary] = []
## Equipment records [code]{"slot": String (Enums.slot_key), "item": String}[/code], one per occupied slot.
var equipment: Array[Dictionary] = []
## Ids of the learned skills in learn order (skills granted by gear are not stored).
var known_skills: Array[String] = []
## Preferences saved outside the run commit (DECISIONS S8), e.g.
## [code]{"hotbar": [{"kind": "skill", "id": "skill.fireball"}, null, ...]}[/code]; empty = defaults.
var prefs: Dictionary = {}
## Play record: [code]{"runs": int, "deaths": int, "dailies_completed": int, "last_daily": String,
## "last_played": int}[/code] ([code]last_played[/code]: UTC unix seconds of the last finished run, 0 = never played;
## the character list is sorted by it, UI_DESIGN 4.4).
var record: Dictionary = default_record()
## Proposed addition (schema version 2, DECISIONS GU2): the treasury, the profile's gold as a counter (never a bag
## item). A leave banks the run's purse into it.
var gold: int = 0
## Records whose ids did not resolve, written back unchanged so a content change never destroys items (DECISIONS
## S1). Shape: [code]{"list": "bag" | "equipment" | "known_skills", "record": <the original value>}[/code].
var unknown: Array = []

## Values above this are clamped when read (save.json numbers are doubles; this keeps them exact ints).
const _MAX_NUMBER := 1 << 53


## Proposed: a fresh level-1 profile (empty bag; StartingKit.grant adds the kit, DECISIONS S2).
static func create(p_name: String, p_body_id: String, p_ironman: bool, p_created: String) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.name = p_name
	profile.body_id = p_body_id
	profile.ironman = p_ironman
	profile.created = p_created
	return profile


## The JSON object of ARCHITECTURE §12, keys in schema order; every value is a fresh copy.
func to_dict() -> Dictionary:
	var out := {
		"name": name,
		"body": body_id,
		"ironman": ironman,
		"created": created,
		"level": level,
		"xp": xp,
		"skill_points": skill_points,
		"strength": strength,
		"dexterity": dexterity,
		"intellect": intellect,
		"willpower": willpower,
		"vitality": vitality,
		"class": hero_class,
		"bag": bag.duplicate(true),
		"equipment": equipment.duplicate(true),
		"known_skills": known_skills.duplicate(),
		"prefs": prefs.duplicate(true),
		"record": record.duplicate(true),
		"gold": gold,
	}
	out["unknown"] = unknown.duplicate(true)
	return out


## A profile read from a §12 JSON object: missing or mistyped keys take their defaults, JSON numbers become ints,
## the level is at least 1 and the counters at least 0, duplicate skill ids and bag or equipment records
## without an item id (nothing to keep) are dropped, and unknown keys are ignored.
static func from_dict(data: Dictionary) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.name = _text(data, "name", "")
	profile.body_id = _text(data, "body", "")
	profile.ironman = _flag(data, "ironman", false)
	profile.created = _text(data, "created", "")
	profile.level = maxi(1, _number(data, "level", 1))
	profile.xp = maxi(0, _number(data, "xp", 0))
	profile.skill_points = maxi(0, _number(data, "skill_points", 0))
	profile.strength = maxi(0, _number(data, "strength", 0))
	profile.dexterity = maxi(0, _number(data, "dexterity", 0))
	profile.intellect = maxi(0, _number(data, "intellect", 0))
	profile.willpower = maxi(0, _number(data, "willpower", 0))
	profile.vitality = maxi(0, _number(data, "vitality", 0))
	profile.hero_class = _text(data, "class", "")
	for value: Variant in _list(data, "bag"):
		if value is Dictionary:
			var entry := item_record(value)
			if not str(entry["item"]).is_empty():
				profile.bag.append(entry)
	for value: Variant in _list(data, "equipment"):
		if value is Dictionary:
			var entry := equipment_record(value)
			if not str(entry["item"]).is_empty():
				profile.equipment.append(entry)
	profile.known_skills = _unique_texts(_list(data, "known_skills"))
	profile.prefs = clean_value(_object(data, "prefs"))
	profile.record = normalized_record(_object(data, "record"))
	profile.gold = maxi(0, _number(data, "gold", 0))
	profile.unknown = clean_value(_list(data, "unknown"))
	return profile


## A fully independent copy (the run's working copy).
func duplicate_deep() -> PlayerProfile:
	return PlayerProfile.from_dict(to_dict())


## Proposed: the play record of a new profile.
static func default_record() -> Dictionary:
	return {"runs": 0, "deaths": 0, "dailies_completed": 0, "last_daily": "", "last_played": 0}


## Proposed: [param source] as a valid play record: the five known keys typed and clamped (missing ones from
## [method default_record]); extra keys are kept, cleaned.
static func normalized_record(source: Dictionary) -> Dictionary:
	var result: Dictionary = clean_value(source)
	result["runs"] = maxi(0, _number(source, "runs", 0))
	result["deaths"] = maxi(0, _number(source, "deaths", 0))
	result["dailies_completed"] = maxi(0, _number(source, "dailies_completed", 0))
	result["last_daily"] = _text(source, "last_daily", "")
	result["last_played"] = maxi(0, _number(source, "last_played", 0))
	return result


## Proposed: a normalized copy of a bag or stash record: [code]"slot"[/code] and [code]"count"[/code] as ints,
## [code]"item"[/code] as a String, other keys kept.
static func item_record(source: Dictionary) -> Dictionary:
	var entry: Dictionary = clean_value(source)
	entry["slot"] = _number(source, "slot", -1)
	entry["item"] = _text(source, "item", "")
	entry["count"] = _number(source, "count", 0)
	return entry


## Proposed: a normalized copy of an equipment record: [code]"slot"[/code] (an Enums.slot_key) and
## [code]"item"[/code] as Strings, other keys kept.
static func equipment_record(source: Dictionary) -> Dictionary:
	var entry: Dictionary = clean_value(source)
	entry["slot"] = _text(source, "slot", "")
	entry["item"] = _text(source, "item", "")
	return entry


## Proposed: a copy of [param value] as save.json stores it, so memory and disk agree: dictionary keys become
## Strings, StringNames become Strings, whole floats become ints, non-finite floats become null, nested arrays and
## dictionaries are cleaned recursively, and any other type (vectors, objects) becomes its text.
static func clean_value(value: Variant) -> Variant:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return value
		TYPE_STRING_NAME:
			return str(value)
		TYPE_FLOAT:
			var number: float = value
			if not is_finite(number):
				return null
			if number == floorf(number) and absf(number) <= _MAX_NUMBER:
				return int(number)
			return number
		TYPE_ARRAY:
			var result: Array = []
			for element: Variant in (value as Array):
				result.append(clean_value(element))
			return result
		TYPE_DICTIONARY:
			var result: Dictionary = {}
			var source: Dictionary = value
			for key: Variant in source:
				result[str(key)] = clean_value(source[key])
			return result
	return str(value)


static func _text(data: Dictionary, key: String, fallback: String) -> String:
	var value: Variant = data.get(key, fallback)
	if value is String or value is StringName:
		return str(value)
	return fallback


static func _flag(data: Dictionary, key: String, fallback: bool) -> bool:
	var value: Variant = data.get(key, fallback)
	if value is bool:
		return bool(value)
	return fallback


static func _number(data: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = data.get(key, fallback)
	if value is int:
		return clampi(value, -_MAX_NUMBER, _MAX_NUMBER)
	if value is float:
		var number: float = value
		if not is_finite(number):
			return fallback
		return int(clampf(number, -_MAX_NUMBER, _MAX_NUMBER))
	return fallback


## The String and StringName entries of [param values] as Strings, first occurrences only, in order. A set keeps it
## linear.
static func _unique_texts(values: Array) -> Array[String]:
	var result: Array[String] = []
	var seen := {}
	for value: Variant in values:
		if not (value is String or value is StringName):
			continue
		var text := str(value)
		if not seen.has(text):
			seen[text] = true
			result.append(text)
	return result


static func _list(data: Dictionary, key: String) -> Array:
	var value: Variant = data.get(key)
	if value is Array:
		return value
	return []


static func _object(data: Dictionary, key: String) -> Dictionary:
	var value: Variant = data.get(key)
	if value is Dictionary:
		return value
	return {}
