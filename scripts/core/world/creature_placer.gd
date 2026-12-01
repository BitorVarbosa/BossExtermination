class_name CreaturePlacer
extends RefCounted
## WorldBuilder step 6, the roaming creatures (GDD §10.10, §11.7, §11.8), on the `spawn` stream. Each region, in id
## order, gets round_half_even(density(ring) × open cells / 100) creatures (R0 at least 2), placed one at a time:
## 1. a cell drawn from the region's open cells (GROUND, not reserved, free, more than 6 from the campfire; row-major,
##    each drawn cell leaves the list), refused unless it stands at least 3 (Chebyshev) from every roaming creature
##    placed so far;
## 2. a kind drawn from the spawn table of the biome under the cell (a structure patch's exclusive biome included),
##    keeping the kinds whose level range meets the ring band, whose lowest level is not above the cell's depth level
##    (BE phase E1) and whose min_ring allows the ring; R0 keeps only the Passive, Timid and Skittish kinds;
## 3. a level: round(lerp(band low, band high, t)) by the cell's depth t in its ring, plus a jitter of −1, 0 or +1 (one
##    draw), clamped to the band and the kind's range;
## 4. a champion roll for a Hostile, non-Minion leader where the ring's chance is above 0 (B3's champion layer
##    draws its powers on the same stream);
## 5. its group: the entry's group size (group_min..group_max, one draw when they differ) and followers, on free cells
##    within Chebyshev 2 of the leader (ring 1 then ring 2, Dir8.ALL8 order), trimmed to the budget; the whole group
##    shares the leader's id as group_id and counts toward the budget;
## 6. its start state: home on its cell, its template's roam radius and leash, unaware.
## Never instantiated.


## Runs step 6 on [param state].
static func run(state: WorldBuildState) -> bool:
	var rng := state.stream(WorldBuildState.STREAM_SPAWN)
	var spacing := PackedByteArray()
	spacing.resize(state.width * state.height)
	spacing.fill(0)
	for region: WorldRegion in state.map.regions:
		var budget := budget_of(state, region)
		if budget <= 0:
			continue
		_fill_region(state, rng, region, budget, spacing)
	return state.ok()


## Region [param region]'s roaming budget (GDD §10.10): round_half_even(density × open cells / 100); R0 at least
## WorldConfig.r0_min_creatures.
static func budget_of(state: WorldBuildState, region: WorldRegion) -> int:
	var config := state.config
	var density := float(config.densities[region.ring]) if region.ring < config.densities.size() else 0.0
	var budget := round_half_even(density * float(region.open_cells) / 100.0)
	if region.ring == 0:
		budget = maxi(budget, config.r0_min_creatures)
	return budget


## [param x] rounded to the nearest integer, halves to the even one (GDD §6: round_half_even).
static func round_half_even(x: float) -> int:
	var lower := floorf(x)
	var diff := x - lower
	if diff > 0.5:
		return int(lower) + 1
	if diff < 0.5:
		return int(lower)
	return int(lower) if int(lower) % 2 == 0 else int(lower) + 1


static func _fill_region(state: WorldBuildState, rng: SeededRng, region: WorldRegion, budget: int,
		spacing: PackedByteArray) -> void:
	var map := state.map
	var config := state.config
	var cells := PackedInt32Array()
	for i in state.region_cells[region.id]:
		if _open(state, state.cell_of(i)):
			cells.append(i)
	var band := config.band_of(region.ring)
	var placed := 0
	while placed < budget and not cells.is_empty():
		var k := rng.next_int(0, cells.size())
		var i := cells[k]
		cells.remove_at(k)
		var c := state.cell_of(i)
		if spacing[i] != 0 or not map.is_free(c):
			continue
		var biome := map.biome_at(c)
		var table: SpawnTable = biome.spawn_table if biome != null else null
		var entry := Weighted.pick_entry(rng, _choices(state, table, region.ring, band, state.depth_level(c))) \
				as SpawnEntry
		if entry == null or entry.template == null:
			continue
		var template := entry.template
		var level := _level(state, rng, template, c, band)
		var leader := state.spawn(template, c, {"level": level})
		if leader == null:
			continue
		_start(state, leader, c, spacing)
		placed += 1
		_roll_champion(state, rng, leader, template, region.ring)
		var group := _group_of(state, rng, entry)
		if group.is_empty():
			continue
		leader.group_id = leader.id
		var free := _follower_cells(state, c, region.id)
		for member: EntityTemplate in group:
			if placed >= budget or free.is_empty():
				break
			var cell: Vector2i = free.pop_front()
			var follower := state.spawn(member, cell, {"level": StructureStamper.fit_level(member, level)})
			if follower == null:
				continue
			_start(state, follower, cell, spacing)
			follower.group_id = leader.id
			placed += 1


# An open cell for a roaming creature: GROUND, not reserved, free, beyond the camp's creature clearance.
static func _open(state: WorldBuildState, c: Vector2i) -> bool:
	var i := state.idx(c)
	if i < 0 or not state.is_open_ground(c) or state.reserved[i] != 0 or not state.map.is_free(c):
		return false
	return Dir8.chebyshev(c, state.center) > state.config.camp_creature_clearance


# The entries of [param table] a cell of [param ring], [param band] and depth level [param depth] may draw (GDD
# §10.10 step 2, §11.7). BE phase E1: a kind whose lowest level is above the cell's depth level (before the jitter) is
# left out, so a kind is never raised above the depth it stands at: the Rat King (from L3) and the Owlbear stay in R1's
# outer half, the Ogre Brute and the Shadow Wraith (from L6) off R2's inner edge.
static func _choices(state: WorldBuildState, table: SpawnTable, ring: int, band: Vector2i,
		depth: int) -> Array[SpawnEntry]:
	var out: Array[SpawnEntry] = []
	if table == null:
		return out
	for entry: SpawnEntry in table.enemies:
		if entry == null or entry.template == null or entry.template.behavior == null:
			continue
		if FloorBands.overlap(entry.template, band) == FloorBands.NONE:
			continue
		if entry.template.level_min > depth:
			continue
		var min_ring: Variant = entry.get(&"min_ring")
		if min_ring is int and int(min_ring) > ring:
			continue
		if ring == 0 and state.disposition_of(entry.template) == Enums.Disposition.HOSTILE:
			continue
		out.append(entry)
	return out


# The depth-biased level (GDD §10.10 step 3): one jitter draw.
static func _level(state: WorldBuildState, rng: SeededRng, template: EntityTemplate, c: Vector2i,
		band: Vector2i) -> int:
	var level := clampi(state.depth_level(c) + rng.next_int(-1, 2), band.x, band.y)
	return StructureStamper.fit_level(template, level)


# Home on its cell, its template's roam radius and leash (unless B3's Dispositions.setup already made it an island
# creature at spawn, Timid and Skittish kinds without a leash); its cell and the cells within the spacing take no
# leader.
static func _start(state: WorldBuildState, e: Entity, c: Vector2i, spacing: PackedByteArray) -> void:
	if e.home != c:
		e.home = c
		e.roam_radius = e.template.roam_radius
		e.leash = e.template.leash
	state.roamers.append(e)
	var reach := maxi(state.config.creature_spacing - 1, 0)
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var j := state.idx(c + Vector2i(dx, dy))
			if j >= 0:
				spacing[j] = 1


# GDD §11.8: a Hostile, non-Minion leader rolls its ring's champion chance; a hit hands it to B3's champion layer.
static func _roll_champion(state: WorldBuildState, rng: SeededRng, leader: Entity, template: EntityTemplate,
		ring: int) -> void:
	var chances := state.config.champion_chances
	var chance := float(chances[ring]) if ring < chances.size() else 0.0
	if chance <= 0.0 or template.rank == Enums.Rank.MINION or not template.can_move:
		return
	if state.disposition_of(template) != Enums.Disposition.HOSTILE:
		return
	if rng.chance(chance) and state.request.champion_maker.is_valid():
		state.request.champion_maker.call(leader, ring, rng)


# The members beyond the leader (GDD §11.7): B3's SpawnEntry fields group_min..group_max of its own kind (one draw
# when they differ), then its followers kind, followers_min..followers_max of them (one draw when they differ). Read
# by name, so an entry without them (DD's) is a single creature.
static func _group_of(_state: WorldBuildState, rng: SeededRng, entry: SpawnEntry) -> Array[EntityTemplate]:
	var out: Array[EntityTemplate] = []
	var size := _count(rng, entry.get(&"group_min"), entry.get(&"group_max"))
	for _n in maxi(size - 1, 0):
		out.append(entry.template)
	var followers: Variant = entry.get(&"followers")
	if followers is EntityTemplate:
		var count := _count(rng, entry.get(&"followers_min"), entry.get(&"followers_max"))
		for _n in count:
			out.append(followers as EntityTemplate)
	return out


# A count between [param low] and [param high] (ints; one next_int when they differ); 1 for a missing low.
static func _count(rng: SeededRng, low: Variant, high: Variant) -> int:
	if not (low is int):
		return 1
	var lo := int(low)
	var hi := int(high) if high is int else lo
	return lo if hi <= lo else rng.next_int(lo, hi + 1)


# The free cells within Chebyshev 2 of [param c] where a follower may stand: ring 1 in Dir8.ALL8 order, then ring 2
# (row-major), each open and in the leader's region [param region] (so no Hostile follower strays into R0; GDD §10.10
# step 5).
static func _follower_cells(state: WorldBuildState, c: Vector2i, region: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in Dir8.ALL8:
		if _open(state, c + d) and state.map.region_index[state.idx(c + d)] == region:
			out.append(c + d)
	for offset: Vector2i in WorldGeometry.chebyshev_band(2, 2):
		if _open(state, c + offset) and state.map.region_index[state.idx(c + offset)] == region:
			out.append(c + offset)
	return out
