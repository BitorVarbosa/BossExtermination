extends UiTestCase
## GameWindow and WindowDocks (UI_DESIGN 3.8, 4.7): docked positions inside the map area, clamping, dragging the title
## bar (undocks and remembers the offset per canvas-size bucket), a double click docks again and forgets, raise on any
## press, the focus look and footer, the chrome sizes, and the free-rect arithmetic of the docks.

const MAP := Vector2(720, 540)
const SettingsScript := preload("res://scripts/game/settings.gd")

var _map: Control


func before_each() -> void:
	await super.before_each()
	Settings.reset_window_positions()
	_map = Control.new()
	_map.name = "MapArea"
	_map.size = MAP
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_map)


func after_each() -> void:
	Settings.reset_window_positions()
	await super.after_each()


func _window(id: StringName = &"test_character", dock: GameWindow.Dock = GameWindow.Dock.RIGHT) -> GameWindow:
	var window := GameWindow.new()
	window.window_id = id
	window.title = "Character"
	window.key_hint = "C"
	window.dock = dock
	window.window_size = Vector2(396, 412)
	window.footer_keys = "Enter use"
	window.footer_mouse = "Double-click use"
	_map.add_child(window)
	return window


func test_docked_windows_sit_8_px_inside_the_map_area() -> void:
	var right := _window(&"test_right")
	right.open()
	assert_eq(right.position, Vector2(MAP.x - 8 - 396, 8), "RIGHT dock: (MapW - 404, 8)")
	assert_false(right.undocked)
	var left := _window(&"test_left", GameWindow.Dock.LEFT)
	left.window_size = Vector2(200, 412)
	left.open()
	assert_eq(left.position, Vector2(8, 8), "LEFT dock")


func test_the_window_stays_inside_its_bounds() -> void:
	var window := _window()
	window.open()
	window.move_by(Vector2(5000, 5000))
	assert_eq(window.position, MAP - window.window_size, "clamped to the map area's bottom-right")
	window.move_by(Vector2(-5000, -5000))
	assert_eq(window.position, Vector2.ZERO, "and its top-left: never over the sidebar")


func test_dragging_the_title_bar_undocks_and_remembers_per_canvas_bucket() -> void:
	var window := _window()
	var undocked: Array[bool] = []
	window.docked_changed.connect(func(docked: bool) -> void: undocked.append(not docked))
	window.open()
	await wait_frames(1)
	var bar_point := window.position + Vector2(40, 8)
	mouse_button(bar_point, MOUSE_BUTTON_LEFT, true)
	mouse_motion(bar_point + Vector2(-60, 30), Vector2(-60, 30))
	mouse_motion(bar_point + Vector2(-100, 40), Vector2(-40, 10))
	mouse_button(bar_point + Vector2(-100, 40), MOUSE_BUTTON_LEFT, false)
	var dragged := Vector2(316 - 100, 8 + 40)
	assert_eq(window.position, dragged, "moved by the motions' relative offsets")
	assert_true(window.undocked, "a dragged window is undocked")
	assert_eq(undocked, [true])
	var bucket_key := SettingsScript.window_key(&"test_character", Vector2i(960, 540))
	assert_eq(Settings.window_position(bucket_key, Vector2(-1, -1)), dragged, "remembered for 960×540")
	window.close()
	window.open()
	assert_eq(window.position, dragged, "restored when it opens again")
	# Another canvas (1000×600: headless, shrinking the root below its content size would not change the canvas).
	tree.root.size = Vector2i(1000, 600)
	_map.size = Vector2(760, 600)
	await wait_frames(2)
	assert_eq(window.canvas_size(), Vector2i(1000, 600))
	assert_eq(window.position, Vector2(760 - 8 - 396, 8), "another canvas bucket: docked")
	assert_false(window.undocked)
	tree.root.size = CANVAS
	_map.size = MAP
	await wait_frames(2)
	assert_eq(window.position, dragged, "back on 960×540: the remembered offset")


func test_a_double_click_on_the_bar_docks_again_and_forgets() -> void:
	var window := _window()
	window.open()
	await wait_frames(1)  # The window's containers lay out its bar on the next frame.
	window.move_by(Vector2(-50, 50))
	window.remember_position()
	window.undocked = true
	var bar_point := window.position + Vector2(40, 8)
	mouse_button(bar_point, MOUSE_BUTTON_LEFT, true, true)
	mouse_button(bar_point, MOUSE_BUTTON_LEFT, false)
	assert_false(window.undocked)
	assert_eq(window.position, Vector2(MAP.x - 404, 8), "docked")
	var bucket_key := SettingsScript.window_key(&"test_character", Vector2i(960, 540))
	assert_eq(Settings.window_position(bucket_key, Vector2(-1, -1)), Vector2(-1, -1), "the offset is forgotten")


func test_any_press_raises_the_window_under_the_pointer() -> void:
	var lower := _window(&"test_lower", GameWindow.Dock.LEFT)
	lower.window_size = Vector2(200, 300)
	var upper := _window(&"test_upper", GameWindow.Dock.LEFT)
	upper.window_size = Vector2(200, 300)
	lower.open()
	upper.open()
	upper.position = Vector2(100, 8)
	assert_true(upper.get_index() > lower.get_index())
	var focus_requests: Array[String] = []
	lower.focus_requested.connect(func() -> void: focus_requests.append("lower"))
	upper.focus_requested.connect(func() -> void: focus_requests.append("upper"))
	click(Vector2(150, 100))
	assert_true(upper.get_index() > lower.get_index(), "a press where both overlap leaves the top one on top")
	assert_eq(focus_requests, ["upper"])
	click(Vector2(40, 100))
	assert_true(lower.get_index() > upper.get_index(), "a press inside the lower window raises it")
	assert_eq(focus_requests, ["upper", "lower"])


func test_the_focus_look_and_the_footer() -> void:
	var window := _window()
	window.open()
	assert_eq(window.footer_text(), "Double-click use", "unfocused: mouse hints")
	window.set_keyboard_focused(true)
	assert_eq(window.footer_text(), "Enter use", "focused: key hints")
	var bars := window.find_children("*", "PanelContainer", true, false)
	var bar_variations: Array[StringName] = []
	for bar: Node in bars:
		bar_variations.append((bar as PanelContainer).theme_type_variation)
	assert_true(bar_variations.has(&"WindowTitleBarFocused"), "the accent line under the bar")
	assert_eq(window.tabs.theme_type_variation, &"WindowTabsFocused")
	window.set_keyboard_focused(false)
	assert_eq(window.tabs.theme_type_variation, &"WindowTabs")


func test_chrome_sizes_and_content() -> void:
	var window := _window()
	var child := Label.new()
	child.text = "Bag"
	window.add_child(child)
	window.open()
	await wait_frames(1)
	assert_eq(window.size, Vector2(396, 412))
	assert_eq(window.content_size(), Vector2(376, 376), "a title bar takes 26 + 10, the sides 10 each")
	assert_eq(child.get_parent(), window.content, "children move into the content area")
	assert_eq(window.content.global_position - window.global_position, Vector2(10, 26))
	window.use_tabs = true
	assert_eq(window.content_size(), Vector2(376, 372), "a tab bar takes 30 + 10 (UI_DESIGN 4.7)")


func test_open_close_toggle_and_signals() -> void:
	var window := _window()
	var events: Array[String] = []
	window.opened.connect(func() -> void: events.append("opened"))
	window.closed.connect(func() -> void: events.append("closed"))
	window.toggle()
	assert_true(window.is_open())
	window.toggle()
	assert_false(window.is_open())
	window.open()
	var close_button: Button = null
	for node: Node in window.find_children("*", "Button", true, false):
		if (node as Button).theme_type_variation == &"WindowCloseButton":
			close_button = node as Button
	assert_not_null(close_button, "a close button")
	close_button.pressed.emit()
	assert_false(window.is_open())
	assert_eq(events, ["opened", "closed", "opened", "closed"])


func test_a_right_docked_window_grows_to_the_left() -> void:
	var window := _window()
	window.open()
	var right_edge := window.position.x + window.size.x
	window.window_size = Vector2(484, 412)
	assert_eq(window.position.x + window.window_size.x, right_edge, "the Stash tab grows to the left")


func test_a_shrinking_window_takes_its_new_size_at_once() -> void:
	# Wave-4 integration fix: the frame's size was set while the content still asked for the old minimum, so a window
	# that shrank kept its old size (the Character window stayed 484 px wide after the Stash tab and covered the
	# sidebar; the Messages height after a canvas shrink).
	var window := _window()
	window.open()
	var right_edge := window.position.x + window.size.x
	window.window_size = Vector2(484, 412)
	assert_eq(window.size, Vector2(484, 412))
	window.window_size = Vector2(396, 412)
	assert_eq(window.size, Vector2(396, 412), "narrower at once")
	assert_eq(window.position.x + window.size.x, right_edge, "a RIGHT-docked window keeps its right edge")
	window.window_size = Vector2(396, 300)
	assert_eq(window.size, Vector2(396, 300), "and shorter")
	await wait_frames(1)
	assert_eq(window.content.size, window.content_size(), "the content follows once the frame is laid out")
	var tabbed := _window(&"test_tabs")
	tabbed.use_tabs = true
	tabbed.window_size = Vector2(484, 412)
	tabbed.window_size = Vector2(396, 412)
	assert_eq(tabbed.size, Vector2(396, 412), "with the tab bar, closed")


func test_dock_arithmetic_of_ui_design_3_8() -> void:
	var wide := Rect2(0, 0, 720, 540)
	assert_eq(WindowDocks.free_rect(wide, 0, 396).size.x, 308.0, "Character open: 308 px free")
	assert_eq(WindowDocks.free_rect(wide, 200, 396).size.x, 92.0, "with Inspect: 92 px")
	assert_eq(WindowDocks.free_rect(wide, 200, 396).position.x, 216.0)
	assert_true(WindowDocks.can_coexist(720, 200, 396), "they coexist at 960×540")
	assert_false(WindowDocks.can_coexist(720, 280, 396), "Messages and Character do not")
	var small := Rect2(0, 0, 560, 450)
	assert_eq(WindowDocks.free_rect(small, 0, 396).size.x, 148.0, "800×450: 148 px")
	assert_eq(WindowDocks.free_rect(small, 0, 484).size.x, 60.0, "the Stash tab: 60 px")
	assert_false(WindowDocks.can_coexist(560, 200, 396), "every LEFT window is exclusive at 800×450")
	assert_eq(WindowDocks.dock_position(GameWindow.Dock.RIGHT, wide, Vector2(396, 412)), Vector2(316, 8))
	assert_eq(WindowDocks.clamp_position(Vector2(-10, 600), Vector2(100, 100), wide), Vector2(0, 440))


func test_suspend_and_resume_keep_the_window_as_it_was() -> void:
	var window := _window()
	var events: Array[String] = []
	window.opened.connect(func() -> void: events.append("opened"))
	window.closed.connect(func() -> void: events.append("closed"))
	window.open()
	window.undocked = true  # As a drag leaves it: a docked window would go back to its dock.
	window.move_by(Vector2(-100, 40))
	var spot := window.position
	window.suspend()
	assert_false(window.visible, "hidden while aiming (UI_DESIGN 3.9)")
	assert_true(window.is_open(), "but still open: the free rect does not change")
	assert_true(window.is_suspended())
	window.resume()
	assert_true(window.visible)
	assert_eq(window.position, spot, "back where it was")
	assert_false(window.is_suspended())
	assert_eq(events, ["opened"], "suspending and resuming emit nothing")
	window.suspend()
	window.close()
	assert_false(window.is_open(), "a suspended window can be closed")
	assert_eq(events, ["opened", "closed"])
	window.resume()
	assert_false(window.visible, "a closed window does not come back")


# --- Review 2026-10-25 -----------------------------------------------------------------------------------------------


func _title_bar(window: GameWindow) -> PanelContainer:
	for node: Node in window.find_children("*", "PanelContainer", true, false):
		var bar := node as PanelContainer
		if bar.theme_type_variation in [&"WindowTitleBar", &"WindowTitleBarFocused"]:
			return bar
	return null


func _key_cap(window: GameWindow) -> KeyCap:
	for node: Node in window.find_children("*", "Label", true, false):
		if node is KeyCap:
			return node as KeyCap
	return null


func test_unique_names_survive_the_move_into_the_content() -> void:
	var template := GameWindow.new()
	template.name = "PackedWindow"
	template.window_size = Vector2(200, 200)
	var tab := Control.new()
	tab.name = "Tab"
	template.add_child(tab)
	tab.owner = template
	tab.unique_name_in_owner = true
	var packed := PackedScene.new()
	assert_eq(packed.pack(template), OK)
	template.free()
	var window := packed.instantiate() as GameWindow
	_map.add_child(window)
	await wait_frames(1)
	var found := window.get_node_or_null(^"%Tab")
	assert_not_null(found, "%Tab still resolves after _ready moved it (the scaffold's CharacterWindow tabs)")
	assert_eq(found.get_parent(), window.content, "it lives in the content area")
	assert_eq(found.owner, window, "its owner is kept")


func test_the_title_bar_stays_16_px_with_a_key_cap_and_a_counter() -> void:
	var window := _window(&"test_inspect", GameWindow.Dock.LEFT)
	window.window_size = Vector2(200, 300)
	window.title = "Inspect"
	window.key_hint = "V"
	window.counter = "6/25"
	window.open()
	await wait_frames(2)
	var bar := _title_bar(window)
	assert_eq(bar.size.y, float(GameWindow.TITLE_HEIGHT), "16 px (UI_DESIGN 4.7, 9.7), not 1 + 13 + 4")
	var cap := _key_cap(window)
	assert_true(cap.visible)
	assert_eq(cap.size.y, 13.0)
	var cap_top := cap.global_position.y - bar.global_position.y
	assert_eq(cap_top, 1.0, "the cap starts on the bar's row 1, the title's line top")
	assert_true(cap_top + cap.size.y <= bar.size.y - 1.0, "and ends above the bottom rule (row 15)")
	window.set_keyboard_focused(true)
	await wait_frames(1)
	assert_eq(_title_bar(window).size.y, 16.0, "focused: the accent line stays on row 15")


func test_wheel_ticks_and_presses_the_overlay_takes_never_raise_or_focus() -> void:
	var lower := _window(&"test_big", GameWindow.Dock.LEFT)
	lower.window_size = Vector2(700, 520)
	var upper := _window(&"test_small", GameWindow.Dock.LEFT)
	upper.window_size = Vector2(150, 150)
	lower.open()
	upper.open()
	upper.position = Vector2(540, 360)
	await wait_frames(1)
	var requests: Array[String] = []
	lower.focus_requested.connect(func() -> void: requests.append("lower"))
	mouse_button(Vector2(200, 200), MOUSE_BUTTON_WHEEL_DOWN, true)
	mouse_button(Vector2(200, 200), MOUSE_BUTTON_WHEEL_DOWN, false)
	assert_true(requests.is_empty(), "a wheel tick is not a click (UI_DESIGN 6.1)")
	var ran: Array[int] = [0]
	var entries: Array[Dictionary] = [{"text": "Look", "callback": func() -> void: ran[0] += 1}]
	overlay.context_menu(Vector2(100, 100), entries)
	await wait_frames(1)
	click(overlay.menu().row_buttons()[0].get_global_rect().get_center())
	await wait_frames(1)
	assert_eq(ran[0], 1, "the menu row ran")
	assert_true(requests.is_empty(), "a press on a menu row over the window")
	overlay.context_menu(Vector2(100, 100), entries)
	click(Vector2(300, 400))
	await wait_frames(1)
	assert_false(overlay.is_context_menu_open())
	assert_true(requests.is_empty(), "the dismissing press is consumed by the menu (UI_DESIGN 4.23)")
	assert_true(upper.get_index() > lower.get_index(), "and nothing was raised")
	var confirmed: Array[int] = [0]
	var view := overlay.dialog(DialogSpec.confirm("Quit?", "", "Quit", func() -> void: confirmed[0] += 1))
	await wait_seconds(view.spec.confirm_grace + 0.05)
	click(Vector2(50, 450))
	await wait_frames(1)
	assert_true(requests.is_empty(), "a press on the scrim does nothing (6.7 state 1)")
	click(view.button_node(&"confirm").get_global_rect().get_center())
	await wait_frames(1)
	assert_eq(confirmed[0], 1, "the dialog's button worked")
	assert_true(requests.is_empty(), "a press on a dialog button over the window")
	assert_true(upper.get_index() > lower.get_index())
	click(Vector2(200, 200))
	assert_eq(requests, ["lower"], "a plain click inside still gives it the keyboard")
	assert_true(lower.get_index() > upper.get_index())


func test_resume_fades_in_after_a_cast_and_not_after_a_cancel() -> void:
	var window := _window()
	window.open()
	await wait_seconds(GameWindow.OPEN_SECONDS + 0.05)
	window.suspend()
	window.resume(true)
	assert_true(window.modulate.a < 1.0, "the 0.06 s fade of UI_DESIGN 7.10")
	await wait_seconds(GameWindow.OPEN_SECONDS + 0.05)
	assert_eq(window.modulate.a, 1.0)
	window.suspend()
	window.resume()
	assert_eq(window.modulate.a, 1.0, "a cancelled aim brings it back at once")


func test_windows_stay_inside_a_shrinking_area_and_remembered_offsets_are_clamped() -> void:
	var window := _window()
	window.open()
	window.undocked = true  # As a drag leaves it.
	window.move_by(Vector2(5000, 5000))
	var old := window.position
	_map.size = Vector2(500, 400)
	await wait_frames(1)
	assert_eq(window.position, WindowDocks.clamp_position(old, window.window_size, Rect2(0, 0, 500, 400)),
			"the map area shrank on the same canvas: kept inside")
	_map.size = MAP
	await wait_frames(1)
	var far_key := SettingsScript.window_key(&"test_far", Vector2i(960, 540))
	Settings.set_window_position(far_key, Vector2(5000, 5000))
	var far := _window(&"test_far")
	far.open()
	assert_true(far.undocked, "a remembered offset")
	assert_eq(far.position, MAP - far.window_size, "kept inside the area")
	assert_eq(WindowDocks.dock_position(GameWindow.Dock.RIGHT, Rect2(0, 0, 300, 540), Vector2(396, 412)).x, 0.0,
			"a window wider than the area is pinned to its left edge")
