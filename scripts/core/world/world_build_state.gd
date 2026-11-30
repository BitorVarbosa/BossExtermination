class_name WorldBuildState
extends RefCounted
## One build attempt's working state (GDD §10.11): the map and registry being filled, the attempt's named streams
## (suffixed `#k` on a retry, GDD §10.12), the geometry fields of steps 1-2 (land, distances, bearings, rings), the
## site plans and their reservations and spacing masks of step 3, and the failures any step reports. The step classes
## (IslandShaper, RegionCutter, SitePlanner, ObstaclePlacer, StructureStamper, CreaturePlacer, LootPlacer, BossPlacer,
## WorldValidator) read and write it in order; WorldBuilder turns the attempt that passes into a BuiltWorld. The world
## module (B4) owns it.

## Stream names of the build (GDD §18.3).
const STREAM_BOSS := "boss"
## Step 1.
const STREAM_TERRAIN := "terrain"
## Step 2.
const STREAM_REGIONS := "regions"
## Step 3a: quest selection and giver names.
const STREAM_QUESTS := "quests"
## Step 3b: every site cell.
const STREAM_SITES := "sites"
## Step 4.
const STREAM_OBSTACLES := "obstacles"
## Step 5.
const STREAM_STRUCTURES := "structures"
## Step 6.
const STREAM_SPAWN := "spawn"
## Step 7: chest cells, item levels, rarity and base.
const STREAM_LOOT := "loot"
## Step 7: the affixes of every rolled item.
const STREAM_PROPS := "props"
## How far [member border_dist] is counted (the rules read 3-4; beyond it a cell reads WorldGeometry.FAR).
const BORDER_CAP := 8
## How far [member excl_dist] is counted (the rules read up to 20).
const EXCLUSIVE_CAP := 24

## The request being built.
var request: WorldBuildRequest
## Its WorldConfig.
var config: WorldConfig
## The boss (step 0 resolved a Random pick).
var boss: BossDef
## The mode.
var mode: int = Enums.Mode.STANDARD
## The run seed of this attempt (after re-seeds).
var run_seed: int = 0
## The attempt (1-5); attempt k ≥ 2 draws on the `#k` streams.
var attempt: int = 1
## The seed service of [member run_seed].
var seeds: SeedService
## The `boss` stream, continued from step 0 on attempt 1 (draw 1 already taken).
var boss_rng: SeededRng
## The island being built.
var map: WorldMap
## Every entity this attempt spawned, in spawn order.
var registry: EntityRegistry
## The factory spawning into [member registry].
var factory: EntityFactory
## The run the components are built with (the request's host or a bare one).
var host: RunSession
## Grid width and height.
var width: int = 0
## Grid height.
var height: int = 0
## The campfire's cell (the grid's center).
var center: Vector2i = Vector2i.ZERO
## Content the build lacked (a null PoiDef or template): reported, never a failed attempt (a retry cannot fix it).
var content_problems: PackedStringArray = PackedStringArray()
## The failures of this attempt (empty while it holds).
var failures: PackedStringArray = PackedStringArray()

# --- step 1 ---------------------------------------------------------------------------------------------------
## 1 for every land cell (after the speck cleanup and the coves).
var land: PackedByteArray = PackedByteArray()
## Every cell's Euclidean distance from the center.
var dist: PackedFloat32Array = PackedFloat32Array()
## Every cell's bearing from the center (degrees, 0 = north, clockwise).
var bearings: PackedFloat32Array = PackedFloat32Array()
## The coast noise's control points.
var coast_noise: PackedFloat32Array = PackedFloat32Array()
## Chebyshev distance to the nearest sea cell (0 on the sea, 1 on the shore); beyond the grid is sea.
var sea_dist: PackedInt32Array = PackedInt32Array()

# --- step 2 ---------------------------------------------------------------------------------------------------
## The noise of each ring boundary (12 control points each).
var ring_noise: Array[PackedFloat32Array] = []
## Each ring's sector rotation φ in degrees (R0: 0).
var rotations: PackedFloat32Array = PackedFloat32Array()
## The first region id of each ring.
var ring_offsets: PackedInt32Array = PackedInt32Array()
## The exclusive sector of the outer ring.
var exclusive_sector: int = 0
## The exclusive region's id.
var exclusive_region: int = -1
## The exclusive biome's index in map.biomes.
var exclusive_biome: int = -1
## The boss bearing θ_b (the exclusive region's middle bearing).
var boss_bearing: float = 0.0
## Each region's land cells (row-major indexes), refreshed by [method recount_regions].
var region_cells: Array[PackedInt32Array] = []
## Chebyshev distance to the exclusive region (0 inside it), refreshed after the lair relabels its footprint.
var excl_dist: PackedInt32Array = PackedInt32Array()
## Each cell's distance to its own region's border (1 on the border; WorldGeometry.border_field).
var border_dist: PackedInt32Array = PackedInt32Array()

# --- step 3 ---------------------------------------------------------------------------------------------------
## 1 on every cell no site footprint may cover (not land, not GROUND, or reserved): SitePlanner's mask, built on
## its first pick and kept up to date by [method reserve]; empty before.
var site_blocked: PackedByteArray = PackedByteArray()
## The site owning each reserved cell: its plan index + 1; 0 = free.
var reserved: PackedInt32Array = PackedInt32Array()
## 1 within 6 of a non-chest site center: forbidden to another non-chest site (GDD §10.7).
var near_any: PackedByteArray = PackedByteArray()
## 1 within 10 of a structure or the lair, or within 10 of the campfire: forbidden to a non-chest site.
var near_boss: PackedByteArray = PackedByteArray()
## 1 within 10 of any non-chest site center: forbidden to a structure.
var near_site10: PackedByteArray = PackedByteArray()
## Every site, in placement order.
var plans: Array[WorldSitePlan] = []
## The map's quest slots, in slot order.
var quest_slots: Array[QuestSlot] = []
## The hero's start (the camp's role cell).
var hero_start: Vector2i = Vector2i.ZERO
## The lair center.
var lair_cell: Vector2i = Vector2i(-1, -1)
## The ROWS layout's spacing marks (GDD §10.6): cells no other row may take. Looked up only, never iterated.
var row_marks: Dictionary[Vector2i, bool] = {}
## The lair's wall cells (row-major indexes), stamped in step 4.
var lair_wall: PackedInt32Array = PackedInt32Array()

# --- steps 5-8 ------------------------------------------------------------------------------------------------
## The roaming creatures' leaders and members, by spawn order (step 6).
var roamers: Array[Entity] = []
## The fixed creatures (guardians, guards), by spawn order (step 5).
var fixed_creatures: Array[Entity] = []
## The boss's entity id (step 8; 0 = not spawned).
var boss_id: int = 0


## A state for [param attempt] of [param req] on [param seed_value] with the already resolved [param hunt_boss].
func _init(req: WorldBuildRequest = null, hunt_boss: BossDef = null, seed_value: int = 0,
		attempt_number: int = 1) -> void:
	request = req
	boss = hunt_boss
	run_seed = seed_value
	attempt = attempt_number
	if req == null:
		return
	config = req.config
	mode = req.mode
	seeds = SeedService.new(seed_value)
	width = config.grid_size.x
	height = config.grid_size.y
	@warning_ignore("integer_division")
	center = Vector2i(width / 2, height / 2)
	map = WorldMap.new(0, width, height)
	map.center = center
	map.terrain.fill(Enums.Terrain.WATER)
	map.site_cells.resize(width * height)
	map.site_cells.fill(0)
	registry = EntityRegistry.new()
	host = req.host
	if host == null:
		host = RunSession.new()
		host.game = req.game
	factory = EntityFactory.new(host)
	var cells := width * height
	land.resize(cells)
	land.fill(0)
	reserved.resize(cells)
	reserved.fill(0)
	near_any.resize(cells)
	near_any.fill(0)
	near_boss.resize(cells)
	near_boss.fill(0)
	near_site10.resize(cells)
	near_site10.fill(0)


## The attempt's stream [param base]: the plain name on attempt 1, "<base>#k" on attempt k (GDD §10.12).
func stream(base: String) -> SeededRng:
	return seeds.stream(stream_name(base))


## The attempt's name of stream [param base].
func stream_name(base: String) -> String:
	return base if attempt <= 1 else "%s#%d" % [base, attempt]


## Records a failure of this attempt (a step could not place something, a validation check failed).
func fail(message: String) -> void:
	failures.append(message)


## True while no step has failed.
func ok() -> bool:
	return failures.is_empty()


## The row-major index of [param c], or -1 out of bounds.
func idx(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= width or c.y >= height:
		return -1
	return c.y * width + c.x


## The cell of row-major index [param i].
func cell_of(i: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(i % width, i / width)


## True when [param c] is in bounds, land and GROUND.
func is_open_ground(c: Vector2i) -> bool:
	var i := idx(c)
	return i >= 0 and land[i] != 0 and map.terrain[i] == Enums.Terrain.GROUND


## The region index of cell index [param i] (WorldMap.NO_REGION for the sea).
func region_at(i: int) -> int:
	return map.region_index[i]


## The ring of region [param region], or -1.
func ring_of_region(region: int) -> int:
	if region < 0 or region >= map.regions.size():
		return -1
	return map.regions[region].ring


## The ring of cell [param c] (its region's), or -1 off the land.
func ring_at(c: Vector2i) -> int:
	var i := idx(c)
	if i < 0:
		return -1
	return ring_of_region(map.region_index[i])


## The outermost ring (Standard 3).
func outer_ring() -> int:
	return config.ring_count() - 1


## The level band top of [param ring] (GDD §10.10: fixed creatures and structures).
func band_top(ring: int) -> int:
	return config.band_of(ring).y


## The level of a spawn at [param c] by the depth rule (GDD §10.10 step 3) before the jitter: the band interpolated
## by the cell's depth inside its ring's nominal span.
func depth_level(c: Vector2i) -> int:
	var ring := ring_at(c)
	var band := config.band_of(ring)
	var span := config.ring_span(ring)
	var d := float(dist[idx(c)])
	var t := 0.0
	if span.y > span.x:
		t = clampf((d - span.x) / (span.y - span.x), 0.0, 1.0)
	return roundi(lerpf(float(band.x), float(band.y), t))


## Marks [param mask] with 1 on every cell whose squared distance from [param c] is below [param radius_sq] (or at
## most it when [param inclusive]).
func stamp(mask: PackedByteArray, c: Vector2i, radius: float, inclusive: bool = false) -> void:
	var r := ceili(radius)
	var limit := radius * radius
	for dy in range(-r, r + 1):
		var y := c.y + dy
		if y < 0 or y >= height:
			continue
		for dx in range(-r, r + 1):
			var x := c.x + dx
			if x < 0 or x >= width:
				continue
			var d2 := float(dx * dx + dy * dy)
			if d2 < limit or (inclusive and d2 <= limit):
				mask[y * width + x] = 1


## Reserves the cells [param cells] for plan [param plan_index] and marks them as site footprint on the map.
func reserve(cells: PackedInt32Array, plan_index: int) -> void:
	for i in cells:
		reserved[i] = plan_index + 1
		map.site_cells[i] = 1
		if i < site_blocked.size():
			site_blocked[i] = 1


## Appends [param plan], reserves its footprint and stamps the spacing masks its kind imposes (GDD §10.7). Returns
## its index.
func add_plan(plan: WorldSitePlan) -> int:
	var index := plans.size()
	plans.append(plan)
	reserve(plan.footprint, index)
	var kind := plan.site.kind
	if kind == Enums.SiteKind.CHEST or kind == Enums.SiteKind.MIMIC:
		return index
	stamp(near_any, plan.site.cell, config.spacing_any)
	stamp(near_site10, plan.site.cell, config.spacing_boss_sites)
	if kind == Enums.SiteKind.STRUCTURE or kind == Enums.SiteKind.LAIR:
		stamp(near_boss, plan.site.cell, config.spacing_boss_sites)
	elif kind == Enums.SiteKind.CAMP:
		stamp(near_boss, plan.site.cell, config.camp_clearance, true)
	return index


## The plans of [param kind], in placement order.
func plans_of(kind: int) -> Array[WorldSitePlan]:
	var out: Array[WorldSitePlan] = []
	for plan: WorldSitePlan in plans:
		if plan.site.kind == kind:
			out.append(plan)
	return out


## How many sites of [param kind] stand in region [param region].
func count_in_region(kind: int, region: int) -> int:
	var n := 0
	for plan: WorldSitePlan in plans:
		if plan.site.kind == kind and plan.site.region == region:
			n += 1
	return n


## Recounts every region's land cells and refreshes [member region_cells] (after the lair relabels its footprint).
func recount_regions() -> void:
	region_cells.clear()
	for r in map.regions.size():
		region_cells.append(PackedInt32Array())
	for i in width * height:
		var r := map.region_index[i]
		if r != WorldMap.NO_REGION:
			region_cells[r].append(i)
	for r in map.regions.size():
		map.regions[r].land_cells = region_cells[r].size()


## Refreshes the region border field and the distance to the exclusive region (after the regions or the lair change).
func refresh_fields() -> void:
	border_dist = WorldGeometry.border_field(map.region_index, width, height, BORDER_CAP)
	var sources := PackedByteArray()
	sources.resize(width * height)
	sources.fill(0)
	for i in width * height:
		if map.region_index[i] == exclusive_region:
			sources[i] = 1
	excl_dist = WorldGeometry.chebyshev_field(sources, width, height, false, EXCLUSIVE_CAP)


## The disposition of [param template] (an Enums.Disposition value): the request's hook, else its behaviour's
## (B3's EnemyBehavior.disposition(), or PASSIVE when it is not hostile_on_sight()), else HOSTILE.
func disposition_of(template: EntityTemplate) -> int:
	if template == null:
		return Enums.Disposition.HOSTILE
	if request.disposition_of.is_valid():
		return int(request.disposition_of.call(template))
	var behavior := template.behavior
	if behavior != null:
		if behavior.has_method(&"disposition"):
			return int(behavior.call(&"disposition"))
		if behavior.has_method(&"hostile_on_sight") and not bool(behavior.call(&"hostile_on_sight")):
			return Enums.Disposition.PASSIVE
	return Enums.Disposition.HOSTILE


## Spawns [param template] on [param c] into this attempt's map and registry (silent, unscheduled; GDD §10.11), with
## the extra factory options [param opts] (level, rank, loot). Null for a null template.
func spawn(template: EntityTemplate, c: Vector2i, opts: Dictionary = {}) -> Entity:
	if template == null:
		return null
	var all := opts.duplicate()
	all["dfloor"] = map
	all["registry"] = registry
	all["unscheduled"] = true
	all["silent"] = true
	return factory.spawn(template, c, all)


## Disposes every entity this attempt spawned (a failed attempt) and breaks the factory's link.
func discard() -> void:
	if registry != null:
		for e: Entity in registry.live():
			e.dispose()
		registry.dispose()
	if factory != null:
		factory.dispose()
