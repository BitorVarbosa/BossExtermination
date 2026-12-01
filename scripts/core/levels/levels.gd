class_name Levels
extends RefCounted
## The level rules as pure functions (DECISIONS LV1 to LV6; ARCHITECTURE §41.4, M42): the budget of a monster's health
## and damage at a level and rank against the reference hero (LV2), the level gap's factor on a hit (LV4), the gap's
## tone (LV6), a kill's XP with its falloff and its gold (LV5), and whether a kind's range meets a band (step 2's
## floors). Everything reads LevelRules; nothing draws or keeps state. Never instantiated.


## k at [param level] (LV2): the reference hero's hits a standard monster takes.
static func k(level: int, rules: LevelRules) -> float:
	return LevelRules.curve_at(rules.k_points, float(level)) if rules != null else 1.0


## t at [param level] (LV2): the standard monster's hits the reference hero takes.
static func t(level: int, rules: LevelRules) -> float:
	return LevelRules.curve_at(rules.t_points, float(level)) if rules != null else 1.0


## A standard monster's Max Health at [param level] (LV2): the reference hero's hit × k, before its rank and shape.
static func standard_health(level: int, rules: LevelRules, game: GameConfig) -> float:
	return ReferenceHero.hit(level, game, rules) * k(level, rules)


## A standard monster's hit at [param level] (LV2): the reference hero's health ÷ t, before its rank and shape.
static func standard_hit(level: int, rules: LevelRules, game: GameConfig) -> float:
	var hits := t(level, rules)
	return ReferenceHero.health(level, game, rules) / hits if hits > 0.0 else 0.0


## A monster's Max Health at [param level] and [param rank] (LV1, LV2): the standard health × the rank's factor ×
## [param shape] (its kind's health over its tier's average, MonsterLevels.health_shape), rounded, at least 1.
static func health_for(level: int, rank: int, shape: float, rules: LevelRules, game: GameConfig) -> int:
	if rules == null:
		return 1
	var amount := standard_health(level, rules, game) * LevelRules.factor_of(rules.rank_health, rank) * shape
	return maxi(1, roundi(amount))


## A monster's damage factor at [param level] and [param rank] (LV1, LV2): every hit it deals is its skill's damage ×
## this, so its basic attack lands on the standard hit × the rank's factor when the kind hits as hard as its tier's
## average ([param tier_hit], MonsterLevels.tier_hit), and its other skills keep their share. 1 without rules or with
## no tier average.
static func damage_factor_for(level: int, rank: int, tier_hit: float, rules: LevelRules, game: GameConfig) -> float:
	if rules == null or tier_hit <= 0.0:
		return 1.0
	return standard_hit(level, rules, game) * LevelRules.factor_of(rules.rank_damage, rank) / tier_hit


## The factor of the level gap on a hit by a level-[param attacker_level] side on a level-[param victim_level] one
## (LV4): 1 within [member LevelRules.gap_free] levels; beyond it, [member LevelRules.gap_percent] % a level against a
## higher victim (less) or a lower one (more), at most [member LevelRules.gap_cap] % either way. 1 when either side has
## no level (0: props) or without rules.
static func gap_factor(attacker_level: int, victim_level: int, rules: LevelRules) -> float:
	return 1.0 + gap_percent(attacker_level, victim_level, rules) / 100.0


## The level gap's change to a hit in percent, signed (LV4: -40 for a level-10 attacker on a level-42 victim, +40 the
## other way); 0 within the free levels, without a level or without rules.
static func gap_percent(attacker_level: int, victim_level: int, rules: LevelRules) -> float:
	if rules == null or attacker_level <= 0 or victim_level <= 0:
		return 0.0
	var gap := victim_level - attacker_level
	var beyond := absi(gap) - maxi(0, rules.gap_free)
	if beyond <= 0:
		return 0.0
	var change := minf(rules.gap_cap, float(beyond) * rules.gap_percent)
	return -change if gap > 0 else change


## The tone of [param gap] (a shown level − the hero's level) as an Enums.GapTone (LV6): TRIVIAL 10 or more below,
## EASY 4 to 9 below, EVEN within 3, HARD 4 to 6 above, DEADLY 7 to 10 above, UNKNOWN beyond; EVEN without rules.
static func tone(gap: int, rules: LevelRules) -> int:
	if rules == null:
		return Enums.GapTone.EVEN
	for i in rules.gap_tones.size():
		if gap <= rules.gap_tones[i]:
			return i
	return Enums.GapTone.UNKNOWN


## The base XP of a kill of a level-[param level] monster of [param rank] by a party whose highest level is
## [param party_level] (LV5), before the run's multiplier and the race's bonus: [member LevelRules.xp_base] × (1 +
## [member LevelRules.xp_growth]) per level above 1 × the rank's reward factor, rounded (at least 1); less by
## [member LevelRules.xp_falloff_percent] % a level for a monster more than [member LevelRules.xp_falloff_from]
## levels below the party, and 0 from [member LevelRules.xp_zero_from] levels below. A party level of 0 (unknown)
## takes no falloff. BE phase E1: [param factor] multiplies the amount before the rounding (a creature kill passes
## [member LevelRules.kill_xp_factor]; the unit K of chests, quests and regions keeps 1).
static func kill_xp(level: int, rank: int, party_level: int, rules: LevelRules, factor: float = 1.0) -> int:
	if rules == null or level <= 0:
		return 0
	var below := party_level - level if party_level > 0 else 0
	if below >= rules.xp_zero_from:
		return 0
	var amount := rules.xp_base * pow(1.0 + rules.xp_growth, float(level - 1))
	amount *= LevelRules.factor_of(rules.rank_reward, rank)
	amount *= factor
	if below > rules.xp_falloff_from:
		amount *= maxf(0.0, 1.0 - float(below - rules.xp_falloff_from) * rules.xp_falloff_percent / 100.0)
	if amount <= 0.0:
		return 0
	return maxi(1, roundi(amount))


## The gold a level-[param level] monster of [param rank] drops (LV5): [member LevelRules.gold_base] × (1 +
## [member LevelRules.gold_growth]) per level above 1 × the rank's reward factor, rounded, at least 1; 0 without rules
## or a level.
static func gold_for(level: int, rank: int, rules: LevelRules) -> int:
	if rules == null or level <= 0:
		return 0
	var amount := rules.gold_base * pow(1.0 + rules.gold_growth, float(level - 1))
	amount *= LevelRules.factor_of(rules.rank_reward, rank)
	return maxi(1, roundi(amount))


## Addition (step 2, DECISIONS LV13): [param base] grown by [param growth] a level from
## [member LevelRules.reward_level] to [param level] (a band's top), compounded, unrounded: the leave's and the
## descent's XP and the contracts' pay factor. Never below [param base]: a band topping under floor 1's (a random run
## of a party of levels 1 to 4) pays floor 1's amounts. [param base] without rules.
static func band_reward(base: float, level: int, growth: float, rules: LevelRules) -> float:
	if rules == null or level <= 0:
		return base
	return base * pow(1.0 + growth, float(maxi(0, level - rules.reward_level)))


## True when [param template]'s level range meets [param band] (x the lowest level, y the highest; step 2's floors,
## LV7); false for a template without a range.
static func fits(template: EntityTemplate, band: Vector2i) -> bool:
	if template == null or template.level_max <= 0:
		return false
	return template.level_min <= band.y and template.level_max >= band.x


## "Lv 42" for [param level] (UI_DESIGN 34.1); "Lv ??" for an UNKNOWN [param gap_tone]; "" for no level.
static func level_text(level: int, gap_tone: int = Enums.GapTone.EVEN) -> String:
	if level <= 0:
		return ""
	if gap_tone == Enums.GapTone.UNKNOWN:
		return "Lv ??"
	return "Lv %d" % level


## The rank's word shown beside a level (UI_DESIGN 34.1): "Strong", "Elite", "Boss"; "" for a minion and a standard
## monster (never shown).
static func rank_word(rank: int) -> String:
	if rank < Enums.Rank.STRONG:
		return ""
	return Enums.rank_name(rank)
