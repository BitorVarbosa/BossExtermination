extends TestCase
## Settings (ARCHITECTURE §8; DECISIONS T3, U1, U7; UI_DESIGN 4.6, 4.7, 4.21) on a separate instance and file, so the
## autoload and the real settings.cfg are never touched: defaults (every key of the settings screen), typed and
## clamped values that persist, the changed signal, control overrides stored as plain records and applied to the
## InputMap (and reset), window offsets per canvas size, the one-time tips, and a damaged file.

const SettingsScript := preload("res://scripts/game/settings.gd")
const ACTION := &"dd_test_settings_action"

var settings: SettingsScript
var path: String = ""
var changes: Array[StringName] = []


func before_each() -> void:
	path = "user://test_settings_%d.cfg" % Time.get_ticks_usec()
	settings = _instance()
	changes.clear()
	settings.changed.connect(_on_changed)
	InputMap.add_action(ACTION)
	var default_key := InputEventKey.new()
	default_key.physical_keycode = KEY_F9
	InputMap.action_add_event(ACTION, default_key)


func after_each() -> void:
	settings.free()
	if InputMap.has_action(ACTION):
		InputMap.erase_action(ACTION)
	for file_path: String in [path, path + ".corrupt"]:
		if FileAccess.file_exists(file_path):
			DirAccess.remove_absolute(file_path)


func _instance() -> SettingsScript:
	var instance := SettingsScript.new()
	instance.file_path = path
	instance.load_settings()
	return instance


func _on_changed(key: StringName) -> void:
	changes.append(key)


func _first_key(action: StringName) -> Key:
	var events := InputMap.action_get_events(action)
	if events.is_empty() or not (events[0] is InputEventKey):
		return KEY_NONE
	return (events[0] as InputEventKey).physical_keycode


func test_defaults() -> void:
	assert_eq(settings.get_value(SettingsScript.WINDOW_MODE), SettingsScript.WINDOW_MAXIMIZED)
	assert_eq(settings.get_value(SettingsScript.VSYNC), true)
	assert_eq(settings.get_value(SettingsScript.UI_SCALE), 0)
	assert_eq(settings.get_value(SettingsScript.DAMAGE_NUMBERS), true)
	assert_eq(settings.get_value(&"gameplay/unknown_key"), null)
	assert_eq(settings.get_value(&"no_section"), null)
	assert_false(FileAccess.file_exists(path), "reading writes nothing")


func test_the_settings_screen_keys_and_defaults() -> void:
	# UI_DESIGN 4.6: every row's settings.cfg key and its default (the first value listed).
	var expected := {
		&"video/window_mode": SettingsScript.WINDOW_MAXIMIZED, &"video/ui_scale": 0, &"video/vsync": true,
		&"video/max_fps": 60, &"interface/tooltip_delay": 0.4, &"interface/show_tips": true,
		&"interface/cursor_hints": true, &"interface/path_preview": true,
		&"interface/enemy_bars": SettingsScript.ENEMY_BARS_DAMAGED, &"gameplay/damage_numbers": true,
		&"interface/threat_preview": true, &"interface/move_highlights": false, &"gameplay/show_grid": false,
		&"interface/screen_shake": SettingsScript.SCREEN_SHAKE_FULL, &"interface/reduce_flashing": false,
		&"interface/rarity_pips": false,
		&"interface/frame_hero": true, &"gameplay/animation_speed": 1.0, &"gameplay/walk_stops": true,
		&"gameplay/travel_item_stop": true, &"gameplay/travel_confirm": false,
		&"gameplay/confirm_drop_rare": true,
		&"gameplay/quick_cast": true,
		# Milestone 20 step 1 (UI_DESIGN 32.8): the Audio tab.
		&"audio/master": 80, &"audio/effects": 70, &"audio/interface": 50, &"audio/mute_background": true,
		# Milestone 20 step 3: Hit pause (Screen shake replaced Screen kick above).
		&"gameplay/hit_pause": true,
		# Milestone 20 step 4: Particles.
		&"interface/particles": SettingsScript.PARTICLES_FULL,
		# Milestone 20 step 7 (UI_DESIGN 32.8): the Music and Ambience volumes.
		&"audio/music": 80, &"audio/ambience": 70,
		# Milestone 21 step 1 (UI_DESIGN 33.9): Interface motion.
		&"interface/motion": SettingsScript.MOTION_FULL,
		# Milestone 21 step 4 (UI_DESIGN 33.9): Blood.
		&"interface/blood": SettingsScript.BLOOD_FULL,
		# BE phase C5 (GDD §15.8): Creature plates, Quest tracker, Auto-pickup, Confirm long rests; Dungeon light and
		# Confirm descending are retired (RETIRED).
		&"interface/creature_plates": SettingsScript.PLATES_ON, &"interface/quest_tracker": true,
		&"gameplay/auto_pickup": SettingsScript.AUTO_PICKUP_ALL, &"gameplay/confirm_long_rests": true,
	}
	assert_eq(SettingsScript.DEFAULTS.size(), expected.size(), "no key more, no key less")
	for key: StringName in expected:
		var value: Variant = settings.get_value(key)
		assert_eq(typeof(value), typeof(expected[key]), "%s type" % key)
		assert_eq(value, expected[key], "%s default" % key)


func test_numbers_are_clamped_to_their_range() -> void:
	settings.set_value(SettingsScript.WINDOW_MODE, 9)
	assert_eq(settings.get_value(SettingsScript.WINDOW_MODE), SettingsScript.WINDOW_EXCLUSIVE)
	settings.set_value(SettingsScript.MAX_FPS, -5)
	assert_eq(settings.get_value(SettingsScript.MAX_FPS), SettingsScript.MAX_FPS_UNLIMITED)
	settings.set_value(SettingsScript.ANIMATION_SPEED, 1.5)
	assert_eq(settings.get_value(SettingsScript.ANIMATION_SPEED), SettingsScript.ANIMATION_FAST)
	settings.set_value(SettingsScript.ANIMATION_SPEED, 0)
	assert_eq(typeof(settings.get_value(SettingsScript.ANIMATION_SPEED)), TYPE_FLOAT, "an int becomes a float")
	assert_eq(settings.get_value(SettingsScript.ANIMATION_SPEED), SettingsScript.ANIMATION_INSTANT)
	settings.set_value(SettingsScript.TOOLTIP_DELAY, NAN)
	assert_eq(settings.get_value(SettingsScript.TOOLTIP_DELAY), SettingsScript.TOOLTIP_NORMAL, "NaN is refused")
	var file := ConfigFile.new()
	file.set_value("gameplay", "auto_pickup", 7)
	file.set_value("interface", "tooltip_delay", 99.0)
	assert_eq(file.save(path), OK)
	var reloaded := _instance()
	assert_eq(reloaded.get_value(SettingsScript.AUTO_PICKUP), SettingsScript.AUTO_PICKUP_ALL,
			"a hand-edited value is clamped when read")
	assert_eq(reloaded.get_value(SettingsScript.TOOLTIP_DELAY), 5.0)
	reloaded.free()


func test_values_persist_and_emit_once() -> void:
	settings.set_value(SettingsScript.SHOW_GRID, true)
	settings.set_value(SettingsScript.SHOW_GRID, true)
	settings.set_value(SettingsScript.UI_SCALE, 3)
	settings.set_value(&"audio/volume", 0.5)
	assert_eq(changes, [SettingsScript.SHOW_GRID, SettingsScript.UI_SCALE, &"audio/volume"],
			"an unchanged value emits nothing")
	var reloaded := _instance()
	assert_eq(reloaded.get_value(SettingsScript.SHOW_GRID), true)
	assert_eq(reloaded.get_value(SettingsScript.UI_SCALE), 3)
	assert_eq(reloaded.get_value(&"audio/volume"), 0.5)
	reloaded.free()


func test_types_are_checked_and_the_ui_scale_clamped() -> void:
	settings.set_value(SettingsScript.UI_SCALE, 2.0)
	assert_eq(typeof(settings.get_value(SettingsScript.UI_SCALE)), TYPE_INT)
	settings.set_value(SettingsScript.UI_SCALE, 99)
	assert_eq(settings.get_value(SettingsScript.UI_SCALE), SettingsScript.MAX_UI_SCALE)
	settings.set_value(SettingsScript.UI_SCALE, -4)
	assert_eq(settings.get_value(SettingsScript.UI_SCALE), 0)
	settings.set_value(SettingsScript.QUICK_CAST, "yes")
	assert_eq(settings.get_value(SettingsScript.QUICK_CAST), true, "a wrong type is refused")


func test_null_restores_the_default() -> void:
	settings.set_value(SettingsScript.DAMAGE_NUMBERS, false)
	assert_eq(settings.get_value(SettingsScript.DAMAGE_NUMBERS), false)
	settings.set_value(SettingsScript.DAMAGE_NUMBERS, null)
	assert_eq(settings.get_value(SettingsScript.DAMAGE_NUMBERS), true)
	assert_eq(changes.size(), 2)


func test_a_wrongly_typed_stored_value_reads_as_the_default() -> void:
	var file := ConfigFile.new()
	file.set_value("video", "vsync", "maybe")
	file.set_value("video", "ui_scale", 2.0)
	assert_eq(file.save(path), OK)
	var reloaded := _instance()
	assert_eq(reloaded.get_value(SettingsScript.VSYNC), true)
	assert_eq(reloaded.get_value(SettingsScript.UI_SCALE), 2)
	reloaded.free()


func test_control_overrides_round_trip_and_reset() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.shift_pressed = true
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_RIGHT
	var joy := InputEventJoypadButton.new()
	joy.button_index = JOY_BUTTON_A
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = -0.7
	var control_key := StringName("controls/%s" % ACTION)
	settings.set_value(control_key, [key, mouse, joy, stick])
	assert_eq(changes, [control_key])
	assert_eq(InputMap.action_get_events(ACTION).size(), 4, "the override is applied at once")
	assert_false(FileAccess.get_file_as_string(path).contains("Object("), "events are stored as plain records")
	InputMap.action_erase_events(ACTION)
	var reloaded := _instance()
	reloaded.apply_controls()
	var events := InputMap.action_get_events(ACTION)
	assert_eq(events.size(), 4, "a new instance applies the stored override")
	if events.size() == 4:
		var first := events[0] as InputEventKey
		assert_true(first != null and first.physical_keycode == KEY_W and first.shift_pressed)
		var second := events[1] as InputEventMouseButton
		assert_true(second != null and second.button_index == MOUSE_BUTTON_RIGHT)
		var third := events[2] as InputEventJoypadButton
		assert_true(third != null and third.button_index == JOY_BUTTON_A)
		var fourth := events[3] as InputEventJoypadMotion
		assert_true(fourth != null and fourth.axis == JOY_AXIS_LEFT_Y and fourth.axis_value < 0.0)
	var stored: Variant = reloaded.get_value(control_key)
	assert_true(stored is Array and (stored as Array).size() == 4)
	reloaded.free()
	assert_eq(settings.default_events(ACTION).size(), 1, "the project binding was snapshotted before the override")
	settings.reset_controls()
	assert_eq(InputMap.action_get_events(ACTION).size(), 1)
	assert_eq(_first_key(ACTION), KEY_F9, "the project binding is back")
	assert_eq(settings.get_value(control_key), null)
	assert_eq(changes.back(), &"controls")


func test_clearing_one_override_restores_its_binding() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_Q
	var control_key := StringName("controls/%s" % ACTION)
	settings.set_value(control_key, [key])
	assert_eq(_first_key(ACTION), KEY_Q)
	settings.set_value(control_key, null)
	assert_eq(_first_key(ACTION), KEY_F9)
	assert_eq(settings.get_value(control_key), null)


func test_window_positions_are_remembered() -> void:
	assert_eq(settings.window_position(&"bag", Vector2(5, 6)), Vector2(5, 6))
	settings.set_window_position(&"bag", Vector2(120, 48))
	settings.set_window_position(&"bag", Vector2(120, 48))
	assert_eq(changes, [&"windows/bag"])
	var reloaded := _instance()
	assert_eq(reloaded.window_position(&"bag", Vector2.ZERO), Vector2(120, 48))
	reloaded.free()


func test_window_offsets_per_canvas_size_and_their_reset() -> void:
	var small := SettingsScript.window_key(&"character", Vector2i(800, 450))
	var large := SettingsScript.window_key(&"character", Vector2i(960, 540))
	assert_eq(small, &"character@800x450", "UI_DESIGN 4.7: <window_id>@<W>x<H>")
	settings.set_window_position(small, Vector2(10, 20))
	settings.set_window_position(large, Vector2(30, 40))
	var reloaded := _instance()
	assert_eq(reloaded.window_position(small, Vector2.ZERO), Vector2(10, 20), "the key survives the file")
	assert_eq(reloaded.window_position(large, Vector2.ZERO), Vector2(30, 40))
	reloaded.free()
	changes.clear()
	settings.reset_window_positions()
	assert_eq(changes, [&"windows"])
	assert_eq(settings.window_position(small, Vector2(1, 1)), Vector2(1, 1), "every offset is forgotten")
	settings.reset_window_positions()
	assert_eq(changes.size(), 1, "nothing to forget emits nothing")
	var fresh := _instance()
	assert_eq(fresh.window_position(large, Vector2(2, 2)), Vector2(2, 2), "the reset reached the file")
	fresh.free()


func test_tips_are_shown_once_until_reset() -> void:
	assert_false(settings.tip_shown(&"first_run"))
	settings.mark_tip_shown(&"first_run")
	settings.mark_tip_shown(&"first_run")
	assert_true(settings.tip_shown(&"first_run"))
	assert_eq(changes, [&"tips/first_run"], "marking twice emits once")
	var reloaded := _instance()
	assert_true(reloaded.tip_shown(&"first_run"), "remembered per device")
	assert_false(reloaded.tip_shown(&"first_pickup"))
	reloaded.free()
	settings.reset_tips()
	assert_false(settings.tip_shown(&"first_run"))
	assert_eq(changes.back(), &"tips")


func test_a_damaged_file_falls_back_to_the_defaults() -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("[video\nui_scale = = 3\n")
	file.close()
	expect_errors(1)
	var reloaded := _instance()
	assert_eq(reloaded.get_value(SettingsScript.UI_SCALE), 0)
	assert_true(FileAccess.file_exists(path + ".corrupt"), "the damaged file is kept aside")
	reloaded.set_value(SettingsScript.UI_SCALE, 2)
	reloaded.free()
	var fresh := _instance()
	assert_eq(fresh.get_value(SettingsScript.UI_SCALE), 2, "a new file replaces it")
	fresh.free()


func test_the_autoload_reads_its_file() -> void:
	assert_eq(Settings.file_path, Settings.FILE_PATH)
	assert_true(Settings.get_value(Settings.UI_SCALE) is int)


func test_retired_keys_still_answer_their_readers() -> void:
	# BE phase C5 (GDD §15.8 "Dropped DD keys"): no row, no default of their own, but their readers get a value.
	assert_false(SettingsScript.DEFAULTS.has(SettingsScript.LIGHT))
	assert_false(SettingsScript.DEFAULTS.has(SettingsScript.CONFIRM_DESCEND))
	assert_eq(settings.get_value(SettingsScript.LIGHT), SettingsScript.LIGHT_FULL)
	assert_eq(settings.get_value(SettingsScript.CONFIRM_DESCEND), SettingsScript.CONFIRM_DESCEND_LOOT)
	settings.set_value(SettingsScript.LIGHT, SettingsScript.LIGHT_OFF)
	assert_eq(settings.get_value(SettingsScript.LIGHT), SettingsScript.LIGHT_OFF, "a stored value still reads back")
