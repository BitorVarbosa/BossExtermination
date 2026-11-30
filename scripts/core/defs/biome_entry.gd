class_name BiomeEntry
extends Resource
## A weighted biome candidate of a run config (dungeon_ai spec §2.10, §3.7). List order is part of the data: weighted
## picks walk the list with a strict cumulative comparison (DECISIONS G29).

## The candidate biome.
@export var biome: BiomeDef
## Relative weight (negative counts as 0).
@export var weight: float = 1.0
## Addition (DECISIONS CU30; ARCHITECTURE §35.3): the first floor number (1-based) this entry is drawn on; 0 or 1 =
## every floor. The deep biomes start deep in the Abyss's lists, so they appear only there.
@export var min_floor: int = 0


## Addition (DECISIONS CU30): true when this entry may be drawn on floor [param floor_number] (1-based).
func fits(floor_number: int) -> bool:
	return min_floor <= floor_number


## Addition (DECISIONS CU30): the entries of [param entries] that may be drawn on floor [param floor_number]
## (1-based), in their order. A list whose entries all fit comes back equal, so the weighted pick over it draws exactly
## as over the whole list.
static func fitting(entries: Array[BiomeEntry], floor_number: int) -> Array[BiomeEntry]:
	var out: Array[BiomeEntry] = []
	for entry: BiomeEntry in entries:
		if entry == null or entry.fits(floor_number):
			out.append(entry)
	return out
