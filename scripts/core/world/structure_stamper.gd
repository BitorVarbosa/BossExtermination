class_name StructureStamper
extends RefCounted
## WorldBuilder step 5, the structures (GDD §10.10, §10.11, §11.4, §12.3), on the `structures` stream: spawns every
## site's entities in site order: the campfire and the camp's trader, Hunter's Spring and quest giver, the traders,
## quest givers, fountains, clue sites and SCOUT landmarks (POI props carrying their PoiDef; a landmark flagged
## blocks_sight becomes a static sight blocker), the boss structures (their StructureDef's template at the ring band's
## top, Strong) with their 2 guardians, the shrine guardians (Living Armor, a sentry that never roams, leash 6) and the
## big-chest guards (an Ogre Brute at Chebyshev 2-3, roam 2, leash 8). Guardians stand at the ring band's top, home on
## their post. The chests themselves come in step 7, which also sets each guard's ward. Never instantiated.
##
## Draws, in order of the sites: per structure guardian without a fixed kind its kind (a weighted pick over the
## exclusive biome's table without Timid, Skittish or lurking kinds), then per guardian its cell (next_int over the
## free cells within Chebyshev 2, row-major); per big chest its guard's cell (next_int over the free cells at
## Chebyshev 2-3, row-major). Missing content (a null PoiDef or template) spawns nothing and is reported as a content
## problem, never a failed attempt.


## Runs step 5 on [param state].
static func run(state: WorldBuildState) -> bool:
	var rng := state.stream(WorldBuildState.STREAM_STRUCTURES)
	var camp: WorldSitePlan = null
	for plan: WorldSitePlan in state.plans:
		match plan.site.kind:
			Enums.SiteKind.CAMP:
				camp = plan
				_spawn_poi(state, plan)
			Enums.SiteKind.TRADER, Enums.SiteKind.FOUNTAIN, Enums.SiteKind.CLUE_SITE, Enums.SiteKind.QUEST_GIVER:
				_spawn_poi(state, plan)
				if camp != null and plan.site.ring == 0 and plan.footprint.is_empty() and plan.site.entity_id != 0:
					camp.site.member_ids.append(plan.site.entity_id)
			Enums.SiteKind.QUEST_SITE:
				if plan.landmark:
					_spawn_poi(state, plan)
				if plan.slot >= 0:
					state.quest_slots[plan.slot].site_id = plan.site.entity_id
			Enums.SiteKind.STRUCTURE:
				_spawn_structure(state, rng, plan)
			Enums.SiteKind.SHRINE:
				_spawn_shrine_guardian(state, plan)
			Enums.SiteKind.BIG_CHEST:
				_spawn_big_chest_guard(state, rng, plan)
	return state.ok()


# A POI prop from the plan's PoiDef (a quest giver's look may carry its template on its NpcDef).
static func _spawn_poi(state: WorldBuildState, plan: WorldSitePlan) -> void:
	var poi := plan.poi
	var template: EntityTemplate = poi.template if poi != null else null
	if template == null and poi != null and poi.npc != null:
		template = poi.npc.template
	if template == null:
		state.content_problems.append("no PoiDef template for the %s site at %s" % [_kind_name(plan.site.kind),
				plan.site.cell])
		return
	var e := state.spawn(template, plan.site.cell)
	if e == null:
		return
	e.poi_def = poi
	plan.site.entity_id = e.id
	if poi.blocks_sight:
		state.map.set_static_sight_blocker(plan.site.cell, true)
	if plan.site.kind == Enums.SiteKind.QUEST_GIVER and plan.slot >= 0:
		state.quest_slots[plan.slot].giver_id = e.id


# A boss structure and its guardians (GDD §10.10, §12.3).
static func _spawn_structure(state: WorldBuildState, rng: SeededRng, plan: WorldSitePlan) -> void:
	var def := plan.structure
	if def == null or def.template == null:
		state.content_problems.append("no StructureDef template for the structure at %s" % plan.site.cell)
		return
	var level := state.band_top(plan.site.ring)
	var e := state.spawn(def.template, plan.site.cell, {"level": fit_level(def.template, level),
			"rank": Enums.Rank.STRONG})
	if e == null:
		return
	e.structure_def = def
	e.home = plan.site.cell
	e.roam_radius = 0
	plan.site.entity_id = e.id
	var kinds: Array[EntityTemplate] = []
	for entry: GuardianEntry in def.guardians:
		if entry != null and entry.template != null:
			for _n in maxi(entry.count, 0):
				kinds.append(entry.template)
	if kinds.is_empty():
		for _n in 2:
			var drawn := _draw_guardian(state, rng, level)
			if drawn != null:
				kinds.append(drawn)
	var around := WorldGeometry.chebyshev_band(1, 2)
	var owner := state.plans.find(plan)
	for template: EntityTemplate in kinds:
		var cells := _free_cells(state, plan.site.cell, around, owner)
		if cells.is_empty():
			state.fail("no free cell for a guardian of the structure at %s" % plan.site.cell)
			return
		var c := cells[rng.next_int(0, cells.size())]
		var guardian := _fixed(state, template, c, level, state.config.guardian_roam, state.config.guardian_leash)
		if guardian != null:
			guardian.ward_id = e.id
			guardian.group_id = e.id
			plan.site.member_ids.append(guardian.id)


# A structure guardian drawn from the exclusive biome's table (GDD §11.4): no Timid, Skittish or lurking kinds.
static func _draw_guardian(state: WorldBuildState, rng: SeededRng, level: int) -> EntityTemplate:
	var biome: BiomeDef = state.map.biomes[state.exclusive_biome] if state.exclusive_biome >= 0 else null
	if biome == null or biome.spawn_table == null:
		return null
	var choices: Array[SpawnEntry] = []
	for entry: SpawnEntry in biome.spawn_table.enemies:
		if entry == null or entry.template == null or entry.template.behavior == null:
			continue
		if entry.template.behavior.lurks():
			continue
		var disposition := state.disposition_of(entry.template)
		if disposition == Enums.Disposition.TIMID or disposition == Enums.Disposition.SKITTISH:
			continue
		if entry.template.level_max > 0 and (level < entry.template.level_min or level > entry.template.level_max):
			continue
		choices.append(entry)
	var pick := Weighted.pick_entry(rng, choices) as SpawnEntry
	return pick.template if pick != null else null


# A shrine's Living Armor on its guardian cell: a sentry (roam 0, leash 6, GDD §11.4).
static func _spawn_shrine_guardian(state: WorldBuildState, plan: WorldSitePlan) -> void:
	var piece := plan.piece
	var template := state.request.shrine_guardian
	var offset := Vector2i(0, -1)
	if piece != null:
		for cell: SetPieceCell in piece.cells:
			if cell != null and cell.role == SetPieceCell.ROLE_GUARDIAN:
				offset = cell.offset
				if template == null:
					template = cell.template
	if template == null:
		state.content_problems.append("no shrine guardian template for the shrine at %s" % plan.site.cell)
		return
	var guardian := _fixed(state, template, plan.site.cell + offset, state.band_top(plan.site.ring), 0,
			state.config.shrine_guardian_leash)
	if guardian != null:
		plan.site.member_ids.append(guardian.id)


# A big chest's guard (GDD §10.10): at Chebyshev 2-3 from the chest, roam 2, leash 8.
static func _spawn_big_chest_guard(state: WorldBuildState, rng: SeededRng, plan: WorldSitePlan) -> void:
	var template := state.request.big_chest_guard
	if template == null:
		state.content_problems.append("no big-chest guard template for the big chest at %s" % plan.site.cell)
		return
	var band := state.config.big_chest_guard_distance
	var cells := _free_cells(state, plan.site.cell, WorldGeometry.chebyshev_band(band.x, band.y), -1)
	if cells.is_empty():
		state.fail("no free cell for the guard of the big chest at %s" % plan.site.cell)
		return
	var c := cells[rng.next_int(0, cells.size())]
	var guard := _fixed(state, template, c, state.band_top(plan.site.ring), state.config.guardian_roam,
			state.config.guardian_leash)
	if guard != null:
		plan.site.member_ids.append(guard.id)


# A fixed creature on [param c] at [param level] (clamped to its kind's range), home on its post.
static func _fixed(state: WorldBuildState, template: EntityTemplate, c: Vector2i, level: int, roam: int,
		leash: int) -> Entity:
	var e := state.spawn(template, c, {"level": fit_level(template, level)})
	if e == null:
		return null
	e.home = c
	e.roam_radius = roam
	e.leash = leash
	state.fixed_creatures.append(e)
	return e


# The free cells at [param offsets] from [param c] (row-major as the offsets): open GROUND, no blocker, not reserved
# by a site other than plan [param owner].
static func _free_cells(state: WorldBuildState, c: Vector2i, offsets: Array[Vector2i], owner: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for offset: Vector2i in offsets:
		var n := c + offset
		var i := state.idx(n)
		if i < 0 or not state.is_open_ground(n) or not state.map.is_free(n):
			continue
		if state.reserved[i] != 0 and state.reserved[i] != owner + 1:
			continue
		out.append(n)
	return out


## [param level] clamped to [param template]'s level range (unchanged for a kind without one).
static func fit_level(template: EntityTemplate, level: int) -> int:
	if template == null or template.level_max <= 0:
		return level
	return clampi(level, template.level_min, template.level_max)


static func _kind_name(kind: int) -> String:
	var keys := Enums.SiteKind.keys()
	return String(keys[kind]).to_lower() if kind >= 0 and kind < keys.size() else str(kind)
