extends RefCounted
## The Colosseum's states of the screenshot tool (tools/screenshot.tscn, M17; added with the Colosseum's slice 3): the
## Colosseum screen with a bout won and one lost, Choose your fighters with a member, and the main menu's Colosseum
## button, chip and footer, on the fixture's save (the online daily of Fri 23 Oct 2026). Each state returns "" when
## the picture is ready, else what went wrong; the runner captures the frame and frees the scene
## ([method ShotSession.end]).

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")
const ShotDungeon := preload("res://tools/screenshot/shot_dungeon.gd")


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "colosseum_bouts", "about": "Colosseum: the day's bouts, the Novice won clean, the Champion lost once",
				"method": "s_colosseum_bouts"},
		{"id": "colosseum_fighters", "about": "Colosseum: Choose your fighters for the Veteran bout with Brannoc",
				"method": "s_colosseum_fighters"},
		{"id": "colosseum_menu", "about": "Main menu: the Colosseum's button and chip, Settings and Quit in the footer",
				"method": "s_colosseum_menu"},
		{"id": "colosseum_arena", "about": "A bout: the Veteran bout in its arena with Brannoc, the bout strip, one enemy down",
				"method": "s_colosseum_arena"},
		{"id": "colosseum_yield", "about": "A bout: the yield dialog from the escape menu",
				"method": "s_colosseum_yield"},
	]


## A opens the Colosseum with the Novice bout won clean and the Champion lost once; the Veteran bout is selected.
func s_colosseum_bouts(s: ShotSession) -> String:
	var error := _install_day(false)
	if not error.is_empty():
		return error
	var screen := await _colosseum(s)
	if screen == null:
		return s.failure
	screen.select_bout(Enums.BoutTier.VETERAN)
	await ShotUtil.frames(s.tree, 3)
	return ""


## Enter on the Veteran bout with Brannoc on the roster opens Choose your fighters.
func s_colosseum_fighters(s: ShotSession) -> String:
	var error := _install_day(true)
	if not error.is_empty():
		return error
	var screen := await _colosseum(s)
	if screen == null:
		return s.failure
	screen.select_bout(Enums.BoutTier.VETERAN)
	await ShotUtil.tap_key(s.tree, KEY_ENTER)
	await ShotUtil.frames(s.tree, 3)
	var menu := screen.main_menu
	return "" if menu.current_screen() == MainMenu.SCREEN_PARTY else "Enter did not open Choose your fighters"


## The main menu with one bout won: the "2 BOUTS LEFT" chip and the footer.
func s_colosseum_menu(s: ShotSession) -> String:
	var error := _install_day(false)
	if not error.is_empty():
		return error
	await s.open_menu()
	await ShotUtil.frames(s.tree, 3)
	return ""


## The Veteran bout started with Brannoc: the arena, the strip, the sidebar; one enemy down, the fight not clean.
func s_colosseum_arena(s: ShotSession) -> String:
	var stage_run := await _bout(s)
	if stage_run == null:
		return s.failure
	var run := stage_run.run
	run.recorder.begin_round()
	var foe := run.living_enemies()[0]
	run.damage.apply(DamageRequest.make(run.player.id, foe.id, 1000.0, null))
	run.tracker.record_use("Brannoc drank a Health Potion.")
	stage_run.flush()
	await ShotUtil.frames(s.tree, 3)
	stage_run.ctx.hud.refresh()
	await ShotUtil.frames(s.tree, 2)
	return ""


## The yield dialog over the Veteran bout (Esc, then Y).
func s_colosseum_yield(s: ShotSession) -> String:
	var stage_run := await _bout(s)
	if stage_run == null:
		return s.failure
	stage_run.ctx.dialogs.open_yield()
	await ShotUtil.seconds(s.tree, 0.3)
	return "" if Overlay.has_modal() else "the yield dialog did not open"


# The Veteran bout of the fixture's day for Aria with Brannoc, paid (fee 15, pay 20), started in the dungeon scene.
func _bout(s: ShotSession) -> ShotDungeon:
	var error := _install_day(true)
	if not error.is_empty():
		s.failure = error
		return null
	var rules := DB.config.colosseum
	var card := ColosseumBoard.roll(rules, ShotFixture.RUN_SEED, DB.config).bout(Enums.BoutTier.VETERAN)
	var selection := RunSelection.make_bout(ShotFixture.HERO, card, rules)
	selection.party = PackedStringArray(["m1"])
	selection.bout_paid = {"fee": 15, "pay": 20, "lines": []}
	var stage_run := await s.dungeon(0.0, selection)
	if stage_run == null:
		return null
	await stage_run.wait_banner_gone()
	return stage_run


# Aria with a treasury of 138, level 9, the Novice bout won clean and the Champion lost once today; with
# [param members] Brannoc (Guardian 10) on her roster and in her last party.
func _install_day(members: bool) -> String:
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	if profile == null:
		return "the fixture has no hero"
	profile.gold = 112
	profile.level = 9
	var rules := DB.config.colosseum
	ColosseumOps.win(profile, Enums.BoutTier.NOVICE, true, ShotFixture.RUN_SEED, rules)
	ColosseumState.add_cost(profile, rules.fee_of(Enums.BoutTier.NOVICE), ShotFixture.RUN_SEED)
	profile.gold -= rules.fee_of(Enums.BoutTier.NOVICE)
	ColosseumState.mark_lost(profile, Enums.BoutTier.CHAMPION, ShotFixture.RUN_SEED)
	if members and DB.config.guild != null:
		profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
				"body.human_m", "Brannoc", 10, "m1"))
		profile.party_last.assign(["m1"])
	return SaveManager.commit_run(profile, SaveManager.stash_records())


func _colosseum(s: ShotSession) -> ColosseumScreen:
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_A)
	await ShotUtil.frames(s.tree, 3)
	if menu.current_screen() != MainMenu.SCREEN_COLOSSEUM:
		s.failure = "A did not open the Colosseum (screen '%s')" % menu.current_screen()
		return null
	return menu.screen_node(MainMenu.SCREEN_COLOSSEUM) as ColosseumScreen
