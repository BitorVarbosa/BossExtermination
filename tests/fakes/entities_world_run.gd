class_name EntitiesWorldRun
extends RunSession
## A RunSession wired for the entities_world tests (M5) against the real neighbours: the real EntityRegistry,
## VisualRecorder, EntityFactory and Scheduler (through the TurnSystem) on a DungeonFloor drawn as text, the shipped
## content of DB.config, the real Experience (M6) over a fresh level-1 PlayerProfile, the real RunTracker (M10: what
## the run summary lists as found) and the real Inventory (M8) as the hero's bag. Only the descend command
## is overridden, so the tests pin the RunSession contract InteractAction and DescendAction rely on (ARCHITECTURE
## §7.1, UI_DESIGN 4.12) and can count the calls, whatever M10's session does around them. Call [method dispose] at
## the end of every test: it breaks the run's reference cycles.

## What [method can_descend] answers while the run has not ended.
var fake_descend_allowed: bool = true


## A run on the floor drawn by [param rows] ("#" walls, anything else floor; DungeonFloor.from_text), with the shipped
## GameConfig and its default run config (for the pile template). Experience has multiplier 1 (no selection).
static func make(rows: Array[String]) -> EntitiesWorldRun:
	var fake := EntitiesWorldRun.new()
	fake.game = DB.config
	fake.config = DB.config.default_run if DB.config != null else null
	fake.profile = PlayerProfile.new()
	fake.profile.name = "Tester"
	fake.registry = EntityRegistry.new()
	fake.recorder = VisualRecorder.new()
	fake.factory = EntityFactory.new(fake)
	fake.turns = TurnSystem.new(fake)
	fake.current_floor = DungeonFloor.from_text(rows)
	fake.experience = Experience.new(fake)
	fake.tracker = RunTracker.new()
	return fake


## Spawns the player from the loadout's template at [param cell] and gives it an empty real bag of [param bag_slots].
func spawn_player(cell: Vector2i, bag_slots: int = 25) -> Entity:
	var hero := factory.spawn(DB.config.loadout.player_template, cell)
	hero.inventory = Inventory.new(bag_slots)
	player = hero
	return hero


## Spawns the template [param template_id] (a DB id) at [param cell] with [param opts].
func spawn_id(template_id: StringName, cell: Vector2i, opts: Dictionary = {}) -> Entity:
	return factory.spawn(DB.get_def(template_id) as EntityTemplate, cell, opts)


## The events recorded so far, as a batch (the recorder starts empty again).
func take_events() -> Array[VisualEvent]:
	return recorder.take_batch().events


## [member fake_descend_allowed] while the run has not ended.
func can_descend() -> bool:
	return fake_descend_allowed and not ended


## Breaks every reference cycle of the run (the entities, the factory, the services).
func dispose() -> void:
	if registry != null:
		registry.dispose()
	if factory != null:
		factory.dispose()
	registry = null
	factory = null
	turns = null
	experience = null
	tracker = null
	recorder = null
	current_floor = null
	player = null
	profile = null
