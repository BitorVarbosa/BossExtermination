extends TestCase
## The island's geometry helpers (B4; GDD §10.1-10.3): bearings (0° north, clockwise, y-down), the periodic value
## noise of the coast and the ring boundaries, discs, rings and squares of offsets, and the distance fields the site
## rules read; plus the step-1 and step-2 shapes they make on a real build (the coast radius, the ring bands, the
## sector test).


func test_world_geometry_bearings_run_clockwise_from_north() -> void:
	var c := Vector2i(10, 10)
	assert_near(WorldGeometry.bearing(c, Vector2i(10, 0)), 0.0, 0.0001)
	assert_near(WorldGeometry.bearing(c, Vector2i(20, 0)), 45.0, 0.0001)
	assert_near(WorldGeometry.bearing(c, Vector2i(20, 10)), 90.0, 0.0001)
	assert_near(WorldGeometry.bearing(c, Vector2i(10, 20)), 180.0, 0.0001)
	assert_near(WorldGeometry.bearing(c, Vector2i(0, 10)), 270.0, 0.0001)
	assert_near(WorldGeometry.bearing(c, c), 0.0, 0.0001)
	assert_near(WorldGeometry.angle_between(350.0, 10.0), 20.0, 0.0001)
	assert_near(WorldGeometry.angle_between(10.0, 190.0), 180.0, 0.0001)
	assert_eq(WorldGeometry.cell_at_bearing(c, 90.0, 5.0), Vector2i(15, 10))
	assert_eq(WorldGeometry.cell_at_bearing(c, 0.0, 5.0), Vector2i(10, 5))


func test_world_geometry_noise_is_periodic_smooth_and_bounded() -> void:
	var rng := SeededRng.new(99)
	var values := WorldGeometry.draw_noise(rng, 10, 1.5)
	assert_eq(values.size(), 10)
	for v in values:
		assert_true(absf(v) <= 1.5)
	for k in 10:
		assert_near(WorldGeometry.sample_noise(values, 36.0 * k), values[k], 0.0001, "control point %d" % k)
	assert_near(WorldGeometry.sample_noise(values, 0.0), WorldGeometry.sample_noise(values, 360.0), 0.0001, "periodic")
	var previous := WorldGeometry.sample_noise(values, 0.0)
	for step in range(1, 361):
		var v := WorldGeometry.sample_noise(values, float(step))
		assert_true(absf(v - previous) < 0.2, "smooth at %d°" % step)
		assert_true(absf(v) <= 1.5 + 0.0001)
		previous = v
	assert_eq(WorldGeometry.sample_noise(PackedFloat32Array(), 10.0), 0.0)
	var same := WorldGeometry.draw_noise(SeededRng.new(99), 10, 1.5)
	assert_eq(same, values, "the same stream draws the same noise")


func test_world_geometry_offsets() -> void:
	assert_eq(WorldGeometry.disc(0), [Vector2i.ZERO] as Array[Vector2i])
	assert_eq(WorldGeometry.disc(1).size(), 5)
	assert_eq(WorldGeometry.disc(2).size(), 13)
	assert_eq(WorldGeometry.disc(5).size(), 81)
	assert_eq(WorldGeometry.disc(2)[0], Vector2i(0, -2), "row-major")
	assert_eq(WorldGeometry.ring(5, 7).size(), WorldGeometry.disc(7).size() - WorldGeometry.disc(5).size())
	assert_eq(WorldGeometry.square(1).size(), 9)
	assert_eq(WorldGeometry.chebyshev_band(2, 3).size(), 49 - 9)
	assert_eq(WorldGeometry.chebyshev_band(1, 1).size(), 8)


func test_world_geometry_distance_fields() -> void:
	var w := 9
	var sources := PackedByteArray()
	sources.resize(w * w)
	sources.fill(0)
	sources[4 * w + 4] = 1
	var field := WorldGeometry.chebyshev_field(sources, w, w)
	assert_eq(field[4 * w + 4], 0)
	assert_eq(field[0], 4, "Chebyshev distance to the corner")
	assert_eq(field[4 * w + 7], 3)
	var capped := WorldGeometry.chebyshev_field(sources, w, w, false, 2)
	assert_eq(capped[4 * w + 6], 2)
	assert_eq(capped[0], WorldGeometry.FAR, "beyond the cap")
	var edge := WorldGeometry.chebyshev_field(PackedByteArray(sources).duplicate(), w, w, true)
	assert_eq(edge[0], 1, "the grid's edge counts as a source")
	# Two labels split down the middle: distances to the own label's border.
	var labels := PackedByteArray()
	labels.resize(w * w)
	for y in w:
		for x in w:
			labels[y * w + x] = 0 if x < 5 else 1
	var border := WorldGeometry.border_field(labels, w, w)
	assert_eq(border[4 * w + 4], 1, "touching the other label")
	assert_eq(border[4 * w + 5], 1)
	assert_eq(border[4 * w + 1], 2, "the grid's edge is a border too")
	assert_eq(border[4 * w + 2], 3)
	assert_eq(border[4 * w + 3], 2)


func test_world_geometry_the_built_island_has_its_shape() -> void:
	var req := WorldFixture.request(424242)
	var state := WorldBuildState.new(req, req.boss, 424242, 1)
	assert_true(IslandShaper.run(state))
	assert_true(RegionCutter.run(state))
	var config := state.config
	var land := 0
	for i in state.width * state.height:
		if state.land[i] == 0:
			continue
		land += 1
		var c := state.cell_of(i)
		assert_true(state.dist[i] <= config.coast_radius + config.coast_noise + 0.0001, "land inside the coast at %s" % c)
		assert_true(state.dist[i] <= float(state.center.x), "the coast stays inside the grid at %s" % c)
		var ring := state.map.ring_of(c)
		assert_true(ring >= 0 and ring <= 3)
		var d := float(state.dist[i])
		if d < 8.0:
			assert_eq(ring, 0, "R0's boundary wobbles by ± 2 only")
		if d >= 37.0:
			assert_eq(ring, 3, "beyond 34 + 3 lies R3")
	assert_true(land > 6200 and land < 7000, "≈ 6,650 land cells (GDD §10.1): %d" % land)
	assert_eq(state.map.terrain[state.idx(state.center)], Enums.Terrain.GROUND)
	# Every land cell is 4-connected to the center (the speck cleanup).
	var seen := {state.center: true}
	var queue: Array[Vector2i] = [state.center]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in Dir8.CARDINAL4:
			var n := c + d
			if state.map.is_land(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	assert_eq(seen.size(), land, "no land speck")
	var excl := state.map.regions[state.exclusive_region]
	assert_true(excl.exclusive and excl.ring == 3)
	assert_eq(excl.biome, req.boss.exclusive_biome)
	assert_eq(state.map.regions[0].biome, req.biomes[0], "R0 is always Heartland Meadow")
	for region: WorldRegion in state.map.regions:
		if region.ring >= 2 and not region.exclusive:
			assert_eq(region.biome, req.biomes[1], "M3a's R2 and R3 draw only Whispering Woods")
	state.discard()
