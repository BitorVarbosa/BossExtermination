class_name PlayStage
extends RefCounted
## Test helper of the play module (M15): the real scenes/world/world.tscn (auto_start off) under the root of a
## 960×540 canvas (the headless root window is 64×64), started with WorldScene.start_run on the shipped content and a
## kit profile (nothing is saved since BE phase A2). The run's MessageLog is a PlayRecordingLog
## ([member ui_log]) that the sidebar log and the Messages window show. The end of the run and quitting are recorded
## instead of changing scenes. [method arena] swaps the generated floor for a small one drawn as text (RunFixture.arena)
## and redraws the world; [method spawn] adds an entity and its view. The replay runs on a manual clock by default, so a
## test decides when the picture catches up ([method finish_replay], [method advance]); [param instant] plays every
## batch at once on the real clock instead (travel and rest tests). [method dispose] frees everything.

const SCENE := preload("res://scenes/world/world.tscn")
## The canvas the tests lay out on.
const CANVAS := Vector2i(960, 540)

## The dungeon scene under test.
var scene: WorldScene = null
## Its context.
var ctx: WorldContext = null
## The run.
var run: RunSession = null
## A RunFixture wrapping the run (arena, spawn, helpers); its own signal recordings stay empty.
var fx: RunFixture = null
## The results the end of the run handed on, in order.
var ended: Array[RunResult] = []
## How many times quitting was asked for.
var quits: int = 0
## The log lines the UI wrote and the core's replayed ones (a PlayRecordingLog).
var ui_log: PlayRecordingLog = null

var _tree: SceneTree = null
var _old_size: Vector2i = Vector2i.ZERO


## A started stage on [param tree]: a [param run_seed] run of the default dungeon for a kit profile; [param instant]
## plays the replay at the Instant speed on the real clock. Proposed addition (slice 5): [param source] replaces the kit
## profile. (BE phase A3 removed the run's guild party and pet.)
static func make(tree: SceneTree, run_seed: int = RunFixture.SEED, instant: bool = false,
		source: PlayerProfile = null) -> PlayStage:
	var stage := PlayStage.new()
	stage._tree = tree
	stage._old_size = tree.root.size
	_set_root_size(tree, CANVAS)
	Overlay.reset()
	stage.scene = SCENE.instantiate() as WorldScene
	stage.scene.auto_start = false
	stage.scene.end_handler = stage._on_ended
	stage.scene.quit_handler = stage._on_quit
	tree.root.add_child(stage.scene)
	var replay := stage.scene.get_node("%Replay") as ReplayPlayer
	replay.manual_clock = not instant
	var profile := source if source != null else RunFixture.kit_profile()
	var selection := RunSelection.make(profile.name, DB.config.default_run.id, run_seed)
	stage.scene.start_run(selection, profile)
	stage.ctx = stage.scene.context
	stage.run = stage.ctx.run
	stage.ui_log = PlayRecordingLog.new()
	stage.ctx.messages = stage.ui_log
	# The views of the log were bound to the scene's first MessageLog: they show the recording log now, so play tests
	# see what the sidebar and the Messages window show.
	if stage.ctx.hud != null:
		stage.ctx.hud.sidebar().log_view().bind(stage.ui_log)
	if stage.ctx.windows != null and stage.ctx.windows.messages() != null:
		stage.ctx.windows.messages().bind(stage.ctx)
	if not stage.ctx.replay.event_played.is_connected(stage._on_event_played):
		stage.ctx.replay.event_played.connect(stage._on_event_played)
	if instant:
		replay.set_animation_speed(0.0)
	stage.fx = RunFixture.new()
	stage.fx.run = stage.run
	stage.finish_replay()
	return stage


## BE phase C3: a started stage running the dev hunt (HuntFixture.selection: the Warden against Morvath on seed
## [param run_seed]) instead of an arena run; [param instant] as in [method make].
static func make_hunt(tree: SceneTree, run_seed: int = RunFixture.SEED, instant: bool = false) -> PlayStage:
	var stage := PlayStage.new()
	stage._tree = tree
	stage._old_size = tree.root.size
	_set_root_size(tree, CANVAS)
	Overlay.reset()
	stage.scene = SCENE.instantiate() as WorldScene
	stage.scene.auto_start = false
	stage.scene.end_handler = stage._on_ended
	stage.scene.quit_handler = stage._on_quit
	tree.root.add_child(stage.scene)
	var replay := stage.scene.get_node("%Replay") as ReplayPlayer
	replay.manual_clock = not instant
	stage.scene.start_run(HuntFixture.selection(run_seed))
	stage.ctx = stage.scene.context
	stage.run = stage.ctx.run
	stage.ui_log = PlayRecordingLog.new()
	stage.ctx.messages = stage.ui_log
	if stage.ctx.hud != null:
		stage.ctx.hud.sidebar().log_view().bind(stage.ui_log)
	if not stage.ctx.replay.event_played.is_connected(stage._on_event_played):
		stage.ctx.replay.event_played.connect(stage._on_event_played)
	if instant:
		replay.set_animation_speed(0.0)
	stage.fx = RunFixture.new()
	stage.fx.run = stage.run
	stage.finish_replay()
	return stage


## Replaces the floor by [param rows] ("#" walls) with the hero on [param hero_cell] (RunFixture.arena), then redraws
## the world and gives every entity its view.
func arena(rows: Array[String], hero_cell: Vector2i) -> WorldMap:
	finish_replay()
	var dfloor := fx.arena(rows, hero_cell)
	redraw()
	return dfloor


## An open [param width] x [param height] arena with the hero on [param hero_cell].
func open_arena(width: int, height: int, hero_cell: Vector2i) -> WorldMap:
	var rows: Array[String] = []
	for y in height:
		var row := ""
		for x in width:
			row += "#" if x == 0 or y == 0 or x == width - 1 or y == height - 1 else "."
		rows.append(row)
	return arena(rows, hero_cell)


## Spawns the DB template [param template_id] at [param cell] (its SPAWN is dropped: the view is made here), updates
## the field of view and redraws.
func spawn(template_id: StringName, cell: Vector2i, opts: Dictionary = {}) -> Entity:
	var e := fx.spawn(template_id, cell, opts)
	run.recorder.take_batch()
	run.update_fov()
	redraw()
	return e


## Rebuilds the world on the run's floor, rebinds the replay (it forgets its views) and spawns a view for every live
## entity, then reconciles the fog.
func redraw() -> void:
	var world := ctx.world
	ctx.replay.bind(world, run)
	world.rebuild(run.current_floor)
	for e: Entity in run.registry.live():
		if world.view_of(e.id) == null and run.current_floor.occupancy.has(e):
			world.spawn_view(e, e.cell)
	world.reconcile()


## Marks every cell of the floor explored (travel needs explored cells) and redraws.
func explore_all() -> void:
	run.current_floor.explored.fill(1)
	redraw()


## Finishes every queued replay batch now.
func finish_replay() -> void:
	ctx.replay.skip_to_end()


## Advances the manual replay clock by [param seconds].
func advance(seconds: float) -> void:
	ctx.replay.advance(seconds)


## Moves the hero to [param cell] (RunFixture.teleport_player) and redraws.
func teleport(cell: Vector2i) -> void:
	fx.teleport_player(cell)
	redraw()


## The hero.
func hero() -> Entity:
	return run.player if run != null else null


## The round counter.
func round_index() -> int:
	return run.turns.round_index if run != null and run.turns != null else -1


## A key event pushed through the root viewport ([param keycode] as the logical and the physical key).
func key(keycode: Key, shift: bool = false, ctrl: bool = false, pressed: bool = true, echo: bool = false) -> void:
	_tree.root.push_input(key_event(keycode, shift, ctrl, pressed, echo))


## Presses and releases [param keycode].
func tap(keycode: Key, shift: bool = false, ctrl: bool = false) -> void:
	key(keycode, shift, ctrl, true)
	key(keycode, shift, ctrl, false)


## A key event (not pushed).
static func key_event(keycode: Key, shift: bool = false, ctrl: bool = false, pressed: bool = true,
		echo: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	event.echo = echo
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	return event


## A mouse button event at [param pos] (not pushed).
static func button_event(button: MouseButton, pos: Vector2 = Vector2(100, 100), pressed: bool = true,
		double: bool = false) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = pos
	event.global_position = pos
	event.pressed = pressed
	event.double_click = double
	return event


## The texts of the toasts on screen.
static func toast_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for view: ToastView in Overlay.toast_stack().toasts():
		out.append(view.message)
	return out


## The top modal as a GameDialog, or null.
static func top_dialog() -> GameDialog:
	return Overlay.top_modal() as GameDialog


## Frees the scene (it disposes the run), resets the Overlay and restores the canvas size.
func dispose() -> void:
	if scene != null and is_instance_valid(scene):
		if scene.get_parent() != null:
			scene.get_parent().remove_child(scene)
		scene.free()
	scene = null
	ctx = null
	run = null
	fx = null
	Overlay.reset()
	if _tree != null and _old_size != Vector2i.ZERO:
		_set_root_size(_tree, _old_size)


# Gives the root window [param canvas] and lets DisplayScale apply it at once. DisplayScale follows a root resize only
# at the end of the frame (deferred, as the game needs), while a stage is built and used inside one synchronous step:
# without this the scene laid out on the previous canvas (in a file run alone, the headless root's own 64×64, a
# 113×64 visible rect), so the free rect had no width and the encounter window took its compact width.
static func _set_root_size(tree: SceneTree, canvas: Vector2i) -> void:
	tree.root.size = canvas
	DisplayScale.refresh()


func _on_ended(result: RunResult) -> void:
	ended.append(result)


func _on_quit() -> void:
	quits += 1


# Every replayed LOG line goes to the recording only (has_line sees the core's lines too, even one the HUD's fog rule
# drops); the model itself gets the HUD's lines once, as in the game, so the views show no doubled " ×2" lines.
func _on_event_played(ev: VisualEvent) -> void:
	if ev != null and ev.kind == Enums.VisualKind.LOG and ui_log != null:
		ui_log.lines.append({"text": ev.text, "tone": ev.tag})
