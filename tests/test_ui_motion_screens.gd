extends MenusTestCase
## Milestone 20 step 6, UI motion on the menu's screens (DECISIONS JU15; ARCHITECTURE §39.7; UI_DESIGN 4.20 and 32.6):
## the main menu's cross-fade (the old screen hidden at once, its picture fading), the home screen's first-boot slide
## of its buttons, the tab pages' slide, and the run summary's sequence: lines one by one, numbers counting up, stamps,
## a won daily's confetti, the buttons working from the first frame, any key ending it at once, the getters reading the
## lines' final words.

var _old: Dictionary = {}


func before_each() -> void:
	await super()
	for setting: StringName in [Settings.PARTICLES, Settings.REDUCE_FLASHING]:
		_old[setting] = Settings.get_value(setting)
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_FULL)
	Settings.set_value(Settings.REDUCE_FLASHING, false)


func after_each() -> void:
	for setting: StringName in _old:
		Settings.set_value(setting, _old[setting])
	_old.clear()
	await super()


func _summary() -> RunSummaryScreen:
	return menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen


func _result(end: Enums.RunEnd, kind: Enums.DungeonKind = Enums.DungeonKind.DAILY) -> RunResult:
	var result := RunResult.new()
	result.end = end
	result.profile_name = "Aria"
	result.dungeon_name = "Basic Ruins"
	result.kind = kind
	result.floor_count = 2
	result.floors_reached = 2
	result.rounds = 214
	result.kills = 11
	result.xp_gained = 1980
	result.levels_gained = 2
	result.start_level = 3
	result.end_level = 5
	result.run_seed = 20261023
	result.date_text = "2026-10-23"
	result.from_network = true
	result.xp_multiplier = 10.0
	result.saved = end == Enums.RunEnd.LEFT_SAVED
	return result


func _show(result: RunResult) -> RunSummaryScreen:
	App.last_result = result
	await open_menu()
	return _summary()


func test_the_summary_plays_line_by_line_and_the_getters_read_the_final_words() -> void:
	make_profile("Aria")
	var screen := await _show(_result(Enums.RunEnd.LEFT_SAVED))
	# The menu's first frames may be long on a loaded machine: the sequence restarts here to be read from its start.
	screen.play_sequence()
	assert_true(screen.is_playing(), "the sequence plays")
	var progress := screen.sequence_progress()
	assert_true(progress[1] >= 10, "a beat per line: %s" % [progress])
	assert_true(progress[0] < progress[1], "not every line is shown yet")
	assert_eq(screen.run_lines(), PackedStringArray(["Floor reached: 2 of 2", "Turns: 214", "Enemies killed: 11",
			"XP gained: +1980", "Level-ups: 2 (3 to 5)", "New feats: none"]), "the final words, never a half count")
	assert_true(await wait_until(func() -> bool: return not screen.is_playing(), 6.0), "it ends by itself")
	await wait_seconds(UiMotion.COUNT_MAX + 0.1)
	assert_eq(screen.run_lines()[3], "XP gained: +1980")
	assert_eq(screen.part_rect(&"run").size, Vector2(400, 116), "the layout of 4.20 kept")


func test_any_key_ends_the_sequence_at_once_and_the_buttons_work_from_the_start() -> void:
	make_profile("Aria")
	var screen := await _show(_result(Enums.RunEnd.LEFT_SAVED))
	screen.play_sequence()
	assert_true(screen.is_playing())
	press_key(KEY_SHIFT)
	await wait_frames(1)
	assert_false(screen.is_playing(), "a key ends it")
	var progress := screen.sequence_progress()
	assert_eq(progress[0], progress[1], "every line shown")
	assert_eq(screen.subtitle(), "Daily · Fri 23 Oct 2026 · Basic Ruins · online, XP ×10")
	var continued: Array[int] = [0]
	screen.continued.connect(func() -> void: continued[0] += 1)
	screen.play_sequence()
	assert_true(screen.is_playing())
	press_key(KEY_ENTER)
	await wait_frames(2)
	assert_eq(continued[0], 1, "Enter continues during the sequence: nothing waits for it")


func test_a_won_daily_rains_confetti_and_a_death_does_not() -> void:
	make_profile("Aria")
	var screen := await _show(_result(Enums.RunEnd.LEFT_SAVED))
	assert_true(RunSummaryScreen.is_won_daily(screen.shown_result()))
	assert_not_null(screen.bursts())
	assert_true(screen.bursts().live_count() > 0, "confetti falls")
	assert_true(screen.bursts().particle_bursts().has(RunSummaryScreen.CONFETTI))
	var died := _result(Enums.RunEnd.DIED)
	died.saved = false
	assert_false(RunSummaryScreen.is_won_daily(died))
	var random := _result(Enums.RunEnd.LEFT_SAVED, Enums.DungeonKind.RANDOM)
	assert_false(RunSummaryScreen.is_won_daily(random), "a daily's only")


# Milestone 21 step 5 (UI_DESIGN 33.6): a won Veteran bout, clean (purse 60, +15).
func _won_bout() -> RunResult:
	var result := _result(Enums.RunEnd.WON, Enums.DungeonKind.BOUT)
	result.bout_tier = Enums.BoutTier.VETERAN
	result.bout_arena = "The Pillars"
	result.bout_date = 20261023
	result.bout_enemies.assign(["Ghoul", "Gnoll", "Imp"])
	result.kills = 3
	result.rounds = 14
	result.clean = true
	result.prize = 75
	result.clean_bonus = 15
	result.bout_fee = 15
	result.treasury_before = 85
	result.treasury_after = 160
	result.xp_gained = 0
	return result


func test_a_won_bouts_summary_stamps_its_victory_and_its_purse_and_rains_confetti() -> void:
	make_profile("Aria")
	var cues: Array[StringName] = []
	var listener := func(cue: StringName) -> void: cues.append(cue)
	Audio.cue_played.connect(listener)
	var screen := await _show(_won_bout())
	screen.play_sequence()
	assert_true(RunSummaryScreen.is_won_bout(screen.shown_result()))
	var stamps := screen.stamp_targets()
	assert_eq(stamps.size(), 3, "VICTORY, the Purse and the Clean bonus land as stamps")
	assert_true(stamps[0] is MenuHeadline, "VICTORY first")
	assert_eq((stamps[1] as Label).text, "Purse: +60")
	assert_eq((stamps[2] as Label).text, "Clean bonus: +15")
	assert_eq(stamps[0].modulate.a, 0.0, "VICTORY waits for its stamp")
	assert_true(screen.bursts() != null and screen.bursts().particle_bursts().has(RunSummaryScreen.CONFETTI),
			"confetti rains as for a won daily")
	assert_true(await wait_until(func() -> bool: return not screen.is_playing(), 6.0))
	await wait_seconds(RunSummaryScreen.STAMP_SECONDS + 0.1)
	Audio.cue_played.disconnect(listener)
	assert_true(cues.count(RunSummaryScreen.STAMP_CUE) >= 3, "each stamp lands with its cue: %s" % [cues])
	assert_eq(stamps[0].modulate.a, 1.0)
	assert_eq(screen.headline()["text"], "VICTORY")
	# A lost bout stamps nothing and rains nothing.
	var lost := _won_bout()
	lost.end = Enums.RunEnd.YIELDED
	assert_false(RunSummaryScreen.is_won_bout(lost))
	screen.show_result(lost)
	screen.play_sequence()
	assert_eq(screen.stamp_targets().size(), 0)
	screen.finish_sequence()


func test_no_confetti_with_the_particles_off() -> void:
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_OFF)
	make_profile("Aria")
	var screen := await _show(_result(Enums.RunEnd.LEFT_SAVED))
	var count := screen.bursts().live_count() if screen.bursts() != null else 0
	assert_eq(count, 0)


func test_new_feats_land_as_a_stamp() -> void:
	make_profile("Aria")
	var result := _result(Enums.RunEnd.LEFT_SAVED)
	result.feats = PackedStringArray(["feat.survivor"])
	var cues: Array[StringName] = []
	var listener := func(cue: StringName) -> void: cues.append(cue)
	Audio.cue_played.connect(listener)
	var screen := await _show(result)
	assert_true(await wait_until(func() -> bool: return not screen.is_playing(), 6.0))
	await wait_seconds(RunSummaryScreen.STAMP_SECONDS + 0.1)
	Audio.cue_played.disconnect(listener)
	assert_true(cues.has(RunSummaryScreen.STAMP_CUE), "the stamp's cue")
	assert_true(screen.feats_line() != "none")


func test_screens_cross_fade_and_the_old_one_takes_no_input() -> void:
	make_profile("Aria")
	await open_menu()
	var shown_home := home()
	var cues: Array[StringName] = []
	var listener := func(cue: StringName) -> void: cues.append(cue)
	Audio.cue_played.connect(listener)
	menu.show_screen(MainMenu.SCREEN_SETTINGS)
	Audio.cue_played.disconnect(listener)
	var settings := menu.screen_node(MainMenu.SCREEN_SETTINGS)
	assert_false(shown_home.visible, "hidden at once")
	assert_true(UiMotion.is_vanishing(shown_home), "its picture fades out")
	assert_true(settings.visible, "the new one is there whole, under the old one's picture")
	assert_eq(settings.modulate.a, 1.0)
	# Milestone 21 step 2 (UI_DESIGN 33.3): Settings is a complex menu, so it unfolds with ui_unfold.
	assert_true(cues.has(MainMenu.UNFOLD_CUE) and not cues.has(MainMenu.SWITCH_CUE))
	assert_true(await wait_until(func() -> bool: return not UiMotion.is_vanishing(shown_home), 1.0))
	assert_null(UiMotion.vanish_ghost(shown_home), "the picture is gone")
	assert_eq(shown_home.modulate.a, 1.0, "ready for its next show")


func test_the_home_buttons_slide_in_on_the_first_boot_only() -> void:
	make_profile("Aria")
	HomeScreen.booted = false
	await open_menu()
	assert_true(HomeScreen.booted, "the first show was the boot")
	var characters := home().button(HomeScreen.BUTTON_CHARACTERS)
	# The boot's slide may be over already on a loaded machine: it is played again here to be read from its start.
	assert_eq(home().slide_in_buttons(), HomeScreen.BUTTON_ORDER.size(), "every button of the column")
	assert_eq(UiMotion.visual_offset(characters), Vector2(-UiMotion.BOOT_PIXELS, 0), "from 6 px left")
	assert_eq(characters.modulate.a, 0.0, "the last waits invisible for its turn")
	await wait_seconds(UiMotion.BOOT_STAGGER * HomeScreen.BUTTON_ORDER.size() + UiMotion.BOOT_SLIDE + 0.1)
	assert_eq(UiMotion.visual_offset(characters), Vector2.ZERO, "in place")
	assert_eq(characters.modulate.a, 1.0)
	await open_menu()
	assert_false(UiMotion.is_sliding(home().button(HomeScreen.BUTTON_DAILY)), "not on a later show")


func test_a_tab_page_slides_in_from_the_chosen_side() -> void:
	make_profile("Aria")
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_SETTINGS)
	await wait_seconds(UiMotion.SCREEN_FADE + 0.05)
	var settings := menu.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	UiOpening.finish_of(settings)
	# Milestone 21 step 2 (UI_DESIGN 33.3 "Tabs"): the page's rows replay stage 2 from the tab's side (a staged screen),
	# each on SNAP from 6 px (step 1) as it fades in; the parts are known on the next frame.
	UiOpening.driven = false
	settings.show_tab(SettingsScreen.TAB_AUDIO)
	await wait_frames(1)
	var opening := settings.opening()
	assert_not_null(opening)
	if opening != null:
		opening.resolve()
		opening.advance(0.0)
		var row := opening.part_controls(0)[0]
		assert_eq(UiMotion.visual_offset(row), Vector2(UiMotion.TAB_PIXELS, 0), "from the right")
		UiOpening.driven = true
		assert_true(await wait_until(func() -> bool: return UiOpening.of(settings) == null, 2.0))
		assert_eq(UiMotion.visual_offset(row), Vector2.ZERO)
		UiOpening.driven = false
		settings.show_tab(SettingsScreen.TAB_VIDEO)
		await wait_frames(1)
		var back := settings.opening()
		back.resolve()
		back.advance(0.0)
		assert_eq(UiMotion.visual_offset(back.part_controls(0)[0]), Vector2(-UiMotion.TAB_PIXELS, 0), "from the left")
	UiOpening.driven = true


# --- Milestone 21 step 1: springs on the menus (DECISIONS MJ6, MJ11; UI_DESIGN 33.2, 33.9) -----------------------------


func test_the_main_menu_pointer_slides_in_with_the_focus() -> void:
	make_profile("Aria")
	await open_menu()
	await wait_seconds(0.3)
	UiSpring.driven = false
	var characters := home().button(HomeScreen.BUTTON_CHARACTERS)
	characters.grab_focus()
	home()._process(0.0)
	var pointer := home().pointer()
	assert_true(pointer.visible, "the pointer shows with the focus")
	assert_eq(home().pointed_button(), characters)
	var box := characters.get_theme_stylebox(&"focus") as StyleBoxTexture
	assert_not_null(box)
	if box != null:
		assert_eq(box.expand_margin_left, 0.0, "the button's own focus box lost the pointer's columns")
	assert_eq(pointer.position, characters.position - Vector2(pointer.size.x, 0.0), "the pointer left of the button")
	assert_eq(pointer.size, Vector2(10.0, characters.size.y), "the 10 columns of the old focus box")
	var drawn: Array = [int(UiMotion.visual_offset(pointer).x)]
	for _i in 5:
		UiSpring.advance_all(1.0 / 60.0)
		drawn.append(int(UiMotion.visual_offset(pointer).x))
	UiSpring.driven = true
	assert_eq(drawn, [-4, -2, 0, 1, 0, 0], "SNAP from 4 px left")
	assert_eq(characters.position, characters.position.round(), "the button never moves")
	characters.release_focus()
	home()._process(0.0)
	assert_false(pointer.visible, "no focus, no pointer")


func test_the_interface_motion_row_follows_dungeon_light_and_fits() -> void:
	make_profile("Aria")
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_SETTINGS)
	await wait_seconds(UiMotion.SCREEN_FADE + 0.05)
	var settings := menu.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	settings.show_tab(SettingsScreen.TAB_INTERFACE)
	await wait_frames(2)
	var keys: Array[StringName] = []
	for row: SettingRow in settings.rows():
		keys.append(row.key)
	var at := keys.find(Settings.MOTION)
	assert_true(at > 0, "the Interface motion row is on the Interface tab")
	if at <= 0:
		return
	assert_eq(keys[at - 1], Settings.LIGHT, "after Dungeon light")
	var row := settings.rows()[at]
	assert_eq(row.shown_label(), "Interface motion")
	assert_eq(row.value_text(), "Full", "Full by default")
	var last := settings.rows()[-1].get_global_rect().end.y
	assert_true(last <= 540.0 - 37.0, "the tab's %d rows end at %d, above the bottom row" % [keys.size(), last])


# Milestone 21 step 4 (DECISIONS MJ11; UI_DESIGN 33.9): the Blood row, after Particles, Full by default; the tab's 18
# rows fit above the bottom row at 960×540.
func test_the_blood_row_follows_particles_and_fits() -> void:
	make_profile("Aria")
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_SETTINGS)
	await wait_seconds(UiMotion.SCREEN_FADE + 0.05)
	var settings := menu.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	settings.show_tab(SettingsScreen.TAB_INTERFACE)
	await wait_frames(2)
	var keys: Array[StringName] = []
	for row: SettingRow in settings.rows():
		keys.append(row.key)
	var at := keys.find(Settings.BLOOD)
	assert_true(at > 0, "the Blood row is on the Interface tab")
	if at <= 0:
		return
	assert_eq(keys[at - 1], Settings.PARTICLES, "after Particles")
	var row := settings.rows()[at]
	assert_eq(row.shown_label(), "Blood")
	assert_eq(row.value_text(), "Full", "Full by default")
	assert_eq(keys.find(Settings.LIGHT), at + 1, "Dungeon light follows it")
	var last := settings.rows()[-1].get_global_rect().end.y
	assert_true(last <= 540.0 - 37.0, "the tab's %d rows end at %d, above the bottom row" % [keys.size(), last])


func test_interface_motion_calm_and_off_reach_the_menus() -> void:
	make_profile("Aria")
	await open_menu()
	var old: Variant = Settings.get_value(Settings.MOTION)
	Settings.set_value(Settings.MOTION, Settings.MOTION_OFF)
	menu.show_screen(MainMenu.SCREEN_SETTINGS)
	await wait_seconds(UiMotion.SCREEN_FADE + 0.05)
	var settings := menu.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	settings.show_tab(SettingsScreen.TAB_AUDIO)
	var page := settings.find_children("*", "PixelScroll", true, false)
	if not page.is_empty():
		assert_eq(UiMotion.visual_offset(page[0] as CanvasItem), Vector2.ZERO, "Off: the page changes in place")
	assert_eq(home().slide_in_buttons(), HomeScreen.BUTTON_ORDER.size())
	var daily := home().button(HomeScreen.BUTTON_DAILY)
	assert_eq(UiMotion.visual_offset(daily), Vector2.ZERO, "Off: the boot's buttons only fade")
	Settings.set_value(Settings.MOTION, Settings.MOTION_CALM)
	home().slide_in_buttons()
	var characters := home().button(HomeScreen.BUTTON_CHARACTERS)
	assert_eq(UiMotion.visual_offset(characters), Vector2(-UiMotion.BOOT_PIXELS, 0), "Calm keeps the offset")
	assert_true(characters.modulate.a == 0.0)
	await wait_seconds(UiMotion.BOOT_SLIDE + 0.05)
	assert_eq(UiMotion.visual_offset(characters), Vector2.ZERO, "Calm: no stagger, the last is in place with the first")
	Settings.set_value(Settings.MOTION, old)
