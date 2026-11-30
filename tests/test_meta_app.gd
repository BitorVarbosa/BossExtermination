extends TestCase
## The meta autoloads: SaveManager on a separate instance over a MemoryFileStore (create with the starting kit, deep
## copies, the run sink, the play record, the marker), App (notices, dev selection and profile, scene requests that
## must not leave the test runner, end_run bookkeeping) and Audio.

const Fixtures := preload("res://tests/test_save_fixtures.gd")
const SaveManagerScript := preload("res://scripts/game/save_manager.gd")
const MISSING_SCENE := "res://tests/__missing_scene__.tscn"

var manager: SaveManagerScript
var store: MemoryFileStore


func before_each() -> void:
	store = MemoryFileStore.new()
	manager = SaveManagerScript.new()
	manager.game_config = Fixtures.shipped_like_game()
	manager.use_store(store)


func after_each() -> void:
	manager.free()


func test_create_grants_the_kit_and_returns_copies() -> void:
	var emitted := [0]
	manager.profiles_changed.connect(func() -> void: emitted[0] += 1)
	assert_eq(manager.create_profile("  Ana ", &"body.test_b", true), "")
	assert_eq(emitted[0], 1)
	var ana := manager.get_profile("ana")
	assert_eq(ana.name, "Ana")
	assert_eq(ana.body_id, "body.test_b")
	assert_true(ana.ironman)
	assert_eq(ana.created.length(), 10, "a YYYY-MM-DD creation date")
	assert_eq(ana.equipment.size(), 3, "sword, staff and vest are equipped at creation")
	assert_eq(ana.bag.size(), 6)
	assert_eq(ana.known_skills, ["skill.guard"])
	ana.level = 99
	ana.bag.clear()
	assert_eq(manager.get_profile("Ana").level, 1, "get_profile returns a copy")
	manager.profiles()[0].bag.clear()
	assert_eq(manager.get_profile("Ana").bag.size(), 6, "profiles returns copies")
	assert_ne(manager.create_profile("ANA", &"body.test_a", false), "", "duplicate names are refused")
	assert_ne(manager.check_name("ana"), "")
	assert_eq(manager.check_name("Bo"), "")


func test_an_unknown_body_falls_back_to_the_first() -> void:
	assert_eq(manager.create_profile("Bo", &"body.nope", false), "")
	assert_eq(manager.get_profile("Bo").body_id, "body.test_a")


func test_without_content_no_profile_is_created() -> void:
	manager.game_config = GameConfig.new()
	assert_ne(manager.create_profile("Cy", &"body.test_a", false), "")
	assert_true(manager.profiles().is_empty())


func test_the_run_sink_commits_and_deletes_through_the_manager() -> void:
	assert_eq(manager.create_profile("Ana", &"body.test_a", true), "")
	var sink := manager.run_sink()
	assert_true(sink is SaveSink)
	var working := manager.get_profile("Ana")
	working.level = 4
	working.visited.append("dungeon.basicruins#20261022")
	assert_eq(sink.commit_run(working, [{"slot": 0, "item": "item.gold", "count": 30}]), "")
	assert_eq(manager.get_profile("Ana").level, 4)
	assert_eq(manager.stash_records(), [{"slot": 0, "item": "item.gold", "count": 30}])
	var reloaded := Fixtures.service(store)
	assert_true(reloaded.get_profile("Ana").has_visited("dungeon.basicruins#20261022"), "it reached the file")
	assert_ne(sink.delete_profile("Nobody"), "")
	assert_eq(sink.delete_profile("Ana"), "")
	assert_null(manager.get_profile("Ana"))
	store.fail_writes = true
	assert_ne(sink.commit_run(working, []), "", "errors come back through the sink")


func test_a_saved_run_outcome_clears_the_run_marker() -> void:
	# DECISIONS S5: once the leave commit (or the ironman deletion) is on disk, a crash before run_ended must not
	# count as an unclean exit, or a saved ironman would be deleted at the next launch.
	assert_eq(manager.create_profile("Iron", &"body.test_a", true), "")
	assert_eq(manager.create_profile("Lost", &"body.test_a", true), "")
	var sink := manager.run_sink()
	manager.begin_run_marker("Iron", true, "dungeon.basicruins#1")
	store.fail_on("write", SaveService.SAVE_KEY + FileStore.TMP_SUFFIX)
	assert_ne(sink.commit_run(manager.get_profile("Iron"), []), "")
	assert_true(store.exists(SaveService.MARKER_KEY), "a failed commit keeps the marker: the run goes on")
	store.clear_faults()
	assert_eq(sink.commit_run(manager.get_profile("Iron"), []), "")
	assert_false(store.exists(SaveService.MARKER_KEY), "the leave is saved: nothing is in progress any more")
	var next_launch := SaveManagerScript.new()
	next_launch.game_config = manager.game_config
	next_launch.use_store(store)
	assert_eq(next_launch.resolve_unclean_run(), {})
	assert_not_null(next_launch.get_profile("Iron"), "the saved ironman survives the next launch")
	next_launch.free()
	manager.begin_run_marker("Lost", true, "dungeon.basicruins#2")
	assert_eq(sink.delete_profile("Lost"), "")
	assert_false(store.exists(SaveService.MARKER_KEY), "the death is applied: no interrupted run to report")
	manager.begin_run_marker("Iron", true, "dungeon.basicruins#3")
	assert_eq(manager.commit_run(manager.get_profile("Iron"), []), "")
	assert_true(store.exists(SaveService.MARKER_KEY), "only the run's own sink ends the run")


func test_load_notices_pass_through() -> void:
	store.files[SaveService.SAVE_KEY] = "{ broken"
	manager.use_store(store)
	var notices := manager.load_notices()
	assert_eq(notices.size(), 1)
	assert_eq(notices[0]["kind"], SaveService.NOTICE_RESET)
	assert_eq(manager.last_load_warning(), notices[0]["text"])


func test_rename_through_the_manager() -> void:
	assert_eq(manager.create_profile("Ana", &"body.test_a", false), "")
	var emitted := [0]
	manager.profiles_changed.connect(func() -> void: emitted[0] += 1)
	assert_eq(manager.rename_profile("ana", "Anabel"), "")
	assert_eq(emitted[0], 1)
	assert_null(manager.get_profile("Ana"))
	assert_eq(manager.get_profile("ANABEL").name, "Anabel")
	assert_eq(manager.rename_profile("Anabel", ""), "Names need 1 to 20 characters.")
	assert_eq(emitted[0], 1, "a refused rename changes nothing")
	assert_eq(Fixtures.service(store).profiles()[0].name, "Anabel", "it reached the file")


func test_end_run_records_the_run_once() -> void:
	SaveManager.use_store(store)
	var saved_selection := App.selection
	var saved_result := App.last_result
	var saved_menu := App.menu_scene_path
	App.menu_scene_path = MISSING_SCENE
	var service := Fixtures.service(store)
	assert_eq(service.create_profile(PlayerProfile.create("Ana", "body.test_a", false, "2026-10-22")), "")
	SaveManager.reload()
	App.selection = RunSelection.make("Ana", &"dungeon.basicruins", 20261022, Enums.DungeonKind.DAILY, true,
			"2026-10-22")
	var result := RunResult.new()
	result.profile_name = "Ana"
	result.end = Enums.RunEnd.LEFT_SAVED
	result.kind = Enums.DungeonKind.DAILY
	App.end_run(result)
	App.end_run(result)
	var record := SaveManager.get_profile("Ana").record
	assert_eq(record["runs"], 1, "the same result is counted once")
	assert_eq(record["dailies_completed"], 1)
	assert_eq(record["last_daily"], "2026-10-22", "the selection's date")
	assert_true(int(record["last_played"]) > 0)
	assert_eq(App.last_result, result)
	App.selection = saved_selection
	App.last_result = saved_result
	App.menu_scene_path = saved_menu
	SaveManager.use_store(UserFileStore.new(SaveManager.SAVE_DIR))


func test_record_run_and_prefs() -> void:
	assert_eq(manager.create_profile("Ana", &"body.test_a", false), "")
	var result := RunResult.new()
	result.profile_name = "Ana"
	result.end = Enums.RunEnd.LEFT_SAVED
	result.kind = Enums.DungeonKind.DAILY
	assert_eq(manager.record_run(result, "2026-10-22"), "")
	var record := manager.get_profile("Ana").record
	assert_eq(record["runs"], 1)
	assert_eq(record["dailies_completed"], 1)
	assert_eq(record["last_daily"], "2026-10-22")
	result.profile_deleted = true
	assert_eq(manager.record_run(result, "2026-10-23"), "")
	assert_eq(manager.get_profile("Ana").record["runs"], 1, "a deleted profile records nothing")
	assert_eq(manager.save_prefs("Ana", {"hotbar": [null]}), "")
	assert_eq(manager.get_profile("Ana").prefs, {"hotbar": [null]})


func test_the_marker_through_the_manager() -> void:
	assert_eq(manager.create_profile("Iron", &"body.test_a", true), "")
	manager.begin_run_marker("Iron", true, "dungeon.basicruins#7")
	assert_true(store.exists(SaveService.MARKER_KEY))
	var next_launch := SaveManagerScript.new()
	next_launch.game_config = manager.game_config
	next_launch.use_store(store)
	assert_eq(next_launch.unclean_run()["name"], "Iron")
	var info := next_launch.resolve_unclean_run()
	assert_true(info["profile_deleted"])
	assert_null(next_launch.get_profile("Iron"))
	next_launch.free()
	manager.end_run_marker()
	assert_false(store.exists(SaveService.MARKER_KEY))


func test_a_recovered_load_is_reported() -> void:
	store.files[SaveService.SAVE_KEY] = "{ broken"
	manager.use_store(store)
	assert_ne(manager.last_load_warning(), "")
	assert_true(manager.profiles().is_empty())


func test_the_autoload_uses_the_save_folder() -> void:
	assert_eq(SaveManager.SAVE_PATH, SaveManager.SAVE_DIR.path_join(SaveService.SAVE_KEY))
	assert_eq(SaveManager.MARKER_PATH, SaveManager.SAVE_DIR.path_join(SaveService.MARKER_KEY))
	assert_true(SaveManager.save_folder().is_absolute_path())
	assert_true(SaveManager.run_sink() is SaveSink)


func test_notices_are_queued_in_order_and_taken_once() -> void:
	App.take_notices()
	assert_false(App.has_notices())
	App.push_notice(&"save_recovered", "Save recovered", "The backup was loaded.", &"warning")
	App.push_notice(&"ironman_lost", "Ironman lost", "Iron was deleted.", &"danger")
	assert_true(App.has_notices())
	App.push_notice(&"save_reset", "New save started", "A new save was started.", &"danger", "C:/saves")
	var notices := App.take_notices()
	assert_eq(notices.size(), 3)
	assert_eq(notices[0]["kind"], &"save_recovered")
	assert_eq(notices[0]["folder"], "", "no [Open folder] button by default")
	assert_eq(notices[1]["tone"], &"danger")
	assert_eq(notices[2]["folder"], "C:/saves", "UI_DESIGN 4.1: the [Open folder] button's folder")
	assert_false(App.has_notices())
	assert_true(App.take_notices().is_empty())


func test_the_dev_profile_never_matches_a_stored_name() -> void:
	assert_true(App.DEV_PROFILE_NAME.length() > SaveService.NAME_MAX_LENGTH)
	if not ResourceLoader.exists(DB.CONFIG_PATH):
		return
	var selection := App.dev_selection()
	assert_eq(selection.profile_name, App.DEV_PROFILE_NAME)
	assert_eq(selection.run_seed, App.DEV_SEED)
	assert_eq(selection.kind, Enums.DungeonKind.RANDOM)
	assert_false(selection.from_network)
	var profile := App.dev_profile()
	assert_eq(profile.name, App.DEV_PROFILE_NAME)
	assert_eq(profile.level, 1)


func test_scene_requests_for_missing_scenes_stay_put() -> void:
	var saved_selection := App.selection
	var saved_result := App.last_result
	var saved_menu := App.menu_scene_path
	var saved_dungeon := App.dungeon_scene_path
	App.menu_scene_path = MISSING_SCENE
	App.dungeon_scene_path = MISSING_SCENE
	var scene := tree.current_scene
	var selection := RunSelection.make("Nobody here", &"dungeon.test", 5, Enums.DungeonKind.RANDOM)
	App.start_run(selection)
	assert_eq(App.selection, selection, "the selection is kept for the dungeon scene")
	assert_false(App.is_changing_scene())
	var result := RunResult.new()
	result.profile_name = "Nobody here"
	result.end = Enums.RunEnd.DIED
	App.end_run(result)
	assert_eq(App.last_result, result)
	App.go_to_menu()
	await wait_frames(2)
	assert_eq(tree.current_scene, scene, "the test runner is still the scene")
	App.selection = saved_selection
	App.last_result = saved_result
	App.menu_scene_path = saved_menu
	App.dungeon_scene_path = saved_dungeon


func test_a_menu_request_during_a_scene_change_is_kept() -> void:
	# A dungeon scene that ends its run (or cannot start) during the fade-in must still reach the menu.
	var saved_menu := App.menu_scene_path
	var saved_dungeon := App.dungeon_scene_path
	var saved_selection := App.selection
	App.menu_scene_path = MISSING_SCENE
	App.dungeon_scene_path = MISSING_SCENE
	App._changing = true
	App.start_run(RunSelection.make("Nobody here", &"dungeon.test", 9, Enums.DungeonKind.RANDOM))
	assert_eq(App.selection, saved_selection, "a second start during a change is ignored")
	App.go_to_menu()
	assert_eq(App._pending_path, MISSING_SCENE, "the menu request waits for the change")
	App._finish_change()
	assert_false(App.is_changing_scene())
	assert_eq(App._pending_path, "", "the queued request ran (the missing menu kept the current scene)")
	App._finish_change()
	assert_false(App.is_changing_scene(), "nothing queued: nothing happens")
	App.menu_scene_path = saved_menu
	App.dungeon_scene_path = saved_dungeon


func test_audio_reports_its_cues() -> void:
	var cues: Array[StringName] = []
	var listener := func(cue: StringName) -> void: cues.append(cue)
	Audio.cue_played.connect(listener)
	Audio.play(&"ui_click")
	Audio.play(&"hit_flesh")
	Audio.cue_played.disconnect(listener)
	assert_eq(cues, [&"ui_click", &"hit_flesh"])
