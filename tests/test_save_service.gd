extends TestCase
## SaveService over a MemoryFileStore (ARCHITECTURE §12; DECISIONS S1, S2, S3, S8): profile create / rename / delete
## with the name rules, the run commit (one atomic write, candidate semantics), prefs, the play record, and the
## unknown-id safety net. Every change must survive a reload by a fresh service, and every failure must leave memory
## and disk unchanged (saving_menus spec §8.2 items 1-7).

const Fixtures := preload("res://tests/test_save_fixtures.gd")

var store: MemoryFileStore
var service: SaveService


func before_each() -> void:
	store = MemoryFileStore.new()
	service = Fixtures.service(store)


## A fresh service over the same store: what the next launch would load.
func _reloaded() -> SaveService:
	return Fixtures.service(store)


func _create(profile_name: String, ironman: bool = false) -> String:
	return service.create_profile(PlayerProfile.create(profile_name, "body.test_a", ironman, "2026-10-22"))


func test_an_empty_store_loads_an_empty_document_quietly() -> void:
	assert_eq(service.last_load_warning(), "")
	assert_true(service.profiles().is_empty())
	assert_true(service.stash_records().is_empty())
	assert_true(store.files.is_empty(), "loading writes nothing")


func test_create_persists_across_reload() -> void:
	assert_eq(_create("Alice"), "")
	assert_eq(_create("Bob", true), "")
	var loaded := _reloaded()
	assert_eq(loaded.profiles().size(), 2)
	assert_eq(loaded.profiles()[0].name, "Alice")
	assert_eq(loaded.profiles()[1].name, "Bob")
	assert_true(loaded.get_profile("Bob").ironman)
	assert_eq(loaded.get_profile("alice").name, "Alice", "lookups ignore letter case")
	assert_true(store.exists(SaveService.SAVE_KEY))
	assert_false(store.exists(SaveService.SAVE_KEY + FileStore.TMP_SUFFIX))


func test_create_stores_a_trimmed_copy() -> void:
	var profile := PlayerProfile.create("  Alice \t", "body.test_a", false, "2026-10-22")
	assert_eq(service.create_profile(profile), "")
	profile.level = 40
	assert_eq(service.get_profile("Alice").name, "Alice")
	assert_eq(service.get_profile("Alice").level, 1, "the service keeps its own copy")


func test_name_rules() -> void:
	assert_eq(_create("Alice"), "")
	assert_ne(service.check_name(""), "", "empty")
	assert_ne(service.check_name("   \t\n"), "", "only whitespace")
	assert_eq(service.check_name("A"), "", "one character")
	assert_eq(service.check_name("12345678901234567890"), "", "twenty characters")
	assert_ne(service.check_name("123456789012345678901"), "", "twenty-one characters")
	assert_eq(service.check_name("  12345678901234567890  "), "", "trimmed before counting")
	assert_ne(service.check_name("Al\u0007ex"), "", "a control character")
	assert_ne(service.check_name("Al\nex"), "", "an inner line break")
	assert_ne(service.check_name("alice"), "", "duplicate, other case")
	assert_ne(service.check_name(" ALICE "), "", "duplicate after trimming")
	assert_eq(service.check_name("alice", "Alice"), "", "a profile may keep its own name")
	assert_eq(service.check_name("Bob"), "")
	assert_eq(service.check_name("<b>Bob</b> #1 'x'"), "", "names are plain text: anything printable is fine")


func test_name_rules_use_unicode_trimming_and_refuse_invisible_characters() -> void:
	var nbsp := String.chr(0xA0)
	var ideographic := String.chr(0x3000)
	var em_space := String.chr(0x2003)
	assert_eq(_create("Alice"), "")
	assert_ne(service.check_name(nbsp + ideographic + em_space), "", "only Unicode spaces is blank")
	assert_eq(SaveService.trim_name(nbsp + " Ana" + ideographic + "\t"), "Ana")
	assert_eq(SaveService.trim_name("Ana Bo"), "Ana Bo", "inner spaces stay")
	assert_eq(SaveService.trim_name(""), "")
	assert_eq(service.check_name(nbsp + "12345678901234567890" + nbsp), "", "twenty characters once trimmed")
	assert_ne(service.check_name("Al" + String.chr(0x200B) + "ice"), "",
			"a zero-width space would make a look-alike of Alice")
	assert_ne(service.check_name("Bo" + String.chr(0x202E) + "b"), "", "a bidirectional override")
	assert_ne(service.check_name("Bo" + String.chr(0xAD) + "b"), "", "a soft hyphen")
	assert_ne(service.check_name("Bo" + String.chr(0xFEFF) + "b"), "", "a byte-order mark")
	assert_eq(service.check_name("Zoë Ñandú"), "", "accented letters are fine")
	assert_eq(service.check_name(nbsp + "alice"), "A character named 'alice' already exists.",
			"UI_DESIGN 4.4 wording, with the typed name")
	assert_eq(service.check_name("   "), "Names need 1 to 20 characters.")
	assert_eq(service.check_name("123456789012345678901"), "Names need 1 to 20 characters.")
	var profile := PlayerProfile.create(nbsp + "Cy" + ideographic, "body.test_a", false, "2026-10-22")
	assert_eq(service.create_profile(profile), "")
	assert_not_null(service.get_profile("Cy"), "the stored name is trimmed")
	assert_eq(service.rename_profile("Cy", em_space + "Dee" + nbsp), "")
	assert_eq(service.profiles()[1].name, "Dee")
	assert_eq(service.rename_profile("Nobody", "X"), "There is no character named 'Nobody'.")


func test_duplicate_names_are_rejected_and_the_original_is_untouched() -> void:
	assert_eq(_create("Ébano"), "")
	var stored_text := store.read_text(SaveService.SAVE_KEY)
	var profile := PlayerProfile.create("ébano", "body.test_b", true, "2026-10-23")
	profile.level = 7
	assert_ne(service.create_profile(profile), "")
	assert_eq(service.profiles().size(), 1)
	assert_eq(service.get_profile("Ébano").body_id, "body.test_a")
	assert_eq(store.read_text(SaveService.SAVE_KEY), stored_text, "nothing was written")


func test_a_failed_create_changes_nothing() -> void:
	assert_eq(_create("Alice"), "")
	var stored_text := store.read_text(SaveService.SAVE_KEY)
	store.fail_writes = true
	assert_ne(_create("Bob"), "")
	assert_eq(service.profiles().size(), 1, "memory is unchanged")
	store.fail_writes = false
	assert_eq(store.read_text(SaveService.SAVE_KEY), stored_text, "disk is unchanged")
	assert_eq(_reloaded().profiles().size(), 1)
	assert_eq(_create("Bob"), "", "the same create succeeds once the store works")


func test_rename_rules_and_list_position() -> void:
	assert_eq(_create("Alice"), "")
	assert_eq(_create("Bob"), "")
	assert_eq(_create("Cy"), "")
	assert_ne(service.rename_profile("Bob", "   "), "", "blank")
	assert_ne(service.rename_profile("Bob", "alice"), "", "taken, other case")
	assert_ne(service.rename_profile("Nobody", "Dan"), "", "missing old name")
	assert_ne(service.rename_profile("Bob", "123456789012345678901"), "", "too long")
	assert_eq(service.rename_profile("Bob", "Bob"), "", "the same name is a no-op")
	assert_eq(service.rename_profile("Bob", "  Robert "), "")
	assert_eq(service.rename_profile("robert", "ROBERT"), "", "a change of letter case is a rename")
	var loaded := _reloaded()
	assert_eq(loaded.profiles()[1].name, "ROBERT", "the list position is kept")
	assert_null(loaded.get_profile("Bob"))
	assert_eq(loaded.profiles().size(), 3)


func test_a_failed_rename_rolls_back() -> void:
	assert_eq(_create("Alice"), "")
	store.fail_on("write", SaveService.SAVE_KEY + FileStore.TMP_SUFFIX)
	assert_ne(service.rename_profile("Alice", "Alicia"), "")
	assert_not_null(service.get_profile("Alice"))
	assert_null(service.get_profile("Alicia"))
	store.clear_faults()
	assert_not_null(_reloaded().get_profile("Alice"))


func test_delete_and_missing_names() -> void:
	assert_eq(_create("Alice"), "")
	assert_eq(_create("Bob"), "")
	store.op_log.clear()
	assert_ne(service.delete_profile("Nobody"), "")
	assert_true(store.op_log.is_empty(), "deleting a missing name writes nothing")
	assert_eq(service.delete_profile("ALICE"), "")
	var loaded := _reloaded()
	assert_null(loaded.get_profile("Alice"))
	assert_not_null(loaded.get_profile("Bob"))
	store.fail_writes = true
	assert_ne(service.delete_profile("Bob"), "")
	assert_not_null(service.get_profile("Bob"), "a failed delete keeps the profile")


func test_commit_replaces_progress_and_stash_in_one_atomic_write() -> void:
	assert_eq(_create("Hero"), "")
	var working := service.get_profile("Hero").duplicate_deep()
	working.level = 3
	working.xp = 50
	working.skill_points = 2
	working.strength = 4
	working.bag.append({"slot": 0, "item": "item.sword", "count": 1})
	working.equipment.append({"slot": "chest", "item": "item.armor"})
	working.known_skills.append("skill.heal")
	working.visited.append("ruins#42")
	store.op_log.clear()
	assert_eq(service.commit_run(working, [{"slot": 0, "item": "item.gold", "count": 120}]), "")
	assert_eq(store.op_log, PackedStringArray(["write:save.json.tmp", "rename:save.json", "rename:save.json.tmp"]),
			"profile and stash go out in one atomic write")
	var loaded := _reloaded()
	var hero := loaded.get_profile("Hero")
	assert_eq(hero.level, 3)
	assert_eq(hero.xp, 50)
	assert_eq(hero.skill_points, 2)
	assert_eq(hero.strength, 4)
	assert_eq(hero.bag, [{"slot": 0, "item": "item.sword", "count": 1}])
	assert_eq(hero.equipment, [{"slot": "chest", "item": "item.armor"}])
	assert_true(hero.known_skills.has("skill.heal"))
	assert_true(hero.has_visited("ruins#42"))
	assert_eq(loaded.stash_records(), [{"slot": 0, "item": "item.gold", "count": 120}])


func test_commit_keeps_identity_prefs_and_record() -> void:
	assert_eq(_create("Hero", true), "")
	assert_eq(service.save_prefs("Hero", {"hotbar": [{"kind": "skill", "id": "skill.guard"}]}), "")
	assert_eq(service.record_run("Hero", Enums.RunEnd.DIED, false, ""), "")
	var working := service.get_profile("Hero").duplicate_deep()
	working.ironman = false
	working.body_id = "body.other"
	working.prefs = {}
	working.record = PlayerProfile.default_record()
	working.level = 2
	assert_eq(service.commit_run(working, []), "")
	var hero := _reloaded().get_profile("Hero")
	assert_eq(hero.level, 2, "progress comes from the run")
	assert_true(hero.ironman, "identity stays as stored")
	assert_eq(hero.body_id, "body.test_a")
	assert_eq(hero.prefs, {"hotbar": [{"kind": "skill", "id": "skill.guard"}]}, "prefs are owned by save_prefs")
	assert_eq(hero.record["deaths"], 1, "the play record is owned by record_run")


func test_commit_needs_a_named_stored_profile() -> void:
	assert_ne(service.commit_run(null, []), "")
	assert_ne(service.commit_run(PlayerProfile.new(), []), "", "no name")
	assert_ne(service.commit_run(PlayerProfile.create("Ghost", "", false, ""), []), "", "never stored")
	assert_true(store.files.is_empty(), "nothing was written")


func test_a_failed_commit_leaves_memory_and_disk_unchanged() -> void:
	assert_eq(_create("Hero"), "")
	assert_eq(service.commit_run(service.get_profile("Hero"), [{"slot": 1, "item": "item.gold", "count": 5}]), "")
	var stored_text := store.read_text(SaveService.SAVE_KEY)
	var before := service.document().to_dict()
	var working := service.get_profile("Hero").duplicate_deep()
	working.level = 9
	working.visited.append("ruins#7")
	store.fail_on("rename", SaveService.SAVE_KEY + FileStore.TMP_SUFFIX)
	assert_ne(service.commit_run(working, [{"slot": 2, "item": "item.sword", "count": 1}]), "")
	assert_eq(service.document().to_dict(), before, "the in-memory document is unchanged (spec Q6)")
	assert_eq(store.read_text(SaveService.SAVE_KEY), stored_text, "the last good save is in place")
	store.clear_faults()
	assert_eq(_create("Other"), "", "a later write must not carry the failed commit")
	var loaded := _reloaded()
	assert_eq(loaded.get_profile("Hero").level, 1)
	assert_false(loaded.get_profile("Hero").has_visited("ruins#7"))
	assert_eq(loaded.stash_records(), [{"slot": 1, "item": "item.gold", "count": 5}])


func test_commit_skips_empty_stash_records() -> void:
	assert_eq(_create("Hero"), "")
	var records := [{"slot": 0, "item": "item.gold", "count": 3}, {"slot": 1, "item": "", "count": 2},
			{"slot": 2, "item": "item.sword", "count": 0}, "garbage", {"slot": 3.0, "item": &"item.ring", "count": 1.0}]
	assert_eq(service.commit_run(service.get_profile("Hero"), records), "")
	assert_eq(service.stash_records(), [{"slot": 0, "item": "item.gold", "count": 3},
			{"slot": 3, "item": "item.ring", "count": 1}])


func test_stash_records_are_copies() -> void:
	assert_eq(_create("Hero"), "")
	assert_eq(service.commit_run(service.get_profile("Hero"), [{"slot": 0, "item": "item.gold", "count": 3}]), "")
	var records := service.stash_records()
	records[0]["count"] = 999
	records.append({"slot": 1, "item": "item.x", "count": 1})
	assert_eq(service.stash_records(), [{"slot": 0, "item": "item.gold", "count": 3}])


func test_save_prefs_changes_only_prefs() -> void:
	assert_eq(_create("Hero"), "")
	var working := service.get_profile("Hero").duplicate_deep()
	working.level = 5
	var prefs := {"hotbar": [{"kind": &"skill", "id": &"skill.fireball"}, null], "page": 1.0}
	assert_eq(service.save_prefs("hero", prefs), "")
	var hero := _reloaded().get_profile("Hero")
	assert_eq(hero.prefs, {"hotbar": [{"kind": "skill", "id": "skill.fireball"}, null], "page": 1})
	assert_eq(hero.level, 1, "only the prefs changed")
	assert_eq(service.get_profile("Hero").prefs, hero.prefs, "memory holds what disk holds")
	store.op_log.clear()
	assert_eq(service.save_prefs("Hero", hero.prefs), "")
	assert_true(store.op_log.is_empty(), "unchanged prefs write nothing")
	assert_ne(service.save_prefs("Nobody", {}), "")
	store.fail_writes = true
	assert_ne(service.save_prefs("Hero", {"hotbar": []}), "")
	assert_eq(service.get_profile("Hero").prefs, hero.prefs, "a failed prefs save changes nothing")


func test_record_run_counts_runs_deaths_and_dailies() -> void:
	assert_eq(_create("Hero"), "")
	assert_eq(service.record_run("Hero", Enums.RunEnd.LEFT_SAVED, true, "2026-10-22"), "")
	assert_eq(service.record_run("Hero", Enums.RunEnd.DIED, true, "2026-10-23"), "")
	assert_eq(service.record_run("Hero", Enums.RunEnd.LEFT_SAVED, false, ""), "")
	assert_eq(service.record_run("Hero", Enums.RunEnd.ABANDONED, false, ""), "")
	assert_eq(service.record_run("Hero", Enums.RunEnd.LEFT_UNSAVED, true, "2026-10-23"), "")
	assert_eq(service.record_run("Nobody", Enums.RunEnd.DIED, false, ""), "", "an unstored profile is ignored")
	assert_eq(_reloaded().get_profile("Hero").record,
			{"runs": 5, "deaths": 1, "dailies_completed": 1, "last_daily": "2026-10-22",
			"last_played": Fixtures.FIXED_UNIX})


func test_record_run_stamps_last_played() -> void:
	assert_eq(_create("Old"), "")
	assert_eq(_create("New"), "")
	assert_eq(service.get_profile("Old").record["last_played"], 0, "never played")
	assert_eq(service.record_run("Old", Enums.RunEnd.LEFT_SAVED, false, "", 1000), "")
	assert_eq(service.record_run("New", Enums.RunEnd.DIED, false, ""), "")
	var loaded := _reloaded()
	assert_eq(loaded.get_profile("Old").record["last_played"], 1000, "the given time")
	assert_eq(loaded.get_profile("New").record["last_played"], Fixtures.FIXED_UNIX, "the clock by default")
	assert_true(loaded.get_profile("New").record["last_played"] > loaded.get_profile("Old").record["last_played"],
			"the character list can sort by it (UI_DESIGN 4.4)")


func test_save_record_normalizes() -> void:
	assert_eq(_create("Hero"), "")
	assert_eq(service.save_record("Hero", {"runs": 3.0, "deaths": -2, "note": &"x", "last_played": -9}), "")
	assert_eq(_reloaded().get_profile("Hero").record,
			{"runs": 3, "deaths": 0, "dailies_completed": 0, "last_daily": "", "note": "x", "last_played": 0})
	assert_ne(service.save_record("Nobody", {}), "")


func test_floats_survive_the_file_exactly() -> void:
	assert_eq(_create("Hero"), "")
	var odd := 0.1 + 0.2
	var third := 1.0 / 3.0
	assert_eq(service.save_prefs("Hero", {"zoom": odd, "split": third}), "")
	var loaded := _reloaded()
	var prefs := loaded.get_profile("Hero").prefs
	assert_true(prefs["zoom"] == odd, "0.30000000000000004 is not written as 0.3")
	assert_true(prefs["split"] == third)
	assert_eq(loaded.document().to_dict(), service.document().to_dict(), "memory equals what a reload gives")
	store.op_log.clear()
	assert_eq(loaded.save_prefs("Hero", {"zoom": odd, "split": third}), "")
	assert_true(store.op_log.is_empty(), "the same prefs after a reload write nothing")


func test_unknown_ids_dropped_by_a_run_are_kept() -> void:
	assert_eq(_create("Hero"), "")
	var seeded := service.get_profile("Hero").duplicate_deep()
	seeded.bag.assign([{"slot": 0, "item": "item.gold", "count": 3}, {"slot": 1, "item": "gone.potion", "count": 2},
			{"slot": 2, "item": "gone.potion", "count": 1}])
	seeded.equipment.assign([{"slot": "head", "item": "gone.helmet"}])
	seeded.known_skills.assign(["skill.guard", "gone.spell"])
	assert_eq(service.commit_run(seeded, [{"slot": 0, "item": "item.gold", "count": 9},
			{"slot": 4, "item": "gone.gem", "count": 1}]), "")
	service.id_known = func(id: String) -> bool: return not id.begins_with("gone.")
	# A run that could not resolve the "gone." ids dropped them, as Inventory.from_records leftovers.
	var working := service.get_profile("Hero").duplicate_deep()
	working.bag.assign([{"slot": 0, "item": "item.gold", "count": 1}])
	working.equipment.clear()
	working.known_skills.assign(["skill.guard"])
	assert_eq(service.commit_run(working, [{"slot": 0, "item": "item.gold", "count": 8}]), "")
	var loaded := _reloaded()
	var hero := loaded.get_profile("Hero")
	assert_eq(hero.bag, [{"slot": 0, "item": "item.gold", "count": 1}], "known records come from the run")
	assert_eq(hero.unknown, [
		{"list": "bag", "record": {"slot": 1, "item": "gone.potion", "count": 2}},
		{"list": "bag", "record": {"slot": 2, "item": "gone.potion", "count": 1}},
		{"list": "equipment", "record": {"slot": "head", "item": "gone.helmet"}},
		{"list": "known_skills", "record": "gone.spell"},
	])
	assert_eq(loaded.stash_records(), [{"slot": 0, "item": "item.gold", "count": 8}])
	assert_eq(loaded.document().unknown_stash, [{"slot": 4, "item": "gone.gem", "count": 1}])


func test_unknown_records_a_run_carried_are_not_duplicated() -> void:
	assert_eq(_create("Hero"), "")
	var seeded := service.get_profile("Hero").duplicate_deep()
	seeded.unknown = [{"list": "bag", "record": {"slot": 1, "item": "gone.potion", "count": 2}}]
	assert_eq(service.commit_run(seeded, [{"slot": 3, "item": "gone.gem", "count": 1}]), "")
	service.id_known = func(id: String) -> bool: return not id.begins_with("gone.")
	var working := service.get_profile("Hero").duplicate_deep()
	assert_eq(service.commit_run(working, [{"slot": 3, "item": "gone.gem", "count": 1}]), "")
	assert_eq(service.commit_run(service.get_profile("Hero"), [{"slot": 3, "item": "gone.gem", "count": 1}]), "")
	var loaded := _reloaded()
	assert_eq(loaded.get_profile("Hero").unknown.size(), 1)
	assert_eq(loaded.stash_records(), [{"slot": 3, "item": "gone.gem", "count": 1}])
	assert_true(loaded.document().unknown_stash.is_empty())


func test_load_makes_hand_edited_names_unique() -> void:
	store.files[SaveService.SAVE_KEY] = JSON.stringify({"version": 1, "profiles": [{"name": "Ana"}, {"name": "ana"},
			{"name": "  "}, {"name": "ANA"}]})
	var loaded := _reloaded()
	var names := PackedStringArray()
	for profile: PlayerProfile in loaded.profiles():
		names.append(profile.name)
	assert_eq(names, PackedStringArray(["Ana", "ana 2", "Hero", "ANA 3"]))
	assert_eq(loaded.rename_profile("ana 2", "Bea"), "", "every profile is reachable by name")


func test_load_compares_names_like_the_lookups() -> void:
	# "Aς" and "Aσ" differ in lower case but not for nocasecmp_to, which find_profile uses: the second was
	# unreachable while to_lower kept both. "İ" and "i" are the opposite case: different names that stay.
	store.files[SaveService.SAVE_KEY] = JSON.stringify({"version": 1, "profiles": [{"name": "Aς"}, {"name": "Aσ"},
			{"name": "İ"}, {"name": "i"}]})
	var loaded := _reloaded()
	var names := PackedStringArray()
	for profile: PlayerProfile in loaded.profiles():
		names.append(profile.name)
	assert_eq(names, PackedStringArray(["Aς", "Aσ 2", "İ", "i"]))
	for profile_name: String in names:
		assert_eq(loaded.get_profile(profile_name).name, profile_name, "%s is reachable" % profile_name)


func test_profiles_returns_a_new_list() -> void:
	assert_eq(_create("Alice"), "")
	var listed := service.profiles()
	listed.clear()
	assert_eq(service.profiles().size(), 1)
