class_name ChampionRules
extends Definition
## The numbers and lists of champions (DECISIONS CH7 to CH9, CH13, CH22; ARCHITECTURE §33.3),
## data/champions/champions_rules.tres, referenced by GameConfig.champions: which monsters can be a floor's champion,
## how much stronger a champion is, its powers and how many (M42's bosses draw them too), and its hoard. BE phase A2
## removed DD's champion rooms (the chance a floor rolls one, the room sizes, the door). Content: shared and never
## changed at run time.

## The rules' stable id.
const ID := &"champions.rules"

## The threat cap on the first floor (CH7).
@export var threat_base: int = 3
## The threat cap's growth per floor index (CH7).
@export var threat_per_floor: int = 2
## The champion's max HP, in percent of its kind's (CH8).
@export var hp_percent: int = 200
## The champion's damage, in percent of its kind's: every hit it deals (CH8).
@export var damage_percent: int = 125
## The champion's XP, in percent of its kind's (CH8).
@export var xp_percent: int = 300
## The powers, in draw order (CH9).
@export var powers: Array[ChampionPowerDef] = []
## How many powers a champion has by floor index; the last entry repeats (CH9; amended 2026-11-08, LV14: the content's
## [1, 1, 2, 2, 2, 3], one on floors 1 and 2, two from floor 3, three from floor 6).
@export var powers_by_floor: PackedInt32Array = PackedInt32Array([1, 2])
## Addition (step 2, DECISIONS LV14, CH13 as amended): the hoard's gold in standard kills of the champion's level
## ([method gold_at]: Levels' gold by level × this; 8 gives floor 1's level-17 champion today's 40). *First pass*.
@export var hoard_gold_kills: float = 8.0
## The last floor index a power's amount grows with (CH22).
@export var power_floor_cap: int = 4
## The hoard item's rarity weights, by Enums.Rarity (CH4: Rare 75, Epic 25; the content's Rare 70, Epic 25, Legendary 5
## since DECISIONS CU15, drawn from ChampionRoll.reward_pool).
@export var reward_weights: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 75.0, 25.0, 0.0])
## The hoard's gold on top of the per-floor part (CH13).
@export var reward_gold_base: int = 25
## The hoard's gold per floor number (CH13: floor 1 gives 25 + 15).
@export var reward_gold_per_floor: int = 15
## Addition (DECISIONS CU10, CU66; ARCHITECTURE §35.3): the named forms a champion may wear, in draw order (named.tsv's
## rows, appended by the tables' generator); a champion draws one of its kind's family's (ChampionRoll).
@export var named: Array[ChampionNameDef] = []


## How many powers a champion on floor index [param floor_index] has (CH9): its entry of [member powers_by_floor], the
## last one past the list's end; never more than the powers there are.
func power_count(floor_index: int) -> int:
	if powers_by_floor.is_empty():
		return 0
	var count := powers_by_floor[clampi(floor_index, 0, powers_by_floor.size() - 1)]
	return clampi(count, 0, powers.size())


## The highest threat a champion of floor index [param floor_index] can have (CH7).
func threat_cap(floor_index: int) -> int:
	return threat_base + threat_per_floor * maxi(0, floor_index)


## Addition (DECISIONS CU10): the named forms of [param family], in [member named]'s order (empty for a family
## without forms or an empty family).
func named_for(family: StringName) -> Array[ChampionNameDef]:
	var out: Array[ChampionNameDef] = []
	if family.is_empty():
		return out
	for form: ChampionNameDef in named:
		if form != null and form.family == family:
			out.append(form)
	return out


## The hoard's gold on floor index [param floor_index] (CH13: the floor's number is the index + 1). A floor without a
## band (the Abyss until step 6) keeps it; a champion with a level takes [method gold_at].
func gold_for(floor_index: int) -> int:
	return maxi(0, reward_gold_base + reward_gold_per_floor * (maxi(0, floor_index) + 1))


## Addition (step 2, DECISIONS LV14, CH13 as amended): the hoard's gold of a level-[param level] champion: a standard
## level-[param level] kill's gold (LevelRules.gold_base, grown by gold_growth a level, unrounded) × [member
## hoard_gold_kills], rounded, at least 1; [method gold_for] of floor index 0 without [param levels].
func gold_at(level: int, levels: LevelRules) -> int:
	if levels == null or level <= 0:
		return gold_for(0)
	var kill := levels.gold_base * pow(1.0 + levels.gold_growth, float(level - 1))
	return maxi(1, roundi(kill * hoard_gold_kills))


# --- BE phase B3 (GDD §11.8): the island's champions. DD's fields above stay DD's run's. ----------------------------

@export_group("BE")
## BE (GDD §11.8): how many powers a roaming champion of each ring has (index = ring): none in R0 and R1, 1 in R2, 2
## in R3 and R4.
@export var be_powers_by_ring: PackedInt32Array = PackedInt32Array([0, 0, 1, 2, 2])
## BE (GDD §11.8, §13): how many powers a SLAY_CHAMPION target has.
@export var be_slay_powers: int = 2
## BE (GDD §11.8): each family's name pool (StringName family -> PackedStringArray of names; a champion is "{name} the
## {epithet}"), drawn without repeats per island.
@export var be_names: Dictionary = {}
@export_group("")


## BE phase B3 (GDD §11.8): the powers of a roaming champion of ring [param ring] (the last entry past the list's
## end; 0 below R0), never more than there are powers.
func be_power_count(ring: int) -> int:
	if ring < 0 or be_powers_by_ring.is_empty():
		return 0
	return clampi(be_powers_by_ring[mini(ring, be_powers_by_ring.size() - 1)], 0, powers.size())


## BE phase B3 (GDD §11.8): the name pool of [param family] (empty for a family without one).
func be_names_for(family: StringName) -> PackedStringArray:
	var pool: Variant = be_names.get(family, PackedStringArray())
	return pool if pool is PackedStringArray else PackedStringArray()
