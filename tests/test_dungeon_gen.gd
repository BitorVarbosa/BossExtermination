extends TestCase
## BspGenerator and RawMap (dungeon_ai spec §3.2, §3.3, §4.12, §4.13; DECISIONS T1, T2, G29): the Unity layouts cell
## for cell (the spec's independently computed golden maps and draw counts), determinism, and the structural
## invariants over many seeds (bounds, rooms, spawn and exit, connectivity).

# Run seed 12345, floor 0 (dungeon_ai spec §4.13); the row label of the spec is the y coordinate (T2: no flip).
const MAP_12345_F0: Array[String] = [
	"############################",
	"###########....#############",
	"#....######....#############",
	"#....######....#############",
	"#..........................#",
	"#....######....#######.....#",
	"#....######....#######.....#",
	"###..######....#######.....#",
	"##....#######.##############",
	"##....#######.##############",
	"##....#######.##############",
	"##....#######.##############",
	"##....#######.####.....#####",
	"###.#########.####.....#####",
	"###.#########.####.....#####",
	"###.#######.....##.....#####",
	"###.#######.....##.....#####",
	"###.#######............#####",
	"#.....#####.....##.....#####",
	"#.....########.####....#####",
	"#.....########.####....#####",
	"#.....######.....##....#####",
	"#.....######.....##....#####",
	"#.....######.....##....#####",
	"#.....######...........#####",
	"#.....######.....###########",
	"#.....######.....###########",
	"############################",
]

# Run seed 12345, floor 1.
const MAP_12345_F1: Array[String] = [
	"############################",
	"############################",
	"############################",
	"#####################.....##",
	"#####....###....#####.....##",
	"#####....###....#####.....##",
	"#####.....................##",
	"#####....###....#####.....##",
	"#####....###....######.##.##",
	"######.#####....###.......##",
	"######.#####....###.......##",
	"######.############.......##",
	"######.############.......##",
	"####....###.....###.......##",
	"####....###.....###.......##",
	"####............#########.##",
	"####....###.....#########.##",
	"######.#######.########....#",
	"######.#######.########....#",
	"###.......####.########....#",
	"###.......####.########....#",
	"###.......##....#######....#",
	"###.......##....#######....#",
	"###.......##....#######....#",
	"###.......##....############",
	"############################",
	"############################",
	"############################",
]

const ROOMS_12345_F0: Array[Rect2i] = [
	Rect2i(1, 2, 4, 5), Rect2i(2, 8, 4, 5), Rect2i(1, 18, 5, 9), Rect2i(11, 1, 4, 7), Rect2i(22, 4, 5, 4),
	Rect2i(11, 15, 5, 4), Rect2i(18, 12, 5, 7), Rect2i(12, 21, 5, 6), Rect2i(19, 19, 4, 6),
]
const ROOMS_12345_F1: Array[Rect2i] = [
	Rect2i(5, 4, 4, 5), Rect2i(12, 4, 4, 7), Rect2i(4, 13, 4, 4), Rect2i(3, 19, 7, 6), Rect2i(11, 13, 5, 4),
	Rect2i(12, 21, 4, 4), Rect2i(21, 3, 5, 5), Rect2i(19, 9, 6, 6), Rect2i(23, 17, 4, 7),
]

# md5 of the cells (one character per cell, row-major) of the shipped generator, pinned from this implementation once
# the spec's maps above matched: any change to the algorithm or its draws shows up here.
const GOLDEN_CELLS: Dictionary = {
	"1:0": "5f0e12ed88c1e62e97342545848f5320",
	"777:0": "014953128c5081e8c2ab2cf00c15bc96",
	"20261023:1": "77a669caa3f5303b18652505a8a9fcc1",
}


func test_seed_12345_floor_0_is_the_spec_layout() -> void:
	var raw := _generate(12345, 0)
	assert_eq(raw.width, 28)
	assert_eq(raw.height, 28)
	assert_eq(raw.rooms, ROOMS_12345_F0, "rooms")
	assert_eq(raw.spawn, Vector2i(3, 4), "spawn = centre of room 0")
	assert_eq(raw.exit, Vector2i(4, 4), "exit = east of the spawn")
	_assert_cells(raw, MAP_12345_F0)


func test_seed_12345_floor_1_is_the_spec_layout() -> void:
	var raw := _generate(12345, 1)
	assert_eq(raw.rooms, ROOMS_12345_F1, "rooms")
	assert_eq(raw.spawn, Vector2i(7, 6))
	assert_eq(raw.exit, Vector2i(8, 6))
	_assert_cells(raw, MAP_12345_F1)


func test_draw_counts_match_the_spec() -> void:
	# 4 per room + 1 per cut + 1 per coin flip: 46 for both floors of seed 12345.
	for f in 2:
		var rng := SeedService.new(12345).floor_stream(SeedService.GENERATION, f)
		BspGenerator.generate(_prototype(), rng, f, 2)
		assert_eq(rng.get_state(), _state_after(SeedService.new(12345).floor_stream(SeedService.GENERATION, f), 46),
				"floor %d draws" % f)


func test_unity_test_inputs() -> void:
	# GenerationTests.cs seeds (dungeon_ai spec §4.13): Hash(42, "generation") and 7, class defaults and prototype.
	var cases := [
		[SeedService.stream_hash(42, "generation"), _unity_defaults(), 2, Vector2i(4, 13), Vector2i(5, 13), 14, 73],
		[SeedService.stream_hash(42, "generation"), _prototype(), 2, Vector2i(10, 6), Vector2i(11, 6), 4, 23],
		[7, _unity_defaults(), 1, Vector2i(7, 10), Vector2i(8, 10), 9, 48],
		[7, _prototype(), 1, Vector2i(7, 8), Vector2i(8, 8), 4, 22],
	]
	assert_eq(SeedService.stream_hash(42, "generation"), 1011215983)
	for c: Array in cases:
		var rng := SeededRng.new(c[0])
		var raw := BspGenerator.generate(c[1], rng, 0, c[2])
		assert_eq(raw.spawn, c[3], "spawn of %s" % [c])
		assert_eq(raw.exit, c[4], "exit of %s" % [c])
		assert_eq(raw.rooms.size(), c[5], "rooms of %s" % [c])
		assert_eq(rng.get_state(), _state_after(SeededRng.new(c[0]), c[6]), "draws of %s" % [c])
		assert_true(raw.is_floor(raw.spawn), "the spawn is floor")


func test_daily_20261022_matches_the_spec() -> void:
	var f0 := _generate(20261022, 0)
	assert_eq(f0.spawn, Vector2i(8, 10))
	assert_eq(f0.exit, Vector2i(9, 10))
	assert_eq(f0.rooms.size(), 7)
	var f1 := _generate(20261022, 1)
	assert_eq(f1.spawn, Vector2i(7, 6))
	assert_eq(f1.exit, Vector2i(8, 6))
	assert_eq(f1.rooms.size(), 9)


func test_same_seed_and_floor_give_the_same_map() -> void:
	for run_seed in [1, 42, 12345, -7, 20261023]:
		for f in 2:
			var a := _generate(run_seed, f)
			var b := _generate(run_seed, f)
			assert_eq(a.cells, b.cells, "cells of %d:%d" % [run_seed, f])
			assert_eq(a.rooms, b.rooms, "rooms of %d:%d" % [run_seed, f])
			assert_eq(a.room_centers, b.room_centers)
			assert_eq(a.spawn, b.spawn)
			assert_eq(a.exit, b.exit)
	assert_ne(_generate(12345, 0).cells, _generate(12345, 1).cells, "each floor has its own stream")
	assert_ne(_generate(1, 0).cells, _generate(2, 0).cells, "each seed has its own layout")


func test_golden_cell_checksums() -> void:
	for key: String in GOLDEN_CELLS:
		var parts := key.split(":")
		var raw := _generate(int(parts[0]), int(parts[1]))
		assert_eq(_cells_text(raw).md5_text(), GOLDEN_CELLS[key], "cells of %s" % key)


func test_structural_invariants_over_many_seeds() -> void:
	var gen := _prototype()
	for run_seed in range(1, 301):
		for f in 2:
			var raw := _generate(run_seed, f)
			var where := "seed %d floor %d" % [run_seed, f]
			assert_true(raw.rooms.size() >= 1 and raw.rooms.size() <= 9, "%s: 1..9 rooms" % where)
			assert_eq(raw.room_centers.size(), raw.rooms.size(), where)
			for x in raw.width:
				assert_false(raw.is_floor(Vector2i(x, 0)) or raw.is_floor(Vector2i(x, raw.height - 1)),
						"%s: the top and bottom rows are wall" % where)
			for y in raw.height:
				assert_false(raw.is_floor(Vector2i(0, y)) or raw.is_floor(Vector2i(raw.width - 1, y)),
						"%s: the side columns are wall" % where)
			for i in raw.rooms.size():
				var room := raw.rooms[i]
				assert_true(room.size.x >= gen.min_room and room.size.y >= gen.min_room, "%s: room size" % where)
				assert_true(room.position.x >= 1 and room.position.y >= 1 and room.end.x <= raw.width - 1 \
						and room.end.y <= raw.height - 1, "%s: room inside the border" % where)
				assert_eq(raw.room_centers[i], RawMap.room_center(room))
				assert_true(_all_floor(raw, room), "%s: room %d is carved" % [where, i])
			assert_eq(raw.spawn, raw.room_centers[0], "%s: spawn = centre of room 0" % where)
			assert_eq(raw.exit, raw.spawn + Dir8.E, "%s: the exit is east of the spawn (always, in practice)" % where)
			assert_true(_connected(raw), "%s: every floor cell is reachable from the spawn" % where)
			for code in raw.cells:
				if code != RawMap.WALL and code != RawMap.FLOOR:
					fail("%s: unexpected cell code %d" % [where, code])
					break


func test_exit_takes_the_first_floor_neighbour_in_e_n_w_s_order() -> void:
	# A 5 x 5 config gives one 3 x 3 room: its centre's E neighbour is floor.
	var gen := GeneratorConfig.new()
	gen.width = 5
	gen.height = 5
	gen.min_room = 3
	gen.min_leaf = 3
	var raw := BspGenerator.generate(gen, SeededRng.new(9), 0, 1)
	assert_eq(raw.rooms, [Rect2i(1, 1, 3, 3)] as Array[Rect2i])
	assert_eq(raw.spawn, Vector2i(2, 2))
	assert_eq(raw.exit, Vector2i(3, 2))
	# The search order itself, on a hand-made map.
	var map := RawMap.new(5, 5)
	map.set_cell(Vector2i(2, 1), RawMap.FLOOR)
	map.set_cell(Vector2i(1, 2), RawMap.FLOOR)
	assert_eq(BspGenerator._floor_neighbour(map, Vector2i(2, 2)), Vector2i(2, 1), "N before W")
	assert_eq(BspGenerator._floor_neighbour(RawMap.new(5, 5), Vector2i(2, 2)), Vector2i(2, 2), "none: the spawn")


func test_the_elongation_ratio_decides_the_cut_without_a_draw() -> void:
	# A root area of 10 x 8 has the ratio 1.25 exactly: it is always cut across its width, without the coin flip
	# (BspGenerator.ELONGATION, inclusive), so one cut and two rooms cost 1 + 2 x 4 draws. 10 x 9 (ratio 1.11) flips first.
	var gen := GeneratorConfig.new()
	gen.width = 12
	gen.height = 10
	gen.min_leaf = 3
	gen.min_room = 2
	gen.max_depth = 1
	for run_seed in range(1, 21):
		var rng := SeededRng.new(run_seed)
		var raw := BspGenerator.generate(gen, rng, 0, 1)
		assert_eq(raw.rooms.size(), 2, "seed %d" % run_seed)
		assert_true(raw.rooms[0].end.x <= raw.rooms[1].position.x, "seed %d: a vertical cut, left first" % run_seed)
		assert_eq(rng.get_state(), _state_after(SeededRng.new(run_seed), 9), "seed %d: no coin flip" % run_seed)
	gen.height = 11
	for run_seed in range(1, 21):
		var rng := SeededRng.new(run_seed)
		var raw := BspGenerator.generate(gen, rng, 0, 1)
		assert_eq(raw.rooms.size(), 2, "seed %d" % run_seed)
		assert_eq(rng.get_state(), _state_after(SeededRng.new(run_seed), 10), "seed %d: the coin flip" % run_seed)
		var vertical := SeededRng.new(run_seed).next_float() >= BspGenerator.COIN_FLIP
		var apart := raw.rooms[0].end.x <= raw.rooms[1].position.x if vertical \
				else raw.rooms[0].end.y <= raw.rooms[1].position.y
		assert_true(apart, "seed %d: the flip picked the cut line (%s)" % [run_seed, "vertical" if vertical else "horizontal"])


func test_a_coin_flip_on_a_too_short_axis_ends_the_split() -> void:
	# dungeon_ai spec Q-G2, kept: an 8 x 7 area with min_leaf 4 may split (8 >= 2 x 4) but neither axis can be cut
	# (a cut needs 2 x 4 + 1), so it becomes one room and the coin flip already drawn stays consumed: 1 + 4 draws.
	var gen := GeneratorConfig.new()
	gen.width = 10
	gen.height = 9
	gen.min_leaf = 4
	gen.min_room = 2
	gen.max_depth = 3
	for run_seed in range(1, 21):
		var rng := SeededRng.new(run_seed)
		var raw := BspGenerator.generate(gen, rng, 0, 1)
		assert_eq(raw.rooms.size(), 1, "seed %d" % run_seed)
		assert_eq(rng.get_state(), _state_after(SeededRng.new(run_seed), 5), "seed %d: flip + room" % run_seed)


func test_raw_map_helpers() -> void:
	var map := RawMap.new(4, 3)
	assert_eq(map.cells.size(), 12)
	assert_false(map.is_floor(Vector2i(1, 1)))
	map.set_cell(Vector2i(1, 1), RawMap.FLOOR)
	map.set_cell(Vector2i(9, 9), RawMap.FLOOR)
	assert_true(map.is_floor(Vector2i(1, 1)))
	assert_eq(map.index_of(Vector2i(1, 1)), 5)
	assert_eq(map.index_of(Vector2i(4, 0)), -1)
	assert_false(map.in_bounds(Vector2i(-1, 0)))
	assert_eq(RawMap.room_center(Rect2i(1, 2, 4, 5)), Vector2i(3, 4))
	assert_eq(RawMap.room_center(Rect2i(11, 15, 5, 4)), Vector2i(13, 17))


func test_bad_input_is_a_programmer_error() -> void:
	expect_errors(2)
	assert_null(BspGenerator.generate(null, SeededRng.new(1), 0, 1))
	var tiny := GeneratorConfig.new()
	tiny.width = 2
	assert_null(BspGenerator.generate(tiny, SeededRng.new(1), 0, 1))


# --- helpers -------------------------------------------------------------------------------------------------------

static func _prototype() -> GeneratorConfig:
	return GeneratorConfig.new()


static func _unity_defaults() -> GeneratorConfig:
	var gen := GeneratorConfig.new()
	gen.width = 48
	gen.height = 48
	gen.min_leaf = 9
	gen.min_room = 4
	gen.max_depth = 5
	return gen


static func _generate(run_seed: int, f: int) -> RawMap:
	return BspGenerator.generate(_prototype(), SeedService.new(run_seed).floor_stream(SeedService.GENERATION, f), f, 2)


static func _state_after(rng: SeededRng, draws: int) -> int:
	for _i in draws:
		rng.next_u32()
	return rng.get_state()


func _assert_cells(raw: RawMap, rows: Array[String]) -> void:
	var wrong := 0
	for y in raw.height:
		for x in raw.width:
			var expected := rows[y][x] != "#"
			if raw.is_floor(Vector2i(x, y)) != expected:
				wrong += 1
	assert_eq(wrong, 0, "cells that differ from the spec map")


static func _cells_text(raw: RawMap) -> String:
	var text := ""
	for code in raw.cells:
		text += "." if code == RawMap.FLOOR else "#"
	return text


static func _all_floor(raw: RawMap, room: Rect2i) -> bool:
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			if not raw.is_floor(Vector2i(x, y)):
				return false
	return true


# 4-way flood fill from the spawn: every floor cell must be reached (the corridors are orthogonal).
static func _connected(raw: RawMap) -> bool:
	var seen := {raw.spawn: true}
	var queue: Array[Vector2i] = [raw.spawn]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d: Vector2i in Dir8.CARDINAL4:
			var n := c + d
			if raw.is_floor(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	var floors := 0
	for code in raw.cells:
		if code == RawMap.FLOOR:
			floors += 1
	return seen.size() == floors
