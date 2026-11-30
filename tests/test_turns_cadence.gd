extends TestCase
## Cadences of the round counter (M10 run; DECISIONS G2, G3): the Scheduler's stable acting order (initiative
## descending, spawn sequence ascending, then registration), and cooldowns that compare against
## TurnSystem.round_index: a skill with cooldown C cast on round r is usable again on round r + C + 1, for the player
## and for enemies alike (Unity's enemies waited C - 1 rounds, turns_run spec Q1).

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


func test_the_scheduler_orders_by_initiative_then_spawn_sequence() -> void:
	var scheduler := Scheduler.new()
	var slow := _taker(0, 1)
	var fast := _taker(5, 4)
	var also_fast := _taker(5, 2)
	var slower := _taker(-1, 3)
	for e: Entity in [slow, fast, also_fast, slower]:
		scheduler.add(e)
	scheduler.add(fast)
	assert_eq(scheduler.count(), 4, "a taker is registered once")
	var order := scheduler.ordered()
	assert_eq(order, [also_fast, fast, slow, slower] as Array[Entity])
	scheduler.remove(fast)
	assert_false(scheduler.has(fast))
	assert_eq(scheduler.ordered(), [also_fast, slow, slower] as Array[Entity])
	scheduler.clear()
	assert_eq(scheduler.count(), 0)


func test_the_order_is_stable_with_many_equal_takers() -> void:
	var scheduler := Scheduler.new()
	var expected: Array[Entity] = []
	for i in 24:
		var e := _taker(0, 100 - i)
		expected.push_front(e)
		scheduler.add(e)
	assert_eq(scheduler.ordered(), expected, "spawn order, even past Unity's 16-taker introsort threshold")
	var unregistered := Scheduler.new()
	var a := _taker(0, 0)
	var b := _taker(0, 0)
	unregistered.add(a)
	unregistered.add(b)
	assert_eq(unregistered.ordered(), [a, b] as Array[Entity], "equal keys keep registration order")


func test_ordered_is_a_snapshot() -> void:
	var scheduler := Scheduler.new()
	var a := _taker(0, 1)
	scheduler.add(a)
	var snapshot := scheduler.ordered()
	scheduler.add(_taker(0, 2))
	assert_eq(snapshot.size(), 1, "later registrations do not change a taken snapshot")


func test_the_players_cooldown_lasts_its_turns() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(9, 7, Vector2i(1, 3))
	var dummy := _idle_goblin(Vector2i(5, 3))
	_fx.run.update_fov()
	var fireball := DB.skill(&"skill.fireball")
	assert_eq(fireball.cooldown_turns, 2)
	assert_eq(_fx.run.queries.skill_ready(fireball), "")
	assert_true(_fx.submit(UseSkillAction.new(fireball, CastPlan.at_entity(fireball, dummy))).accepted)
	assert_eq(_fx.run.queries.skill_ready(fireball), "Fireball is cooling down: 2 more turns.")
	var again := _fx.submit(UseSkillAction.new(fireball, CastPlan.at_entity(fireball, dummy)))
	assert_false(again.accepted, "refused at no cost")
	assert_eq(again.reason, "Fireball is cooling down: 2 more turns.")
	_fx.wait_rounds(1)
	assert_eq(_fx.run.queries.skill_ready(fireball), "Fireball is cooling down: 1 more turn.")
	_fx.wait_rounds(1)
	assert_eq(_fx.run.queries.skill_ready(fireball), "", "usable on round 0 + 2 + 1 (G3)")
	assert_eq(_fx.run.turns.round_index, 3)
	assert_true(_fx.submit(UseSkillAction.new(fireball, CastPlan.at_entity(fireball, dummy))).accepted)


func test_guard_is_ready_again_after_four_turns() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(7, 7, Vector2i(3, 3))
	var guard := DB.skill(&"skill.guard")
	assert_true(_fx.submit(UseSkillAction.new(guard, null)).accepted)
	var shield := DB.get_def(&"cond.shield") as ConditionDef
	assert_eq(_fx.run.player.conditions.stacks_of(shield), 4, "Guarded x5, already ticked once at the round's end")
	var waited := 0
	while not _fx.run.queries.skill_ready(guard).is_empty():
		_fx.wait_rounds(1)
		waited += 1
		assert_true(waited <= 10, "the cooldown ends")
		if waited > 10:
			return
	assert_eq(waited, guard.cooldown_turns, "C full turns of waiting")
	assert_eq(_fx.run.turns.round_index, guard.cooldown_turns + 1)


func test_an_enemy_cooldown_follows_the_same_rule() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(10, 5, Vector2i(1, 2))
	var rock := DB.skill(&"skill.e.rock")
	assert_eq(rock.cooldown_turns, 1)
	var cast_rounds: Array[int] = []
	var slinger := RunFakeBehavior.new()
	slinger.decider = func(brain: EnemyBrain) -> Action:
		if not brain.is_ready(rock):
			return brain.wait()
		cast_rounds.append(brain.run.turns.round_index)
		return brain.cast(rock)
	var template := (DB.get_def(&"enemy.kobold") as EntityTemplate).duplicate() as EntityTemplate
	template.behavior = slinger
	_fx.run.factory.spawn(template, Vector2i(5, 2))
	_fx.run.update_fov()
	_fx.wait_rounds(6)
	assert_eq(cast_rounds, [0, 2, 4] as Array[int], "cooldown 1 cast on r is ready on r + 2 (G3)")
	cast_rounds.clear()


static func _taker(initiative: int, seq: int) -> Entity:
	var template := EntityTemplate.new()
	template.initiative = initiative
	var e := Entity.new()
	e.template = template
	e.spawn_seq = seq
	return e


# A goblin that never acts (its behaviour does not take turns), so it is a target dummy.
func _idle_goblin(cell: Vector2i) -> Entity:
	var idle := RunFakeBehavior.new()
	idle.acts_each_turn = false
	var template := (DB.get_def(&"enemy.goblin") as EntityTemplate).duplicate() as EntityTemplate
	template.behavior = idle
	var goblin := _fx.run.factory.spawn(template, cell)
	goblin.stats.hp.bind_max(goblin.stats.hp.max_stat, true, 1000.0, 1000.0)
	return goblin
