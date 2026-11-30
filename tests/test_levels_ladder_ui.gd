extends MenusTestCase
## The daily ladder on screen, milestone 22 step 2 (DECISIONS LV8, LV10, LV11; UI_DESIGN 34.3 to 34.6, 34.11): the
## Daily card's ladder strip (its cells, tones, the recommended floor framed with "YOU", its tooltip, a weekend's nine
## cells, the card's rect at 960×540 and 800×450), the weekend confirmation's lines, party select's recommended floor and
## level badges, the floor banner's band line, the sidebar's floor row and tooltip, the exit door's tooltip line and the
## descent dialog opened by the stairs.

const MONDAY := {"year": 2026, "month": 11, "day": 23, "hour": 10, "minute": 17, "second": 55}
const SATURDAY := {"year": 2026, "month": 11, "day": 28, "hour": 10, "minute": 17, "second": 55}

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null
	super.after_each()


# Every visible Label's text under [param root] (badges included).
func _labels(root: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in root.get_children():
		if child is Label and (child as Label).is_visible_in_tree():
			out.append((child as Label).text)
		out.append_array(_labels(child))
	return out


func test_the_daily_card_shows_the_ladder_and_the_party_s_floor() -> void:
	make_profile("Aria", &"body.human_f", false, 18)
	clock.date = MONDAY.duplicate()
	await open_menu()
	var ladder := home().daily_ladder()
	assert_true(ladder.is_visible_in_tree(), "the strip shows under the card's lines (34.6)")
	assert_eq(ladder.texts(), PackedStringArray(["1 · 1–5", "2 · 7–11", "3 · 17–21 YOU", "4 · 26–30", "5 · 29–33",
		"6 · 37–41"]), "a level-18 hero belongs on floor 3")
	assert_eq(ladder.recommended(), 3)
	assert_eq(ladder.cell(3).theme_type_variation, &"LadderCellYou")
	assert_eq(ladder.cell(1).theme_type_variation, &"LadderCell")
	assert_true(_labels(ladder).has(DailyLadder.YOU_TEXT))
	# Each band in the tone of its top level against the hero (34.1): 5 is 13 below 18, 21 is 3 above.
	var model := DailyLadder.model(DB.config, SaveManager.get_profile("Aria"), null)
	var tones: Array[int] = model["tones"]
	assert_eq(tones[0], Enums.GapTone.TRIVIAL)
	assert_eq(tones[2], Enums.GapTone.EVEN)
	assert_eq(tones[5], Enums.GapTone.UNKNOWN)
	var card := home().part_rect(&"daily_card")
	assert_eq(card.size.y, float(HomeScreen.DAILY_CARD_HEIGHT + DailyLadder.HEIGHT + HomeScreen.LADDER_GAP),
			"the card grows by the strip")
	var strip := Rect2(card.position + ladder.position, ladder.size)
	assert_true(card.encloses(strip), "inside the card")
	assert_true(card.end.y <= home().part_rect(&"guild_card").position.y, "above the Guild card")


func test_the_ladder_s_tooltip_and_a_weekend_s_nine_cells() -> void:
	make_profile("Aria")
	clock.date = SATURDAY.duplicate()
	await open_menu()
	var ladder := home().daily_ladder()
	assert_eq(ladder.texts().size(), 9, "a weekend's nine floors")
	assert_eq(ladder.texts()[0], "1 · 1–5 YOU", "a new hero belongs on floor 1")
	# Milestone 22 step 3 (UI_DESIGN 34.6): the ninth cell names its boss.
	assert_eq(ladder.texts()[8], "9 · 50 BOSS")
	assert_eq(home().daily_lines()[1], "Basic Ruins · 9 floors: a long dungeon")
	assert_eq(home().daily_chip_text(), "9 FLOORS")
	assert_true(DailyLadder.TOOLTIP.begins_with("Every run starts on floor 1."))


func test_the_card_fits_at_800_by_450() -> void:
	make_profile("Aria")
	clock.date = SATURDAY.duplicate()
	await open_menu(Vector2i(800, 450))
	var ladder := home().daily_ladder()
	assert_true(ladder.compact, "no YOU row on a compact canvas")
	assert_false(_labels(ladder).has(DailyLadder.YOU_TEXT))
	var card := home().part_rect(&"daily_card")
	assert_eq(card.size.y, 104.0, "91 + the strip (20) less 7 of the bottom padding")
	assert_eq(home().ladder_room_height(), 13)
	var guild := home().part_rect(&"guild_card")
	assert_true(card.end.y <= guild.position.y, "the Guild card stays under the Daily card")
	assert_true(guild.end.y <= home().bottom_row_top(), "and above the footer row")


func test_the_weekend_confirmation_names_the_extra_floors() -> void:
	var size := WeekendSize.of_daily(DB.config, 20261128)
	var dungeon := DB.config.default_run
	var extra := WeekendText.extra_floor_lines(size, dungeon)
	assert_eq(extra.size(), 3, "one line an extra floor (DECISIONS UL5)")
	assert_eq(str(extra[0]["text"]), "Floor 7: Level 40–44")
	assert_eq(str(extra[1]["text"]), "Floor 8: Level 42–46")
	assert_eq(str(extra[2]["text"]), "Floor 9: Boss level 50", "step 3: the boss on 9")
	assert_eq(WeekendText.dungeon_tip(size), "Weekend daily: 9 floors instead of a weekday's 6.")
	var lines := WeekendText.dialog_lines(size, {"dungeon": dungeon, "multiplier": 10.0, "from_network": true,
		"contracts": true})
	var texts := PackedStringArray()
	for line: Dictionary in lines:
		texts.append(str(line["text"]))
	assert_eq(texts[0], "Saturday's daily has 9 floors against a weekday's 6.")
	assert_eq(texts[1], str(extra[0]["text"]))
	assert_eq(texts[3], str(extra[2]["text"]))
	var deepest := WeekendText.leave_xp(dungeon, 9)
	assert_eq(deepest, FloorBands.leave_xp(Vector2i(45, 48), DB.config.levels, 50))
	assert_eq(texts[4], WeekendText.DEEPER_PAYS, "the leave's reward in one sentence (DECISIONS UL5)")
	assert_eq(texts[5], "Today's contracts count and pay ×1.5.")
	for text: String in texts:
		assert_false(text.contains("more enemies"), "the extras' line went (WE9 as amended)")


func test_party_select_names_the_party_s_floor_and_tones_its_levels() -> void:
	make_profile("Aria", &"body.human_f", false, 18)
	# Party select opens for a hero with a roster.
	var profile := SaveManager.get_profile("Aria")
	profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 12, "m1"))
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	clock.date = MONDAY.duplicate()
	await open_menu()
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 20261123, Enums.DungeonKind.DAILY, true,
			"2026-11-23"))
	await wait_frames(2)
	var screen := menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen
	var line := ""
	for text: String in _labels(screen):
		if text.contains("Basic Ruins"):
			line = text
	assert_true(line.contains("Basic Ruins · 6 floors · for your party: floor 3"), line)
	assert_eq(int(screen.ladder_for_party()["top"]), 21)
	var badges := _badges(screen)
	assert_true(not badges.is_empty(), "the hero's card shows its level badge (34.11)")
	assert_eq(badges[0].level, 18)
	assert_eq(badges[0].tone, Enums.GapTone.EVEN, "21 against 18")


func _badges(root: Node) -> Array[LevelBadge]:
	var out: Array[LevelBadge] = []
	for child: Node in root.get_children():
		if child is LevelBadge and (child as LevelBadge).is_visible_in_tree():
			out.append(child as LevelBadge)
		out.append_array(_badges(child))
	return out


func test_the_banner_the_floor_row_and_the_exit_door_read_the_band() -> void:
	assert_eq(FloorBanner.band_line(4, Vector2i(26, 30)), "Floor 4 · Levels 26–30")
	assert_eq(FloorBanner.band_line(2, Vector2i(7, 7)), "Floor 2 · Level 7")
	assert_eq(HudTooltips.band_tip(Vector2i(26, 30)),
			"Monsters here: levels 26 to 30. Recommended for a party of levels 26 to 30.")
	assert_eq(EntityTooltips.EXIT_LINE, "Leave here, on any floor, to end the run and keep your loot and XP.")
	assert_eq(RunSession.EXIT_HINT, "This door ends the run and keeps your loot and XP.")
	_fx = RunFixture.make(20261123, null, [], Enums.DungeonKind.DAILY, true)
	var banner := FloorBanner.new()
	tree.root.add_child(banner)
	banner.show_floor(_fx.run)
	assert_eq(banner.lines()[0], "Floor 1 · Levels 1–5")
	assert_eq(banner.floor_line_variation(), &"GapBannerHard", "5 against a level-1 hero: 4 above")
	banner.queue_free()
