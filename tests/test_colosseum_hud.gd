extends TestCase
## The bout on screen (roadmap milestone 3, slice 4; UI_DESIGN 15.5; DECISIONS CO7-CO9, CO12, CO20): the bout strip
## (pips, left, purse, the clean chip and its loss), the sidebar's bout rows, the escape menu's Yield the bout and its
## dialog (ironman too: no hold, never a deletion), the quit dialog yielding, the bout's banner and the VICTORY banner
## before the win is written, and the Ledger tab's Colosseum line. The real dungeon scene on a bout (PlayStage).

## The day of the bouts.
const DAY := 20261119

var _stage: PlayStage


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


func _card(tier: int) -> BoutCard:
	return ColosseumBoard.roll(DB.config.colosseum, DAY, DB.config).bout(tier)


func _bout(tier: int, ironman: bool = false) -> PlayStage:
	var profile := RunFixture.kit_profile(ironman)
	profile.level = 6
	_stage = PlayStage.make_bout(tree, _card(tier), profile)
	return _stage


func _lines(dialog: GameDialog) -> PackedStringArray:
	var out := PackedStringArray()
	for line: Dictionary in dialog.spec.lines:
		out.append(str(line["text"]))
	return out


func _buttons(dialog: GameDialog) -> PackedStringArray:
	var out := PackedStringArray()
	for button: Dictionary in dialog.spec.buttons:
		out.append(str(button["text"]))
	return out


func _kill_all() -> void:
	for foe: Entity in _stage.run.living_enemies():
		_stage.run.damage.apply(CombatFixture.hit(_stage.run.player, foe, 1000.0, null))


func test_the_bout_strip_follows_the_fight() -> void:
	_bout(Enums.BoutTier.VETERAN)
	await wait_frames(2)
	var strip := _stage.ctx.hud.bout_strip()
	assert_not_null(strip)
	assert_true(strip.visible)
	var card := _card(Enums.BoutTier.VETERAN)
	var texts := strip.texts()
	assert_eq(texts["tier"], "VETERAN")
	assert_eq(texts["arena"], card.arena.display_name)
	assert_eq(texts["pips"], card.enemy_count())
	assert_eq(texts["standing"], card.enemy_count())
	assert_eq(texts["left"], "%d of %d left" % [card.enemy_count(), card.enemy_count()])
	# Milestone 22 step 7 (DECISIONS LV24's "As tuned"): the fitted bout model measures the day's Veteran bout at
	# difficulty 22 (20 before), so its purse is 66 (60) and its clean bonus 16; the Novice bout's 10 (9): 27 (26).
	assert_eq(texts["purse"], "Purse 66")
	assert_eq(texts["clean"], "CLEAN · +16")
	assert_eq(texts["hint"], "ESC MENU · YIELD")
	var map := _stage.ctx.hud.map_area()
	assert_true(Rect2(Vector2.ZERO, map.size).encloses(Rect2(strip.position, strip.size)), "inside the map area")
	_stage.run.recorder.begin_round()
	_stage.run.damage.apply(CombatFixture.hit(_stage.run.player, _stage.run.living_enemies()[0], 1000.0, null))
	_stage.run.tracker.record_use("You drank a Health Potion.")
	_stage.ctx.hud.refresh()
	texts = strip.texts()
	assert_eq(texts["standing"], card.enemy_count() - 1)
	assert_eq(texts["clean"], "NOT CLEAN")
	assert_eq(texts["clean_tip"], "Not clean: You drank a Health Potion. A win still pays the purse, 66.")


func test_the_sidebar_reads_the_bout() -> void:
	_bout(Enums.BoutTier.NOVICE)
	await wait_frames(2)
	var rows := _stage.ctx.hud.sidebar().header().texts()
	var card := _card(Enums.BoutTier.NOVICE)
	assert_eq(rows["dungeon"], "Colosseum")
	assert_eq(rows["floor"], "Novice bout · %s" % card.arena.display_name)
	assert_eq(rows["badge"], "BOUT")
	assert_eq(rows["mode"], "Thu 19 Nov")
	assert_eq(rows["gold"], "Purse 27", "the day's Novice purse by its difficulty (steps 6 and 7)")


func test_the_banner_names_the_bout() -> void:
	_bout(Enums.BoutTier.CHAMPION)
	var banner := _stage.ctx.hud.floor_banner()
	banner.show_floor(_stage.run)
	var lines := banner.lines()
	assert_eq(lines[0], "Champion bout")
	assert_eq(lines[1], _card(Enums.BoutTier.CHAMPION).arena.display_name)
	assert_eq(lines[2], FloorBanner.GOAL_BOUT)


func test_the_escape_menu_yields_the_bout() -> void:
	_bout(Enums.BoutTier.VETERAN)
	await wait_frames(2)
	_stage.ctx.dialogs.open_escape_menu()
	await wait_frames(1)
	var menu := Overlay.top_modal() as GameDialog
	assert_not_null(menu)
	assert_true(_buttons(menu).has("Yield the bout"))
	assert_false(_buttons(menu).has("Abandon run"))
	_stage.ctx.dialogs.open_yield()
	await wait_frames(1)
	var dialog := Overlay.top_modal() as GameDialog
	assert_eq(dialog.spec.title, RunDialogs.YIELD_TITLE)
	assert_true(_lines(dialog)[0].begins_with("You walk out alive. The fee (15)"))
	dialog.press(&"yield")
	await wait_frames(3)
	assert_true(_stage.run.ended)
	assert_eq(_stage.run.end_kind, Enums.RunEnd.YIELDED)


func test_an_ironman_yield_needs_no_hold_and_never_deletes() -> void:
	_bout(Enums.BoutTier.CHAMPION, true)
	await wait_frames(2)
	_stage.ctx.dialogs.open_yield()
	await wait_frames(1)
	var dialog := Overlay.top_modal() as GameDialog
	assert_true(_lines(dialog).has("Ironman: a yield never deletes Tester. Only a death does."))
	dialog.press(&"yield")
	await wait_frames(3)
	assert_eq(_stage.run.end_kind, Enums.RunEnd.YIELDED)
	assert_eq(_stage.sink.deletes.size(), 0)


func test_the_quit_dialog_yields_a_bout() -> void:
	_bout(Enums.BoutTier.NOVICE, true)
	await wait_frames(2)
	_stage.ctx.dialogs.open_quit()
	await wait_frames(1)
	var dialog := Overlay.top_modal() as GameDialog
	assert_true(_lines(dialog).has(RunDialogs.QUIT_BOUT_LINE))
	assert_false(_buttons(dialog).has("Hold to quit"), "quitting a bout costs no profile: no hold")


func test_victory_shows_the_banner_then_writes_the_win() -> void:
	_bout(Enums.BoutTier.NOVICE)
	await wait_frames(2)
	_kill_all()
	_stage.run.submit(WaitAction.new())
	_stage.finish_replay()
	# Milestone 21 step 5 (UI_DESIGN 33.6): the victory sequence's banner from 0.45 s, the win written at 3 s.
	var banner := _stage.ctx.hud.floor_banner()
	assert_true(await wait_until(func() -> bool: return banner.is_victory(), 2.0), "the VICTORY banner")
	assert_eq(banner.lines()[1], "VICTORY")
	assert_eq(banner.lines()[2], "Purse +27")
	assert_eq(banner.lines()[3], "CLEAN +6")
	assert_true(PlayStage.toast_texts().has("Victory! The crowd pays 27 (+6 clean)."), "its toast")
	assert_false(_stage.run.ended, "the banner holds")
	assert_true(await wait_until(func() -> bool: return _stage.run.ended, 4.0), "the win is written after it")
	assert_eq(_stage.run.end_kind, Enums.RunEnd.WON)
	assert_eq(_stage.sink.commit_count(), 1)
	# The end plays out (its leave fade) before the stage goes.
	assert_true(await wait_until(func() -> bool: return _stage.ended.size() == 1, 4.0), "the summary opens")


func test_the_ledger_tab_shows_the_colosseum_line() -> void:
	var line := LedgerTab.colosseum_line({"purses": 91, "arena": 50, "bouts": 2})
	assert_eq(line, {"label": "Colosseum · 2 bouts won", "value": "+41"})
	assert_eq(LedgerTab.colosseum_line({"found": 70}), {})
	assert_eq(LedgerTab.colosseum_line({"purses": 0, "arena": 15, "bouts": 0})["value"], "-15")
