extends MenusTestCase
## Whole menu sessions played as a player would (wave 5; UI_DESIGN Appendix B item 11, 4.2-4.5, 6.3; DECISIONS U1,
## S6, S7): one keyboard-only and one mouse-only session from character creation to Quit through the real focus chain
## and real clicks (create, daily, random, rename, hold to delete), a twelve-character list that scrolls with the keys
## and the wheel (4.4: four cards visible at 450), the fullscreen keys on the menu (F11, Alt+Enter: "everywhere",
## below the modals), and the random dialog refusing a daily's seed (a typed date would be that day's daily).

const SettingsScript := preload("res://scripts/game/settings.gd")
const TEST_FILE := "user://test_menus_sessions.cfg"
## Twelve stored characters, newest first.
const LIST_NAMES: Array[String] = ["Aria", "Borin", "Cedric", "Dara", "Eldrin", "Fenna", "Garrick", "Hilda", "Ivo",
		"Jora", "Kael", "Liora"]

## A Settings instance of its own (its own file) that the menu's fullscreen toggle writes.
var custom: SettingsScript = null


func before_each() -> void:
	await super()
	if FileAccess.file_exists(TEST_FILE):
		DirAccess.remove_absolute(TEST_FILE)
	custom = SettingsScript.new()
	custom.file_path = TEST_FILE
	custom.load_settings()


func after_each() -> void:
	if custom != null:
		custom.free()
		custom = null
	if FileAccess.file_exists(TEST_FILE):
		DirAccess.remove_absolute(TEST_FILE)
	await super()


func _characters() -> CharacterSelectScreen:
	return menu.screen_node(MainMenu.SCREEN_CHARACTERS) as CharacterSelectScreen


func _create() -> CharacterCreateScreen:
	return menu.screen_node(MainMenu.SCREEN_CREATE) as CharacterCreateScreen


func _window_mode() -> int:
	return int(custom.get_value(SettingsScript.WINDOW_MODE))


# Pushes [param ticks] wheel steps at [param pos] (down or up).
func _wheel(pos: Vector2, down: bool, ticks: int) -> void:
	for _i in ticks:
		for pressed: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = pos
			event.global_position = pos
			event.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
			event.factor = 1.0
			event.pressed = pressed
			tree.root.push_input(event)
		await wait_frames(1)


# How many of [param cards] lie wholly inside [param scroll]'s visible rect.
static func _fully_visible(scroll: ScrollContainer, cards: Array[ProfileCard]) -> int:
	var view := scroll.get_global_rect()
	var count := 0
	for card: ProfileCard in cards:
		if view.encloses(card.get_global_rect()):
			count += 1
	return count


# --- Keyboard only -------------------------------------------------------------------------------------------------


func test_a_keyboard_only_session_from_creation_to_quit() -> void:
	await open_menu()
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_CHARACTERS), "an empty save starts on Characters")
	await press_key(KEY_C)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CREATE, "C opens creation directly")
	var create := _create()
	await wait_frames(1)
	assert_eq(focus_owner(), create.name_field())
	await type_text("Kestrel")
	assert_eq(create.name_field().text, "Kestrel")
	var bodies := DB.config.bodies
	await press_key(KEY_DOWN)
	assert_eq(focus_owner(), create.body_thumbs()[0], "Down enters the body grid")
	await press_key(KEY_RIGHT)
	await press_key(KEY_RIGHT)
	assert_eq(create.chosen_body_id(), bodies[2].id, "the arrows choose the body")
	await press_key(KEY_TAB)
	assert_eq(focus_owner(), create.class_buttons()[0], "Tab: the class row (UI_DESIGN 29.2)")
	await press_key(KEY_RIGHT)
	assert_eq(create.chosen_class().id, &"class.archer", "the arrows choose the class")
	await press_key(KEY_TAB)
	assert_eq(focus_owner(), create.kit_entries()[0], "Tab: the kit")
	await press_key(KEY_TAB)
	assert_eq(focus_owner(), create.ironman_box(), "Tab: Ironman")
	await press_key(KEY_ENTER)
	assert_true(create.ironman_box().button_pressed, "Enter ticks Ironman")
	await press_key(KEY_TAB)
	await press_key(KEY_TAB)
	assert_eq(focus_owner(), create.create_button(), "Tab, Tab: Create")
	await press_key(KEY_ENTER)
	var created := SaveManager.get_profile("Kestrel")
	assert_not_null(created, "Enter on Create creates")
	if created == null:
		return
	assert_eq(created.body_id, String(bodies[2].id))
	assert_true(created.ironman)
	assert_eq(created.equipment.size(), 3, "the kit is granted (S2)")
	assert_eq(created.hero_class, "class.archer", "with the class the arrows chose (AT18)")
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	await wait_frames(1)
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_DAILY))
	await press_key(KEY_D)
	assert_eq(started.size(), 1, "D starts the daily")
	if started.size() != 1:
		return
	assert_eq(started[0].kind, Enums.DungeonKind.DAILY)
	assert_eq(started[0].profile_name, "Kestrel")
	await press_key(KEY_R)
	var dialog := Overlay.top_modal() as RandomDungeonDialog
	assert_not_null(dialog, "R opens the random dungeon dialog")
	await pass_grace()
	var rolled := RandomDungeonDialog.parse_seed(dialog.seed_field().text)
	await press_key(KEY_ENTER)
	assert_eq(started.size(), 2, "Enter starts the rolled seed")
	if started.size() != 2:
		return
	assert_eq(started[1].kind, Enums.DungeonKind.RANDOM)
	assert_eq(started[1].run_seed, int(rolled["value"]))
	assert_eq(started[1].profile_name, "Kestrel")
	await wait_frames(2)
	assert_false(Overlay.has_modal())
	await press_key(KEY_C)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CHARACTERS, "C opens the list now that a character exists")
	await press_key(KEY_F2)
	var rename := _characters().open_dialog()
	assert_not_null(rename, "F2 renames")
	await wait_frames(1)
	await type_text("Wren")
	await pass_grace()
	await press_key(KEY_ENTER)
	await wait_frames(2)
	assert_null(SaveManager.get_profile("Kestrel"))
	assert_not_null(SaveManager.get_profile("Wren"), "typed over the selected name and saved with Enter")
	assert_eq(menu.selected_profile_name(), "Wren")
	await press_key(KEY_DELETE)
	var doomed := _characters().open_dialog()
	assert_not_null(doomed, "Del deletes")
	if doomed == null:
		return
	await wait_frames(1)
	assert_eq(focus_owner(), doomed.button_node(&"keep"))
	await pass_grace()
	await press_key(KEY_RIGHT)
	assert_eq(focus_owner(), doomed.button_node(&"delete"), "Right reaches Hold to delete")
	await hold_key(KEY_ENTER, 1.25)
	await wait_frames(2)
	assert_null(SaveManager.get_profile("Wren"), "holding Enter for a second deletes")
	assert_true(SaveManager.profiles().is_empty())
	assert_false(Overlay.has_modal())
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	await press_key(KEY_Q)
	assert_eq(quits, 1, "Q quits")


# --- Mouse only ----------------------------------------------------------------------------------------------------


func test_a_mouse_only_session_from_creation_to_quit() -> void:
	await open_menu()
	await click_control(home().button(HomeScreen.BUTTON_CHARACTERS))
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CREATE, "a click on Characters opens creation")
	var create := _create()
	await click_control(create.dice_button())
	var suggested := create.name_field().text
	assert_ne(suggested, "", "the dice names the character: no key needed")
	assert_eq(create.validation()["text"], MenuText.NAME_AVAILABLE)
	var bodies := DB.config.bodies
	await click_control(create.body_thumbs()[4])
	assert_eq(create.chosen_body_id(), bodies[4].id, "a click chooses the body")
	await click_control(create.ironman_box())
	assert_true(create.ironman_box().button_pressed, "a click ticks Ironman")
	await click_control(create.create_button())
	var created := SaveManager.get_profile(suggested)
	assert_not_null(created, "a click on Create creates")
	if created == null:
		return
	assert_eq(created.body_id, String(bodies[4].id))
	assert_true(created.ironman)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	await click_control(home().button(HomeScreen.BUTTON_DAILY))
	assert_eq(started.size(), 1, "a click on Daily starts it")
	if started.size() != 1:
		return
	assert_eq(started[0].kind, Enums.DungeonKind.DAILY)
	await click_control(home().button(HomeScreen.BUTTON_RANDOM))
	var dialog := Overlay.top_modal() as RandomDungeonDialog
	assert_not_null(dialog, "a click on Random opens its dialog")
	if dialog == null:
		return
	await pass_grace()
	var rolled := dialog.seed_field().text
	await click_control(dialog.new_seed_button())
	assert_ne(dialog.seed_field().text, rolled, "New seed rolls another one")
	var new_seed := int(RandomDungeonDialog.parse_seed(dialog.seed_field().text)["value"])
	await click_control(dialog.start_button())
	assert_eq(started.size(), 2, "a click on Start starts it")
	if started.size() != 2:
		return
	assert_eq(started[1].kind, Enums.DungeonKind.RANDOM)
	assert_eq(started[1].run_seed, new_seed)
	await wait_frames(2)
	await click_control(home().button(HomeScreen.BUTTON_CHARACTERS))
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CHARACTERS)
	await click_control(_characters().action_button(&"rename"))
	var rename := _characters().open_dialog()
	assert_not_null(rename, "a click on Rename opens its dialog")
	if rename == null:
		return
	await wait_frames(1)
	await type_text("Quillon")
	await pass_grace()
	await click_control(rename.button_node(&"rename"))
	await wait_frames(2)
	assert_null(SaveManager.get_profile(suggested))
	assert_not_null(SaveManager.get_profile("Quillon"), "a click on the dialog's Rename saves")
	await click_control(_characters().action_button(&"delete"))
	var doomed := _characters().open_dialog()
	assert_not_null(doomed, "a click on Delete opens its dialog")
	if doomed == null:
		return
	await pass_grace()
	await hold_click(doomed.button_node(&"delete"), 1.25)
	await wait_frames(2)
	assert_null(SaveManager.get_profile("Quillon"), "holding the mouse on Hold to delete for a second deletes")
	assert_false(Overlay.has_modal())
	await click_control(_characters().action_button(&"back"))
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME, "a click on Back")
	await click_control(home().button(HomeScreen.BUTTON_QUIT))
	assert_eq(quits, 1, "a click on Quit quits")


# --- A long list ---------------------------------------------------------------------------------------------------


func test_a_long_character_list_scrolls_with_the_keys_and_the_wheel() -> void:
	for i in LIST_NAMES.size():
		make_profile(LIST_NAMES[i], &"body.human_f", false, 1, [], 0, "", 100_000 - i * 100)
	await open_menu(Vector2i(800, 450))
	await press_key(KEY_C)
	await wait_frames(2)
	var screen := _characters()
	var scroll := screen.list_scroll()
	var cards := screen.cards()
	assert_eq(cards.size(), LIST_NAMES.size())
	assert_eq(focus_owner(), cards[0], "the newest character is selected")
	assert_eq(scroll.scroll_vertical, 0)
	assert_eq(_fully_visible(scroll, cards), 4, "4.4: four cards visible at 450, then scrolling")
	for _i in LIST_NAMES.size() - 1:
		await press_key(KEY_DOWN)
	await wait_frames(2)
	var last := cards[cards.size() - 1]
	assert_eq(focus_owner(), last, "Down reaches the last card")
	assert_eq(screen.selected_name(), LIST_NAMES[LIST_NAMES.size() - 1])
	assert_true(scroll.scroll_vertical > 0, "the list scrolled")
	assert_true(scroll.get_global_rect().encloses(last.get_global_rect()), "the focused card is in view")
	var centre := scroll.get_global_rect().get_center()
	await _wheel(centre, false, 20)
	assert_eq(scroll.scroll_vertical, 0, "the wheel scrolls back to the top")
	assert_true(scroll.get_global_rect().encloses(cards[0].get_global_rect()))
	await click_control(cards[0])
	assert_eq(screen.selected_name(), LIST_NAMES[0], "a click selects")
	await _wheel(centre, true, 20)
	assert_true(scroll.get_global_rect().encloses(last.get_global_rect()), "the wheel reaches the last card")
	var at := last.get_global_rect().get_center()
	mouse_motion(at, Vector2(1, 1), 0)
	mouse_button(at, MOUSE_BUTTON_LEFT, true, true)
	mouse_button(at, MOUSE_BUTTON_LEFT, false)
	await wait_frames(1)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME, "a double click plays")
	assert_eq(menu.selected_profile_name(), LIST_NAMES[LIST_NAMES.size() - 1])


# --- Fullscreen ----------------------------------------------------------------------------------------------------


func test_f11_and_alt_enter_toggle_fullscreen_on_the_menu() -> void:
	make_profile("Aria")
	await open_menu()
	menu.settings = custom
	assert_eq(_window_mode(), SettingsScript.WINDOW_MAXIMIZED)
	await press_key(KEY_F11)
	assert_eq(_window_mode(), SettingsScript.WINDOW_FULLSCREEN, "F11 on the home screen")
	await press_key(KEY_F11)
	assert_eq(_window_mode(), SettingsScript.WINDOW_MAXIMIZED, "F11 again")
	await press_alt_key(KEY_ENTER)
	assert_eq(_window_mode(), SettingsScript.WINDOW_FULLSCREEN, "Alt+Enter")
	assert_true(started.is_empty(), "Alt+Enter does not also press the focused Daily")
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_DAILY))
	custom.set_value(SettingsScript.WINDOW_MODE, SettingsScript.WINDOW_EXCLUSIVE)
	await press_key(KEY_F11)
	assert_eq(_window_mode(), SettingsScript.WINDOW_MAXIMIZED, "exclusive fullscreen goes back to the window")
	custom.set_value(SettingsScript.WINDOW_MODE, SettingsScript.WINDOW_WINDOWED)
	await press_key(KEY_F11)
	assert_eq(_window_mode(), SettingsScript.WINDOW_FULLSCREEN, "a normal window goes fullscreen")
	await press_key(KEY_S)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_SETTINGS)
	await press_key(KEY_F11)
	assert_eq(_window_mode(), SettingsScript.WINDOW_MAXIMIZED, "on the settings screen too")
	assert_false(Overlay.has_modal(), "with no keep-display question: the key is the player's own choice")


func test_the_fullscreen_keys_while_typing_and_under_a_modal() -> void:
	make_profile("Aria")
	await open_menu()
	menu.settings = custom
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(2)
	var create := _create()
	assert_eq(focus_owner(), create.name_field())
	await type_text("Wren")
	await press_alt_key(KEY_ENTER)
	assert_eq(_window_mode(), SettingsScript.WINDOW_FULLSCREEN, "Alt+Enter while typing a name")
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CREATE, "and it does not submit the name")
	assert_null(SaveManager.get_profile("Wren"))
	assert_eq(create.name_field().text, "Wren")
	await press_key(KEY_F11)
	assert_eq(_window_mode(), SettingsScript.WINDOW_MAXIMIZED, "F11 while typing")
	assert_eq(create.name_field().text, "Wren")
	await press_key(KEY_ESCAPE)
	await press_key(KEY_F1)
	assert_true(Overlay.top_modal() is HelpOverlay)
	await press_key(KEY_F11)
	assert_eq(_window_mode(), SettingsScript.WINDOW_MAXIMIZED, "below the modals only, as in the dungeon (6.4)")
	await press_key(KEY_ESCAPE)
	assert_false(Overlay.has_modal())
	await press_key(KEY_F11)
	assert_eq(_window_mode(), SettingsScript.WINDOW_FULLSCREEN, "and again once Help closed")


# --- A daily's seed in the random dialog ---------------------------------------------------------------------------


func test_the_random_dialog_refuses_a_dailys_seed() -> void:
	make_profile("Aria")
	await open_menu()
	await press_key(KEY_R)
	var dialog := Overlay.top_modal() as RandomDungeonDialog
	assert_not_null(dialog)
	if dialog == null:
		return
	assert_true(RandomDungeonDialog.daily_date_of(int(dialog.seed_field().text)).is_empty(),
			"the rolled seed is never a date")
	await pass_grace()
	var field := dialog.seed_field()
	assert_eq(focus_owner(), field)
	await type_text(str(DailySeed.from_dict(clock.current_date())))
	assert_eq(field.text, "20261023", "today's date (the fake clock's) typed over the rolled seed")
	assert_eq(dialog.error_text(), RandomDungeonDialog.DAILY_SEED_TEXT % "Fri 23 Oct 2026")
	assert_true(dialog.start_button().disabled)
	assert_eq(field.theme_type_variation, &"PixelLineEditError")
	await press_key(KEY_ENTER)
	assert_true(started.is_empty(), "today's daily cannot be played as a random run (it would use the daily up)")
	assert_eq(Overlay.top_modal(), dialog, "the dialog stays")
	dialog.try_start()
	assert_true(started.is_empty(), "Start refuses it too")
	for _i in 8:
		await press_key(KEY_BACKSPACE)
	await type_text("77")
	assert_eq(field.text, "77", "the field stays editable after the refused Enter")
	assert_eq(dialog.error_text(), "")
	dialog.set_seed(20261024)
	assert_eq(dialog.error_text(), RandomDungeonDialog.DAILY_SEED_TEXT % "Sat 24 Oct 2026",
			"tomorrow's daily cannot be learnt ahead either")
	for free_seed: int in [20261032, 19991231, 2026102, -20261023]:
		dialog.set_seed(free_seed)
		assert_eq(dialog.error_text(), "", "%d is no daily's seed" % free_seed)
		assert_false(dialog.start_button().disabled)
	await press_key(KEY_N)
	assert_true(RandomDungeonDialog.daily_date_of(int(field.text)).is_empty(), "New seed never rolls a date")
	dialog.set_seed(-20261023)
	assert_eq(focus_owner(), field)
	await press_key(KEY_ENTER)
	assert_eq(started.size(), 1, "one Enter starts a seed that is no date")
	if started.size() == 1:
		assert_eq(started[0].run_seed, -20261023)
		assert_eq(started[0].kind, Enums.DungeonKind.RANDOM)


func test_a_refused_enter_leaves_the_name_fields_editable() -> void:
	make_profile("Aria")
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(2)
	var create := _create()
	var field := create.name_field()
	assert_eq(focus_owner(), field)
	await type_text("aria")
	await press_key(KEY_ENTER)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CREATE, "a taken name creates nothing")
	assert_eq(create.validation()["variation"], &"DangerLabel")
	await type_text("na")
	assert_eq(field.text, "ariana", "typing goes on after the refused Enter")
	await press_key(KEY_ENTER)
	assert_not_null(SaveManager.get_profile("ariana"), "and one Enter creates")
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	menu.select_profile("Aria")
	menu.show_screen(MainMenu.SCREEN_CHARACTERS)
	await wait_frames(2)
	_characters().select("Aria")
	await press_key(KEY_F2)
	var rename := _characters().open_dialog()
	assert_not_null(rename)
	if rename == null:
		return
	await wait_frames(1)
	await pass_grace()
	await type_text("ariana")
	assert_true(rename.button_node(&"rename").disabled, "a taken name")
	await press_key(KEY_ENTER)
	assert_eq(Overlay.top_modal(), rename, "Enter on a taken name keeps the dialog")
	await type_text("x")
	var rename_field := rename.spec.focus_control as LineEdit
	assert_eq(rename_field.text, "arianax", "typing goes on after the refused Enter")
	await press_key(KEY_ENTER)
	await wait_frames(2)
	assert_not_null(SaveManager.get_profile("arianax"), "and one Enter renames")
	assert_null(SaveManager.get_profile("Aria"))


func test_play_this_seed_again_on_a_dated_seed_shows_the_refusal() -> void:
	make_profile("Aria")
	# A random run on a date-shaped seed (started before this rule, or by a tool): its replay meets the same refusal.
	var result := RunResult.new()
	result.end = Enums.RunEnd.LEFT_UNSAVED
	result.profile_name = "Aria"
	result.dungeon_name = "Basic Ruins"
	result.kind = Enums.DungeonKind.RANDOM
	result.floor_count = 2
	result.floors_reached = 1
	result.start_level = 1
	result.end_level = 1
	result.run_seed = 20261024
	result.xp_multiplier = 1.0
	App.last_result = result
	await open_menu()
	assert_eq(menu.current_screen(), MainMenu.SCREEN_SUMMARY)
	var summary := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	summary.replay_seed()
	var dialog := Overlay.top_modal() as RandomDungeonDialog
	assert_not_null(dialog)
	if dialog == null:
		return
	assert_eq(dialog.seed_field().text, "20261024")
	assert_eq(dialog.error_text(), RandomDungeonDialog.DAILY_SEED_TEXT % "Sat 24 Oct 2026")
	assert_true(dialog.start_button().disabled)
	dialog.cancel()
