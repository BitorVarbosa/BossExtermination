class_name IslandShaper
extends RefCounted
## WorldBuilder step 1, the terrain (GDD §10.1, §10.11), on the `terrain` stream: the coast noise (10 control points,
## ± 1.5), the land mask (a cell is land when its distance from the center is at most the coast radius plus the noise
## at its bearing), the speck cleanup (a 4-connected flood fill from the center turns every unreached land cell into
## sea), then the coves (0-2 sea inlets grown 3-5 cells inland, cell by cell through the placement test, so none can
## cut a coastal path). Land is GROUND, the rest WATER (the sea look). Also fills the distance and bearing fields every
## later step reads. Never instantiated.
##
## Draws, in order: the coast noise's points (one next_float each); the cove count (next_int); per cove, its start
## (next_int over the shore cells, row-major), its depth (next_int), then one next_int per grown cell over the
## candidate cells that move inland.


## How far the sea distance is counted (the coast margin reads 3; beyond it a cell reads WorldGeometry.FAR).
const FIELD_CAP := 8


## Runs step 1 on [param state]. Returns false (with a failure) when the center is not land.
static func run(state: WorldBuildState) -> bool:
	var config := state.config
	var rng := state.stream(WorldBuildState.STREAM_TERRAIN)
	var w := state.width
	var h := state.height
	var cells := w * h
	state.dist.resize(cells)
	state.bearings.resize(cells)
	# WorldGeometry.distance and .bearing from the center, inlined (every cell, every attempt).
	var i := 0
	for y in h:
		var dy := float(y - state.center.y)
		for x in w:
			var dx := float(x - state.center.x)
			state.dist[i] = sqrt(dx * dx + dy * dy)
			state.bearings[i] = 0.0 if dx == 0.0 and dy == 0.0 else fposmod(rad_to_deg(atan2(dx, -dy)), 360.0)
			i += 1
	state.coast_noise = WorldGeometry.draw_noise(rng, config.coast_points, config.coast_noise)
	var reach := config.coast_radius + config.coast_noise
	for k in cells:
		if state.dist[k] > reach:
			state.land[k] = 0
			continue
		var radius := config.coast_radius + WorldGeometry.sample_noise(state.coast_noise, state.bearings[k])
		state.land[k] = 1 if state.dist[k] <= radius else 0
	_cleanup(state)
	if state.land[state.idx(state.center)] == 0:
		state.fail("the island's center is not land")
		return false
	_apply_terrain(state)
	_grow_coves(state, rng)
	_refresh_sea_distance(state)
	return true


# The 4-connected flood fill from the center: unreached land becomes sea.
static func _cleanup(state: WorldBuildState) -> void:
	var w := state.width
	var h := state.height
	var reached := PackedByteArray()
	reached.resize(w * h)
	reached.fill(0)
	var start := state.idx(state.center)
	if start < 0 or state.land[start] == 0:
		return
	var queue := PackedInt32Array([start])
	reached[start] = 1
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var c := state.cell_of(i)
		for d: Vector2i in Dir8.CARDINAL4:
			var n := c + d
			if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h:
				continue
			var j := n.y * w + n.x
			if state.land[j] != 0 and reached[j] == 0:
				reached[j] = 1
				queue.append(j)
	for i in w * h:
		if state.land[i] != 0 and reached[i] == 0:
			state.land[i] = 0


# Land is GROUND, the rest WATER.
static func _apply_terrain(state: WorldBuildState) -> void:
	for i in state.width * state.height:
		state.map.terrain[i] = Enums.Terrain.GROUND if state.land[i] != 0 else Enums.Terrain.WATER


# The coves (GDD §10.1): each starts on a shore cell (land with a 4-neighbour of sea) and grows inland, one cell a
# step toward the center, every cell through the placement test (land GROUND and no choke); a refused step ends it.
static func _grow_coves(state: WorldBuildState, rng: SeededRng) -> void:
	var config := state.config
	var count := rng.next_int(config.coves.x, config.coves.y + 1)
	for _cove in count:
		var shore := _shore_cells(state)
		if shore.is_empty():
			return
		var current := state.cell_of(shore[rng.next_int(0, shore.size())])
		var depth := rng.next_int(config.cove_depth.x, config.cove_depth.y + 1)
		for _step in depth:
			if not _can_flood(state, current):
				break
			_flood(state, current)
			var inland: Array[Vector2i] = []
			var here := state.dist[state.idx(current)]
			for d: Vector2i in Dir8.CARDINAL4:
				var n := current + d
				var j := state.idx(n)
				if j >= 0 and state.land[j] != 0 and state.dist[j] < here:
					inland.append(n)
			if inland.is_empty():
				break
			current = inland[rng.next_int(0, inland.size())]


# The shore cells (land with a 4-neighbour of sea), row-major, away from the camp's ring.
static func _shore_cells(state: WorldBuildState) -> PackedInt32Array:
	var out := PackedInt32Array()
	var w := state.width
	for i in w * state.height:
		if state.land[i] == 0:
			continue
		var c := state.cell_of(i)
		for d: Vector2i in Dir8.CARDINAL4:
			var j := state.idx(c + d)
			if j < 0 or state.land[j] == 0:
				out.append(i)
				break
	return out


# The placement test for a cove cell (GDD §10.6): land GROUND, not a choke of the terrain.
static func _can_flood(state: WorldBuildState, c: Vector2i) -> bool:
	return state.is_open_ground(c) and not Spawner.is_choke(state.map, c)


static func _flood(state: WorldBuildState, c: Vector2i) -> void:
	var i := state.idx(c)
	state.land[i] = 0
	state.map.terrain[i] = Enums.Terrain.WATER


# The Chebyshev distance of every cell to the nearest sea cell (the grid's edge counts as sea).
static func _refresh_sea_distance(state: WorldBuildState) -> void:
	var sea := PackedByteArray()
	sea.resize(state.width * state.height)
	for i in sea.size():
		sea[i] = 1 if state.land[i] == 0 else 0
	state.sea_dist = WorldGeometry.chebyshev_field(sea, state.width, state.height, true, FIELD_CAP)
