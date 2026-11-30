extends MenusTestCase
## Milestone 21 step 2, the staged openings of the complex menus (DECISIONS MJ7; ARCHITECTURE §40.3; UI_DESIGN 33.3;
## juice2.md §14 step 2): the stages start in order within the cap and settle by 0.35 s; a screen is usable on its first
## frame (its controls in place, a click lands at once); the first key finishes the opening; the budget of 40 parts;
## a quick reopen of a window opens with its frame only; Calm opens in one block and Off fades only; a tab switch
## replays stage 2 from the tab's side; every complex menu screen stages within the cap; ui_unfold plays for them.
## Openings and springs are stepped by hand (UiOpening.driven, UiSpring.driven off) where frames are counted.

const STEP := 1.0 / 60.0

var _old_motion: Variant = null
var _hosts: Array[Control] = []


## A window that names its sections (GameWindow's default opens with the frame only).
class _StagedWindow:
	extends GameWindow
	var parts: Array = []

	func opening_sections() -> Array:
		return parts


func before_each() -> void:
	await super()
	_old_motion = Settings.get_value(Settings.MOTION)
	Settings.set_value(Settings.MOTION, Settings.MOTION_FULL)


func after_each() -> void:
	UiOpening.driven = true
	UiSpring.driven = true
	UiSpring.settle_all()
	for host: Control in _hosts:
		if is_instance_valid(host):
			host.queue_free()
	_hosts.clear()
	Settings.set_value(Settings.MOTION, _old_motion)
	await super()


# A host control on the canvas for synthetic openings.
func _host() -> Control:
	var host := Control.new()
	host.size = Vector2(960, 540)
	tree.root.add_child(host)
	_hosts.append(host)
	return host


func _label(parent: Control, at: Vector2, text: String = "Line") -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.size = Vector2(120, 16)
	parent.add_child(label)
	return label


# A scroll of [param count] 20-px rows, 100 px tall: five rows in view.
func _list(parent: Control, at: Vector2, count: int) -> PixelScroll:
	var scroll := PixelScroll.new()
	scroll.position = at
	scroll.size = Vector2(200, 100)
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 0)
	scroll.add_child(list)
	for i in count:
		var row := Control.new()
		row.custom_minimum_size = Vector2(180, 20)
		list.add_child(row)
	return scroll


# Steps an opening and the springs one 60-Hz frame.
func _step(opening: UiOpening) -> void:
	UiSpring.advance_all(STEP)
	if is_instance_valid(opening):
		opening.advance(STEP)


func test_the_stages_start_in_order_within_the_cap_and_settle_by_0_35_s() -> void:
	var host := _host()
	var title := _label(host, Vector2(0, 0), "Title")
	var scroll := _list(host, Vector2(400, 40), 12)
	var sections: Array = [scroll]
	for i in 8:
		sections.append(_label(host, Vector2(0, 40 + 20 * i)))
	var bottom := _label(host, Vector2(0, 500), "Back")
	await wait_frames(2)
	UiOpening.driven = false
	UiSpring.driven = false
	var opening := UiMotion.open_staged(host, [title], sections, [bottom])
	assert_not_null(opening)
	assert_eq(UiOpening.amount_of(title), 0.0, "nothing shows whole before its stage")
	opening.resolve()
	var starts := opening.starts()
	assert_eq(opening.part_count(), 1 + 5 + 8 + 1, "the frame, the five rows in view, eight sections, the bottom row")
	assert_eq(starts[0], 0.0, "the frame first")
	for j in 5:
		assert_near(starts[1 + j], 0.04 + 0.02 * j, 0.0001, "the list's rows from its section's start, 0.02 s apart")
	var expected: Array[float] = [0.07, 0.10, 0.13, 0.16, 0.19, 0.20, 0.20, 0.20]
	for i in 8:
		assert_near(starts[6 + i], expected[i], 0.0001, "the sections 0.03 s apart, none after 0.20 s")
	assert_near(starts[-1], 0.20, 0.0001, "the bottom row with the last section")
	for start: float in starts:
		assert_true(start <= UiOpening.CAP_MENU + 0.0001, "nothing starts after the cap")
	assert_eq(UiMotion.visual_offset(sections[1] as Control), Vector2(0, UiOpening.STAGE_RISE), "4 px below to start")
	var frames := ceili(UiOpening.SETTLED_MENU / STEP) + 1
	for _i in frames:
		_step(opening)
	assert_false(opening.is_running(), "settled by 0.35 s")
	for control: Control in [title, sections[3] as Control, bottom]:
		assert_eq(UiMotion.visual_offset(control), Vector2.ZERO, "in place")
		assert_eq(UiOpening.amount_of(control), 1.0, "opaque")
		assert_eq(control.modulate.a, 1.0, "its own modulate never changed")


func test_a_part_fades_in_over_0_08_s_as_it_springs_up() -> void:
	var host := _host()
	var title := _label(host, Vector2(0, 0), "Title")
	await wait_frames(1)
	UiOpening.driven = false
	UiSpring.driven = false
	var opening := UiMotion.open_staged(host, [title], [])
	opening.resolve()
	var drawn: Array = []
	var amounts: Array = []
	for _i in 6:
		_step(opening)
		drawn.append(int(UiMotion.visual_offset(title).y))
		amounts.append(snappedf(UiOpening.amount_of(title), 0.01))
	assert_eq(drawn, [4, 2, 0, -1, 0, 0], "SNAP from 4 px below (UI_DESIGN 33.2)")
	assert_true(amounts[0] > 0.0 and amounts[0] < 1.0, "fading in: %s" % [amounts])
	assert_eq(amounts[4], 1.0, "opaque after 0.08 s: %s" % [amounts])


func test_the_budget_keeps_an_opening_to_40_parts_and_the_bottom_row_its_own() -> void:
	var host := _host()
	var sections: Array = []
	for i in 60:
		sections.append(_label(host, Vector2(float(i % 6) * 150.0, 20.0 + 8.0 * i)))
	var bottom := _label(host, Vector2(0, 520), "Back")
	await wait_frames(1)
	UiOpening.driven = false
	var opening := UiMotion.open_staged(host, [], sections, [bottom])
	opening.resolve()
	assert_eq(opening.part_count(), UiOpening.MAX_ITEMS, "40 parts at most")
	assert_eq(opening.part_controls(UiOpening.MAX_ITEMS - 1), [bottom] as Array[Control], "the bottom row keeps its own")
	assert_eq(opening.part_controls(UiOpening.MAX_ITEMS - 2).size(), 60 - (UiOpening.MAX_ITEMS - 2),
			"the sections past the budget join the last one")


func test_a_window_opens_quicker_and_a_quick_reopen_shows_its_frame_only() -> void:
	var host := _host()
	var window := _StagedWindow.new()
	window.window_size = Vector2(300, 200)
	host.add_child(window)
	var lines: Array = []
	for i in 6:
		lines.append(_label(window.content, Vector2(0, 20 * i)))
	window.parts = lines
	await wait_frames(1)
	UiOpening.driven = false
	window.open()
	var opening := window.opening()
	assert_not_null(opening, "a window with sections opens in stages")
	opening.resolve()
	for start: float in opening.starts():
		assert_true(start <= UiOpening.CAP_WINDOW + 0.0001, "nothing of a dungeon window starts after 0.10 s")
	assert_near(opening.starts()[-1], UiOpening.CAP_WINDOW, 0.0001)
	assert_true(UiMotion.is_sliding(window), "the frame rises as before")
	window.close()
	assert_null(window.opening(), "a close ends the opening")
	assert_eq(UiOpening.amount_of(lines[5] as Control), 1.0)
	window.open()
	assert_null(window.opening(), "reopened within 1.5 s: the frame only")
	assert_true(window.is_quick_reopen())
	window.close()
	window.closed_at = UiMotion.now() - GameWindow.REOPEN_QUICK - 0.1
	window.open()
	assert_not_null(window.opening(), "1.5 s later it opens in stages again")
	window.close()


func test_calm_opens_in_one_block_and_off_fades_only() -> void:
	var host := _host()
	var title := _label(host, Vector2(0, 0), "Title")
	var stone := _label(host, Vector2(300, 60), "Stone")
	var scroll := _list(host, Vector2(0, 60), 8)
	await wait_frames(2)
	UiOpening.driven = false
	UiSpring.driven = false
	Settings.set_value(Settings.MOTION, Settings.MOTION_CALM)
	var calm := UiMotion.open_staged(host, [title], [scroll, UiOpening.bounce(stone)])
	calm.resolve()
	for i in calm.part_count():
		assert_eq(calm.starts()[i], 0.0, "Calm: no stagger")
		assert_eq(calm.part_offset(i), Vector2(0, UiOpening.STAGE_RISE), "Calm: 4 px for every part, the bounce too")
	var lowest := 0.0
	for _i in 20:
		_step(calm)
		lowest = minf(lowest, UiMotion.visual_offset(stone).y)
	assert_eq(lowest, 0.0, "Calm never overshoots")
	assert_false(calm.is_running())
	assert_null(UiOpening.stage(host, [], [title], [], UiOpening.CAP_WINDOW, UiOpening.FIRST_SECTION,
			Vector2(0, UiOpening.STAGE_RISE), true), "a window, a dialog or a modal moves as one block by itself")
	Settings.set_value(Settings.MOTION, Settings.MOTION_OFF)
	var off := UiMotion.open_staged(host, [title], [scroll, UiOpening.bounce(stone)])
	off.resolve()
	_step(off)
	for i in off.part_count():
		assert_eq(off.starts()[i], 0.0, "Off: everything at once")
		for control: Control in off.part_controls(i):
			assert_eq(UiMotion.visual_offset(control), Vector2.ZERO, "Off: no offset")
	assert_true(UiOpening.amount_of(stone) < 1.0, "Off: it fades in")
	for _i in 6:
		_step(off)
	assert_eq(UiOpening.amount_of(stone), 1.0)


func test_a_screen_is_usable_on_its_first_frame_and_a_click_finishes_its_opening() -> void:
	make_profile("Aria")
	await open_menu()
	UiOpening.driven = false
	menu.show_screen(MainMenu.SCREEN_SETTINGS)
	var settings := menu.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	var back := settings.back_button()
	var opening := settings.opening()
	assert_not_null(opening, "Settings opens in stages")
	assert_eq(UiOpening.amount_of(back), 0.0, "drawn transparent until its stage")
	assert_eq(back.modulate.a, 1.0, "its own alpha untouched")
	assert_eq(back.position, back.position.round(), "in place: only its drawing will move")
	await wait_frames(1)
	assert_true(settings.has_focus_inside(), "the focus is given at once")
	assert_true(UiOpening.of(settings) != null, "still opening")
	await click_control(back)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME, "the click landed on Back at once")
	assert_null(UiOpening.of(settings), "and finished the opening")
	assert_eq(UiOpening.amount_of(back), 1.0)
	assert_eq(UiMotion.visual_offset(back), Vector2.ZERO)


func test_a_key_finishes_the_opening_then_does_its_work() -> void:
	make_profile("Aria")
	await open_menu()
	UiOpening.driven = false
	menu.show_screen(MainMenu.SCREEN_SETTINGS)
	var settings := menu.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	var opening := settings.opening()
	assert_not_null(opening)
	opening.resolve()
	var parts: Array[Control] = []
	for i in opening.part_count():
		parts.append_array(opening.part_controls(i))
	assert_true(parts.size() > 5, "the title, the tab bar, the rows and the bottom row")
	await press_key(KEY_SHIFT)
	assert_null(UiOpening.of(settings), "a key finishes it")
	for control: Control in parts:
		assert_eq(UiOpening.amount_of(control), 1.0, "every part opaque")
		assert_eq(UiMotion.visual_offset(control), Vector2.ZERO, "every part in place")
	UiOpening.driven = true
	menu.show_screen(MainMenu.SCREEN_HOME)
	menu.show_screen(MainMenu.SCREEN_SETTINGS)
	await wait_frames(1)
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME, "Esc during the opening still goes back")


func test_a_tab_switch_replays_stage_2_from_the_tab_side() -> void:
	make_profile("Aria")
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_SETTINGS)
	await wait_seconds(UiOpening.SETTLED_MENU + 0.05)
	var settings := menu.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	UiOpening.driven = false
	settings.show_tab(SettingsScreen.TAB_AUDIO)
	var opening := settings.opening()
	assert_not_null(opening, "the new page replays stage 2")
	await wait_frames(1)
	opening.resolve()
	assert_eq(opening.starts()[0], 0.0, "from the switch on")
	assert_eq(opening.part_offset(0), Vector2(UiMotion.TAB_PIXELS, 0), "from the right: SNAP from 6 px")
	var first := opening.part_controls(0)
	assert_true(first.size() == 1 and settings.scroll_area().is_ancestor_of(first[0]), "the tab's rows: %s" % [first])
	assert_eq(UiMotion.visual_offset(settings.tab_bar()), Vector2.ZERO, "the tab bar stays")
	settings.show_tab(SettingsScreen.TAB_VIDEO)
	var back := settings.opening()
	await wait_frames(1)
	back.resolve()
	assert_eq(back.part_offset(0), Vector2(-UiMotion.TAB_PIXELS, 0), "from the left")


func test_every_complex_menu_screen_stages_within_the_cap_and_unfolds_with_its_cue() -> void:
	make_profile("Aria")
	await open_menu()
	var cues: Array[StringName] = []
	var listener := func(cue: StringName) -> void: cues.append(cue)
	Audio.cue_played.connect(listener)
	UiOpening.driven = false
	for screen: StringName in [MainMenu.SCREEN_CHARACTERS, MainMenu.SCREEN_CREATE, MainMenu.SCREEN_SETTINGS,
			MainMenu.SCREEN_GUILD, MainMenu.SCREEN_MARKET, MainMenu.SCREEN_LIBRARY, MainMenu.SCREEN_COLOSSEUM,
			MainMenu.SCREEN_ABYSS, MainMenu.SCREEN_GRAVEYARD]:
		menu.show_screen(MainMenu.SCREEN_HOME)
		cues.clear()
		menu.show_screen(screen)
		var node := menu.screen_node(screen)
		assert_true(node.is_staged(), "%s is a complex menu" % screen)
		assert_true(cues.has(MainMenu.UNFOLD_CUE) and not cues.has(MainMenu.SWITCH_CUE), "%s unfolds: %s" % [screen, cues])
		var opening := node.opening()
		assert_not_null(opening, "%s opens in stages" % screen)
		if opening == null:
			continue
		await wait_frames(1)
		opening.resolve()
		assert_true(opening.part_count() >= 3, "%s: the frame, a section and the bottom row (%d parts)" % [screen,
				opening.part_count()])
		assert_true(opening.part_count() <= UiOpening.MAX_ITEMS, "%s: within the budget" % screen)
		for start: float in opening.starts():
			assert_true(start <= UiOpening.CAP_MENU + 0.0001, "%s: nothing after 0.20 s" % screen)
		opening.finish()
	cues.clear()
	menu.show_screen(MainMenu.SCREEN_HOME)
	Audio.cue_played.disconnect(listener)
	assert_true(cues.has(MainMenu.SWITCH_CUE), "home keeps ui_select")
	assert_false(home().is_staged(), "home opens whole")
