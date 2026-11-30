class_name CombatFixture
extends RefCounted
## A headless run for the combat tests (M6): the real EntityRegistry, VisualRecorder and EntityFactory (M5), a hand
## built open DungeonFloor, the combat services under test (DamageService, DeathService, Experience, SkillPoints) and
## the shipped content of DB.config. The run is assembled field by field on RunSession.new() (this fixture predates
## M10's RunSession; RunFixture builds a whole real run), so only the combat services and their neighbours take part:
## no turn loop, no player builder. Call [method dispose] at the end of every test: it breaks the run's reference
## cycles.

## The run under test.
var run: RunSession
## The shipped content root (DB.config).
var game: GameConfig


## A run on an open [param width] x [param height] floor (walls only on the border) with the combat stream of
## [param run_seed].
static func make(run_seed: int = 12345, width: int = 12, height: int = 12) -> CombatFixture:
	var fixture := CombatFixture.new()
	fixture.game = DB.config
	var session := RunSession.new()
	fixture.run = session
	session.game = fixture.game
	session.config = fixture.game.default_run
	session.profile = PlayerProfile.new()
	session.profile.name = "Tester"
	session.registry = EntityRegistry.new()
	session.recorder = VisualRecorder.new()
	session.combat_rng = SeededRng.new(SeedService.stream_hash(run_seed, SeedService.COMBAT))
	session.turns = TurnSystem.new(session)
	session.tracker = RunTracker.new()
	session.damage = DamageService.new(session)
	session.deaths = DeathService.new(session)
	session.experience = Experience.new(session)
	session.points = SkillPoints.new(session)
	session.factory = EntityFactory.new(session)
	session.current_floor = open_floor(width, height)
	return fixture


## An open floor: floor terrain everywhere except a one-cell wall border.
static func open_floor(width: int, height: int) -> DungeonFloor:
	var dfloor := DungeonFloor.new(0, width, height)
	for y in height:
		for x in width:
			var border := x == 0 or y == 0 or x == width - 1 or y == height - 1
			dfloor.terrain[y * width + x] = DungeonFloor.TERRAIN_WALL if border else DungeonFloor.TERRAIN_FLOOR
	return dfloor


## Spawns the shipped player template at [param cell] as the run's player (statblock.player: HP 30, mana 20).
func spawn_player(cell: Vector2i = Vector2i(2, 2)) -> Entity:
	var hero := run.factory.spawn(game.loadout.player_template, cell)
	run.player = hero
	return hero


## Spawns the DB template [param template_id] at [param cell].
func spawn_id(template_id: StringName, cell: Vector2i, opts: Dictionary = {}) -> Entity:
	return run.factory.spawn(DB.get_def(template_id) as EntityTemplate, cell, opts)


## Spawns a monster made for the test: [param max_hp] HP, no mana, Attack 0, the [param resistances] given as
## {ElementDef: fraction}, named [param display] and leaving a corpse when [param corpse].
func spawn_monster(cell: Vector2i, max_hp: float = 100.0, resistances: Dictionary = {}, display: String = "Dummy",
		corpse: bool = true) -> Entity:
	return run.factory.spawn(monster_template(max_hp, resistances, display, corpse), cell)


## A monster template made for the test (see [method spawn_monster]).
func monster_template(max_hp: float, resistances: Dictionary = {}, display: String = "Dummy",
		corpse: bool = true) -> EntityTemplate:
	var block := StatBlockDef.new()
	block.id = StringName("statblock.test_" + display.to_lower())
	block.stats.append(_entry(game.stat_max_health, max_hp))
	block.stats.append(_entry(game.stat_max_mana, 0.0))
	block.stats.append(_entry(game.stat_attack, 0.0))
	for element: ElementDef in resistances:
		var resist := ResistanceEntry.new()
		resist.element = element
		resist.value = float(resistances[element])
		block.resistances.append(resist)
	block.max_health_stat = game.stat_max_health
	block.max_mana_stat = game.stat_max_mana
	var kind := EntityKindDef.new()
	kind.id = StringName("kind.test_" + display.to_lower())
	kind.display_name = display
	kind.kind_tag = &"enemy"
	kind.leaves_corpse = corpse
	var template := EntityTemplate.new()
	template.id = StringName("enemy.test_" + display.to_lower())
	template.display_name = display
	template.kind = kind
	template.faction = Enums.Faction.MONSTER
	template.stat_block = block
	return template


## A damage request of [param amount] [param element] from [param attacker] (null = none) to [param victim].
static func hit(attacker: Entity, victim: Entity, amount: float, element: ElementDef = null) -> DamageRequest:
	return DamageRequest.make(attacker.id if attacker != null else 0, victim.id, amount, element)


## Every event recorded since the last call, depth-first (impacts after their motion); the recorder starts over.
func events() -> Array[VisualEvent]:
	return run.recorder.take_batch().flattened()


## The events of [param kind] in [param list].
static func of_kind(list: Array[VisualEvent], kind: Enums.VisualKind) -> Array[VisualEvent]:
	var out: Array[VisualEvent] = []
	for ev: VisualEvent in list:
		if ev.kind == kind:
			out.append(ev)
	return out


## The texts of the LOG events in [param list], in order.
static func log_texts(list: Array[VisualEvent]) -> PackedStringArray:
	var out := PackedStringArray()
	for ev: VisualEvent in list:
		if ev.kind == Enums.VisualKind.LOG:
			out.append(ev.text)
	return out


## The texts of the POPUP events in [param list], in order.
static func popup_texts(list: Array[VisualEvent]) -> PackedStringArray:
	var out := PackedStringArray()
	for ev: VisualEvent in list:
		if ev.kind == Enums.VisualKind.POPUP:
			out.append(ev.text)
	return out


## The kinds of [param list], in order.
static func kinds(list: Array[VisualEvent]) -> Array[int]:
	var out: Array[int] = []
	for ev: VisualEvent in list:
		out.append(ev.kind)
	return out


## Applies [param stacks] of the DB condition [param condition_id] to [param host] (applied by [param source], its
## damage over time scaling with [param scaling], DECISIONS AT6).
func condition(host: Entity, condition_id: StringName, stacks: int, source: Entity = null,
		scaling: int = Enums.Scaling.NONE) -> int:
	var def := DB.get_def(condition_id) as ConditionDef
	return host.conditions.apply(def, stacks, source.id if source != null else 0, scaling)


## Breaks the run's reference cycles (entities, components, services).
func dispose() -> void:
	if run == null:
		return
	if run.registry != null:
		run.registry.dispose()
	if run.factory != null:
		run.factory.dispose()
	if run.damage != null:
		run.damage.dispose()
	if run.deaths != null:
		run.deaths.dispose()
	if run.experience != null:
		run.experience.dispose()
	if run.points != null:
		run.points.dispose()
	run.player = null
	run.registry = null
	run.factory = null
	run.damage = null
	run.deaths = null
	run.experience = null
	run.points = null
	run.turns = null
	run.recorder = null
	run.current_floor = null
	run = null


static func _entry(def: StatDef, amount: float) -> StatEntry:
	var entry := StatEntry.new()
	entry.stat = def
	entry.value = amount
	return entry
