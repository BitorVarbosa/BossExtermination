extends MenusTestCase
## The weekend daily's warning on screen (roadmap milestone 11, slice 2; DECISIONS WE9, WE10, WE16, WE18; UI_DESIGN 23;
## ARCHITECTURE §30.5), on the real main menu with a fake clock: the daily card's WEEKEND badge and line online and
## offline, the Daily button's chip, the confirmation (its lines by state, Esc and Enter, the focus), Try the daily
## again without it, party select's line and badge, the Roster tab's sized contracts, the HUD's dungeon tooltip, the
## leave dialog's line, the summary's mode line, and the layouts at 960×540 and 800×450.

const SATURDAY := {"year": 2026, "month": 11, "day": 28, "hour": 10, "minute": 17, "second": 55}
const SUNDAY := {"year": 2026, "month": 11, "day": 29, "hour": 10, "minute": 17, "second": 55}
const FRIDAY := {"year": 2026, "month": 11, "day": 27, "hour": 10, "minute": 17, "second": 55}

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null
	super.after_each()


func _dialog() -> GameDialog:
	return Overlay.top_modal() as GameDialog


func _lines_of(dialog: GameDialog) -> PackedStringArray:
	var out := PackedStringArray()
	if dialog != null:
		for line: Dictionary in dialog.spec.lines:
			out.append(str(line["text"]))
	return out


func test_the_card_and_the_daily_button_warn_on_a_weekend() -> void:
	make_profile("Aria")
	clock.date = SUNDAY.duplicate()
	await open_menu()
	var lines := home().daily_lines()
	assert_eq(lines[0], "Sun 29 Nov 2026 ONLINE XP ×10 WEEKEND", "the badge after the multiplier (23.2)")
	assert_eq(lines[1], "Basic Ruins · 9 floors: a long dungeon")
	assert_eq(home().daily_chip_text(), "9 FLOORS")
	clock.date = SATURDAY.duplicate()
	await wait_seconds(1.15)
	assert_eq(home().daily_lines()[1], "Basic Ruins · 9 floors: a long dungeon")
	assert_eq(home().daily_chip_text(), "9 FLOORS")
	clock.date = FRIDAY.duplicate()
	await wait_seconds(1.15)
	lines = home().daily_lines()
	assert_eq(lines[0], "Fri 27 Nov 2026 ONLINE XP ×10", "a weekday's card is unchanged")
	assert_eq(lines[1], "Basic Ruins · 6 floors", "a weekday's six floors (milestone 22 step 2, LV7)")
	assert_eq(home().daily_chip_text(), "")


func test_offline_the_weekend_line_replaces_the_clock_line() -> void:
	make_profile("Aria")
	clock.date = SUNDAY.duplicate()
	clock.online = false
	await open_menu()
	var lines := home().daily_lines()
	assert_eq(lines[0], "Sun 29 Nov 2026 OFFLINE XP ×1 WEEKEND")
	assert_eq(lines[1], "Basic Ruins · 9 floors: a long dungeon")
	assert_true(lines[2].begins_with("Offline runs are recorded separately"), "line 3 still says it is offline")
	assert_eq(home().daily_chip_text(), "", "the offline label leaves the chip no room (23.2)")


func test_daily_asks_first_on_a_weekend() -> void:
	make_profile("Aria")
	clock.date = SUNDAY.duplicate()
	await open_menu()
	await press_key(KEY_D)
	var dialog := _dialog()
	assert_not_null(dialog, "D opens the confirmation (WE9)")
	assert_true(started.is_empty(), "nothing starts before Go in")
	if dialog == null:
		return
	assert_eq(dialog.spec.title, WeekendText.TITLE)
	assert_eq(_lines_of(dialog)[0], "Sunday's daily has 9 floors against a weekday's 6.")
	assert_eq(dialog.get_viewport().gui_get_focus_owner(), dialog.button_node(WeekendText.GO_ID), "focus on Go in")
	await press_key(KEY_ESCAPE)
	assert_null(_dialog(), "Esc: Not now")
	assert_true(started.is_empty())
	await wait_frames(2)
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_DAILY), "the focus back on Daily (WE16)")
	await press_key(KEY_D)
	assert_not_null(_dialog(), "it asks every time")
	await pass_grace()
	await press_key(KEY_ENTER)
	assert_null(_dialog())
	assert_eq(started.size(), 1, "Go in starts the run")
	assert_eq(started[0].run_seed, 20261129)
	assert_eq(started[0].kind, Enums.DungeonKind.DAILY)


func test_a_weekday_daily_starts_at_once() -> void:
	make_profile("Aria")
	clock.date = FRIDAY.duplicate()
	await open_menu()
	await press_key(KEY_D)
	assert_null(_dialog(), "no confirmation on a weekday")
	assert_eq(started.size(), 1)


func test_the_confirmation_says_what_the_state_is() -> void:
	var sunday := WeekendText.size_of(20261129)
	var saturday := WeekendText.size_of(20261128)
	var state := {"multiplier": 10.0, "from_network": true, "done": false, "contracts": true, "ironman": "",
		"dungeon": DB.config.default_run}
	var lines := WeekendText.dialog_lines(sunday, state)
	var texts := PackedStringArray()
	for line: Dictionary in lines:
		texts.append(str(line["text"]))
	# Milestone 22 step 2 (UI_DESIGN 34.6; DECISIONS WE9, LV13): the extra floors' bands in place of the extras, the
	# leave XP by the deepest band (floor 9's 332), the contracts' factor ×1.5 at any floor.
	# Milestone 22 step 3: floor 9's sentence names its boss.
	# Milestone 22 step 7 (DECISIONS LV5's "As tuned"): the leave's XP grows 6 % a level, so floor 9 pays 613 (332).
	# 2026-11-14 (DECISIONS UL5, the user's word): one line an extra floor, orange to red, and the leave's reward in
	# one sentence in place of its XP figures.
	assert_eq(texts, PackedStringArray(["Sunday's daily has 9 floors against a weekday's 6.", "Floor 7: Level 40–44",
			"Floor 8: Level 42–46", "Floor 9: Boss level 50", WeekendText.DEEPER_PAYS,
			"Today's contracts count and pay ×1.5.",
			"The exit door is on every floor."]))
	assert_eq(lines[1]["color"], UiPalette.GAP_HARD, "the first extra floor is orange")
	assert_eq(lines[3]["color"], UiPalette.GAP_DEADLY, "the last is red")
	assert_ne(lines[2]["color"], lines[1]["color"])
	assert_ne(lines[2]["color"], lines[3]["color"])
	assert_eq(lines[6]["tone"], &"muted")
	state["done"] = true
	state["contracts"] = false
	state["ironman"] = "Aria"
	lines = WeekendText.dialog_lines(saturday, state)
	texts = PackedStringArray()
	for line: Dictionary in lines:
		texts.append(str(line["text"]))
	assert_eq(texts, PackedStringArray(["Saturday's daily has 9 floors against a weekday's 6.", "Floor 7: Level 40–44",
			"Floor 8: Level 42–46", "Floor 9: Boss level 50",
			"Completed today: a replay saves nothing.",
			"The exit door is on every floor.",
			"Ironman: a death deletes Aria."]))
	assert_eq(lines[4]["tone"], &"warning")
	assert_eq(lines[6]["tone"], &"danger")
	state = {"multiplier": 1.0, "from_network": false, "done": false, "contracts": true, "ironman": "",
		"dungeon": DB.config.default_run}
	texts = PackedStringArray()
	for line: Dictionary in WeekendText.dialog_lines(saturday, state):
		texts.append(str(line["text"]))
	assert_eq(texts[4], WeekendText.DEEPER_PAYS, "offline too")
	assert_eq(texts[5], "Today's contracts count and pay ×1.5.")


func test_try_the_daily_again_does_not_ask() -> void:
	make_profile("Aria")
	clock.date = SUNDAY.duplicate()
	var result := RunResult.new()
	result.end = Enums.RunEnd.DIED
	result.profile_name = "Aria"
	result.dungeon_name = "Basic Ruins"
	result.kind = Enums.DungeonKind.DAILY
	result.from_network = true
	result.weekend = true
	result.floor_count = 4
	result.floors_reached = 2
	result.start_level = 1
	result.end_level = 1
	result.run_seed = 20261129
	result.date_text = "2026-11-29"
	result.xp_multiplier = 10.0
	App.last_result = result
	App.selection = RunSelection.make("Aria", &"dungeon.basicruins", 20261129, Enums.DungeonKind.DAILY, true,
			"2026-11-29")
	await open_menu()
	assert_eq(menu.current_screen(), MainMenu.SCREEN_SUMMARY)
	var summary := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	summary.retry_daily()
	assert_null(_dialog(), "no confirmation from the summary (WE16)")
	assert_eq(started.size(), 1)
	assert_eq(started[0].run_seed, 20261129)


func test_the_summarys_mode_line_names_a_weekend_daily() -> void:
	var result := RunResult.new()
	result.kind = Enums.DungeonKind.DAILY
	result.date_text = "2026-11-28"
	result.dungeon_name = "Basic Ruins"
	result.from_network = true
	result.xp_multiplier = 10.0
	assert_true(RunSummaryScreen.mode_line(result).begins_with("Daily · "))
	result.weekend = true
	assert_eq(RunSummaryScreen.mode_line(result), "Weekend daily · Sat 28 Nov 2026 · Basic Ruins · online, XP ×10")


func test_the_leave_dialog_says_what_the_last_floor_earns() -> void:
	var info := LeaveInfo.new()
	info.first_visit = true
	info.daily = true
	info.multiplier = 10.0
	info.xp_reward = 500
	info.weekend_floor = 4
	info.weekend_xp = 1000
	var texts := PackedStringArray()
	for line: Dictionary in RunDialogs.leave_lines(info, "Aria"):
		texts.append(str(line["text"]))
	var at := texts.find("Leaving earns +500 XP (online daily ×10).")
	assert_true(at >= 0, str(texts))
	assert_eq(texts[at + 1], "From floor 4: +1000 XP.", "right after the leave XP (23.5)")
	info.weekend_xp = 0
	info.weekend_floor = 0
	for line: Dictionary in RunDialogs.leave_lines(info, "Aria"):
		assert_false(str(line["text"]).begins_with("From floor"), "no line on the last floor or a weekday")


func test_the_dungeon_tooltip_names_a_weekend_daily() -> void:
	_fx = RunFixture.make(20261129, null, [], Enums.DungeonKind.DAILY, true)
	var ctx := DungeonContext.new()
	ctx.run = _fx.run
	var tip := HudTooltips.build(HudTooltips.ELEMENT_DUNGEON, ctx)
	var found := false
	for part: Dictionary in tip.sections:
		if TooltipContent.parts_text(part.get("rows", [])).contains(
				"Weekend daily: 9 floors instead of a weekday's 6."):
			found = true
	assert_true(found, "the weekend line (23.5)")


func test_the_menu_fits_on_a_weekend_at_800_by_450() -> void:
	make_profile("Aria", &"body.human_f", true)
	clock.date = FRIDAY.duplicate()
	await open_menu(Vector2i(800, 450))
	var weekday_card := home().part_rect(&"daily_card")
	var weekday_guild := home().part_rect(&"guild_card")
	clock.date = SUNDAY.duplicate()
	home().refresh()
	await wait_frames(2)
	assert_eq(home().daily_lines()[1], "Basic Ruins · 9 floors: a long dungeon")
	assert_eq(home().part_rect(&"daily_card"), weekday_card, "the card keeps its place and height (23.2)")
	assert_eq(home().part_rect(&"daily_card").size.y, 106.0, "with the ironman line")
	assert_false(home().daily_ladder().visible, "on a compact canvas the ladder gives way to the ironman line (34.6)")
	assert_eq(home().part_rect(&"guild_card"), weekday_guild, "so nothing under it moves")
	var daily := home().button(HomeScreen.BUTTON_DAILY)
	assert_eq(home().daily_chip_text(), "9 FLOORS")
	var chip := home().daily_chip_rect()
	assert_true(Rect2(Vector2.ZERO, daily.size).encloses(chip), "the chip sits inside the Daily button")


func _add_member(uid: String, member_name: String, level: int) -> void:
	var profile := SaveManager.get_profile("Aria")
	profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", member_name, level, uid))
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


# Every visible Label's text under [param root] (badges included).
func _labels(root: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in root.get_children():
		if child is Label and (child as Label).is_visible_in_tree():
			out.append((child as Label).text)
		out.append_array(_labels(child))
	return out


func test_party_select_reads_the_days_floors() -> void:
	make_profile("Aria", &"body.human_f", false, 5)
	_add_member("m1", "Brannoc", 5)
	clock.date = SUNDAY.duplicate()
	await open_menu()
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 20261129, Enums.DungeonKind.DAILY, true,
			"2026-11-29"))
	await wait_frames(2)
	var screen := menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen
	var labels := _labels(screen)
	var line := ""
	for text: String in labels:
		if text.contains("Basic Ruins"):
			line = text
	assert_true(line.contains("Basic Ruins · 9 floors · for your party: floor 1 · XP ×10"), line)
	assert_true(labels.has(WeekendText.BADGE_TEXT), "the WEEKEND badge after DAILY (WE18)")
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 20261127, Enums.DungeonKind.DAILY, true,
			"2026-11-27"))
	await wait_frames(2)
	labels = _labels(screen)
	assert_false(labels.has(WeekendText.BADGE_TEXT), "no badge on a weekday")


func test_the_roster_shows_sundays_sized_contracts() -> void:
	make_profile("Aria", &"body.human_f", false, 5)
	_add_member("m1", "Brannoc", 5)
	clock.date = SUNDAY.duplicate()
	await open_menu()
	await press_key(KEY_G)
	var guild := menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen
	var sunday := WeekendText.size_of(20261129)
	var expected := PackedStringArray(["TODAY'S CONTRACTS · DAILY SUN 29 NOV 2026: SAME FOR EVERYONE"])
	var total := 0
	for def: ContractDef in ContractBoard.roll(DB.config.guild, 20261129):
		expected.append("%s: %d" % [ContractBoard.name_of(def, sunday), ContractBoard.reward_of(def, sunday)])
		total += ContractBoard.reward_of(def, sunday)
		assert_eq(ContractBoard.reward_of(def, sunday), ceili(def.reward * 1.5), "×1.5 (9 ÷ 6, WE7 as amended)")
	expected.append("All three: %d" % total)
	expected.append("Paid at a first-visit leave · deeper floors pay more")
	assert_eq(guild.contract_texts(), expected)
