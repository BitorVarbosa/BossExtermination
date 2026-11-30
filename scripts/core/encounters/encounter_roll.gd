class_name EncounterRoll
extends RefCounted
## Rolls and places a floor's encounter (DECISIONS EN4 to EN6, EN16; ARCHITECTURE §32.4). FloorBuilder calls it last,
## after the stash chest, with the floor's fresh encounter:<f> stream, so every other stream keeps its draws and every
## other entity its id and cell. Never instantiated.
##
## Draws on encounter:<f>, in this exact order (pinned by tests/test_encounters_core.gd):
## 1. [code]chance(rules.chance)[/code]: one draw; a miss ends the roll.
## 2. [code]Weighted.pick_entry[/code] over [method kinds_for]: one draw.
## 3. One [code]next_int[/code] over [method eligible_rooms] (none: no encounter).
## 4. The kind's offer: the prisoner's archetype, body, name and focus (one [code]next_int[/code] each, as the
##    applicant board's per-applicant draws, GU15; no trait draw); the merchant's wares, each a
##    [code]RarityPick.pick[/code] over the Market's goods pool (skipping the ids already drawn) then
##    [code]ItemForge.roll[/code]; the altar's [code]RarityPick.pick[/code] over the chest pool's gear with the altar's
##    weights, then [code]ItemForge.roll[/code]; the fountain draws nothing more.
## A next_int over a range of one value draws nothing (SeededRng), so the order above is the whole contract.


## The floor's encounter drawn from [param rng] (encounter:<f>), or null (the chance missed, no kind can appear, no
## room is eligible, or the run has no encounter rules). Places nothing: [method place] spawns its prop.
static func roll(run: RunSession, dfloor: DungeonFloor, rng: SeededRng) -> Encounter:
	var rules := rules_of(run)
	if rules == null or dfloor == null or rng == null:
		return null
	if not rng.chance(rules.chance):
		return null
	var def := Weighted.pick_entry(rng, kinds_for(run, dfloor, rules)) as EncounterDef
	if def == null:
		return null
	var rooms := eligible_rooms(dfloor)
	if rooms.is_empty():
		return null
	var encounter := Encounter.new()
	encounter.def = def
	encounter.floor_index = dfloor.index
	encounter.room = rooms[rng.next_int(0, rooms.size())]
	encounter.cell = placement_cell(dfloor, encounter.room)
	match def.kind:
		Enums.EncounterKind.PRISONER:
			_roll_prisoner(run, rng, encounter)
		Enums.EncounterKind.MERCHANT:
			_roll_wares(run, dfloor, rng, rules, encounter)
		Enums.EncounterKind.ALTAR:
			_roll_offer(run, dfloor, rng, rules, encounter)
	return encounter


## Spawns [param encounter]'s prop on its cell of [param dfloor] through run.factory, sets Entity.encounter and
## DungeonFloor.encounter, and returns the prop (null without a template or a factory).
static func place(run: RunSession, dfloor: DungeonFloor, encounter: Encounter) -> Entity:
	if run == null or run.factory == null or dfloor == null or encounter == null or encounter.def == null \
			or encounter.def.template == null:
		return null
	var prop := run.factory.spawn(encounter.def.template, encounter.cell, {"dfloor": dfloor})
	if prop == null:
		return null
	prop.encounter = encounter
	dfloor.encounter = encounter
	return prop


## The run's encounter rules (GameConfig.encounters), or null without them, in a bout or without a run.
static func rules_of(run: RunSession) -> EncounterRules:
	if run == null or run.game == null or run.is_bout():
		return null
	return run.game.encounters


## The kinds [param run]'s floor [param dfloor] can roll (EN4), in the rules' order: the prisoner needs the guild's
## rules (an archetype and a body), the merchant the Market's goods, the altar gear in the floor's chest pool.
static func kinds_for(run: RunSession, dfloor: DungeonFloor, rules: EncounterRules) -> Array[EncounterDef]:
	var out: Array[EncounterDef] = []
	if rules == null:
		return out
	for def: EncounterDef in rules.kinds:
		if def == null or def.template == null:
			continue
		match def.kind:
			Enums.EncounterKind.PRISONER:
				var guild := run.game.guild
				if guild == null or guild.offered_archetypes().is_empty() or run.game.bodies.is_empty():
					continue
			Enums.EncounterKind.MERCHANT:
				if run.game.market == null or run.game.market.goods_pool.is_empty():
					continue
			Enums.EncounterKind.ALTAR:
				if altar_pool(dfloor).is_empty():
					continue
		out.append(def)
	return out


## The rooms an encounter can take (EN6), in room order: every room but room 0 and the goal room that has a placement
## cell.
static func eligible_rooms(dfloor: DungeonFloor) -> PackedInt32Array:
	var out := PackedInt32Array()
	var goal_room := dfloor.room_at(FloorBuilder.goal_cell(dfloor))
	for i in range(1, dfloor.rooms.size()):
		if i == goal_room:
			continue
		if placement_cell(dfloor, i) != FloorBuilder.NO_CELL:
			out.append(i)
	return out


## The cell of room [param room] an encounter's prop takes (EN6): the first cell, in widening Chebyshev rings round
## the room's centre (the centre, then each ring's 8 straight-out cells in Dir8.ALL8 order, then its other cells
## row-major), inside the room, that holds nothing, is free for standing, is neither a corridor cell nor a chokepoint
## nor reserved, and has no fixed prop among its 8 neighbours. FloorBuilder.NO_CELL when none qualifies.
static func placement_cell(dfloor: DungeonFloor, room: int) -> Vector2i:
	if room < 0 or room >= dfloor.rooms.size():
		return FloorBuilder.NO_CELL
	var rect := dfloor.rooms[room]
	var centre := RawMap.room_center(rect)
	if _placeable(dfloor, rect, centre):
		return centre
	for r in range(1, maxi(rect.size.x, rect.size.y) + 1):
		for c: Vector2i in _ring(centre, r):
			if _placeable(dfloor, rect, c):
				return c
	return FloorBuilder.NO_CELL


## The merchant's price for [param def] (EN11): round half up of its value × merchant_percent ÷ 100, at least 1.
static func price_of(def: ItemDef, rules: EncounterRules) -> int:
	var percent := rules.merchant_percent if rules != null else 125
	var value := def.value if def != null else 0
	@warning_ignore("integer_division")
	return maxi(1, (maxi(0, value) * maxi(0, percent) + 50) / 100)


## The altar's pool on [param dfloor] (EN5): the gear (SmithRules.is_gear) of the default biome's chest pool, in pool
## order.
static func altar_pool(dfloor: DungeonFloor) -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	if dfloor == null or dfloor.biomes.is_empty():
		return out
	var biome: BiomeDef = dfloor.biomes[0]
	var chest: EntityTemplate = null
	if biome != null and biome.spawn_table != null:
		chest = biome.spawn_table.chest_template
	if chest == null:
		return out
	for def: ItemDef in chest.loot_pool:
		if def != null and SmithRules.is_gear(def):
			out.append(def)
	return out


# The prisoner's draws (EN5): the archetype, the body, the name and the focus, as an applicant's.
static func _roll_prisoner(run: RunSession, rng: SeededRng, encounter: Encounter) -> void:
	var guild := run.game.guild
	var archetypes := guild.offered_archetypes()
	encounter.archetype = archetypes[rng.next_int(0, archetypes.size())]
	var bodies := run.game.bodies
	encounter.body = bodies[rng.next_int(0, bodies.size())]
	var body_id := String(encounter.body.id) if encounter.body != null else ""
	var names := guild.names_for(body_id)
	encounter.member_name = names[rng.next_int(0, names.size())] if not names.is_empty() else "Prisoner"
	if not encounter.archetype.focus_builds.is_empty():
		encounter.focus = encounter.archetype.focus_builds[rng.next_int(0, encounter.archetype.focus_builds.size())]


# The merchant's wares (EN5, EN11): each a rarity pick over the Market's goods pool without repeats, then its
# properties; priced from the rolled item's value.
static func _roll_wares(run: RunSession, dfloor: DungeonFloor, rng: SeededRng, rules: EncounterRules,
		encounter: Encounter) -> void:
	var taken := {}
	for _ware in maxi(0, rules.merchant_wares):
		var item := RarityPick.pick(rng, run.game.market.goods_pool, Spawner.loot_weights(run), taken)
		if item == null:
			continue
		taken[item.id] = true
		var stacks: Array[ItemStack] = [ItemStack.new(item, 1)]
		ItemForge.roll_stacks(stacks, rng, Spawner.smith_rules(run))
		# Milestone 22 step 4 (DECISIONS LV20): the merchant's wares are of the floor band's quality (quality:<f>).
		Spawner.roll_quality(run, dfloor, stacks)
		encounter.wares.append(stacks[0])
		encounter.prices.append(price_of(stacks[0].def, rules))
		encounter.sold.append(false)


# The altar's offer (EN5, EN13): a rarity by the altar's weights, an item of it from the chest pool's gear, its
# properties; its HP price by the base item's rarity.
static func _roll_offer(run: RunSession, dfloor: DungeonFloor, rng: SeededRng, rules: EncounterRules,
		encounter: Encounter) -> void:
	var item := RarityPick.pick(rng, altar_pool(dfloor), rules.altar_weights)
	if item == null:
		return
	var stacks: Array[ItemStack] = [ItemStack.new(item, 1)]
	ItemForge.roll_stacks(stacks, rng, Spawner.smith_rules(run))
	# Milestone 22 step 4 (DECISIONS LV20): the altar's offer is of the floor band's quality (quality:<f>).
	Spawner.roll_quality(run, dfloor, stacks)
	encounter.offer = stacks[0]
	encounter.hp_percent = rules.altar_percent(int(item.rarity))


# EN6's test for one cell of the room [param rect].
static func _placeable(dfloor: DungeonFloor, rect: Rect2i, c: Vector2i) -> bool:
	if not rect.has_point(c) or not dfloor.is_free(c) or not dfloor.occupancy.at(c).is_empty():
		return false
	if dfloor.is_corridor(c) or Spawner.is_choke(dfloor, c) or Spawner.is_reserved(dfloor, c):
		return false
	for d: Vector2i in Dir8.ALL8:
		var blocker := dfloor.occupancy.blocker_at(c + d)
		if blocker != null and not blocker.can_move:
			return false
	return true


# The cells at Chebyshev distance [param r] from [param centre]: the 8 straight-out cells in Dir8.ALL8 order, then the
# others in row-major order (FloorBuilder's stash search).
static func _ring(centre: Vector2i, r: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for d: Vector2i in Dir8.ALL8:
		cells.append(centre + d * r)
	for y in range(centre.y - r, centre.y + r + 1):
		for x in range(centre.x - r, centre.x + r + 1):
			var c := Vector2i(x, y)
			if Dir8.chebyshev(c, centre) == r and not cells.has(c):
				cells.append(c)
	return cells
