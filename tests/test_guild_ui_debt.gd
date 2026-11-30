extends MenusTestCase
## Debt and leaving in the menus (roadmap milestone 1, phase 2, slice 2; UI_DESIGN 13.4, 13.8, 13.14, 13.17; DECISIONS
## GU13): the roster's LEAVING chip and leaving owed line, P and the menu's Pay the debt, party select's LEAVES
## tile and payday line, App.start_run letting a leaver go, and the run summary's "left the guild" line. The real menu
## scene with a memory save and the fake clock (2026-10-23).


func _guild() -> GuildScreen:
	return menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


func _add_member(uid: String, member_name: String, level: int, owed: int, gold: int = -1) -> void:
	var profile := SaveManager.get_profile("Aria")
	var record := CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", member_name, level, uid)
	record.owed = owed
	profile.companions.append(record)
	if gold >= 0:
		profile.gold = gold
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


# Every visible Label's and Button's text under [param root] (badges included).
func _labels(root: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in root.get_children():
		if child is Label and (child as Label).is_visible_in_tree():
			out.append((child as Label).text)
		elif child is Button and (child as Button).is_visible_in_tree() and not (child as Button).text.is_empty():
			out.append((child as Button).text)
		out.append_array(_labels(child))
	return out


func test_the_roster_shows_who_leaves_and_p_pays_the_debt() -> void:
	make_profile("Aria", &"body.human_f", false, 6)
	_add_member("m1", "Pip", 7, 3, 40)
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	var texts := _labels(screen)
	assert_true(texts.has("LEAVING"), str(texts))
	assert_true(texts.has("3 runs · 18 · leaves"), "the Owed column (13.17)")
	var words := PackedStringArray()
	for entry: Dictionary in screen.member_menu_entries("m1"):
		words.append(str(entry["text"]))
	assert_true(words.has("Pay the debt · 18"), str(words))
	await press_key(KEY_P)
	var stored := SaveManager.get_profile("Aria")
	assert_eq(stored.companion("m1").owed, 0)
	assert_eq(stored.gold, 22)
	assert_true(_toasts().has("Pip is paid in full. (-18)"), str(_toasts()))
	assert_false(_labels(screen).has("LEAVING"))


func test_party_select_shows_the_leaver_and_the_payday_lets_it_go() -> void:
	make_profile("Aria", &"body.human_f", false, 6)
	_add_member("m1", "Pip", 7, 3, 100)
	_add_member("m2", "Brannoc", 5, 0)
	var profile := SaveManager.get_profile("Aria")
	profile.party_last.assign(["m1", "m2"])
	profile.bag.clear()
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	await open_menu()
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 7, Enums.DungeonKind.RANDOM))
	await wait_frames(2)
	var screen := menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen
	assert_eq(screen.party(), PackedStringArray(["m2"]), "the leaver is left out of the last party")
	var texts := _labels(screen)
	assert_true(texts.has("LEAVES · OWED 3 RUNS"), str(texts))
	assert_true(texts.has("PIP LEAVES AT THIS PAYDAY: OWED 3 RUNS"))
	screen.choose_slot(1)
	screen.toggle_member("m1")
	assert_false(screen.party().has("m1"), "it cannot come (GU13)")
	assert_eq(SaveManager.debt_leavers("Aria"), PackedStringArray(["Pip"]), "App.start_run's \"left\" names")
	assert_eq(SaveManager.pay_payroll("Aria", PackedStringArray(["m2"])), "")
	var stored := SaveManager.get_profile("Aria")
	assert_null(stored.companion("m1"))
	assert_eq(stored.gold, 100 - 15, "Brannoc's wage only")


func test_the_summary_names_who_left() -> void:
	make_profile("Aria")
	await open_menu()
	var result := RunResult.new()
	result.end = Enums.RunEnd.DIED
	result.profile_name = "Aria"
	result.dungeon_name = "Basic Ruins"
	result.payroll = {"wages": 0, "bench": 4, "left": ["Pip"]}
	menu.show_screen(MainMenu.SCREEN_SUMMARY, {"result": result})
	await wait_frames(2)
	var summary := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	assert_true(summary.party_lines().has("Pip left the guild before the run: owed 3 runs."), str(summary.party_lines()))
