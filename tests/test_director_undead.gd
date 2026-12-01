extends TestCase
## The WorldDirector and Undead Rising (GDD §12.5, §12.7, §4.10): the first wave at turn 60 (Expert 48), waves every
## period of the stage, sized by the stage plus the standing graveyards, trimmed to the live cap; a seed cell 14-30
## from the hero, out of sight, out of R0 and out of every footprint, picked on the director stream; the kind mix
## (a Shadow Wraith every fifth from stage 3); levels; waves waiting while Morvath is engaged; hunters from stage 4 (at
## most the rule's hunt cap, 6 since BE phase E1, within 30, re-picked every 10 turns, the far-mover step outside the bubble); phase 2's graveyards raising
## three hunters each; the boss's death crumbling them all; and the same seed giving the same waves.

var _f: BossesFixture


func before_each() -> void:
	_f = BossesFixture.make()
	_f.build_world()


func after_each() -> void:
	_f.dispose()
	_f = null


func _rising() -> UndeadRising:
	return _f.director.runners[0] as UndeadRising


func _undead() -> Array[Entity]:
	var out: Array[Entity] = []
	for id: int in _f.director.spawned_ids():
		out.append(_f.run.registry.get_entity(id))
	return out


# A director over a copy of Morvath whose only rule is [param rule] (the fixture's director is disposed).
func _director_with(rule: UndeadRisingRule) -> WorldDirector:
	_f.director.dispose()
	var boss := _f.boss_def.duplicate() as BossDef
	boss.director_rules = [rule] as Array[DirectorRule]
	_f.director = WorldDirector.make(_f.run, boss, Enums.Mode.STANDARD, _f.config, _f.boss_spawn, _f.structures,
			_f.world.sites)
	_f.director.install()
	return _f.director


func test_the_first_wave_rises_at_turn_60() -> void:
	_f.director.step(59)
	assert_eq(_undead().size(), 0)
	_f.director.step(60)
	var risen := _undead()
	assert_eq(risen.size(), 5, "stage 1's 2 + 1 per standing graveyard (3)")
	var kinds: Array[StringName] = []
	for e: Entity in risen:
		kinds.append(e.template.id)
		assert_true(e.director_spawn)
		assert_eq(e.disposition, Enums.Disposition.HOSTILE)
		assert_eq(e.rank, Enums.Rank.STANDARD)
		assert_false(e.director_hunter, "they roam before stage 4")
		assert_false(_f.map.is_visible(e.cell))
		assert_true(_f.map.ring_of(e.cell) > 0)
	assert_eq(kinds, [&"enemy.skeleton_spearman", &"enemy.skeleton_spearman", &"enemy.zombie",
			&"enemy.skeleton_spearman", &"enemy.skeleton_spearman"] as Array[StringName], "2 : 1, by the counter")
	var seed_cell := risen[0].cell
	assert_true(Dir8.chebyshev(seed_cell, _f.hero.cell) >= 14 and Dir8.chebyshev(seed_cell, _f.hero.cell) <= 30)
	for e: Entity in risen:
		assert_true(Dir8.chebyshev(e.cell, seed_cell) <= 2, "members within 2 of the seed")
		assert_eq(e.level, clampi(_f.director.spawn_level(seed_cell) - 1, 1, 14), "the seed's level − 1")
	assert_eq(_rising().waves, 1)
	_f.director.step(119)
	assert_eq(_rising().waves, 1)
	_f.director.step(120)
	assert_eq(_rising().waves, 2, "every 60 turns at stage 1")


func test_the_stage_sets_the_period() -> void:
	_f.director.step(60)
	_f.director.set_stage(2)
	_f.director.step(109)
	assert_eq(_rising().waves, 1)
	_f.director.step(110)
	assert_eq(_rising().waves, 2, "50 at stage 2")


func test_an_expert_director_is_a_quarter_faster() -> void:
	var expert := WorldConfig.new()
	expert.director_speed = 1.25
	_f.director.dispose()
	_f.director = WorldDirector.make(_f.run, _f.boss_def, Enums.Mode.EXPERT, expert, _f.boss_spawn, _f.structures,
			_f.world.sites)
	_f.director.step(47)
	assert_eq(_undead().size(), 0)
	_f.director.step(48)
	assert_true(_undead().size() > 0, "the first wave at 48")


func test_the_live_cap_trims_a_wave_and_skips_an_empty_one() -> void:
	var rule := (_f.boss_def.director_rules[0] as UndeadRisingRule).duplicate() as UndeadRisingRule
	rule.cap_base = 7
	var director := _director_with(rule)
	director.step(60)
	assert_eq(director.spawned_ids().size(), 5)
	director.step(120)
	assert_eq(director.spawned_ids().size(), 7, "trimmed to the cap of 7")
	var waves := _rising_of(director).waves
	director.step(180)
	assert_eq(director.spawned_ids().size(), 7)
	assert_eq(_rising_of(director).waves, waves, "a wave trimmed to 0 is skipped")
	assert_eq(_rising_of(director).last_wave, 180, "and its timer restarts")


func _rising_of(director: WorldDirector) -> UndeadRising:
	return director.runners[0] as UndeadRising


func test_seed_candidates_keep_out_of_sight_out_of_r0_and_out_of_footprints() -> void:
	_f.see_around(Vector2i(25, 20), 4)
	var candidates := _rising().seed_candidates()
	assert_true(candidates.size() > 100)
	for c: Vector2i in candidates:
		var d := Dir8.chebyshev(c, _f.hero.cell)
		assert_true(d >= 14 and d <= 30, "%s at %d" % [c, d])
		assert_false(_f.map.is_visible(c), "%s is in view" % c)
		assert_ne(_f.map.ring_of(c), 0)
		assert_false(_f.director.is_reserved(c), "%s is in a footprint" % c)
	assert_false(candidates.has(Vector2i(25, 20)))
	assert_true(_f.director.is_reserved(BossesFixture.STRUCTURE_CELLS[1] + Vector2i(2, 0)), "a structure's disc")
	assert_true(_f.director.is_reserved(BossesFixture.LAIR + Vector2i(0, 7)), "the lair's wall ring")
	assert_false(_f.director.is_reserved(BossesFixture.LAIR + Vector2i(0, 8)))


func test_a_wave_waits_while_morvath_is_engaged() -> void:
	_f.boss_spawn.wake()
	_f.put(_f.hero, Vector2i(52, 25))
	_f.boss().brain.notice_silently(_f.hero.cell)
	assert_true(_f.director.is_suspended())
	_f.director.step(60)
	assert_eq(_undead().size(), 0, "suspended")
	_f.put(_f.hero, Vector2i(30, 20))
	_f.director.step(61)
	assert_true(_undead().size() > 0, "the due wave fires once he is no longer engaged")


func test_shadow_wraiths_join_the_mix_from_stage_three() -> void:
	# BE phase E1: stage 3's period is 45 and its waves 3 (+ 3 graveyards); they were 40 and 4.
	_f.director.set_stage(3)
	_f.director.step(45)
	var kinds: Array[StringName] = []
	for e: Entity in _undead():
		kinds.append(e.template.id)
	assert_eq(kinds.size(), 6, "stage 3's 3 + 3")
	assert_eq(kinds[4], &"enemy.shadow_wraith_be", "c = 4")
	assert_eq(kinds[2], &"enemy.zombie", "c = 2")
	assert_false(_undead()[4].lurking, "the wraith rises unhidden")


func test_from_stage_four_the_nearest_hunt_cap_hunt() -> void:
	# BE phase E1: stage 4's period is 45 (35) and at most 6 hunt at once (16).
	_f.director.set_stage(4)
	for i in 5:
		_f.director.step(45 * (i + 1))
	var undead := _undead()
	var cap := _rising().rule.hunt_cap
	assert_eq(cap, 6)
	assert_true(undead.size() > cap, "%d undead" % undead.size())
	var hunters := _f.director.hunter_ids()
	assert_eq(hunters.size(), cap, "at most the hunt cap hunt")
	for id: int in hunters:
		var e := _f.run.registry.get_entity(id)
		assert_true(e.director_hunter)
		assert_eq(e.leash, -1)
		assert_true(e.brain.noticed, "they noticed the hero silently")
	_f.put(_f.hero, Vector2i(60, 38))
	_f.director.step(234)
	assert_eq(_f.director.hunter_ids(), hunters, "no re-pick within 10 turns")
	_f.director.step(235)
	for e: Entity in _undead():
		var hunting := _f.director.hunter_ids().has(e.id)
		assert_eq(e.director_hunter, hunting)
		if hunting:
			assert_true(Dir8.chebyshev(e.cell, _f.hero.cell) <= 30)
		elif hunters.has(e.id):
			assert_eq(e.home, e.cell, "a released hunter's home is where it stands")
			assert_ne(e.leash, -1)


func test_hunters_outside_the_bubble_take_the_far_step() -> void:
	_f.director.set_stage(4)
	_f.director.step(45)
	var hunters := _f.director.hunter_ids()
	assert_true(hunters.size() > 0)
	var e := _f.run.registry.get_entity(hunters[0])
	_f.put(_f.hero, Vector2i(62, 38))
	_f.director.set_bubble(_f.hero.cell, 24)
	_f.put(e, Vector2i(20, 5))
	var before := Dir8.chebyshev(e.cell, _f.hero.cell)
	_f.director.step(46)
	assert_eq(Dir8.chebyshev(e.cell, _f.hero.cell), before - 1, "one greedy step toward the hero")
	assert_true(_rising().takes_far_step(e, _f.hero.cell), "and far from the hero inside the bubble too")


func test_phase_two_raises_three_hunters_per_standing_graveyard() -> void:
	_f.hit(_f.hero, _f.run.registry.get_entity(_f.structures.ids()[2]), 99999.0)
	var boss := _f.boss()
	_f.hit(_f.hero, boss, boss.stats.hp.maximum() * 0.6)
	assert_eq(BossState.of(boss).phase, 2)
	var raised := _undead()
	assert_eq(raised.size(), 6, "3 beside each of the 2 standing graveyards")
	for e: Entity in raised:
		assert_true(e.director_hunter, "they always join the hunt, even at stage 1")
		assert_eq(e.level, 14)
		var near := false
		for id: int in _f.structures.standing_ids():
			near = near or Dir8.chebyshev(e.cell, _f.structures.cell_of(id)) <= 2
		assert_true(near, "beside a graveyard")


func test_the_boss_death_crumbles_every_director_undead_and_stops_the_director() -> void:
	_f.director.step(60)
	assert_eq(_undead().size(), 5)
	_f.events()
	_f.hit(_f.hero, _f.boss(), 99999.0)
	assert_true(_f.director.ended)
	assert_eq(_f.director.spawned_ids().size(), 0)
	var logs := CombatFixture.log_texts(_f.events())
	var crumbled := 0
	for line: String in logs:
		if line.ends_with("crumbles."):
			crumbled += 1
	assert_eq(crumbled, 5)
	_f.director.step(120)
	assert_eq(_f.director.spawned_ids().size(), 0, "no more waves")


func test_the_same_seed_raises_the_same_waves() -> void:
	_f.director.step(60)
	_f.director.step(120)
	var first: Array[String] = []
	for e: Entity in _undead():
		first.append("%s@%s:%d" % [e.template.id, e.cell, e.level])
	var other := BossesFixture.make()
	other.build_world()
	other.director.step(60)
	other.director.step(120)
	var second: Array[String] = []
	for id: int in other.director.spawned_ids():
		var e := other.run.registry.get_entity(id)
		second.append("%s@%s:%d" % [e.template.id, e.cell, e.level])
	other.dispose()
	assert_eq(second, first)
	var third := BossesFixture.make(777)
	third.build_world()
	third.director.step(60)
	var cells: Array[Vector2i] = []
	for id: int in third.director.spawned_ids():
		cells.append(third.run.registry.get_entity(id).cell)
	third.dispose()
	assert_ne(cells[0], Vector2i.ZERO)
