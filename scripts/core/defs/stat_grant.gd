class_name StatGrant
extends Resource
## A stat modifier an equipped item grants while it is worn (items spec §2.8, Unity's GrantedStatMod). The type
## defaults to FLAT, so a fresh entry is never Unity's silently ignored type-0 modifier.

## The modified stat (entries with a null stat are skipped).
@export var stat: StatDef
## FLAT: the amount added; PERCENT_ADD: 0.2 = +20 % (summed with the others); PERCENT_MULT: 0.5 = x1.5.
@export var value: float = 0.0
## The modifier type, which is also its default sort order.
@export var mod_type: Enums.StatModType = Enums.StatModType.FLAT
