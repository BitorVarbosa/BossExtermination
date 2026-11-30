extends RefCounted
## The screenshot states of milestone 22's step 1, levels (UI_DESIGN 34.2, 34.12; tools/screenshot.tscn, M17). Each
## starts the fixture's daily in the real dungeon scene, makes the hero level [constant HERO_LEVEL] (its entity's
## level, which the gap reads) and stages enemies at chosen levels through the factory's level option, one of each
## gap tone and one "Lv ??", then shows the enemy tooltip, the In-view rows, the target card and Inspect. The Library's
## bestiary page with its range is the library states' library_beasts.

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotDungeon := preload("res://tools/screenshot/shot_dungeon.gd")
## The hero's level in these states: each tone then has a level the content holds.
const HERO_LEVEL := 20
## The staged enemies, one per tone against level 20 (template, level, rank or -1 for the kind's): grey 8, green 15,
## yellow 21, orange 25, red 28, then "Lv ??" 40 (the Five-Headed Hydra, elite).
const STAGED: Array[Array] = [
	[&"enemy.goblin", 8, -1], [&"enemy.gnoll", 15, -1], [&"enemy.orc_warrior", 21, -1], [&"enemy.troll", 25, -1],
	[&"enemy.ogre2", 28, -1], [&"enemy.five_headed_hydra", 40, -1],
]
## The tooltip gallery's columns and the gap between its panels.
const GALLERY_COLUMNS := 3
const GALLERY_GAP := 6


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "levels_tooltip", "about": "A level-40 Hydra hovered by a level-20 hero: Lv ?? with its skull, ELITE, "
				+ "Far beyond you. (34.2)", "method": "s_levels_tooltip"},
		{"id": "levels_tooltip_tones", "about": "The enemy tooltips of every gap tone, side by side (grey, green, "
				+ "yellow, orange, red, Lv ??)", "method": "s_levels_tooltip_tones"},
		{"id": "levels_inview", "about": "Six In-view rows with their level badges, one a boss with its BOSS chip",
				"method": "s_levels_inview"},
		{"id": "levels_target", "about": "Frost Bolt aimed at a level-25 Troll: the card's badge and Level gap -8%",
				"method": "s_levels_target"},
		{"id": "levels_inspect", "about": "Inspect on a level-25 Troll: Lv 25 · Strong and the level's effect line",
				"method": "s_levels_inspect"},
	]


## The Hydra (level 40) hovered: its world tooltip with "Lv ??", the skull, ELITE and "Far beyond you.".
func s_levels_tooltip(s: ShotSession) -> String:
	var d := await _leveled_dungeon(s)
	if d == null:
		return s.failure
	var hydra := await _spawn_near(d, &"enemy.five_headed_hydra", 40, 3, 4)
	if hydra == null:
		return "no cell for the Hydra"
	s.set_setting(Settings.TOOLTIP_DELAY, 0.0)
	await d.hover(hydra.cell)
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 1.0):
		return "no tooltip over the hovered Hydra"
	await ShotUtil.frames(s.tree, 3)
	return ""


## The six staged enemies' tooltips laid out in a grid over the map (a review picture: one tooltip a tone).
func s_levels_tooltip_tones(s: ShotSession) -> String:
	var d := await _leveled_dungeon(s)
	if d == null:
		return s.failure
	var staged := await _stage_all(d)
	if staged.size() < STAGED.size():
		return "only %d of %d enemies found a cell" % [staged.size(), STAGED.size()]
	var layer := CanvasLayer.new()
	layer.layer = 90
	# Under the session's stage, so ShotSession.end frees it with the state.
	s.stage.add_child(layer)
	var x := 4.0
	var y := 4.0
	var row_height := 0.0
	for i in staged.size():
		var tip := EntityTooltips.build(staged[i], d.run)
		tip.footer = ""
		var view := TooltipView.new()
		layer.add_child(view)
		view.show_content(tip)
		await ShotUtil.frames(s.tree, 1)
		var shown := view.needed_size()
		if i > 0 and i % GALLERY_COLUMNS == 0:
			x = 4.0
			y += row_height + GALLERY_GAP
			row_height = 0.0
		view.position = Vector2(x, y)
		x += shown.x + GALLERY_GAP
		row_height = maxf(row_height, shown.y)
	await ShotUtil.frames(s.tree, 3)
	return ""


## Six enemies in view with their badges; the Ogre staged as a boss for its BOSS chip.
func s_levels_inview(s: ShotSession) -> String:
	var d := await _leveled_dungeon(s)
	if d == null:
		return s.failure
	var staged := await _stage_all(d, &"enemy.ogre2", true)
	if staged.size() < STAGED.size():
		return "only %d of %d enemies found a cell" % [staged.size(), STAGED.size()]
	d.ctx.hud.sidebar().in_view().refresh()
	await ShotUtil.frames(s.tree, 3)
	return ""


## Frost Bolt (2) aimed at the level-25 Troll: the target card's badge and its "Level gap -8%".
func s_levels_target(s: ShotSession) -> String:
	var d := await _leveled_dungeon(s)
	if d == null:
		return s.failure
	var troll := await _spawn_near(d, &"enemy.troll", 25, 3, 4)
	if troll == null:
		return "no cell for the Troll"
	await ShotUtil.press_action(s.tree, &"hotbar_2")
	if not d.ctx.targeting.is_active():
		return "2 did not open Frost Bolt's targeting"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## Inspect (v) on the level-25 Troll: its badge, "Strong" and "Its level: -8% to your hits, +8% to its own.".
func s_levels_inspect(s: ShotSession) -> String:
	var d := await _leveled_dungeon(s)
	if d == null:
		return s.failure
	var troll := await _spawn_near(d, &"enemy.troll", 25, 2, 4)
	if troll == null:
		return "no cell for the Troll"
	d.ctx.windows.open_inspect(troll.id, false)
	var inspect := d.ctx.windows.inspect()
	if not await ShotUtil.until(s.tree, func() -> bool: return inspect.visible, 1.0):
		return "the Inspect window did not open"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


# The fixture's daily past its banner, its hero at HERO_LEVEL (the entity's level: the gap and the tones read it).
func _leveled_dungeon(s: ShotSession) -> ShotDungeon:
	var d := await s.dungeon(0.0)
	if d == null:
		return null
	await d.wait_banner_gone()
	d.run.player.level = HERO_LEVEL
	# The header's "Level 20" too (the profile's level; the gap reads the entity's).
	d.run.profile.level = HERO_LEVEL
	d.run.profile_changed.emit()
	await ShotUtil.frames(s.tree, 2)
	return d


# Spawns [param template_id] at [param level] on a free cell [param min_d] to [param max_d] from the hero, or null.
func _spawn_near(d: ShotDungeon, template_id: StringName, level: int, min_d: int, max_d: int,
		rank: int = -1) -> Entity:
	var cells := d.free_cells(min_d, max_d)
	if cells.is_empty():
		return null
	var opts := {"level": level}
	if rank >= 0:
		opts["rank"] = rank
	return await d.spawn(template_id, cells[0], -1.0, opts)


# Every STAGED enemy on its own free cell 2 to 6 from the hero ([param boss_id]'s as a boss), the nearest cells first;
# [param boss_first] stages the boss and the "Lv ??" Hydra first, 1 to 2 cells away, and the others 3 to 6 away, so
# the In-view list's first rows (the nearest) show them. Returns the spawned.
func _stage_all(d: ShotDungeon, boss_id: StringName = &"", boss_first: bool = false) -> Array[Entity]:
	var out: Array[Entity] = []
	var order: Array[Array] = STAGED.duplicate()
	if boss_first:
		order.sort_custom(func(a: Array, b: Array) -> bool: return _first_rank(a, boss_id) < _first_rank(b, boss_id))
	for entry: Array in order:
		var template_id: StringName = entry[0]
		var rank := Enums.Rank.BOSS if template_id == boss_id else int(entry[2])
		var near := boss_first and out.size() < 2
		var low := 1 if near else (3 if boss_first else 2)
		var e := await _spawn_near(d, template_id, int(entry[1]), low, 2 if near else 6, rank)
		if e != null:
			out.append(e)
	return out


# The staging rank of [param entry] for the In-view state: the boss, then the "Lv ??" Hydra, then the rest in order.
static func _first_rank(entry: Array, boss_id: StringName) -> int:
	if entry[0] == boss_id:
		return 0
	if entry[0] == &"enemy.five_headed_hydra":
		return 1
	return 2 + STAGED.find(entry)
