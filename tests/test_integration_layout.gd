extends TestCase
## M17's worst-case layout check (UI_DESIGN Appendix B 2: "Layout at 800×450, 960×504, 960×540 and 1280×720 with
## worst-case content (a 20-'W' name, the seed -2147483648, five conditions, four hostiles in view, 30 log lines, every
## window opened in turn): no overlap, no clipping, nothing over the sidebar, the hero visible in the free rect").
##
## The real dungeon scene (PlayStage) for an ironman named with 20 "W" in a random run of seed -2147483648, on an open
## arena with the stash chest beside the hero (bumped: a stash session), the four hostiles with the longest names in
## view, the five conditions on the hero, 30 long log lines and a refusal toast; then idle, each window alone (Bag,
## Stats, Skills, Stash, Inspect, Messages), the pairs (Bag + Inspect, Stash + Inspect, Bag + Messages, Inspect +
## Messages), the map overlay, aiming and the escape menu, at each canvas. In every state: the sidebar where 3.1 puts it;
## every open window inside the canvas, off the sidebar, apart from every other window, and every visible control of it
## inside it with no two absolutely placed buttons (or a button and a label) overlapping (the 4.10 rects: the Stats
## steppers); every toast inside the canvas, off the sidebar and off every open window (3.4); the hero's cell inside the
## free rect (3.8); the modal on top inside the canvas with its controls inside it; and every visible text drawn only
## with glyphs of its font (Appendix B 10, IntegrationUiLint). Before wave 5 two of these failed and every existing test
## passed: a toast over the Character window at 800×450 and the Stats tab's 24-px steppers.

## The four canvases of Appendix B 2.
const CANVASES: Array[Vector2i] = [Vector2i(800, 450), Vector2i(960, 504), Vector2i(960, 540), Vector2i(1280, 720)]
## The worst-case run: the lowest seed (its text is the longest) and a 20-character name of the widest letter.
const WORST_SEED := -2147483648
const HERO_NAME := "WWWWWWWWWWWWWWWWWWWW"
## The four hostiles with the longest names, placed in view.
const HOSTILES: Array[StringName] = [&"enemy.mushroom", &"enemy.conjurer", &"enemy.wraith", &"enemy.kobold"]
const HOSTILE_OFFSETS: Array[Vector2i] = [Vector2i(-4, -3), Vector2i(4, -3), Vector2i(-4, 3), Vector2i(5, 3)]
## The five conditions on the hero and their stacks (Guarded at 5).
const CONDITIONS := {&"cond.burn": 2, &"cond.poisoned": 2, &"cond.weakened": 1, &"cond.shield": 5, &"cond.enraged": 1}
## The log lines written, and the refusal toast shown in every state.
const LOG_LINES := 30
const TOAST := "You can't rest with enemies in view."
## The window sets opened in turn: the Character tabs alone, Inspect and Messages alone, the pairs.
const STATES: Array = [
	[], [&"bag"], [&"stats"], [&"skills"], [&"stash"], [&"inspect"], [&"messages"], [&"bag", &"inspect"],
	[&"stash", &"inspect"], [&"bag", &"messages"], [&"inspect", &"messages"],
]
## The arena (columns, rows) and the hero's cell in it.
const ARENA := Vector2i(30, 18)
const HERO_CELL := Vector2i(14, 9)
## How long a state may take to hold still (windows dock and slide, the camera eases), in real seconds.
const SETTLE_LIMIT := 2.0

var _stage: PlayStage = null
var _hostile_ids: Array[int] = []


func after_each() -> void:
	Overlay.clear_toasts()
	if _stage != null:
		_stage.dispose()
	_stage = null
	# The root's size is back: the logical canvas follows it (the size change alone does not re-apply it headless).
	DisplayScale.refresh()
	await wait_frames(1)


func test_the_worst_case_at_800x450_keeps_every_rule() -> void:
	await _check(CANVASES[0])


func test_the_worst_case_at_960x504_keeps_every_rule() -> void:
	await _check(CANVASES[1])


func test_the_worst_case_at_960x540_keeps_every_rule() -> void:
	await _check(CANVASES[2])


func test_the_worst_case_at_1280x720_keeps_every_rule() -> void:
	await _check(CANVASES[3])


## The window audit catches what it guards: two steppers colliding (24 px wide where 4.10 gives 16) and a label past
## the window's edge are reported, also inside an internal child (GameWindow's content); a stepper wholly on its row's
## selection button is a layer, not a collision.
func test_the_audit_reports_each_kind_of_overlap() -> void:
	var window := Panel.new()
	window.position = Vector2(100, 100)
	window.size = Vector2(200, 150)
	tree.root.add_child(window)
	var content := Control.new()
	content.size = window.size
	window.add_child(content, false, Node.INTERNAL_MODE_FRONT)
	var row := Button.new()
	row.position = Vector2(0, 6)
	row.size = Vector2(200, 24)
	content.add_child(row)
	var minus := Button.new()
	minus.position = Vector2(10, 10)
	minus.size = Vector2(24, 16)
	content.add_child(minus)
	var plus := Button.new()
	plus.position = Vector2(28, 10)
	plus.size = Vector2(16, 16)
	content.add_child(plus)
	var outside := Label.new()
	outside.text = "far"
	outside.position = Vector2(190, 40)
	content.add_child(outside)
	await wait_frames(1)
	var problems := IntegrationUiLint.window_problems(window, "probe")
	window.queue_free()
	var collisions := 0
	var outsides := 0
	for problem: String in problems:
		collisions += 1 if problem.contains("overlaps") else 0
		outsides += 1 if problem.contains("stands outside") else 0
	assert_eq(collisions, 1, "the steppers collide, the row's button under them does not: %s" % [problems])
	assert_eq(outsides, 1, "the label past the window's edge: %s" % [problems])
	assert_true(IntegrationUiLint.overlap(Rect2(0, 0, 10, 10), Rect2(5, 5, 10, 10)), "overlapping rects")
	assert_false(IntegrationUiLint.overlap(Rect2(0, 0, 10, 10), Rect2(10, 0, 10, 10)), "touching rects do not")
	assert_false(IntegrationUiLint.collide(Rect2(0, 0, 100, 20), Rect2(10, 2, 16, 16)), "a layer is no collision")


# --- The worst case -------------------------------------------------------------------------------------------------


# Builds the worst case on [param canvas] and audits every state.
func _check(canvas: Vector2i) -> void:
	_stage = PlayStage.make(tree, WORST_SEED, false, true)
	_stage.run.profile.name = HERO_NAME
	# The window of that canvas at ×1: DisplayScale applies it as the logical canvas (headless, setting the root's
	# size alone leaves the canvas PlayStage made, 960×540).
	tree.root.size = canvas
	DisplayScale.refresh()
	await wait_frames(2)
	assert_eq(tree.root.get_visible_rect().size, Vector2(canvas), "the logical canvas is %s" % canvas)
	_stage.open_arena(ARENA.x, ARENA.y, HERO_CELL)
	var ctx := _stage.ctx
	# A stash session: the chest beside the hero, bumped (the Stash tab is offered while it lasts, G24).
	var stash := _stage.spawn(&"prop.stash", HERO_CELL + Vector2i(1, 0))
	_stage.ctx.input.request_action(InteractAction.new(stash.id))
	_stage.finish_replay()
	assert_true(_stage.run.stash_open, "the stash session is open")
	for window: DungeonWindow in ctx.windows.open_windows():
		window.close()
	_hostile_ids.clear()
	for i in HOSTILES.size():
		var e := _stage.spawn(HOSTILES[i], HERO_CELL + HOSTILE_OFFSETS[i])
		_hostile_ids.append(e.id)
	var hero := _stage.hero()
	for id: StringName in CONDITIONS:
		var def := DB.get_def(id) as ConditionDef
		assert_not_null(def, "%s exists" % id)
		if def != null:
			hero.conditions.apply(def, int(CONDITIONS[id]), 0)
	_stage.run.recorder.take_batch()
	for i in LOG_LINES:
		ctx.messages.add(_log_line(i), &"" if i % 3 else &"warning", _stage.round_index())
	ctx.hud.refresh()
	await _settle()
	if not is_instance_valid(_stage.scene):
		return
	assert_eq(ctx.hud.sidebar().header().texts()["name"], HERO_NAME, "the sidebar shows the 20-W name")
	assert_eq(LookMode.hostile_order(_stage.run).size(), HOSTILES.size(), "the four hostiles are in view")
	assert_eq(hero.conditions.instances().size(), CONDITIONS.size(), "the five conditions are on the hero")
	var size_text := "%dx%d" % [canvas.x, canvas.y]
	for opened: Array in STATES:
		var names := PackedStringArray()
		for part: StringName in opened:
			names.append(String(part))
			_open(part)
		var where := "%s %s" % [size_text, "+".join(names) if not names.is_empty() else "idle"]
		await _audit(where, canvas)
		_close_windows()
		await wait_frames(2)
	# The map overlay.
	ctx.windows.toggle_map()
	await _settle()
	assert_true(ctx.windows.is_map_open(), "%s: the map overlay opened" % size_text)
	await _audit("%s map overlay" % size_text, canvas)
	if ctx.windows.is_map_open():
		ctx.windows.toggle_map()
	await wait_frames(2)
	# Aiming (the target card, the range, the edge arrows of the hostiles in view).
	var aimed := _aimed_skill()
	assert_not_null(aimed, "the kit has an aimed skill")
	if aimed != null:
		ctx.input.request_skill(aimed)
		assert_true(ctx.targeting.is_active(), "%s: aiming" % size_text)
		await _audit("%s aiming" % size_text, canvas)
		ctx.targeting.cancel()
		await wait_frames(2)
	# The escape menu.
	ctx.dialogs.open_escape_menu()
	await _audit("%s escape menu" % size_text, canvas)
	var menu := ctx.dialogs.dialog_of(&"menu")
	assert_not_null(menu, "%s: the escape menu opened" % size_text)
	if menu != null:
		menu.press(&"resume")
	await wait_frames(2)


# Shows the refusal toast, lets the state hold still, then checks every rule of the module doc.
func _audit(where: String, canvas: Vector2i) -> void:
	Overlay.clear_toasts()
	Overlay.toast(TOAST, &"warning")
	await _settle()
	if _stage == null or not is_instance_valid(_stage.scene):
		return
	var ctx := _stage.ctx
	var hud := ctx.hud
	var screen := Rect2(Vector2.ZERO, Vector2(canvas))
	var sidebar := hud.sidebar_rect()
	assert_eq(sidebar, Rect2(canvas.x - 240, 0, 240, canvas.y), "%s: the sidebar (3.1)" % where)
	var open := ctx.windows.open_windows()
	var rects: Array[Rect2] = []
	for window: DungeonWindow in open:
		var rect := window.get_global_rect()
		rects.append(rect)
		assert_true(screen.encloses(rect), "%s: %s %s inside the canvas" % [where, window.name, rect])
		assert_true(rect.end.x <= sidebar.position.x + 0.01, "%s: %s %s off the sidebar" % [where, window.name, rect])
		for problem: String in IntegrationUiLint.window_problems(window, where):
			fail(problem)
	for a in open.size():
		for b in range(a + 1, open.size()):
			assert_false(IntegrationUiLint.overlap(rects[a], rects[b]), "%s: %s %s and %s %s apart" % [where,
					open[a].name, rects[a], open[b].name, rects[b]])
	var toasts := 0
	for view: ToastView in Overlay.toast_stack().toasts():
		if not view.is_visible_in_tree():
			continue
		toasts += 1
		var rect := view.get_global_rect()
		assert_true(screen.encloses(rect), "%s: the toast %s inside the canvas" % [where, rect])
		assert_false(IntegrationUiLint.overlap(rect, sidebar), "%s: the toast %s off the sidebar" % [where, rect])
		for i in open.size():
			assert_false(IntegrationUiLint.overlap(rect, rects[i]), "%s: the toast %s off %s %s (3.4)" % [where,
					rect, open[i].name, rects[i]])
	assert_true(toasts > 0, "%s: the toast shows" % where)
	if not Overlay.has_modal():
		var free := hud.free_rect()
		var hero_cell := ctx.world.cell_canvas_rect(_stage.hero().cell)
		assert_true(free.has_area() and free.end.x <= sidebar.position.x + 0.01, "%s: the free rect %s in the map area"
				% [where, free])
		assert_true(free.grow(0.5).encloses(hero_cell), "%s: the hero's cell %s inside the free rect %s (3.8)" % [
				where, hero_cell, free])
	else:
		var top := Overlay.top_modal()
		var frame := _frame_of(top)
		assert_true(screen.grow(0.5).encloses(frame.get_global_rect()), "%s: the modal %s inside the canvas" % [where,
				frame.get_global_rect()])
		if frame != top:
			for problem: String in IntegrationUiLint.window_problems(frame, where):
				fail(problem)
	for problem: String in IntegrationUiLint.glyph_problems(tree.root, where):
		fail(problem)


# Opens the window of [param part] (a Character tab, Inspect on the first hostile, Messages) without the keyboard.
func _open(part: StringName) -> void:
	var windows := _stage.ctx.windows
	match part:
		&"inspect":
			windows.open_inspect(_hostile_ids[0], false)
		&"messages":
			if windows.messages() == null or not windows.messages().is_open():
				windows.toggle_messages(false)
		_:
			windows.open_character(part, false)


func _close_windows() -> void:
	for window: DungeonWindow in _stage.ctx.windows.open_windows():
		window.close()


# The panel a modal draws (a dialog's frame; the modal itself when it is its own panel): its first visible
# PanelContainer or Panel child, else the modal.
static func _frame_of(modal: Control) -> Control:
	if modal == null:
		return null
	for child: Node in modal.get_children(true):
		var control := child as Control
		if control != null and control.is_visible_in_tree() and (control is PanelContainer or control is Panel):
			return control
	return modal


# The first aimed skill the hero has (not the basic attack).
func _aimed_skill() -> SkillDef:
	for skill: SkillDef in _stage.hero().skills.available():
		if not skill.is_basic and skill.needs_aim():
			return skill
	return null


# A long log line: names, numbers and the separators the log uses.
static func _log_line(i: int) -> String:
	return "The Deep Elf Conjurer hits you with Conjure Flame for %d fire damage · Burn ×2 (%d of %d)." % [i + 3, i + 1,
		LOG_LINES]


# Waits until the open windows, the toasts, the free rect and the camera hold still for four frames (at least 0.3 s,
# at most SETTLE_LIMIT).
func _settle() -> void:
	var started := Time.get_ticks_msec()
	var last := ""
	var same := 0
	while Time.get_ticks_msec() - started < int(SETTLE_LIMIT * 1000.0):
		await wait_frames(1)
		if _stage == null or not is_instance_valid(_stage.scene):
			return
		var now := _picture()
		same = same + 1 if now == last else 0
		last = now
		if same >= 4 and Time.get_ticks_msec() - started >= 300:
			return


func _picture() -> String:
	var ctx := _stage.ctx
	var parts := PackedStringArray()
	for window: DungeonWindow in ctx.windows.open_windows():
		parts.append(str(window.get_global_rect()))
	for view: ToastView in Overlay.toast_stack().toasts():
		parts.append(str(view.get_global_rect()))
	parts.append(str(ctx.hud.free_rect()))
	parts.append(str(ctx.world.get_viewport().get_canvas_transform()))
	parts.append(str(ctx.world.cell_canvas_rect(_stage.hero().cell)))
	return "|".join(parts)
