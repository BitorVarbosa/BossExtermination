extends TestCase
## FloorBuilder and Spawner (ARCHITECTURE §7.9; dungeon_ai spec §3.1, §3.6, §3.9, §3.10; DECISIONS G17, G29-G31, README
## B14, H7, H8): the shipped content's floors against the spec's golden facts, determinism and golden checksums, the
## biome streams, the goal room, the exit and stash, the spawn invariants over many seeds, the loot stream, and the
## documented draw order on synthetic floors. Entities come from the entities module's real EntityFactory (spawn order
## = registration order), so every invariant holds for the entities the game builds.

# Two rooms joined by a 2-cell corridor: room 0 (1, 1, 4, 4) holds the spawn, room 1 is (7, 3, 2, 3).
const TWO_ROOMS: Array[String] = [
	"##########",
	"#....#####",
	"#....#####",
	"#........#",
	"#....##..#",
	"#######..#",
	"##########",
]
const TWO_ROOMS_RECTS: Array[Rect2i] = [Rect2i(1, 1, 4, 4), Rect2i(7, 3, 2, 3)]

# md5 of _floor_text() (terrain, biomes, landmarks and every spawn with its loot), pinned from this implementation once
# the spec facts below held: any change to the builder, the spawner, their draws, the shipped content or the floor
# rules they ask (DungeonFloor.is_corridor and room_at) shows up here. Re-pinned 2026-10-29 for the Guild's bows
# (DECISIONS GU27): the chest pool grew from 33 to 36 items and the hoard's by two, so all five floors' chests roll
# other loot; the terrain, biomes, landmarks and spawns are unchanged. Re-pinned 2026-10-29 for the Market (DECISIONS
# MK3): each loot roll draws a rarity, then an item of it (two draws on the loot:<f> stream, which nothing else
# reads), so only the chests' and the hoard's loot changed.
# Re-pinned 2026-10-31 for the content update's pools (milestone 16 step 4, DECISIONS CU17, CU27, CU61): the chest
# pool grew from 36 to every base of the tables but the legendaries and the hoard's to every Uncommon and better one,
# and the hoard rolls its own weights (Legendary 1), so only the chests' and the hoard's loot changed: with the four
# pool and weight files of the code before put back, the new code printed every old pin, and test_terrain_prints.gd
# holds.
# Re-pinned 2026-11-01 for the content update's tables (milestone 16 step 6, DECISIONS CU5 to CU7, CU10, CU27, CU67):
# the biomes' tables hold every kind of their families with the tier shares' weights, the dungeon's cap (10 + 30 a
# floor) bites and an immobile kind never stands on a chokepoint, so the spawns (and the loot of what they guard)
# changed; test_terrain_prints.gd holds, so the terrain did not move.
# Re-pinned 2026-11-02 for the content update's biomes and dressing (milestone 16 step 7, DECISIONS CU27, CU30, CU31,
# CU68, CU69): the run config's lists hold 17 default biomes and 9 room biomes, so the biome stream picks others (seed
# 12345: the Marble Halls; 20261022: the Elven Halls, a room of the Slime Pits on floor 1) and their tables spawn; the
# decoration props come last on dressing:<f> and the print leaves them out (CU31). With the two run configs and the
# port's three biomes of the code before put back, the new code printed every old pin; test_terrain_prints.gd holds.
# Re-pinned 2026-11-03 for the content update's balance pass (milestone 16 step 8, DECISIONS CU27, CU73): the Elven
# Halls' table takes the spriggans (20261022's two floors) and the Demonic Plant, now 41 XP, no longer fits floor 1's
# cap of 40, so a fungi biome's floor 1 picks over other entries (4242: the Verdant Grove); with the twelve tuned data
# files of the code before put back, the new code printed every old pin, and test_terrain_prints.gd holds.
# Re-pinned 2026-11-04 for milestone 17 step 4 (DECISIONS AT25, AT26, AT24, CU27; the user's request): the shipped
# dungeon run builds 40 x 40 floors of depth 5 with twice the enemies and chests and 30 % more health a floor, so every
# golden floor's terrain and spawns moved (the spec tests above build on DungeonAiWorld.port_config, the port's
# floors, and still match). With the data of the code before put back, the new code printed every old pin.
# Re-pinned 2026-11-08 for milestone 22's ladder (step 2, DECISIONS LV7 to LV9, LV33, LV34, CU27): the shipped dungeon
# run builds the daily ladder (these runs have no selection, so the daily's bands: floor 1 levels 1 to 5, floor 2 7
# to 11), each floor draws its own biome among those covering its band on generation:<f> after the layout, its picks
# weigh the ranks and each spawn draws its level on spawn:<f>, and the shrines' guardians take the band's top + 2;
# so every golden floor's biomes and spawns moved (the spec tests above build on DungeonAiWorld.port_config, kept on
# the port's two floors, no bands and CU5's caps, and still match). With develop's code and data before the step
# (40c63924, a scratch export) every pinned test printed its old pin.
# Re-pinned 2026-11-09 for milestone 22's spells (step 5, DECISIONS LV23, LV33, LV34, CU17, CU27): the ten manuals join the
# chests' pool (appended), so each chest's loot pick on loot:<f> lands on another item; the terrain, the biomes and the
# spawns did not move. With develop's code and data before the step (72571eaa, a scratch export) every pinned test
# printed its old pin.
const GOLDEN_FLOORS: Dictionary = {
	"12345:0": "68595810025dcfbfb9cc1075c737126c",
	"12345:1": "d11fd97975fd0fb6173ddc99fcecbb4b",
	"20261022:0": "e10a2a13806c32ba592b0d5b8b4ce5ed",
	"20261022:1": "038fbf048fb4eb7d7d1928c9b973f1af",
	"4242:0": "0e88cdcadb68cf184b263e6735b7ac38",
}


func test_terrain_rooms_spawn_and_exit_come_from_the_generator() -> void:
	for f in 2:
		var run := DungeonAiWorld.make_build_run(12345)
		var dfloor := FloorBuilder.build(run, f)
		var raw := BspGenerator.generate(run.config.generator,
				SeedService.new(12345).floor_stream(SeedService.GENERATION, f), f, 2)
		assert_eq(dfloor.index, f)
		assert_eq(dfloor.width, raw.width)
		assert_eq(dfloor.height, raw.height)
		for i in raw.cells.size():
			if (dfloor.terrain[i] == DungeonFloor.TERRAIN_FLOOR) != (raw.cells[i] == RawMap.FLOOR):
				fail("floor %d: terrain differs from the generator at cell %d" % [f, i])
				break
		assert_eq(dfloor.rooms, raw.rooms, "rooms")
		assert_eq(dfloor.spawn, raw.spawn, "spawn")
		assert_eq(dfloor.exit, raw.exit, "exit")
		DungeonAiWorld.teardown(run)


func test_seed_12345_matches_the_spec() -> void:
	# dungeon_ai spec §4.13: default biome mire (room 2's override is mire too: no visible change), the shrine of
	# room 5 at origin (13, 17) with its Ogre guard north of the chest (T2), 4 loose enemies.
	# Re-pinned 2026-11-02 for the content update's biomes (milestone 16 step 7, DECISIONS CU27, CU68, CU69): the run
	# config lists 17 default biomes and 9 room biomes, so the same draws pick the Marble Halls and a room override; the
	# cells, the shrine, the guard, the counts and the landmarks are the spec's.
	var run := DungeonAiWorld.make_build_run(12345, DungeonAiWorld.port_config())
	var f0 := FloorBuilder.build(run, 0)
	assert_eq(f0.biomes.size(), 2)
	assert_eq(f0.biomes[0].id, &"biome.temple")
	assert_eq(_count_index(f0, 0), 707, "every cell but the override's on the default biome")
	assert_eq(_template_at(f0, Vector2i(13, 17)), &"prop.chest")
	assert_eq(_template_at(f0, Vector2i(12, 17)), &"prop.pillar")
	assert_eq(_template_at(f0, Vector2i(14, 17)), &"prop.pillar")
	assert_eq(_template_at(f0, Vector2i(13, 16)), &"enemy.ogre2")
	assert_eq(_enemies(run).size() - _shrines(run), 4, "loose enemies")
	assert_true(f0.has_stairs)
	assert_eq(f0.stairs, Vector2i(21, 22), "stairs: room 8 is the farthest from the spawn")
	assert_eq(_template_at(f0, Vector2i(21, 22)), &"prop.stairs")
	assert_false(f0.has_hoard)
	assert_eq(_template_at(f0, Vector2i(4, 4)), &"prop.exit")
	assert_eq(_template_at(f0, Vector2i(4, 3)), &"prop.stash", "north-east of the spawn")
	DungeonAiWorld.teardown(run)
	# Floor 1 (final): the shrine of room 6 at (23, 5), 5 loose enemies, the hoard in room 8, no stairs, no stash.
	run = DungeonAiWorld.make_build_run(12345, DungeonAiWorld.port_config())
	var f1 := FloorBuilder.build(run, 1)
	assert_eq(f1.biomes[0].id, &"biome.temple")
	assert_eq(_template_at(f1, Vector2i(23, 5)), &"prop.chest")
	assert_eq(_template_at(f1, Vector2i(23, 4)), &"enemy.ogre2")
	assert_eq(_enemies(run).size() - _shrines(run), 5, "loose enemies")
	assert_false(f1.has_stairs)
	assert_true(f1.has_hoard)
	assert_eq(f1.hoard_cell, Vector2i(25, 20))
	var hoard := _entity_at(f1, Vector2i(25, 20))
	assert_eq(hoard.template.id, &"prop.hoard")
	assert_eq(hoard.loot.size(), 2, "the hoard rolls two items")
	assert_eq(_template_at(f1, Vector2i(8, 6)), &"prop.exit", "an exit door on the final floor too (G30)")
	assert_eq(_count_template(run, &"prop.stash"), 0, "the stash chest is on floor 0 only")
	DungeonAiWorld.teardown(run)


func test_daily_20261022_matches_the_spec() -> void:
	# The cells differ from Unity's (no enemy in room 0), but the template sequence of the loose enemies is Unity's:
	# their picks sit at the same stream positions (dungeon_ai spec §4.13).
	var run := DungeonAiWorld.make_build_run(20261022, DungeonAiWorld.port_config())
	var f0 := FloorBuilder.build(run, 0)
	assert_eq(f0.biomes.size(), 1)
	# Re-pinned for the content update's tables (milestone 16 step 6, DECISIONS CU5, CU7, CU27): the Ruins hold every
	# kind of their families, weighed by tier, capped at 40 on floor 1. Re-pinned 2026-11-02 for its biomes (step 7,
	# DECISIONS CU27, CU68, CU69): the same biome draw picks the Elven Halls among 17, and their table spawns elves.
	# Re-pinned 2026-11-03 for the balance pass (step 8, DECISIONS CU27, CU73): the Elven Halls' table takes the
	# spriggans, so their kinds join the elves.
	assert_eq(f0.biomes[0].id, &"biome.elf")
	assert_eq(_enemy_ids(run), [&"enemy.mage2", &"enemy.spriggan_enchanter", &"enemy.deep_elf_soldier", &"enemy.mage2",
			&"enemy.spriggan", &"enemy.deep_elf_knight"] as Array[StringName])
	DungeonAiWorld.teardown(run)
	run = DungeonAiWorld.make_build_run(20261022, DungeonAiWorld.port_config())
	var f1 := FloorBuilder.build(run, 1)
	assert_eq(f1.biomes.size(), 2, "room 2 overrides the default")
	assert_eq(f1.biomes[1].id, &"biome.slime", "the room draw picks the Slime Pits among 9 room biomes")
	var stamp := f1.rooms[2].grow(1)
	for y in f1.height:
		for x in f1.width:
			var c := Vector2i(x, y)
			assert_eq(f1.biome_index[f1.cell_index(c)], 1 if stamp.has_point(c) else 0, "biome of %s" % c)
	assert_eq(_enemy_ids(run), [&"enemy.ogre2", &"enemy.elf_scout", &"enemy.deep_elf_demonologist",
			&"enemy.spriggan_berserker", &"enemy.elf_scout", &"enemy.spriggan_enchanter", &"enemy.conjurer",
			&"enemy.spriggan_enchanter"]
			as Array[StringName],
			"the guard, then 7")
	DungeonAiWorld.teardown(run)


func test_same_seed_builds_the_same_floor() -> void:
	for run_seed in [3, 12345, -99]:
		for f in 2:
			var a := DungeonAiWorld.make_build_run(run_seed)
			var b := DungeonAiWorld.make_build_run(run_seed)
			var text_a := _floor_text(a, FloorBuilder.build(a, f))
			var text_b := _floor_text(b, FloorBuilder.build(b, f))
			assert_eq(text_a, text_b, "seed %d floor %d" % [run_seed, f])
			DungeonAiWorld.teardown(a)
			DungeonAiWorld.teardown(b)


func test_golden_floor_checksums() -> void:
	for key: String in GOLDEN_FLOORS:
		var parts := key.split(":")
		var run := DungeonAiWorld.make_build_run(int(parts[0]))
		var digest := _floor_text(run, FloorBuilder.build(run, int(parts[1]))).md5_text()
		assert_eq(digest, GOLDEN_FLOORS[key], "floor %s" % key)
		DungeonAiWorld.teardown(run)


func test_default_biome_is_one_pick_on_the_biome_stream_shared_by_every_floor() -> void:
	# Milestone 22 step 2 (DECISIONS LV9): a type without bands (the port's) keeps one pick on "biome" for every floor.
	var config := DungeonAiWorld.port_config()
	var seen := {}
	for run_seed in range(1, 61):
		var expected := Weighted.pick_entry(SeedService.new(run_seed).stream(SeedService.BIOME), config.biomes) as BiomeEntry
		for f in 2:
			var run := DungeonAiWorld.make_build_run(run_seed, config)
			var dfloor := FloorBuilder.build(run, f)
			assert_eq(dfloor.biomes[0], expected.biome, "seed %d floor %d" % [run_seed, f])
			seen[expected.biome.id] = true
			DungeonAiWorld.teardown(run)
	assert_eq(seen.size(), config.biomes.size(), "every biome of the run config shows up")


func test_with_bands_each_floor_draws_its_biome_on_its_generation_stream() -> void:
	# Milestone 22 step 2 (DECISIONS LV9, LV33): on the ladder each floor draws its own biome among those covering its
	# band, on generation:<f> right after the layout's draws.
	var config: DungeonRunConfig = DB.config.default_run
	var seen := {}
	for run_seed in range(1, 31):
		for f in 3:
			var run := DungeonAiWorld.make_build_run(run_seed)
			var band := run.band(f)
			var rng := SeedService.new(run_seed).floor_stream(SeedService.GENERATION, f)
			BspGenerator.generate(config.generator, rng, f, run.floor_count())
			var expected := Weighted.pick_entry(rng, FloorBands.covering(BiomeEntry.fitting(config.biomes, f + 1),
					band)) as BiomeEntry
			var dfloor := FloorBuilder.build(run, f)
			assert_eq(dfloor.biomes[0], expected.biome, "seed %d floor %d" % [run_seed, f])
			assert_true(FloorBands.covers(dfloor.biomes[0].spawn_table, band))
			seen[expected.biome.id] = true
			DungeonAiWorld.teardown(run)
	assert_true(seen.size() > 8, "the floors draw many biomes (%d)" % seen.size())


func test_room_overrides_follow_their_room_streams() -> void:
	var config: DungeonRunConfig = DB.config.default_run
	var stamped_rooms := 0
	for run_seed in range(1, 61):
		for f in 2:
			var run := DungeonAiWorld.make_build_run(run_seed)
			var dfloor := FloorBuilder.build(run, f)
			# The documented rule, recomputed: room i >= 1, chance then pick on biome.f<f>.r<i>, rect + border.
			var expected := PackedInt32Array()
			expected.resize(dfloor.width * dfloor.height)
			var biomes: Array[BiomeDef] = [dfloor.biomes[0]]
			for i in range(1, dfloor.rooms.size()):
				var rng := SeedService.new(run_seed).room_biome_stream(f, i)
				if rng.next_float() >= config.room_biome_chance:
					continue
				var entry := Weighted.pick_entry(rng, config.room_biomes) as BiomeEntry
				stamped_rooms += 1
				if not biomes.has(entry.biome):
					biomes.append(entry.biome)
				var stamp := dfloor.rooms[i].grow(1)
				for y in range(stamp.position.y, stamp.end.y):
					for x in range(stamp.position.x, stamp.end.x):
						expected[y * dfloor.width + x] = biomes.find(entry.biome)
			assert_eq(dfloor.biomes, biomes, "seed %d floor %d biomes" % [run_seed, f])
			assert_eq(dfloor.biome_index, expected, "seed %d floor %d stamps" % [run_seed, f])
			DungeonAiWorld.teardown(run)
	assert_true(stamped_rooms > 20, "overrides happen (%d)" % stamped_rooms)


func test_the_goal_room_is_the_farthest_from_the_spawn() -> void:
	for run_seed in range(1, 81):
		# Milestone 22 step 2 (DECISIONS LV7): the first floor and the ladder's last (floor 6), which holds the hoard.
		for f: int in [0, DB.config.default_run.floor_count - 1]:
			var run := DungeonAiWorld.make_build_run(run_seed)
			var dfloor := FloorBuilder.build(run, f)
			var steps := _steps_from(dfloor, dfloor.spawn)
			var best := -1
			var best_room := -1
			for i in range(1, dfloor.rooms.size()):
				var d: int = steps.get(RawMap.room_center(dfloor.rooms[i]), -1)
				if d > best:
					best = d
					best_room = i
			var goal := RawMap.room_center(dfloor.rooms[best_room])
			var where := "seed %d floor %d" % [run_seed, f]
			assert_true(best_room >= 1, "%s: the goal is never the entrance room" % where)
			assert_eq(FloorBuilder.goal_cell(dfloor), goal, where)
			if f == 0:
				assert_true(dfloor.has_stairs and dfloor.stairs == goal, "%s: stairs in the farthest room" % where)
				assert_false(dfloor.has_hoard, where)
				assert_eq(_template_at(dfloor, goal), &"prop.stairs", where)
			else:
				assert_false(dfloor.has_stairs, "%s: no stairs on the final floor" % where)
				assert_true(dfloor.has_hoard and dfloor.hoard_cell == goal, "%s: hoard in the farthest room" % where)
				var hoard := _entity_at(dfloor, goal)
				assert_eq(hoard.template.id, &"prop.hoard", where)
				assert_eq(hoard.loot.size(), 2, where)
			assert_eq(_count_template(run, &"prop.stairs"), 1 if f == 0 else 0, where)
			assert_eq(_count_template(run, &"prop.hoard"), 0 if f == 0 else 1, where)
			DungeonAiWorld.teardown(run)


func test_exit_door_and_stash_chest_beside_the_spawn() -> void:
	for run_seed in range(1, 61):
		for f in 2:
			var run := DungeonAiWorld.make_build_run(run_seed)
			var dfloor := FloorBuilder.build(run, f)
			var where := "seed %d floor %d" % [run_seed, f]
			assert_eq(dfloor.exit, dfloor.spawn + Dir8.E, where)
			assert_eq(_template_at(dfloor, dfloor.exit), &"prop.exit", "%s: exit door on every floor" % where)
			assert_eq(_count_template(run, &"prop.exit"), 1, where)
			var stashes := _of_template(run, &"prop.stash")
			if f == 0:
				assert_eq(stashes.size(), 1, where)
				assert_eq(stashes[0].cell, dfloor.spawn + Dir8.NE, "%s: the first free neighbour" % where)
			else:
				assert_eq(stashes.size(), 0, where)
			assert_true(dfloor.occupancy.at(dfloor.spawn).is_empty(), "%s: the spawn is left for the player" % where)
			DungeonAiWorld.teardown(run)


func test_spawn_invariants_over_many_seeds() -> void:
	var table: SpawnTable = DB.config.default_run.biomes[0].biome.spawn_table
	var chests_in_rooms := 0
	for run_seed in range(1, 151):
		for f in 2:
			var run := DungeonAiWorld.make_build_run(run_seed, DungeonAiWorld.port_config())
			var dfloor := FloorBuilder.build(run, f)
			var where := "seed %d floor %d" % [run_seed, f]
			var blockers := {}
			for e: Entity in DungeonAiWorld.spawned(run):
				var id := e.template.id
				# DECISIONS CH6: a champion room's door stands in its wall until it opens.
				if e.champion == null:
					assert_true(dfloor.is_walkable(e.cell), "%s: %s on walkable terrain" % [where, id])
				if e.blocks_cell():
					assert_false(blockers.has(e.cell), "%s: one blocker per cell at %s" % [where, e.cell])
					blockers[e.cell] = true
				if e.interact == Enums.InteractKind.CHEST or e.interact == Enums.InteractKind.STASH:
					assert_true(_reachable(dfloor, e.cell), "%s: the %s on %s can be opened" % [where, id, e.cell])
				if id == &"prop.exit" or id == &"prop.stash":
					continue
				assert_true(Dir8.chebyshev(e.cell, dfloor.spawn) > 1, "%s: %s next to the spawn" % [where, id])
				assert_ne(e.cell, dfloor.exit, where)
				if id == &"prop.stairs" or id == &"prop.hoard":
					continue
				if dfloor.has_stairs:
					assert_ne(e.cell, dfloor.stairs, "%s: %s on the stairs" % [where, id])
				if dfloor.has_hoard:
					assert_ne(e.cell, dfloor.hoard_cell, "%s: %s on the hoard cell" % [where, id])
				if e.template.kind != null and e.template.kind.kind_tag == &"enemy":
					assert_ne(dfloor.room_at(e.cell), 0, "%s: no enemy in the entrance room (H7)" % where)
				if id == &"prop.chest":
					assert_false(dfloor.is_corridor(e.cell), "%s: no chest in a corridor (H8)" % where)
					assert_eq(e.loot.size(), 1, "%s: a chest rolls its loot at spawn" % where)
					chests_in_rooms += 1
				if id == &"prop.pillar":
					var room := dfloor.room_at(e.cell)
					assert_true(room >= 1, "%s: no structure in the entrance room" % where)
					var interior := dfloor.rooms[room].grow(-1)
					assert_true(interior.has_point(e.cell), "%s: structures stay inside the inset interior" % where)
			assert_true(_props_leave_the_floor_connected(dfloor), "%s: props never wall off a part of the floor" % where)
			var loose := _enemies(run).size() - _shrines(run)
			assert_true(loose >= table.min_enemies and loose <= table.max_enemies, "%s: %d loose enemies" % [where, loose])
			DungeonAiWorld.teardown(run)
	assert_true(chests_in_rooms >= 300, "chests checked (%d)" % chests_in_rooms)


func test_a_dungeon_run_has_twice_the_rooms_and_the_enemies_and_tougher_deeper_floors() -> void:
	# Milestone 17 step 4 (DECISIONS AT25, AT26; the user's request): the shipped run builds 40 x 40 floors of depth 5
	# (twice the port's rooms), its spawn_scale doubles both ends of a floor's enemy count, and a floor after the
	# first can give its enemies more health a floor (AT25: 0 in the shipped run since the slower level curve, AT27;
	# checked here on a copy at 30 %).
	var config: DungeonRunConfig = DB.config.default_run
	assert_eq([config.generator.width, config.generator.height, config.generator.max_depth], [40, 40, 5])
	# Milestone 22 step 2 (DECISIONS LV7, CU5 and AT25 as amended): the threat cap retired with the bands (-1: none).
	assert_eq([config.spawn_scale, config.hp_percent_per_floor, config.threat_cap(1)], [2, 0, -1])
	var table: SpawnTable = config.biomes[0].biome.spawn_table
	var rooms := [0, 0]
	var loose_most := 0
	for run_seed in range(1, 31):
		var shipped := DungeonAiWorld.make_build_run(run_seed)
		var big := FloorBuilder.build(shipped, 0)
		rooms[0] += big.rooms.size()
		loose_most = maxi(loose_most, _enemies(shipped).size() - _shrines(shipped))
		var port := DungeonAiWorld.make_build_run(run_seed, DungeonAiWorld.port_config())
		rooms[1] += FloorBuilder.build(port, 0).rooms.size()
		DungeonAiWorld.teardown(shipped)
		DungeonAiWorld.teardown(port)
	assert_true(rooms[0] >= 2 * rooms[1] - 30, "about twice the rooms: %s" % str(rooms))
	assert_true(loose_most > table.max_enemies and loose_most <= 2 * table.max_enemies,
			"up to twice the table's enemies: %d" % loose_most)
	var bonus := config.duplicate() as DungeonRunConfig
	bonus.hp_percent_per_floor = 30
	# The knob works only off the ladder (a band retires it): this copy has no bands.
	bonus.floor_bands = [] as Array[Vector2i]
	var deeper := DungeonAiWorld.make_build_run(7, bonus)
	FloorBuilder.build(deeper, 1)
	var checked := 0
	for e: Entity in _enemies(deeper):
		if e.is_summon or e.template.stat_block == null:
			continue
		# DECISIONS LV1, LV2 (milestone 22 step 1): the bonus lands on its level's budget.
		var base := float(MonsterLevels.health_at(e.template, e.level, DB.config))
		assert_near(e.stats.hp.maximum(), base * 1.3, 0.001, "%s on floor 2: +30 %%" % e.template.id)
		checked += 1
	assert_true(checked > 0, "floor 2 has enemies")
	DungeonAiWorld.teardown(deeper)


func test_chest_loot_rolls_on_the_loot_stream_in_spawn_order() -> void:
	for run_seed in [5, 12345, 20261022]:
		for f in 2:
			var run := DungeonAiWorld.make_build_run(run_seed)
			FloorBuilder.build(run, f)
			var rng := SeedService.new(run_seed).floor_stream(SeedService.LOOT, f)
			var weights := Spawner.loot_weights(run)
			assert_false(weights.is_empty(), "DECISIONS MK3: chests roll by rarity")
			var rolled := 0
			for e: Entity in DungeonAiWorld.spawned(run):
				var pool := e.template.loot_pool
				var expected: Array[StringName] = []
				for _roll in (e.template.loot_rolls if not pool.is_empty() else 0):
					expected.append(RarityPick.pick(rng, pool, weights).id)
				var got: Array[StringName] = []
				for stack: ItemStack in e.loot:
					got.append(stack.def.id)
					assert_eq(stack.count, 1)
				assert_eq(got, expected, "seed %d floor %d %s" % [run_seed, f, e.template.id])
				rolled += expected.size()
			assert_true(rolled >= 1, "something was rolled")
			DungeonAiWorld.teardown(run)


func test_spawner_draw_order_on_a_synthetic_floor() -> void:
	# Room 0 holds the spawn; a corridor joins room 1 (2 cells wide). No structures: count, then (cell, pick) per enemy,
	# then a cell per chest, which skips the corridor and its two mouths, and after each chest the cells it spoiled
	# (spawner.gd's class description). Real chests never move, so two of them side by side across room 1 would cut its
	# far end off: seed 17 drew exactly that pair before the spoiled cells were dropped.
	var a := _template(&"test.a", true)
	var b := _template(&"test.b", true)
	var chest := _template(&"test.chest", false)
	var table := SpawnTable.new()
	table.enemies.assign([_entry(a, 1.0), _entry(b, 3.0)])
	table.min_enemies = 2
	table.max_enemies = 3
	table.chest_template = chest
	table.chests_per_floor = 2
	for run_seed in range(1, 41):
		var dfloor := _two_rooms()
		var run := DungeonAiWorld.make_run(dfloor, run_seed)
		Spawner.populate(run, dfloor, table, SeededRng.new(run_seed), SeededRng.new(1))
		var expected := _reference_spawns(run_seed, [a, b] as Array[EntityTemplate], [1.0, 3.0], 2, 3, chest, 2)
		var got: Array[String] = []
		for e: Entity in DungeonAiWorld.spawned(run):
			got.append("%s@%s" % [e.template.id, e.cell])
		assert_eq(got, expected, "seed %d" % run_seed)
		assert_true(_props_leave_the_floor_connected(dfloor), "seed %d: the chests leave the floor connected" % run_seed)
		DungeonAiWorld.teardown(run)


func test_loose_chests_never_wall_off_a_passage_or_a_chest() -> void:
	# More chests than room: each chest drops the cells it turned into chokepoints and the last cell from which a boxed-in
	# prop can be reached, so the chests stop before they close room 1's 2-cell width or seal one of them in.
	var chest := _template(&"test.chest", false)
	var table := SpawnTable.new()
	table.min_enemies = 0
	table.max_enemies = 0
	table.chest_template = chest
	table.chests_per_floor = 12
	var most := 0
	for run_seed in range(1, 61):
		var dfloor := _two_rooms()
		var run := DungeonAiWorld.make_run(dfloor, run_seed)
		Spawner.populate(run, dfloor, table, SeededRng.new(run_seed), SeededRng.new(1))
		var chests := DungeonAiWorld.spawned(run)
		most = maxi(most, chests.size())
		assert_true(_props_leave_the_floor_connected(dfloor), "seed %d: still connected" % run_seed)
		var got: Array[String] = []
		for e: Entity in chests:
			got.append("%s@%s" % [e.template.id, e.cell])
			assert_true(_reachable(dfloor, e.cell), "seed %d: the chest on %s can be opened" % [run_seed, e.cell])
		assert_eq(got, _reference_spawns(run_seed, [] as Array[EntityTemplate], [], 0, 0, chest, 12),
				"seed %d: the documented rule" % run_seed)
		DungeonAiWorld.teardown(run)
	assert_true(most >= 4, "several chests were placed (%d)" % most)


func test_structures_claim_their_footprint_inside_the_room() -> void:
	# A 7 x 6 room with a 3 x 2 structure whose (0, -1) cell is reserved (null template): chance 1 draws nothing, the
	# pick draws once, the origin draws once; claimed cells never receive a loose spawn.
	var rows: Array[String] = [
		"###########",
		"#...#.....#",
		"#...#.....#",
		"#.........#",
		"#...#.....#",
		"#...#.....#",
		"#...#.....#",
		"###########",
	]
	var dfloor := DungeonAiWorld.floor_from_rows(rows)
	dfloor.rooms.assign([Rect2i(1, 1, 3, 6), Rect2i(5, 1, 5, 6)])
	dfloor.spawn = Vector2i(2, 3)
	dfloor.exit = Vector2i(3, 3)
	var pillar := _template(&"test.pillar", false)
	var guard := _template(&"test.guard", true)
	var structure := StructureDef.new()
	structure.cells.assign([_structure_cell(Vector2i.ZERO, pillar), _structure_cell(Vector2i(1, 0), pillar),
			_structure_cell(Vector2i(-1, 0), guard), _structure_cell(Vector2i(0, -1), null)])
	var entry := StructureEntry.new()
	entry.structure = structure
	var table := SpawnTable.new()
	table.structures.assign([entry])
	table.structure_chance_per_room = 1.0
	table.enemies.assign([_entry(guard, 1.0)])
	table.min_enemies = 40
	table.max_enemies = 40
	for run_seed in range(1, 21):
		var run := DungeonAiWorld.make_run(dfloor, run_seed)
		dfloor.occupancy = Occupancy.new()
		Spawner.populate(run, dfloor, table, SeededRng.new(run_seed), null)
		# Origins inside room 1's interior (x 6..8, y 2..5), footprint x -1..+1, y -1..0: ox 7..7, oy 3..5.
		var rng := SeededRng.new(run_seed)
		rng.next_u32()  # the structure pick (one entry, one draw)
		var origin := Vector2i(7, 3 + rng.next_int(0, 3))
		var spawns := DungeonAiWorld.spawned(run)
		assert_eq(spawns[0].template.id, &"test.pillar")
		assert_eq(spawns[0].cell, origin, "seed %d origin" % run_seed)
		assert_eq(spawns[1].cell, origin + Vector2i(1, 0))
		assert_eq(spawns[2].template.id, &"test.guard")
		assert_eq(spawns[2].cell, origin + Vector2i(-1, 0))
		var reserved := origin + Vector2i(0, -1)
		for e: Entity in spawns:
			assert_ne(e.cell, reserved, "seed %d: the reserved cell stays clear" % run_seed)
		DungeonAiWorld.teardown(run)


func test_without_a_default_table_nothing_spawns() -> void:
	var dfloor := DungeonAiWorld.floor_from_rows(["#####", "#...#", "#####"] as Array[String])
	var run := DungeonAiWorld.make_run(dfloor)
	var rng := SeededRng.new(4)
	Spawner.populate(run, dfloor, null, rng)
	assert_eq(DungeonAiWorld.spawned(run).size(), 0)
	assert_eq(rng.get_state(), SeededRng.new(4).get_state(), "no draw")
	DungeonAiWorld.teardown(run)


func test_is_choke_marks_the_cells_a_prop_could_cut() -> void:
	var dfloor := DungeonAiWorld.floor_from_rows(TWO_ROOMS)
	dfloor.rooms.assign(TWO_ROOMS_RECTS)
	assert_true(Spawner.is_choke(dfloor, Vector2i(4, 3)), "room 0's mouth into the corridor")
	assert_true(Spawner.is_choke(dfloor, Vector2i(5, 3)), "a corridor cell")
	assert_true(Spawner.is_choke(dfloor, Vector2i(7, 3)), "room 1's mouth")
	assert_false(Spawner.is_choke(dfloor, Vector2i(2, 2)), "inside a room")
	assert_false(Spawner.is_choke(dfloor, Vector2i(1, 1)), "a room corner")
	assert_false(Spawner.is_choke(dfloor, Vector2i(1, 4)), "a room's edge")
	assert_false(Spawner.is_choke(dfloor, Vector2i(8, 5)), "room 1's far corner")
	var run := DungeonAiWorld.make_run(dfloor)
	var monster := DungeonAiWorld.add_monster(run, Vector2i(3, 2))
	assert_false(Spawner.is_choke(dfloor, Vector2i(4, 2)), "a monster walks away")
	run.current_floor.occupancy.remove(monster)
	DungeonAiWorld.add_blocker(run, Vector2i(3, 2))
	assert_true(Spawner.is_choke(dfloor, Vector2i(4, 2)), "between a pillar and the wall")
	DungeonAiWorld.teardown(run)


func test_roll_loot() -> void:
	var template := _template(&"test.chest", false)
	assert_true(Spawner.roll_loot(template, SeededRng.new(1)).is_empty(), "no pool, no loot")
	var gem := ItemDef.new()
	gem.id = &"test.gem"
	template.loot_pool.assign([gem, null])
	template.loot_rolls = 3
	var rng := SeededRng.new(77)
	var loot := Spawner.roll_loot(template, rng)
	var replay := SeededRng.new(77)
	var expected := 0
	for _i in 3:
		if replay.next_int(0, 2) == 0:
			expected += 1
	assert_eq(loot.size(), expected, "a null entry gives nothing but costs its draw")
	assert_eq(rng.get_state(), replay.get_state(), "three draws")
	assert_true(Spawner.roll_loot(template, null).is_empty(), "no stream, no loot")


func test_a_one_room_floor_puts_the_goal_in_the_entrance_room() -> void:
	var config := (DB.config.default_run as DungeonRunConfig).duplicate() as DungeonRunConfig
	var gen := GeneratorConfig.new()
	gen.width = 10
	gen.height = 10
	config.generator = gen
	var run := DungeonAiWorld.make_build_run(8, config)
	var dfloor := FloorBuilder.build(run, 0)
	assert_eq(dfloor.rooms.size(), 1)
	assert_true(dfloor.has_stairs)
	assert_ne(dfloor.stairs, dfloor.spawn)
	assert_ne(dfloor.stairs, dfloor.exit)
	var steps := _steps_from(dfloor, dfloor.spawn)
	var farthest := 0
	for c: Vector2i in steps:
		if c != dfloor.spawn and c != dfloor.exit:
			farthest = maxi(farthest, steps[c])
	assert_eq(steps[dfloor.stairs], farthest, "the farthest reachable cell")
	DungeonAiWorld.teardown(run)


func test_the_stash_cell_widens_its_ring_when_the_neighbours_are_taken() -> void:
	var rows: Array[String] = [
		"#########",
		"#.......#",
		"#.......#",
		"#.......#",
		"#.......#",
		"#.......#",
		"#########",
	]
	var dfloor := DungeonAiWorld.floor_from_rows(rows)
	dfloor.rooms.assign([Rect2i(1, 1, 7, 5)])
	dfloor.spawn = Vector2i(4, 3)
	dfloor.exit = Vector2i(5, 3)
	var run := DungeonAiWorld.make_run(dfloor)
	assert_eq(FloorBuilder.stash_cell(dfloor), Vector2i(5, 2), "north-east first")
	# Monsters on the first ring (they block the cells but walk away, so they make no chokepoint).
	for d: Vector2i in Dir8.ALL8:
		if d != Dir8.E:
			DungeonAiWorld.add_monster(run, dfloor.spawn + d)
	assert_eq(FloorBuilder.stash_cell(dfloor), Vector2i(6, 3), "ring 2 starts straight east")
	DungeonAiWorld.add_monster(run, Vector2i(6, 3))
	assert_eq(FloorBuilder.stash_cell(dfloor), Vector2i(6, 1), "then north-east")
	# With a pillar on (7, 2), a chest on (6, 1) would leave (7, 1) in a pocket: the search moves on.
	DungeonAiWorld.add_blocker(run, Vector2i(7, 2))
	assert_true(Spawner.is_choke(dfloor, Vector2i(6, 1)))
	assert_eq(FloorBuilder.stash_cell(dfloor), Vector2i(4, 1), "the next spoke, straight north")
	DungeonAiWorld.teardown(run)
	var blocked := DungeonAiWorld.floor_from_rows(["#####", "#...#", "#####"] as Array[String])
	blocked.spawn = Vector2i(2, 1)
	blocked.exit = Vector2i(3, 1)
	assert_eq(FloorBuilder.stash_cell(blocked), FloorBuilder.NO_CELL, "a corridor never takes the stash chest")


func test_terrain_defs_decide_what_is_walkable() -> void:
	var config := (DB.config.default_run as DungeonRunConfig).duplicate() as DungeonRunConfig
	var solid := TerrainDef.new()
	solid.walkable = false
	config.floor_terrain = solid
	var run := DungeonAiWorld.make_build_run(3, config)
	var dfloor := FloorBuilder.build(run, 0)
	assert_eq(dfloor.terrain.count(DungeonFloor.TERRAIN_FLOOR), 0, "a non-walkable floor terrain walls everything")
	DungeonAiWorld.teardown(run)
	config.floor_terrain = null
	config.wall_terrain = null
	run = DungeonAiWorld.make_build_run(3, config)
	dfloor = FloorBuilder.build(run, 0)
	var raw := BspGenerator.generate(config.generator, SeedService.new(3).floor_stream(SeedService.GENERATION, 0), 0, 2)
	assert_eq(dfloor.terrain.count(DungeonFloor.TERRAIN_FLOOR), raw.cells.count(RawMap.FLOOR),
			"missing terrain defs keep the generator's codes")
	DungeonAiWorld.teardown(run)


func test_incomplete_runs_are_programmer_errors() -> void:
	expect_errors(4)
	assert_null(FloorBuilder.build(null, 0))
	var run := DungeonAiWorld.make_run()
	assert_null(FloorBuilder.build(run, 0), "no config")
	run.config = DungeonRunConfig.new()
	assert_null(FloorBuilder.build(run, 0), "no generator")
	DungeonAiWorld.teardown(run)
	# Without a factory nothing could be spawned: one error, and no floor without its entities.
	run = DungeonAiWorld.make_build_run(5)
	run.factory.dispose()
	run.factory = null
	assert_null(FloorBuilder.build(run, 0), "no entity factory")
	DungeonAiWorld.teardown(run)


func test_the_factory_registers_places_and_records_every_spawn() -> void:
	# The contract with the entities module's EntityFactory: every spawn is registered, stands on the floor being built
	# (opts.dfloor: run.current_floor is not set yet), turn takers join the scheduler, and SPAWN is recorded in the
	# same order.
	for run_seed in [12345, 31]:
		var run := DungeonAiWorld.make_build_run(run_seed)
		var dfloor := FloorBuilder.build(run, 1)
		assert_null(run.current_floor, "the builder never sets the run's floor")
		var live := run.registry.live()
		assert_true(live.size() >= 8, "seed %d: a populated floor" % run_seed)
		var spawn_events: Array[String] = []
		for ev: VisualEvent in run.recorder.take_batch().events:
			if ev.kind == Enums.VisualKind.SPAWN:
				spawn_events.append("%d@%s" % [ev.entity_id, ev.to])
		var expected: Array[String] = []
		for e: Entity in live:
			expected.append("%d@%s" % [e.id, e.cell])
			assert_true(dfloor.occupancy.at(e.cell).has(e), "seed %d: %s on the built floor" % [run_seed, e.template.id])
			assert_eq(run.turns.scheduler.has(e), e.brain != null, "seed %d: %s and the scheduler" % [run_seed,
					e.template.id])
		assert_eq(spawn_events, expected, "seed %d: SPAWN in registration order" % run_seed)
		DungeonAiWorld.teardown(run)


func test_the_goal_skips_a_room_centre_on_the_spawn_or_the_exit() -> void:
	# Only rooms under 3 cells could put a centre beside the spawn: here room 1 is the exit's own cell, room 2 lies
	# behind a wall and room 3 repeats room 0. None of them may hold the stairs, so the fallback picks the farthest cell.
	var rows: Array[String] = [
		"##########",
		"#...#....#",
		"#...#....#",
		"##########",
	]
	var dfloor := DungeonAiWorld.floor_from_rows(rows)
	dfloor.rooms.assign([Rect2i(1, 1, 3, 2), Rect2i(3, 2, 1, 1), Rect2i(5, 1, 4, 2), Rect2i(1, 1, 3, 2)])
	dfloor.spawn = Vector2i(2, 2)
	dfloor.exit = Vector2i(3, 2)
	assert_eq(RawMap.room_center(dfloor.rooms[1]), dfloor.exit)
	assert_eq(RawMap.room_center(dfloor.rooms[3]), dfloor.spawn)
	assert_eq(FloorBuilder.goal_cell(dfloor), Vector2i(1, 1), "the first of the farthest reachable cells")


# --- helpers -------------------------------------------------------------------------------------------------------

# A synthetic template: a monster, or a prop that blocks and never moves (as the shipped chests and pillars).
static func _template(template_id: StringName, enemy: bool) -> EntityTemplate:
	var template := EntityTemplate.new()
	template.id = template_id
	template.faction = Enums.Faction.MONSTER if enemy else Enums.Faction.NEUTRAL
	template.can_move = enemy
	template.pushable = enemy
	return template


# TWO_ROOMS with its rooms, the spawn in room 0 and the exit east of it.
static func _two_rooms() -> DungeonFloor:
	var dfloor := DungeonAiWorld.floor_from_rows(TWO_ROOMS)
	dfloor.rooms.assign(TWO_ROOMS_RECTS)
	dfloor.spawn = Vector2i(2, 2)
	dfloor.exit = Vector2i(3, 2)
	return dfloor


# An independent restatement of the Spawner's documented steps 2 to 4 on TWO_ROOMS (no structures): "<id>@<cell>" per
# spawn. The enemy count draws over [lo, hi], each enemy a cell then a pick over [param weights]; each chest a cell,
# then on a scratch copy of the floor the chest's neighbours that became chokepoints and the last access cell of a
# boxed-in prop leave the chest cells.
static func _reference_spawns(run_seed: int, enemies: Array[EntityTemplate], weights: Array, lo: int, hi: int,
		chest: EntityTemplate, chests: int) -> Array[String]:
	var scratch := _two_rooms()
	var scratch_run := DungeonAiWorld.make_run(scratch)
	var enemy_cells: Array[Vector2i] = []
	var chest_cells: Array[Vector2i] = []
	for y in scratch.height:
		for x in scratch.width:
			var c := Vector2i(x, y)
			if scratch.is_walkable(c) and Dir8.chebyshev(c, scratch.spawn) > 1 and c != scratch.exit:
				if scratch.room_at(c) != 0:
					enemy_cells.append(c)
				if not scratch.is_corridor(c) and not Spawner.is_choke(scratch, c):
					chest_cells.append(c)
	var rng := SeededRng.new(run_seed)
	var expected: Array[String] = []
	for _i in rng.next_int(lo, hi + 1):
		if enemy_cells.is_empty():
			break
		var cell: Vector2i = enemy_cells.pop_at(rng.next_int(0, enemy_cells.size()))
		chest_cells.erase(cell)
		expected.append("%s@%s" % [enemies[rng.pick_weighted(PackedFloat64Array(weights))].id, cell])
	for _i in chests:
		if chest_cells.is_empty():
			break
		var cell: Vector2i = chest_cells.pop_at(rng.next_int(0, chest_cells.size()))
		expected.append("%s@%s" % [chest.id, cell])
		DungeonAiWorld.add_blocker(scratch_run, cell)
		for d: Vector2i in Dir8.ALL8:
			if chest_cells.has(cell + d) and Spawner.is_choke(scratch, cell + d):
				chest_cells.erase(cell + d)
		for d: Vector2i in [Vector2i.ZERO] + Dir8.ALL8:
			var prop := scratch.occupancy.blocker_at(cell + d)
			if prop == null or prop.can_move:
				continue
			var access := _access_of(scratch, cell + d)
			if access.size() == 1:
				chest_cells.erase(access[0])
	DungeonAiWorld.teardown(scratch_run)
	return expected


# The cells from which [param c] can be reached: walkable, no prop that never moves, no corner cut (G13).
static func _access_of(dfloor: DungeonFloor, c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in Dir8.ALL8:
		var n := c + d
		var blocker := dfloor.occupancy.blocker_at(n)
		if dfloor.is_walkable(n) and (blocker == null or blocker.can_move) and dfloor.corner_ok(n, c):
			out.append(n)
	return out


# True when a prop on [param c] can be opened: one of its access cells is reachable from the spawn.
static func _reachable(dfloor: DungeonFloor, c: Vector2i) -> bool:
	var open := func(cell: Vector2i) -> bool:
		var blocker := dfloor.occupancy.blocker_at(cell)
		return dfloor.is_walkable(cell) and (blocker == null or blocker.can_move)
	var seen := {dfloor.spawn: true}
	var queue: Array[Vector2i] = [dfloor.spawn]
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for d: Vector2i in Dir8.ALL8:
			var n := cell + d
			if seen.has(n) or not open.call(n) or not dfloor.corner_ok(cell, n):
				continue
			seen[n] = true
			queue.append(n)
	for n: Vector2i in _access_of(dfloor, c):
		if seen.has(n):
			return true
	return false


static func _entry(template: EntityTemplate, weight: float) -> SpawnEntry:
	var entry := SpawnEntry.new()
	entry.template = template
	entry.weight = weight
	return entry


static func _structure_cell(offset: Vector2i, template: EntityTemplate) -> StructureCell:
	var sc := StructureCell.new()
	sc.offset = offset
	sc.template = template
	return sc


static func _entity_at(dfloor: DungeonFloor, c: Vector2i) -> Entity:
	var here := dfloor.occupancy.at(c)
	return here[0] if not here.is_empty() else null


static func _template_at(dfloor: DungeonFloor, c: Vector2i) -> StringName:
	var e := _entity_at(dfloor, c)
	return e.template.id if e != null else &""


static func _of_template(run: RunSession, template_id: StringName) -> Array[Entity]:
	var out: Array[Entity] = []
	for e: Entity in run.registry.live():
		if e.template != null and e.template.id == template_id:
			out.append(e)
	return out


static func _count_template(run: RunSession, template_id: StringName) -> int:
	return _of_template(run, template_id).size()


static func _enemies(run: RunSession) -> Array[Entity]:
	var out: Array[Entity] = []
	for e: Entity in run.registry.live():
		if e.template != null and e.template.kind != null and e.template.kind.kind_tag == &"enemy":
			out.append(e)
	return out


static func _enemy_ids(run: RunSession) -> Array[StringName]:
	var out: Array[StringName] = []
	for e: Entity in _enemies(run):
		out.append(e.template.id)
	return out


# Each shrine has two pillars and one guard.
static func _shrines(run: RunSession) -> int:
	@warning_ignore("integer_division")
	return _count_template(run, &"prop.pillar") / 2


static func _count_index(dfloor: DungeonFloor, slot: int) -> int:
	return dfloor.biome_index.count(slot)


# Steps from [param origin]: 8-way over walkable terrain without cutting corners (an independent breadth-first walk).
static func _steps_from(dfloor: DungeonFloor, origin: Vector2i) -> Dictionary:
	var steps := {origin: 0}
	var queue: Array[Vector2i] = [origin]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			if steps.has(n) or not dfloor.is_walkable(n):
				continue
			if d.x != 0 and d.y != 0 and (not dfloor.is_walkable(Vector2i(n.x, c.y)) \
					or not dfloor.is_walkable(Vector2i(c.x, n.y))):
				continue
			steps[n] = steps[c] + 1
			queue.append(n)
	return steps


# True when every walkable cell without a prop that never moves (a pillar, a chest) is reachable from the spawn,
# walking 8-way without cutting corners (G13: the corner rule looks at terrain only).
static func _props_leave_the_floor_connected(dfloor: DungeonFloor) -> bool:
	var open := func(c: Vector2i) -> bool:
		var blocker := dfloor.occupancy.blocker_at(c)
		return dfloor.is_walkable(c) and (blocker == null or blocker.can_move)
	var seen := {dfloor.spawn: true}
	var queue: Array[Vector2i] = [dfloor.spawn]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			if seen.has(n) or not open.call(n) or not dfloor.corner_ok(c, n):
				continue
			seen[n] = true
			queue.append(n)
	for y in dfloor.height:
		for x in dfloor.width:
			if open.call(Vector2i(x, y)) and not seen.has(Vector2i(x, y)):
				return false
	return true


static func _spawn_text(entities: Array[Entity], dfloor: DungeonFloor) -> String:
	var lines := PackedStringArray()
	for e: Entity in entities:
		# DECISIONS EN16: an encounter's prop comes from its own stream after everything else; the pins measure the rest
		# (tests/test_encounters_run.gd pins the encounters). CU31: so do the decoration props, and FR6 the traps after them.
		if e.encounter != null or e.champion != null or Dressing.is_decoration(e) or Traps.is_trap(e):
			continue
		var loot := PackedStringArray()
		for stack: ItemStack in e.loot:
			loot.append("%s x%d" % [stack.def.id, stack.count])
		lines.append("%s@%s[%s]" % [e.template.id, e.cell, ",".join(loot)])
	lines.append("stairs %s %s hoard %s %s" % [dfloor.has_stairs, dfloor.stairs, dfloor.has_hoard, dfloor.hoard_cell])
	return "\n".join(lines)


# The whole floor as text: terrain, biomes and their cells, rooms, landmarks and every spawn with its loot.
static func _floor_text(run: RunSession, dfloor: DungeonFloor) -> String:
	var biome_ids := PackedStringArray()
	for b: BiomeDef in dfloor.biomes:
		biome_ids.append(String(b.id) if b != null else "-")
	return "%s|%s|%s|%s|%s %s|%s" % [dfloor.terrain.hex_encode(), ",".join(biome_ids),
			var_to_str(dfloor.biome_index), var_to_str(dfloor.rooms), dfloor.spawn, dfloor.exit,
			_spawn_text(DungeonAiWorld.spawned(run), dfloor)]
