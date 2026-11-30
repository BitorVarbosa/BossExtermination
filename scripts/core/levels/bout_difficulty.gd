class_name BoutDifficulty
extends RefCounted
## The Colosseum's difficulty (DECISIONS LV24, LV25; ARCHITECTURE §41.4, M42): "Difficulty 35", the level at which a
## full party (the hero and three members) wins a bout about half the time, from the roster's levels, ranks and counts
## against the reference party (LV2). Why: the bouts' old threat (a sum of XP values) and "Suggested level N+" told the
## player nothing about the fight once monsters have levels; a level is what every other screen shows. Pure: it reads
## LevelRules and the reference hero, draws nothing and keeps nothing but the numbers it was built with.
##
## As built (step 6, 2026-11-09): the model is Lanchester's square law, the textbook model of two sides trading blows
## until one falls, on LV2's budget. A side's strength is its total damage a round times its total health; the party
## wins when its strength is at least the roster's times [member LevelRules.bout_balance] (1: even strengths win half
## the time). For a party of level L:
## - the party: [member LevelRules.bout_party] fighters (4), each member beyond the hero counting
##   [member LevelRules.bout_member_share] of the reference hero (0.85, the proposal's §13 model), so its damage is
##   n × the reference hero's hit at L and its health n × its Max Health (n = 1 + 3 × 0.85 = 3.55);
## - the roster: each enemy of level m and rank r is the budget's standard monster at m (Levels.standard_health and
##   standard_hit) times its rank's health and damage factors (LV1), its kind's shape left out (the rule reads levels,
##   ranks and counts); the level gap (LV4) lowers what the party deals to a higher enemy (its health counts ÷ the
##   party's gap factor) and raises what that enemy deals (× its own).
## The difficulty is the lowest L (1 to [member LevelRules.bout_max_level]) at which the party's strength reaches the
## roster's: both sides' numbers are monotonic in L, so a binary search finds it. Skills, crits, heals, potions and the
## arena are left out; step 7 fits [member LevelRules.bout_balance] against LV31's "Champion bout at difficulty 35"
## scenario (*first pass*).

## The level rules the model reads (null: no difficulty, 0 everywhere).
var rules: LevelRules
## The config the reference hero reads.
var game: GameConfig

# The party's strength by level (index = level), computed on first use.
var _party: PackedFloat64Array = PackedFloat64Array()
# The standard monster's health and hit by "level:rank".
var _monster: Dictionary = {}


## A model over [param p_game]'s level rules (GameConfig.levels); every difficulty is 0 without them.
func _init(p_game: GameConfig = null) -> void:
	game = p_game
	rules = MonsterLevels.rules_of(p_game)


## The difficulty of [param roster] ([code]Vector2i(level, rank)[/code] pairs, rank an Enums.Rank) under
## [param p_game]'s rules (the class description): 0 for an empty roster or without level rules.
static func of(roster: Array[Vector2i], p_game: GameConfig) -> int:
	return BoutDifficulty.new(p_game).difficulty(roster)


## The difficulty of [param roster] with this model's rules (see [method of]).
func difficulty(roster: Array[Vector2i]) -> int:
	if rules == null or roster.is_empty():
		return 0
	var top := maxi(1, rules.bout_max_level)
	if not wins(top, roster):
		return top
	var low := 1
	var high := top
	while low < high:
		@warning_ignore("integer_division")
		var mid := (low + high) / 2
		if wins(mid, roster):
			high = mid
		else:
			low = mid + 1
	return low


## True when the reference party of level [param level] is at least as strong as [param roster] times
## [member LevelRules.bout_balance] (wins at least half the time).
func wins(level: int, roster: Array[Vector2i]) -> bool:
	return party_strength(level) >= roster_strength(roster, level) * maxf(0.0, rules.bout_balance)


## The reference party's strength at [param level]: (n × hit) × (n × Max Health), n the party's effective size.
func party_strength(level: int) -> float:
	if rules == null:
		return 0.0
	var lv := maxi(1, level)
	if _party.size() <= lv:
		var old := _party.size()
		_party.resize(lv + 1)
		for i in range(old, lv + 1):
			_party[i] = -1.0
	if _party[lv] < 0.0:
		var n := party_size()
		_party[lv] = n * ReferenceHero.hit(lv, game, rules) * n * ReferenceHero.health(lv, game, rules)
	return _party[lv]


## The party's effective size: the hero plus each other fighter at [member LevelRules.bout_member_share].
func party_size() -> float:
	if rules == null:
		return 0.0
	return 1.0 + float(maxi(0, rules.bout_party - 1)) * maxf(0.0, rules.bout_member_share)


## [param roster]'s strength against a party of [param party_level]: its health (each enemy's ÷ the party's gap factor
## on it) × its damage (each enemy's × its gap factor on the party).
func roster_strength(roster: Array[Vector2i], party_level: int) -> float:
	if rules == null:
		return 0.0
	var health := 0.0
	var damage := 0.0
	for enemy: Vector2i in roster:
		if enemy.x <= 0:
			continue
		var numbers := monster(enemy.x, enemy.y)
		var dealt := Levels.gap_factor(party_level, enemy.x, rules)
		health += numbers.x / maxf(0.01, dealt)
		damage += numbers.y * Levels.gap_factor(enemy.x, party_level, rules)
	return health * damage


## A level-[param level] monster of [param rank]'s health and hit as the model counts them (x health, y hit): the
## budget's standard numbers at its level times its rank's factors (LV1, LV2).
func monster(level: int, rank: int) -> Vector2:
	var key := "%d:%d" % [level, rank]
	if not _monster.has(key):
		var health := Levels.standard_health(level, rules, game) * LevelRules.factor_of(rules.rank_health, rank)
		var hit := Levels.standard_hit(level, rules, game) * LevelRules.factor_of(rules.rank_damage, rank)
		_monster[key] = Vector2(health, hit)
	return _monster[key]
