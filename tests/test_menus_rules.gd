extends TestCase
## The menus' pure rules (M16; UI_DESIGN 4.20, 6.10): the rebinding catalogue (contexts, conflicts, reserved keys, the
## vi column; BE phase C5: BE's actions, DD's floors' keys gone) and the menus' shared lines (MenuText: numbers, the
## Pause's turn line, the seed field). BE phase A2 removed DD's rules of the random-dungeon dialog's seeds, character
## creation and rename, the dailies, the character order and the kit card; phase C5 DD's summary mode line.


func test_the_catalogue_lists_every_rebindable_action_once() -> void:
	var seen := {}
	for action: StringName in InputCatalog.all_actions():
		assert_false(seen.has(action), "listed once: %s" % action)
		seen[action] = true
		assert_true(InputMap.has_action(action), "the project defines %s" % action)
		assert_true(InputCatalog.NAMES.has(action), "%s has a name" % action)
		assert_true(InputCatalog.CONTEXTS.has(action), "%s has contexts" % action)
	assert_false(seen.has(&"cancel"), "Esc is reserved, not rebindable")
	assert_false(seen.has(&"ui_accept"), "Godot's ui_* stay out of the table")


func test_the_default_bindings_have_no_conflict() -> void:
	assert_eq(InputCatalog.conflicts_in(_defaults()), [] as Array[Dictionary])


func test_conflicts_follow_the_contexts_and_the_move_modifiers() -> void:
	var table := _defaults()
	var e_key := InputCatalog.make_key(KEY_E)
	assert_eq(InputCatalog.find_conflict(&"wait", e_key, table), {"action": &"interact", "index": 0},
			"the world reads both")
	assert_eq(InputCatalog.find_conflict(&"slot_drop", InputCatalog.make_key(KEY_Q), table), {},
			"a window key may reuse a world-only key (6.10: once per context)")
	assert_eq(InputCatalog.find_conflict(&"look", InputCatalog.make_key(KEY_UP, true), table),
			{"action": &"move_n", "index": 0}, "Shift+Up means run north: taken")
	assert_eq(InputCatalog.find_conflict(&"move_n", InputCatalog.make_key(KEY_R), table),
			{"action": &"rest", "index": 0}, "a move key R collides with Shift+R (rest): Shift+R would run")
	assert_eq(InputCatalog.find_conflict(&"pick_up", InputCatalog.make_key(KEY_PERIOD), table),
			{"action": &"wait", "index": 0}, "exact matching for other actions")
	assert_eq(InputCatalog.find_conflict(&"pick_up", InputCatalog.make_key(KEY_COMMA), table), {},
			"its own key is no conflict")
	assert_eq(InputCatalog.find_conflict(&"pick_up", InputCatalog.make_key(KEY_ENTER, true), table),
			{"action": &"item_menu", "index": 0}, "Shift+Enter opens the hotbar menu in the world: taken")
	assert_eq(InputCatalog.find_conflict(&"item_menu", InputCatalog.make_key(KEY_G), table),
			{"action": &"pick_up", "index": 0}, "the item menu may not take a world key either")
	assert_eq(InputCatalog.find_conflict(&"confirm", InputCatalog.make_key(KEY_ENTER, true), table),
			{"action": &"item_menu", "index": 0}, "a focused window reads both")
	assert_true(InputCatalog.same_key(InputCatalog.make_key(KEY_K), InputCatalog.make_key(KEY_K, true), true))
	assert_false(InputCatalog.same_key(InputCatalog.make_key(KEY_K), InputCatalog.make_key(KEY_K, true)))
	assert_false(InputCatalog.same_key(InputCatalog.make_key(KEY_K), InputCatalog.make_key(KEY_K, false, false,
			true), true), "Alt is never ignored")


func test_reserved_keys_and_modifiers_cannot_be_bound() -> void:
	assert_ne(InputCatalog.refusal(InputCatalog.make_key(KEY_ESCAPE)), "")
	assert_eq(InputCatalog.refusal(InputCatalog.make_key(KEY_F1)), "F1 is reserved for help.")
	assert_ne(InputCatalog.refusal(InputCatalog.make_key(KEY_SHIFT)), "")
	assert_eq(InputCatalog.refusal(InputCatalog.make_key(KEY_F2)), "")
	assert_true(InputCatalog.is_locked(&"toggle_help", InputCatalog.make_key(KEY_F1)))
	assert_false(InputCatalog.is_locked(&"toggle_help", InputCatalog.make_key(KEY_SLASH, true)))
	var captured := InputEventKey.new()
	captured.keycode = KEY_Z
	captured.physical_keycode = KEY_Y
	captured.ctrl_pressed = true
	var binding := InputCatalog.binding_from(captured)
	assert_eq(binding.physical_keycode, KEY_Y, "bound by the physical key, like the defaults")
	assert_true(binding.ctrl_pressed)


func test_the_vi_column_holds_h_j_k_l_y_u_b_n() -> void:
	var keys := PackedStringArray()
	for action: StringName in [&"move_w", &"move_s", &"move_n", &"move_e", &"move_nw", &"move_ne", &"move_sw",
			&"move_se"]:
		keys.append(OS.get_keycode_string(InputCatalog.VI_KEYS[action]))
		assert_eq(InputCatalog.vi_event(action).physical_keycode, InputCatalog.VI_KEYS[action] as Key)
	assert_eq(" ".join(keys), "H J K L Y U B N")
	# BE phase C5 (GDD §4.7): with the Quest log on L, the vi keys are off by default (the preset turns them on).
	if InputMap.has_action(&"toggle_quests"):
		for action: StringName in InputCatalog.VI_KEYS:
			for event: InputEventKey in InputCatalog.key_events(action):
				assert_false(InputCatalog.same_key(event, InputCatalog.vi_event(action)), "%s has no vi key" % action)


func test_be_s_actions_are_catalogued_once_the_project_binds_them() -> void:
	for action: StringName in [&"travel_flag", &"toggle_quests"]:
		assert_true(InputCatalog.NAMES.has(action), "%s has a name" % action)
		assert_true(InputCatalog.CONTEXTS.has(action), "%s has contexts" % action)
		assert_eq(InputCatalog.all_actions().has(action), InputMap.has_action(action),
				"%s is listed exactly when the project defines it" % action)
	for action: StringName in [&"descend", &"leave", &"apply"]:
		assert_false(InputCatalog.all_actions().has(action), "%s is not BE's (GDD §4.7)" % action)


func test_the_menus_lines() -> void:
	assert_eq(MenuText.thousands(1200), "1,200")
	assert_eq(MenuText.thousands(963), "963")
	assert_eq(MenuText.thousands(1234567), "1,234,567")
	assert_eq(MenuText.thousands(-3450), "-3,450")
	assert_eq(MenuText.turn_line(412, 1200, 3), "Turn 412 / 1,200 · Stage 3/6", "the Pause header (GDD §2 S7)")
	assert_eq(MenuText.clock_line(2400), "2,400 turns · 6 stages")
	assert_eq(MenuText.mode_word(Enums.Mode.EXPERT), "Expert")
	assert_eq(MenuText.difficulty_text(1, "Easy"), "1/3 (Easy)")
	assert_eq(MenuText.parse_seed("7F3A-92C1"), 0x7F3A92C1, "the seed field reads the shown form")
	assert_eq(MenuText.parse_seed(" 7f3a92c1 "), 0x7F3A92C1, "lower case, no dash, spaces")
	assert_eq(MenuText.parse_seed("7F3A-92C"), -1, "7 digits")
	assert_eq(MenuText.parse_seed("ZZZZ-ZZZZ"), -1, "not hex")
	assert_eq(RunSelection.seed_text(MenuText.parse_seed("0000-002A")), "0000-002A")


## The project's default bindings ({action: Array[InputEventKey]}), whatever the device overrides are.
func _defaults() -> Dictionary:
	var table := {}
	for action: StringName in InputCatalog.all_actions():
		var keys: Array[InputEventKey] = []
		for event: InputEvent in Settings.default_events(action):
			if event is InputEventKey:
				keys.append(event as InputEventKey)
		table[action] = keys
	return table
