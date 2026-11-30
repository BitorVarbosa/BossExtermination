class_name MonsterLevels
extends RefCounted
## A spawned monster's level and rank (DECISIONS LV1, LV2, LV5; ARCHITECTURE §41.4, M42): which level and rank it
## takes, its Max Health from the budget times its kind's shape and its rank, its damage factor, and the kill's XP
## and gold it gives. EntityFactory calls [method on_spawn] for every template with a level range; the definitions are
## never touched (the numbers live on the Entity, its stats and a passive granted to it). Never instantiated.
##
## As built (step 1, DECISIONS LV1's note): until step 2's bands, a spawned monster takes its kind's lowest level
## ([member EntityTemplate.level_min]) and its kind's rank, with no draw (no stream moves); a summoned one takes its
## summoner's level and the minion rank; an explicit level or rank (the spawn's [code]level[/code] and
## [code]rank[/code] options, step 2 on) wins over both.

## The grant token of the level's damage factor (DamageFactorPassive, in the WILL_DEAL_DAMAGE MODIFY band as a
## champion's, CH8), apart from the template's passives (EntityFactory.TEMPLATE_TOKEN) and the champions' powers
## (Champions.POWER_TOKEN).
const LEVEL_TOKEN := -15000
## The level's passive id (never content: one is made for each monster, as a champion's factor).
const PASSIVE_ID := &"passive.level"


## The rules of [param game] (GameConfig.levels), or null (a test's small config: no levels).
static func rules_of(game: GameConfig) -> LevelRules:
	return game.levels if game != null else null


## The level a spawn of [param template] takes (class doc): [param opts]' [code]level[/code] when above 0, else the
## level of its summoner [param summoner] (a summon), else the template's lowest level; 0 for a template without a
## range.
static func spawn_level(template: EntityTemplate, opts: Dictionary, summoner: Entity) -> int:
	var explicit: int = opts.get("level", 0)
	if explicit > 0:
		return explicit
	if template == null or template.level_max <= 0:
		return 0
	if summoner != null and summoner.level > 0:
		return summoner.level
	return maxi(1, template.level_min)


## The rank a spawn of [param template] takes (class doc): [param opts]' [code]rank[/code] when given, else MINION for
## a summon ([param is_summon]), else the template's.
static func spawn_rank(template: EntityTemplate, opts: Dictionary, is_summon: bool) -> int:
	var explicit: int = opts.get("rank", -1)
	if explicit >= 0:
		return explicit
	if is_summon:
		return Enums.Rank.MINION
	return template.rank if template != null else Enums.Rank.STANDARD


## EntityFactory's step for a new entity [param e] built from [param template] with [param opts] in [param run]: a
## combatant whose template has a level range takes its level and rank ([method spawn_level], [method spawn_rank]) and
## [method apply]; nothing without the run's level rules, a range or stats.
static func on_spawn(e: Entity, template: EntityTemplate, opts: Dictionary, run: RunSession) -> void:
	if e == null or template == null or template.level_max <= 0 or e.stats == null or run == null:
		return
	if rules_of(run.game) == null:
		return
	var summoner: Entity = null
	if e.summoner_id != 0 and run.registry != null:
		summoner = run.registry.find_any(e.summoner_id)
	apply(e, spawn_level(template, opts, summoner), spawn_rank(template, opts, e.is_summon), run.game)


## Makes [param e] a level-[param level] monster of [param rank] (LV1, LV2): [member Entity.level] and
## [member Entity.rank] set, the base of its Max Health the budget × its kind's shape × the rank's factor
## ([method Levels.health_for]) with its HP filled, and a DamageFactorPassive for the level's damage
## ([method Levels.damage_factor_for]) granted under [constant LEVEL_TOKEN]. Applied once, at the spawn: a champion's,
## a power's or the Abyss's percent then lands on top. Without rules, stats or a level only the level and rank are set.
static func apply(e: Entity, level: int, rank: int, game: GameConfig) -> void:
	if e == null:
		return
	e.level = maxi(0, level)
	e.rank = rank
	var rules := rules_of(game)
	if rules == null or e.stats == null or level <= 0:
		return
	var pool := e.stats.hp.max_stat if e.stats.hp != null else null
	if pool != null:
		pool.base_value = float(Levels.health_for(level, rank, health_shape(e.template, rules), rules, game))
		e.stats.hp.refill()
	if e.passives != null:
		var factor := DamageFactorPassive.new()
		factor.id = PASSIVE_ID
		factor.display_name = Levels.level_text(level)
		factor.percent = roundi(Levels.damage_factor_for(level, rank, tier_hit(e.template, rules), rules, game) * 100.0)
		e.passives.grant(factor, LEVEL_TOKEN)


## The Max Health a spawn of [param template] takes at [param level] with its own rank (LV1, LV2), for the pages that
## show a kind rather than a monster (the bestiary); its block's Max Health without rules, a range or a level.
static func health_at(template: EntityTemplate, level: int, game: GameConfig) -> int:
	var rules := rules_of(game)
	if template == null or rules == null or template.level_max <= 0 or level <= 0:
		return roundi(_block_health(template))
	return Levels.health_for(level, template.rank, health_shape(template, rules), rules, game)


## The damage factor a spawn of [param template] carries at [param level] with its own rank, as its passive grants it
## (a whole percent); 1 without rules, a range or a level.
static func damage_factor_at(template: EntityTemplate, level: int, game: GameConfig) -> float:
	var rules := rules_of(game)
	if template == null or rules == null or template.level_max <= 0 or level <= 0:
		return 1.0
	return roundi(Levels.damage_factor_for(level, template.rank, tier_hit(template, rules), rules, game) * 100.0) \
			/ 100.0


## The health shape of [param template] (LV1): its block's Max Health over its tier's average
## ([member LevelRules.tier_health]); 1 for a template without a block, a tier or an average.
static func health_shape(template: EntityTemplate, rules: LevelRules) -> float:
	var average := _tier_value(template, rules.tier_health if rules != null else PackedFloat64Array())
	if average <= 0.0 or template == null or template.stat_block == null:
		return 1.0
	var own := _block_health(template)
	return own / average if own > 0.0 else 1.0


## The average basic hit of [param template]'s tier ([member LevelRules.tier_hit]), the level's damage factor's
## divisor; 0 for a template without a tier or an average.
static func tier_hit(template: EntityTemplate, rules: LevelRules) -> float:
	return _tier_value(template, rules.tier_hit if rules != null else PackedFloat64Array())


## The tier of [param template] (1 to 6): its kind's, else its XP's (EntityKindDef.tier_for_xp); 0 for none.
static func tier_of(template: EntityTemplate) -> int:
	if template == null:
		return 0
	if template.kind != null and template.kind.tier > 0:
		return template.kind.tier
	return EntityKindDef.tier_for_xp(template.xp_reward)


## The party's level for a kill's XP (LV5, read as LV11 does): the highest level of the run's hero and its living
## guild members (the pet is left out: it never outranks its party's reason to be there); 0 without a hero.
static func party_level(run: RunSession) -> int:
	if run == null:
		return 0
	var best := 0
	if run.player != null:
		best = run.player.level
		if best <= 0 and run.profile != null:
			best = run.profile.level
	if run.party != null:
		for member: Entity in run.party.living():
			if member != null and not member.is_pet():
				best = maxi(best, member.level)
	return best


## The base XP the kill of [param victim] gives in [param run] (LV5): by its level and rank against the party's level
## ([method Levels.kill_xp]); the template's own XP for a victim without a level or a run without level rules.
static func kill_xp_of(run: RunSession, victim: Entity) -> int:
	if victim == null or victim.template == null:
		return 0
	var rules := rules_of(run.game) if run != null else null
	if rules == null or victim.level <= 0:
		return victim.template.xp_reward
	return Levels.kill_xp(victim.level, victim.rank, party_level(run), rules)


## The gold [param victim] drops in [param run] (LV5): by its level and rank ([method Levels.gold_for]) when its
## template drops gold at all; the template's own count for a victim without a level or a run without level rules.
static func gold_of(run: RunSession, victim: Entity) -> int:
	if victim == null or victim.template == null:
		return 0
	var template := victim.template
	if template.drop_item == null or template.drop_count <= 0:
		return 0
	var rules := rules_of(run.game) if run != null else null
	if rules == null or victim.level <= 0:
		return template.drop_count
	return Levels.gold_for(victim.level, victim.rank, rules)


## The level-gap tone of a level-[param level] entity against the hero of [param run] (LV6; UI_DESIGN 34.1: the gap
## is the shown level − the hero's level): an Enums.GapTone, EVEN without rules, a hero level or a level.
static func tone_for(run: RunSession, level: int) -> int:
	var rules := rules_of(run.game) if run != null else null
	var hero := hero_level(run)
	if rules == null or hero <= 0 or level <= 0:
		return Enums.GapTone.EVEN
	return Levels.tone(level - hero, rules)


## The hero's level in [param run]: its entity's, else its profile's; 0 without either.
static func hero_level(run: RunSession) -> int:
	if run == null:
		return 0
	if run.player != null and run.player.level > 0:
		return run.player.level
	return run.profile.level if run.profile != null else 0


# The Max Health of [param template]'s stat block (0 without one).
static func _block_health(template: EntityTemplate) -> float:
	if template == null or template.stat_block == null:
		return 0.0
	for entry: StatEntry in template.stat_block.stats:
		if entry != null and entry.stat != null and entry.stat == template.stat_block.max_health_stat:
			return entry.value
	return 0.0


static func _tier_value(template: EntityTemplate, values: PackedFloat64Array) -> float:
	var tier := tier_of(template)
	if tier <= 0 or values.is_empty():
		return 0.0
	return values[clampi(tier - 1, 0, values.size() - 1)]
