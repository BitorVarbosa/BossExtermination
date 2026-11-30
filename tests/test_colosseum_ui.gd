extends MenusTestCase
## The Colosseum on screen (roadmap milestone 3, slice 3; UI_DESIGN 15.2-15.4, 15.6; DECISIONS CO6, CO13, CO14,
## CO22): the main menu's Colosseum button, A and its chip, the Colosseum screen (the cards, their states, the details,
## the keys, Fight solo, too dear, already won), Choose your fighters (party select's bout mode), the summary of a bout
## and the layout at 960×540 and 800×450. The real menu scene with a memory save and the fake clock (Fri 23 Oct 2026).

## The fake clock's date as a key.
const DAY := 20261023

var _bouts: Array = []


func before_each() -> void:
	await super()
	_bouts.clear()


func _colosseum() -> ColosseumScreen:
	return menu.screen_node(MainMenu.SCREEN_COLOSSEUM) as ColosseumScreen


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


# A character with [param gold] in the treasury at [param level].
func _hero(gold: int, level: int = 1) -> PlayerProfile:
	var profile := make_profile("Aria", &"body.human_f", false, level)
	profile.gold = gold
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	return SaveManager.get_profile("Aria")


func _open(canvas: Vector2i = Vector2i(960, 540)) -> ColosseumScreen:
	await open_menu(canvas)
	menu.bout_starter = func(profile_name: String, tier: int, party: PackedStringArray, today: int) -> String:
		_bouts.append([profile_name, tier, party, today])
		return ""
	await press_key(KEY_A)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_COLOSSEUM)
	await wait_frames(2)
	return _colosseum()


func test_the_colosseum_button_sits_after_the_market_and_a_opens_it() -> void:
	_hero(100)
	await open_menu()
	assert_eq(HomeScreen.BUTTON_ORDER, [HomeScreen.BUTTON_DAILY, HomeScreen.BUTTON_RANDOM, HomeScreen.BUTTON_GUILD,
		HomeScreen.BUTTON_MARKET, HomeScreen.BUTTON_COLOSSEUM, HomeScreen.BUTTON_ABYSS, HomeScreen.BUTTON_LIBRARY,
		HomeScreen.BUTTON_CHARACTERS]
		as Array[StringName], "the Abyss joined after the Colosseum (UI_DESIGN 17.2), the Library after it (20.2)")
	var button := home().button(HomeScreen.BUTTON_COLOSSEUM)
	assert_false(button.disabled)
	assert_eq(button.position.y, home().button(HomeScreen.BUTTON_MARKET).position.y + HomeScreen.BUTTON_STEP)
	assert_eq(home().colosseum_chip_text(), "3 BOUTS TODAY")
	menu.bout_starter = func(_n: String, _t: int, _p: PackedStringArray, _d: int) -> String: return ""
	await press_key(KEY_A)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_COLOSSEUM)
	var screen := _colosseum()
	var header := screen.header_texts()
	assert_eq(header[0], "Fri 23 Oct 2026 · the same bouts for every player today.")
	assert_eq(header[1], "Treasury 100")
	assert_true(header[2].begins_with("NEW BOUTS IN "), "no roster: the countdown alone")
	assert_eq(SaveManager.get_profile("Aria").colosseum["date"], "20261023", "the visit writes the date (CO5)")
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)


func test_the_colosseum_waits_for_a_character() -> void:
	await open_menu()
	assert_true(home().button(HomeScreen.BUTTON_COLOSSEUM).disabled)
	await press_key(KEY_A)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)


func test_the_cards_show_the_days_bouts_and_the_keys_choose() -> void:
	_hero(100)
	var screen := await _open()
	var board := ColosseumBoard.roll(DB.config.colosseum, DAY, DB.config)
	assert_eq(screen.selected_tier(), Enums.BoutTier.NOVICE, "the first bout not yet won")
	for card: BoutCard in board.bouts:
		var texts := screen.card_texts(card.tier)
		assert_eq(texts["tier"], Enums.tier_name(card.tier).to_upper())
		assert_eq(texts["name"], card.arena.display_name)
		assert_eq(texts["enemies"], " · ".join(card.enemy_names()))
		assert_eq(texts["fee"], str(DB.config.colosseum.fee_of(card.tier)))
		assert_eq(texts["purse"], ColosseumText.purse_text(card, DB.config.colosseum))
		assert_eq(texts["portraits"], card.enemy_count())
	# Milestone 22 step 6 (UI_DESIGN 34.9): the difficulty in place of the suggested level.
	assert_eq(screen.card_texts(Enums.BoutTier.CHAMPION)["level"], "Difficulty %d · Aria is 1" % board.bout(
		Enums.BoutTier.CHAMPION).difficulty)
	var details := screen.detail_texts()
	assert_eq(details[0], ColosseumText.bout_title(board.bout(Enums.BoutTier.NOVICE)))
	assert_eq(screen.roster_rows().size(), board.bout(Enums.BoutTier.NOVICE).enemy_count())
	assert_eq(screen.fight_button().text, "Fight · fee 5")
	var novice := board.bout(Enums.BoutTier.NOVICE)
	var won := 95 + DB.config.colosseum.purse_for(novice)
	assert_true(details.has("Win: %d, or %d clean. Lose: 95." % [won, won + DB.config.colosseum.clean_bonus_for(novice)]),
		"%s" % [details])
	assert_true(details.has(ColosseumText.difficulty_note(novice)), "the closing line (34.9)")
	await press_key(KEY_RIGHT)
	assert_eq(screen.selected_tier(), Enums.BoutTier.VETERAN)
	await press_key(KEY_3)
	assert_eq(screen.selected_tier(), Enums.BoutTier.CHAMPION)
	assert_eq(screen.fight_button().text, "Fight · fee 30")
	await press_key(KEY_DOWN)
	assert_true(screen.roster_rows()[0].has_focus(), "Down walks the roster")
	var rules := screen.rules_texts()
	assert_eq(rules[0], "TODAY: NO BOUTS YET")
	assert_eq(rules[1], ColosseumText.RULE_PURSE)


func test_fight_without_a_roster_starts_the_bout_at_once() -> void:
	_hero(100)
	var screen := await _open()
	await press_key(KEY_2)
	assert_eq(screen.selected_tier(), Enums.BoutTier.VETERAN)
	await press_key(KEY_ENTER)
	assert_eq(_bouts.size(), 1)
	assert_eq(_bouts[0], ["Aria", Enums.BoutTier.VETERAN, PackedStringArray(), DAY])


func test_a_bout_too_dear_or_won_is_refused() -> void:
	var profile := _hero(4)
	var screen := await _open()
	assert_eq(screen.card_texts(Enums.BoutTier.NOVICE)["state"], "TOO DEAR")
	assert_eq(screen.fight_button().text, "Need 1 more")
	assert_eq(screen.fight_selected(), "Not enough gold: you need 1 more.")
	assert_true(_toasts().has("Not enough gold: you need 1 more."))
	profile = SaveManager.get_profile("Aria")
	profile.gold = 200
	ColosseumOps.win(profile, Enums.BoutTier.NOVICE, true, DAY, DB.config.colosseum)
	ColosseumState.mark_lost(profile, Enums.BoutTier.VETERAN, DAY)
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	screen.refresh()
	# Milestone 22 step 7 (DECISIONS LV24's "As tuned"): the fitted bout model moves this day's Novice purse (+32 with its
	# clean bonus; +26 before).
	assert_eq(screen.card_texts(Enums.BoutTier.NOVICE)["state"], "WON · CLEAN +32")
	assert_eq(screen.card_texts(Enums.BoutTier.VETERAN)["state"], "LOST ×1")
	assert_eq(screen.card_texts(Enums.BoutTier.CHAMPION)["state"], "")
	screen.select_bout(Enums.BoutTier.NOVICE)
	assert_eq(screen.fight_button().text, "Won today")
	assert_true(screen.fight_selected().begins_with("Already won today. New bouts in "))
	assert_eq(_bouts.size(), 0)
	assert_eq(screen.rules_texts()[0], "TODAY: 1 OF 3 WON · +31")
	await press_key(KEY_ESCAPE)
	await wait_frames(2)
	assert_eq(home().colosseum_chip_text(), "2 BOUTS LEFT")


func test_choose_your_fighters_is_party_select_in_a_bout_mode() -> void:
	var profile := _hero(138, 9)
	var guild := DB.config.guild
	profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 10, "m1"))
	profile.party_last.assign(["m1"])
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	var screen := await _open()
	await press_key(KEY_2)
	await press_key(KEY_ENTER)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_PARTY)
	await wait_frames(2)
	var party := menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen
	assert_true(party.bout_mode())
	assert_eq(party.party(), PackedStringArray(["m1"]), "the last party preselected")
	var quote := party.bout_quote()
	assert_eq([quote["fee"], quote["pay"], quote["total"]], [15, 20, 35])
	party.start()
	assert_eq(_bouts.size(), 1)
	assert_eq(_bouts[0], ["Aria", Enums.BoutTier.VETERAN, PackedStringArray(["m1"]), DAY])
	party.start_solo()
	assert_eq(_bouts[1][2], PackedStringArray(), "Go solo fights alone")
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_COLOSSEUM, "Back returns to the Colosseum")
	assert_eq(screen.selected_tier(), Enums.BoutTier.VETERAN)


func test_the_summary_of_a_bout() -> void:
	_hero(100)
	var result := RunResult.new()
	result.profile_name = "Aria"
	result.kind = Enums.DungeonKind.BOUT
	result.end = Enums.RunEnd.WON
	result.bout_tier = Enums.BoutTier.VETERAN
	result.bout_arena = "The Pillars"
	result.bout_date = DAY
	result.bout_enemies.assign(["Ghoul", "Gnoll", "Imp"])
	result.kills = 3
	result.rounds = 14
	result.clean = true
	result.prize = 75
	result.clean_bonus = 15
	result.bout_fee = 15
	result.treasury_before = 85
	result.treasury_after = 160
	result.date_text = "2026-10-23"
	App.last_result = result
	await open_menu()
	var summary := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	assert_eq(summary.headline()["text"], "VICTORY")
	assert_eq(summary.subtitle(), "Veteran bout · The Pillars · Fri 23 Oct 2026")
	assert_eq(summary.run_lines()[0], "Enemies beaten: 3 of 3")
	assert_eq(summary.run_lines()[3], "Clean fight: Yes")
	assert_true(summary.saved_lines().has("Purse: +60"))
	assert_true(summary.saved_lines().has("Clean bonus: +15"))
	assert_true(summary.saved_lines().has("Treasury now: 160 · this bout +60"))
	assert_false(summary.button(&"retry_daily").visible, "a bout is no daily")
	await press_key(KEY_A)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_COLOSSEUM, "A opens the Colosseum from the summary")


func test_the_layout_at_960_and_800() -> void:
	_hero(100)
	for canvas: Vector2i in [Vector2i(960, 540), Vector2i(800, 450)]:
		var screen := await _open(canvas)
		assert_eq(screen.is_compact(), canvas.x < 960)
		var bounds := Rect2(Vector2.ZERO, Vector2(canvas))
		var rects: Array[Rect2] = []
		for tier: int in 3:
			var card := screen.card_view(tier)
			rects.append(Rect2(card.position, card.size))
			assert_true(bounds.encloses(rects[tier]), "card %d inside %s" % [tier, canvas])
		var details := screen.fight_button().get_parent() as Control
		var details_rect := Rect2(details.position, details.size)
		assert_true(bounds.encloses(details_rect), "details inside %s" % [canvas])
		for rect: Rect2 in rects:
			assert_false(rect.intersects(details_rect), "the cards and the details do not overlap at %s" % [canvas])
		assert_false(rects[0].intersects(rects[1]) or rects[1].intersects(rects[2]), "the cards do not overlap")
		menu.queue_free()
		menu = null
		await wait_frames(2)
