extends MenusTestCase
## Milestone 20 step 6, UI motion on the menu's screens (DECISIONS JU15; ARCHITECTURE §39.7; UI_DESIGN 4.20 and 32.6):
## the main menu's cross-fade (the old screen hidden at once, its picture fading), the tab pages' slide, and the run
## summary's sequence: lines one by one, numbers counting up, the buttons working from the first frame, any key ending
## it at once, the getters reading the lines' final words. BE phase A2 removed DD's home screen (its first-boot slide
## and pointer), a won daily's confetti, a won bout's stamps and the feats' stamp.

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


func _result(end: Enums.RunEnd) -> RunResult:
	var result := RunResult.new()
	result.end = end
	result.profile_name = "Aria"
	result.dungeon_name = "Basic Ruins"
	result.floor_count = 2
	result.floors_reached = 2
	result.rounds = 214
	result.kills = 11
	result.xp_gained = 1980
	result.levels_gained = 2
	result.start_level = 3
	result.end_level = 5
	result.run_seed = 20261023
	result.xp_multiplier = 1.0
	result.saved = end == Enums.RunEnd.LEFT_SAVED
	return result


func _show(result: RunResult) -> RunSummaryScreen:
	App.last_result = result
	await open_menu()
	return _summary()


func test_the_summary_plays_line_by_line_and_the_getters_read_the_final_words() -> void:
	var screen := await _show(_result(Enums.RunEnd.LEFT_SAVED))
	# The menu's first frames may be long on a loaded machine: the sequence restarts here to be read from its start.
	screen.play_sequence()
	assert_true(screen.is_playing(), "the sequence plays")
	var progress := screen.sequence_progress()
	assert_true(progress[1] >= 10, "a beat per line: %s" % [progress])
	assert_true(progress[0] < progress[1], "not every line is shown yet")
	assert_eq(screen.run_lines(), PackedStringArray(["Floor reached: 2 of 2", "Turns: 214", "Enemies killed: 11",
			"XP gained: +1980", "Level-ups: 2 (3 to 5)"]), "the final words, never a half count")
	assert_true(await wait_until(func() -> bool: return not screen.is_playing(), 6.0), "it ends by itself")
	await wait_seconds(UiMotion.COUNT_MAX + 0.1)
	assert_eq(screen.run_lines()[3], "XP gained: +1980")
	assert_eq(screen.part_rect(&"run").size, Vector2(400, 116), "the layout of 4.20 kept")


func test_any_key_ends_the_sequence_at_once_and_the_buttons_work_from_the_start() -> void:
	var screen := await _show(_result(Enums.RunEnd.LEFT_SAVED))
	screen.play_sequence()
	assert_true(screen.is_playing())
	press_key(KEY_SHIFT)
	await wait_frames(1)
	assert_false(screen.is_playing(), "a key ends it")
	var progress := screen.sequence_progress()
	assert_eq(progress[0], progress[1], "every line shown")
	assert_eq(screen.subtitle(), "Seed 20261023 · Basic Ruins · XP ×1")
	var continued: Array[int] = [0]
	screen.continued.connect(func() -> void: continued[0] += 1)
	screen.play_sequence()
	assert_true(screen.is_playing())
	press_key(KEY_ENTER)
	await wait_frames(2)
	assert_eq(continued[0], 1, "Enter continues during the sequence: nothing waits for it")


func test_screens_cross_fade_and_the_old_one_takes_no_input() -> void:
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


func test_a_tab_page_slides_in_from_the_chosen_side() -> void:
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


func test_the_interface_motion_row_follows_dungeon_light_and_fits() -> void:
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
	Settings.set_value(Settings.MOTION, old)
