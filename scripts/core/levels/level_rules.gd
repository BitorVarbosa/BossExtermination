class_name LevelRules
extends Definition
## The numbers of monster levels and ranks (DECISIONS LV1 to LV6; ARCHITECTURE §41.3, M42),
## data/levels/levels_rules.tres (the DB names a file after its id), referenced by GameConfig.levels: the ranks'
## factors, the budget's curves against the on-level reference hero (k and t), the reference hero itself, the tiers'
## averages that give a kind its shape, the level gap, its tones and the rewards by level. Every number is LV's first
## pass, read only from here (step 7 fits them). Content: shared and never changed at run time; a monster's level and
## its scaled numbers live on its Entity (MonsterLevels.apply).

## The rules' stable id.
const ID := &"levels.rules"

## The ranks' Max Health factors, by Enums.Rank (LV1: minion 0.4, standard 1, strong 2, elite 6, boss 15).
@export var rank_health: PackedFloat64Array = PackedFloat64Array([0.4, 1.0, 2.0, 6.0, 15.0])
## The ranks' damage factors, by Enums.Rank (LV1: 0.7, 1, 1.2, 1.5, 1.6; as tuned in step 7, the data's 0.7, 1,
## 1.2, 3, 3.2).
@export var rank_damage: PackedFloat64Array = PackedFloat64Array([0.7, 1.0, 1.2, 1.5, 1.6])
## The ranks' XP and gold factors, by Enums.Rank (LV1: 0.3, 1, 2, 5, 20).
@export var rank_reward: PackedFloat64Array = PackedFloat64Array([0.3, 1.0, 2.0, 5.0, 20.0])
## k, the reference hero's hits a standard monster takes (LV2): (level, k) anchors, linear between them and flat past
## the first and the last (0.8 at level 1 to 3 at level 30; as tuned in step 7, the data reaches 3 at level 10).
@export var k_points: PackedVector2Array = PackedVector2Array([Vector2(1, 0.8), Vector2(30, 3.0)])
## t, the standard monster's hits the reference hero takes (LV2): (level, t) anchors, as [member k_points] (15 at level
## 1 to 10 at level 30; as tuned in step 7, the data falls to 13 at level 20).
@export var t_points: PackedVector2Array = PackedVector2Array([Vector2(1, 15.0), Vector2(30, 10.0)])
## The share of the reference hero's points in its main attribute, Strength (LV2).
@export var ref_main_share: float = 0.5
## The share of the reference hero's points in Vitality (LV2).
@export var ref_vitality_share: float = 1.0 / 3.0
## The rarity of the reference hero's gear (LV2: Uncommon, an Enums.Rarity value). Step 4 reads its factor from
## GearRules; until then [member ref_gear_factor] holds it.
@export var ref_rarity: int = Enums.Rarity.UNCOMMON
## As built (step 1): the reference hero's gear's rarity factor (LV19's Uncommon ×1.05) until step 4's GearRules.
@export var ref_gear_factor: float = 1.05
## As built (step 1): the base damage of the reference hero's basic attack (a medium weapon's, the Mace's 8).
@export var ref_skill_base: float = 8.0
## As built (step 1): the reference weapon's Attack at quality level 0 (LV16: 2 + the quality's level), before
## [member ref_gear_factor]. The reference hero's gear is of its own level (between two qualities the smith bridges
## them, LV19), so the budget grows level by level instead of jumping every ten.
@export var ref_attack_base: float = 2.0
## As built (step 1): the reference weapon's Attack per level (LV16: a quality's level adds as much).
@export var ref_attack_per_level: float = 1.0
## As built (step 1): the Max Health of the reference hero's armour at level 0, before [member ref_gear_factor]
## (*first pass*, fitted so the reference hero has LV2's 81 HP at level 1).
@export var ref_health_base: float = 22.0
## As built (step 1): the armour's Max Health per level (*first pass*: LV2's table, 529 HP at level 60).
@export var ref_health_per_level: float = 4.4
## As built (step 1): the tiers' average Max Health today, T1 to T6 (CU4): a kind's health over its tier's average is
## its shape (LV1), so a brute stays high in health and the tables' tuning carries over.
@export var tier_health: PackedFloat64Array = PackedFloat64Array([9.71, 18.86, 31.9, 45.75, 71.31, 130.54])
## As built (step 1): the tiers' average basic hit today, T1 to T6: the level's damage factor is the budget's hit over
## its tier's average, so each of a kind's skills keeps its share of the kind's damage (LV1, LV2).
@export var tier_hit: PackedFloat64Array = PackedFloat64Array([3.53, 4.73, 7.18, 8.35, 10.19, 13.57])
## The level gap that changes nothing (LV4: within 3).
@export var gap_free: int = 3
## The percent a hit changes for each level of gap beyond [member gap_free] (LV4; as tuned in step 7, the data's 10).
@export var gap_percent: float = 4.0
## The most a gap changes a hit, in percent, both ways (LV4).
@export var gap_cap: float = 40.0
## The tones' upper bounds of the gap (shown level − the hero's), in Enums.GapTone order (LV6): TRIVIAL to -10, EASY
## to -4, EVEN to 3, HARD to 6, DEADLY to 10; above the last, UNKNOWN.
@export var gap_tones: PackedInt32Array = PackedInt32Array([-10, -4, 3, 6, 10])
## As built (step 1): the XP of a standard level-1 kill (LV5 gives the growth; the base is CU4's T1 band's middle).
@export var xp_base: float = 6.0
## A kill's XP growth per level (LV5: about 4.5 %, compounded).
@export var xp_growth: float = 0.045
## A kill's XP falls for a monster more than this many levels below the party's highest (LV5).
@export var xp_falloff_from: int = 5
## The percent of a kill's XP lost for each level below [member xp_falloff_from] (LV5).
@export var xp_falloff_percent: float = 20.0
## A kill of a monster this many levels or more below the party's highest gives nothing (LV5).
@export var xp_zero_from: int = 10
## As built (step 1): the gold a standard level-1 kill drops (CU4's T1 band's middle).
@export var gold_base: float = 2.5
## Gold's growth per level (LV5: as XP's).
@export var gold_growth: float = 0.045
## Addition (step 2, DECISIONS LV13): a saved leave's XP when the deepest floor reached has a band topping at
## [member reward_level] (floor 1's: today's flat 50); it grows by [member xp_growth] a level of the band's top
## (Levels.band_reward). *First pass*.
@export var leave_xp: float = 50.0
## Addition (step 2, LV13): a descent's XP into a floor whose band tops at [member reward_level] (today's flat 15),
## growing as [member leave_xp]. *First pass*.
@export var descent_xp: float = 15.0
## Addition (step 2, LV13): the band's top level at which [member leave_xp], [member descent_xp] and the contracts'
## pay are their base amounts (floor 1's band, 1 to 5).
@export var reward_level: int = 5
## Addition (step 2, LV14): a champion's level above its floor band's top (12: floor 1's champion is level 17).
@export var champion_offset: int = 12
## Addition (step 2, LV3): the shrine guardian's level above its floor band's top (2), at the strong rank; the data's 0
## since the user's choice after step 7 (LV3 as amended: the guardian at its band's top).
@export var guardian_offset: int = 2
## Addition (step 2, LV3): the shrine guardian's kind by band, in order: the first whose [member guardian_tops] entry
## is at least the band's top (an Ogre to 11, floors 1 and 2; a troll to 33, floors 3 to 5), the last past them (a
## giant, floor 6 on).
@export var guardians: Array[EntityTemplate] = []
## Addition (step 2, LV3): the highest band top of each of [member guardians] but the last.
@export var guardian_tops: PackedInt32Array = PackedInt32Array([11, 33])
## Addition (step 2, LV12): a random run's floor bands around the party's highest level, one per floor: (−3, +1) and
## (−1, +3), never below level 1. Their count is a random run's floor count (2, as before).
@export var random_bands: Array[Vector2i] = [Vector2i(-3, 1), Vector2i(-1, 3)]
## Addition (step 2, DECISIONS CU7 as amended, LV7's last column): the share of a floor's picks the strong kinds take,
## by the band's top level ((top, share) anchors, as [member k_points]): none to 5, 8 % at 11 (a few strong), 25 % at
## 21 and 30, 20 % from 41. The rest goes to the minions and standards; a rank the cell's table lacks at the band
## gives its share to the others (Spawner, FloorBands.weighted). *First pass*; as tuned in step 7 (LV7), the data's
## 22 % at 30, 15 % at 41 and 12 % from 46.
@export var strong_share: PackedVector2Array = PackedVector2Array([Vector2(5, 0.0), Vector2(11, 0.08),
		Vector2(21, 0.25), Vector2(30, 0.25), Vector2(41, 0.2)])
## Addition (step 2, CU7 as amended, LV7's last column): the share of a floor's picks the elite kinds take, by the
## band's top level: none to 11, 3 % at 21 (an elite on one floor in three: 12 enemies × 3 %), 8 % at 30 (an elite on
## most floors), 12 % at 33 (one or two), 17 % at 41 (two), 21 % from 46 (two or three). *First pass*; as tuned in
## step 7 (LV7), the data's 6 % at 30, 8 % at 33, 10 % at 41 and 12 % from 46.
@export var elite_share: PackedVector2Array = PackedVector2Array([Vector2(11, 0.0), Vector2(21, 0.03),
		Vector2(30, 0.08), Vector2(33, 0.12), Vector2(41, 0.17), Vector2(46, 0.21)])
## Addition (step 6, DECISIONS LV24): the fighters of the full party a bout's difficulty is measured against (the hero
## and three members; BoutDifficulty).
@export var bout_party: int = 4
## Addition (step 6, LV24): what each fighter beyond the hero counts of the reference hero (the proposal's §13 model:
## 0.85). *First pass*.
@export var bout_member_share: float = 0.85
## Addition (step 6, LV24): the strength ratio, party over roster, at which the party wins half the time (1: even
## strengths). Step 7 fits it against LV31's Champion bout scenario. *First pass*; as tuned in step 7, the data's 0.7.
@export var bout_balance: float = 1.0
## Addition (step 6, LV24): the highest difficulty a bout can show (a roster no party up to it beats shows it).
@export var bout_max_level: int = 120
## Addition (step 6, DECISIONS LV26): the levels each Abyss floor below floor 9 adds to floor 8's band (floor 10:
## 46 to 50, floor 20: 66 to 70). *First pass*.
@export var abyss_per_floor: int = 2
## Addition (step 6, LV26): an Abyss boss's level above its floor band's top (floor 14's: 58 + 4 = 62); floor 9's is
## BossRules.level, as the weekend's. *First pass*.
@export var abyss_boss_offset: int = 4
## Addition (step 6, LV26): an Abyss boss guards every this-many floors from the ladder's boss floor (9, 14, 19, ...:
## the floor before each landing).
@export var abyss_boss_every: int = 5


## Addition (step 2, LV3): the shrine guardian's kind for a floor of [param band] ([member guardians] by
## [member guardian_tops]); null without guardians (the structure keeps its own kind).
func guardian_for(band: Vector2i) -> EntityTemplate:
	if guardians.is_empty():
		return null
	for i in guardians.size() - 1:
		if i < guardian_tops.size() and band.y <= guardian_tops[i]:
			return guardians[i]
	return guardians[guardians.size() - 1]


## The factor of [param rank] (an Enums.Rank value) in [param factors]: the standard one (index 1) for a rank the list
## lacks, 1 for an empty list.
static func factor_of(factors: PackedFloat64Array, rank: int) -> float:
	if rank >= 0 and rank < factors.size():
		return factors[rank]
	if factors.size() > Enums.Rank.STANDARD:
		return factors[Enums.Rank.STANDARD]
	return 1.0


## The value of [param points] ((level, value) anchors in ascending levels) at [param level]: linear between two
## anchors, the first anchor's value before it and the last's after it; 1 for no anchors.
static func curve_at(points: PackedVector2Array, level: float) -> float:
	if points.is_empty():
		return 1.0
	if level <= points[0].x:
		return points[0].y
	for i in range(1, points.size()):
		var high := points[i]
		if level <= high.x:
			var low := points[i - 1]
			var span := high.x - low.x
			if span <= 0.0:
				return high.y
			return lerpf(low.y, high.y, (level - low.x) / span)
	return points[points.size() - 1].y
