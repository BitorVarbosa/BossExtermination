extends RefCounted
## The graveyard's states of the screenshot tool (tools/screenshot.tscn, M17; added with milestone 15's slice 2): the
## main menu with Graveyard [Y] in its footer, the Graveyard with five stones (the newest chosen), and the run summary
## of an ironman hero's death with its "now rests in the graveyard" line, on the fixture's save (the online daily of
## Fri 23 Oct 2026). The stones are real burials of ironman characters made for the picture. Each state returns ""
## when the picture is ready, else what went wrong; the runner captures the frame and frees the scene.

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")

## The fallen heroes of the pictures, oldest first: [code][name, body, level, born, stone fields][/code].
const FALLEN: Array = [
	["Grosh", "body.orc_m", 5, {"end": "lost", "kind": "daily", "dungeon": "Basic Ruins", "date": "2026-10-02",
		"died": "2026-10-02"}],
	["Kael", "body.human_m", 3, {"end": "abandoned", "kind": "random", "dungeon": "Basic Ruins", "floor": 1,
		"floors": 2, "seed": 48213, "died": "2026-10-09"}],
	["Mira", "body.halfling_f", 8, {"title": "the Gladiator", "cause": "the Cyclops's Club", "kind": "bout",
		"dungeon": "Champion bout at The Pillars", "date": "2026-10-14", "died": "2026-10-14"}],
	["Sylla", "body.elf_f", 14, {"title": "the Deep", "cause": "the Ice Dragon's Frost Breath", "kind": "abyss",
		"dungeon": "The Abyss", "floor": 17, "died": "2026-10-19"}],
	["Thorgrim", "body.dwarf_m", 11, {"title": "the Ironclad", "cause": "the Troll Berserker's Axe", "kind": "daily",
		"dungeon": "Basic Ruins", "floor": 3, "floors": 4, "date": "2026-10-22", "died": "2026-10-22"}],
]


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "graveyard_menu", "about": "Main menu: Graveyard [Y] in the footer once a stone stands",
				"method": "s_graveyard_menu"},
		{"id": "graveyard", "about": "Graveyard: five stones newest first, Thorgrim the Ironclad's epitaph",
				"method": "s_graveyard"},
		{"id": "graveyard_summary", "about": "Run summary: an ironman hero's death, now resting in the graveyard",
				"method": "s_graveyard_summary"},
	]


## The main menu with the footer's Graveyard button.
func s_graveyard_menu(s: ShotSession) -> String:
	var error := _install()
	if not error.is_empty():
		return error
	await s.open_menu()
	await ShotUtil.frames(s.tree, 3)
	return ""


## Y opens the Graveyard on its newest stone.
func s_graveyard(s: ShotSession) -> String:
	var error := _install()
	if not error.is_empty():
		return error
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_Y)
	await ShotUtil.frames(s.tree, 3)
	if menu.current_screen() != MainMenu.SCREEN_GRAVEYARD:
		return "Y did not open the Graveyard"
	return ""


## The summary of an ironman death that buried the hero.
func s_graveyard_summary(s: ShotSession) -> String:
	var error := _install()
	if not error.is_empty():
		return error
	var result := RunResult.new()
	result.profile_name = "Thorgrim"
	result.end = Enums.RunEnd.DIED
	result.kind = Enums.DungeonKind.DAILY
	result.title_text = "the Ironclad"
	result.cause_of_death = "the Troll Berserker's Axe"
	result.dungeon_name = "Basic Ruins"
	result.floors_reached = 3
	result.floor_count = 4
	result.rounds = 412
	result.kills = 17
	result.date_text = "2026-10-23"
	result.from_network = true
	result.xp_multiplier = 10.0
	result.start_level = 11
	result.end_level = 11
	result.profile_deleted = true
	App.last_result = result
	App.selection = ShotFixture.daily_selection()
	var menu := await s.open_menu()
	if menu.current_screen() != MainMenu.SCREEN_SUMMARY:
		return "the menu did not open on the summary"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


# Five ironman characters made and buried, oldest first (FALLEN).
func _install() -> String:
	if SaveManager.has_graveyard():
		return ""
	for entry: Array in FALLEN:
		var hero := str(entry[0])
		var error := SaveManager.create_profile(hero, StringName(str(entry[1])), true)
		if not error.is_empty():
			return error
		var profile := SaveManager.get_profile(hero)
		profile.level = int(entry[2])
		profile.created = "2026-09-30"
		var stone := Graveyard.stone_of_profile(profile, "", {})
		stone[Graveyard.KEY_END] = Graveyard.END_DIED
		for key: String in (entry[3] as Dictionary):
			stone[key] = (entry[3] as Dictionary)[key]
		error = SaveManager.bury_profile(hero, stone)
		if not error.is_empty():
			return error
	return ""
