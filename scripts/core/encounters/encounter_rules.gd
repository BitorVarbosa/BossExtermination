class_name EncounterRules
extends Definition
## The numbers and lists of encounters (DECISIONS EN3 to EN13; ARCHITECTURE §32.3),
## data/encounters/encounters_rules.tres, referenced by GameConfig.encounters: how often a floor rolls one, the four
## kinds, the merchant's wares and prices, the altar's rarities and HP price, the fountain's curse, the freed
## prisoner's trait and how many grateful applicants wait. Content: shared and never changed at run time; a floor's
## rolled encounter lives in its Encounter.

## The rules' stable id.
const ID := &"encounters.rules"

## The chance a floor of a dungeon run rolls an encounter (EN4).
@export var chance: float = 0.25
## The kinds, in draw order (EN3, EN5).
@export var kinds: Array[EncounterDef] = []
## How many wares the merchant sets out (EN11).
@export var merchant_wares: int = 3
## The merchant's price, in percent of an item's value (EN11).
@export var merchant_percent: int = 125
## The altar's rarity weights, by Enums.Rarity (EN5: Rare 17, Epic 3).
@export var altar_weights: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 17.0, 3.0, 0.0])
## The altar's price for a Rare item, in percent of the hero's max HP (EN13).
@export var altar_rare_percent: int = 30
## The altar's price for an Epic (or rarer) item, in percent of the hero's max HP (EN13).
@export var altar_epic_percent: int = 50
## The fountain's curse (EN12: cond.cursed).
@export var curse: ConditionDef
## The trait a freed prisoner signs with (EN10: trait.grateful).
@export var prisoner_trait: TraitDef
## The most grateful applicants that wait on a profile (EN8).
@export var grateful_max: int = 3


## The kind of [param kind], or null.
func kind_def(kind: Enums.EncounterKind) -> EncounterDef:
	for def: EncounterDef in kinds:
		if def != null and def.kind == kind:
			return def
	return null


## The altar's price for an item of [param rarity], in percent of the hero's max HP (EN13): the Rare price below Epic,
## the Epic price from Epic up.
func altar_percent(rarity: int) -> int:
	return altar_epic_percent if rarity >= Enums.Rarity.EPIC else altar_rare_percent
