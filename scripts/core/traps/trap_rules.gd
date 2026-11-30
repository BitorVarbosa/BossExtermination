class_name TrapRules
extends Definition
## The numbers and kinds of the traps (DECISIONS FR7 to FR11; ARCHITECTURE §37.2), data/traps/traps_rules.tres,
## referenced by GameConfig.traps (null = no traps: every floor is as without them). How many a floor takes is its
## default biome's (BiomeDef.traps); this holds the five kinds, how near a sneaking party spots one, how far from the
## spawn one may lie and the floor area those counts are given for. Content: shared and never changed at run time.

## The rules' stable id.
const ID := &"traps.rules"

## The kinds, in draw order (FR11).
@export var kinds: Array[TrapDef] = []
## How near (Chebyshev, in line of sight) a member of a sneaking party spots a hidden trap (FR9).
@export var spot_range: int = 2
## The fewest steps between the spawn and a trap (FR8).
@export var spawn_steps: int = 4
## The floor area (cells) whose count BiomeDef.traps is (FR7: 40 x 40); a floor scales it by its own area.
@export var area_basis: int = 1600


## How many traps a floor of [param area] cells takes when its default biome lists [param biome_traps] (FR7): the
## biome's count scaled by the area, rounded up (1, 2 and 2 on the Abyss's 28 x 28); 0 for none.
func count_for(biome_traps: int, area: int) -> int:
	if biome_traps <= 0 or area <= 0 or area_basis <= 0:
		return 0
	@warning_ignore("integer_division")
	return (biome_traps * area + area_basis - 1) / area_basis


## The kind of [param effect], or null.
func kind_of(effect: TrapDef.Effect) -> TrapDef:
	for def: TrapDef in kinds:
		if def != null and def.effect == effect:
			return def
	return null
