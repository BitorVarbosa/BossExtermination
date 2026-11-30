extends TestCase
## The round loop of TurnSystem.submit_player_action (M10 run; ARCHITECTURE §6.1; DECISIONS G1, G2, G4, G9, G28):
## the gate and the validation, the round order and its turn bounds (§16), the tick timing of the actors and of the
## player, dead and idle actors, invalid AI decisions, summons, a player death and the end of the run, re-entrant
## submits and the mana regeneration. Real content and real services on small arenas (RunFixture.arena).

const OPEN_7 := 7

var _fx: RunFixture


func before_each() -> void:
	_fx = RunFixture.make()


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


func test_a_rejected_action_changes_nothing() -> void:
	_fx.arena(["#####", "#..##", "#...#", "#####"] as Array[String], Vector2i(2, 1))
	var hero := _fx.run.player
	var poisoned := DB.get_def(&"cond.poisoned") as ConditionDef
	hero.conditions.apply(poisoned, 2)
	var hp := hero.stats.hp.current
	_fx.run.recorder.take_batch()
	var result := _fx.submit(MoveAction.new(Vector2i(3, 1)))
	assert_false(result.accepted)
	assert_eq(result.reason, MoveAction.WALL_REASON)
	assert_eq(_fx.run.turns.round_index, 0, "no round passed")
	assert_eq(_fx.batches.size(), 0, "nothing was resolved")
	assert_eq(_fx.run.recorder.event_count(), 0, "nothing was recorded")
	assert_eq(hero.conditions.stacks_of(poisoned), 2, "no tick ran")
	assert_near(hero.stats.hp.current, hp, 0.0001)
	assert_eq(_fx.run.turns.phase, Enums.TurnPhase.AWAITING_PLAYER)


func test_a_null_action_is_rejected() -> void:
	var result := _fx.submit(null)
	assert_false(result.accepted)
	assert_eq(result.reason, TurnSystem.NOTHING_REASON)


func test_the_round_order_and_its_turns() -> void:
	_fx.open_arena(12, 7, Vector2i(2, 3))
	var first := _fx.spawn(&"enemy.goblin", Vector2i(9, 2))
	var second := _fx.spawn(&"enemy.goblin", Vector2i(9, 4))
	assert_true(_fx.submit(WaitAction.new()).accepted)
	var batch := _fx.last_batch()
	var hero_id := _fx.run.player.id
	assert_eq(batch.turn_actors, PackedInt32Array([hero_id, first.id, second.id, hero_id]),
		"hero, the others by spawn order, then the hero's tick")
	for t in range(1, batch.turn_count()):
		assert_true(batch.turn_bounds[t] >= batch.turn_bounds[t - 1], "the bounds ascend")
	assert_eq(batch.round_index, 0)
	assert_eq(_fx.run.turns.round_index, 1)
	var hero_cell := _fx.run.player.cell
	assert_eq(Dir8.chebyshev(first.cell, hero_cell), 6, "each goblin stepped toward the hero")
	assert_eq(Dir8.chebyshev(second.cell, hero_cell), 6)
	var moves := 0
	for ev: VisualEvent in batch.turn_events(1):
		if ev.kind == Enums.VisualKind.MOVE and ev.entity_id == first.id:
			moves += 1
	assert_eq(moves, 1, "the first goblin's step is in its own turn")
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(_fx.last_batch().round_index, 1)


func test_conditions_on_an_actor_tick_at_the_start_of_its_turn() -> void:
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(1, 1))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(5, 5))
	var burn := DB.get_def(&"cond.burn") as ConditionDef
	goblin.conditions.apply(burn, 2, _fx.run.player.id, Enums.Scaling.INTELLECT)
	var hp := goblin.stats.hp.current
	assert_true(_fx.submit(WaitAction.new()).accepted)
	# The hero's Intellect scales its burn (DECISIONS AT6: the attribute the applying spell resolved to).
	var scale := 1.0 + CombatFormulas.scaling(_fx.run.player, Enums.Scaling.INTELLECT)
	assert_near(goblin.stats.hp.current, hp - 4.0 * scale, 0.0001, "2 stacks x 2 Fire, in this round (G1)")
	assert_eq(goblin.conditions.stacks_of(burn), 1, "then it decays")
	var batch := _fx.last_batch()
	var turn := batch.turn_actors.find(goblin.id)
	var tick_number := false
	for ev: VisualEvent in batch.turn_events(turn):
		if ev.kind == Enums.VisualKind.NUMBER and ev.entity_id == goblin.id:
			tick_number = true
	assert_true(tick_number, "the burn's number is in the goblin's turn")


func test_the_players_tick_comes_last() -> void:
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(3, 3))
	var hero := _fx.run.player
	var poisoned := DB.get_def(&"cond.poisoned") as ConditionDef
	hero.conditions.apply(poisoned, 2)
	var hp := hero.stats.hp.current
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_near(hero.stats.hp.current, hp - 4.0, 0.0001, "the hero's own tick ran this round")
	assert_eq(hero.conditions.stacks_of(poisoned), 1)
	var batch := _fx.last_batch()
	var last := batch.turn_count() - 1
	assert_eq(batch.turn_actors[last], hero.id, "the last turn is the hero's tick")
	var found := false
	for ev: VisualEvent in batch.turn_events(last):
		if ev.kind == Enums.VisualKind.NUMBER and ev.entity_id == hero.id:
			found = true
	assert_true(found, "its poison number plays last, before the next input (G1 step 3)")


# Wave 5 (parity_combat_skills): one Weakened stack an enemy put on the hero during its turn expired at the hero's own
# tick that closes the round (G1 step 3), so a single Ghoul never weakened anyone ("You are weakened." and "You are
# no longer weakened." in the same round). Weakened skips its first decay (ConditionDef.skip_first_decay): the stack
# is there when the hero acts next, its basic attack hits softer (G7), and it goes at the end of that round when no
# new hit renews it.
func test_one_weakened_stack_from_an_enemy_lasts_through_the_heros_next_action() -> void:
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(3, 3))
	var hero := _fx.run.player
	var ghoul := _fx.spawn(&"enemy.ghoul", Vector2i(4, 3))
	var weak := DB.get_def(&"cond.weakened") as ConditionDef
	var attack := DB.config.stat_attack
	var base_attack := hero.stats.value(attack)
	var basic := hero.skills.basic_attack()
	var full_preview := _fx.run.damage.preview(hero, basic, ghoul)
	assert_true(_fx.submit(WaitAction.new()).accepted)
	var lines := RunFixture.log_lines(_fx.last_batch())
	assert_true(lines.has("You are weakened."), "the Ghoul's Sickening Rend weakens: %s" % [lines])
	assert_false(lines.has("You are no longer weakened."), "not gone in the round it came: %s" % [lines])
	assert_eq(hero.conditions.stacks_of(weak), 1, "still there when the hero acts again")
	assert_near(hero.stats.value(attack), base_attack - 1.0, 0.0001, "-1 Attack")
	var weak_preview := _fx.run.damage.preview(hero, basic, ghoul)
	assert_true(weak_preview.x < full_preview.x, "the next basic attack hits softer: %s < %s" % [weak_preview,
			full_preview])
	hero.stats.hp.current = hero.stats.hp.maximum()
	assert_true(_fx.submit(UseSkillAction.new(basic, CastPlan.at_entity(basic, ghoul))).accepted)
	var dealt := -1.0
	for ev: VisualEvent in RunFixture.events_of(_fx.last_batch(), Enums.VisualKind.NUMBER):
		if ev.entity_id == ghoul.id and dealt < 0.0:
			dealt = ev.amount
	assert_true(is_equal_approx(dealt, weak_preview.x) or is_equal_approx(dealt, weak_preview.y),
			"the hit is the weakened one: %s in %s" % [dealt, weak_preview])
	# The Ghoul's next hit adds a stack and the round's tick takes one: one Ghoul keeps one stack on the hero.
	assert_eq(hero.conditions.stacks_of(weak), 1, "renewed by the Ghoul's next hit")
	_fx.run.factory.despawn(ghoul, true)
	hero.stats.hp.current = hero.stats.hp.maximum()
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(hero.conditions.stacks_of(weak), 0, "without a new hit it goes at the end of the round")
	assert_true(RunFixture.log_lines(_fx.last_batch()).has("You are no longer weakened."))
	assert_near(hero.stats.value(attack), base_attack, 0.0001)


func test_a_burn_still_decays_in_the_round_it_was_applied() -> void:
	# skip_first_decay is Weakened's alone: a damage-over-time condition keeps its N(N+1)/2 total (README E11).
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(3, 3))
	var burn := DB.get_def(&"cond.burn") as ConditionDef
	assert_false(burn.skip_first_decay)
	for id: StringName in [&"cond.poisoned", &"cond.shield", &"cond.enraged"]:
		assert_false((DB.get_def(id) as ConditionDef).skip_first_decay, String(id))
	assert_true((DB.get_def(&"cond.weakened") as ConditionDef).skip_first_decay)
	var hero := _fx.run.player
	hero.conditions.apply(burn, 2)
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(hero.conditions.stacks_of(burn), 1, "the hero's tick took a stack in the same round")


func test_mana_regenerates_by_the_mana_regen_stat() -> void:
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(3, 3))
	var hero := _fx.run.player
	var mana := hero.stats.mana
	mana.set_current(5.0)
	var rate := hero.stats.value(DB.config.stat_mana_regen)
	assert_near(rate, 2.75, 0.0001, "the block's 1.25 + Willpower 6 (a Human's) x 0.25 (AT4, AT11, AT17; AT5 as tuned)")
	_fx.wait_rounds(3)
	assert_near(mana.current, 5.0, 0.0001, "0.825 gathered: no whole point yet")
	_fx.wait_rounds(1)
	assert_near(mana.current, 6.0, 0.0001, "+1 at the fourth tick (1.1 gathered)")
	var mana_events := RunFixture.events_of(_fx.last_batch(), Enums.VisualKind.MANA)
	assert_eq(mana_events.size(), 1, "recorded centrally")
	assert_near(_fx.run.turns.regen_store(hero), 0.1, 0.0001, "the fraction is kept")
	_fx.wait_rounds(4)
	assert_near(mana.current, 7.0, 0.0001, "0.1 + 4 x 0.275 = 1.2: one more point")


func test_mana_never_regenerates_past_its_maximum() -> void:
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(3, 3))
	var mana := _fx.run.player.stats.mana
	_fx.wait_rounds(4)
	assert_near(mana.current, mana.maximum(), 0.0001)
	assert_eq(RunFixture.events_of(_fx.last_batch(), Enums.VisualKind.MANA).size(), 0, "a full pool records nothing")


func test_an_actor_killed_by_its_own_tick_does_not_act() -> void:
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(1, 1))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(2, 2))
	goblin.stats.hp.set_current(1.0)
	goblin.conditions.apply(DB.get_def(&"cond.burn") as ConditionDef, 1, _fx.run.player.id)
	var hp := _fx.run.player.stats.hp.current
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_false(goblin.is_alive(), "the burn killed it at its tick")
	assert_near(_fx.run.player.stats.hp.current, hp, 0.0001, "it never attacked")
	var batch := _fx.last_batch()
	var turn := batch.turn_actors.find(goblin.id)
	assert_true(turn > 0, "it had its turn (the tick)")
	for ev: VisualEvent in batch.turn_events(turn):
		assert_ne(ev.kind, Enums.VisualKind.LUNGE, "no attack after its death")


func test_a_dead_actor_gets_no_turn() -> void:
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(1, 1))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(2, 2))
	var rat := _fx.spawn(&"enemy.rat2", Vector2i(5, 5))
	goblin.stats.hp.set_current(1.0)
	var basic := _fx.run.player.skills.basic_attack()
	assert_true(_fx.submit(UseSkillAction.new(basic, CastPlan.at_entity(basic, goblin))).accepted)
	assert_false(goblin.is_alive(), "the hero's strike killed it")
	var batch := _fx.last_batch()
	assert_eq(batch.turn_actors, PackedInt32Array([_fx.run.player.id, rat.id, _fx.run.player.id]),
		"the dead goblin has no turn")


func test_an_idle_behaviour_is_ticked_but_never_decides() -> void:
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(1, 1))
	var idle := RunFakeBehavior.new()
	idle.acts_each_turn = false
	idle.decider = func(brain: EnemyBrain) -> Action: return brain.chase_step()
	var goblin := _spawn_with(idle, Vector2i(5, 5))
	var burn := DB.get_def(&"cond.burn") as ConditionDef
	goblin.conditions.apply(burn, 2)
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(idle.calls, 0, "its behaviour never decided")
	assert_eq(goblin.cell, Vector2i(5, 5))
	assert_eq(goblin.conditions.stacks_of(burn), 1, "but it was ticked")


func test_an_invalid_or_missing_decision_becomes_a_wait() -> void:
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(1, 1))
	var into_wall := RunFakeBehavior.new()
	into_wall.decider = func(brain: EnemyBrain) -> Action:
		return MoveAction.new(brain.self_entity.cell + Vector2i(1, 0))
	var nothing := RunFakeBehavior.new()
	var walker := _spawn_with(into_wall, Vector2i(5, 3))
	var stander := _spawn_with(nothing, Vector2i(3, 5))
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(into_wall.calls, 1, "decided once")
	assert_eq(nothing.calls, 1)
	assert_eq(walker.cell, Vector2i(5, 3), "the step into the wall became a wait")
	assert_eq(stander.cell, Vector2i(3, 5))
	for ev: VisualEvent in _fx.last_batch().flattened():
		assert_ne(ev.kind, Enums.VisualKind.MOVE, "nobody moved")


func test_each_actor_decides_exactly_once_per_round() -> void:
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(1, 1))
	var counter := RunFakeBehavior.new()
	counter.decider = func(brain: EnemyBrain) -> Action: return brain.wait()
	_spawn_with(counter, Vector2i(5, 5))
	_fx.wait_rounds(3)
	assert_eq(counter.calls, 3)


func test_something_spawned_during_the_round_acts_from_the_next_one() -> void:
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(1, 1))
	var summon := RunFakeAction.new()
	var spawned: Array[Entity] = []
	summon.on_execute = func(run: RunSession, _actor: Entity) -> void:
		spawned.append(run.factory.spawn(DB.get_def(&"enemy.goblin") as EntityTemplate, Vector2i(5, 5),
				{"summoner_id": run.player.id}))
	assert_true(_fx.submit(summon).accepted)
	assert_eq(spawned.size(), 1)
	var minion := spawned[0]
	assert_false(_fx.last_batch().turn_actors.has(minion.id), "no turn in the round it appeared (G28)")
	assert_eq(minion.cell, Vector2i(5, 5))
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_true(_fx.last_batch().turn_actors.has(minion.id), "it acts from the next round")
	spawned.clear()


func test_a_reentrant_submit_is_rejected() -> void:
	var nested := RunFakeAction.new()
	var answers: Array[SubmitResult] = []
	nested.on_execute = func(run: RunSession, _actor: Entity) -> void:
		answers.append(run.submit(WaitAction.new()))
	assert_true(_fx.submit(nested).accepted)
	assert_eq(answers.size(), 1)
	assert_false(answers[0].accepted)
	assert_eq(answers[0].reason, TurnSystem.BUSY_REASON)
	assert_eq(_fx.run.turns.round_index, 1, "one round only")
	assert_eq(_fx.run.turns.phase, Enums.TurnPhase.AWAITING_PLAYER)


func test_a_player_death_ends_the_round_and_the_run() -> void:
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(3, 3))
	var hero := _fx.run.player
	var killer := _fx.spawn(&"enemy.goblin", Vector2i(4, 3))
	var late := _fx.spawn(&"enemy.goblin", Vector2i(1, 1))
	_fx.run.update_fov()
	hero.stats.hp.set_current(1.0)
	var order: Array[String] = []
	_fx.run.round_resolved.connect(func(_batch: VisualBatch) -> void: order.append("round"))
	_fx.run.run_ended.connect(func(_result: RunResult) -> void: order.append("ended"))
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_false(hero.is_alive(), "the goblin's claw killed the hero")
	assert_eq(order, ["round", "ended"] as Array[String], "run_ended follows round_resolved")
	var batch := _fx.last_batch()
	assert_eq(batch.turn_actors, PackedInt32Array([hero.id, killer.id]), "nobody acts after the death, no hero tick")
	assert_false(batch.turn_actors.has(late.id))
	assert_true(_fx.run.ended)
	assert_eq(_fx.run.end_kind, Enums.RunEnd.DIED)
	assert_eq(_fx.run.turns.phase, Enums.TurnPhase.ENDED)
	assert_eq(_fx.results.size(), 1)
	var result := _fx.results[0]
	assert_eq(result.end, Enums.RunEnd.DIED)
	assert_false(result.saved)
	assert_false(result.cause_of_death.is_empty(), "the cause is named")
	assert_eq(result.cause_of_death, _fx.run.tracker.cause_of_death)
	assert_eq(result.rounds, 1)
	assert_eq(_fx.sink.commit_count(), 0, "a death writes nothing")
	assert_eq(_fx.sink.deletes.size(), 0, "a normal profile survives")
	var again := _fx.submit(WaitAction.new())
	assert_false(again.accepted)
	assert_eq(again.reason, TurnSystem.ENDED_REASON)
	assert_eq(_fx.results.size(), 1, "the run ends once")


func test_an_ironman_death_deletes_the_profile() -> void:
	_fx.dispose()
	_fx = RunFixture.make(RunFixture.SEED, RunFixture.kit_profile(true))
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(3, 3))
	_fx.spawn(&"enemy.goblin", Vector2i(4, 3))
	_fx.run.update_fov()
	_fx.run.player.stats.hp.set_current(1.0)
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_true(_fx.run.ended)
	assert_eq(_fx.sink.deletes, PackedStringArray([RunFixture.PROFILE_NAME]), "deleted through the sink (S5)")
	assert_true(_fx.results[0].profile_deleted)
	assert_eq(_fx.sink.commit_count(), 0)


func test_a_failed_ironman_deletion_is_reported_but_ends_the_run() -> void:
	_fx.dispose()
	_fx = RunFixture.make(RunFixture.SEED, RunFixture.kit_profile(true))
	_fx.sink.delete_error = "disk full"
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(3, 3))
	_fx.spawn(&"enemy.goblin", Vector2i(4, 3))
	_fx.run.update_fov()
	_fx.run.player.stats.hp.set_current(1.0)
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_true(_fx.run.ended)
	assert_false(_fx.results[0].profile_deleted, "the marker deletes it at the next launch instead")


func test_the_stash_closes_when_its_chest_is_out_of_reach() -> void:
	_fx.open_arena(OPEN_7, OPEN_7, Vector2i(3, 3))
	var chest := _fx.spawn(&"prop.stash", Vector2i(4, 3))
	_fx.run.update_fov()
	assert_true(_fx.submit(InteractAction.new(chest.id)).accepted)
	assert_true(_fx.run.stash_open)
	assert_true(_fx.wait_rounds(1) == 1)
	assert_true(_fx.run.stash_open, "standing beside it keeps it open")
	# A blink, push or swap would move the player without MoveAction: the round's end closes it.
	_fx.run.current_floor.occupancy.move(_fx.run.player, Vector2i(1, 1))
	_fx.wait_rounds(1)
	assert_false(_fx.run.stash_open, "closed at the end of the round (G24)")
	assert_eq(_fx.stash_events, [true, false] as Array[bool])


func _spawn_with(behavior: EnemyBehavior, cell: Vector2i) -> Entity:
	var template := (DB.get_def(&"enemy.goblin") as EntityTemplate).duplicate() as EntityTemplate
	template.behavior = behavior
	return _fx.run.factory.spawn(template, cell)
