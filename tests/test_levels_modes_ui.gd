extends MenusTestCase
## The Colosseum's difficulty and boss bouts and the Abyss's ladder on screen, milestone 22 step 6 (UI_DESIGN 34.9,
## 34.10; DECISIONS LV24 to LV26, LV28): a bout card's "Difficulty 35" in the gap's tone with the hero's level when it
## is off, its portraits' toned wells, a boss bout's BOSS chip and "(×3)" purse; the details' roster rows with their
## level chips, the boss's lines and the closing line; the enemy tooltip's level; the Abyss's depth rows, banner goals
## and the descent's facts by band. The real menu scene with a memory save and the fake clock (Fri 23 Oct 2026).

## The fake clock's date as a key.
const DAY := 20261023

var _views: Array[Node] = []


func after_each() -> void:
	for view: Node in _views:
		if is_instance_valid(view):
			view.queue_free()
	_views.clear()
	await super()


func _board(day: int) -> ColosseumBoard:
	return ColosseumBoard.roll(DB.config.colosseum, day, DB.config)


# The first boss bout's day from the fake clock's on (within a year).
func _boss_card() -> BoutCard:
	var day := DAY
	for _i in 365:
		var card := _board(day).bout(Enums.BoutTier.CHAMPION)
		if card.is_boss_bout():
			return card
		day = MarketCalendar.add_days(day, 1)
	return null


func _card_view(card: BoutCard, profile: PlayerProfile) -> BoutCardView:
	var view := BoutCardView.new()
	tree.root.add_child(view)
	_views.append(view)
	view.show_card(card, profile, DB.config.colosseum, false)
	return view


func _profile(level: int) -> PlayerProfile:
	var profile := PlayerProfile.create("Aria", "body.human_f", false, "2026-10-23")
	profile.level = level
	profile.gold = 500
	return profile


func test_a_bout_card_shows_its_difficulty_in_the_gap_tone() -> void:
	var card := _board(DAY).bout(Enums.BoutTier.CHAMPION)
	var near := _card_view(card, _profile(card.difficulty))
	var texts := near.texts()
	assert_eq(texts["level"], "Difficulty %d" % card.difficulty, "within 3 levels: no hero's level")
	assert_eq(texts["level_variation"], &"GapLabelEven")
	var low := _card_view(card, _profile(5))
	assert_eq(low.texts()["level"], "Difficulty %d · Aria is 5" % card.difficulty, "the hero's level when it is off")
	assert_eq(low.texts()["level_variation"], LevelBadge.label_variation_of(ColosseumText.tone_of(card.difficulty,
		_profile(5))))
	assert_eq(low.texts()["boss"], "", "no BOSS chip on a plain bout")
	var tones := low.well_tones()
	assert_eq(tones.size(), card.enemy_count(), "a toned well a portrait")
	for i: int in tones.size():
		assert_eq(tones[i], LevelBadge.variation_of(ColosseumText.tone_of(card.level_at(i), _profile(5))))
	assert_eq(low.texts()["purse"], str(card.purse), "its purse by difficulty")


func test_a_boss_bout_card() -> void:
	var card := _boss_card()
	assert_not_null(card, "a boss bout within a year")
	var view := _card_view(card, _profile(9))
	var texts := view.texts()
	assert_eq(texts["tier"], "CHAMPION")
	assert_eq(texts["boss"], "BOSS", "the BossBadge after the tier's chip")
	assert_eq(texts["purse"], "%d (×3)" % DB.config.colosseum.purse_for(card))
	assert_eq(texts["enemies"].split(" · ")[0], card.boss.boss_name(), "the boss by its name")
	assert_eq(ColosseumText.bout_line(card).begins_with("a boss"), true, ColosseumText.bout_line(card))
	assert_true(ColosseumText.bout_line(card).contains("difficulty %d" % card.difficulty))
	var lines := ColosseumText.boss_lines(card, _profile(9))
	assert_eq(lines[0], "No powers below level 51.", "a level-9 hero meets it without its powers")
	assert_true(lines[1].begins_with("Skills: "), str(lines))
	var strong := ColosseumText.boss_lines(card, _profile(55))
	assert_eq(strong[0], "Powers: %s" % " · ".join(card.boss.power_names()), "above level 50 it wears them")


# DECISIONS UL11 (the user's item 11, 2026-11-14): the boss's hover tooltip wears the drawing the card and the roster row
# show (its named form's), its name and its form's lore line first; before, it kept the kind's drawing (Jozef on a
# Hellbinder showed the Hellbinder's red robe).
func test_a_boss_bout_tooltip_wears_the_card_s_drawing() -> void:
	var card := _boss_card()
	assert_not_null(card, "a boss bout within a year")
	var tip := ColosseumText.enemy_tooltip(card.enemies[0], card.level_at(0), card.rank_at(0), _profile(9))
	ColosseumText.wear_boss(tip, card.boss)
	assert_eq(tip.icon, card.boss.look(), "the card's drawing")
	assert_eq(tip.title, card.boss.boss_name())
	var form := ChampionNameDef.new()
	form.display_name = "Jozef"
	form.texture = load("res://assets/dcss/monster/unique/jozef.png") as Texture2D
	form.description = "A bounty hunter who has never lost a quarry."
	var room := BossRoom.new()
	room.template = card.enemies[0]
	room.named = form
	tip = ColosseumText.enemy_tooltip(card.enemies[0], card.level_at(0), card.rank_at(0), _profile(9))
	ColosseumText.wear_boss(tip, room)
	assert_eq(tip.icon, form.texture, "a named form's drawing, never its kind's")
	assert_ne(tip.icon, card.enemies[0].texture)
	assert_eq(tip.title, "Jozef")
	assert_true(tip.description.begins_with(form.description), tip.description)


func test_the_details_list_levels_and_end_with_the_difficulty() -> void:
	make_profile("Aria", &"body.human_f", false, 12)
	var profile := SaveManager.get_profile("Aria")
	profile.gold = 200
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	await open_menu()
	menu.bout_starter = func(_n: String, _t: int, _p: PackedStringArray, _d: int) -> String: return ""
	await press_key(KEY_A)
	await wait_frames(2)
	var screen := menu.screen_node(MainMenu.SCREEN_COLOSSEUM) as ColosseumScreen
	var card := _board(DAY).bout(Enums.BoutTier.NOVICE)
	var details := screen.detail_texts()
	assert_true(details.has(ColosseumText.bout_line(card).to_upper()), str(details))
	assert_eq(details[details.size() - 2], ColosseumText.difficulty_note(card), "the panel ends with the meaning")
	var rows := screen.roster_rows()
	assert_eq(rows.size(), card.enemy_count())
	for i: int in rows.size():
		var badges: Array[LevelBadge] = []
		for child: Node in rows[i].get_children():
			if child is LevelBadge:
				badges.append(child as LevelBadge)
		assert_eq(badges.size(), 1, "row %d has its level chip" % i)
		assert_eq(badges[0].level, card.level_at(i))
		assert_eq(badges[0].tone, ColosseumText.tone_of(card.level_at(i), SaveManager.get_profile("Aria")))
	var tip := ColosseumText.enemy_tooltip(card.enemies[0], card.level_at(0), card.rank_at(0), profile)
	assert_eq(tip.title_level, card.level_at(0), "the tooltip's level chip")
	var first_row := str((tip.sections[0]["rows"] as Array)[0]["text"])
	assert_true(first_row.contains("HP %d" % ColosseumText.health_at(card.enemies[0], card.level_at(0), card.rank_at(0))),
		first_row)


func test_the_abyss_depth_rows_and_goals() -> void:
	var rules := DB.config.abyss
	var kinds := rules.kinds_at(20)
	var deep := AbyssText.band_row(rules, 20, 15, kinds)
	assert_eq(deep[0], "20")
	assert_eq(deep[1], "Lv 66–70")
	assert_eq(deep[3], AbyssText.RAISED_KINDS, "past every kind's range: raised (LV26)")
	assert_eq(AbyssText.band_row(rules, 19, 15, kinds)[1], "BOSS · Lv 72")
	assert_eq(AbyssText.banner_goal(rules, 14), "The boss waits in the largest room; the stairs lead on. Next " +
		"landing: floor 15.")
	assert_eq(AbyssText.banner_goal(rules, 12), "Monsters of levels 50 to 54. Next landing: floor 15.")
	assert_eq(AbyssText.banner_goal(rules, 10), "+%d in your purse. Health and mana restored." %
		AbyssOps.landing_purse(rules, 10, DB.config))


func test_an_abyss_descent_asks_by_its_band() -> void:
	var profile := RunFixture.kit_profile()
	var selection := RunSelection.make_abyss(profile.name, 4242, DB.config.abyss, "2026-10-23")
	var run := RunSession.create(DB.config, selection, profile, [])
	run.save_sink = FakeSaveSink.new()
	run.def_resolver = DB.get_def
	run.start()
	var info := run.descent_info()
	assert_eq(info["floor"], 2)
	assert_eq(info["band"], Vector2i(7, 11), "floor 2 of the Abyss: the weekend's")
	assert_true(bool(info["above"]), "a level-1 party: the dialog always opens (LV11)")
	assert_eq(RunDialogs.descent_title(info), "Floor 2 · Levels 7 to 11")
	run.dispose()
