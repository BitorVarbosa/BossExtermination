class_name ChampionRoll
extends RefCounted
## Rolls and places a floor's champion room (DECISIONS CH3 to CH7, CH9, CH13, CH15; ARCHITECTURE §33.4). FloorBuilder
## calls it last, after the encounter, with the floor's fresh champion:<f> stream, so every other stream keeps its
## draws and every other entity its id and cell. The room's interior and door cell stay rock (CH6): only the door prop
## is spawned, on its wall cell. Never instantiated.
##
## Draws on champion:<f>, in this exact order (pinned by tests/test_champions_core.gd):
## 1. [code]chance(rules.chance)[/code]: one draw; a miss ends the roll.
## 2. The site: the first of rules.room_sizes with a site ([method sites], no draw), then one [code]next_int[/code]
##    over its sites (none at every size: no room).
## 3. The champion: one [code]Weighted.pick_entry[/code] over [method pool] (empty: no room); on a floor with a band
##    (step 2, DECISIONS LV14) over [method pool_at] its band's top + LevelRules.champion_offset, the room's level.
## 4. The powers: for each power the floor gives (ChampionRules.power_count), one [code]Weighted.pick_entry[/code] over
##    the powers not drawn yet.
## 5. The hoard: [code]RarityPick.pick[/code] over [method reward_pool] (the floor's chest pool's gear and the hoard's
##    legendaries, CU60) with the reward weights, then its properties ([code]ItemForge.roll_stacks[/code]). The gold
##    is fixed.
## 6. Addition (DECISIONS CU10, CU66): the named form: one [code]next_int[/code] over ChampionRules.named_for the
##    champion's family, when it has any (a family without forms draws nothing).
## A next_int over a range of one value draws nothing (SeededRng), so the order above is the whole contract.


## The floor's champion room drawn from [param rng] (champion:<f>) with [param table] (the floor's default spawn
## table), or null (the chance missed, no site, no champion, or the run has no champion rules). Places nothing:
## [method place] spawns its door.
static func roll(run: RunSession, dfloor: DungeonFloor, rng: SeededRng, table: SpawnTable) -> ChampionRoom:
	var rules := rules_of(run)
	if rules == null or dfloor == null or rng == null:
		return null
	if not rng.chance(rules.chance):
		return null
	var reach := reach_of(dfloor)
	var site := {}
	for size: Vector2i in rules.room_sizes:
		var found := sites(dfloor, size, reach)
		if not found.is_empty():
			site = found[rng.next_int(0, found.size())]
			break
	if site.is_empty():
		return null
	# DECISIONS LV14 (step 2): on a floor with a band the champion's level is its top + champion_offset, and the pool
	# reads levels (pool_at); without a band, CH7's threat pool as before.
	var champion_level := level_for(run, dfloor.index)
	var candidates := pool_at(table, champion_level) if champion_level > 0 else pool(table, dfloor.index, rules)
	var entry := Weighted.pick_entry(rng, candidates) as SpawnEntry
	if entry == null or entry.template == null:
		return null
	var room := ChampionRoom.new()
	room.level = champion_level
	room.floor_index = dfloor.index
	room.interior = site["interior"]
	room.door = site["door"]
	room.outside = site["outside"]
	room.template = entry.template
	room.powers = draw_powers(rng, rules, rules.power_count(dfloor.index))
	var item := RarityPick.pick(rng, reward_pool(run, dfloor), rules.reward_weights)
	if item != null:
		var stacks: Array[ItemStack] = [ItemStack.new(item, 1)]
		ItemForge.roll_stacks(stacks, rng, Spawner.smith_rules(run))
		# Milestone 22 step 4 (DECISIONS LV20, CH13 as amended): the hoard drops at the champion's level's quality,
		# drawn on the floor's quality:<f> (nothing without a band: the champion's level is then 0).
		if champion_level > 0:
			var gear := Spawner.smith_rules(run).gear if Spawner.smith_rules(run) != null else null
			Spawner.roll_quality(run, dfloor, stacks, ItemQuality.for_level(champion_level, gear))
		room.hoard = stacks[0]
	room.gold = rules.gold_at(champion_level, MonsterLevels.rules_of(run.game)) if champion_level > 0 \
			else rules.gold_for(dfloor.index)
	var forms := rules.named_for(room.template.kind.family if room.template.kind != null else &"")
	if not forms.is_empty():
		room.named = forms[rng.next_int(0, forms.size())]
	return room


## Addition (milestone 22 step 3, DECISIONS LV15; ARCHITECTURE §41.1: the powers shared with M42's bosses): [param
## count] powers drawn on [param rng] from [param rules]' powers, never the same twice (CH9): one
## [code]Weighted.pick_entry[/code] each over the powers not drawn yet, in draw order (step 4 of the class description);
## fewer when none is left.
static func draw_powers(rng: SeededRng, rules: ChampionRules, count: int) -> Array[ChampionPowerDef]:
	var out: Array[ChampionPowerDef] = []
	if rng == null or rules == null:
		return out
	var left: Array[ChampionPowerDef] = []
	for power: ChampionPowerDef in rules.powers:
		if power != null:
			left.append(power)
	for _i in count:
		var power := Weighted.pick_entry(rng, left) as ChampionPowerDef
		if power == null:
			break
		out.append(power)
		left.erase(power)
	return out


## Spawns [param room]'s door prop on its wall cell of [param dfloor] through run.factory, sets Entity.champion,
## ChampionRoom.door_id and DungeonFloor.champion, and returns the door (null without a template or a factory).
static func place(run: RunSession, dfloor: DungeonFloor, room: ChampionRoom) -> Entity:
	var rules := rules_of(run)
	if run == null or run.factory == null or dfloor == null or room == null or rules == null \
			or rules.door_template == null:
		return null
	var door := run.factory.spawn(rules.door_template, room.door, {"dfloor": dfloor})
	if door == null:
		return null
	door.champion = room
	room.door_id = door.id
	dfloor.champion = room
	return door


## Addition (DECISIONS CU15, CU60): the gear a champion's hoard draws from: the floor's chest pool's gear
## (EncounterRoll.altar_pool, which holds no Legendary), then the Legendary gear of the run's hoard chest
## (DungeonRunConfig.hoard_template), each in its pool's order, so the reward weights' Legendary share has candidates.
static func reward_pool(run: RunSession, dfloor: DungeonFloor) -> Array[ItemDef]:
	var out := EncounterRoll.altar_pool(dfloor)
	var hoard: EntityTemplate = run.config.hoard_template if run != null and run.config != null else null
	if hoard == null:
		return out
	for def: ItemDef in hoard.loot_pool:
		if def != null and def.rarity == Enums.Rarity.LEGENDARY and SmithRules.is_gear(def) and not out.has(def):
			out.append(def)
	return out


## The run's champion rules (GameConfig.champions), or null without them, in a bout or without a run.
static func rules_of(run: RunSession) -> ChampionRules:
	if run == null or run.game == null or run.is_bout():
		return null
	return run.game.champions


## The sites of [param size] on [param dfloor] (CH5), in their order: [code]{interior: Rect2i, door: Vector2i,
## outside: Vector2i}[/code]. [param reach] is [method reach_of]'s answer (computed when empty).
static func sites(dfloor: DungeonFloor, size: Vector2i, reach: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if dfloor == null or size.x < 1 or size.y < 1:
		return out
	if reach.is_empty():
		reach = reach_of(dfloor)
	for y in range(1, dfloor.height - size.y):
		for x in range(1, dfloor.width - size.x):
			var interior := Rect2i(x, y, size.x, size.y)
			if not _all_rock(dfloor, interior.grow(1)):
				continue
			for yy in range(y - 1, y + size.y + 1):
				for xx in range(x - 1, x + size.x + 1):
					var door := Vector2i(xx, yy)
					var out_dir := _outward(interior, door)
					if out_dir == Vector2i.ZERO:
						continue
					var outside := door + out_dir
					if _outside_ok(dfloor, outside, reach):
						out.append({"interior": interior, "door": door, "outside": outside})
	return out


## The cells reachable from [param dfloor]'s spawn walking 8-way over walkable terrain without cutting corners and
## without crossing a fixed prop (a blocking entity that never moves), as a set.
static func reach_of(dfloor: DungeonFloor) -> Dictionary:
	var seen := {}
	if dfloor == null or not dfloor.is_walkable(dfloor.spawn):
		return seen
	seen[dfloor.spawn] = true
	var queue: Array[Vector2i] = [dfloor.spawn]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			if seen.has(n) or not dfloor.is_walkable(n) or not dfloor.corner_ok(c, n) or _fixed_prop(dfloor, n):
				continue
			seen[n] = true
			queue.append(n)
	return seen


## The champion pool of [param table] on floor index [param floor_index] (CH7), in the table's order: its enemies
## that can move with a threat up to the floor's cap; when none, the movers with the lowest threat; empty without
## movers.
static func pool(table: SpawnTable, floor_index: int, rules: ChampionRules) -> Array[SpawnEntry]:
	var out: Array[SpawnEntry] = []
	if table == null or rules == null:
		return out
	var cap := rules.threat_cap(floor_index)
	var lowest := 1 << 30
	for entry: SpawnEntry in table.enemies:
		if not _mover(entry):
			continue
		lowest = mini(lowest, entry.template.threat)
		if entry.template.threat <= cap:
			out.append(entry)
	if not out.is_empty():
		return out
	for entry: SpawnEntry in table.enemies:
		if _mover(entry) and entry.template.threat == lowest:
			out.append(entry)
	return out


## Addition (step 2, DECISIONS LV14): the level of floor index [param floor_index]'s champion in [param run]: its
## band's top + LevelRules.champion_offset (floor 1's 17, floor 3's 33, floor 6's 53); 0 without a band or level rules.
static func level_for(run: RunSession, floor_index: int) -> int:
	var levels := MonsterLevels.rules_of(run.game) if run != null else null
	var band := run.band(floor_index) if levels != null else FloorBands.NONE
	if band == FloorBands.NONE:
		return 0
	return band.y + levels.champion_offset


## Addition (step 2, DECISIONS LV14, CH7 as amended): the champion pool of [param table] for a level-[param level]
## champion, in the table's order: its movers whose level range holds that level; when none, the movers whose range
## ends highest below it (raised to it, as LV26 raises kinds past their range); when every mover's range starts above
## it, those whose range starts lowest. Empty without movers.
static func pool_at(table: SpawnTable, level: int) -> Array[SpawnEntry]:
	var out: Array[SpawnEntry] = []
	if table == null:
		return out
	var below := 0
	var lowest := 1 << 30
	for entry: SpawnEntry in table.enemies:
		if not _mover(entry) or entry.template.level_max <= 0:
			continue
		if entry.template.level_min <= level and entry.template.level_max >= level:
			out.append(entry)
		elif entry.template.level_max < level:
			below = maxi(below, entry.template.level_max)
		else:
			lowest = mini(lowest, entry.template.level_min)
	if not out.is_empty():
		return out
	for entry: SpawnEntry in table.enemies:
		if not _mover(entry) or entry.template.level_max <= 0:
			continue
		if (below > 0 and entry.template.level_max == below) or (below == 0 and entry.template.level_min == lowest):
			out.append(entry)
	return out


# True for a spawn entry whose enemy moves on its own and fights (a stat block and a behaviour that is no stationary
# turret's: the Oklob Plant never leaves its cell, so it could never hunt, CH12).
static func _mover(entry: SpawnEntry) -> bool:
	return entry != null and entry.template != null and entry.template.can_move and entry.template.stat_block != null \
			and entry.template.behavior != null and not (entry.template.behavior is SentryBehavior)


# True when every cell of [param rect] is in bounds and wall terrain.
static func _all_rock(dfloor: DungeonFloor, rect: Rect2i) -> bool:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			if not dfloor.in_bounds(c) or dfloor.is_walkable(c):
				return false
	return true


# The step from the door cell [param c] away from [param interior] when c lies on a side of its ring (never a corner),
# else Vector2i.ZERO.
static func _outward(interior: Rect2i, c: Vector2i) -> Vector2i:
	var inside_x := c.x >= interior.position.x and c.x < interior.end.x
	var inside_y := c.y >= interior.position.y and c.y < interior.end.y
	if inside_x and c.y == interior.position.y - 1:
		return Vector2i(0, -1)
	if inside_x and c.y == interior.end.y:
		return Vector2i(0, 1)
	if inside_y and c.x == interior.position.x - 1:
		return Vector2i(-1, 0)
	if inside_y and c.x == interior.end.x:
		return Vector2i(1, 0)
	return Vector2i.ZERO


# CH5's test of a door's outside cell.
static func _outside_ok(dfloor: DungeonFloor, c: Vector2i, reach: Dictionary) -> bool:
	if not dfloor.is_walkable(c) or not reach.has(c) or Spawner.is_reserved(dfloor, c):
		return false
	return not _fixed_prop(dfloor, c) and dfloor.occupancy.feature_at(c) == null


# True when [param c] holds a blocking entity that never moves (a chest, a pillar, the stash, an encounter's prop).
static func _fixed_prop(dfloor: DungeonFloor, c: Vector2i) -> bool:
	var blocker := dfloor.occupancy.blocker_at(c)
	return blocker != null and not blocker.can_move
