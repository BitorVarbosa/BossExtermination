class_name SpawnTable
extends Resource
## What populates a floor or a biome's rooms: weighted enemies, the per-floor enemy budget, chests and structures
## (dungeon_ai spec §2.16, §3.9). The default biome's table sets the floor-wide budget and chests; room biomes only
## change which enemies and structures appear. All draws come from the [code]spawn:<f>[/code] stream (DECISIONS T4).

## Weighted enemies, in list order.
@export var enemies: Array[SpawnEntry] = []
## Fewest enemies per floor (inclusive).
@export var min_enemies: int = 4
## Most enemies per floor (inclusive; a value below [member min_enemies] counts as [member min_enemies]).
@export var max_enemies: int = 8
## The loose chest placed on each floor.
@export var chest_template: EntityTemplate
## How many loose chests each floor gets.
@export var chests_per_floor: int = 1
## Weighted structures, in list order.
@export var structures: Array[StructureEntry] = []
## Chance per non-entrance room to place a structure (0..1).
@export var structure_chance_per_room: float = 0.0
