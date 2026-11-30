class_name InputCatalog
extends RefCounted
## The rebindable actions as the Controls tab and the Help overlay list them (UI_DESIGN 4.6 Controls, 4.24, 6.3,
## 6.10; DECISIONS U1): the groups in order, each action's human name, the contexts it is read in (a key may be bound
## once per context: World, Targeting and look, Windows), the reserved keys (Esc, F1), the vi-keys column of the move
## actions, and the pure conflict rule, so both screens, the settings tests and the help agree. Key events are built
## the way the project binds its defaults (by physical keycode, tools/dev/write_project_input.gd). Never instantiated.

## Context bit: the world (movement, actions, verbs, hotbar, window keys).
const CONTEXT_WORLD := 1
## Context bit: targeting and look mode (aim, cycle, confirm, step back).
const CONTEXT_TARGETING := 2
## Context bit: a focused window (the movement actions as its cursor, plus the list actions).
const CONTEXT_WINDOWS := 4
## Every context ("everywhere" in UI_DESIGN 6.3).
const CONTEXT_ALL := 7
## Key cells per action (UI_DESIGN 4.6: KEY 1, KEY 2, KEY 3).
const MAX_KEYS := 3
## The vi-keys column (UI_DESIGN 4.6: the checkbox fills or clears KEY 3 of the eight move actions).
const VI_COLUMN := 2

## The groups of the Controls tab and the Help overlay's KEYS tab, in order: {id, title, actions}.
const GROUPS: Array[Dictionary] = [
	{"id": &"movement", "title": "Movement",
		"actions": [&"move_n", &"move_ne", &"move_e", &"move_se", &"move_s", &"move_sw", &"move_w", &"move_nw"]},
	{"id": &"actions", "title": "Actions",
		"actions": [&"wait", &"rest", &"interact", &"pick_up", &"travel_flag", &"toggle_danger"]},
	{"id": &"items", "title": "Items",
		"actions": [&"quaff", &"read", &"wear", &"take_off", &"drop"]},
	{"id": &"hotbar", "title": "Hotbar",
		"actions": [&"hotbar_1", &"hotbar_2", &"hotbar_3", &"hotbar_4", &"hotbar_5", &"hotbar_6", &"hotbar_7",
				&"hotbar_8", &"hotbar_9", &"assign_1", &"assign_2", &"assign_3", &"assign_4", &"assign_5",
				&"assign_6", &"assign_7", &"assign_8", &"assign_9"]},
	{"id": &"targeting", "title": "Targeting and look",
		"actions": [&"look", &"inspect", &"cycle_target", &"cycle_target_back", &"confirm", &"step_back"]},
	{"id": &"windows", "title": "Windows",
		"actions": [&"toggle_bag", &"toggle_character", &"toggle_skills", &"toggle_quests", &"toggle_map",
				&"toggle_messages", &"toggle_help", &"next_tab", &"prev_tab", &"item_menu", &"slot_drop", &"slot_split",
				&"list_sort", &"fullscreen"]},
	# BE phase A3 removed the Party group (orders, members, wait for the party, tame) and Sneak. BE phase C5 (GDD §4.7):
	# DD's descend and leave keys went with the floors, apply (wands) is unbound; the flag's travel (>) and the Quest
	# log (L) are BE's. An action the InputMap does not define yet is left out (all_actions).
]

## Human names (sentence case, DECISIONS C4).
const NAMES := {
	&"move_n": "Move north", &"move_ne": "Move north-east", &"move_e": "Move east", &"move_se": "Move south-east",
	&"move_s": "Move south", &"move_sw": "Move south-west", &"move_w": "Move west", &"move_nw": "Move north-west",
	&"wait": "Wait a turn", &"rest": "Rest until full", &"interact": "Interact", &"pick_up": "Pick up",
	&"descend": "Go down the stairs", &"leave": "Leave by the exit door", &"toggle_danger": "Danger map",
	&"quaff": "Drink or eat", &"read": "Read", &"apply": "Apply a wand", &"wear": "Wear or wield",
	&"take_off": "Take off", &"drop": "Drop",
	&"hotbar_1": "Cast hotbar slot 1", &"hotbar_2": "Cast hotbar slot 2", &"hotbar_3": "Cast hotbar slot 3",
	&"hotbar_4": "Cast hotbar slot 4", &"hotbar_5": "Cast hotbar slot 5", &"hotbar_6": "Cast hotbar slot 6",
	&"hotbar_7": "Cast hotbar slot 7", &"hotbar_8": "Cast hotbar slot 8", &"hotbar_9": "Cast hotbar slot 9",
	&"assign_1": "Put on hotbar slot 1", &"assign_2": "Put on hotbar slot 2", &"assign_3": "Put on hotbar slot 3",
	&"assign_4": "Put on hotbar slot 4", &"assign_5": "Put on hotbar slot 5", &"assign_6": "Put on hotbar slot 6",
	&"assign_7": "Put on hotbar slot 7", &"assign_8": "Put on hotbar slot 8", &"assign_9": "Put on hotbar slot 9",
	&"look": "Look", &"inspect": "Inspect", &"cycle_target": "Next target", &"cycle_target_back": "Previous target",
	&"confirm": "Confirm", &"step_back": "Step back",
	&"toggle_bag": "Bag", &"toggle_character": "Stats", &"toggle_skills": "Skills", &"toggle_map": "Map",
	&"toggle_messages": "Messages", &"toggle_help": "Help", &"next_tab": "Next tab", &"prev_tab": "Previous tab",
	&"travel_flag": "Travel to the flag", &"toggle_quests": "Quest log",
	&"item_menu": "Item or hotbar menu", &"slot_drop": "Drop from a slot", &"slot_split": "Split a stack",
	&"list_sort": "Sort", &"fullscreen": "Fullscreen",
}

## The contexts each action is read in (UI_DESIGN 6.3's Context column; look counts as targeting, the map overlay and
## the Inspect window as the world and a window). item_menu is read in the world too, where it opens the hotbar menu
## (wave 5), so a world key bound to it is reported as a conflict.
const CONTEXTS := {
	&"move_n": CONTEXT_ALL, &"move_ne": CONTEXT_ALL, &"move_e": CONTEXT_ALL, &"move_se": CONTEXT_ALL,
	&"move_s": CONTEXT_ALL, &"move_sw": CONTEXT_ALL, &"move_w": CONTEXT_ALL, &"move_nw": CONTEXT_ALL,
	&"wait": CONTEXT_WORLD, &"rest": CONTEXT_WORLD, &"interact": CONTEXT_WORLD, &"pick_up": CONTEXT_WORLD,
	&"descend": CONTEXT_WORLD, &"leave": CONTEXT_WORLD, &"toggle_danger": CONTEXT_WORLD,
	&"quaff": CONTEXT_WORLD, &"read": CONTEXT_WORLD, &"apply": CONTEXT_WORLD, &"wear": CONTEXT_WORLD,
	&"take_off": CONTEXT_WORLD, &"drop": CONTEXT_WORLD,
	&"hotbar_1": CONTEXT_ALL, &"hotbar_2": CONTEXT_ALL, &"hotbar_3": CONTEXT_ALL, &"hotbar_4": CONTEXT_ALL,
	&"hotbar_5": CONTEXT_ALL, &"hotbar_6": CONTEXT_ALL, &"hotbar_7": CONTEXT_ALL, &"hotbar_8": CONTEXT_ALL,
	&"hotbar_9": CONTEXT_ALL,
	&"assign_1": CONTEXT_WORLD | CONTEXT_WINDOWS, &"assign_2": CONTEXT_WORLD | CONTEXT_WINDOWS,
	&"assign_3": CONTEXT_WORLD | CONTEXT_WINDOWS, &"assign_4": CONTEXT_WORLD | CONTEXT_WINDOWS,
	&"assign_5": CONTEXT_WORLD | CONTEXT_WINDOWS, &"assign_6": CONTEXT_WORLD | CONTEXT_WINDOWS,
	&"assign_7": CONTEXT_WORLD | CONTEXT_WINDOWS, &"assign_8": CONTEXT_WORLD | CONTEXT_WINDOWS,
	&"assign_9": CONTEXT_WORLD | CONTEXT_WINDOWS,
	&"look": CONTEXT_WORLD | CONTEXT_TARGETING, &"inspect": CONTEXT_ALL,
	&"cycle_target": CONTEXT_ALL, &"cycle_target_back": CONTEXT_ALL,
	&"confirm": CONTEXT_TARGETING | CONTEXT_WINDOWS, &"step_back": CONTEXT_TARGETING | CONTEXT_WINDOWS,
	&"toggle_bag": CONTEXT_WORLD | CONTEXT_WINDOWS, &"toggle_character": CONTEXT_WORLD | CONTEXT_WINDOWS,
	&"toggle_skills": CONTEXT_WORLD | CONTEXT_WINDOWS, &"toggle_map": CONTEXT_WORLD | CONTEXT_WINDOWS,
	&"toggle_messages": CONTEXT_WORLD | CONTEXT_WINDOWS, &"toggle_help": CONTEXT_ALL,
	&"next_tab": CONTEXT_WINDOWS, &"prev_tab": CONTEXT_WINDOWS, &"item_menu": CONTEXT_WORLD | CONTEXT_WINDOWS,
	&"slot_drop": CONTEXT_WINDOWS, &"slot_split": CONTEXT_WINDOWS, &"list_sort": CONTEXT_WINDOWS,
	&"fullscreen": CONTEXT_ALL,
	&"travel_flag": CONTEXT_WORLD, &"toggle_quests": CONTEXT_WORLD | CONTEXT_WINDOWS,
}

## The vi key of each move action (UI_DESIGN 4.6: h j k l y u b n).
const VI_KEYS := {
	&"move_n": KEY_K, &"move_ne": KEY_U, &"move_e": KEY_L, &"move_se": KEY_N,
	&"move_s": KEY_J, &"move_sw": KEY_B, &"move_w": KEY_H, &"move_nw": KEY_Y,
}

## Keys that can never be bound (UI_DESIGN 6.10): Esc (cancel and the menu) and F1 (help).
const RESERVED_KEYS: Array[int] = [KEY_ESCAPE, KEY_F1]


## Every action of [constant GROUPS] the InputMap defines, in order (BE phase C5: an action BE adds to the catalogue
## appears once the project binds it, tools/dev/write_project_input.gd).
static func all_actions() -> Array[StringName]:
	var out: Array[StringName] = []
	for group: Dictionary in GROUPS:
		out.append_array(group_actions(group))
	return out


## BE phase C5: the actions of [param group] (a [constant GROUPS] entry) the InputMap defines, in order.
static func group_actions(group: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = []
	for action: StringName in group["actions"]:
		if InputMap.has_action(action):
			out.append(action)
	return out


## The human name of [param action] (its id when unknown).
static func name_of(action: StringName) -> String:
	return str(NAMES.get(action, String(action)))


## The context bits of [param action] (CONTEXT_*; every context for an unknown action).
static func contexts_of(action: StringName) -> int:
	return int(CONTEXTS.get(action, CONTEXT_ALL))


## Whether [param action] is one of the eight moves (matched ignoring Shift and Ctrl: run, carry, 4-cell aim).
static func is_move(action: StringName) -> bool:
	return VI_KEYS.has(action)


## The key events of [param action] in the live InputMap, in order (other event types are skipped).
static func key_events(action: StringName) -> Array[InputEventKey]:
	var out: Array[InputEventKey] = []
	if not InputMap.has_action(action):
		return out
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			out.append(event as InputEventKey)
	return out


## The live key table of every catalogued action: {action: Array[InputEventKey]} (the conflict rule's input).
static func live_table() -> Dictionary:
	var table := {}
	for action: StringName in all_actions():
		table[action] = key_events(action)
	return table


## The key of [param event]: its physical keycode, else its logical one.
static func key_of(event: InputEventKey) -> int:
	if event == null:
		return KEY_NONE
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode


## Whether two key events are the same key: same key and, unless [param ignore_shift_ctrl] (a move action is
## involved: Shift and Ctrl held with a move key mean run, UI_DESIGN 6.3), the same Shift, Ctrl and Alt.
static func same_key(a: InputEventKey, b: InputEventKey, ignore_shift_ctrl: bool = false) -> bool:
	if a == null or b == null or key_of(a) == KEY_NONE or key_of(a) != key_of(b):
		return false
	if a.alt_pressed != b.alt_pressed:
		return false
	if ignore_shift_ctrl:
		return true
	return a.shift_pressed == b.shift_pressed and _ctrl(a) == _ctrl(b)


## The binding that [param event] would collide with if bound to [param action] (UI_DESIGN 6.10): another action of
## [param table] ({action: Array[InputEventKey]}) read in a shared context and holding the same key. Returns
## {action, index} of the first one in catalogue order, or {} when the key is free for [param action].
static func find_conflict(action: StringName, event: InputEventKey, table: Dictionary) -> Dictionary:
	var mine := contexts_of(action)
	for other: StringName in all_actions():
		if other == action or not table.has(other) or (contexts_of(other) & mine) == 0:
			continue
		var keys: Array = table[other]
		var loose := is_move(action) or is_move(other)
		for i in keys.size():
			if same_key(event, keys[i] as InputEventKey, loose):
				return {"action": other, "index": i}
	return {}


## Every pair of catalogued actions that share a key in a shared context in [param table] (a test of the defaults,
## and the help's sanity check): an Array of {action, other}.
static func conflicts_in(table: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for action: StringName in all_actions():
		var keys: Array = table.get(action, [])
		for event: Variant in keys:
			var hit := find_conflict(action, event as InputEventKey, table)
			if not hit.is_empty() and all_actions().find(hit["action"]) > all_actions().find(action):
				out.append({"action": action, "other": hit["action"]})
	return out


## The reason [param event] cannot be bound at all ("" when it can): a reserved key, or a bare modifier.
static func refusal(event: InputEventKey) -> String:
	var code := key_of(event)
	if code == KEY_ESCAPE:
		return "Esc is reserved: it cancels and opens the menu."
	if code == KEY_F1:
		return "F1 is reserved for help."
	if is_modifier(code):
		return "Shift, Ctrl and Alt only change other keys."
	return ""


## Whether [param code] is a modifier key on its own (Shift, Ctrl, Alt, Meta, Caps Lock).
static func is_modifier(code: int) -> bool:
	return code in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK]


## Whether [param event] in [param action] is a locked cell (UI_DESIGN 6.10: F1 of Help is reserved and stays).
static func is_locked(action: StringName, event: InputEventKey) -> bool:
	return event != null and action == &"toggle_help" and key_of(event) == KEY_F1


## A key event bound the way the project binds its defaults: by physical keycode, with the given modifiers.
static func make_key(physical: Key, shift: bool = false, ctrl: bool = false, alt: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = physical
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	event.alt_pressed = alt
	return event


## A clean binding made from a pressed key [param event] (its physical key, else its logical one, and its Shift,
## Ctrl and Alt), so a captured key matches like the defaults do.
static func binding_from(event: InputEventKey) -> InputEventKey:
	var code := key_of(event)
	return make_key(code as Key, event.shift_pressed, _ctrl(event), event.alt_pressed)


## The vi key binding of the move [param action] (null for other actions).
static func vi_event(action: StringName) -> InputEventKey:
	if not VI_KEYS.has(action):
		return null
	return make_key(VI_KEYS[action] as Key)


## The label of a key event as key caps show it ("Num 8", "Shift+R", ">").
static func label_of(event: InputEvent) -> String:
	return UiFormat.event_text(event)


static func _ctrl(event: InputEventKey) -> bool:
	return event.ctrl_pressed or event.command_or_control_autoremap
