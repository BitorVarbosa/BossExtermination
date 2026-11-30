extends TestCase
## The dungeon scene and the run's dialogs (M15; FILE_MANIFEST contracts 1-3; UI_DESIGN 4.16-4.18, 4.20, 6.7, Appendix
## B 9): DungeonScene.start_run binds everything in order and plays the opening; a dev run starts by itself; the leave
## dialog with a failing then a succeeding save sink; the descend prompt's conditions; the escape menu and abandon; the
## quit request; the death darkening and its skip; the cell context menu consumes its dismissing click.

var _stage: PlayStage


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


func _press(dialog: GameDialog, id: StringName) -> void:
	assert_not_null(dialog, "a dialog is open")
	if dialog != null:
		dialog.press(id)


# Waits until the scene handed a result on (at most [param seconds]).
func _until_ended(seconds: float = 3.0) -> void:
	var waited := 0.0
	while _stage.ended.is_empty() and waited < seconds:
		await wait_frames(1)
		waited += tree.root.get_process_delta_time()


func test_start_run_binds_everything_and_plays_the_opening() -> void:
	var old_size := tree.root.size
	tree.root.size = PlayStage.CANVAS
	var scene := PlayStage.SCENE.instantiate() as DungeonScene
	scene.auto_start = false
	var started: Array = []
	scene.run_started.connect(func(bound: DungeonContext) -> void: started.append(bound))
	tree.root.add_child(scene)
	assert_false(scene.is_running())
	var profile := RunFixture.kit_profile()
	var selection := RunSelection.make(profile.name, DB.config.default_run.id, RunFixture.SEED,
			Enums.DungeonKind.RANDOM, false, "")
	scene.start_run(selection, profile, [], FakeSaveSink.new(), true)
	assert_true(scene.is_running())
	assert_eq(started.size(), 1)
	var ctx := scene.context
	assert_eq(started[0], ctx)
	for part: Variant in [ctx.run, ctx.queries, ctx.world, ctx.replay, ctx.router, ctx.input, ctx.world_input,
			ctx.travel, ctx.targeting, ctx.look, ctx.hints, ctx.dialogs, ctx.hud, ctx.windows, ctx.hotbar, ctx.messages]:
		assert_not_null(part)
	assert_eq(ctx.scene, scene)
	assert_true(ctx.dev_run)
	assert_not_null(ctx.run.player, "bind came after start()")
	for handler: StringName in [&"world", &"direction_prompt", &"targeting", &"look", &"mover", &"buffer", &"window"]:
		assert_true(ctx.router.has_handler(handler), "the %s handler is registered" % handler)
	assert_true(ctx.replay.is_busy() or ctx.replay.pending_batches() > 0, "the opening batch plays")
	await wait_frames(30)
	assert_not_null(ctx.world.hero_view(), "the opening's SPAWNs made the hero's view")
	assert_true(ctx.run.round_resolved.is_connected(ctx.replay.play), "contract 2: round_resolved -> replay.play")
	scene.get_parent().remove_child(scene)
	scene.free()
	tree.root.size = old_size
	Overlay.reset()


func test_a_scene_that_runs_alone_starts_a_dev_run() -> void:
	var old_selection: RunSelection = App.selection
	App.selection = null
	var old_size := tree.root.size
	tree.root.size = PlayStage.CANVAS
	var scene := PlayStage.SCENE.instantiate() as DungeonScene
	scene.end_handler = func(_r: RunResult) -> void: pass
	tree.root.add_child(scene)
	assert_true(scene.is_running(), "auto_start with no selection: App.dev_selection()")
	assert_true(scene.context.dev_run)
	assert_eq(scene.context.run.profile.name, App.DEV_PROFILE_NAME)
	scene.get_parent().remove_child(scene)
	scene.free()
	App.selection = old_selection
	tree.root.size = old_size
	Overlay.reset()


func test_the_leave_dialog_with_a_failing_then_a_succeeding_save() -> void:
	_stage = PlayStage.make(tree)
	var door := _stage.fx.interactable(Enums.InteractKind.EXIT)
	assert_not_null(door, "the exit door is beside the arrival point")
	_stage.teleport(door.cell)
	_stage.sink.commit_error = "The disk is full."
	assert_true(_stage.ctx.world_input.perform(&"leave"))
	var dialog := PlayStage.top_dialog()
	assert_not_null(dialog)
	assert_eq(dialog.spec.title, RunDialogs.LEAVE_TITLE)
	assert_eq(dialog.spec.lines[0]["text"], "Your progress will be saved.")
	assert_eq(dialog.spec.focus_id, &"leave", "Enter = Yes")
	assert_eq(dialog.spec.cancel_id, &"stay", "Esc = No")
	_press(dialog, &"leave")
	assert_true(dialog.is_busy(), "busy while saving")
	await wait_frames(3)
	assert_eq(_stage.sink.commit_count(), 1)
	assert_false(_stage.run.ended, "a failed save keeps the run")
	assert_true(is_instance_valid(dialog) and dialog.is_inside_tree(), "the dialog stays open")
	assert_false(dialog.is_busy())
	assert_eq(dialog.spec.button_with(&"leave").get("text", ""), "Try again")
	assert_eq(dialog.spec.button_with(&"stay").get("text", ""), "Stay")
	assert_true(PlayStage.toast_texts().has("Could not save: The disk is full."))
	_stage.sink.commit_error = ""
	_press(dialog, &"leave")
	await wait_frames(3)
	assert_eq(_stage.sink.commit_count(), 2)
	assert_true(_stage.run == null or _stage.run.ended)
	await _until_ended()
	assert_eq(_stage.ended.size(), 1, "the end transition handed the result on")
	if not _stage.ended.is_empty():
		assert_eq(_stage.ended[0].end, Enums.RunEnd.LEFT_SAVED)
		assert_true(_stage.ended[0].saved)
	assert_false(_stage.scene.is_running())
	assert_null(_stage.scene.context, "the context was disposed")


func test_a_saved_leave_fades_to_black_before_the_result_is_handed_on() -> void:
	# Contract 3, 4.20: the leave fade reaches the void (0.4 s) before App.end_run.
	_stage = PlayStage.make(tree)
	var curtain := _stage.scene.get_node("%CurtainRect") as ColorRect
	var alpha_at_end: Array[float] = []
	_stage.scene.end_handler = func(result: RunResult) -> void:
		alpha_at_end.append(curtain.color.a)
		_stage.ended.append(result)
	_stage.teleport(_stage.fx.interactable(Enums.InteractKind.EXIT).cell)
	_stage.ctx.world_input.perform(&"leave")
	_press(PlayStage.top_dialog(), &"leave")
	await wait_frames(3)
	assert_true(_stage.run == null or _stage.run.ended)
	await _until_ended()
	assert_eq(alpha_at_end.size(), 1)
	if not alpha_at_end.is_empty():
		assert_near(alpha_at_end[0], 1.0, 0.01, "black before the summary")


func test_leaving_the_tree_lets_the_window_close_again() -> void:
	# Known item 4 (M16): the scene turns auto-accept-quit off during a run and back on when it leaves the tree.
	_stage = PlayStage.make(tree)
	assert_false(tree.auto_accept_quit, "a close request asks first during a run")
	_stage.dispose()
	_stage = null
	assert_true(tree.auto_accept_quit, "restored when the scene left the tree")


func test_staying_cancels_the_leave_request() -> void:
	_stage = PlayStage.make(tree)
	_stage.teleport(_stage.fx.interactable(Enums.InteractKind.EXIT).cell)
	_stage.ctx.world_input.perform(&"leave")
	_press(PlayStage.top_dialog(), &"stay")
	assert_false(Overlay.has_modal())
	assert_eq(_stage.run.confirm_leave().error, RunSession.NO_REQUEST_REASON, "the request was dropped")
	assert_false(_stage.run.ended)


func test_the_descend_prompt_shows_only_with_seen_loot_or_the_setting() -> void:
	# Milestone 22 step 2 (DECISIONS LV11; UI_DESIGN 34.3): on the ladder the prompt is the descent dialog; a level-15
	# hero is not below floor 2's band (7 to 11), so the setting decides as before, with the band's lines.
	_stage = _descent_stage(15)
	assert_eq(_stage.ctx.queries.loot_left()["chests"], 0)
	_stage.ctx.dialogs.try_descend()
	assert_false(Overlay.has_modal(), "no loot seen: no prompt")
	assert_eq(_stage.run.floor_index, 1, "went down at once")
	_stage.dispose()
	_stage = _descent_stage(15)
	_stage.spawn(&"prop.chest", Vector2i(6, 3))
	_stage.ctx.dialogs.try_descend()
	var dialog := PlayStage.top_dialog()
	assert_not_null(dialog, "seen loot: the prompt")
	if dialog != null:
		assert_eq(dialog.spec.title, "Floor 2 · Levels 7 to 11")
		assert_eq(dialog.spec.lines[0]["text"], "Recommended for a party of levels 7 to 11.")
		assert_eq(dialog.spec.lines[3]["text"], "You leave loot you have seen on this floor: 1 unopened chest.")
		assert_eq(dialog.spec.focus_id, &"down", "Enter goes down")
	assert_eq(_stage.run.floor_index, 0)
	_press(dialog, &"down")
	assert_eq(_stage.run.floor_index, 1, "Descend descends (1 turn, G6)")
	_stage.dispose()
	var old: Variant = Settings.get_value(Settings.CONFIRM_DESCEND)
	Settings.set_value(Settings.CONFIRM_DESCEND, Settings.CONFIRM_DESCEND_ALWAYS)
	_stage = _descent_stage(15)
	_stage.ctx.dialogs.try_descend()
	dialog = PlayStage.top_dialog()
	assert_not_null(dialog, "the Always setting asks every time")
	if dialog != null:
		assert_eq(dialog.spec.lines[3]["text"], "You can't come back up. Health and mana do not refill.")
	_press(dialog, &"stay")
	assert_eq(_stage.run.floor_index, 0, "Stay stays")
	Settings.set_value(Settings.CONFIRM_DESCEND, old)
	_stage.dispose()
	# A level-1 hero is below floor 2's band: the dialog always opens, without loot or the setting.
	_stage = _descent_stage(1)
	_stage.ctx.dialogs.try_descend()
	dialog = PlayStage.top_dialog()
	assert_not_null(dialog, "above the party: the dialog always opens (LV11)")
	if dialog != null:
		assert_eq(dialog.spec.title, "Floor 2 · Levels 7 to 11")
		assert_eq(dialog.spec.title_variation, &"GapHeadingDeadly", "11 against a level-1 hero")
		assert_eq(dialog.spec.lines[2]["text"], RunDialogs.EXIT_REMINDER)
		assert_eq(dialog.spec.lines.size(), 3, "no loot, not Always: the band's lines alone")
	_press(dialog, &"stay")
	assert_eq(_stage.run.floor_index, 0)


# A daily of a level-[param level] hero on a small arena with the stairs under the hero (milestone 22 step 2).
func _descent_stage(level: int) -> PlayStage:
	var profile := RunFixture.kit_profile()
	profile.level = level
	var stage := PlayStage.make(tree, RunFixture.SEED, false, false, true, profile)
	stage.open_arena(12, 7, Vector2i(2, 3))
	stage.spawn(&"prop.stairs", Vector2i(2, 3))
	return stage


func test_the_escape_menu_and_abandon_end_the_run() -> void:
	_stage = PlayStage.make(tree)
	_stage.open_arena(10, 6, Vector2i(2, 2))
	_stage.tap(KEY_ESCAPE)
	var menu := PlayStage.top_dialog()
	assert_not_null(menu, "Esc with nothing to close: the escape menu")
	if menu == null:
		return
	assert_eq(menu.spec.title, RunDialogs.MENU_TITLE)
	assert_true(menu.spec.vertical, "stacked buttons")
	assert_eq(menu.spec.width, 280)
	assert_eq(menu.spec.focus_id, &"resume")
	assert_true(str(menu.spec.lines[0]["text"]).begins_with("Random · "), menu.spec.lines[0]["text"])
	_press(menu, &"abandon")
	var confirm := PlayStage.top_dialog()
	assert_true(confirm != null and confirm != menu, "the abandon confirmation opens above the menu")
	if confirm == null:
		return
	assert_eq(confirm.spec.focus_id, &"keep", "Enter is safe")
	_press(confirm, &"abandon")
	await _until_ended()
	assert_eq(_stage.ended.size(), 1)
	if not _stage.ended.is_empty():
		assert_eq(_stage.ended[0].end, Enums.RunEnd.ABANDONED)
	assert_false(Overlay.has_modal(), "every run dialog closed")


func test_a_late_run_ended_listener_sees_a_live_session_on_an_abandon() -> void:
	# Wave-4 integration fix: an abandon has no replay to wait for and no curtain, and the scene used to dispose the
	# session inside RunSession.run_ended, so a listener connected after start_run (the autoplay, the e2e harness) read a
	# run whose turns and player were already null. The end now starts a frame later, after every listener ran and after
	# abandon() returned.
	_stage = PlayStage.make(tree)
	var run := _stage.run
	var seen: Array[bool] = []
	run.run_ended.connect(func(_r: RunResult) -> void:
		seen.append(run.turns != null and run.player != null and run.registry != null))
	var result := run.abandon()
	assert_eq(seen, [true] as Array[bool], "the late listener saw a live session")
	assert_eq(result.end, Enums.RunEnd.ABANDONED)
	assert_true(_stage.ended.is_empty(), "nothing handed on inside the emission")
	assert_not_null(_stage.scene.context, "abandon() returned before the scene disposed anything")
	assert_true(_stage.scene.is_running())
	await _until_ended()
	assert_eq(_stage.ended.size(), 1, "handed on once, a frame later")
	assert_null(_stage.scene.context, "then disposed")
	assert_false(_stage.scene.is_running())


func test_a_late_run_ended_listener_sees_a_live_session_on_a_revisit_leave() -> void:
	# The same for a leave on a revisit (LEFT_UNSAVED: nothing to save, no fade).
	_stage = PlayStage.make(tree)
	var run := _stage.run
	run.profile.visited.append(run.dungeon_id)
	_stage.teleport(_stage.fx.interactable(Enums.InteractKind.EXIT).cell)
	var seen: Array[bool] = []
	run.run_ended.connect(func(_r: RunResult) -> void:
		seen.append(run.turns != null and run.player != null and run.queries != null))
	assert_eq(run.request_leave(), "")
	var outcome := run.confirm_leave()
	assert_true(outcome.ok)
	assert_eq(outcome.result.end, Enums.RunEnd.LEFT_UNSAVED)
	assert_eq(seen, [true] as Array[bool], "the late listener saw a live session")
	assert_not_null(_stage.scene.context, "confirm_leave() returned before the scene disposed anything")
	await _until_ended()
	assert_eq(_stage.ended.size(), 1)
	if not _stage.ended.is_empty():
		assert_eq(_stage.ended[0].end, Enums.RunEnd.LEFT_UNSAVED)
	assert_null(_stage.scene.context)


func test_settings_open_above_the_escape_menu_and_back_returns_to_it() -> void:
	# Wave-4 integration (decision): the escape menu stays under the in-run Settings, as under Help and the abandon
	# confirmation (UI_DESIGN 2.4: one modal stack, a dialog opened from the escape menu lands above it), so Back and Esc
	# return to it; Settings' opaque backdrop keeps it out of sight meanwhile.
	_stage = PlayStage.make(tree)
	_stage.open_arena(10, 6, Vector2i(2, 2))
	_stage.tap(KEY_ESCAPE)
	var menu := PlayStage.top_dialog()
	assert_not_null(menu, "the escape menu")
	if menu == null:
		return
	_press(menu, &"settings")
	var settings := Overlay.top_modal() as SettingsScreen
	assert_not_null(settings, "Settings opens above the menu")
	if settings == null:
		return
	assert_eq(Overlay.modals().size(), 2, "the menu stays under it")
	var backdrop := settings.backdrop()
	assert_true(backdrop != null and backdrop.color.a == 1.0, "opaque: the menu never shows through")
	settings.go_back()
	assert_eq(Overlay.top_modal(), menu, "Back returns to the escape menu")
	_press(menu, &"resume")
	assert_false(Overlay.has_modal(), "Resume closes it")


func test_an_ironman_abandon_needs_a_hold() -> void:
	_stage = PlayStage.make(tree, RunFixture.SEED, false, true)
	_stage.ctx.dialogs.open_abandon()
	var dialog := PlayStage.top_dialog()
	assert_not_null(dialog)
	if dialog != null:
		assert_eq(dialog.spec.button_with(&"abandon")["style"], DialogSpec.STYLE_HOLD)
		assert_true(dialog.spec.danger)
		assert_eq(dialog.spec.lines[1]["text"], "IRONMAN: abandoning counts as a death. Tester will be deleted.")


func test_the_close_request_asks_then_abandons_and_quits() -> void:
	_stage = PlayStage.make(tree)
	_stage.scene.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var dialog := PlayStage.top_dialog()
	assert_not_null(dialog, "the quit dialog")
	if dialog == null:
		return
	assert_eq(dialog.spec.title, RunDialogs.QUIT_TITLE)
	_press(dialog, &"quit")
	await _until_ended()
	assert_eq(_stage.quits, 1, "quit after the abandon")
	assert_eq(_stage.ended.size(), 1)
	if not _stage.ended.is_empty():
		assert_eq(_stage.ended[0].end, Enums.RunEnd.ABANDONED)


func _kill_hero() -> void:
	_stage.open_arena(8, 5, Vector2i(2, 2))
	_stage.spawn(&"enemy.goblin", Vector2i(3, 2))
	_stage.spawn(&"enemy.goblin", Vector2i(2, 3))
	_stage.spawn(&"enemy.goblin", Vector2i(3, 3))
	_stage.hero().stats.hp.current = 1.0
	for _i in 6:
		if _stage.run.ended:
			break
		_stage.ctx.input.request_action(WaitAction.new())
		_stage.finish_replay()


# The death darkening's tween, held as soon as it exists so the test steps it by hand. It starts on the first frame
# after the test's long synchronous step (the stage, the arena, the rounds), and that frame steps it by the whole
# step's length: on a loaded computer the 0.8 s darkening ended before any sample (docs/status/test_gate.md). The
# scene waits while the tween runs, so it is held with a zero speed scale: a paused tween no longer runs and would end
# the wait at once. The poll resumes after the scene's own frame wait (connected first), before the frame's tweens
# are processed, so the hold comes before any step: null (after a failed assertion) when no darkening started.
func _held_darkening() -> Tween:
	await wait_until(func() -> bool: return _darkening() != null or not _stage.ended.is_empty(), 3.0)
	var darkening := _darkening()
	assert_true(darkening != null and darkening.is_running(), "the death starts the darkening")
	if darkening == null:
		return null
	darkening.set_speed_scale(0.0)
	return darkening


func _darkening() -> Tween:
	var darkening := _stage.scene.get(&"_curtain_tween") as Tween
	return darkening if darkening != null and darkening.is_valid() else null


# Steps the held [param darkening] by [param seconds] (custom_step honours the speed scale).
func _step_darkening(darkening: Tween, seconds: float) -> void:
	darkening.set_speed_scale(1.0)
	darkening.custom_step(seconds)
	darkening.set_speed_scale(0.0)


func test_a_death_plays_its_beats_then_darkens_to_half() -> void:
	_stage = PlayStage.make(tree)
	_kill_hero()
	assert_true(_stage.run.ended, "the goblins killed the hero")
	_stage.finish_replay()
	var curtain := _stage.scene.get_node("%CurtainRect") as ColorRect
	var darkening := await _held_darkening()
	assert_true(curtain.visible, "the darkening started")
	if darkening == null:
		return
	assert_near(curtain.color.a, 0.0, 0.001, "held before its first step")
	_step_darkening(darkening, 0.4)
	assert_near(curtain.color.a, 0.25, 0.01, "a quarter dark after 0.4 s")
	await wait_frames(2)
	assert_true(_stage.ended.is_empty(), "it takes 0.8 s")
	_step_darkening(darkening, 1.0)
	await _until_ended(3.0)
	assert_eq(_stage.ended.size(), 1)
	if not _stage.ended.is_empty():
		assert_eq(_stage.ended[0].end, Enums.RunEnd.DIED)
	assert_near(curtain.color.a, 0.5, 0.01, "darkened to 50 %")


func test_a_key_after_0_4_s_skips_the_darkening() -> void:
	# The darkening is held, so only the skip can end the wait (on the real clock, as UiMotion.now()).
	_stage = PlayStage.make(tree)
	_kill_hero()
	_stage.finish_replay()
	var darkening := await _held_darkening()
	if darkening == null:
		return
	var curtain := _stage.scene.get_node("%CurtainRect") as ColorRect
	_stage.tap(KEY_SPACE)
	await wait_frames(2)
	assert_true(_stage.ended.is_empty(), "a key before 0.4 s does not skip")
	await wait_seconds(0.45)
	_stage.tap(KEY_SPACE)
	await wait_frames(2)
	assert_eq(_stage.ended.size(), 1, "a key after 0.4 s skips the wait")
	assert_near(curtain.color.a, 0.5, 0.01, "to the darkening's end")


func test_the_cell_menu_consumes_its_dismissing_click() -> void:
	_stage = PlayStage.make(tree)
	_stage.open_arena(12, 7, Vector2i(2, 3))
	var entries := _stage.ctx.world_input.context_entries(Vector2i(6, 3))
	assert_eq(entries[0]["text"], "Travel here")
	assert_eq(entries[1]["text"], "Look here")
	var own := _stage.ctx.world_input.context_entries(Vector2i(2, 3))
	assert_eq(own[0]["text"], "Wait a turn")
	assert_eq(own[0]["hint"], "1 TURN")
	_stage.ctx.world_input.open_cell_menu(Vector2i(6, 3), Vector2(200, 200))
	assert_true(Overlay.is_context_menu_open())
	var rounds := _stage.round_index()
	var cell := _stage.hero().cell
	tree.root.push_input(PlayStage.button_event(MOUSE_BUTTON_LEFT, Vector2(40, 40)))
	tree.root.push_input(PlayStage.button_event(MOUSE_BUTTON_LEFT, Vector2(40, 40), false))
	await wait_frames(2)
	assert_false(Overlay.is_context_menu_open(), "an outside click closes it")
	assert_eq(_stage.round_index(), rounds, "and does not move the hero")
	assert_eq(_stage.hero().cell, cell)
	assert_false(_stage.ctx.travel.is_active())
	_stage.ctx.world_input.open_cell_menu(Vector2i(6, 3), Vector2(200, 200))
	_stage.tap(KEY_ESCAPE)
	assert_false(Overlay.is_context_menu_open(), "Esc closes it")
	assert_false(Overlay.has_modal(), "and only it")
