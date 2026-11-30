class_name GameRules
extends Resource
## Balancing coefficients of the rules Unity hard-coded or lacked: the damage formula (DECISIONS G7, AT6, AT7), the
## stat derivations (AT4), the field of view (G15), perception (G26) and the damage queue cap (combat_stats spec §3.2).
## One resource, so balancing is a data edit. Mana regeneration is a stat since milestone 17 (AT11: Mana Regen and
## Health Regen, per 10 turns), so the old fixed interval is gone.

## Multiplier of the attacker's Attack stat, added to basic attacks only (G7).
@export var attack_to_basic: float = 1.0
## Changed (DECISIONS AT6, AT7): damage bonus per Strength point of the skills that scale with Strength (0.04 = +4 %).
@export var str_pct: float = 0.04
## Addition (AT6, AT7): damage bonus per Dexterity point of the skills that scale with Dexterity.
@export var dex_pct: float = 0.04
## Changed (AT6, AT7): damage bonus per Intellect point of the skills that scale with Intellect (spells), their damage
## over time included.
@export var int_pct: float = 0.04
## Crit chance added per Dexterity point (0.01 = +1 %, AT10).
@export var dex_crit_pct: float = 0.01
## Addition (DECISIONS AT8, as tuned by milestone 17 step 4): the share of a physical hit each Armour point takes
## (0.05 = 5 %), up to [member armour_cap].
@export var armour_pct: float = 0.05
## Addition (AT8, step 4): the largest share of a physical hit Armour takes (0.5 = half).
@export var armour_cap: float = 0.5
## Addition (AT6; replaces int_heal_pct): heal bonus per Willpower point of every healing skill, the hero's Heal
## included (0.04 = +4 %); item uses (potions, food) do not scale.
@export var wil_heal_pct: float = 0.04
## Addition (DECISIONS AT4; ARCHITECTURE §36.3): the stats an attribute raises, applied by StatsComponent to every
## entity whose block lists the source (an enemy has no attributes, so none).
@export var derivations: Array[StatDerivation] = []
## Field-of-view radius in cells (G15).
@export var fov_radius: int = 8
## Enemies notice the player within this many cells even without line of sight (G26).
@export var hearing_radius: int = 2
## Rounds without seeing the player after which an enemy forgets it (G26).
@export var forget_turns: int = 10
## Damage resolutions per drain before the rest is dropped with a warning (guards against reaction loops).
@export var max_resolutions: int = 256
## Addition (DECISIONS MK3, MK6): the rarity weights, Common to Legendary (Enums.Rarity order), of every chest's loot
## roll and of the Market's goods slots: one table, so rarity means the same in the dungeon and on the shelf.
@export var rarity_weights: PackedFloat64Array = PackedFloat64Array([45.0, 35.0, 17.0, 3.0, 0.0])
## Addition (milestone 22 step 5, DECISIONS LV22; ARCHITECTURE §41.3): the percent of its damage an area spell
## (SkillDef.is_area_spell) deals to each target, Spell Power included; 100 = no cut (a test's plain rules). The shipped
## rules hold 70 (*first pass*).
@export var area_percent: float = 100.0
## Addition (LV21, LV23): the attribute a circle's skill needs to be learned from a book or a manual, or cast from a
## wand, by circle 1 to 4 (Intellect or Willpower for a spell, Strength or Dexterity for a technique; the shipped rules
## hold 8, 15, 25, 40, *first pass*); empty = no requirement (a test's plain rules).
@export var circle_requirements: PackedInt32Array = PackedInt32Array()


## Addition (AT6): the damage (or, for WILLPOWER, healing) bonus per point of [param attribute] (an Enums.Scaling
## value): str_pct, dex_pct, int_pct or wil_heal_pct; 0 for AUTO, NONE or anything else.
func pct_of(attribute: int) -> float:
	match attribute:
		Enums.Scaling.STRENGTH:
			return str_pct
		Enums.Scaling.DEXTERITY:
			return dex_pct
		Enums.Scaling.INTELLECT:
			return int_pct
		Enums.Scaling.WILLPOWER:
			return wil_heal_pct
	return 0.0


## Addition (milestone 22 step 5, DECISIONS LV21): the attribute circle [param circle] needs ([member
## circle_requirements]); 0 = none (no circle, or no requirement in these rules).
func circle_need(circle: int) -> int:
	if circle <= 0 or circle > circle_requirements.size():
		return 0
	return maxi(0, circle_requirements[circle - 1])
