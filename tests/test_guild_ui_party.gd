extends MenusTestCase
## Choose your party and the run summary's guild cards (roadmap milestone 1, slice 5; UI_DESIGN 13.8, 13.14; DECISIONS
## GU12, GU19): a profile with a roster opens party select on Daily or Random; the last party is preselected; slots,
## Space and the payroll box with its fixes; starting pays and passes the party; the summary's payroll and party
## lines. The real menu scene with a memory save and the fake clock.


func _add_member(profile_name: String, uid: String, member_name: String, level: int,
		archetype_id: String = "archetype.guardian") -> void:
	var profile := SaveManager.get_profile(profile_name)
	var archetype := DB.config.guild.archetype(archetype_id)
	profile.companions.append(CompanionKit.new_record(archetype, null, null, "body.human_m", member_name, level, uid))
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


func _set_gold(profile_name: String, gold: int, party_last: Array[String] = []) -> void:
	var profile := SaveManager.get_profile(profile_name)
	profile.gold = gold
	profile.party_last = party_last
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


func _party_screen() -> PartySelectScreen:
	return menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen


func _open_party() -> PartySelectScreen:
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 7, Enums.DungeonKind.RANDOM))
	return _party_screen()


func test_a_roster_opens_party_select_with_the_last_party() -> void:
	make_profile("Aria", &"body.human_f", false, 6)
	_add_member("Aria", "m1", "Brannoc", 5)
	_add_member("Aria", "m2", "Sylla", 4, "archetype.ranger")
	_set_gold("Aria", 100, ["m2"] as Array[String])
	await open_menu()
	var screen := _open_party()
	await wait_frames(2)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_PARTY, "a roster opens Choose your party (GU19)")
	assert_eq(started.size(), 0, "nothing starts yet")
	assert_eq(screen.open_slots(), 2, "two slots at level 6 in phase 1")
	assert_eq(screen.party(), PackedStringArray(["m2"]), "the last party is preselected")
	assert_eq(screen.quote().total, Payroll.wage(4) + Payroll.bench(5), "Sylla's wage and Brannoc's bench pay")
	screen.choose_slot(1)
	screen.toggle_member("m1")
	assert_eq(screen.party(), PackedStringArray(["m2", "m1"]))
	screen.toggle_member("m1")
	assert_eq(screen.party(), PackedStringArray(["m2"]), "Space again takes it out")
	screen.toggle_member("m1")
	assert_eq(screen.start(), "")
	assert_eq(started.size(), 1)
	assert_eq(started[0].party, PackedStringArray(["m2", "m1"]), "the party goes with the start")


func test_a_short_treasury_offers_fixes_and_solo_always_starts() -> void:
	make_profile("Aria", &"body.human_f", false, 6)
	_add_member("Aria", "m1", "Brannoc", 10)
	_add_member("Aria", "m2", "Sylla", 4, "archetype.ranger")
	_set_gold("Aria", 30, ["m1", "m2"] as Array[String])
	await open_menu()
	var screen := _open_party()
	await wait_frames(2)
	assert_false(screen.quote().is_payable(), "40 + 13 > 30")
	var fixes := Payroll.fixes(SaveManager.get_profile("Aria"), screen.party(), DB.config.guild)
	assert_eq(str(fixes[fixes.size() - 1]["label"]), "Go solo", "solo is always the last fix")
	screen.apply_fix(0)
	assert_true(screen.quote().is_payable(), "a fix fits the treasury")
	assert_eq(screen.start_solo(), "")
	assert_eq(started[0].party, PackedStringArray(), "solo")


func test_a_profile_without_a_roster_starts_at_once() -> void:
	make_profile("Aria")
	await open_menu()
	_open_party()
	assert_eq(started.size(), 1, "no roster: no party select")
	assert_ne(menu.current_screen(), MainMenu.SCREEN_PARTY)


func test_the_summary_shows_the_payroll_and_the_party() -> void:
	make_profile("Aria")
	await open_menu()
	var result := RunResult.new()
	result.end = Enums.RunEnd.LEFT_SAVED
	result.saved = true
	result.profile_name = "Aria"
	result.dungeon_name = "Basic Ruins"
	result.treasury_before = 100
	result.purse = 40
	result.treasury_after = 140
	result.payroll = {"wages": 23, "bench": 4}
	var points: Array[StringName] = [&"strength"]
	result.members = [{"uid": "m1", "name": "Brannoc", "start_level": 3, "end_level": 4, "points": points,
			"kills": 2, "damage": 30.0, "wage_before": 8, "wage_after": 11, "fell": false, "died": false},
			{"uid": "m2", "name": "Sylla", "start_level": 4, "end_level": 4, "points": [] as Array[StringName],
			"kills": 0, "damage": 0.0, "wage_before": 11, "wage_after": 11, "fell": true, "died": false}]
	menu.show_screen(MainMenu.SCREEN_SUMMARY, {"result": result})
	await wait_frames(2)
	var summary := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	assert_true(summary.is_guild_layout())
	var lines := summary.party_lines()
	assert_eq(lines.size(), 2)
	assert_true(lines[0].begins_with("Brannoc · Level 3 » 4 (Strength)"))
	assert_true(lines[1].contains("FELL"))
	var saved := summary.saved_lines()
	assert_true(saved.has("Treasury now: 140 · net +13"), str(saved))
	# DECISIONS UL14 (the user's word, 2026-11-14): the gold amounts behind the coin (before, paid, found, now) and the
	# net in its sign's colour.
	assert_true(summary.saved_coins() >= 4, "a coin for each gold amount: %d" % summary.saved_coins())
	assert_eq(summary.saved_line_variation(saved.find("Treasury now: 140 · net +13") - 1), &"SuccessLabel")
