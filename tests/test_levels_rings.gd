extends TestCase
## BE phase B3 (GDD §6.10 "Ring bands", §10.10 steps 2-5, §11.7): the island's level bands and the creature step's
## helpers. A ring's band and depth come from the WorldConfig; a spawn level is round(lerp(band, depth)) plus a jitter
## of one draw, clamped to the band and the kind's range; a cell draws its kind among the entries its band, ring and R0
## rule allow (one draw, none without candidates); groups draw their size once when it varies and their followers
## stand within 2 of the leader.


func test_ring_bands_come_from_the_world_config() -> void:
	var config := WorldConfig.new()
	assert_eq(RingBands.band_of(config, 0), Vector2i(1, 2))
	assert_eq(RingBands.band_of(config, 2), Vector2i(5, 9))
	assert_eq(RingBands.band_of(config, 3), Vector2i(9, 13))
	assert_eq(RingBands.band_of(config, 4), FloorBands.NONE, "no R4 on Standard")
	assert_eq(RingBands.inner_of(config, 0), 0.0)
	assert_eq(RingBands.inner_of(config, 2), 22.0)
	assert_eq(RingBands.outer_of(config, 2), 34.0)
	assert_eq(RingBands.outer_of(config, 3), config.coast_radius, "the last ring ends at the coast")
	assert_near(RingBands.depth(config, 2, 28.0), 0.5, 0.0001)
	assert_near(RingBands.depth(config, 2, 40.0), 1.0, 0.0001, "clamped")


func test_the_spawn_level_rises_with_depth_and_draws_one_jitter() -> void:
	var config := WorldConfig.new()
	var boar := DB.get_def(&"enemy.wild_boar") as EntityTemplate
	var spearman := DB.get_def(&"enemy.skeleton_spearman") as EntityTemplate
	# GDD §6.10's example: in R2, d 23 gives 5, d 28 gives 7 and d 33 gives 9 before the jitter.
	var cases := {23.0: 5, 28.0: 7, 33.0: 9}
	for distance: float in cases:
		for seed_value in 12:
			var rng := SeededRng.new(seed_value)
			var twin := SeededRng.new(seed_value)
			var jitter := twin.next_int(-1, 2)
			var level := RingBands.spawn_level(rng, config, 2, distance, spearman)
			assert_eq(level, clampi(int(cases[distance]) + jitter, 5, 9), "d %.0f, jitter %d" % [distance, jitter])
			assert_eq(rng.get_state(), twin.get_state(), "exactly one draw")
	for seed_value in 12:
		var level := CreatureSpawns.depth_level(SeededRng.new(seed_value), Vector2i(5, 9), 1.0, boar)
		assert_true(level <= 8, "the Wild Boar's range (1-8) caps it")
	assert_eq(CreatureSpawns.top_level(Vector2i(9, 13), DB.get_def(&"enemy.living_armor") as EntityTemplate), 13,
			"a guardian takes the band's top")
	assert_eq(CreatureSpawns.top_level(Vector2i(9, 13), boar), 8, "within its kind's range")


func test_a_cell_draws_its_kind_among_what_its_ring_and_band_allow() -> void:
	var meadow := load("res://data/creatures/spawns_heartland_meadow.tres") as SpawnTable
	var woods := load("res://data/creatures/spawns_whispering_woods.tres") as SpawnTable
	var r0 := _ids(CreatureSpawns.candidates(meadow, Vector2i(1, 2), 0))
	assert_eq(r0, [&"enemy.wild_boar", &"enemy.stag", &"enemy.coin_goblin"] as Array[StringName],
			"R0: Passive, Timid, Skittish only")
	var r1 := _ids(CreatureSpawns.candidates(meadow, Vector2i(1, 5), 1))
	assert_true(r1.has(&"enemy.giant_rat") and r1.has(&"enemy.rat_king"), "R1 rows join from R1")
	var r1_woods := _ids(CreatureSpawns.candidates(woods, Vector2i(1, 5), 1))
	assert_false(r1_woods.has(&"enemy.ogre_brute"), "the Ogre Brute (R2+, from L6) never appears in R1")
	assert_false(r1_woods.has(&"enemy.shadow_wraith_be"))
	var r3_woods := _ids(CreatureSpawns.candidates(woods, Vector2i(9, 13), 3))
	assert_false(r3_woods.has(&"enemy.wild_boar"), "the Wild Boar (1-8) never reaches R3")
	assert_true(r3_woods.has(&"enemy.ogre_brute"))
	var rng := SeededRng.new(3)
	var twin := SeededRng.new(3)
	var entry := CreatureSpawns.pick(rng, meadow, Vector2i(1, 2), 0)
	assert_not_null(entry)
	twin.next_u32()
	assert_eq(rng.get_state(), twin.get_state(), "one draw")
	var idle := SeededRng.new(3)
	assert_null(CreatureSpawns.pick(idle, meadow, Vector2i(40, 45), 3), "no kind fits")
	assert_eq(idle.get_state(), SeededRng.new(3).get_state(), "and nothing is drawn")


func test_groups_and_followers() -> void:
	var meadow := load("res://data/creatures/spawns_heartland_meadow.tres") as SpawnTable
	var rats := meadow.enemies[3]
	assert_eq(rats.template.id, &"enemy.giant_rat")
	for seed_value in 20:
		var size := CreatureSpawns.group_size(SeededRng.new(seed_value), rats)
		assert_true(size >= 2 and size <= 4, "a pack of 2-4")
	var lone := meadow.enemies[2]
	var rng := SeededRng.new(1)
	assert_eq(CreatureSpawns.group_size(rng, lone), 1)
	assert_eq(rng.get_state(), SeededRng.new(1).get_state(), "a fixed size draws nothing")
	assert_eq(CreatureSpawns.follower_count(SeededRng.new(1), lone), 0, "no follower kind")
	var dfloor := WorldMap.from_text(["#######", "#.....#", "#.....#", "#.....#", "#######"] as Array[String])
	var cells := CreatureSpawns.follower_cells(dfloor, Vector2i(3, 2), 4)
	assert_eq(cells, [Vector2i(4, 2), Vector2i(4, 1), Vector2i(3, 1), Vector2i(2, 1)] as Array[Vector2i],
			"ring 1 in ALL8 order")
	var far := CreatureSpawns.follower_cells(dfloor, Vector2i(1, 1), 8, func(c: Vector2i) -> bool: return c.y != 2)
	for c: Vector2i in far:
		assert_true(Dir8.chebyshev(c, Vector2i(1, 1)) <= 2)
		assert_ne(c.y, 2, "a refused cell is skipped")
	var leader := Entity.new()
	leader.id = 41
	var mate := Entity.new()
	CreatureSpawns.join_group(leader, [mate] as Array[Entity])
	assert_eq(leader.group_id, 41)
	assert_eq(mate.group_id, 41)


# The template ids of [param entries], in order.
func _ids(entries: Array[SpawnEntry]) -> Array[StringName]:
	var out: Array[StringName] = []
	for entry: SpawnEntry in entries:
		out.append(entry.template.id)
	return out
