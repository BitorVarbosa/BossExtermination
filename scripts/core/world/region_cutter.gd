class_name RegionCutter
extends RefCounted
## WorldBuilder step 2, the regions (GDD §10.2, §10.3, §10.11), on the `regions` stream: each ring boundary's noise
## (12 control points), each ring's sector rotation φ, the exclusive sector of the outer ring, every region's biome
## (ring weights, then the fix-up: each shared biome allowed in a ring appears at least once there) and names (a prefix
## drawn without repeats plus a noun of the biome; R0 and the exclusive region have fixed names). Writes
## WorldMap.region_index, biome_index, biomes and regions. Never instantiated.
##
## A cell's ring is the number of boundaries b_k + n_k(θ) at or below its distance; its sector within the ring is its
## bearing bent by bend × sin(d / 5 + ring), less the ring's rotation, divided into the ring's sectors. Region ids
## run ring by ring, sector by sector: R0 is 0, R1's sectors 1-3, R2's 4-7, R3's 8-11 (Standard).
##
## Draws, in order: each boundary's noise points; each ring's rotation from R1 out (next_float); the exclusive sector
## (next_int); each region's biome in id order but the exclusive one (one weighted pick, R0 included); each
## non-fixed region's prefix (next_int over the unused prefixes) and noun (next_int), in id order.


## Runs step 2 on [param state]. Returns false (with a failure) when a ring has no region with cells.
static func run(state: WorldBuildState) -> bool:
	var config := state.config
	var rng := state.stream(WorldBuildState.STREAM_REGIONS)
	var rings := config.ring_count()
	state.ring_noise.clear()
	for k in config.ring_bounds.size():
		var amplitude := float(config.ring_noise[k]) if k < config.ring_noise.size() else 0.0
		state.ring_noise.append(WorldGeometry.draw_noise(rng, config.ring_noise_points, amplitude))
	state.rotations.resize(rings)
	state.rotations[0] = 0.0
	for r in range(1, rings):
		state.rotations[r] = rng.next_float() * 360.0
	state.ring_offsets.resize(rings)
	var next_id := 0
	for r in rings:
		state.ring_offsets[r] = next_id
		next_id += maxi(1, config.sectors[r])
	var outer := rings - 1
	state.exclusive_sector = rng.next_int(0, maxi(1, config.sectors[outer]))
	state.exclusive_region = state.ring_offsets[outer] + state.exclusive_sector
	_make_regions(state, next_id)
	_label_cells(state)
	_draw_biomes(state, rng)
	_draw_names(state, rng)
	state.recount_regions()
	for region: WorldRegion in state.map.regions:
		if region.land_cells == 0:
			state.fail("region %d (ring %d) has no land" % [region.id, region.ring])
	state.boss_bearing = state.map.regions[state.exclusive_region].mid_bearing
	return state.ok()


## The ring of a cell at distance [param d] and bearing [param bearing_deg] (GDD §10.2).
static func ring_at(state: WorldBuildState, d: float, bearing_deg: float) -> int:
	var ring := 0
	for k in state.config.ring_bounds.size():
		if float(state.config.ring_bounds[k]) + WorldGeometry.sample_noise(state.ring_noise[k], bearing_deg) <= d:
			ring += 1
	return ring


## The sector of ring [param ring] holding a cell at distance [param d] and bearing [param bearing_deg]: the bearing
## bent by bend × sin(d / 5 + ring), less the ring's rotation (GDD §10.3).
static func sector_at(state: WorldBuildState, ring: int, d: float, bearing_deg: float) -> int:
	var count := maxi(1, state.config.sectors[ring])
	if count == 1:
		return 0
	var bent := bearing_deg + state.config.sector_bend * sin(d / 5.0 + float(ring))
	var rel := fposmod(bent - state.rotations[ring], 360.0)
	return mini(floori(rel / (360.0 / float(count))), count - 1)


# One WorldRegion per sector of every ring, in id order.
static func _make_regions(state: WorldBuildState, count: int) -> void:
	var config := state.config
	state.map.regions.clear()
	for r in config.ring_count():
		var sectors := maxi(1, config.sectors[r])
		for s in sectors:
			var region := WorldRegion.new()
			region.id = state.map.regions.size()
			region.ring = r
			region.sector = s
			region.level_band = config.band_of(r)
			region.exclusive = region.id == state.exclusive_region
			region.mid_bearing = 0.0 if sectors == 1 else fposmod(state.rotations[r] + (float(s) + 0.5) * 360.0
					/ float(sectors), 360.0)
			region.discovered = r == 0
			state.map.regions.append(region)
	if state.map.regions.size() != count:
		state.fail("the rings cut %d regions, expected %d" % [state.map.regions.size(), count])


# Every land cell's region (its ring, then its sector).
static func _label_cells(state: WorldBuildState) -> void:
	var map := state.map
	for i in state.width * state.height:
		if state.land[i] == 0:
			map.region_index[i] = WorldMap.NO_REGION
			continue
		var d := float(state.dist[i])
		var bearing := float(state.bearings[i])
		var ring := ring_at(state, d, bearing)
		map.region_index[i] = state.ring_offsets[ring] + sector_at(state, ring, d, bearing)


# Each region's biome (GDD §10.3): the exclusive region takes the boss's exclusive biome; the others a weighted pick
# among the shared biomes by their ring weight, then the fix-up. map.biomes = the shared biomes, then the exclusive.
static func _draw_biomes(state: WorldBuildState, rng: SeededRng) -> void:
	var map := state.map
	var shared := state.request.biomes
	map.biomes.clear()
	for biome: BiomeDef in shared:
		map.biomes.append(biome)
	var exclusive_biome: BiomeDef = state.boss.exclusive_biome if state.boss != null else null
	if exclusive_biome == null:
		state.content_problems.append("the boss has no exclusive biome")
		if not shared.is_empty():
			exclusive_biome = shared[shared.size() - 1]
	# The exclusive biome always takes an index of its own, so biome_index tells its cells (patches included) apart.
	map.biomes.append(exclusive_biome)
	state.exclusive_biome = map.biomes.size() - 1
	var picks := PackedInt32Array()
	picks.resize(map.regions.size())
	for region: WorldRegion in map.regions:
		if region.exclusive:
			picks[region.id] = state.exclusive_biome
			continue
		var weights := PackedFloat64Array()
		for biome: BiomeDef in shared:
			weights.append(_weight(biome, region.ring))
		var pick := rng.pick_weighted(weights)
		if shared.is_empty():
			picks[region.id] = state.exclusive_biome
		else:
			picks[region.id] = 0 if _all_zero(weights) else pick
	_fix_up(state, picks)
	for region: WorldRegion in map.regions:
		region.biome = map.biomes[picks[region.id]]
	for i in state.width * state.height:
		var r := map.region_index[i]
		map.biome_index[i] = picks[r] if r != WorldMap.NO_REGION else 0


# The fix-up (GDD §10.3): in each ring, every shared biome with a weight there must appear once; when one is missing,
# the lowest-index region whose biome occurs more than once in that ring switches to it.
static func _fix_up(state: WorldBuildState, picks: PackedInt32Array) -> void:
	var shared := state.request.biomes
	for ring in state.config.ring_count():
		var members: Array[int] = []
		for region: WorldRegion in state.map.regions:
			if region.ring == ring and not region.exclusive:
				members.append(region.id)
		for b in shared.size():
			if _weight(shared[b], ring) <= 0.0:
				continue
			var present := false
			for id in members:
				if picks[id] == b:
					present = true
					break
			if present:
				continue
			for id in members:
				var count := 0
				for other in members:
					if picks[other] == picks[id]:
						count += 1
				if count > 1:
					picks[id] = b
					break


# Region names (GDD §10.3): R0 and the exclusive region have fixed names; the others a prefix drawn without repeats
# plus a noun of their biome.
static func _draw_names(state: WorldBuildState, rng: SeededRng) -> void:
	var prefixes := state.config.region_prefixes.duplicate()
	for region: WorldRegion in state.map.regions:
		if region.ring == 0:
			region.display_name = state.config.heartland_name
			continue
		if region.exclusive:
			var fixed := state.boss.exclusive_region_name if state.boss != null else ""
			region.display_name = fixed if not fixed.is_empty() else region.biome.display_name
			continue
		var prefix := ""
		if not prefixes.is_empty():
			var p := rng.next_int(0, prefixes.size())
			prefix = prefixes[p]
			prefixes.remove_at(p)
		var nouns := region.biome.name_nouns if region.biome != null else PackedStringArray()
		var noun := nouns[rng.next_int(0, nouns.size())] if not nouns.is_empty() else "Lands"
		region.prefix = prefix
		region.display_name = ("%s %s" % [prefix, noun]).strip_edges()


static func _weight(biome: BiomeDef, ring: int) -> float:
	if biome == null or ring < 0 or ring >= biome.ring_weights.size():
		return 0.0
	return maxf(0.0, biome.ring_weights[ring])


static func _all_zero(weights: PackedFloat64Array) -> bool:
	for w in weights:
		if w > 0.0:
			return false
	return true
