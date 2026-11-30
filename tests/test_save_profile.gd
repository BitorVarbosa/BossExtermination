extends TestCase
## PlayerProfile and SaveDocument (ARCHITECTURE §12, DECISIONS S1): every field survives a round trip through a
## dictionary and through JSON text (numbers come back as ints), loading tolerates missing and mistyped keys, copies
## are independent, unknown records are kept, and the schema version and migration hook behave.

const Fixtures := preload("res://tests/test_save_fixtures.gd")


func test_profile_round_trip_keeps_every_field() -> void:
	var original := Fixtures.full_profile("Ana")
	var copy := PlayerProfile.from_dict(original.to_dict())
	assert_eq(copy.to_dict(), original.to_dict())
	assert_eq(copy.name, "Ana")
	assert_eq(copy.body_id, "body.elf")
	assert_true(copy.ironman)
	assert_eq(copy.created, "2026-10-22")
	assert_eq(copy.level, 3)
	assert_eq(copy.xp, 42)
	assert_eq(copy.skill_points, 2)
	assert_eq(copy.strength, 4)
	assert_eq(copy.dexterity, 1)
	assert_eq(copy.intellect, 5)
	assert_eq(copy.bag.size(), 2)
	assert_eq(copy.equipment.size(), 2)
	assert_eq(copy.known_skills.size(), 2)
	assert_true(copy.has_visited("dungeon.basicruins#20261022"))
	assert_true(copy.has_visited("dungeon.basicruins#-1734823109@offline"))
	assert_false(copy.has_visited("dungeon.basicruins#20261023"))
	assert_eq(copy.prefs["hotbar"][1], null)
	assert_eq(copy.record["runs"], 7)
	assert_eq(copy.unknown.size(), 1)


func test_json_round_trip_restores_ints() -> void:
	var original := Fixtures.full_profile("Ana")
	var json := JSON.new()
	assert_eq(json.parse(JSON.stringify(original.to_dict())), OK)
	var copy := PlayerProfile.from_dict(json.data)
	assert_eq(copy.to_dict(), original.to_dict())
	assert_eq(typeof(copy.bag[0]["slot"]), TYPE_INT, "bag slot")
	assert_eq(typeof(copy.bag[0]["count"]), TYPE_INT, "bag count")
	assert_eq(typeof(copy.prefs["page"]), TYPE_INT, "a whole number in prefs")
	assert_eq(typeof(copy.record["deaths"]), TYPE_INT, "record counter")
	assert_eq(typeof(copy.unknown[0]["record"]["count"]), TYPE_INT, "unknown record count")


func test_from_dict_gives_defaults_for_an_empty_object() -> void:
	var profile := PlayerProfile.from_dict({})
	assert_eq(profile.name, "")
	assert_eq(profile.body_id, "")
	assert_false(profile.ironman)
	assert_eq(profile.level, 1)
	assert_eq(profile.xp, 0)
	assert_true(profile.bag.is_empty())
	assert_true(profile.equipment.is_empty())
	assert_true(profile.known_skills.is_empty())
	assert_true(profile.visited.is_empty())
	assert_eq(profile.prefs, {})
	assert_eq(profile.record, PlayerProfile.default_record())
	assert_eq(profile.unknown, [])


func test_from_dict_tolerates_mistyped_values() -> void:
	var profile := PlayerProfile.from_dict({
		"name": 5,
		"ironman": "yes",
		"level": "high",
		"xp": -3,
		"skill_points": 1.0e300,
		"bag": "nope",
		"equipment": [1, {"slot": 3}, {"slot": "head", "item": "item.helmet", "extra": [1.0]}],
		"known_skills": ["skill.a", 2, "skill.a", &"skill.b"],
		"visited": "dungeon#1",
		"prefs": [1, 2],
		"record": {"runs": 2.0, "deaths": "x", "last_daily": 20261022, "last_played": 1.7e9},
		"unknown": {"not": "an array"},
	})
	assert_eq(profile.name, "")
	assert_false(profile.ironman)
	assert_eq(profile.level, 1, "a non-number level reads as 1")
	assert_eq(profile.xp, 0, "a negative counter is clamped")
	assert_true(profile.skill_points > 0, "a huge number is clamped, not wrapped")
	assert_true(profile.bag.is_empty())
	assert_eq(profile.equipment.size(), 1, "records without an item id are dropped")
	assert_eq(profile.equipment[0]["slot"], "head")
	assert_eq(profile.equipment[0]["extra"], [1], "extra keys are kept, cleaned")
	assert_eq(profile.known_skills.size(), 2, "duplicate and non-string skill ids are dropped")
	assert_true(profile.visited.is_empty())
	assert_eq(profile.prefs, {})
	assert_eq(profile.record["runs"], 2)
	assert_eq(profile.record["deaths"], 0)
	assert_eq(profile.record["last_daily"], "")
	assert_eq(profile.record["last_played"], 1700000000)
	assert_eq(typeof(profile.record["last_played"]), TYPE_INT, "a JSON number becomes an int")
	assert_eq(profile.unknown, [])


func test_a_long_visited_list_loads_in_linear_time() -> void:
	# The visited list grows by one id per daily and every write copies the document through from_dict: a quadratic
	# duplicate check took about 50 ms for ten profiles of three years each.
	var ids: Array = []
	for i: int in 20000:
		ids.append("dungeon.basicruins#%d" % i)
	ids.append("dungeon.basicruins#7")
	ids.append(&"dungeon.basicruins#20000")
	var started := Time.get_ticks_msec()
	var profile := PlayerProfile.from_dict({"visited": ids, "known_skills": ["a", "b", "a", 3, &"b", "c"]})
	var elapsed := Time.get_ticks_msec() - started
	assert_eq(profile.visited.size(), 20001, "the duplicate is dropped, the StringName is kept")
	assert_eq(profile.visited[7], "dungeon.basicruins#7", "first occurrences keep their place")
	assert_eq(profile.visited.back(), "dungeon.basicruins#20000")
	assert_eq(profile.known_skills, ["a", "b", "c"])
	assert_true(elapsed < 2000, "20001 ids in %d ms (a quadratic check takes many seconds)" % elapsed)


func test_duplicate_deep_is_independent() -> void:
	var original := Fixtures.full_profile("Ana")
	var copy := original.duplicate_deep()
	copy.level = 9
	copy.visited.append("dungeon#x")
	copy.bag[0]["count"] = 99
	copy.prefs["hotbar"][0]["id"] = "skill.other"
	copy.record["runs"] = 100
	copy.unknown[0]["record"]["count"] = 50
	assert_eq(original.level, 3)
	assert_eq(original.visited.size(), 2)
	assert_eq(original.bag[0]["count"], 2)
	assert_eq(original.prefs["hotbar"][0]["id"], "skill.fireball")
	assert_eq(original.record["runs"], 7)
	assert_eq(original.unknown[0]["record"]["count"], 1)


func test_clean_value_matches_what_json_stores() -> void:
	var cleaned: Variant = PlayerProfile.clean_value({
		&"name": &"value",
		"whole": 3.0,
		"fraction": 2.5,
		"infinite": INF,
		"nested": [4.0, {"deep": &"x"}],
		"vector": Vector2(1, 2),
		3: "int key",
	})
	assert_eq(cleaned, {
		"name": "value",
		"whole": 3,
		"fraction": 2.5,
		"infinite": null,
		"nested": [4, {"deep": "x"}],
		"vector": str(Vector2(1, 2)),
		"3": "int key",
	})
	assert_eq(typeof((cleaned as Dictionary)["whole"]), TYPE_INT)


func test_create_and_default_record() -> void:
	var profile := PlayerProfile.create("Bo", "body.human_m", false, "2026-10-23")
	assert_eq(profile.name, "Bo")
	assert_eq(profile.body_id, "body.human_m")
	assert_false(profile.ironman)
	assert_eq(profile.created, "2026-10-23")
	assert_eq(profile.record, {"runs": 0, "deaths": 0, "dailies_completed": 0, "last_daily": "", "last_played": 0})
	assert_eq(PlayerProfile.new().record, PlayerProfile.default_record(), "a new profile starts with the default")
	profile.record["runs"] = 4
	assert_eq(PlayerProfile.new().record["runs"], 0, "every profile gets its own record dictionary")
	assert_eq(profile.to_dict().keys(), ["name", "body", "ironman", "created", "level", "xp", "skill_points",
			"strength", "dexterity", "intellect", "willpower", "vitality", "class", "bag", "equipment", "known_skills",
			"visited", "prefs", "record",
			"gold", "companions", "party_last", "guild", "ledger", "market", "colosseum", "unknown"],
			"schema key order (ARCHITECTURE §12, §20.9, §21.6, §36.8)")


func test_document_round_trip_keeps_profiles_and_stash() -> void:
	var doc := SaveDocument.new()
	doc.profiles.append(Fixtures.full_profile("Ana"))
	doc.profiles.append(PlayerProfile.create("Bo", "body.human_m", false, "2026-10-23"))
	doc.stash.append({"slot": 0, "item": "item.gold", "count": 12})
	doc.stash.append({"slot": 7, "item": "item.sword", "count": 1})
	doc.unknown_stash.append({"slot": 2, "item": "item.removed", "count": 3})
	var json := JSON.new()
	assert_eq(json.parse(JSON.stringify(doc.to_dict())), OK)
	var copy := SaveDocument.from_dict(json.data)
	assert_eq(copy.to_dict(), doc.to_dict())
	assert_eq(copy.version, SaveDocument.CURRENT_VERSION)
	assert_eq(copy.profiles.size(), 2)
	assert_eq(copy.profiles[1].name, "Bo")
	assert_eq(typeof(copy.stash[0]["count"]), TYPE_INT)
	assert_eq(copy.unknown_stash, [{"slot": 2, "item": "item.removed", "count": 3}])


func test_document_tolerates_garbage() -> void:
	var doc := SaveDocument.from_dict({"profiles": [1, "x", {"name": "Ana"}], "stash": [{"count": 3}, 5,
			{"item": "item.gold", "count": 2.0}], "unknown_stash": "x"})
	assert_eq(doc.profiles.size(), 1)
	assert_eq(doc.profiles[0].name, "Ana")
	assert_eq(doc.stash, [{"slot": -1, "item": "item.gold", "count": 2}])
	assert_eq(doc.unknown_stash, [])
	assert_eq(SaveDocument.from_dict({}).to_dict(), SaveDocument.new().to_dict())


func test_version_and_migration_hook() -> void:
	assert_eq(SaveDocument.version_of({}), 1, "missing version")
	assert_eq(SaveDocument.version_of({"version": 1.0}), 1)
	assert_eq(SaveDocument.version_of({"version": "2"}), 1, "a string is not a version")
	assert_eq(SaveDocument.version_of({"version": 0}), 1, "below 1")
	assert_eq(SaveDocument.version_of({"version": 2.5}), 1, "not a whole number")
	assert_eq(SaveDocument.version_of({"version": 3}), 3)
	var current := {"version": SaveDocument.CURRENT_VERSION, "profiles": [{"name": "Ana"}]}
	assert_eq(SaveDocument.migrate(current), current, "the current version: nothing to migrate")
	var data := {"version": 1, "profiles": [{"name": "Ana"}]}
	var migrated := SaveDocument.migrate(data)
	assert_eq(migrated["version"], SaveDocument.CURRENT_VERSION, "version 1 is upgraded (GU30)")
	assert_eq(migrated["profiles"][0]["gold"], 0)
	migrated["profiles"].append({"name": "Bo"})
	assert_eq(data["profiles"].size(), 1, "migrate works on a copy")
	var newer := SaveDocument.from_dict({"version": 4, "profiles": [{"name": "Ana"}]})
	assert_eq(newer.version, SaveDocument.CURRENT_VERSION, "this build always writes its own schema")
	assert_eq(newer.profiles.size(), 1)


func test_find_profile_is_case_insensitive() -> void:
	var doc := SaveDocument.new()
	doc.profiles.append(PlayerProfile.create("Ébano", "", false, ""))
	doc.profiles.append(PlayerProfile.create("Bo", "", false, ""))
	assert_eq(doc.index_of("bo"), 1)
	assert_eq(doc.index_of("ÉBANO"), 0)
	assert_eq(doc.find_profile("BO").name, "Bo")
	assert_null(doc.find_profile("Cy"))
	assert_eq(doc.index_of(""), -1)


func test_document_duplicate_deep_is_independent() -> void:
	var doc := SaveDocument.new()
	doc.profiles.append(Fixtures.full_profile("Ana"))
	doc.stash.append({"slot": 0, "item": "item.gold", "count": 12})
	var copy := doc.duplicate_deep()
	copy.profiles[0].level = 50
	copy.stash[0]["count"] = 1
	copy.profiles.append(PlayerProfile.create("Bo", "", false, ""))
	assert_eq(doc.profiles[0].level, 3)
	assert_eq(doc.stash[0]["count"], 12)
	assert_eq(doc.profiles.size(), 1)
