class_name Champions
extends RefCounted
## A champion and what follows (DECISIONS CH8, CH9, CH13, CH18, CH23; ARCHITECTURE §33.4): its spawn with its strength
## and powers, its numbers, its XP and its hoard. BE phase A2 removed DD's champion rooms and their runed doors (why a
## door cannot be opened, the opening, which door [e] means, the window's data, the first-sight line, the run
## result's lines). Never instantiated.

## The hoard (CH13): the champion's name with its article, capitalised ("The Ogre Champion").
const HOARD_LINE := "%s drops its hoard."
## The first grant token of a champion's passives: its damage factor, then each power's token below it (negative, so
## never an item's token).
const POWER_TOKEN := -14000


## The rules of [param run] (ChampionRoll.rules_of).
static func rules_of(run: RunSession) -> ChampionRules:
	return ChampionRoll.rules_of(run)


## Spawns [param room]'s champion on its centre of [param dfloor] (CH8, CH9, CH23): its health ×hp_percent, its
## damage factor, each power's passive and condition; sets Entity.champion and
## ChampionRoom.champion_id. Null without rules, a template or a factory.
static func make_champion(run: RunSession, dfloor: DungeonFloor, room: ChampionRoom) -> Entity:
	var rules := rules_of(run)
	if rules == null or room == null or room.template == null or run.factory == null:
		return null
	var opts := {"dfloor": dfloor}
	# DECISIONS LV14 (step 2): the champion spawns at its room's level (its band's top + 12), its kind's rank.
	if room.level > 0:
		opts["level"] = room.level
	var e := run.factory.spawn(room.template, room.centre(), opts)
	if e == null:
		return null
	e.champion = room
	room.champion_id = e.id
	if e.stats != null and e.stats.hp.max_stat != null and rules.hp_percent != 100:
		e.stats.hp.max_stat.add_modifier(StatModifier.new((rules.hp_percent - 100) / 100.0,
				Enums.StatModType.PERCENT_ADD, null))
		e.stats.hp.refill()
	if e.passives != null:
		var factor := DamageFactorPassive.new()
		factor.id = &"passive.champion"
		factor.display_name = "Champion"
		factor.percent = rules.damage_percent
		e.passives.grant(factor, POWER_TOKEN)
	grant_powers(e, room.powers, room.floor_index, rules, POWER_TOKEN - 1)
	return e


## Addition (milestone 22 step 3, DECISIONS LV15; ARCHITECTURE §41.1: the powers shared with M42's bosses): gives
## [param e] [param powers] (CH9) as a champion gets them: each power's passive (a copy with floor index [param
## floor_index]'s amount, CH22) under the tokens [param first_token], [param first_token] - 1, ... in order, then each
## power's condition (Stoneskin's), applied by [param e] itself.
static func grant_powers(e: Entity, powers: Array[ChampionPowerDef], floor_index: int, rules: ChampionRules,
		first_token: int) -> void:
	if e == null:
		return
	if e.passives != null:
		for i in powers.size():
			var power := powers[i]
			var passive := power.make_passive(floor_index, rules) if power != null else null
			if passive != null:
				e.passives.grant(passive, first_token - i)
	for power: ChampionPowerDef in powers:
		if power != null and power.condition != null and e.conditions != null:
			e.conditions.apply(power.condition, maxi(1, power.stacks), e.id)


## The champion's max HP as it will spawn (CH18): its kind's base × (1 + the champion's percent
## bonus), rounded. Amended (DECISIONS LV1, LV2): with level rules its base is its level's budget
## (MonsterLevels.apply's Levels.health_for at [method level_of] and its kind's rank and shape).
static func hp_of(run: RunSession, room: ChampionRoom) -> int:
	var rules := rules_of(run)
	if room == null or room.template == null or room.template.stat_block == null:
		return 0
	var block := room.template.stat_block
	var base := 0.0
	for entry: StatEntry in block.stats:
		if entry != null and entry.stat != null and entry.stat == block.max_health_stat:
			base = entry.value
	var levels := MonsterLevels.rules_of(run.game) if run != null else null
	var level := level_of(run, room)
	if levels != null and level > 0:
		base = Levels.health_for(level, room.template.rank, MonsterLevels.health_shape(room.template, levels), levels,
				run.game)
	var bonus := (rules.hp_percent - 100) / 100.0 if rules != null else 0.0
	return roundi(base * (1.0 + bonus))


## The champion's basic hit (CH18): its basic skill's first damage effect's base damage × the champion's factor ×
## each power's factor (Mighty), rounded half up, before the target's armour and the level gap; -1 when its basic skill
## deals no damage. Amended (DECISIONS LV2): with [param run]'s level rules, × its level's damage factor too (the
## passive's whole percent, as MonsterLevels.apply grants it).
static func hit_of(room: ChampionRoom, rules: ChampionRules, run: RunSession = null) -> int:
	if room == null or room.template == null or room.template.basic_skill == null:
		return -1
	var base := -1.0
	for effect: SkillEffect in room.template.basic_skill.effects:
		var deal := effect as DealDamageEffect
		if deal != null:
			base = deal.base_damage
			break
	if base < 0.0:
		return -1
	var factor := (rules.damage_percent if rules != null else 100) / 100.0
	for power: ChampionPowerDef in room.powers:
		var extra := power.passive as DamageFactorPassive if power != null else null
		if extra != null:
			factor *= extra.factor()
	var levels := MonsterLevels.rules_of(run.game) if run != null else null
	var level := level_of(run, room)
	if levels != null and level > 0:
		var own := Levels.damage_factor_for(level, room.template.rank, MonsterLevels.tier_hit(room.template, levels),
				levels, run.game)
		factor *= roundi(own * 100.0) / 100.0
	return floori(base * factor + 0.5)


## Addition (DECISIONS LV1, LV14; ARCHITECTURE §41.4): the level [param room]'s champion spawns at: the room's
## (ChampionRoom.level, its band's top + 12, step 2) or, on a floor without a band, its kind's lowest level
## (MonsterLevels.spawn_level); 0 without a kind with a range or without level rules.
static func level_of(run: RunSession, room: ChampionRoom) -> int:
	if run == null or room == null or room.template == null or MonsterLevels.rules_of(run.game) == null:
		return 0
	if room.level > 0 and room.template.level_max > 0:
		return room.level
	return MonsterLevels.spawn_level(room.template, {}, null)


## The champion's XP (CH8): its base XP × xp_percent ÷ 100, rounded down; any other victim's base XP. Amended
## (DECISIONS LV5; ARCHITECTURE §41.4): the base XP is its level's and rank's against the party
## (MonsterLevels.kill_xp_of), the template's for a victim without a level.
static func xp_of(run: RunSession, victim: Entity) -> int:
	var base := MonsterLevels.kill_xp_of(run, victim)
	if victim == null or not victim.is_champion():
		return base
	var rules := rules_of(run)
	@warning_ignore("integer_division")
	return base * (rules.xp_percent if rules != null else 100) / 100


## The champion [param victim] died (CH13): its room is slain, and its hoard (the item and the gold) drops on its cell
## through ItemPiles.drop with its line.
static func on_slain(run: RunSession, victim: Entity) -> void:
	if run == null or victim == null or not victim.is_champion():
		return
	var room := victim.champion
	room.slain = true
	if run.current_floor == null or run.factory == null:
		return
	var stacks: Array[ItemStack] = []
	if room.hoard != null and room.hoard.def != null:
		stacks.append(ItemStack.new(room.hoard.def, 1))
	if room.gold > 0 and run.game != null and run.game.gold_item != null:
		stacks.append(ItemStack.new(run.game.gold_item, room.gold))
	if stacks.is_empty():
		return
	ItemPiles.drop(run, victim.cell, stacks)
	run.recorder.emit(VisualEvent.log_line(HOARD_LINE % victim.the_name(true), VisualEvent.TONE_LOOT))
