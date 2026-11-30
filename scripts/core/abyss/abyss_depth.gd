class_name AbyssDepth
extends RefCounted
## One Abyss floor's rules (DECISIONS AB5, AB6, AB16; ARCHITECTURE §24.4), built by AbyssRules.depth: how many enemies
## the depth adds to a spawn table's range, the threat cap that decides which kinds may spawn, the health and attack
## bonus of the floor's enemies, and whether the floor is a landing. Pure numbers: it draws nothing.

## The floor, 1-based.
var floor_number: int = 1
## The enemies the depth adds to both ends of a spawn table's count range.
var extra: int = 0
## The count range on the dungeon's first biome's table (the Abyss screen's figures; the spawner uses each floor's own
## default table with [member extra]).
var min_enemies: int = 4
## See [member min_enemies].
var max_enemies: int = 8
## A kind may spawn when its threat (its XP value) is at most this.
var max_threat: int = 16
## Addition (DECISIONS CU6): and at least this (AbyssRules.threat_floor_percent of the cap from its first depth); 0 =
## no floor.
var min_threat: int = 0
## Every floor enemy's max HP bonus in percent.
var hp_percent: int = 0
## Every floor enemy's Attack bonus in percent.
var attack_percent: int = 0
## True on a landing (every 5th floor).
var landing: bool = false


## The threat of [param template]: its XP value, as the Colosseum weighs it (CO2); 0 for null.
static func threat_of(template: EntityTemplate) -> int:
	return template.xp_reward if template != null else 0


## True when [param template] may spawn on this floor: its threat is within the cap and, from the floor's depth on
## (CU6), at least [member min_threat].
func fits(template: EntityTemplate) -> bool:
	return template != null and threat_of(template) <= max_threat and threat_of(template) >= min_threat


## The fewest enemies [param table] spawns on this floor: its own fewest plus [member extra].
func fewest(table: SpawnTable) -> int:
	return (maxi(0, table.min_enemies) if table != null else 0) + extra


## The most enemies [param table] spawns on this floor: its own most (never below its fewest) plus [member extra].
func most(table: SpawnTable) -> int:
	if table == null:
		return extra
	return maxi(maxi(0, table.min_enemies), table.max_enemies) + extra


## The entries of [param entries] (SpawnEntry) whose template fits the cap, in their order.
func fitting(entries: Array[SpawnEntry]) -> Array[SpawnEntry]:
	var out: Array[SpawnEntry] = []
	for entry: SpawnEntry in entries:
		if entry != null and fits(entry.template):
			out.append(entry)
	return out
