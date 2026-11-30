class_name HudWorld
extends RefCounted
## A bound HUD over a real run, for the M13 hud tests: a RunFixture (the shipped content, a kit profile), a SubViewport
## of the canvas size under test (the HUD's CanvasLayer lays out in it, so 800×450, 960×540 and 1280×720 can be
## checked headless), the hud.tscn scene, a DungeonContext holding the run, its queries, a HotbarModel loaded from the
## profile, a MessageLog, fake action gate and world input (they record), Targeting and LookMode nodes whose signals the
## tests emit, and a ReplayPlayer on a null stage with a manual clock (the tests advance or skip it). The run's
## round_resolved feeds the replay, as DungeonScene wires it. A dev run: nothing is saved. Call [method dispose].

const HUD_SCENE := preload("res://scenes/ui/hud/hud.tscn")

## The run fixture.
var fixture: RunFixture
## The run.
var run: RunSession
## The context the HUD is bound with.
var ctx: DungeonContext
## The SubViewport the HUD lives in.
var viewport: SubViewport
## The HUD under test.
var hud: Hud
## The replay (null when made without one).
var replay: ReplayPlayer
## The recording action gate.
var input: HudFakeInput
## The recording world input.
var world_input: HudFakeWorldInput
## A Targeting node (unbound: the tests emit its signals).
var targeting: Targeting
## A LookMode node (unbound).
var look: LookMode


## A HUD bound to [param source] (default: a fresh RunFixture) in a [param canvas]-sized SubViewport under
## [param tree]'s root, with a replay unless [param with_replay] is false. Tips are off unless [param tips].
static func make(tree: SceneTree, canvas: Vector2i = Vector2i(960, 540), with_replay: bool = true,
		source: RunFixture = null, tips: bool = false) -> HudWorld:
	var world := HudWorld.new()
	world.fixture = source if source != null else RunFixture.make()
	world.run = world.fixture.run
	Settings.set_value(Settings.SHOW_TIPS, tips)
	world.viewport = SubViewport.new()
	world.viewport.name = "HudTestViewport"
	world.viewport.size = canvas
	world.viewport.disable_3d = true
	tree.root.add_child(world.viewport)
	var context := DungeonContext.new()
	world.ctx = context
	context.run = world.run
	context.queries = world.run.queries
	context.dev_run = true
	context.hotbar = HotbarModel.new()
	context.hotbar.load_from(world.run.profile, world.run)
	context.messages = MessageLog.new()
	world.input = HudFakeInput.new()
	world.viewport.add_child(world.input)
	context.input = world.input
	world.world_input = HudFakeWorldInput.new()
	world.viewport.add_child(world.world_input)
	context.world_input = world.world_input
	world.targeting = Targeting.new()
	world.viewport.add_child(world.targeting)
	context.targeting = world.targeting
	world.look = LookMode.new()
	world.viewport.add_child(world.look)
	context.look = world.look
	if with_replay:
		world.replay = ReplayPlayer.new()
		world.replay.manual_clock = true
		world.viewport.add_child(world.replay)
		world.replay.bind_stage(ReplayStage.new(), world.run)
		context.replay = world.replay
		world.run.round_resolved.connect(world.replay.play)
	world.hud = HUD_SCENE.instantiate() as Hud
	world.viewport.add_child(world.hud)
	context.hud = world.hud
	context.tips = world.hud.tips()
	world.hud.bind(context)
	return world


## The canvas rect of [param control].
static func rect_of(control: Control) -> Rect2:
	return control.get_global_rect()


## The sidebar's left edge (x0 = W - 240).
func x0() -> float:
	return float(viewport.size.x - Hud.SIDEBAR_WIDTH)


## Replaces the floor by an open arena (RunFixture.open_arena) and refreshes the HUD.
func open_arena(width: int, height: int, hero_cell: Vector2i) -> void:
	fixture.open_arena(width, height, hero_cell)
	hud.refresh()


## Spawns [param template_id] at [param cell] and refreshes the field of view and the HUD.
func spawn(template_id: StringName, cell: Vector2i) -> Entity:
	var e := fixture.spawn(template_id, cell)
	run.recorder.take_batch()
	run.update_fov()
	hud.refresh()
	return e


## Plays every queued batch of the replay at once.
func catch_up() -> void:
	if replay != null:
		replay.skip_to_end()


## Frees the HUD and its viewport and disposes the run.
func dispose() -> void:
	if replay != null and run != null and run.round_resolved.is_connected(replay.play):
		run.round_resolved.disconnect(replay.play)
	if is_instance_valid(viewport):
		viewport.free()
	Overlay.reset()
	Settings.set_value(Settings.SHOW_TIPS, true)
	fixture.dispose()
	fixture = null
	run = null
