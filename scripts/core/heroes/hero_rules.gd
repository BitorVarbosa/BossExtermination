class_name HeroRules
extends RefCounted
## The race, class and growth lookups (DECISIONS AT17 to AT20; ARCHITECTURE §36.1, M40), shared by the hero's and the
## members' builders, the XP services, the starting kit and the screens that show a hero before it exists (the
## creation preview), so each rule lives in one place. Pure over the content: never mutates a definition. Never
## instantiated.


## The class of [param class_id] in [param game]: [member GameConfig.classes], then [member GameConfig.default_class];
## "" or an unknown id reads as the default class (the Adventurer, AT19), and null comes back only from a config
## without classes (a test's small config).
static func class_of(game: GameConfig, class_id: String) -> HeroClassDef:
	if game == null:
		return null
	var found := find_class(game, class_id)
	return found if found != null else game.default_class


## The class whose id is [param class_id] in [member GameConfig.classes] or [member GameConfig.default_class], or null
## (no fallback).
static func find_class(game: GameConfig, class_id: String) -> HeroClassDef:
	if game == null or class_id.is_empty():
		return null
	for hero_class: HeroClassDef in game.classes:
		if hero_class != null and String(hero_class.id) == class_id:
			return hero_class
	if game.default_class != null and String(game.default_class.id) == class_id:
		return game.default_class
	return null


## The classes offered at creation, in [member GameConfig.classes] order (the Adventurer is never one).
static func offered(game: GameConfig) -> Array[HeroClassDef]:
	var out: Array[HeroClassDef] = []
	if game == null:
		return out
	for hero_class: HeroClassDef in game.classes:
		if hero_class != null and hero_class.offered:
			out.append(hero_class)
	return out


## The first offered class (the creation screen's choice when it opens, and SaveManager.create_profile's when none is
## named), else the default class, else null.
static func first_offered(game: GameConfig) -> HeroClassDef:
	var classes := offered(game)
	if not classes.is_empty():
		return classes[0]
	return game.default_class if game != null else null


## The race of the body [param body_id] (PlayerBuilder.body_for: an unknown id reads as the first body, as its art
## does), or null; a profile or record without a body (an empty id: a test's bare profile) has no race.
static func race_of(game: GameConfig, body_id: String) -> RaceDef:
	if body_id.is_empty():
		return null
	var body := PlayerBuilder.body_for(game, body_id)
	return body.race if body != null else null


## Adds [param race]'s attributes, stats and resistances to the base values of [param stats] (AT17): a stat the block
## lacks is created at 0 first, so an Elf's Evasion or a Dwarf's Armour appears; the derivations follow (AT4).
static func add_race(stats: StatsComponent, race: RaceDef) -> void:
	if stats == null or race == null:
		return
	_add_entries(stats, race.attributes)
	_add_entries(stats, race.stats)
	for entry: ResistanceEntry in race.resistances:
		if entry != null and entry.element != null and not is_zero_approx(entry.value):
			stats.resistance_stat(entry.element).base_value += entry.value


## Adds [param hero_class]'s attribute and stat bonuses and its growth for [param level] ([method growth]) to the base
## values of [param stats] (AT18, AT28): Max Health and Max Mana are the roles of [param game].
static func add_class(stats: StatsComponent, hero_class: HeroClassDef, level: int, game: GameConfig) -> void:
	if stats == null or hero_class == null:
		return
	_add_entries(stats, hero_class.attributes)
	_add_entries(stats, hero_class.stats)
	if game == null:
		return
	_add_base(stats, game.stat_max_health, growth(hero_class.hp_per_level, level))
	_add_base(stats, game.stat_max_mana, growth(hero_class.mp_per_level, level))


## The growth of [param level]: (level - 1) x [param per_level], 0 at level 1 or below.
static func growth(per_level: float, level: int) -> float:
	return per_level * float(maxi(0, level - 1))


## Applies one level of [param hero_class]'s growth to [param hero] (a level gained in a run, Experience): its Max
## Health and Max Mana rise by a level's growth, and the pools gain as much through the rising maximum (DECISIONS
## G10), so the level never leaves a wound larger than it was.
static func apply_level_growth(hero: Entity, hero_class: HeroClassDef, game: GameConfig) -> void:
	if hero == null or hero.stats == null or hero_class == null or game == null:
		return
	_add_base(hero.stats, game.stat_max_health, hero_class.hp_per_level)
	_add_base(hero.stats, game.stat_max_mana, hero_class.mp_per_level)


## [param gained] XP after [param race]'s bonus (AT17: applied after the run's multiplier): gained x (1 + xp_bonus)
## rounded half to even (Num.round_to_int); [param gained] unchanged without a race or a bonus, 0 for nothing.
static func xp_after_race(gained: int, race: RaceDef) -> int:
	if gained <= 0:
		return 0
	if race == null or is_zero_approx(race.xp_bonus):
		return gained
	return maxi(0, Num.round_to_int(float(gained) * (1.0 + race.xp_bonus)))


## The starting items of [param hero_class] (AT18); without a class (a config without classes), the loadout's.
static func kit_items(game: GameConfig, hero_class: HeroClassDef) -> Array[ItemDef]:
	if hero_class != null:
		return hero_class.starting_items
	if game != null and game.loadout != null:
		return game.loadout.starting_items
	var none: Array[ItemDef] = []
	return none


## The starting skills of [param hero_class] (AT18); without a class (a config without classes), the loadout's.
static func kit_skills(game: GameConfig, hero_class: HeroClassDef) -> Array[SkillDef]:
	if hero_class != null:
		return hero_class.starting_skills
	if game != null and game.loadout != null:
		return game.loadout.starting_skills
	var none: Array[SkillDef] = []
	return none


# Adds each entry's value to the base of its stat on [param stats].
static func _add_entries(stats: StatsComponent, entries: Array[StatEntry]) -> void:
	for entry: StatEntry in entries:
		if entry != null:
			_add_base(stats, entry.stat, entry.value)


# Adds [param amount] to the base value of [param def] on [param stats] (nothing for 0 or a missing def).
static func _add_base(stats: StatsComponent, def: StatDef, amount: float) -> void:
	if stats == null or def == null or is_zero_approx(amount):
		return
	var target := stats.stat(def)
	if target != null:
		target.base_value += amount
