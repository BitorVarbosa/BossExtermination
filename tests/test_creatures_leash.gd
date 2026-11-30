extends TestCase
## BE phase B3 (GDD §11.3, §11.4, §11.5): roaming, the leash, evade, Recovering, settling and the flee step, on small
## arenas of a real run with the shipped creatures. Roam goals are hashed (world seed, id, roam counter: the same seed
## roams the same way, no stream moves), stay inside the roam radius and away from chests, and pause 2-6 turns; a
## creature far from home heads home; past its leash an engaged creature gives up, cannot be hurt, walks home and
## heals; a stuck one is put home unseen; one left outside the bubble settles; the flee step gains distance, sidesteps
## at most twice and is cornered otherwise.

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null
	super.after_each()


func test_roam_goals_are_hashed_and_stay_inside_the_roam_radius() -> void:
	_arena(30, 20, Vector2i(2, 2), 4242)
	var boar := _fx.spawn(&"enemy.wild_boar", Vector2i(15, 10))
	var goals: Array[Vector2i] = []
	for _i in 12:
		var goal := Roaming.next_goal(_fx.run.current_floor, boar, _fx.run.seeds.run_seed)
		assert_ne(goal, Entity.NO_CELL)
		assert_true(Dir8.chebyshev(goal, boar.home) <= boar.roam_radius, "inside the roam radius")
		assert_true(_fx.run.current_floor.is_free(goal), "a free cell")
		goals.append(goal)
	# The same seed, id and counter give the same goals; the hash moves no stream.
	var replay := Entity.new()
	replay.id = boar.id
	replay.home = boar.home
	replay.cell = boar.cell
	replay.roam_radius = boar.roam_radius
	replay.template = boar.template
	var again: Array[Vector2i] = []
	for _i in 12:
		again.append(Roaming.next_goal(_fx.run.current_floor, replay, _fx.run.seeds.run_seed))
	assert_eq(again, goals, "deterministic")
	var other: Array[Vector2i] = []
	replay.roam_counter = 0
	for _i in 12:
		other.append(Roaming.next_goal(_fx.run.current_floor, replay, _fx.run.seeds.run_seed + 1))
	assert_ne(other, goals, "another world seed roams elsewhere")
	assert_eq(Roaming.mix(1, 2, 3), Roaming.mix(1, 2, 3))
	assert_true(Roaming.mix(-5, 1 << 40, 7) >= 0 and Roaming.mix(-5, 1 << 40, 7) <= 0xFFFFFFFF)


func test_roam_goals_keep_away_from_chests_and_hostiles_from_r0() -> void:
	_arena(30, 20, Vector2i(2, 2))
	var rat := _fx.spawn(&"enemy.giant_rat", Vector2i(15, 10))
	var chest := _fx.spawn(&"prop.chest", Vector2i(16, 10))
	for _i in 30:
		var goal := Roaming.next_goal(_fx.run.current_floor, rat, _fx.run.seeds.run_seed)
		if goal != Entity.NO_CELL:
			assert_true(Dir8.chebyshev(goal, chest.cell) > Roaming.KEEP_CLEAR, "never within 2 of a chest")
	assert_false(Roaming.is_goal_ok(_fx.run.current_floor, rat, Vector2i(17, 11)), "beside the chest")
	assert_true(Roaming.is_goal_ok(_fx.run.current_floor, rat, Vector2i(10, 10)))
	assert_false(Roaming.is_goal_ok(_fx.run.current_floor, rat, Vector2i(25, 10)), "outside its roam radius")


func test_the_roam_cycle_pauses_walks_and_pauses_again() -> void:
	_arena(30, 20, Vector2i(2, 2))
	var boar := _fx.spawn(&"enemy.wild_boar", Vector2i(20, 12))
	var pause := Roaming.pause_for(_fx.run.seeds.run_seed, boar)
	assert_true(pause >= 2 and pause <= 6, "a pause of 2-6 turns")
	var waits := 0
	var moves := 0
	for _i in 40:
		var action := boar.brain.decide()
		if action is MoveAction:
			moves += 1
			action.execute(_fx.run, boar)
		else:
			waits += 1
		assert_true(Dir8.chebyshev(boar.cell, boar.home) <= boar.roam_radius, "it stays inside its radius")
	assert_true(moves > 0, "it walks")
	assert_true(waits >= 2, "and pauses")


func test_a_creature_far_from_home_heads_home_and_a_sentry_never_roams() -> void:
	_arena(30, 20, Vector2i(2, 2))
	var boar := _fx.spawn(&"enemy.wild_boar", Vector2i(20, 12))
	_fx.run.current_floor.occupancy.move(boar, Vector2i(28, 18))
	var step := boar.brain.decide() as MoveAction
	assert_not_null(step)
	if step != null:
		assert_true(Dir8.chebyshev(step.to, boar.home) < Dir8.chebyshev(boar.cell, boar.home), "toward home")
	assert_eq(boar.brain.roam_goal, boar.home)
	var armor := _fx.spawn(&"enemy.living_armor", Vector2i(10, 15), {"level": 9})
	for _i in 10:
		assert_false(armor.brain.decide() is MoveAction, "roam radius 0: it holds its post")


func test_past_its_leash_an_engaged_creature_evades_home_and_cannot_be_hurt() -> void:
	_arena(40, 10, Vector2i(2, 4))
	var ogre := _fx.spawn(&"enemy.ogre_brute", Vector2i(30, 4), {"level": 9})
	ogre.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	_fx.run.current_floor.occupancy.move(ogre, Vector2i(15, 4))
	ogre.stats.hp.damage(100.0)
	_fx.run.recorder.take_batch()
	var step := ogre.brain.decide() as MoveAction
	var lines := RunFixture.log_lines(_fx.run.recorder.take_batch())
	assert_true(ogre.evading, "15 cells from home, past its leash of 14")
	assert_true(lines.has("The Ogre Brute gives up the chase."), str(lines))
	assert_false(ogre.brain.noticed, "it forgets the hero")
	assert_false(ogre.provoked)
	assert_not_null(step, "its first step home")
	if step != null:
		assert_eq(step.to, Vector2i(16, 4))
	assert_eq(Dispositions.header_word(ogre), "EVADING")
	# Every hit is cancelled while it evades.
	var before := ogre.stats.hp.current
	_fx.run.damage.apply(DamageRequest.make(_fx.run.player.id, ogre.id, 30.0, null))
	assert_eq(ogre.stats.hp.current, before, "EVADING: no damage")
	assert_true(RunFixture.log_lines(_fx.run.recorder.take_batch()).size() > 0, "the cancel is logged")
	# Recovering: 10 % of Max HP at the start of each of its turns.
	var top := ogre.stats.hp.maximum()
	ogre.hooks.dispatch(HookRegistry.TURN_STARTED, _fx.run)
	assert_near(ogre.stats.hp.current, before + floorf(top * 0.1), 0.001, "+10 % a turn")
	# It walks home and the evade ends there.
	for _i in 30:
		var action := ogre.brain.decide()
		if action is MoveAction:
			action.execute(_fx.run, ogre)
		if not ogre.evading:
			break
	assert_false(ogre.evading, "home again")
	assert_eq(ogre.cell, ogre.home)


func test_recovering_heals_only_calm_creatures_and_never_a_boss() -> void:
	_arena(20, 10, Vector2i(2, 4))
	var boar := _fx.spawn(&"enemy.wild_boar", Vector2i(15, 4), {"level": 8})
	var top := boar.stats.hp.maximum()
	boar.stats.hp.damage(50.0)
	var healed := Leash.recover(boar, _fx.run)
	assert_eq(healed, floori(top * 0.1), "a calm creature heals 10 %")
	boar.provoked = true
	assert_eq(Leash.recover(boar, _fx.run), 0, "an engaged one does not")
	boar.provoked = false
	boar.rank = Enums.Rank.BOSS
	assert_eq(Leash.recover(boar, _fx.run), 0, "never a Boss-rank creature")
	boar.rank = Enums.Rank.STANDARD
	boar.stats.hp.refill()
	assert_eq(Leash.recover(boar, _fx.run), 0, "nothing at full HP")


func test_a_stuck_evader_is_put_home_when_unseen() -> void:
	var rows: Array[String] = [
		"####################",
		"#..................#",
		"#..................#",
		"####################",
	]
	_fx = RunFixture.make()
	_fx.arena(rows, Vector2i(1, 1))
	var ogre := _fx.spawn(&"enemy.ogre_brute", Vector2i(18, 1), {"level": 9})
	_fx.run.current_floor.occupancy.move(ogre, Vector2i(12, 2))
	# Wall the ogre in with two blockers so no step leads home.
	_fx.spawn(&"enemy.living_armor", Vector2i(13, 1), {"level": 9})
	_fx.spawn(&"enemy.living_armor", Vector2i(13, 2), {"level": 9})
	_fx.spawn(&"enemy.living_armor", Vector2i(11, 1), {"level": 9})
	_fx.spawn(&"enemy.living_armor", Vector2i(11, 2), {"level": 9})
	_fx.spawn(&"enemy.living_armor", Vector2i(12, 1), {"level": 9})
	ogre.evading = true
	_fx.run.current_floor.visible = PackedByteArray()
	for _i in Leash.STUCK_TURNS:
		ogre.brain.decide()
	assert_eq(ogre.cell, Vector2i(18, 1), "put home, unseen")
	assert_false(ogre.evading)


func test_a_creature_left_outside_the_bubble_settles() -> void:
	_arena(20, 10, Vector2i(2, 4))
	var owlbear := _fx.spawn(&"enemy.owlbear", Vector2i(10, 4), {"level": 5})
	owlbear.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	owlbear.stats.hp.damage(20.0)
	assert_true(Leash.settle(owlbear))
	assert_false(owlbear.provoked)
	assert_false(owlbear.brain.noticed)
	assert_eq(owlbear.stats.hp.current, owlbear.stats.hp.maximum(), "HP full")
	assert_false(Leash.settle(owlbear), "a calm creature has nothing to settle")
	owlbear.provoked = true
	owlbear.director_hunter = true
	assert_false(Leash.settle(owlbear), "a director hunter never settles")


func test_the_flee_step_gains_distance_sidesteps_twice_and_is_cornered_otherwise() -> void:
	_arena(20, 12, Vector2i(5, 5))
	var dfloor := _fx.run.current_floor
	var goblin := _fx.spawn(&"enemy.coin_goblin", Vector2i(7, 5))
	var away := Flee.step(dfloor, goblin, Vector2i(5, 5), Vector2i(7, 5))
	assert_eq(Dir8.chebyshev(away, Vector2i(5, 5)), 3, "a step that gains distance")
	assert_eq(away, Vector2i(8, 5), "ties go to the cell nearest home, then ALL8")
	# Against the wall: no step gains distance, a sidestep keeps it, at most twice in a row.
	_fx.run.current_floor.occupancy.move(goblin, Vector2i(18, 5))
	var threat := Vector2i(16, 5)
	var side := Flee.step(dfloor, goblin, threat, Vector2i(18, 5), 0)
	assert_ne(side, Entity.NO_CELL, "a sidestep")
	assert_eq(Dir8.chebyshev(side, threat), 2, "it keeps the distance")
	assert_eq(Flee.step(dfloor, goblin, threat, Vector2i(18, 5), Flee.MAX_SIDESTEPS), Entity.NO_CELL,
			"after two sidesteps it is cornered")
	# In a corner with the threat beside it, its sidesteps spent: cornered.
	_fx.run.current_floor.occupancy.move(goblin, Vector2i(18, 10))
	assert_eq(Flee.step(dfloor, goblin, Vector2i(17, 9), Vector2i(18, 10), Flee.MAX_SIDESTEPS), Entity.NO_CELL)


# A fresh run of the shipped content (seed [param run_seed]) on an open arena.
func _arena(width: int, height: int, hero: Vector2i, run_seed: int = RunFixture.SEED) -> void:
	_fx = RunFixture.make(run_seed)
	_fx.open_arena(width, height, hero)
	_fx.run.recorder.take_batch()
