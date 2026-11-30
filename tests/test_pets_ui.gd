extends MenusTestCase
## The pets on screen (roadmap milestone 12, slice 3; UI_DESIGN 24.2 to 24.4, 24.7; DECISIONS PE6 to PE8, PE22,
## PE25): the Guild screen's fifth tab, Pets (its count, the cards and their states, the How-to-tame card, the panel,
## the release dialog by key and its toast, the empty tab); party select with pets (opening with pets only, the hero
## card's pet line, P cycling the pets that can come, the meal line, the pet passed with the start, none in a bout);
## the run summary's pet lines. The real menu scene with a memory save and the fake clock (2026-10-23).


func _guild() -> GuildScreen:
	return menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen


func _party_screen() -> PartySelectScreen:
	return menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


func _rules() -> PetRules:
	return DB.config.pets


# Aria (level 9) keeping [param pets] of Nibbles (a level-3 rat, the last pet), Flit (a bat) and Hiss (a wounded
# adder), with [param bread] Stale Bread in her bag and, with [param member], Brannoc on her roster.
func _aria(pets: int = 3, bread: int = 4, member: bool = false, kitchen: bool = false) -> void:
	make_profile("Aria", &"body.human_f", false, 9)
	var profile := SaveManager.get_profile("Aria")
	var kept: Array[Dictionary] = []
	for entry: Dictionary in profile.bag:
		if not _rules().is_food(StringName(str(entry.get("item", "")))):
			kept.append(entry)
	profile.bag = kept
	if bread > 0:
		profile.bag.append({"slot": 20, "item": "it.bread", "count": bread})
	var names := ["Nibbles", "Flit", "Hiss"]
	var kinds := ["pet.rat", "pet.bat", "pet.adder"]
	for i: int in pets:
		var pet := PetOps.new_record(_rules().species_def(StringName(kinds[i])), names[i], "p%d" % i, "2026-10-20",
				"Basic Ruins, floor 1")
		profile.pets.append(pet)
	if pets > 0:
		profile.pets[0].level = 3
		profile.pets[0].record["runs"] = 4
		profile.pets[0].record["kills"] = 11
		profile.pet_last = "p0"
	if pets > 2:
		profile.pets[2].state = PetRecord.WOUNDED
	if member:
		profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null,
				null, "body.human_m", "Brannoc", 8, "m1"))
	if kitchen:
		profile.hall["room.kitchen"] = "2026-10-21"
	profile.gold = 200
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


func _open_pets() -> PetsTab:
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	screen.show_tab(GuildScreen.TAB_PETS)
	await wait_frames(2)
	return screen.pets_tab()


# --- the Pets tab (24.3, 24.4) -------------------------------------------------------------------------------------


func test_the_pets_are_the_fifth_tab() -> void:
	_aria()
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	screen.show_tab(GuildScreen.TAB_ROSTER)
	await wait_frames(2)
	for i: int in 4:
		await press_key(KEY_TAB)
	assert_eq(screen.current_tab(), GuildScreen.TAB_PETS, "Roster, Applicants, Ledger, Hall, Pets")
	assert_eq(screen.tab_bar().get_tab_title(GuildScreen.TAB_PETS), "Pets · 3/3")
	assert_true(screen.pets_tab().is_visible_in_tree())
	await press_key(KEY_TAB)
	assert_eq(screen.current_tab(), GuildScreen.TAB_ROSTER, "Tab cycles back")


func test_the_cards_and_the_panel() -> void:
	_aria()
	var tab := await _open_pets()
	var nibbles := tab.card_texts(0)
	assert_true(nibbles.has("Nibbles") and nibbles.has("Giant Rat · level 3") and nibbles.has("LAST PET"),
			str(nibbles))
	# Milestone 22 step 6 (DECISIONS LV28): the minion budget at level 3 (GuildText.pet_numbers).
	var rat := DB.config.pets.species_def(&"pet.rat")
	var record := SaveManager.get_profile("Aria").pets[0]
	assert_true(nibbles.has("HP %d · hits %d · Bite" % [GuildText.pet_hp(record, rat), GuildText.pet_hit(record, rat)]),
			str(nibbles))
	assert_true(nibbles.has("4 RUNS · 11 KILLS") and nibbles.has("READY"), str(nibbles))
	var hiss := tab.card_texts(2)
	assert_true(hiss.has("WOUNDED") and hiss.has("SITS OUT"), str(hiss))
	assert_true(tab.how_texts().is_empty(), "three kept: no How-to-tame card")
	var panel := tab.panel_texts()
	assert_true(panel.has("Nibbles"), str(panel))
	assert_true(panel.has("Giant Rat · tamed Tue 20 Oct 2026, Basic Ruins, floor 1"), str(panel))
	assert_true(panel.has("LEVEL 3 · UP TO 9"), "up to the hero's level 9 (step 6): %s" % [panel])
	assert_true(panel.has("1 Stale Bread"), str(panel))
	assert_true(tab.release_button().visible)


func test_release_asks_first_and_toasts() -> void:
	_aria()
	var tab := await _open_pets()
	tab.choose(1, true)
	await press_key(KEY_DELETE)
	assert_true(Overlay.has_modal(), "the release dialog")
	await press_key(KEY_ESCAPE)
	assert_eq(SaveManager.get_profile("Aria").pets.size(), 3, "Keep changes nothing")
	await wait_seconds(0.3)
	tab.choose(1, true)
	await press_key(KEY_DELETE)
	await wait_seconds(0.3)
	await press_key(KEY_ENTER)
	await wait_frames(2)
	var profile := SaveManager.get_profile("Aria")
	assert_eq(profile.pets.size(), 2)
	assert_null(profile.pet("p1"), "Flit went back to the wild")
	assert_true(_toasts().has("Flit is free."), str(_toasts()))
	assert_eq(_guild().tab_bar().get_tab_title(GuildScreen.TAB_PETS), "Pets · 2/3")
	assert_false(tab.how_texts().is_empty(), "room for one more: the How-to-tame card")


func test_an_empty_tab_shows_how_to_tame() -> void:
	_aria(0)
	var tab := await _open_pets()
	var how := tab.how_texts()
	assert_true(how.has("How to tame"), str(how))
	var feed := "Feed a Giant Rat, a Giant Bat or 10 other animals one Stale Bread, standing next to it (Shift+T):"
	assert_true(how.has(feed), str(how))
	var panel := tab.panel_texts()
	assert_true(panel.has("No pets yet."), str(panel))
	assert_true(panel.has("Giant Rat") and panel.has("Adder"), str(panel))
	assert_false(tab.release_button().visible)


# --- party select (24.2) -------------------------------------------------------------------------------------------


func test_pets_alone_open_party_select_and_p_cycles_the_ready_pets() -> void:
	_aria()
	await open_menu()
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 7, Enums.DungeonKind.RANDOM))
	await wait_frames(2)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_PARTY, "pets open Choose your party (PE6)")
	var screen := _party_screen()
	assert_eq(screen.pet(), "p0", "the last pet is preselected")
	assert_true(screen.pet_line().begins_with("PET NIBBLES · RAT 3"), screen.pet_line())
	assert_true(screen.payroll_texts().has("Meal · Nibbles eats 1 Stale Bread (4 in your bag)"),
			str(screen.payroll_texts()))
	await press_key(KEY_P)
	assert_eq(screen.pet(), "p1", "Flit next")
	await press_key(KEY_P)
	assert_eq(screen.pet(), "", "the wounded adder is skipped: no pet")
	assert_true(screen.pet_line().begins_with("NO PET · P CHOOSES"), screen.pet_line())
	await press_key(KEY_P)
	assert_eq(screen.pet(), "p0")
	assert_eq(screen.start(), "")
	assert_eq(started.size(), 1)
	assert_eq(started[0].pet, "p0", "the pet goes with the start")


func test_a_hungry_pet_cannot_come_but_the_kitchen_feeds_it() -> void:
	_aria(1, 0, true)
	await open_menu()
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 7, Enums.DungeonKind.RANDOM))
	await wait_frames(2)
	var screen := _party_screen()
	assert_eq(screen.pet(), "", "no bread, no kitchen: Nibbles is hungry")
	await press_key(KEY_P)
	assert_eq(screen.pet(), "")
	assert_true(_toasts().has("Nibbles is hungry: carry a Stale Bread."), str(_toasts()))
	menu.show_screen(MainMenu.SCREEN_HOME)
	var profile := SaveManager.get_profile("Aria")
	profile.hall["room.kitchen"] = "2026-10-21"
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 8, Enums.DungeonKind.RANDOM))
	await wait_frames(2)
	assert_eq(screen.pet(), "p0", "the kitchen feeds it")
	assert_true(screen.payroll_texts().has("Meal · the kitchen feeds Nibbles"), str(screen.payroll_texts()))


# --- the run summary (24.7) ----------------------------------------------------------------------------------------


func test_the_summary_names_the_pet_and_a_tamed_one() -> void:
	_aria()
	await open_menu()
	var result := RunResult.new()
	result.profile_name = "Aria"
	result.kind = Enums.DungeonKind.RANDOM
	result.end = Enums.RunEnd.LEFT_SAVED
	result.saved = true
	result.pet = {"uid": "p9", "name": "Pip", "species": "pet.adder", "start_level": 1, "end_level": 2, "kills": 3,
		"fell": false, "died": false, "tamed": true, "kept": true}
	menu.show_screen(MainMenu.SCREEN_SUMMARY, {"result": result})
	await wait_frames(2)
	var screen := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	assert_true(screen.is_guild_layout(), "a pet alone uses the guild layout")
	var lines := screen.party_lines()
	assert_true(lines.has("Pip · Adder 1 » 2 · 3 kills"), str(lines))
	assert_true(lines.has("Tamed: Pip the Adder joins your pets."), str(lines))
	assert_false(lines.has("Nobody came. Bench pay: 0."), str(lines))
