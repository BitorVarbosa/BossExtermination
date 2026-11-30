class_name SpawnEntry
extends Resource
## A weighted enemy of a spawn table (dungeon_ai spec §2.16, content spec §4.19). List order is part of the data:
## weighted picks walk the list with a strict cumulative comparison (DECISIONS G29).

## The enemy to spawn.
@export var template: EntityTemplate
## Relative weight (negative counts as 0).
@export var weight: float = 1.0
