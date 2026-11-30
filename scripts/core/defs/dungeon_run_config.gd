class_name DungeonRunConfig
extends Definition
## Everything that defines a dungeon type (dungeon_ai spec §2.10, content spec §4.22). Its [member Definition.id] is
## part of the visited-dungeon id ([code]<config>#<seed>[/code], DECISIONS S6), so it never changes once shipped.
## Unity's prefabs become EntityTemplates; the stash, hoard and pile templates are new (DECISIONS G22, G24, G30).

## BSP generator parameters.
@export var generator: GeneratorConfig
## Terrain of the generator's wall cells (index 0).
@export var wall_terrain: TerrainDef
## Terrain of the generator's floor cells (index 1).
@export var floor_terrain: TerrainDef
## Weighted candidates for the run-wide default biome, rolled once on the [code]biome[/code] stream.
@export var biomes: Array[BiomeEntry] = []
## Chance per non-entrance room to roll a biome override (0..1).
@export var room_biome_chance: float = 0.0
## Weighted biome override candidates for rooms.
@export var room_biomes: Array[BiomeEntry] = []
## Number of floors (at least 1); the last one holds the hoard chest.
@export var floor_count: int = 2
## The stairs down (every floor but the last).
@export var stairs_template: EntityTemplate
## The exit door beside the arrival point of every floor (DECISIONS G30).
@export var exit_template: EntityTemplate
## The stash chest on floor 0 (DECISIONS G24).
@export var stash_template: EntityTemplate
## The hoard chest in the final floor's farthest room (DECISIONS G30).
@export var hoard_template: EntityTemplate
## The item pile left by drops and loot (DECISIONS G22).
@export var pile_template: EntityTemplate
## Addition (DECISIONS CU5; ARCHITECTURE §35.3): a dungeon run's threat cap: on floor d (1, 2, ...) a kind spawns
## only when its threat (its XP value) is at most [member threat_cap_base] + [member threat_cap_per_floor] x d
## ([method threat_cap]). Both 0 = no cap (every kind on every floor, the port's rule). The Abyss keeps its own cap
## (AbyssRules), and bouts are not dungeon runs.
@export var threat_cap_base: int = 0
## See [member threat_cap_base].
@export var threat_cap_per_floor: int = 0
## Addition (DECISIONS AT25, milestone 17 step 4): a dungeon run's floor enemies' Max Health bonus in percent per floor
## after the first (floor d: + this x (d - 1)), as the Abyss's AB5 scales its floors: a hero levels up inside a run
## (two points and its class's growth a level), so a deeper floor's enemies grow with it. 0 = none (the port's rule).
## The Abyss keeps its own (AbyssRules), and bouts are not dungeon runs.
@export var hp_percent_per_floor: int = 0
## Addition (DECISIONS AT26, milestone 17 step 4, the user's request of 2026-11-04): a dungeon run's floor population
## times this: both ends of the default table's enemy count and its loose chests, a weekend daily's extras included
## (Spawner.populate), so a floor of twice the rooms (the run's generator) keeps today's density. 1 = the port's
## counts; the Abyss (its depth's counts) and bouts are not scaled.
@export var spawn_scale: int = 1
## Addition (DECISIONS LV7, LV8; ARCHITECTURE §41.3): the daily ladder's monster levels, one band
## ([code]Vector2i(lowest, highest)[/code]) per floor: (1, 5), (7, 11), (17, 21), (26, 30), (29, 33), (37, 41) for a
## weekday's six floors, then (40, 44), (42, 46) and (45, 48) for a weekend's floors 7 to 9 (floor 9's boss is step
## 3's). Empty = no bands (the old threat caps, a test's small config). Read through FloorBands; the threat caps
## ([member threat_cap_base], [member threat_cap_per_floor]) and [member hp_percent_per_floor] retire with them (0 in
## the shipped type).
@export var floor_bands: Array[Vector2i] = []
## Addition (DECISIONS LV12; ARCHITECTURE §41.3): true when this type's random runs take their bands from the party's
## level (LevelRules.random_bands, with as many floors) instead of [member floor_bands]; its dailies always climb the
## ladder.
@export var bands_by_party: bool = false


## Addition (DECISIONS CU5): the threat cap of floor [param floor_number] (1-based; below 1 counts as 1), or -1 for no
## cap (both numbers 0).
func threat_cap(floor_number: int) -> int:
	if threat_cap_base <= 0 and threat_cap_per_floor <= 0:
		return -1
	return maxi(0, threat_cap_base) + maxi(0, threat_cap_per_floor) * maxi(1, floor_number)
