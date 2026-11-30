extends TestCase
## The menus' pure rules (M16; UI_DESIGN 4.2-4.6, 4.20, 6.10; DECISIONS S2, S6, S7): seeds in the int32 range (typed,
## sanitised, rolled), the name feedback lines of creation and rename, dates and the dailies line, the character
## order, today's daily ids, the kit's stats, the rebinding catalogue (contexts, conflicts, reserved keys, the vi
## column) and the summary's mode line.


func test_seeds_parse_in_the_int32_range_only() -> void:
	assert_eq(RandomDungeonDialog.parse_seed("1834502291"), {"ok": true, "value": 1834502291})
	assert_eq(RandomDungeonDialog.parse_seed("-2147483648"), {"ok": true, "value": -2147483648}, "the lowest seed")
	assert_eq(RandomDungeonDialog.parse_seed("2147483647"), {"ok": true, "value": 2147483647}, "the highest seed")
	assert_eq(RandomDungeonDialog.parse_seed("0"), {"ok": true, "value": 0})
	assert_eq(RandomDungeonDialog.parse_seed("-0"), {"ok": true, "value": 0})
	assert_eq(RandomDungeonDialog.parse_seed("007"), {"ok": true, "value": 7}, "leading zeros are fine")
	for bad: String in ["", "-", "2147483648", "-2147483649", "99999999999", "12a", " 5", "5 ", "+5", "1-2", "--5",
			"1.5", "-123456789012"]:
		assert_false(bool(RandomDungeonDialog.parse_seed(bad)["ok"]), "refused: '%s'" % bad)


func test_typing_keeps_digits_and_one_leading_minus() -> void:
	assert_eq(RandomDungeonDialog.sanitize("12a34"), "1234")
	assert_eq(RandomDungeonDialog.sanitize("-5-6"), "-56")
	assert_eq(RandomDungeonDialog.sanitize("5-"), "5")
	assert_eq(RandomDungeonDialog.sanitize("--7"), "-7")
	assert_eq(RandomDungeonDialog.sanitize(" 42 "), "42")
	assert_eq(RandomDungeonDialog.sanitize("123456789012345").length(), RandomDungeonDialog.MAX_CHARS)


func test_rolled_seeds_cover_the_whole_int32_range() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var low := false
	var high := false
	for _i in 400:
		var value := RandomDungeonDialog.roll_seed(rng)
		assert_true(value >= RandomDungeonDialog.SEED_MIN and value <= RandomDungeonDialog.SEED_MAX)
		low = low or value < 0
		high = high or value > 0
	assert_true(low and high, "negative and positive seeds both come up")
	var edge := RandomNumberGenerator.new()
	assert_true(bool(RandomDungeonDialog.parse_seed(str(RandomDungeonDialog.roll_seed(edge)))["ok"]),
			"a rolled seed always parses")


func test_daily_seeds_are_calendar_dates_from_2000_on() -> void:
	# Wave 5: a random run on a daily's seed would be that daily (same map, same visited id): the dialog refuses them.
	assert_eq(RandomDungeonDialog.daily_date_of(20261024), {"year": 2026, "month": 10, "day": 24})
	assert_eq(RandomDungeonDialog.daily_date_of(20000101), {"year": 2000, "month": 1, "day": 1}, "the first one")
	assert_eq(RandomDungeonDialog.daily_date_of(99991231), {"year": 9999, "month": 12, "day": 31}, "the last one")
	assert_eq(RandomDungeonDialog.daily_date_of(20240229), {"year": 2024, "month": 2, "day": 29}, "a leap day")
	for other: int in [20250229, 19991231, 20261032, 20261300, 20261000, 20260001, 2026102, 0, -20261024,
			100000000, RandomDungeonDialog.SEED_MAX, RandomDungeonDialog.SEED_MIN]:
		assert_eq(RandomDungeonDialog.daily_date_of(other), {}, "%d is no daily's seed" % other)
	var day := Time.get_unix_time_from_datetime_dict({"year": 2026, "month": 1, "day": 1, "hour": 12})
	for _i in 365:
		var date := Time.get_datetime_dict_from_unix_time(day)
		var daily := DailySeed.from_dict(date)
		assert_false(RandomDungeonDialog.daily_date_of(daily).is_empty(),
				"the daily of %s" % DailySeed.format_dict(date))
		day += 86400
	assert_eq(RandomDungeonDialog.seed_refusal("20261024"), RandomDungeonDialog.DAILY_SEED_TEXT % "Sat 24 Oct 2026")
	assert_eq(RandomDungeonDialog.seed_refusal("020261024"), RandomDungeonDialog.DAILY_SEED_TEXT % "Sat 24 Oct 2026",
			"leading zeros name the same seed")
	assert_eq(RandomDungeonDialog.seed_refusal("12a"), RandomDungeonDialog.INVALID_TEXT)
	assert_eq(RandomDungeonDialog.seed_refusal(""), RandomDungeonDialog.INVALID_TEXT)
	assert_eq(RandomDungeonDialog.seed_refusal("42"), "")
	assert_eq(RandomDungeonDialog.seed_refusal("-20261024"), "")


func test_a_rolled_seed_is_never_a_dailys_seed() -> void:
	var draws: Array[int] = [20261023, 20261024, 20000101, 5]
	var drawn: Array[int] = [0]
	var scripted := func() -> int:
		var value := draws[mini(drawn[0], draws.size() - 1)]
		drawn[0] += 1
		return value
	assert_eq(RandomDungeonDialog.first_free_seed(scripted), 5, "dates are drawn again")
	assert_eq(drawn[0], 4)
	var stuck := func() -> int: return 20261023
	assert_eq(RandomDungeonDialog.first_free_seed(stuck), -20261023, "a broken source still ends, on no date")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for _i in 2000:
		assert_true(RandomDungeonDialog.daily_date_of(RandomDungeonDialog.roll_seed(rng)).is_empty())


func test_creation_name_lines() -> void:
	var taken := func(text: String, _ignore: String) -> String:
		var trimmed := SaveService.trim_name(text)
		if trimmed.is_empty() or trimmed.length() > 20:
			return "Names need 1 to 20 characters."
		return "A character named '%s' already exists." % trimmed if trimmed.to_lower() == "aria" else ""
	assert_eq(MenuText.create_name_feedback("", taken),
			{"ok": false, "text": "Choose a name (1 to 20 characters)", "tone": &"muted"}, "empty is a hint")
	assert_eq(MenuText.create_name_feedback("   ", taken)["tone"], &"muted", "spaces only are empty")
	assert_eq(MenuText.create_name_feedback(" aria ", taken),
			{"ok": false, "text": "A character named 'aria' already exists.", "tone": &"danger"})
	assert_eq(MenuText.create_name_feedback("Borin", taken),
			{"ok": true, "text": "Name available", "tone": &"success"})
	assert_eq(MenuText.name_counter("Aria"), "4/20")
	assert_eq(MenuText.tone_variation(&"danger"), &"DangerLabel")
	assert_eq(MenuText.tone_variation(&"success"), &"SuccessLabel")
	assert_eq(MenuText.tone_variation(&"muted"), &"MutedLabel")


func test_rename_lines_come_from_the_save_rules() -> void:
	var store := MemoryFileStore.new()
	var service := SaveService.new(store)
	service.reload()
	assert_eq(service.create_profile(PlayerProfile.create("Aria", "body.human_f", false, "2026-10-20")), "")
	assert_eq(service.create_profile(PlayerProfile.create("Borin", "body.dwarf_m", false, "2026-10-20")), "")
	var check := service.check_name
	assert_eq(MenuText.rename_name_feedback("ARIA", "Aria", check), {"ok": true, "text": "", "tone": &""},
			"a character may keep its name in another case")
	assert_eq(MenuText.rename_name_feedback("borin", "Aria", check)["text"],
			"A character named 'borin' already exists.")
	assert_eq(MenuText.rename_name_feedback("", "Aria", check)["text"], "Names need 1 to 20 characters.")
	assert_false(bool(MenuText.rename_name_feedback("x".repeat(21), "Aria", check)["ok"]))


func test_dates_as_the_menus_print_them() -> void:
	var date := {"year": 2026, "month": 10, "day": 23, "hour": 23, "minute": 59, "second": 59}
	assert_eq(MenuText.date_long(date), "Fri 23 Oct 2026")
	assert_eq(MenuText.date_short(date), "23 Oct 2026")
	assert_eq(MenuText.date_text_short("2026-10-22"), "22 Oct 2026")
	assert_eq(MenuText.date_text_long("2024-02-29"), "Thu 29 Feb 2024", "a leap day")
	assert_eq(MenuText.date_text_short("2026-02-30"), "", "not a date")
	assert_eq(MenuText.date_text_short("yesterday"), "")
	assert_true(MenuText.same_day(date, {"year": 2026, "month": 10, "day": 23}))
	assert_false(MenuText.same_day(date, {"year": 2026, "month": 10, "day": 24}))


func test_level_and_dailies_lines() -> void:
	var profile := PlayerProfile.create("Aria", "body.human_f", false, "2026-10-20")
	profile.level = 7
	assert_eq(MenuText.level_line(profile, DB.config), "Level 7 · Human (female)")
	assert_eq(MenuText.dailies_line(profile), "No daily completed yet")
	profile.record["dailies_completed"] = 1
	profile.record["last_daily"] = "2026-10-22"
	assert_eq(MenuText.dailies_line(profile), "1 daily · last 22 Oct 2026")
	profile.record["dailies_completed"] = 3
	assert_eq(MenuText.dailies_line(profile), "3 dailies · last 22 Oct 2026")
	var unknown := PlayerProfile.create("Odd", "body.removed", false, "2026-10-20")
	assert_eq(MenuText.level_line(unknown, DB.config), "Level 1 · " + DB.config.bodies[0].display_name,
			"an unknown body shows the first body, as the doll does")


func test_characters_are_sorted_by_last_played_then_creation() -> void:
	var old := PlayerProfile.create("Old", "body.human_m", false, "2026-01-01")
	old.record["last_played"] = 1_000
	var recent := PlayerProfile.create("Recent", "body.human_m", false, "2026-01-01")
	recent.record["last_played"] = 2_000_000_000
	var fresh := PlayerProfile.create("Fresh", "body.human_m", false, "2026-10-20")
	var older_fresh := PlayerProfile.create("Antique", "body.human_m", false, "2025-03-01")
	var list: Array[PlayerProfile] = [old, older_fresh, fresh, recent]
	var names := PackedStringArray()
	for profile: PlayerProfile in MenuText.sorted_profiles(list):
		names.append(profile.name)
	assert_eq(names, PackedStringArray(["Recent", "Fresh", "Antique", "Old"]),
			"newest first; never played counts from its creation day")


func test_daily_ids_and_completion() -> void:
	var date := {"year": 2026, "month": 10, "day": 23}
	assert_eq(MenuText.daily_id(&"dungeon.basicruins", date, true), "dungeon.basicruins#20261023")
	assert_eq(MenuText.daily_id(&"dungeon.basicruins", date, false), "dungeon.basicruins#20261023@offline")
	var profile := PlayerProfile.create("Aria", "body.human_f", false, "2026-10-20")
	assert_false(MenuText.daily_done_any(profile, &"dungeon.basicruins", date))
	profile.visited.append("dungeon.basicruins#20261023@offline")
	assert_true(MenuText.daily_done(profile, &"dungeon.basicruins", date, false))
	assert_false(MenuText.daily_done(profile, &"dungeon.basicruins", date, true), "offline never consumes online")
	assert_true(MenuText.daily_done_any(profile, &"dungeon.basicruins", date))


func test_the_kit_stats_are_read_from_the_class_with_the_kit_worn() -> void:
	var game := DB.config
	# The Adventurer's kit without a body (no race): the numbers of before milestone 17's step 3.
	var values := MenuText.kit_stats(game, "", game.default_class)
	assert_near(float(values[game.stat_max_health]), 51.0, 0.0001, "30 + STR 6 + VIT 5 x 3 (DECISIONS AT4, AT18, AT27)")
	assert_near(float(values[game.stat_max_mana]), 18.0, 0.0001, "10 + INT 8 x 1 (milestone 17 step 4, AT2)")
	assert_near(float(values[game.stat_strength]), 6.0, 0.0001, "the vest's +20% Strength")
	assert_near(float(values[game.stat_dexterity]), 5.5, 0.0001, "the vest's +10% Dexterity")
	assert_near(float(values[game.stat_intellect]), 8.0, 0.0001, "the staff's +3 Intellect")
	var worn := PackedStringArray()
	for item: ItemDef in MenuText.kit_equipped_items(game, game.default_class):
		worn.append(String(item.id))
	assert_eq(worn, PackedStringArray(["item.sword", "item.firestaff", "item.armor"]), "slot order, as granted")
	# DECISIONS AT17, AT18: a Dwarf Warrior, the race and the class at level 1 with the Warrior's kit worn.
	var warrior := HeroRules.find_class(game, "class.warrior")
	values = MenuText.kit_stats(game, "body.dwarf_m", warrior)
	assert_near(float(values[game.stat_strength]), 9.0, 0.0001, "5 + Dwarf 2 + Warrior 2")
	assert_near(float(values[game.stat_vitality]), 11.0, 0.0001, "5 + Dwarf 3 + Warrior 3")
	assert_near(float(values[game.stat_dexterity]), 4.0, 0.0001, "5 - Dwarf 1")
	assert_near(float(values[game.stat_max_health]), 84.0, 0.0001,
			"30 + STR 9 + VIT 11 x 3 + the mail's 8 + the shield's 4 (milestone 22 step 4: their Basic bases)")
	assert_near(float(values[game.stat_armour]), 4.0, 0.0001, "the Dwarf's 1 + the mail's 2 + the shield's 1")
	worn = PackedStringArray()
	for item: ItemDef in MenuText.kit_equipped_items(game):
		worn.append(String(item.id))
	assert_eq(worn, PackedStringArray(["item.sword", "it.round_shield", "it.scale_mail"]), "no class: the first offered")
	assert_eq(MenuText.slot_words("right_hand"), "right hand")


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
	assert_eq(InputCatalog.find_conflict(&"descend", InputCatalog.make_key(KEY_PERIOD), table),
			{"action": &"wait", "index": 0}, "exact matching for other actions")
	assert_eq(InputCatalog.find_conflict(&"descend", InputCatalog.make_key(KEY_PERIOD, true), table), {},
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
		var events := InputCatalog.key_events(action)
		assert_true(InputCatalog.same_key(events[InputCatalog.VI_COLUMN], InputCatalog.vi_event(action)),
				"KEY 3 of %s is its vi key by default" % action)
	assert_eq(" ".join(keys), "H J K L Y U B N")


func test_the_summary_mode_line() -> void:
	var daily := RunResult.new()
	daily.kind = Enums.DungeonKind.DAILY
	daily.date_text = "2026-10-23"
	daily.dungeon_name = "Basic Ruins"
	daily.from_network = true
	daily.xp_multiplier = 10.0
	daily.end = Enums.RunEnd.LEFT_SAVED
	assert_eq(RunSummaryScreen.mode_line(daily), "Daily · Fri 23 Oct 2026 · Basic Ruins · online, XP ×10")
	daily.from_network = false
	daily.xp_multiplier = 1.0
	daily.end = Enums.RunEnd.LEFT_UNSAVED
	assert_eq(RunSummaryScreen.mode_line(daily),
			"Daily · Fri 23 Oct 2026 · Basic Ruins · offline, XP ×1 · practice run")
	var random := RunResult.new()
	random.kind = Enums.DungeonKind.RANDOM
	random.run_seed = -1834502291
	random.dungeon_name = "Basic Ruins"
	random.xp_multiplier = 1.0
	assert_eq(RunSummaryScreen.mode_line(random), "Random · seed -1834502291 · Basic Ruins · XP ×1")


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
