class_name PetRecord
extends RefCounted
## One kept pet as the save stores it (DECISIONS PE14; ARCHITECTURE §31.3, §31.7): its uid, name and kind id, its level
## and XP, its state and a small record. It lives in [member PlayerProfile.pets]; a run plays the profile's working
## copy, so a pet changes in the stored profile only through a commit, a payday, a run end's report or a release.
##
## Like [method CompanionRecord.from_dict], [method from_dict] never fails: a missing or mistyped key takes its default,
## JSON numbers become ints, counters are clamped, unknown keys are ignored, and a kind id that no longer resolves is
## kept as it is (S1).

## [member state]: the pet can come on the next run.
const READY := &"ready"
## [member state]: the pet ran home hurt and sits out the next dungeon run (PE10).
const WOUNDED := &"wounded"

const _MAX_NUMBER := 1 << 53

## Unique within the profile (PE18).
var uid: String = ""
## Its name (PE17).
var name: String = ""
## Its kind's id (PetSpeciesDef, "pet.rat").
var species_id: String = ""
## Its level, 1 to PetRules.max_level.
var level: int = 1
## XP towards its next level.
var xp: int = 0
## [constant READY] or [constant WOUNDED].
var state: StringName = READY
## [code]{"runs": int, "kills": int, "falls": int, "tamed_on": String, "tamed_in": String}[/code] (PE23).
var record: Dictionary = default_record()


## The JSON object of ARCHITECTURE §31.7, keys in schema order.
func to_dict() -> Dictionary:
	return {
		"uid": uid,
		"name": name,
		"species": species_id,
		"level": level,
		"xp": xp,
		"state": String(state),
		"record": record.duplicate(true),
	}


## A pet read from a §31.7 JSON object (never fails; see the class description).
static func from_dict(data: Dictionary) -> PetRecord:
	var pet := PetRecord.new()
	pet.uid = _text(data, "uid")
	pet.name = _text(data, "name")
	pet.species_id = _text(data, "species")
	pet.level = maxi(1, _number(data, "level", 1))
	pet.xp = maxi(0, _number(data, "xp", 0))
	pet.state = WOUNDED if _text(data, "state") == String(WOUNDED) else READY
	var raw: Variant = data.get("record")
	var source: Dictionary = {}
	if raw is Dictionary:
		source = raw
	pet.record = normalized_record(source)
	return pet


## A fully independent copy.
func duplicate_deep() -> PetRecord:
	return PetRecord.from_dict(to_dict())


## True when it ran home hurt and sits out the next dungeon run (PE10).
func is_wounded() -> bool:
	return state == WOUNDED


## The record of a new pet.
static func default_record() -> Dictionary:
	return {"runs": 0, "kills": 0, "falls": 0, "tamed_on": "", "tamed_in": ""}


## [param source] as a valid pet record: the five known keys typed and clamped (missing ones from
## [method default_record]); extra keys are kept, cleaned.
static func normalized_record(source: Dictionary) -> Dictionary:
	var result: Dictionary = PlayerProfile.clean_value(source)
	result["runs"] = maxi(0, _number(source, "runs", 0))
	result["kills"] = maxi(0, _number(source, "kills", 0))
	result["falls"] = maxi(0, _number(source, "falls", 0))
	result["tamed_on"] = _text(source, "tamed_on")
	result["tamed_in"] = _text(source, "tamed_in")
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
