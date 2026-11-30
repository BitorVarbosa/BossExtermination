extends TestCase
## The Warden's actives and BE's new effects (GDD §5.3, §8.4-8.5; BE phase B2): Shield Bash's stun (and the hunt boss's
## immunity), Charge's dash (clear line, blocked line, already adjacent), Cleave on every neighbour and its free
## refusal, Blink onto the aim with a leap, and the Scroll of Recall's destinations.

var _world: SkillsRealWorld
var _state: HeroState


func after_each() -> void:
	if _state != null:
		_state.hero = null
	_state = null
	if _world != null:
		_world.dispose()
	_world = null


func _warden(cell: Vector2i, level: int = 11) -> Entity:
	_state = HeroState.create(HeroesFixture.warden(), DB.config, 15)
	_state.level = level
	var hero := HeroBuilder.build(_state, _world.run.factory, cell)
	_world.run.player = hero
	return hero


func test_shield_bash_strikes_and_stuns() -> void:
	_world = SkillsRealWorld.create()
	var hero := _warden(Vector2i(3, 4))
	var foe := _world.monster("Boar", Vector2i(4, 4), 200.0)
	var bash := DB.skill(&"skill.warden.shield_bash")
	assert_eq(_world.cast(hero, bash, foe.cell), "")
	assert_true(foe.stats.hp.current < 200.0, "the strike lands")
	assert_eq(foe.conditions.stacks_of(DB.get_def(&"cond.stunned") as ConditionDef), 1, "Stunned ×1")
	assert_near(hero.stats.mana.current, hero.stats.mana.maximum() - 2.0, 0.001, "2 Energy")


func test_a_hunt_boss_and_a_structure_shrug_off_the_stun() -> void:
	_world = SkillsRealWorld.create()
	var hero := _warden(Vector2i(3, 4))
	var boss := _world.monster("Lich", Vector2i(4, 4), 500.0)
	boss.boss_def = BossDef.new()
	_world.cast(hero, DB.skill(&"skill.warden.shield_bash"), boss.cell)
	assert_eq(boss.conditions.stacks_of(DB.get_def(&"cond.stunned") as ConditionDef), 0, "the boss is immune")
	boss.boss_def = null


func test_charge_dashes_along_a_clear_line_and_strikes() -> void:
	_world = SkillsRealWorld.create()
	var hero := _warden(Vector2i(1, 4))
	var foe := _world.monster("Stag", Vector2i(5, 4), 300.0)
	_world.events()
	assert_eq(_world.cast(hero, DB.skill(&"skill.warden.charge"), foe.cell), "")
	assert_eq(hero.cell, Vector2i(4, 4), "stops in the cell next to the target")
	assert_true(foe.stats.hp.current < 300.0)
	var dashed := false
	for ev: VisualEvent in _world.flat():
		if ev.kind == Enums.VisualKind.MOVE and ev.tag == DashEffect.TAG and ev.to == Vector2i(4, 4):
			dashed = true
	assert_true(dashed, "replays as a MOVE tagged dash")


func test_charge_is_refused_for_free_on_a_blocked_line() -> void:
	_world = SkillsRealWorld.create()
	var hero := _warden(Vector2i(1, 4))
	var foe := _world.monster("Stag", Vector2i(5, 4), 300.0)
	_world.monster("Rat", Vector2i(3, 4), 10.0)
	var energy := hero.stats.mana.current
	assert_eq(_world.cast(hero, DB.skill(&"skill.warden.charge"), foe.cell), DashEffect.BLOCKED_REASON)
	assert_eq(hero.cell, Vector2i(1, 4), "no move")
	assert_near(hero.stats.mana.current, energy, 0.001, "refusals are free")
	assert_eq(DashEffect.path(Vector2i(1, 1), Vector2i(4, 3)), [Vector2i(2, 2), Vector2i(3, 2)] as Array[Vector2i],
			"the line of sight's walk")
	assert_eq(DashEffect.path(Vector2i(1, 1), Vector2i(2, 2)).size(), 0, "adjacent: no path")


func test_charge_from_next_door_only_strikes() -> void:
	_world = SkillsRealWorld.create()
	var hero := _warden(Vector2i(3, 4))
	var foe := _world.monster("Stag", Vector2i(4, 5), 300.0)
	assert_eq(_world.cast(hero, DB.skill(&"skill.warden.charge"), foe.cell), "")
	assert_eq(hero.cell, Vector2i(3, 4))
	assert_true(foe.stats.hp.current < 300.0)


func test_cleave_hits_every_neighbour_and_is_refused_alone() -> void:
	_world = SkillsRealWorld.create()
	var hero := _warden(Vector2i(4, 4))
	var cleave := DB.skill(&"skill.warden.cleave")
	assert_eq(_world.cast(hero, cleave, hero.cell), CastValidator.NO_ENEMY_IN_REACH, "nobody next to you")
	var foes: Array[Entity] = []
	for cell: Vector2i in [Vector2i(3, 3), Vector2i(5, 4), Vector2i(4, 5)]:
		foes.append(_world.monster("Rat %d" % foes.size(), cell, 200.0))
	var far := _world.monster("Far", Vector2i(6, 6), 200.0)
	assert_eq(_world.cast(hero, cleave, hero.cell), "")
	for foe: Entity in foes:
		assert_true(foe.stats.hp.current < 200.0, "%s is hit" % foe.display_name())
	assert_eq(far.stats.hp.current, 200.0, "two cells away is out of reach")


func test_blink_onto_the_aim_leaps() -> void:
	_world = SkillsRealWorld.create()
	var hero := _warden(Vector2i(2, 2))
	var skill := SkillDef.new()
	skill.id = &"skill.test_leap"
	var aim := TargetingProfile.new()
	aim.mode = Enums.TargetMode.CELL
	aim.max_range = 3
	aim.predicate = EmptyCellPredicate.new()
	skill.targeting = aim
	var leap := BlinkEffect.new()
	leap.onto_aim = true
	leap.motion = BlinkEffect.MOTION_LEAP
	skill.effects.append(leap)
	hero.skills.learn(skill)
	_world.events()
	assert_eq(_world.cast(hero, skill, Vector2i(4, 5)), "")
	assert_eq(hero.cell, Vector2i(4, 5), "onto the aimed cell")
	var leapt := false
	for ev: VisualEvent in _world.flat():
		leapt = leapt or (ev.kind == Enums.VisualKind.MOVE and ev.tag == BlinkEffect.LEAP_TAG)
	assert_true(leapt, "a MOVE tagged leap")


func test_recall_goes_only_to_known_destinations() -> void:
	var run := RecallRun.new()
	run.game = DB.config
	run.registry = EntityRegistry.new()
	run.recorder = VisualRecorder.new()
	run.factory = EntityFactory.new(run)
	run.current_floor = WorldMap.from_text(SkillsWorld.OPEN_ROOM)
	run.destinations = [Vector2i(6, 6)] as Array[Vector2i]
	var hero := run.factory.spawn(DB.config.loadout.player_template, Vector2i(1, 1))
	run.player = hero
	var recall := DB.skill(&"skill.use.recall")
	assert_eq(CastValidator.validate(run, hero, CastPlan.single(recall, Vector2i(5, 5)), true),
			RecallEffect.NOT_A_DESTINATION)
	run.refusal = "You can't focus with enemies watching."
	assert_eq(CastValidator.validate(run, hero, CastPlan.single(recall, Vector2i(6, 6)), true), run.refusal)
	run.refusal = ""
	run.factory.spawn(DB.config.loadout.player_template, Vector2i(6, 6), {"faction": Enums.Faction.NEUTRAL})
	assert_eq(CastValidator.validate(run, hero, CastPlan.single(recall, Vector2i(6, 6)), true), "")
	CastExecutor.execute(run, hero, CastPlan.single(recall, Vector2i(6, 6)), true)
	assert_eq(Dir8.chebyshev(hero.cell, Vector2i(6, 6)), 1, "beside an occupied destination")
	run.registry.dispose()
	run.factory.dispose()
	run.player = null


## A run that knows its recall destinations (WorldSession's duck-typed methods).
class RecallRun extends RunSession:
	var destinations: Array[Vector2i] = []
	var refusal := ""

	func recall_destinations() -> Array[Vector2i]:
		return destinations

	func recall_refusal() -> String:
		return refusal
