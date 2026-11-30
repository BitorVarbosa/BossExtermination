class_name GeneratorConfig
extends Resource
## Parameters of the BSP dungeon generator (dungeon_ai spec §3.2, content spec §4.18). The defaults are the shipped
## content values (28x28, leaf 7, room 4, depth 4; DECISIONS G29), not Unity's class defaults.

## Map width in cells.
@export var width: int = 28
## Map height in cells.
@export var height: int = 28
## Smallest BSP leaf size in cells.
@export var min_leaf: int = 7
## Smallest room size in cells.
@export var min_room: int = 4
## Maximum BSP split depth.
@export var max_depth: int = 4
