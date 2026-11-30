class_name ReferenceHero
extends RefCounted
## The on-level reference hero every monster budget is set against (DECISIONS LV2; ARCHITECTURE §41.4, M42): a hero of
## a level with half its points in Strength (its main attribute) and a third in Vitality, wearing Uncommon gear of its
## level, without a class. Its hit and its health come from the player's block (Max Health, Attack and the attributes'
## base), the derivations and the Strength percent of GameRules, the points a level of the progression, and the
## reference gear of LevelRules (GearRules from step 4). Pure: reads the content, never changes it; cheap enough to
## compute at each spawn, so nothing is cached (a test may change its small config between two reads).
##
## As built (step 1): its points at level L are the progression's points a level × L (the class's five creation points
## stand in for the first level's two), and its gear is of its own level (Attack 2 + L), so the budget grows level by
## level; with the shipped content the hit and the health are LV2's table within 2 %: 19 and 81 at level 1, 39 and 150
## at 10, 109 and 302 at 30, 278 and 530 at 60.

## The player block's values when the content has none (a test's small config): today's player block.
const FALLBACK_MAX_HEALTH := 30.0
const FALLBACK_ATTACK := 4.0
const FALLBACK_ATTRIBUTE := 5.0
## Today's derivations (GameRules.derivations): Strength 1 Max Health a point, Vitality 3.
const FALLBACK_STR_HEALTH := 1.0
const FALLBACK_VIT_HEALTH := 3.0
## Today's Strength percent (GameRules.str_pct) and points a level (ProgressionConfig.skill_points_per_level).
const FALLBACK_STR_PCT := 0.04
const FALLBACK_POINTS := 2


## The reference hero's basic hit at [param level] (LV2): (the reference skill's base + its block's Attack + its
## weapon's Attack) × (1 + Strength × the Strength percent), before any crit or the victim's Armour.
static func hit(level: int, game: GameConfig, rules: LevelRules) -> float:
	if rules == null:
		return 0.0
	var lv := maxi(1, level)
	var weapon := (rules.ref_attack_base + rules.ref_attack_per_level * lv) * rules.ref_gear_factor
	var base := rules.ref_skill_base + _block_value(game, _role(game, &"attack"), FALLBACK_ATTACK) + weapon
	return base * (1.0 + _str_pct(game) * main_attribute(lv, game, rules))


## The reference hero's Max Health at [param level] (LV2): its block's Max Health, what its Strength and Vitality
## derive, and its armour's Max Health.
static func health(level: int, game: GameConfig, rules: LevelRules) -> float:
	if rules == null:
		return 0.0
	var lv := maxi(1, level)
	var total := _block_value(game, _role(game, &"max_health"), FALLBACK_MAX_HEALTH)
	total += main_attribute(lv, game, rules) * _derived_health(game, &"strength", FALLBACK_STR_HEALTH)
	total += vitality(lv, game, rules) * _derived_health(game, &"vitality", FALLBACK_VIT_HEALTH)
	total += (rules.ref_health_base + rules.ref_health_per_level * lv) * rules.ref_gear_factor
	return total


## The reference hero's points at [param level]: the progression's points a level × the level (class doc).
static func points(level: int, game: GameConfig) -> float:
	var per_level := FALLBACK_POINTS
	if game != null and game.progression != null:
		per_level = game.progression.skill_points_per_level
	return float(maxi(0, per_level) * maxi(1, level))


## The reference hero's Strength at [param level]: its block's + [member LevelRules.ref_main_share] of its points.
static func main_attribute(level: int, game: GameConfig, rules: LevelRules) -> float:
	var share := rules.ref_main_share if rules != null else 0.5
	return _block_value(game, _role(game, &"strength"), FALLBACK_ATTRIBUTE) + share * points(level, game)


## The reference hero's Vitality at [param level]: its block's + [member LevelRules.ref_vitality_share] of its points.
static func vitality(level: int, game: GameConfig, rules: LevelRules) -> float:
	var share := rules.ref_vitality_share if rules != null else 1.0 / 3.0
	return _block_value(game, _role(game, &"vitality"), FALLBACK_ATTRIBUTE) + share * points(level, game)


# The StatDef of [param role] in [param game] (null without one).
static func _role(game: GameConfig, role: StringName) -> StatDef:
	if game == null:
		return null
	match role:
		&"max_health":
			return game.stat_max_health
		&"attack":
			return game.stat_attack
		&"strength":
			return game.stat_strength
		&"vitality":
			return game.stat_vitality
	return null


# The player block's base value of [param def] (the loadout's base stats, else its template's block), else
# [param fallback] (no content, no block or no entry).
static func _block_value(game: GameConfig, def: StatDef, fallback: float) -> float:
	var block := _player_block(game)
	if block == null or def == null:
		return fallback
	for entry: StatEntry in block.stats:
		if entry != null and entry.stat == def:
			return entry.value
	return fallback


static func _player_block(game: GameConfig) -> StatBlockDef:
	if game == null or game.loadout == null:
		return null
	if game.loadout.base_stats != null:
		return game.loadout.base_stats
	if game.loadout.player_template != null:
		return game.loadout.player_template.stat_block
	return null


# The Max Health one point of the attribute of [param role] derives (GameRules.derivations), else [param fallback]
# (no rules); 0 when the rules derive none.
static func _derived_health(game: GameConfig, role: StringName, fallback: float) -> float:
	if game == null or game.rules == null:
		return fallback
	var source := _role(game, role)
	var total := 0.0
	for rule: StatDerivation in game.rules.derivations:
		if rule != null and rule.source == source and rule.target == game.stat_max_health:
			total += rule.per_point
	return total


static func _str_pct(game: GameConfig) -> float:
	if game == null or game.rules == null:
		return FALLBACK_STR_PCT
	return game.rules.str_pct
