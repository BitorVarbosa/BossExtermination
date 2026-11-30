extends TestCase
## BE phase B3 (GDD §18.8 "AI A*", §11.5): the AI's windowed paths and the fight behaviours BE adds. A windowed
## search finds the same shortest path as the full one when the window holds it, never leaves its window, reports a
## capped search apart from a proven failure, and reuses its scratch arrays from one window to the next; an island
## creature chases on windowed paths round a wall; the Brute rages at half health, lunges across a cell with Spear
## Reach and bites adjacent; the Rat King stops summoning at four rats.

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null
	super.after_each()


func test_the_window_is_the_mover_target_box_grown_by_eight_and_clipped() -> void:
	var dfloor := WorldMap.new(0, 100, 80)
	assert_eq(Pathfinder.window_for(dfloor, Vector2i(30, 20), Vector2i(40, 25)), Rect2i(22, 12, 27, 22))
	assert_eq(Pathfinder.window_for(dfloor, Vector2i(2, 3), Vector2i(5, 1)), Rect2i(0, 0, 14, 12), "clipped")
	assert_eq(Pathfinder.window_for(null, Vector2i.ZERO, Vector2i.ONE), Rect2i())


func test_a_windowed_search_matches_the_full_one_and_stays_in_its_window() -> void:
	var rows: Array[String] = [
		"########################",
		"#......................#",
		"#.........#............#",
		"#.........#............#",
		"#.........#............#",
		"#.........#............#",
		"#......................#",
		"########################",
	]
	var dfloor := WorldMap.from_text(rows)
	var full: Array[Vector2i] = []
	var windowed: Array[Vector2i] = []
	assert_true(Pathfinder.find_path(dfloor, Vector2i(3, 4), Vector2i(18, 4), Callable(), false, full))
	assert_true(Pathfinder.find_path_window(dfloor, Vector2i(3, 4), Vector2i(18, 4), Callable(), false, windowed))
	assert_eq(windowed, full, "the same path when the window holds it")
	# A window that cuts the way round the wall: the path must stay inside it.
	var narrow := Rect2i(2, 2, 20, 4)
	var inside: Array[Vector2i] = []
	assert_eq(Pathfinder.find_path_in(dfloor, Vector2i(3, 4), Vector2i(18, 4), Callable(), false, inside, narrow, 512),
			Pathfinder.NO_PATH, "no way round the wall inside the window")
	var wide: Array[Vector2i] = []
	assert_eq(Pathfinder.find_path_in(dfloor, Vector2i(3, 4), Vector2i(18, 4), Callable(), false, wide,
			Rect2i(0, 0, 24, 8), 512), Pathfinder.FOUND)
	for c: Vector2i in wide:
		assert_true(Rect2i(0, 0, 24, 8).has_point(c))
	assert_eq(Pathfinder.find_path_in(dfloor, Vector2i(3, 4), Vector2i(18, 4), Callable(), false, wide,
			Rect2i(0, 0, 24, 8), 3), Pathfinder.CAPPED, "the cap stops it")
	assert_eq(Pathfinder.find_path_in(dfloor, Vector2i(3, 4), Vector2i(30, 4), Callable(), false, wide,
			Rect2i(0, 0, 24, 8), 512), Pathfinder.NO_PATH, "a goal off the map")
	# The scratch arrays are reused: a small window after a big one still finds its own path.
	var small: Array[Vector2i] = []
	assert_true(Pathfinder.find_path_window(dfloor, Vector2i(1, 1), Vector2i(3, 1), Callable(), false, small))
	assert_eq(small, [Vector2i(2, 1), Vector2i(3, 1)] as Array[Vector2i])
	var blocked: Array[Vector2i] = []
	var wall_at := func(c: Vector2i) -> bool: return c == Vector2i(2, 1)
	assert_true(Pathfinder.find_path_window(dfloor, Vector2i(1, 1), Vector2i(3, 1), wall_at, false, blocked))
	assert_false(blocked.has(Vector2i(2, 1)), "the dynamic blocker is avoided")


func test_an_island_creature_chases_round_a_wall_on_windowed_paths() -> void:
	var rows: Array[String] = [
		"####################",
		"#..................#",
		"#........#.........#",
		"#........#.........#",
		"#........#.........#",
		"#..................#",
		"####################",
	]
	_fx = RunFixture.make()
	_fx.arena(rows, Vector2i(5, 3))
	var rat := _fx.spawn(&"enemy.giant_rat", Vector2i(12, 3))
	rat.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	var steps := 0
	while not Dir8.is_adjacent(rat.cell, _fx.run.player.cell) and steps < 20:
		var action := rat.brain.decide()
		if action is MoveAction:
			action.execute(_fx.run, rat)
		steps += 1
	assert_true(Dir8.is_adjacent(rat.cell, _fx.run.player.cell), "it got round the wall")
	assert_true(steps <= 9, "on a shortest path (%d steps)" % steps)


func test_the_brute_rages_reaches_and_bites() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(20, 12, Vector2i(3, 5))
	var spear := _fx.spawn(&"enemy.skeleton_spearman", Vector2i(5, 5), {"level": 5})
	spear.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	spear.brain.refresh()
	var reach := spear.brain.decide() as UseSkillAction
	assert_not_null(reach, "two cells away it lunges")
	if reach != null:
		assert_eq(reach.skill.id, &"skill.creature.spear_reach")
	_fx.run.current_floor.occupancy.move(spear, Vector2i(4, 5))
	var thrust := spear.brain.decide() as UseSkillAction
	assert_not_null(thrust)
	if thrust != null:
		assert_eq(thrust.skill.id, &"skill.e.thrust", "adjacent: its basic attack")
	var ogre := _fx.spawn(&"enemy.ogre_brute", Vector2i(2, 6), {"level": 9})
	ogre.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	var swing := ogre.brain.decide() as UseSkillAction
	assert_true(swing != null and swing.skill.id == &"skill.e.slam", "at full health it slams")
	ogre.stats.hp.damage(ogre.stats.hp.maximum() * 0.6)
	var rage := ogre.brain.decide() as UseSkillAction
	assert_true(rage != null and rage.skill.id == &"skill.e.enrage", "at half health it rages")


func test_the_rat_king_stops_summoning_at_four_rats() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(24, 14, Vector2i(3, 6))
	var king := _fx.spawn(&"enemy.rat_king", Vector2i(8, 6), {"level": 5})
	king.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	var summon := king.brain.decide() as UseSkillAction
	assert_true(summon != null and summon.skill.id == &"skill.creature.summon_vermin", "it summons when ready")
	for i in 4:
		_fx.spawn(&"enemy.giant_rat", Vector2i(14 + i, 10), {"summoner_id": king.id})
	assert_eq(king.brain.summons_alive(), 4)
	var next := king.brain.decide() as UseSkillAction
	assert_false(next != null and next.skill.id == &"skill.creature.summon_vermin", "four of its rats live: no more")
	var rat := _fx.of_template(&"enemy.giant_rat")[0]
	assert_true(rat.is_summon)
	assert_eq(rat.rank, Enums.Rank.MINION, "a summon is a Minion")
	assert_eq(rat.level, 5, "at its summoner's level")
	assert_eq(rat.home, rat.cell, "home is where it appears")
