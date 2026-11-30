class_name WorldBuilder
extends RefCounted
## Builds a hunt's island (GDD §10.11, §10.12, §18.5): BE's FloorBuilder. Step 0 draws the `boss` stream's first number
## (it resolves a Random pick, and is drawn even when the boss was chosen, so the rest of `boss` never depends on how
## the boss was picked), then each attempt runs the ordered steps, one stream each, and only ever adds: 1 IslandShaper
## (`terrain`), 2 RegionCutter (`regions`), 3 SitePlanner (`quests`, then `sites`), 4 ObstaclePlacer (`obstacles`),
## 5 StructureStamper (`structures`), 6 CreaturePlacer (`spawn`), 7 LootPlacer (`loot`, `props`), 8 BossPlacer (`boss`
## continued), 9 WorldValidator. A failed step or check rebuilds from step 1 on the `#k` streams (attempts 2-5); when
## attempt 5 fails, the whole build restarts at step 0 on run seed + 1 (mod 2³², a Random boss is drawn again), and the
## seed that builds the island becomes the run's seed. The same (seed, boss, mode) always builds the same island.
## Never instantiated.
##
## The output is the BuiltWorld contract (CONTRACTS.md §9). Every entity is spawned through EntityFactory with the
## request's host run (its components keep it), silently and unscheduled, into the attempt's own registry: the session
## adopts the registry and schedules its turn takers. A failed attempt's entities are disposed.

## The u32 mask of run seeds (GDD §3).
const SEED_MASK := 0xFFFFFFFF


## Builds the island of [param request]. Null (push_error) without a request or a WorldConfig. When every re-seed up
## to WorldBuildRequest.max_reseeds fails (broken content), returns the last attempt's island with
## BuiltWorld.valid false and its failures, after a warning.
static func build(request: WorldBuildRequest) -> BuiltWorld:
	if request == null or request.config == null:
		push_error("WorldBuilder.build: a request with a WorldConfig is required")
		return null
	var seed_value := request.run_seed & SEED_MASK
	var history: Array[PackedStringArray] = []
	var last: WorldBuildState = null
	var attempts := maxi(1, request.config.attempts)
	for reseed in maxi(0, request.max_reseeds) + 1:
		var seeds := SeedService.new(seed_value)
		var boss_rng := seeds.stream(WorldBuildState.STREAM_BOSS)
		var boss := pick_boss(request, boss_rng)
		for attempt in range(1, attempts + 1):
			if last != null:
				last.discard()
			var state := WorldBuildState.new(request, boss, seed_value, attempt)
			state.boss_rng = boss_rng
			last = state
			if run_steps(state):
				var failures := WorldValidator.validate(state)
				if request.validation_hook.is_valid():
					failures.append_array(request.validation_hook.call(state))
				if failures.is_empty():
					return _finish(state, request, reseed, history)
				state.failures.append_array(failures)
			history.append(state.failures)
		seed_value = (seed_value + 1) & SEED_MASK
	push_warning("WorldBuilder.build: no island passed after %d re-seeds of seed %d (%s)" % [request.max_reseeds,
			request.run_seed, "; ".join(last.failures) if last != null else ""])
	var built := _finish(last, request, maxi(0, request.max_reseeds), history)
	built.valid = false
	return built


## Step 0's pick (GDD §3, §10.11): draw 1 of `boss` is always taken; it picks among the request's boss pool when no
## boss was chosen. Returns the hunt's boss (null without one).
static func pick_boss(request: WorldBuildRequest, boss_rng: SeededRng) -> BossDef:
	var draw := boss_rng.next_int(0, maxi(1, request.boss_pool.size()))
	if request.boss != null:
		return request.boss
	if request.boss_pool.is_empty():
		return null
	return request.boss_pool[draw]


## Runs steps 1-8 on [param state], stopping at the first that fails. True when all passed.
static func run_steps(state: WorldBuildState) -> bool:
	if not IslandShaper.run(state):
		return false
	if not RegionCutter.run(state):
		return false
	if not SitePlanner.run(state):
		return false
	if not ObstaclePlacer.run(state):
		return false
	if not StructureStamper.run(state):
		return false
	if not CreaturePlacer.run(state):
		return false
	if not LootPlacer.run(state):
		return false
	return BossPlacer.run(state)


# The BuiltWorld of [param state]'s island.
static func _finish(state: WorldBuildState, request: WorldBuildRequest, reseeds: int,
		history: Array[PackedStringArray]) -> BuiltWorld:
	var built := BuiltWorld.new()
	var map := state.map
	map.explored.fill(0)
	map.visible.fill(0)
	_anchor_labels(state)
	built.map = map
	built.registry = state.registry
	built.run_seed = state.run_seed
	built.requested_seed = request.run_seed & SEED_MASK
	built.attempt = state.attempt
	built.reseeds = reseeds
	built.mode = state.mode
	built.config = state.config
	built.boss = state.boss
	built.camp_cell = state.center
	built.hero_start = state.hero_start
	built.lair_cell = state.lair_cell
	built.boss_bearing = state.boss_bearing
	built.exclusive_region = state.exclusive_region
	built.boss_id = state.boss_id
	for plan: WorldSitePlan in state.plans:
		built.sites.append(plan.site)
	built.quest_slots = state.quest_slots
	built.failures = history
	built.content_problems = state.content_problems
	built.world_hash = WorldValidator.world_hash(map, state.registry, built.sites, built.quest_slots)
	return built


# Each region's World Map label anchor (GDD §14.9): its land cell nearest the centroid of its land cells (ties
# row-major).
static func _anchor_labels(state: WorldBuildState) -> void:
	for region: WorldRegion in state.map.regions:
		var cells := state.region_cells[region.id] if region.id < state.region_cells.size() else PackedInt32Array()
		if cells.is_empty():
			continue
		var sum := Vector2.ZERO
		for i in cells:
			sum += Vector2(state.cell_of(i))
		var centroid := sum / float(cells.size())
		var best := cells[0]
		var best_d := INF
		for i in cells:
			var d := Vector2(state.cell_of(i)).distance_squared_to(centroid)
			if d < best_d:
				best_d = d
				best = i
		region.label_anchor = state.cell_of(best)
