extends TestCase
## The save service's developer-editor writes (the port of Unity's Debug Save Editor, saving_menus spec §2.24, with
## Q25 fixed): replace_profile covers every field and keeps the list position, replace_stash keeps the unknown stash
## records, reset_document starts over with the old file kept as the backup, and run_in_progress tells the editor when
## a run's leave would overwrite its edit. Every refusal or failed write leaves memory and disk unchanged.

const Fixtures := preload("res://tests/test_save_fixtures.gd")

var store: MemoryFileStore
var service: SaveService


func before_each() -> void:
	store = MemoryFileStore.new()
	service = Fixtures.service(store)
	for profile_name: String in ["Alice", "Bob", "Cy"]:
		assert_eq(service.create_profile(PlayerProfile.create(profile_name, "body.test_a", false, "2026-10-22")), "")


func test_replace_profile_writes_every_field_in_place() -> void:
	var edited := Fixtures.full_profile("Bobby")
	assert_eq(service.replace_profile("bob", edited), "", "found ignoring case, renamed to a free name")
	var loaded := Fixtures.service(store)
	var names := PackedStringArray()
	for profile: PlayerProfile in loaded.profiles():
		names.append(profile.name)
	assert_eq(names, PackedStringArray(["Alice", "Bobby", "Cy"]), "the list position is kept")
	var stored := loaded.get_profile("Bobby")
	var expected := edited.to_dict()
	assert_eq(stored.to_dict(), expected, "identity, progress, records, prefs and play record all replaced")
	assert_true(stored.ironman, "ironman is editable here (no other writer may change it)")
	edited.level = 40
	assert_eq(service.get_profile("Bobby").level, 3, "the service keeps its own copy")


func test_replace_profile_follows_the_name_rules_only_for_a_changed_name() -> void:
	var before := store.read_text(SaveService.SAVE_KEY)
	assert_eq(service.replace_profile("Bob", PlayerProfile.create("alice", "body.test_a", false, "")),
			"A character named 'alice' already exists.")
	assert_eq(service.replace_profile("Bob", PlayerProfile.create("Bob²", "body.test_a", false, "")),
			SaveService.NAME_CHARACTERS_REASON)
	assert_eq(service.replace_profile("Bob", PlayerProfile.create("  ", "body.test_a", false, "")),
			"Names need 1 to 20 characters.")
	assert_eq(service.replace_profile("Nobody", PlayerProfile.create("Dan", "", false, "")),
			"There is no character named 'Nobody'.")
	assert_eq(service.replace_profile("Bob", null), "There is no character to save.")
	assert_eq(store.read_text(SaveService.SAVE_KEY), before, "nothing was written")
	# A name stored before the glyph rule (or edited by hand) may stay as it is.
	store.files[SaveService.SAVE_KEY] = JSON.stringify({"version": 1, "profiles": [{"name": "Wolf ✓"}]})
	service = Fixtures.service(store)
	var same := service.get_profile("Wolf ✓")
	same.level = 5
	assert_eq(service.replace_profile("Wolf ✓", same), "", "an unchanged name is not checked again")
	assert_eq(Fixtures.service(store).get_profile("Wolf ✓").level, 5)
	same.name = "  Wolf ✓ "
	assert_eq(service.replace_profile("Wolf ✓", same), "", "trimmed, the name is unchanged")


func test_replace_profile_normalises_like_a_load() -> void:
	var odd := PlayerProfile.create(" Bob ", "body.test_a", false, "")
	odd.level = -3
	odd.xp = -1
	odd.known_skills.assign(["skill.guard", "skill.guard"])
	assert_eq(service.replace_profile("Bob", odd), "")
	var stored := service.get_profile("Bob")
	assert_eq(stored.name, "Bob", "trimmed")
	assert_eq(stored.level, 1, "PlayerProfile.from_dict clamps")
	assert_eq(stored.xp, 0)
	assert_eq(stored.known_skills, ["skill.guard"], "duplicates dropped")
	assert_eq(Fixtures.service(store).get_profile("Bob").to_dict(), stored.to_dict(), "memory equals the file")


func test_a_failed_replace_changes_nothing() -> void:
	var before := store.read_text(SaveService.SAVE_KEY)
	store.fail_writes = true
	var edited := service.get_profile("Bob").duplicate_deep()
	edited.level = 9
	assert_ne(service.replace_profile("Bob", edited), "")
	assert_ne(service.replace_stash([{"slot": 0, "item": "item.gold", "count": 5}]), "")
	assert_ne(service.reset_document(), "")
	store.fail_writes = false
	assert_eq(service.get_profile("Bob").level, 1, "memory unchanged")
	assert_eq(service.profiles().size(), 3)
	assert_true(service.stash_records().is_empty())
	assert_eq(store.read_text(SaveService.SAVE_KEY), before, "disk unchanged")


func test_replace_stash_keeps_the_unknown_records() -> void:
	store.files[SaveService.SAVE_KEY] = JSON.stringify({"version": 1, "profiles": [{"name": "Alice"}],
			"stash": [{"slot": 0, "item": "item.gold", "count": 3}],
			"unknown_stash": [{"slot": 9, "item": "item.removed", "count": 1}]})
	service = Fixtures.service(store)
	var records := [{"slot": 4, "item": "item.healthpotion", "count": 2}, "junk", {"slot": 5, "item": "", "count": 1},
			{"slot": 7, "item": "item.gold", "count": 0}]
	assert_eq(service.replace_stash(records), "")
	var loaded := Fixtures.service(store)
	assert_eq(loaded.stash_records(), [{"slot": 4, "item": "item.healthpotion", "count": 2}],
			"empty and malformed records are skipped like a commit's")
	assert_eq(loaded.document().unknown_stash, [{"slot": 9, "item": "item.removed", "count": 1}], "kept")
	assert_eq(loaded.get_profile("Alice").name, "Alice", "the profiles are untouched")


func test_reset_document_starts_over_and_keeps_the_old_file_as_the_backup() -> void:
	assert_eq(service.replace_stash([{"slot": 0, "item": "item.gold", "count": 5}]), "")
	var before := store.read_text(SaveService.SAVE_KEY)
	assert_eq(service.reset_document(), "")
	assert_true(service.profiles().is_empty())
	assert_true(service.stash_records().is_empty())
	var loaded := Fixtures.service(store)
	assert_true(loaded.profiles().is_empty(), "the file is empty")
	assert_eq(loaded.last_load_warning(), "", "an empty save is a clean save")
	assert_eq(store.read_text(SaveService.SAVE_KEY + FileStore.BAK_SUFFIX), before,
			"the previous file is save.json.bak, so a reset can be undone by hand")


func test_run_in_progress_follows_this_sessions_marker() -> void:
	assert_false(service.run_in_progress())
	assert_eq(service.begin_run_marker("Alice", false, "dungeon.basicruins#20261027"), "")
	assert_true(service.run_in_progress(), "a run of this session holds the marker")
	service.end_run_marker()
	assert_false(service.run_in_progress())
	assert_eq(service.begin_run_marker("Alice", false, "dungeon.basicruins#20261027"), "")
	assert_false(Fixtures.service(store).run_in_progress(), "a marker left by an earlier session is not a run")
