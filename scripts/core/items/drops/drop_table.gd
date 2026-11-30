class_name DropTable
extends Definition
## What a creature drops at death (GDD §9.13 "DropTable format"; tables per kind in §11.6 C): one gold draw, gear rolls
## and independent entries, rolled on the `drops:<uid>` stream; everything lands as one pile on the victim's cell.
## Ranks supply the defaults (-1 and &""). Content: data/drops/drops_<kind>.tres (id [code]drops.<kind>[/code]),
## referenced by EntityTemplate.drop_table. Created by BE phase B0 as data only; the heroes module (B2) owns this
## folder (Drops rolls it on ENTITY_DIED).

## The chance of the one gold draw (0.6).
@export var gold_chance: float = 0.6
## The gold as kills: round(Levels.gold_for(level, rank) × this).
@export var gold_kills: float = 1.0
## The gear chance; -1 = the rank's default (Minion 0, Standard 0.08, Strong 0.25).
@export var gear_chance: float = -1.0
## The weight set of the gear rolls (a GDD §9.12 set: &"chest", &"big", &"guarded", &"elite", &"hoard", &"choice");
## &"" = the rank's default (CHEST).
@export var gear_set: StringName = &""
## Gear rolls when the gear draw succeeds (1).
@export var gear_rolls: int = 1
## The entries, rolled independently in this order after the gold and the gear.
@export var entries: Array[DropEntry] = []
