extends TestCase
## WorldMap's island layer and the hero's field of view (B4; GDD §4.9, §10.5, §18.8): sight blockers read by cell
## (TREE and ROCK terrain, plus landmarks flagged blocks_sight; BUSH, WATER, creatures and every other POI never
## block), Fov.compute_box inside the 13 × 13 box grown by one for the edge reveal, agreeing with DD's Fov.compute
## and LineOfSight, update_view's clearing of the old box and its first sightings, site footprints and bearings, and
## the field of view's cost against a reference workload.

## The field of view's budget as a multiple of the reference work (the same flood the golden simulation measures, on
## the box): GDD §18.8's 0.3 ms per round is about this ratio on the dev machine.
const FOV_BUDGET_RATIO := 4.0


func _open_map(w: int, h: int) -> WorldMap:
	var map := WorldMap.new(0, w, h)
	map.terrain.fill(Enums.Terrain.GROUND)
	return map


func test_world_map_sight_blockers_are_tree_rock_and_flagged_landmarks() -> void:
	var map := _open_map(7, 1)
	var ids := [Enums.Terrain.GROUND, Enums.Terrain.TREE, Enums.Terrain.ROCK, Enums.Terrain.BUSH, Enums.Terrain.WATER,
			Enums.Terrain.GROUND, Enums.Terrain.GROUND]
	for x in ids.size():
		map.set_terrain(Vector2i(x, 0), ids[x])
	var blocks: Array[bool] = []
	for x in ids.size():
		blocks.append(map.static_blocks_sight(Vector2i(x, 0)))
	assert_eq(blocks, [false, true, true, false, false, false, false] as Array[bool])
	map.set_static_sight_blocker(Vector2i(5, 0), true)
	assert_true(map.static_blocks_sight(Vector2i(5, 0)), "a landmark flagged blocks_sight (the Old Watchstone)")
	assert_true(map.blocks_sight(Vector2i(5, 0)), "blocks_sight agrees")
	assert_false(map.static_blocks_sight(Vector2i(6, 0)))
	map.set_static_sight_blocker(Vector2i(5, 0), false)
	assert_false(map.static_blocks_sight(Vector2i(5, 0)))
	assert_true(map.static_blocks_sight(Vector2i(-1, 0)), "out of bounds blocks")


func test_world_map_creatures_and_pois_never_block_the_box() -> void:
	var map := _open_map(20, 20)
	var hero := Vector2i(5, 10)
	# A creature and a POI prop between the hero and a far cell: both stay see-through (GDD §4.9).
	for cell: Vector2i in [Vector2i(7, 10), Vector2i(8, 10)]:
		var e := Entity.new()
		e.cell = cell
		e.blocks_movement = true
		map.occupancy.add(e)
	var box := Fov.view_box(map, hero)
	var mask := Fov.compute_box(map, hero)
	assert_eq(mask[(10 - box.position.y) * box.size.x + (11 - box.position.x)], 1, "seen past them")
	map.set_terrain(Vector2i(7, 10), Enums.Terrain.BUSH)
	mask = Fov.compute_box(map, hero)
	assert_eq(mask[(10 - box.position.y) * box.size.x + (11 - box.position.x)], 1, "a bush is seen over")
	map.set_terrain(Vector2i(7, 10), Enums.Terrain.TREE)
	mask = Fov.compute_box(map, hero)
	assert_eq(mask[(10 - box.position.y) * box.size.x + (11 - box.position.x)], 0, "a tree hides it")


func test_world_map_the_box_is_the_view_box_grown_for_the_reveal() -> void:
	var map := _open_map(96, 96)
	assert_eq(Fov.view_box(map, Vector2i(48, 48)), Rect2i(41, 41, 15, 15), "13 × 13 plus the reveal ring")
	assert_eq(Fov.view_box(map, Vector2i(48, 48), 6, false), Rect2i(42, 42, 13, 13))
	assert_eq(Fov.view_box(map, Vector2i(0, 0)), Rect2i(0, 0, 8, 8), "clipped to the map")
	var mask := Fov.compute_box(map, Vector2i(48, 48), 6, false)
	var seen := 0
	for v in mask:
		seen += v
	assert_eq(seen, 137, "the disc dx² + dy² ≤ 42 holds 137 cells (GDD §4.9)")


func test_world_map_compute_box_agrees_with_dds_full_field_of_view() -> void:
	# A rough island: random TREE, ROCK, BUSH and WATER cells; from many origins, compute_box's cells equal DD's
	# Fov.compute (with the reveal) and its line of sight.
	var map := _open_map(40, 40)
	var rng := SeededRng.new(4242)
	var ids := [Enums.Terrain.TREE, Enums.Terrain.ROCK, Enums.Terrain.BUSH, Enums.Terrain.WATER]
	for i in map.terrain.size():
		if rng.next_float() < 0.25:
			map.terrain[i] = ids[rng.next_int(0, ids.size())]
	for _n in 60:
		var origin := Vector2i(rng.next_int(0, 40), rng.next_int(0, 40))
		var full := Fov.compute(map, origin, 6, true)
		var box := Fov.view_box(map, origin)
		var mask := Fov.compute_box(map, origin)
		for y in map.height:
			for x in map.width:
				var inside := box.has_point(Vector2i(x, y))
				var boxed := mask[(y - box.position.y) * box.size.x + (x - box.position.x)] if inside else 0
				if boxed != full[y * map.width + x]:
					fail("origin %s cell %s: box %d, full %d" % [origin, Vector2i(x, y), boxed, full[y * map.width + x]])
					return
	assert_true(true)


func test_world_map_update_view_clears_the_old_box_and_reports_first_sightings() -> void:
	var map := _open_map(30, 30)
	var thing := Entity.new()
	thing.cell = Vector2i(8, 5)
	map.occupancy.add(thing)
	var far := Entity.new()
	far.cell = Vector2i(25, 25)
	map.occupancy.add(far)
	var first := map.update_view(Vector2i(5, 5))
	assert_eq(first.size(), 1, "the near entity is seen for the first time")
	assert_true(thing.seen and not far.seen)
	assert_true(map.is_visible(Vector2i(5, 5)) and map.is_explored(Vector2i(8, 5)))
	assert_eq(map.update_view(Vector2i(5, 6)).size(), 0, "nothing new")
	first = map.update_view(Vector2i(22, 22))
	assert_eq(first.size(), 1, "the far one now")
	assert_false(map.is_visible(Vector2i(5, 5)), "the old box was cleared")
	assert_true(map.is_explored(Vector2i(5, 5)), "and stays explored")
	var visible_count := 0
	for v in map.visible:
		visible_count += v
	assert_eq(visible_count, 137, "only the current disc is visible")
	map.occupancy.remove(thing)
	map.occupancy.remove(far)


func test_world_map_edge_reveal_marks_trees_one_step_outside_the_disc() -> void:
	var map := _open_map(30, 30)
	var origin := Vector2i(15, 15)
	map.set_terrain(origin + Vector2i(7, 0), Enums.Terrain.TREE)
	map.update_view(origin)
	assert_true(map.is_explored(origin + Vector2i(6, 0)))
	assert_true(map.is_explored(origin + Vector2i(7, 0)), "a TREE touching a visible ground cell is revealed (DD REVEAL_WALLS)")
	assert_false(map.is_explored(origin + Vector2i(8, 0)))


func test_world_map_footprints_bearings_and_distances() -> void:
	var map := _open_map(96, 96)
	map.center = Vector2i(48, 48)
	assert_false(map.in_site_footprint(Vector2i(1, 1)), "no footprints on a fresh map")
	map.site_cells.resize(96 * 96)
	map.site_cells.fill(0)
	map.site_cells[map.cell_index(Vector2i(10, 10))] = 1
	assert_true(map.in_site_footprint(Vector2i(10, 10)))
	assert_near(map.bearing_of(Vector2i(48, 40)), 0.0, 0.001, "north is up")
	assert_near(map.bearing_of(Vector2i(56, 48)), 90.0, 0.001, "east")
	assert_near(map.bearing_of(Vector2i(48, 56)), 180.0, 0.001, "south")
	assert_near(map.bearing_of(Vector2i(40, 48)), 270.0, 0.001, "west")
	assert_near(map.distance_from_center(Vector2i(51, 52)), 5.0, 0.0001)


func test_world_map_the_field_of_view_stays_within_its_budget() -> void:
	var map := _open_map(96, 96)
	var rng := SeededRng.new(7)
	for i in map.terrain.size():
		if rng.next_float() < 0.2:
			map.terrain[i] = Enums.Terrain.TREE
	var reference_ms := INF
	for _run in 5:
		var started := Time.get_ticks_usec()
		_reference_work()
		reference_ms = minf(reference_ms, (Time.get_ticks_usec() - started) / 1000.0)
	var best := INF
	for _run in 5:
		var started := Time.get_ticks_usec()
		for k in 10:
			map.update_view(Vector2i(20 + k * 5, 48))
		best = minf(best, (Time.get_ticks_usec() - started) / 10000.0)
	print("    field of view: %.3f ms a round (reference %.3f ms, ratio %.2f)" % [best, reference_ms, best / reference_ms])
	assert_true(best < FOV_BUDGET_RATIO * reference_ms, "the field of view %.3f ms within %.1f × the reference %.3f ms"
			% [best, FOV_BUDGET_RATIO, reference_ms])


# A fixed amount of plain GDScript work: an 8-way flood of an open 15 × 15 box, twice (the box's size).
static func _reference_work() -> int:
	var w := 15
	var reached := 0
	for _flood in 2:
		var seen := PackedByteArray()
		seen.resize(w * w)
		var queue := PackedInt32Array([0])
		seen[0] = 1
		var head := 0
		while head < queue.size():
			var cell := queue[head]
			head += 1
			var cx := cell % w
			@warning_ignore("integer_division")
			var cy := cell / w
			for d: Vector2i in Dir8.ALL8:
				var nx := cx + d.x
				var ny := cy + d.y
				if nx < 0 or ny < 0 or nx >= w or ny >= w:
					continue
				var next := ny * w + nx
				if seen[next] == 1:
					continue
				seen[next] = 1
				reached += 1
				queue.append(next)
	return reached
