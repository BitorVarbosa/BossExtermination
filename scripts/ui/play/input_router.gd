class_name InputRouter
extends Node
## The one input router (ARCHITECTURE §10.2, §16; DECISIONS U3; UI_DESIGN 6.1, 6.3, 6.7): handlers register at the
## priorities of the 6.7 table (the Overlay's modal, menu and drag first, then targeting, look, the movers, the buffer,
## the focused window and the world) and each event is consumed once. It owns the keyboard owner between the world and
## one window, passes only the borrowed keys to that window, and gives every module the exact modifier matching of 6.3.
##
## Why a decision function: the 6.7 table is the contract every module relies on (Esc and a right click do exactly one
## thing; digits cast even while a window has the keyboard; Ctrl+digits assign), so it lives in one pure static
## function, [method decide], that maps the current state and an event to the one owner that takes it. [method route]
## asks the Overlay first (UI_DESIGN 6.7 states 1-3, M4's handle_input / owns_input contract), then [method decide],
## then calls the owner's registered handler, and marks the event handled; the modules' handlers only act, they never
## decide whether an event is theirs. Keys and the presses that must beat the GUI (a right click cancels targeting, any
## click stops a mover) are routed in [method _input]; clicks on the map in [method _unhandled_input], after the HUD and
## the windows took theirs. The node sits last in dungeon.tscn so its _input runs before the other scene nodes'.

## Proposed: The keyboard went to [param window] (null: the world).
signal keyboard_owner_changed(window: DungeonWindow)

## Proposed: INPUT: _input, before the GUI (the keys of the high-priority states); UNHANDLED: _unhandled_input, after
## the GUI consumed its clicks (the world, clicks on the map).
enum Phase { INPUT, UNHANDLED }

## Proposed: States 1-3: the modal, the context menu, the drag (Overlay.handle_input).
const PRIORITY_OVERLAY := 1000

## Proposed: State 4: targeting.
const PRIORITY_TARGETING := 600

## Proposed: State 5: look mode.
const PRIORITY_LOOK := 500

## Addition: the direction prompt of an ambiguous e (UI_DESIGN 4.19): above the movers and the focused window, so a
## direction key chooses even while a window has the keyboard.
const PRIORITY_PROMPT := 450

## Proposed: State 6: travel, run or rest.
const PRIORITY_MOVER := 400

## Proposed: State 7: a buffered command (Esc clears it).
const PRIORITY_BUFFER := 300

## Proposed: State 8: the window with the keyboard (borrowed keys).
const PRIORITY_WINDOW := 200

## Proposed: State 9: the world.
const PRIORITY_WORLD := 100

## Proposed: The actions a focused window receives (6.1); the Stats tab also takes - and =, and Tab and Esc stay the
## router's.
const BORROWED_ACTIONS: Array[StringName] = [&"move_n", &"move_ne", &"move_e", &"move_se", &"move_s", &"move_sw", &"move_w", &"move_nw", &"confirm", &"item_menu", &"slot_drop", &"slot_split", &"list_sort", &"assign_1", &"assign_2", &"assign_3", &"assign_4", &"assign_5", &"assign_6", &"assign_7", &"assign_8", &"assign_9", &"step_back", &"next_tab", &"prev_tab", &"prev_member", &"next_member"]

## Addition: the owners [method decide] returns (the 6.7 states 4-9 and the direction prompt); [constant OWNER_NONE]
## leaves the event to the GUI and to nobody else.
const OWNER_NONE := &""
const OWNER_TARGETING := &"targeting"
const OWNER_LOOK := &"look"
const OWNER_PROMPT := &"prompt"
const OWNER_MOVER := &"mover"
const OWNER_BUFFER := &"buffer"
const OWNER_WINDOW := &"window"
const OWNER_WORLD := &"world"

## Addition: the priority of each owner.
const OWNER_PRIORITY := {
	OWNER_TARGETING: PRIORITY_TARGETING,
	OWNER_LOOK: PRIORITY_LOOK,
	OWNER_PROMPT: PRIORITY_PROMPT,
	OWNER_MOVER: PRIORITY_MOVER,
	OWNER_BUFFER: PRIORITY_BUFFER,
	OWNER_WINDOW: PRIORITY_WINDOW,
	OWNER_WORLD: PRIORITY_WORLD,
}

## Addition: the eight movement actions, matched ignoring modifiers (6.3), with their Dir8 vectors (y-down, T2).
const MOVE_ACTIONS := {
	&"move_n": Vector2i(0, -1),
	&"move_ne": Vector2i(1, -1),
	&"move_e": Vector2i(1, 0),
	&"move_se": Vector2i(1, 1),
	&"move_s": Vector2i(0, 1),
	&"move_sw": Vector2i(-1, 1),
	&"move_w": Vector2i(-1, 0),
	&"move_nw": Vector2i(-1, -1),
}

## Addition: the actions the world reads (UI_DESIGN 6.2, 6.3 "world" context), besides the movement actions.
## [code]item_menu[/code] (Shift+Enter, Menu) opens the hotbar menu while the world has the keyboard (wave 5, U1); a
## focused window borrows it first (BORROWED_ACTIONS: its cursor's item menu).
const WORLD_ACTIONS: Array[StringName] = [&"wait", &"rest", &"interact", &"pick_up", &"descend", &"leave", &"look",
	&"inspect", &"quaff", &"read", &"apply", &"wear", &"take_off", &"drop", &"hotbar_1", &"hotbar_2", &"hotbar_3",
	&"hotbar_4", &"hotbar_5", &"hotbar_6", &"hotbar_7", &"hotbar_8", &"hotbar_9", &"assign_1", &"assign_2", &"assign_3",
	&"assign_4", &"assign_5", &"assign_6", &"assign_7", &"assign_8", &"assign_9", &"cycle_target", &"cycle_target_back",
	&"toggle_bag", &"toggle_character", &"toggle_skills", &"toggle_map", &"toggle_messages", &"toggle_help",
	&"toggle_danger", &"cancel", &"fullscreen", &"item_menu", &"orders", &"member_1", &"member_2", &"member_3",
	&"wait_party", &"toggle_sneak", &"tame"]

## Addition: the keys look mode reads (UI_DESIGN 6.4, 7.12); the other keys go on to the world.
const LOOK_ACTIONS: Array[StringName] = [&"cycle_target", &"cycle_target_back", &"inspect", &"confirm", &"cancel",
	&"look"]

## Addition: the keys the direction prompt reads besides the movement actions (4.19: . or Numpad 5 is the hero's own
## cell, Esc cancels, e again cancels).
const PROMPT_ACTIONS: Array[StringName] = [&"wait", &"cancel", &"interact"]

## Addition: the raw keys a focused window also receives (the Stats tab's - and =, UI_DESIGN 6.1).
const BORROWED_KEYS: Array[Key] = [KEY_MINUS, KEY_EQUAL, KEY_KP_SUBTRACT, KEY_KP_ADD]

var _ctx: DungeonContext = null
# name -> {"priority": int, "handler": Callable, "phase": Phase, "order": int}
var _handlers: Dictionary = {}
var _order: int = 0
var _keyboard_owner: DungeonWindow = null
var _owner_closed_hook: Callable = Callable()
## Addition: when valid, [method route] reads the state from it instead of the context (tests).
var state_source: Callable = Callable()


## Proposed: Binds the router and registers the Overlay at PRIORITY_OVERLAY.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	register(&"window", PRIORITY_WINDOW, _handle_window, Phase.INPUT)


## Proposed: Registers [param handler] (func(event: InputEvent) -> bool, true = consumed) under [param handler_name] at
## [param priority]. The handler receives the events [method decide] gives its priority, in either phase ([param
## phase] documents where its events mostly come from); registering a name again replaces it.
func register(handler_name: StringName, priority: int, handler: Callable, phase: Phase = Phase.INPUT) -> void:
	_order += 1
	_handlers[handler_name] = {"priority": priority, "handler": handler, "phase": phase, "order": _order}


## Proposed: Removes a handler.
func unregister(handler_name: StringName) -> void:
	_handlers.erase(handler_name)


## Addition: whether a handler is registered under [param handler_name].
func has_handler(handler_name: StringName) -> bool:
	return _handlers.has(handler_name)


## Proposed: Offers [param event] to the handlers of [param phase] from the highest priority down; true when one
## consumed it (the router then marks it handled).
##
## The Overlay comes first in INPUT (M4's contract): true marks the event handled; false while it owns the input (a
## modal or a drag) stops the routing without marking the event, so Godot's GUI focus delivers it to the modal; and
## nothing below a modal sees an UNHANDLED event either. Then [method decide] picks the owner and its handler acts.
## Mouse motion is offered but never consumed; a mouse press consumed in INPUT hides the tooltips (the Overlay, an
## autoload, would see it last); a press on the bare map gives the keyboard back to the world (6.1).
func route(event: InputEvent, phase: Phase = Phase.INPUT) -> bool:
	if event == null:
		return false
	if phase == Phase.INPUT:
		if Overlay.handle_input(event):
			if _is_press(event):
				Overlay.hide_all_tooltips()
			return true
		if Overlay.owns_input():
			return false
	elif Overlay.owns_input():
		return false
	if not _accepts_input():
		return false
	var state := current_state()
	var chosen := decide(state, event, phase)
	# Hold-to-walk is not a state-6 mover (6.9): a command pressed while the walk key is down stops the walk first, then
	# reaches its own owner, so key roll-over never drops it (6.8 "never dropped") and the walk's next step never races
	# the new command at the replay's end.
	if chosen != OWNER_MOVER and _is_walking(state) and _interrupts_walk(event, chosen):
		_stop_walk()
	if chosen == OWNER_NONE:
		return false
	if phase == Phase.UNHANDLED and _is_press(event) and _keyboard_owner != null:
		set_keyboard_owner(null)
	var handled := _dispatch(chosen, event)
	if event is InputEventMouseMotion:
		return false
	if handled and phase == Phase.INPUT and _is_press(event):
		Overlay.hide_all_tooltips()
	return handled


## Addition: the 6.7 table as a pure function: the owner ([constant OWNER_TARGETING] ... [constant OWNER_WORLD], or
## [constant OWNER_NONE]) of [param event] in [param phase] when [param state] holds (bools [code]targeting[/code],
## [code]prompt[/code], [code]look[/code], [code]mover[/code], [code]walking[/code], [code]buffered[/code],
## [code]window[/code], the StringName [code]mover_mode[/code] and the hold-to-walk key's [code]walk_action[/code];
## missing keys are false). The Overlay's states 1-3 come before it in [method route]. Every key and every press has
## exactly one owner, so Esc and a right click are consumed exactly once. Hold-to-walk ([code]walking[/code], or a
## [code]mover[/code] whose [code]mover_mode[/code] is Travel.MODE_WALK) is not a state-6 mover: it owns only its key's
## repeats and release, and every other event is decided as if no mover ran ([method route] stops the walk first).
static func decide(state: Dictionary, event: InputEvent, phase: Phase = Phase.INPUT) -> StringName:
	if event is InputEventKey:
		if phase != Phase.INPUT:
			return OWNER_NONE
		return _decide_key(state, event as InputEventKey)
	if event is InputEventMouseButton:
		return _decide_button(state, event as InputEventMouseButton, phase)
	if event is InputEventMouseMotion:
		if phase != Phase.UNHANDLED:
			return OWNER_NONE
		if bool(state.get("targeting", false)):
			return OWNER_TARGETING
		if bool(state.get("look", false)):
			return OWNER_LOOK
	return OWNER_NONE


## Addition: the live state [method decide] reads: targeting, the direction prompt, look, the mover (travel, run or
## rest) or the hold-to-walk ([code]walking[/code], with its held key), the buffered command and the keyboard owner. A
## window hidden for targeting (GameWindow.is_suspended) never has the keyboard: borrowed keys would act on a window
## the player cannot see (6.1: the keyboard returns to the world when targeting starts).
func current_state() -> Dictionary:
	if state_source.is_valid():
		var given: Variant = state_source.call()
		if given is Dictionary:
			return given
	var owner_window := keyboard_owner()
	var state := {"window": owner_window != null and not owner_window.is_suspended()}
	if _ctx == null:
		return state
	state["targeting"] = _ctx.targeting != null and _ctx.targeting.is_active()
	state["prompt"] = _ctx.world_input != null and _ctx.world_input.is_prompting_direction()
	state["look"] = _ctx.look != null and _ctx.look.is_active()
	if _ctx.travel != null and _ctx.travel.is_active():
		var mover_mode := _ctx.travel.mode()
		state["mover_mode"] = mover_mode
		state["walk_action"] = _ctx.travel.walk_action()
		if mover_mode == Travel.MODE_WALK:
			state["walking"] = true
		else:
			state["mover"] = true
	state["buffered"] = _ctx.input != null and _ctx.input.has_buffered()
	return state


## Proposed: The window with the keyboard, or null (the world).
func keyboard_owner() -> DungeonWindow:
	if _keyboard_owner != null and not is_instance_valid(_keyboard_owner):
		_keyboard_owner = null
	return _keyboard_owner


## Proposed: Gives the keyboard to [param window] (null: the world) and updates the windows' focused look (4.7). A
## window that closes or leaves the tree gives the keyboard back to the world. A window that takes the keyboard ends
## look mode first (6.1: the focused window shows it has the arrow keys, so look mode must not keep them).
func set_keyboard_owner(window: DungeonWindow) -> void:
	var previous := keyboard_owner()
	if window != null and not is_instance_valid(window):
		window = null
	if window != null and _ctx != null and _ctx.look != null and _ctx.look.is_active():
		_ctx.look.end_look()
	if window == previous:
		return
	if previous != null:
		_unwatch_owner(previous)
		previous.set_keyboard_focused(false)
	_keyboard_owner = window
	if window != null:
		window.set_keyboard_focused(true)
		_watch_owner(window)
	keyboard_owner_changed.emit(window)


## Proposed: Tab: the next open window in WindowManager.open_windows() order, then the world (6.1).
func cycle_keyboard_owner(backwards: bool = false) -> void:
	var order: Array[DungeonWindow] = []
	if _ctx != null and _ctx.windows != null:
		for window: DungeonWindow in _ctx.windows.open_windows():
			if window != null and is_instance_valid(window):
				order.append(window)
	var current := keyboard_owner()
	var index := order.find(current) if current != null else -1
	var next_index := 0
	if index < 0:
		next_index = order.size() - 1 if backwards else 0
	else:
		next_index = index - 1 if backwards else index + 1
	if next_index < 0 or next_index >= order.size():
		set_keyboard_owner(null)
	else:
		set_keyboard_owner(order[next_index])


## Proposed: The matching rule of 6.3: move_* ignore modifiers, every other action matches exactly (Shift+R is never r,
## Ctrl+1 never casts); key echoes are refused.
static func matches(event: InputEvent, action: StringName) -> bool:
	if event == null or not InputMap.has_action(action) or event.is_echo():
		return false
	return event.is_action_pressed(action, false, not MOVE_ACTIONS.has(action))


## Proposed: The Dir8 vector of a pressed move_* action; Vector2i.ZERO for any other event. Key repeats count (a
## window's cursor keys repeat, 6.3); the world refuses them with [method matches].
static func direction_of(event: InputEvent) -> Vector2i:
	if event == null or not event.is_pressed():
		return Vector2i.ZERO
	for action: StringName in MOVE_ACTIONS:
		if InputMap.has_action(action) and event.is_action_pressed(action, true, false):
			return MOVE_ACTIONS[action]
	return Vector2i.ZERO


## Addition: the move_* action [param event] presses (key repeats included), or &"".
static func move_action_of(event: InputEvent) -> StringName:
	if event == null or not event.is_pressed():
		return &""
	for action: StringName in MOVE_ACTIONS:
		if InputMap.has_action(action) and event.is_action_pressed(action, true, false):
			return action
	return &""


## Proposed: Whether a focused window receives [param event] (BORROWED_ACTIONS): the movement actions (repeats
## included: the window cursor), the other borrowed actions exactly, and the Stats tab's - and = keys.
static func is_borrowed(event: InputEvent) -> bool:
	if event == null or not event.is_pressed():
		return false
	if event is InputEventKey:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		if BORROWED_KEYS.has(code) and not (key.shift_pressed or key.ctrl_pressed or key.alt_pressed
				or key.meta_pressed):
			return true
	for action: StringName in BORROWED_ACTIONS:
		if not InputMap.has_action(action):
			continue
		if MOVE_ACTIONS.has(action):
			if event.is_action_pressed(action, true, false):
				return true
		elif not event.is_echo() and event.is_action_pressed(action, false, true):
			return true
	return false


## Addition: whether [param event] is a key press the world reads (UI_DESIGN 6.2): a movement key (with or without
## Shift or Ctrl) or one of [constant WORLD_ACTIONS], never a repeat.
static func is_world_key(event: InputEvent) -> bool:
	if event == null or event.is_echo() or not event.is_pressed():
		return false
	if direction_of(event) != Vector2i.ZERO:
		return true
	for action: StringName in WORLD_ACTIONS:
		if matches(event, action):
			return true
	return false


func _input(event: InputEvent) -> void:
	if route(event, Phase.INPUT):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if route(event, Phase.UNHANDLED):
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if _keyboard_owner != null and is_instance_valid(_keyboard_owner):
		_unwatch_owner(_keyboard_owner)
	_keyboard_owner = null


# --- The table ------------------------------------------------------------------------------------------------------


static func _decide_key(state: Dictionary, key: InputEventKey) -> StringName:
	var pressed := key.pressed
	# The fullscreen toggle and the help work in every state below the modals (6.3: "everywhere"); a modal opening
	# ends targeting, look and the movers by itself.
	if pressed and (matches(key, &"fullscreen") or matches(key, &"toggle_help")):
		return OWNER_WORLD
	if bool(state.get("targeting", false)):
		# State 4: aim keys, Tab, confirm, digits, Backspace; the wait keys and the window keys are consumed with no
		# effect (7.7, O5). Releases belong to nobody.
		return OWNER_TARGETING if pressed else OWNER_NONE
	# State 5, then the direction prompt of 4.19 (6.7: it sits between look mode and the movers). WorldInput and
	# LookMode keep the two from coexisting; the order holds the table if they ever do.
	if pressed and bool(state.get("look", false)) and _is_look_key(key):
		return OWNER_LOOK
	if pressed and bool(state.get("prompt", false)) and _is_prompt_key(key):
		return OWNER_PROMPT
	var walk_action: StringName = state.get("walk_action", &"")
	var held_walk_key := walk_action != &"" and InputMap.has_action(walk_action)
	if _is_walking(state):
		# Hold-to-walk (6.9) owns only its own key's repeats and release; every other key keeps its meaning below.
		if held_walk_key:
			if pressed and key.echo and key.is_action_pressed(walk_action, true, false):
				return OWNER_MOVER
			if not pressed and key.is_action_released(walk_action, false):
				return OWNER_MOVER
	elif bool(state.get("mover", false)):
		# State 6 (travel, run, rest): any key stops the mover and is consumed.
		if pressed:
			return OWNER_MOVER
		if held_walk_key and key.is_action_released(walk_action, false):
			return OWNER_MOVER
		return OWNER_NONE
	if not pressed:
		return OWNER_NONE
	if bool(state.get("buffered", false)) and matches(key, &"cancel"):
		return OWNER_BUFFER
	if bool(state.get("window", false)):
		if matches(key, &"cancel") or matches(key, &"cycle_target") or matches(key, &"cycle_target_back"):
			return OWNER_WINDOW
		if is_borrowed(key):
			return OWNER_WINDOW
	if is_world_key(key):
		return OWNER_WORLD
	return OWNER_NONE


static func _decide_button(state: Dictionary, button: InputEventMouseButton, phase: Phase) -> StringName:
	if not button.pressed:
		return OWNER_NONE
	var index := button.button_index
	var wheel := index == MOUSE_BUTTON_WHEEL_UP or index == MOUSE_BUTTON_WHEEL_DOWN \
			or index == MOUSE_BUTTON_WHEEL_LEFT or index == MOUSE_BUTTON_WHEEL_RIGHT
	var targeting := bool(state.get("targeting", false))
	if phase == Phase.INPUT:
		if wheel:
			return OWNER_NONE
		# A right press cancels targeting wherever it is (it never also opens a menu, 6.7 state 4).
		if targeting:
			return OWNER_TARGETING if index == MOUSE_BUTTON_RIGHT else OWNER_NONE
		# Any click stops a mover, even over the HUD (state 6); a double-click's second press is swallowed with it.
		# Hold-to-walk is no state-6 mover: route() stops it and the click goes on to the GUI or the map.
		if bool(state.get("mover", false)) and not _is_walking(state) \
				and index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			return OWNER_MOVER
		return OWNER_NONE
	# UNHANDLED: a press on the bare map (the GUI took the presses on the HUD and the windows).
	if targeting:
		if index == MOUSE_BUTTON_LEFT or index == MOUSE_BUTTON_WHEEL_UP or index == MOUSE_BUTTON_WHEEL_DOWN:
			return OWNER_TARGETING
		return OWNER_NONE
	if wheel or index == MOUSE_BUTTON_MIDDLE:
		return OWNER_NONE
	if index != MOUSE_BUTTON_LEFT and index != MOUSE_BUTTON_RIGHT:
		return OWNER_NONE
	if bool(state.get("look", false)):
		return OWNER_LOOK
	return OWNER_WORLD


static func _is_prompt_key(key: InputEventKey) -> bool:
	if key.echo:
		return false
	if direction_of(key) != Vector2i.ZERO:
		return true
	for action: StringName in PROMPT_ACTIONS:
		if matches(key, action):
			return true
	return false


static func _is_look_key(key: InputEventKey) -> bool:
	if key.echo:
		return false
	if direction_of(key) != Vector2i.ZERO:
		return true
	for action: StringName in LOOK_ACTIONS:
		if matches(key, action):
			return true
	return false


# Hold-to-walk runs: "walking", or a mover whose mode is the walk (a state built by hand).
static func _is_walking(state: Dictionary) -> bool:
	if bool(state.get("walking", false)):
		return true
	return bool(state.get("mover", false)) and StringName(state.get("mover_mode", &"")) == Travel.MODE_WALK


# Whether [param event], decided for [param chosen], is a new command that ends a hold-to-walk: a mouse press (on the
# HUD, a window or the map), or a key press that some owner takes (a modifier alone or an unbound key does not).
static func _interrupts_walk(event: InputEvent, chosen: StringName) -> bool:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		return button.pressed and button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
	if event is InputEventKey:
		return event.is_pressed() and not event.is_echo() and chosen != OWNER_NONE
	return false


func _stop_walk() -> void:
	if _ctx != null and _ctx.travel != null and _ctx.travel.mode() == Travel.MODE_WALK:
		_ctx.travel.stop()


# --- Dispatch -------------------------------------------------------------------------------------------------------


func _dispatch(owner_name: StringName, event: InputEvent) -> bool:
	var priority: int = OWNER_PRIORITY.get(owner_name, -1)
	var chosen: Dictionary = {}
	for entry: Dictionary in _handlers.values():
		if int(entry["priority"]) != priority:
			continue
		if chosen.is_empty() or int(entry["order"]) < int(chosen["order"]):
			chosen = entry
	if chosen.is_empty():
		return false
	var handler: Callable = chosen["handler"]
	if not handler.is_valid():
		return false
	handler.call(event)
	return true


func _accepts_input() -> bool:
	if state_source.is_valid():
		return true
	return _ctx != null and _ctx.is_active()


# State 8: Esc closes the focused window (the keyboard returns to the world), Tab and Shift+Tab move the keyboard on,
# and the borrowed keys go to the window.
func _handle_window(event: InputEvent) -> bool:
	var window := keyboard_owner()
	if window == null:
		return false
	if matches(event, &"cancel"):
		set_keyboard_owner(null)
		window.close()
		return true
	# Tab and Shift+Tab: a window may claim them first (Inspect cycles its hostile, 4.13); else the keyboard moves on.
	if matches(event, &"cycle_target") or matches(event, &"cycle_target_back"):
		if window.handle_input(event):
			return true
		cycle_keyboard_owner(matches(event, &"cycle_target_back"))
		return true
	window.handle_input(event)
	return true


func _watch_owner(window: DungeonWindow) -> void:
	_owner_closed_hook = _on_owner_gone.bind(window)
	if not window.closed.is_connected(_owner_closed_hook):
		window.closed.connect(_owner_closed_hook)
	if not window.tree_exiting.is_connected(_owner_closed_hook):
		window.tree_exiting.connect(_owner_closed_hook)


func _unwatch_owner(window: DungeonWindow) -> void:
	if not _owner_closed_hook.is_valid() or not is_instance_valid(window):
		return
	if window.closed.is_connected(_owner_closed_hook):
		window.closed.disconnect(_owner_closed_hook)
	if window.tree_exiting.is_connected(_owner_closed_hook):
		window.tree_exiting.disconnect(_owner_closed_hook)
	_owner_closed_hook = Callable()


func _on_owner_gone(window: DungeonWindow) -> void:
	if window == _keyboard_owner:
		set_keyboard_owner(null)


static func _is_press(event: InputEvent) -> bool:
	return event is InputEventMouseButton and (event as InputEventMouseButton).pressed
