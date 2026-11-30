extends TestCase
## The WorldBuilder's property tests (GDD §10.12, §18.9 "World generation"): over 50 seeds of the regular suite, every
## Standard island built from the fixture's content (WorldFixture) is checked here independently of the validator:
## connectivity, access, the lair walk, the counts of §10.7, the exclusions, every spacing rule, the boss's placement,
## the region-size floors in open cells, the creatures' start state, and the first-attempt rate (the soak suite's
## target is 98 % over 1,000 seeds; 50 seeds must reach 46 and never re-seed). Ten seeds per test keep each under the
## runner's watchdog; the last test sums them.

## The first seed; the suite builds FIRST .. FIRST + 49.
const FIRST := 20261130
## Seeds per test.
const CHUNK := 10
## Chunks (5 × 10 = 50 seeds).
const CHUNKS := 5
## Islands that must pass on their first attempt among the 50.
const FIRST_ATTEMPT_FLOOR := 46

## seed -> [attempt, reseeds, roaming creatures] for the summary.
var _stats: Dictionary = {}


func test_world_properties_seeds_00_09() -> void:
	_run_chunk(0)


func test_world_properties_seeds_10_19() -> void:
	_run_chunk(1)


func test_world_properties_seeds_20_29() -> void:
	_run_chunk(2)


func test_world_properties_seeds_30_39() -> void:
	_run_chunk(3)


func test_world_properties_seeds_40_49() -> void:
	_run_chunk(4)


func test_world_properties_summary_first_attempts_and_no_reseed() -> void:
	for chunk in CHUNKS:
		if not _stats.has(FIRST + chunk * CHUNK):
			_run_chunk(chunk)
	var first := 0
	var reseeds := 0
	var creatures := 0
	for seed_value: int in _stats:
		var row: Array = _stats[seed_value]
		first += int(int(row[0]) == 1 and int(row[1]) == 0)
		reseeds += int(row[1])
		creatures += int(row[2])
	print("    %d/%d islands passed on their first attempt, %d re-seeds, %.1f roaming creatures on average" % [first,
			_stats.size(), reseeds, float(creatures) / maxf(1.0, float(_stats.size()))])
	assert_eq(_stats.size(), CHUNK * CHUNKS)
	assert_eq(reseeds, 0, "no seed needs a re-seed (GDD §10.12)")
	assert_true(first >= FIRST_ATTEMPT_FLOOR, "%d of 50 passed on attempt 1" % first)


func _run_chunk(chunk: int) -> void:
	for k in CHUNK:
		var seed_value := FIRST + chunk * CHUNK + k
		var world := WorldBuilder.build(WorldFixture.request(seed_value))
		assert_not_null(world)
		if world == null:
			continue
		_stats[seed_value] = [world.attempt, world.reseeds, _roamers(world).size()]
		_check(world, "seed %d" % seed_value)
		_dispose(world)


# --- the properties ----------------------------------------------------------------------------------------------

func _check(world: BuiltWorld, label: String) -> void:
	assert_true(world.valid, "%s builds" % label)
	assert_eq(world.content_problems, PackedStringArray(), "%s lacks no content" % label)
	var reach := _reach(world.map, world.hero_start)
	_check_connectivity(world, reach, label)
	_check_access(world, reach, label)
	_check_lair(world, label)
	_check_counts(world, label)
	_check_exclusions(world, label)
	_check_spacing(world, label)
	_check_boss(world, label)
	_check_regions(world, label)
	_check_entities(world, label)


func _check_connectivity(world: BuiltWorld, reach: PackedInt32Array, label: String) -> void:
	var map := world.map
	var missed := 0
	for i in map.width * map.height:
		if reach[i] < 0 and _passable(map, map.cell_at(i)):
			missed += 1
	assert_eq(missed, 0, "%s: every open cell is reachable from the hero's start" % label)


func _check_access(world: BuiltWorld, reach: PackedInt32Array, label: String) -> void:
	var map := world.map
	for e: Entity in world.registry.live():
		if not (e.is_poi() or e.is_structure() or e.interact == Enums.InteractKind.CHEST):
			continue
		var ok := false
		for n: Vector2i in Spawner.access_cells(map, e.cell):
			if reach[map.cell_index(n)] >= 0:
				ok = true
		assert_true(ok, "%s: %s at %s can be reached and used" % [label, e.template.id, e.cell])


func _check_lair(world: BuiltWorld, label: String) -> void:
	var map := world.map
	var lair := world.lair_cell
	var walk := _reach(map, world.camp_cell)
	var steps := walk[map.cell_index(lair)]
	var straight := Dir8.chebyshev(world.camp_cell, lair)
	assert_true(steps >= 26, "%s: the walk to the lair is %d steps (≥ 26)" % [label, steps])
	assert_true(float(steps) <= 1.6 * float(straight), "%s: the walk %d ≤ 1.6 × %d" % [label, steps, straight])
	assert_true(absi(roundi(map.distance_from_center(lair)) - 38) <= 1, "%s: the lair at d %.1f" % [label,
			map.distance_from_center(lair)])
	assert_true(WorldGeometry.angle_between(map.bearing_of(lair), world.boss_bearing) <= 20.0,
			"%s: the lair within θ_b ± 20°" % label)
	for offset: Vector2i in WorldGeometry.disc(5):
		var c := lair + offset
		assert_eq(map.terrain_at(c), Enums.Terrain.GROUND, "%s: the lair's clearing is open at %s" % [label, c])
		assert_eq(map.region_index_at(c), world.exclusive_region, "%s: the clearing joined the exclusive region" % label)
	var walls := 0
	for offset: Vector2i in WorldGeometry.ring(5, 7):
		if map.terrain_at(lair + offset) == Enums.Terrain.ROCK:
			walls += 1
	assert_true(walls > 20, "%s: the lair has its wall ring (%d ROCK cells)" % [label, walls])


func _check_counts(world: BuiltWorld, label: String) -> void:
	var expected := {
		Enums.SiteKind.CAMP: 1, Enums.SiteKind.LAIR: 1, Enums.SiteKind.STRUCTURE: 3, Enums.SiteKind.CLUE_SITE: 3,
		Enums.SiteKind.TRADER: 4, Enums.SiteKind.QUEST_GIVER: 6, Enums.SiteKind.QUEST_SITE: 1,
		Enums.SiteKind.FOUNTAIN: 8, Enums.SiteKind.BIG_CHEST: 2, Enums.SiteKind.SHRINE: 6, Enums.SiteKind.CHEST: 24,
		Enums.SiteKind.MIMIC: 0,
	}
	for kind: int in expected:
		assert_eq(world.sites_of(kind).size(), expected[kind], "%s: %s sites" % [label, Enums.SiteKind.keys()[kind]])
	var per_ring := {
		Enums.SiteKind.TRADER: [1, 1, 1, 1], Enums.SiteKind.FOUNTAIN: [1, 2, 2, 3],
		Enums.SiteKind.CHEST: [0, 6, 8, 10], Enums.SiteKind.BIG_CHEST: [0, 0, 1, 1], Enums.SiteKind.SHRINE: [0, 0, 3, 3],
		Enums.SiteKind.CLUE_SITE: [0, 1, 1, 1], Enums.SiteKind.QUEST_GIVER: [1, 2, 2, 1],
	}
	for kind: int in per_ring:
		var counts := [0, 0, 0, 0]
		for site: PlacedSite in world.sites_of(kind):
			counts[site.ring] += 1
		assert_eq(counts, per_ring[kind], "%s: %s per ring" % [label, Enums.SiteKind.keys()[kind]])
	for site: PlacedSite in world.sites:
		var want := 0
		match site.kind:
			Enums.SiteKind.SHRINE, Enums.SiteKind.BIG_CHEST:
				want = 1
			Enums.SiteKind.STRUCTURE:
				want = 2
		assert_eq(site.member_ids.size() if site.kind != Enums.SiteKind.CAMP else want, want,
				"%s: the %s at %s has its guards" % [label, Enums.SiteKind.keys()[site.kind], site.cell])
		if site.kind == Enums.SiteKind.SHRINE or site.kind == Enums.SiteKind.BIG_CHEST:
			for member_id in site.member_ids:
				var guard := world.registry.get_entity(member_id)
				assert_eq(guard.ward_id, site.entity_id, "%s: the guard wards its chest" % label)
				assert_eq(guard.level, world.config.band_of(site.ring).y, "%s: a guard stands at its band's top" % label)
		if site.kind == Enums.SiteKind.STRUCTURE:
			for member_id in site.member_ids:
				var guardian := world.registry.get_entity(member_id)
				assert_eq(guardian.ward_id, site.entity_id)
				assert_true(Dir8.chebyshev(guardian.cell, site.cell) <= 2, "%s: a guardian within 2 of its structure"
						% label)
				assert_eq(guardian.roam_radius, 2)
				assert_eq(guardian.leash, 8)
	var clues := 0
	for slot: QuestSlot in world.quest_slots:
		clues += int(slot.quest.is_clue)
		assert_true(slot.giver_id != 0, "%s: every slot has its giver" % label)
	assert_eq(clues, 2, "%s: exactly 2 clue quests" % label)


func _check_exclusions(world: BuiltWorld, label: String) -> void:
	var map := world.map
	var exclusive := world.boss.exclusive_biome
	var banned: Array[int] = [Enums.SiteKind.TRADER, Enums.SiteKind.QUEST_GIVER, Enums.SiteKind.FOUNTAIN,
			Enums.SiteKind.SHRINE, Enums.SiteKind.BIG_CHEST, Enums.SiteKind.CLUE_SITE, Enums.SiteKind.QUEST_SITE]
	var camp_members: Array[int] = world.sites_of(Enums.SiteKind.CAMP)[0].member_ids
	for site: PlacedSite in world.sites:
		if banned.has(site.kind):
			for offset: Vector2i in WorldGeometry.square(1):
				assert_false(map.biome_of(site.cell + offset) == exclusive, "%s: no %s in the exclusive biome at %s"
						% [label, Enums.SiteKind.keys()[site.kind], site.cell])
		var in_camp := site.kind == Enums.SiteKind.CAMP or camp_members.has(site.entity_id)
		if not in_camp:
			assert_true(WorldGeometry.distance_sq(site.cell, world.camp_cell) > 100,
					"%s: no site but the camp's within 10 of the campfire (%s at %s)" % [label,
					Enums.SiteKind.keys()[site.kind], site.cell])
	var dispositions: Dictionary = WorldFixture.content()["dispositions"]
	for e: Entity in world.registry.live():
		if e.brain == null:
			continue
		assert_true(Dir8.chebyshev(e.cell, world.camp_cell) > 6, "%s: no creature within 6 of the campfire" % label)
		if map.ring_of(e.cell) == 0:
			assert_ne(int(dispositions.get(e.template, Enums.Disposition.HOSTILE)), Enums.Disposition.HOSTILE,
					"%s: no Hostile creature in R0 (%s)" % [label, e.template.id])


func _check_spacing(world: BuiltWorld, label: String) -> void:
	var config := world.config
	var sites := world.sites
	var camp_members: Array[int] = world.sites_of(Enums.SiteKind.CAMP)[0].member_ids
	var slack := 2.0 * float(config.spacing_relaxations)
	for a in sites.size():
		var sa := sites[a]
		var a_camp := sa.kind == Enums.SiteKind.CAMP or camp_members.has(sa.entity_id)
		if sa.kind != Enums.SiteKind.LAIR and not a_camp:
			for offset: Vector2i in WorldGeometry.square(2):
				assert_true(world.map.is_land(sa.cell + offset), "%s: the %s at %s stands 3 inside the coast" % [label,
						Enums.SiteKind.keys()[sa.kind], sa.cell])
		for b in range(a + 1, sites.size()):
			var sb := sites[b]
			var b_camp := sb.kind == Enums.SiteKind.CAMP or camp_members.has(sb.entity_id)
			if a_camp and b_camp:
				continue
			var d := sqrt(float(WorldGeometry.distance_sq(sa.cell, sb.cell)))
			var need := _spacing(config, sa.kind, sb.kind, slack)
			assert_true(d >= need - 0.0001, "%s: %s at %s and %s at %s are %.2f apart (≥ %.1f)" % [label,
					Enums.SiteKind.keys()[sa.kind], sa.cell, Enums.SiteKind.keys()[sb.kind], sb.cell, d, need])
	var caps := {Enums.SiteKind.TRADER: 1, Enums.SiteKind.QUEST_GIVER: 2, Enums.SiteKind.FOUNTAIN: 2,
			Enums.SiteKind.BIG_CHEST: 1, Enums.SiteKind.SHRINE: 2, Enums.SiteKind.CLUE_SITE: 1}
	for kind: int in caps:
		var per_region := {}
		for site: PlacedSite in world.sites_of(kind):
			per_region[site.region] = int(per_region.get(site.region, 0)) + 1
		for region: int in per_region:
			assert_true(int(per_region[region]) <= int(caps[kind]), "%s: at most %d %s per region" % [label,
					caps[kind], Enums.SiteKind.keys()[kind]])


# GDD §10.7's spacing between site kinds [param a] and [param b] (the same kind's after its relaxations).
static func _spacing(config: WorldConfig, a: int, b: int, slack: float) -> float:
	var a_chest := a == Enums.SiteKind.CHEST or a == Enums.SiteKind.MIMIC
	var b_chest := b == Enums.SiteKind.CHEST or b == Enums.SiteKind.MIMIC
	if a_chest and b_chest:
		return 6.0
	if a_chest or b_chest:
		var other := b if a_chest else a
		if other == Enums.SiteKind.STRUCTURE:
			return 6.0
		if other == Enums.SiteKind.LAIR:
			return 8.0
		return 4.0
	var need := 6.0
	if a == Enums.SiteKind.STRUCTURE or a == Enums.SiteKind.LAIR or b == Enums.SiteKind.STRUCTURE \
			or b == Enums.SiteKind.LAIR:
		need = 10.0
	if a == b:
		need = maxf(need, float(config.spacing_same[a]) - slack)
	return need


func _check_boss(world: BuiltWorld, label: String) -> void:
	var map := world.map
	var boss := world.registry.get_entity(world.boss_id)
	assert_not_null(boss, "%s: the boss stands" % label)
	if boss != null:
		assert_eq(boss.cell, world.lair_cell, "%s: on the lair center" % label)
	var structures := world.sites_of(Enums.SiteKind.STRUCTURE)
	var inside := 0
	var beside := 0
	var excl := map.regions[world.exclusive_region]
	for site: PlacedSite in structures:
		var region := map.regions[site.region]
		if region.exclusive:
			inside += 1
		elif region.ring == excl.ring and (posmod(region.sector - excl.sector, 4) == 1
				or posmod(excl.sector - region.sector, 4) == 1):
			beside += 1
			for offset: Vector2i in WorldGeometry.disc(5):
				if map.is_land(site.cell + offset):
					assert_true(map.biome_of(site.cell + offset) == world.boss.exclusive_biome,
							"%s: the structure at %s patches its disc with the exclusive biome" % [label, site.cell])
		assert_true(WorldGeometry.distance_sq(site.cell, world.lair_cell) >= 100, "%s: a structure 10 from the lair"
				% label)
		for other: PlacedSite in structures:
			if other != site:
				assert_true(WorldGeometry.distance_sq(site.cell, other.cell) >= 256, "%s: structures 16 apart" % label)
		var e := world.registry.get_entity(site.entity_id)
		assert_true(e.structure_def == world.boss.structure, "%s: the structure carries its StructureDef" % label)
		assert_eq(e.level, 13, "%s: a structure at the R3 band top" % label)
	assert_eq(inside, 1, "%s: one structure inside the exclusive region" % label)
	assert_eq(beside, 2, "%s: one in each outer region beside it" % label)
	var clue_rings: Array[int] = []
	for site: PlacedSite in world.sites_of(Enums.SiteKind.CLUE_SITE):
		clue_rings.append(site.ring)
		assert_true(WorldGeometry.angle_between(map.bearing_of(site.cell), world.boss_bearing) <= 60.0,
				"%s: a clue site within θ_b ± 60°" % label)
	assert_eq(clue_rings, [1, 2, 3] as Array[int], "%s: the clue trail runs R1, R2, R3" % label)


func _check_regions(world: BuiltWorld, label: String) -> void:
	var names := {}
	var map := world.map
	for region: WorldRegion in map.regions:
		var floor_open := 200
		if region.ring == 0:
			floor_open = 150
		elif region.exclusive:
			floor_open = 380
		assert_true(region.open_cells >= floor_open, "%s: %s keeps %d open cells (≥ %d)" % [label, region.display_name,
				region.open_cells, floor_open])
		assert_false(names.has(region.display_name), "%s: region names are unique" % label)
		names[region.display_name] = true
		assert_true(map.region_index_at(region.label_anchor) == region.id, "%s: the label anchor lies in its region"
				% label)
		if region.ring > 0 and not region.exclusive:
			assert_true(region.biome.name_nouns.has(region.display_name.get_slice(" ", 1)),
					"%s: %s takes its biome's noun" % [label, region.display_name])
		assert_eq(region.level_band, world.config.band_of(region.ring))
	# The shared biomes allowed in a ring all appear there (the fix-up): R1 holds both Meadow and Woods.
	var r1 := {}
	for region: WorldRegion in map.regions:
		if region.ring == 1:
			r1[region.biome] = true
	assert_eq(r1.size(), 2, "%s: R1 holds both shared biomes" % label)


func _check_entities(world: BuiltWorld, label: String) -> void:
	var map := world.map
	var taken := {}
	for e: Entity in world.registry.live():
		assert_eq(map.terrain_at(e.cell), Enums.Terrain.GROUND, "%s: %s stands on GROUND" % [label, e.template.id])
		if e.blocks_cell():
			assert_false(taken.has(e.cell), "%s: one blocker per cell at %s" % [label, e.cell])
			taken[e.cell] = true
	var leaders := 0
	for e: Entity in _roamers(world):
		assert_eq(e.home, e.cell, "%s: a roamer's home is its spawn cell" % label)
		assert_true(e.level >= world.config.band_of(map.ring_of(e.cell)).x - 0
				and e.level <= world.config.band_of(map.ring_of(e.cell)).y, "%s: %s's level %d in its ring's band"
				% [label, e.template.id, e.level])
		leaders += int(e.group_id == 0 or e.group_id == e.id)
	var roamers := _roamers(world).size()
	assert_true(roamers >= 80 and roamers <= 140, "%s: %d roaming creatures (GDD ≈ 112)" % [label, roamers])
	assert_true(leaders > 0)


# --- helpers ---------------------------------------------------------------------------------------------------

# The roaming creatures: every creature that is not a site's member and not the boss.
func _roamers(world: BuiltWorld) -> Array[Entity]:
	var members := {}
	for site: PlacedSite in world.sites:
		for member_id in site.member_ids:
			members[member_id] = true
	var out: Array[Entity] = []
	for e: Entity in world.registry.live():
		if e.brain != null and e.id != world.boss_id and not members.has(e.id):
			out.append(e)
	return out


static func _passable(map: WorldMap, c: Vector2i) -> bool:
	if not map.is_walkable(c):
		return false
	var blocker := map.occupancy.blocker_at(c)
	return blocker == null or blocker.can_move


# Steps from [param start] over passable cells with the corner rule (an independent flood of the test's own).
static func _reach(map: WorldMap, start: Vector2i) -> PackedInt32Array:
	var field := PackedInt32Array()
	field.resize(map.width * map.height)
	field.fill(-1)
	field[map.cell_index(start)] = 0
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			var j := map.cell_index(n)
			if j < 0 or field[j] >= 0 or not _passable(map, n) or not map.corner_ok(c, n):
				continue
			field[j] = field[map.cell_index(c)] + 1
			queue.append(n)
	return field


static func _dispose(world: BuiltWorld) -> void:
	for e: Entity in world.registry.live():
		e.dispose()
	world.registry.dispose()
