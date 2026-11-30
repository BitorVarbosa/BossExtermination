extends RefCounted
## The screenshot states of milestone 22's step 2, the ladder (UI_DESIGN 34.3 to 34.6, 34.12; tools/screenshot.tscn,
## M17): the descent dialog of the fixture's level-3 hero at floor 1's stairs (floor 2's band above the party, with a
## pile of seen loot left), the first floor's banner with its band, the exit door's one-time hint (the fixture's hero
## has never seen it), the Daily card's ladder on a weekday and on a Saturday, and the weekend confirmation's lines.

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotDungeon := preload("res://tools/screenshot/shot_dungeon.gd")
## A Monday and the Saturday after it (the menu's clock).
const MONDAY := {"year": 2026, "month": 11, "day": 23, "hour": 10, "minute": 17, "second": 55}
const SATURDAY := {"year": 2026, "month": 11, "day": 28, "hour": 10, "minute": 17, "second": 55}


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "daily_ladder", "about": "The Daily card's ladder on a Monday: six bands, the hero's floor framed, YOU",
				"method": "s_daily_ladder"},
		{"id": "daily_ladder_weekend", "about": "The Daily card on a Saturday: nine bands, 9 floors: a long dungeon",
				"method": "s_daily_ladder_weekend"},
		{"id": "weekend_ladder_dialog", "about": "The Saturday's confirmation: 9 floors against 6, floors 7 to 9's bands",
				"method": "s_weekend_ladder_dialog"},
		{"id": "floor_banner_band", "about": "The first floor's banner: FLOOR 1 · LEVELS 1–5 in its tone (34.4)",
				"method": "s_floor_banner_band"},
		{"id": "exit_hint", "about": "The exit door's one-time hint after the banner, on the hero's first daily (34.5)",
				"method": "s_exit_hint"},
		{"id": "descent_dialog", "about": "The stairs of floor 1: Floor 2 · Levels 7 to 11 above a level-3 party, a "
				+ "pile left behind (34.3)", "method": "s_descent_dialog"},
	]


## The home screen on Monday 23 Nov 2026: the Daily card's ladder strip.
func s_daily_ladder(s: ShotSession) -> String:
	return await _home_on(s, MONDAY, 6)


## The home screen on Saturday 28 Nov 2026: nine cells.
func s_daily_ladder_weekend(s: ShotSession) -> String:
	return await _home_on(s, SATURDAY, 9)


## D on the Saturday's home screen opens the confirmation with the extra floors' bands.
func s_weekend_ladder_dialog(s: ShotSession) -> String:
	var error: String = await _home_on(s, SATURDAY, 9)
	if not error.is_empty():
		return error
	await ShotUtil.tap_key(s.tree, KEY_D)
	await ShotUtil.seconds(s.tree, 0.3)
	if not (Overlay.top_modal() is GameDialog):
		return "D did not open the weekend confirmation"
	return ""


## The daily's first frames: the banner holds "FLOOR 1 · LEVELS 1–5".
func s_floor_banner_band(s: ShotSession) -> String:
	var d := await s.dungeon(0.0)
	if d == null:
		return s.failure
	var banner := d.ctx.hud.floor_banner()
	if not banner.is_showing() or not banner.lines()[0].begins_with("Floor 1 · Levels"):
		return "the banner does not show floor 1's band (%s)" % banner.lines()[0]
	await ShotUtil.seconds(s.tree, FloorBanner.FADE_IN + 0.3)
	return ""


## The banner has faded: the exit hint's toast and its log line.
func s_exit_hint(s: ShotSession) -> String:
	var d := await s.dungeon(0.0)
	if d == null:
		return s.failure
	if not d.run.exit_hint_due:
		return "the fixture's hero has seen the exit hint already"
	await d.wait_banner_gone()
	var shown := func() -> bool:
		for toast: ToastView in Overlay.toast_stack().toasts():
			if toast.message == RunSession.EXIT_HINT:
				return true
		return false
	if not await ShotUtil.until(s.tree, shown, 6.0):
		return "no exit hint toast"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## The hero on floor 1's stairs with a pile of seen loot beside it: the descent dialog.
func s_descent_dialog(s: ShotSession) -> String:
	var d := await s.dungeon(0.0)
	if d == null:
		return s.failure
	await d.wait_banner_gone()
	var stairs := d.run.current_floor.stairs
	await d.teleport(stairs)
	var cells := d.free_cells(1, 2)
	if cells.is_empty():
		return "no cell for a pile beside the stairs"
	var stacks: Array[ItemStack] = [ItemStack.new(DB.get_def(&"it.heal") as ItemDef, 2)]
	ItemPiles.drop(d.run, cells[0], stacks)
	d.run.update_fov()
	await d.flush()
	await ShotUtil.frames(s.tree, 2)
	d.ctx.dialogs.try_descend()
	await ShotUtil.seconds(s.tree, 0.35)
	var dialog := Overlay.top_modal() as GameDialog
	if dialog == null or not dialog.spec.title.begins_with("Floor 2 · Levels"):
		return "the stairs did not open the descent dialog"
	return ""


# Opens the menu on [param date] and checks the ladder shows [param cells] cells.
func _home_on(s: ShotSession, date: Dictionary, cells: int) -> String:
	var menu := await s.open_menu()
	s.clock.date = date.duplicate()
	var home := menu.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	home.refresh()
	await ShotUtil.frames(s.tree, 3)
	var ladder := home.daily_ladder()
	if not ladder.is_visible_in_tree() or ladder.texts().size() != cells:
		return "the Daily card shows %d ladder cells, not %d" % [ladder.texts().size(), cells]
	return ""
