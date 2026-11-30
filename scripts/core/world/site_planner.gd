class_name SitePlanner
extends RefCounted
## WorldBuilder step 3, the sites (GDD §10.7-10.9, §10.11, §13.2, §13.4, §20.3). (a) On `quests`: the map's quests,
## one per slot (M3a: QuestRules.fixed_quests in slot order, no draw) and the givers' names, drawn per look without
## repeats (a look with one name, Elder Maren, draws nothing). (b) On `sites`, in this order: the Hunter's Camp (its set
## piece on the center cell, no draw; its trader, fountain and quest giver are sites of their own), the lair (§10.8:
## θ_b ± 20°, d rounding to 38, its radius-7 footprint on land inside the exclusive sector; then the footprint joins
## the exclusive region), the boss structures (one inside the exclusive region, one in each outer-ring region beside
## it, each outside one patching a radius-5 disc to the exclusive biome), the clue sites (one per ring within ± 60° of
## θ_b, the outermost beside the exclusive region), the traders, the quest givers, the quest sites, the fountains, the
## big chests and the guarded shrines. Every footprint is reserved; nothing else is placed in it. Never instantiated.
##
## Picking a cell (§10.7): the candidates are the land GROUND cells, row-major, of the allowed regions whose footprint
## fits (open GROUND, unreserved, in a biome that allows the kind) and that keep every spacing rule: 6 from any other
## non-chest site, 10 from a structure or the lair, more than 10 from the campfire, the kind's own spacing, 3 inside
## the coast and the region caps. One next_int over the candidates picks the cell; with none, the same-kind spacing is
## relaxed by 2 (at most WorldConfig.spacing_relaxations times); with none after that, the attempt fails (§10.12).

## No cell.
const NO_CELL := Vector2i(-1, -1)
## How far a quest site's bearing window widens each time it leaves no cell, in degrees (a B4 decision).
const QUEST_SITE_WIDEN := 15.0
## How many times a quest site's bearing window may widen (45° → 60° → 75° → 90°).
const QUEST_SITE_WIDENINGS := 3


## Runs step 3 on [param state]. Returns false when a site could not be placed.
static func run(state: WorldBuildState) -> bool:
	_select_quests(state)
	var rng := state.stream(WorldBuildState.STREAM_SITES)
	_place_camp(state)
	if not state.ok():
		return false
	if not _place_lair(state, rng):
		return false
	_place_structures(state, rng)
	_place_clue_sites(state, rng)
	_place_traders(state, rng)
	_place_givers(state, rng)
	_place_quest_sites(state, rng)
	_place_fountains(state, rng)
	_place_big_chests(state, rng)
	_place_shrines(state, rng)
	return state.ok()


# --- (a) quests ---------------------------------------------------------------------------------------------------

# The slots (Standard [camp, R1, R1, R2, R2, R3]) and M3a's fixed quests, then each giver's name on `quests`.
static func _select_quests(state: WorldBuildState) -> void:
	state.quest_slots.clear()
	var rules := state.request.quest_rules
	if rules == null:
		return
	var rings := rules.expert_slots if state.mode == Enums.Mode.EXPERT else rules.slots
	for s in rings.size():
		var slot := QuestSlot.new()
		slot.ring = rings[s]
		if s < rules.fixed_quests.size():
			slot.quest = rules.fixed_quests[s]
		state.quest_slots.append(slot)
	var rng := state.stream(WorldBuildState.STREAM_QUESTS)
	var left := {}
	for slot: QuestSlot in state.quest_slots:
		var npc: NpcDef = slot.quest.giver if slot.quest != null else null
		if npc == null or npc.names.is_empty():
			continue
		if npc.names.size() == 1:
			slot.giver_name = npc.names[0]
			continue
		if not left.has(npc) or (left[npc] as PackedStringArray).is_empty():
			left[npc] = npc.names.duplicate()
		var names: PackedStringArray = left[npc]
		var k := rng.next_int(0, names.size())
		slot.giver_name = names[k]
		names.remove_at(k)
		left[npc] = names


# --- (b) the camp -------------------------------------------------------------------------------------------------

static func _place_camp(state: WorldBuildState) -> void:
	var piece := state.request.camp_piece
	var center := state.center
	var footprint := PackedInt32Array()
	for offset: Vector2i in WorldGeometry.disc(state.config.camp_radius):
		var i := state.idx(center + offset)
		if i < 0 or state.land[i] == 0:
			state.fail("the camp disc leaves the land")
			return
		footprint.append(i)
	var camp := WorldSitePlan.make(Enums.SiteKind.CAMP, center, 0, state.region_at(state.idx(center)))
	camp.footprint = footprint
	camp.piece = piece
	camp.poi = state.request.campfire_poi
	camp.site.def_id = piece.id if piece != null else &""
	state.hero_start = center + Vector2i(0, 1)
	state.add_plan(camp)
	if piece == null:
		state.fail("no Hunter's Camp set piece")
		return
	for cell: SetPieceCell in piece.cells:
		if cell == null:
			continue
		var c := center + cell.offset
		match cell.role:
			SetPieceCell.ROLE_HERO_START:
				state.hero_start = c
			SetPieceCell.ROLE_TRADER:
				var trader := _camp_member(state, Enums.SiteKind.TRADER, c, state.request.trader_poi)
				trader.site.index = 0
			SetPieceCell.ROLE_FOUNTAIN:
				var fountain := _camp_member(state, Enums.SiteKind.FOUNTAIN, c, state.request.fountain_poi)
				fountain.site.index = 0
				fountain.site.display_name = state.config.camp_fountain_name
			SetPieceCell.ROLE_QUEST_GIVER:
				# The camp slot's giver (Elder Maren); no quest in the camp slot, no giver.
				var slot_index := _camp_slot(state)
				var quest: QuestDef = state.quest_slots[slot_index].quest if slot_index >= 0 else null
				if quest != null:
					var giver := _camp_member(state, Enums.SiteKind.QUEST_GIVER, c,
							state.request.giver_poi_for(quest.giver))
					giver.slot = slot_index
					giver.site.index = slot_index


# A site of the camp's set piece (its trader, fountain or quest giver): no footprint of its own (the camp's disc).
static func _camp_member(state: WorldBuildState, kind: int, c: Vector2i, poi: PoiDef) -> WorldSitePlan:
	var plan := WorldSitePlan.make(kind, c, 0, state.region_at(state.idx(c)))
	plan.poi = poi
	plan.site.def_id = poi.id if poi != null else &""
	state.add_plan(plan)
	return plan


# The camp's quest slot (ring 0), or -1.
static func _camp_slot(state: WorldBuildState) -> int:
	for s in state.quest_slots.size():
		if state.quest_slots[s].ring == 0:
			return s
	return -1


# --- the lair (GDD §10.8.2) ---------------------------------------------------------------------------------------

static func _place_lair(state: WorldBuildState, rng: SeededRng) -> bool:
	var config := state.config
	var outer := state.outer_ring()
	var reach := config.lair_wall.y
	var footprint := WorldGeometry.disc(reach)
	var chosen := NO_CELL
	# Each cell's outer-ring sector, computed once on first use (-1 = not yet): the footprints overlap heavily.
	var sectors := PackedInt32Array()
	sectors.resize(state.width * state.height)
	sectors.fill(-1)
	for slack in [0, config.lair_distance_slack]:
		var cands := PackedInt32Array()
		for i in state.width * state.height:
			if state.land[i] == 0 or state.reserved[i] != 0:
				continue
			if absi(roundi(state.dist[i]) - config.lair_distance) > slack:
				continue
			if WorldGeometry.angle_between(state.bearings[i], state.boss_bearing) > config.lair_bearing_window:
				continue
			if _lair_qualifies(state, state.cell_of(i), footprint, outer, sectors):
				cands.append(i)
		if not cands.is_empty():
			chosen = state.cell_of(cands[rng.next_int(0, cands.size())])
			break
	if chosen == NO_CELL:
		chosen = _lair_fallback(state)
	if chosen == NO_CELL:
		state.fail("no cell for the lair")
		return false
	state.lair_cell = chosen
	var plan := WorldSitePlan.make(Enums.SiteKind.LAIR, chosen, outer, state.exclusive_region)
	var clear_sq := config.lair_radius * config.lair_radius
	for offset: Vector2i in footprint:
		var i := state.idx(chosen + offset)
		if i < 0 or state.land[i] == 0:
			continue
		plan.footprint.append(i)
		if offset.x * offset.x + offset.y * offset.y > clear_sq:
			state.lair_wall.append(i)
	state.add_plan(plan)
	# The footprint joins the exclusive region and biome (a structure patch's relabel, the region too).
	for i in plan.footprint:
		state.map.region_index[i] = state.exclusive_region
		state.map.biome_index[i] = state.exclusive_biome
	state.recount_regions()
	state.refresh_fields()
	return true


# The lair's whole footprint is land and lies inside the exclusive sector's bearings (the outer ring's sector test,
# whatever ring each cell is in).
static func _lair_qualifies(state: WorldBuildState, c: Vector2i, footprint: Array[Vector2i], outer: int,
		sectors: PackedInt32Array) -> bool:
	for offset: Vector2i in footprint:
		var i := state.idx(c + offset)
		if i < 0 or state.land[i] == 0 or state.reserved[i] != 0:
			return false
		if sectors[i] < 0:
			sectors[i] = RegionCutter.sector_at(state, outer, state.dist[i], state.bearings[i])
		if sectors[i] != state.exclusive_sector:
			return false
	return true


# The fallback: the land cell nearest the point at θ_b and the lair distance whose clearing is all land (ties
# row-major); no draw.
static func _lair_fallback(state: WorldBuildState) -> Vector2i:
	var target := WorldGeometry.cell_at_bearing(state.center, state.boss_bearing, float(state.config.lair_distance))
	var clearing := WorldGeometry.disc(state.config.lair_radius)
	var best := NO_CELL
	var best_d := 1 << 30
	for i in state.width * state.height:
		if state.land[i] == 0:
			continue
		var c := state.cell_of(i)
		var d := WorldGeometry.distance_sq(c, target)
		if d >= best_d:
			continue
		var fits := true
		for offset: Vector2i in clearing:
			var j := state.idx(c + offset)
			if j < 0 or state.land[j] == 0 or state.reserved[j] != 0:
				fits = false
				break
		if fits:
			best = c
			best_d = d
	return best


# --- boss structures (GDD §10.8.3) ----------------------------------------------------------------------------

static func _place_structures(state: WorldBuildState, rng: SeededRng) -> void:
	var def: StructureDef = state.boss.structure if state.boss != null else null
	var count := state.boss.structure_count_for(state.mode) if state.boss != null else 0
	if def == null or count <= 0:
		return
	var config := state.config
	var footprint := WorldGeometry.disc(config.structure_radius)
	var placed := 0
	# One inside the exclusive region, at least structure_inside_border from its border (and 10 from the lair).
	var inside := _regions_flag(state, [state.exclusive_region])
	var inner_margin := config.structure_inside_border
	var inner_rule := func(_cell: Vector2i, i: int) -> bool:
		return state.border_dist[i] >= inner_margin
	var c := _pick(state, rng, Enums.SiteKind.STRUCTURE, inside, footprint, inner_rule)
	if c == NO_CELL:
		state.fail("no cell for a boss structure inside the exclusive region")
		return
	_add_structure(state, c, def, footprint, placed, false)
	placed += 1
	# One in each outer-ring region beside it, 8-20 cells from its border.
	var window := config.structure_outside_border
	var outer_rule := func(_cell: Vector2i, i: int) -> bool:
		return state.excl_dist[i] >= window.x and state.excl_dist[i] <= window.y
	for side: int in _side_region_ids(state):
		if placed >= count:
			break
		c = _pick(state, rng, Enums.SiteKind.STRUCTURE, _regions_flag(state, [side]), footprint, outer_rule)
		if c == NO_CELL:
			state.fail("no cell for a boss structure beside the exclusive region")
			return
		_add_structure(state, c, def, footprint, placed, true)
		placed += 1


static func _add_structure(state: WorldBuildState, c: Vector2i, def: StructureDef, footprint: Array[Vector2i],
		index: int, patch: bool) -> void:
	var i := state.idx(c)
	var plan := WorldSitePlan.make(Enums.SiteKind.STRUCTURE, c, state.ring_of_region(state.region_at(i)),
			state.region_at(i))
	plan.structure = def
	plan.site.def_id = def.id
	plan.site.index = index
	plan.footprint = _footprint_cells(state, c, footprint)
	state.add_plan(plan)
	if not patch:
		return
	# The biome patch (GDD §10.8.3): every land cell within the patch radius takes the exclusive biome (biome only).
	for offset: Vector2i in WorldGeometry.disc(state.config.structure_patch_radius):
		var j := state.idx(c + offset)
		if j >= 0 and state.land[j] != 0:
			state.map.biome_index[j] = state.exclusive_biome


# --- clue sites (GDD §10.8.4, §13.8) ----------------------------------------------------------------------------

static func _place_clue_sites(state: WorldBuildState, rng: SeededRng) -> void:
	if state.boss == null:
		return
	var config := state.config
	var outer := state.outer_ring()
	var footprint := WorldGeometry.square(1)
	var index := 0
	for poi: PoiDef in state.boss.clue_sites:
		if poi == null or poi.clue_ring < 1 or poi.clue_ring > outer:
			continue
		if WorldConfig.per_ring(config.clue_sites, poi.clue_ring) <= 0:
			continue
		var ring := poi.clue_ring
		var regions := _ring_regions(state, ring)
		var window := config.clue_bearing_window
		var border := config.clue_outer_border
		var at_outer := ring == outer
		if at_outer:
			regions = _regions_flag(state, _side_region_ids(state))
		var rule := func(_cell: Vector2i, i: int) -> bool:
			if WorldGeometry.angle_between(state.bearings[i], state.boss_bearing) > window:
				return false
			return not at_outer or (state.excl_dist[i] >= border.x and state.excl_dist[i] <= border.y)
		var c := _pick(state, rng, Enums.SiteKind.CLUE_SITE, regions, footprint, rule)
		if c == NO_CELL:
			state.fail("no cell for the clue site of ring %d" % ring)
			return
		var plan := _site(state, Enums.SiteKind.CLUE_SITE, c, footprint)
		plan.poi = poi
		plan.site.def_id = poi.id
		plan.site.index = index
		index += 1


# --- traders, quest givers, quest sites, fountains, big chests, shrines ---------------------------------------

static func _place_traders(state: WorldBuildState, rng: SeededRng) -> void:
	var footprint := WorldGeometry.square(1)
	var index := state.plans_of(Enums.SiteKind.TRADER).size()
	for ring in range(1, state.config.ring_count()):
		for _n in WorldConfig.per_ring(state.config.traders, ring):
			var c := _pick(state, rng, Enums.SiteKind.TRADER, _ring_regions(state, ring), footprint)
			if c == NO_CELL:
				state.fail("no cell for a trader in ring %d" % ring)
				return
			var plan := _site(state, Enums.SiteKind.TRADER, c, footprint)
			plan.poi = state.request.trader_poi
			plan.site.def_id = plan.poi.id if plan.poi != null else &""
			plan.site.index = index
			index += 1


static func _place_givers(state: WorldBuildState, rng: SeededRng) -> void:
	var footprint := WorldGeometry.square(1)
	for s in state.quest_slots.size():
		var slot := state.quest_slots[s]
		if slot.ring < 1 or slot.quest == null:
			continue
		var npc := slot.quest.giver
		var regions := _ring_regions(state, slot.ring)
		# GDD §13.2: where the ring has regions of the giver's preferred biomes, only those are candidates.
		if npc != null and not npc.preferred_biomes.is_empty():
			var preferred := PackedByteArray()
			preferred.resize(256)
			preferred.fill(0)
			var any := false
			for region: WorldRegion in state.map.regions:
				if regions[region.id] != 0 and npc.preferred_biomes.has(region.biome):
					preferred[region.id] = 1
					any = true
			if any:
				regions = preferred
		var c := _pick(state, rng, Enums.SiteKind.QUEST_GIVER, regions, footprint)
		if c == NO_CELL:
			state.fail("no cell for the quest giver of slot %d" % s)
			return
		var plan := _site(state, Enums.SiteKind.QUEST_GIVER, c, footprint)
		plan.poi = state.request.giver_poi_for(npc)
		plan.site.def_id = plan.poi.id if plan.poi != null else &""
		plan.site.index = s
		plan.slot = s


static func _place_quest_sites(state: WorldBuildState, rng: SeededRng) -> void:
	var config := state.config
	var outer := state.outer_ring()
	var index := 0
	for s in state.quest_slots.size():
		var slot := state.quest_slots[s]
		var quest := slot.quest
		if quest == null or quest.site_rule == null:
			continue
		var scout := quest.goal == Enums.QuestGoal.SCOUT
		if not scout and quest.goal != Enums.QuestGoal.SLAY_CHAMPION:
			continue
		var rule := quest.site_rule
		var ring := rule.fixed_ring if rule.fixed_ring >= 0 else slot.ring + rule.ring_offset
		ring = clampi(ring, 1, outer)
		var regions := _ring_regions(state, ring)
		if rule.exclusive_border != Vector2i.ZERO:
			regions = _regions_flag(state, _side_region_ids(state))
		var footprint := WorldGeometry.square(1) if scout else WorldGeometry.disc(config.slay_site_radius)
		var origin := state.center
		if rule.from_giver:
			for plan: WorldSitePlan in state.plans_of(Enums.SiteKind.QUEST_GIVER):
				if plan.slot == s:
					origin = plan.site.cell
		var span := rule.distance
		var border := rule.exclusive_border
		var c := NO_CELL
		# B4 decision (the GDD is silent): a bearing window that leaves no cell (one ring beyond an R2 giver,
		# θ_b ± 45°, is almost all the exclusive sector) widens by QUEST_SITE_WIDEN degrees, at most
		# QUEST_SITE_WIDENINGS times, before the attempt fails.
		for widen in QUEST_SITE_WIDENINGS + 1:
			var window := rule.bearing_window + QUEST_SITE_WIDEN * float(widen) if rule.bearing_window > 0.0 else 0.0
			var site_rule := func(cell: Vector2i, i: int) -> bool:
				if window > 0.0 and WorldGeometry.angle_between(state.bearings[i], state.boss_bearing) > window:
					return false
				var d2 := WorldGeometry.distance_sq(origin, cell)
				if d2 < span.x * span.x or (span.y > 0 and d2 > span.y * span.y):
					return false
				return border == Vector2i.ZERO or (state.excl_dist[i] >= border.x and state.excl_dist[i] <= border.y)
			c = _pick(state, rng, Enums.SiteKind.QUEST_SITE, regions, footprint, site_rule)
			if c != NO_CELL or rule.bearing_window <= 0.0:
				break
		if c == NO_CELL:
			state.fail("no cell for the quest site of slot %d" % s)
			return
		var plan := _site(state, Enums.SiteKind.QUEST_SITE, c, footprint)
		plan.slot = s
		plan.landmark = scout
		plan.poi = quest.target_landmark if scout else null
		plan.site.def_id = plan.poi.id if plan.poi != null else quest.id
		plan.site.index = index
		index += 1
		slot.site_cell = c


static func _place_fountains(state: WorldBuildState, rng: SeededRng) -> void:
	var config := state.config
	var footprint := WorldGeometry.square(1)
	var index := state.plans_of(Enums.SiteKind.FOUNTAIN).size()
	for ring in range(1, config.ring_count()):
		for _n in WorldConfig.per_ring(config.fountains, ring):
			# GDD §10.7 "fountain spread": one per region where possible, then any region under the cap.
			var regions := _ring_regions(state, ring)
			var empty := PackedByteArray()
			empty.resize(256)
			empty.fill(0)
			for region: WorldRegion in state.map.regions:
				if regions[region.id] != 0 and state.count_in_region(Enums.SiteKind.FOUNTAIN, region.id) == 0:
					empty[region.id] = 1
			var c := _pick(state, rng, Enums.SiteKind.FOUNTAIN, empty, footprint)
			if c == NO_CELL:
				c = _pick(state, rng, Enums.SiteKind.FOUNTAIN, regions, footprint)
			if c == NO_CELL:
				state.fail("no cell for a fountain in ring %d" % ring)
				return
			var plan := _site(state, Enums.SiteKind.FOUNTAIN, c, footprint)
			plan.poi = state.request.fountain_poi
			plan.site.def_id = plan.poi.id if plan.poi != null else &""
			plan.site.index = index
			index += 1
			var region := state.map.regions[plan.site.region]
			var nth := state.count_in_region(Enums.SiteKind.FOUNTAIN, region.id) - 1
			var suffixes := config.fountain_suffixes
			var suffix := suffixes[mini(nth, suffixes.size() - 1)] if not suffixes.is_empty() else "Spring"
			plan.site.display_name = ("%s %s" % [region.prefix, suffix]).strip_edges()


static func _place_big_chests(state: WorldBuildState, rng: SeededRng) -> void:
	var footprint := WorldGeometry.square(1)
	var template := state.request.big_chest_template
	var index := 0
	for ring in range(1, state.config.ring_count()):
		for _n in WorldConfig.per_ring(state.config.big_chests, ring):
			var c := _pick(state, rng, Enums.SiteKind.BIG_CHEST, _ring_regions(state, ring), footprint)
			if c == NO_CELL:
				state.fail("no cell for a big chest in ring %d" % ring)
				return
			var plan := _site(state, Enums.SiteKind.BIG_CHEST, c, footprint)
			plan.site.def_id = template.id if template != null else &""
			plan.site.index = index
			index += 1


static func _place_shrines(state: WorldBuildState, rng: SeededRng) -> void:
	var piece := state.request.shrine_piece
	var footprint := shrine_footprint(piece)
	var index := 0
	for ring in range(1, state.config.ring_count()):
		for _n in WorldConfig.per_ring(state.config.shrines, ring):
			var c := _pick(state, rng, Enums.SiteKind.SHRINE, _ring_regions(state, ring), footprint)
			if c == NO_CELL:
				state.fail("no cell for a guarded shrine in ring %d" % ring)
				return
			var plan := _site(state, Enums.SiteKind.SHRINE, c, footprint)
			plan.piece = piece
			plan.site.def_id = piece.id if piece != null else &""
			plan.site.index = index
			index += 1


## The footprint of a guarded shrine (GDD §10.7): its set piece's cells grown by a 1-cell margin, as offsets from its
## chest (the origin), row-major. Without a set piece, the GDD's 3 × 2 template: x -1..1, y -1..0.
static func shrine_footprint(piece: SetPieceDef) -> Array[Vector2i]:
	var lo := Vector2i(-1, -1)
	var hi := Vector2i(1, 0)
	if piece != null and not piece.cells.is_empty():
		lo = Vector2i(1 << 20, 1 << 20)
		hi = -lo
		for cell: SetPieceCell in piece.cells:
			if cell != null:
				lo = Vector2i(mini(lo.x, cell.offset.x), mini(lo.y, cell.offset.y))
				hi = Vector2i(maxi(hi.x, cell.offset.x), maxi(hi.y, cell.offset.y))
	var out: Array[Vector2i] = []
	for y in range(lo.y - 1, hi.y + 2):
		for x in range(lo.x - 1, hi.x + 2):
			out.append(Vector2i(x, y))
	return out


# --- the picker ---------------------------------------------------------------------------------------------------

# A new plan of [param kind] at [param c] with [param footprint] (offsets), added to the state.
static func _site(state: WorldBuildState, kind: int, c: Vector2i, footprint: Array[Vector2i]) -> WorldSitePlan:
	var i := state.idx(c)
	var plan := WorldSitePlan.make(kind, c, state.ring_of_region(state.region_at(i)), state.region_at(i))
	plan.footprint = _footprint_cells(state, c, footprint)
	state.add_plan(plan)
	return plan


# The cell (see the class description) picked for a site of [param kind] in the regions flagged in [param regions]
# with [param footprint] (offsets); [param extra] (func(cell, index) -> bool) adds the site's own rules. NO_CELL when
# none is left after the relaxations.
static func _pick(state: WorldBuildState, rng: SeededRng, kind: int, regions: PackedByteArray,
		footprint: Array[Vector2i], extra: Callable = Callable()) -> Vector2i:
	var config := state.config
	var map := state.map
	var spacing := float(config.spacing_same[kind]) if kind < config.spacing_same.size() else 0.0
	var cap := config.region_caps[kind] if kind < config.region_caps.size() else 0
	var same: Array[Vector2i] = []
	var full := PackedByteArray()
	full.resize(256)
	full.fill(0)
	for plan: WorldSitePlan in state.plans:
		if plan.site.kind != kind:
			continue
		same.append(plan.site.cell)
		if cap > 0 and state.count_in_region(kind, plan.site.region) >= cap:
			full[plan.site.region] = 1
	var allow := PackedByteArray()
	allow.resize(map.biomes.size())
	for b in map.biomes.size():
		allow[b] = 1 if biome_allows(map.biomes[b], kind) else 0
	var boss_kind := kind == Enums.SiteKind.STRUCTURE or kind == Enums.SiteKind.LAIR
	var margin := ceili(config.coast_margin)
	var near := state.near_site10 if boss_kind else state.near_any
	# The footprint as flat offsets, and how far it reaches (a center closer to the grid's edge never fits).
	var flats := PackedInt32Array()
	var reach := 0
	for offset: Vector2i in footprint:
		flats.append(offset.y * state.width + offset.x)
		reach = maxi(reach, maxi(absi(offset.x), absi(offset.y)))
	var blocked := _blocked_mask(state)
	var biome_index := map.biome_index
	# Every rule but the same-kind spacing, once: the allowed regions' cells, then sorted row-major.
	var base := PackedInt32Array()
	for r in map.regions.size():
		if regions[r] == 0 or full[r] != 0:
			continue
		for i in state.region_cells[r]:
			if blocked[i] != 0 or state.sea_dist[i] < margin or state.near_boss[i] != 0 or near[i] != 0:
				continue
			var c := state.cell_of(i)
			if c.x < reach or c.y < reach or c.x >= state.width - reach or c.y >= state.height - reach:
				continue
			var fits := true
			for f in flats:
				var j := i + f
				if blocked[j] != 0 or allow[biome_index[j]] == 0:
					fits = false
					break
			if not fits:
				continue
			if extra.is_valid() and not bool(extra.call(c, i)):
				continue
			base.append(i)
	base.sort()
	for relax in config.spacing_relaxations + 1:
		var limit := maxf(0.0, spacing - 2.0 * float(relax))
		var limit_sq := limit * limit
		var cands := base
		if limit_sq > 0.0 and not same.is_empty():
			cands = PackedInt32Array()
			for i in base:
				if not _too_close(state.cell_of(i), same, limit_sq):
					cands.append(i)
		if not cands.is_empty():
			return state.cell_of(cands[rng.next_int(0, cands.size())])
		if base.is_empty():
			break
	return NO_CELL


## True when [param biome] may hold a site of [param kind] (its allowed_sites, empty = all; GDD §10.4).
static func biome_allows(biome: BiomeDef, kind: int) -> bool:
	return biome == null or biome.allowed_sites.is_empty() or biome.allowed_sites.has(kind)


static func _too_close(c: Vector2i, others: Array[Vector2i], limit_sq: float) -> bool:
	for o: Vector2i in others:
		if float(WorldGeometry.distance_sq(c, o)) < limit_sq:
			return true
	return false


# 1 on every cell no footprint may cover: not land, not GROUND, or reserved. Kept on the state and updated as sites
# reserve cells (WorldBuildState.reserve), built on first use.
static func _blocked_mask(state: WorldBuildState) -> PackedByteArray:
	if state.site_blocked.size() != state.width * state.height:
		state.site_blocked.resize(state.width * state.height)
		for i in state.site_blocked.size():
			var open := state.land[i] != 0 and state.map.terrain[i] == Enums.Terrain.GROUND and state.reserved[i] == 0
			state.site_blocked[i] = 0 if open else 1
	return state.site_blocked


static func _footprint_cells(state: WorldBuildState, c: Vector2i, footprint: Array[Vector2i]) -> PackedInt32Array:
	var out := PackedInt32Array()
	for offset: Vector2i in footprint:
		var j := state.idx(c + offset)
		if j >= 0:
			out.append(j)
	return out


# A 256-flag region set of ring [param ring]'s regions, without the exclusive one.
static func _ring_regions(state: WorldBuildState, ring: int) -> PackedByteArray:
	var flags := PackedByteArray()
	flags.resize(256)
	flags.fill(0)
	for region: WorldRegion in state.map.regions:
		if region.ring == ring and not region.exclusive:
			flags[region.id] = 1
	return flags


static func _regions_flag(state: WorldBuildState, ids: Array) -> PackedByteArray:
	var flags := PackedByteArray()
	flags.resize(256)
	flags.fill(0)
	for id: int in ids:
		if id >= 0 and id < state.map.regions.size():
			flags[id] = 1
	return flags


## The outer-ring regions beside the exclusive one (its sector − 1, then + 1), without repeats.
static func _side_region_ids(state: WorldBuildState) -> Array[int]:
	var outer := state.outer_ring()
	var sectors := maxi(1, state.config.sectors[outer])
	var out: Array[int] = []
	for step: int in [-1, 1]:
		var id := state.ring_offsets[outer] + posmod(state.exclusive_sector + step, sectors)
		if id != state.exclusive_region and not out.has(id):
			out.append(id)
	return out
