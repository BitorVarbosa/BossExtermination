extends UiTestCase
## The context menu (UI_DESIGN 4.23, 6.7, Appendix B 9): the outside press closes it and is consumed (the world never
## sees it), Esc closes it, entries run after the menu closed, disabled entries do nothing, keyboard navigation skips
## them, submenus open on Right and close on Left, the menu stays 4 px inside the canvas, and it closes with its owner.


func _entries(calls: Array[String]) -> Array[Dictionary]:
	var sub: Array[Dictionary] = [{"text": "Slot 1", "callback": func() -> void: calls.append("slot 1")}]
	return [
		{"text": "Drink", "hint": "1 turn", "callback": func() -> void: calls.append("drink")},
		{"text": "Put on hotbar", "hint": "free", "submenu": sub},
		{"separator": true},
		{"text": "Unequip", "hint": "bag full", "disabled": true, "callback": func() -> void: calls.append("unequip")},
		{"text": "Drop…", "hint": "1 turn", "callback": func() -> void: calls.append("drop")},
	]


func test_an_outside_press_closes_the_menu_and_is_consumed() -> void:
	var calls: Array[String] = []
	var probe := unhandled_probe()
	var world_button := Button.new()
	world_button.position = Vector2(600, 400)
	world_button.size = Vector2(100, 60)
	stage.add_child(world_button)
	var pressed_count := [0]
	world_button.pressed.connect(func() -> void: pressed_count[0] += 1)
	overlay.context_menu(Vector2(100, 100), _entries(calls))
	assert_true(overlay.is_context_menu_open())
	click(Vector2(650, 430))
	await wait_frames(1)
	assert_false(overlay.is_context_menu_open(), "the press outside closed it")
	assert_eq(pressed_count[0], 0, "the control under the press got nothing")
	for event: InputEvent in probe.events:
		assert_false(event is InputEventMouseButton and (event as InputEventMouseButton).pressed,
				"the world never saw the press")
	assert_true(calls.is_empty(), "no entry ran")


func test_a_right_press_outside_also_closes_it() -> void:
	overlay.context_menu(Vector2(100, 100), _entries([]))
	mouse_button(Vector2(700, 400), MOUSE_BUTTON_RIGHT, true)
	assert_false(overlay.is_context_menu_open())


func test_escape_closes_the_menu_and_is_consumed() -> void:
	var probe := unhandled_probe()
	overlay.context_menu(Vector2(100, 100), _entries([]))
	tap(KEY_ESCAPE)
	await wait_frames(1)
	assert_false(overlay.is_context_menu_open())
	for event: InputEvent in probe.events:
		assert_false(event is InputEventKey and (event as InputEventKey).keycode == KEY_ESCAPE \
				and event.is_pressed(), "Esc did not reach the world")


func test_an_entry_runs_after_the_menu_closed() -> void:
	var seen_open: Array[bool] = []
	var entries: Array[Dictionary] = [{"text": "Look", "callback": func() -> void:
		seen_open.append(overlay.is_context_menu_open())}]
	overlay.context_menu(Vector2(100, 100), entries)
	var row := overlay.menu().row_buttons()[0]
	row.pressed.emit()
	assert_eq(seen_open, [false], "the menu hides first, then the action runs")


func test_disabled_entries_do_nothing_and_the_keyboard_skips_them() -> void:
	var calls: Array[String] = []
	overlay.context_menu(Vector2(100, 100), _entries(calls))
	var menu := overlay.menu()
	menu.activate(2)
	assert_true(calls.is_empty(), "a disabled entry is inert")
	assert_true(menu.is_open())
	tap(KEY_DOWN)
	assert_eq(menu.selected_index(), 0)
	tap(KEY_DOWN)
	assert_eq(menu.selected_index(), 1)
	tap(KEY_DOWN)
	assert_eq(menu.selected_index(), 3, "the disabled Unequip (row 2) is skipped")
	tap(KEY_ENTER)
	assert_eq(calls, ["drop"])
	assert_false(menu.is_open())


func test_the_default_entry_is_drawn_in_the_accent() -> void:
	overlay.context_menu(Vector2(100, 100), _entries([]))
	var first := overlay.menu().row_buttons()[0]
	var labels := first.find_children("*", "Label", true, false)
	assert_eq((labels[0] as Label).theme_type_variation, &"AccentLabel")
	var disabled := overlay.menu().row_buttons()[2]
	var dim := disabled.find_children("*", "Label", true, false)
	assert_eq((dim[0] as Label).theme_type_variation, &"DimLabel")


func test_submenus_open_on_right_and_close_on_left() -> void:
	var calls: Array[String] = []
	overlay.context_menu(Vector2(100, 100), _entries(calls))
	var menu := overlay.menu()
	tap(KEY_DOWN)
	tap(KEY_DOWN)
	tap(KEY_RIGHT)
	assert_eq(menu.panels().size(), 2, "Right opened the submenu")
	var root_panel := menu.panels()[0]
	var sub_panel := menu.panels()[1]
	assert_true(sub_panel.position.x >= root_panel.position.x + root_panel.size.x - 1.0, "to the right")
	tap(KEY_LEFT)
	assert_eq(menu.panels().size(), 1, "Left closed it")
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	assert_eq(calls, ["slot 1"])


func test_the_menu_stays_inside_the_canvas_and_fits_its_rows() -> void:
	overlay.context_menu(Vector2(950, 530), _entries([]))
	var panel := overlay.menu().panels()[0]
	var rect := Rect2(panel.position, panel.size)
	assert_true(Rect2(Vector2.ZERO, Vector2(CANVAS)).grow(-4).encloses(rect), "flipped and clamped: %s" % rect)
	assert_true(panel.size.x >= ContextMenu.MIN_WIDTH and panel.size.x <= ContextMenu.MAX_WIDTH)
	for row: Button in overlay.menu().row_buttons():
		assert_eq(row.size.y, float(ContextMenu.ROW_HEIGHT), "19-px rows")


func test_the_menu_closes_when_its_owner_hides() -> void:
	var owner_window := anchor_control(Rect2(100, 100, 200, 200))
	overlay.context_menu(Vector2(120, 120), _entries([]), owner_window)
	owner_window.visible = false
	await wait_frames(2)
	assert_false(overlay.is_context_menu_open())


func test_opening_a_menu_hides_tooltips_and_modals_refuse_menus() -> void:
	var owner_control := anchor_control(Rect2(400, 200, 36, 36))
	overlay.show_tooltip(owner_control, simple_tip("Tip"), true)
	await wait_frames(2)
	overlay.context_menu(Vector2(100, 100), _entries([]))
	assert_false(overlay.tooltips().is_showing(), "a menu hides every tooltip")
	overlay.close_context_menu()
	var modal := PanelContainer.new()
	overlay.push_modal(modal)
	overlay.context_menu(Vector2(100, 100), _entries([]))
	assert_false(overlay.is_context_menu_open(), "no context menu over a modal")
	overlay.pop_modal(modal)
	modal.free()


func test_the_router_can_route_keys_through_handle_input() -> void:
	overlay.context_menu(Vector2(100, 100), _entries([]))
	var down := InputEventKey.new()
	down.keycode = KEY_DOWN
	down.physical_keycode = KEY_DOWN
	down.pressed = true
	assert_true(overlay.handle_input(down), "the menu consumes its keys")
	assert_eq(overlay.menu().selected_index(), 0)
	var letter := InputEventKey.new()
	letter.keycode = KEY_I
	letter.physical_keycode = KEY_I
	letter.pressed = true
	assert_false(overlay.handle_input(letter), "other keys are left to the router")


func test_a_submenu_opened_in_the_same_frame_lines_up_with_its_row() -> void:
	overlay.context_menu(Vector2(100, 100), _entries([]))
	var menu := overlay.menu()
	menu.select_row(1)
	assert_eq(menu.panels().size(), 2, "hovering a submenu entry opens it")
	var root_panel := menu.panels()[0]
	var sub_panel := menu.panels()[1]
	assert_eq(sub_panel.position.y, root_panel.position.y + ContextMenu.ROW_HEIGHT,
			"its first row sits beside the entry that opened it (the panels' 2-px margins cancel out)")
	await wait_frames(1)
	var entry_row := menu.row_buttons(0)[1]
	var first_sub_row := menu.row_buttons(1)[0]
	assert_eq(first_sub_row.get_global_rect().position.y, entry_row.get_global_rect().position.y,
			"once laid out, the rows line up")


# --- Review 2026-10-25 -----------------------------------------------------------------------------------------------


func test_a_press_over_the_bare_map_never_reaches_the_world() -> void:
	# Appendix B 9: the dungeon map has no Control under the pointer, so only the catcher stands between the press
	# and the world's _unhandled_input (the hero would move).
	for button: MouseButton in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var probe := unhandled_probe()
		overlay.context_menu(Vector2(100, 100), _entries([]))
		mouse_button(Vector2(650, 430), button, true)
		mouse_button(Vector2(650, 430), button, false)
		await wait_frames(1)
		assert_false(overlay.is_context_menu_open(), "button %d closed it" % button)
		assert_true(probe_buttons(probe).is_empty(), "button %d: neither the press nor its release reached the world"
				% button)
		probe.queue_free()


func test_the_root_menu_flips_rather_than_slides_under_the_pointer() -> void:
	overlay.context_menu(Vector2(950, 530), _entries([]))
	var panel := overlay.menu().panels()[0]
	assert_eq(panel.position, Vector2(950, 530) - panel.size, "its bottom-right corner on the pointer (4.23)")


func test_the_menu_closes_when_its_owner_is_freed() -> void:
	var owner_slot := anchor_control(Rect2(100, 100, 36, 36))
	overlay.context_menu(Vector2(120, 120), _entries([]), owner_slot)
	owner_slot.free()
	await wait_frames(2)
	assert_false(overlay.is_context_menu_open())


func test_wheel_events_are_swallowed_without_closing() -> void:
	var probe := unhandled_probe()
	overlay.context_menu(Vector2(100, 100), _entries([]))
	mouse_button(Vector2(650, 430), MOUSE_BUTTON_WHEEL_DOWN, true)
	mouse_button(Vector2(650, 430), MOUSE_BUTTON_WHEEL_DOWN, false)
	await wait_frames(1)
	assert_true(overlay.is_context_menu_open(), "decision 6: the wheel does not close the menu")
	assert_true(probe_buttons(probe).is_empty(), "and never reaches the world")


func test_left_on_the_root_menu_does_nothing() -> void:
	overlay.context_menu(Vector2(100, 100), _entries([]))
	tap(KEY_LEFT)
	assert_true(overlay.is_context_menu_open())
	assert_eq(overlay.menu().panels().size(), 1, "the root panel stays")


func test_a_keyboard_opener_starts_on_the_default_entry() -> void:
	var calls: Array[String] = []
	var entries := _entries(calls)
	entries[4]["default"] = true
	overlay.context_menu(Vector2(100, 100), entries)
	assert_eq(overlay.menu().selected_index(), -1, "opened by the pointer: nothing selected")
	overlay.close_context_menu()
	overlay.context_menu(Vector2(100, 100), entries, null, true)
	assert_eq(overlay.menu().selected_index(), 3, "Drop… is row 3 (the separator is not a row)")
	tap(KEY_ENTER)
	assert_eq(calls, ["drop"], "Enter runs the default entry (UI_DESIGN 4.9: Enter on a gemstone)")


func test_a_canvas_resize_closes_the_menu() -> void:
	overlay.context_menu(Vector2(900, 500), _entries([]))
	tree.root.size = Vector2i(1000, 600)
	await wait_frames(1)
	assert_false(overlay.is_context_menu_open(), "placed for the old canvas, it would sit outside the new one")
	tree.root.size = CANVAS


func test_context_menu_closed_fires_once_per_close_and_rows_show_the_hand() -> void:
	var closes: Array[int] = [0]
	var count_close := func() -> void: closes[0] += 1
	overlay.context_menu_closed.connect(count_close)
	overlay.context_menu(Vector2(100, 100), _entries([]))
	var rows := overlay.menu().row_buttons()
	assert_eq(rows[0].mouse_default_cursor_shape, Control.CURSOR_POINTING_HAND, "UI_DESIGN 12.1")
	assert_eq(rows[2].mouse_default_cursor_shape, Control.CURSOR_ARROW, "a disabled row keeps the arrow")
	tap(KEY_ESCAPE)
	overlay.close_context_menu()
	assert_eq(closes[0], 1)
	overlay.context_menu(Vector2(100, 100), _entries([]))
	overlay.context_menu(Vector2(200, 100), _entries([]))
	assert_eq(closes[0], 2, "replacing an open menu closes it once")
	overlay.context_menu_closed.disconnect(count_close)
