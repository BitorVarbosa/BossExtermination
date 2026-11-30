extends MenusTestCase
## The settings screen, the Controls tab and the help overlay (M16; UI_DESIGN 4.6, 4.24, 6.10; DECISIONS U1, T3): every
## Settings key has a row that writes it, disabled UI scales carry their reason, display changes ask to be kept and
## revert by themselves, Reset this tab, the row keys and Ctrl+Tab, the in-run modal; rebinding with capture,
## conflicts and the swap, Backspace, Esc, reserved keys, the vi column and Reset all; the help's KEYS read from the
## live InputMap, its tabs, size and closing. Tests write through a separate Settings instance (its own file), and
## every InputMap change is restored.

const SettingsScript := preload("res://scripts/game/settings.gd")
const TEST_FILE := "user://test_menus_settings.cfg"

var custom: SettingsScript = null


func before_each() -> void:
	await super()
	if FileAccess.file_exists(TEST_FILE):
		DirAccess.remove_absolute(TEST_FILE)
	custom = SettingsScript.new()
	custom.file_path = TEST_FILE
	custom.load_settings()


func after_each() -> void:
	if custom != null:
		custom.reset_controls()
		custom.free()
		custom = null
	if FileAccess.file_exists(TEST_FILE):
		DirAccess.remove_absolute(TEST_FILE)
	Settings.reset_controls()
	await super()


## A settings screen on the stage that writes [member custom].
func _screen() -> SettingsScreen:
	var screen := (load(SettingsScreen.SCENE_PATH) as PackedScene).instantiate() as SettingsScreen
	screen.settings = custom
	stage.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.on_shown({})
	await wait_frames(2)
	return screen


func test_every_settings_key_has_a_row_that_writes_it() -> void:
	var screen := await _screen()
	var covered: Array[StringName] = []
	for tab: StringName in [SettingsScreen.TAB_VIDEO, SettingsScreen.TAB_AUDIO, SettingsScreen.TAB_INTERFACE,
			SettingsScreen.TAB_GAMEPLAY]:
		screen.show_tab(tab)
		for row: SettingRow in screen.rows():
			if row.key == &"":
				continue
			assert_false(covered.has(row.key), "one row per key: %s" % row.key)
			covered.append(row.key)
			var before: Variant = custom.get_value(row.key)
			assert_eq(row.value(), before, "%s shows the stored value" % row.key)
			if not row.step(1):
				row.step(-1)
			assert_ne(custom.get_value(row.key), before, "%s writes Settings at once" % row.key)
			var dialog := screen.keep_dialog()
			if dialog != null:
				assert_true(row.key == SettingsScript.WINDOW_MODE or row.key == SettingsScript.UI_SCALE)
				dialog.press(&"keep")
				await wait_frames(1)
	var expected: Array[StringName] = []
	for setting_key: StringName in SettingsScript.DEFAULTS:
		expected.append(setting_key)
	expected.sort()
	covered.sort()
	assert_eq(covered, expected, "every key of Settings has a row")
	screen.queue_free()


func test_ui_scales_too_large_for_the_window_carry_their_reason() -> void:
	var screen := await _screen()
	var row := screen.row_for(SettingsScript.UI_SCALE)
	assert_eq(row.options[0]["text"], "Auto (×1)", "Auto shows its factor")
	assert_eq(str(row.options[1].get("disabled", "")), "", "×1 fits a 960×540 window")
	assert_eq(row.options[2]["disabled"], "too large for this window")
	assert_eq(row.note(), "canvas 960 × 540 · ×2, ×3, ×4: too large for this window")
	assert_true(row.step(1))
	assert_eq(custom.get_value(SettingsScript.UI_SCALE), 1)
	screen.keep_dialog().press(&"keep")
	assert_false(row.step(1), "the disabled factors are skipped")
	screen.queue_free()


func test_a_display_change_asks_to_be_kept_and_reverts_by_itself() -> void:
	var screen := await _screen()
	var row := screen.row_for(SettingsScript.WINDOW_MODE)
	row.step(1)
	assert_eq(custom.get_value(SettingsScript.WINDOW_MODE), SettingsScript.WINDOW_WINDOWED, "applied at once")
	var dialog := screen.keep_dialog()
	assert_not_null(dialog)
	assert_eq(dialog.spec.title, "Keep this display setting?")
	assert_eq(dialog.spec.lines[0]["text"], "Reverting in 10 s.")
	assert_eq(dialog.spec.focus_id, &"keep")
	await wait_seconds(1.1)
	assert_eq(dialog.spec.lines[0]["text"], "Reverting in 9 s.", "the number counts down")
	dialog.press(&"revert")
	assert_eq(custom.get_value(SettingsScript.WINDOW_MODE), SettingsScript.WINDOW_MAXIMIZED, "Revert")
	await wait_frames(1)
	row.step(1)
	screen.keep_dialog().press(&"keep")
	assert_eq(custom.get_value(SettingsScript.WINDOW_MODE), SettingsScript.WINDOW_WINDOWED, "Keep")
	row.step(1)
	screen._keep_left = 1
	await wait_seconds(1.1)
	assert_null(screen.keep_dialog(), "the timeout closed it")
	assert_eq(custom.get_value(SettingsScript.WINDOW_MODE), SettingsScript.WINDOW_WINDOWED, "and reverted")
	screen.queue_free()


func test_reset_this_tab_restores_the_defaults() -> void:
	var screen := await _screen()
	screen.show_tab(SettingsScreen.TAB_GAMEPLAY)
	custom.set_value(SettingsScript.QUICK_CAST, false)
	custom.set_value(SettingsScript.ANIMATION_SPEED, SettingsScript.ANIMATION_INSTANT)
	custom.set_value(SettingsScript.SHOW_TIPS, false)
	screen.reset_tab()
	assert_eq(custom.get_value(SettingsScript.QUICK_CAST), true)
	assert_eq(custom.get_value(SettingsScript.ANIMATION_SPEED), SettingsScript.ANIMATION_NORMAL)
	assert_eq(custom.get_value(SettingsScript.SHOW_TIPS), false, "another tab's keys stay")
	assert_eq(screen.row_for(SettingsScript.QUICK_CAST).value_text(), "On", "the rows follow")
	screen.queue_free()


func test_rows_change_with_left_right_and_enter() -> void:
	var screen := await _screen()
	screen.show_tab(SettingsScreen.TAB_INTERFACE)
	var delay := screen.row_for(SettingsScript.TOOLTIP_DELAY)
	delay.grab_focus()
	await press_key(KEY_LEFT)
	assert_near(float(custom.get_value(SettingsScript.TOOLTIP_DELAY)), SettingsScript.TOOLTIP_SHORT)
	await press_key(KEY_RIGHT)
	await press_key(KEY_RIGHT)
	assert_near(float(custom.get_value(SettingsScript.TOOLTIP_DELAY)), SettingsScript.TOOLTIP_LONG)
	assert_eq(focus_owner(), delay, "Left and Right never move the focus off the row")
	await press_key(KEY_DOWN)
	var tips := screen.row_for(SettingsScript.SHOW_TIPS)
	assert_eq(focus_owner(), tips, "Down moves to the next row")
	await press_key(KEY_ENTER)
	assert_eq(custom.get_value(SettingsScript.SHOW_TIPS), false, "Enter toggles")
	assert_eq(tips.value_text(), "Off")
	screen.queue_free()


func test_the_audio_tab_sets_the_volumes_with_its_cues() -> void:
	# Milestone 20 step 1 (UI_DESIGN 32.8; ARCHITECTURE §39.2): sliders in steps of 10 %, ui_slider on each step, the
	# bus's test cue when one is let go, the background mute as a toggle.
	var screen := await _screen()
	screen.show_tab(SettingsScreen.TAB_AUDIO)
	var master := screen.row_for(SettingsScript.AUDIO_MASTER)
	assert_not_null(master)
	if master == null:
		screen.queue_free()
		return
	assert_eq(master.kind, SettingRow.KIND_SLIDER)
	assert_eq(master.value_text(), "80 %")
	var cues: Array[StringName] = []
	var listener := func(cue: StringName) -> void: cues.append(cue)
	Audio.cue_played.connect(listener)
	master.grab_focus()
	await press_key(KEY_LEFT)
	assert_eq(custom.get_value(SettingsScript.AUDIO_MASTER), 70, "Left takes 10 % off")
	assert_eq(master.value_text(), "70 %")
	assert_true(cues.has(&"ui_slider"), "a step ticks: %s" % [cues])
	assert_true(cues.has(SettingsScreen.TEST_CUES[SettingsScript.AUDIO_MASTER]), "the release plays the test cue")
	var effects := screen.row_for(SettingsScript.AUDIO_EFFECTS)
	assert_eq(effects.value_text(), "70 %", "Effects 70 % by default (milestone 20 step 8)")
	effects.set_slider(100)
	assert_false(effects.step(1), "100 % is the top")
	effects.set_slider(33)
	assert_eq(custom.get_value(SettingsScript.AUDIO_EFFECTS), 30, "values snap to 10 %")
	var track_end := effects.slider_value_at(10000.0)
	assert_eq(track_end, 100)
	assert_eq(effects.slider_value_at(0.0), 0)
	var mute := screen.row_for(SettingsScript.AUDIO_MUTE_BACKGROUND)
	cues.clear()
	mute.toggle()
	Audio.cue_played.disconnect(listener)
	assert_eq(custom.get_value(SettingsScript.AUDIO_MUTE_BACKGROUND), false)
	assert_true(cues.has(&"ui_toggle_off"), "a switch turned off: %s" % [cues])
	screen.queue_free()


func test_ctrl_tab_switches_tabs() -> void:
	var screen := await _screen()
	assert_eq(screen.current_tab(), SettingsScreen.TAB_VIDEO)
	assert_eq(focus_owner(), screen.tab_bar(), "the focus starts on the tab bar")
	await press_key(KEY_TAB, false, true)
	assert_eq(screen.current_tab(), SettingsScreen.TAB_AUDIO)
	await press_key(KEY_TAB, true, true)
	assert_eq(screen.current_tab(), SettingsScreen.TAB_VIDEO)
	await press_key(KEY_RIGHT)
	assert_eq(screen.current_tab(), SettingsScreen.TAB_AUDIO, "Right on the tab bar")
	await press_key(KEY_DOWN)
	assert_eq(focus_owner(), screen.rows()[0], "Down from the tab bar reaches the first row")
	screen.queue_free()


func test_the_in_run_modal_sits_over_the_dark_scrim_and_closes() -> void:
	var screen := SettingsScreen.open_modal()
	await wait_frames(2)
	assert_eq(Overlay.top_modal(), screen)
	assert_true(screen.is_modal())
	assert_eq(overlay._scrim.theme_type_variation, &"ModalScrimDark")
	assert_eq(screen.size, Vector2(stage.get_viewport_rect().size), "full screen")
	var closed := [0]
	screen.closed.connect(func() -> void: closed[0] += 1)
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.physical_keycode = KEY_TAB
	tab.ctrl_pressed = true
	tab.pressed = true
	assert_true(screen.handle_input(tab), "the router reaches its keys through the Overlay")
	assert_eq(screen.current_tab(), SettingsScreen.TAB_AUDIO)
	await press_key(KEY_ESCAPE)
	assert_eq(closed[0], 1, "Esc closes it and emits closed")
	assert_false(Overlay.has_modal())


func test_capture_binds_a_free_key() -> void:
	var screen := await _screen()
	screen.show_tab(SettingsScreen.TAB_CONTROLS)
	var panel := screen.controls_panel()
	assert_eq(panel.cell_texts(&"interact"), PackedStringArray(["E", "-", "-"]))
	panel.key_cell(&"interact", 1).grab_focus()
	await press_key(KEY_ENTER)
	assert_true(panel.is_capturing(), "Enter on a cell starts the capture")
	assert_eq(panel.key_cell(&"interact", 1).text, "PRESS A KEY")
	assert_eq(panel.key_cell(&"interact", 1).theme_type_variation, &"ListRowCapture")
	assert_eq(panel.line_text(&"interact"), ControlsPanel.CAPTURE_HINT)
	await press_key(KEY_F2)
	assert_false(panel.is_capturing())
	assert_eq(panel.cell_texts(&"interact"), PackedStringArray(["E", "F2", "-"]))
	var events := InputCatalog.key_events(&"interact")
	assert_eq(events[1].physical_keycode, KEY_F2, "the InputMap has it at once")
	assert_eq(custom.get_value(&"controls/interact").size(), 2, "stored per device")
	assert_eq(focus_owner(), panel.key_cell(&"interact", 1), "the cell keeps the focus")
	screen.queue_free()


func test_a_used_key_asks_first_then_swaps() -> void:
	var screen := await _screen()
	screen.show_tab(SettingsScreen.TAB_CONTROLS)
	var panel := screen.controls_panel()
	panel.begin_capture(&"wait", 0)
	assert_true(panel.handle_input(_key(KEY_E)))
	assert_true(panel.is_capturing(), "not bound yet")
	assert_eq(panel.line_text(&"wait"), "Already used by Interact. Press it again to swap, Esc to cancel.")
	assert_eq(InputCatalog.key_events(&"wait")[0].physical_keycode, KEY_PERIOD, "nothing changed yet")
	panel.handle_input(_key(KEY_E))
	assert_false(panel.is_capturing())
	assert_eq(InputCatalog.key_events(&"wait")[0].physical_keycode, KEY_E, "the same key again swaps")
	assert_eq(InputCatalog.key_events(&"interact")[0].physical_keycode, KEY_PERIOD, "the other gets the old key")
	assert_eq(InputCatalog.conflicts_in(InputCatalog.live_table()), [] as Array[Dictionary], "no conflict left")
	screen.queue_free()


func test_esc_cancels_and_backspace_clears() -> void:
	var screen := await _screen()
	screen.show_tab(SettingsScreen.TAB_CONTROLS)
	var panel := screen.controls_panel()
	panel.begin_capture(&"pick_up", 1)
	panel.handle_input(_key(KEY_ESCAPE))
	assert_false(panel.is_capturing())
	assert_eq(panel.cell_texts(&"pick_up"), PackedStringArray(["G", ",", "-"]), "Esc changed nothing")
	panel.begin_capture(&"pick_up", 1)
	panel.handle_input(_key(KEY_BACKSPACE))
	assert_eq(panel.cell_texts(&"pick_up"), PackedStringArray(["G", "-", "-"]), "Backspace clears the cell")
	panel.begin_capture(&"pick_up", 0)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	assert_true(panel.handle_input(press))
	assert_false(panel.is_capturing(), "a mouse press cancels (mouse buttons are reserved)")
	screen.queue_free()


func test_reserved_keys_and_lone_modifiers_are_not_bound() -> void:
	var screen := await _screen()
	screen.show_tab(SettingsScreen.TAB_CONTROLS)
	var panel := screen.controls_panel()
	panel.begin_capture(&"look", 1)
	panel.handle_input(_key(KEY_F1))
	assert_true(panel.is_capturing())
	assert_eq(panel.line_text(&"look"), "F1 is reserved for help.")
	panel.handle_input(_key(KEY_SHIFT))
	assert_true(panel.is_capturing(), "a lone Shift waits for the real key")
	var shifted := _key(KEY_F3)
	shifted.shift_pressed = true
	panel.handle_input(shifted)
	assert_eq(InputCatalog.key_events(&"look")[1].shift_pressed, true, "Shift+F3 is bound with its Shift")
	assert_eq(panel.cell_texts(&"look")[1], "Shift+F3")
	assert_true(panel.key_cell(&"toggle_help", 0).disabled, "Help's F1 is a locked cell")
	screen.queue_free()


func test_the_vi_checkbox_fills_and_clears_key_3() -> void:
	var screen := await _screen()
	screen.show_tab(SettingsScreen.TAB_CONTROLS)
	var panel := screen.controls_panel()
	assert_false(panel.vi_box().button_pressed, "BE: off by default (L is the Quest Log; GDD §4.7)")
	assert_false(panel.vi_enabled())
	assert_eq(panel.cell_texts(&"move_n"), PackedStringArray(["Up", "Num 8", "-"]))
	panel.vi_box().button_pressed = true
	assert_true(panel.vi_enabled())
	assert_eq(panel.cell_texts(&"move_n")[2], "K")
	panel.vi_box().button_pressed = false
	assert_false(panel.vi_enabled())
	assert_eq(panel.cell_texts(&"move_n"), PackedStringArray(["Up", "Num 8", "-"]))
	screen.queue_free()


func test_reset_all_restores_the_defaults() -> void:
	var screen := await _screen()
	screen.show_tab(SettingsScreen.TAB_CONTROLS)
	var panel := screen.controls_panel()
	panel.begin_capture(&"interact", 0)
	panel.handle_input(_key(KEY_F7))
	assert_eq(panel.cell_texts(&"interact")[0], "F7")
	screen.reset_tab()
	assert_eq(panel.cell_texts(&"interact")[0], "E", "Reset this tab on Controls = Reset all")
	assert_null(custom.get_value(&"controls/interact"), "no override is stored")
	screen.queue_free()


func test_a_capture_takes_its_keys_before_the_menu() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_SETTINGS)
	var screen := menu.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	screen.show_tab(SettingsScreen.TAB_CONTROLS)
	await wait_frames(1)
	var panel := screen.controls_panel()
	panel.begin_capture(&"inspect", 1)
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_SETTINGS, "Esc cancelled the capture, not the screen")
	assert_false(panel.is_capturing())
	panel.begin_capture(&"inspect", 1)
	await press_key(KEY_F6)
	assert_eq(panel.cell_texts(&"inspect")[1], "F6")
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME, "then Esc leaves")


func test_the_help_keys_follow_the_live_bindings() -> void:
	var help := HelpOverlay.open_modal()
	await wait_frames(2)
	var lines := help.key_lines()
	assert_true(lines.has("Interact: E"), "generated from the InputMap")
	assert_true(lines.has("Move north: Up Num 8"), str(lines))
	assert_true(lines.has("Cast hotbar slots 1-9: 1 … 9"))
	assert_true(lines.has("Cancel, close, menu: Esc"))
	Settings.set_value(&"controls/interact", [InputCatalog.make_key(KEY_F2)])
	await wait_frames(1)
	assert_true(help.key_lines().has("Interact: F2"), "a rebind updates it")
	Settings.set_value(&"controls/interact", null)
	help.close_overlay()


func test_the_help_tabs_size_and_closing() -> void:
	var help := HelpOverlay.open_modal()
	await wait_frames(2)
	assert_eq(help.size, Vector2(640, 480), "640 × min(H − 48, 480)")
	assert_eq(Overlay.top_modal(), help)
	assert_eq(overlay._scrim.theme_type_variation, &"ModalScrimDark")
	assert_eq(help.current_tab(), HelpOverlay.TAB_KEYS)
	await press_key(KEY_RIGHT)
	assert_eq(help.current_tab(), HelpOverlay.TAB_MOUSE)
	await press_key(KEY_TAB, false, true)
	assert_eq(help.current_tab(), HelpOverlay.TAB_HUNT, "BE phase C5: THE HUNT tab (GDD §2 S9)")
	await press_key(KEY_TAB, false, true)
	assert_eq(help.current_tab(), HelpOverlay.TAB_KEYS, "Ctrl+Tab wraps")
	await press_key(KEY_LEFT)
	assert_eq(help.current_tab(), HelpOverlay.TAB_HUNT, "Left goes back")
	await press_key(KEY_LEFT)
	var closed := [0]
	help.closed.connect(func() -> void: closed[0] += 1)
	await press_key(KEY_ESCAPE)
	assert_eq(closed[0], 1)
	assert_false(Overlay.has_modal())
	set_canvas(Vector2i(800, 450))
	await wait_frames(1)
	var small := HelpOverlay.open_modal()
	await wait_frames(2)
	assert_eq(small.size, Vector2(640, 402), "shorter canvases keep 24 px above and below")
	small.close_overlay()


func test_reset_this_tab_asks_to_keep_a_display_change() -> void:
	var screen := await _screen()
	custom.set_value(SettingsScript.VSYNC, false)
	screen.reset_tab()
	assert_eq(custom.get_value(SettingsScript.VSYNC), true)
	assert_null(screen.keep_dialog(), "no display change: no dialog")
	custom.set_value(SettingsScript.WINDOW_MODE, SettingsScript.WINDOW_WINDOWED)
	custom.set_value(SettingsScript.UI_SCALE, 1)
	screen.reset_tab()
	assert_eq(custom.get_value(SettingsScript.WINDOW_MODE), SettingsScript.WINDOW_MAXIMIZED, "applied at once")
	assert_eq(custom.get_value(SettingsScript.UI_SCALE), 0)
	var dialog := screen.keep_dialog()
	assert_not_null(dialog, "the window mode and the UI scale changed: keep or revert")
	assert_eq(dialog.spec.lines[0]["text"], "Reverting in 10 s.")
	dialog.press(&"revert")
	assert_eq(custom.get_value(SettingsScript.WINDOW_MODE), SettingsScript.WINDOW_WINDOWED, "Revert restores both")
	assert_eq(custom.get_value(SettingsScript.UI_SCALE), 1)
	await wait_frames(1)
	screen.reset_tab()
	screen._keep_left = 1
	await wait_seconds(1.1)
	assert_null(screen.keep_dialog(), "the timeout closed it")
	assert_eq(custom.get_value(SettingsScript.WINDOW_MODE), SettingsScript.WINDOW_WINDOWED, "and reverted")
	assert_eq(custom.get_value(SettingsScript.UI_SCALE), 1)
	screen.queue_free()


func test_the_ui_scale_row_follows_the_window() -> void:
	var screen := await _screen()
	var row := screen.row_for(SettingsScript.UI_SCALE)
	assert_eq(row.note(), "canvas 960 × 540 · ×2, ×3, ×4: too large for this window")
	set_canvas(Vector2i(1600, 900))
	await wait_frames(2)
	assert_eq(row.options[0]["text"], "Auto (×2)", "Auto names the new factor")
	assert_eq(str(row.options[2].get("disabled", "")), "", "×2 fits now")
	assert_eq(row.note(), "canvas 800 × 450 · ×3, ×4: too large for this window")
	set_canvas(Vector2i(960, 540))
	await wait_frames(2)
	assert_eq(row.options[0]["text"], "Auto (×1)")
	assert_eq(row.note(), "canvas 960 × 540 · ×2, ×3, ×4: too large for this window")
	screen.queue_free()


func test_the_in_run_modal_has_an_opaque_backdrop() -> void:
	var screen := SettingsScreen.open_modal()
	await wait_frames(2)
	var backdrop := screen.backdrop()
	assert_not_null(backdrop, "the in-run screen stands on the menu's void colour")
	assert_eq(screen.get_child(0), backdrop, "under every row")
	assert_eq(backdrop.color, UiPalette.VOID)
	assert_eq(backdrop.color.a, 1.0, "opaque: the escape menu and the HUD never show through")
	assert_eq(Rect2(backdrop.position, backdrop.size), Rect2(Vector2.ZERO, screen.size), "full screen")
	assert_eq(backdrop.mouse_filter, Control.MOUSE_FILTER_STOP)
	screen.close_modal()
	var in_menu := await _screen()
	assert_null(in_menu.backdrop(), "the menu screen keeps the canvas's own background")
	in_menu.queue_free()


func test_a_capture_past_the_first_empty_cell_lands_where_it_blinks() -> void:
	var screen := await _screen()
	screen.show_tab(SettingsScreen.TAB_CONTROLS)
	var panel := screen.controls_panel()
	assert_eq(panel.cell_texts(&"interact"), PackedStringArray(["E", "-", "-"]))
	panel.key_cell(&"interact", 2).grab_focus()
	await press_key(KEY_ENTER)
	assert_true(panel.is_capturing())
	assert_eq(panel.cell_texts(&"interact"), PackedStringArray(["E", ControlsPanel.CAPTURE_TEXT, "-"]),
			"the capture starts on the first empty cell")
	assert_eq(focus_owner(), panel.key_cell(&"interact", 1), "which takes the focus")
	await press_key(KEY_F6)
	assert_eq(panel.cell_texts(&"interact"), PackedStringArray(["E", "F6", "-"]), "the key lands where it blinked")
	screen.queue_free()


func test_the_keyboard_reaches_every_controls_cell_in_view() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_SETTINGS)
	var screen := menu.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	screen.show_tab(SettingsScreen.TAB_CONTROLS)
	await wait_frames(2)
	var panel := screen.controls_panel()
	var view := screen.scroll_area().get_global_rect()
	screen.tab_bar().grab_focus()
	await press_key(KEY_DOWN)
	assert_eq(focus_owner(), panel.first_focus(), "Down from the tab bar: the first cell")
	await press_key(KEY_RIGHT)
	var column_x := focus_owner().get_global_rect().position.x
	var visited := 0
	for _press in 120:
		if focus_owner() == panel.vi_box():
			break
		assert_true(view.encloses(focus_owner().get_global_rect()), "a focused cell is in view (%d)" % visited)
		assert_eq(focus_owner().get_global_rect().position.x, column_x, "Down keeps the KEY 2 column")
		visited += 1
		await press_key(KEY_DOWN)
		await wait_frames(1)
	assert_eq(focus_owner(), panel.vi_box(), "the last row goes down to the vi checkbox")
	assert_true(visited > 50, "every row was visited (%d)" % visited)
	assert_true(screen.scroll_area().scroll_vertical > 0, "the list scrolled")
	assert_true(view.encloses(panel.vi_box().get_global_rect()))
	await press_key(KEY_DOWN)
	assert_eq(focus_owner(), panel.reset_button(), "then Reset all")
	await press_key(KEY_DOWN)
	assert_eq(focus_owner(), screen.reset_button(), "then the footer")
	await press_key(KEY_UP)
	assert_eq(focus_owner(), panel.reset_button())
	screen.tab_bar().grab_focus()
	await press_key(KEY_DOWN)
	await wait_frames(1)
	assert_eq(screen.scroll_area().scroll_vertical, 0, "back at the top")
	var tabbed := 0
	for _press in 250:
		if focus_owner() == panel.vi_box():
			break
		assert_true(view.encloses(focus_owner().get_global_rect()), "Tab: a focused cell is in view (%d)" % tabbed)
		tabbed += 1
		await press_key(KEY_TAB)
		await wait_frames(1)
	assert_eq(focus_owner(), panel.vi_box(), "Tab walks every cell to the vi checkbox")
	assert_true(tabbed > 150, "row by row (%d)" % tabbed)
	panel.key_cell(&"interact", 1).grab_focus()
	await press_key(KEY_ENTER)
	await wait_frames(3)
	assert_true(panel.is_capturing())
	assert_true(view.encloses(panel.key_cell(&"interact", 1).get_global_rect()),
			"a capture keeps its cell in view once its line shows")
	await press_key(KEY_ESCAPE)
	assert_false(panel.is_capturing())


func test_help_is_centred_on_the_canvas_in_a_run() -> void:
	var play := PlayStage.make(tree)
	for canvas: Vector2i in [Vector2i(800, 450), Vector2i(960, 540), Vector2i(1280, 720)]:
		set_canvas(canvas)
		await wait_frames(2)
		var help := HelpOverlay.open_modal()
		await wait_frames(2)
		var expected_size := Vector2(HelpOverlay.WIDTH, mini(canvas.y - HelpOverlay.MARGIN, HelpOverlay.MAX_HEIGHT))
		var expected := Rect2(((Vector2(canvas) - expected_size) / 2.0).floor(), expected_size)
		assert_eq(Rect2(help.position, help.size), expected, "centred on the %s canvas" % canvas)
		assert_true(Rect2(Vector2.ZERO, Vector2(canvas)).encloses(Rect2(help.position, help.size)), "no clipping")
		help.close_overlay()
		await wait_frames(1)
	play.dispose()
	set_canvas(Vector2i(960, 540))


func test_help_closes_with_its_close_button() -> void:
	var help := HelpOverlay.open_modal()
	await wait_frames(2)
	assert_eq(Rect2(help.position, help.size), Rect2(160, 30, 640, 480), "centred on the canvas")
	var closed := [0]
	help.closed.connect(func() -> void: closed[0] += 1)
	var button := help.close_button()
	assert_true(button.is_visible_in_tree())
	assert_eq(button.size, Vector2(HelpOverlay.CLOSE_SIZE, HelpOverlay.CLOSE_SIZE))
	assert_eq(button.focus_mode, Control.FOCUS_NONE, "a mouse control (4.7)")
	assert_eq(button.theme_type_variation, &"WindowCloseButton")
	var rect := button.get_global_rect()
	assert_true(Rect2(help.position, help.size).encloses(rect), "inside the title bar")
	assert_true(rect.position.x > help.position.x + help.size.x - 24, "at its right end")
	mouse_motion(rect.get_center(), Vector2(1, 1), 0)
	click(rect.get_center())
	await wait_frames(1)
	assert_eq(closed[0], 1, "a click closes it")
	assert_false(Overlay.has_modal())


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event
