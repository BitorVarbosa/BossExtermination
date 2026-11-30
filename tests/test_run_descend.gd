extends TestCase
## The floor change (M10 run; ARCHITECTURE §7.10; DECISIONS G6): a descend ends the round at once (no enemy of either
## floor acts), the old floor's entities are removed for good, the next floor is built and spawned, the player arrives
## on its spawn with its HP and mana unchanged, gains descend_xp, and its start-of-turn tick runs there. The batch is
## marked floor_changed at the new floor's first SPAWN. Real generated floors (seed 12345).

var _fx: RunFixture


func before_each() -> void:
	_fx = RunFixture.make()


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


func test_descend_builds_the_next_floor() -> void:
	var run := _fx.run
	var hero := run.player
	var old_entities: Array[Entity] = []
	for e: Entity in run.registry.live():
		if e != hero:
			old_entities.append(e)
	assert_true(old_entities.size() > 3, "floor 0 is populated")
	hero.stats.hp.set_current(20.0)
	var mana := hero.stats.mana.current
	_stand_on_stairs()
	assert_true(_fx.submit(DescendAction.new()).accepted)
	assert_eq(run.floor_index, 1)
	assert_eq(run.current_floor.index, 1)
	assert_eq(hero.cell, run.current_floor.spawn, "the player arrives on the spawn")
	assert_true(run.current_floor.occupancy.has(hero))
	assert_near(hero.stats.hp.current, 20.0, 0.0001, "HP is not refilled (G6)")
	assert_near(hero.stats.mana.current, mana, 0.0001, "neither is mana")
	for e: Entity in old_entities:
		assert_eq(e.life, Enums.LifeState.REMOVED, "%s is gone with its floor" % e.display_name())
		assert_null(run.registry.get_entity(e.id))
	for e: Entity in run.registry.live():
		assert_true(e == hero or run.current_floor.occupancy.has(e), "only the new floor's entities are registered")
	assert_eq(run.registry.get_entity(hero.id), hero, "the player keeps its id")
	assert_false(run.can_descend(), "floor 2 of 2 is the last")
	assert_false(run.current_floor.has_stairs)
	assert_true(run.current_floor.is_visible(hero.cell), "the field of view is the new floor's")
	assert_eq(run.tracker.floors_reached, 2)


func test_the_descend_batch_is_marked_and_respawns_everything() -> void:
	var run := _fx.run
	_stand_on_stairs()
	assert_true(_fx.submit(DescendAction.new()).accepted)
	var batch := _fx.last_batch()
	assert_true(batch.floor_changed)
	assert_eq(batch.floor_index, 1)
	assert_true(batch.floor_change_at >= 0)
	assert_eq(batch.events[batch.floor_change_at].kind, Enums.VisualKind.SPAWN, "the mark points at the first SPAWN")
	var spawned := {}
	for i in range(batch.floor_change_at, batch.events.size()):
		var ev := batch.events[i]
		if ev.kind == Enums.VisualKind.SPAWN:
			spawned[ev.entity_id] = ev.to
	for e: Entity in run.registry.live():
		assert_eq(spawned.get(e.id, Vector2i(-1, -1)), e.cell, "%s spawns on the new floor" % e.display_name())
	for i in range(0, batch.floor_change_at):
		assert_ne(batch.events[i].kind, Enums.VisualKind.DESPAWN, "the old floor's views are dropped, not despawned")


func test_nobody_acts_on_the_descend_round() -> void:
	var run := _fx.run
	_stand_on_stairs()
	assert_true(_fx.submit(DescendAction.new()).accepted)
	var batch := _fx.last_batch()
	var hero_id := run.player.id
	assert_eq(batch.turn_actors, PackedInt32Array([hero_id, hero_id]), "the hero's action, then its tick (G6)")
	for ev: VisualEvent in batch.flattened():
		if ev.entity_id != hero_id:
			assert_false(ev.kind in [Enums.VisualKind.MOVE, Enums.VisualKind.LUNGE, Enums.VisualKind.PROJECTILE],
				"no enemy action on arrival")
	var takers := run.turns.scheduler.count()
	assert_true(takers > 0, "floor 2 has enemies")
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(_fx.last_batch().turn_count(), takers + 2, "the new floor's enemies act from the next round")


func test_descending_grants_its_xp_and_logs_the_floor() -> void:
	var run := _fx.run
	_stand_on_stairs()
	assert_true(_fx.submit(DescendAction.new()).accepted)
	var descend_xp := DB.config.progression.descend_xp
	assert_eq(descend_xp, 15)
	assert_eq(run.tracker.xp_gained, 16, "15 x the random multiplier x the Human's 1.1, half to even")
	assert_eq(run.profile.xp, 16)
	var biome: BiomeDef = run.current_floor.biomes[0]
	var expected := "You go down to floor 2: %s. (+16 XP)" % biome.display_name
	assert_true(RunFixture.log_lines(_fx.last_batch()).has(expected), "the floor line (UI_DESIGN 8.5)")


func test_the_players_tick_runs_on_the_new_floor() -> void:
	var run := _fx.run
	var hero := run.player
	var poisoned := DB.get_def(&"cond.poisoned") as ConditionDef
	hero.conditions.apply(poisoned, 2)
	var hp := hero.stats.hp.current
	_stand_on_stairs()
	run.recorder.take_batch()
	assert_true(_fx.submit(DescendAction.new()).accepted)
	assert_near(hero.stats.hp.current, hp - 4.0, 0.0001, "the poison ticked once")
	assert_eq(hero.conditions.stacks_of(poisoned), 1)
	var batch := _fx.last_batch()
	var last := batch.turn_count() - 1
	assert_true(batch.turn_start(last) > batch.floor_change_at, "after the floor change")
	var ticked := false
	for ev: VisualEvent in batch.turn_events(last):
		if ev.kind == Enums.VisualKind.NUMBER and ev.entity_id == hero.id:
			ticked = true
	assert_true(ticked, "its number is in the tick turn on the new floor")


func test_a_descend_closes_the_stash() -> void:
	var run := _fx.run
	var chest := _fx.interactable(Enums.InteractKind.STASH)
	assert_true(_fx.submit(InteractAction.new(chest.id)).accepted, "the stash chest is beside the spawn")
	assert_true(run.stash_open)
	_stand_on_stairs()
	assert_true(_fx.submit(DescendAction.new()).accepted)
	assert_false(run.stash_open)
	assert_eq(_fx.stash_events, [true, false] as Array[bool])


func test_descend_is_refused_off_the_stairs_and_on_the_last_floor() -> void:
	var refused := _fx.submit(DescendAction.new())
	assert_false(refused.accepted)
	assert_eq(refused.reason, DescendAction.NO_STAIRS_REASON)
	_stand_on_stairs()
	assert_true(_fx.submit(DescendAction.new()).accepted)
	var final := _fx.submit(DescendAction.new())
	assert_false(final.accepted, "floor 2 has no stairs")
	assert_eq(_fx.run.turns.round_index, 1)


func test_descend_without_a_pending_flag_does_nothing_twice() -> void:
	_stand_on_stairs()
	assert_true(_fx.submit(DescendAction.new()).accepted)
	_fx.run.descend()
	assert_eq(_fx.run.floor_index, 1, "can_descend refuses past the last floor")
	assert_false(_fx.run.pending_descend)


func _stand_on_stairs() -> void:
	var stairs := _fx.interactable(Enums.InteractKind.STAIRS_DOWN)
	assert_not_null(stairs, "floor 0 has stairs")
	_fx.teleport_player(stairs.cell)
