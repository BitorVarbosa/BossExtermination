extends RefCounted
## The screenshot states of milestone 22's step 6, the Colosseum and the Abyss (UI_DESIGN 34.9, 34.10, 34.12;
## tools/screenshot.tscn, M17): `bout_difficulty`, the Colosseum on the first boss bout's day after the fixture's date
## (the BOSS chip, "Difficulty 48", the purse "(×3)", the boss's details), `bout_difficulty_cards`, the fixture's own
## day with the Veteran bout selected (each card's difficulty in its tone, the toned wells, the roster's level chips),
## and `abyss_ladder`, the Abyss screen whose depth table reads the bands and marks the boss floors.

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "bout_difficulty", "about": "The Colosseum on a boss bout's day, the Champion bout selected: the BOSS "
				+ "chip, its difficulty and purse (×3), the boss's level, powers line, kit and guards", "method":
				"s_bout_difficulty"},
		{"id": "bout_difficulty_cards", "about": "The Colosseum on the fixture's day, the Veteran bout selected: each "
				+ "card's difficulty in its tone against a level-24 hero, the toned wells, the roster's level chips",
				"method": "s_bout_difficulty_cards"},
		{"id": "abyss_ladder", "about": "The Abyss screen: the depth table's bands (Lv 1–5 … Lv 56–60) and its boss "
				+ "floors (BOSS · Lv 50, BOSS · Lv 62), the landings' purses by band", "method": "s_abyss_ladder"},
	]


## The Colosseum on the first boss bout's day, the Champion bout selected (Aria, level 30, treasury 400).
func s_bout_difficulty(s: ShotSession) -> String:
	var day := _boss_day()
	if day <= 0:
		return "no boss bout within a year of the fixture's date"
	var screen := await _colosseum(s, 30, day)
	if screen == null:
		return s.failure
	screen.select_bout(Enums.BoutTier.CHAMPION)
	await ShotUtil.frames(s.tree, 3)
	return ""


## The Colosseum on the fixture's day, the Veteran bout selected (Aria, level 24).
func s_bout_difficulty_cards(s: ShotSession) -> String:
	var screen := await _colosseum(s, 24, ShotFixture.RUN_SEED)
	if screen == null:
		return s.failure
	screen.select_bout(Enums.BoutTier.VETERAN)
	await ShotUtil.frames(s.tree, 3)
	return ""


## B opens the Abyss (Aria, level 9, record 12).
func s_abyss_ladder(s: ShotSession) -> String:
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	if profile == null:
		return "the fixture has no hero"
	profile.gold = 180
	profile.level = 9
	profile.abyss = {"deepest": 12, "deepest_on": "2026-10-22", "paid_to": 5}
	var error := SaveManager.commit_run(profile, SaveManager.stash_records())
	if not error.is_empty():
		return error
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_B)
	await ShotUtil.frames(s.tree, 3)
	return "" if menu.current_screen() == MainMenu.SCREEN_ABYSS else "B did not open the Abyss"


# The first day from the fixture's whose Champion bout is a boss bout (0 for none within a year).
func _boss_day() -> int:
	var day := ShotFixture.RUN_SEED
	for _i in 365:
		var card := ColosseumBoard.roll(DB.config.colosseum, day, DB.config).bout(Enums.BoutTier.CHAMPION)
		if card != null and card.is_boss_bout():
			return day
		day = MarketCalendar.add_days(day, 1)
	return 0


# Aria at [param level] with a treasury of 400, the menu's clock on [param day] (yyyymmdd); A opens the Colosseum.
func _colosseum(s: ShotSession, level: int, day: int) -> ColosseumScreen:
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	if profile == null:
		s.failure = "the fixture has no hero"
		return null
	profile.gold = 400
	profile.level = level
	var error := SaveManager.commit_run(profile, SaveManager.stash_records())
	if not error.is_empty():
		s.failure = error
		return null
	var menu := await s.open_menu()
	@warning_ignore("integer_division")
	s.clock.date = {"year": day / 10000, "month": (day / 100) % 100, "day": day % 100, "hour": 10, "minute": 17,
		"second": 55}
	await ShotUtil.tap_key(s.tree, KEY_A)
	await ShotUtil.frames(s.tree, 3)
	if menu.current_screen() != MainMenu.SCREEN_COLOSSEUM:
		s.failure = "A did not open the Colosseum (screen '%s')" % menu.current_screen()
		return null
	return menu.screen_node(MainMenu.SCREEN_COLOSSEUM) as ColosseumScreen
