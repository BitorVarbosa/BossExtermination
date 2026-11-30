extends TestCase
## The WorldBuilder (B4; GDD §10.11, §10.12, §18.9): one island built from the fixture's content (WorldFixture) is
## complete and fills the BuiltWorld contract (CONTRACTS.md §9); the same (seed, boss, mode) builds the same island
## and another seed another one; step 0's boss draw is always taken; a failed check rebuilds from step 1 on the `#k`
## streams and attempt 5's failure re-seeds on seed + 1, whose island becomes the run's; missing content is reported,
## never retried; and the shipped content builds when every module's part of it is present.

## The seed the single-island tests build.
const SEED := 12345

var _world: BuiltWorld = null


func after_each() -> void:
	pass


# One cached island of SEED for the contract tests.
func _built() -> BuiltWorld:
	if _world == null:
		_world = WorldBuilder.build(WorldFixture.request(SEED))
	return _world


func test_world_the_island_passes_and_fills_the_contract() -> void:
	var world := _built()
	assert_not_null(world)
	if world == null:
		return
	assert_true(world.valid, "the build passed: %s" % [world.failures])
	assert_eq(world.content_problems, PackedStringArray(), "the fixture lacks nothing")
	assert_eq(world.requested_seed, SEED)
	assert_eq(world.mode, Enums.Mode.STANDARD)
	assert_not_null(world.config)
	assert_not_null(world.boss)
	assert_eq(world.camp_cell, Vector2i(48, 48), "the campfire on the center cell (GDD §10.1)")
	assert_eq(world.hero_start, Vector2i(48, 49), "the hero starts just south of the campfire (GDD §10.9)")
	assert_eq(world.map.width, 96)
	assert_eq(world.map.center, world.camp_cell)
	assert_true(world.boss_id != 0, "the boss stands in its lair")
	var boss := world.registry.get_entity(world.boss_id)
	assert_eq(boss.cell, world.lair_cell)
	assert_true(boss.boss_def == world.boss)
	assert_eq(boss.level, 15, "the boss's Standard level")
	assert_eq(world.map.regions.size(), 12, "R0 + 3 + 4 + 4 regions")
	assert_true(world.map.regions[world.exclusive_region].exclusive)
	assert_eq(world.map.regions[world.exclusive_region].display_name, "The Necropolis")
	assert_eq(world.map.regions[0].display_name, "The Heartland")
	assert_true(world.map.regions[0].discovered, "R0 starts discovered")
	assert_near(world.boss_bearing, world.map.regions[world.exclusive_region].mid_bearing, 0.001)
	assert_ne(world.world_hash, 0)
	assert_true(world.map.ring_of(world.lair_cell) == 3 and world.map.region_index_at(world.lair_cell)
			== world.exclusive_region, "the lair lies in the exclusive region of the outer ring")


func test_world_sites_come_in_step_order_with_their_entities() -> void:
	var world := _built()
	var order: Array[int] = []
	for site: PlacedSite in world.sites:
		if order.is_empty() or order[order.size() - 1] != site.kind:
			order.append(site.kind)
	var expected: Array[int] = [Enums.SiteKind.CAMP, Enums.SiteKind.TRADER, Enums.SiteKind.FOUNTAIN,
			Enums.SiteKind.QUEST_GIVER, Enums.SiteKind.LAIR, Enums.SiteKind.STRUCTURE, Enums.SiteKind.CLUE_SITE,
			Enums.SiteKind.TRADER, Enums.SiteKind.QUEST_GIVER, Enums.SiteKind.QUEST_SITE, Enums.SiteKind.FOUNTAIN,
			Enums.SiteKind.BIG_CHEST, Enums.SiteKind.SHRINE, Enums.SiteKind.CHEST]
	assert_eq(order, expected, "camp (and its members) → lair → structures → clue sites → traders → givers → quest"
			+ " sites → fountains → big chests → shrines, then the loot step's chests")
	for site: PlacedSite in world.sites:
		if site.kind == Enums.SiteKind.LAIR:
			assert_eq(site.entity_id, 0, "the lair has no entity of its own")
			continue
		assert_true(site.entity_id != 0, "%s at %s has its entity" % [Enums.SiteKind.keys()[site.kind], site.cell])
		var e := world.registry.get_entity(site.entity_id)
		if e == null:
			continue
		if site.kind != Enums.SiteKind.SHRINE:
			assert_eq(e.cell, site.cell, "the main entity stands on the site's cell")
	var traders := world.sites_of(Enums.SiteKind.TRADER)
	for i in traders.size():
		assert_eq(traders[i].index, i, "trader i in site order (its trade:<i> streams)")
	assert_eq(traders[0].ring, 0, "trader 0 is the camp's")
	var fountains := world.sites_of(Enums.SiteKind.FOUNTAIN)
	assert_eq(fountains[0].display_name, "Hunter's Spring")
	for i in range(1, fountains.size()):
		var region := world.map.regions[fountains[i].region]
		assert_true(fountains[i].display_name == region.prefix + " Spring" or fountains[i].display_name
				== region.prefix + " Well", "a fountain borrows its region's prefix: %s" % fountains[i].display_name)
	assert_eq(world.structure_ids().size(), 3)
	var camp := world.sites_of(Enums.SiteKind.CAMP)[0]
	assert_eq(camp.member_ids.size(), 3, "the camp's trader, spring and quest giver")
	var fire := world.registry.get_entity(camp.entity_id)
	assert_true(fire.poi_def == WorldFixture.content()["campfire"], "the campfire carries its PoiDef")


func test_world_the_camp_follows_its_layout() -> void:
	var world := _built()
	var map := world.map
	var c := world.camp_cell
	assert_eq(map.terrain_at(c + Vector2i(-3, -3)), Enums.Terrain.ROCK, "a tent")
	assert_eq(map.terrain_at(c + Vector2i(3, -3)), Enums.Terrain.ROCK, "a tent")
	assert_eq(map.terrain_at(c + Vector2i(2, 3)), Enums.Terrain.BUSH, "crates")
	assert_eq(map.terrain_at(c + Vector2i(3, 3)), Enums.Terrain.BUSH, "crates")
	assert_true(map.tile_overrides.has(c + Vector2i(-3, -3)), "the tent draws the camp's look")
	var expect := {Vector2i(-2, -2): Enums.SiteKind.TRADER, Vector2i(2, -2): Enums.SiteKind.FOUNTAIN,
			Vector2i(-2, 2): Enums.SiteKind.QUEST_GIVER}
	for offset: Vector2i in expect:
		var site := world.site_of_entity(_entity_at(world, c + offset))
		assert_not_null(site, "a camp prop at %s" % offset)
		if site != null:
			assert_eq(site.kind, expect[offset])
	for offset: Vector2i in WorldGeometry.disc(5):
		var cell := c + offset
		var t := map.terrain_at(cell)
		assert_true(t == Enums.Terrain.GROUND or map.tile_overrides.has(cell),
				"the camp disc holds no other obstacle: %s" % cell)
	assert_true(map.is_free(world.hero_start), "the hero's start is free")
	assert_eq(world.quest_slots[0].giver_name, "Maren", "Elder Maren's fixed name, no draw")


func test_world_quest_slots_follow_the_fixed_quests() -> void:
	var world := _built()
	var rules: QuestRules = WorldFixture.content()["quest_rules"]
	assert_eq(world.quest_slots.size(), 6)
	var rings: Array[int] = []
	var clues := 0
	var names := {}
	for i in world.quest_slots.size():
		var slot := world.quest_slots[i]
		rings.append(slot.ring)
		assert_true(slot.quest == rules.fixed_quests[i], "slot %d holds its fixed quest (GDD §20.3)" % i)
		assert_true(slot.giver_id != 0, "slot %d has its giver" % i)
		var giver := world.registry.get_entity(slot.giver_id)
		assert_true(giver.poi_def != null and giver.poi_def.npc == slot.quest.giver, "the giver wears the quest's look")
		assert_eq(world.map.ring_of(giver.cell), slot.ring, "slot %d's giver stands in its ring" % i)
		assert_false(slot.giver_name.is_empty())
		var key := "%s/%s" % [slot.quest.giver.id, slot.giver_name]
		assert_false(names.has(key), "names are drawn per look without repeats: %s" % key)
		names[key] = true
		clues += int(slot.quest.is_clue)
	assert_eq(rings, [0, 1, 1, 2, 2, 3] as Array[int])
	assert_eq(clues, 2)
	var scout := world.quest_slots[4]
	assert_ne(scout.site_cell, Vector2i(-1, -1), "The Missing Scout's landmark is reserved")
	assert_true(scout.site_id != 0)
	assert_eq(world.map.ring_of(scout.site_cell), 3, "one ring beyond its R2 giver")
	var giver_cell := world.registry.get_entity(scout.giver_id).cell
	assert_true(WorldGeometry.distance_sq(giver_cell, scout.site_cell) >= 15 * 15, "at least 15 from the giver")
	assert_true(WorldGeometry.angle_between(world.map.bearing_of(scout.site_cell), world.boss_bearing) <= 45.0,
			"within θ_b ± 45°")


func test_world_the_same_seed_builds_the_same_island() -> void:
	var first := WorldBuilder.build(WorldFixture.request(77))
	var second := WorldBuilder.build(WorldFixture.request(77))
	assert_eq(first.world_hash, second.world_hash, "the determinism pin (GDD §10.12)")
	assert_eq(first.map.terrain, second.map.terrain)
	assert_eq(first.registry.count(), second.registry.count())
	var other := WorldBuilder.build(WorldFixture.request(78))
	assert_ne(first.world_hash, other.world_hash, "another seed, another island")
	assert_ne(first.map.terrain, other.map.terrain)


func test_world_step_zero_always_draws_the_boss() -> void:
	var req := WorldFixture.request(5)
	var other := BossDef.new()
	req.boss_pool.assign([other, req.boss])
	var chosen := req.boss
	var rng := SeedService.new(5).stream(WorldBuildState.STREAM_BOSS)
	var picked := WorldBuilder.pick_boss(req, rng)
	assert_true(picked == chosen, "a chosen boss stays")
	var expected_rng := SeedService.new(5).stream(WorldBuildState.STREAM_BOSS)
	expected_rng.next_u32()
	assert_eq(rng.get_state(), expected_rng.get_state(), "draw 1 is taken even for a chosen boss")
	req.boss = null
	var random_rng := SeedService.new(5).stream(WorldBuildState.STREAM_BOSS)
	var draw := SeedService.new(5).stream(WorldBuildState.STREAM_BOSS).next_int(0, 2)
	assert_true(WorldBuilder.pick_boss(req, random_rng) == req.boss_pool[draw], "Random takes draw 1's boss")


func test_world_a_failed_check_retries_on_the_suffixed_streams() -> void:
	var req := WorldFixture.request(SEED)
	req.validation_hook = func(state: WorldBuildState) -> PackedStringArray:
		return PackedStringArray(["forced"]) if state.attempt < 3 else PackedStringArray()
	var world := WorldBuilder.build(req)
	assert_true(world.valid)
	assert_true(world.attempt >= 3, "attempts 1 and 2 failed (forced), a later one passed: %d" % world.attempt)
	assert_eq(world.run_seed, SEED, "no re-seed")
	assert_eq(world.failures.size(), world.attempt - 1, "one failure list per failed attempt")
	assert_true(world.failures[0].has("forced") and world.failures[1].has("forced"))
	assert_ne(world.world_hash, _built().world_hash, "attempt k draws on terrain#k, regions#k...")
	# The streams of attempt k are the `#k` names; the boss stays (step 0 is not repeated).
	var named := WorldBuildState.new(req, req.boss, SEED, 3)
	assert_eq(named.stream_name(WorldBuildState.STREAM_TERRAIN), "terrain#3")
	assert_eq(named.stream_name(WorldBuildState.STREAM_SITES), "sites#3")
	assert_eq(WorldBuildState.new(req, req.boss, SEED, 1).stream_name(WorldBuildState.STREAM_SITES), "sites")
	assert_true(world.boss == req.boss)
	# The passing attempt alone (no hook) on its streams builds the same island.
	var again := WorldFixture.request(SEED)
	var direct := WorldBuildState.new(again, again.boss, SEED, world.attempt)
	direct.boss_rng = SeedService.new(SEED).stream(WorldBuildState.STREAM_BOSS)
	direct.boss_rng.next_u32()
	assert_true(WorldBuilder.run_steps(direct), "attempt %d runs: %s" % [world.attempt, direct.failures])
	assert_eq(direct.map.terrain, world.map.terrain, "the retry is attempt k on the #k streams")
	assert_eq(direct.registry.count(), world.registry.count())
	direct.discard()


func test_world_attempt_five_failing_reseeds_on_the_next_seed() -> void:
	var req := WorldFixture.request(SEED)
	req.validation_hook = func(state: WorldBuildState) -> PackedStringArray:
		return PackedStringArray(["forced"]) if state.run_seed == SEED else PackedStringArray()
	var world := WorldBuilder.build(req)
	assert_true(world.valid)
	assert_eq(world.run_seed, SEED + 1, "the build re-seeded with seed + 1 (GDD §10.12)")
	assert_eq(world.requested_seed, SEED)
	assert_eq(world.reseeds, 1)
	assert_eq(world.attempt, 1, "the new seed passes on its first attempt")
	assert_eq(world.failures.size(), 5, "the five attempts of the old seed")
	var direct := WorldBuilder.build(WorldFixture.request(SEED + 1))
	assert_eq(world.world_hash, direct.world_hash, "typing the new seed rebuilds the same island")


func test_world_the_reseed_wraps_at_two_to_the_thirty_two() -> void:
	var last := 0xFFFFFFFF
	var req := WorldFixture.request(last)
	req.max_reseeds = 1
	req.validation_hook = func(state: WorldBuildState) -> PackedStringArray:
		return PackedStringArray(["forced"]) if state.run_seed == last else PackedStringArray()
	var world := WorldBuilder.build(req)
	assert_eq(world.run_seed, 0, "seed + 1 mod 2^32")


func test_world_broken_content_ends_invalid_after_the_reseeds() -> void:
	var req := WorldFixture.request(SEED)
	req.max_reseeds = 1
	req.validation_hook = func(_state: WorldBuildState) -> PackedStringArray:
		return PackedStringArray(["never"])
	var world := WorldBuilder.build(req)
	assert_not_null(world)
	assert_false(world.valid, "every re-seed failed")
	assert_eq(world.failures.size(), 10, "five attempts on each of two seeds")


func test_world_missing_content_is_reported_not_retried() -> void:
	var req := WorldFixture.request(SEED)
	req.trader_poi = null
	req.big_chest_guard = null
	var world := WorldBuilder.build(req)
	assert_true(world.valid, "the island still passes: %s" % [world.failures])
	assert_eq(world.attempt, _built().attempt, "missing content never adds a retry")
	assert_eq(world.run_seed, _built().run_seed)
	assert_true(world.content_problems.size() >= 4, "the 4 traders' props: %s" % [world.content_problems])
	for site: PlacedSite in world.sites_of(Enums.SiteKind.TRADER):
		assert_eq(site.entity_id, 0, "a trader site without its PoiDef stays empty")


func test_world_a_missing_config_is_a_programmer_error() -> void:
	expect_errors(1)
	assert_null(WorldBuilder.build(WorldBuildRequest.new()))


func test_world_the_shipped_content_builds_when_it_is_all_there() -> void:
	var boss := DB.hunt_boss(&"boss.morvath")
	var req := WorldBuildRequest.standard(DB.get_def, DB.config, boss, Enums.Mode.STANDARD, SEED)
	var missing: Array[String] = []
	if boss == null:
		missing.append("boss.morvath")
	for pair: Array in [["poi.trader", req.trader_poi], ["poi.fountain", req.fountain_poi],
			["poi.campfire", req.campfire_poi], ["quest.rules", req.quest_rules],
			["enemy.living_armor", req.shrine_guardian], ["enemy.ogre_brute", req.big_chest_guard]]:
		if pair[1] == null:
			missing.append(pair[0])
	assert_not_null(req.config, "world.standard")
	assert_eq(req.biomes.size(), 2, "M3a's two shared biomes (Stonebarrow Highlands is M3b)")
	assert_not_null(req.camp_piece)
	assert_not_null(req.shrine_piece)
	assert_not_null(req.chest_template)
	assert_not_null(req.big_chest_template)
	if not missing.is_empty():
		print("    note: the shipped-content build waits for %s (other modules of the wave)" % ", ".join(missing))
		return
	if req.quest_rules.fixed_quests.is_empty():
		print("    note: the shipped-content build waits for quest.rules's fixed quests (B5)")
		return
	# One re-seed at most: a broken piece of content must fail fast, not spend 250 builds.
	req.max_reseeds = 1
	var world := WorldBuilder.build(req)
	assert_true(world.valid, "the shipped content builds: %s" % [world.failures])
	assert_eq(world.reseeds, 0, "no re-seed")
	assert_true(world.boss_id != 0)
	print("    shipped content: seed %d, attempt %d, %d entities, problems %s" % [world.run_seed, world.attempt,
			world.registry.count(), world.content_problems])


func _entity_at(world: BuiltWorld, cell: Vector2i) -> int:
	var blocker := world.map.occupancy.blocker_at(cell)
	return blocker.id if blocker != null else 0
