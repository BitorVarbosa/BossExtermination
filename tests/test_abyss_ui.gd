extends MenusTestCase
## The Abyss on the menus (roadmap milestone 5, slice 2; UI_DESIGN 17.2-17.4, 17.6; DECISIONS AB2, AB15, AB22): the
## main menu's Abyss button, B and its chip, the Abyss screen (the record, the ladder's states, the depth table, the
## payroll card, Descend solo and with a roster), Choose your party's Abyss mode, the summary of a descent and its
## [Abyss B], the Ledger tab's label, and the layout at 960×540 and 800×450. The real menu scene with a memory save and
## the fake clock (Fri 23 Oct 2026).


func _abyss() -> AbyssScreen:
	return menu.screen_node(MainMenu.SCREEN_ABYSS) as AbyssScreen


# A character with [param gold], an Abyss record [param record] (empty: none) and, with [param roster], a Guardian.
func _hero(gold: int = 180, record: Dictionary = {}, roster: bool = false) -> PlayerProfile:
	var profile := make_profile("Aria", &"body.human_f", false, 9)
	profile.gold = gold
	profile.abyss = record.duplicate(true)
	if roster:
		var guild := DB.config.guild
		profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.guardian"), null, null,
				"body.human_m", "Brannoc", 10, "m1"))
		profile.party_last.assign(["m1"])
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	return SaveManager.get_profile("Aria")


func _open(canvas: Vector2i = Vector2i(960, 540)) -> AbyssScreen:
	await open_menu(canvas)
	await press_key(KEY_B)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_ABYSS)
	await wait_frames(2)
	return _abyss()


func test_the_abyss_button_sits_after_the_colosseum_and_b_opens_it() -> void:
	_hero()
	await open_menu()
	var button := home().button(HomeScreen.BUTTON_ABYSS)
	assert_false(button.disabled)
	assert_eq(button.position.y, home().button(HomeScreen.BUTTON_COLOSSEUM).position.y + HomeScreen.BUTTON_STEP)
	var last := home().button(HomeScreen.BUTTON_CHARACTERS)
	assert_eq(Rect2(last.position, last.size), Rect2(48, 434, 260, 36),
			"the column ends at y 470 with the Library after the Abyss (UI_DESIGN 20.2)")
	assert_eq(home().abyss_chip_text(), "", "no chip before the first descent")
	await press_key(KEY_B)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_ABYSS)
	assert_eq(_abyss().record_texts()[0], "-")
	assert_eq(_abyss().record_texts()[1], "No descent yet.")
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)


func test_the_abyss_waits_for_a_character() -> void:
	await open_menu()
	assert_true(home().button(HomeScreen.BUTTON_ABYSS).disabled)
	await press_key(KEY_B)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)


func test_the_menu_chip_shows_the_record_or_a_waiting_bounty() -> void:
	_hero(180, {"deepest": 13, "deepest_on": "2026-10-22", "paid_to": 10})
	await open_menu()
	assert_eq(home().abyss_chip_text(), "RECORD 13")
	var profile := SaveManager.get_profile("Aria")
	profile.abyss = {"deepest": 12, "deepest_on": "2026-10-22", "paid_to": 5}
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	home().refresh()
	assert_eq(home().abyss_chip_text(), "BOUNTY WAITS", "floor 10 reached, its bounty unpaid")


func test_the_screen_shows_the_record_the_ladder_and_the_depth() -> void:
	_hero(180, {"deepest": 12, "deepest_on": "2026-10-22", "paid_to": 5})
	var screen := await _open()
	var record := screen.record_texts()
	assert_eq(record[0], "12")
	assert_eq(record[1], "Set Thu 22 Oct 2026")
	var rows := screen.ladder_rows()
	assert_eq(rows.size(), 5)
	# Milestone 22 step 6 (DECISIONS LV5, AB6 as amended): a landing's purse grows with its band (171 on floor 5's).
	var abyss := DB.config.abyss
	assert_true(rows[0].begins_with("5 · +%d in the purse · BOUNTY 100 · PAID" % AbyssText.landing_purse(abyss, 5)),
			rows[0])
	assert_true(rows[1].begins_with("10 · +%d in the purse · BOUNTY 200 · ONCE" % AbyssText.landing_purse(abyss, 10)),
			rows[1])
	assert_true(rows[1].ends_with("WAITING"), "reached by a descent that died: " + rows[1])
	assert_true(rows[2].ends_with("NEXT"), rows[2])
	assert_true(rows[4].begins_with("25 · +%d" % AbyssText.landing_purse(abyss, 25)), rows[4])
	var depth := screen.depth_rows()
	assert_eq(depth[0], "HOW DEEP GETS HARD | EVERY FLOOR ENEMY")
	# UI_DESIGN 34.10: each row reads its floor's band and marks the boss floors; the landings keep their rows.
	assert_eq(depth[1], "FLOOR | LEVELS | ENEMIES | NEW KINDS")
	assert_true(depth[2].begins_with("1 | Lv 1–5 | 4-8 | ") and depth[2].contains(" to "), depth[2])
	assert_true(depth[3].begins_with("5 | Lv 29–33 | "), depth[3])
	assert_eq(depth[4], "9 | BOSS · Lv 50 | 1 | the boss alone")
	assert_true(depth[5].begins_with("10 | Lv 46–50 | 8-12 | "), depth[5])
	assert_eq(depth[6], "14 | BOSS · Lv 62 | 1 | the boss alone")
	assert_true(depth[7].begins_with("15 | Lv 56–60 | 11-15 | "), depth[7])
	assert_true(screen.payroll_texts().has(AbyssText.NO_ROSTER), "no roster: nothing to pay")


func test_descend_solo_starts_a_descent_at_once() -> void:
	_hero()
	var screen := await _open()
	assert_eq(menu.current_screen(), MainMenu.SCREEN_ABYSS)
	await press_key(KEY_ENTER)
	assert_eq(started.size(), 1)
	var selection: RunSelection = started[0]
	assert_eq(selection.kind, Enums.DungeonKind.ABYSS)
	assert_eq(selection.config_id, &"dungeon.abyss")
	assert_eq(selection.date_text, "2026-10-23", "today's date for a new record")
	assert_true(RandomDungeonDialog.daily_date_of(selection.run_seed).is_empty(), "never a daily's seed (S7)")
	assert_not_null(screen)


func test_descend_with_a_roster_opens_choose_your_party() -> void:
	_hero(180, {}, true)
	var screen := await _open()
	var payroll := screen.payroll_texts()
	assert_true(payroll.has("At the start · floors 1 to 5"), str(payroll))
	assert_true(screen.descent_texts().has("Aria, Brannoc"), str(screen.descent_texts()))
	await press_key(KEY_ENTER)
	assert_eq(started.size(), 0, "Choose your party first")
	assert_eq(menu.current_screen(), MainMenu.SCREEN_PARTY)
	var party := menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen
	assert_true(party.abyss_mode())
	await wait_frames(1)
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_ABYSS, "Back returns to the Abyss (17.4)")


func test_the_summary_shows_the_descent_and_b_opens_the_abyss() -> void:
	_hero()
	var result := RunResult.new()
	result.end = Enums.RunEnd.LEFT_SAVED
	result.saved = true
	result.profile_name = "Aria"
	result.kind = Enums.DungeonKind.ABYSS
	result.dungeon_name = "The Abyss"
	result.run_seed = 81723
	result.floors_reached = 13
	result.floor_count = 13
	result.abyss_deepest = 13
	result.abyss_record_before = 9
	result.abyss_new_record = true
	result.abyss_landings.assign([5, 10])
	result.landing_gold = 150
	result.bounty_floors.assign([10])
	result.bounty_gold = 200
	result.date_text = "2026-10-23"
	App.last_result = result
	await open_menu()
	var summary := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	assert_eq(summary.headline()["text"], "ESCAPED")
	assert_eq(summary.subtitle(), "Abyss · seed 81723 · The Abyss · XP ×1")
	assert_eq(summary.run_lines()[0], "Deepest floor: 13 · new record")
	var recap := summary.recap_lines()
	assert_eq(recap[0], "A new record: floor 13 (was 9).")
	assert_eq(recap[1], "Bounty of floor 10: +200 into the treasury.")
	assert_eq(recap[2], "Landings: floors 5 and 10 (+150 in the purse).")
	assert_true(summary.button(&"abyss").visible)
	await press_key(KEY_B)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_ABYSS, "B opens the Abyss from the summary")


func test_a_death_in_the_abyss_says_the_record_still_counts() -> void:
	_hero()
	var result := RunResult.new()
	result.end = Enums.RunEnd.DIED
	result.profile_name = "Aria"
	result.kind = Enums.DungeonKind.ABYSS
	result.floors_reached = 8
	result.abyss_deepest = 8
	result.abyss_record_before = 12
	result.cause_of_death = "the Ogre's Smash"
	result.paydays.assign([{"floor": 6, "lines": [], "total": 104}])
	result.paydays_owed = 104
	result.paydays_paid = 76
	result.paydays_short = PackedStringArray(["Brannoc"])
	App.last_result = result
	await open_menu()
	var summary := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	assert_eq(summary.run_lines()[0], "Deepest floor: 8 · record 12")
	var recap := summary.recap_lines()
	assert_eq(recap[0], "Killing blow: the Ogre's Smash.")
	assert_eq(recap[1], "1 later payday owed (104), paid from the treasury: 76.")
	assert_eq(recap[2], "The treasury could not pay every payday: Brannoc is owed a run.")
	assert_eq(recap[3], "Nothing of the descent is kept, but floor 8 counts toward the record.")


func test_the_layout_at_960_and_800() -> void:
	_hero(180, {"deepest": 12, "deepest_on": "2026-10-22", "paid_to": 10}, true)
	for canvas: Vector2i in [Vector2i(960, 540), Vector2i(800, 450)]:
		var screen := await _open(canvas)
		assert_eq(screen.is_compact(), canvas.x < 960)
		var bounds := Rect2(Vector2.ZERO, Vector2(canvas))
		for child: Node in screen.get_children():
			var control := child as Control
			if control != null and control.visible:
				assert_true(bounds.encloses(Rect2(control.position, control.size)),
						"%s inside %s at %s" % [control.name, Rect2(control.position, control.size), canvas])
		var button := screen.descend_button()
		assert_true(button.get_parent() is Panel and (button.get_parent() as Panel).get_rect().size.y
				>= button.position.y + button.size.y, "Descend inside its card")
		# Each canvas opens its own menu: free this one first, or it stays in the tree and takes later tests' input.
		menu.queue_free()
		menu = null
		await wait_frames(2)


func test_the_ledger_names_a_descent() -> void:
	var entry := {"run": 3, "date": "2026-10-23", "kind": "abyss", "deepest": 13, "end": "left_saved", "found": 760,
		"bounties": 200, "wages": 208, "bench": 0, "fees": 0}
	assert_eq(Ledger.income(entry), 960)
