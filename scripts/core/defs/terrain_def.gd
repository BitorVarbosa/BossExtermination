class_name TerrainDef
extends Definition
## The gameplay properties of a terrain type (dungeon_ai spec §2.5). A floor grid stores 0 = wall and 1 = floor, and
## the run config names the TerrainDef of each; Unity's unused enter cost is dropped.

## True when entities may stand on it.
@export var walkable: bool = true
## True when it blocks line of sight.
@export var blocks_sight: bool = false
