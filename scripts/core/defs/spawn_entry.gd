class_name SpawnEntry
extends Resource
## A weighted enemy of a spawn table (dungeon_ai spec §2.16, content spec §4.19). List order is part of the data:
## weighted picks walk the list with a strict cumulative comparison (DECISIONS G29).
##
## BE phase B3 (GDD §11.7): an island biome's entry also names the least ring it spawns in ([member min_ring]: "18
## (R1)", "8 (R2+)"), its group's size ([member group_min]-[member group_max]: a herd of 1-3, a pack of 2-4) and an
## optional follower kind with its count range (the Miner Brute's 0-2 Troglodyte Miners). DD's tables leave them at
## their defaults (any ring, alone, no followers).

## The enemy to spawn.
@export var template: EntityTemplate
## Relative weight (negative counts as 0).
@export var weight: float = 1.0
## BE (GDD §11.7): the least ring (0 = R0) this entry spawns in.
@export var min_ring: int = 0
## BE (GDD §11.7): the fewest creatures of this kind in one group (the leader included).
@export var group_min: int = 1
## BE (GDD §11.7): the most creatures of this kind in one group (the leader included).
@export var group_max: int = 1
## BE (GDD §11.7): the kind of the group's followers besides the leader's own kind (the Miner Brute's Troglodyte
## Miners), or null.
@export var followers: EntityTemplate
## BE (GDD §11.7): the fewest followers of [member followers].
@export var followers_min: int = 0
## BE (GDD §11.7): the most followers of [member followers].
@export var followers_max: int = 0
