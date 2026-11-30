extends TestCase
## The input router of the play module (M15; UI_DESIGN 6.3, 6.7, Appendix B 3): the 6.7 table as a pure function
## (InputRouter.decide), exact modifier matching, the borrowed keys of a focused window, and the live router (route)
## with recording handlers: Esc and a right click are consumed exactly once, a modal stops everything below it, and the
## keyboard owner follows a window that closes.

const R = preload("res://scripts/ui/play/input_router.gd")


func _key(keycode: Key, shift: bool = false, ctrl: bool = false, pressed: bool = true,
		echo: bool = false) -> InputEventKey:
	return PlayStage.key_event(keycode, shift, ctrl, pressed, echo)


func _click(button: MouseButton, pressed: bool = true) -> InputEventMouseButton:
	return PlayStage.button_event(button, Vector2(100, 100), pressed)


func test_escape_has_exactly_one_owner_in_every_state() -> void:
	var esc := _key(KEY_ESCAPE)
	var cases := [
		[{}, R.OWNER_WORLD],
		[{"window": true}, R.OWNER_WINDOW],
		[{"buffered": true}, R.OWNER_BUFFER],
		[{"buffered": true, "window": true}, R.OWNER_BUFFER],
		[{"mover": true, "buffered": true, "window": true}, R.OWNER_MOVER],
		[{"walking": true, "walk_action": &"move_e", "window": true}, R.OWNER_WINDOW],
		[{"walking": true, "walk_action": &"move_e"}, R.OWNER_WORLD],
		[{"look": true, "mover": true, "window": true}, R.OWNER_LOOK],
		[{"prompt": true, "window": true}, R.OWNER_PROMPT],
		[{"prompt": true, "mover": true}, R.OWNER_PROMPT],
		[{"look": true, "prompt": true}, R.OWNER_LOOK],
		[{"look": true, "prompt": true, "window": true}, R.OWNER_LOOK],
		[{"targeting": true, "look": true, "window": true, "buffered": true}, R.OWNER_TARGETING],
		[{"targeting": true, "prompt": true}, R.OWNER_TARGETING],
	]
	for entry: Array in cases:
		var state: Dictionary = entry[0]
		assert_eq(R.decide(state, esc), entry[1], "Esc in %s" % str(state))
		assert_eq(R.decide(state, esc, R.Phase.UNHANDLED), R.OWNER_NONE, "keys are routed in _input only")


func test_right_click_has_exactly_one_owner() -> void:
	var right := _click(MOUSE_BUTTON_RIGHT)
	# INPUT: only targeting (cancel, anywhere) and a mover (stop) take it before the GUI.
	assert_eq(R.decide({"targeting": true}, right), R.OWNER_TARGETING)
	assert_eq(R.decide({"targeting": true}, right, R.Phase.UNHANDLED), R.OWNER_NONE, "not consumed twice")
	assert_eq(R.decide({"mover": true}, right), R.OWNER_MOVER)
	assert_eq(R.decide({"mover": true}, right, R.Phase.UNHANDLED), R.OWNER_WORLD,
			"a mover consumed it in INPUT; the unhandled phase never sees it")
	assert_eq(R.decide({}, right), R.OWNER_NONE, "the HUD and windows get it first")
	assert_eq(R.decide({"window": true}, right), R.OWNER_NONE)
	# UNHANDLED (the bare map): look mode opens the looked-at cell's menu, else the world opens the cell's.
	assert_eq(R.decide({"look": true}, right, R.Phase.UNHANDLED), R.OWNER_LOOK)
	assert_eq(R.decide({}, right, R.Phase.UNHANDLED), R.OWNER_WORLD)
	assert_eq(R.decide({"window": true, "buffered": true}, right, R.Phase.UNHANDLED), R.OWNER_WORLD)
	# Releases belong to nobody.
	assert_eq(R.decide({}, _click(MOUSE_BUTTON_RIGHT, false), R.Phase.UNHANDLED), R.OWNER_NONE)


func test_digits_cast_while_a_window_has_the_keyboard_and_ctrl_digits_assign() -> void:
	var digit := _key(KEY_1)
	var ctrl_digit := _key(KEY_1, false, true)
	assert_eq(R.decide({"window": true}, digit), R.OWNER_WORLD, "digits always cast (U4)")
	assert_eq(R.decide({"window": true}, ctrl_digit), R.OWNER_WINDOW, "Ctrl+1 assigns in the focused window")
	assert_eq(R.decide({}, ctrl_digit), R.OWNER_WORLD, "Ctrl+1 assigns the hovered thing in the world")
	assert_true(R.matches(ctrl_digit, &"assign_1"))
	assert_false(R.matches(ctrl_digit, &"hotbar_1"), "Ctrl+1 never casts")
	assert_true(R.matches(digit, &"hotbar_1"))
	assert_eq(R.decide({"targeting": true}, digit), R.OWNER_TARGETING, "digits switch or quick cast while aiming")


func test_exact_modifiers() -> void:
	var shift_r := _key(KEY_R, true)
	var r := _key(KEY_R)
	assert_true(R.matches(shift_r, &"rest"))
	assert_false(R.matches(shift_r, &"read"), "Shift+R is never r")
	assert_true(R.matches(r, &"read"))
	assert_false(R.matches(r, &"rest"))
	var shift_period := _key(KEY_PERIOD, true)
	assert_true(R.matches(shift_period, &"travel_flag"), "BE: > travels to the flag")
	assert_false(R.matches(shift_period, &"descend"), "DD's descend is unbound")
	assert_false(R.matches(shift_period, &"wait"))
	assert_true(R.matches(_key(KEY_PERIOD), &"wait"))
	assert_true(R.matches(_key(KEY_TAB, true), &"cycle_target_back"))
	assert_false(R.matches(_key(KEY_TAB, true), &"cycle_target"))
	assert_false(R.matches(_key(KEY_TAB, false, true), &"cycle_target"), "Ctrl+Tab is next_tab")
	assert_true(R.matches(_key(KEY_TAB, false, true), &"next_tab"))
	# Movement ignores the run modifiers.
	assert_eq(R.direction_of(_key(KEY_UP, true)), Vector2i(0, -1))
	assert_eq(R.direction_of(_key(KEY_UP, false, true)), Vector2i(0, -1))
	assert_eq(R.direction_of(_key(KEY_KP_3)), Vector2i(1, 1))
	assert_eq(R.direction_of(_key(KEY_Y)), Vector2i.ZERO, "BE: no vi keys by default (L is the Quest Log)")
	assert_eq(R.direction_of(_key(KEY_HOME)), Vector2i(-1, -1))
	assert_eq(R.direction_of(_key(KEY_X)), Vector2i.ZERO)
	# Echoes never match an action.
	assert_false(R.matches(_key(KEY_PERIOD, false, false, true, true), &"wait"))
	assert_false(R.is_world_key(_key(KEY_UP, false, false, true, true)), "a repeat never moves the hero")


func test_targeting_swallows_wait_and_window_keys() -> void:
	var state := {"targeting": true}
	assert_eq(R.decide(state, _key(KEY_SPACE)), R.OWNER_TARGETING, "Space never fires a spell nor waits")
	assert_eq(R.decide(state, _key(KEY_PERIOD)), R.OWNER_TARGETING)
	assert_eq(R.decide(state, _key(KEY_I)), R.OWNER_TARGETING, "window keys are ignored (O5)")
	assert_eq(R.decide(state, _key(KEY_F11)), R.OWNER_WORLD, "fullscreen works everywhere")
	assert_eq(R.decide(state, _key(KEY_F1)), R.OWNER_WORLD, "help works everywhere")
	assert_eq(R.decide(state, _click(MOUSE_BUTTON_LEFT)), R.OWNER_NONE, "a left press reaches the HUD first")
	assert_eq(R.decide(state, _click(MOUSE_BUTTON_LEFT), R.Phase.UNHANDLED), R.OWNER_TARGETING)
	assert_eq(R.decide(state, _click(MOUSE_BUTTON_WHEEL_DOWN), R.Phase.UNHANDLED), R.OWNER_TARGETING)
	assert_eq(R.decide({}, _click(MOUSE_BUTTON_WHEEL_DOWN), R.Phase.UNHANDLED), R.OWNER_NONE,
			"the wheel does nothing in the world")


func test_look_mode_takes_its_keys_and_lets_the_others_through() -> void:
	var state := {"look": true}
	assert_eq(R.decide(state, _key(KEY_LEFT)), R.OWNER_LOOK)
	assert_eq(R.decide(state, _key(KEY_TAB)), R.OWNER_LOOK)
	assert_eq(R.decide(state, _key(KEY_V)), R.OWNER_LOOK)
	assert_eq(R.decide(state, _key(KEY_ENTER)), R.OWNER_LOOK)
	assert_eq(R.decide(state, _key(KEY_X)), R.OWNER_LOOK)
	assert_eq(R.decide(state, _key(KEY_I)), R.OWNER_WORLD, "look is free: the bag still opens")
	assert_eq(R.decide(state, _key(KEY_1)), R.OWNER_WORLD)


func test_look_mode_outranks_the_direction_prompt() -> void:
	# Wave-5 fix (6.7 amendment of 2026-10-26: the direction prompt of 4.19 sits between look mode and the movers): with
	# both flags (WorldInput and LookMode now keep them apart) Esc and the arrows are look mode's; a prompt key look mode
	# does not read (. for the own cell, e) still reaches the prompt.
	var both := {"look": true, "prompt": true}
	assert_eq(R.decide(both, _key(KEY_ESCAPE)), R.OWNER_LOOK, "Esc ends look mode")
	assert_eq(R.decide(both, _key(KEY_RIGHT)), R.OWNER_LOOK, "an arrow moves the look cursor")
	assert_eq(R.decide(both, _key(KEY_KP_3)), R.OWNER_LOOK)
	assert_eq(R.decide(both, _key(KEY_PERIOD)), R.OWNER_PROMPT, "the own cell")
	assert_eq(R.decide(both, _key(KEY_E)), R.OWNER_PROMPT, "e again cancels the prompt")
	var prompt := {"prompt": true, "window": true}
	assert_eq(R.decide(prompt, _key(KEY_RIGHT)), R.OWNER_PROMPT, "above a focused window")
	assert_eq(R.decide(prompt, _key(KEY_I)), R.OWNER_WORLD, "another key keeps its world meaning")
	assert_eq(R.decide({"prompt": true, "mover": true, "mover_mode": Travel.MODE_TRAVEL}, _key(KEY_RIGHT)),
			R.OWNER_PROMPT, "above the movers")


func test_movers_take_any_key_and_click() -> void:
	var state := {"mover": true, "mover_mode": Travel.MODE_TRAVEL}
	assert_eq(R.decide(state, _key(KEY_I)), R.OWNER_MOVER)
	assert_eq(R.decide(state, _key(KEY_1)), R.OWNER_MOVER)
	assert_eq(R.decide(state, _click(MOUSE_BUTTON_LEFT)), R.OWNER_MOVER, "a click on the HUD stops it too")
	assert_eq(R.decide(state, _key(KEY_I, false, false, false)), R.OWNER_NONE, "a release of another key")
	var walking := {"mover": true, "mover_mode": Travel.MODE_WALK, "walk_action": &"move_e"}
	assert_eq(R.decide(walking, _key(KEY_RIGHT, false, false, false)), R.OWNER_MOVER, "the walk key's release")
	assert_eq(R.decide(walking, _key(KEY_RIGHT, false, false, true, true)), R.OWNER_MOVER, "its repeats")


func test_hold_to_walk_owns_only_its_key_repeats_and_release() -> void:
	# Review fix: hold-to-walk is not a 6.7 state-6 mover, so key roll-over never drops a command (6.8, 6.9).
	for walking: Dictionary in [
		{"walking": true, "mover_mode": Travel.MODE_WALK, "walk_action": &"move_e"},
		{"mover": true, "mover_mode": Travel.MODE_WALK, "walk_action": &"move_e"},
	]:
		assert_eq(R.decide(walking, _key(KEY_DOWN)), R.OWNER_WORLD, "another move key steps: %s" % str(walking))
		assert_eq(R.decide(walking, _key(KEY_1)), R.OWNER_WORLD, "a digit casts")
		assert_eq(R.decide(walking, _key(KEY_PERIOD)), R.OWNER_WORLD, "a wait waits")
		assert_eq(R.decide(walking, _key(KEY_ESCAPE)), R.OWNER_WORLD, "Esc keeps its world meaning")
		assert_eq(R.decide(walking, _key(KEY_RIGHT, false, false, true, true)), R.OWNER_MOVER, "its repeats")
		assert_eq(R.decide(walking, _key(KEY_RIGHT, false, false, false)), R.OWNER_MOVER, "its release")
		assert_eq(R.decide(walking, _key(KEY_DOWN, false, false, false)), R.OWNER_NONE, "another key's release")
		assert_eq(R.decide(walking, _key(KEY_DOWN, false, false, true, true)), R.OWNER_NONE,
				"another key's repeats never step")
		assert_eq(R.decide(walking, _click(MOUSE_BUTTON_LEFT)), R.OWNER_NONE, "a click reaches the HUD")
		assert_eq(R.decide(walking, _click(MOUSE_BUTTON_LEFT), R.Phase.UNHANDLED), R.OWNER_WORLD, "or the map")
	var with_window := {"walking": true, "walk_action": &"move_e", "window": true}
	assert_eq(R.decide(with_window, _key(KEY_DOWN)), R.OWNER_WINDOW, "a focused window borrows the move keys")
	var travelling := {"mover": true, "mover_mode": Travel.MODE_TRAVEL}
	assert_eq(R.decide(travelling, _key(KEY_DOWN)), R.OWNER_MOVER, "travel still takes any key (state 6)")


func test_a_focused_window_borrows_only_its_keys() -> void:
	var state := {"window": true}
	assert_eq(R.decide(state, _key(KEY_DOWN)), R.OWNER_WINDOW)
	assert_eq(R.decide(state, _key(KEY_DOWN, false, false, true, true)), R.OWNER_WINDOW, "cursor repeats")
	assert_eq(R.decide(state, _key(KEY_ENTER)), R.OWNER_WINDOW)
	assert_eq(R.decide(state, _key(KEY_DELETE)), R.OWNER_WINDOW)
	assert_eq(R.decide(state, _key(KEY_S, true)), R.OWNER_WINDOW, "Shift+S sorts")
	assert_eq(R.decide(state, _key(KEY_MINUS)), R.OWNER_WINDOW, "the Stats tab's -")
	assert_eq(R.decide(state, _key(KEY_TAB)), R.OWNER_WINDOW, "Tab: the next window")
	assert_eq(R.decide(state, _key(KEY_S)), R.OWNER_WORLD, "S keeps its world meaning")
	assert_eq(R.decide(state, _key(KEY_PERIOD)), R.OWNER_WORLD, "waiting works with a window focused")
	assert_eq(R.decide(state, _key(KEY_Q)), R.OWNER_WORLD, "verbs keep their world meaning")
	assert_true(R.is_borrowed(_key(KEY_UP)))
	assert_false(R.is_borrowed(_key(KEY_I)))
	assert_false(R.is_borrowed(_key(KEY_1)))
	assert_true(R.is_borrowed(_key(KEY_1, false, true)))


func test_item_menu_reaches_the_world_unless_a_higher_state_takes_it() -> void:
	# Wave 5 (U1, G25; parity_ui F3): Shift+Enter and Menu open the hotbar menu while the world has the keyboard, so a
	# used-up item binding leaves the bar without the mouse. A focused window borrows them first (its cursor's item
	# menu); targeting and the movers take every key; look mode and the direction prompt do not read them.
	var shift_enter := _key(KEY_ENTER, true)
	var menu_key := _key(KEY_MENU)
	assert_true(R.matches(shift_enter, &"item_menu"))
	assert_false(R.matches(shift_enter, &"confirm"), "Shift+Enter is never Enter")
	assert_true(R.is_world_key(shift_enter))
	assert_true(R.is_world_key(menu_key))
	assert_false(R.is_world_key(_key(KEY_ENTER, true, false, true, true)), "never a repeat")
	var cases := [
		[{}, R.OWNER_WORLD],
		[{"buffered": true}, R.OWNER_WORLD],
		[{"look": true}, R.OWNER_WORLD],
		[{"prompt": true}, R.OWNER_WORLD],
		[{"walking": true, "walk_action": &"move_e"}, R.OWNER_WORLD],
		[{"window": true}, R.OWNER_WINDOW],
		[{"walking": true, "walk_action": &"move_e", "window": true}, R.OWNER_WINDOW],
		[{"targeting": true}, R.OWNER_TARGETING],
		[{"mover": true, "mover_mode": Travel.MODE_TRAVEL}, R.OWNER_MOVER],
	]
	for entry: Array in cases:
		var state: Dictionary = entry[0]
		assert_eq(R.decide(state, shift_enter), entry[1], "Shift+Enter in %s" % str(state))
		assert_eq(R.decide(state, menu_key), entry[1], "Menu in %s" % str(state))
	assert_eq(R.decide({}, _key(KEY_ENTER)), R.OWNER_NONE, "Enter alone still does nothing in the world")
	assert_eq(R.decide({}, _key(KEY_ENTER, true, false, false)), R.OWNER_NONE, "nor a release")


func test_route_consumes_escape_once_and_stops_under_a_modal() -> void:
	var router := InputRouter.new()
	tree.root.add_child(router)
	var calls: Array[StringName] = []
	var state := {"window": false, "buffered": true}
	router.state_source = func() -> Dictionary: return state
	for owner_name: StringName in [R.OWNER_TARGETING, R.OWNER_LOOK, R.OWNER_MOVER, R.OWNER_BUFFER, R.OWNER_WORLD]:
		var priority: int = R.OWNER_PRIORITY[owner_name]
		router.register(owner_name, priority, func(_event: InputEvent) -> bool:
			calls.append(owner_name)
			return true)
	assert_true(router.route(_key(KEY_ESCAPE)), "consumed")
	assert_eq(calls.size(), 1)
	assert_eq(calls[0], R.OWNER_BUFFER)
	calls.clear()
	state["buffered"] = false
	assert_true(router.route(_key(KEY_ESCAPE)))
	assert_eq(calls, [R.OWNER_WORLD] as Array[StringName])
	calls.clear()
	assert_false(router.route(_key(KEY_F9)), "a key nobody reads is left alone")
	assert_true(calls.is_empty())
	# A modal: nothing below it sees the event, in either phase, and the event is not marked handled.
	var modal := Control.new()
	Overlay.push_modal(modal)
	assert_false(router.route(_key(KEY_PERIOD)))
	assert_false(router.route(_click(MOUSE_BUTTON_LEFT), R.Phase.UNHANDLED))
	assert_true(calls.is_empty(), "the modal's keys only")
	Overlay.pop_modal(modal)
	modal.free()
	router.queue_free()
	await wait_frames(1)


func test_the_keyboard_owner_returns_to_the_world_when_its_window_closes() -> void:
	var stage := Control.new()
	stage.size = Vector2(960, 540)
	tree.root.add_child(stage)
	var router := InputRouter.new()
	tree.root.add_child(router)
	var window := DungeonWindow.new()
	stage.add_child(window)
	await wait_frames(1)
	window.open()
	var seen: Array = []
	router.keyboard_owner_changed.connect(func(w: DungeonWindow) -> void: seen.append(w))
	router.set_keyboard_owner(window)
	assert_eq(router.keyboard_owner(), window)
	window.close()
	assert_null(router.keyboard_owner(), "closing the window gives the keys back")
	assert_eq(seen.size(), 2)
	router.set_keyboard_owner(window)
	window.queue_free()
	await wait_frames(1)
	assert_null(router.keyboard_owner(), "a freed window gives the keys back")
	router.queue_free()
	stage.queue_free()
	await wait_frames(1)
