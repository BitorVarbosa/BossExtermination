class_name Spawner
extends RefCounted
## DD's floor populator, reduced to the helpers BE keeps (GDD §18.4: "Spawner keeps its helpers (is_choke,
## _access_cells, spawn_on, roll_loot); its population loop becomes WorldBuilder steps"). BE phase B7b retired the
## population loop (populate and its steps: the structures of a floor's rooms, the enemy budget and the loose chests)
## with DD's dungeon run; the WorldBuilder places the island's creatures, sites and loot (CreaturePlacer, LootPlacer).
##
## What is left: the chokepoint test the island's obstacles and chests respect ([method is_choke], [method access_cells]:
## a blocking prop never cuts a passage), a chest's loot roll ([method roll_loot] with the run's rarity weights,
## [method chest_weights], and its gear's properties and quality: [method spawn_on]), and DD's reserved cells
## ([method is_reserved], for DD's floor bosses until they go). Never instantiated.


## Addition (milestone 22 step 4, DECISIONS LV20, LV33; ARCHITECTURE §41.4): draws each gear stack's quality of
## [param stacks] on [param dfloor]'s quality:<f> stream ([method quality_stream]), one draw a gear item in order
## (ItemQuality.roll_stacks), from [param base] (-1: the floor band's quality, ItemQuality.for_band). Nothing without
## the gear rules, a floor, a band (when [param base] is -1; a bout, the Abyss until step 6, a run without levels) or
## any gear in [param stacks].
static func roll_quality(run: RunSession, dfloor: WorldMap, stacks: Array[ItemStack], base: int = -1) -> void:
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
## (WorldMap.quality_rng), so every gear drop of the floor draws from one stream in order; null without seeds.
static func quality_stream(run: RunSession, dfloor: WorldMap) -> SeededRng:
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
static func spawn_on(run: RunSession, dfloor: WorldMap, template: EntityTemplate, cell: Vector2i,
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


## Proposed: true when a blocking prop on [param c] could cut a passage: the passable cells among its eight
## neighbours, taken round the ring in Dir8.ALL8 order (each one an orthogonal neighbour of the next), form more than
## one run, so some of them may only connect through [param c]. Passable: walkable terrain not taken by a blocking
## entity that never moves (a pillar, a chest; monsters walk away). A corridor cell, a corridor's mouth into a room,
## a gap between two walls or between a wall and a pillar are chokes; open ground and the edges and corners of a room
## are not. With one run every neighbour reaches every other round the ring, so a prop there never splits a floor.
static func is_choke(dfloor: WorldMap, c: Vector2i) -> bool:
	var runs := 0
	var ring := Dir8.ALL8.size()
	for i in ring:
		if _passable(dfloor, c + Dir8.ALL8[i]) and not _passable(dfloor, c + Dir8.ALL8[(i + ring - 1) % ring]):
			runs += 1
	return runs > 1


## Proposed: true when [param c] is kept clear of every spawn: the spawn cell and its 8 neighbours, the exit, the
## stairs and the hoard cell of [param dfloor]. Addition (milestone 22 step 3, DECISIONS LV15): and every cell of the
## floor's boss room (WorldMap.boss, opened before the spawns): no shrine, enemy or chest there, no champion door
## opening into it, no encounter, decoration or trap; Bosses places the boss and its guards there itself.
static func is_reserved(dfloor: WorldMap, c: Vector2i) -> bool:
	if Dir8.chebyshev(c, dfloor.spawn) <= 1 or c == dfloor.exit:
		return true
	if dfloor.has_stairs and c == dfloor.stairs:
		return true
	if dfloor.boss != null and dfloor.boss.has_cell(c):
		return true
	return dfloor.has_hoard and c == dfloor.hoard_cell


## B4 (GDD §10.6, §10.12): the passable neighbours of [param c] from which it can be reached, in Dir8.ALL8 order
## ([method _access_cells], public for the WorldBuilder's placement test and validator).
static func access_cells(dfloor: WorldMap, c: Vector2i) -> Array[Vector2i]:
	return _access_cells(dfloor, c)


# The passable neighbours of [param c] from which it can be reached (DECISIONS G13: a diagonal one only without
# cutting a corner), in Dir8.ALL8 order.
static func _access_cells(dfloor: WorldMap, c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in Dir8.ALL8:
		var n := c + d
		if _passable(dfloor, n) and dfloor.corner_ok(n, c):
			out.append(n)
	return out


# Walkable terrain not taken by a blocking entity that never moves (is_choke).
static func _passable(dfloor: WorldMap, c: Vector2i) -> bool:
	if not dfloor.is_walkable(c):
		return false
	var blocker := dfloor.occupancy.blocker_at(c)
	return blocker == null or blocker.can_move
