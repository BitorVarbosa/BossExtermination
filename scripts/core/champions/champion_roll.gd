class_name ChampionRoll
extends RefCounted
## A champion's draws (DECISIONS CH7, CH9, CH13; ARCHITECTURE §33.4): its powers (which M42's bosses draw too), its
## pool and level, its hoard's pool, and the run's champion rules. BE phase A2 removed DD's champion room roll (the
## chance, the sites, the door's placement on the floor's champion:<f> stream). Never instantiated.


## Addition (milestone 22 step 3, DECISIONS LV15; ARCHITECTURE §41.1: the powers shared with M42's bosses): [param
## count] powers drawn on [param rng] from [param rules]' powers, never the same twice (CH9): one
## [code]Weighted.pick_entry[/code] each over the powers not drawn yet, in draw order;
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


## Addition (DECISIONS CU15, CU60): the gear a champion's hoard draws from: the floor's chest pool's gear
## ([method chest_gear], which holds no Legendary), then the Legendary gear of the run's hoard chest
## (DungeonRunConfig.hoard_template), each in its pool's order, so the reward weights' Legendary share has candidates.
static func reward_pool(run: RunSession, dfloor: DungeonFloor) -> Array[ItemDef]:
	var out := chest_gear(dfloor)
	var hoard: EntityTemplate = run.config.hoard_template if run != null and run.config != null else null
	if hoard == null:
		return out
	for def: ItemDef in hoard.loot_pool:
		if def != null and def.rarity == Enums.Rarity.LEGENDARY and SmithRules.is_gear(def) and not out.has(def):
			out.append(def)
	return out


## The gear (SmithRules.is_gear) of [param dfloor]'s default biome's chest pool, in pool order (DD's blood altar's pool,
## EncounterRoll.altar_pool; moved here in BE phase A3 when the altar went).
static func chest_gear(dfloor: DungeonFloor) -> Array[ItemDef]:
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


## The run's champion rules (GameConfig.champions), or null without them or without a run.
static func rules_of(run: RunSession) -> ChampionRules:
	if run == null or run.game == null:
		return null
	return run.game.champions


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
