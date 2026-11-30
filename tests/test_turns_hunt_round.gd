extends TestCase
## The hunt's round (BE phase B7a; GDD §4.1, §3 "Order within one round", §18.3 "The round in code"): DD's
## test_turns_round ported onto WorldSession (the gate and the validation, the round order and its turns, the ticks,
## dead and idle actors, invalid AI decisions, summons, re-entrant submits, the hero's death) plus the hunt's own
## steps: the bubble snapshot (frozen actors outside it, the structures inside it), the world phase's turn, the boss's
## death ending the round at once, and the campfire's rest. Real content on the real island (HuntFixture), its
## creatures cleared around the hero where a test needs a controlled cast.

const RAT := &"enemy.giant_rat"

var _fx: HuntFixture


func before_each() -> void:
	_fx = HuntFixture.make()


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


func test_a_rejected_action_changes_nothing() -> void:
	var hero := _fx.hero()
	var poisoned := DB.get_def(&"cond.poisoned") as ConditionDef
	hero.conditions.apply(poisoned, 2)
	var hp := hero.stats.hp.current
	_fx.session.recorder.take_batch()
	var result := _fx.submit(MoveAction.new(hero.cell + Vector2i(3, 0)))
	assert_false(result.accepted)
	assert_eq(result.reason, MoveAction.FAR_REASON)
	assert_eq(_fx.session.turns_spent(), 0, "no round passed: no corruption turn")
	assert_eq(_fx.batches.size(), 0, "nothing was resolved")
	assert_eq(_fx.session.recorder.event_count(), 0, "nothing was recorded")
	assert_eq(hero.conditions.stacks_of(poisoned), 2, "no tick ran")
	assert_near(hero.stats.hp.current, hp, 0.0001)
	assert_eq(_fx.session.turns.phase, Enums.TurnPhase.AWAITING_PLAYER)


func test_a_null_action_is_rejected() -> void:
	var result := _fx.submit(null)
	assert_false(result.accepted)
	assert_eq(result.reason, TurnSystem.NOTHING_REASON)


func test_the_round_order_and_its_turns() -> void:
	_fx.clear_creatures(40)
	var hero := _fx.hero()
	var first := _fx.spawn(RAT, _fx.free_cell_near(hero.cell + Vector2i(8, 0), 3))
	var second := _fx.spawn(RAT, _fx.free_cell_near(hero.cell + Vector2i(-8, 0), 3))
	assert_true(_fx.submit(WaitAction.new()).accepted)
	var batch := _fx.last_batch()
	assert_eq(batch.turn_actors, PackedInt32Array([hero.id, first.id, second.id, TurnSystem.WORLD_ACTOR, hero.id]),
			"the hero, the bubble's actors by spawn order, the world phase, then the hero's tick")
	for t: int in range(1, batch.turn_count()):
		assert_true(batch.turn_bounds[t] >= batch.turn_bounds[t - 1], "the bounds ascend")
	assert_eq(batch.round_index, 0)
	assert_eq(_fx.session.turns_spent(), 1)
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(_fx.last_batch().round_index, 1)


func test_the_snapshot_is_the_bubble_in_scheduler_order() -> void:
	assert_true(_fx.submit(WaitAction.new()).accepted)
	var members := _fx.session.bubble.members()
	assert_false(members.is_empty(), "the creatures around the camp")
	var actors := _fx.last_batch().turn_actors
	var expected := PackedInt32Array([_fx.hero().id])
	for e: Entity in members:
		expected.append(e.id)
	expected.append(TurnSystem.WORLD_ACTOR)
	expected.append(_fx.hero().id)
	assert_eq(actors, expected, "only the bubble's members act, in its order")
	for e: Entity in members:
		assert_true(Dir8.chebyshev(e.cell, _fx.hero().cell) <= ActivityBubble.RADIUS + 1, "inside the bubble")


func test_a_creature_outside_the_bubble_is_frozen() -> void:
	var hero := _fx.hero()
	var far: Entity = null
	for e: Entity in _fx.session.registry.live():
		if e.brain != null and e.boss_def == null and e.conditions != null \
				and Dir8.chebyshev(e.cell, hero.cell) > ActivityBubble.RADIUS + 6:
			far = e
			break
	assert_not_null(far, "a creature far from the camp")
	var burn := DB.get_def(&"cond.burn") as ConditionDef
	far.conditions.apply(burn, 3)
	var cell := far.cell
	var hp := far.stats.hp.current
	_fx.wait_rounds(3)
	assert_eq(far.conditions.stacks_of(burn), 3, "frozen: its conditions do not decay")
	assert_near(far.stats.hp.current, hp, 0.0001, "no damage over time")
	assert_eq(far.cell, cell, "no action")
	assert_false(_fx.last_batch().turn_actors.has(far.id))


func test_a_structure_inside_the_bubble_takes_its_turn() -> void:
	var structure_id: int = _fx.session.structures.ids()[0]
	var structure := _fx.session.registry.get_entity(structure_id)
	_fx.put_hero(_fx.free_cell_near(structure.cell, 6))
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_true(_fx.session.bubble.is_inside(structure), "a brainless structure is a bubble member")
	assert_true(_fx.last_batch().turn_actors.has(structure_id), "its turn (its aura ticks on it)")


func test_the_world_phase_runs_the_director_in_its_own_turn() -> void:
	_fx.clear_creatures(40)
	_fx.session.turns.round_index = 60
	assert_true(_fx.submit(WaitAction.new()).accepted)
	var risen := _fx.session.director.spawned_ids()
	assert_false(risen.is_empty(), "the first wave rose (stage 1: every 60 rounds)")
	var batch := _fx.last_batch()
	var world_turn := batch.turn_actors.find(TurnSystem.WORLD_ACTOR)
	assert_true(world_turn > 0, "the world phase's turn")
	var spawns := 0
	for ev: VisualEvent in batch.turn_events(world_turn):
		if ev.kind == Enums.VisualKind.SPAWN and risen.has(ev.entity_id):
			spawns += 1
	assert_eq(spawns, risen.size(), "the wave's beats are the world phase's")
	for id: int in risen:
		assert_false(batch.turn_actors.has(id), "the risen act from the next round")


func test_conditions_on_an_actor_tick_at_the_start_of_its_turn() -> void:
	_fx.clear_creatures(40)
	var rat := _fx.spawn(RAT, _fx.free_cell_near(_fx.hero().cell + Vector2i(5, 0), 3))
	var burn := DB.get_def(&"cond.burn") as ConditionDef
	rat.conditions.apply(burn, 2)
	var hp := rat.stats.hp.current
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_true(rat.stats.hp.current < hp, "the burn hurt it in this round")
	assert_eq(rat.conditions.stacks_of(burn), 1, "then it decays")
	var batch := _fx.last_batch()
	var turn := batch.turn_actors.find(rat.id)
	var tick_number := false
	for ev: VisualEvent in batch.turn_events(turn):
		if ev.kind == Enums.VisualKind.NUMBER and ev.entity_id == rat.id:
			tick_number = true
	assert_true(tick_number, "the burn's number is in the rat's turn")


func test_the_heros_tick_comes_last() -> void:
	_fx.clear_creatures(40)
	var hero := _fx.hero()
	var poisoned := DB.get_def(&"cond.poisoned") as ConditionDef
	hero.conditions.apply(poisoned, 2)
	var hp := hero.stats.hp.current
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_true(hero.stats.hp.current < hp, "the hero's own tick ran this round")
	assert_eq(hero.conditions.stacks_of(poisoned), 1)
	var batch := _fx.last_batch()
	var last := batch.turn_count() - 1
	assert_eq(batch.turn_actors[last], hero.id, "the last turn is the hero's tick")
	var found := false
	for ev: VisualEvent in batch.turn_events(last):
		if ev.kind == Enums.VisualKind.NUMBER and ev.entity_id == hero.id:
			found = true
	assert_true(found, "its poison number plays last, before the next input")


func test_the_energy_regenerates_by_its_regen_stat() -> void:
	_fx.clear_creatures(40)
	var hero := _fx.hero()
	var pool := hero.stats.mana
	var rate := hero.stats.value(DB.config.stat_mana_regen)
	assert_near(rate, 5.5, 0.0001, "the Warden's Energy regeneration (GDD §5.3)")
	pool.set_current(5.0)
	_fx.wait_rounds(1)
	assert_near(pool.current, 5.0, 0.0001, "0.55 gathered: no whole point yet")
	_fx.wait_rounds(1)
	assert_near(pool.current, 6.0, 0.0001, "+1 at the second tick (1.1 gathered)")
	assert_near(_fx.session.turns.regen_store(hero), 0.1, 0.0001, "the fraction is kept")


func test_a_resting_wait_beside_the_campfire_heals() -> void:
	_fx.clear_creatures(40)
	var hero := _fx.hero()
	assert_true(_fx.session.hunt.pois.rest_heal_fraction(hero.cell) > 0.0, "the hero starts beside the campfire")
	var hp := hero.stats.hp
	hp.set_current(30.0)
	_fx.submit(WaitAction.new())
	assert_near(hp.current, 30.0, 0.0001, "a plain wait heals nothing")
	_fx.submit(WaitAction.new(true))
	assert_near(hp.current, 31.0, 0.0001, "2 % of Max HP (1.46) a resting round: one whole point")
	_fx.submit(WaitAction.new(true))
	assert_near(hp.current, 32.0, 0.0001, "0.46 + 1.46: another point")
	_fx.put_hero(_fx.free_cell_near(hero.cell + Vector2i(0, 6), 3))
	var before := hp.current
	_fx.submit(WaitAction.new(true))
	assert_near(hp.current, before, 0.0001, "away from the campfire a rest heals nothing")


func test_an_actor_killed_by_its_own_tick_does_not_act() -> void:
	_fx.clear_creatures(40)
	var hero := _fx.hero()
	var rat := _fx.spawn(RAT, _fx.free_cell_near(hero.cell, 1))
	rat.brain.alert_to(hero.cell, hero)
	rat.stats.hp.set_current(1.0)
	rat.conditions.apply(DB.get_def(&"cond.burn") as ConditionDef, 1, hero.id)
	var hp := hero.stats.hp.current
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_false(rat.is_alive(), "the burn killed it at its tick")
	assert_near(hero.stats.hp.current, hp, 0.0001, "it never attacked")
	var batch := _fx.last_batch()
	var turn := batch.turn_actors.find(rat.id)
	assert_true(turn > 0, "it had its turn (the tick)")
	for ev: VisualEvent in batch.turn_events(turn):
		assert_ne(ev.kind, Enums.VisualKind.LUNGE, "no attack after its death")


func test_a_dead_actor_gets_no_turn() -> void:
	_fx.clear_creatures(40)
	var hero := _fx.hero()
	var victim := _fx.spawn(RAT, _fx.free_cell_near(hero.cell + Vector2i(4, 0), 2))
	var other := _fx.spawn(RAT, _fx.free_cell_near(hero.cell + Vector2i(-6, 0), 2))
	var fx := _fx
	var kill := HuntFixture.scripted(func(_run: RunSession, actor: Entity) -> void:
		fx.hit(actor, fx.session.registry.get_entity(victim.id), 9999.0))
	assert_true(_fx.submit(kill).accepted)
	assert_false(victim.is_alive(), "the hero's strike killed it")
	assert_eq(_fx.last_batch().turn_actors, PackedInt32Array([hero.id, other.id, TurnSystem.WORLD_ACTOR, hero.id]),
			"the dead rat has no turn")


func test_an_idle_behaviour_is_ticked_but_never_decides() -> void:
	_fx.clear_creatures(40)
	var idle := RunFakeBehavior.new()
	idle.acts_each_turn = false
	var e := _spawn_with(idle, _fx.free_cell_near(_fx.hero().cell + Vector2i(5, 0), 3))
	var burn := DB.get_def(&"cond.burn") as ConditionDef
	e.conditions.apply(burn, 2)
	var cell := e.cell
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(idle.calls, 0, "its behaviour never decided")
	assert_eq(e.cell, cell)
	assert_eq(e.conditions.stacks_of(burn), 1, "but it was ticked")


func test_an_invalid_or_missing_decision_becomes_a_wait() -> void:
	_fx.clear_creatures(40)
	var far_step := RunFakeBehavior.new()
	far_step.decider = func(brain: EnemyBrain) -> Action:
		return MoveAction.new(brain.self_entity.cell + Vector2i(3, 0))
	var nothing := RunFakeBehavior.new()
	var walker := _spawn_with(far_step, _fx.free_cell_near(_fx.hero().cell + Vector2i(5, 0), 3))
	var stander := _spawn_with(nothing, _fx.free_cell_near(_fx.hero().cell + Vector2i(-5, 0), 3))
	var walker_cell := walker.cell
	var stander_cell := stander.cell
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(far_step.calls, 1, "decided once")
	assert_eq(nothing.calls, 1)
	assert_eq(walker.cell, walker_cell, "the refused step became a wait")
	assert_eq(stander.cell, stander_cell)


func test_something_spawned_during_the_round_acts_from_the_next_one() -> void:
	_fx.clear_creatures(40)
	var cell := _fx.free_cell_near(_fx.hero().cell + Vector2i(5, 0), 3)
	var spawned: Array[int] = []
	var summon := HuntFixture.scripted(func(run: RunSession, _actor: Entity) -> void:
		spawned.append(run.factory.spawn(DB.get_def(RAT) as EntityTemplate, cell).id))
	assert_true(_fx.submit(summon).accepted)
	assert_eq(spawned.size(), 1)
	assert_false(_fx.last_batch().turn_actors.has(spawned[0]), "no turn in the round it appeared (G28)")
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_true(_fx.last_batch().turn_actors.has(spawned[0]), "it acts from the next round")


func test_a_reentrant_submit_is_rejected() -> void:
	var answers: Array[SubmitResult] = []
	var nested := HuntFixture.scripted(func(run: RunSession, _actor: Entity) -> void:
		answers.append(run.submit(WaitAction.new())))
	assert_true(_fx.submit(nested).accepted)
	assert_eq(answers.size(), 1)
	assert_false(answers[0].accepted)
	assert_eq(answers[0].reason, TurnSystem.BUSY_REASON)
	assert_eq(_fx.session.turns_spent(), 1, "one round only")
	assert_eq(_fx.session.turns.phase, Enums.TurnPhase.AWAITING_PLAYER)


func test_a_hero_death_stops_the_round_and_ends_the_hunt() -> void:
	_fx.clear_creatures(40)
	var hero := _fx.hero()
	var killer_behavior := RunFakeBehavior.new()
	killer_behavior.decider = func(brain: EnemyBrain) -> Action:
		var strike := RunFakeAction.new()
		var attacker_id := brain.self_entity.id
		strike.on_execute = func(run: RunSession, _actor: Entity) -> void:
			var req := DamageRequest.make(attacker_id, run.player.id, 99999.0, null)
			req.true_damage = true
			run.damage.apply(req)
		return strike
	var late_behavior := RunFakeBehavior.new()
	var killer := _spawn_with(killer_behavior, _fx.free_cell_near(hero.cell, 1))
	var late := _spawn_with(late_behavior, _fx.free_cell_near(hero.cell + Vector2i(-6, 0), 3))
	var order: Array[String] = []
	_fx.session.round_resolved.connect(func(_batch: VisualBatch) -> void: order.append("round"))
	_fx.session.run_ended.connect(func(_result: RunResult) -> void: order.append("ended"))
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_false(hero.is_alive(), "the killer's strike killed the hero")
	assert_eq(order, ["round", "ended"] as Array[String], "run_ended follows round_resolved")
	var batch := _fx.last_batch()
	assert_eq(batch.turn_actors, PackedInt32Array([hero.id, killer.id]),
			"nobody acts after the death: no world phase, no hero tick")
	assert_eq(late_behavior.calls, 0)
	assert_false(batch.turn_actors.has(late.id))
	assert_true(_fx.session.ended)
	assert_eq(_fx.session.end_kind, Enums.RunEnd.DIED)
	assert_eq(_fx.session.turns.phase, Enums.TurnPhase.ENDED)
	assert_eq(_fx.session.turns_spent(), 1, "the round counts")
	assert_eq(_fx.results.size(), 1)
	var result := _fx.results[0]
	assert_eq(result.end, Enums.RunEnd.DIED)
	assert_eq(result.headline, WorldSession.DIED_TITLE)
	assert_false(result.cause_of_death.is_empty(), "the cause is named")
	assert_eq(result.subline, result.cause_of_death)
	var again := _fx.submit(WaitAction.new())
	assert_false(again.accepted)
	assert_eq(again.reason, TurnSystem.ENDED_REASON)
	assert_eq(_fx.results.size(), 1, "the hunt ends once")


func test_the_boss_death_ends_the_round_at_once() -> void:
	var boss := _fx.session.boss_spawn.boss()
	_fx.put_hero(_fx.free_cell_near(boss.cell, 1))
	assert_true(_fx.session.boss_spawn.is_awake(), "he saw the hero")
	var fx := _fx
	var slay := HuntFixture.scripted(func(_run: RunSession, actor: Entity) -> void:
		fx.hit(actor, fx.session.boss_spawn.boss(), 999999.0))
	var order: Array[String] = []
	_fx.session.round_resolved.connect(func(_batch: VisualBatch) -> void: order.append("round"))
	_fx.session.run_ended.connect(func(_result: RunResult) -> void: order.append("ended"))
	assert_true(_fx.submit(slay).accepted)
	assert_false(boss.is_alive())
	assert_eq(_fx.session.deaths.requested_end(), Enums.RunEnd.BOSS_SLAIN)
	var batch := _fx.last_batch()
	assert_eq(batch.turn_actors, PackedInt32Array([_fx.hero().id]),
			"nothing else resolves: no actors, no world phase, no hero tick")
	assert_eq(order, ["round", "ended"] as Array[String])
	assert_eq(HuntFixture.announces(batch, BossSpawn.SLAIN_ANNOUNCE_ID).size(), 1, "the victory banner")
	var result := _fx.results[0]
	assert_eq(result.end, Enums.RunEnd.BOSS_SLAIN)
	assert_eq(result.headline, "MORVATH FALLS")
	assert_eq(result.subline, "The dead lie down again.")
	assert_eq(result.turns_to_spare, 1199, "the round that kills the boss counts")
	assert_eq(result.turns_spent, 1)


func _spawn_with(behavior: EnemyBehavior, cell: Vector2i) -> Entity:
	var template := (DB.get_def(RAT) as EntityTemplate).duplicate() as EntityTemplate
	template.behavior = behavior
	return _fx.session.factory.spawn(template, cell)
