extends TestCase
## M17's end-to-end tests (ARCHITECTURE §13, §14; DECISIONS S1-S7, U1; UI_DESIGN 4.1-4.6, 4.16, 4.17, 4.20): the
## whole game played as a player plays it, through the REAL App scene flow (boot, main menu, dungeon, run summary),
## the real menu screens, the real dungeon scene with its HUD, windows, dialogs and input nodes, and the real
## SaveManager writing real files that are read back from disk. IntegrationFlow (tests/fakes/integration_flow.gd)
## drives it: key events through the root viewport, RunPlayBot's turns through PlayerInput.request_action, and waits
## by real time for fades and replays. RunInvariants checks the run after every round.
##
## The flows: a new player (boot, character creation, today's daily, a few rounds, the leave dialog, the summary, the
## save on disk, the revisit that keeps nothing); a death in the daily (the darkening, the death recap, the kept
## character, Try the daily again); an ironman made in the menu dying in a typed random seed (deleted); the escape
## menu's abandon (normal, and an ironman's hold); closing the window mid-run; the shared stash between two characters
## (with the Character window's remembered position); the run marker and an unclean exit (the ironman lost once); every
## profile field through the file; the settings across a restart of the autoload, with the UI scale applied.
##
## Test setups that are not a player's doing, and why: a death run makes the hero frail (Max Health 30 to 8, as the
## core integration test) so a reckless bot dies within a few dozen rounds on any day's daily; closing the window
## replaces DungeonScene.quit_handler (its test hook) so the runner is not quit; an unclean exit drops the dungeon scene
## and puts back the marker file the crash would have left.
##
## Isolation (why some files are not the player's): SaveManager writes to a UserFileStore in
## IntegrationFlow.SAVE_DIR and Settings to IntegrationFlow.SETTINGS_PATH (the game's own classes over real files,
## never the player's save or settings, even when the suite runs from the editor). Every test restores App,
## SaveManager, Settings, DisplayScale, the Overlay and the scene tree, and deletes the files it wrote. Run windowed
## with DD_E2E_CAPTURES=<folder> to save PNGs of the key moments (IntegrationFlow.capture).

## The body chosen in character creation (the second thumb: not the default).
const BODY_INDEX := 1
## The name typed in character creation.
const NEW_NAME := "Tess"
## A normal character made through SaveManager.
const NORMAL_NAME := "Norm"
## An ironman character.
const IRON_NAME := "Iron"
## The seed of the ironman's random runs.
const IRON_SEED := 4242
## The longest a reckless frail run may last before the test gives up on its death.
const DEATH_ROUNDS := 300
## The frail hero's Max Health malus (30 becomes 8), as tests/test_core_integration.gd's frail style.
const FRAIL_MALUS := -22.0
## The character who deposits into the shared stash.
const DEPOSITOR := "Ada"
## The character who takes the deposit out.
const TAKER := "Bram"
## The seed of the stash test's random runs (both characters' first visit).
const STASH_SEED := 777
## How far the stash test drags the Character window by its tab bar.
const WINDOW_DRAG := Vector2(-64, 16)
## The character whose every field goes through the file.
const FULL_NAME := "Fulla Fields"
## An item id no definition has any more (a removed item, DECISIONS S1).
const UNKNOWN_ITEM := "it.removed_in_a_patch"
## A stash item id no definition has any more.
const UNKNOWN_STASH_ITEM := "it.also_removed"
## The Settings script (the autoload has no class_name), for a second instance reading the same file.
const SettingsScript := preload("res://scripts/game/settings.gd")
## The DisplayScale script (its static factor rules, its settle limit for a window-mode change).
const DisplayScaleScript := preload("res://scripts/game/display_scale.gd")
## The saved progress fields a death, an abandon and a revisit must leave as they were (save.json keys).
const PROGRESS_KEYS: Array[String] = ["level", "xp", "skill_points", "strength", "dexterity", "intellect", "bag",
	"equipment", "known_skills", "visited"]

var flow: IntegrationFlow = null


func before_each() -> void:
	flow = IntegrationFlow.open(tree)


func after_each() -> void:
	if flow != null:
		await flow.close()
	flow = null


# --- New player: create, daily, leave, summary, save, revisit -------------------------------------------------------


func test_a_new_player_creates_a_character_plays_the_daily_and_leaves() -> void:
	var main := await flow.launch()
	if not _flow_ok("launch"):
		return
	var home := main.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME, "a fresh save opens on the home screen")
	assert_eq(home.character_texts(), PackedStringArray(["No character yet. Press C to create one."]))
	assert_true(home.button(HomeScreen.BUTTON_DAILY).disabled, "no daily without a character")
	await flow.capture("home_new_save")
	# C on the home screen of an empty save opens character creation.
	await flow.tap(KEY_C)
	assert_eq(main.current_screen(), MainMenu.SCREEN_CREATE, "C opens character creation")
	var create := main.screen_node(MainMenu.SCREEN_CREATE) as CharacterCreateScreen
	await flow.frames(2)
	assert_eq(tree.root.gui_get_focus_owner(), create.name_field(), "the name field takes the focus")
	await flow.type_text(NEW_NAME)
	assert_eq(create.name_field().text, NEW_NAME, "the name was typed")
	assert_eq(create.counter_text(), "%d/20" % NEW_NAME.length())
	var thumbs := create.body_thumbs()
	assert_true(thumbs.size() > BODY_INDEX, "several bodies to choose from")
	await flow.click_control(thumbs[BODY_INDEX])
	var body := create.chosen_body_id()
	assert_eq(body, DB.config.bodies[BODY_INDEX].id, "the clicked body is chosen")
	assert_false(create.ironman_box().button_pressed, "ironman is off by default")
	assert_true(create.kit_entries().size() > 0, "the kit card lists the starting kit")
	await flow.capture("create_filled")
	await flow.tap(KEY_ENTER)
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME, "Enter creates the character and goes home")
	assert_eq(main.selected_profile_name(), NEW_NAME, "the new character is selected")
	var stored := SaveManager.get_profile(NEW_NAME)
	assert_not_null(stored, "the character is stored")
	if stored == null:
		return
	var kit := PlayerProfile.create(NEW_NAME, String(body), false, stored.created)
	# DECISIONS AT18: the screen chose its first offered class, so the kit is that class's.
	assert_eq(stored.hero_class, String(HeroRules.first_offered(DB.config).id), "the first offered class")
	StartingKit.grant(kit, DB.config, HeroRules.first_offered(DB.config))
	assert_eq(stored.body_id, String(body))
	assert_false(stored.ironman)
	assert_eq(stored.bag, kit.bag, "the starting bag")
	assert_eq(stored.equipment, kit.equipment, "the starting equipment")
	assert_eq(stored.known_skills, kit.known_skills, "the starting skills")
	var on_disk := IntegrationFlow.saved_profile(NEW_NAME)
	assert_eq(on_disk.get("body"), String(body), "the creation reached save.json")
	# Today's daily: D starts it once the date is known.
	await flow.wait_until(func() -> bool: return not bool(home.daily_state()["checking"]), IntegrationFlow.STEP_TIMEOUT,
			"the daily date")
	var state := home.daily_state()
	assert_false(bool(state["done"]), "today's daily is not done yet")
	await flow.tap(KEY_D)
	var scene := await flow.await_dungeon("D starts today's daily")
	if not _flow_ok("the daily starts"):
		return
	var live := scene.context.run
	var selection := live.selection
	var online := bool(state["from_network"])
	var date: Dictionary = state["date"]
	assert_eq(selection.kind, Enums.DungeonKind.DAILY)
	assert_eq(selection.run_seed, DailySeed.from_dict(date), "the daily seed is the date")
	assert_eq(selection.date_text, DailySeed.format_dict(date))
	assert_eq(selection.from_network, online)
	assert_eq(live.dungeon_id, MenuText.daily_id(DB.config.default_run.id, date, online))
	var marker := IntegrationFlow.read_marker()
	assert_eq(marker.get("name"), NEW_NAME, "the run-in-progress marker names the hero")
	assert_eq(marker.get("ironman"), false)
	assert_eq(marker.get("dungeon_id"), live.dungeon_id)
	assert_eq(scene.context.hud.shown_state()["floor"], 0, "the HUD shows the first floor")
	var header := scene.context.hud.sidebar().header()
	assert_eq(header.texts()["name"], NEW_NAME, "the sidebar names the hero")
	assert_eq(header.texts()["badge"], "DAILY" if online else "OFFLINE", "the sidebar shows the daily's mode")
	assert_false(bool(header.texts()["practice"]), "a first visit is not a practice run")
	await flow.capture("daily_start")
	# A few rounds of play, then the walk to the exit door, all through PlayerInput.
	var bot := RunPlayBot.new(selection.run_seed)
	bot.leave_floor = 0
	bot.leave_after = 6
	bot.use_stash = false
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
	await flow.capture("daily_at_exit")
	var info := live.leave_info()
	assert_true(info.first_visit, "a first visit of today's daily")
	assert_true(info.daily)
	var multiplier := DB.config.progression.multiplier_for(Enums.DungeonKind.DAILY, online)
	assert_near(info.multiplier, multiplier, 0.001, "the daily's XP multiplier (S6)")
	var leave_xp := info.xp_reward
	# < asks to leave: the leave dialog states what is kept.
	await flow.press_action(&"leave")
	var dialog := await flow.await_run_dialog(&"leave", "< opens the leave dialog")
	if not _flow_ok("the leave dialog"):
		return
	var lines := _dialog_texts(dialog)
	assert_true(lines.has("Your progress will be saved."), "a first visit saves: %s" % lines)
	assert_true(lines.has("Today's daily will be marked completed."), "%s" % lines)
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
	assert_eq(result.profile_name, NEW_NAME)
	assert_eq(result.kind, Enums.DungeonKind.DAILY)
	assert_eq(result.rounds, rounds, "the summary counts the rounds played")
	assert_eq(result.kills, kills)
	assert_eq(result.floors_reached, 1)
	assert_eq(result.leave_xp, leave_xp, "the leave reward of the leave dialog")
	assert_near(flow.curtain_alphas[0], 1.0, 0.01, "the saved leave fades to black")
	assert_eq(summary.headline()["text"], "ESCAPED")
	assert_eq(summary.run_lines(), _expected_run_lines(result), "THE RUN shows the result's numbers")
	var saved := summary.saved_lines()
	assert_eq(saved[0], "Saved")
	assert_eq(saved[1], "Progress saved.")
	# DECISIONS WE10: a Saturday's or a Sunday's daily (by the clock the suite runs on) reads "Weekend daily · ".
	assert_true(summary.subtitle().begins_with("Daily · ") or summary.subtitle().begins_with("Weekend daily · "),
			summary.subtitle())
	await flow.capture("summary_escaped")
	assert_eq(IntegrationFlow.read_marker(), {}, "the marker is gone after the leave")
	# The save on disk holds exactly what the run kept, the visit and the play record.
	var kept: Dictionary = flow.ended_runs[0]["profile"]
	var file_profile := IntegrationFlow.saved_profile(NEW_NAME)
	for key: String in ["level", "xp", "skill_points", "strength", "dexterity", "intellect", "bag", "equipment",
			"known_skills", "visited"]:
		assert_eq(file_profile.get(key), IntegrationFlow.as_json(kept[key]), "save.json %s" % key)
	assert_true((file_profile.get("visited", []) as Array).has(live_id(flow)), "the daily is marked visited")
	var saved_level := int(file_profile.get("level", 1))
	assert_eq(_total_xp(saved_level, int(file_profile.get("xp", 0))) - _total_xp(stored.level, stored.xp),
			result.xp_gained, "the summary's XP gained is what the save gained, the leave reward included")
	assert_eq(saved_level - stored.level, result.levels_gained, "and its level-ups")
	_check_found(summary, result)
	var record: Dictionary = file_profile.get("record", {})
	assert_eq(record.get("runs"), 1.0, "one run counted")
	assert_eq(record.get("deaths"), 0.0)
	assert_eq(record.get("dailies_completed"), 1.0, "one daily completed")
	assert_eq(record.get("last_daily"), selection.date_text)
	assert_eq(IntegrationFlow.as_json(SaveManager.stash_records()), IntegrationFlow.read_save().get("stash"),
			"the stash in memory is the stash on disk")
	# Continue (Enter): home shows the daily as completed. The menu is a new scene instance since the run.
	main = flow.menu()
	await flow.tap(KEY_ENTER)
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME, "Continue goes home")
	home = main.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	assert_eq(main.selected_profile_name(), NEW_NAME, "the hero stays selected")
	assert_true(bool(home.daily_state()["done"]), "today's daily is completed")
	var replay_text := "Replay today's daily" if online else "Replay offline daily"
	assert_eq(home.button(HomeScreen.BUTTON_DAILY).text, replay_text)
	assert_true(home.daily_lines()[0].contains("DONE"), "the daily card says DONE: %s" % home.daily_lines())
	var card := home.character_texts()
	assert_eq(card[1], MenuText.level_line(SaveManager.get_profile(NEW_NAME), DB.config), "the card shows the level")
	assert_true(card[2].begins_with("1 daily · last "), "the card counts the daily: %s" % card)
	await flow.capture("home_daily_done")
	# The same daily again (DECISIONS S3): a revisit keeps nothing and writes no progress.
	var before_revisit := IntegrationFlow.saved_profile(NEW_NAME)
	await flow.tap(KEY_D)
	scene = await flow.await_dungeon("D replays today's daily")
	if not _flow_ok("the revisit starts"):
		return
	live = scene.context.run
	assert_false(live.leave_info().first_visit, "the revisit is not a first visit")
	assert_true(bool(scene.context.hud.sidebar().header().texts()["practice"]), "the sidebar marks a practice run")
	assert_eq(live.leave_info().xp_reward, 0, "a revisit earns no leave XP")
	var walker := RunPlayBot.new(selection.run_seed + 1)
	walker.leave_floor = 0
	walker.leave_after = 0
	walker.use_stash = false
	await flow.play_until(walker, flow.at_exit.bind(walker), 60)
	assert_true(walker.wants_to_leave(live), "the hero walked back to the exit door")
	if not walker.wants_to_leave(live):
		return
	await flow.press_action(&"leave")
	dialog = await flow.await_run_dialog(&"leave", "< opens the revisit's leave dialog")
	if not _flow_ok("the revisit's leave dialog"):
		return
	lines = _dialog_texts(dialog)
	assert_true(lines.has("This dungeon was already completed: nothing from this run will be kept."), "%s" % lines)
	await flow.capture("revisit_leave_dialog")
	await flow.wait_seconds(0.3)
	await flow.tap(KEY_ENTER)
	summary = await flow.await_summary("the revisit ends on the run summary")
	if not _flow_ok("the revisit's summary"):
		return
	result = flow.finished[flow.finished.size() - 1]
	assert_eq(result.end, Enums.RunEnd.LEFT_UNSAVED, "the revisit saved nothing")
	assert_false(result.saved)
	assert_eq(summary.saved_lines()[0], "Nothing saved")
	assert_true(summary.subtitle().ends_with("practice run"), summary.subtitle())
	await flow.capture("summary_practice")
	var after_revisit := IntegrationFlow.saved_profile(NEW_NAME)
	for key: String in ["level", "xp", "bag", "equipment", "known_skills", "visited"]:
		assert_eq(after_revisit.get(key), before_revisit.get(key), "a revisit keeps %s as saved" % key)
	assert_eq((after_revisit["record"] as Dictionary).get("runs"), 2.0, "the revisit counts as a run")
	assert_eq((after_revisit["record"] as Dictionary).get("dailies_completed"), 1.0, "but not as a completed daily")
	live = null
	scene = null
	await _assert_nothing_survives()
	_report()


# --- Death ----------------------------------------------------------------------------------------------------------


func test_a_reckless_hero_dies_in_the_daily_and_the_saved_character_is_kept() -> void:
	assert_eq(SaveManager.create_profile(NORMAL_NAME, &"body.human_m", false), "")
	var before := IntegrationFlow.saved_profile(NORMAL_NAME)
	var main := await flow.open_menu()
	if not _flow_ok("the menu"):
		return
	var home := main.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	assert_eq(main.selected_profile_name(), NORMAL_NAME, "the only character is selected")
	await flow.wait_until(func() -> bool: return not bool(home.daily_state()["checking"]), IntegrationFlow.STEP_TIMEOUT,
			"the daily date")
	await flow.tap(KEY_D)
	var scene := await flow.await_dungeon("D starts the daily")
	if not _flow_ok("the daily starts"):
		return
	var live := scene.context.run
	var daily_id := live.dungeon_id
	_make_frail(live)
	flow.instant_replay()
	var bot := RunPlayBot.new(live.selection.run_seed)
	bot.reckless = true
	bot.use_stash = false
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
	assert_false(result.profile_deleted, "a normal character survives its death")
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
	assert_eq(summary.saved_lines(), PackedStringArray(["Nothing saved", "Death discards the run.",
			"Your saved character is unchanged, and today's daily can be tried again."]))
	assert_true(summary.button(&"retry_daily").visible, "Try the daily again is offered (S5)")
	await flow.capture("summary_died")
	assert_eq(IntegrationFlow.read_marker(), {}, "the marker is gone after the death")
	var after := IntegrationFlow.saved_profile(NORMAL_NAME)
	for key: String in PROGRESS_KEYS:
		assert_eq(after.get(key), before.get(key), "a death keeps the saved %s" % key)
	assert_false((after.get("visited", []) as Array).has(daily_id), "a death does not mark the daily visited")
	var record: Dictionary = after.get("record", {})
	assert_eq(record.get("runs"), 1.0)
	assert_eq(record.get("deaths"), 1.0, "the death is counted")
	assert_eq(record.get("dailies_completed"), 0.0)
	# Try the daily again: the same daily starts at once (S5); abandoning it leads back to a summary, then home.
	main = flow.menu()
	await flow.click_control(summary.button(&"retry_daily"))
	scene = await flow.await_dungeon("Try the daily again starts the daily")
	if not _flow_ok("the retried daily"):
		return
	assert_eq(scene.context.run.dungeon_id, daily_id, "the same daily")
	assert_true(scene.context.run.leave_info().first_visit, "still a first visit: a death does not use the daily up")
	await _abandon_from_the_escape_menu()
	summary = await flow.await_summary("the retried daily's abandon")
	if not _flow_ok("the retried daily's summary"):
		return
	assert_eq(flow.finished[1].end, Enums.RunEnd.ABANDONED)
	main = flow.menu()
	await flow.tap(KEY_ENTER)
	home = main.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME)
	assert_false(bool(home.daily_state()["done"]), "the daily is still to be completed")
	var record_after: Dictionary = IntegrationFlow.saved_profile(NORMAL_NAME).get("record", {})
	assert_eq(record_after.get("runs"), 2.0, "both runs were counted")
	assert_eq(record_after.get("deaths"), 1.0)
	live = null
	scene = null
	await _assert_nothing_survives()
	_report()


func test_an_ironman_created_in_the_menu_dies_in_a_random_dungeon_and_is_deleted() -> void:
	var main := await flow.open_menu()
	if not _flow_ok("the menu"):
		return
	await flow.tap(KEY_C)
	var create := main.screen_node(MainMenu.SCREEN_CREATE) as CharacterCreateScreen
	await flow.frames(2)
	await flow.type_text(IRON_NAME)
	await flow.click_control(create.ironman_box())
	assert_true(create.ironman_box().button_pressed, "the ironman box was clicked on")
	assert_true(create.preview_shows_ironman(), "the preview shows the IRONMAN badge")
	assert_eq(create.create_button().text, "Create ironman character")
	await flow.capture("create_ironman")
	await flow.click_control(create.create_button())
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME, "Create goes home")
	var stored := SaveManager.get_profile(IRON_NAME)
	assert_not_null(stored)
	if stored == null:
		return
	assert_true(stored.ironman, "an ironman character was created")
	var home := main.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	await flow.wait_until(func() -> bool: return not bool(home.daily_state()["checking"]), IntegrationFlow.STEP_TIMEOUT,
			"the daily date")
	assert_true(home.daily_lines()[4].contains("Ironman: a death deletes %s" % IRON_NAME), "%s" % home.daily_lines())
	var scene := await _start_random(main, IRON_SEED)
	if scene == null:
		return
	var live := scene.context.run
	assert_eq(live.selection.kind, Enums.DungeonKind.RANDOM)
	assert_eq(live.selection.run_seed, IRON_SEED, "the typed seed is played (S7)")
	assert_true(bool(IntegrationFlow.read_marker().get("ironman", false)), "the marker says ironman")
	var header := scene.context.hud.sidebar().header().texts()
	assert_eq(header["badge"], "RANDOM", "the sidebar shows a random run")
	assert_eq(header["mode"], str(IRON_SEED), "and its seed (S7)")
	assert_true(bool(header["ironman"]), "and the ironman badge")
	await flow.capture("random_ironman_start")
	_make_frail(live)
	flow.instant_replay()
	var bot := RunPlayBot.new(IRON_SEED)
	bot.reckless = true
	bot.use_stash = false
	bot.descend_after = 40
	await flow.play_until(bot, flow.run_over, DEATH_ROUNDS)
	assert_true(live.ended, "the reckless ironman died within %d rounds" % DEATH_ROUNDS)
	var summary := await flow.await_summary("the ironman's death ends on the run summary")
	if not _flow_ok("the ironman's summary"):
		return
	var result := flow.finished[0]
	assert_eq(result.end, Enums.RunEnd.DIED)
	assert_true(result.profile_deleted, "an ironman death deletes the character (S5)")
	assert_eq(summary.headline()["text"], "YOU DIED")
	assert_true(summary.saved_lines().has("%s was an ironman character and has been deleted." % IRON_NAME),
			"%s" % summary.saved_lines())
	assert_false(summary.button(&"replay_seed").visible, "a deleted character cannot replay the seed")
	await flow.capture("summary_ironman_deleted")
	assert_null(SaveManager.get_profile(IRON_NAME), "the character is gone")
	assert_eq(IntegrationFlow.saved_profile(IRON_NAME), {}, "and gone from save.json")
	assert_eq(IntegrationFlow.read_marker(), {}, "the marker is gone")
	main = flow.menu()
	await flow.tap(KEY_ENTER)
	home = main.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	assert_eq(main.selected_profile_name(), "", "nobody is selected")
	assert_eq(home.character_texts(), PackedStringArray(["No character yet. Press C to create one."]))
	_report()


# --- Abandon --------------------------------------------------------------------------------------------------------


func test_abandon_from_the_escape_menu_keeps_a_normal_character_unchanged() -> void:
	assert_eq(SaveManager.create_profile(NORMAL_NAME, &"body.human_f", false), "")
	var before := IntegrationFlow.saved_profile(NORMAL_NAME)
	var main := await flow.open_menu()
	if not _flow_ok("the menu"):
		return
	var home := main.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	await flow.wait_until(func() -> bool: return not bool(home.daily_state()["checking"]), IntegrationFlow.STEP_TIMEOUT,
			"the daily date")
	await flow.tap(KEY_D)
	var scene := await flow.await_dungeon("D starts the daily")
	if not _flow_ok("the daily starts"):
		return
	var live := scene.context.run
	var daily_id := live.dungeon_id
	var bot := RunPlayBot.new(live.selection.run_seed)
	bot.use_stash = false
	await flow.play_until(bot, func() -> bool: return false, 4)
	# Esc opens the escape menu, A its abandon confirmation; the danger button abandons.
	await flow.press_action(&"cancel")
	var menu_dialog := await flow.await_run_dialog(&"menu", "Esc opens the escape menu")
	if not _flow_ok("the escape menu"):
		return
	var menu_lines := _dialog_texts(menu_dialog)
	assert_true(menu_lines[0].begins_with("Daily"), "the escape menu names the mode: %s" % menu_lines)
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
	assert_eq(_dialog_texts(confirm), PackedStringArray(["Nothing from this run will be kept.",
			"A failed daily can be tried again."]))
	await flow.capture("abandon_confirm")
	await flow.wait_seconds(0.3)
	await flow.click_control(confirm.button_node(&"abandon"))
	var summary := await flow.await_summary("the abandon ends on the run summary")
	if not _flow_ok("the abandon's summary"):
		return
	var result := flow.finished[0]
	assert_eq(result.end, Enums.RunEnd.ABANDONED)
	assert_false(result.saved)
	assert_false(result.profile_deleted)
	assert_eq(summary.headline()["text"], "RUN ABANDONED")
	assert_eq(summary.saved_lines(), PackedStringArray(["Nothing saved", "Abandoning discards the run.",
			"Your saved character is unchanged, and today's daily can be tried again."]))
	assert_true(summary.recap_lines().is_empty(), "no death recap for an abandon")
	await flow.capture("summary_abandoned")
	assert_eq(IntegrationFlow.read_marker(), {}, "the marker is gone after the abandon")
	var after := IntegrationFlow.saved_profile(NORMAL_NAME)
	for key: String in PROGRESS_KEYS:
		assert_eq(after.get(key), before.get(key), "an abandon keeps the saved %s" % key)
	assert_false((after.get("visited", []) as Array).has(daily_id), "an abandoned daily stays open")
	var record: Dictionary = after.get("record", {})
	assert_eq(record.get("runs"), 1.0, "the abandon counts as a run")
	assert_eq(record.get("deaths"), 0.0, "but not as a death")
	live = null
	scene = null
	await _assert_nothing_survives()
	_report()


func test_an_ironman_abandon_needs_a_hold_and_deletes_the_character() -> void:
	assert_eq(SaveManager.create_profile(IRON_NAME, &"body.human_m", true), "")
	var main := await flow.open_menu()
	if not _flow_ok("the menu"):
		return
	var scene := await _start_random(main, IRON_SEED)
	if scene == null:
		return
	await flow.press_action(&"cancel")
	await flow.await_run_dialog(&"menu", "Esc opens the escape menu")
	await flow.wait_seconds(0.3)
	await flow.tap(KEY_A)
	var confirm := await flow.await_run_dialog(&"abandon", "A opens the abandon confirmation")
	if not _flow_ok("the abandon confirmation"):
		return
	assert_true(_dialog_texts(confirm).has("IRONMAN: abandoning counts as a death. %s will be deleted." % IRON_NAME),
			"%s" % _dialog_texts(confirm))
	var hold := confirm.button_node(&"abandon")
	assert_eq(hold.text, "Hold to abandon")
	await flow.capture("ironman_abandon_confirm")
	await flow.wait_seconds(0.3)
	# A click is not enough: the run goes on.
	await flow.click_control(hold)
	await flow.frames(3)
	assert_false(scene.context.run.ended, "a click does not abandon an ironman run")
	await flow.hold_control(hold, 1.25)
	var summary := await flow.await_summary("the held abandon ends on the run summary")
	if not _flow_ok("the ironman abandon's summary"):
		return
	var result := flow.finished[0]
	assert_eq(result.end, Enums.RunEnd.ABANDONED)
	assert_true(result.profile_deleted, "an ironman abandon counts as a death (S5)")
	assert_true(summary.saved_lines().has("%s was an ironman character and has been deleted." % IRON_NAME),
			"%s" % summary.saved_lines())
	assert_null(SaveManager.get_profile(IRON_NAME))
	assert_eq(IntegrationFlow.saved_profile(IRON_NAME), {}, "gone from save.json")
	assert_eq(IntegrationFlow.read_marker(), {})
	_report()


func test_closing_the_window_mid_run_abandons_first_and_an_ironman_is_lost() -> void:
	assert_eq(SaveManager.create_profile(IRON_NAME, &"body.human_m", true), "")
	var main := await flow.open_menu()
	if not _flow_ok("the menu"):
		return
	var scene := await _start_random(main, IRON_SEED)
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
	assert_eq(_dialog_texts(confirm), PackedStringArray(["The run in progress will be lost: only the exit door saves.",
			"Ironman: %s will be deleted." % IRON_NAME]))
	await flow.capture("quit_confirm")
	var hold := confirm.button_node(&"quit")
	assert_eq(hold.text, "Hold to quit")
	await flow.wait_seconds(0.3)
	await flow.hold_control(hold, 1.25)
	await flow.wait_until(func() -> bool: return quits[0] > 0, IntegrationFlow.STEP_TIMEOUT, "the game quits")
	if not _flow_ok("the quit"):
		return
	assert_eq(quits[0], 1, "the game quits once")
	assert_eq(flow.finished.size(), 1, "the run was ended before quitting")
	assert_eq(flow.finished[0].end, Enums.RunEnd.ABANDONED, "quitting abandons the run")
	assert_true(flow.finished[0].profile_deleted, "an ironman who quits mid-run is deleted (S5)")
	assert_eq(IntegrationFlow.saved_profile(IRON_NAME), {}, "gone from save.json")
	assert_eq(IntegrationFlow.read_marker(), {}, "no marker is left for the next launch to report")
	_report()


# --- The shared stash -----------------------------------------------------------------------------------------------


func test_the_shared_stash_carries_an_item_from_one_character_to_another() -> void:
	assert_eq(SaveManager.create_profile(DEPOSITOR, &"body.human_f", false), "")
	assert_eq(SaveManager.create_profile(TAKER, &"body.human_m", false), "")
	var main := await flow.open_menu()
	if not _flow_ok("the menu"):
		return
	# The first character deposits a stack and leaves: the stash is saved with its run (G24).
	await _choose_character(main, DEPOSITOR)
	var scene := await _start_random(main, STASH_SEED)
	if scene == null:
		return
	await _open_stash(scene)
	if not _flow_ok("the depositor's stash"):
		return
	var ctx := scene.context
	# The Character window is dragged by its tab bar: the offset is remembered on this device (U7, UI_DESIGN 4.7).
	var window := ctx.windows.character()
	var docked_at := window.position
	await flow.drag(_tab_bar_grab_point(window), WINDOW_DRAG)
	assert_true(window.undocked, "the drag undocked the window")
	assert_eq(window.position, docked_at + WINDOW_DRAG, "the window followed the drag")
	var dragged_to := window.position
	var stash_tab := window.stash_tab()
	var bag := ctx.run.player.inventory
	var from_slot := _first_stack_slot(bag)
	assert_true(from_slot >= 0, "the bag holds something to deposit")
	if from_slot < 0:
		return
	var moved := bag.stack_at(from_slot)
	var item_id := String(moved.def.id)
	var count := moved.count
	assert_false(_stash_holds(ctx.run.stash, item_id, 1), "the shared stash starts without it")
	await flow.click_control(stash_tab.bag_grid().slot(from_slot))
	assert_null(bag.stack_at(from_slot), "a click on the bag slot moved the whole stack into the stash")
	assert_true(_stash_holds(ctx.run.stash, item_id, count), "the stash holds the deposit")
	await flow.capture("stash_deposited")
	await _leave_through_the_door(STASH_SEED)
	var summary := await flow.await_summary("the depositor's leave")
	if not _flow_ok("the depositor's summary") or summary == null:
		return
	assert_eq(flow.finished[0].end, Enums.RunEnd.LEFT_SAVED)
	assert_true(_records_hold(IntegrationFlow.read_save().get("stash", []), item_id, count),
			"save.json's shared stash holds the deposit")
	# R on the summary: Play this seed again opens the random dialog on the run's seed, with the revisit warning.
	main = flow.menu()
	assert_true(summary.button(&"replay_seed").visible, "a random run offers its seed again")
	await flow.tap(KEY_R)
	var replay := Overlay.top_modal() as RandomDungeonDialog
	assert_not_null(replay, "R opens the random dungeon dialog")
	if replay != null:
		assert_eq(replay.seed_field().text, str(STASH_SEED), "on the run's seed")
		assert_false(replay.warning_text().is_empty(), "with the revisit warning: a saved seed saves nothing again")
		await flow.tap(KEY_ESCAPE)
		assert_null(Overlay.top_modal(), "Esc cancels the dialog")
	# The second character finds it in the stash, takes it and leaves.
	await flow.frames(2)
	await flow.tap(KEY_ENTER)
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME, "Continue goes home")
	await _choose_character(main, TAKER)
	var taker_bag_before: Array = IntegrationFlow.saved_profile(TAKER).get("bag", [])
	scene = await _start_random(main, STASH_SEED)
	if scene == null:
		return
	assert_true(scene.context.run.leave_info().first_visit, "the seed is a first visit for the second character")
	await _open_stash(scene)
	if not _flow_ok("the taker's stash"):
		return
	ctx = scene.context
	window = ctx.windows.character()
	assert_eq(window.position, dragged_to, "the window opens where it was dragged in the earlier run")
	await flow.capture("stash_taker_window")
	assert_true(window.undocked)
	stash_tab = window.stash_tab()
	var stash_slot := _slot_of(ctx.run.stash, item_id)
	assert_true(stash_slot >= 0, "the second character sees the deposit in the shared stash")
	if stash_slot < 0:
		return
	await flow.click_control(stash_tab.stash_grid().slot(stash_slot))
	assert_true(_slot_of(ctx.run.stash, item_id) < 0, "a click on the stash slot took the stack")
	assert_true(_stash_holds(ctx.run.player.inventory, item_id, count), "into the bag")
	await _leave_through_the_door(STASH_SEED + 1)
	summary = await flow.await_summary("the taker's leave")
	if not _flow_ok("the taker's summary") or summary == null:
		return
	assert_eq(flow.finished[1].end, Enums.RunEnd.LEFT_SAVED)
	assert_false(_records_hold(IntegrationFlow.read_save().get("stash", []), item_id, 1),
			"the stash on disk no longer holds it")
	var taker_bag: Array = IntegrationFlow.saved_profile(TAKER).get("bag", [])
	assert_true(_records_hold(taker_bag, item_id, count), "the second character's saved bag holds it")
	assert_ne(taker_bag, taker_bag_before, "the second character's bag changed")
	_report()


# --- The run marker and an unclean exit -----------------------------------------------------------------------------


func test_the_run_marker_and_an_unclean_exit_cost_an_ironman_once() -> void:
	assert_eq(SaveManager.create_profile(IRON_NAME, &"body.human_m", true), "")
	assert_eq(SaveManager.create_profile(NORMAL_NAME, &"body.human_f", false), "")
	var main := await flow.open_menu()
	if not _flow_ok("the menu"):
		return
	await _choose_character(main, IRON_NAME)
	var scene := await _start_random(main, IRON_SEED)
	if scene == null:
		return
	var live := scene.context.run
	var marker := IntegrationFlow.read_marker()
	assert_eq(marker.get("name"), IRON_NAME, "the marker names the hero")
	assert_eq(marker.get("ironman"), true)
	assert_eq(marker.get("dungeon_id"), live.dungeon_id)
	assert_true(float(marker.get("started", 0)) > 0.0, "and when the run started")
	var bot := RunPlayBot.new(IRON_SEED)
	bot.use_stash = false
	await flow.play_until(bot, func() -> bool: return false, 3)
	assert_ne(IntegrationFlow.read_marker(), {}, "the marker stays while the run goes on")
	# The game dies mid-run: what is left on disk is the marker (a clean exit of the scene would remove it).
	var left_behind := IntegrationFlow.marker_text()
	await flow.drop_dungeon()
	assert_eq(IntegrationFlow.read_marker(), {}, "a scene that leaves the tree clears its marker")
	IntegrationFlow.write_marker(left_behind)
	# The next launch: the save is read again, the boot scene resolves the marker and the menu tells the player once.
	flow.use_save_folder()
	assert_eq(SaveManager.unclean_run().get("name"), IRON_NAME, "the next launch finds the marker")
	main = await flow.launch()
	if not _flow_ok("the relaunch"):
		return
	var notice := await flow.await_notice("the menu shows the ironman notice")
	if not _flow_ok("the ironman notice"):
		return
	assert_eq(notice.spec.title, "Ironman lost")
	await flow.capture("notice_ironman_lost")
	assert_true(_dialog_texts(notice)[0].begins_with("%s (ironman) was in a dungeon when the game closed." % IRON_NAME),
			"%s" % _dialog_texts(notice))
	assert_null(SaveManager.get_profile(IRON_NAME), "the ironman was deleted (S5)")
	assert_eq(IntegrationFlow.saved_profile(IRON_NAME), {}, "and is gone from save.json")
	assert_not_null(SaveManager.get_profile(NORMAL_NAME), "the other character is untouched")
	assert_eq(IntegrationFlow.read_marker(), {}, "the marker was resolved")
	await flow.wait_seconds(0.3)
	await flow.tap(KEY_ENTER)
	await flow.frames(3)
	assert_null(main.notice_dialog(), "OK closes the notice")
	assert_eq(main.pending_notices(), 0, "nothing else to tell")
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME)
	# Launched again: the notice is not repeated.
	flow.use_save_folder()
	main = await flow.launch()
	if not _flow_ok("the second relaunch"):
		return
	await flow.frames(3)
	assert_null(main.notice_dialog(), "the notice was shown once")
	assert_eq(main.pending_notices(), 0)
	# A normal character's interrupted run: kept, with a gentler notice, and the run counted.
	await _choose_character(main, NORMAL_NAME)
	var before := IntegrationFlow.saved_profile(NORMAL_NAME)
	scene = await _start_random(main, IRON_SEED)
	if scene == null:
		return
	left_behind = IntegrationFlow.marker_text()
	await flow.drop_dungeon()
	IntegrationFlow.write_marker(left_behind)
	flow.use_save_folder()
	main = await flow.launch()
	if not _flow_ok("the third relaunch"):
		return
	notice = await flow.await_notice("the menu shows the interrupted-run notice")
	if not _flow_ok("the interrupted-run notice"):
		return
	assert_eq(notice.spec.title, "Run interrupted")
	var interrupted := "Your last run with %s was interrupted. Nothing from it was kept." % NORMAL_NAME
	assert_eq(_dialog_texts(notice)[0], interrupted)
	var after := IntegrationFlow.saved_profile(NORMAL_NAME)
	for key: String in PROGRESS_KEYS:
		assert_eq(after.get(key), before.get(key), "an interrupted run keeps the saved %s" % key)
	assert_eq((after.get("record", {}) as Dictionary).get("runs"), 1.0, "the interrupted run is counted")
	live = null
	scene = null
	await _assert_nothing_survives()
	_report()


# --- A damaged save -------------------------------------------------------------------------------------------------


func test_a_damaged_save_is_set_aside_the_backup_loads_and_the_player_is_told() -> void:
	assert_eq(SaveManager.create_profile(NORMAL_NAME, &"body.human_f", false), "")
	var progress := SaveManager.get_profile(NORMAL_NAME)
	progress.level = 3
	assert_eq(SaveManager.commit_run(progress, []), "", "a second write rotates the first file to .bak")
	var save_path := IntegrationFlow.SAVE_DIR.path_join(SaveService.SAVE_KEY)
	var damaged := FileAccess.open(save_path, FileAccess.WRITE)
	damaged.store_string("{ \"version\": 1, \"profiles\": [ broken")
	damaged.close()
	# The next launch (DECISIONS S1): the damaged file is moved aside, the backup is loaded and written back.
	flow.use_save_folder()
	var main := await flow.launch()
	if not _flow_ok("the launch"):
		return
	var notice := await flow.await_notice("the menu tells the player about the save")
	if not _flow_ok("the save notice"):
		return
	assert_eq(notice.spec.title, "Save recovered")
	var text := _dialog_texts(notice)[0]
	assert_true(text.begins_with("Your save file could not be read. It was moved aside as save.json.corrupt-"), text)
	assert_true(text.ends_with(", and the backup was loaded."), text)
	assert_null(notice.button_node(&"folder"), "a recovered save offers no folder (only a new save does)")
	var kept := DirAccess.get_files_at(IntegrationFlow.SAVE_DIR)
	assert_true(Array(kept).any(func(file: String) -> bool: return file.begins_with("save.json.corrupt-")),
			"the damaged file is kept beside the save: %s" % kept)
	var restored := SaveManager.get_profile(NORMAL_NAME)
	assert_not_null(restored, "the character comes back from the backup")
	if restored != null:
		assert_eq(restored.level, 1, "as the backup had it")
	assert_eq(IntegrationFlow.saved_profile(NORMAL_NAME).get("level"), 1.0, "and the backup was written back")
	await flow.wait_seconds(0.3)
	await flow.tap(KEY_ENTER)
	await flow.frames(2)
	assert_null(main.notice_dialog(), "OK closes the notice")
	assert_eq(main.selected_profile_name(), NORMAL_NAME, "the recovered character is selected")
	_report()


# --- Every profile field through the real file ----------------------------------------------------------------------


func test_every_profile_field_survives_a_save_and_a_reload_through_the_file() -> void:
	assert_eq(SaveManager.create_profile(FULL_NAME, &"body.elf", true), "")
	var profile := SaveManager.get_profile(FULL_NAME)
	profile.level = 5
	profile.xp = 37
	profile.skill_points = 2
	profile.strength = 3
	profile.dexterity = 1
	profile.intellect = 4
	profile.willpower = 2
	profile.vitality = 5
	profile.hero_class = "class.adventurer"
	profile.bag.append({"slot": 18, "item": UNKNOWN_ITEM, "count": 2})
	profile.known_skills.append("skill.heal")
	profile.visited.append("dungeon.basicruins#20261023")
	profile.visited.append("dungeon.basicruins#77@offline")
	profile.gold = 250
	var member := CompanionRecord.new()
	member.uid = "20261029-0"
	member.name = "Brannoc"
	member.archetype_id = "archetype.guardian"
	member.level = 3
	# Two points a level (DECISIONS AT20): a member whose points match its level is never re-spread at load.
	member.strength = 3
	member.vitality = 1
	profile.companions.append(member)
	profile.party_last.append(member.uid)
	profile.guild = {"date": "20261029", "applicants_taken": [0]}
	profile.ledger.append({"run": "dungeon.basicruins#20261023", "found": 70})
	profile.market = MarketState.normalized({"date": "20261029", "goods_bought": [1], "sold_today": [
		{"item": "it.axe", "count": 1, "price": 42}], "sales": 42})
	profile.colosseum = ColosseumState.normalized({"date": "20261029", "won": {"novice": true}, "lost": {"champion": 1},
		"net": 1, "purses": 31, "costs": 30, "bouts": 1})
	var gold := {"slot": 0, "item": "item.gold", "count": 120}
	assert_eq(SaveManager.commit_run(profile, [gold, {"slot": 3, "item": UNKNOWN_STASH_ITEM, "count": 1}]), "",
			"the commit is written")
	# A later run cannot use records whose ids no longer resolve: its commit leaves them out, and the save keeps them
	# aside (DECISIONS S1) in the profile's and the stash's unknown lists.
	var later := SaveManager.get_profile(FULL_NAME)
	later.bag.assign(later.bag.filter(func(entry: Dictionary) -> bool: return entry["item"] != UNKNOWN_ITEM))
	assert_eq(SaveManager.commit_run(later, [gold]), "", "the later commit is written")
	var hotbar: Array = [{"kind": "skill", "id": "skill.fireball"}, null, {"kind": "item", "id": "item.healthpotion"}]
	assert_eq(SaveManager.save_prefs(FULL_NAME, {"hotbar": hotbar}), "", "the prefs are written")
	var result := RunResult.new()
	result.profile_name = FULL_NAME
	result.end = Enums.RunEnd.LEFT_SAVED
	result.kind = Enums.DungeonKind.DAILY
	assert_eq(SaveManager.record_run(result, "2026-10-23"), "", "the play record is written")
	var in_memory := SaveManager.get_profile(FULL_NAME).to_dict()
	var stash_in_memory := SaveManager.stash_records()
	# Every key of ARCHITECTURE §12 and §20.9 is set to something other than its default.
	var fresh := PlayerProfile.new().to_dict()
	for key: String in in_memory:
		if key != "name":
			assert_ne(in_memory[key], fresh[key], "the test sets %s" % key)
	assert_true(JSON.stringify(in_memory["unknown"]).contains(UNKNOWN_ITEM), "an unknown bag item is kept (S1)")
	# The next launch reads the same profile back from save.json.
	assert_true(FileAccess.file_exists(IntegrationFlow.SAVE_DIR.path_join(SaveService.SAVE_KEY)))
	var save_path := IntegrationFlow.SAVE_DIR.path_join(SaveService.SAVE_KEY)
	assert_true(FileAccess.file_exists(save_path + FileStore.BAK_SUFFIX), "the previous file was rotated to .bak")
	assert_false(FileAccess.file_exists(save_path + FileStore.TMP_SUFFIX), "no unfinished write is left")
	var on_disk := IntegrationFlow.read_save()
	assert_eq(on_disk.get("version"), float(SaveDocument.CURRENT_VERSION), "the current schema version (6: PE14)")
	assert_eq(IntegrationFlow.saved_profile(FULL_NAME), IntegrationFlow.as_json(in_memory),
			"save.json holds the profile")
	flow.use_save_folder()
	assert_eq(SaveManager.last_load_warning(), "", "the file loads cleanly")
	var reloaded := SaveManager.get_profile(FULL_NAME)
	assert_not_null(reloaded)
	if reloaded == null:
		return
	assert_eq(reloaded.to_dict(), in_memory, "every field comes back from the file, typed as before")
	assert_eq(reloaded.record["runs"], 1)
	assert_true(reloaded.record["runs"] is int, "numbers come back as ints")
	assert_eq(SaveManager.stash_records(), stash_in_memory, "the shared stash comes back")
	assert_true(JSON.stringify(on_disk.get("unknown_stash", [])).contains(UNKNOWN_STASH_ITEM),
			"an unknown stash item is written back (S1)")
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
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME, "Esc goes back home")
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


# Opens Characters (C), clicks the card of [param profile_name], then Play: the menu returns home with it selected.
func _choose_character(main: MainMenu, profile_name: String) -> void:
	await flow.tap(KEY_C)
	if main.current_screen() != MainMenu.SCREEN_CHARACTERS:
		fail("C did not open Characters (%s)" % main.current_screen())
		return
	var select := main.screen_node(MainMenu.SCREEN_CHARACTERS) as CharacterSelectScreen
	var card: ProfileCard = null
	for candidate: ProfileCard in select.cards():
		if candidate.profile_name() == profile_name:
			card = candidate
	if card == null:
		fail("no card for %s" % profile_name)
		return
	await flow.click_control(card)
	assert_eq(select.selected_name(), profile_name, "a click selects the card")
	await flow.click_control(select.action_button(&"play"))
	assert_eq(main.current_screen(), MainMenu.SCREEN_HOME, "Play goes home")
	assert_eq(main.selected_profile_name(), profile_name, "with %s selected" % profile_name)


# Clicks the stash chest (WorldInput.act_on_cell, the left click's handler: travel next to it, then bump it) and waits
# until the stash session is open and the Character window shows the Stash tab.
func _open_stash(scene: DungeonScene) -> void:
	var ctx := scene.context
	var chest := ctx.queries.known_interactable(Enums.InteractKind.STASH)
	if chest == null:
		fail("the stash chest is not in view at the start")
		return
	ctx.world_input.act_on_cell(chest.cell)
	await flow.wait_until(func() -> bool: return ctx.run.stash_open and ctx.input.is_idle() \
			and not ctx.travel.is_active(), IntegrationFlow.STEP_TIMEOUT, "the click on the stash chest opens it")
	await flow.frames(2)
	var window := ctx.windows.character()
	assert_true(window.is_open() and window.current_tab() == WindowManager.TAB_STASH, "the Stash tab is shown (4.12)")


# Walks to the exit door with a bot (through PlayerInput), presses < and confirms the leave dialog with Enter.
func _leave_through_the_door(bot_seed: int) -> void:
	var live := flow.run()
	if live == null:
		fail("no run to leave")
		return
	var walker := RunPlayBot.new(bot_seed)
	walker.leave_floor = 0
	walker.leave_after = 0
	walker.use_stash = false
	await flow.play_until(walker, flow.at_exit.bind(walker), 80, false)
	if not walker.wants_to_leave(live):
		fail("the hero did not reach the exit door")
		return
	await flow.press_action(&"leave")
	await flow.await_run_dialog(&"leave", "< opens the leave dialog")
	await flow.wait_seconds(0.3)
	await flow.tap(KEY_ENTER)


# Every run the flow saw and its dungeon scene are freed once the test dropped its references (no reference cycle or
# lingering connection keeps a finished run alive across runs).
func _assert_nothing_survives() -> void:
	await flow.frames(3)
	assert_eq(flow.survivors(), {"runs": 0, "scenes": 0}, "finished runs and their scenes are freed")


# A point of [param window]'s tab bar right of its last tab (its empty area drags the window, 4.7), canvas coordinates.
static func _tab_bar_grab_point(window: GameWindow) -> Vector2:
	var bar := window.tabs
	var last := bar.get_tab_rect(bar.tab_count - 1)
	return bar.get_global_rect().position + Vector2(last.end.x + 16, last.get_center().y)


# Esc (the escape menu), A (its abandon confirmation), then a click on Abandon run (a normal character's run).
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


# The first occupied slot of [param inventory], or -1.
static func _first_stack_slot(inventory: Inventory) -> int:
	for i in inventory.slots.size():
		if inventory.stack_at(i) != null:
			return i
	return -1


# The first slot of [param inventory] holding [param item_id], or -1.
static func _slot_of(inventory: Inventory, item_id: String) -> int:
	for i in inventory.slots.size():
		var stack := inventory.stack_at(i)
		if stack != null and String(stack.def.id) == item_id:
			return i
	return -1


# Whether [param inventory] holds at least [param count] of [param item_id].
static func _stash_holds(inventory: Inventory, item_id: String, count: int) -> bool:
	var total := 0
	for stack: ItemStack in inventory.stacks():
		if String(stack.def.id) == item_id:
			total += stack.count
	return total >= count


# Whether the save records [param records] hold at least [param count] of [param item_id].
static func _records_hold(records: Variant, item_id: String, count: int) -> bool:
	var total := 0
	if records is Array:
		for record: Variant in records:
			if record is Dictionary and str((record as Dictionary).get("item", "")) == item_id:
				total += int((record as Dictionary).get("count", 0))
	return total >= count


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


# Opens the random dungeon dialog with R, types [param run_seed] over the rolled one and starts it with Enter; returns
# the running dungeon scene (null on a failure, already reported).
func _start_random(main: MainMenu, run_seed: int) -> DungeonScene:
	await flow.tap(KEY_R)
	var ok := await flow.wait_until(func() -> bool: return Overlay.top_modal() is RandomDungeonDialog,
			IntegrationFlow.STEP_TIMEOUT, "R opens the random dungeon dialog")
	if not ok:
		_flow_ok("the random dungeon dialog")
		return null
	var dialog := Overlay.top_modal() as RandomDungeonDialog
	await flow.frames(2)
	assert_eq(tree.root.gui_get_focus_owner(), dialog.seed_field(), "the seed field has the focus")
	await flow.tap(KEY_A, 0, false, true)
	await flow.type_text(str(run_seed))
	assert_eq(dialog.seed_field().text, str(run_seed), "the seed was typed")
	await flow.wait_seconds(0.3)
	await flow.tap(KEY_ENTER)
	var scene := await flow.await_dungeon("Enter starts the random dungeon")
	if not _flow_ok("the random dungeon starts"):
		return null
	assert_false(is_instance_valid(main), "the menu scene was replaced")
	return scene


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
		"New feats: %s" % _feat_names(result),
	])


# The New feats row's value of [param result] (UI_DESIGN 21.5): its feats' names, or "none".
static func _feat_names(result: RunResult) -> String:
	var names := PackedStringArray()
	for feat_id: String in result.feats:
		var def := DB.config.feats.feat(StringName(feat_id))
		if def != null:
			names.append(def.display_name)
	return ", ".join(names) if not names.is_empty() else "none"


# The dungeon id of the last run the flow saw end.
static func live_id(integration: IntegrationFlow) -> String:
	if integration.ended_runs.is_empty():
		return ""
	return str(integration.ended_runs[integration.ended_runs.size() - 1]["dungeon_id"])
