extends TestCase
## Dir8, Pathfinder, LineOfSight and Fov on the y-down grid (DECISIONS T2, G13, G14, G15; foundation spec §3.5, §3.6,
## §8.2 items 19-26). Unity's SpatialTests are ported, and its golden A* rows are mirrored to y-down (y' = h - 1 - y)
## where Unity's float32 noise did not decide a tie. Every expected path comes from an independent re-implementation
## with exact costs; the property tests check validity and optimality against a Dijkstra written here.


# A DungeonFloor whose terrain comes from walls set in the test. It overrides every floor query the util classes
# make (in_bounds, is_walkable, terrain_blocks_sight, blocks_sight), so these tests never depend on how M5 implements
# DungeonFloor. "smoke" cells stay walkable but block sight (like a pillar entity), and every blocks_sight question is
# recorded in `asked`.
class GridFloor extends DungeonFloor:
	var walls: Dictionary[Vector2i, bool] = {}
	var smoke: Dictionary[Vector2i, bool] = {}
	var asked: Array[Vector2i] = []

	func _init(w: int, h: int) -> void:
		super(0, w, h)

	static func from_rows(rows: Array[String]) -> GridFloor:
		var f := GridFloor.new(rows[0].length(), rows.size())
		for y in rows.size():
			for x in rows[y].length():
				if rows[y][x] == "#":
					f.walls[Vector2i(x, y)] = true
		return f

	func wall(x: int, y: int) -> void:
		walls[Vector2i(x, y)] = true

	func in_bounds(c: Vector2i) -> bool:
		return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height

	func is_walkable(c: Vector2i) -> bool:
		return in_bounds(c) and not walls.has(c)

	func terrain_blocks_sight(c: Vector2i) -> bool:
		return not is_walkable(c)

	func blocks_sight(c: Vector2i) -> bool:
		asked.append(c)
		return not is_walkable(c) or smoke.has(c)


# The open list of [ReferenceAStar]: the Vector2i heap Pathfinder used until wave 5, kept verbatim.
class ReferenceHeap extends RefCounted:
	var _f: PackedFloat64Array = PackedFloat64Array()
	var _seq: PackedInt64Array = PackedInt64Array()
	var _cells: Array[Vector2i] = []
	var _next_seq: int = 0

	func is_empty() -> bool:
		return _cells.is_empty()

	func push(cell: Vector2i, f: float) -> void:
		_f.append(f)
		_seq.append(_next_seq)
		_cells.append(cell)
		_next_seq += 1
		var i := _cells.size() - 1
		while i > 0:
			var parent := (i - 1) >> 1
			if not _before(i, parent):
				break
			_swap(i, parent)
			i = parent

	func pop() -> Vector2i:
		var top := _cells[0]
		var last := _cells.size() - 1
		_swap(0, last)
		_f.resize(last)
		_seq.resize(last)
		_cells.resize(last)
		var i := 0
		while true:
			var left := 2 * i + 1
			if left >= last:
				break
			var best := left
			var right := left + 1
			if right < last and _before(right, left):
				best = right
			if not _before(best, i):
				break
			_swap(i, best)
			i = best
		return top

	func _before(a: int, b: int) -> bool:
		if _f[a] != _f[b]:
			return _f[a] < _f[b]
		return _seq[a] < _seq[b]

	func _swap(a: int, b: int) -> void:
		if a == b:
			return
		var f := _f[a]
		_f[a] = _f[b]
		_f[b] = f
		var s := _seq[a]
		_seq[a] = _seq[b]
		_seq[b] = s
		var c := _cells[a]
		_cells[a] = _cells[b]
		_cells[b] = c


# Pathfinder.find_path as it was until wave 5 (Vector2i-keyed dictionaries, one is_walkable and one blocked call per
# neighbour test), kept verbatim as the reference of the packed search: the two must return the same result and the
# same path for every query (test_astar_matches_the_reference_search).
class ReferenceAStar extends RefCounted:
	static func find_path(dfloor: DungeonFloor, from_cell: Vector2i, to_cell: Vector2i, blocked: Callable,
			allow_occupied_goal: bool, out_path: Array[Vector2i], max_explored: int) -> bool:
		out_path.clear()
		if dfloor == null or not dfloor.in_bounds(from_cell) or not dfloor.in_bounds(to_cell):
			return false
		if from_cell == to_cell:
			return true
		var use_blocker := blocked.is_valid()
		if not dfloor.is_walkable(to_cell):
			return false
		if use_blocker and not allow_occupied_goal and blocked.call(to_cell):
			return false
		var steps: Dictionary[Vector2i, Vector2i] = {from_cell: Vector2i.ZERO}
		var came_from: Dictionary[Vector2i, Vector2i] = {}
		var closed: Dictionary[Vector2i, bool] = {}
		var open := ReferenceHeap.new()
		open.push(from_cell, _cost(_octile(from_cell, to_cell)))
		var expansions := 0
		while not open.is_empty():
			var current := open.pop()
			if closed.has(current):
				continue
			if current == to_cell:
				var cell := to_cell
				while cell != from_cell:
					out_path.append(cell)
					cell = came_from[cell]
				out_path.reverse()
				return true
			closed[current] = true
			expansions += 1
			if expansions > max_explored:
				return false
			var current_steps: Vector2i = steps[current]
			for d: Vector2i in Dir8.ALL8:
				var next := current + d
				if not dfloor.in_bounds(next) or closed.has(next) or not dfloor.is_walkable(next):
					continue
				if use_blocker and not (allow_occupied_goal and next == to_cell) and blocked.call(next):
					continue
				var diagonal := d.x != 0 and d.y != 0
				if diagonal and (not dfloor.is_walkable(Vector2i(next.x, current.y))
						or not dfloor.is_walkable(Vector2i(current.x, next.y))):
					continue
				var next_steps := current_steps + (Vector2i(0, 1) if diagonal else Vector2i(1, 0))
				if steps.has(next) and _cost(next_steps) >= _cost(steps[next]):
					continue
				steps[next] = next_steps
				came_from[next] = current
				open.push(next, _cost(next_steps + _octile(next, to_cell)))
		return false

	static func _octile(a: Vector2i, b: Vector2i) -> Vector2i:
		var dx := absi(a.x - b.x)
		var dy := absi(a.y - b.y)
		return Vector2i(maxi(dx, dy) - mini(dx, dy), mini(dx, dy))

	static func _cost(step_counts: Vector2i) -> float:
		return float(step_counts.x) + float(step_counts.y) * Pathfinder.DIAGONAL_COST


const ROOM: Array[String] = [
	"###########",
	"#.........#",
	"#.........#",
	"#...#.....#",
	"#.........#",
	"#.........#",
	"###########",
]
const MAZE: Array[String] = [
	"#########",
	"#.......#",
	"#.#####.#",
	"#.#...#.#",
	"#.#.#.#.#",
	"#...#...#",
	"#########",
]
const CORRIDOR: Array[String] = [
	"##########",
	"#........#",
	"#####.####",
	"#........#",
	"##########",
]


static func _cells(pairs: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p: Array in pairs:
		out.append(Vector2i(p[0], p[1]))
	return out


func _path(dfloor: DungeonFloor, from_cell: Vector2i, to_cell: Vector2i, blocked: Callable = Callable(),
		allow_goal: bool = false, max_explored: int = Pathfinder.MAX_EXPLORED) -> Variant:
	var out: Array[Vector2i] = []
	if not Pathfinder.find_path(dfloor, from_cell, to_cell, blocked, allow_goal, out, max_explored):
		assert_eq(out.size(), 0, "a failed search leaves an empty path")
		return null
	return out


func _assert_path(dfloor: DungeonFloor, from_cell: Vector2i, to_cell: Vector2i, expected: Array,
		blocked: Callable = Callable(), allow_goal: bool = false) -> void:
	var label := "%s -> %s" % [from_cell, to_cell]
	var path: Variant = _path(dfloor, from_cell, to_cell, blocked, allow_goal)
	if path == null:
		fail("%s: no path, expected %s" % [label, expected])
		return
	assert_eq(path, _cells(expected), label)


static func _rows_of(mask: PackedByteArray, w: int, h: int) -> Array[String]:
	var rows: Array[String] = []
	for y in h:
		var row := ""
		for x in w:
			row += "1" if mask[y * w + x] != 0 else "."
		rows.append(row)
	return rows


static func _count(mask: PackedByteArray) -> int:
	var n := 0
	for v in mask:
		n += v
	return n


# A random floor (about 25 % walls) from a seeded stream, so the property tests are reproducible.
static func _random_floor(rng: SeededRng, w: int, h: int, wall_chance: float) -> GridFloor:
	var f := GridFloor.new(w, h)
	for y in h:
		for x in w:
			if rng.chance(wall_chance):
				f.wall(x, y)
	return f


static func _random_open_cell(rng: SeededRng, f: GridFloor) -> Vector2i:
	while true:
		var c := Vector2i(rng.next_int(0, f.width), rng.next_int(0, f.height))
		if f.is_walkable(c):
			return c
	return Vector2i.ZERO


# --- Dir8 -------------------------------------------------------------------------------------------------------

func test_dir8_orders_are_unity_mapped_to_y_down() -> void:
	assert_eq(Dir8.ALL8, _cells([[1, 0], [1, -1], [0, -1], [-1, -1], [-1, 0], [-1, 1], [0, 1], [1, 1]]), "ALL8")
	assert_eq(Dir8.CARDINAL4, _cells([[1, 0], [0, -1], [-1, 0], [0, 1]]), "CARDINAL4")
	assert_eq(Dir8.N, Vector2i(0, -1), "north is up (y-down)")
	assert_eq([Dir8.E, Dir8.NE, Dir8.N, Dir8.NW, Dir8.W, Dir8.SW, Dir8.S, Dir8.SE], Dir8.ALL8, "named constants")


func test_dir8_helpers() -> void:
	assert_eq(Dir8.chebyshev(Vector2i(0, 0), Vector2i(3, -5)), 5, "chebyshev")
	assert_eq(Dir8.chebyshev(Vector2i(2, 2), Vector2i(2, 2)), 0, "chebyshev to self")
	assert_false(Dir8.is_adjacent(Vector2i(4, 4), Vector2i(4, 4)), "a cell is not its own neighbour")
	assert_true(Dir8.is_adjacent(Vector2i(4, 4), Vector2i(5, 3)), "diagonal neighbour")
	assert_true(Dir8.is_adjacent(Vector2i(4, 4), Vector2i(4, 5)), "orthogonal neighbour")
	assert_false(Dir8.is_adjacent(Vector2i(4, 4), Vector2i(6, 4)), "two cells away")
	assert_eq(Dir8.sign_dir(Vector2i(5, -1)), Dir8.NE, "(5, -1) is NE (sign based)")
	assert_eq(Dir8.sign_dir(Vector2i(0, -3)), Dir8.N, "(0, -3) is N")
	assert_eq(Dir8.sign_dir(Vector2i.ZERO), Vector2i.ZERO, "no direction")
	for d in Dir8.ALL8:
		assert_eq(Dir8.is_diagonal(d), d.x != 0 and d.y != 0, "is_diagonal %s" % d)
	assert_false(Dir8.is_diagonal(Vector2i.ZERO), "zero is not diagonal")


# --- Pathfinder: Unity's SpatialTests and golden rows ------------------------------------------------------------

func test_astar_finds_path_on_open_grid() -> void:
	var f := GridFloor.new(10, 10)
	var path: Variant = _path(f, Vector2i(0, 0), Vector2i(5, 0))
	assert_not_null(path, "found")
	if path != null:
		var cells: Array[Vector2i] = path
		assert_true(cells.size() > 0, "non-empty")
		assert_eq(cells[cells.size() - 1], Vector2i(5, 0), "ends on the goal")
	_assert_path(f, Vector2i(0, 0), Vector2i(5, 0), [[1, 0], [2, 0], [3, 0], [4, 0], [5, 0]])


func test_astar_returns_false_when_fully_walled_off() -> void:
	var f := GridFloor.new(5, 5)
	for y in 5:
		f.wall(2, y)
	assert_null(_path(f, Vector2i(0, 0), Vector2i(4, 0)), "no path through a full wall")


func test_astar_open_grid_goldens() -> void:
	var f := GridFloor.new(10, 10)
	_assert_path(f, Vector2i(0, 0), Vector2i(2, 1), [[1, 0], [2, 1]])
	_assert_path(f, Vector2i(0, 0), Vector2i(1, 2), [[0, 1], [1, 2]])
	_assert_path(f, Vector2i(0, 0), Vector2i(4, 2), [[1, 0], [2, 0], [3, 1], [4, 2]])
	_assert_path(f, Vector2i(5, 5), Vector2i(2, 4), [[4, 4], [3, 4], [2, 4]])
	_assert_path(f, Vector2i(5, 5), Vector2i(2, 6), [[4, 5], [3, 5], [2, 6]])
	_assert_path(f, Vector2i(2, 2), Vector2i(7, 7), [[3, 3], [4, 4], [5, 5], [6, 6], [7, 7]])
	_assert_path(f, Vector2i(1, 8), Vector2i(8, 3), [[2, 8], [3, 8], [4, 7], [5, 6], [6, 5], [7, 4], [8, 3]])


func test_astar_matches_unity_goldens_mirrored_to_y_down() -> void:
	var f := GridFloor.new(10, 10)
	_assert_path(f, Vector2i(0, 9), Vector2i(5, 9), [[1, 9], [2, 9], [3, 9], [4, 9], [5, 9]])
	_assert_path(f, Vector2i(0, 9), Vector2i(2, 8), [[1, 9], [2, 8]])
	_assert_path(f, Vector2i(0, 9), Vector2i(1, 7), [[1, 8], [1, 7]])
	_assert_path(f, Vector2i(0, 9), Vector2i(4, 7), [[1, 9], [2, 9], [3, 8], [4, 7]])
	_assert_path(f, Vector2i(5, 4), Vector2i(2, 5), [[4, 4], [3, 4], [2, 5]])
	# Unity: 5x5, walls at x = 2 for y = 0..3, (0,0) -> (4,0), mirrored.
	var walled := GridFloor.new(5, 5)
	for y in range(1, 5):
		walled.wall(2, y)
	_assert_path(walled, Vector2i(0, 4), Vector2i(4, 4),
			[[1, 3], [1, 2], [1, 1], [1, 0], [2, 0], [3, 0], [3, 1], [3, 2], [3, 3], [4, 4]])


func test_astar_from_equals_goal_is_an_empty_path() -> void:
	var f := GridFloor.new(10, 10)
	var out: Array[Vector2i] = [Vector2i(9, 9)]
	assert_true(Pathfinder.find_path(f, Vector2i(5, 5), Vector2i(5, 5), Callable(), false, out), "found")
	assert_eq(out.size(), 0, "empty and cleared")


func test_astar_refuses_corner_cutting() -> void:
	var both := GridFloor.new(3, 3)
	both.wall(1, 0)
	both.wall(0, 1)
	assert_null(_path(both, Vector2i(0, 0), Vector2i(1, 1)), "both sides walled: no diagonal and no way around")
	var one := GridFloor.new(3, 3)
	one.wall(1, 0)
	_assert_path(one, Vector2i(0, 0), Vector2i(1, 1), [[0, 1], [1, 1]])
	var other := GridFloor.new(3, 3)
	other.wall(0, 1)
	_assert_path(other, Vector2i(0, 0), Vector2i(1, 1), [[1, 0], [1, 1]])


func test_astar_corner_rule_ignores_entities() -> void:
	var f := GridFloor.new(3, 3)
	var sides := func(c: Vector2i) -> bool: return c == Vector2i(1, 0) or c == Vector2i(0, 1)
	_assert_path(f, Vector2i(0, 0), Vector2i(1, 1), [[1, 1]], sides)


func test_astar_blocked_goal() -> void:
	var f := GridFloor.new(10, 10)
	var occupied := func(c: Vector2i) -> bool: return c == Vector2i(3, 0)
	assert_null(_path(f, Vector2i(0, 0), Vector2i(3, 0), occupied, false), "occupied goal refused")
	_assert_path(f, Vector2i(0, 0), Vector2i(3, 0), [[1, 0], [2, 0], [3, 0]], occupied, true)


func test_astar_goal_must_be_walkable_terrain() -> void:
	var f := GridFloor.new(10, 10)
	f.wall(3, 0)
	assert_null(_path(f, Vector2i(0, 0), Vector2i(3, 0), Callable(), true), "a wall goal, even if occupied is allowed")


func test_astar_detours_around_blockers_with_exact_ties() -> void:
	# From (1,1) the east step (2,1) and the north-east step (2,0) cost exactly the same: the earlier-inserted east
	# wins. Unity's float32 sums broke this tie the other way ((1,1), (2,0), (3,0)).
	var f := GridFloor.new(10, 10)
	var blocker := func(c: Vector2i) -> bool: return c == Vector2i(1, 0)
	_assert_path(f, Vector2i(0, 0), Vector2i(3, 0), [[1, 1], [2, 1], [3, 0]], blocker)


func test_astar_maze_paths() -> void:
	var f := GridFloor.from_rows(MAZE)
	_assert_path(f, Vector2i(3, 4), Vector2i(5, 4), [[3, 3], [4, 3], [5, 3], [5, 4]])
	_assert_path(f, Vector2i(1, 1), Vector2i(7, 5),
			[[2, 1], [3, 1], [4, 1], [5, 1], [6, 1], [7, 1], [7, 2], [7, 3], [7, 4], [7, 5]])
	_assert_path(f, Vector2i(7, 5), Vector2i(1, 5),
			[[6, 5], [5, 5], [5, 4], [5, 3], [4, 3], [3, 3], [3, 4], [3, 5], [2, 5], [1, 5]])


func test_astar_expansion_limit() -> void:
	var f := GridFloor.new(10, 10)
	assert_null(_path(f, Vector2i(0, 0), Vector2i(5, 0), Callable(), false, 4), "4 expansions are not enough")
	_assert_path(f, Vector2i(0, 0), Vector2i(5, 0), [[1, 0], [2, 0], [3, 0], [4, 0], [5, 0]])
	var out: Array[Vector2i] = []
	assert_true(Pathfinder.find_path(f, Vector2i(0, 0), Vector2i(5, 0), Callable(), false, out, 5), "5 are enough")


func test_astar_bad_input() -> void:
	var f := GridFloor.new(5, 5)
	var out: Array[Vector2i] = [Vector2i(1, 1)]
	assert_false(Pathfinder.find_path(f, Vector2i(-1, 0), Vector2i(2, 2), Callable(), false, out), "start outside")
	assert_eq(out.size(), 0, "cleared")
	out.append(Vector2i(1, 1))
	assert_false(Pathfinder.find_path(f, Vector2i(0, 0), Vector2i(5, 0), Callable(), false, out), "goal outside")
	assert_eq(out.size(), 0, "cleared")
	assert_false(Pathfinder.find_path(null, Vector2i(0, 0), Vector2i(1, 0), Callable(), false, out), "no floor")


func test_astar_start_cell_is_never_tested() -> void:
	var f := GridFloor.new(5, 5)
	f.wall(0, 0)
	var on_start := func(c: Vector2i) -> bool: return c == Vector2i(0, 0)
	_assert_path(f, Vector2i(0, 0), Vector2i(3, 0), [[1, 0], [2, 0], [3, 0]], on_start)


func test_astar_is_deterministic() -> void:
	var rng := SeededRng.new(77)
	var f := _random_floor(rng, 20, 20, 0.25)
	for i in 20:
		var a := _random_open_cell(rng, f)
		var b := _random_open_cell(rng, f)
		assert_eq(_path(f, a, b), _path(f, a, b), "query %d repeats" % i)


func test_astar_paths_are_valid_and_optimal() -> void:
	var rng := SeededRng.new(2026)
	var queries := 0
	for map_index in 12:
		var f := _random_floor(rng, 12, 12, 0.28)
		var occupied: Dictionary[Vector2i, bool] = {}
		for _i in 4:
			occupied[_random_open_cell(rng, f)] = true
		var blocked := func(c: Vector2i) -> bool: return occupied.has(c)
		for q in 4:
			var a := _random_open_cell(rng, f)
			var b := _random_open_cell(rng, f)
			var allow := q % 2 == 0
			var expected := _dijkstra(f, a, b, occupied, allow)
			var path: Variant = _path(f, a, b, blocked, allow)
			var label := "map %d query %d %s -> %s" % [map_index, q, a, b]
			queries += 1
			if path == null:
				assert_eq(expected, Vector2i(-1, -1), label + ": unreachable")
				continue
			assert_eq(_path_steps(f, a, b, path, occupied, allow, label), expected, label + ": optimal step counts")
	assert_eq(queries, 48, "every query ran")


# Wave 5 (the appendix_play finding: a queued chaser's failing search cost about 10 ms): the packed search returns
# exactly what the search it replaced returned, path for path, on random floors up to 28 x 28 with entity blockers,
# both goal rules, walled and blocked goals, and expansion limits that cut searches off (the chase's 512 among them).
func test_astar_matches_the_reference_search() -> void:
	var rng := SeededRng.new(5150)
	var queries := 0
	var found := 0
	var cut_or_failed := 0
	for map_index in 36:
		var f := _random_floor(rng, rng.next_int(5, 29), rng.next_int(5, 29), 0.12 + 0.06 * (map_index % 5))
		var plain := DungeonFloor.new(0, f.width, f.height)
		for y in f.height:
			for x in f.width:
				if f.is_walkable(Vector2i(x, y)):
					plain.set_terrain(Vector2i(x, y), DungeonFloor.TERRAIN_FLOOR)
		var occupied: Dictionary[Vector2i, bool] = {}
		for _i in rng.next_int(0, 14):
			occupied[_random_open_cell(rng, f)] = true
		var blocked := func(c: Vector2i) -> bool: return occupied.has(c)
		for q in 12:
			var a := _random_open_cell(rng, f)
			var b := _random_open_cell(rng, f) if q % 6 != 5 else Vector2i(rng.next_int(0, f.width),
					rng.next_int(0, f.height))
			var allow := q % 4 != 3
			var limits: Array[int] = [Pathfinder.MAX_EXPLORED, EnemyBrain.CHASE_MAX_EXPLORED, 40, 6]
			var limit := limits[q % 4]
			var test_blocked := Callable() if q % 3 == 0 else blocked
			if q % 4 == 1:
				# A goal in a pocket: entities on every neighbour (a sealed goal), or on all but one (a way in).
				var sealing := occupied.duplicate()
				for k in 8:
					if q % 8 != 5 or k != map_index % 8:
						sealing[b + Dir8.ALL8[k]] = true
				test_blocked = func(c: Vector2i) -> bool: return sealing.has(c)
			var expected: Array[Vector2i] = []
			var actual: Array[Vector2i] = []
			var expected_ok := ReferenceAStar.find_path(f, a, b, test_blocked, allow, expected, limit)
			var actual_ok := Pathfinder.find_path(f, a, b, test_blocked, allow, actual, limit)
			var label := "map %d query %d %s -> %s (allow %s, limit %d)" % [map_index, q, a, b, allow, limit]
			assert_eq(actual_ok, expected_ok, label + ": the same answer")
			assert_eq(actual, expected, label + ": the same path")
			# The real floor class reads its terrain bytes instead of asking is_walkable: the same result.
			var plain_path: Array[Vector2i] = []
			assert_eq(Pathfinder.find_path(plain, a, b, test_blocked, allow, plain_path, limit), expected_ok,
					label + ": the same answer on a DungeonFloor")
			assert_eq(plain_path, expected, label + ": the same path on a DungeonFloor")
			queries += 1
			if expected_ok:
				found += 1
			else:
				cut_or_failed += 1
	assert_eq(queries, 36 * 12, "every query ran")
	assert_true(found > 100 and cut_or_failed > 40, "both outcomes were compared: %d found, %d not" % [found,
			cut_or_failed])


# Checks every step of [param path] and returns its (orthogonal, diagonal) step counts.
func _path_steps(f: GridFloor, a: Vector2i, b: Vector2i, path: Array[Vector2i], occupied: Dictionary[Vector2i, bool],
		allow: bool, label: String) -> Vector2i:
	var counts := Vector2i.ZERO
	var previous := a
	if a != b:
		assert_eq(path[path.size() - 1], b, label + ": ends on the goal")
	for c in path:
		assert_true(Dir8.is_adjacent(previous, c), label + ": adjacent step to %s" % c)
		assert_true(f.is_walkable(c), label + ": walkable %s" % c)
		assert_true(not occupied.has(c) or (allow and c == b), label + ": not blocked %s" % c)
		if Dir8.is_diagonal(c - previous):
			assert_true(f.is_walkable(Vector2i(c.x, previous.y)) and f.is_walkable(Vector2i(previous.x, c.y)),
					label + ": no corner cutting at %s" % c)
			counts.y += 1
		else:
			counts.x += 1
		previous = c
	return counts


# The optimal (orthogonal, diagonal) step counts from a to b under the same rules, or (-1, -1) when unreachable.
# Plain O(n^2) Dijkstra over exact costs; independent of the Pathfinder's heap and tie-breaking.
static func _dijkstra(f: GridFloor, a: Vector2i, b: Vector2i, occupied: Dictionary[Vector2i, bool],
		allow: bool) -> Vector2i:
	if a == b:
		return Vector2i.ZERO
	if not f.is_walkable(b) or (occupied.has(b) and not allow):
		return Vector2i(-1, -1)
	var best: Dictionary[Vector2i, Vector2i] = {a: Vector2i.ZERO}
	var done: Dictionary[Vector2i, bool] = {}
	while true:
		var current := Vector2i(-1, -1)
		var current_cost := INF
		for c: Vector2i in best:
			var cost := best[c].x + best[c].y * Pathfinder.DIAGONAL_COST
			if not done.has(c) and cost < current_cost:
				current = c
				current_cost = cost
		if current == Vector2i(-1, -1):
			return Vector2i(-1, -1)
		if current == b:
			return best[b]
		done[current] = true
		for d in Dir8.ALL8:
			var n := current + d
			if not f.is_walkable(n) or done.has(n) or (occupied.has(n) and not (allow and n == b)):
				continue
			var diagonal := Dir8.is_diagonal(d)
			if diagonal and (not f.is_walkable(Vector2i(n.x, current.y)) or not f.is_walkable(Vector2i(current.x, n.y))):
				continue
			var counts: Vector2i = best[current] + (Vector2i(0, 1) if diagonal else Vector2i(1, 0))
			var new_cost := counts.x + counts.y * Pathfinder.DIAGONAL_COST
			if not best.has(n) or new_cost < best[n].x + best[n].y * Pathfinder.DIAGONAL_COST:
				best[n] = counts
	return Vector2i(-1, -1)


# --- LineOfSight ------------------------------------------------------------------------------------------------

func test_los_blocked_by_wall_clear_without() -> void:
	var f := GridFloor.new(5, 5)
	assert_true(LineOfSight.visible(f, Vector2i(0, 0), Vector2i(4, 0)), "clear")
	f.wall(2, 0)
	assert_false(LineOfSight.visible(f, Vector2i(0, 0), Vector2i(4, 0)), "blocked by a wall")
	assert_false(LineOfSight.visible(f, Vector2i(4, 0), Vector2i(0, 0)), "blocked both ways")


func test_los_golden_one_way_traces() -> void:
	# foundation spec §3.6, offset by (6, 6) so negative offsets stay in bounds; the floor is open, so every
	# intermediate cell is asked about, in walking order.
	var traces: Array = [
		[[0, 0], [2, 1], [[1, 0]]], [[2, 1], [0, 0], [[1, 1]]], [[0, 0], [1, 2], [[0, 1]]], [[1, 2], [0, 0], [[1, 1]]],
		[[0, 0], [4, 1], [[1, 0], [2, 0], [3, 1]]], [[4, 1], [0, 0], [[3, 1], [2, 1], [1, 0]]],
		[[0, 0], [4, 2], [[1, 0], [2, 1], [3, 1]]], [[4, 2], [0, 0], [[3, 2], [2, 1], [1, 1]]],
		[[0, 0], [3, 3], [[1, 1], [2, 2]]], [[0, 0], [5, 3], [[1, 1], [2, 1], [3, 2], [4, 2]]],
		[[5, 3], [0, 0], [[4, 2], [3, 2], [2, 1], [1, 1]]], [[0, 0], [-3, 2], [[-1, 1], [-2, 1]]],
		[[-3, 2], [0, 0], [[-2, 1], [-1, 1]]], [[0, 0], [4, 0], [[1, 0], [2, 0], [3, 0]]],
		[[0, 0], [-2, -5], [[0, -1], [-1, -2], [-1, -3], [-2, -4]]], [[0, 0], [1, 1], []],
	]
	var offset := Vector2i(6, 6)
	var f := GridFloor.new(14, 14)
	for t: Array in traces:
		var a := Vector2i(t[0][0], t[0][1]) + offset
		var b := Vector2i(t[1][0], t[1][1]) + offset
		var expected: Array[Vector2i] = []
		for c in _cells(t[2]):
			expected.append(c + offset)
		f.asked.clear()
		assert_true(LineOfSight.trace(f, a, b), "open trace %s -> %s" % [a - offset, b - offset])
		assert_eq(f.asked, expected, "cells tested %s -> %s" % [a - offset, b - offset])


func test_los_symmetric_where_bresenham_is_not() -> void:
	var f := GridFloor.new(4, 3)
	f.wall(1, 0)
	assert_false(LineOfSight.trace(f, Vector2i(0, 0), Vector2i(2, 1)), "A -> B passes the wall")
	assert_true(LineOfSight.trace(f, Vector2i(2, 1), Vector2i(0, 0)), "B -> A passes (1, 1)")
	assert_true(LineOfSight.visible(f, Vector2i(0, 0), Vector2i(2, 1)), "A sees B")
	assert_true(LineOfSight.visible(f, Vector2i(2, 1), Vector2i(0, 0)), "B sees A")
	f.wall(1, 1)
	assert_false(LineOfSight.visible(f, Vector2i(0, 0), Vector2i(2, 1)), "both lines blocked")
	assert_false(LineOfSight.visible(f, Vector2i(2, 1), Vector2i(0, 0)), "both lines blocked, reversed")


func test_los_is_symmetric_on_random_floors() -> void:
	var rng := SeededRng.new(4096)
	for map_index in 6:
		var f := _random_floor(rng, 12, 12, 0.3)
		for i in 60:
			var a := Vector2i(rng.next_int(0, 12), rng.next_int(0, 12))
			var b := Vector2i(rng.next_int(0, 12), rng.next_int(0, 12))
			var ab := LineOfSight.visible(f, a, b)
			assert_eq(ab, LineOfSight.visible(f, b, a), "map %d pair %d %s %s symmetric" % [map_index, i, a, b])
			assert_eq(ab, LineOfSight.trace(f, a, b) or LineOfSight.trace(f, b, a), "union of both traces")


func test_los_endpoints_and_neighbours() -> void:
	var f := GridFloor.new(5, 5)
	f.wall(0, 0)
	f.wall(2, 0)
	f.wall(1, 0)
	f.wall(0, 1)
	assert_true(LineOfSight.visible(f, Vector2i(0, 0), Vector2i(1, 1)), "diagonal neighbours between walls")
	assert_true(LineOfSight.visible(f, Vector2i(0, 0), Vector2i(1, 0)), "two adjacent walls")
	assert_true(LineOfSight.visible(f, Vector2i(2, 0), Vector2i(2, 2)), "a wall endpoint is never tested")
	assert_true(LineOfSight.visible(f, Vector2i(3, 3), Vector2i(3, 3)), "a cell sees itself")
	f.asked.clear()
	LineOfSight.visible(f, Vector2i(1, 1), Vector2i(4, 4))
	assert_false(f.asked.has(Vector2i(1, 1)) or f.asked.has(Vector2i(4, 4)), "endpoints never asked")


func test_los_diagonal_gaps_are_see_through() -> void:
	var f := GridFloor.new(4, 4)
	f.wall(1, 0)
	f.wall(0, 1)
	assert_true(LineOfSight.visible(f, Vector2i(0, 0), Vector2i(2, 2)), "only (1, 1) lies between")


func test_los_sight_blocking_floor() -> void:
	var f := GridFloor.new(6, 3)
	f.smoke[Vector2i(2, 0)] = true
	assert_false(LineOfSight.visible(f, Vector2i(0, 0), Vector2i(4, 0)), "a sight blocker on a floor cell blocks")
	assert_true(LineOfSight.visible(f, Vector2i(0, 0), Vector2i(2, 0)), "but is itself visible")
	var ignore_smoke := func(c: Vector2i) -> bool: return not f.is_walkable(c)
	assert_true(LineOfSight.visible_with(Vector2i(0, 0), Vector2i(4, 0), ignore_smoke), "a custom blocking test")
	assert_false(LineOfSight.trace_with(Vector2i(0, 0), Vector2i(4, 0), f.blocks_sight), "trace_with")


func test_los_bad_input() -> void:
	var f := GridFloor.new(5, 5)
	assert_false(LineOfSight.visible(f, Vector2i(-1, 0), Vector2i(2, 2)), "outside")
	assert_false(LineOfSight.visible(f, Vector2i(2, 2), Vector2i(5, 2)), "outside")
	assert_false(LineOfSight.visible(f, Vector2i(9, 9), Vector2i(9, 9)), "the same cell, outside")
	assert_false(LineOfSight.trace(f, Vector2i(0, 0), Vector2i(0, 7)), "trace outside")
	assert_false(LineOfSight.visible(null, Vector2i(0, 0), Vector2i(1, 0)), "no floor")
	assert_false(LineOfSight.trace(null, Vector2i(0, 0), Vector2i(1, 0)), "no floor")


# --- Fov --------------------------------------------------------------------------------------------------------

func test_fov_open_disc() -> void:
	var f := GridFloor.new(20, 20)
	var mask := Fov.compute(f, Vector2i(10, 10), 8)
	assert_eq(mask.size(), 400, "one byte per cell")
	assert_eq(_count(mask), 225, "cells with dx^2 + dy^2 <= 72")
	assert_eq(mask[10 * 20 + 18], 1, "(18, 10): 8 along the axis")
	assert_eq(mask[13 * 20 + 18], 0, "(18, 13): 73 > 72")
	assert_eq(mask[16 * 20 + 16], 1, "(16, 16): 6 along the diagonal")
	assert_eq(mask[15 * 20 + 17], 0, "(17, 15): 74 > 72")
	assert_eq(mask[2 * 20 + 10], 1, "(10, 2): up")
	assert_eq(mask[10 * 20 + 2], 1, "(2, 10): left")


func test_fov_room_with_a_pillar() -> void:
	var f := GridFloor.from_rows(ROOM)
	var expected: Array[String] = [
		"11111111...",
		"1111111....",
		"11111.....1",
		"11111.11111",
		"11111111111",
		"11111111111",
		"1111111....",
	]
	assert_eq(_rows_of(Fov.compute(f, Vector2i(2, 4), 8), 11, 7), expected, "radius 8 (the walls in sight are lit)")
	var small: Array[String] = [
		"...........",
		".111.......",
		"11111......",
		"11111......",
		"111111.....",
		"111111.....",
		"11111......",
	]
	assert_eq(_rows_of(Fov.compute(f, Vector2i(2, 4), 3), 11, 7), small, "radius 3")


func test_fov_reveal_walls() -> void:
	var room := GridFloor.from_rows(ROOM)
	var expected: Array[String] = [
		"11111111...",
		"1111111....",
		"11111.....1",
		"11111.11111",
		"11111111111",
		"11111111111",
		"11111111111",
	]
	assert_eq(_rows_of(Fov.compute(room, Vector2i(2, 4), 8, true), 11, 7), expected, "the shallow bottom wall")
	var corridor := GridFloor.from_rows(CORRIDOR)
	var plain: Array[String] = ["1111......", "1111111111", "1111......", "..........", ".........."]
	assert_eq(_rows_of(Fov.compute(corridor, Vector2i(1, 1), 8), 10, 5), plain, "plain line of sight")
	var revealed: Array[String] = ["1111111111", "1111111111", "11111.1111", "..........", ".........."]
	assert_eq(_rows_of(Fov.compute(corridor, Vector2i(1, 1), 8, true), 10, 5), revealed,
			"corridor walls revealed, the unseen door gap stays dark")


# Review 2026-10-26 (reported by M11): in a 14x11 walled arena with the hero at (6, 5), reveal_walls lit the corner
# (0, 0) but not (13, 0). (13, 0) lies outside the radius-8 disc (49 + 25 = 74 > 72) although it closes the outline
# of a room seen whole; the pass only looked at the walls of the disc. Checked on the real DungeonFloor, as the run
# calls it, and on the test floor.
func test_fov_reveal_walls_closes_an_off_centre_room() -> void:
	var rows: Array[String] = []
	for y in 11:
		rows.append("##############" if y == 0 or y == 10 else "#............#")
	var real := DungeonFloor.from_text(rows)
	var plain := Fov.compute(real, Vector2i(6, 5), 8)
	assert_eq(plain[0 * 14 + 13], 0, "(13, 0) lies outside the disc")
	assert_eq(plain[0 * 14 + 0], 1, "(0, 0) lies inside it")
	for arena: DungeonFloor in [real, _arena(14, 11)]:
		assert_eq(_count(Fov.compute(arena, Vector2i(6, 5), 8, true)), 14 * 11, "the review case: all four corners")
		assert_eq(_count(Fov.compute(arena, Vector2i(7, 5), 8, true)), 14 * 11, "the mirrored hero")
		assert_eq(_count(Fov.compute(arena, Vector2i(6, 4), 8, true)), 14 * 11,
				"(13, 9), a side wall outside the disc, and the corner (13, 10) behind it")
	# A long low room cut by the radius: the floor is lit on x 6..22 in every row, the top and bottom walls are in the
	# disc on x 7..21 only (8^2 + 3^2 = 73 > 72), and the walls above and below the lit floor are revealed all the way;
	# (5, 0) touches the lit (6, 1) only past the unseen floor (5, 1), so the outline stops there.
	var wide := _arena(30, 7)
	var row := "......11111111111111111......."
	var expected: Array[String] = [row, row, row, row, row, row, row]
	assert_eq(_rows_of(Fov.compute(wide, Vector2i(14, 3), 8, true), 30, 7), expected,
			"the walls above and below the lit floor, one step past the disc")
	assert_eq(Fov.compute(wide, Vector2i(14, 3), 8)[6], 0, "(6, 0) lies outside the disc")


# The revealed set has the grid's symmetries: in an arena symmetric about both axes, the mask seen from a cell is the
# mirror image of the mask seen from the mirrored cell; in a square arena symmetric about its diagonal, the mask seen
# from (x, y) is the transpose of the mask seen from (y, x). Every interior origin, both reflections and the flip.
func test_fov_reveal_walls_is_symmetric() -> void:
	for size: Vector2i in [Vector2i(14, 11), Vector2i(19, 13)]:
		var arena := _arena(size.x, size.y)
		for pillar: Vector2i in [Vector2i(4, 3), Vector2i(size.x - 5, 3), Vector2i(4, size.y - 4),
				Vector2i(size.x - 5, size.y - 4)]:
			arena.wall(pillar.x, pillar.y)
		for y in range(1, size.y - 1):
			for x in range(1, size.x - 1):
				var origin := Vector2i(x, y)
				if not arena.is_walkable(origin):
					continue
				var mask := Fov.compute(arena, origin, 8, true)
				var flipped_x := Fov.compute(arena, Vector2i(size.x - 1 - x, y), 8, true)
				var flipped_y := Fov.compute(arena, Vector2i(x, size.y - 1 - y), 8, true)
				for cy in size.y:
					for cx in size.x:
						var v := mask[cy * size.x + cx]
						if v != flipped_x[cy * size.x + size.x - 1 - cx] or v != flipped_y[(size.y - 1 - cy) * size.x + cx]:
							fail("%s from %s: cell (%d, %d) is not mirrored" % [size, origin, cx, cy])
							return
	var square := _arena(15, 15)
	for pillar: Vector2i in [Vector2i(3, 3), Vector2i(9, 4), Vector2i(4, 9), Vector2i(11, 11), Vector2i(6, 12),
			Vector2i(12, 6)]:
		square.wall(pillar.x, pillar.y)
	for y in range(1, 14):
		for x in range(1, 14):
			if not square.is_walkable(Vector2i(x, y)):
				continue
			var mask := Fov.compute(square, Vector2i(x, y), 8, true)
			var flipped := Fov.compute(square, Vector2i(y, x), 8, true)
			for cy in 15:
				for cx in 15:
					if mask[cy * 15 + cx] != flipped[cx * 15 + cy]:
						fail("from (%d, %d): cell (%d, %d) is not transposed" % [x, y, cx, cy])
						return


# A long corridor seen down its length. The radius-8 disc ends at the floor cell (1, 3); the side walls beyond it
# touch only that cell's corner, past the unseen floor (1, 2), so they stay dark. A dead end one step past the radius
# borders the lit cell and is revealed, with the two corners that close it.
func test_fov_reveal_walls_at_the_edge_of_the_disc() -> void:
	var rows: Array[String] = ["###"]
	for _i in 11:
		rows.append("#.#")
	rows.append("###")
	var corridor := GridFloor.from_rows(rows)
	var lit: Array[String] = ["...", "...", "..."]
	for _i in 10:
		lit.append("111")
	assert_eq(_rows_of(Fov.compute(corridor, Vector2i(1, 11), 8, true), 3, 13), lit,
			"no side wall beyond the last lit floor cell")
	corridor.wall(1, 2)
	lit[2] = "111"
	assert_eq(_rows_of(Fov.compute(corridor, Vector2i(1, 11), 8, true), 3, 13), lit,
			"a dead end 9 cells away and its two corners")


# Around a corridor bend: line of sight misses the bend cell (8, 2) and the wall (9, 2) across it, which touches the
# lit cell (8, 1) only diagonally, past that unseen open cell. It stays dark (the old 8-way rule lit it, a lit wall
# beside a dark gap); the corner (9, 0) and the bend's near wall (7, 2) are revealed.
func test_fov_reveal_walls_hides_walls_past_an_unseen_corner() -> void:
	var rows: Array[String] = ["##########", "#........#", "########.#", "########.#", "##########"]
	var bend := GridFloor.from_rows(rows)
	var plain: Array[String] = ["1111......", "1111111111", "1111......", "..........", ".........."]
	assert_eq(_rows_of(Fov.compute(bend, Vector2i(1, 1), 8), 10, 5), plain, "line of sight alone")
	var expected: Array[String] = ["1111111111", "1111111111", "11111111..", "..........", ".........."]
	assert_eq(_rows_of(Fov.compute(bend, Vector2i(1, 1), 8, true), 10, 5), expected, "the far side of the bend")


# At radius 0 only the origin passes line of sight, and reveal_walls adds the walls around it; a sight blocker on a
# lit cell (smoke, a pillar entity) is not open sight, so a wall touching only it stays dark.
func test_fov_reveal_walls_small_radius_and_blockers() -> void:
	var rows: Array[String] = ["#####", "#...#", "#...#", "#...#", "#####"]
	var f := GridFloor.from_rows(rows)
	var at_zero: Array[String] = [".....", ".....", "..1..", ".....", "....."]
	assert_eq(_rows_of(Fov.compute(f, Vector2i(2, 2), 0, true), 5, 5), at_zero, "no wall touches the origin")
	var corner: Array[String] = ["11...", "11...", ".....", ".....", "....."]
	assert_eq(_rows_of(Fov.compute(f, Vector2i(1, 1), 0, true), 5, 5), corner, "the walls around a corner origin")
	var narrow := GridFloor.from_rows(["#####", "#...#", "#####"])
	narrow.smoke[Vector2i(3, 1)] = true
	var smoked: Array[String] = ["1111.", "1111.", "1111."]
	assert_eq(_rows_of(Fov.compute(narrow, Vector2i(1, 1), 2, true), 5, 3), smoked,
			"(4, 1) touches only the smoke cell: dark")


# Fov.compute with reveal_walls against the rule written out directly over the whole floor, on random floors with a
# sight blocker, random radii and origins near the edges.
func test_fov_reveal_walls_matches_its_definition() -> void:
	var rng := SeededRng.new(77)
	for map_index in 16:
		var f := _random_floor(rng, 17, 13, 0.25 + 0.05 * (map_index % 4))
		f.smoke[_random_open_cell(rng, f)] = true
		var origin := _random_open_cell(rng, f)
		var radius := rng.next_int(0, 10)
		var actual := Fov.compute(f, origin, radius, true)
		var expected := _reference_fov(f, origin, radius)
		if actual != expected:
			fail("map %d, origin %s, radius %d:\n%s\nexpected\n%s" % [map_index, origin, radius,
					"\n".join(_rows_of(actual, f.width, f.height)), "\n".join(_rows_of(expected, f.width, f.height))])
			return


# Wave 5: a plain DungeonFloor's sight cache is read from its terrain bytes and its entities in one pass instead of
# one blocks_sight call per cell. On random floors with living and dead sight blockers (pillars), it gives exactly
# the mask the cell-by-cell path gives on the same layout drawn as a GridFloor (a living pillar as smoke), with and
# without reveal_walls, and the plain mask is LineOfSight's rule over the disc.
func test_fov_on_a_dungeon_floor_matches_the_cell_by_cell_cache() -> void:
	var rng := SeededRng.new(1729)
	for map_index in 24:
		var f := _random_floor(rng, rng.next_int(6, 29), rng.next_int(6, 29), 0.2 + 0.05 * (map_index % 4))
		var plain := DungeonFloor.new(0, f.width, f.height)
		for y in f.height:
			for x in f.width:
				if f.is_walkable(Vector2i(x, y)):
					plain.set_terrain(Vector2i(x, y), DungeonFloor.TERRAIN_FLOOR)
		for i in 4:
			var pillar := Entity.new()
			pillar.blocks_sight = true
			pillar.cell = _random_open_cell(rng, f)
			if i == 3:
				pillar.life = Enums.LifeState.CORPSE  # a dead blocker no longer blocks
			else:
				f.smoke[pillar.cell] = true
			plain.occupancy.add(pillar)
		var origin := _random_open_cell(rng, f)
		var radius := rng.next_int(0, 11)
		for reveal: bool in [false, true]:
			var actual := Fov.compute(plain, origin, radius, reveal)
			var expected := Fov.compute(f, origin, radius, reveal)
			if actual != expected:
				fail("map %d, origin %s, radius %d, reveal %s:\n%s\nexpected\n%s" % [map_index, origin, radius, reveal,
						"\n".join(_rows_of(actual, f.width, f.height)), "\n".join(_rows_of(expected, f.width, f.height))])
				return
		var mask := Fov.compute(plain, origin, radius)
		for y in f.height:
			for x in f.width:
				var c := Vector2i(x, y)
				var d := c - origin
				var seen := d.x * d.x + d.y * d.y <= radius * (radius + 1) and LineOfSight.visible(plain, origin, c)
				if (mask[y * f.width + x] != 0) != seen:
					fail("map %d, origin %s, radius %d: cell %s should be %s" % [map_index, origin, radius, c, seen])
					return


# A walled w x h arena: floor inside a one-cell wall ring.
static func _arena(w: int, h: int) -> GridFloor:
	var f := GridFloor.new(w, h)
	for y in h:
		for x in w:
			if x == 0 or y == 0 or x == w - 1 or y == h - 1:
				f.wall(x, y)
	return f


# The reveal_walls rule from its definition (Fov's class description), over the whole floor: the line-of-sight disc,
# plus every terrain wall with an open-sight neighbour, orthogonal, or diagonal when neither side cell is an unseen
# open cell.
static func _reference_fov(f: GridFloor, origin: Vector2i, radius: int) -> PackedByteArray:
	var los := PackedByteArray()
	los.resize(f.width * f.height)
	for y in f.height:
		for x in f.width:
			var d := Vector2i(x, y) - origin
			if d.x * d.x + d.y * d.y <= radius * (radius + 1) and LineOfSight.visible(f, origin, Vector2i(x, y)):
				los[y * f.width + x] = 1
	var out := los.duplicate()
	for y in f.height:
		for x in f.width:
			var w := Vector2i(x, y)
			if los[y * f.width + x] != 0 or f.is_walkable(w):
				continue
			for d: Vector2i in Dir8.ALL8:
				var n := w + d
				if not f.in_bounds(n) or los[n.y * f.width + n.x] == 0 or f.blocks_sight(n):
					continue
				var a := Vector2i(n.x, y)
				var b := Vector2i(x, n.y)
				var a_shown := los[a.y * f.width + a.x] != 0 or not f.is_walkable(a)
				var b_shown := los[b.y * f.width + b.x] != 0 or not f.is_walkable(b)
				if d.x == 0 or d.y == 0 or (a_shown and b_shown):
					out[y * f.width + x] = 1
					break
	return out


func test_fov_clipped_at_the_edges() -> void:
	var f := GridFloor.new(10, 10)
	var mask := Fov.compute(f, Vector2i(1, 1), 3)
	assert_eq(_count(mask), 22, "a clipped disc")
	var expected: Array[String] = ["11111.....", "11111.....", "11111.....", "1111......", "111.......",
			"..........", "..........", "..........", "..........", ".........."]
	assert_eq(_rows_of(mask, 10, 10), expected, "shape")
	assert_eq(_count(Fov.compute(f, Vector2i(9, 9), 2)), 8, "the far corner")


func test_fov_degenerate_cases() -> void:
	var f := GridFloor.new(10, 10)
	var zero := Fov.compute(f, Vector2i(4, 4), 0)
	assert_eq(_count(zero), 1, "radius 0: the origin alone")
	assert_eq(zero[4 * 10 + 4], 1, "the origin")
	assert_eq(_count(Fov.compute(f, Vector2i(4, 4), -3)), 1, "a negative radius counts as 0")
	assert_eq(_count(Fov.compute(f, Vector2i(4, 4), 1)), 9, "radius 1: the 3x3 block")
	var outside := Fov.compute(f, Vector2i(-1, 4), 5)
	assert_eq(outside.size(), 100, "full size")
	assert_eq(_count(outside), 0, "an outside origin sees nothing")
	assert_eq(Fov.compute(null, Vector2i(0, 0), 5).size(), 0, "no floor")
	f.wall(4, 4)
	assert_eq(Fov.compute(f, Vector2i(4, 4), 0)[4 * 10 + 4], 1, "the origin is visible even in a wall")


func test_fov_asks_each_cell_once() -> void:
	var f := GridFloor.from_rows(ROOM)
	f.asked.clear()
	Fov.compute(f, Vector2i(5, 3), 2)
	assert_eq(f.asked.size(), 25, "the 5x5 box, once each")
	var unique: Dictionary[Vector2i, bool] = {}
	for c in f.asked:
		unique[c] = true
	assert_eq(unique.size(), 25, "no cell asked twice")
	f.asked.clear()
	Fov.compute(f, Vector2i(5, 3), 2, true)
	assert_eq(f.asked.size(), 25, "reveal_walls asks no more: the cache, and only the terrain of the cells around it")


func test_fov_agrees_with_line_of_sight() -> void:
	var rng := SeededRng.new(31)
	for map_index in 5:
		var f := _random_floor(rng, 16, 14, 0.3)
		f.smoke[_random_open_cell(rng, f)] = true
		var origin := _random_open_cell(rng, f)
		var radius := rng.next_int(2, 9)
		var mask := Fov.compute(f, origin, radius)
		for y in f.height:
			for x in f.width:
				var c := Vector2i(x, y)
				var d := c - origin
				var expected := d.x * d.x + d.y * d.y <= radius * (radius + 1) and LineOfSight.visible(f, origin, c)
				if (mask[y * f.width + x] != 0) != expected:
					fail("map %d, origin %s, radius %d: cell %s should be %s" % [map_index, origin, radius, c, expected])
					return
