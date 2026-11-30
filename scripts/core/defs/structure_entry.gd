class_name StructureEntry
extends Resource
## A weighted structure candidate of a spawn table (dungeon_ai spec §2.16). List order is part of the data: weighted
## picks walk the list with a strict cumulative comparison (DECISIONS G29).

## The candidate structure.
@export var structure: StructureDef
## Relative weight (negative counts as 0).
@export var weight: float = 1.0
