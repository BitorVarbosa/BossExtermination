class_name GearRules
extends Definition
## The gear's numbers of milestone 22 (DECISIONS LV16 to LV20; ARCHITECTURE §41.3, M8): the ten qualities and their
## levels, a weapon's Attack and an armour piece's Max Health by quality, the requirements, the letter grades, rarity's
## table (base stats, damage-factor caps, extra attribute, the better grade), a Legendary's powers, a drop's step
## down or up, the Market's quality weights and an item's value by quality. data/items/gear_rules.tres, referenced by
## GameConfig.gear and SmithRules.gear (so ItemForge, which is handed the smith's rules, finds it). A Definition with
## the fixed id [constant ID], resolvable like the smith's rules. Every number is LV's *first pass* (step 7 fits them).
## Content: shared and never changed at run time.

## The rules' stable id ([code]resolve.call(GearRules.ID)[/code]).
const ID := &"gear.rules"

## A striking weapon's weight class (EquippableFacet.weight_class): its Attack's factor ([member weight_factors]).
enum Weight {
	## No weight class: not a striking weapon (armour, jewellery, staves of magic; launchers have one from step 5).
	NONE,
	## Daggers, light axes, clubs, whips: −20 %.
	LIGHT,
	## Swords, axes, maces, flails, hammers, spears, rapiers.
	MEDIUM,
	## Heavy one-handers and every two-handed weapon: +20 %.
	HEAVY,
}

## The qualities' names, Basic to Divine (Enums.Quality order; UI_DESIGN 34.1).
@export var quality_names: PackedStringArray = PackedStringArray(["Basic", "Fine", "Superior", "Masterwork",
	"Exalted", "Mythic", "Ancient", "Primal", "Celestial", "Divine"])
## Levels between two qualities (LV16: Fine 10, Superior 20...; Basic is level 1).
@export var quality_step: int = 10
## A medium Common weapon's Attack is this + the quality's level (LV16: 3 at Basic, 12 at Fine, 52 at Mythic).
@export var attack_base: float = 2.0
## A weapon's Attack factor by [enum Weight] (NONE, light, medium, heavy): 1, 0.8, 1, 1.2 (LV16).
@export var weight_factors: PackedFloat64Array = PackedFloat64Array([1.0, 0.8, 1.0, 1.2])
## Max Health grows as (health_base + the quality's level) ÷ (health_base + 1): the step-1 reference gear's shape
## (22 + 4.4 a level, LevelRules.ref_health_base and ref_health_per_level), so the gear and the monsters' budgets
## agree.
@export var health_base: float = 5.0
## The Max Health basis of a property or a power on an item without Max Health of its own (a weapon's of Vigour,
## jewellery's): a Common armour piece's at Basic (a cap's), grown like any Max Health.
@export var health_unit: float = 4.0
## The attribute an item needs at Basic, and below which no attribute need is shown (LV17: "none").
@export var requirement_base: int = 5
## The attribute an item needs a level of its quality (LV17: 5 + ¾ of the level).
@export var requirement_per_level: float = 0.75
## By rarity, Common to Legendary (LV19): the base stats' factor (a weapon's Attack, an armour piece's Max Health).
@export var rarity_factors: PackedFloat64Array = PackedFloat64Array([1.0, 1.05, 1.1, 1.15, 1.25])
## By rarity: the most an item's damage factors add together (LV19: +10 % to +40 %).
@export var rarity_caps: PackedFloat64Array = PackedFloat64Array([0.10, 0.15, 0.20, 0.30, 0.40])
## By rarity: the attribute an item needs on top of its quality's (LV17, LV19).
@export var rarity_extra: PackedInt32Array = PackedInt32Array([0, 2, 4, 7, 10])
## By rarity: how many letters better the main grade is (LV19: an Epic's and a Legendary's one).
@export var rarity_grade_step: PackedInt32Array = PackedInt32Array([0, 0, 0, 1, 1])
## A grade's damage a point of its attribute, S to E (LV18), as fractions.
@export var grade_percents: PackedFloat64Array = PackedFloat64Array([0.06, 0.05, 0.04, 0.03, 0.02, 0.01])
## The chance a drop is a quality lower than its band's (LV20: one in 6).
@export var step_down_chance: float = 1.0 / 6.0
## The chance a drop is a quality higher (LV20: one in 20).
@export var step_up_chance: float = 1.0 / 20.0
## Attribute grants and affixes gain a point every this many qualities (LV19).
@export var attribute_affix_every: int = 2
## A Legendary's own flat powers (its brand, vampiric heal, guard) as a share of their basis, in percent (LV19: the
## strongest effects in the game), never below the base's own number.
@export var legendary_share: float = 40.0
## An item's value grows by this a level of its quality (LV30: as gold does, LevelRules.gold_growth).
@export var value_growth: float = 0.045
## The Market's quality weights, Basic to Divine (LV20: weighted toward the lower ones).
@export var market_weights: PackedFloat64Array = PackedFloat64Array([30.0, 22.0, 16.0, 11.0, 8.0, 5.0, 3.5, 2.0,
	1.5, 1.0])


## The highest quality's index (Divine's).
func max_quality() -> int:
	return maxi(0, quality_names.size() - 1)


## The weight factor of [param weight] (an [enum Weight] value; 1 out of range).
func weight_factor(weight: int) -> float:
	return weight_factors[weight] if weight >= 0 and weight < weight_factors.size() else 1.0


## The base-stat factor of [param rarity] (an Enums.Rarity value; 1 out of range).
func rarity_factor(rarity: int) -> float:
	return rarity_factors[rarity] if rarity >= 0 and rarity < rarity_factors.size() else 1.0


## The damage-factor cap of [param rarity] as a fraction (0.3 = +30 %).
func rarity_cap(rarity: int) -> float:
	return rarity_caps[rarity] if rarity >= 0 and rarity < rarity_caps.size() else 0.0


## The extra attribute [param rarity] needs.
func extra_for(rarity: int) -> int:
	return rarity_extra[rarity] if rarity >= 0 and rarity < rarity_extra.size() else 0


## How many letters better [param rarity]'s main grade is.
func grade_step(rarity: int) -> int:
	return rarity_grade_step[rarity] if rarity >= 0 and rarity < rarity_grade_step.size() else 0


## The damage a point of an attribute at [param grade] (an Enums.Grade value) adds, as a fraction (0 out of range).
func grade_percent(grade: int) -> float:
	return grade_percents[grade] if grade >= 0 and grade < grade_percents.size() else 0.0
