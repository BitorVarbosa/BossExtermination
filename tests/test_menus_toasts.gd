extends MenusTestCase
## Toasts in the menu (M16; UI_DESIGN 4.2, 4.4-4.6, 4.20, 4.21; ARCHITECTURE §17 M4 decision 3): every menu screen
## keeps the toasts above its bottom row (the buttons, key hints or footer), on the regular, compact and tall canvases
## and across a resize; toasts carried over from the dungeon fade on arrival and the menu's own fade when a run starts,
## while a save error stays readable across the change; leaving the menu gives the toast region back. (Wave-4
## integration fix: toasts the dungeon left covered the run summary's Continue row.)

## The first-run tip: two lines at the toasts' 360-px width, the tallest toast a run leaves behind.
const TIP := "Click a cell to walk there, or use the arrow keys. Walk into an enemy to attack it."
## A save error carried over from the dungeon.
const SAVE_ERROR := "Could not save: the disk is full."
## The band at a screen's bottom that holds its bottom row (the summary's buttons at H − 52 are the highest).
const BOTTOM_BAND := 64.0
## The screens of the menu with a bottom row, in the order the layout test visits them (BE phase C5: every screen has
## one: the Main Menu its key hints and version, the selections and the summary their buttons).
const SCREENS: Array[StringName] = [MainMenu.SCREEN_HOME, MainMenu.SCREEN_BOSS, MainMenu.SCREEN_CHARACTER,
		MainMenu.SCREEN_SETTINGS, MainMenu.SCREEN_SUMMARY]


func _result() -> RunResult:
	return hunt_result(Enums.RunEnd.ABANDONED)


## The visible controls of [param screen]'s bottom row: its direct children lying in the bottom band.
func _bottom_row(screen: MenuScreen) -> Array[Control]:
	var out: Array[Control] = []
	var band_top := screen.get_global_rect().end.y - BOTTOM_BAND
	for child: Node in screen.get_children():
		var control := child as Control
		if control == null or not control.is_visible_in_tree():
			continue
		var rect := control.get_global_rect()
		if rect.position.y >= band_top and rect.size.y < BOTTOM_BAND:
			out.append(control)
	return out


## Checks that no toast shown now covers a control of [param screen]'s bottom row and that each lies on the canvas.
func _assert_toasts_clear(screen: MenuScreen, what: String) -> void:
	var row := _bottom_row(screen)
	assert_false(row.is_empty(), what + ": the screen has a bottom row")
	var canvas := screen.get_global_rect()
	for view: ToastView in Overlay.toast_stack().toasts():
		var rect := view.get_global_rect()
		assert_true(canvas.encloses(rect), "%s: '%s' %s lies on the canvas %s" % [what, view.message, rect, canvas])
		for control: Control in row:
			var other := control.get_global_rect()
			assert_false(rect.intersects(other), "%s: '%s' %s clears %s %s" % [what, view.message, rect,
					control.get_class(), other])


func _messages() -> PackedStringArray:
	var out := PackedStringArray()
	for view: ToastView in Overlay.toast_stack().toasts():
		out.append(view.message)
	return out


func test_toasts_stay_above_every_screens_bottom_row() -> void:
	await open_menu(Vector2i(960, 540))
	for canvas: Vector2i in [Vector2i(960, 540), Vector2i(800, 450), Vector2i(1280, 720)]:
		set_canvas(canvas)
		await wait_frames(2)
		for id: StringName in SCREENS:
			menu.show_screen(id, {"result": _result()} if id == MainMenu.SCREEN_SUMMARY else {})
			await wait_frames(2)
			Overlay.clear_toasts()
			# The widest toast newest, so it sits at the bottom, across the screen's centre.
			Overlay.toast("Heal added to slot 3.", &"info")
			Overlay.toast("Seed copied.", &"system")
			Overlay.toast(TIP, &"tip")
			await wait_seconds(0.2)
			assert_eq(Overlay.toast_stack().toasts().size(), 3, "three toasts shown")
			_assert_toasts_clear(menu.screen_node(id), "%s at %s" % [id, canvas])


func test_a_save_error_carried_over_stays_off_the_summarys_buttons() -> void:
	# The e2e report: a run ended within seconds of a tip and a hotbar note; on the 960×540 summary the toasts sat on
	# the Continue row (H − 52) because the stack's bottom edge was at H − 16.
	Overlay.toast(TIP, &"tip")
	Overlay.toast("Heal added to slot 3.", &"info")
	Overlay.toast(SAVE_ERROR, &"danger")
	App.last_result = _result()
	await open_menu(Vector2i(960, 540))
	await wait_frames(1)
	var summary := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	assert_eq(menu.current_screen(), MainMenu.SCREEN_SUMMARY)
	assert_false(Overlay.toast_stack().toasts().is_empty(), "the dungeon's toasts are still on screen")
	_assert_toasts_clear(summary, "on arrival")
	var continue_rect := summary.hunt_again_button().get_global_rect()
	for view: ToastView in Overlay.toast_stack().toasts():
		# Rounded: a font's line height carries a float error (21.00003).
		assert_true(roundf(view.get_global_rect().end.y) <= continue_rect.position.y - MenuScreen.TOAST_GAP,
				"'%s' ends %d px above Hunt Again" % [view.message, MenuScreen.TOAST_GAP])
	await wait_seconds(0.5)
	assert_eq(_messages(), PackedStringArray([SAVE_ERROR]),
			"the dungeon's tip and note faded on arrival; the save error stays readable (M4 decision 3)")
	_assert_toasts_clear(summary, "after the fade")
	summary.copy_seed()
	await wait_seconds(0.2)
	assert_eq(_messages(), PackedStringArray([SAVE_ERROR, "Seed 7F3A-92C1 copied."]), "the menu's own toast shows")
	_assert_toasts_clear(summary, "after Copy seed")


func test_starting_a_run_fades_the_menus_toasts_but_keeps_errors() -> void:
	# The reverse of the report: "Tess is ready for the dungeon." showed over the dungeon's start.
	await open_menu()
	Overlay.toast("Aria is ready for the dungeon.", &"success")
	Overlay.toast(SAVE_ERROR, &"danger")
	await wait_frames(1)
	menu.show_screen(MainMenu.SCREEN_CHARACTER, {"boss": &"boss.morvath"})
	await wait_frames(2)
	character_screen().begin_hunt()
	assert_eq(started.size(), 1, "Begin Hunt started the hunt")
	await wait_seconds(0.5)
	assert_eq(_messages(), PackedStringArray([SAVE_ERROR]), "the menu's note faded, the error stays")


func test_the_toast_region_follows_the_screen_and_is_given_back() -> void:
	await open_menu(Vector2i(960, 540))
	var home_top := menu.screen_node(MainMenu.SCREEN_HOME).bottom_row_top()
	assert_true(home_top < 540.0, "the Main Menu's bottom row: its key hints and version")
	assert_eq(Overlay.toast_stack().region, Rect2(0, 0, 960, home_top - MenuScreen.TOAST_GAP),
			"the Main Menu: above its key hints (BE phase C5)")
	menu.show_screen(MainMenu.SCREEN_SUMMARY, {"result": _result()})
	await wait_frames(1)
	var summary := menu.screen_node(MainMenu.SCREEN_SUMMARY)
	var regular_top := summary.bottom_row_top()
	assert_true(regular_top >= 540.0 - 52.0, "the summary's buttons sit in the bottom band")
	assert_eq(Overlay.toast_stack().region, Rect2(0, 0, 960, regular_top - MenuScreen.TOAST_GAP),
			"the summary: above its button row")
	set_canvas(Vector2i(800, 450))
	await wait_frames(2)
	var compact_top := summary.bottom_row_top()
	assert_true(compact_top >= 450.0 - 40.0, "the compact row sits lower")
	assert_eq(Overlay.toast_stack().region, Rect2(0, 0, 800, compact_top - MenuScreen.TOAST_GAP),
			"a resize follows the compact row")
	menu.queue_free()
	menu = null
	await wait_frames(2)
	assert_eq(Overlay.toast_stack().region, Rect2(), "leaving the menu gives the canvas back")


func test_leaving_the_menu_keeps_a_region_the_next_scene_set() -> void:
	await open_menu()
	var dungeon_region := Rect2(240, 0, 720, 503)
	Overlay.set_toast_region(dungeon_region)
	menu.queue_free()
	menu = null
	await wait_frames(2)
	assert_eq(Overlay.toast_stack().region, dungeon_region, "the HUD's region is not the menu's to clear")
