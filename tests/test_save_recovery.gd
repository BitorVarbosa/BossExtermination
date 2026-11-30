extends TestCase
## The atomic write and the load recovery chain (DECISIONS S1; saving_menus spec Q3, Q4, §8.2 items 8-10): a write
## that fails at any step keeps the last good save, a crash at any step never loses it, a damaged save.json is
## quarantined before the .tmp, then the .bak, are tried, and the player gets a warning text. The last tests run the
## same rules on a real folder through UserFileStore.

const Fixtures := preload("res://tests/test_save_fixtures.gd")
const SAVE := SaveService.SAVE_KEY
const TMP := SaveService.SAVE_KEY + FileStore.TMP_SUFFIX
const BAK := SaveService.SAVE_KEY + FileStore.BAK_SUFFIX
## The quarantine name of a file damaged at the fixtures' fixed clock (DECISIONS S1: the date).
const CORRUPT_STAMP := ".corrupt-2026-10-22"

var store: MemoryFileStore
var _disk_root: String = ""


func before_each() -> void:
	store = MemoryFileStore.new()
	_disk_root = ""


func after_each() -> void:
	if not _disk_root.is_empty():
		_remove_folder(_disk_root)


## A store holding a save with profiles [param names] (in that order, created one write each).
func _store_with(names: PackedStringArray) -> SaveService:
	var service := Fixtures.service(store)
	for profile_name: String in names:
		assert_eq(service.create_profile(PlayerProfile.create(profile_name, "", false, "")), "")
	return service


func _names(service: SaveService) -> PackedStringArray:
	var names := PackedStringArray()
	for profile: PlayerProfile in service.profiles():
		names.append(profile.name)
	return names


func test_the_atomic_write_sequence() -> void:
	_store_with(PackedStringArray(["Ana"]))
	assert_eq(store.op_log, PackedStringArray(["write:save.json.tmp", "rename:save.json.tmp"]),
			"the first write has nothing to rotate")
	store.op_log.clear()
	var service := Fixtures.service(store)
	assert_eq(service.create_profile(PlayerProfile.create("Bo", "", false, "")), "")
	assert_eq(store.op_log, PackedStringArray(["write:save.json.tmp", "rename:save.json", "rename:save.json.tmp"]))
	assert_true(store.exists(SAVE))
	assert_true(store.exists(BAK), "the previous save is kept as .bak")
	assert_false(store.exists(TMP))
	assert_eq(Fixtures.stored_json(store, BAK)["profiles"].size(), 1)
	assert_eq(Fixtures.stored_json(store, SAVE)["profiles"].size(), 2)


func test_a_failure_at_each_write_step_keeps_the_last_good_save() -> void:
	var steps := [["write", TMP], ["rename", SAVE], ["rename", TMP]]
	for step: Array in steps:
		store = MemoryFileStore.new()
		var service := _store_with(PackedStringArray(["Ana", "Bo"]))
		var good_text := store.read_text(SAVE)
		store.fail_on(step[0], step[1])
		var error := service.create_profile(PlayerProfile.create("Cy", "", false, ""))
		assert_ne(error, "", "step %s %s fails" % [step[0], step[1]])
		store.clear_faults()
		assert_eq(store.read_text(SAVE), good_text, "step %s %s: save.json is intact" % [step[0], step[1]])
		assert_false(store.exists(TMP), "step %s %s: no temp file is left" % [step[0], step[1]])
		var loaded := Fixtures.service(store)
		assert_eq(_names(loaded), PackedStringArray(["Ana", "Bo"]), "step %s %s" % [step[0], step[1]])
		assert_eq(loaded.last_load_warning(), "", "step %s %s: nothing to warn about" % [step[0], step[1]])


func test_a_crash_at_any_step_never_loses_the_save() -> void:
	for crash_point: int in 5:
		store = MemoryFileStore.new()
		var service := _store_with(PackedStringArray(["Ana", "Bo"]))
		store.crash_after = crash_point
		service.create_profile(PlayerProfile.create("Cy", "", false, ""))
		store.clear_faults()
		var names := _names(Fixtures.service(store))
		var old_or_new := names == PackedStringArray(["Ana", "Bo"]) or names == PackedStringArray(["Ana", "Bo", "Cy"])
		assert_true(old_or_new, "crash after %d operations loads %s" % [crash_point, names])
		assert_false(store.exists(TMP), "crash after %d: the next load cleans the temp file" % crash_point)


func test_an_interrupted_write_is_completed_from_its_temp_file() -> void:
	var service := _store_with(PackedStringArray(["Ana"]))
	store.fail_on("rename", TMP)
	store.fail_on("rename", BAK)
	store.fail_on("delete", TMP)
	assert_ne(service.create_profile(PlayerProfile.create("Bo", "", false, "")), "")
	store.clear_faults()
	assert_false(store.exists(SAVE), "the write died between its rotation and its last rename")
	assert_true(store.exists(TMP))
	var loaded := Fixtures.service(store)
	assert_eq(_names(loaded), PackedStringArray(["Ana", "Bo"]), "the complete temp file is the newest save")
	assert_eq(loaded.last_load_warning(), "", "a completed write needs no warning")
	assert_true(store.exists(SAVE))
	assert_false(store.exists(TMP))


func test_a_leftover_temp_file_is_ignored_when_the_save_is_valid() -> void:
	_store_with(PackedStringArray(["Ana"]))
	store.files[TMP] = JSON.stringify({"version": 1, "profiles": [{"name": "Uncommitted"}]})
	var loaded := Fixtures.service(store)
	assert_eq(_names(loaded), PackedStringArray(["Ana"]))
	assert_false(store.exists(TMP), "an unfinished write is discarded")


func test_a_corrupt_save_is_quarantined_and_the_backup_loaded() -> void:
	_store_with(PackedStringArray(["Ana", "Bo"]))
	store.files[SAVE] = "{\"version\": 1, \"profiles\": [{\"name\": \"Ana\"}"
	var loaded := Fixtures.service(store)
	assert_eq(_names(loaded), PackedStringArray(["Ana"]), "the backup holds the save before the last one")
	assert_true(store.exists(SAVE + CORRUPT_STAMP), "the damaged file is kept")
	assert_true(loaded.last_load_warning().contains(SAVE + CORRUPT_STAMP))
	assert_true(loaded.last_load_warning().contains("backup"))
	assert_eq(Fixtures.stored_json(store, SAVE)["profiles"].size(), 1, "the backup was written back as save.json")
	assert_eq(Fixtures.service(store).last_load_warning(), "", "the next launch is clean")


func test_a_corrupt_save_without_backup_starts_empty() -> void:
	store.files[SAVE] = "not json at all"
	var loaded := Fixtures.service(store)
	assert_true(loaded.profiles().is_empty())
	assert_true(store.exists(SAVE + CORRUPT_STAMP))
	assert_false(store.exists(SAVE))
	var warning := loaded.last_load_warning()
	assert_true(warning.contains("new save"), warning)
	assert_eq(loaded.load_notices()[0]["files"], PackedStringArray([SAVE + CORRUPT_STAMP]), "the kept file is named")
	assert_eq(loaded.create_profile(PlayerProfile.create("Ana", "", false, "")), "", "the new save works")


func test_a_corrupt_backup_is_quarantined_too() -> void:
	store.files[SAVE] = "{"
	store.files[BAK] = "]["
	var loaded := Fixtures.service(store)
	assert_true(loaded.profiles().is_empty())
	assert_true(store.exists(SAVE + CORRUPT_STAMP))
	assert_true(store.exists(BAK + CORRUPT_STAMP))
	assert_false(store.exists(BAK))
	assert_true(loaded.load_notices()[0]["files"].has(BAK + CORRUPT_STAMP))


func test_a_missing_save_is_restored_from_the_backup() -> void:
	_store_with(PackedStringArray(["Ana", "Bo"]))
	store.files.erase(SAVE)
	var loaded := Fixtures.service(store)
	assert_eq(_names(loaded), PackedStringArray(["Ana"]))
	assert_true(loaded.last_load_warning().contains("missing"))
	assert_true(store.exists(SAVE))


func test_empty_and_non_object_files_are_corrupt() -> void:
	for text: String in ["", "   \n", "[1, 2]", "42", "null"]:
		store = MemoryFileStore.new()
		store.files[SAVE] = text
		var loaded := Fixtures.service(store)
		assert_true(loaded.profiles().is_empty(), "'%s'" % text)
		assert_true(store.exists(SAVE + CORRUPT_STAMP), "'%s' is quarantined" % text)
		assert_ne(loaded.last_load_warning(), "", "'%s' is reported" % text)


func test_a_corrupt_temp_file_is_discarded() -> void:
	store.files[TMP] = "{\"version\": 1, \"profi"
	var loaded := Fixtures.service(store)
	assert_true(loaded.profiles().is_empty())
	assert_false(store.exists(TMP))
	assert_eq(loaded.last_load_warning(), "", "nothing was ever committed")


func test_quarantine_names_never_collide() -> void:
	store.files[SAVE] = "{"
	store.files[SAVE + CORRUPT_STAMP] = "an earlier damaged file"
	Fixtures.service(store)
	assert_eq(store.files[SAVE + CORRUPT_STAMP], "an earlier damaged file")
	assert_true(store.exists(SAVE + CORRUPT_STAMP + "-2"))


func test_an_unreadable_file_that_cannot_be_moved_is_removed() -> void:
	store.files[SAVE] = "{"
	store.fail_on("rename", SAVE)
	_store_with(PackedStringArray())
	assert_false(store.exists(SAVE), "a damaged file that stays would later be rotated over the backup")


func test_a_newer_schema_is_read_and_copied_once() -> void:
	# A schema one above this build's (version 4 since the smith's schema 3, DECISIONS SM13).
	var newer := SaveDocument.CURRENT_VERSION + 1
	var copy_key := "%s.v%d" % [SAVE, newer]
	var text := JSON.stringify({"version": newer, "profiles": [{"name": "Ana", "level": 4, "future": true}]})
	store.files[SAVE] = text
	var loaded := Fixtures.service(store)
	assert_eq(loaded.get_profile("Ana").level, 4, "read best effort")
	assert_eq(store.files[copy_key], text, "the original is kept")
	assert_true(loaded.last_load_warning().contains("newer version"))
	assert_eq(loaded.create_profile(PlayerProfile.create("Bo", "", false, "")), "")
	assert_eq(Fixtures.stored_json(store, SAVE)["version"], SaveDocument.CURRENT_VERSION)
	store.files[SAVE] = text
	store.files[copy_key] = "the first copy"
	Fixtures.service(store)
	assert_eq(store.files[copy_key], "the first copy", "the copy is made once")


func _notice_kinds(service: SaveService) -> Array[StringName]:
	var kinds: Array[StringName] = []
	for notice: Dictionary in service.load_notices():
		kinds.append(notice["kind"])
	return kinds


func test_the_notices_use_the_design_texts() -> void:
	# UI_DESIGN 4.1: "Save recovered" when the backup was loaded.
	_store_with(PackedStringArray(["Ana", "Bo"]))
	store.files[SAVE] = "{ damaged"
	var recovered := Fixtures.service(store).load_notices()
	assert_eq(recovered.size(), 1)
	assert_eq(recovered[0]["kind"], SaveService.NOTICE_RECOVERED)
	assert_eq(recovered[0]["title"], "Save recovered")
	assert_eq(recovered[0]["text"], "Your save file could not be read. It was moved aside as " +
			"save.json.corrupt-2026-10-22, and the backup was loaded.")
	assert_eq(recovered[0]["tone"], &"warning")
	assert_eq(recovered[0]["files"], PackedStringArray([SAVE + CORRUPT_STAMP]))
	# "New save started" when the save and its backup are both unreadable.
	store = MemoryFileStore.new()
	store.files[SAVE] = "{"
	store.files[BAK] = "]["
	var reset := Fixtures.service(store)
	var notices := reset.load_notices()
	assert_eq(notices.size(), 1)
	assert_eq(notices[0]["kind"], SaveService.NOTICE_RESET)
	assert_eq(notices[0]["title"], "New save started")
	assert_eq(notices[0]["text"], "Your save file and its backup could not be read. A new save was started. " +
			"The damaged files are kept in the save folder.")
	assert_eq(notices[0]["tone"], &"danger")
	assert_eq(notices[0]["files"], PackedStringArray([SAVE + CORRUPT_STAMP, BAK + CORRUPT_STAMP]))
	assert_eq(reset.last_load_warning(), notices[0]["text"], "the joined warning stays available")


func test_every_recovery_path_has_its_notice() -> void:
	store.files[SAVE] = "not json"
	var no_backup := Fixtures.service(store).load_notices()
	assert_eq(no_backup[0]["kind"], SaveService.NOTICE_RESET)
	assert_eq(no_backup[0]["text"], "Your save file could not be read, and there was no backup. A new save was " +
			"started. The damaged file is kept in the save folder.")
	store = MemoryFileStore.new()
	store.files[BAK] = "]["
	var missing_damaged := Fixtures.service(store).load_notices()
	assert_eq(missing_damaged[0]["kind"], SaveService.NOTICE_RESET)
	assert_true(str(missing_damaged[0]["text"]).begins_with("Your save file was missing, and its backup could not"))
	_store_with_fresh(PackedStringArray(["Ana", "Bo"]))
	store.files.erase(SAVE)
	var missing := Fixtures.service(store).load_notices()
	assert_eq(missing[0]["kind"], SaveService.NOTICE_RECOVERED)
	assert_eq(missing[0]["text"], "Your save file was missing, so the backup was loaded.")
	assert_eq(missing[0]["files"], PackedStringArray())
	_store_with_fresh(PackedStringArray(["Ana"]))
	store.files[TMP] = store.files[SAVE]
	store.files[SAVE] = "{"
	var in_progress := Fixtures.service(store).load_notices()
	assert_eq(in_progress[0]["kind"], SaveService.NOTICE_RECOVERED)
	assert_true(str(in_progress[0]["text"]).ends_with("and the save in progress was recovered."))
	store = MemoryFileStore.new()
	store.files[SAVE] = JSON.stringify({"version": SaveDocument.CURRENT_VERSION + 1, "profiles": []})
	var newer := Fixtures.service(store).load_notices()
	assert_eq(newer.size(), 1)
	assert_eq(newer[0]["kind"], SaveService.NOTICE_NEWER)
	assert_eq(newer[0]["files"], PackedStringArray([SAVE + ".v%d" % (SaveDocument.CURRENT_VERSION + 1)]))
	assert_true(_notice_kinds(Fixtures.service(store)) == [SaveService.NOTICE_NEWER], "shown while the file is newer")
	_store_with_fresh(PackedStringArray(["Ana"]))
	assert_true(Fixtures.service(store).load_notices().is_empty(), "a clean load has no notice")


## A fresh store holding a save with profiles [param names].
func _store_with_fresh(names: PackedStringArray) -> SaveService:
	store = MemoryFileStore.new()
	return _store_with(names)


func test_a_damaged_file_that_cannot_be_moved_says_so() -> void:
	_store_with(PackedStringArray(["Ana", "Bo"]))
	store.files[SAVE] = "{"
	store.fail_on("rename", SAVE)
	var notices := Fixtures.service(store).load_notices()
	assert_eq(notices[0]["text"], "Your save file could not be read and could not be moved aside, so it was " +
			"deleted, and the backup was loaded.")
	assert_eq(notices[0]["files"], PackedStringArray())


func test_quarantine_names_use_the_utc_date() -> void:
	store.files[SAVE] = "{"
	var service := SaveService.new(store)
	service.clock = func() -> int: return 1798761599
	service.reload()
	assert_true(store.exists(SAVE + ".corrupt-2026-12-31"), "23:59:59 UTC on 31 Dec 2026 is still that date")


func test_a_document_written_by_this_build_loads_cleanly() -> void:
	var service := _store_with(PackedStringArray(["Ana"]))
	var hero := service.get_profile("Ana").duplicate_deep()
	hero.prefs = {"hotbar": [null, {"kind": "skill", "id": "skill.guard"}]}
	assert_eq(service.commit_run(hero, [{"slot": 0, "item": "item.gold", "count": 1}]), "")
	var text := store.read_text(SAVE)
	assert_true(text.ends_with("\n"))
	assert_eq(Fixtures.stored_json(store, SAVE)["version"], SaveDocument.CURRENT_VERSION)
	var loaded := Fixtures.service(store)
	assert_eq(loaded.last_load_warning(), "")
	assert_eq(loaded.document().to_dict(), service.document().to_dict())


# --- On disk (UserFileStore) ---------------------------------------------------------------------------------------


func _disk_store() -> UserFileStore:
	_disk_root = "user://test_save_recovery_%d" % Time.get_ticks_usec()
	return UserFileStore.new(_disk_root)


func _remove_folder(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file_name: String in dir.get_files():
		dir.remove(file_name)
	DirAccess.remove_absolute(path)


func test_memory_file_store_primitives() -> void:
	assert_eq(store.list_keys(), PackedStringArray())
	assert_eq(store.write_text("b.txt", "2"), "")
	assert_eq(store.write_text("a.txt", "1"), "")
	assert_eq(store.list_keys(), PackedStringArray(["b.txt", "a.txt"]), "insertion order")
	assert_eq(store.rename("a.txt", "b.txt"), "", "a rename replaces its destination")
	assert_eq(store.read_text("b.txt"), "1")
	assert_ne(store.rename("missing.txt", "c.txt"), "")
	assert_true(store.delete("b.txt"))
	assert_false(store.delete("b.txt"))
	assert_eq(store.read_text("b.txt"), "", "a missing key reads as empty")
	store.fail_on("read", "x.txt")
	store.files["x.txt"] = "kept"
	assert_eq(store.read_text("x.txt"), "", "a simulated read failure")


func test_user_file_store_primitives() -> void:
	var disk := _disk_store()
	assert_false(disk.exists("a.txt"))
	assert_eq(disk.read_text("a.txt"), "")
	assert_eq(disk.list_keys(), PackedStringArray(), "the folder does not exist yet")
	assert_eq(disk.write_text("a.txt", "héllo 日本"), "", "the folder is created on the first write")
	assert_true(disk.exists("a.txt"))
	assert_eq(disk.read_text("a.txt"), "héllo 日本")
	assert_eq(disk.write_text("b.txt", "other"), "")
	assert_eq(disk.rename("a.txt", "b.txt"), "", "a rename replaces its destination")
	assert_false(disk.exists("a.txt"))
	assert_eq(disk.read_text("b.txt"), "héllo 日本")
	assert_ne(disk.rename("missing.txt", "c.txt"), "")
	assert_eq(disk.list_keys(), PackedStringArray(["b.txt"]))
	assert_true(disk.delete("b.txt"))
	assert_false(disk.delete("b.txt"))
	assert_eq(disk.path_for("x.json"), _disk_root.path_join("x.json"))


func test_user_file_store_atomic_write_and_faults() -> void:
	var disk := _disk_store()
	assert_eq(disk.write_text_atomic("save.json", "one"), "")
	assert_eq(disk.write_text_atomic("save.json", "two"), "")
	assert_eq(disk.read_text("save.json"), "two")
	assert_eq(disk.read_text("save.json.bak"), "one")
	assert_false(disk.exists("save.json.tmp"))
	disk.fail_on("rename", "save.json.tmp")
	assert_ne(disk.write_text_atomic("save.json", "three"), "")
	assert_eq(disk.read_text("save.json"), "two", "the failed write restored the last good file")
	assert_false(disk.exists("save.json.tmp"))
	disk.clear_faults()
	disk.fail_writes = true
	assert_ne(disk.write_text("x.txt", "y"), "")
	assert_false(disk.exists("x.txt"))
	disk.fail_on("read", "save.json")
	assert_eq(disk.read_text("save.json"), "")


func test_user_file_store_reads_damaged_text_without_engine_errors() -> void:
	var disk := _disk_store()
	assert_eq(disk.write_text("probe.txt", ""), "")
	var file := FileAccess.open(disk.path_for("bad.json"), FileAccess.WRITE)
	file.store_buffer(PackedByteArray([0x7B, 0xFF, 0x22, 0xC3, 0xA9, 0xE2, 0x82, 0x7D]))
	file.close()
	var text := disk.read_text("bad.json")
	assert_eq(text, "{" + String.chr(0xFFFD) + "\"é" + String.chr(0xFFFD) + String.chr(0xFFFD) + "}")
	file = FileAccess.open(disk.path_for("bom.json"), FileAccess.WRITE)
	file.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]) + "{\"a\": 1}".to_utf8_buffer())
	file.close()
	assert_eq(disk.read_text("bom.json"), "{\"a\": 1}", "a leading byte-order mark is dropped")


func test_the_recovery_chain_on_disk() -> void:
	var disk := _disk_store()
	var service := Fixtures.service(disk)
	assert_eq(service.create_profile(PlayerProfile.create("Ana", "", false, "")), "")
	assert_eq(service.create_profile(PlayerProfile.create("Bo", "", false, "")), "")
	assert_eq(disk.write_text(SAVE, "{ damaged"), "")
	var loaded := Fixtures.service(disk)
	assert_eq(_names(loaded), PackedStringArray(["Ana"]))
	assert_true(disk.exists(SAVE + CORRUPT_STAMP))
	assert_ne(loaded.last_load_warning(), "")
	assert_eq(_names(Fixtures.service(disk)), PackedStringArray(["Ana"]), "the restored save stays")
