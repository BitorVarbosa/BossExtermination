class_name ObstaclePlacer
extends RefCounted
## WorldBuilder step 4, the obstacles (GDD §10.6, §10.11): BE's version of DD's Dressing, on the `obstacles` stream.
## First the fixed shapes: the set pieces' terrain (the camp's tents and crates, the shrines' pillars) stamped at once
## (their whole footprint plus a margin is open, so the stamp keeps everything around it connected), then the lair's
## wall ring at radius 6-7 with 2-3 gaps of 3-4 cells, cell by cell through the placement test. Then each region in id
## order: its biome's water bodies, then its obstacles up to round(land cells × share × (0.85 + 0.3 × U)) in the
## biome's layout (SCATTER copses, CLUMPS groves, ROWS runs at least 2 rows apart), the terrain id drawn from the
## biome's mix once per shape; attempts stop at 4 × the target. Last, every region's open cells (GROUND not reserved
## by a site) are counted for the creature budget and the region-size floors. Never instantiated.
##
## The placement test [method can_block] (§10.6) keeps every open cell connected after every placement, in any order:
## the cell is land GROUND, holds no entity, is not reserved by another site, has no interactable among its 8
## neighbours, is not the last access cell of an interactable, and is not a choke (DD Spawner.is_choke). Shapes simply
## skip refused cells.
##
## Draws, in order: the lair's gap count, base bearing and each gap's width; then per region: per water body its size,
## its seed (next_int over the qualifying cells) and one next_int per grown cell; the obstacle target's U; per shape
## its seed (next_int over the region's cells), and for a seed that passes, its terrain id (a weighted pick), its size,
## and one next_int per grown cell.

## The obstacle terrain ids, in BiomeDef.obstacle_mix order.
const MIX_TERRAIN: Array[int] = [Enums.Terrain.TREE, Enums.Terrain.ROCK, Enums.Terrain.BUSH]


## Runs step 4 on [param state].
static func run(state: WorldBuildState) -> bool:
	var rng := state.stream(WorldBuildState.STREAM_OBSTACLES)
	_stamp_set_pieces(state)
	_build_lair_wall(state, rng)
	var near_site := PackedByteArray()
	near_site.resize(state.width * state.height)
	near_site.fill(0)
	for plan: WorldSitePlan in state.plans:
		state.stamp(near_site, plan.site.cell, state.config.water_site_margin)
	for region: WorldRegion in state.map.regions:
		var biome := region.biome
		if biome == null:
			continue
		_place_water(state, rng, region, biome, near_site)
		_place_obstacles(state, rng, region, biome)
	count_open(state)
	return true


## The placement test of step 4 (GDD §10.6) for [param c] before any entity stands: land GROUND, not reserved by a
## site other than plan [param owner] (-1 = none), and not a choke of the terrain. (No entity exists yet, and every
## planned prop stands inside a reserved footprint, so the neighbour and access conditions hold by construction.)
static func can_block_terrain(state: WorldBuildState, c: Vector2i, owner: int = -1) -> bool:
	var i := state.idx(c)
	if i < 0 or state.land[i] == 0 or state.map.terrain[i] != Enums.Terrain.GROUND:
		return false
	if state.reserved[i] != 0 and state.reserved[i] != owner + 1:
		return false
	return not terrain_choke(state, c)


## Spawner.is_choke before any entity stands (GDD §10.6): the GROUND cells among the 8 neighbours of [param c],
## round the ring in Dir8.ALL8 order, form more than one run. Read from the terrain bytes.
static func terrain_choke(state: WorldBuildState, c: Vector2i) -> bool:
	var terrain := state.map.terrain
	var last: Vector2i = c + Dir8.ALL8[7]
	var j := state.idx(last)
	var previous := j >= 0 and terrain[j] == Enums.Terrain.GROUND
	var runs := 0
	for d: Vector2i in Dir8.ALL8:
		j = state.idx(c + d)
		var open := j >= 0 and terrain[j] == Enums.Terrain.GROUND
		if open and not previous:
			runs += 1
		previous = open
	return runs > 1


## The full placement test (GDD §10.6) for a never-moving blocker placed once entities stand (a chest): land GROUND,
## no entity on [param c], not reserved by a site other than plan [param owner], no interactable (POI prop, chest)
## among its 8 neighbours, not the last access cell of an interactable, and not a choke.
static func can_block(state: WorldBuildState, c: Vector2i, owner: int = -1) -> bool:
	var i := state.idx(c)
	if i < 0 or state.land[i] == 0 or state.map.terrain[i] != Enums.Terrain.GROUND:
		return false
	if state.reserved[i] != 0 and state.reserved[i] != owner + 1:
		return false
	var map := state.map
	if not map.occupancy.at(c).is_empty():
		return false
	for d: Vector2i in Dir8.ALL8:
		var n := c + d
		var blocker := map.occupancy.blocker_at(n)
		if blocker != null and is_interactable(blocker):
			return false
	# Not the last access cell of a never-moving blocker beside it (DD Spawner._access_cells).
	for d: Vector2i in Dir8.ALL8:
		var n := c + d
		var blocker := map.occupancy.blocker_at(n)
		if blocker == null or blocker.can_move:
			continue
		var access := Spawner.access_cells(map, n)
		if access.size() == 1 and access[0] == c:
			return false
	return not Spawner.is_choke(map, c)


## True for an interactable a blocker must leave room around (GDD §10.6, §10.12): a POI prop, a chest, a structure.
static func is_interactable(e: Entity) -> bool:
	if e == null or not e.is_alive():
		return false
	return e.is_poi() or e.is_structure() or e.interact != Enums.InteractKind.NONE


## Counts every region's open cells (GROUND not reserved by a site; GDD §10.10, §10.12) into WorldRegion.open_cells.
static func count_open(state: WorldBuildState) -> void:
	for region: WorldRegion in state.map.regions:
		region.open_cells = 0
	for i in state.width * state.height:
		var r := state.map.region_index[i]
		if r == WorldMap.NO_REGION:
			continue
		if state.map.terrain[i] == Enums.Terrain.GROUND and state.reserved[i] == 0:
			state.map.regions[r].open_cells += 1


# The set pieces' terrain cells (tents, crates, pillars), stamped at once with their tile overrides.
static func _stamp_set_pieces(state: WorldBuildState) -> void:
	for plan: WorldSitePlan in state.plans:
		if plan.piece == null:
			continue
		for cell: SetPieceCell in plan.piece.cells:
			if cell == null or cell.terrain < 0:
				continue
			var c := plan.site.cell + cell.offset
			var i := state.idx(c)
			if i < 0 or state.land[i] == 0:
				continue
			state.map.terrain[i] = cell.terrain
			if cell.tile != null:
				state.map.tile_overrides[c] = cell.tile


# The lair's wall ring (GDD §10.8.2): 2-3 gaps of 3-4 cells, then each wall cell through the test.
static func _build_lair_wall(state: WorldBuildState, rng: SeededRng) -> void:
	if state.lair_wall.is_empty():
		return
	var config := state.config
	var gaps := rng.next_int(config.lair_gaps.x, config.lair_gaps.y + 1)
	var base := rng.next_float() * 360.0
	var centers := PackedFloat32Array()
	var halves := PackedFloat32Array()
	var mid_radius := (float(config.lair_wall.x) + float(config.lair_wall.y)) * 0.5
	for g in gaps:
		centers.append(fposmod(base + float(g) * 360.0 / float(maxi(gaps, 1)), 360.0))
		var gap_width := rng.next_int(config.lair_gap_width.x, config.lair_gap_width.y + 1)
		halves.append(rad_to_deg(float(gap_width) * 0.5 / mid_radius))
	var lair_plan := -1
	for p in state.plans.size():
		if state.plans[p].site.kind == Enums.SiteKind.LAIR:
			lair_plan = p
	for i in state.lair_wall:
		var c := state.cell_of(i)
		var bearing := WorldGeometry.bearing(state.lair_cell, c)
		var in_gap := false
		for g in gaps:
			if WorldGeometry.angle_between(bearing, centers[g]) <= halves[g]:
				in_gap = true
				break
		if in_gap:
			continue
		if can_block_terrain(state, c, lair_plan):
			state.map.terrain[i] = Enums.Terrain.ROCK


# The region's water bodies (GDD §10.6 step 1).
static func _place_water(state: WorldBuildState, rng: SeededRng, region: WorldRegion, biome: BiomeDef,
		near_site: PackedByteArray) -> void:
	var cells := state.region_cells[region.id]
	for _body in biome.water_bodies:
		var size := rng.next_int(biome.water_size.x, biome.water_size.y + 1)
		var seeds := PackedInt32Array()
		for i in cells:
			if near_site[i] != 0 or state.border_dist[i] < state.config.water_border_margin:
				continue
			if can_block_terrain(state, state.cell_of(i)):
				seeds.append(i)
		if seeds.is_empty():
			return
		var first := seeds[rng.next_int(0, seeds.size())]
		_grow(state, rng, region, first, size, Enums.Terrain.WATER, false)


# The region's obstacles (GDD §10.6 step 2).
static func _place_obstacles(state: WorldBuildState, rng: SeededRng, region: WorldRegion, biome: BiomeDef) -> void:
	var cells := state.region_cells[region.id]
	if cells.is_empty() or biome.obstacle_share <= 0.0:
		return
	var target := roundi(float(region.land_cells) * biome.obstacle_share * (0.85 + 0.3 * rng.next_float()))
	var weights := PackedFloat64Array()
	for k in MIX_TERRAIN.size():
		weights.append(biome.obstacle_mix[k] if k < biome.obstacle_mix.size() else 0.0)
	var rows := biome.obstacle_layout == Enums.ObstacleLayout.ROWS
	var placed := 0
	var attempts := 0
	while placed < target and attempts < 4 * target:
		attempts += 1
		var seed_cell := state.cell_of(cells[rng.next_int(0, cells.size())])
		if not can_block_terrain(state, seed_cell) or (rows and _row_blocked(state, seed_cell)):
			continue
		var pick := rng.pick_weighted(weights)
		var terrain_id: int = MIX_TERRAIN[pick] if pick >= 0 else Enums.Terrain.ROCK
		var size := rng.next_int(biome.clump_size.x, biome.clump_size.y + 1)
		placed += _grow(state, rng, region, state.idx(seed_cell), mini(size, target - placed), terrain_id, rows)


# Grows one shape of [param size] cells of [param terrain_id] from [param first] (already tested): orthogonal growth
# for water and clumps (one next_int per grown cell over the frontier, insertion order), a run to the east for a row.
# Every cell passes the test. Returns the cells placed.
static func _grow(state: WorldBuildState, rng: SeededRng, region: WorldRegion, first: int, size: int, terrain_id: int,
		row: bool) -> int:
	var map := state.map
	map.terrain[first] = terrain_id
	var placed := 1
	if row:
		_mark_row(state, state.cell_of(first))
		var c := state.cell_of(first)
		while placed < size:
			c += Vector2i(1, 0)
			var i := state.idx(c)
			if i < 0 or map.region_index[i] != region.id or _row_blocked(state, c) or not can_block_terrain(state, c):
				break
			map.terrain[i] = terrain_id
			_mark_row(state, c)
			placed += 1
		return placed
	var frontier := PackedInt32Array()
	_extend_frontier(state, region, first, frontier)
	while placed < size and not frontier.is_empty():
		var k := rng.next_int(0, frontier.size())
		var i := frontier[k]
		frontier.remove_at(k)
		if map.terrain[i] != Enums.Terrain.GROUND or not can_block_terrain(state, state.cell_of(i)):
			continue
		map.terrain[i] = terrain_id
		placed += 1
		_extend_frontier(state, region, i, frontier)
	return placed


static func _extend_frontier(state: WorldBuildState, region: WorldRegion, i: int, frontier: PackedInt32Array) -> void:
	var c := state.cell_of(i)
	for d: Vector2i in Dir8.CARDINAL4:
		var j := state.idx(c + d)
		if j < 0 or state.map.region_index[j] != region.id or state.map.terrain[j] != Enums.Terrain.GROUND:
			continue
		if not frontier.has(j):
			frontier.append(j)


# Row spacing (GDD §10.6 ROWS: rows at least 2 apart): no other row's cell on the rows just above or below, within one
# column. Read from the row marks.
static func _row_blocked(state: WorldBuildState, c: Vector2i) -> bool:
	return state.row_marks.has(c)


static func _mark_row(state: WorldBuildState, c: Vector2i) -> void:
	for dx in range(-1, 2):
		state.row_marks[c + Vector2i(dx, -1)] = true
		state.row_marks[c + Vector2i(dx, 1)] = true
