class_name LootPlacer
extends RefCounted
## WorldBuilder step 7, the loot (GDD §9.12, §10.7, §10.11), on the `loot` and `props` streams: the chests of every
## ring (WorldConfig.chests × the boss's chest multiplier, shared among the ring's regions in proportion to their open
## cells, at least 1 each, the exclusive region included), then each guarded shrine's chest, then each big chest. M3a
## places no mimics (GDD §20.3). A chest's cell passes the placement test (ObstaclePlacer.can_block: never a choke,
## never boxing in an interactable), is never a corridor cell, keeps 6 from other chests, 4 from other sites, 6 from a
## structure and 8 from the lair, and stands 3 inside the coast. Its item level follows the depth rule (one −1/0/+1
## jitter on `loot`); its contents are rolled at spawn by B2's roller (rarity and base on `loot`, affixes on `props`),
## or DD's Spawner.roll_loot over the template's pool without one. Shrine and big-chest guards get their chest as their
## ward. Never instantiated.
##
## Draws on `loot`, in order: per chest its cell (next_int over the region's candidates, row-major), its level jitter,
## then its contents; per shrine chest and big chest its level jitter, then its contents.


## Runs step 7 on [param state].
static func run(state: WorldBuildState) -> bool:
	var loot_rng := state.stream(WorldBuildState.STREAM_LOOT)
	var props_rng := state.stream(WorldBuildState.STREAM_PROPS)
	var template := state.request.chest_template
	if template == null:
		state.content_problems.append("no chest template")
	var forbidden := _forbidden_mask(state)
	var masks := BlockerMasks.new(state)
	var multiplier: float = state.boss.chest_multiplier if state.boss != null else 1.0
	for ring in range(1, state.config.ring_count()):
		var total := roundi(float(WorldConfig.per_ring(state.config.chests, ring)) * multiplier)
		if total <= 0:
			continue
		var shares := allot(state, ring, total)
		for region: WorldRegion in state.map.regions:
			if region.ring != ring:
				continue
			var count := int(shares.get(region.id, 0))
			if count <= 0:
				continue
			var cands := _candidates(state, region, forbidden, masks)
			for _n in count:
				if cands.is_empty():
					state.fail("no cell for a chest in %s" % region.display_name)
					return false
				var cell := state.cell_of(cands[loot_rng.next_int(0, cands.size())])
				_place_chest(state, loot_rng, props_rng, template, region, cell, forbidden, masks)
				cands = _refresh(state, cands, cell, forbidden, masks)
	_fill_shrines(state, loot_rng, props_rng, template)
	_fill_big_chests(state, loot_rng, props_rng)
	return state.ok()


## The chests of ring [param ring]'s regions (GDD §10.7): [param total] shared in proportion to their open cells,
## at least 1 each (when [param total] allows), the rest by largest remainder (ties to the lower id). Region id →
## count.
static func allot(state: WorldBuildState, ring: int, total: int) -> Dictionary:
	var ids: Array[int] = []
	var open_total := 0
	for region: WorldRegion in state.map.regions:
		if region.ring == ring:
			ids.append(region.id)
			open_total += region.open_cells
	var shares := {}
	if ids.is_empty():
		return shares
	var base := 1 if total >= ids.size() else 0
	var left := total
	for id in ids:
		shares[id] = base
		left -= base
	if left <= 0 or open_total <= 0:
		return shares
	var fractions: Array[Vector2] = []
	var given := 0
	for id in ids:
		var quota := float(left) * float(state.map.regions[id].open_cells) / float(open_total)
		var whole := floori(quota)
		shares[id] = int(shares[id]) + whole
		given += whole
		fractions.append(Vector2(quota - float(whole), float(id)))
	fractions.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.x > b.x or (a.x == b.x and a.y < b.y))
	for k in left - given:
		var id := int(fractions[k % fractions.size()].y)
		shares[id] = int(shares[id]) + 1
	return shares


# 1 where no chest may stand: within 4 of a non-chest site center, 6 of a structure, 8 of the lair, and within the
# camp's clearance of the campfire (GDD §10.7, §10.12: nothing but the camp's props within 10).
static func _forbidden_mask(state: WorldBuildState) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(state.width * state.height)
	mask.fill(0)
	var spacing := state.config.spacing_chest
	for plan: WorldSitePlan in state.plans:
		var kind := plan.site.kind
		if kind == Enums.SiteKind.CHEST or kind == Enums.SiteKind.MIMIC:
			continue
		var radius := spacing.x
		if kind == Enums.SiteKind.STRUCTURE:
			radius = spacing.y
		elif kind == Enums.SiteKind.LAIR:
			radius = spacing.z
		state.stamp(mask, plan.site.cell, radius)
		if kind == Enums.SiteKind.CAMP:
			state.stamp(mask, plan.site.cell, state.config.camp_clearance, true)
	return mask


# The region's chest cells (row-major): open GROUND, not forbidden, unreserved, 3 inside the coast, never a corridor
# cell, and passing the placement test (BlockerMasks.can_block).
static func _candidates(state: WorldBuildState, region: WorldRegion, forbidden: PackedByteArray,
		masks: BlockerMasks) -> PackedInt32Array:
	var map := state.map
	var margin := ceili(state.config.coast_margin)
	var cands := PackedInt32Array()
	for i in state.region_cells[region.id]:
		if forbidden[i] != 0 or state.reserved[i] != 0 or state.sea_dist[i] < margin:
			continue
		if map.terrain[i] != Enums.Terrain.GROUND:
			continue
		var c := state.cell_of(i)
		if _is_corridor(state, c) or not masks.can_block(c):
			continue
		cands.append(i)
	return cands


# WorldMap.is_corridor on an island (no rooms), from the terrain bytes: GROUND and in no fully GROUND 2 × 2 square.
static func _is_corridor(state: WorldBuildState, c: Vector2i) -> bool:
	var terrain := state.map.terrain
	var w := state.width
	var ground := Enums.Terrain.GROUND
	for corner: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		var x := c.x + corner.x
		var y := c.y + corner.y
		if x < 0 or y < 0 or x + 1 >= w or y + 1 >= state.height:
			continue
		var i := y * w + x
		if terrain[i] == ground and terrain[i + 1] == ground and terrain[i + w] == ground and terrain[i + w + 1] == ground:
			return false
	return true


# The candidates still valid after a chest landed on [param cell]: a chest only ever removes candidates (spacing, its
# neighbours, the access and choke rules within 2 cells), so the list is filtered in order, which equals recomputing it.
static func _refresh(state: WorldBuildState, cands: PackedInt32Array, cell: Vector2i, forbidden: PackedByteArray,
		masks: BlockerMasks) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in cands:
		if forbidden[i] != 0 or state.reserved[i] != 0:
			continue
		var c := state.cell_of(i)
		if Dir8.chebyshev(c, cell) <= 2 and not masks.can_block(c):
			continue
		out.append(i)
	return out


static func _place_chest(state: WorldBuildState, loot_rng: SeededRng, props_rng: SeededRng, template: EntityTemplate,
		region: WorldRegion, cell: Vector2i, forbidden: PackedByteArray, masks: BlockerMasks) -> void:
	var plan := WorldSitePlan.make(Enums.SiteKind.CHEST, cell, region.ring, region.id)
	plan.footprint = PackedInt32Array([state.idx(cell)])
	plan.site.def_id = template.id if template != null else &""
	plan.site.index = state.plans_of(Enums.SiteKind.CHEST).size()
	state.add_plan(plan)
	state.stamp(forbidden, cell, state.config.spacing_same[Enums.SiteKind.CHEST])
	masks.add_fixed(cell, true)
	var e := _spawn_chest(state, loot_rng, props_rng, template, cell, Enums.SiteKind.CHEST)
	if e != null:
		plan.site.entity_id = e.id


# Each guarded shrine's chest on its chest cell (GUARDED weights are B2's, by site kind); its guardian's ward and
# group (B3's Dispositions.make_guardian convention: a guardian's group is its ward).
static func _fill_shrines(state: WorldBuildState, loot_rng: SeededRng, props_rng: SeededRng,
		template: EntityTemplate) -> void:
	for plan: WorldSitePlan in state.plans_of(Enums.SiteKind.SHRINE):
		var offset := Vector2i.ZERO
		if plan.piece != null:
			for cell: SetPieceCell in plan.piece.cells:
				if cell != null and cell.role == SetPieceCell.ROLE_CHEST:
					offset = cell.offset
		var e := _spawn_chest(state, loot_rng, props_rng, template, plan.site.cell + offset, Enums.SiteKind.SHRINE)
		if e == null:
			continue
		plan.site.entity_id = e.id
		_set_ward(state, plan, e.id)


# Each big chest on its cell (GDD §9.12: BIG weights, by site kind); its guard's ward.
static func _fill_big_chests(state: WorldBuildState, loot_rng: SeededRng, props_rng: SeededRng) -> void:
	var template := state.request.big_chest_template
	if template == null and not state.plans_of(Enums.SiteKind.BIG_CHEST).is_empty():
		state.content_problems.append("no big chest template")
	for plan: WorldSitePlan in state.plans_of(Enums.SiteKind.BIG_CHEST):
		var e := _spawn_chest(state, loot_rng, props_rng, template, plan.site.cell, Enums.SiteKind.BIG_CHEST)
		if e == null:
			continue
		plan.site.entity_id = e.id
		_set_ward(state, plan, e.id)


static func _set_ward(state: WorldBuildState, plan: WorldSitePlan, chest_id: int) -> void:
	for member_id in plan.site.member_ids:
		var member := state.registry.get_entity(member_id)
		if member != null:
			member.ward_id = chest_id
			member.group_id = chest_id


# A chest of [param template] on [param c]: its item level (depth rule, one jitter on loot), then its contents.
static func _spawn_chest(state: WorldBuildState, loot_rng: SeededRng, props_rng: SeededRng, template: EntityTemplate,
		c: Vector2i, site_kind: int) -> Entity:
	if template == null:
		return null
	var band := state.config.band_of(state.ring_at(c))
	var level := clampi(state.depth_level(c) + loot_rng.next_int(-1, 2), band.x, band.y)
	var stacks := _roll(state, template, site_kind, level, loot_rng, props_rng)
	var opts := {}
	if not stacks.is_empty():
		opts["loot"] = stacks
	var e := state.spawn(template, c, opts)
	if e != null:
		e.level = level
	return e


# The chest's contents: B2's roller, else DD's roll over the template's pool at the game's rarity weights.
static func _roll(state: WorldBuildState, template: EntityTemplate, site_kind: int, level: int, loot_rng: SeededRng,
		props_rng: SeededRng) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	var roller := state.request.loot_roller
	if roller.is_valid():
		var value: Variant = roller.call(template, site_kind, level, loot_rng, props_rng)
		if value is Array:
			for stack: Variant in value:
				if stack is ItemStack:
					out.append(stack)
		return out
	var weights := PackedFloat64Array()
	var game := state.request.game
	if game != null and game.rules != null:
		weights = game.rules.rarity_weights
	return Spawner.roll_loot(template, loot_rng, weights)
