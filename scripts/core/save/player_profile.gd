class_name PlayerProfile
extends RefCounted
## One saved character, mirroring a profile object of save.json (ARCHITECTURE §12; saving_menus spec §2.1): identity,
## progression, bag and equipment records, learned skills, visited dungeons, preferences and the play record, every
## definition stored by its id. A run plays a duplicate_deep() copy; the stored profile changes only through a commit
## (DECISIONS S3), a prefs save (S8) or a play-record update. Records whose ids no longer resolve stay in
## [member unknown] (S1).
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
## Dungeon ids this profile committed (DungeonId.make): the first-visit gate (DECISIONS S3).
var visited: Array[String] = []
## Preferences saved outside the run commit (DECISIONS S8), e.g.
## [code]{"hotbar": [{"kind": "skill", "id": "skill.fireball"}, null, ...]}[/code]; empty = defaults. Only
## SaveManager.save_prefs changes the stored copy; a run commit keeps it.
var prefs: Dictionary = {}
## Play record: [code]{"runs": int, "deaths": int, "dailies_completed": int, "last_daily": String,
## "last_played": int}[/code] ([code]last_played[/code]: UTC unix seconds of the last finished run, 0 = never played;
## the character list is sorted by it, UI_DESIGN 4.4). Only the play-record update at the end of a run
## (SaveManager.record_run) changes the stored copy; a run commit keeps it.
var record: Dictionary = default_record()
## Proposed addition (schema version 2, DECISIONS GU2): the treasury, the profile's gold as a counter (never a bag
## item). A saved leave banks the run's purse into it; the payday and the Guild's fees spend it.
var gold: int = 0
## Proposed addition (schema version 2, GU4): the guild's roster in roster order, at most GuildConfig.roster_cap.
var companions: Array[CompanionRecord] = []
## Proposed addition (schema version 2, GU19): the uids of the last party, in slot order (party select's preselection).
var party_last: Array[String] = []
## Proposed addition (schema version 2, GU15, GU16): [code]{"date": String (yyyymmdd), "applicants_taken":
## Array[int]}[/code], the day's applicant board as this profile took it; empty = nothing taken yet. Phase 2 adds
## "contracts_paid" (the yyyymmdd of the last daily whose contracts were paid, GU14) and "fees" (the fees and debts
## paid in the Guild since the last run end, which the next ledger entry takes, GU18); each only when set.
var guild: Dictionary = {}
## Proposed addition (schema version 2, GU18, phase 2): ledger entries, the newest last (the last 20 kept).
var ledger: Array[Dictionary] = []
## Addition (DECISIONS MK14, ARCHITECTURE §21.6): the profile's Market (MarketState's keys: the last market date,
## today's purchases, sales and buyback list, the reservations, the ledger's running totals); empty until the first
## Market visit. Absent from older saves, which read it as empty, so the schema version stays 2.
var market: Dictionary = {}
## Addition (DECISIONS CO15, ARCHITECTURE §22.6): the profile's Colosseum record (ColosseumState's keys: the last
## Colosseum date, the bouts won and lost on it, its net, the ledger's running totals); empty until the first bout.
## Absent from older saves, which read it as empty, so the schema version stays 2.
var colosseum: Dictionary = {}
## Addition (DECISIONS AB13, ARCHITECTURE §24.6): the profile's Abyss record (AbyssState's keys: the deepest floor reached,
## the date it was set, the deepest landing whose bounty was paid); empty until the first descent, and written only
## then, so an older profile's JSON is unchanged and the schema version stays 2.
var abyss: Dictionary = {}
## Addition (DECISIONS HL10, ARCHITECTURE §25.6): the guild hall's rooms this profile built, [code]{room id:
## "YYYY-MM-DD"}[/code] (GuildHall); empty until the first room, and written only then, so an older profile's JSON is
## unchanged and the schema version stays 2. The shared vault lives in the save document, not here.
var hall: Dictionary = {}
## Addition (DECISIONS SM13, ARCHITECTURE §26.4): the smith's record, [code]{"scrap": int, "tries": int}[/code]
## (SmithState: the scrap held and the upgrade attempts so far); empty until the first scrap or attempt, and written only
## then. An ironman profile's scrap goes with it.
var smith: Dictionary = {}
## Addition (DECISIONS AC7, AC8, AC11; ARCHITECTURE §28.6): the hero's feats, [code]{"earned": {feat id: "YYYY-MM-DD"},
## "title": feat id}[/code] (Feats); empty until its first feat, and written only then (schema version 5). Only the
## run-end write and wearing a title change the stored copy; a run commit keeps it. An ironman's feats go with it.
var feats: Dictionary = {}
## Addition (DECISIONS PE7, PE14; ARCHITECTURE §31.3): the pets the hero keeps, in tamed order (at most PetRules.keep);
## written only when not empty (schema version 6). An ironman's pets go with it.
var pets: Array[PetRecord] = []
## Addition (DECISIONS PE22): the uid of the pet that came on the last dungeon run ("" = none), party select's
## preselection; written only when set.
var pet_last: String = ""
## Addition (DECISIONS EN8, EN9, EN15; ARCHITECTURE §32.6): the freed prisoners waiting on the Applicants tab as
## grateful applicants, in the order they were freed (at most EncounterRules.grateful_max); member records whose
## [code]record[/code] holds "freed_on" and "freed_in". Written only when not empty (schema version 7).
var grateful: Array[CompanionRecord] = []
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


## Proposed: true when this profile already committed [param dungeon_id] (DECISIONS S3).
func has_visited(dungeon_id: String) -> bool:
	return visited.has(dungeon_id)


## The JSON object of ARCHITECTURE §12, keys in schema order; every value is a fresh copy. "abyss" (§24.6) comes
## before "unknown", only once the profile has descended, then "hall" (§25.6) once it built a room, then "smith" (§26.7)
## once it has scrap or tried an upgrade, then "feats" (§28.8) once it earned a feat.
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
		"visited": visited.duplicate(),
		"prefs": prefs.duplicate(true),
		"record": record.duplicate(true),
		"gold": gold,
		"companions": _companion_dicts(),
		"party_last": party_last.duplicate(),
		"guild": guild.duplicate(true),
		"ledger": ledger.duplicate(true),
		"market": market.duplicate(true),
		"colosseum": colosseum.duplicate(true),
	}
	if not abyss.is_empty():
		out["abyss"] = abyss.duplicate(true)
	if not hall.is_empty():
		out["hall"] = hall.duplicate(true)
	if not smith.is_empty():
		out["smith"] = smith.duplicate(true)
	if not feats.is_empty():
		out["feats"] = feats.duplicate(true)
	if not pets.is_empty():
		var pet_dicts: Array = []
		for kept_pet: PetRecord in pets:
			if kept_pet != null:
				pet_dicts.append(kept_pet.to_dict())
		out["pets"] = pet_dicts
	if not pet_last.is_empty():
		out["pet_last"] = pet_last
	if not grateful.is_empty():
		var grateful_dicts: Array = []
		for waiting: CompanionRecord in grateful:
			if waiting != null:
				grateful_dicts.append(waiting.to_dict())
		out["grateful"] = grateful_dicts
	out["unknown"] = unknown.duplicate(true)
	return out


## A profile read from a §12 JSON object: missing or mistyped keys take their defaults, JSON numbers become ints,
## the level is at least 1 and the counters at least 0, duplicate skill and visited ids and bag or equipment records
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
	profile.visited = _unique_texts(_list(data, "visited"))
	profile.prefs = clean_value(_object(data, "prefs"))
	profile.record = normalized_record(_object(data, "record"))
	profile.gold = maxi(0, _number(data, "gold", 0))
	var uids := {}
	for value: Variant in _list(data, "companions"):
		if value is Dictionary:
			var member := CompanionRecord.from_dict(value)
			if not uids.has(member.uid):
				uids[member.uid] = true
				profile.companions.append(member)
	Marriage.keep_one(profile)
	profile.party_last = _unique_texts(_list(data, "party_last"))
	profile.guild = normalized_guild(_object(data, "guild"))
	for value: Variant in _list(data, "ledger"):
		if value is Dictionary:
			profile.ledger.append(clean_value(value))
	profile.market = MarketState.normalized(_object(data, "market"))
	profile.colosseum = ColosseumState.normalized(_object(data, "colosseum"))
	profile.abyss = AbyssState.normalized(_object(data, "abyss"))
	profile.hall = GuildHall.normalized(_object(data, "hall"))
	profile.smith = SmithState.normalized(_object(data, "smith"))
	profile.feats = Feats.normalized(_object(data, "feats"))
	var pet_uids := {}
	for value: Variant in _list(data, "pets"):
		if value is Dictionary:
			var read_pet := PetRecord.from_dict(value)
			if not read_pet.uid.is_empty() and not pet_uids.has(read_pet.uid):
				pet_uids[read_pet.uid] = true
				profile.pets.append(read_pet)
	profile.pet_last = _text(data, "pet_last", "")
	var grateful_uids := {}
	for value: Variant in _list(data, "grateful"):
		if value is Dictionary:
			var waiting := CompanionRecord.from_dict(value)
			if not waiting.uid.is_empty() and not grateful_uids.has(waiting.uid):
				grateful_uids[waiting.uid] = true
				profile.grateful.append(waiting)
	profile.unknown = clean_value(_list(data, "unknown"))
	return profile


## A fully independent copy (the run's working copy).
func duplicate_deep() -> PlayerProfile:
	return PlayerProfile.from_dict(to_dict())


## Proposed addition: the roster member whose uid is [param uid], or null.
func companion(uid: String) -> CompanionRecord:
	for member: CompanionRecord in companions:
		if member != null and member.uid == uid:
			return member
	return null


## Addition (DECISIONS PE14): the kept pet whose uid is [param uid], or null.
func pet(uid: String) -> PetRecord:
	if uid.is_empty():
		return null
	for kept: PetRecord in pets:
		if kept != null and kept.uid == uid:
			return kept
	return null


## Addition (DECISIONS EN9): the grateful applicant whose uid is [param uid], or null.
func grateful_record(uid: String) -> CompanionRecord:
	if uid.is_empty():
		return null
	for waiting: CompanionRecord in grateful:
		if waiting != null and waiting.uid == uid:
			return waiting
	return null


## Proposed addition: [param source] as a valid guild day: empty when it names no day and took nothing, else
## [code]{"date": String, "applicants_taken": Array[int]}[/code] (non-negative whole numbers, first occurrences only),
## then "contracts_paid" (a non-empty String) and "fees" (above 0) when they are set (phase 2), and "divorces" (above
## 0: the hero's divorces, DECISIONS MA9) and "rewards" (above 0: the Library's claimed gold waiting for the next ledger
## entry, DECISIONS BC19).
static func normalized_guild(source: Dictionary) -> Dictionary:
	if source.is_empty():
		return {}
	var taken: Array = []
	for value: Variant in _list(source, "applicants_taken"):
		if (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value)):
			var index := int(value)
			if index >= 0 and not taken.has(index):
				taken.append(index)
	var out := {"date": _text(source, "date", ""), "applicants_taken": taken}
	var paid := _text(source, "contracts_paid", "")
	if not paid.is_empty():
		out["contracts_paid"] = paid
	var fees := _number(source, "fees", 0)
	if fees > 0:
		out["fees"] = fees
	var divorces := _number(source, "divorces", 0)
	if divorces > 0:
		out["divorces"] = divorces
	var rewards := _number(source, "rewards", 0)
	if rewards > 0:
		out["rewards"] = rewards
	return out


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
## [code]"item"[/code] as a String, other keys kept (SaveDocument reads stash records with it).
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


func _companion_dicts() -> Array:
	var out: Array = []
	for member: CompanionRecord in companions:
		if member != null:
			out.append(member.to_dict())
	return out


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
## linear: the visited list grows by one id per daily, and every write copies the whole document through here.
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
