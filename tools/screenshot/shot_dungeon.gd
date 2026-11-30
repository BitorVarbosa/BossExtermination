extends RefCounted
## One dungeon capture stage of the screenshot tool (tools/screenshot.tscn, M17): the real scenes/dungeon/dungeon.tscn
## started on the fixture's daily (ShotFixture) with the hero's stored profile, the stash and SaveManager's own sink
## (writing into the fixture's memory save), plus the few harness doors a capture needs.
##
## Why it exists: every dungeon state starts from the same run (seed 20261023, the online daily of 2026-10-23), so the
## pictures are comparable. States act through the game's real doors: key events for commands, the windows' open
## methods, PlayerInput through the keys. Only setup goes around the rules, and only through the core's own services:
## [method spawn] places an enemy with EntityFactory (its SPAWN is replayed like any other), [method set_hp] sets a
## pool. The world's hovered cell is read from the OS pointer every frame (CursorHints), which a windowed capture cannot
## place on a cell, so [method hover] uses CursorHints.show_at and freezes the hints while the picture is taken (the
## documented capture door of M15).

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")
## The dungeon scene.
const SCENE_PATH := "res://scenes/dungeon/dungeon.tscn"

## The tree.
var tree: SceneTree = null
## The dungeon scene.
var scene: DungeonScene = null
## Its context.
var ctx: DungeonContext = null
## The run.
var run: RunSession = null
## The results the end of the run handed on (DungeonScene.end_handler), in order.
var results: Array[RunResult] = []
## How many times quitting was asked for.
var quits: int = 0


## Starts the hero's daily under [param parent] at the replay speed [param speed] (0 = Instant) and plays the opening
## batch at once. Returns "" or what went wrong. Addition (the Colosseum, slice 4): [param selection] starts another
## run instead (a bout).
func start(parent: Node, speed: float = 0.0, selection: RunSelection = null) -> String:
	tree = parent.get_tree()
	Overlay.reset()
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		return "the dungeon scene does not load"
	scene = packed.instantiate() as DungeonScene
	scene.auto_start = false
	scene.end_handler = _on_ended
	scene.quit_handler = _on_quit
	parent.add_child(scene)
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	if profile == null:
		return "the hero %s is not stored" % ShotFixture.HERO
	var chosen := selection if selection != null else ShotFixture.daily_selection()
	scene.start_run(chosen, profile, SaveManager.stash_records(), SaveManager.run_sink(), false)
	ctx = scene.context
	if ctx == null or ctx.run == null:
		return "the run did not start"
	run = ctx.run
	ctx.replay.set_animation_speed(speed)
	ctx.replay.skip_to_end()
	await ShotUtil.frames(tree, 3)
	return ""


## Waits until the opening floor banner has faded out (at most 4 s).
func wait_banner_gone() -> void:
	if ctx == null or ctx.hud == null or ctx.hud.floor_banner() == null:
		return
	var banner := ctx.hud.floor_banner()
	await ShotUtil.until(tree, func() -> bool: return not banner.is_showing(), 4.0)
	await ShotUtil.frames(tree, 2)


## Waits until the replay is idle and caught up (at most [param timeout] s); returns whether it is.
func wait_idle(timeout: float = 8.0) -> bool:
	var replay: ReplayPlayer = ctx.replay if ctx != null else null
	if replay == null:
		return true
	return await ShotUtil.until(tree, func() -> bool:
		return not is_instance_valid(replay) or (not replay.is_busy() and replay.pending_batches() == 0), timeout)


## The hero.
func hero() -> Entity:
	return run.player if run != null else null


## Visible, walkable, empty cells at a Chebyshev distance between [param min_d] and [param max_d] from the hero,
## nearest first, then by row and column (deterministic).
func free_cells(min_d: int, max_d: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var origin := hero().cell
	var dfloor := run.current_floor
	for y in range(origin.y - max_d, origin.y + max_d + 1):
		for x in range(origin.x - max_d, origin.x + max_d + 1):
			var c := Vector2i(x, y)
			var d := Dir8.chebyshev(origin, c)
			if d < min_d or d > max_d or not dfloor.in_bounds(c):
				continue
			if dfloor.is_walkable(c) and dfloor.is_visible(c) and dfloor.occupancy.at(c).is_empty():
				out.append(c)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := Dir8.chebyshev(origin, a)
		var db := Dir8.chebyshev(origin, b)
		if da != db:
			return da < db
		if a.y != b.y:
			return a.y < b.y
		return a.x < b.x)
	return out


## The first cell c (in [method free_cells] order) for which c + every offset of [param offsets] is also a free cell
## within [param min_d]..[param max_d]; (-1, -1) when none.
func find_pattern(offsets: Array[Vector2i], min_d: int, max_d: int) -> Vector2i:
	var cells := free_cells(min_d, max_d)
	var lookup := {}
	for c: Vector2i in cells:
		lookup[c] = true
	for c: Vector2i in cells:
		var fits := true
		for offset: Vector2i in offsets:
			if not lookup.has(c + offset):
				fits = false
				break
		if fits:
			return c
	return DungeonView.NO_CELL


## Spawns the DB template [param template_id] on [param cell] through EntityFactory (HP [param hp] when above 0),
## updates the field of view and replays the SPAWN at once. Null when the template is unknown. Addition (milestone 22
## step 1): [param opts] are the factory's spawn options ([code]level[/code], [code]rank[/code]).
func spawn(template_id: StringName, cell: Vector2i, hp: float = -1.0, opts: Dictionary = {}) -> Entity:
	var template := DB.get_def(template_id) as EntityTemplate
	if template == null:
		push_warning("Screenshot: unknown template %s." % template_id)
		return null
	var e := run.factory.spawn(template, cell, opts)
	if e != null and hp > 0.0 and e.stats != null and e.stats.hp != null:
		e.stats.hp.set_current(hp)
	run.update_fov()
	await flush()
	return e


## Sets [param e]'s HP to [param hp] (a pool change outside the rules, for setup) and lets the picture follow.
func set_hp(e: Entity, hp: float) -> void:
	if e == null or e.stats == null or e.stats.hp == null:
		return
	e.stats.hp.set_current(hp)
	await flush()


## Plays what the recorder holds now (setup spawns) through the replay at once and lets the views reconcile.
func flush() -> void:
	var batch := run.recorder.take_batch()
	batch.round_index = run.turns.round_index if run.turns != null else 0
	batch.floor_index = run.floor_index
	ctx.replay.play(batch)
	ctx.replay.skip_to_end()
	await ShotUtil.frames(tree, 3)


## Shows the world hints of [param cell] as if the pointer rested there (CursorHints.show_at), then freezes the hints
## so the next frame's pointer reading does not replace them. Use with a zero tooltip delay (Settings) for the
## tooltip and the threat zone to show at once.
func hover(cell: Vector2i) -> void:
	ctx.hints.process_mode = Node.PROCESS_MODE_INHERIT
	ctx.hints.show_at(cell)
	ctx.hints.process_mode = Node.PROCESS_MODE_DISABLED
	# The hint chip follows the OS pointer every frame too: it is put where it would stand with the pointer resting
	# on the cell's centre, and held there (ShotSession.end lets it follow the pointer again).
	var chip := Overlay.hint_chip()
	if chip != null and chip.visible:
		chip.process_mode = Node.PROCESS_MODE_DISABLED
		chip.place_at(cell_rect(cell).get_center().floor())
	await ShotUtil.frames(tree, 3)


## Moves the hero onto [param cell] (setup outside the rules: Occupancy.move and the field of view), lets the replay
## reconcile every view and snaps the camera.
func teleport(cell: Vector2i) -> void:
	run.current_floor.occupancy.move(hero(), cell)
	run.update_fov()
	await flush()
	ctx.world.camera().snap()
	await ShotUtil.frames(tree, 2)


## The canvas rectangle of [param cell].
func cell_rect(cell: Vector2i) -> Rect2:
	return ctx.world.cell_canvas_rect(cell)


## The move action from the hero toward the adjacent [param cell] (&"" when not adjacent).
func move_action_toward(cell: Vector2i) -> StringName:
	var d := cell - hero().cell
	var names := {Vector2i(0, -1): &"move_n", Vector2i(1, -1): &"move_ne", Vector2i(1, 0): &"move_e",
			Vector2i(1, 1): &"move_se", Vector2i(0, 1): &"move_s", Vector2i(-1, 1): &"move_sw", Vector2i(-1, 0): &"move_w",
			Vector2i(-1, -1): &"move_nw"}
	return names.get(d, &"")


## The first live entity whose template is [param template_id], or null.
func entity_of(template_id: StringName) -> Entity:
	for e: Entity in run.registry.live():
		if e.template != null and e.template.id == template_id:
			return e
	return null


## The bag slot holding [param item_id], or -1.
func bag_slot_of(item_id: StringName) -> int:
	var bag := hero().inventory
	for i in bag.capacity:
		var stack := bag.stack_at(i)
		if stack != null and stack.def != null and stack.def.id == item_id:
			return i
	return -1


## Presses the leave key until the leave dialog is open (at most twice: a travel onto the door stops on arrival when a
## hostile comes into view, and then a second press asks). Returns how many presses it took, 0 when it never opened.
func open_leave_dialog() -> int:
	for presses in range(1, 3):
		await ShotUtil.press_action(tree, &"leave")
		await wait_idle()
		if await ShotUtil.until(tree, func() -> bool: return ctx.dialogs.dialog_of(&"leave") != null, 2.0):
			return presses
		if not run.is_on_exit():
			return 0
	return 0


## Plays rounds by pressing the wait key until [param condition] holds or [param max_rounds] were pressed; returns
## whether it holds. The replay plays each round before the next press.
func wait_rounds_until(condition: Callable, max_rounds: int = 10) -> bool:
	for _i in max_rounds:
		if bool(condition.call()) or run == null or run.ended:
			break
		await ShotUtil.press_action(tree, &"wait")
		await wait_idle()
	return bool(condition.call())


func _on_ended(result: RunResult) -> void:
	results.append(result)


func _on_quit() -> void:
	quits += 1
