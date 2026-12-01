class_name Pathfinder
extends RefCounted
## Unity's A* over a floor, kept for its deterministic tie-breaking (foundation spec §2.32, §3.5; dungeon_ai spec
## §3.13): 8-way in Dir8.ALL8 order, no corner cutting (DECISIONS G13), octile heuristic, the open list popped by the
## earliest-inserted lowest F, the goal tested on pop, and a path that excludes the start and includes the goal. The
## chase AI, its entity-ignoring fallback (G27) and click-to-travel (U2) share it. Never instantiated.
##
## Two deliberate differences from Unity (DECISIONS T1; foundation spec Q-PATH-1, Q-PATH-2), neither of which changes
## which paths are optimal:
## - Costs are exact. A node's cost is kept as its count of orthogonal and diagonal steps, and every g and F is
##   computed from integer totals as [code]orth + diag * DIAGONAL_COST[/code], so two routes of equal length tie
##   exactly and the earliest-inserted one wins. Unity summed float32 step by step, and rounding noise decided its
##   ties: about a quarter of its paths pick another equal-cost route. Comparisons stay exact while paths are shorter
##   than about 10^5 steps (a floor has at most a few thousand cells).
## - The open list is a binary heap ordered by (F, insertion number), which pops exactly what Unity's linear scan
##   popped. Stale duplicates of already-closed cells are skipped and not counted, so [constant MAX_EXPLORED] counts
##   real expansions. Re-expanding them changed nothing in Unity either, so the paths are identical.
##
## Only [method WorldMap.in_bounds] and [method WorldMap.is_walkable] are asked about terrain (a test floor may
## override just those two; the search covers the floor's width x height rectangle). The start cell is never tested:
## the mover stands on it.
##
## Speed (wave 5, the same results): the search runs over row-major cell indices (y * width + x) with packed arrays
## for the step counts, the predecessors and the closed set, and it asks is_walkable and the blocked test at most once
## per cell (the answers are cached for that search). A chase that explores a whole region before its entity-ignoring
## fallback decides (G27) used to cost about 10 ms on a 28 x 28 floor. The pop order, and so every path, is the one
## of the Vector2i-keyed search it replaced: tests/test_util_spatial.gd keeps that search as a reference and compares
## the two on random floors.

## BE phase B3 (GDD §18.8 "AI A*"): the AI's paths on the island search a window, the box of the mover and its target
## grown by [constant WINDOW_MARGIN] cells and clipped to the map ([method window_for]), first with
## [constant WINDOW_FIRST] expansions, then, when that cap stopped it, with [constant WINDOW_SECOND]
## ([method find_path_window]). The window's arrays are sized to the window, not the map, and reused from one search to
## the next (static scratch), so a 128 × 128 island costs what DD's 28 × 28 floors cost. Only BE's creatures use it
## (EnemyBrain.is_be): DD's run keeps [method find_path] and its paths.

## Proposed: the expansion limit of one search (Unity's maxExplored; a 28x28 floor never reaches it).
const MAX_EXPLORED := 4096
## BE phase B3 (GDD §18.8): the cells a search window adds around the mover-target box.
const WINDOW_MARGIN := 8
## BE phase B3 (GDD §18.8): the first expansion cap of a windowed AI search.
const WINDOW_FIRST := 512
## BE phase B3 (GDD §18.8): the second expansion cap, when the first one stopped the search.
const WINDOW_SECOND := 2048
## BE phase B3: [method find_path_in] found a path.
const FOUND := 0
## BE phase B3: [method find_path_in] proved there is no path inside the window.
const NO_PATH := 1
## BE phase B3: [method find_path_in] stopped at its expansion cap.
const CAPPED := 2
## Proposed: the cost factor of a diagonal step and of the octile heuristic.
const DIAGONAL_COST := 1.41421356

# BE phase B7b: the x and y steps of Dir8.ALL8, in its order (the windowed search reads them inline).
static var _dir_x: PackedInt32Array = _axis_of(0)
static var _dir_y: PackedInt32Array = _axis_of(1)

# After this many expansions without reaching the goal, a search checks once whether the goal is sealed in a pocket
# ([method _goal_sealed]): short searches never pay for the check.
const _POCKET_AFTER := 24
# The largest pocket [method _goal_sealed] proves sealed; a flood that finds more cells gives up (it cannot tell).
const _POCKET_LIMIT := 64


# The open list: a binary min-heap of cell indices keyed by (f, seq). seq is the insertion number, so equal F values
# pop in insertion order, exactly like Unity's "first index with the strictly smallest F" scan. The keys are unique,
# so the pop order depends only on what was pushed. Packed arrays and inlined comparisons keep a push or a pop cheap.
class _OpenHeap extends RefCounted:
	var _f: PackedFloat64Array = PackedFloat64Array()
	var _seq: PackedInt32Array = PackedInt32Array()
	var _cells: PackedInt32Array = PackedInt32Array()
	var _size: int = 0
	var _next_seq: int = 0

	func is_empty() -> bool:
		return _size == 0

	# BE phase B3: empties the heap for a new search, keeping its storage (the windowed search reuses one heap).
	func reset() -> void:
		_size = 0
		_next_seq = 0

	func push(cell: int, f: float) -> void:
		if _size == _cells.size():
			var grown := maxi(64, _size * 2)
			_f.resize(grown)
			_seq.resize(grown)
			_cells.resize(grown)
		var seq := _next_seq
		_next_seq += 1
		var i := _size
		_size += 1
		# Sift up: parents that come after the new entry move down until its slot is found.
		while i > 0:
			var parent := (i - 1) >> 1
			var parent_f := _f[parent]
			if parent_f < f or (parent_f == f and _seq[parent] < seq):
				break
			_f[i] = parent_f
			_seq[i] = _seq[parent]
			_cells[i] = _cells[parent]
			i = parent
		_f[i] = f
		_seq[i] = seq
		_cells[i] = cell

	func pop() -> int:
		var top := _cells[0]
		_size -= 1
		var last := _size
		if last == 0:
			return top
		var f := _f[last]
		var seq := _seq[last]
		var cell := _cells[last]
		var i := 0
		# Sift down the former last entry from the root.
		while true:
			var best := 2 * i + 1
			if best >= last:
				break
			var right := best + 1
			if right < last and (_f[right] < _f[best] or (_f[right] == _f[best] and _seq[right] < _seq[best])):
				best = right
			var best_f := _f[best]
			if best_f > f or (best_f == f and _seq[best] > seq):
				break
			_f[i] = best_f
			_seq[i] = _seq[best]
			_cells[i] = _cells[best]
			i = best
		_f[i] = f
		_seq[i] = seq
		_cells[i] = cell
		return top


## Finds a path from [param from_cell] to [param to_cell] on [param dfloor] and writes it into [param out_path]
## (cleared first; the start excluded, the goal included). Every cell must be in bounds and walkable terrain
## (WorldMap.is_walkable) and a diagonal step needs both orthogonal side cells to be walkable terrain (the corner
## rule ignores entities, like WorldMap.corner_ok). [param blocked]
## ([code]func(cell: Vector2i) -> bool[/code], true for a dynamic blocker such as an entity; an empty Callable blocks
## nothing) skips a cell, except the goal when [param allow_occupied_goal] is true; it is asked at most once per cell,
## so it must not change its answer during the search. Returns false when there is no path (or after
## [param max_explored] expansions); [param from_cell] == [param to_cell] returns true with an empty path.
## Out-of-bounds ends, a goal that is not walkable terrain, a blocked goal without [param allow_occupied_goal] and a
## null floor return false at once. [param max_explored] is a Proposed addition (tests of the cut-off).
static func find_path(dfloor: WorldMap, from_cell: Vector2i, to_cell: Vector2i, blocked: Callable,
		allow_occupied_goal: bool, out_path: Array[Vector2i], max_explored: int = MAX_EXPLORED) -> bool:
	out_path.clear()
	if dfloor == null or not dfloor.in_bounds(from_cell) or not dfloor.in_bounds(to_cell):
		return false
	if from_cell == to_cell:
		return true
	var use_blocker := blocked.is_valid()
	# Unreachable goals end at once (Unity explored the whole region first, then failed the same way).
	if not dfloor.is_walkable(to_cell):
		return false
	if use_blocker and not allow_occupied_goal and blocked.call(to_cell):
		return false

	var width := dfloor.width
	var height := dfloor.height
	var cell_count := width * height
	var start := from_cell.y * width + from_cell.x
	var goal := to_cell.y * width + to_cell.x
	# Per cell: its terrain (0 not asked yet, 1 walkable, 2 not), its dynamic blocker (0 not asked, 1 blocked, 2 free),
	# its best step counts (orthogonal, diagonal; orthogonal -1 = not reached yet), its predecessor and whether it is
	# closed. A plain WorldMap's terrain bytes already say 1 for walkable (is_walkable compares them with
	# TERRAIN_FLOOR), so they start the cache and only the other cells are asked; a floor that overrides is_walkable
	# (a test floor) is asked about every cell it reaches.
	var terrain := PackedByteArray()
	if dfloor.get_script() == WorldMap and dfloor.terrain.size() == cell_count:
		terrain = dfloor.terrain.duplicate()
	else:
		terrain.resize(cell_count)
		terrain.fill(0)
	var dir_x := PackedInt32Array()
	var dir_y := PackedInt32Array()
	for d: Vector2i in Dir8.ALL8:
		dir_x.append(d.x)
		dir_y.append(d.y)
	var blockers := PackedByteArray()
	if use_blocker:
		blockers.resize(cell_count)
		blockers.fill(0)
	var orth := PackedInt32Array()
	orth.resize(cell_count)
	orth.fill(-1)
	var diag := PackedInt32Array()
	diag.resize(cell_count)
	diag.fill(0)
	var came_from := PackedInt32Array()
	came_from.resize(cell_count)
	came_from.fill(-1)
	var closed := PackedByteArray()
	closed.resize(cell_count)
	closed.fill(0)
	orth[start] = 0
	var open := _OpenHeap.new()
	open.push(start, _cost(_octile(from_cell, to_cell)))
	var expansions := 0

	while not open.is_empty():
		var current := open.pop()
		if closed[current] != 0:
			continue  # a stale duplicate: this cell was already expanded with its best cost
		if current == goal:
			_reconstruct(came_from, start, goal, width, out_path)
			return true
		closed[current] = 1
		expansions += 1
		if expansions > max_explored:
			return false
		if expansions == _POCKET_AFTER and _goal_sealed(dfloor, terrain, blocked, blockers, start, goal, dir_x, dir_y):
			return false  # the search could only have explored the start's whole region and failed the same way
		@warning_ignore("integer_division")
		var cy := current / width
		var cx := current - cy * width
		var current_orth := orth[current]
		var current_diag := diag[current]
		for k in 8:
			var nx := cx + dir_x[k]
			var ny := cy + dir_y[k]
			if nx < 0 or ny < 0 or nx >= width or ny >= height:
				continue
			var next := ny * width + nx
			if closed[next] != 0:
				continue
			var walk := terrain[next]
			if walk == 0:
				walk = 1 if dfloor.is_walkable(Vector2i(nx, ny)) else 2
				terrain[next] = walk
			if walk != 1:
				continue
			if use_blocker and not (allow_occupied_goal and next == goal):
				var stop := blockers[next]
				if stop == 0:
					stop = 1 if blocked.call(Vector2i(nx, ny)) else 2
					blockers[next] = stop
				if stop == 1:
					continue
			var diagonal := nx != cx and ny != cy
			if diagonal:
				# No corner cutting (static terrain only): both side cells must be walkable terrain.
				var side := cy * width + nx
				var side_walk := terrain[side]
				if side_walk == 0:
					side_walk = 1 if dfloor.is_walkable(Vector2i(nx, cy)) else 2
					terrain[side] = side_walk
				if side_walk != 1:
					continue
				side = ny * width + cx
				side_walk = terrain[side]
				if side_walk == 0:
					side_walk = 1 if dfloor.is_walkable(Vector2i(cx, ny)) else 2
					terrain[side] = side_walk
				if side_walk != 1:
					continue
			var next_orth := current_orth if diagonal else current_orth + 1
			var next_diag := current_diag + 1 if diagonal else current_diag
			var known := orth[next]
			if known >= 0 and float(next_orth) + float(next_diag) * DIAGONAL_COST \
					>= float(known) + float(diag[next]) * DIAGONAL_COST:
				continue
			orth[next] = next_orth
			diag[next] = next_diag
			came_from[next] = current
			# F = g + the octile heuristic, both as step counts summed before the one evaluation of _cost.
			var dx := absi(nx - to_cell.x)
			var dy := absi(ny - to_cell.y)
			var slant := mini(dx, dy)
			open.push(next, float(next_orth + maxi(dx, dy) - slant) + float(next_diag + slant) * DIAGONAL_COST)
	return false


## BE phase B7b (GDD §18.8): a blocker mask of [param window] for [method find_path_in]: one byte per window cell,
## row-major, 2 (free) everywhere but [param blocked_cells] (1); cells outside the window are ignored.
static func mask_of(window: Rect2i, blocked_cells: Array[Vector2i]) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(maxi(0, window.size.x * window.size.y))
	mask.fill(2)
	for c: Vector2i in blocked_cells:
		if window.has_point(c):
			mask[(c.y - window.position.y) * window.size.x + c.x - window.position.x] = 1
	return mask


## BE phase B3 (GDD §18.8): the search window of a path from [param a] to [param b]: their bounding box grown by
## [param margin] cells on every side, clipped to [param dfloor]'s bounds (an empty rect without a floor).
static func window_for(dfloor: WorldMap, a: Vector2i, b: Vector2i, margin: int = WINDOW_MARGIN) -> Rect2i:
	if dfloor == null:
		return Rect2i()
	var low := Vector2i(mini(a.x, b.x), mini(a.y, b.y)) - Vector2i(margin, margin)
	var high := Vector2i(maxi(a.x, b.x), maxi(a.y, b.y)) + Vector2i(margin, margin)
	return Rect2i(low, high - low + Vector2i.ONE).intersection(Rect2i(0, 0, dfloor.width, dfloor.height))


## BE phase B3 (GDD §18.8 "AI A*"): [method find_path_in] inside [method window_for]'s window of the two ends (grown by
## [param margin]), first with [constant WINDOW_FIRST] expansions, then once more with [constant WINDOW_SECOND] when the
## first cap stopped it. True when a path was found (written into [param out_path] as [method find_path] writes it).
## BE phase B7b: [param mask] gives the window's dynamic blockers at once, as [method find_path_in] reads it; build it
## for [method window_for]'s window.
static func find_path_window(dfloor: WorldMap, from_cell: Vector2i, to_cell: Vector2i, blocked: Callable,
		allow_occupied_goal: bool, out_path: Array[Vector2i], margin: int = WINDOW_MARGIN,
		mask: PackedByteArray = PackedByteArray()) -> bool:
	var window := window_for(dfloor, from_cell, to_cell, margin)
	var status := find_path_in(dfloor, from_cell, to_cell, blocked, allow_occupied_goal, out_path, window,
			WINDOW_FIRST, mask)
	if status == CAPPED:
		status = find_path_in(dfloor, from_cell, to_cell, blocked, allow_occupied_goal, out_path, window,
				WINDOW_SECOND, mask)
	return status == FOUND


## BE phase B3 (GDD §18.8): [method find_path]'s search (the same rules, order and tie-breaking) restricted to the cells
## of [param window] (a cell outside it is never entered) and stopped after [param max_explored] expansions. Its arrays
## are the size of the window and are reused by the next search (static scratch, never shared between two searches: a
## search runs to its end before another starts). Returns [constant FOUND] (the path in [param out_path]),
## [constant NO_PATH] (no path inside the window, the ends outside it or not walkable, a sealed goal) or
## [constant CAPPED] (the cap stopped it; a bigger cap may still find one). [param out_path] is cleared first.
## BE phase B7b (GDD §18.8): [param mask], when it holds one byte per window cell (row-major: 1 blocked, 2 free), is
## the whole dynamic-blocker answer of the window, read instead of asking [param blocked] cell by cell (the AI builds
## it from Occupancy's buckets in one pass: [method mask_of]); the search and its result are the same.
static func find_path_in(dfloor: WorldMap, from_cell: Vector2i, to_cell: Vector2i, blocked: Callable,
		allow_occupied_goal: bool, out_path: Array[Vector2i], window: Rect2i, max_explored: int,
		mask: PackedByteArray = PackedByteArray()) -> int:
	out_path.clear()
	if dfloor == null or not dfloor.in_bounds(from_cell) or not dfloor.in_bounds(to_cell):
		return NO_PATH
	if from_cell == to_cell:
		return FOUND
	if not window.has_point(from_cell) or not window.has_point(to_cell):
		return NO_PATH
	var masked := mask.size() == window.size.x * window.size.y and not mask.is_empty()
	var use_blocker := masked or blocked.is_valid()
	if not dfloor.is_walkable(to_cell):
		return NO_PATH
	if use_blocker and not allow_occupied_goal:
		var goal_blocked := mask[(to_cell.y - window.position.y) * window.size.x + to_cell.x - window.position.x] == 1 \
				if masked else bool(blocked.call(to_cell))
		if goal_blocked:
			return NO_PATH
	# BE phase D1 (GDD §18.8): a goal ringed shut ([method goal_ring_closed]: the hero inside a crowd) is unreachable.
	# The search would have said so at its sealed-goal check after _POCKET_AFTER expansions (or by exhausting the
	# start's region first): the same NO_PATH, without the expansions. A cap below _POCKET_AFTER keeps its CAPPED.
	if max_explored >= _POCKET_AFTER and goal_ring_closed(dfloor, from_cell, to_cell, window, blocked, mask):
		return NO_PATH
	var wx := window.position.x
	var wy := window.position.y
	var ww := window.size.x
	var wh := window.size.y
	# BE phase D1 (GDD §18.8): the search's arrays cover the window padded by one cell on every side, a border that is
	# closed from the start: a neighbour is the cell's index plus a fixed delta, with no bounds test, and the border is
	# never entered, as the window's edge never was. The cells, their order and the heap are unchanged, so every pop,
	# and every path, is the unpadded search's. The best cost so far (g) is kept as a float beside the step counts (the
	# same expression, evaluated once), so a known cell is compared without recomputing it.
	var pw := ww + 2
	var ph := wh + 2
	var count := pw * ph
	# A plain WorldMap answers walkability from its terrain bytes (GROUND only); a test floor that overrides
	# is_walkable is asked about each cell it reaches.
	var map_width := dfloor.width
	var bytes := PackedByteArray()
	if dfloor.get_script() == WorldMap and dfloor.terrain.size() == dfloor.width * dfloor.height:
		bytes = dfloor.terrain
	var plain := not bytes.is_empty()
	var floor_code := WorldMap.TERRAIN_FLOOR
	# Borrow the scratch arrays (the static fields give them up for the search, so writing them never copies).
	var terrain := _w_terrain
	_w_terrain = PackedByteArray()
	# BE phase B7b: a mask (window-sized, read at the window index) is the blocker cache itself; else the scratch.
	var blockers := _w_blockers
	_w_blockers = PackedByteArray()
	var orth := _w_orth
	_w_orth = PackedInt32Array()
	var diag := _w_diag
	_w_diag = PackedInt32Array()
	var came_from := _w_came
	_w_came = PackedInt32Array()
	var closed := _w_closed
	_w_closed = PackedByteArray()
	var g := _w_g
	_w_g = PackedFloat64Array()
	terrain.resize(count)
	terrain.fill(0)
	if not masked:
		blockers.resize(count)
		blockers.fill(0)
	orth.resize(count)
	orth.fill(-1)
	diag.resize(count)
	diag.fill(0)
	came_from.resize(count)
	came_from.fill(-1)
	g.resize(count)
	g.fill(INF)
	closed.resize(count)
	closed.fill(0)
	for x in pw:
		closed[x] = 1
		closed[count - pw + x] = 1
	for y in range(1, ph - 1):
		closed[y * pw] = 1
		closed[y * pw + pw - 1] = 1
	# BE phase B7b (GDD §18.8): the open heap is inlined here (its arrays borrowed from the reused _OpenHeap): the
	# same binary min-heap on (f, insertion number) as _OpenHeap.push and pop, so the pop order, and every path, is
	# unchanged; a plain map's walkability is read inline too. A call per neighbour was most of a search's cost.
	if _w_heap == null:
		_w_heap = _OpenHeap.new()
	var heap_f := _w_heap._f
	_w_heap._f = PackedFloat64Array()
	var heap_seq := _w_heap._seq
	_w_heap._seq = PackedInt32Array()
	var heap_cells := _w_heap._cells
	_w_heap._cells = PackedInt32Array()
	var heap_size := 0
	var next_seq := 0
	var dir_x := _dir_x
	var dir_y := _dir_y
	var step := PackedInt32Array()
	step.resize(8)
	for k in 8:
		step[k] = dir_y[k] * pw + dir_x[k]
	var start := (from_cell.y - wy + 1) * pw + (from_cell.x - wx + 1)
	var goal := (to_cell.y - wy + 1) * pw + (to_cell.x - wx + 1)
	orth[start] = 0
	diag[start] = 0
	g[start] = 0.0
	if heap_cells.is_empty():
		heap_f.resize(64)
		heap_seq.resize(64)
		heap_cells.resize(64)
	heap_f[0] = _cost(_octile(from_cell, to_cell))
	heap_seq[0] = 0
	heap_cells[0] = start
	heap_size = 1
	next_seq = 1
	var expansions := 0
	var status := NO_PATH
	var check_goal := use_blocker and allow_occupied_goal
	# The goal in padded coordinates, for the heuristic; the padded cell (x, y) is the map cell (x + map_x, y + map_y).
	var goal_x := to_cell.x - wx + 1
	var goal_y := to_cell.y - wy + 1
	var map_x := wx - 1
	var map_y := wy - 1
	while heap_size > 0:
		# Pop (as _OpenHeap.pop).
		var current := heap_cells[0]
		heap_size -= 1
		if heap_size > 0:
			var last_f := heap_f[heap_size]
			var last_seq := heap_seq[heap_size]
			var last_cell := heap_cells[heap_size]
			var i := 0
			while true:
				var best := 2 * i + 1
				if best >= heap_size:
					break
				var right := best + 1
				if right < heap_size and (heap_f[right] < heap_f[best]
						or (heap_f[right] == heap_f[best] and heap_seq[right] < heap_seq[best])):
					best = right
				var best_f := heap_f[best]
				if best_f > last_f or (best_f == last_f and heap_seq[best] > last_seq):
					break
				heap_f[i] = best_f
				heap_seq[i] = heap_seq[best]
				heap_cells[i] = heap_cells[best]
				i = best
			heap_f[i] = last_f
			heap_seq[i] = last_seq
			heap_cells[i] = last_cell
		if closed[current] != 0:
			continue
		if current == goal:
			_reconstruct_padded(came_from, start, goal, pw, map_x, map_y, out_path)
			status = FOUND
			break
		closed[current] = 1
		expansions += 1
		if expansions > max_explored:
			status = CAPPED
			break
		if expansions == _POCKET_AFTER and _goal_sealed_in(dfloor, bytes, plain, map_width, terrain, blocked,
				blockers, masked, mask, start, goal, map_x, map_y, pw, ww, step, use_blocker):
			break
		@warning_ignore("integer_division")
		var cy := current / pw
		var cx := current - cy * pw
		var current_orth := orth[current]
		var current_diag := diag[current]
		for k in 8:
			var next := current + step[k]
			if closed[next] != 0:
				continue
			var ddx := dir_x[k]
			var ddy := dir_y[k]
			# Walkable terrain (as _walk_in, inline).
			var walk := terrain[next]
			if walk == 0:
				if plain:
					walk = 1 if bytes[(cy + ddy + map_y) * map_width + cx + ddx + map_x] == floor_code else 2
				else:
					walk = 1 if dfloor.is_walkable(Vector2i(cx + ddx + map_x, cy + ddy + map_y)) else 2
				terrain[next] = walk
			if walk != 1:
				continue
			if use_blocker and not (check_goal and next == goal):
				var stop := 0
				if masked:
					var at := (cy + ddy - 1) * ww + cx + ddx - 1
					stop = mask[at]
					if stop == 0:
						stop = 1 if blocked.call(Vector2i(cx + ddx + map_x, cy + ddy + map_y)) else 2
						mask[at] = stop
				else:
					stop = blockers[next]
					if stop == 0:
						stop = 1 if blocked.call(Vector2i(cx + ddx + map_x, cy + ddy + map_y)) else 2
						blockers[next] = stop
				if stop == 1:
					continue
			var diagonal := ddx != 0 and ddy != 0
			if diagonal:
				# No corner cutting (static terrain only): both side cells must be walkable terrain.
				var side := current + ddx
				var side_walk := terrain[side]
				if side_walk == 0:
					if plain:
						side_walk = 1 if bytes[(cy + map_y) * map_width + cx + ddx + map_x] == floor_code else 2
					else:
						side_walk = 1 if dfloor.is_walkable(Vector2i(cx + ddx + map_x, cy + map_y)) else 2
					terrain[side] = side_walk
				if side_walk != 1:
					continue
				side = current + ddy * pw
				side_walk = terrain[side]
				if side_walk == 0:
					if plain:
						side_walk = 1 if bytes[(cy + ddy + map_y) * map_width + cx + map_x] == floor_code else 2
					else:
						side_walk = 1 if dfloor.is_walkable(Vector2i(cx + map_x, cy + ddy + map_y)) else 2
					terrain[side] = side_walk
				if side_walk != 1:
					continue
			var next_orth := current_orth if diagonal else current_orth + 1
			var next_diag := current_diag + 1 if diagonal else current_diag
			var next_g := float(next_orth) + float(next_diag) * DIAGONAL_COST
			if next_g >= g[next]:
				continue
			g[next] = next_g
			orth[next] = next_orth
			diag[next] = next_diag
			came_from[next] = current
			var dx := absi(cx + ddx - goal_x)
			var dy := absi(cy + ddy - goal_y)
			var slant := mini(dx, dy)
			var f := float(next_orth + maxi(dx, dy) - slant) + float(next_diag + slant) * DIAGONAL_COST
			# Push (as _OpenHeap.push).
			if heap_size == heap_cells.size():
				var grown := maxi(64, heap_size * 2)
				heap_f.resize(grown)
				heap_seq.resize(grown)
				heap_cells.resize(grown)
			var seq := next_seq
			next_seq += 1
			var j := heap_size
			heap_size += 1
			while j > 0:
				var parent := (j - 1) >> 1
				var parent_f := heap_f[parent]
				if parent_f < f or (parent_f == f and heap_seq[parent] < seq):
					break
				heap_f[j] = parent_f
				heap_seq[j] = heap_seq[parent]
				heap_cells[j] = heap_cells[parent]
				j = parent
			heap_f[j] = f
			heap_seq[j] = seq
			heap_cells[j] = next
	# Give the scratch arrays back for the next search.
	_w_heap._f = heap_f
	_w_heap._seq = heap_seq
	_w_heap._cells = heap_cells
	_w_terrain = terrain
	_w_blockers = blockers
	_w_orth = orth
	_w_diag = diag
	_w_came = came_from
	_w_closed = closed
	_w_g = g
	return status


## BE phase D1 (GDD §18.8): true when no path inside [param window] can end on [param to_cell]: none of its eight
## neighbours is [param from_cell], or a cell of the window with walkable terrain, free of dynamic blockers
## ([param mask] as [method find_path_in] reads it when it holds one byte per window cell, else [param blocked]; an
## empty Callable blocks nothing) and stepped into the goal without cutting a corner. It is the first ring of the
## sealed-goal flood ([method _goal_sealed_in]) on its own, so a goal ringed by a crowd (the hero in a fight) is known
## unreachable at once instead of after a search. Pure.
static func goal_ring_closed(dfloor: WorldMap, from_cell: Vector2i, to_cell: Vector2i, window: Rect2i,
		blocked: Callable, mask: PackedByteArray = PackedByteArray()) -> bool:
	if dfloor == null:
		return false
	var masked := not mask.is_empty() and mask.size() == window.size.x * window.size.y
	var use_blocked := not masked and blocked.is_valid()
	for k in 8:
		var n := Vector2i(to_cell.x + _dir_x[k], to_cell.y + _dir_y[k])
		if not window.has_point(n):
			continue
		if n.x != to_cell.x and n.y != to_cell.y and (not dfloor.is_walkable(Vector2i(n.x, to_cell.y))
				or not dfloor.is_walkable(Vector2i(to_cell.x, n.y))):
			continue
		if n == from_cell:
			return false
		if not dfloor.is_walkable(n):
			continue
		if masked:
			if mask[(n.y - window.position.y) * window.size.x + n.x - window.position.x] == 1:
				continue
		elif use_blocked and bool(blocked.call(n)):
			continue
		return false
	return true


# BE phase B3: the windowed search's scratch arrays and heap (borrowed by find_path_in for one search at a time).
static var _w_terrain := PackedByteArray()
static var _w_blockers := PackedByteArray()
static var _w_orth := PackedInt32Array()
static var _w_diag := PackedInt32Array()
static var _w_came := PackedInt32Array()
static var _w_closed := PackedByteArray()
static var _w_g := PackedFloat64Array()
static var _w_heap: _OpenHeap = null


# BE phase B3: true when window-local cell [param local] (map cell ([param x], [param y])) is walkable terrain, caching
# the answer in [param terrain] (0 not asked, 1 walkable, 2 not): a plain WorldMap's byte is read directly
# ([param bytes], GROUND only), any other floor is asked.
static func _walk_in(dfloor: WorldMap, bytes: PackedByteArray, plain: bool, map_width: int, terrain: PackedByteArray,
		local: int, x: int, y: int) -> bool:
	var walk := terrain[local]
	if walk == 0:
		if plain:
			walk = 1 if bytes[y * map_width + x] == WorldMap.TERRAIN_FLOOR else 2
		else:
			walk = 1 if dfloor.is_walkable(Vector2i(x, y)) else 2
		terrain[local] = walk
	return walk == 1


# BE phase B3: [method _goal_sealed] inside the window: a flood back from the goal over window cells a path could use
# runs out before it meets the start and before [constant _POCKET_LIMIT] cells.
# BE phase D1 (GDD §18.8): over [method find_path_in]'s padded arrays (the padding marked seen, so the flood stays in
# the window as before), with the seen set as bytes and the caches read inline ([method _walk_in] only on a miss): the
# same flood in the same order, without a call per neighbour (it ran in most roam searches).
static func _goal_sealed_in(dfloor: WorldMap, bytes: PackedByteArray, plain: bool, map_width: int,
		terrain: PackedByteArray, blocked: Callable, blockers: PackedByteArray, masked: bool, mask: PackedByteArray,
		start: int, goal: int, map_x: int, map_y: int, pw: int, ww: int, step: PackedInt32Array,
		use_blocker: bool) -> bool:
	var count := terrain.size()
	var seen := PackedByteArray()
	seen.resize(count)
	seen.fill(0)
	for x in pw:
		seen[x] = 1
		seen[count - pw + x] = 1
	@warning_ignore("integer_division")
	var ph := count / pw
	for y in range(1, ph - 1):
		seen[y * pw] = 1
		seen[y * pw + pw - 1] = 1
	seen[goal] = 1
	var dir_x := _dir_x
	var dir_y := _dir_y
	var queue := PackedInt32Array([goal])
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		@warning_ignore("integer_division")
		var cy := cell / pw
		var cx := cell - cy * pw
		for k in 8:
			var next := cell + step[k]
			if seen[next] != 0:
				continue
			var ddx := dir_x[k]
			var ddy := dir_y[k]
			if ddx != 0 and ddy != 0:
				var side := cell + ddx
				var side_walk := terrain[side]
				if side_walk == 0 and not _walk_in(dfloor, bytes, plain, map_width, terrain, side, cx + ddx + map_x,
						cy + map_y):
					continue
				if side_walk == 2:
					continue
				side = cell + ddy * pw
				side_walk = terrain[side]
				if side_walk == 0 and not _walk_in(dfloor, bytes, plain, map_width, terrain, side, cx + map_x,
						cy + ddy + map_y):
					continue
				if side_walk == 2:
					continue
			if next == start:
				return false
			var walk := terrain[next]
			if walk == 0 and not _walk_in(dfloor, bytes, plain, map_width, terrain, next, cx + ddx + map_x,
					cy + ddy + map_y):
				continue
			if walk == 2:
				continue
			if use_blocker:
				var stop := 0
				if masked:
					var at := (cy + ddy - 1) * ww + cx + ddx - 1
					stop = mask[at]
					if stop == 0:
						stop = 1 if blocked.call(Vector2i(cx + ddx + map_x, cy + ddy + map_y)) else 2
						mask[at] = stop
				else:
					stop = blockers[next]
					if stop == 0:
						stop = 1 if blocked.call(Vector2i(cx + ddx + map_x, cy + ddy + map_y)) else 2
						blockers[next] = stop
				if stop == 1:
					continue
			seen[next] = 1
			if queue.size() >= _POCKET_LIMIT:
				return false
			queue.append(next)
	return true


# BE phase D1: the path into [param out_path] from [method find_path_in]'s padded indices ([param pw] wide; the padded
# cell (x, y) is the map cell (x + [param map_x], y + [param map_y])), the start excluded and the goal included.
static func _reconstruct_padded(came_from: PackedInt32Array, start: int, goal: int, pw: int, map_x: int, map_y: int,
		out_path: Array[Vector2i]) -> void:
	var cell := goal
	while cell != start:
		@warning_ignore("integer_division")
		var y := cell / pw
		out_path.append(Vector2i(cell - y * pw + map_x, y + map_y))
		cell = came_from[cell]
	out_path.reverse()


# True when no path can reach [param goal]: a flood back from the goal over the cells a path could use (walkable
# terrain, not blocked, entered without cutting a corner) runs out before it meets [param start] (the start is never
# tested, as in the search) and before it finds [constant _POCKET_LIMIT] cells. A goal sealed in a small pocket (the
# hero at the end of a corridor behind the enemy leading a queue, G27) is proven unreachable at once, where the search
# would explore the start's whole region (up to EnemyBrain.CHASE_MAX_EXPLORED cells) to fail the same way. False when
# it cannot tell. It shares the search's caches ([param terrain]: 0 not asked, 1 walkable, 2 not; [param blockers]:
# 0 not asked, 1 blocked, 2 free; empty when [param blocked] is not valid), so no cell is asked twice.
static func _goal_sealed(dfloor: WorldMap, terrain: PackedByteArray, blocked: Callable,
		blockers: PackedByteArray, start: int, goal: int, dir_x: PackedInt32Array, dir_y: PackedInt32Array) -> bool:
	var width := dfloor.width
	var height := dfloor.height
	var use_blocker := blocked.is_valid()
	var seen := PackedByteArray()
	seen.resize(width * height)
	seen.fill(0)
	seen[goal] = 1
	var queue := PackedInt32Array([goal])
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		@warning_ignore("integer_division")
		var cy := cell / width
		var cx := cell - cy * width
		for k in 8:
			var nx := cx + dir_x[k]
			var ny := cy + dir_y[k]
			if nx < 0 or ny < 0 or nx >= width or ny >= height:
				continue
			var next := ny * width + nx
			if seen[next] != 0:
				continue
			# A step between the two cells may not cut a corner, whichever way it is taken.
			if nx != cx and ny != cy and (not _walkable_at(dfloor, terrain, cy * width + nx, nx, cy)
					or not _walkable_at(dfloor, terrain, ny * width + cx, cx, ny)):
				continue
			if next == start:
				return false
			if not _walkable_at(dfloor, terrain, next, nx, ny):
				continue
			if use_blocker:
				var stop := blockers[next]
				if stop == 0:
					stop = 1 if blocked.call(Vector2i(nx, ny)) else 2
					blockers[next] = stop
				if stop == 1:
					continue
			seen[next] = 1
			if queue.size() >= _POCKET_LIMIT:
				return false
			queue.append(next)
	return true


# The terrain cache of a search: true when cell ([param x], [param y]) at row-major [param cell] is walkable, asking
# WorldMap.is_walkable the first time only.
static func _walkable_at(dfloor: WorldMap, terrain: PackedByteArray, cell: int, x: int, y: int) -> bool:
	var walk := terrain[cell]
	if walk == 0:
		walk = 1 if dfloor.is_walkable(Vector2i(x, y)) else 2
		terrain[cell] = walk
	return walk == 1


# The octile distance between [param a] and [param b] as step counts: (straight steps, diagonal steps).
static func _octile(a: Vector2i, b: Vector2i) -> Vector2i:
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	return Vector2i(maxi(dx, dy) - mini(dx, dy), mini(dx, dy))


# The cost of a step count: orthogonal + diagonal * DIAGONAL_COST, always evaluated the same way, so equal counts give
# bit-identical floats.
static func _cost(step_counts: Vector2i) -> float:
	return float(step_counts.x) + float(step_counts.y) * DIAGONAL_COST


# Writes the path from just after the start index [param start] to the goal index [param goal] into [param out_path]
# (row-major indices of a floor [param width] cells wide).
static func _reconstruct(came_from: PackedInt32Array, start: int, goal: int, width: int,
		out_path: Array[Vector2i]) -> void:
	var cell := goal
	while cell != start:
		@warning_ignore("integer_division")
		out_path.append(Vector2i(cell % width, cell / width))
		cell = came_from[cell]
	out_path.reverse()


# BE phase B7b: component [param axis] (0 x, 1 y) of every Dir8.ALL8 step, in its order.
static func _axis_of(axis: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for d: Vector2i in Dir8.ALL8:
		out.append(d.x if axis == 0 else d.y)
	return out
