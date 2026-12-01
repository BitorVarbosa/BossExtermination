extends TestCase
## Phase D1's speed work (GDD §18.8) keeps every answer the same: the windowed A* on its padded window (and its
## sealed-goal flood inline) finds what B7b's search found, kept below as a reference ([RefWindowed], the search of
## commit fba1850d verbatim but for fresh arrays), in small windows at the map's edges, with caps, masks and callables;
## the ring check (Pathfinder.goal_ring_closed) only ever names goals that search cannot reach; Occupancy's direct mask
## is Pathfinder.mask_of of the blocking cells; the inline line of sight of a plain map is the Callable's; the roam
## goals' keep-clear scan (Occupancy.has_site_near) is the within() scan it replaced; and the activity bubble, scanned
## from the scheduler and keeping its order while its members stay, is ActivityBubble.members_of's sorted answer.

## Random floors checked.
const FLOORS := 6
## Searches per floor.
const SEARCHES := 70

var _fx: HuntFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


func test_the_padded_search_finds_the_reference_paths() -> void:
	var rng := SeededRng.new(9191)
	var checked := 0
	var capped := 0
	for floor_index in FLOORS:
		var dfloor := _random_floor(rng, 40 + floor_index * 2, 28 + floor_index, 0.22)
		var blocked_set := _random_blockers(rng, dfloor, 0.14)
		var blocked := func(c: Vector2i) -> bool: return blocked_set.has(c)
		for _i in SEARCHES:
			var from := Vector2i(rng.next_int(0, dfloor.width), rng.next_int(0, dfloor.height))
			var to := from + Vector2i(rng.next_int(-12, 13), rng.next_int(-12, 13))
			if not dfloor.in_bounds(to) or not dfloor.is_walkable(from):
				continue
			var window := Pathfinder.window_for(dfloor, from, to, rng.next_int(0, 9))
			var cap: int = [16, 24, 64, 512][rng.next_int(0, 4)]
			var allow_goal := rng.chance(0.6)
			var cells: Array[Vector2i] = []
			for c: Vector2i in blocked_set.keys():
				cells.append(c)
			var where := "floor %d, %s -> %s in %s, cap %d, occupied goal %s" % [floor_index, from, to, window, cap,
					allow_goal]
			# Through the callable.
			var expected: Array[Vector2i] = []
			var got: Array[Vector2i] = []
			var want := RefWindowed.find_path_in(dfloor, from, to, blocked, allow_goal, expected, window, cap)
			var have := Pathfinder.find_path_in(dfloor, from, to, blocked, allow_goal, got, window, cap)
			assert_eq(have, want, where)
			assert_eq(got, expected, where)
			# Through a mask (each search gets its own: a search may write a mask's unknown bytes).
			var ref_mask := Pathfinder.mask_of(window, cells)
			var mask := Pathfinder.mask_of(window, cells)
			want = RefWindowed.find_path_in(dfloor, from, to, Callable(), allow_goal, expected, window, cap, ref_mask)
			have = Pathfinder.find_path_in(dfloor, from, to, Callable(), allow_goal, got, window, cap, mask)
			assert_eq(have, want, where + " (mask)")
			assert_eq(got, expected, where + " (mask)")
			# Without blockers.
			want = RefWindowed.find_path_in(dfloor, from, to, Callable(), allow_goal, expected, window, cap)
			have = Pathfinder.find_path_in(dfloor, from, to, Callable(), allow_goal, got, window, cap)
			assert_eq(have, want, where + " (no blockers)")
			assert_eq(got, expected, where + " (no blockers)")
			if want == Pathfinder.CAPPED:
				capped += 1
			checked += 1
	assert_true(checked * 3 > FLOORS * SEARCHES, "enough searches (%d)" % checked)
	assert_true(capped > 0, "some searches stopped at their cap (%d)" % capped)


func test_a_closed_ring_is_a_goal_the_search_cannot_reach() -> void:
	var rng := SeededRng.new(5150)
	var closed := 0
	for floor_index in FLOORS:
		var dfloor := _random_floor(rng, 30, 24, 0.15)
		var blocked_set := _random_blockers(rng, dfloor, 0.45)
		var blocked := func(c: Vector2i) -> bool: return blocked_set.has(c)
		for _i in SEARCHES * 4:
			var from := Vector2i(rng.next_int(0, dfloor.width), rng.next_int(0, dfloor.height))
			var to := Vector2i(rng.next_int(0, dfloor.width), rng.next_int(0, dfloor.height))
			if not dfloor.is_walkable(from) or not dfloor.is_walkable(to) or from == to:
				continue
			var window := Pathfinder.window_for(dfloor, from, to)
			if not Pathfinder.goal_ring_closed(dfloor, from, to, window, blocked):
				continue
			closed += 1
			var path: Array[Vector2i] = []
			assert_eq(RefWindowed.find_path_in(dfloor, from, to, blocked, true, path, window, 100000),
					Pathfinder.NO_PATH, "%s -> %s: a closed ring" % [from, to])
	assert_true(closed > 10, "closed rings were drawn (%d)" % closed)


func test_the_occupancy_mask_is_mask_of_its_blocking_cells() -> void:
	_fx = HuntFixture.make()
	var map := _fx.map()
	var rng := SeededRng.new(77)
	var hero := _fx.hero()
	for i in 40:
		var center := Vector2i(rng.next_int(10, map.width - 10), rng.next_int(10, map.height - 10))
		var window := Rect2i(center - Vector2i(rng.next_int(2, 14), rng.next_int(2, 14)),
				Vector2i(rng.next_int(4, 30), rng.next_int(4, 30))).intersection(Rect2i(0, 0, map.width, map.height))
		var ignore: Entity = null if i % 3 == 0 else hero
		for hazards in [false, true]:
			var cells: Array[Vector2i] = []
			for e: Entity in map.occupancy.in_box(window):
				if e == ignore:
					continue
				if e.blocks_cell() or (hazards and e.hazard != null and e.is_alive()):
					cells.append(e.cell)
			assert_eq(map.occupancy.blocker_mask(window, ignore, hazards), Pathfinder.mask_of(window, cells),
					"window %s, hazards %s" % [window, hazards])


func test_a_plain_maps_line_of_sight_is_the_callables() -> void:
	_fx = HuntFixture.make()
	var map := _fx.map()
	var rng := SeededRng.new(31337)
	# A few sight-blocking entities (DD's pillars) among the island's landmarks, trees and rocks.
	var pillars := 0
	for e: Entity in map.occupancy.within(_fx.hero().cell, 20):
		if e.is_alive() and e.brain != null and rng.chance(0.3):
			e.blocks_sight = true
			pillars += 1
	var center := _fx.hero().cell
	var agreed := 0
	for _i in 600:
		var a := center + Vector2i(rng.next_int(-24, 25), rng.next_int(-24, 25))
		var b := a + Vector2i(rng.next_int(-12, 13), rng.next_int(-12, 13))
		if not map.in_bounds(a) or not map.in_bounds(b):
			continue
		assert_eq(LineOfSight.visible(map, a, b), LineOfSight.visible_with(a, b, map.blocks_sight), "%s - %s" % [a, b])
		agreed += 1
	for e: Entity in map.occupancy.within(center, 20):
		e.blocks_sight = false
	assert_true(agreed > 400 and pillars > 0, "lines checked (%d) with pillars (%d)" % [agreed, pillars])


func test_the_roam_goals_keep_clear_scan_is_the_within_scan() -> void:
	_fx = HuntFixture.make()
	var map := _fx.map()
	var rng := SeededRng.new(4711)
	var near := 0
	for _i in 800:
		var c := Vector2i(rng.next_int(0, map.width), rng.next_int(0, map.height))
		var radius := rng.next_int(0, 4)
		var found := false
		for other: Entity in map.occupancy.within(c, radius):
			if other.is_alive() and (other.is_poi() or other.is_structure()
					or other.interact == Enums.InteractKind.CHEST):
				found = true
				break
		assert_eq(map.occupancy.has_site_near(c, radius), found, "%s within %d" % [c, radius])
		if found:
			near += 1
	assert_true(near > 0, "some cells lie near a site (%d)" % near)


func test_the_bubble_keeps_the_sorted_order_of_its_members() -> void:
	_fx = HuntFixture.make()
	var s := _fx.session
	for _round in 12:
		s.submit(WaitAction.new())
		# The snapshot of the state now (the round's own was taken before its creatures moved), then again with the same
		# members (its kept order).
		var expected := ActivityBubble.members_of(s.current_floor, s.turns.scheduler, s.player.cell, s.bubble.radius)
		assert_eq(s.bubble.snapshot(s.current_floor, s.turns.scheduler, s.player.cell), expected,
				"round %d" % s.turns.round_index)
		assert_eq(s.bubble.snapshot(s.current_floor, s.turns.scheduler, s.player.cell), expected,
				"round %d, again" % s.turns.round_index)


# A walled floor of [param width] × [param height] with [param walls] of its inner cells walls.
static func _random_floor(rng: SeededRng, width: int, height: int, walls: float) -> WorldMap:
	var rows: Array[String] = []
	for y in height:
		var row := ""
		for x in width:
			var border := x == 0 or y == 0 or x == width - 1 or y == height - 1
			row += "#" if border or rng.chance(walls) else "."
		rows.append(row)
	return WorldMap.from_text(rows)


# A set of random walkable cells of [param dfloor] (each with chance [param share]).
static func _random_blockers(rng: SeededRng, dfloor: WorldMap, share: float) -> Dictionary:
	var out := {}
	for y in dfloor.height:
		for x in dfloor.width:
			if dfloor.is_walkable(Vector2i(x, y)) and rng.chance(share):
				out[Vector2i(x, y)] = true
	return out


# B7b's windowed search (Pathfinder.find_path_in at commit fba1850d), the reference of the padded one: its text with
# fresh arrays instead of the static scratch.
class RefWindowed extends RefCounted:
	const POCKET_AFTER := 24
	const POCKET_LIMIT := 64

	static func _axis(axis: int) -> PackedInt32Array:
		var out := PackedInt32Array()
		for d: Vector2i in Dir8.ALL8:
			out.append(d.x if axis == 0 else d.y)
		return out

	static func _start_f(a: Vector2i, b: Vector2i) -> float:
		var dx := absi(a.x - b.x)
		var dy := absi(a.y - b.y)
		return float(maxi(dx, dy) - mini(dx, dy)) + float(mini(dx, dy)) * Pathfinder.DIAGONAL_COST

	static func find_path_in(dfloor: WorldMap, from_cell: Vector2i, to_cell: Vector2i, blocked: Callable,
			allow_occupied_goal: bool, out_path: Array[Vector2i], window: Rect2i, max_explored: int,
			mask: PackedByteArray = PackedByteArray()) -> int:
		out_path.clear()
		if dfloor == null or not dfloor.in_bounds(from_cell) or not dfloor.in_bounds(to_cell):
			return Pathfinder.NO_PATH
		if from_cell == to_cell:
			return Pathfinder.FOUND
		if not window.has_point(from_cell) or not window.has_point(to_cell):
			return Pathfinder.NO_PATH
		var masked := mask.size() == window.size.x * window.size.y and not mask.is_empty()
		var use_blocker := masked or blocked.is_valid()
		if not dfloor.is_walkable(to_cell):
			return Pathfinder.NO_PATH
		if use_blocker and not allow_occupied_goal:
			var goal_blocked := mask[(to_cell.y - window.position.y) * window.size.x + to_cell.x - window.position.x] == 1 \
					if masked else bool(blocked.call(to_cell))
			if goal_blocked:
				return Pathfinder.NO_PATH
		var wx := window.position.x
		var wy := window.position.y
		var ww := window.size.x
		var wh := window.size.y
		var count := ww * wh
		# A plain WorldMap answers walkability from its terrain bytes (GROUND only); a test floor that overrides
		# is_walkable is asked about each cell it reaches.
		var map_width := dfloor.width
		var bytes := PackedByteArray()
		if dfloor.get_script() == WorldMap and dfloor.terrain.size() == dfloor.width * dfloor.height:
			bytes = dfloor.terrain
		var plain := not bytes.is_empty()
		var terrain := PackedByteArray()
		var blockers := mask if masked else PackedByteArray()
		var orth := PackedInt32Array()
		var diag := PackedInt32Array()
		var came_from := PackedInt32Array()
		var closed := PackedByteArray()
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
		closed.resize(count)
		closed.fill(0)
		var heap_f := PackedFloat64Array()
		var heap_seq := PackedInt32Array()
		var heap_cells := PackedInt32Array()
		var heap_size := 0
		var next_seq := 0
		var dir_x := _axis(0)
		var dir_y := _axis(1)
		var start := (from_cell.y - wy) * ww + (from_cell.x - wx)
		var goal := (to_cell.y - wy) * ww + (to_cell.x - wx)
		orth[start] = 0
		if heap_cells.is_empty():
			heap_f.resize(64)
			heap_seq.resize(64)
			heap_cells.resize(64)
		heap_f[0] = _start_f(from_cell, to_cell)
		heap_seq[0] = 0
		heap_cells[0] = start
		heap_size = 1
		next_seq = 1
		var expansions := 0
		var status := Pathfinder.NO_PATH
		var check_goal := use_blocker and allow_occupied_goal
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
				_reconstruct_in(came_from, start, goal, ww, wx, wy, out_path)
				status = Pathfinder.FOUND
				break
			closed[current] = 1
			expansions += 1
			if expansions > max_explored:
				status = Pathfinder.CAPPED
				break
			if expansions == POCKET_AFTER and _goal_sealed_in(dfloor, bytes, plain, map_width, terrain, blocked,
					blockers, start, goal, wx, wy, ww, wh, dir_x, dir_y, use_blocker):
				break
			@warning_ignore("integer_division")
			var cy := current / ww
			var cx := current - cy * ww
			var current_orth := orth[current]
			var current_diag := diag[current]
			for k in 8:
				var nx := cx + dir_x[k]
				var ny := cy + dir_y[k]
				if nx < 0 or ny < 0 or nx >= ww or ny >= wh:
					continue
				var next := ny * ww + nx
				if closed[next] != 0:
					continue
				# Walkable terrain (as _walk_in, inline).
				var walk := terrain[next]
				if walk == 0:
					if plain:
						walk = 1 if bytes[(ny + wy) * map_width + nx + wx] == WorldMap.TERRAIN_FLOOR else 2
					else:
						walk = 1 if dfloor.is_walkable(Vector2i(nx + wx, ny + wy)) else 2
					terrain[next] = walk
				if walk != 1:
					continue
				if use_blocker and not (check_goal and next == goal):
					var stop := blockers[next]
					if stop == 0:
						stop = 1 if blocked.call(Vector2i(nx + wx, ny + wy)) else 2
						blockers[next] = stop
					if stop == 1:
						continue
				var diagonal := nx != cx and ny != cy
				if diagonal:
					# No corner cutting (static terrain only): both side cells must be walkable terrain.
					var side := cy * ww + nx
					var side_walk := terrain[side]
					if side_walk == 0:
						if plain:
							side_walk = 1 if bytes[(cy + wy) * map_width + nx + wx] == WorldMap.TERRAIN_FLOOR else 2
						else:
							side_walk = 1 if dfloor.is_walkable(Vector2i(nx + wx, cy + wy)) else 2
						terrain[side] = side_walk
					if side_walk != 1:
						continue
					side = ny * ww + cx
					side_walk = terrain[side]
					if side_walk == 0:
						if plain:
							side_walk = 1 if bytes[(ny + wy) * map_width + cx + wx] == WorldMap.TERRAIN_FLOOR else 2
						else:
							side_walk = 1 if dfloor.is_walkable(Vector2i(cx + wx, ny + wy)) else 2
						terrain[side] = side_walk
					if side_walk != 1:
						continue
				var next_orth := current_orth if diagonal else current_orth + 1
				var next_diag := current_diag + 1 if diagonal else current_diag
				var known := orth[next]
				if known >= 0 and float(next_orth) + float(next_diag) * Pathfinder.DIAGONAL_COST \
						>= float(known) + float(diag[next]) * Pathfinder.DIAGONAL_COST:
					continue
				orth[next] = next_orth
				diag[next] = next_diag
				came_from[next] = current
				var dx := absi(nx + wx - to_cell.x)
				var dy := absi(ny + wy - to_cell.y)
				var slant := mini(dx, dy)
				var f := float(next_orth + maxi(dx, dy) - slant) + float(next_diag + slant) * Pathfinder.DIAGONAL_COST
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
		return status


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
	# runs out before it meets the start and before [constant POCKET_LIMIT] cells.
	static func _goal_sealed_in(dfloor: WorldMap, bytes: PackedByteArray, plain: bool, map_width: int,
			terrain: PackedByteArray, blocked: Callable, blockers: PackedByteArray, start: int, goal: int, wx: int, wy: int,
			ww: int, wh: int, dir_x: PackedInt32Array, dir_y: PackedInt32Array, use_blocker: bool) -> bool:
		var seen := {goal: true}
		var queue := PackedInt32Array([goal])
		var head := 0
		while head < queue.size():
			var cell := queue[head]
			head += 1
			@warning_ignore("integer_division")
			var cy := cell / ww
			var cx := cell - cy * ww
			for k in 8:
				var nx := cx + dir_x[k]
				var ny := cy + dir_y[k]
				if nx < 0 or ny < 0 or nx >= ww or ny >= wh:
					continue
				var next := ny * ww + nx
				if seen.has(next):
					continue
				if nx != cx and ny != cy and (
						not _walk_in(dfloor, bytes, plain, map_width, terrain, cy * ww + nx, nx + wx, cy + wy)
						or not _walk_in(dfloor, bytes, plain, map_width, terrain, ny * ww + cx, cx + wx, ny + wy)):
					continue
				if next == start:
					return false
				if not _walk_in(dfloor, bytes, plain, map_width, terrain, next, nx + wx, ny + wy):
					continue
				if use_blocker:
					var stop := blockers[next]
					if stop == 0:
						stop = 1 if blocked.call(Vector2i(nx + wx, ny + wy)) else 2
						blockers[next] = stop
					if stop == 1:
						continue
				seen[next] = true
				if queue.size() >= POCKET_LIMIT:
					return false
				queue.append(next)
		return true


	# BE phase B3: [method _reconstruct] for window-local indices (window [param ww] wide at ([param wx], [param wy])).
	static func _reconstruct_in(came_from: PackedInt32Array, start: int, goal: int, ww: int, wx: int, wy: int,
			out_path: Array[Vector2i]) -> void:
		var cell := goal
		while cell != start:
			@warning_ignore("integer_division")
			out_path.append(Vector2i(cell % ww + wx, cell / ww + wy))
			cell = came_from[cell]
		out_path.reverse()
