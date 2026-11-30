class_name StructureCell
extends Resource
## One cell of a multi-cell structure such as the guarded shrine (dungeon_ai spec §2.17, content spec §4.20),
## replacing Unity's marker components. A null template reserves the cell (kept clear) without spawning anything.

## Offset from the structure origin (y-down, DECISIONS T2).
@export var offset: Vector2i = Vector2i.ZERO
## The entity spawned there; null = reserved, nothing spawned.
@export var template: EntityTemplate
