class_name SaveDocument
extends RefCounted
## The whole save.json in memory (ARCHITECTURE §12, DECISIONS S1): the schema version, every profile in insertion
## order, the shared stash records and the stash records whose ids no longer resolve (kept and written back). One
## document holds everything, so a run commit writes profile and stash together in one atomic file write.
##
## Schema versions: [constant CURRENT_VERSION] is written; [method migrate] upgrades older data one version at a time
## (Unity wrote a version and never read it, saving_menus spec Q24). A missing or invalid version counts as 1, the
## first Godot schema.

## Proposed: the schema version written by this build. Version 2 (DECISIONS GU30, ARCHITECTURE §20.9) adds the
## treasury and the guild to every profile. Version 3 (DECISIONS SM13, ARCHITECTURE §26.7) lets every item record hold
## a rolled item's "props" and "plus" and every profile its "smith"; an older build then keeps a copy of the file
## before it writes, because its writes would drop the properties. Version 4 (DECISIONS BC12, ARCHITECTURE §27.7) adds
## the save's books, "codex"; an older build keeps a copy for the same reason. Version 5 (DECISIONS AC11,
## ARCHITECTURE §28.8) adds every profile's "feats"; an older build keeps a copy for the same reason.
## Version 6 (DECISIONS PE14, ARCHITECTURE §31.7) adds every profile's "pets" and "pet_last"; an older build keeps a
## copy for the same reason. Version 7 (DECISIONS EN15, ARCHITECTURE §32.8) adds every profile's "grateful"; an older
## build keeps a copy for the same reason. Version 8 (DECISIONS GY7, ARCHITECTURE §34.6) adds the save's
## "graveyard"; an older build keeps a copy for the same reason. Version 9 (DECISIONS CU28, ARCHITECTURE §35.8) lets
## a claim of the books record its "pages"; an older build keeps a copy for the same reason. Version 10 (DECISIONS
## AT21, ARCHITECTURE §36.8) adds the five attributes' "willpower" and "vitality" to every profile and member and the
## profile's "class", and refunds the heroes' points; an older build keeps a copy for the same reason. Version 11
## (milestone 22 step 4, DECISIONS LV32, ARCHITECTURE §41.8) lets every item record hold its quality "q" (absent =
## Basic); an older build keeps a copy for the same reason (its writes would drop the qualities).
const CURRENT_VERSION := 11
## Proposed addition: the stable id of the gold item, the one id the migration to version 2 needs (gold stacks of a
## version-1 bag are banked into the treasury, GU2). Saves store ids, so the content's id is the save's id.
const GOLD_ITEM_ID := "item.gold"
## Addition (DECISIONS AT19, AT21): the stable id of the Adventurer class, every pre-milestone-17 hero's class (the
## migration to version 10 writes it; the class itself is content of milestone 17's step 3).
const ADVENTURER_CLASS_ID := "class.adventurer"
## Addition (DECISIONS AT21): the prefs key of the one-time notice of the migration to version 10: false once
## migrated, true after the first run logged "Attributes changed: ..." (RunSession.ATTRIBUTES_NOTICE); a profile made
## at version 10 has no such key and never sees it.
const ATTRIBUTES_SEEN_PREF := "attributes_v10_seen"
## Addition (DECISIONS LV11; ARCHITECTURE §41.5; UI_DESIGN 34.5): the prefs key of the exit door's one-time hint on a
## hero's first daily: absent until its first daily starts, then true (RunSession.exit_hint_due); no schema field.
const EXIT_HINT_PREF := "exit_hint_seen"

## Schema version of the loaded data (migrated to [constant CURRENT_VERSION] on load).
var version: int = CURRENT_VERSION
## Every profile, in insertion order (the menu's order).
var profiles: Array[PlayerProfile] = []
## The shared stash: [code]{"slot": int, "item": String, "count": int}[/code] records (DECISIONS G24).
var stash: Array[Dictionary] = []
## Stash records whose ids did not resolve, written back unchanged (DECISIONS S1). They are never handed to a run.
var unknown_stash: Array = []
## Addition (DECISIONS HL7, HL10; ARCHITECTURE §25.6): the guild hall's shared rooms (the vault), [code]{room id:
## {"by": name, "on": "YYYY-MM-DD"}}[/code] (GuildHall); they belong to the save like the stash, so a deleted profile
## never takes them away. Empty until the vault is built, and written only then.
var hall_shared: Dictionary = {}
## Addition (DECISIONS BC2, BC12; ARCHITECTURE §27.7): the save's three books (Codex), shared by every profile like the
## stash. Empty until a page opens, and written only then.
var codex: Dictionary = {}
## Addition (DECISIONS GY4, GY7; ARCHITECTURE §34.4): the stones of the ironman heroes who ended for good (Graveyard),
## oldest first, kept outside the profiles because a burial deletes its profile. Empty until the first, written only then.
var graveyard: Array[Dictionary] = []


## Proposed: the JSON object of ARCHITECTURE §12.
func to_dict() -> Dictionary:
	var profile_dicts: Array = []
	for profile: PlayerProfile in profiles:
		if profile != null:
			profile_dicts.append(profile.to_dict())
	var out := {
		"version": version,
		"profiles": profile_dicts,
		"stash": stash.duplicate(true),
		"unknown_stash": unknown_stash.duplicate(true),
	}
	if not hall_shared.is_empty():
		out["hall_shared"] = hall_shared.duplicate(true)
	if not codex.is_empty():
		out["codex"] = codex.duplicate(true)
	if not graveyard.is_empty():
		out["graveyard"] = graveyard.duplicate(true)
	return out


## Proposed: a document read from a §12 JSON object (after [method migrate]); missing or mistyped parts take their
## defaults, and stash records without an item id (nothing to keep) are dropped. The result is always at
## [constant CURRENT_VERSION]: data from a newer schema is read best effort, and SaveService keeps a copy of such a
## file before this build overwrites it.
static func from_dict(data: Dictionary) -> SaveDocument:
	var doc := SaveDocument.new()
	var migrated := migrate(data)
	var raw_profiles: Variant = migrated.get("profiles")
	if raw_profiles is Array:
		for value: Variant in (raw_profiles as Array):
			if value is Dictionary:
				doc.profiles.append(PlayerProfile.from_dict(value))
	var raw_stash: Variant = migrated.get("stash")
	if raw_stash is Array:
		for value: Variant in (raw_stash as Array):
			if value is Dictionary:
				var entry := PlayerProfile.item_record(value)
				if not str(entry["item"]).is_empty():
					doc.stash.append(entry)
	var raw_unknown: Variant = migrated.get("unknown_stash")
	if raw_unknown is Array:
		doc.unknown_stash = PlayerProfile.clean_value(raw_unknown)
	var raw_shared: Variant = migrated.get("hall_shared")
	if raw_shared is Dictionary:
		doc.hall_shared = GuildHall.normalized_shared(raw_shared)
	var raw_codex: Variant = migrated.get("codex")
	if raw_codex is Dictionary:
		doc.codex = Codex.normalized(raw_codex)
	doc.graveyard = Graveyard.normalized(migrated.get("graveyard"))
	return doc


## Proposed: the migration hook (DECISIONS S1): a copy of [param data] upgraded one schema version at a time to
## [constant CURRENT_VERSION]. Data from a newer schema is returned as it is (best effort).
static func migrate(data: Dictionary) -> Dictionary:
	var result := data.duplicate(true)
	var from_version := version_of(result)
	while from_version < CURRENT_VERSION:
		result = _upgrade(result, from_version)
		from_version += 1
		result["version"] = from_version
	return result


## Proposed: the schema version of save data: its integer [code]"version"[/code], or 1 when the key is missing or not
## a positive whole number.
static func version_of(data: Dictionary) -> int:
	var value: Variant = data.get("version")
	if value is int or value is float:
		var number: float = value
		if is_finite(number) and number >= 1.0 and number == floorf(number) and number < 1e9:
			return int(number)
	return 1


## Proposed: the profile named [param profile_name], or null. Case-insensitive: names are unique case-insensitively
## (DECISIONS S2), so an exact name always finds its own profile.
func find_profile(profile_name: String) -> PlayerProfile:
	var index := index_of(profile_name)
	return profiles[index] if index >= 0 else null


## Proposed: the position of the profile named [param profile_name] (case-insensitive) in [member profiles], or -1.
func index_of(profile_name: String) -> int:
	for i: int in profiles.size():
		var profile := profiles[i]
		if profile != null and profile.name.nocasecmp_to(profile_name) == 0:
			return i
	return -1


## Proposed: a fully independent copy (SaveService changes a copy and keeps it only after a successful write).
func duplicate_deep() -> SaveDocument:
	return SaveDocument.from_dict(to_dict())


## One migration step from schema [param from_version] to the next; a future schema adds a [code]match[/code] branch
## here and bumps [constant CURRENT_VERSION].
static func _upgrade(data: Dictionary, from_version: int) -> Dictionary:
	match from_version:
		1:
			return _upgrade_1_to_2(data)
		2:
			return _upgrade_2_to_3(data)
		3:
			return _upgrade_3_to_4(data)
		4:
			return _upgrade_4_to_5(data)
		5:
			return _upgrade_5_to_6(data)
		6:
			return _upgrade_6_to_7(data)
		7:
			return _upgrade_7_to_8(data)
		8:
			return _upgrade_8_to_9(data)
		9:
			return _upgrade_9_to_10(data)
		10:
			return _upgrade_10_to_11(data)
	push_warning("SaveDocument: no migration step from schema version %d; the data is read as it is." % from_version)
	return data


# Version 1 -> 2 (DECISIONS GU2, GU30): every profile object gains the treasury and the guild keys, empty, and its
# bag's gold stacks are summed into "gold" and removed (the other stacks keep their slots). The shared stash keeps its
# gold: it stays an item until a profile takes it out. Keys a profile already has are kept.
static func _upgrade_1_to_2(data: Dictionary) -> Dictionary:
	var raw_profiles: Variant = data.get("profiles")
	if not (raw_profiles is Array):
		return data
	for value: Variant in (raw_profiles as Array):
		if not (value is Dictionary):
			continue
		var profile: Dictionary = value
		var banked := 0
		var raw_bag: Variant = profile.get("bag")
		if raw_bag is Array:
			var kept: Array = []
			for entry: Variant in (raw_bag as Array):
				if entry is Dictionary and str((entry as Dictionary).get("item", "")) == GOLD_ITEM_ID:
					banked += maxi(0, PlayerProfile.item_record(entry)["count"])
				else:
					kept.append(entry)
			profile["bag"] = kept
		var existing: Variant = profile.get("gold", 0)
		var start := int(existing) if (existing is int or existing is float) and is_finite(float(existing)) else 0
		profile["gold"] = maxi(0, start) + banked
		for key: String in ["companions", "party_last", "ledger"]:
			if not profile.has(key):
				profile[key] = []
		if not profile.has("guild"):
			profile["guild"] = {}
	return data


# Version 2 -> 3 (DECISIONS SM13): no data changes. A version-2 item record has no "props" and no "plus", so it reads
# as the plain item it was; the profiles have no "smith" yet, which reads as empty.
static func _upgrade_2_to_3(data: Dictionary) -> Dictionary:
	return data


# Version 3 -> 4 (DECISIONS BC12): no data changes. A version-3 save has no "codex": its books are empty.
static func _upgrade_3_to_4(data: Dictionary) -> Dictionary:
	return data


# Version 4 -> 5 (DECISIONS AC11): no data changes. A version-4 profile has no "feats": it has earned none.
static func _upgrade_4_to_5(data: Dictionary) -> Dictionary:
	return data


# Version 5 -> 6 (DECISIONS PE14): no data changes. A version-5 profile has no "pets" and no "pet_last": it keeps no
# pet.
static func _upgrade_5_to_6(data: Dictionary) -> Dictionary:
	return data


# Version 6 -> 7 (DECISIONS EN15): no data changes. A version-6 profile has no "grateful": no prisoner waits for it.
static func _upgrade_6_to_7(data: Dictionary) -> Dictionary:
	return data


# Version 7 -> 8 (DECISIONS GY7): no data changes. A version-7 save has no "graveyard": no stone stands yet.
static func _upgrade_7_to_8(data: Dictionary) -> Dictionary:
	return data


# Version 8 -> 9 (DECISIONS CU28): no data changes. A version-8 claim has no "pages": it paid its chapter's page count
# of milestone 8, which Codex.paid_pages reads from LibraryRules.claimed_pages_v8.
static func _upgrade_8_to_9(data: Dictionary) -> Dictionary:
	return data


# Version 9 -> 10 (DECISIONS AT21): every profile gains "willpower" 0, "vitality" 0 and "class" "class.adventurer"
# (the class of every hero made before milestone 17, AT19); its "strength", "dexterity" and "intellect" are added to
# "skill_points" and set to 0, and it gains (level - 1) more points (two a level instead of one), with its prefs'
# ATTRIBUTES_SEEN_PREF false so its first run logs the refund once. Every member record (the roster and the grateful)
# gains "willpower" 0 and "vitality" 0; its points are re-spread by its focus when the save is loaded
# (PointAllocator.reset_if_off, SaveService). Keys a record already has are kept.
static func _upgrade_9_to_10(data: Dictionary) -> Dictionary:
	var raw_profiles: Variant = data.get("profiles")
	if not (raw_profiles is Array):
		return data
	for value: Variant in (raw_profiles as Array):
		if not (value is Dictionary):
			continue
		var profile: Dictionary = value
		var refund := 0
		for key: String in ["strength", "dexterity", "intellect"]:
			refund += _count_of(profile, key)
			profile[key] = 0
		var level := maxi(1, _count_of(profile, "level"))
		profile["skill_points"] = _count_of(profile, "skill_points") + refund + (level - 1)
		for key: String in ["willpower", "vitality"]:
			if not profile.has(key):
				profile[key] = 0
		if not profile.has("class"):
			profile["class"] = ADVENTURER_CLASS_ID
		var prefs: Variant = profile.get("prefs")
		if not (prefs is Dictionary):
			prefs = {}
			profile["prefs"] = prefs
		(prefs as Dictionary)[ATTRIBUTES_SEEN_PREF] = false
		for list_key: String in ["companions", "grateful"]:
			var raw_members: Variant = profile.get(list_key)
			if not (raw_members is Array):
				continue
			for member: Variant in (raw_members as Array):
				if member is Dictionary:
					for key: String in ["willpower", "vitality"]:
						if not (member as Dictionary).has(key):
							(member as Dictionary)[key] = 0
	return data

# Version 10 -> 11 (milestone 22 step 4, DECISIONS LV32): no data changes. A version-10 item record has no "q": every
# item owned today is Basic and keeps its rarity, properties and smith level (whose bonus is now a percent, LV19);
# heroes keep their levels and points, pets their levels.
static func _upgrade_10_to_11(data: Dictionary) -> Dictionary:
	return data


# A whole number of [param data] at [param key], at least 0 (JSON numbers are floats; anything else is 0).
static func _count_of(data: Dictionary, key: String) -> int:
	var value: Variant = data.get(key, 0)
	if (value is int or value is float) and is_finite(float(value)):
		return maxi(0, int(value))
	return 0
