extends MenusTestCase
## The contracts in the menus (roadmap milestone 1, phase 2, slice 3; UI_DESIGN 13.2, 13.4, 13.8, 13.14, 13.17;
## DECISIONS GU14): the Roster tab's Today's contracts (and PAID TODAY), the daily card's "· 3 contracts posted", party
## select's run line, and the run summary's contract line and met contracts. The real menu scene with a memory save and
## the fake clock (2026-10-23, whose board is Bring home 60 gold, Take less than 60 damage, Nobody in the party falls).


func _guild() -> GuildScreen:
	return menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen


func _add_member(uid: String, member_name: String, level: int) -> void:
	var profile := SaveManager.get_profile("Aria")
	profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", member_name, level, uid))
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


func _paid_today() -> void:
	var profile := SaveManager.get_profile("Aria")
	profile.guild = {"date": "", "applicants_taken": [], "contracts_paid": "20261023"}
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


# Every visible Label's text under [param root] (badges included).
func _labels(root: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in root.get_children():
		if child is Label and (child as Label).is_visible_in_tree():
			out.append((child as Label).text)
		out.append_array(_labels(child))
	return out


func test_the_roster_lists_todays_contracts() -> void:
	make_profile("Aria", &"body.human_f", false, 5)
	_add_member("m1", "Brannoc", 5)
	await open_menu()
	await press_key(KEY_G)
	var texts := _guild().contract_texts()
	assert_eq(texts, PackedStringArray(["TODAY'S CONTRACTS · DAILY FRI 23 OCT 2026: SAME FOR EVERYONE",
			"Bring home 60 gold or more: 20", "Take less than 60 damage: 30", "Nobody in the party falls: 20",
			"All three: 70", "Paid at a first-visit leave · deeper floors pay more"]))
	_paid_today()
	_guild().refresh()
	assert_eq(_guild().contract_texts()[0], "TODAY'S CONTRACTS · DAILY FRI 23 OCT 2026: PAID TODAY")


func test_the_daily_card_and_party_select_post_the_contracts() -> void:
	make_profile("Aria", &"body.human_f", false, 5)
	_add_member("m1", "Brannoc", 5)
	await open_menu()
	assert_true(_labels(home()).has("· 3 contracts posted"), str(_labels(home())))
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 20261023, Enums.DungeonKind.DAILY, true,
			"2026-10-23"))
	await wait_frames(2)
	var screen := menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen
	var line := ""
	for text: String in _labels(screen):
		if text.contains("Basic Ruins"):
			line = text
	assert_true(line.ends_with(" · 3 contracts"), line)
	_paid_today()
	menu.show_screen(MainMenu.SCREEN_HOME)
	await wait_frames(2)
	assert_false(_labels(home()).has("· 3 contracts posted"), "paid today: nothing posted")


func test_the_summary_shows_the_contracts() -> void:
	make_profile("Aria")
	await open_menu()
	var result := RunResult.new()
	result.end = Enums.RunEnd.LEFT_SAVED
	result.saved = true
	result.kind = Enums.DungeonKind.DAILY
	result.profile_name = "Aria"
	result.dungeon_name = "Basic Ruins"
	result.treasury_before = 80
	result.purse = 40
	result.payroll = {"wages": 15, "bench": 5}
	result.contracts = [{"id": "contract.gold60", "name": "Bring home 60 gold or more", "reward": 20, "met": false},
			{"id": "contract.unhurt60", "name": "Take less than 60 damage", "reward": 30, "met": true},
			{"id": "contract.nofalls", "name": "Nobody in the party falls", "reward": 20, "met": true}]
	result.contract_gold = 50
	result.treasury_after = 170
	menu.show_screen(MainMenu.SCREEN_SUMMARY, {"result": result})
	await wait_frames(2)
	var summary := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	var saved := summary.saved_lines()
	assert_true(saved.has("Treasury before the run: 100"), "the treasury before the payday: %s" % str(saved))
	assert_true(saved.has("Contracts (2 of 3 met): +50"), str(saved))
	assert_true(saved.has("Treasury now: 170 · net +70"), "100 - 20 + 40 + 50: %s" % str(saved))
	var party := summary.party_lines()
	assert_true(party.has("Contract met: Take less than 60 damage (+30)"), str(party))
	assert_true(party.has("Contract met: Nobody in the party falls (+20)"))
	result.contracts_paid_earlier = true
	result.contracts = []
	result.contract_gold = 0
	summary.show_result(result)
	await wait_frames(1)
	assert_true(summary.saved_lines().has("Contracts: paid earlier today"))
