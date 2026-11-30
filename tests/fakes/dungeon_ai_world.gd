class_name DungeonAiWorld
extends RefCounted
## Test helper of the dungeon_ai tests (tests/test_dungeon*.gd, tests/test_ai*.gd): small floors drawn as text, a bare
## RunSession around them and hand-made entities with the real components of the wave-2 modules (M6's
## StatsComponent and ConditionsComponent, M7's SkillsComponent and skill effects), plus the real EntityFactory (M5)
## for every floor build. A run is assembled field by field (this helper predates M10's RunSession; RunFixture builds
## a whole real run); [method make_real_run] adds the real combat services for tests that execute what the brains
## decide. Call
## [method teardown] at the end of every test.


## A floor drawn as text, one String per row (row 0 on top, DECISIONS T2): "#" is a wall, any other character floor.
static func floor_from_rows(rows: Array[String], index: int = 0) -> DungeonFloor:
	return DungeonFloor.from_text(rows, index)


## The cell of the first [param marker] character in [param rows], or (-1, -1).
static func find(rows: Array[String], marker: String) -> Vector2i:
	for y in rows.size():
		var x := rows[y].find(marker)
		if x >= 0:
			return Vector2i(x, y)
	return Vector2i(-1, -1)


## A RunSession holding only what the AI and the builders read: default GameRules, a registry, a recorder, a turn
## system (round 0), a seed service, the real EntityFactory and [param dfloor] as the current floor.
static func make_run(dfloor: DungeonFloor = null, run_seed: int = 1) -> RunSession:
	var run := RunSession.new()
	run.game = GameConfig.new()
	run.game.rules = GameRules.new()
	run.registry = EntityRegistry.new()
	run.recorder = VisualRecorder.new()
	run.turns = TurnSystem.new(run)
	run.seeds = SeedService.new(run_seed)
	run.factory = EntityFactory.new(run)
	run.current_floor = dfloor
	return run


## A RunSession that builds floors of the shipped content (DB.config, its default run config or [param config]) with
## the real EntityFactory.
static func make_build_run(run_seed: int, config: DungeonRunConfig = null) -> RunSession:
	var run := make_run(null, run_seed)
	run.game = DB.config
	run.config = config if config != null else DB.config.default_run
	return run


## Addition (milestone 17 step 4, DECISIONS AT25, AT26): a copy of the shipped dungeon run config on the port's floors:
## the 28 x 28 generator of depth 4 (`generator_bsp.tres`, the Abyss's), the table's own enemy and chest counts
## (spawn_scale 1), CU5's cap of 10 + 30 a floor and no health bonus by floor. The tests of the dungeon_ai spec's
## floors (seed 12345, the daily of 20261022, the spawn invariants) build on it, so they keep checking the generator
## and the spawner against Unity's floors; a new resource, never the shared content one.
static func port_config() -> DungeonRunConfig:
	var config := (DB.config.default_run as DungeonRunConfig).duplicate() as DungeonRunConfig
	config.generator = load("res://data/dungeon/generator_bsp.tres") as GeneratorConfig
	config.spawn_scale = 1
	config.threat_cap_base = 10
	# Milestone 22 step 2 (DECISIONS LV7): the shipped type's ladder (six floors, nine bands, CU5's caps retired) is not
	# the port's: these floors keep the port's two floors, no bands and CU5's cap of 10 + 30 a floor.
	config.floor_count = 2
	config.floor_bands = [] as Array[Vector2i]
	config.bands_by_party = false
	config.threat_cap_per_floor = 30
	config.hp_percent_per_floor = 0
	return config


## A [method make_build_run] run with the real combat services too (the combat stream, DamageService, DeathService,
## Experience, SkillPoints, RunTracker and a profile), so the actions the brains decide can be executed.
static func make_real_run(run_seed: int, dfloor: DungeonFloor = null) -> RunSession:
	var run := make_build_run(run_seed)
	run.profile = PlayerProfile.new()
	run.profile.name = "Tester"
	run.combat_rng = run.seeds.stream(SeedService.COMBAT)
	run.tracker = RunTracker.new()
	run.damage = DamageService.new(run)
	run.deaths = DeathService.new(run)
	run.experience = Experience.new(run)
	run.points = SkillPoints.new(run)
	run.current_floor = dfloor
	return run


## Every live entity of [param run] in registration order, which is the spawn order of a floor build.
static func spawned(run: RunSession) -> Array[Entity]:
	return run.registry.live()


## Registers [param e] and puts it on [param cell] of the run's current floor.
static func place(run: RunSession, e: Entity, cell: Vector2i) -> Entity:
	e.cell = cell
	run.registry.register(e)
	run.current_floor.occupancy.add(e)
	return e


## Real stats with [param hp_now] of [param hp_max] HP and [param mana_now] of [param mana_max] mana (pools bound to
## plain Stats, so no StatBlockDef is needed).
static func make_stats(hp_now: float = 10.0, hp_max: float = 10.0, mana_now: float = 0.0,
		mana_max: float = 0.0) -> StatsComponent:
	var stats := StatsComponent.new()
	stats.hp.bind_max(Stat.new(hp_max), true)
	stats.hp.current = hp_now
	stats.mana.bind_max(Stat.new(mana_max), true)
	stats.mana.current = mana_now
	return stats


## The player on [param cell]: faction PLAYER, blocking, 20 of 20 HP; it becomes run.player.
static func add_player(run: RunSession, cell: Vector2i) -> Entity:
	var e := Entity.new()
	e.faction = Enums.Faction.PLAYER
	e.blocks_movement = true
	e.can_move = true
	e.stats = make_stats(20.0, 20.0)
	place(run, e, cell)
	run.player = e
	return e


## A monster named [param display] on [param cell] with a brain: [param behavior], [param aggro], 10 of 10 HP, real
## conditions and a real SkillsComponent with [param basic] (its basic attack, first) and [param others].
static func add_monster(run: RunSession, cell: Vector2i, behavior: EnemyBehavior = null, basic: SkillDef = null,
		others: Array[SkillDef] = [], aggro: int = 12, display: String = "Goblin") -> Entity:
	var template := EntityTemplate.new()
	template.display_name = display
	template.behavior = behavior
	template.aggro_range = aggro
	template.basic_skill = basic
	var e := Entity.new()
	e.template = template
	e.faction = Enums.Faction.MONSTER
	e.blocks_movement = true
	e.can_move = true
	e.stats = make_stats(10.0, 10.0)
	e.conditions = ConditionsComponent.new(e, run)
	e.skills = SkillsComponent.new(basic)
	for skill: SkillDef in others:
		e.skills.add_available(skill)
	place(run, e, cell)
	e.brain = EnemyBrain.new(e, run)
	return e


## A neutral blocking prop (a pillar: it never moves) on [param cell]; [param sight] makes it block line of sight too.
static func add_blocker(run: RunSession, cell: Vector2i, sight: bool = false) -> Entity:
	var e := Entity.new()
	e.faction = Enums.Faction.NEUTRAL
	e.blocks_movement = true
	e.blocks_sight = sight
	e.can_move = false
	return place(run, e, cell)


## A synthetic skill: step 0 in [param mode] up to [param max_range] cells, [param requires_los], and one real effect:
## a DealDamageEffect when [param offensive] (SkillDef.is_offensive), else a plain SkillEffect.
static func make_skill(skill_id: StringName, mode: Enums.TargetMode, max_range: int, requires_los: bool,
		offensive: bool, is_basic: bool = false, cooldown: int = 0, mana: int = 0) -> SkillDef:
	var skill := SkillDef.new()
	skill.id = skill_id
	skill.display_name = String(skill_id)
	skill.is_basic = is_basic
	skill.cooldown_turns = cooldown
	skill.mana_cost = mana
	var profile := TargetingProfile.new()
	profile.mode = mode
	profile.max_range = max_range
	profile.requires_los = requires_los
	skill.targeting = profile
	skill.effects.append(DealDamageEffect.new() if offensive else SkillEffect.new())
	return skill


## A melee basic attack (ENTITY, range 1, offensive).
static func melee_skill() -> SkillDef:
	return make_skill(&"test.melee", Enums.TargetMode.ENTITY, 1, false, true, true)


## Breaks the reference cycles of [param run]: every entity (and so every brain) is disposed and the run drops its
## services.
static func teardown(run: RunSession) -> void:
	if run == null:
		return
	if run.registry != null:
		run.registry.dispose()
	if run.factory != null:
		run.factory.dispose()
	run.factory = null
	run.turns = null
	run.player = null
	run.current_floor = null
	run.recorder = null
	run.damage = null
	run.deaths = null
	run.experience = null
	run.points = null
	run.tracker = null
