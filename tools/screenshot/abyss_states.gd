extends RefCounted
## The Abyss's states of the screenshot tool (tools/screenshot.tscn, M17; added with the Abyss's slice 2): the Abyss
## screen with a record and a waiting bounty, the main menu's Abyss button and chip, a descent on a landing with
## Brannoc, and the descend prompt's payday at a stretch's last floor, on the fixture's save (the online daily of Fri 23
## Oct 2026). Each state returns "" when the picture is ready, else what went wrong; the runner captures the frame and
## frees the scene ([method ShotSession.end]).

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")
const ShotDungeon := preload("res://tools/screenshot/shot_dungeon.gd")

## The descents' seed.
const SEED := 81723


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "abyss_screen", "about": "Abyss: the record 12, floor 5's bounty paid, floor 10's waiting, Brannoc",
				"method": "s_abyss_screen"},
		{"id": "abyss_menu", "about": "Main menu: the Abyss's button and its BOUNTY WAITS chip", "method": "s_abyss_menu"},
		{"id": "abyss_landing", "about": "A descent: floor 5, a landing, with Brannoc (the banner, the sidebar)",
				"method": "s_abyss_landing"},
		{"id": "abyss_descend", "about": "A descent: the stairs of floor 5 ask with the next stretch's payday",
				"method": "s_abyss_descend"},
	]


## B opens the Abyss: the record, the ladder, the depth table, the payroll and the descent panel.
func s_abyss_screen(s: ShotSession) -> String:
	var error := _install(true)
	if not error.is_empty():
		return error
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_B)
	await ShotUtil.frames(s.tree, 3)
	return "" if menu.current_screen() == MainMenu.SCREEN_ABYSS else "B did not open the Abyss"


## The main menu with the Abyss's chip.
func s_abyss_menu(s: ShotSession) -> String:
	var error := _install(false)
	if not error.is_empty():
		return error
	await s.open_menu()
	await ShotUtil.frames(s.tree, 3)
	return ""


## A descent with Brannoc gone down to floor 5: the landing's banner and the sidebar's rows.
func s_abyss_landing(s: ShotSession) -> String:
	var stage_run := await _descent(s, 5)
	if stage_run == null:
		return s.failure
	stage_run.ctx.hud.floor_banner().show_floor(stage_run.run)
	await ShotUtil.seconds(s.tree, 0.4)
	return ""


## The descend prompt on floor 5's stairs: the payday of floors 6 to 10.
func s_abyss_descend(s: ShotSession) -> String:
	var stage_run := await _descent(s, 5)
	if stage_run == null:
		return s.failure
	var run := stage_run.run
	run.current_floor.occupancy.move(run.player, run.current_floor.stairs)
	stage_run.flush()
	stage_run.ctx.dialogs.try_descend()
	await ShotUtil.seconds(s.tree, 0.3)
	return "" if Overlay.has_modal() else "the descend prompt did not open"


# A descent of Aria with Brannoc, gone down to [param floor_number] in the dungeon scene.
func _descent(s: ShotSession, floor_number: int) -> ShotDungeon:
	var error := _install(true)
	if not error.is_empty():
		s.failure = error
		return null
	var selection := RunSelection.make_abyss(ShotFixture.HERO, SEED, DB.config.abyss, "2026-10-23")
	selection.party = PackedStringArray(["m1"])
	var stage_run := await s.dungeon(0.0, selection)
	if stage_run == null:
		return null
	await stage_run.wait_banner_gone()
	var run := stage_run.run
	while run.floor_number() < floor_number:
		run.recorder.begin_round()
		run.descend()
		stage_run.flush()
	await ShotUtil.frames(s.tree, 3)
	stage_run.ctx.hud.refresh()
	await ShotUtil.frames(s.tree, 2)
	return stage_run


# Aria (level 9, treasury 180) with the record 12 (floor 5's bounty paid, floor 10's waiting); with [param members]
# Brannoc (Guardian 10) on her roster and in her last party.
func _install(members: bool) -> String:
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	if profile == null:
		return "the fixture has no hero"
	profile.gold = 180
	profile.level = 9
	profile.abyss = {"deepest": 12, "deepest_on": "2026-10-22", "paid_to": 5}
	if members and DB.config.guild != null:
		profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
				"body.human_m", "Brannoc", 10, "m1"))
		profile.party_last.assign(["m1"])
	return SaveManager.commit_run(profile, SaveManager.stash_records())
