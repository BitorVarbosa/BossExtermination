extends TestCase
## The meta autoloads: App (notices, dev selection and profile, scene requests that must not leave the test runner,
## end_run bookkeeping) and Audio. BE phase A2 removed SaveManager and its tests.

const MISSING_SCENE := "res://tests/__missing_scene__.tscn"


func test_end_run_keeps_the_result() -> void:
	var saved_selection := App.selection
	var saved_result := App.last_result
	var saved_menu := App.menu_scene_path
	App.menu_scene_path = MISSING_SCENE
	App.selection = RunSelection.make("Ana", &"dungeon.basicruins", 20261022)
	var result := RunResult.new()
	result.profile_name = "Ana"
	result.end = Enums.RunEnd.LEFT_SAVED
	App.end_run(result)
	assert_eq(App.last_result, result, "the summary's result (BE phase A2: no play record is written)")
	App.selection = saved_selection
	App.last_result = saved_result
	App.menu_scene_path = saved_menu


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


func test_the_dev_selection_and_profile_are_the_default_hero_s() -> void:
	if not ResourceLoader.exists(DB.CONFIG_PATH):
		return
	var selection := App.dev_selection()
	assert_eq(selection.profile_name, App.DEV_PROFILE_NAME)
	assert_eq(selection.run_seed, App.DEV_SEED)
	assert_eq(selection.config_id, DB.config.default_run.id)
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
	var selection := RunSelection.make("Nobody here", &"dungeon.test", 5)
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
	App.start_run(RunSelection.make("Nobody here", &"dungeon.test", 9))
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
