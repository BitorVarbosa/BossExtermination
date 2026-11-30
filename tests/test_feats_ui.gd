extends MenusTestCase
## The feats on screen (roadmap milestone 9, slices 2 and 3; UI_DESIGN 21.2 to 21.5; DECISIONS AC8, AC9): the Library's
## fourth tab, Feats (the hero's count, the tiles' states, the panel, the worn title's strip), wearing and taking off by
## key and by mouse with the toasts, the refusals (a locked feat, no character), and the layout at 960×540 and 800×450.
## The real menu scene with a memory save and the fake clock.


func _library() -> LibraryScreen:
	return menu.screen_node(MainMenu.SCREEN_LIBRARY) as LibraryScreen


func _rules() -> FeatRules:
	return DB.config.feats


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


# Grants [param ids] to [param profile_name] as a finished run would (the first is worn when none is).
func _grant(profile_name: String, ids: PackedStringArray) -> void:
	var result := RunResult.new()
	result.profile_name = profile_name
	result.end = Enums.RunEnd.LEFT_UNSAVED
	result.kind = Enums.DungeonKind.RANDOM
	result.feats = ids
	assert_eq(SaveManager.record_run(result), "")


# The tile index of [param feat_id] (the grid follows the rules' order).
func _index(feat_id: StringName) -> int:
	return _rules().feats.find(_rules().feat(feat_id))


func _open_feats(canvas: Vector2i = Vector2i(960, 540)) -> LibraryScreen:
	await open_menu(canvas)
	await press_key(KEY_L)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_LIBRARY, "L opens the Library")
	await wait_frames(2)
	var library := _library()
	library.show_tab(LibraryScreen.TAB_FEATS)
	await wait_frames(2)
	return library


# --- the Feats tab (slice 2) ---------------------------------------------------------------------------------------


func test_the_feats_tab_is_the_fourth_book_with_the_heros_count() -> void:
	make_profile("Aria")
	_grant("Aria", PackedStringArray(["feat.storm", "feat.thread"]))
	var library := await _open_feats()
	assert_eq(library.current_tab(), LibraryScreen.TAB_FEATS)
	assert_eq(library.tab_captions()[3], "Feats · 2/20", "the hero's feats (UI_DESIGN 21.2)")
	assert_eq(library.tile_count(), 20)
	assert_eq(library.tile_state(_index(&"feat.storm")), LibraryScreen.STATE_WORN, "the first one is worn (AC8)")
	assert_eq(library.tile_state(_index(&"feat.thread")), LibraryScreen.STATE_EARNED)
	assert_eq(library.tile_state(_index(&"feat.survivor")), LibraryScreen.STATE_LOCKED)
	assert_eq(library.header_texts()[1], "Aria's feats. Each one gives a title to wear.")
	library.show_tab(LibraryScreen.TAB_PROPS)
	await press_key(KEY_TAB)
	assert_eq(library.current_tab(), LibraryScreen.TAB_FEATS, "Tab reaches it after Properties")
	await press_key(KEY_TAB)
	assert_eq(library.current_tab(), LibraryScreen.TAB_BEASTS, "and wraps round")


func test_the_panel_shows_what_a_feat_asks_and_its_title() -> void:
	make_profile("Aria")
	_grant("Aria", PackedStringArray(["feat.thread"]))
	var library := await _open_feats()
	library.select(_index(&"feat.thread"))
	await wait_frames(1)
	var texts := library.page_texts()
	assert_true(texts.has("By a Thread"), str(texts))
	assert_true(texts.has("Escape with 1 HP."))
	assert_true(texts.has("the Lucky"), "the title after the name")
	assert_true(texts.has("WORN"))
	assert_eq(library.feats_button(&"panel").text.begins_with("Take off"), true)
	library.select(_index(&"feat.deep"))
	await wait_frames(1)
	texts = library.page_texts()
	assert_true(texts.has("Deep"), "a locked feat still names itself (21.2.1)")
	assert_true(texts.has("ARENA AND ABYSS · NOT YET"), str(texts))
	assert_true(texts.has("Earn this feat to wear its title."))
	assert_true(library.feats_button(&"panel").disabled)


func test_t_wears_the_chosen_title_and_del_takes_it_off() -> void:
	make_profile("Aria")
	_grant("Aria", PackedStringArray(["feat.storm", "feat.thread"]))
	var library := await _open_feats()
	library.select(_index(&"feat.thread"))
	await press_key(KEY_T)
	assert_true(_toasts().has("Aria is now Aria the Lucky."), str(_toasts()))
	assert_eq(Feats.title_id(SaveManager.get_profile("Aria").feats), "feat.thread", "one write")
	assert_eq(library.tile_state(_index(&"feat.thread")), LibraryScreen.STATE_WORN)
	assert_eq(library.tile_state(_index(&"feat.storm")), LibraryScreen.STATE_EARNED)
	assert_true(library.title_texts().has("the Lucky"), str(library.title_texts()))
	await press_key(KEY_DELETE)
	assert_true(_toasts().has("Aria wears no title now."))
	assert_eq(Feats.title_id(SaveManager.get_profile("Aria").feats), "")
	assert_true(library.title_texts().has("Aria wears no title."), str(library.title_texts()))
	library.select(_index(&"feat.storm"))
	await press_key(KEY_T)
	await press_key(KEY_T)
	assert_eq(Feats.title_id(SaveManager.get_profile("Aria").feats), "", "T on the worn one takes it off")


func test_the_mouse_wears_and_takes_off_a_title() -> void:
	make_profile("Aria")
	_grant("Aria", PackedStringArray(["feat.storm", "feat.thread"]))
	var library := await _open_feats()
	library.select(_index(&"feat.thread"))
	await wait_frames(1)
	await click_control(library.feats_button(&"panel"))
	assert_eq(Feats.title_id(SaveManager.get_profile("Aria").feats), "feat.thread")
	await wait_frames(1)
	await click_control(library.feats_button(&"strip"))
	assert_eq(Feats.title_id(SaveManager.get_profile("Aria").feats), "", "the strip's Take off")


func test_a_locked_feat_and_no_character_are_refused() -> void:
	make_profile("Aria")
	var library := await _open_feats()
	library.select(_index(&"feat.deep"))
	await press_key(KEY_T)
	assert_true(_toasts().has("Earn this feat first."), str(_toasts()))
	assert_eq(SaveManager.get_profile("Aria").feats, {}, "nothing changed")
	await press_key(KEY_C)
	assert_false(_toasts().has("Nothing to claim in this book yet."), "C claims nothing on the Feats tab")


func test_without_a_character_the_feats_tab_says_so() -> void:
	var library := await _open_feats()
	assert_eq(library.current_tab(), LibraryScreen.TAB_FEATS)
	assert_eq(library.tab_captions()[3], "Feats")
	assert_eq(library.header_texts()[1], "Choose a character to see its feats.")
	assert_true(library.title_texts().has("Choose a character to wear a title."))
	assert_eq(library.wear_chosen(), Feats.NO_PROFILE_REASON)


func test_the_feats_tab_fits_at_960x540() -> void:
	await _check_fit(Vector2i(960, 540))


func test_the_feats_tab_fits_at_800x450() -> void:
	await _check_fit(Vector2i(800, 450))


# The panel's button and the strip's Take off sit on the canvas, above the key hints (UI_DESIGN 21.9).
func _check_fit(canvas: Vector2i) -> void:
	make_profile("Aria")
	_grant("Aria", PackedStringArray(["feat.storm", "feat.thread", "feat.dragonslayer", "feat.undefeated"]))
	var library := await _open_feats(canvas)
	library.select(_index(&"feat.undefeated"))
	await wait_frames(2)
	for which: StringName in [&"panel", &"strip"]:
		var rect := library.feats_button(which).get_global_rect()
		assert_true(rect.position.x >= 0.0 and rect.end.x <= canvas.x, "%s inside the canvas at %s" % [which, canvas])
		assert_true(rect.end.y <= canvas.y - 26, "%s above the key hints at %s: %s" % [which, canvas, rect])


# --- the title shown (slice 3) -------------------------------------------------------------------------------------


func _summary() -> RunSummaryScreen:
	return menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen


func _run_result(end: Enums.RunEnd, title: String, feats: PackedStringArray) -> RunResult:
	var result := RunResult.new()
	result.end = end
	result.saved = end == Enums.RunEnd.LEFT_SAVED
	result.profile_name = "Aria"
	result.dungeon_name = "Basic Ruins"
	result.kind = Enums.DungeonKind.RANDOM
	result.run_seed = -42
	result.floor_count = 2
	result.floors_reached = 2
	result.rounds = 214
	result.start_level = 3
	result.end_level = 3
	result.title_text = title
	result.feats = feats
	return result


func test_the_main_menu_card_shows_the_title_under_the_name() -> void:
	make_profile("Aria")
	await open_menu()
	assert_eq(home().character_texts().size(), 3, "no title, the card as before")
	_grant("Aria", PackedStringArray(["feat.thread"]))
	await wait_frames(1)
	var texts := home().character_texts()
	assert_eq(texts.size(), 4, str(texts))
	assert_eq(texts[0], "Aria")
	assert_eq(texts[1], "the Lucky", "a line under the name (UI_DESIGN 21.3)")


func test_the_characters_cards_show_the_title_after_the_name() -> void:
	make_profile("Aria")
	make_profile("Borin", &"body.dwarf_m", true)
	_grant("Aria", PackedStringArray(["feat.thread"]))
	_grant("Borin", PackedStringArray(["feat.ironclad"]))
	await open_menu()
	await press_key(KEY_C)
	await wait_frames(2)
	var screen := menu.screen_node(MainMenu.SCREEN_CHARACTERS) as CharacterSelectScreen
	var titles := {}
	for card: ProfileCard in screen.cards():
		titles[card.profile_name()] = card
	var aria: ProfileCard = titles["Aria"]
	var borin: ProfileCard = titles["Borin"]
	assert_eq(aria.title_text(), "the Lucky")
	assert_eq(borin.title_text(), "the Ironclad")
	assert_true(aria.title_rect().position.x > ProfileCard.TEXT_X + 20, "after the name")
	assert_true(borin.shows_ironman())
	assert_true(borin.title_rect().end.x <= ProfileCard.BADGE_RIGHT - 40, "clear of the IRONMAN badge")


func test_the_summary_names_the_hero_and_lists_the_new_feats() -> void:
	make_profile("Aria")
	App.last_result = _run_result(Enums.RunEnd.LEFT_UNSAVED, "the Lucky",
		PackedStringArray(["feat.thread", "feat.survivor"]))
	await open_menu()
	await wait_frames(1)
	var screen := _summary()
	assert_true(screen.subtitle().begins_with("Aria the Lucky · Random"), screen.subtitle())
	assert_eq(screen.run_lines()[5], "New feats: By a Thread, Survivor")
	assert_eq(screen.feats_line(), "By a Thread, Survivor")


func test_a_titled_death_names_the_hero_and_no_feats_reads_none() -> void:
	make_profile("Aria")
	var result := _run_result(Enums.RunEnd.DIED, "the Lucky", PackedStringArray())
	result.cause_of_death = "the Goblin's Claw"
	App.last_result = result
	await open_menu()
	await wait_frames(1)
	var screen := _summary()
	assert_eq(screen.subtitle(), "Aria the Lucky was killed by the Goblin's Claw on floor 2, turn 214.")
	assert_eq(screen.feats_line(), "none")


func test_many_new_feats_are_cut_with_more() -> void:
	make_profile("Aria")
	var ids := PackedStringArray()
	for def: FeatDef in _rules().feats:
		ids.append(String(def.id))
	App.last_result = _run_result(Enums.RunEnd.LEFT_SAVED, "the Survivor", ids)
	await open_menu(Vector2i(800, 450))
	await wait_frames(2)
	var line := _summary().feats_line()
	assert_true(line.contains(" more"), line)
	assert_true(line.begins_with("Survivor, "), line)
