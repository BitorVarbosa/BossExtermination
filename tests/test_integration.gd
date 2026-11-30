extends TestCase
## M17's end-to-end tests (ARCHITECTURE §13, §14; DECISIONS U1; UI_DESIGN 4.1-4.6, 4.16, 4.17, 4.20): the whole game
## played as a player plays it, through the REAL App scene flow (boot, main menu, dungeon, run summary), the real menu
## screens, the real dungeon scene with its HUD, windows, dialogs and input nodes. IntegrationFlow
## (tests/fakes/integration_flow.gd) drives it: key events through the root viewport, RunPlayBot's turns through
## PlayerInput.request_action, and waits by real time for fades and replays. RunInvariants checks the run after every
## round.
##
## The flows: a new player (boot, the Main Menu, Boss and Character Selection, a hunt, the summary, back to the Main
## Menu); a death (the darkening, the death recap, Hunt Again; BE phase C5); the escape menu's
## abandon; closing the window mid-run; the settings across a restart of the autoload, with the UI scale applied.
## BE phase A2 removed DD's flows of the saves (character creation, the daily and its revisit, ironman deletions, the
## shared stash, the run marker, a damaged save, every profile field through the file).
##
## Test setups that are not a player's doing, and why: a death run makes the hero frail (as the core integration
## test) so a reckless bot dies within a few dozen rounds; the start screen's seed roller is seeded so every run of the
## suite plays the same dungeon; closing the window replaces WorldScene.quit_handler (its test hook) so the runner is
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
	await flow.play_until(bot, flow.run_over, DEATH_ROUNDS)
	assert_true(live.ended, "the reckless hero died within %d rounds" % DEATH_ROUNDS)
	# BE phase C5: the ending sequence (scenes/ui/endings, on the world scene's curtain layer) darkens the map area.
	var darkest := await _await_death_darkening()
	await flow.capture("death_darkening")
	var summary := await flow.await_summary("the death ends on the run summary")
	if not _flow_ok("the death's summary"):
		return
	var result := flow.finished[0]
	assert_eq(result.end, Enums.RunEnd.DIED)
	assert_false(result.saved)
	assert_false(result.cause_of_death.is_empty(), "the killer is named")
	assert_near(darkest, Endings.DIED_ALPHA, 0.01, "YOU DIED darkens the map area to 50 % before the summary")
	assert_eq(summary.headline_text(), "YOU DIED")
	assert_eq(summary.stamp_text(), "DIED")
	# The block's lines: its title, then the killing blow first.
	var recap := summary.block_lines("DEATH RECAP").slice(1)
	assert_true(recap.size() >= 1, "the death recap is shown")
	if recap.size() >= 1 and not result.cause_of_death.is_empty():
		assert_eq(recap[0], result.cause_of_death, "the killing blow")
	assert_true(summary.hunt_again_button().visible, "Hunt Again is offered")
	await flow.capture("summary_died")
	# BE phase C5 (GDD §3): Hunt Again starts the same boss and character on a new seed; abandoning it leads back to a
	# summary, then the Main Menu.
	main = flow.menu()
	await flow.click_control(summary.hunt_again_button())
	scene = await flow.await_dungeon("Hunt Again starts the hunt again")
	if not _flow_ok("the hunt again"):
		return
	var again := scene.context.run.selection
	assert_eq(again.boss_id, &"boss.morvath", "the same boss")
	assert_eq(again.character_id, &"character.warden", "the same character")
	assert_ne(again.run_seed, run_seed, "a new seed")
	await _abandon_from_the_escape_menu()
	summary = await flow.await_summary("the replayed run's abandon")
	if not _flow_ok("the replayed run's summary"):
		return
	assert_eq(flow.finished[1].end, Enums.RunEnd.ABANDONED)
	main = flow.menu()
	await flow.tap(KEY_ESCAPE)
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME, "Esc = Main Menu")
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
	# Esc opens the Pause (BE phase C5: PauseMenu), A its abandon confirmation; holding the danger button abandons.
	await flow.press_action(&"cancel")
	var menu_dialog := await flow.await_run_dialog(&"menu", "Esc opens the escape menu")
	if not _flow_ok("the escape menu"):
		return
	assert_eq(menu_dialog.spec.title, PauseMenu.TITLE)
	var header := _labels(menu_dialog.spec.extra)
	assert_true(header.has("Morvath, the Lich King") and header.has("STANDARD HUNT"), "the Pause names the hunt: %s"
			% header)
	assert_true(header.has(PauseMenu.turn_line(live)), "and the turn and stage: %s" % header)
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
	var confirm := await _await_abandon_confirm()
	if not _flow_ok("the abandon confirmation"):
		return
	assert_eq(_dialog_texts(confirm), PackedStringArray([PauseMenu.ABANDON_LINE, PauseMenu.HOLD_HINT]))
	await flow.capture("abandon_confirm")
	await flow.wait_seconds(0.3)
	await flow.hold_control(confirm.button_node(&"confirm"), PauseMenu.HOLD_SECONDS + 0.3)
	var summary := await flow.await_summary("the abandon ends on the run summary")
	if not _flow_ok("the abandon's summary"):
		return
	var result := flow.finished[0]
	assert_eq(result.end, Enums.RunEnd.ABANDONED)
	assert_false(result.saved)
	assert_eq(summary.headline_text(), "HUNT ABANDONED")
	assert_false(summary.block_titles().has("DEATH RECAP"), "no death recap for an abandon")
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
	# The test stands in for SceneTree.quit (WorldScene.quit_handler, its test hook): the runner must go on.
	var quits := [0]
	scene.quit_handler = func() -> void: quits[0] += 1
	# What the OS window's close button sends (WorldScene turned the automatic quit off for the run).
	scene.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var confirm := await flow.await_run_dialog(&"quit", "the close request opens the quit confirmation")
	if not _flow_ok("the quit confirmation"):
		return
	assert_eq(_dialog_texts(confirm), PackedStringArray([PauseMenu.QUIT_GAME_LINE]))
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
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME, "Esc goes back to the Main Menu")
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


# Esc (the Pause), A (its abandon confirmation), then the hold on Hold to abandon.
func _abandon_from_the_escape_menu() -> void:
	await flow.press_action(&"cancel")
	await flow.await_run_dialog(&"menu", "Esc opens the escape menu")
	await flow.wait_seconds(0.3)
	await flow.tap(KEY_A)
	var confirm := await _await_abandon_confirm()
	if confirm == null:
		return
	await flow.wait_seconds(0.3)
	await flow.hold_control(confirm.button_node(&"confirm"), PauseMenu.HOLD_SECONDS + 0.3)


# BE phase C5: the Pause opens its abandon confirmation itself (over the Pause, outside RunDialogs' registry): the top
# modal titled "Give up the hunt?" (null on a timeout, recorded in the flow's errors).
func _await_abandon_confirm() -> GameDialog:
	var ok := await flow.wait_until(func() -> bool: return _top_dialog_titled(PauseMenu.ABANDON_TITLE) != null,
			IntegrationFlow.STEP_TIMEOUT, "A opens the abandon confirmation")
	return _top_dialog_titled(PauseMenu.ABANDON_TITLE) if ok else null


static func _top_dialog_titled(title: String) -> GameDialog:
	var top := Overlay.top_modal() as GameDialog
	return top if top != null and top.spec != null and top.spec.title == title else null


# BE phase C5: waits until YOU DIED's darkening reached its 50 % (or the world scene is gone); returns the darkest
# shade seen.
func _await_death_darkening() -> float:
	var darkest: Array[float] = [0.0]
	await flow.wait_until(func() -> bool:
		var world := flow.dungeon()
		if world == null:
			return true
		var ending := world.ending_node() as Endings
		if ending != null:
			darkest[0] = maxf(darkest[0], ending.shade_alpha())
		return darkest[0] >= Endings.DIED_ALPHA - 0.01, IntegrationFlow.STEP_TIMEOUT, "the death darkening")
	return darkest[0]


# The texts of every Label under [param node].
static func _labels(node: Node) -> PackedStringArray:
	var out := PackedStringArray()
	if node == null:
		return out
	if node is Label:
		out.append((node as Label).text)
	for child: Node in node.get_children():
		out.append_array(_labels(child))
	return out


# The XP a character of [param level] with [param xp] into it has earned in all (the level curve's steps).
static func _total_xp(level: int, xp: int) -> int:
	var curve := DB.config.progression.level_curve
	var total := xp
	for step_level in range(1, level):
		total += curve.xp_for_next(step_level)
	return total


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


# BE phase C5: seeds the menu's seed roller ([constant ROLLER_SEED]) and starts the hunt as a player does: Enter on the
# Main Menu's Play, Enter on the focused boss card (Morvath) to select it and again to choose it, Enter on Character
# Selection (the Warden) to begin; returns the running world scene (null on a failure, already reported).
func _start_run(main: MainMenu) -> WorldScene:
	if main.screen_node(MainMenu.SCREEN_HOME) == null:
		fail("the menu has no Main Menu")
		return null
	main.seed_roller.seed = ROLLER_SEED
	for i: int in 4:
		await flow.tap(KEY_ENTER)
		await flow.wait_seconds(0.15)
		if App.is_changing_scene():
			break
	var scene := await flow.await_dungeon("Play, Morvath, the Warden: Begin Hunt starts the hunt")
	if not _flow_ok("the run starts"):
		return null
	assert_false(is_instance_valid(main), "the menu scene was replaced")
	return scene
