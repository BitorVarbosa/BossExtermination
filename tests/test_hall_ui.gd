extends MenusTestCase
## The guild hall on screen (roadmap milestone 6, slice 2; UI_DESIGN 18; DECISIONS HL): the Guild screen's Hall tab
## (after Ledger, its count, the cards' states, the room panel, the Build button), building through the dialog by key
## and its toast, the refusals' toasts, the infirmary's fee on the roster and party select, party select's yard line,
## the run summary's yard lines, and the Stash tab's scroll at 70 slots. The real menu scene with a memory save and the
## fake clock (2026-10-23).


func _guild() -> GuildScreen:
	return menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


func _member(uid: String, member_name: String, level: int, archetype: String = "archetype.guardian") \
		-> CompanionRecord:
	return CompanionKit.new_record(DB.config.guild.archetype(archetype), null, null, "body.human_m", member_name,
			level, uid)


# Aria (level 9) with [param gold], the rooms [param rooms] built on 2026-10-21 and, with [param roster], board 31's
# guild: Brannoc and Sylla the last party, Grusk (6) learning, Pip (7) holding and Orrin (7) wounded at home.
func _aria(gold: int, rooms: Array = [], roster: bool = false) -> void:
	make_profile("Aria", &"body.human_f", false, 9)
	var profile := SaveManager.get_profile("Aria")
	profile.gold = gold
	for room_id: Variant in rooms:
		profile.hall[str(room_id)] = "2026-10-21"
	if roster:
		profile.companions.append(_member("m1", "Brannoc", 10))
		profile.companions.append(_member("m2", "Sylla", 9, "archetype.ranger"))
		profile.companions.append(_member("m3", "Grusk", 6))
		var pip := _member("m4", "Pip", 7, "archetype.rogue")
		pip.growth = CompanionRecord.GROWTH_HOLDING
		profile.companions.append(pip)
		var orrin := _member("m5", "Orrin", 7, "archetype.arcanist")
		orrin.state = CompanionRecord.STATE_WOUNDED
		profile.companions.append(orrin)
		profile.party_last.assign(["m1", "m2"])
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


func _open_hall() -> HallTab:
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	screen.show_tab(GuildScreen.TAB_HALL)
	await wait_frames(2)
	return screen.hall_tab()


# --- The tab (18.2) ------------------------------------------------------------------------------------------------


func test_the_hall_is_the_fourth_tab() -> void:
	_aria(828, [], true)
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	assert_eq(screen.current_tab(), GuildScreen.TAB_ROSTER)
	for i: int in 3:
		await press_key(KEY_TAB)
	assert_eq(screen.current_tab(), GuildScreen.TAB_HALL, "Roster, Applicants, Ledger, Hall")
	assert_eq(screen.tab_bar().get_tab_title(GuildScreen.TAB_HALL), "Hall · 0/4")
	await press_key(KEY_TAB)
	assert_eq(screen.current_tab(), GuildScreen.TAB_PETS, "then Pets (milestone 12)")
	await press_key(KEY_TAB, true)
	assert_eq(screen.current_tab(), GuildScreen.TAB_HALL, "Shift+Tab goes back")
	assert_true(screen.hall_tab().is_visible_in_tree())


func test_the_cards_show_each_rooms_state() -> void:
	_aria(828, ["room.kitchen"])
	var tab := await _open_hall()
	assert_eq(_guild().tab_bar().get_tab_title(GuildScreen.TAB_HALL), "Hall · 1/4")
	var kitchen := tab.card_texts(0)
	assert_true(kitchen.has("Kitchen") and kitchen.has("BUILT") and kitchen.has("BUILT WED 21 OCT"), str(kitchen))
	var yard := tab.card_texts(3)
	assert_true(yard.has("Training yard") and yard.has("FOR THE MEMBERS AT HOME") and yard.has("400"), str(yard))
	assert_true(yard.has("ONCE · NO UPKEEP"))
	assert_true(yard[2].begins_with("Members at home who are learning train: 25% of a level"), yard[2])
	var vault := tab.card_texts(2)
	assert_true(vault.has("The shared stash gains 20 slots: 50 » 70."), str(vault))


func test_the_panel_follows_the_choice() -> void:
	_aria(828, [], true)
	var tab := await _open_hall()
	tab.choose(3, true)
	await wait_frames(1)
	var texts := tab.panel_texts()
	assert_true(texts.has("Training yard"), str(texts))
	assert_true(texts.has("+350 XP a run"), "Grusk trains: %s" % texts)
	assert_true(texts.has("HOLDING") and texts.has("WOUNDED"), "Pip holds, Orrin is wounded")
	assert_true(texts.has("828 » 428"))
	assert_true(texts.has("GRUSK: LEVEL 7 IN ABOUT 5 RUNS · BENCH 5 » 6"), str(texts))
	assert_false(tab.build_button().disabled)
	assert_eq(tab.build_button().text, "Build · 400")
	await press_key(KEY_LEFT)
	assert_eq(tab.chosen_index(), 2, "the arrows move on the grid")


func test_building_by_keyboard_through_the_dialog() -> void:
	_aria(828, [], true)
	var tab := await _open_hall()
	tab.choose(3, true)
	await wait_frames(1)
	await press_key(KEY_ENTER)
	assert_true(Overlay.has_modal(), "Enter opens the build dialog")
	await pass_grace()
	await press_key(KEY_ENTER)
	await wait_frames(2)
	assert_false(Overlay.has_modal())
	var profile := SaveManager.get_profile("Aria")
	assert_eq(profile.gold, 428)
	assert_true(profile.hall.has("room.yard"))
	assert_true(_toasts().has("The training yard is built. (-400)"), str(_toasts()))
	assert_eq(_guild().treasury_text(), "Treasury 428")
	assert_true(tab.card_texts(3).has("BUILT"))
	assert_false(tab.build_button().visible, "a built room has no button")


func test_a_short_treasury_refuses() -> void:
	_aria(112)
	var tab := await _open_hall()
	tab.choose(2, true)
	await wait_frames(1)
	assert_true(tab.build_button().disabled)
	assert_true(tab.panel_texts().has("Your treasury holds 112."))
	assert_null(_guild().open_build("room.vault"))
	assert_true(_toasts().has("The vault costs 300: your treasury holds 112."), str(_toasts()))
	assert_eq(SaveManager.get_profile("Aria").gold, 112)


func test_the_vault_built_by_another_profile() -> void:
	make_profile("Bram", &"body.human_m", false, 5)
	var bram := SaveManager.get_profile("Bram")
	bram.gold = 500
	assert_eq(SaveManager.commit_run(bram, SaveManager.stash_records()), "")
	assert_eq(SaveManager.build_room("Bram", "room.vault"), "")
	assert_eq(SaveManager.stash_slots(), 70)
	_aria(828)
	var tab := await _open_hall()
	assert_true(tab.card_texts(2).has("BY BRAM · SHARED"), str(tab.card_texts(2)))
	assert_null(_guild().open_build("room.vault"))
	assert_true(_toasts().has("Bram built the vault: it serves every profile."))


# --- Elsewhere (18.4) ----------------------------------------------------------------------------------------------


func test_the_infirmary_halves_the_rosters_fee() -> void:
	_aria(828, ["room.infirmary"], true)
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	var labels := _labels(screen)
	assert_true(labels.has("RECOVER 18 · R"), "Orrin (7): 35 » 18")
	assert_eq(screen.recover_member("m5"), "")
	assert_eq(SaveManager.get_profile("Aria").gold, 810)
	assert_true(_toasts().has("Orrin is ready for the next run. (-18)"), str(_toasts()))


func test_party_select_names_who_trains() -> void:
	_aria(828, ["room.yard", "room.infirmary"], true)
	await open_menu()
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 7, Enums.DungeonKind.RANDOM))
	await wait_frames(3)
	var screen := menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen
	var labels := _labels(screen)
	assert_true(labels.has("THE YARD TRAINS GRUSK AT HOME"), str(labels))
	assert_true(labels.has("Recover 18"), "the wounded tile's button reads the infirmary's fee")


func test_the_summary_names_who_trained() -> void:
	_aria(828, [], true)
	await open_menu()
	var result := RunResult.new()
	result.end = Enums.RunEnd.LEFT_SAVED
	result.saved = true
	result.profile_name = "Aria"
	result.dungeon_name = "Basic Ruins"
	result.treasury_before = 100
	result.treasury_after = 140
	result.payroll = {"wages": 23, "bench": 4, "trained": [
		{"uid": "m3", "name": "Grusk", "base": 50, "xp": 50, "level_before": 6, "level_after": 6},
		{"uid": "m6", "name": "Hobb", "base": 30, "xp": 33, "level_before": 4, "level_after": 5}]}
	menu.show_screen(MainMenu.SCREEN_SUMMARY, {"result": result})
	await wait_frames(2)
	var lines := (menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen).party_lines()
	assert_true(lines.has("At home: Grusk trained in the yard (+50 XP)."), str(lines))
	assert_true(lines.has("At home: Hobb trained in the yard (+33 XP, level 5)."), str(lines))


func _labels(root: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in root.get_children():
		if child is Label and (child as Label).is_visible_in_tree():
			out.append((child as Label).text)
		elif child is Button and (child as Button).is_visible_in_tree() and not (child as Button).text.is_empty():
			out.append((child as Button).text)
		out.append_array(_labels(child))
	return out


func test_the_dialog_says_what_the_room_does_today() -> void:
	_aria(828, [], true)
	var tab := await _open_hall()
	tab.choose(3, true)
	var dialog := _guild().open_build("room.yard")
	assert_not_null(dialog)
	var lines := GuildText.build_lines(DB.config.hall.room("room.yard"), SaveManager.get_profile("Aria"),
			DB.config.guild)
	var texts := PackedStringArray()
	for line: Dictionary in lines:
		texts.append(str(line["text"]))
	assert_eq(texts[0], "It costs 400 once (treasury 828 » 428). It adds no upkeep.")
	assert_eq(texts[2], "Today: Grusk (+350 XP a run). Pip holds; Orrin is wounded.")
	assert_eq(texts[3], "A room is never sold back.")
	await press_key(KEY_ESCAPE)
	assert_eq(SaveManager.get_profile("Aria").gold, 828, "Not now builds nothing")


# --- The Stash tab (18.4) ------------------------------------------------------------------------------------------


func _stash_tab(slots: int) -> Array:
	var fx := RunFixture.make(RunFixture.SEED, null, [], Enums.DungeonKind.RANDOM, false, false)
	fx.run.stash_slots = slots
	fx.opening = fx.run.start()
	var context := DungeonContext.new()
	context.run = fx.run
	var tab := StashTab.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(tab)
	tab.bind(context)
	return [tab, fx]


func test_the_stash_tab_scrolls_with_the_vault() -> void:
	var pair := _stash_tab(70)
	var tab: StashTab = pair[0]
	assert_not_null(tab.stash_scroll(), "70 slots: more than 8 rows")
	assert_eq(tab.stash_grid().slot_count(), 70)
	assert_true(tab.stash_grid().get_parent() == tab.stash_scroll())
	assert_eq(tab.stash_scroll().position, StashTab.STASH_ORIGIN)
	assert_eq(tab.stash_scroll().size, Vector2(272, 302), "the 8-row grid's rect and a 6-px bar before the bag")
	tab.queue_free()
	(pair[1] as RunFixture).dispose()
	var plain := _stash_tab(0)
	var plain_tab: StashTab = plain[0]
	assert_null(plain_tab.stash_scroll(), "50 slots keep the plain grid")
	assert_eq(plain_tab.stash_grid().position, StashTab.STASH_ORIGIN)
	plain_tab.queue_free()
	(plain[1] as RunFixture).dispose()
