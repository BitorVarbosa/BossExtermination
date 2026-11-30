class_name FloorBuilder
extends RefCounted
## Builds one floor (ARCHITECTURE §7.9; dungeon_ai spec §3.1, §3.6; DECISIONS G29-G31, README B14) and spawns its
## entities through run.factory. It never touches run.current_floor or the player: RunSession places the player at
## [member DungeonFloor.spawn] afterwards. Never instantiated.
##
## The pipeline, in this order; every random draw comes from its own named stream, so no step shifts another:
## 1. [BspGenerator] on generation:<f>.
## 2. The terrain: a cell is walkable when its TerrainDef (the run config's wall_terrain for the generator's wall
##    cells, floor_terrain for its floor cells) is walkable; a missing TerrainDef keeps the generator's code.
## 3. The default biome: one [code]Weighted.pick_entry[/code] over config.biomes on the "biome" stream, which is
##    created afresh for every floor, so every floor of a run shares its default biome (Unity). It is
##    [code]DungeonFloor.biomes[0][/code], and every cell starts on it.
## 4. Room overrides, for each room i >= 1 on its own fresh stream biome.f<f>.r<i>: [code]chance(room_biome_chance)
##    [/code] (one draw), then one [code]Weighted.pick_entry[/code] over config.room_biomes. A hit stamps the room's
##    rectangle plus its 1-cell border, later rooms overwriting earlier ones (README H6, kept). Nothing is drawn when
##    the chance is <= 0, the list is empty or the floor has a single room.
## 5. The goal room ([method goal_cell]): the room other than room 0 whose centre is the most steps from the spawn.
##    Its centre holds the stairs on every floor but the last (G29) and the hoard chest on the last (G30).
## 6. [method Spawner.populate] on spawn:<f>, with chest loot on loot:<f> and its gear's properties on props:<f> (SM5).
## 7. The stairs, the exit door beside the spawn on every floor (G30) and the hoard chest (its loot continues the
##    loot:<f> and props:<f> streams after the spawner's chests). DD's stash chest on floor 0 was removed with the
##    saves (BE phase A2).
## Registration (and SPAWN) order is therefore: structures, enemies, loose chests, stairs, exit, hoard.
##
## Addition (DECISIONS EN5, EN6, EN16): step 8, last of all, rolls the floor's encounter on its own encounter:<f> stream
## (EncounterRoll) and places its prop, so every stream and entity above is exactly as without encounters.
##
## (BE phase A2 removed DD's step 9, the champion room on its champion:<f> stream: no stream above draws for it.)
##
## Addition (DECISIONS CU26, CU31, CU69): step 10, last of all, places the floor's decoration props on its own
## dressing:<f> stream (Dressing), so every stream, entity and id above is exactly as without them.
##
## Addition (DECISIONS FR6 to FR8): step 11, after the dressing, places the floor's hidden traps on lanes on its own
## trap:<f> stream (TrapRoll), only with GameConfig.traps, so every stream, entity and id above is
## exactly as without them.
##
## Addition (DECISIONS CU30): steps 3 and 4 draw over the entries that fit the floor ([method BiomeEntry.fitting]:
## its min_floor at most the floor's number), so the deep biomes of the Abyss's lists start deep. A list whose
## entries all fit draws exactly as before.
##
## Addition (milestone 22 step 2, DECISIONS LV7 to LV9, LV33): on a floor with a band (RunSession.band) step 3 draws
## the floor's own default biome among the entries covering the band (FloorBands.covering), on its generation:<f>
## stream right after the layout's draws, and step 4's overrides draw only among the room biomes covering it (none
## covering: no override); AT25's health bonus retires with the band. Without a band, steps 3 and 4 are as before.
##
## Addition (milestone 22 step 3, DECISIONS LV13, LV15, LV33; amended 2026-11-14, DECISIONS BL1, BL2): a boss's floor
## (Bosses.level_of) is no generated floor but the boss's lair
## ([method build_lair]: BossLair's safe room and corridor under a 17 x 13 arena), holding only the boss: no
## structure, enemy, chest, hoard chest (the boss's hoard is the floor's), encounter, decoration or
## trap. Every other floor is as before.


## Proposed: "no cell" for [method goal_cell].
const NO_CELL := Vector2i(-1, -1)


## Builds floor [param floor_index] of [param run]'s dungeon (run.config, run.seeds and run.factory are required)
## and spawns its entities through run.factory. Returns null, after one push_error, for a run without a config, a
## generator, a seed service or an entity factory (a floor without its entities is never returned).
static func build(run: RunSession, floor_index: int) -> DungeonFloor:
	if run == null or run.config == null or run.seeds == null:
		push_error("FloorBuilder.build: the run needs a config and a seed service")
		return null
	var config := run.config
	if config.generator == null:
		push_error("FloorBuilder.build: the run config '%s' has no generator" % config.id)
		return null
	if run.factory == null:
		push_error("FloorBuilder.build: the run has no entity factory")
		return null
	# DECISIONS BL1, BL2 (the user's request of 2026-11-14): a boss's floor is its lair, with the boss alone.
	var boss_level := Bosses.level_of(run, floor_index)
	if boss_level > 0:
		return build_lair(run, floor_index, boss_level)
	var floor_count := run.floor_count()
	var generation := run.seeds.floor_stream(SeedService.GENERATION, floor_index)
	var raw := BspGenerator.generate(config.generator, generation, floor_index, floor_count)
	if raw == null:
		return null
	var dfloor := _make_floor(raw, config, floor_index)
	var floor_band := run.band(floor_index)
	var default_biome := _default_biome(run, floor_index, generation)
	dfloor.biomes.append(default_biome)
	_stamp_room_biomes(dfloor, config, run.seeds, floor_band)

	var goal := goal_cell(dfloor)
	var last := floor_index >= floor_count - 1
	dfloor.has_stairs = not last and config.stairs_template != null and goal != NO_CELL
	if dfloor.has_stairs:
		dfloor.stairs = goal
	dfloor.has_hoard = last and config.hoard_template != null and goal != NO_CELL
	dfloor.hoard_cell = goal if dfloor.has_hoard else NO_CELL

	var loot_rng := run.seeds.floor_stream(SeedService.LOOT, floor_index)
	# DECISIONS SM5: one props:<f> stream for the floor, shared by the spawner's chests and the hoard, like loot:<f>.
	var props_rng := run.seeds.floor_stream(SeedService.PROPS, floor_index)
	var default_table: SpawnTable = default_biome.spawn_table if default_biome != null else null
	var spawn_rng := run.seeds.floor_stream(SeedService.SPAWN, floor_index)
	Spawner.populate(run, dfloor, default_table, spawn_rng, loot_rng, props_rng)
	if floor_index > 0 and config.hp_percent_per_floor > 0 and floor_band == FloorBands.NONE:
		# DECISIONS AT25: a dungeon run's deeper floors scale their enemies' health.
		_scale_enemies(dfloor, config.hp_percent_per_floor * floor_index)

	if dfloor.has_stairs:
		Spawner.spawn_on(run, dfloor, config.stairs_template, dfloor.stairs, loot_rng)
	if config.exit_template != null:
		Spawner.spawn_on(run, dfloor, config.exit_template, dfloor.exit, loot_rng)
	if dfloor.has_hoard:
		Spawner.spawn_on(run, dfloor, config.hoard_template, dfloor.hoard_cell, loot_rng, props_rng)
	# DECISIONS EN5, EN6: the floor's encounter comes last, from its own stream, so nothing above moves.
	var encounter_rules := EncounterRoll.rules_of(run)
	if encounter_rules != null:
		var encounter := EncounterRoll.roll(run, dfloor, run.seeds.floor_stream(SeedService.ENCOUNTER, floor_index))
		if encounter != null:
			EncounterRoll.place(run, dfloor, encounter)
	# DECISIONS CU26, CU31: the decoration props come last of all, from their own stream, so nothing above moves.
	Dressing.place(run, dfloor, run.seeds.floor_stream(SeedService.DRESSING, floor_index))
	# DECISIONS FR6, FR7: the traps come after the dressing, from their own stream, so nothing above moves; none without
	# trap rules or in a bout.
	if TrapRoll.rules_of(run) != null:
		TrapRoll.place(run, dfloor, run.seeds.floor_stream(SeedService.TRAP, floor_index))
	return dfloor


## Addition (the user's request of 2026-11-14; DECISIONS BL1, BL2, BL3): builds floor [param floor_index] of
## [param run] as the lair of its level-[param boss_level] boss and spawns it: BossLair's layout (no draw), the arena
## opened as the boss's room (Bosses.open_room), the floor's default biome (as [method build] draws it, on a fresh
## generation:<f>: the lair draws no layout) set first, then Bosses.populate on spawn:<f> (from its start), loot:<f> and
## props:<f>; the boss's theme's biome then lays the whole lair (the default stays without a theme or a biome). Last,
## the stairs and the exit door. Nothing else: no
## structure, enemy, chest, hoard chest, encounter, decoration or trap. No depth scaling: a boss
## floor has a band.
static func build_lair(run: RunSession, floor_index: int, boss_level: int) -> DungeonFloor:
	var config := run.config
	var dfloor := BossLair.make_floor(floor_index)
	var generation := run.seeds.floor_stream(SeedService.GENERATION, floor_index)
	dfloor.biomes.append(_default_biome(run, floor_index, generation))
	var last := floor_index >= run.floor_count() - 1
	dfloor.has_stairs = not last and config.stairs_template != null
	if dfloor.has_stairs:
		dfloor.stairs = BossLair.STAIRS
	var room := Bosses.open_room(dfloor, boss_level)
	var loot_rng := run.seeds.floor_stream(SeedService.LOOT, floor_index)
	var props_rng := run.seeds.floor_stream(SeedService.PROPS, floor_index)
	var spawn_rng := run.seeds.floor_stream(SeedService.SPAWN, floor_index)
	if room != null:
		Bosses.populate(run, dfloor, room, spawn_rng, loot_rng, props_rng, run.band(floor_index))
		if room.theme != null and room.theme.biome != null:
			dfloor.biomes[0] = room.theme.biome
	if dfloor.has_stairs:
		Spawner.spawn_on(run, dfloor, config.stairs_template, dfloor.stairs, loot_rng)
	if config.exit_template != null:
		Spawner.spawn_on(run, dfloor, config.exit_template, dfloor.exit, loot_rng)
	return dfloor


## Proposed: the cell of the floor's goal, before any entity is placed: the centre of the room (never room 0) whose
## centre is the most steps away from the spawn, walking 8-way over walkable terrain without cutting corners
## (DECISIONS G13, G29); ties go to the lower room index. A centre on the spawn or the exit door never counts (only
## a generator config with rooms under 3 cells could put one there), so the stairs or the hoard never share the
## door's cell. With no other reachable room (a one-room map), the reachable cell farthest from the spawn other than
## the spawn and the exit (ties: the first in row-major order); [constant NO_CELL] when there is none.
static func goal_cell(dfloor: DungeonFloor) -> Vector2i:
	var steps := _walk_steps(dfloor, dfloor.spawn)
	var best := NO_CELL
	var best_steps := -1
	for i in range(1, dfloor.rooms.size()):
		var centre := RawMap.room_center(dfloor.rooms[i])
		if centre == dfloor.spawn or centre == dfloor.exit:
			continue
		var d := _steps_at(dfloor, steps, centre)
		if d > best_steps:
			best_steps = d
			best = centre
	if best != NO_CELL:
		return best
	for y in dfloor.height:
		for x in dfloor.width:
			var c := Vector2i(x, y)
			if c == dfloor.spawn or c == dfloor.exit:
				continue
			var d := _steps_at(dfloor, steps, c)
			if d > best_steps:
				best_steps = d
				best = c
	return best


# The DungeonFloor of [param raw]: index, size, terrain (pipeline step 2), rooms, spawn and exit.
static func _make_floor(raw: RawMap, config: DungeonRunConfig, floor_index: int) -> DungeonFloor:
	var dfloor := DungeonFloor.new(floor_index, raw.width, raw.height)
	var wall_byte := _terrain_byte(config.wall_terrain, RawMap.WALL)
	var floor_byte := _terrain_byte(config.floor_terrain, RawMap.FLOOR)
	var terrain := PackedByteArray()
	terrain.resize(raw.cells.size())
	for i in raw.cells.size():
		terrain[i] = floor_byte if raw.cells[i] == RawMap.FLOOR else wall_byte
	dfloor.terrain = terrain
	dfloor.rooms.assign(raw.rooms)
	dfloor.spawn = raw.spawn
	dfloor.exit = raw.exit
	return dfloor


# The DungeonFloor terrain byte of a generator cell [param code] whose terrain is [param def].
static func _terrain_byte(def: TerrainDef, code: int) -> int:
	if def == null:
		return DungeonFloor.TERRAIN_FLOOR if code == RawMap.FLOOR else DungeonFloor.TERRAIN_WALL
	return DungeonFloor.TERRAIN_FLOOR if def.walkable else DungeonFloor.TERRAIN_WALL


# Pipeline step 3 (DECISIONS LV9, LV33): floor [param floor_index]'s default biome. A floor with a band draws its own
# among the biomes covering the band, on its generation:<f> stream [param generation] (right after the layout); without
# a band, one pick on step 3's stream ([method _biome_stream]). Null without a fitting entry.
static func _default_biome(run: RunSession, floor_index: int, generation: SeededRng) -> BiomeDef:
	var floor_band := run.band(floor_index)
	var candidates := BiomeEntry.fitting(run.config.biomes, floor_index + 1)
	var biome_rng := _biome_stream(run, floor_index)
	if floor_band != FloorBands.NONE:
		candidates = FloorBands.covering(candidates, floor_band)
		biome_rng = generation
	var entry := Weighted.pick_entry(biome_rng, candidates) as BiomeEntry
	return entry.biome if entry != null else null


# Pipeline step 3's stream: "biome".
static func _biome_stream(run: RunSession, _floor_index: int) -> SeededRng:
	return run.seeds.stream(SeedService.BIOME)


# Pipeline step 4: the per-room biome overrides. Addition (DECISIONS LV9): on a floor of [param floor_band] the
# candidates are those covering it (FloorBands.covering), so a room never holds a table with no kind of its band.
static func _stamp_room_biomes(dfloor: DungeonFloor, config: DungeonRunConfig, seeds: SeedService,
		floor_band: Vector2i = FloorBands.NONE) -> void:
	# DECISIONS CU30: the entries that fit the floor; each room has its own stream, so leaving out the rooms of a
	# floor no entry fits moves no other draw.
	var candidates := BiomeEntry.fitting(config.room_biomes, dfloor.index + 1)
	if floor_band != FloorBands.NONE:
		candidates = FloorBands.covering(candidates, floor_band, false)
	if config.room_biome_chance <= 0.0 or candidates.is_empty() or dfloor.rooms.size() <= 1:
		return
	var biome_index := dfloor.biome_index
	for i in range(1, dfloor.rooms.size()):
		var rng := seeds.room_biome_stream(dfloor.index, i)
		if not rng.chance(config.room_biome_chance):
			continue
		var entry := Weighted.pick_entry(rng, candidates) as BiomeEntry
		if entry == null or entry.biome == null:
			continue
		var slot := dfloor.biomes.find(entry.biome)
		if slot < 0:
			slot = dfloor.biomes.size()
			dfloor.biomes.append(entry.biome)
		var room := dfloor.rooms[i]
		for y in range(room.position.y - 1, room.end.y + 1):
			for x in range(room.position.x - 1, room.end.x + 1):
				var index := dfloor.cell_index(Vector2i(x, y))
				if index >= 0:
					biome_index[index] = slot
	dfloor.biome_index = biome_index


# Steps from [param origin] to every cell (-1 = unreachable): a breadth-first walk in Dir8.ALL8 order over walkable
# terrain, without cutting corners. Entities are ignored (the floor is still empty).
static func _walk_steps(dfloor: DungeonFloor, origin: Vector2i) -> PackedInt32Array:
	var steps := PackedInt32Array()
	steps.resize(dfloor.width * dfloor.height)
	steps.fill(-1)
	var start := dfloor.cell_index(origin)
	if start < 0 or not dfloor.is_walkable(origin):
		return steps
	steps[start] = 0
	var queue: Array[Vector2i] = [origin]
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		var next_steps := steps[dfloor.cell_index(cell)] + 1
		for d: Vector2i in Dir8.ALL8:
			var next := cell + d
			var index := dfloor.cell_index(next)
			if index < 0 or steps[index] >= 0 or not dfloor.is_walkable(next) or not dfloor.corner_ok(cell, next):
				continue
			steps[index] = next_steps
			queue.append(next)
	return steps


# The steps of [param c] in [param steps] (-1 when out of bounds or unreachable).
static func _steps_at(dfloor: DungeonFloor, steps: PackedInt32Array, c: Vector2i) -> int:
	var index := dfloor.cell_index(c)
	return steps[index] if index >= 0 else -1


# DECISIONS AT25: every living hostile combatant on [param dfloor] that is not a summon (the populate step's enemies)
# gets [param hp_percent] more Max Health (a percent-add modifier), refilled.
static func _scale_enemies(dfloor: DungeonFloor, hp_percent: int) -> void:
	if hp_percent <= 0:
		return
	for e: Entity in dfloor.occupancy.entities():
		if e != null and e.stats != null and e.is_alive() and not e.is_summon \
				and e.faction == Enums.Faction.MONSTER:
			if e.stats.hp.max_stat != null:
				e.stats.hp.max_stat.add_modifier(StatModifier.new(hp_percent / 100.0, Enums.StatModType.PERCENT_ADD,
						null))
				e.stats.hp.refill()
