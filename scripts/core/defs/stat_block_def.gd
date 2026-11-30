class_name StatBlockDef
extends Definition
## The base stats and resistances of a combatant (the player's base block, each enemy's block), read once by
## StatsComponent.build_from (combat_stats spec §2.18). Which stats drive the HP and mana maxima is data, so gear and
## conditions move the maxima through ordinary modifiers (DECISIONS G10).

## Base values, in authoring order.
@export var stats: Array[StatEntry] = []
## Elemental resistances.
@export var resistances: Array[ResistanceEntry] = []
## The stat whose value is the HP maximum.
@export var max_health_stat: StatDef
## The stat whose value is the mana maximum.
@export var max_mana_stat: StatDef
