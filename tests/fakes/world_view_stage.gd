class_name WorldViewStage
extends RefCounted
## Test helper of the world view (M11): a DungeonView instanced from scenes/world/dungeon_view.tscn under the root of a
## 960×540 canvas (the headless root window is 100×100), bound to a real RunFixture run and rebuilt on its floor, with
## a view spawned for every live entity of the floor (what the replay's opening SPAWNs do). [method dispose] frees the
## world, disposes the run and restores the canvas. The replay itself (M12) is not involved.

const SCENE := preload("res://scenes/world/dungeon_view.tscn")
## The canvas the tests lay out on.
const CANVAS := Vector2i(960, 540)

## The world under test.
var world: DungeonView = null
## The run it shows.
var fixture: RunFixture = null

var _tree: SceneTree = null
var _old_size: Vector2i = Vector2i.ZERO


## A stage on [param tree] showing [param run_fixture] (default: a fresh RunFixture.make()); every live entity gets
## its view unless [param spawn_views] is false.
static func make(tree: SceneTree, run_fixture: RunFixture = null, spawn_views: bool = true) -> WorldViewStage:
	var stage := WorldViewStage.new()
	stage._tree = tree
	stage._old_size = tree.root.size
	tree.root.size = CANVAS
	stage.fixture = run_fixture if run_fixture != null else RunFixture.make()
	stage.world = SCENE.instantiate() as DungeonView
	tree.root.add_child(stage.world)
	stage.world.bind(stage.fixture.run)
	stage.world.rebuild(stage.fixture.run.current_floor)
	if spawn_views:
		stage.spawn_all()
	return stage


## Spawns a view for every live entity of the current floor that has none, at its cell.
func spawn_all() -> void:
	for e: Entity in fixture.run.registry.live():
		if world.view_of(e.id) == null:
			world.spawn_view(e, e.cell)


## Rebuilds the world on the run's current floor and spawns every view again (after RunFixture.arena).
func reset_floor() -> void:
	world.rebuild(fixture.run.current_floor)
	spawn_all()


## The view of the player.
func hero_view() -> EntityView:
	return world.view_of(fixture.run.player.id)


## Frees the world, disposes the run and restores the canvas size.
func dispose() -> void:
	if world != null and is_instance_valid(world):
		world.get_parent().remove_child(world)
		world.free()
	world = null
	if fixture != null:
		fixture.dispose()
	fixture = null
	if _tree != null and _old_size != Vector2i.ZERO:
		_tree.root.size = _old_size
