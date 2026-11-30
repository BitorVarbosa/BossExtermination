class_name CompanionRecord
extends RefCounted
## One guild member as the save stores it (DECISIONS GU4, GU30; ARCHITECTURE §20.5, §20.9): identity, archetype,
## focus and trait ids, level and XP, the attribute points it spent, growth, runs owed, equipment and belt records,
## behaviour, state and its record, every definition stored by its id. It lives in [member PlayerProfile.companions];
## a run plays the profile's working copy, so a member changes in the stored profile only through a commit, a payday
## or a Guild command (SaveManager).
##
## Like [method PlayerProfile.from_dict], [method from_dict] never fails: a missing or mistyped key takes its default,
## JSON numbers become ints, counters are clamped to their valid range, and unknown keys are ignored, so a copy in
## memory always equals what a reload from disk gives. Ids that no longer resolve are kept as they are (S1): the
## record is written back unchanged.

## [member growth]: the member earns XP (the default).
const GROWTH_LEARNING := &"learning"
## [member growth]: the member earns no XP, so its level and wage stay where they are (GU10, phase 2).
const GROWTH_HOLDING := &"holding"
## [member state]: the member can come on the next run.
const STATE_READY := &"ready"
## [member state]: the member fell and sits out the next run (GU28).
const STATE_WOUNDED := &"wounded"

## Unique within its profile, stable for the member's life ("<day seed>-<board index>" for a signed applicant).
var uid: String = ""
## Display name (a proper name: "Brannoc", never "the Brannoc").
var name: String = ""
## Id of the member's BodyDef (its JSON key is "body").
var body_id: String = ""
## Id of its CompanionArchetypeDef (JSON key "archetype").
var archetype_id: String = ""
## Id of its FocusBuildDef (JSON key "focus").
var focus_id: String = ""
## Id of its TraitDef (JSON key "trait"; "" = none).
var trait_id: String = ""
## Level, from 1.
var level: int = 1
## XP into the current level.
var xp: int = 0
## Points spent on Strength (the focus spends them, GU7).
var strength: int = 0
## Points spent on Dexterity.
var dexterity: int = 0
## Points spent on Intellect.
var intellect: int = 0
## Addition (schema version 10, DECISIONS AT20): points spent on Willpower.
var willpower: int = 0
## Addition (schema version 10, AT20): points spent on Vitality.
var vitality: int = 0
## The level it was signed at.
var signed_level: int = 1
## [constant GROWTH_LEARNING] or [constant GROWTH_HOLDING].
var growth: StringName = GROWTH_LEARNING
## Runs of bench pay it is owed (GU12, GU13).
var owed: int = 0
## Equipment records [code]{"slot": String (Enums.slot_key), "item": String}[/code], as PlayerProfile.equipment.
var equipment: Array[Dictionary] = []
## Belt records [code]{"slot": int, "item": String, "count": int}[/code] (GU26: 3 slots).
var belt: Array[Dictionary] = []
## [code]{"order": String (Enums.order_key), "stance": String, "potion_pct": int}[/code] (GU21, GU25).
var behaviour: Dictionary = default_behaviour()
## [constant STATE_READY] or [constant STATE_WOUNDED].
var state: StringName = STATE_READY
## [code]{"runs": int, "kills": int, "falls": int, "signed_on": String (YYYY-MM-DD), "paid_total": int}[/code].
var record: Dictionary = default_record()
## Records whose ids did not resolve, written back unchanged (S1); the same shape as PlayerProfile.unknown.
var unknown: Array = []
## The date (YYYY-MM-DD) the member married the hero (DECISIONS MA3, MA9); "" = not married. Written only when set,
## so an unmarried member's JSON is unchanged.
var married_on: String = ""

const _MAX_NUMBER := 1 << 53


## The JSON object of ARCHITECTURE §20.9, keys in schema order; every value is a fresh copy. "married_on" follows only
## for the hero's spouse (§23.6).
func to_dict() -> Dictionary:
	var out := {
		"uid": uid,
		"name": name,
		"body": body_id,
		"archetype": archetype_id,
		"focus": focus_id,
		"trait": trait_id,
		"level": level,
		"xp": xp,
		"strength": strength,
		"dexterity": dexterity,
		"intellect": intellect,
		"willpower": willpower,
		"vitality": vitality,
		"signed_level": signed_level,
		"growth": String(growth),
		"owed": owed,
		"equipment": equipment.duplicate(true),
		"belt": belt.duplicate(true),
		"behaviour": behaviour.duplicate(true),
		"state": String(state),
		"record": record.duplicate(true),
		"unknown": unknown.duplicate(true),
	}
	if not married_on.is_empty():
		out["married_on"] = married_on
	return out


## A member read from a §20.9 JSON object: missing or mistyped keys take their defaults, the level and signed level
## are at least 1, the counters at least 0, an unknown growth or state becomes the default, and equipment and belt
## records without an item id (nothing to keep) are dropped.
static func from_dict(data: Dictionary) -> CompanionRecord:
	var member := CompanionRecord.new()
	member.uid = _text(data, "uid")
	member.name = _text(data, "name")
	member.body_id = _text(data, "body")
	member.archetype_id = _text(data, "archetype")
	member.focus_id = _text(data, "focus")
	member.trait_id = _text(data, "trait")
	member.level = maxi(1, _number(data, "level", 1))
	member.xp = maxi(0, _number(data, "xp", 0))
	member.strength = maxi(0, _number(data, "strength", 0))
	member.dexterity = maxi(0, _number(data, "dexterity", 0))
	member.intellect = maxi(0, _number(data, "intellect", 0))
	member.willpower = maxi(0, _number(data, "willpower", 0))
	member.vitality = maxi(0, _number(data, "vitality", 0))
	member.signed_level = maxi(1, _number(data, "signed_level", 1))
	var growth_text := _text(data, "growth")
	member.growth = GROWTH_HOLDING if growth_text == String(GROWTH_HOLDING) else GROWTH_LEARNING
	member.owed = maxi(0, _number(data, "owed", 0))
	for value: Variant in _list(data, "equipment"):
		if value is Dictionary:
			var entry := PlayerProfile.equipment_record(value)
			if not str(entry["item"]).is_empty():
				member.equipment.append(entry)
	for value: Variant in _list(data, "belt"):
		if value is Dictionary:
			var entry := PlayerProfile.item_record(value)
			if not str(entry["item"]).is_empty():
				member.belt.append(entry)
	member.behaviour = normalized_behaviour(_object(data, "behaviour"))
	var state_text := _text(data, "state")
	member.state = STATE_WOUNDED if state_text == String(STATE_WOUNDED) else STATE_READY
	member.record = normalized_record(_object(data, "record"))
	member.unknown = PlayerProfile.clean_value(_list(data, "unknown"))
	member.married_on = _text(data, "married_on")
	return member


## A fully independent copy.
func duplicate_deep() -> CompanionRecord:
	return CompanionRecord.from_dict(to_dict())


## True when the member fell on its last run and sits it out (GU28).
func is_wounded() -> bool:
	return state == STATE_WOUNDED


## True when it is the hero's spouse (DECISIONS MA): paid half (MA4).
func is_spouse() -> bool:
	return not married_on.is_empty()


## True when it earns XP (GU10).
func is_learning() -> bool:
	return growth != GROWTH_HOLDING


## The attribute points it has spent.
func points_spent() -> int:
	return strength + dexterity + intellect + willpower + vitality


## The behaviour of a new member: Follow, Defensive, potions at 35 % (GU21, GU25).
static func default_behaviour() -> Dictionary:
	return {"order": "follow", "stance": "defensive", "potion_pct": 35}


## The record of a new member.
static func default_record() -> Dictionary:
	return {"runs": 0, "kills": 0, "falls": 0, "signed_on": "", "paid_total": 0}


## [param source] as a valid behaviour: the three known keys typed (missing ones from [method default_behaviour],
## the potion threshold clamped to 0..100); extra keys are kept, cleaned.
static func normalized_behaviour(source: Dictionary) -> Dictionary:
	var defaults := default_behaviour()
	var result: Dictionary = PlayerProfile.clean_value(source)
	result["order"] = _text(source, "order", defaults["order"])
	result["stance"] = _text(source, "stance", defaults["stance"])
	result["potion_pct"] = clampi(_number(source, "potion_pct", defaults["potion_pct"]), 0, 100)
	return result


## [param source] as a valid member record: the five known keys typed and clamped (missing ones from
## [method default_record]); extra keys are kept, cleaned.
static func normalized_record(source: Dictionary) -> Dictionary:
	var result: Dictionary = PlayerProfile.clean_value(source)
	result["runs"] = maxi(0, _number(source, "runs", 0))
	result["kills"] = maxi(0, _number(source, "kills", 0))
	result["falls"] = maxi(0, _number(source, "falls", 0))
	result["signed_on"] = _text(source, "signed_on")
	result["paid_total"] = maxi(0, _number(source, "paid_total", 0))
	return result


static func _text(data: Dictionary, key: String, fallback: String = "") -> String:
	var value: Variant = data.get(key, fallback)
	if value is String or value is StringName:
		return str(value)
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
