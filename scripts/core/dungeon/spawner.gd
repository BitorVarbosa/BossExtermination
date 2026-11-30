class_name Spawner
extends RefCounted
## Populates a built floor from its spawn tables (dungeon_ai spec §3.9, §3.10; ARCHITECTURE §7.9): structures in the
## non-entrance rooms, the default table's enemy budget (each enemy drawn from the table of its cell's biome), then
## the loose chests. DECISIONS G29 fixes Unity's placement: no enemy in the entrance room (README H7), no blocking
## prop in a 1-wide corridor cell (H8) nor on any other chokepoint such as a corridor's mouth ([method is_choke]), so a
## chest can never wall off part of a floor, and one weighted-pick helper with a strict cumulative compare (Weighted,
## H4). Chest loot is rolled at spawn on the loot:<f> stream (G30). Never instantiated.
##
## Draws on the spawn:<f> stream, in this exact order (pinned by tests/test_dungeon_floor.gd):
## 1. Structures, for each room i = 1 .. rooms - 1 in order (room 0, the entrance, never gets one), with the spawn
##    table of the biome at the room's centre (the default table when that biome has none):
##    a. nothing at all when the table has no structure or a structure_chance_per_room <= 0;
##    b. [code]chance(structure_chance_per_room)[/code]: one draw (none for a chance >= 1);
##    c. [code]Weighted.pick_entry[/code] over the structures: one draw;
##    d. one [code]next_int[/code] over the origins (y ascending, then x) whose whole footprint is open and lies inside
##       the room's interior inset by 1 cell; no draw when no origin fits. Every footprint cell is claimed, and each
##       cell with a template spawns it, in the structure's cell order.
## 2. The enemy count, [code]next_int(min_enemies, max(min_enemies, max_enemies) + 1)[/code] of the default table:
##    one draw (min_enemies below 0 counts as 0).
## 3. For each enemy while an enemy cell is left: one [code]next_int[/code] over the enemy cells (the open cells
##    outside the entrance room, row-major: y, then x), then [code]Weighted.pick_entry[/code] over the enemies of the
##    table of that cell's biome that fit the floor's cap ([method fitting]: the Abyss's, AB16, or a dungeon run's,
##    CU5): one draw (none when no entry is left). A null pick still uses up its cell (Q-S3, kept). Addition (DECISIONS
##    CU67): an immobile kind (can_move false) picked for a corridor cell or a chokepoint is replaced by a second
##    [code]Weighted.pick_entry[/code] over the fitting entries that move (one more draw; none left: the cell stays
##    empty); one that stands spoils the chest cells beside it as a chest does (step 4).
## 4. For each loose chest of the default table (chests_per_floor, chest_template) while a chest cell is left: one
##    [code]next_int[/code] over the chest cells (the open cells that are neither corridor cells nor chokepoints,
##    row-major, minus the cells the enemies took). Each chest then removes from the list the neighbours it turned
##    into chokepoints and the last free cell beside a prop it boxed in, so several chests never close a passage or
##    seal a chest together (no draw: with one chest per floor, as shipped, nothing changes).
##
## An open cell is free for standing (DECISIONS G17: walkable, no blocking entity, so structure entities count),
## not claimed by a structure, not the spawn, the exit, the stairs or the hoard cell, and more than one cell
## (Chebyshev) from the spawn. The stairs, the exit door, the hoard and the stash chest are spawned after this by
## FloorBuilder, so their cells are kept clear explicitly. Without a default table nothing spawns, structures
## included (Q-S1, kept).
##
## Addition (milestone 22 step 2, DECISIONS LV1, LV3, LV7, LV12, LV33, CU7 as amended): on a dungeon run's floor with
## a band (RunSession.band: a daily's ladder, a random run's party bands) step 3 picks over the kinds whose level range
## meets the band, weighted by rank (FloorBands.weighted: the band's strong and elite shares, the rest to the minions
## and standards) instead of the threat cap, and each picked kind draws its level right after its pick (and CU67's
## re-pick), before its spawn: one [code]next_int[/code] over the overlap of its range and the band (none for a single
## level). A structure's monster (the shrine's guardian) becomes its band's kind (LevelRules.guardian_for) at the
## band's top + LevelRules.guardian_offset, strong, with no draw. Without a band every draw is as before.
##
## Addition (milestone 22 step 6, DECISIONS LV26, AB5 as amended): an Abyss floor has a band (FloorBands.abyss_band)
## and picks as above, its depth still widening the enemy count (the 28 × 28 floors and the count stay; the threat
## window and the depth's stats retire); a cell's table that covers no kind of the band (the deep Abyss, past every
## standard kind's range) picks at the band lowered by FloorBands.raise_of and raises each spawn's drawn level back by as
## many levels, with the same draws.
##
## Draws on the loot:<f> stream: every entity this class spawns whose template has a loot pool (the loose chests, the
## shrine's chest; FloorBuilder's hoard comes last) rolls [method roll_loot] just before its spawn, in spawn order.
## Addition (DECISIONS SM4, SM5): each such chest's gear then rolls its properties on the floor's props:<f> stream
## (ItemForge.roll_stacks), in the same order, so the loot:<f> draws are exactly as before.


## Proposed: spawns every structure, enemy and loose chest of [param dfloor] through run.factory, drawing only from
## [param rng] (spawn:<f>) in the order of the class description. [param default_table] is the default biome's table:
## it sets the enemy budget and the chests; null spawns nothing. The spawn, exit, stairs and hoard cells must already
## be set on [param dfloor] (they are kept clear). [param loot_rng] is the floor's loot:<f> stream, shared with the
## hoard chest that FloorBuilder spawns afterwards (Proposed addition; null = a fresh loot:<f> stream from
## run.seeds). Addition (DECISIONS AB5, AB16): on an Abyss floor [param depth] widens the enemy count by its extra
## enemies and lets each pick choose only among the kinds under its threat cap (same draws, same order); null keeps
## every other floor exactly as before. Addition (SM5): [param props_rng] is the floor's props:<f> stream, shared with
## the hoard the same way (null = a fresh props:<f> stream from run.seeds). Addition (DECISIONS WE4, WE5, WE15): on a
## weekend daily [param weekend] raises both ends of the enemy count by its extra enemies and runs the chest loop for
## its extra chests too (the same draws per pick, so only counts move); null keeps every other floor exactly as before.
## Addition (DECISIONS CU5): off the Abyss and outside a bout, the run config's threat cap of the floor
## (DungeonRunConfig.threat_cap of dfloor.index + 1) filters each pick's entries the same way ([method fitting]); a
## config without a cap changes nothing. Addition (DECISIONS AT26): there too, both ends of the enemy count (a
## weekend's extras included) and the loose chests are multiplied by the run config's spawn_scale (the same draws per
## pick, so only counts move); a scale of 1 changes nothing.
static func populate(run: RunSession, dfloor: DungeonFloor, default_table: SpawnTable, rng: SeededRng,
		loot_rng: SeededRng = null, depth: AbyssDepth = null, props_rng: SeededRng = null,
		weekend: WeekendSize = null) -> void:
	if run == null or dfloor == null or rng == null:
		push_error("Spawner.populate: a run, a floor and a random stream are required")
		return
	if default_table == null:
		return
	var job := _Job.new()
	job.run = run
	job.dfloor = dfloor
	job.rng = rng
	job.loot_rng = loot_rng
	job.depth = depth
	job.weekend = weekend
	if run.config != null and not run.is_bout():
		# DECISIONS LV7, LV12: a floor with a band picks by it; the threat cap retires with it (CU5 as amended).
		# Milestone 22 step 6 (DECISIONS LV26, AB5 as amended): an Abyss floor too, its count still widened by its depth.
		job.band = run.band(dfloor.index)
		job.levels = MonsterLevels.rules_of(run.game)
		if depth == null:
			if job.band == FloorBands.NONE:
				job.threat_cap = run.config.threat_cap(dfloor.index + 1)
			# DECISIONS AT26: a dungeon run's floor of twice the rooms keeps today's density.
			job.scale = maxi(1, run.config.spawn_scale)
	if job.loot_rng == null and run.seeds != null:
		job.loot_rng = run.seeds.floor_stream(SeedService.LOOT, dfloor.index)
	job.props_rng = props_rng
	if job.props_rng == null and run.seeds != null:
		job.props_rng = run.seeds.floor_stream(SeedService.PROPS, dfloor.index)
	_place_structures(job, default_table)
	_place_enemies_and_chests(job, default_table)


## Addition (DECISIONS AB16, CU5, CU6; ARCHITECTURE §35.4): the entries of [param entries] a floor's pick chooses
## among, in their order: on an Abyss floor those [param depth] fits (its cap and, from its depth, its floor); on a
## dungeon run's floor with a cap ([param threat_cap] >= 0) those whose template's threat (its XP value) is at most
## the cap; otherwise [param entries] itself, so a floor without a cap draws exactly as before.
static func fitting(depth: AbyssDepth, threat_cap: int, entries: Array[SpawnEntry]) -> Array[SpawnEntry]:
	if depth != null:
		return depth.fitting(entries)
	if threat_cap < 0:
		return entries
	var out: Array[SpawnEntry] = []
	for entry: SpawnEntry in entries:
		if entry != null and entry.template != null and AbyssDepth.threat_of(entry.template) <= threat_cap:
			out.append(entry)
	return out


## Addition (milestone 22 step 4, DECISIONS LV20, LV33; ARCHITECTURE §41.4): draws each gear stack's quality of
## [param stacks] on [param dfloor]'s quality:<f> stream ([method quality_stream]), one draw a gear item in order
## (ItemQuality.roll_stacks), from [param base] (-1: the floor band's quality, ItemQuality.for_band). Nothing without
## the gear rules, a floor, a band (when [param base] is -1; a bout, the Abyss until step 6, a run without levels) or
## any gear in [param stacks].
static func roll_quality(run: RunSession, dfloor: DungeonFloor, stacks: Array[ItemStack], base: int = -1) -> void:
	var rules := smith_rules(run)
	if rules == null or rules.gear == null or dfloor == null or stacks.is_empty():
		return
	var q := base
	if q < 0:
		var band := run.band(dfloor.index)
		if band == FloorBands.NONE:
			return
		q = ItemQuality.for_band(band, rules.gear)
	ItemQuality.roll_stacks(stacks, quality_stream(run, dfloor), q, rules)


## Addition (step 4, LV33): [param dfloor]'s quality:<f> stream, made on its first use and kept on the floor
## (DungeonFloor.quality_rng), so every gear drop of the floor draws from one stream in order; null without seeds.
static func quality_stream(run: RunSession, dfloor: DungeonFloor) -> SeededRng:
	if dfloor == null:
		return null
	if dfloor.quality_rng == null and run != null and run.seeds != null:
		dfloor.quality_rng = run.seeds.floor_stream(SeedService.QUALITY, dfloor.index)
	return dfloor.quality_rng


## Proposed: the loot of one [param template] spawn: [code]loot_rolls[/code] rolls, each giving one item (count 1).
## With [param weights] (GameRules.rarity_weights, DECISIONS MK3) a roll is RarityPick.pick over the pool: a rarity by
## the weights, then an item of that rarity (two draws; MK16's fallback when the pool lacks the rarity). Without them a
## roll is [code]next_int(0, loot_pool.size())[/code] (one draw; a null pool entry gives nothing but its draw still
## counts). No draw for an empty pool, no rolls or a null stream (G30: this replaces Unity's index formula; entities
## spec §2.20). Addition (DECISIONS WE5): [param extra_rolls] more rolls than the template's (a weekend's hoard).
static func roll_loot(template: EntityTemplate, rng: SeededRng,
		weights: PackedFloat64Array = PackedFloat64Array(), extra_rolls: int = 0) -> Array[ItemStack]:
	var loot: Array[ItemStack] = []
	if template == null or rng == null or template.loot_pool.is_empty():
		return loot
	for _roll in maxi(0, template.loot_rolls + extra_rolls):
		var item: ItemDef
		if weights.is_empty():
			item = template.loot_pool[rng.next_int(0, template.loot_pool.size())]
		else:
			item = RarityPick.pick(rng, template.loot_pool, weights)
		if item != null:
			loot.append(ItemStack.new(item, 1))
	return loot


## Proposed: spawns [param template] on [param cell] of [param dfloor] through run.factory (option
## [code]dfloor[/code], so a floor being built never depends on run.current_floor), with its chest loot rolled first
## on [param loot_rng] ([method roll_loot] with the run's rarity weights, DECISIONS MK3; option [code]loot[/code], also
## stored on the entity when the factory left Entity.loot empty), then its gear's properties on [param props_rng]
## (DECISIONS SM4: ItemForge.roll_stacks with GameConfig.smith; none without a stream). Null for a null template, a run
## without a factory (a programmer error) or a refused spawn. Addition (DECISIONS WE5): [param extra_rolls] more loot
## rolls than the template's (a weekend daily's hoard).
static func spawn_on(run: RunSession, dfloor: DungeonFloor, template: EntityTemplate, cell: Vector2i,
		loot_rng: SeededRng, props_rng: SeededRng = null, extra_rolls: int = 0, level_opts: Dictionary = {}) -> Entity:
	if template == null:
		return null
	if run == null or run.factory == null:
		push_error("Spawner.spawn_on: the run has no entity factory")
		return null
	var loot := roll_loot(template, loot_rng, chest_weights(run, template), extra_rolls)
	ItemForge.roll_stacks(loot, props_rng, smith_rules(run))
	# Milestone 22 step 4 (DECISIONS LV20, LV33): each gear item's quality, the floor band's, on quality:<f>.
	roll_quality(run, dfloor, loot)
	# Addition (step 2, DECISIONS LV1, LV3): [param level_opts] carries the spawn's [code]level[/code] and
	# [code]rank[/code] (EntityFactory's options, MonsterLevels.spawn_level): a floor's drawn level, the guardian's.
	var opts := level_opts.duplicate()
	opts["dfloor"] = dfloor
	if not loot.is_empty():
		opts["loot"] = loot
	var e := run.factory.spawn(template, cell, opts)
	if e != null and e.loot.is_empty() and not loot.is_empty():
		e.loot.assign(loot)
	return e


## Addition (DECISIONS MK3): the rarity weights [param run]'s chests roll with (GameRules.rarity_weights); empty (the
## old uniform roll) for a run without rules.
static func loot_weights(run: RunSession) -> PackedFloat64Array:
	if run == null or run.game == null or run.game.rules == null:
		return PackedFloat64Array()
	return run.game.rules.rarity_weights


## Addition (DECISIONS CU15, CU60): the rarity weights [param template]'s loot rolls with in [param run]: its own
## EntityTemplate.loot_weights (the hoard's, with a Legendary weight) when it has them and the run has weights at all,
## else [method loot_weights]. Draw counts never change: RarityPick always draws over five weights.
static func chest_weights(run: RunSession, template: EntityTemplate) -> PackedFloat64Array:
	var weights := loot_weights(run)
	if weights.is_empty() or template == null or template.loot_weights.is_empty():
		return weights
	return template.loot_weights


## Addition (DECISIONS SM4): the property rules [param run]'s chests roll with (GameConfig.smith); null (no
## properties, no draw) without them.
static func smith_rules(run: RunSession) -> SmithRules:
	if run == null or run.game == null:
		return null
	return run.game.smith


## Proposed: the spawn table that decides what appears on [param c]: the table of the biome there (a room override
## or the default biome), else [param default_table].
static func table_at(dfloor: DungeonFloor, c: Vector2i, default_table: SpawnTable) -> SpawnTable:
	var biome := dfloor.biome_at(c)
	if biome != null and biome.spawn_table != null:
		return biome.spawn_table
	return default_table


## Proposed: true when a blocking prop on [param c] could cut a passage: the passable cells among its eight
## neighbours, taken round the ring in Dir8.ALL8 order (each one an orthogonal neighbour of the next), form more than
## one run, so some of them may only connect through [param c]. Passable: walkable terrain not taken by a blocking
## entity that never moves (a pillar, a chest; monsters walk away). A corridor cell, a corridor's mouth into a room,
## a gap between two walls or between a wall and a pillar are chokes; open ground and the edges and corners of a room
## are not. With one run every neighbour reaches every other round the ring, so a prop there never splits a floor.
static func is_choke(dfloor: DungeonFloor, c: Vector2i) -> bool:
	var runs := 0
	var ring := Dir8.ALL8.size()
	for i in ring:
		if _passable(dfloor, c + Dir8.ALL8[i]) and not _passable(dfloor, c + Dir8.ALL8[(i + ring - 1) % ring]):
			runs += 1
	return runs > 1


## Proposed: true when [param c] is kept clear of every spawn: the spawn cell and its 8 neighbours, the exit, the
## stairs and the hoard cell of [param dfloor]. Addition (milestone 22 step 3, DECISIONS LV15): and every cell of the
## floor's boss room (DungeonFloor.boss, opened before the spawns): no shrine, enemy or chest there, no champion door
## opening into it, no encounter, decoration or trap; Bosses places the boss and its guards there itself.
static func is_reserved(dfloor: DungeonFloor, c: Vector2i) -> bool:
	if Dir8.chebyshev(c, dfloor.spawn) <= 1 or c == dfloor.exit:
		return true
	if dfloor.has_stairs and c == dfloor.stairs:
		return true
	if dfloor.boss != null and dfloor.boss.has_cell(c):
		return true
	return dfloor.has_hoard and c == dfloor.hoard_cell


# The state of one populate() call.
class _Job extends RefCounted:
	var run: RunSession
	var dfloor: DungeonFloor
	var rng: SeededRng
	var loot_rng: SeededRng
	var props_rng: SeededRng
	# The Abyss floor's rules (null off the Abyss).
	var depth: AbyssDepth
	# The weekend daily's size (null off a weekend daily).
	var weekend: WeekendSize
	# DECISIONS AT26: the run config's spawn_scale on a dungeon run's floor (1 in the Abyss and a bout).
	var scale: int = 1
	# DECISIONS CU5: a dungeon run floor's threat cap (DungeonRunConfig.threat_cap); -1 for none (the Abyss, a bout,
	# a config without a cap).
	var threat_cap: int = -1
	# DECISIONS LV7, LV12, LV26: a floor's band (FloorBands.NONE for none: a bout, no level rules; the Abyss has one from
	# step 6) and the level rules it reads.
	var band: Vector2i = Vector2i.ZERO
	var levels: LevelRules = null
	# A band's weighted picks by table (FloorBands.weighted, made once a table a floor).
	var picks: Dictionary = {}
	# Step 6 (LV26): the levels each table's picks are raised by (FloorBands.raise_of; the deep Abyss), by table.
	var raises: Dictionary = {}
	# Cells reserved by placed structures (their whole footprint, also the cells without an entity).
	var claimed: Dictionary[Vector2i, bool] = {}


# Step 1 of the class description.
static func _place_structures(job: _Job, default_table: SpawnTable) -> void:
	for i in range(1, job.dfloor.rooms.size()):
		var room := job.dfloor.rooms[i]
		var table := table_at(job.dfloor, RawMap.room_center(room), default_table)
		if table == null or table.structures.is_empty() or table.structure_chance_per_room <= 0.0:
			continue
		if not job.rng.chance(table.structure_chance_per_room):
			continue
		var entry := Weighted.pick_entry(job.rng, table.structures) as StructureEntry
		if entry != null and entry.structure != null:
			_try_place_structure(job, entry.structure, room)


# Places [param structure] inside [param room] when some origin fits (step 1d).
static func _try_place_structure(job: _Job, structure: StructureDef, room: Rect2i) -> void:
	var cells: Array[StructureCell] = []
	for sc: StructureCell in structure.cells:
		if sc != null:
			cells.append(sc)
	if cells.is_empty():
		return
	var lo := cells[0].offset
	var hi := cells[0].offset
	for sc: StructureCell in cells:
		lo = Vector2i(mini(lo.x, sc.offset.x), mini(lo.y, sc.offset.y))
		hi = Vector2i(maxi(hi.x, sc.offset.x), maxi(hi.y, sc.offset.y))
	# The interior inset by 1: x in [room.x + 1, room.x + room.w - 2], y likewise.
	var origin_lo := Vector2i(room.position.x + 1 - lo.x, room.position.y + 1 - lo.y)
	var origin_hi := Vector2i(room.end.x - 2 - hi.x, room.end.y - 2 - hi.y)
	if origin_hi.x < origin_lo.x or origin_hi.y < origin_lo.y:
		return
	var origins: Array[Vector2i] = []
	for oy in range(origin_lo.y, origin_hi.y + 1):
		for ox in range(origin_lo.x, origin_hi.x + 1):
			if _footprint_open(job, cells, Vector2i(ox, oy)):
				origins.append(Vector2i(ox, oy))
	if origins.is_empty():
		return
	var origin := origins[job.rng.next_int(0, origins.size())]
	for sc: StructureCell in cells:
		var c := origin + sc.offset
		job.claimed[c] = true
		if sc.template == null:
			continue
		if _is_guardian(job, sc.template):
			# DECISIONS LV3 (step 2): the shrine's guardian is its band's kind (LevelRules.guardian_for: an Ogre on floors
			# 1 and 2, a troll on 3 to 5, a giant deeper) at the band's top + guardian_offset, strong; no draw.
			var guardian := job.levels.guardian_for(job.band)
			spawn_on(job.run, job.dfloor, guardian if guardian != null else sc.template, c, job.loot_rng,
					job.props_rng, 0, {"level": job.band.y + job.levels.guardian_offset, "rank": Enums.Rank.STRONG})
		else:
			spawn_on(job.run, job.dfloor, sc.template, c, job.loot_rng, job.props_rng)


# True when [param template], a structure's cell, is its guardian on a floor with a band: a monster with a level range.
static func _is_guardian(job: _Job, template: EntityTemplate) -> bool:
	return job.band != FloorBands.NONE and job.levels != null and template != null and template.level_max > 0 \
			and template.stat_block != null


static func _footprint_open(job: _Job, cells: Array[StructureCell], origin: Vector2i) -> bool:
	for sc: StructureCell in cells:
		if not _is_open(job, origin + sc.offset):
			return false
	return true


# Steps 2 to 4 of the class description.
static func _place_enemies_and_chests(job: _Job, default_table: SpawnTable) -> void:
	var dfloor := job.dfloor
	var enemy_cells: Array[Vector2i] = []
	var chest_cells: Array[Vector2i] = []
	for y in dfloor.height:
		for x in dfloor.width:
			var c := Vector2i(x, y)
			if not _is_open(job, c):
				continue
			if dfloor.room_at(c) != 0:
				enemy_cells.append(c)
			if not dfloor.is_corridor(c) and not is_choke(dfloor, c):
				chest_cells.append(c)
	var fewest := maxi(0, default_table.min_enemies)
	var most := maxi(fewest, default_table.max_enemies)
	if job.depth != null:
		fewest = job.depth.fewest(default_table)
		most = job.depth.most(default_table)
	if job.weekend != null:
		fewest += job.weekend.extra_enemies
		most += job.weekend.extra_enemies
	fewest *= job.scale
	most *= job.scale
	var enemy_count := job.rng.next_int(fewest, most + 1)
	for _enemy in enemy_count:
		if enemy_cells.is_empty():
			break
		var cell := _take(job.rng, enemy_cells)
		chest_cells.erase(cell)
		var table := table_at(dfloor, cell, default_table)
		var choices := _choices(job, table)
		var entry := Weighted.pick_entry(job.rng, choices) as SpawnEntry
		if entry != null and entry.template != null:
			# DECISIONS CU67: an immobile kind stands like a prop (G29): never on a corridor cell or a chokepoint, where a
			# second pick over the fitting kinds that move takes its place; the chests then avoid the cells it spoiled.
			if not entry.template.can_move and (dfloor.is_corridor(cell) or is_choke(dfloor, cell)):
				entry = Weighted.pick_entry(job.rng, _movers(choices)) as SpawnEntry
				if entry == null or entry.template == null:
					continue
			spawn_on(job.run, dfloor, entry.template, cell, job.loot_rng, job.props_rng, 0,
					_level_opts(job, entry.template, table))
			if not entry.template.can_move:
				_drop_spoiled_cells(dfloor, chest_cells, cell)
	if default_table.chest_template == null:
		return
	var chests := maxi(0, default_table.chests_per_floor)
	if job.weekend != null:
		chests += job.weekend.extra_chests
	chests *= job.scale
	for _chest in chests:
		if chest_cells.is_empty():
			break
		var cell := _take(job.rng, chest_cells)
		spawn_on(job.run, dfloor, default_table.chest_template, cell, job.loot_rng, job.props_rng)
		_drop_spoiled_cells(dfloor, chest_cells, cell)


# Step 3's candidates for a cell of [param table]: on a floor with a band, the kinds whose range meets it weighted by
# rank (FloorBands.weighted: DECISIONS LV7, CU7 as amended), made once per table; otherwise [method fitting]'s.
# Milestone 22 step 6 (DECISIONS LV26): a table that covers no kind of the band (the deep Abyss) picks at the band
# lowered by FloorBands.raise_of, and its kinds are raised back to the band (_level_opts).
static func _choices(job: _Job, table: SpawnTable) -> Array[SpawnEntry]:
	if job.band == FloorBands.NONE:
		return fitting(job.depth, job.threat_cap, table.enemies)
	if not job.picks.has(table):
		var raise := FloorBands.raise_of(table, job.band) if job.depth != null else 0
		job.raises[table] = raise
		job.picks[table] = FloorBands.weighted(table.enemies, job.band - Vector2i(raise, raise), job.levels)
	var out: Array[SpawnEntry] = []
	out.assign(job.picks[table])
	return out


# DECISIONS LV1, LV33 (step 2): a picked kind's level on a floor with a band: one next_int on spawn:<f> over the
# overlap of its range and the band (FloorBands.overlap; no draw when it holds one level), right after its pick and
# before its spawn; no option (no draw) without a band or a range. Step 6 (LV26): for [param table]'s picks raised by
# FloorBands.raise_of, the overlap with the lowered band, raised back by as many levels (the same draw).
static func _level_opts(job: _Job, template: EntityTemplate, table: SpawnTable = null) -> Dictionary:
	if job.band == FloorBands.NONE or template == null or template.level_max <= 0:
		return {}
	var raise: int = job.raises.get(table, 0) if table != null else 0
	var span := FloorBands.overlap(template, job.band - Vector2i(raise, raise))
	if span == FloorBands.NONE:
		return {}
	return {"level": job.rng.next_int(span.x, span.y + 1) + raise}


# DECISIONS CU67: the entries of [param choices] whose kind can move, in their order.
static func _movers(choices: Array[SpawnEntry]) -> Array[SpawnEntry]:
	var out: Array[SpawnEntry] = []
	for entry: SpawnEntry in choices:
		if entry != null and entry.template != null and entry.template.can_move:
			out.append(entry)
	return out


# An open cell: free for standing (G17), not claimed and not reserved.
static func _is_open(job: _Job, c: Vector2i) -> bool:
	return job.dfloor.is_free(c) and not job.claimed.has(c) and not is_reserved(job.dfloor, c)


# Step 4's update after a prop landed on [param cell]: a chokepoint test only reads the 8 neighbours, so only the
# neighbours of [param cell] can have become chokepoints; and a prop (the new one or one beside it) left with a single
# free cell to be reached from must keep that cell, or a later chest would seal it in. Both kinds of cells leave
# [param cells]. Order-preserving removals, no draw.
static func _drop_spoiled_cells(dfloor: DungeonFloor, cells: Array[Vector2i], cell: Vector2i) -> void:
	for d: Vector2i in Dir8.ALL8:
		var n := cell + d
		if cells.has(n) and is_choke(dfloor, n):
			cells.erase(n)
	var around: Array[Vector2i] = [cell]
	for d: Vector2i in Dir8.ALL8:
		around.append(cell + d)
	for c: Vector2i in around:
		if not _is_fixed_prop(dfloor, c):
			continue
		var access := _access_cells(dfloor, c)
		if access.size() == 1:
			cells.erase(access[0])


# True when a blocking entity that never moves stands on [param c] (a pillar, a chest).
static func _is_fixed_prop(dfloor: DungeonFloor, c: Vector2i) -> bool:
	var blocker := dfloor.occupancy.blocker_at(c)
	return blocker != null and not blocker.can_move


# The passable neighbours of [param c] from which it can be reached (DECISIONS G13: a diagonal one only without
# cutting a corner), in Dir8.ALL8 order.
static func _access_cells(dfloor: DungeonFloor, c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in Dir8.ALL8:
		var n := c + d
		if _passable(dfloor, n) and dfloor.corner_ok(n, c):
			out.append(n)
	return out


# Walkable terrain not taken by a blocking entity that never moves (is_choke).
static func _passable(dfloor: DungeonFloor, c: Vector2i) -> bool:
	if not dfloor.is_walkable(c):
		return false
	var blocker := dfloor.occupancy.blocker_at(c)
	return blocker == null or blocker.can_move


# Removes and returns a cell of [param cells] picked by one next_int draw (order-preserving removal, as Unity).
static func _take(rng: SeededRng, cells: Array[Vector2i]) -> Vector2i:
	var i := rng.next_int(0, cells.size())
	var c := cells[i]
	cells.remove_at(i)
	return c
