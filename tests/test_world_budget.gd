extends TestCase
## The world build's time budget (GDD §18.8: median ≤ 1.0 s for a Standard island on the dev machine, the emulated
## editor counting against us; §18.9 "Timing"): the median of several Standard builds is measured against a fixed
## reference workload run in the same test (DD's golden-simulation pattern: plain GDScript floods of an open 96 × 96
## grid), so a slower or busier machine slows both alike and does not fail. Both times and their ratio are printed.

## Builds measured (their median counts).
const BUILDS := 5
## The reference work's floods.
const REFERENCE_FLOODS := 4
## The budget as a multiple of the reference work: GDD §18.8's 1.0 s on the dev machine (the emulated Steam editor,
## Windows on ARM), where the reference work measured 104-149 ms (the wave's parallel runs loading the machine) when
## B4 calibrated it (2026-11-30): 1.0 s is about 9.6 times its unloaded 104 ms, rounded up for the noise.
const BUILD_BUDGET_RATIO := 10.0


func test_world_budget_a_standard_build_stays_within_its_budget() -> void:
	# Load the content (DB, the fixture) before timing: a build never pays for it in a run.
	WorldFixture.content()
	var reference_ms := INF
	for _run in 3:
		var started := Time.get_ticks_usec()
		_reference_work()
		reference_ms = minf(reference_ms, (Time.get_ticks_usec() - started) / 1000.0)
	var times: Array[float] = []
	for k in BUILDS:
		var started := Time.get_ticks_usec()
		var world := WorldBuilder.build(WorldFixture.request(777 + k))
		times.append((Time.get_ticks_usec() - started) / 1000.0)
		assert_true(world.valid)
		for e: Entity in world.registry.live():
			e.dispose()
	times.sort()
	@warning_ignore("integer_division")
	var median := times[times.size() / 2]
	var budget := BUILD_BUDGET_RATIO * reference_ms
	print("    world build: median %.0f ms (%s), reference %.1f ms, ratio %.2f (budget %.1f × = %.0f ms)" % [median,
			", ".join(times.map(func(t: float) -> String: return "%.0f" % t)), reference_ms, median / reference_ms,
			BUILD_BUDGET_RATIO, budget])
	assert_true(median <= budget, "the median build %.0f ms within %.1f × the reference %.1f ms" % [median,
			BUILD_BUDGET_RATIO, reference_ms])


# A fixed amount of plain GDScript work, independent of the builder: 8-way floods of an open 96 × 96 grid.
static func _reference_work() -> int:
	var w := 96
	var reached := 0
	for _flood in REFERENCE_FLOODS:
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
