extends MenusTestCase
## The main menu and its home screen (M16; UI_DESIGN 2.4, 4.1, 4.2, 4.3, 4.20, 4.24; DECISIONS S5, S6, S7, U1), run
## as the real App.MENU_SCENE with a memory save and a fake clock: the default focus and the button order, the letter
## keys, Esc and F1, the daily card in each state (checking, online, offline, completed, ironman, the countdown and
## the switch at midnight, Retry), what Daily and the random dialog start, the startup notices, the run summary shown
## first, and the regular, compact and tall layouts.


func test_the_menu_opens_home_with_the_focus_on_daily() -> void:
	make_profile("Aria", &"body.human_f", false, 7, [], 0, "", 1_000)
	make_profile("Borin", &"body.dwarf_m", false, 2, [], 0, "", 2_000)
	await open_menu()
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	assert_eq(menu.selected_profile_name(), "Borin", "the most recently played character is selected")
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_DAILY), "4.2: focus on Daily with a character")
	assert_eq(home().character_texts(), PackedStringArray(["Borin", "Level 2 · Dwarf (male)",
			"No daily completed yet"]))
	assert_eq(home().hints_text(), HomeScreen.KEY_HINTS)


func test_the_last_runs_character_is_selected_again() -> void:
	make_profile("Aria", &"body.human_f", false, 1, [], 0, "", 1_000)
	make_profile("Borin", &"body.dwarf_m", false, 1, [], 0, "", 2_000)
	App.selection = RunSelection.make("Aria", &"dungeon.basicruins", 5, Enums.DungeonKind.RANDOM)
	await open_menu()
	assert_eq(menu.selected_profile_name(), "Aria")


func test_without_a_character_daily_and_random_wait_and_c_creates_one() -> void:
	await open_menu()
	var daily := home().button(HomeScreen.BUTTON_DAILY)
	assert_true(daily.disabled)
	assert_true(home().button(HomeScreen.BUTTON_RANDOM).disabled)
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_CHARACTERS), "4.2: else focus on Characters")
	assert_true(home().hints_text().begins_with("CREATE A CHARACTER FIRST (C)"))
	assert_eq(home().character_texts(), PackedStringArray(["No character yet. Press C to create one."]))
	await press_key(KEY_D)
	assert_true(started.is_empty(), "D does nothing without a character")
	await press_key(KEY_C)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CREATE, "Characters opens creation directly")
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME, "Esc goes back to where creation was opened from")
	await wait_frames(2)
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_CHARACTERS))


func test_up_and_down_follow_the_button_order_and_skip_disabled_buttons() -> void:
	make_profile("Aria")
	await open_menu()
	var order: Array[Control] = []
	for id: StringName in HomeScreen.BUTTON_ORDER:
		order.append(home().button(id))
	for i in order.size():
		assert_eq(focus_owner(), order[i], "Down #%d" % i)
		await press_key(KEY_DOWN)
	assert_eq(focus_owner(), order[0], "Down from Characters wraps to Daily")
	await press_key(KEY_UP)
	assert_eq(focus_owner(), order[order.size() - 1], "Up from Daily wraps to Characters")
	SaveManager.delete_profile("Aria")
	menu.select_profile("")
	home().refresh()
	home().button(HomeScreen.BUTTON_CHARACTERS).grab_focus()
	await press_key(KEY_UP)
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_LIBRARY), "Up from Characters: the Library, enabled without"
			+ " a character (BC20)")
	await press_key(KEY_UP)
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_CHARACTERS), "then it skips the disabled Abyss,"
			+ " Colosseum, Market, Guild, Random and Daily, and wraps back")
	await press_key(KEY_DOWN)
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_LIBRARY), "Down skips them too")


func test_letter_keys_and_enter_activate_the_buttons() -> void:
	make_profile("Aria")
	await open_menu()
	await press_key(KEY_S)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_SETTINGS)
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	await wait_frames(2)
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_DAILY),
			"back from Settings, the focus returns to the column (Settings is a footer button, UI_DESIGN 15.2)")
	await press_key(KEY_C)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CHARACTERS)
	await press_key(KEY_ESCAPE)
	await press_key(KEY_Q)
	assert_eq(quits, 1, "Q quits at once (no run can be in progress)")
	await press_key(KEY_R)
	assert_true(Overlay.top_modal() is RandomDungeonDialog, "R opens the random dungeon dialog")
	await press_key(KEY_ESCAPE)
	assert_false(Overlay.has_modal(), "Esc cancels it")
	await wait_frames(2)
	await click_control(home().button(HomeScreen.BUTTON_QUIT))
	assert_eq(quits, 2, "a click on the footer's Quit quits")
	await press_key(KEY_A)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_COLOSSEUM, "A opens the Colosseum")
	await press_key(KEY_ESCAPE)
	await wait_frames(2)
	home().button(HomeScreen.BUTTON_CHARACTERS).grab_focus()
	await press_key(KEY_ENTER)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CHARACTERS, "Enter activates the focused button")


func test_esc_does_nothing_on_home() -> void:
	make_profile("Aria")
	await open_menu()
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	assert_eq(quits, 0, "a stray Esc never quits")
	assert_false(Overlay.has_modal())


func test_f1_opens_help_and_f1_closes_it() -> void:
	make_profile("Aria")
	await open_menu()
	await press_key(KEY_F1)
	assert_true(Overlay.top_modal() is HelpOverlay, "F1 opens Help over the menu")
	await press_key(KEY_D)
	assert_true(started.is_empty(), "keys never reach the screen under a modal")
	await press_key(KEY_F1)
	assert_false(Overlay.has_modal(), "F1 closes it")
	await wait_frames(2)
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_DAILY), "the focus comes back")
	await press_key(KEY_SLASH, true)
	assert_true(Overlay.top_modal() is HelpOverlay, "? opens it too")
	await press_key(KEY_ESCAPE)
	assert_false(Overlay.has_modal(), "Esc closes it")


func test_daily_starts_the_run_with_the_trusted_date_and_network_state() -> void:
	make_profile("Aria")
	await open_menu()
	await press_key(KEY_D)
	assert_eq(started.size(), 1)
	var selection := started[0]
	assert_eq(selection.profile_name, "Aria")
	assert_eq(selection.config_id, DB.config.default_run.id)
	assert_eq(selection.run_seed, 20261023, "DailySeed.from_date of the clock's UTC date")
	assert_eq(selection.kind, Enums.DungeonKind.DAILY)
	assert_true(selection.from_network)
	assert_eq(selection.date_text, "2026-10-23")
	clock.online = false
	home().refresh()
	await press_key(KEY_D)
	assert_false(started[1].from_network, "offline: the offline multiplier and visit id (S6)")
	assert_eq(started[1].dungeon_id(), daily_id(false))
	clock.busy = true
	home().refresh()
	await press_key(KEY_D)
	assert_eq(started.size(), 2, "Daily waits while the date is checked")


func test_the_daily_card_online_and_completed() -> void:
	make_profile("Aria")
	await open_menu()
	var lines := home().daily_lines()
	assert_eq(lines[0], "Fri 23 Oct 2026 ONLINE XP ×10")
	assert_eq(lines[1], "Basic Ruins · 6 floors", "a weekday daily's six floors (milestone 22 step 2, LV7)")
	assert_eq(lines[2], "Not completed yet · 3 contracts posted", "the contracts (UI_DESIGN 13.2, phase 2)")
	assert_eq(lines[3], "Next daily in 13:42:05")
	assert_eq(lines[4], "", "no ironman line")
	assert_eq(home().button(HomeScreen.BUTTON_DAILY).text, "Daily dungeon")
	assert_false(home().retry_button().visible)
	var profile := SaveManager.get_profile("Aria")
	profile.visited.append(daily_id(true))
	assert_eq(SaveManager.commit_run(profile, []), "")
	await wait_frames(1)
	lines = home().daily_lines()
	assert_eq(lines[0], "Fri 23 Oct 2026 ONLINE DONE XP ×10")
	assert_eq(lines[2], "Completed today: a replay saves nothing")
	assert_eq(home().button(HomeScreen.BUTTON_DAILY).text, "Replay today's daily")


func test_the_daily_card_offline_and_completed_offline() -> void:
	make_profile("Aria", &"body.human_f", false, 1, [daily_id(true)])
	clock.online = false
	await open_menu()
	var lines := home().daily_lines()
	assert_eq(lines[0], "Fri 23 Oct 2026 OFFLINE XP ×1", "the online completion is not the offline one")
	assert_eq(lines[1], "Using your system clock")
	assert_eq(lines[2], "Offline runs are recorded separately · 3 contracts posted")
	assert_eq(home().button(HomeScreen.BUTTON_DAILY).text, "Daily dungeon (offline)")
	assert_true(home().retry_button().visible, "Retry (click only)")
	assert_eq(home().retry_button().focus_mode, Control.FOCUS_NONE)
	var profile := SaveManager.get_profile("Aria")
	profile.visited.append(daily_id(false))
	assert_eq(SaveManager.commit_run(profile, []), "")
	await wait_frames(1)
	lines = home().daily_lines()
	assert_eq(lines[0], "Fri 23 Oct 2026 OFFLINE DONE XP ×1")
	assert_eq(lines[2], "Completed offline today: a replay saves nothing")
	assert_eq(home().button(HomeScreen.BUTTON_DAILY).text, "Replay offline daily")


func test_the_daily_card_while_checking_and_retry() -> void:
	make_profile("Aria", &"body.human_f", true)
	clock.online = false
	await open_menu()
	assert_eq(home().daily_lines()[4], "Ironman: a death deletes Aria", "ironman adds line 5")
	# Milestone 22 step 2 (UI_DESIGN 34.6): and the ladder strip under the lines.
	assert_eq(home().part_rect(&"daily_card").size.y, HomeScreen.DAILY_CARD_HEIGHT + HomeScreen.DAILY_LINE_STEP
			+ DailyLadder.HEIGHT + HomeScreen.LADDER_GAP)
	home().retry_button().confirmed.emit()
	assert_eq(clock.fetches, 1, "Retry asks for the date again")
	var lines := home().daily_lines()
	assert_eq(lines[0], "Fri 23 Oct 2026", "the system date while checking")
	assert_eq(lines[1], "Checking the date…")
	assert_eq(lines[2], "")
	var daily := home().button(HomeScreen.BUTTON_DAILY)
	assert_eq(daily.text, "Checking…")
	assert_true(daily.disabled)
	clock.finish(true)
	await wait_frames(1)
	assert_eq(home().daily_lines()[0], "Fri 23 Oct 2026 ONLINE XP ×10", "the network answer arrives")
	assert_false(daily.disabled)


func test_the_countdown_ticks_and_the_daily_switches_at_midnight() -> void:
	make_profile("Aria", &"body.human_f", false, 1, [MenuText.daily_id(&"dungeon.basicruins",
			{"year": 2026, "month": 10, "day": 23}, true)])
	await open_menu()
	assert_eq(home().daily_lines()[2], "Completed today: a replay saves nothing")
	clock.seconds_left = 5
	await wait_seconds(1.15)
	assert_eq(home().daily_lines()[3], "Next daily in 0:05", "refreshed every second")
	clock.date = {"year": 2026, "month": 10, "day": 24, "hour": 0, "minute": 0, "second": 1}
	clock.seconds_left = 86399
	await wait_seconds(1.15)
	var lines := home().daily_lines()
	# The new day is a Saturday: a weekend daily (UI_DESIGN 23.2), whose Daily asks first (23.3).
	assert_eq(lines[0], "Sat 24 Oct 2026 ONLINE XP ×10 WEEKEND", "the new daily shows by itself")
	assert_eq(lines[2], "Not completed yet · 3 contracts posted")
	await press_key(KEY_D)
	assert_not_null(home().weekend_dialog(), "the weekend confirmation")
	await pass_grace()
	await press_key(KEY_ENTER)
	assert_eq(started[0].run_seed, 20261024)


func test_the_random_dialog_starts_a_typed_seed() -> void:
	make_profile("Aria", &"body.human_f", false, 1, ["dungeon.basicruins#42"])
	await open_menu()
	await press_key(KEY_R)
	var dialog := Overlay.top_modal() as RandomDungeonDialog
	assert_not_null(dialog)
	var field := dialog.seed_field()
	assert_eq(focus_owner(), field, "the seed field has the focus")
	assert_true(bool(RandomDungeonDialog.parse_seed(field.text)["ok"]), "prefilled with a fresh seed")
	await press_key(KEY_ENTER)
	assert_true(started.is_empty(), "Enter is ignored during the 0.25 s grace")
	dialog.set_seed(42)
	assert_eq(dialog.warning_text(), "Aria already completed this seed: a replay saves nothing.")
	field.text = "2147483648"
	field.text_changed.emit(field.text)
	assert_eq(dialog.error_text(), RandomDungeonDialog.INVALID_TEXT)
	assert_true(dialog.start_button().disabled)
	field.text = "-77"
	field.text_changed.emit(field.text)
	assert_eq(dialog.error_text(), "")
	assert_eq(dialog.warning_text(), "", "only a completed seed warns")
	await pass_grace()
	await press_key(KEY_N)
	assert_ne(field.text, "-77", "N rolls a new seed")
	field.text = "-77"
	field.text_changed.emit(field.text)
	field.grab_focus()
	await press_key(KEY_ENTER)
	assert_eq(started.size(), 1)
	assert_eq(started[0].run_seed, -77)
	assert_eq(started[0].kind, Enums.DungeonKind.RANDOM)
	assert_false(started[0].from_network)
	assert_eq(started[0].date_text, "")
	await wait_frames(1)
	assert_false(Overlay.has_modal(), "the dialog closed")


func test_typing_in_the_seed_field_keeps_only_a_seed() -> void:
	make_profile("Aria")
	await open_menu()
	var dialog := menu.open_random_dialog(SaveManager.get_profile("Aria"))
	var field := dialog.seed_field()
	field.text = "12x-3"
	field.text_changed.emit(field.text)
	assert_eq(field.text, "123")
	assert_eq(field.max_length, 11)
	dialog.cancel()


func test_startup_notices_show_first_in_order() -> void:
	make_profile("Aria")
	App.push_notice(&"save_recovered", "Save recovered", "The backup was loaded.", &"warning")
	App.push_notice(&"save_reset", "New save started", "A new save was started.", &"danger", "C:/saves")
	await open_menu()
	var first := menu.notice_dialog()
	assert_not_null(first)
	assert_eq(first.spec.title, "Save recovered")
	assert_eq(menu.pending_notices(), 1)
	assert_null(first.button_node(&"folder"), "no folder, no [Open folder]")
	assert_eq(focus_owner(), first.button_node(&"ok"), "focus on OK")
	await pass_grace()
	await press_key(KEY_ESCAPE)
	await wait_frames(2)
	var second := menu.notice_dialog()
	assert_not_null(second, "the next notice follows")
	assert_eq(second.spec.title, "New save started")
	second.press(&"folder")
	assert_eq(opened_folders, PackedStringArray(["C:/saves"]), "[Open folder] calls OS.shell_open")
	assert_true(Overlay.has_modal(), "and keeps the notice open")
	await pass_grace()
	await press_key(KEY_ENTER)
	await wait_frames(2)
	assert_false(Overlay.has_modal())
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_DAILY), "then the screen takes the focus")


func test_the_summary_comes_first_and_continue_clears_it() -> void:
	make_profile("Aria")
	make_profile("Borin", &"body.dwarf_m", false, 1, [], 0, "", 5_000)
	var result := RunResult.new()
	result.end = Enums.RunEnd.DIED
	result.profile_name = "Aria"
	result.cause_of_death = "the Goblin's Claw"
	App.last_result = result
	await open_menu()
	assert_eq(menu.current_screen(), MainMenu.SCREEN_SUMMARY)
	await wait_frames(2)
	assert_eq(focus_owner(), (menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen).button(&"continue"))
	await press_key(KEY_ENTER)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	assert_null(App.last_result, "Continue clears App.last_result")
	assert_eq(menu.selected_profile_name(), "Aria", "the run's character stays selected")


func test_after_an_ironman_deletion_no_character_is_selected() -> void:
	make_profile("Borin", &"body.dwarf_m")
	var result := RunResult.new()
	result.end = Enums.RunEnd.DIED
	result.profile_name = "Iron"
	result.profile_deleted = true
	App.last_result = result
	await open_menu()
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME, "Esc = Continue")
	assert_eq(menu.selected_profile_name(), "")
	assert_eq(home().character_texts(), PackedStringArray(["No character selected. Press C to choose one."]))
	assert_true(home().hints_text().begins_with("CHOOSE A CHARACTER FIRST (C)"))


func test_the_regular_layout_at_960_by_540() -> void:
	make_profile("Aria")
	await open_menu(Vector2i(960, 540))
	assert_false(home().is_compact())
	assert_eq(home().part_rect(&"logo"), Rect2(48, 40, 285, 60))
	assert_eq(home().part_rect(&"tagline").position, Vector2(48, 104))
	for k in HomeScreen.BUTTON_ORDER.size():
		var node := home().button(HomeScreen.BUTTON_ORDER[k])
		assert_eq(Rect2(node.position, node.size), Rect2(48, 140 + 42 * k, 260, 36))
	assert_eq(home().part_rect(&"character_card"), Rect2(552, 140, 360, 92))
	# Milestone 22 step 2 (UI_DESIGN 34.6): 91 + the ladder strip (30) and its gap (2).
	assert_eq(home().part_rect(&"daily_card"), Rect2(552, 244, 360, 123))
	assert_eq(home().part_rect(&"version").position, Vector2(48, 516))
	var hints := home().part_rect(&"hints")
	var help := home().part_rect(&"help")
	assert_eq(help.end.x, 912.0, "the hints line (ending with the Help button) right-aligned at BX + BW")
	var settings := home().button(HomeScreen.BUTTON_SETTINGS)
	var quit := home().button(HomeScreen.BUTTON_QUIT)
	assert_eq(quit.position.x + quit.size.x + HomeScreen.FOOTER_GAP, help.position.x, "Quit right before Help (15.2)")
	assert_eq(settings.position.x + settings.size.x + HomeScreen.FOOTER_GAP, quit.position.x, "Settings before Quit")
	assert_eq(settings.focus_mode, Control.FOCUS_NONE, "footer buttons are mouse targets")
	assert_eq(hints.end.x, settings.position.x - HomeScreen.HELP_GAP, "the key hints left of them")
	assert_eq(hints.position.y, 516.0, "the hints line at H - 24")
	assert_near(help.get_center().y, hints.get_center().y, 1.0, "the button centred on the line")
	assert_true(help.end.y <= 540.0, "inside the canvas")


func test_the_help_button_opens_help_with_the_mouse() -> void:
	# Wave-4 integration (DECISIONS U1 mouse-only play; the menus status proposal for 4.2): Help one click away.
	make_profile("Aria")
	await open_menu()
	var button := home().help_button()
	assert_not_null(button)
	assert_true(button.is_visible_in_tree())
	assert_eq(button.text, "Help")
	assert_eq(button.key_hint, "F1", "its key cap names the key")
	assert_eq(button.theme_type_variation, &"ActionButton", "styled by the theme")
	assert_eq(button.focus_mode, Control.FOCUS_NONE, "a mouse control, out of the focus chain")
	var rect := button.get_global_rect()
	mouse_motion(rect.get_center(), Vector2(1, 1), 0)
	click(rect.get_center())
	await wait_frames(1)
	assert_true(Overlay.top_modal() is HelpOverlay, "a click opens Help")
	var help := Overlay.top_modal() as HelpOverlay
	click(help.close_button().get_global_rect().get_center())
	await wait_frames(2)
	assert_false(Overlay.has_modal(), "and its close button closes it: mouse only")
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_DAILY), "the menu keeps its focus")


func test_the_market_card_joins_the_right_column() -> void:
	# Milestone 18 step 3 (DECISIONS SK11 as amended, UI_DESIGN 31.5): on canvases at least 540 tall the Market today
	# card sits 8 px under the Guild card at the column's width; at 960×540 it fits only under the compact Guild card
	# (the user's choice), so the Guild card takes that height.
	# Milestone 22 step 2 (UI_DESIGN 34.6): the Daily card's ladder strip makes it 32 px taller, so at 960×540 the card
	# fits under neither Guild card and keeps today's place beside the column's foot (SK11's "neither fits", as an
	# ironman hero's extra line did before); from 960×600 it fits under the compact one.
	make_profile("Aria")
	await open_menu(Vector2i(960, 540))
	var library_at_540 := home().button(HomeScreen.BUTTON_LIBRARY)
	assert_eq(home().part_rect(&"market_card"), Rect2(library_at_540.position.x + HomeScreen.BUTTON_SIZE.x + 8,
			library_at_540.position.y, HomeScreen.MARKET_SIDE_WIDTH, HomeScreen.MARKET_CARD_HEIGHT),
			"960×540: beside the column's foot")
	assert_eq(home().part_rect(&"guild_card").size.y, float(home().guild_card_height()))
	await open_menu(Vector2i(960, 600))
	var card := home().part_rect(&"market_card")
	assert_ne(card, Rect2(), "today's Market card shows")
	assert_eq(home().part_rect(&"guild_card"), Rect2(552, 409, 360, HomeScreen.GUILD_CARD_SHORT),
			"the Guild card takes its compact height")
	assert_eq(card, Rect2(552, 493, 360, HomeScreen.MARKET_CARD_HEIGHT), "under it, at the right column's width")
	assert_true(card.end.y <= home().bottom_row_top(), "above the footer row")
	# With room for both, the whole Guild card stays.
	await open_menu(Vector2i(1280, 720))
	var guild := home().part_rect(&"guild_card")
	card = home().part_rect(&"market_card")
	assert_eq(guild.size.y, float(home().guild_card_height()), "a tall canvas keeps the whole Guild card")
	assert_eq(card, Rect2(guild.position.x, guild.end.y + HomeScreen.MARKET_CARD_GAP, 360,
			HomeScreen.MARKET_CARD_HEIGHT))
	assert_true(card.end.y <= home().bottom_row_top())
	# Shorter than 540 the card keeps its place of UI_DESIGN 20.2: beside the column's foot, level with Library.
	await open_menu(Vector2i(960, 520))
	assert_false(home().is_compact())
	var library := home().button(HomeScreen.BUTTON_LIBRARY)
	assert_eq(home().part_rect(&"market_card"), Rect2(library.position.x + HomeScreen.BUTTON_SIZE.x + 8,
			library.position.y, HomeScreen.MARKET_SIDE_WIDTH, HomeScreen.MARKET_CARD_HEIGHT))
	assert_eq(home().part_rect(&"guild_card").size.y, float(home().guild_card_height()))
	# Compact canvases have no room for it (as before).
	await open_menu(Vector2i(800, 450))
	assert_eq(home().part_rect(&"market_card"), Rect2())


func test_the_logo_and_the_focus_pointer_are_painted() -> void:
	# Milestone 18 step 3 (DECISIONS SK9, SK10; UI_DESIGN 31.5): the logo is the painted wordmark at the old label's
	# box (the texture 1 px beyond it), and the focused button's texture hangs the gold pointer 10 px to its left.
	make_profile("Aria")
	await open_menu(Vector2i(800, 450))
	var logo := home().get_node("Logo") as TextureRect
	assert_not_null(logo)
	assert_eq(logo.texture.resource_path, HomeScreen.LOGO_PATH)
	assert_eq(Rect2(logo.position, logo.size), Rect2(31, 27, 287, 62), "its box at (BX, 28), 1 px of border")
	assert_eq(home().part_rect(&"logo"), Rect2(32, 28, 285, 60), "the box of UI_DESIGN 4.2")
	var daily := home().button(HomeScreen.BUTTON_DAILY)
	assert_eq(focus_owner(), daily)
	# Milestone 21 step 1 (UI_DESIGN 33.2): the theme's focus box is split at run time: its pointer's 10 columns are
	# drawn by HomeScreen's pointer (so it can slide in), the button keeps the rest, the same pixels at the same place.
	home()._process(0.0)
	var focus := daily.get_theme_stylebox(&"focus") as StyleBoxTexture
	assert_not_null(focus, "a painted focus texture")
	var pointer := home().pointer()
	assert_true(pointer.visible, "the pointer shows with the focus")
	assert_eq(pointer.size.x, 10.0, "the pointer hangs 10 px left of the button")
	assert_eq(pointer.position.x - UiMotion.visual_offset(daily).x, daily.position.x - 10.0)
	assert_true(daily.position.x - pointer.size.x >= 0.0, "inside the canvas at 800×450 (31.7)")
	assert_eq(focus.expand_margin_left, 0.0, "the button's own box starts at its edge")
	assert_eq(focus.region_rect.position.x, 10.0, "after the pointer's columns")
	assert_eq(focus.texture_margin_left, 207.0 - 10.0, "the 160-px glow is drawn 1:1")
	var guild := home().button(HomeScreen.BUTTON_GUILD).get_theme_stylebox(&"focus") as StyleBoxTexture
	assert_eq(guild.texture.get_image().get_data(), focus.texture.get_image().get_data(),
			"the Guild button's focus looks the same")
	assert_eq(guild.expand_margin_left, 10.0, "the theme's box, whole until the Guild button takes the focus")


func test_the_compact_layout_at_800_by_450() -> void:
	make_profile("Aria")
	await open_menu(Vector2i(800, 450))
	assert_true(home().is_compact())
	assert_eq(home().part_rect(&"logo").position, Vector2(32, 28))
	assert_eq(home().button(HomeScreen.BUTTON_DAILY).position, Vector2(32, 100),
			"compact: the column starts at 100, the tagline gives way (UI_DESIGN 20.2)")
	assert_eq(home().button(HomeScreen.BUTTON_CHARACTERS).position, Vector2(32, 100 + 40 * 7),
			"eight buttons (UI_DESIGN 20.2): the column ends at 416")
	assert_eq(home().part_rect(&"character_card").position, Vector2(408, 124))
	assert_eq(home().part_rect(&"daily_card").position, Vector2(408, 228))
	assert_eq(home().part_rect(&"version").position, Vector2(32, 426))


func test_taller_canvases_centre_the_block() -> void:
	make_profile("Aria")
	await open_menu(Vector2i(1280, 720))
	assert_eq(home().y_offset(), 90)
	assert_eq(home().button(HomeScreen.BUTTON_DAILY).position, Vector2(208, 230), "BX centres a 864-px block")
	assert_eq(home().part_rect(&"character_card").position, Vector2(712, 230))
	assert_eq(home().part_rect(&"version").position, Vector2(208, 696), "bottom rows keep their place")


func test_daily_takes_the_focus_when_the_startup_date_arrives() -> void:
	make_profile("Aria")
	clock.busy = true
	await open_menu()
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_CHARACTERS), "Daily waits for the date")
	clock.finish(true)
	await wait_frames(1)
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_DAILY), "the focus Daily should have had")
	clock.busy = true
	home().refresh()
	home().button(HomeScreen.BUTTON_MARKET).grab_focus()
	clock.finish(false)
	await wait_frames(1)
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_MARKET), "never taken from where the player went")
