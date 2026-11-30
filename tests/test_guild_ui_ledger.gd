extends MenusTestCase
## The Guild's Ledger tab (roadmap milestone 1, phase 2, slice 4; UI_DESIGN 13.17; DECISIONS GU18): Tab reaches it,
## the chart shows the last runs with the newest chosen, Left chooses an older run and the Run panel follows, the four
## figures, and the empty ledger. The real menu scene with a memory save and the fake clock (2026-10-23).


func _guild() -> GuildScreen:
	return menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen


func _setup(entries: int) -> void:
	make_profile("Aria", &"body.human_f", false, 6)
	var profile := SaveManager.get_profile("Aria")
	var member := CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null, "body.human_m",
			"Brannoc", 5, "m1")
	member.record["paid_total"] = 60
	profile.companions.append(member)
	profile.party_last.assign(["m1"])
	profile.gold = 100
	for i: int in entries:
		profile.ledger.append({"run": 10 + i, "date": "2026-10-%02d" % (20 + i), "kind": "daily" if i % 2 == 0
				else "random", "end": "left_saved", "party": 1, "home": 0, "found": 40 + i, "contracts": 20 * (i % 2),
				"wages": 15, "bench": 0, "fees": 5 if i == 1 else 0})
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


func test_tab_reaches_the_ledger_and_left_chooses_an_older_run() -> void:
	_setup(3)
	await open_menu()
	await press_key(KEY_G)
	await press_key(KEY_TAB)
	await press_key(KEY_TAB)
	var screen := _guild()
	assert_eq(screen.current_tab(), GuildScreen.TAB_LEDGER)
	var tab := screen.ledger_tab()
	assert_eq(tab.selected_index(), 2, "the newest run is chosen")
	var run := tab.run_texts()
	assert_eq(run[0], "LAST RUN · THU 22 OCT 2026 · DAILY")
	assert_true(run.has("Gold found: 42"), str(run))
	assert_true(run.has("Income: 42"))
	assert_true(run.has("Payroll: 15"))
	assert_true(run.has("Net: +27"))
	assert_true(run.has("Brannoc · Guardian 5: 15 · 4"))
	await press_key(KEY_LEFT)
	assert_eq(tab.selected_index(), 1)
	run = tab.run_texts()
	assert_eq(run[0], "RUN 11 · WED 21 OCT 2026 · RANDOM")
	assert_true(run.has("Contracts: 20"), str(run))
	assert_true(run.has("Fees and debts: 5"))
	assert_true(run.has("Net: +41"), "41 + 20 - 15 - 5")
	assert_eq(tab.caption_text(), "Payroll went from 15 to 15 over the last 3 runs. Income averaged 48.")
	var figures := tab.figure_texts()
	assert_eq(figures[0], "Last party, next run: 15 a run", str(figures))
	assert_eq(figures[1], "Income, last 5 runs: 48 a run on average")
	assert_eq(figures[2], "At +27 a run: the treasury grows")
	assert_eq(figures[3], "Paid to members, all time: 60 · Brannoc 60")
	await press_key(KEY_TAB)
	assert_eq(screen.current_tab(), GuildScreen.TAB_HALL, "Tab goes on to the Hall (UI_DESIGN 18.2)")
	await press_key(KEY_TAB)
	assert_eq(screen.current_tab(), GuildScreen.TAB_PETS, "then the Pets (UI_DESIGN 24.3)")
	await press_key(KEY_TAB)
	assert_eq(screen.current_tab(), GuildScreen.TAB_ROSTER, "then wraps back to the roster")


func test_an_empty_ledger_says_so() -> void:
	_setup(0)
	await open_menu()
	await press_key(KEY_G)
	_guild().show_tab(GuildScreen.TAB_LEDGER)
	await wait_frames(1)
	var tab := _guild().ledger_tab()
	assert_eq(tab.selected_index(), -1)
	assert_eq(tab.run_texts()[1], "No run recorded yet.")
	assert_eq(tab.figure_texts()[2], "No runs yet: the ledger starts with your next run")
