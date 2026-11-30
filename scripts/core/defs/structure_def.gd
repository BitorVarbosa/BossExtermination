class_name StructureDef
extends Definition
## A multi-cell set piece placed inside a room (the guarded shrine: a chest, two pillars and a guard), replacing
## Unity's structure prefab and its marker children (dungeon_ai spec §2.17, §3.10).

## The cells, in spawn order.
@export var cells: Array[StructureCell] = []
