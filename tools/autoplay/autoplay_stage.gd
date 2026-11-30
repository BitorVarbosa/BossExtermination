class_name AutoplayStage
extends RefCounted
## The real dungeon scene for one autoplay run (M17 integration; ARCHITECTURE §11, §13): scenes/dungeon/dungeon.tscn
## under the root, started with DungeonScene.start_run exactly as the game does (RunSession.create over the shipped
## content, every module bound, the opening batch played), as a dev run (no run marker, the hotbar not persisted) with
## a FakeSaveSink, so a whole soak never touches a save file. The replay runs on the real clock, at the Instant or the
## Normal speed. The end of the run is recorded instead of changing scenes (DungeonScene.end_handler), and so is a quit.
##
## Why not PlayStage: PlayStage is the play module's headless test fixture (manual replay clock, canvas forced to
## 960×540); the autoplay must also run windowed, where the window's own size and the project's stretch give the
## canvas, and it plays on the real clock so the replay's timing, fast-forward and chained walks are what a player
## gets.

const SCENE := preload("res://scenes/dungeon/dungeon.tscn")
## The default canvas of a headless run (the headless root window is 64×64; AutoplaySpec.canvas chooses another).
const HEADLESS_CANVAS := Vector2i(960, 540)

## The dungeon scene.
var scene: DungeonScene = null
## Its context (null once the run ended: the scene disposes it).
var ctx: DungeonContext = null
## The run (null once disposed).
var run: RunSession = null
## The save sink injected (commits and deletions are recorded).
var sink: FakeSaveSink = null
## The results the end of the run handed on (DungeonScene.end_handler), in order.
var ended: Array[RunResult] = []
## How many times quitting was asked for (DungeonScene.quit_handler).
var quits: int = 0
## The canvas a headless run lays out on (the spec's, else [constant HEADLESS_CANVAS]); a windowed run's is the
## window's.
var canvas: Vector2i = HEADLESS_CANVAS

var _tree: SceneTree = null
var _old_size: Vector2i = Vector2i.ZERO


## Starts the run of [param spec] on [param tree] and returns the stage; null when the scene could not start a run.
static func make(tree: SceneTree, spec: AutoplaySpec) -> AutoplayStage:
	var stage := AutoplayStage.new()
	stage._tree = tree
	if is_headless():
		stage._old_size = tree.root.size
		stage.canvas = spec.canvas if spec.canvas.x > 0 and spec.canvas.y > 0 else HEADLESS_CANVAS
		tree.root.size = stage.canvas
		# The logical canvas follows (headless, a size change alone does not always re-apply it: AutoplayPlayer checks).
		DisplayScale.refresh()
	Overlay.reset()
	stage.scene = SCENE.instantiate() as DungeonScene
	stage.scene.auto_start = false
	stage.scene.end_handler = stage._on_ended
	stage.scene.quit_handler = stage._on_quit
	tree.root.add_child(stage.scene)
	var replay_node := stage.scene.get_node("%Replay") as ReplayPlayer
	replay_node.manual_clock = false
	stage.sink = FakeSaveSink.new()
	stage.scene.start_run(spec.selection(), spec.profile(), spec.stash_records(), stage.sink, true)
	stage.ctx = stage.scene.context
	if stage.ctx == null or stage.ctx.run == null:
		stage.dispose()
		return null
	stage.run = stage.ctx.run
	var factor := Settings.ANIMATION_NORMAL
	if spec.speed == AutoplaySpec.SPEED_INSTANT:
		factor = Settings.ANIMATION_INSTANT
	elif spec.speed == AutoplaySpec.SPEED_FAST:
		factor = Settings.ANIMATION_FAST
	replay_node.set_animation_speed(factor)
	return stage


## Whether the engine runs without a window (the canvas is then forced to [constant HEADLESS_CANVAS]).
static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Whether the end of the run was handed on (the end transition finished).
func is_finished() -> bool:
	return not ended.is_empty()


## The replay node (valid while the scene lives).
func replay() -> ReplayPlayer:
	return scene.get_node("%Replay") as ReplayPlayer if scene != null and is_instance_valid(scene) else null


## Frees the scene (it disposes the run), resets the Overlay and restores the canvas size.
func dispose() -> void:
	if scene != null and is_instance_valid(scene):
		if scene.get_parent() != null:
			scene.get_parent().remove_child(scene)
		scene.free()
	scene = null
	ctx = null
	run = null
	Overlay.reset()
	if _tree != null and _old_size != Vector2i.ZERO:
		_tree.root.size = _old_size
		DisplayScale.refresh()


func _on_ended(result: RunResult) -> void:
	ended.append(result)


func _on_quit() -> void:
	quits += 1
