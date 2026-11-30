extends TestCase
## M17's end-to-end tests (ARCHITECTURE §13, §14; DECISIONS U1; UI_DESIGN 4.1-4.6, 4.16, 4.17, 4.20): the whole game
## played as a player plays it, through the REAL App scene flow (boot, main menu, dungeon, run summary), the real menu
## screens, the real dungeon scene with its HUD, windows, dialogs and input nodes. IntegrationFlow
## (tests/fakes/integration_flow.gd) drives it: key events through the root viewport, RunPlayBot's turns through
## PlayerInput.request_action, and waits by real time for fades and replays. RunInvariants checks the run after every
## round.
##
## The flows: a new player (boot, the start screen, a run with the default hero, a few rounds, the leave dialog, the
## summary, back to the start screen); a death (the darkening, the death recap, Replay seed); the escape menu's
## abandon; closing the window mid-run; the settings across a restart of the autoload, with the UI scale applied.
## BE phase A2 removed DD's flows of the saves (character creation, the daily and its revisit, ironman deletions, the
## shared stash, the run marker, a damaged save, every profile field through the file).
##
## Test setups that are not a player's doing, and why: a death run makes the hero frail (as the core integration
## test) so a reckless bot dies within a few dozen rounds; the start screen's seed roller is seeded so every run of the
## suite plays the same dungeon; closing the window replaces DungeonScene.quit_handler (its test hook) so the runner is
## not quit.
##
## Isolation: Settings writes to IntegrationFlow.SETTINGS_PATH (the game's own class over a real file, never the
## player's settings, even when the suite runs from the editor). Every test restores App, Settings, DisplayScale, the
## Overlay and the scene tree, and deletes the files it wrote. Run windowed with BE_E2E_CAPTURES=<folder> to save PNGs
## of the key moments (IntegrationFlow.capture).

## The seed of the start screen's seed roller (so the suite's runs are always the same dungeons).
const ROLLER_SEED := 4242
## The longest a reckless frail run may last before the test gives up on its death.
const DEATH_ROUNDS := 300
## The frail hero's Max Health malus (as tests/test_core_integration.gd's frail style).
const FRAIL_MALUS := -22.0
## The Settings script (the autoload has no class_name), for a second instance reading the same file.
const SettingsScript := preload("res://scripts/game/settings.gd")
## The DisplayScale script (its static factor rules, its settle limit for a window-mode change).
const DisplayScaleScript := preload("res://scripts/game/display_scale.gd")

var flow: IntegrationFlow = null


func before_each() -> void:
	flow = IntegrationFlow.open(tree)


func after_each() -> void:
	if flow != null:
		await flow.close()
	flow = null


# --- New player: the start screen, a run, leave, summary ------------------------------------------------------------


func test_a_new_player_starts_a_run_from_the_start_screen_and_leaves() -> void:
	var main := await flow.launch()
	if not _flow_ok("launch"):
		return
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME, "the game opens on the start screen")
	var home := main.screen_node(MainMenu.SCREEN_HOME) as StartScreen
	assert_not_null(home, "the home screen is the start screen")
	if home == null:
		return
	assert_eq(tree.root.gui_get_focus_owner(), home.start_button(), "Start run has the focus")
	await flow.capture("start_screen")
	home.seed_roller.seed = ROLLER_SEED
	await flow.tap(KEY_N)
	var scene := await flow.await_dungeon("N starts a run")
	if not _flow_ok("the run starts"):
		return
	var live := scene.context.run
	var selection := live.selection
	assert_eq(selection.profile_name, App.DEV_PROFILE_NAME, "the default hero plays")
	assert_eq(selection.config_id, DB.config.default_run.id, "the default dungeon")
	assert_eq(scene.context.hud.shown_state()["floor"], 0, "the HUD shows the first floor")
	var header := scene.context.hud.sidebar().header()
	assert_eq(header.texts()["name"], App.DEV_PROFILE_NAME, "the sidebar names the hero")
	await flow.capture("run_start")
	var start_profile := live.profile.to_dict()
	# A few rounds of play, then the walk to the exit door, all through PlayerInput.
	var bot := RunPlayBot.new(selection.run_seed)
	bot.leave_floor = 0
	bot.leave_after = 6
	bot.descend_after = 100000
	var played := await flow.play_until(bot, flow.at_exit.bind(bot), 120)
	assert_true(played >= 6, "a few rounds were played (%d)" % played)
	assert_true(bot.wants_to_leave(live), "the hero reached the exit door")
	if not bot.wants_to_leave(live):
		return
	var rounds := live.turns.round_index
	var kills := live.tracker.kills
	# The gate is idle once the round's blocking beats played; the turn counter follows at batch_finished, after the
	# trailing cues (UI_DESIGN 8.1). Since the treasury (GU2) the last round's trailing cues outlast the gate here.
	await flow.wait_until(func() -> bool: return header.texts()["turn"] == "Turn %d" % rounds,
			IntegrationFlow.STEP_TIMEOUT, "the sidebar's turn counter")
	assert_eq(header.texts()["turn"], "Turn %d" % rounds, "the sidebar's turn counter caught up with the run")
	assert_eq(scene.context.hud.shown_state()["level"], live.profile.level, "the HUD shows the hero's level")
	await flow.capture("run_at_exit")
	var info := live.leave_info()
	assert_near(info.multiplier, DB.config.progression.random_multiplier, 0.001, "the run's XP multiplier")
	var leave_xp := info.xp_reward
	# < asks to leave: the leave dialog states what is kept.
	await flow.press_action(&"leave")
	var dialog := await flow.await_run_dialog(&"leave", "< opens the leave dialog")
	if not _flow_ok("the leave dialog"):
		return
	var lines := _dialog_texts(dialog)
	assert_true(lines.has("The run ends here."), "%s" % lines)
	await flow.capture("leave_dialog")
	await flow.wait_seconds(0.3)
	await flow.tap(KEY_ENTER)
	var summary := await flow.await_summary("the leave ends on the run summary")
	if not _flow_ok("the summary"):
		return
	assert_eq(flow.finished.size(), 1, "one run was handed on")
	var result := flow.finished[0]
	assert_eq(result.end, Enums.RunEnd.LEFT_SAVED)
	assert_true(result.saved)
	assert_eq(result.profile_name, App.DEV_PROFILE_NAME)
	assert_eq(result.rounds, rounds, "the summary counts the rounds played")
	assert_eq(result.kills, kills)
	assert_eq(result.floors_reached, 1)
	assert_eq(result.leave_xp, leave_xp, "the leave reward of the leave dialog")
	assert_near(flow.curtain_alphas[0], 1.0, 0.01, "the leave fades to black")
	assert_eq(summary.headline()["text"], "ESCAPED")
	assert_eq(summary.subtitle(), RunSummaryScreen.mode_line(result), "the seed, the dungeon and the XP multiplier")
	assert_eq(summary.run_lines(), _expected_run_lines(result), "THE RUN shows the result's numbers")
	assert_eq(summary.saved_lines()[0], "Kept")
	await flow.capture("summary_escaped")
	# The hero as the run ended holds exactly what the summary counts.
	var kept: Dictionary = flow.ended_runs[0]["profile"]
	assert_eq(_total_xp(int(kept["level"]), int(kept["xp"])) - _total_xp(int(start_profile["level"]),
			int(start_profile["xp"])), result.xp_gained, "the summary's XP gained is the hero's, the leave reward included")
	assert_eq(int(kept["level"]) - int(start_profile["level"]), result.levels_gained, "and its level-ups")
	_check_found(summary, result)
	# Continue (Enter): back to the start screen. The menu is a new scene instance since the run.
	main = flow.menu()
	await flow.tap(KEY_ENTER)
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME, "Continue goes back to the start screen")
	assert_null(App.last_result, "the summary was continued")
	live = null
	scene = null
	await _assert_nothing_survives()
	_report()


# --- Death ----------------------------------------------------------------------------------------------------------


func test_a_reckless_hero_dies_and_the_seed_can_be_replayed() -> void:
	var main := await flow.open_menu()
	if not _flow_ok("the menu"):
		return
	var scene := await _start_run(main)
	if scene == null:
		return
	var live := scene.context.run
	var run_seed := live.selection.run_seed
	_make_frail(live)
	flow.instant_replay()
	var bot := RunPlayBot.new(run_seed)
	bot.reckless = true
	bot.descend_after = 40
	await flow.play_until(bot, flow.run_over, DEATH_ROUNDS)
	assert_true(live.ended, "the reckless hero died within %d rounds" % DEATH_ROUNDS)
	await flow.await_curtain(VisualTimings.defaults().death_darken_alpha, "the death darkening")
	await flow.capture("death_darkening")
	var summary := await flow.await_summary("the death ends on the run summary")
	if not _flow_ok("the death's summary"):
		return
	var result := flow.finished[0]
	assert_eq(result.end, Enums.RunEnd.DIED)
	assert_false(result.saved)
	assert_false(result.cause_of_death.is_empty(), "the killer is named")
	assert_near(flow.curtain_alphas[0], VisualTimings.defaults().death_darken_alpha, 0.01,
			"the death darkens the dungeon before the summary")
	assert_eq(summary.headline()["text"], "YOU DIED")
	assert_eq(summary.subtitle(), "Killed by %s on floor %d, turn %d." % [result.cause_of_death,
			maxi(1, result.floors_reached), result.rounds])
	assert_eq(summary.run_lines(), _expected_run_lines(result))
	var recap := summary.recap_lines()
	assert_true(recap.size() >= 1, "the death recap is shown")
	if recap.size() >= 1:
		assert_eq(recap[0], "Killing blow: %s." % result.cause_of_death)
	if not result.recent_hits.is_empty() and recap.size() >= 2:
		assert_eq(recap[1], "Last hits, oldest first: " + UiFormat.join(PackedStringArray(result.recent_hits)))
	assert_eq(summary.saved_lines(), PackedStringArray(["Nothing kept", "Death ends the run."]))
	assert_true(summary.button(&"replay_seed").visible, "Replay seed is offered")
	await flow.capture("summary_died")
	# Replay seed: the same seed starts at once; abandoning it leads back to a summary, then home.
	main = flow.menu()
	await flow.click_control(summary.button(&"replay_seed"))
	scene = await flow.await_dungeon("Replay seed starts the same seed")
	if not _flow_ok("the replayed seed"):
		return
	assert_eq(scene.context.run.selection.run_seed, run_seed, "the same seed")
	await _abandon_from_the_escape_menu()
	summary = await flow.await_summary("the replayed run's abandon")
	if not _flow_ok("the replayed run's summary"):
		return
	assert_eq(flow.finished[1].end, Enums.RunEnd.ABANDONED)
	main = flow.menu()
	await flow.tap(KEY_ENTER)
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME)
	live = null
	scene = null
	await _assert_nothing_survives()
	_report()


# --- Abandon --------------------------------------------------------------------------------------------------------


func test_abandon_from_the_escape_menu_keeps_nothing() -> void:
	var main := await flow.open_menu()
	if not _flow_ok("the menu"):
		return
	var scene := await _start_run(main)
	if scene == null:
		return
	var live := scene.context.run
	var bot := RunPlayBot.new(live.selection.run_seed)
	await flow.play_until(bot, func() -> bool: return false, 4)
	# Esc opens the escape menu, A its abandon confirmation; the danger button abandons.
	await flow.press_action(&"cancel")
	var menu_dialog := await flow.await_run_dialog(&"menu", "Esc opens the escape menu")
	if not _flow_ok("the escape menu"):
		return
	var menu_lines := _dialog_texts(menu_dialog)
	assert_true(menu_lines[0].begins_with("Random"), "the escape menu names the mode: %s" % menu_lines)
	assert_eq(menu_lines[1], "Turn %d" % live.turns.round_index, "and the turn")
	await flow.capture("escape_menu")
	await flow.wait_seconds(0.3)
	# S opens the settings over the escape menu, Esc closes them; F1 opens Help, Esc closes it.
	await flow.tap(KEY_S)
	assert_true(Overlay.top_modal() is SettingsScreen, "S opens the settings above the escape menu")
	await flow.tap(KEY_ESCAPE)
	assert_eq(Overlay.top_modal(), menu_dialog, "Esc closes them: the escape menu is on top again")
	await flow.wait_seconds(0.3)
	await flow.tap(KEY_F1)
	assert_true(Overlay.top_modal() is HelpOverlay, "F1 opens Help above the escape menu")
	await flow.tap(KEY_ESCAPE)
	assert_eq(Overlay.top_modal(), menu_dialog, "Esc closes Help")
	await flow.wait_seconds(0.3)
	await flow.tap(KEY_A)
	var confirm := await flow.await_run_dialog(&"abandon", "A opens the abandon confirmation")
	if not _flow_ok("the abandon confirmation"):
		return
	assert_eq(_dialog_texts(confirm), PackedStringArray(["Nothing from this run will be kept."]))
	await flow.capture("abandon_confirm")
	await flow.wait_seconds(0.3)
	await flow.click_control(confirm.button_node(&"abandon"))
	var summary := await flow.await_summary("the abandon ends on the run summary")
	if not _flow_ok("the abandon's summary"):
		return
	var result := flow.finished[0]
	assert_eq(result.end, Enums.RunEnd.ABANDONED)
	assert_false(result.saved)
	assert_eq(summary.headline()["text"], "RUN ABANDONED")
	assert_eq(summary.saved_lines(), PackedStringArray(["Nothing kept", "The run was abandoned."]))
	assert_true(summary.recap_lines().is_empty(), "no death recap for an abandon")
	await flow.capture("summary_abandoned")
	live = null
	scene = null
	await _assert_nothing_survives()
	_report()


func test_closing_the_window_mid_run_abandons_first() -> void:
	var main := await flow.open_menu()
	if not _flow_ok("the menu"):
		return
	var scene := await _start_run(main)
	if scene == null:
		return
	# The test stands in for SceneTree.quit (DungeonScene.quit_handler, its test hook): the runner must go on.
	var quits := [0]
	scene.quit_handler = func() -> void: quits[0] += 1
	# What the OS window's close button sends (DungeonScene turned the automatic quit off for the run).
	scene.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var confirm := await flow.await_run_dialog(&"quit", "the close request opens the quit confirmation")
	if not _flow_ok("the quit confirmation"):
		return
	assert_eq(_dialog_texts(confirm), PackedStringArray(["The run in progress will be lost."]))
	await flow.capture("quit_confirm")
	await flow.wait_seconds(0.3)
	await flow.click_control(confirm.button_node(&"quit"))
	await flow.wait_until(func() -> bool: return quits[0] > 0, IntegrationFlow.STEP_TIMEOUT, "the game quits")
	if not _flow_ok("the quit"):
		return
	assert_eq(quits[0], 1, "the game quits once")
	assert_eq(flow.finished.size(), 1, "the run was ended before quitting")
	assert_eq(flow.finished[0].end, Enums.RunEnd.ABANDONED, "quitting abandons the run")
	_report()


# --- Settings -------------------------------------------------------------------------------------------------------


func test_settings_persist_across_a_restart_and_apply_the_ui_scale() -> void:
	tree.root.size = Vector2i(1920, 1080)
	DisplayScale.refresh()
	assert_eq(DisplayScale.current_factor, 2, "a 1920×1080 window is ×2 by default")
	assert_eq(tree.root.content_scale_size, _canvas_at(2), "the canvas is the window at ×2")
	var main := await flow.open_menu()
	if not _flow_ok("the menu"):
		return
	await flow.tap(KEY_S)
	assert_eq(main.current_screen(), MainMenu.SCREEN_SETTINGS, "S opens the settings")
	var screen := main.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	# Video: the UI scale from Auto to ×1 with the arrow key, then Keep.
	var scale_row := screen.row_for(Settings.UI_SCALE)
	assert_not_null(scale_row, "the Video tab has the UI scale row")
	if scale_row == null:
		return
	scale_row.grab_focus()
	await flow.tap(KEY_RIGHT)
	assert_eq(Settings.get_value(Settings.UI_SCALE), 1, "Right chose ×1")
	assert_eq(DisplayScale.current_factor, 1, "the factor follows at once")
	assert_eq(tree.root.content_scale_size, _canvas_at(1), "the canvas is the window at ×1")
	var keep := screen.keep_dialog()
	assert_not_null(keep, "a display change asks to be kept")
	await flow.capture("settings_keep_display")
	if keep != null:
		await flow.wait_seconds(0.3)
		await flow.tap(KEY_ENTER)
		await flow.frames(2)
		assert_null(screen.keep_dialog(), "Enter kept it")
	# Gameplay: the animation speed, one step to the right (Audio and Interface come first, milestone 20).
	await flow.tap(KEY_TAB, 0, false, true)
	await flow.tap(KEY_TAB, 0, false, true)
	await flow.tap(KEY_TAB, 0, false, true)
	assert_eq(screen.current_tab(), SettingsScreen.TAB_GAMEPLAY, "Ctrl+Tab three times shows Gameplay")
	var speed_row := screen.row_for(Settings.ANIMATION_SPEED)
	assert_not_null(speed_row)
	if speed_row != null:
		speed_row.grab_focus()
		await flow.tap(KEY_RIGHT)
		assert_ne(Settings.get_value(Settings.ANIMATION_SPEED), Settings.ANIMATION_NORMAL, "the speed changed")
		assert_eq(Settings.get_value(Settings.ANIMATION_SPEED), speed_row.value())
	await flow.tap(KEY_ESCAPE)
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME, "Esc goes back to the start screen")
	# The keys without a menu path in this test: a rebinding, a window offset, a tip, the window mode.
	var f8 := InputEventKey.new()
	f8.keycode = KEY_F8
	f8.physical_keycode = KEY_F8
	Settings.set_value(&"controls/wait", [f8])
	var window_key := SettingsScript.window_key(&"character", Vector2i(960, 540))
	Settings.set_window_position(window_key, Vector2(12, 34))
	Settings.mark_tip_shown(Tips.TIP_FIRST_RUN)
	Settings.set_value(Settings.WINDOW_MODE, Settings.WINDOW_WINDOWED)
	if DisplayServer.get_name() != "headless":
		# A windowed run applies the mode to the OS window at once (headless runs have no window to change), then
		# DisplayScale holds the factor until the window settles.
		assert_eq(DisplayServer.window_get_mode(), DisplayServer.WINDOW_MODE_WINDOWED, "the window mode is applied")
		for i in DisplayScaleScript.MAX_SETTLE_FRAMES + 1:
			if not DisplayScale.is_holding():
				break
			await flow.frames(1)
		assert_false(DisplayScale.is_holding(), "the mode change settled")
	var speed: Variant = Settings.get_value(Settings.ANIMATION_SPEED)
	assert_true(FileAccess.file_exists(IntegrationFlow.SETTINGS_PATH), "settings.cfg was written")
	# A new Settings instance (the next launch) reads every value back from the file.
	var next_launch := SettingsScript.new()
	next_launch.file_path = IntegrationFlow.SETTINGS_PATH
	next_launch.load_settings()
	assert_eq(next_launch.get_value(Settings.UI_SCALE), 1)
	assert_eq(next_launch.get_value(Settings.ANIMATION_SPEED), speed)
	assert_eq(next_launch.get_value(Settings.WINDOW_MODE), Settings.WINDOW_WINDOWED)
	assert_eq(next_launch.window_position(window_key, Vector2.ZERO), Vector2(12, 34))
	assert_true(next_launch.tip_shown(Tips.TIP_FIRST_RUN))
	var stored_events: Variant = next_launch.get_value(&"controls/wait")
	assert_true(stored_events is Array and (stored_events as Array).size() == 1 \
			and ((stored_events as Array)[0] as InputEventKey).keycode == KEY_F8, "the rebinding is stored")
	next_launch.free()
	# The autoload restarted in place, as at startup: the InputMap starts from the project bindings, the file is read,
	# the controls are applied; DisplayScale applies the stored UI scale.
	for action: StringName in InputMap.get_actions():
		InputMap.action_erase_events(action)
		for event: InputEvent in Settings.default_events(action):
			InputMap.action_add_event(action, event)
	assert_false(_bound_to(&"wait", KEY_F8), "the project binding before the restart")
	Settings.load_settings()
	Settings.apply_video()
	Settings.apply_controls()
	assert_true(_bound_to(&"wait", KEY_F8), "the rebinding is applied at startup")
	assert_eq(Settings.get_value(Settings.UI_SCALE), 1)
	DisplayScale.refresh()
	assert_eq(DisplayScale.current_factor, 1, "the stored UI scale overrides the automatic ×2")
	assert_eq(tree.root.content_scale_size, _canvas_at(1))
	var factors: Array[int] = []
	var on_scale := func(factor: int) -> void: factors.append(factor)
	DisplayScale.scale_changed.connect(on_scale)
	Settings.set_value(Settings.UI_SCALE, 0)
	DisplayScale.scale_changed.disconnect(on_scale)
	assert_eq(factors, [2] as Array[int], "back to Auto: ×2, announced once")
	assert_eq(tree.root.content_scale_size, _canvas_at(2))
	Settings.reset_controls()
	assert_false(_bound_to(&"wait", KEY_F8), "the reset restores the project binding")
	_report()




# --- Helpers --------------------------------------------------------------------------------------------------------


# Every run the flow saw and its dungeon scene are freed once the test dropped its references (no reference cycle or
# lingering connection keeps a finished run alive across runs).
func _assert_nothing_survives() -> void:
	await flow.frames(3)
	assert_eq(flow.survivors(), {"runs": 0, "scenes": 0}, "finished runs and their scenes are freed")


# Esc (the escape menu), A (its abandon confirmation), then a click on Abandon run.
func _abandon_from_the_escape_menu() -> void:
	await flow.press_action(&"cancel")
	await flow.await_run_dialog(&"menu", "Esc opens the escape menu")
	await flow.wait_seconds(0.3)
	await flow.tap(KEY_A)
	var confirm := await flow.await_run_dialog(&"abandon", "A opens the abandon confirmation")
	if confirm == null:
		return
	await flow.wait_seconds(0.3)
	await flow.click_control(confirm.button_node(&"abandon"))


# The XP a character of [param level] with [param xp] into it has earned in all (the level curve's steps).
static func _total_xp(level: int, xp: int) -> int:
	var curve := DB.config.progression.level_curve
	var total := xp
	for step_level in range(1, level):
		total += curve.xp_for_next(step_level)
	return total


# FOUND names the result's items ("Nothing found." without any) and shows an icon per item, up to its limit.
func _check_found(summary: RunSummaryScreen, result: RunResult) -> void:
	var shown := summary.found()
	if result.items_found.is_empty():
		assert_eq(shown["names"], "Nothing found.", "FOUND says nothing was found")
		assert_eq(shown["icons"], 0)
		return
	var first := str(RunSummaryScreen.found_order(result)[0]["text"])
	assert_true(str(shown["names"]).begins_with(first) or str(shown["names"]).begins_with("+"),
			"FOUND names the items: %s / %s" % [shown["names"], result.items_found])
	assert_eq(shown["icons"], mini(result.found_items.size(), RunSummaryScreen.MAX_ICONS), "one icon per item found")


# The logical canvas the root window shows at [param factor] (floor(window / factor): a windowed run's OS window
# may not have exactly the size asked for).
func _canvas_at(factor: int) -> Vector2i:
	return DisplayScaleScript.logical_size_for(tree.root.size, factor)


# Whether the InputMap binds [param action] to the key [param keycode].
static func _bound_to(action: StringName, keycode: Key) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey and ((event as InputEventKey).keycode == keycode \
				or (event as InputEventKey).physical_keycode == keycode):
			return true
	return false


# Makes the hero frail (Max Health 30 becomes 8, as the core integration test's frail style) so a reckless run dies
# in real combat within a few dozen rounds; the HP events of the change are dropped like RunFixture does.
static func _make_frail(live: RunSession) -> void:
	live.player.stats.stat(DB.config.stat_max_health).add_modifier(StatModifier.new(FRAIL_MALUS))
	live.recorder.take_batch()


# Fails the test with the flow's errors when a step went wrong; true when everything went fine so far.
func _flow_ok(step: String) -> bool:
	if flow.errors.is_empty():
		return true
	fail("%s: %s" % [step, "; ".join(flow.errors)])
	flow.errors.clear()
	return false


# Fails with the flow's errors and the invariant problems collected during play.
func _report() -> void:
	if not flow.errors.is_empty():
		fail("flow: %s" % "; ".join(flow.errors))
		flow.errors.clear()
	if not flow.problems.is_empty():
		fail("invariants:\n%s" % "\n".join(flow.problems))
		flow.problems.clear()


# The texts of [param dialog]'s body lines.
static func _dialog_texts(dialog: GameDialog) -> PackedStringArray:
	var out := PackedStringArray()
	if dialog == null:
		return out
	for line: Dictionary in dialog.spec.lines:
		out.append(str(line.get("text", "")))
	return out


# THE RUN's lines as the summary must show [param result] (UI_DESIGN 4.20).
static func _expected_run_lines(result: RunResult) -> PackedStringArray:
	var levels := "none"
	if result.levels_gained > 0:
		levels = "%d (%d to %d)" % [result.levels_gained, result.start_level, result.start_level + result.levels_gained]
	return PackedStringArray([
		"Floor reached: %d of %d" % [maxi(1, result.floors_reached), maxi(1, result.floor_count)],
		"Turns: %d" % result.rounds,
		"Enemies killed: %d" % result.kills,
		"XP gained: +%d" % result.xp_gained,
		"Level-ups: %s" % levels,
	])


# Seeds the start screen's seed roller ([constant ROLLER_SEED]) and starts a run with N; returns the running dungeon
# scene (null on a failure, already reported).
func _start_run(main: MainMenu) -> DungeonScene:
	var home := main.screen_node(MainMenu.SCREEN_HOME) as StartScreen
	if home == null:
		fail("the home screen is not the start screen")
		return null
	home.seed_roller.seed = ROLLER_SEED
	await flow.tap(KEY_N)
	var scene := await flow.await_dungeon("N starts a run")
	if not _flow_ok("the run starts"):
		return null
	assert_false(is_instance_valid(main), "the menu scene was replaced")
	return scene
