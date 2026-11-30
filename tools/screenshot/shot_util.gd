extends RefCounted
## Static helpers of the screenshot tool (tools/screenshot.tscn, M17): real input events and bounded waits.
##
## Why it exists: the captures must go through the game's own input path (Input.parse_input_event: press, a frame,
## release), and a capture tool must never hang, so every wait here is bounded by a real-time limit and reports
## whether its condition came true. Mouse events take canvas positions and are converted to window pixels with the
## root window's final transform, because the OS delivers mouse events in window pixels and the window scales them
## down to the canvas. In a windowed run the hovered-cell polling of the world reads the OS pointer (which stays
## outside the off-screen window), so world hovers are driven through the play module's APIs instead (ShotDungeon).


## Waits [param count] process frames.
static func frames(tree: SceneTree, count: int = 1) -> void:
	for _i in count:
		await tree.process_frame


## Waits [param seconds] of real time (frame by frame).
static func seconds(tree: SceneTree, seconds_to_wait: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds_to_wait * 1000.0)
	while Time.get_ticks_msec() < end:
		await tree.process_frame


## Waits until [param condition] returns true, at most [param timeout] seconds of real time; returns whether it did.
static func until(tree: SceneTree, condition: Callable, timeout: float = 5.0) -> bool:
	var end := Time.get_ticks_msec() + int(timeout * 1000.0)
	while Time.get_ticks_msec() < end:
		if bool(condition.call()):
			return true
		await tree.process_frame
	return bool(condition.call())


## Waits until the UI clock (UiMotion.now) is just past the start of a [param period]-second cycle, so the blinks and
## pulses of the UI (UiMotion.blink / pulse: periods 0.25, 0.5 and 1.0 s divide 1.0) are captured in the same phase
## on every run. At most one period and a little more.
static func blink_phase(tree: SceneTree, period: float = 1.0) -> void:
	if period <= 0.0:
		return
	var end := Time.get_ticks_msec() + int((period + 0.3) * 1000.0)
	while Time.get_ticks_msec() < end:
		var phase := fmod(UiMotion.now(), period)
		if phase >= 0.010 and phase <= 0.045:
			return
		await tree.process_frame


## The first key event bound to [param action] in the live InputMap (a copy), or null.
static func action_key(action: StringName) -> InputEventKey:
	if not InputMap.has_action(action):
		return null
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			return (event as InputEventKey).duplicate() as InputEventKey
	return null


## A key event for [param keycode] (as the logical and the physical key) with modifiers.
static func key_event(keycode: Key, pressed: bool, shift: bool = false, ctrl: bool = false,
		alt: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	event.alt_pressed = alt
	return event


## Presses and releases the first key of [param action] through Input.parse_input_event (a frame between, a frame
## after); false when the action has no key.
static func press_action(tree: SceneTree, action: StringName) -> bool:
	var event := action_key(action)
	if event == null:
		return false
	await press_event(tree, event)
	return true


## Presses and releases [param keycode] with modifiers through Input.parse_input_event.
static func tap_key(tree: SceneTree, keycode: Key, shift: bool = false, ctrl: bool = false) -> void:
	await press_event(tree, key_event(keycode, true, shift, ctrl))


## Sends [param event] pressed, waits a frame, sends it released and waits a frame. The logical keycode is filled from
## the physical one when the binding has none (a real key event carries both).
static func press_event(tree: SceneTree, event: InputEventKey) -> void:
	var down := event.duplicate() as InputEventKey
	if down.keycode == KEY_NONE and down.physical_keycode != KEY_NONE:
		down.keycode = DisplayServer.keyboard_get_keycode_from_physical(down.physical_keycode)
	down.pressed = true
	down.echo = false
	Input.parse_input_event(down)
	await frames(tree, 1)
	var up := down.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await frames(tree, 1)


## Holds or releases a modifier [param keycode] (KEY_SHIFT, KEY_CTRL) through Input.parse_input_event.
static func hold_key(tree: SceneTree, keycode: Key, down: bool) -> void:
	var event := key_event(keycode, down, keycode == KEY_SHIFT and down, keycode == KEY_CTRL and down)
	Input.parse_input_event(event)
	await frames(tree, 1)


## Types [param text] as key presses with their unicode (a focused LineEdit inserts them).
static func type_text(tree: SceneTree, text: String) -> void:
	for i in text.length():
		var character := text.substr(i, 1)
		var code := OS.find_keycode_from_string(character.to_upper())
		var down := key_event(code, true, character != character.to_lower())
		down.unicode = character.unicode_at(0)
		Input.parse_input_event(down)
		await frames(tree, 1)
		var up := down.duplicate() as InputEventKey
		up.pressed = false
		Input.parse_input_event(up)
		await frames(tree, 1)


## The window position (physical pixels) of the canvas point [param canvas_pos].
static func to_window(tree: SceneTree, canvas_pos: Vector2) -> Vector2:
	return tree.root.get_final_transform() * canvas_pos


## Moves the mouse to [param canvas_pos] through Input.parse_input_event (one motion event), then waits two frames.
static func mouse_move(tree: SceneTree, canvas_pos: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	var spot := to_window(tree, canvas_pos)
	event.position = spot
	event.global_position = spot
	event.relative = Vector2(1, 1)
	Input.parse_input_event(event)
	await frames(tree, 2)


## Moves the mouse to [param canvas_pos] in two steps (from 6 px away), so controls see a real entry and the 4-px
## handoffs of targeting and look mode are passed.
static func mouse_glide(tree: SceneTree, canvas_pos: Vector2) -> void:
	await mouse_move(tree, canvas_pos + Vector2(-6, -6))
	await mouse_move(tree, canvas_pos)


## Clicks [param button] at [param canvas_pos] (a motion, the press, a frame, the release).
static func click(tree: SceneTree, canvas_pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await mouse_move(tree, canvas_pos)
	var spot := to_window(tree, canvas_pos)
	var down := InputEventMouseButton.new()
	down.button_index = button
	down.position = spot
	down.global_position = spot
	down.pressed = true
	down.button_mask = MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT
	Input.parse_input_event(down)
	await frames(tree, 1)
	var up := down.duplicate() as InputEventMouseButton
	up.pressed = false
	up.button_mask = 0
	Input.parse_input_event(up)
	await frames(tree, 2)


## The centre of [param control]'s rectangle on the canvas.
static func centre_of(control: Control) -> Vector2:
	var rect := control.get_global_rect()
	return (rect.position + rect.size / 2.0).floor()


## Stops the caret blinking of every LineEdit and TextEdit under [param root] (a capture must not depend on the
## caret's phase; the caret stays drawn while the field has the focus).
static func steady_carets(root: Node) -> void:
	if root == null:
		return
	for node: Node in root.find_children("*", "LineEdit", true, false):
		(node as LineEdit).caret_blink = false
	for node: Node in root.find_children("*", "TextEdit", true, false):
		(node as TextEdit).caret_blink = false
