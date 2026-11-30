extends MenusTestCase
## The graveyard on screen (roadmap milestone 15, slice 2; UI_DESIGN 27; DECISIONS GY8 to GY10, GY18, GY19): the main
## menu's footer button, absent until the first stone and then always there, Y; the Graveyard (the rows newest first,
## the chosen stone's epitaph for each end and kind, Up, Down, Home, End, a click, Esc and Back), at 960×540 and
## 800×450; the run summary's line after an ironman hero's death (the boot notice's sentence: test_meta_boot). The
## real menu scene with a memory save and the fake clock.


func _graveyard() -> GraveyardScreen:
	return menu.screen_node(MainMenu.SCREEN_GRAVEYARD) as GraveyardScreen


# Makes an ironman character and buries it with [param fields] over its own stone (oldest first, as the save keeps
# them).
func _bury(hero: String, body_id: StringName, level: int, fields: Dictionary) -> void:
	make_profile(hero, body_id, true, level)
	var profile := SaveManager.get_profile(hero)
	profile.created = "2026-09-30"
	var stone := Graveyard.stone_of_profile(profile, "", {})
	stone[Graveyard.KEY_END] = Graveyard.END_DIED
	for field: String in fields:
		stone[field] = fields[field]
	assert_eq(SaveManager.bury_profile(hero, stone), "", "buried " + hero)


func _five_stones() -> void:
	_bury("Grosh", &"body.orc_m", 5, {"end": "lost", "kind": "daily", "dungeon": "Basic Ruins", "date": "2026-10-02",
		"died": "2026-10-02"})
	_bury("Kael", &"body.human_m", 3, {"end": "abandoned", "kind": "random", "dungeon": "Basic Ruins", "floor": 1,
		"floors": 2, "seed": 48213, "died": "2026-10-09"})
	_bury("Mira", &"body.halfling_f", 8, {"title": "the Gladiator", "cause": "the Cyclops's Club", "kind": "bout",
		"dungeon": "Champion bout at The Pillars", "date": "2026-10-14", "died": "2026-10-14"})
	_bury("Sylla", &"body.elf_f", 14, {"title": "the Deep", "cause": "the Ice Dragon's Frost Breath", "kind": "abyss",
		"dungeon": "The Abyss", "floor": 17, "died": "2026-10-19"})
	_bury("Borin", &"body.dwarf_m", 11, {"title": "the Ironclad", "cause": "the Troll Berserker's Axe", "kind": "daily",
		"dungeon": "Basic Ruins", "floor": 3, "floors": 4, "date": "2026-10-22", "died": "2026-10-22"})


func _open_graveyard(canvas: Vector2i = Vector2i(960, 540)) -> GraveyardScreen:
	await open_menu(canvas)
	await press_key(KEY_Y)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_GRAVEYARD, "Y opens the Graveyard")
	await wait_frames(2)
	return _graveyard()


# --- The main menu ------------------------------------------------------------------------------------------------


func test_the_footer_has_no_graveyard_until_a_stone_stands() -> void:
	make_profile("Aria")
	await open_menu()
	var button := home().button(HomeScreen.BUTTON_GRAVEYARD)
	assert_not_null(button)
	assert_false(button.visible, "absent before the first stone (GY8)")
	await press_key(KEY_Y)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME, "Y does nothing while it is absent (GY18)")
	var settings := home().button(HomeScreen.BUTTON_SETTINGS)
	assert_true(home().part_rect(&"hints").end.x <= settings.position.x, "the footer reads as before")
	assert_true(home().part_rect(&"hints").size.x >= 100.0, "the key hints show")


func test_a_stone_puts_graveyard_before_settings_and_y_opens_it() -> void:
	make_profile("Aria")
	_bury("Borin", &"body.dwarf_m", 11, {"died": "2026-10-22"})
	await open_menu()
	var button := home().button(HomeScreen.BUTTON_GRAVEYARD)
	var settings := home().button(HomeScreen.BUTTON_SETTINGS)
	assert_true(button.visible)
	assert_eq(button.focus_mode, Control.FOCUS_NONE, "a mouse target, like Settings")
	assert_eq(HomeScreen.FOOTER_ORDER[0], HomeScreen.BUTTON_GRAVEYARD)
	assert_eq(button.position.x + button.size.x + HomeScreen.FOOTER_GAP, settings.position.x, "before Settings")
	assert_true(home().part_rect(&"hints").end.x <= button.position.x, "the key hints end left of it")
	await press_key(KEY_Y)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_GRAVEYARD)
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME, "Esc comes back")
	click_control(home().button(HomeScreen.BUTTON_GRAVEYARD))
	await wait_frames(2)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_GRAVEYARD, "a click opens it too")


func test_the_graveyard_shows_without_any_character() -> void:
	_bury("Borin", &"body.dwarf_m", 11, {"died": "2026-10-22"})
	assert_true(SaveManager.profiles().is_empty(), "the only hero fell")
	var graveyard := await _open_graveyard()
	assert_eq(graveyard.row_count(), 1, "the stones are the save's (GY18)")


func test_the_footer_fits_at_800x450_with_the_long_hints() -> void:
	make_profile("Aria")
	_bury("Borin", &"body.dwarf_m", 11, {"died": "2026-10-22"})
	await open_menu(Vector2i(800, 450))
	menu.select_profile("")
	home().refresh()
	await wait_frames(1)
	var hints := home().part_rect(&"hints")
	var version := home().part_rect(&"version")
	assert_true(hints.size.x >= 200.0, "the long hints show: %s" % hints)
	var button := home().button(HomeScreen.BUTTON_GRAVEYARD)
	assert_true(hints.position.x >= version.end.x + 8, "clear of the version: %s %s" % [hints, version])
	assert_true(hints.end.x <= button.position.x, "clear of the footer's first button")
	var help := home().help_button()
	assert_true(help.position.x + help.size.x <= 800 - 32 + 0.5, "the footer stays on the canvas")


# --- The Graveyard ------------------------------------------------------------------------------------------------


func test_the_stones_are_listed_newest_first_and_the_newest_is_chosen() -> void:
	_five_stones()
	var graveyard := await _open_graveyard()
	assert_eq(graveyard.row_count(), 5)
	assert_eq(graveyard.selected_index(), 0)
	assert_eq(graveyard.row_texts(0), PackedStringArray(["Borin the Ironclad",
			"Level 11 · fell 22 Oct 2026 · Basic Ruins"]))
	assert_eq(graveyard.row_texts(3)[1], "Level 3 · abandoned 9 Oct 2026 · Basic Ruins")
	assert_eq(graveyard.row_texts(4)[1], "Level 5 · lost 2 Oct 2026 · Basic Ruins")
	assert_eq(graveyard.header_texts(), PackedStringArray(["GRAVEYARD", "Ironman heroes who fell for good.",
			"5 stones"]))
	assert_eq(graveyard.epitaph_texts(), PackedStringArray(["Here lies", "Borin", "the Ironclad",
			"Level 11 · Dwarf (male)", "30 Sep 2026 - 22 Oct 2026", "Killed by the Troll Berserker's Axe",
			"on floor 3 of 4 of the Basic Ruins", "The daily of Thu 22 Oct 2026"]))


func test_each_end_and_kind_has_its_epitaph() -> void:
	_five_stones()
	var graveyard := await _open_graveyard()
	await press_key(KEY_DOWN)
	assert_eq(graveyard.selected_index(), 1, "Down chooses the next stone")
	var deep := graveyard.epitaph_texts()
	assert_true(deep.has("on floor 17 of the Abyss"), "%s" % deep)
	assert_true(deep.has("An Abyss descent"))
	await press_key(KEY_DOWN)
	var bout := graveyard.epitaph_texts()
	assert_true(bout.has("Killed by the Cyclops's Club"))
	assert_true(bout.has("in the Champion bout at The Pillars"), "%s" % bout)
	assert_true(bout.has("The Colosseum, Wed 14 Oct 2026"))
	await press_key(KEY_DOWN)
	var kael := graveyard.epitaph_texts()
	assert_true(kael.has("Abandoned the run"))
	assert_true(kael.has("on floor 1 of 2 of the Basic Ruins"))
	assert_true(kael.has("Random dungeon · seed 48213"))
	assert_false(kael.has("Kael the"), "no title")
	await press_key(KEY_END)
	assert_eq(graveyard.selected_index(), 4, "End: the oldest")
	var grosh := graveyard.epitaph_texts()
	assert_true(grosh.has("Lost when the game closed"))
	assert_true(grosh.has("in the Basic Ruins"), "a lost run's floor is unknown")
	await press_key(KEY_HOME)
	assert_eq(graveyard.selected_index(), 0, "Home: the newest")
	await press_key(KEY_UP)
	assert_eq(graveyard.selected_index(), 0, "Up stops at the newest")


func test_a_click_chooses_a_stone_and_back_returns() -> void:
	_five_stones()
	var graveyard := await _open_graveyard()
	var row := graveyard.find_children("*", "StoneRow", true, false)[2] as StoneRow
	click_control(row)
	await wait_frames(2)
	assert_eq(graveyard.selected_index(), 2, "a click chooses")
	assert_eq(graveyard.epitaph_texts()[1], "Mira")
	click_control(graveyard.find_child("BackButton", true, false) as Control)
	await wait_frames(2)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)


func test_the_screen_fits_at_960x540_and_800x450() -> void:
	_five_stones()
	for canvas: Vector2i in [Vector2i(960, 540), Vector2i(800, 450)]:
		var graveyard := await _open_graveyard(canvas)
		var stone := graveyard.part_rect(&"stone")
		var list := graveyard.part_rect(&"list")
		assert_true(list.end.x <= stone.position.x, "the list left of the stone at %s" % canvas)
		assert_true(stone.end.x <= canvas.x - 32 + 0.5, "the stone on the canvas at %s" % canvas)
		assert_true(stone.end.y <= graveyard.part_rect(&"hints").position.y, "above the hints at %s" % canvas)
		for index: int in graveyard.row_count():
			graveyard.select(index)
			await wait_frames(1)
			for line: Dictionary in graveyard.stone_line_rects():
				var box: Rect2 = line["rect"]
				assert_true(box.position.y >= 0.0 and box.end.y <= stone.size.y + 0.5,
						"'%s' inside the stone at %s: %s" % [line["text"], canvas, box])
				assert_true(box.position.x >= 0.0 and box.end.x <= stone.size.x + 0.5,
						"'%s' inside the stone's width: %s" % [line["text"], box])
			var lines := graveyard.stone_line_rects()
			for i: int in range(1, lines.size()):
				var above: Rect2 = lines[i - 1]["rect"]
				var below: Rect2 = lines[i]["rect"]
				assert_true(above.end.y <= below.position.y + 0.5, "lines do not overlap: '%s'" % lines[i]["text"])


# --- Telling the player ------------------------------------------------------------------------------------------


func test_the_summary_of_an_ironman_death_says_the_hero_rests_in_the_graveyard() -> void:
	var result := RunResult.new()
	result.profile_name = "Borin"
	result.end = Enums.RunEnd.DIED
	result.kind = Enums.DungeonKind.RANDOM
	result.run_seed = 77
	result.dungeon_name = "Basic Ruins"
	result.floors_reached = 1
	result.floor_count = 2
	result.cause_of_death = "the Goblin's Claw"
	result.profile_deleted = true
	App.last_result = result
	await open_menu()
	assert_eq(menu.current_screen(), MainMenu.SCREEN_SUMMARY)
	var screen := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	var lines := screen.saved_lines()
	assert_true(lines.has("Borin was an ironman character and has been deleted."), "%s" % lines)
	assert_eq(lines[lines.size() - 1], "Borin now rests in the graveyard.", "the line follows the deletion's (GY10)")

