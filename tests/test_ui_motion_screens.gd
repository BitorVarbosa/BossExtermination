extends MenusTestCase
## The menus' motion (BE phase C5; GDD §16.2 S9 and S15-S23, §16.12; the review changes 2-4; replaces milestone 20's
## cross-fade and DD's summary-sequence tests, which test_menus_summary.gd now covers for BE's summary): the panel swap
## between menu screens (deeper: the old panel flies up as a picture, the new one springs up from below; back: mirrored)
## with the old screen taking no input from the first frame; the staged children (headers, cards one after another with
## a pop, rows, then the button row 0.10 s after the last card; a key finishing it); the detail panels' calm refresh that
## never scales; Settings and Help static; Interface motion Calm and Off reaching the menus; the Interface tab's rows in
## BE's order.

var _old: Dictionary = {}


func before_each() -> void:
	await super()
	for setting: StringName in [Settings.MOTION, Settings.REDUCE_FLASHING]:
		_old[setting] = Settings.get_value(setting)
	Settings.set_value(Settings.MOTION, Settings.MOTION_FULL)
	Settings.set_value(Settings.REDUCE_FLASHING, false)


func after_each() -> void:
	for setting: StringName in _old:
		Settings.set_value(setting, _old[setting])
	_old.clear()
	await super()


func test_screens_swap_as_panels_and_the_old_one_takes_no_input() -> void:
	await open_menu()
	var shown_home := home()
	var cues: Array[StringName] = []
	var listener := func(cue: StringName) -> void: cues.append(cue)
	Audio.cue_played.connect(listener)
	menu.show_screen(MainMenu.SCREEN_BOSS)
	Audio.cue_played.disconnect(listener)
	var boss := boss_screen()
	assert_false(shown_home.visible, "the old screen is hidden at once (it takes no input)")
	assert_true(boss.visible, "the new one is there, usable from its first frame")
	assert_true(cues.has(MainMenu.UNFOLD_CUE), "a selection screen unfolds with its cue")
	await wait_frames(1)
	assert_true(MenuMotion.is_swapping(boss), "S16: the new panel springs in")
	assert_true(UiMotion.visual_offset(boss).y > 0.0, "going deeper it comes from below")
	assert_true(await wait_until(func() -> bool: return not MenuMotion.is_swapping(boss), 2.0), "it settles")
	assert_eq(UiMotion.visual_offset(boss), Vector2.ZERO)
	menu.show_screen(MainMenu.SCREEN_HOME)
	await wait_frames(1)
	assert_true(UiMotion.visual_offset(home()).y < 0.0, "back: the Main Menu drops in from above")
	MenuMotion.finish_swap(home())


func test_the_children_land_one_after_another_and_a_key_finishes_them() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_BOSS)
	var boss := boss_screen()
	var staged := MenuStage.of(boss)
	assert_not_null(staged, "S17: the screen's children are staged")
	if staged == null:
		return
	var kinds := staged.kinds()
	var starts := staged.starts()
	assert_eq(kinds[0], MenuStage.KIND_HEADER, "the header drops in first")
	var cards := 0
	var last_card := 0.0
	for i: int in kinds.size():
		if kinds[i] == MenuStage.KIND_CARD:
			cards += 1
			last_card = starts[i]
	assert_eq(cards, 5, "the five cards land one after another")
	assert_near(starts[0], MenuMotion.STAGE_DELAY, 0.001, "0.08 s after the panel")
	assert_near(starts[1] - starts[0], MenuMotion.STAGE_GAP, 0.001, "0.05 s apart")
	var buttons_at := starts[starts.size() - 1]
	assert_eq(kinds[kinds.size() - 1], MenuStage.KIND_BUTTONS)
	assert_true(buttons_at >= last_card + MenuMotion.BUTTONS_AFTER - 0.001, "the button row after the last card")
	assert_eq(boss.cards()[4].modulate.a, 0.0, "a card waits transparent until its turn")
	await press_key(KEY_SHIFT)
	assert_null(MenuStage.of(boss), "a key finishes the arrival")
	for card: BossCardButton in boss.cards():
		assert_eq(card.modulate.a, 1.0)
		assert_eq(UiMotion.visual_offset(card), Vector2.ZERO)


func test_detail_panels_refresh_without_scaling() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_BOSS)
	await wait_frames(2)
	var boss := boss_screen()
	MenuStage.finish_of(boss)
	assert_true(UiMotion.is_scale_locked(boss.detail_panel()), "the detail panel never scales (review change 3)")
	boss.cards()[1].grab_focus()
	await wait_frames(1)
	assert_eq(boss.shown_card(), boss.cards()[1], "the focused card's details show")
	assert_eq(UiMotion.visual_scale(boss.detail_panel()), Vector2.ONE)
	menu.show_screen(MainMenu.SCREEN_CHARACTER, {"boss": &"boss.morvath"})
	await wait_frames(2)
	assert_true(UiMotion.is_scale_locked(character_screen().detail_panel()))


func test_settings_and_help_are_static() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_SETTINGS)
	var settings := menu.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	assert_true(UiMotion.is_static(settings), "Settings is static (review change 4)")
	assert_false(settings.is_staged(), "its rows are not staged")
	await wait_frames(1)
	settings.show_tab(SettingsScreen.TAB_AUDIO)
	await wait_frames(1)
	assert_null(settings.opening(), "tabs switch at once: no page slides in")
	for row: SettingRow in settings.rows():
		assert_eq(UiMotion.visual_offset(row), Vector2.ZERO)
	menu.show_screen(MainMenu.SCREEN_HOME)
	await wait_frames(1)
	var help := menu.open_help()
	await wait_frames(1)
	assert_true(UiMotion.is_static(help) and UiMotion.is_scale_locked(help), "Help is static and never scales")
	help.show_tab(HelpOverlay.TAB_HUNT)
	assert_null(UiOpening.of(help), "its tabs switch at once")
	help.close_overlay()


func test_the_interface_rows_are_be_s_and_fit() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_SETTINGS)
	var settings := menu.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	settings.show_tab(SettingsScreen.TAB_INTERFACE)
	await wait_frames(2)
	var keys: Array[StringName] = []
	for row: SettingRow in settings.rows():
		keys.append(row.key)
	assert_false(keys.has(Settings.LIGHT), "Dungeon light is retired (GDD §15.8)")
	var blood := keys.find(Settings.BLOOD)
	assert_eq(keys[blood - 1], Settings.PARTICLES, "Blood after Particles")
	assert_eq(keys[blood + 1], Settings.MOTION, "Interface motion after Blood")
	assert_true(keys.has(Settings.CREATURE_PLATES) and keys.has(Settings.QUEST_TRACKER), "BE's rows (GDD §15.8)")
	assert_eq(settings.row_for(Settings.MOTION).value_text(), "Full", "Full by default")
	var last := settings.rows()[-1].get_global_rect().end.y
	assert_true(last <= 540.0 - 37.0, "the tab's %d rows end at %d, above the bottom row" % [keys.size(), last])


func test_interface_motion_calm_and_off_reach_the_menus() -> void:
	await open_menu()
	Settings.set_value(Settings.MOTION, Settings.MOTION_OFF)
	menu.show_screen(MainMenu.SCREEN_BOSS)
	var boss := boss_screen()
	assert_false(MenuMotion.is_swapping(boss), "Off: the screen appears at once")
	assert_null(MenuStage.of(boss), "Off: nothing is staged")
	assert_eq(UiMotion.visual_offset(boss), Vector2.ZERO)
	Settings.set_value(Settings.MOTION, Settings.MOTION_CALM)
	menu.show_screen(MainMenu.SCREEN_HOME)
	var calm := UiSpring.find(home(), MenuMotion.SWAP_CHANNEL)
	assert_not_null(calm, "Calm still swaps")
	await wait_frames(2)
	var lowest := -INF
	for i: int in 60:
		lowest = maxf(lowest, UiMotion.visual_offset(home()).y)
		if not MenuMotion.is_swapping(home()):
			break
		await wait_frames(1)
	assert_true(lowest <= 0.0, "Calm drops in from above and never overshoots below its place (%s)" % lowest)
