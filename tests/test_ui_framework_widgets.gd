extends UiTestCase
## The small widgets (UI_DESIGN 3.3, 4.25, 8.4, 9.7, 10.5): ValueBar (fill pixels, the loss ghost, the threat, cost
## and gain previews and their texts, the low-health rule), PixelButton (key caps, the 48-px minimum, the shake),
## KeyCap (live bindings), UiChip (tint through self_modulate) and the spinner.


func _bar(style: StringName, value: float, maximum: float, health: bool = true) -> ValueBar:
	var bar := ValueBar.new()
	bar.bar_style = style
	bar.is_health = health
	bar.size = Vector2(224, 15)
	stage.add_child(bar)
	bar.set_values(value, maximum, false)
	return bar


func test_the_fill_is_whole_pixels_inside_the_frame() -> void:
	var bar := _bar(&"HpBar", 24, 30)
	assert_eq(bar.inner_rect(), Rect2(1, 1, 222, 13), "1-px frame")
	assert_eq(bar.width_for(24), 177, "floor(222 × 0.8)")
	assert_eq(bar.width_for(0.1), 1, "a living value never draws empty")
	assert_eq(bar.width_for(0), 0)
	assert_eq(bar.width_for(99), 222, "never past the frame")


func test_a_loss_leaves_a_ghost_that_drains() -> void:
	var bar := _bar(&"HpBar", 30, 30)
	bar.set_values(18, 30, true)
	assert_eq(bar.displayed, 18.0, "the fill changes at the beat")
	assert_eq(bar.ghost_value, 30.0, "the lost part stays drawn")
	await wait_seconds(ValueBar.GHOST_HOLD * 0.5)
	assert_eq(bar.ghost_value, 30.0, "it holds 0.20 s")
	await wait_seconds(ValueBar.GHOST_HOLD + ValueBar.GHOST_DRAIN + 0.1)
	assert_near(bar.ghost_value, 18.0, 0.01, "then it has shrunk away")


func test_a_heal_grows_the_fill() -> void:
	var bar := _bar(&"HpBar", 10, 30)
	bar.set_values(20, 30, true)
	assert_true(bar.displayed < 20.0, "the fill grows")
	await wait_seconds(ValueBar.GROW_SECONDS + 0.1)
	assert_eq(bar.displayed, 20.0)


func test_threat_cost_and_gain_texts() -> void:
	var hp := _bar(&"HpBar", 24, 30)
	hp.caption = "HP"
	assert_eq(hp.value_text(), "24/30")
	hp.set_threat(8)
	assert_eq(hp.alert_text(), "-8", "health at risk precedes the numbers")
	hp.set_gain(6)
	assert_eq(hp.value_text(), "24 » 30", "a heal preview")
	hp.clear_previews()
	assert_eq(hp.alert_text(), "")
	var mp := _bar(&"MpBar", 13, 20, false)
	mp.set_cost(5, true)
	assert_eq(mp.value_text(), "13 » 8", "the mana a cast spends")
	mp.set_cost(5, false)
	assert_eq(mp.value_text(), "13/20")
	assert_eq(mp.alert_text(), "(5)", "unaffordable: the cost in the alert colour")
	var living := _bar(&"HpBar", 0.3, 30)
	assert_eq(living.value_text(), "1/30", "a living hero never shows 0")


func test_low_health_and_max_level() -> void:
	assert_true(_bar(&"HpBar", 7, 30).is_low(), "≤ 25 %: the frame pulses")
	assert_false(_bar(&"HpBar", 8, 30).is_low())
	assert_false(_bar(&"MpBar", 1, 30, false).is_low(), "only health pulses")
	var xp := _bar(&"XpBar", 1, 1, false)
	xp.text_override = "MAX LEVEL"
	assert_eq(xp.value_text(), "MAX LEVEL")
	await wait_frames(2)


func test_pixel_buttons_fit_their_key_cap_and_keep_48_px() -> void:
	var plain := PixelButton.new("Sort")
	stage.add_child(plain)
	var keyed := PixelButton.new("Leave", &"PrimaryButton", "Enter")
	stage.add_child(keyed)
	await wait_frames(1)
	assert_true(plain.get_combined_minimum_size().x >= PixelButton.MIN_WIDTH, "48-px minimum")
	assert_eq(plain.get_combined_minimum_size().y, 21.0, "21 px tall")
	assert_true(keyed.get_combined_minimum_size().x > plain.get_combined_minimum_size().x, "room for the key cap")
	assert_eq(keyed.alignment, HORIZONTAL_ALIGNMENT_LEFT, "the label sits left, the key cap right")
	var confirmed: Array[int] = [0]
	keyed.confirmed.connect(func() -> void: confirmed[0] += 1)
	keyed.pressed.emit()
	assert_eq(confirmed[0], 1, "a click confirms an ordinary button")


func test_the_shake_returns_home() -> void:
	var button := PixelButton.new("Shake")
	button.position = Vector2(100, 100)
	stage.add_child(button)
	var tween := UiMotion.shake(button)
	# Sampled frame by frame (a single instant fails on a slow frame: the timer can fire before the tween steps).
	var moved := false
	var started := UiMotion.now()
	while UiMotion.now() - started < UiMotion.SHAKE_STEP * 4.0 and not moved:
		await wait_frames(1)
		moved = button.position.x != 100.0
	assert_true(moved, "it moves")
	if tween.is_valid() and tween.is_running():
		await tween.finished
	assert_eq(button.position.x, 100.0, "and comes back")
	assert_eq(UiMotion.shake_offset_at(0.0), 0.0)
	assert_eq(UiMotion.shake_offset_at(UiMotion.SHAKE_STEP), 2.0)
	assert_eq(UiMotion.shake_offset_at(1.0), 0.0)


func test_key_caps_read_the_live_bindings() -> void:
	var cap := KeyCap.new()
	cap.action = &"cancel"
	stage.add_child(cap)
	assert_eq(cap.text, "Esc")
	assert_true(cap.uppercase, "micro capitals")
	cap.action = &"rest"
	assert_eq(cap.text, "Shift+R")
	cap.action = &"no_such_action"
	assert_eq(cap.text, "-")


func test_chips_are_tinted_through_self_modulate() -> void:
	var chip := UiChip.new("Burn 2", &"ConditionChip")
	chip.tint = UiPalette.condition(&"cond.burn")
	stage.add_child(chip)
	assert_eq(chip.self_modulate, UiPalette.condition(&"cond.burn"))
	assert_eq(chip.get_combined_minimum_size().y, 13.0, "chips are 13 px tall")
	assert_eq(chip.mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_the_spinner_steps() -> void:
	var spinner := UiSpinner.new()
	stage.add_child(spinner)
	var first := spinner.step_index()
	await wait_seconds(UiSpinner.STEP_SECONDS * 1.5)
	assert_ne(spinner.step_index(), first, "one dot per 0.15 s")


func test_a_level_up_fills_flashes_and_drops_to_the_new_progress() -> void:
	var xp := _bar(&"XpBar", 100, 132, false)
	var tween := xp.play_level_up(20, 180)
	await wait_seconds(ValueBar.XP_FILL_SECONDS + 0.02)
	assert_eq(xp.displayed, 132.0, "the fill reaches 100 % first")
	assert_eq(xp.maximum, 132.0, "the old level's bar until the flashes end")
	await tween.finished
	assert_false(xp.is_flashing(), "the flash ends")
	assert_eq(xp.current, 20.0, "then the bar drops to the new progress")
	assert_eq(xp.maximum, 180.0)
	assert_eq(xp.displayed, 20.0, "without growing again")
	assert_eq(xp.value_text(), "20/180")


func test_set_values_ends_a_level_up_at_once() -> void:
	var xp := _bar(&"XpBar", 100, 132, false)
	xp.play_level_up(20, 180)
	xp.set_values(30, 180, false)
	await wait_seconds(ValueBar.XP_FILL_SECONDS + ValueBar.LEVEL_FLASH * 4.0 + 0.1)
	assert_eq(xp.current, 30.0, "the beat never overwrites a newer value")
	assert_eq(xp.displayed, 30.0)
	assert_false(xp.is_flashing())


func test_the_preview_ghost_stays_until_the_next_change() -> void:
	var hp := _bar(&"HpBar", 18, 30)
	hp.preview_ghost(30)
	await wait_seconds(ValueBar.GHOST_HOLD + ValueBar.GHOST_DRAIN + 0.05)
	assert_eq(hp.ghost_value, 30.0, "frozen for the gallery")
	hp.set_values(18, 30, false)
	assert_eq(hp.ghost_value, 18.0)


func test_the_regen_strip_segments() -> void:
	var strip := RegenStrip.new()
	stage.add_child(strip)
	strip.size = Vector2(224, 2)
	strip.set_progress(2, 4)
	assert_eq(strip.segment_rect(0), Rect2(1, 0, 54, 2), "four 54×2 segments, 1-px inset (UI_DESIGN 3.3 S10)")
	assert_eq(strip.segment_rect(1), Rect2(57, 0, 54, 2), "2-px gaps")
	assert_eq(strip.segment_rect(3), Rect2(169, 0, 54, 2), "the last one ends 1 px from the right edge")
	assert_eq(strip.segment_rect(4), Rect2(), "out of range")
	strip.segments = 3
	var last := strip.segment_rect(2)
	assert_eq(last.end.x, 223.0, "an uneven division still ends 1 px inside")
	strip.segments = 0
	assert_eq(strip.segment_rect(0), Rect2(), "no regeneration: no segment")
	strip.shown = false
	assert_eq(strip.get_combined_minimum_size(), Vector2(224, 2), "hidden, it keeps its space")
	assert_eq(strip.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	await wait_frames(1)


func test_glyph_buttons_are_small_icon_buttons() -> void:
	var stepper := PixelButton.glyph_button(&"plus")
	stage.add_child(stepper)
	var dice := PixelButton.glyph_button(&"dice", &"IconButtonSmall", 21)
	stage.add_child(dice)
	await wait_frames(1)
	assert_eq(stepper.get_combined_minimum_size(), Vector2(16, 16), "16×16 steppers (UI_DESIGN 9.7)")
	assert_eq(stepper.theme_type_variation, &"StepperButton")
	assert_eq(stepper.icon, UiGlyphs.texture(&"plus"), "the UiGlyphs plus")
	assert_eq(stepper.focus_mode, Control.FOCUS_NONE)
	assert_eq(dice.get_combined_minimum_size(), Vector2(21, 21))


# --- Review 2026-10-25 -----------------------------------------------------------------------------------------------


func test_a_clicked_pixel_button_never_takes_the_world_keys() -> void:
	var focused := stage.get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	var probe := unhandled_probe()
	var sort := PixelButton.new("Sort")
	sort.position = Vector2(100, 100)
	stage.add_child(sort)
	var deposit := PixelButton.new("Deposit all")
	deposit.position = Vector2(200, 100)
	stage.add_child(deposit)
	await wait_frames(1)
	assert_eq(sort.focus_mode, Control.FOCUS_NONE, "dungeon controls use FOCUS_NONE (UI_DESIGN 2.4, 6.1)")
	assert_eq(sort.mouse_default_cursor_shape, Control.CURSOR_POINTING_HAND, "the hand cursor (UI_DESIGN 12.1)")
	assert_eq(PixelButton.glyph_button(&"plus").mouse_default_cursor_shape, Control.CURSOR_POINTING_HAND)
	var confirmed: Array[int] = [0]
	sort.confirmed.connect(func() -> void: confirmed[0] += 1)
	click(sort.get_global_rect().get_center())
	await wait_frames(1)
	assert_eq(confirmed[0], 1)
	assert_null(stage.get_viewport().gui_get_focus_owner(), "a click gives no GUI focus")
	probe.events.clear()
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	var pressed_keys: Array[Key] = []
	for event: InputEvent in probe.events:
		if event is InputEventKey and event.is_pressed():
			pressed_keys.append((event as InputEventKey).keycode)
	assert_eq(pressed_keys, [KEY_RIGHT, KEY_ENTER], "Right and Enter reach the world's _unhandled_input")
	assert_eq(confirmed[0], 1, "Enter does not press the button again")


func test_bar_text_sits_on_the_line_box_at_the_top() -> void:
	# UI_DESIGN 9.4: 3 px above and below the capitals inside the 1-px frame.
	var xp := _bar(&"XpBar", 45, 132, false)
	xp.size = Vector2(224, 13)
	assert_eq(xp.text_baseline(), 9.0, "micro in a 13-px bar: capitals on rows 4-8")
	var hp := _bar(&"HpBar", 24, 30)
	assert_eq(hp.text_baseline(), 11.0, "body in a 15-px bar")
	await wait_frames(1)


func test_the_threat_stripes_blink_like_the_cost_ghost() -> void:
	var hp := _bar(&"HpBar", 24, 30)
	hp.set_threat(8)
	var seen := {}
	var started := UiMotion.now()
	while UiMotion.now() - started < ValueBar.COST_BLINK * 1.5:
		seen[hp.ghost_alpha()] = true
		await wait_frames(1)
	assert_true(seen.has(1.0) and seen.has(0.4), "100 / 40 %%, period 0.5 s (UI_DESIGN 8.4): %s" % [seen.keys()])
	var old: Variant = Settings.get_value(Settings.REDUCE_FLASHING)
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	var steady := true
	started = UiMotion.now()
	while UiMotion.now() - started < ValueBar.COST_BLINK:
		steady = steady and hp.ghost_alpha() == 1.0
		await wait_frames(1)
	Settings.set_value(Settings.REDUCE_FLASHING, old)
	assert_true(steady, "static with Reduce flashing")


func test_the_regen_strip_draws_skinnable_boxes() -> void:
	var strip := RegenStrip.new()
	stage.add_child(strip)
	strip.size = Vector2(224, 2)
	strip.set_progress(1, 4)
	assert_true(strip.has_theme_stylebox(&"lit") and strip.has_theme_stylebox(&"unlit"),
			"lit and unlit styleboxes a skin replaces (UI_DESIGN 11.2: 4×2 tiles)")
	assert_eq((strip.get_theme_stylebox(&"lit") as StyleBoxFlat).bg_color, UiPalette.ACCENT,
			"lit in the coral (theme-dark.css .sb-regen)")
	await wait_frames(1)


func test_the_hint_chip_flips_near_the_map_edges_and_hides_under_modals() -> void:
	overlay.show_hint("Travel 7", Rect2(0, 0, 720, 540))
	var chip := overlay.hint_chip()
	chip.set_process(false)  # It follows the real pointer every frame; place it by hand.
	assert_eq(overlay.hint_chip().hint_text(), "Travel 7")
	chip.place_at(Vector2(100, 100))
	assert_eq(chip.position, Vector2(112, 112), "the pointer + (12, 12) (UI_DESIGN 12.2)")
	chip.place_at(Vector2(715, 535))
	assert_eq(chip.position, Vector2(715, 535) - HintChip.OFFSET - chip.size, "flipped left and above at the corner")
	assert_true(Rect2(0, 0, 720, 540).encloses(Rect2(chip.position, chip.size)), "inside the map area")
	overlay.hide_hint()
	assert_eq(chip.hint_text(), "")
	var modal := PanelContainer.new()
	overlay.push_modal(modal)
	overlay.show_hint("Travel 7")
	assert_eq(chip.hint_text(), "", "no hint over a modal")
	overlay.pop_modal(modal)
	modal.free()
	overlay.show_hint("Attack · kill")
	var entries: Array[Dictionary] = [{"text": "Look"}]
	overlay.context_menu(Vector2(100, 100), entries)
	assert_eq(chip.hint_text(), "", "a context menu hides the chip")
	chip.set_process(true)


func test_world_cursor_kinds_and_the_arrow_fallback() -> void:
	overlay.set_world_cursor(&"attack")
	assert_eq(overlay.world_cursor(), &"attack")
	overlay.set_world_cursor(&"text")
	assert_eq(overlay.world_cursor(), &"arrow", "not a world kind: the arrow")
	overlay.set_world_cursor(&"no_such_kind")
	assert_eq(overlay.world_cursor(), &"arrow")


# --- Integration fixes (wave 4, 2026-10-26) --------------------------------------------------------------------------


func test_a_uniform_key_cap_is_as_wide_as_its_widest_key() -> void:
	var uniform := KeyCap.new("i")
	uniform.uniform_keys = KeyCap.KEYS_ALPHANUMERIC
	stage.add_child(uniform)
	var plain := KeyCap.new("i")
	plain.custom_minimum_size.x = 2.0
	stage.add_child(plain)
	await wait_frames(1)
	var narrow_width := plain.get_combined_minimum_size().x
	var width := uniform.get_combined_minimum_size().x
	assert_true(width > narrow_width, "an I cap is widened to the widest key (%s > %s)" % [width, narrow_width])
	uniform.text = "w"
	assert_eq(uniform.get_combined_minimum_size().x, width, "a W cap is as wide")
	uniform.theme_type_variation = &"KeyCapDim"
	await wait_frames(1)
	assert_eq(uniform.get_combined_minimum_size().x, width, "the dim variation keeps the width")
	assert_eq(plain.custom_minimum_size.x, 2.0, "a cap without uniform_keys keeps what its owner set")
	uniform.uniform_keys = ""
	assert_eq(uniform.custom_minimum_size.x, 0.0, "clearing it gives the minimum width back")


# --- Wave 5 (2026-10-27) ---------------------------------------------------------------------------------------------


func _scroll_with(content_height: float, at: Vector2 = Vector2(21, 23), height: float = 337.0) -> PixelScroll:
	var scroll := PixelScroll.new()
	scroll.position = at
	scroll.size = Vector2(200, height)
	var column := Control.new()
	column.name = "Column"
	column.custom_minimum_size = Vector2(180, content_height)
	scroll.add_child(column)
	stage.add_child(scroll)
	return scroll


func test_a_pixel_scroll_grabber_ends_on_whole_canvas_pixels() -> void:
	# settings_controls, help_menu, run_help: Godot's grabber is page / range of the track long, so one of its ends fell
	# between canvas pixels (half a physical pixel at ×2, UI_DESIGN 2.1). PixelScroll's bars draw it themselves.
	var scroll := _scroll_with(1000.0)
	await wait_frames(2)
	var bar := scroll.get_v_scroll_bar()
	assert_true(PixelScroll.is_snapped(bar))
	assert_true(PixelScroll.is_snapped(scroll.get_h_scroll_bar()))
	assert_eq(bar.theme_type_variation, PixelScroll.BAR_V)
	assert_true(bar.get_theme_stylebox(&"grabber") is StyleBoxEmpty, "Godot's own grabber draws nothing")
	assert_eq(bar.get_theme_stylebox(&"grabber").get_minimum_size(), Vector2(6, 16), "but keeps the minimum size")
	for item: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		assert_false(bar.get_theme_stylebox(item, PixelScroll.GRABBER_V) is StyleBoxEmpty, "%s: drawn by the bar" % item)
		assert_eq(bar.get_theme_stylebox(item, PixelScroll.GRABBER_V),
				bar.get_theme_stylebox(item, &"ListScrollBar"), "%s: the ListScrollBar look" % item)
	assert_eq(bar.get_combined_minimum_size().x, 6.0, "6 wide (9.7)")
	var column := scroll.get_node(^"Column") as Control
	var fractional := 0
	for content_height: float in [400.0, 517.0, 733.0, 1000.0, 1351.0, 2900.0]:
		column.custom_minimum_size.y = content_height
		await wait_frames(2)
		assert_true(bar.visible, "content %d: the bar shows" % content_height)
		for value: float in [0.0, 13.7, 101.0, bar.max_value - bar.page]:
			bar.value = value
			var exact := PixelScroll.exact_grabber_rect(bar)
			var drawn := PixelScroll.grabber_rect(bar)
			var top := bar.global_position.y + drawn.position.y
			var bottom := top + drawn.size.y
			var label := "content %d, value %s: %s (exact %s)" % [content_height, bar.value, drawn, exact]
			assert_eq(top, roundf(top), "%s: the top on a whole canvas pixel" % label)
			assert_eq(bottom, roundf(bottom), "%s: the bottom on a whole canvas pixel" % label)
			assert_true(absf(drawn.position.y - exact.position.y) <= 0.5 and absf(drawn.end.y - exact.end.y) <= 0.5,
					"%s: within half a pixel of Godot's grabber" % label)
			assert_true(drawn.size.y >= 16.0, "%s: at least 16 tall" % label)
			assert_true(drawn.position.y >= 0.0 and drawn.end.y <= bar.size.y, "%s: inside the bar" % label)
			assert_eq(drawn.size.x, bar.size.x, "%s: the bar's width" % label)
			var exact_bottom := bar.global_position.y + exact.end.y
			if exact_bottom != roundf(exact_bottom) or exact.position.y != roundf(exact.position.y):
				fractional += 1
	assert_true(fractional > 0, "Godot's own grabber does end between pixels here (the test sees the defect)")
	column.custom_minimum_size.y = 100.0
	await wait_frames(2)
	assert_false(bar.visible, "nothing to scroll: no bar")


func test_a_snapped_grabber_follows_godot_s_hover_and_drag_states() -> void:
	var scroll := _scroll_with(1000.0, Vector2(100, 40), 300.0)
	await wait_frames(2)
	var bar := scroll.get_v_scroll_bar()
	assert_eq(PixelScroll.grabber_item(bar), &"grabber")
	var grabber := PixelScroll.exact_grabber_rect(bar)
	var on_grabber := bar.global_position + grabber.get_center()
	mouse_motion(on_grabber, Vector2(1, 1), 0)
	await wait_frames(1)
	assert_eq(PixelScroll.grabber_item(bar), &"grabber_highlight", "the pointer over the bar")
	mouse_button(on_grabber, MOUSE_BUTTON_LEFT, true)
	await wait_frames(1)
	assert_eq(PixelScroll.grabber_item(bar), &"grabber_pressed", "a press on the grabber drags it")
	mouse_motion(on_grabber + Vector2(0, 40), Vector2(0, 40))
	await wait_frames(1)
	assert_true(bar.value > 0.0, "Godot still drags it")
	mouse_button(on_grabber + Vector2(0, 40), MOUSE_BUTTON_LEFT, false)
	await wait_frames(1)
	assert_ne(PixelScroll.grabber_item(bar), &"grabber_pressed", "released")
	mouse_motion(Vector2(20, 400), Vector2(-1, 1), 0)
	await wait_frames(1)
	assert_eq(PixelScroll.grabber_item(bar), &"grabber", "the pointer left the bar")
	var plain := VScrollBar.new()
	assert_eq(PixelScroll.grabber_item(plain), &"", "a bar that is not snapped")
	plain.free()
	PixelScroll.snap_grabber(bar)
	assert_eq(bar.get_signal_connection_list(&"draw").size(), 1, "snapping twice connects once")
