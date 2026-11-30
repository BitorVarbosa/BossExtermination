extends TestCase
## The hero's feats in the save (roadmap milestone 9, slice 1; DECISIONS AC3, AC7, AC8, AC10, AC11, AC17, AC18;
## ARCHITECTURE §28.3, §28.4, §28.6): the twenty feats as content; Feats (normalizing, granting and the first title
## worn, wearing and its refusals, the full name, unknown ids kept); schema version 5 (a version-4 save loads without
## feats); the run-end write granting a run's feats (every end, bouts, never a deleted or unknown profile); the commit
## keeping them; wearing a title in one write, refused during a run.

## The save fixtures (a loaded service over a memory store, the fixed clock).
const Fixtures := preload("res://tests/test_save_fixtures.gd")

var _store: MemoryFileStore
var _service: SaveService


func after_each() -> void:
	_service = null
	_store = null


func _rules() -> FeatRules:
	return DB.config.feats


func _stored(profile: PlayerProfile) -> void:
	_store = MemoryFileStore.new()
	_service = Fixtures.service(_store)
	_service.def_resolver = DB.get_def
	assert_eq(_service.create_profile(profile), "")


func _aria() -> PlayerProfile:
	var profile := RunFixture.kit_profile()
	profile.name = "Aria"
	return profile


func _record_run(end: Enums.RunEnd, feats: PackedStringArray, bout: bool = false, who: String = "Aria") -> String:
	return _service.record_run(who, end, false, "", -1, bout, {}, "2026-11-23", feats, _rules())


# --- the rules -----------------------------------------------------------------------------------------------------


func test_the_rules_hold_twenty_feats_in_four_chapters() -> void:
	var rules := _rules()
	assert_not_null(rules, "GameConfig.feats is set")
	assert_eq(rules.id, FeatRules.ID)
	assert_eq(rules.feats.size(), 20)
	var ids := PackedStringArray()
	for def: FeatDef in rules.feats:
		ids.append(String(def.id))
		assert_not_null(def.icon, "%s has an icon" % def.id)
		assert_true(def.title.begins_with("the "), "%s's title reads after a name" % def.id)
		assert_false(def.description.is_empty())
		assert_false(def.detail.is_empty())
		assert_eq(DB.get_def(def.id), def, "registered by its id")
	assert_eq(ids, PackedStringArray(["feat.survivor", "feat.thread", "feat.untouched", "feat.swift", "feat.rich",
		"feat.gentle", "feat.hands_off", "feat.storm", "feat.thorough", "feat.dragonslayer", "feat.gladiator",
		"feat.champion", "feat.undefeated", "feat.deep", "feat.abyssal", "feat.fortunate", "feat.captain",
		"feat.veteran", "feat.ironclad", "feat.devoted"]), "AC3's order")
	var chapters := rules.chapters()
	assert_eq(chapters.size(), 4)
	var names := PackedStringArray()
	for chapter: Dictionary in chapters:
		names.append(chapter["name"])
		assert_eq((chapter["feats"] as Array).size(), 5)
	assert_eq(names, PackedStringArray(["Survival", "Battle", "Arena and Abyss", "Renown"]))
	assert_eq(rules.abyss_escape_floor, 5)
	assert_eq(rules.feat(&"feat.thread").title, "the Lucky")
	assert_eq(rules.feat(&"feat.hands_off").title, "the Commander")
	assert_eq(rules.feat(&"feat.dragonslayer").enemy.id, &"enemy.icedragon")
	assert_true(rules.feat(&"feat.champion").clean_only)
	assert_eq(rules.feat(&"feat.champion").amount, Enums.BoutTier.CHAMPION)
	assert_true(rules.feat(&"feat.ironclad").ironman_only)
	assert_eq(rules.feat(&"feat.fortunate").amount, Enums.Rarity.EPIC)
	assert_null(rules.feat(&"feat.nope"))


func test_which_feats_are_checked_in_the_dungeon() -> void:
	var live := PackedStringArray()
	for def: FeatDef in _rules().feats:
		if def.is_live():
			live.append(String(def.id))
	assert_eq(live, PackedStringArray(["feat.gentle", "feat.hands_off", "feat.storm", "feat.dragonslayer",
		"feat.deep", "feat.abyssal", "feat.fortunate"]), "AC4: the dungeon's; the rest at the run's end")


# --- Feats ---------------------------------------------------------------------------------------------------------


func test_normalized_keeps_unknown_ids_and_drops_a_title_not_earned() -> void:
	assert_eq(Feats.normalized({}), {})
	var raw := {"earned": {"feat.storm": "2026-11-20", "feat.gone": "2026-11-01", "": "x", "feat.odd": 7},
		"title": "feat.thread", "extra": 1}
	var out := Feats.normalized(raw)
	assert_eq(out, {"earned": {"feat.storm": "2026-11-20", "feat.gone": "2026-11-01", "feat.odd": ""}},
		"unknown ids kept (S1), a title not earned dropped")
	assert_eq(Feats.normalized({"earned": {"feat.storm": "d"}, "title": "feat.storm"})["title"], "feat.storm")
	assert_eq(Feats.count(out, _rules()), 1, "unknown ids count for nothing")
	assert_true(Feats.has(out, "feat.gone"))
	assert_eq(Feats.earned_on(out, "feat.storm"), "2026-11-20")


func test_granting_dates_new_feats_and_wears_the_first_when_none_is_worn() -> void:
	var granted := Feats.grant({}, PackedStringArray(["feat.storm", "feat.survivor"]), "2026-11-23", _rules())
	assert_eq(granted, {"earned": {"feat.storm": "2026-11-23", "feat.survivor": "2026-11-23"}, "title": "feat.storm"},
		"the first earned is worn (AC8)")
	var again := Feats.grant(granted, PackedStringArray(["feat.storm", "feat.thread"]), "2026-11-24", _rules())
	assert_eq(again["earned"]["feat.storm"], "2026-11-23", "earned once (AC5)")
	assert_eq(again["earned"]["feat.thread"], "2026-11-24")
	assert_eq(again["title"], "feat.storm", "a worn title stays")
	var unknown_worn := {"earned": {"feat.gone": "2026-11-01"}, "title": "feat.gone"}
	assert_eq(Feats.grant(unknown_worn, PackedStringArray(["feat.deep"]), "d", _rules())["title"], "feat.deep",
		"a worn unknown title counts as none")
	assert_eq(Feats.grant(granted, PackedStringArray(), "d", _rules()), granted, "nothing new, nothing changed")
	assert_eq(Feats.title_after({}, PackedStringArray(["feat.thread"]), _rules()), "the Lucky", "AC10")
	assert_eq(Feats.title_after(granted, PackedStringArray(["feat.thread"]), _rules()), "the Storm")
	assert_eq(Feats.title_after({}, PackedStringArray(), _rules()), "")


func test_wearing_a_title_and_its_refusals() -> void:
	var aria := _aria()
	assert_eq(Feats.full_name(aria, _rules()), "Aria", "no title, the name alone")
	assert_eq(Feats.wear(null, "feat.storm", _rules()), Feats.NO_PROFILE_REASON)
	assert_eq(Feats.wear(aria, "feat.storm", null), Feats.NO_FEATS_REASON)
	assert_eq(Feats.wear(aria, "feat.storm", _rules()), Feats.NOT_EARNED_REASON)
	assert_eq(Feats.wear(aria, "feat.nope", _rules()), Feats.UNKNOWN_FEAT_REASON)
	assert_eq(aria.feats, {}, "nothing changed on a refusal")
	aria.feats = Feats.grant({}, PackedStringArray(["feat.storm", "feat.thread"]), "2026-11-23", _rules())
	assert_eq(Feats.full_name(aria, _rules()), "Aria the Storm")
	assert_eq(Feats.wear(aria, "feat.thread", _rules()), "")
	assert_eq(Feats.title_text(aria.feats, _rules()), "the Lucky")
	assert_eq(Feats.full_name(aria, _rules()), "Aria the Lucky", "AC9")
	assert_eq(Feats.wear(aria, "", _rules()), "", "taking it off")
	assert_eq(Feats.title_id(aria.feats), "")
	assert_false(aria.feats.has(Feats.KEY_TITLE))
	assert_eq(Feats.full_name(aria, _rules()), "Aria")
	assert_eq(Feats.join_name("Borin", "the Ironclad"), "Borin the Ironclad")


# --- the save ------------------------------------------------------------------------------------------------------


func test_a_version_4_save_loads_without_feats_and_is_written_as_5() -> void:
	assert_true(SaveDocument.CURRENT_VERSION >= 5, "version 5 added the feats (AC11)")
	var data := {"version": 4, "profiles": [{"name": "Ana", "level": 3}], "stash": [], "unknown_stash": []}
	var migrated := SaveDocument.migrate(data.duplicate(true))
	assert_eq(migrated["version"], SaveDocument.CURRENT_VERSION)
	var ana: Dictionary = migrated["profiles"][0]
	assert_eq([ana["name"], ana["level"], ana.has("feats")], ["Ana", 3, false],
			"no feats added (version 10 adds only its attribute keys, DECISIONS AT21)")
	var doc := SaveDocument.from_dict(data)
	assert_eq(doc.profiles[0].feats, {})
	assert_false((doc.to_dict()["profiles"][0] as Dictionary).has("feats"), "no feats, no key")
	doc.profiles[0].feats = {"earned": {"feat.storm": "2026-11-20", "feat.gone": "2026-11-01"}, "title": "feat.storm"}
	var again := SaveDocument.from_dict(doc.to_dict())
	assert_eq(again.version, SaveDocument.CURRENT_VERSION)
	assert_eq(again.profiles[0].feats, doc.profiles[0].feats, "the feats round-trip, unknown ids kept")
	assert_eq(doc.duplicate_deep().profiles[0].feats, doc.profiles[0].feats)
	var keys := (doc.to_dict()["profiles"][0] as Dictionary).keys()
	assert_eq(keys.find("feats"), keys.find("unknown") - 1, "just before unknown (after smith when it is there)")


func test_the_run_end_write_grants_the_feats_with_the_play_record() -> void:
	_stored(_aria())
	assert_eq(_record_run(Enums.RunEnd.DIED, PackedStringArray(["feat.storm"])), "", "kept whatever the end (AC7)")
	var reloaded := Fixtures.service(_store).get_profile("Aria")
	assert_eq(reloaded.record["deaths"], 1, "in the play record's write")
	assert_eq(reloaded.feats, {"earned": {"feat.storm": "2026-11-23"}, "title": "feat.storm"})
	assert_eq(_record_run(Enums.RunEnd.LEFT_UNSAVED, PackedStringArray(["feat.storm", "feat.survivor"])), "")
	reloaded = Fixtures.service(_store).get_profile("Aria")
	assert_eq(Feats.earned(reloaded.feats).size(), 2)
	assert_eq(Feats.title_id(reloaded.feats), "feat.storm", "the worn title stays")
	assert_eq(Fixtures.stored_json(_store, SaveService.SAVE_KEY).get("version"), SaveDocument.CURRENT_VERSION)


func test_a_bout_grants_its_feats_and_a_deleted_or_unknown_profile_nothing() -> void:
	_stored(_aria())
	assert_eq(_record_run(Enums.RunEnd.WON, PackedStringArray(["feat.gladiator"]), true), "")
	var reloaded := Fixtures.service(_store).get_profile("Aria")
	assert_true(Feats.has(reloaded.feats, "feat.gladiator"), "a bout grants its feats")
	assert_eq(reloaded.record["runs"], 0, "a bout is no run (CO18)")
	var before := _store.read_text(SaveService.SAVE_KEY)
	assert_eq(_record_run(Enums.RunEnd.DIED, PackedStringArray(["feat.storm"]), false, "Gone"), "")
	assert_eq(_store.read_text(SaveService.SAVE_KEY), before, "nothing to grant them to")


func test_a_commit_keeps_the_stored_feats() -> void:
	_stored(_aria())
	assert_eq(_record_run(Enums.RunEnd.DIED, PackedStringArray(["feat.storm"])), "")
	var working := _service.get_profile("Aria").duplicate_deep()
	working.feats = {}
	working.gold = 77
	assert_eq(_service.commit_run(working, []), "")
	var reloaded := Fixtures.service(_store).get_profile("Aria")
	assert_eq(reloaded.gold, 77, "the commit wrote the run")
	assert_true(Feats.has(reloaded.feats, "feat.storm"), "and kept the feats (AC11)")


func test_wearing_a_title_is_one_write_and_refused_during_a_run() -> void:
	_stored(_aria())
	assert_eq(_record_run(Enums.RunEnd.DIED, PackedStringArray(["feat.storm", "feat.thread"])), "")
	assert_eq(_service.wear_title("Nobody", "feat.thread", _rules()), Feats.NO_PROFILE_REASON)
	assert_eq(_service.wear_title("Aria", "feat.deep", _rules()), Feats.NOT_EARNED_REASON)
	assert_eq(_service.begin_run_marker("Aria", false, "random:1"), "")
	assert_eq(_service.wear_title("Aria", "feat.thread", _rules()), SaveService.IN_RUN_REASON)
	_service.end_run_marker()
	assert_eq(_service.wear_title("Aria", "feat.thread", _rules()), "")
	assert_eq(Feats.title_id(Fixtures.service(_store).get_profile("Aria").feats), "feat.thread")
	assert_eq(_service.wear_title("Aria", "", _rules()), "")
	assert_eq(Feats.title_id(Fixtures.service(_store).get_profile("Aria").feats), "", "taken off")
