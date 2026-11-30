extends SceneTree
## Writes the default InputMap of BE (GDD §4.7, on UI_DESIGN 6.3) and the engine settings of UI_DESIGN 2.2 into
## project.godot. BE phase C5: DD's vi keys are off by default (L is the Quest log; Settings > Controls has the vi
## preset), `travel_flag` (> = Shift+.) and `toggle_quests` (L) are added, DD's `descend` and `leave` (the floors' keys)
## and `apply` (no v1 wand) stay defined with no binding until their last readers go, and the fonts keep phase C1's
## oversampling (`gui/fonts/dynamic_fonts/use_oversampling` true: the vector pixel fonts render at the physical
## resolution, GDD §17.6).
##
## The InputMap is long and every binding is a serialized InputEventKey, so it is generated with Godot's own API
## instead of being written by hand. Defaults are bound by physical keycode (UI_DESIGN 6.3); Settings → Controls
## stores the player's overrides separately (user://settings.cfg), so re-running this never touches them.
## Usage (nothing else may run Godot on the project at the same time):
##   bash tools/dev/godot_locked.sh --headless --path . --script res://tools/dev/write_project_input.gd
## Prints "INPUT OK <n> actions" and exits 0.

const DEADZONE := 0.5

## Action name → list of bindings; a binding is [keycode, modifier names...] ("shift", "ctrl", "alt").
var _table: Dictionary = {
	&"move_n": [[KEY_UP], [KEY_KP_8]],
	&"move_ne": [[KEY_PAGEUP], [KEY_KP_9]],
	&"move_e": [[KEY_RIGHT], [KEY_KP_6]],
	&"move_se": [[KEY_PAGEDOWN], [KEY_KP_3]],
	&"move_s": [[KEY_DOWN], [KEY_KP_2]],
	&"move_sw": [[KEY_END], [KEY_KP_1]],
	&"move_w": [[KEY_LEFT], [KEY_KP_4]],
	&"move_nw": [[KEY_HOME], [KEY_KP_7]],
	&"wait": [[KEY_PERIOD], [KEY_KP_5], [KEY_SPACE]],
	&"rest": [[KEY_R, "shift"]],
	&"interact": [[KEY_E]],
	&"pick_up": [[KEY_G], [KEY_COMMA]],
	&"travel_flag": [[KEY_PERIOD, "shift"]],
	# BE phase C5: retired (no floors), defined without a binding until their readers go.
	&"descend": [],
	&"leave": [],
	&"look": [[KEY_X]],
	&"inspect": [[KEY_V]],
	&"quaff": [[KEY_Q]],
	&"read": [[KEY_R]],
	# BE phase C5 (GDD §4.7): no v1 item is a wand: defined without a binding.
	&"apply": [],
	&"wear": [[KEY_W]],
	&"take_off": [[KEY_T]],
	&"drop": [[KEY_D]],
	&"confirm": [[KEY_ENTER], [KEY_KP_ENTER]],
	&"cancel": [[KEY_ESCAPE]],
	&"cycle_target": [[KEY_TAB]],
	&"cycle_target_back": [[KEY_TAB, "shift"]],
	&"step_back": [[KEY_BACKSPACE]],
	&"toggle_bag": [[KEY_I]],
	&"toggle_character": [[KEY_C]],
	&"toggle_skills": [[KEY_S]],
	&"toggle_quests": [[KEY_L]],
	&"toggle_map": [[KEY_M]],
	&"toggle_messages": [[KEY_P]],
	&"toggle_help": [[KEY_F1], [KEY_SLASH, "shift"]],
	&"toggle_danger": [[KEY_F]],
	&"next_tab": [[KEY_TAB, "ctrl"]],
	&"prev_tab": [[KEY_TAB, "ctrl", "shift"]],
	&"item_menu": [[KEY_ENTER, "shift"], [KEY_MENU]],
	&"slot_drop": [[KEY_DELETE]],
	&"slot_split": [[KEY_SLASH]],
	&"list_sort": [[KEY_S, "shift"]],
	&"fullscreen": [[KEY_F11], [KEY_ENTER, "alt"]],
	# BE phase A3 removed the party's keys (orders, members, wait for the party), Sneak and Tame.
	# Godot's own action, overridden without Space (UI_DESIGN 2.2).
	&"ui_accept": [[KEY_ENTER], [KEY_KP_ENTER]],
}


func _initialize() -> void:
	var digit_keys: Array[int] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]
	for i in digit_keys.size():
		_table[StringName("hotbar_%d" % (i + 1))] = [[digit_keys[i]]]
		_table[StringName("assign_%d" % (i + 1))] = [[digit_keys[i], "ctrl"]]
	for action: StringName in _table:
		var events: Array[InputEvent] = []
		for binding: Array in _table[action]:
			events.append(_key_event(binding))
		ProjectSettings.set_setting("input/" + String(action), {"deadzone": DEADZONE, "events": events})
	# Phase C1 (GDD §17.6): the vector pixel fonts render at the physical resolution, oversampled.
	ProjectSettings.set_setting("gui/fonts/dynamic_fonts/use_oversampling", true)
	ProjectSettings.set_setting("rendering/2d/snap/snap_2d_transforms_to_pixel", true)
	ProjectSettings.set_setting("rendering/2d/snap/snap_2d_vertices_to_pixel", true)
	var err := ProjectSettings.save()
	if err != OK:
		push_error("ProjectSettings.save() failed: %s" % error_string(err))
		quit(1)
		return
	print("INPUT OK %d actions" % _table.size())
	quit(0)


func _key_event(binding: Array) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = binding[0] as Key
	for i in range(1, binding.size()):
		match String(binding[i]):
			"shift":
				ev.shift_pressed = true
			"ctrl":
				ev.ctrl_pressed = true
			"alt":
				ev.alt_pressed = true
	return ev
