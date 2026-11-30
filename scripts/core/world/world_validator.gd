class_name WorldValidator
extends RefCounted
## WorldBuilder step 9, the validation (GDD §10.12): connectivity (an 8-way flood fill with the corner rule from the
## hero's start reaches every GROUND cell without a never-moving blocker), access (every interactable and structure has
## a reachable neighbour it can be used or hit from), the lair (its clearing reachable; the walk from the campfire to
## its center at least 26 steps and at most 1.6 × its Chebyshev distance), the counts of §10.7, the exclusions (no
## trader, quest giver, fountain, shrine, big chest, clue site or quest site in the exclusive biome, patches included;
## no Hostile creature in R0; no site but the camp's within 10 of the campfire; no creature within 6), every spacing
## rule (same-kind spacing after its allowed relaxations), the region-size floors in open cells and the boss rules
## (structures 16 apart and 10 from the lair). Any failure fails the attempt. Also computes the world hash the
## determinism tests pin. Never instantiated.


## The failures of [param state]'s island (empty = it passes).
static func validate(state: WorldBuildState) -> PackedStringArray:
	var out := PackedStringArray()
	var masks := BlockerMasks.new(state)
	var reach := _reach(state, masks, state.hero_start)
	_check_connectivity(state, masks, reach, out)
	_check_access(state, reach, out)
	_check_lair(state, masks, out)
	_check_counts(state, out)
	_check_exclusions(state, out)
	_check_spacing(state, out)
	_check_region_sizes(state, out)
	_check_boss(state, out)
	return out


## The walking distance (8-way steps with the corner rule) from [param start] to every cell of [param map], over
## walkable cells without a never-moving blocker; -1 where it is not reachable. The start counts as reached even when
## something stands on it (the campfire).
static func reach_field(map: WorldMap, start: Vector2i) -> PackedInt32Array:
	var field := PackedInt32Array()
	field.resize(map.width * map.height)
	field.fill(-1)
	var s := map.cell_index(start)
	if s < 0:
		return field
	field[s] = 0
	var queue := PackedInt32Array([s])
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var c := map.cell_at(i)
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			var j := map.cell_index(n)
			if j < 0 or field[j] >= 0 or not passable(map, n) or not map.corner_ok(c, n):
				continue
			field[j] = field[i] + 1
			queue.append(j)
	return field


# reach_field from the masks and the terrain bytes (the same answers, without a lookup per cell).
static func _reach(state: WorldBuildState, masks: BlockerMasks, start: Vector2i) -> PackedInt32Array:
	var w := state.width
	var h := state.height
	var terrain := state.map.terrain
	var fixed := masks.fixed
	var ground := Enums.Terrain.GROUND
	var field := PackedInt32Array()
	field.resize(w * h)
	field.fill(-1)
	var s := state.idx(start)
	if s < 0:
		return field
	field[s] = 0
	var queue := PackedInt32Array([s])
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var x := i % w
		@warning_ignore("integer_division")
		var y := i / w
		var next := field[i] + 1
		for d: Vector2i in Dir8.ALL8:
			var nx := x + d.x
			var ny := y + d.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var j := ny * w + nx
			if field[j] >= 0 or terrain[j] != ground or fixed[j] != 0:
				continue
			if d.x != 0 and d.y != 0 and (terrain[y * w + nx] != ground or terrain[ny * w + x] != ground):
				continue
			field[j] = next
			queue.append(j)
	return field


## True when [param c] is walkable terrain without a never-moving blocker (creatures move away; GDD §10.6).
static func passable(map: WorldMap, c: Vector2i) -> bool:
	if not map.is_walkable(c):
		return false
	var blocker := map.occupancy.blocker_at(c)
	return blocker == null or blocker.can_move


## The world hash of a built island (GDD §10.11, §18.9): MD5 over its terrain, regions and biomes, every entity in
## registry order (template id, cell, level) and every site (kind, cell, entity), folded to a non-negative 31-bit
## int. Two builds of the same (seed, boss, mode) give the same hash.
static func world_hash(map: WorldMap, registry: EntityRegistry, sites: Array[PlacedSite],
		slots: Array[QuestSlot]) -> int:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(map.terrain)
	ctx.update(map.region_index)
	ctx.update(map.biome_index.to_byte_array())
	var lines := PackedStringArray()
	if registry != null:
		for e: Entity in registry.live():
			var template_id := String(e.template.id) if e.template != null else "-"
			lines.append("%d %s %d,%d L%d g%d w%d" % [e.id, template_id, e.cell.x, e.cell.y, e.level, e.group_id,
					e.ward_id])
	for site: PlacedSite in sites:
		lines.append("site %d %d,%d r%d #%d e%d %s" % [site.kind, site.cell.x, site.cell.y, site.region, site.index,
				site.entity_id, site.display_name])
	for slot: QuestSlot in slots:
		var quest_id := String(slot.quest.id) if slot.quest != null else "-"
		lines.append("slot %d %s %s %d,%d" % [slot.ring, quest_id, slot.giver_name, slot.site_cell.x, slot.site_cell.y])
	for region: WorldRegion in map.regions:
		lines.append("region %d %s %d %d" % [region.id, region.display_name, region.land_cells, region.open_cells])
	ctx.update("\n".join(lines).to_utf8_buffer())
	var digest := ctx.finish()
	return ((digest[0] << 24) | (digest[1] << 16) | (digest[2] << 8) | digest[3]) & 0x7FFFFFFF


static func _check_connectivity(state: WorldBuildState, masks: BlockerMasks, reach: PackedInt32Array,
		out: PackedStringArray) -> void:
	var missed := 0
	var first := Vector2i(-1, -1)
	for i in state.width * state.height:
		if reach[i] >= 0:
			continue
		var c := state.cell_of(i)
		if masks.passable(c):
			missed += 1
			if first.x < 0:
				first = c
	if missed > 0:
		out.append("connectivity: %d open cells unreachable (first %s)" % [missed, first])


static func _check_access(state: WorldBuildState, reach: PackedInt32Array, out: PackedStringArray) -> void:
	var map := state.map
	for e: Entity in state.registry.live():
		if not ObstaclePlacer.is_interactable(e):
			continue
		var reached := false
		for n: Vector2i in Spawner.access_cells(map, e.cell):
			if reach[map.cell_index(n)] >= 0:
				reached = true
				break
		if not reached:
			out.append("access: %s at %s has no reachable neighbour" % [e.template.id if e.template != null else &"?",
					e.cell])


static func _check_lair(state: WorldBuildState, masks: BlockerMasks, out: PackedStringArray) -> void:
	if state.lair_cell.x < 0:
		out.append("lair: none placed")
		return
	var walk := _reach(state, masks, state.center)
	var steps := walk[state.idx(state.lair_cell)]
	if steps < 0:
		out.append("lair: its center is unreachable")
		return
	var straight := Dir8.chebyshev(state.center, state.lair_cell)
	if steps < state.config.lair_min_walk:
		out.append("lair: the walk is %d steps, under %d" % [steps, state.config.lair_min_walk])
	if float(steps) > state.config.lair_max_detour * float(straight):
		out.append("lair: the walk is %d steps for a distance of %d" % [steps, straight])


static func _check_counts(state: WorldBuildState, out: PackedStringArray) -> void:
	var config := state.config
	var multiplier: float = state.boss.chest_multiplier if state.boss != null else 1.0
	var chests := 0
	for ring in config.ring_count():
		chests += roundi(float(WorldConfig.per_ring(config.chests, ring)) * multiplier)
	var clue_expected := 0
	if state.boss != null:
		for poi: PoiDef in state.boss.clue_sites:
			if poi != null and poi.clue_ring >= 1 and poi.clue_ring <= state.outer_ring() \
					and WorldConfig.per_ring(config.clue_sites, poi.clue_ring) > 0:
				clue_expected += 1
	var quest_sites := 0
	var clues := 0
	var givers := 0
	for slot: QuestSlot in state.quest_slots:
		if slot.quest == null:
			continue
		givers += 1
		if slot.quest.is_clue:
			clues += 1
		var goal := slot.quest.goal
		if slot.quest.site_rule != null and (goal == Enums.QuestGoal.SCOUT or goal == Enums.QuestGoal.SLAY_CHAMPION):
			quest_sites += 1
	var structures := state.boss.structure_count_for(state.mode) if state.boss != null else 0
	var expect := {
		Enums.SiteKind.CAMP: 1,
		Enums.SiteKind.LAIR: 1,
		Enums.SiteKind.STRUCTURE: mini(structures, 3),
		Enums.SiteKind.CLUE_SITE: clue_expected,
		Enums.SiteKind.TRADER: _sum(config.traders),
		Enums.SiteKind.QUEST_GIVER: givers,
		Enums.SiteKind.QUEST_SITE: quest_sites,
		Enums.SiteKind.FOUNTAIN: _sum(config.fountains),
		Enums.SiteKind.BIG_CHEST: _sum(config.big_chests),
		Enums.SiteKind.SHRINE: _sum(config.shrines),
		Enums.SiteKind.CHEST: chests,
	}
	for kind: int in expect:
		var found := state.plans_of(kind).size()
		if found != int(expect[kind]):
			out.append("counts: %d %s sites, expected %d" % [found, Enums.SiteKind.keys()[kind], expect[kind]])
	if state.request.quest_rules != null and clues != state.request.quest_rules.clue_quests:
		out.append("counts: %d clue quests, expected %d" % [clues, state.request.quest_rules.clue_quests])
	# The fixed creatures (GDD §10.10): a guardian per shrine, two per structure, a guard per big chest.
	for plan: WorldSitePlan in state.plans:
		var want := 0
		if plan.site.kind == Enums.SiteKind.SHRINE and state.request.shrine_guardian != null:
			want = 1
		elif plan.site.kind == Enums.SiteKind.BIG_CHEST and state.request.big_chest_guard != null:
			want = 1
		elif plan.site.kind == Enums.SiteKind.STRUCTURE and plan.site.entity_id != 0:
			want = 2
		if plan.site.member_ids.size() < want:
			out.append("counts: the %s at %s has %d of its %d guards" % [Enums.SiteKind.keys()[plan.site.kind],
					plan.site.cell, plan.site.member_ids.size(), want])


static func _check_exclusions(state: WorldBuildState, out: PackedStringArray) -> void:
	var map := state.map
	var banned: Array[int] = [Enums.SiteKind.TRADER, Enums.SiteKind.QUEST_GIVER, Enums.SiteKind.FOUNTAIN,
			Enums.SiteKind.SHRINE, Enums.SiteKind.BIG_CHEST, Enums.SiteKind.CLUE_SITE, Enums.SiteKind.QUEST_SITE]
	for plan: WorldSitePlan in state.plans:
		var kind := plan.site.kind
		if banned.has(kind):
			var cells := plan.footprint if not plan.footprint.is_empty() else PackedInt32Array([state.idx(plan.site.cell)])
			for i in cells:
				if map.biome_index[i] == state.exclusive_biome:
					out.append("exclusions: a %s at %s in the exclusive biome" % [Enums.SiteKind.keys()[kind],
							plan.site.cell])
					break
		if kind != Enums.SiteKind.CAMP and not _is_camp_member(plan):
			if float(WorldGeometry.distance_sq(plan.site.cell, state.center)) <= state.config.camp_clearance \
					* state.config.camp_clearance:
				out.append("exclusions: a %s at %s within %d of the campfire" % [Enums.SiteKind.keys()[kind],
						plan.site.cell, int(state.config.camp_clearance)])
	for e: Entity in state.registry.live():
		if e.brain == null:
			continue
		if Dir8.chebyshev(e.cell, state.center) <= state.config.camp_creature_clearance:
			out.append("exclusions: a creature at %s within %d of the campfire" % [e.cell,
					state.config.camp_creature_clearance])
		if map.ring_of(e.cell) == 0 and state.disposition_of(e.template) == Enums.Disposition.HOSTILE:
			out.append("exclusions: a Hostile %s in R0 at %s" % [e.template.id, e.cell])


static func _check_spacing(state: WorldBuildState, out: PackedStringArray) -> void:
	var config := state.config
	var plans := state.plans
	var slack := 2.0 * float(config.spacing_relaxations)
	for a in plans.size():
		var pa := plans[a].site
		var a_chest := _is_chest(pa.kind)
		var margin := state.sea_dist[state.idx(pa.cell)]
		if pa.kind != Enums.SiteKind.LAIR and not _is_camp_member(plans[a]) and pa.kind != Enums.SiteKind.CAMP \
				and float(margin) < config.coast_margin:
			out.append("spacing: a %s at %s is %d from the coast" % [Enums.SiteKind.keys()[pa.kind], pa.cell, margin])
		for b in range(a + 1, plans.size()):
			var pb := plans[b].site
			if _is_camp_member(plans[a]) and (_is_camp_member(plans[b]) or pb.kind == Enums.SiteKind.CAMP):
				continue
			if _is_camp_member(plans[b]) and pa.kind == Enums.SiteKind.CAMP:
				continue
			var d := sqrt(float(WorldGeometry.distance_sq(pa.cell, pb.cell)))
			var b_chest := _is_chest(pb.kind)
			var need := 0.0
			if a_chest and b_chest:
				need = config.spacing_same[Enums.SiteKind.CHEST]
			elif a_chest or b_chest:
				var other := pb.kind if a_chest else pa.kind
				need = config.spacing_chest.x
				if other == Enums.SiteKind.STRUCTURE:
					need = config.spacing_chest.y
				elif other == Enums.SiteKind.LAIR:
					need = config.spacing_chest.z
			else:
				need = config.spacing_any
				if _is_boss_site(pa.kind) or _is_boss_site(pb.kind):
					need = config.spacing_boss_sites
				if pa.kind == pb.kind and pa.kind < config.spacing_same.size():
					need = maxf(need, float(config.spacing_same[pa.kind]) - slack)
			if d < need - 0.0001:
				out.append("spacing: %s at %s and %s at %s are %.1f apart, under %.1f" % [Enums.SiteKind.keys()[pa.kind],
						pa.cell, Enums.SiteKind.keys()[pb.kind], pb.cell, d, need])
	for region: WorldRegion in state.map.regions:
		for kind in config.region_caps.size():
			var cap := config.region_caps[kind]
			if cap > 0 and state.count_in_region(kind, region.id) > cap:
				out.append("spacing: %s holds more than %d %s sites" % [region.display_name, cap,
						Enums.SiteKind.keys()[kind]])


static func _check_region_sizes(state: WorldBuildState, out: PackedStringArray) -> void:
	var config := state.config
	for region: WorldRegion in state.map.regions:
		var floor_open := config.region_min_open
		if region.ring == 0:
			floor_open = config.r0_min_open
		elif region.exclusive:
			floor_open = config.exclusive_min_open
		if region.open_cells < floor_open:
			out.append("region size: %s has %d open cells, under %d" % [region.display_name, region.open_cells,
					floor_open])


static func _check_boss(state: WorldBuildState, out: PackedStringArray) -> void:
	var structures := state.plans_of(Enums.SiteKind.STRUCTURE)
	for a in structures.size():
		var ca := structures[a].site.cell
		if state.lair_cell.x >= 0 and WorldGeometry.distance_sq(ca, state.lair_cell) < 100:
			out.append("boss: the structure at %s is within 10 of the lair" % ca)
		for b in range(a + 1, structures.size()):
			if WorldGeometry.distance_sq(ca, structures[b].site.cell) < 256:
				out.append("boss: the structures at %s and %s stand within 16" % [ca, structures[b].site.cell])


# A site of the camp's set piece (its trader, fountain or quest giver): ring 0, no footprint of its own.
static func _is_camp_member(plan: WorldSitePlan) -> bool:
	return plan.site.ring == 0 and plan.footprint.is_empty() and plan.site.kind != Enums.SiteKind.CAMP


static func _is_chest(kind: int) -> bool:
	return kind == Enums.SiteKind.CHEST or kind == Enums.SiteKind.MIMIC


static func _is_boss_site(kind: int) -> bool:
	return kind == Enums.SiteKind.STRUCTURE or kind == Enums.SiteKind.LAIR


static func _sum(values: PackedInt32Array) -> int:
	var total := 0
	for v in values:
		total += v
	return total
