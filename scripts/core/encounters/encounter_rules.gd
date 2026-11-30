class_name EncounterRules
extends Definition
## The numbers and lists of encounters (DECISIONS EN3 to EN12; ARCHITECTURE §32.3),
## data/encounters/encounters_rules.tres, referenced by GameConfig.encounters: how often a floor rolls one, the kinds,
## the merchant's wares and prices and the fountain's curse. Content: shared and never changed at run time; a floor's
## rolled encounter lives in its Encounter. BE phase A3 removed the prisoner (its trait and grateful applicants) and the
## blood altar (its rarities and HP price): the merchant and the fountain stay for BE's POIs (GDD §18.4).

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
## The fountain's curse (EN12: cond.cursed).
@export var curse: ConditionDef


## The kind of [param kind], or null.
func kind_def(kind: Enums.EncounterKind) -> EncounterDef:
	for def: EncounterDef in kinds:
		if def != null and def.kind == kind:
			return def
	return null
