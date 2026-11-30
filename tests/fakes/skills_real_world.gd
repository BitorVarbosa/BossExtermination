class_name SkillsRealWorld
extends RefCounted
## A run for the skill integration tests (tests/test_skills_integration.gd) made of the real neighbours instead of
## the skills_* fakes: M5's EntityRegistry, VisualRecorder, EntityFactory and DungeonFloor, M6's DamageService,
## DeathService and Experience (with the StatsComponent, ConditionsComponent and HookRegistry the factory builds), and
## the shipped content of DB.config. So a contract change in a neighbour (what the pipeline records, how the factory
## flags a summon, how a death leaves a corpse) fails a skill test. The run is assembled field by field on
## RunSession.new() and the round index is set by hand (this fixture predates M10's RunSession; RunFixture builds a
## whole real run). Call
## [method dispose] at the end of every test (it breaks the run's reference cycles).

## The run under test.
var run: RunSession
## The shipped content root (DB.config).
var game: GameConfig
## The floor (run.current_floor).
var dfloor: DungeonFloor


## A run on [param rows] ("#" wall, anything else floor) whose combat stream is the run seed [param run_seed]'s
## named "combat" stream, as RunSession builds it (ARCHITECTURE §6.4).
static func create(rows: Array[String] = SkillsWorld.OPEN_ROOM, run_seed: int = 12345) -> SkillsRealWorld:
	var world := SkillsRealWorld.new()
	world.game = DB.config
	var session := RunSession.new()
	session.game = world.game
	session.config = world.game.default_run
	session.profile = PlayerProfile.new()
	session.profile.name = "Tester"
	session.registry = EntityRegistry.new()
	session.recorder = VisualRecorder.new()
	session.combat_rng = SeededRng.new(SeedService.stream_hash(run_seed, SeedService.COMBAT))
	session.turns = TurnSystem.new(session)
	session.damage = DamageService.new(session)
	session.deaths = DeathService.new(session)
	session.experience = Experience.new(session)
	session.factory = EntityFactory.new(session)
	session.current_floor = DungeonFloor.from_text(rows)
	world.run = session
	world.dfloor = session.current_floor
	return world


## The shipped player template on [param cell] as the run's player (statblock.player: 30 HP, 20 mana, Strength,
## Dexterity and Intellect 6, Attack 4).
func spawn_player(cell: Vector2i) -> Entity:
	var hero := run.factory.spawn(game.loadout.player_template, cell)
	run.player = hero
	return hero


## The shipped template [param template_id] on [param cell].
func spawn(template_id: StringName, cell: Vector2i, opts: Dictionary = {}) -> Entity:
	return run.factory.spawn(DB.get_def(template_id) as EntityTemplate, cell, opts)


## A monster made for the test on [param cell]: [param max_hp] HP, no mana, no resistances, Attack 0, named
## [param label], leaving a corpse and dropping nothing.
func monster(label: String, cell: Vector2i, max_hp: float = 50.0) -> Entity:
	var block := StatBlockDef.new()
	block.id = StringName("statblock.test." + label.to_snake_case())
	block.stats.append(_entry(game.stat_max_health, max_hp))
	block.stats.append(_entry(game.stat_max_mana, 0.0))
	block.stats.append(_entry(game.stat_attack, 0.0))
	block.max_health_stat = game.stat_max_health
	block.max_mana_stat = game.stat_max_mana
	var kind := EntityKindDef.new()
	kind.id = StringName("kind.test." + label.to_snake_case())
	kind.display_name = label
	kind.kind_tag = &"enemy"
	var template := EntityTemplate.new()
	template.id = StringName("enemy.test." + label.to_snake_case())
	template.display_name = label
	template.kind = kind
	template.faction = Enums.Faction.MONSTER
	template.stat_block = block
	return run.factory.spawn(template, cell)


## Sets the turn system's round index (cooldowns compare against it).
func set_round(round_index: int) -> void:
	run.turns.round_index = round_index


## Validates the one-step cast of [param skill] by [param caster] at [param aim] and executes it when valid, as the
## caster's turn; returns the validator's reason ("" = cast).
func cast(caster: Entity, skill: SkillDef, aim: Vector2i, from_item: bool = false) -> String:
	return cast_plan(caster, CastPlan.single(skill, aim), from_item)


## Validates [param plan] for [param caster] and executes it when valid, as the caster's turn; returns the reason.
func cast_plan(caster: Entity, plan: CastPlan, from_item: bool = false) -> String:
	var reason := CastValidator.validate(run, caster, plan, from_item)
	if reason.is_empty():
		run.recorder.begin_turn(caster.id)
		CastExecutor.execute(run, caster, plan, from_item)
	return reason


## The top-level events recorded since the last take (the recorder starts empty again), without the CAST markers
## that open non-basic casts (SkillsWorld.without_casts: these tests check what the effects record).
func events() -> Array[VisualEvent]:
	var batch := run.recorder.take_batch()
	SkillsWorld.without_casts(batch)
	return batch.events


## Every event recorded since the last take, depth-first (impacts right after their motion), without the CAST
## markers.
func flat() -> Array[VisualEvent]:
	var batch := run.recorder.take_batch()
	SkillsWorld.without_casts(batch)
	return batch.flattened()


## The texts of the LOG events of [param list], in order.
static func log_texts(list: Array[VisualEvent]) -> PackedStringArray:
	var out := PackedStringArray()
	for ev: VisualEvent in list:
		if ev.kind == Enums.VisualKind.LOG:
			out.append(ev.text)
	return out


## The amounts of the NUMBER events of [param list], in order.
static func numbers(list: Array[VisualEvent]) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for ev: VisualEvent in list:
		if ev.kind == Enums.VisualKind.NUMBER:
			out.append(ev.amount)
	return out


## True when [param list] holds an HP, MANA or CONDITIONS event: the skill system must never record those (the run
## records them centrally from the components' signals, ARCHITECTURE §6.2).
static func has_central_kinds(list: Array[VisualEvent]) -> bool:
	for ev: VisualEvent in list:
		if ev.kind in [Enums.VisualKind.HP, Enums.VisualKind.MANA, Enums.VisualKind.CONDITIONS]:
			return true
	return false


## Breaks the run's reference cycles (entities, components, services).
func dispose() -> void:
	if run == null:
		return
	run.registry.dispose()
	run.factory.dispose()
	run.player = null
	run.registry = null
	run.factory = null
	run.damage = null
	run.deaths = null
	run.experience = null
	run.turns = null
	run.recorder = null
	run.current_floor = null
	run = null
	dfloor = null


static func _entry(def: StatDef, amount: float) -> StatEntry:
	var entry := StatEntry.new()
	entry.stat = def
	entry.value = amount
	return entry
