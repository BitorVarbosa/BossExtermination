class_name AbyssRules
extends Resource
## The Abyss's numbers (DECISIONS AB3-AB9; ARCHITECTURE §24.3), data/abyss/abyss_rules.tres: its dungeon type, the
## stretches and landings, the landing purse and the bounties, and the three levers that make every floor harder than
## the last (AB5). Content: shared and never changed at run time; a floor's figures are built as an AbyssDepth.

## The Abyss's dungeon type (dungeon.abyss): Basic Ruins' generator, terrains, biomes and templates. Its hoard template
## and floor_count are never read (the content validator asks for both): the Abyss has no last floor (AB4).
@export var run_config: DungeonRunConfig
## Floors per stretch: the payday at the start covers the first, and each later stretch is another payday (AB9).
@export var stretch_floors: int = 5
## Every n-th floor is a landing: a purse and a rest on arrival, and a one-time bounty (AB6, AB7).
@export var landing_every: int = 5
## A landing's purse per floor number: 10 x 10 = 100 on floor 10 (AB6).
@export var landing_gold: int = 10
## A landing's one-time bounty per floor number: 20 x 10 = 200 for floor 10 (AB7).
@export var bounty_gold: int = 20
## One more enemy (on both ends of the spawn table's range) every n floors below the first (AB5).
@export var extra_enemy_every: int = 2
## The most enemies the depth ever adds (AB5).
@export var max_extra_enemies: int = 10
## The threat cap's base: a kind may spawn on floor d when its threat is at most base + per_floor x d (AB5).
@export var threat_base: int = 10
## The threat cap's growth per floor (AB5).
@export var threat_per_floor: int = 6
## Every floor enemy's max HP grows by this percent per floor below the first (AB5).
@export var hp_percent_per_floor: int = 6
## Every floor enemy's Attack grows by this percent per floor below the first (AB5).
@export var attack_percent_per_floor: int = 3
## Addition (DECISIONS CU6; ARCHITECTURE §35.3): from depth [member threat_floor_from] a kind also needs a threat of
## at least this percent of the depth's cap (AbyssDepth.min_threat), so the deep Abyss shows deep kinds. 0 = no floor.
@export var threat_floor_percent: int = 0
## See [member threat_floor_percent]: the first depth the floor applies to; 0 = never.
@export var threat_floor_from: int = 0
## Addition (DECISIONS CU67): the highest the floor rises (0 = no ceiling): past it every depth asks for kinds of at
## least this threat, so the deepest Abyss keeps the top tier to draw from (81, tier 6's first XP).
@export var threat_floor_top: int = 0


## The rules of floor [param floor_number] (1-based; below 1 counts as 1): the enemies the depth adds, the count range
## on the dungeon's first biome's table, the threat cap, the health and attack bonus, whether it is a landing.
func depth(floor_number: int) -> AbyssDepth:
	var d := AbyssDepth.new()
	var n := maxi(1, floor_number)
	d.floor_number = n
	@warning_ignore("integer_division")
	var extra := (n - 1) / maxi(1, extra_enemy_every)
	d.extra = clampi(extra, 0, maxi(0, max_extra_enemies))
	var base := _base_table()
	var fewest := maxi(0, base.min_enemies) if base != null else 4
	var most := maxi(fewest, base.max_enemies) if base != null else 8
	d.min_enemies = fewest + d.extra
	d.max_enemies = most + d.extra
	d.max_threat = threat_base + threat_per_floor * n
	# DECISIONS CU6: the floor under the cap, rounded up (a threat is a whole number).
	if threat_floor_from > 0 and threat_floor_percent > 0 and n >= threat_floor_from:
		d.min_threat = ceili(d.max_threat * threat_floor_percent / 100.0)
		if threat_floor_top > 0:
			d.min_threat = mini(d.min_threat, threat_floor_top)
	d.hp_percent = maxi(0, hp_percent_per_floor) * (n - 1)
	d.attack_percent = maxi(0, attack_percent_per_floor) * (n - 1)
	d.landing = is_landing(n)
	return d


## Addition (DECISIONS CU30, CU69): every enemy kind of the spawn tables floor [param floor_number] may draw from: the
## default and room biomes of the Abyss's lists that fit the floor (BiomeEntry.min_floor), each kind once, in list
## order. The threat window still decides which of them spawn (AbyssDepth.fits).
func kinds_at(floor_number: int) -> Array[EntityTemplate]:
	var out: Array[EntityTemplate] = []
	if run_config == null:
		return out
	var n := maxi(1, floor_number)
	var seen: Dictionary = {}
	for entry: BiomeEntry in run_config.biomes + run_config.room_biomes:
		if entry == null or entry.biome == null or entry.biome.spawn_table == null or not entry.fits(n):
			continue
		for spawn: SpawnEntry in entry.biome.spawn_table.enemies:
			if spawn != null and spawn.template != null and not seen.has(spawn.template):
				seen[spawn.template] = true
				out.append(spawn.template)
	return out


## True when [param floor_number] is a landing (5, 10, 15, ...).
func is_landing(floor_number: int) -> bool:
	return landing_every > 0 and floor_number >= landing_every and floor_number % landing_every == 0


## The 1-based stretch [param floor_number] belongs to: floors 1-5 are stretch 1, 6-10 stretch 2.
func stretch_of(floor_number: int) -> int:
	@warning_ignore("integer_division")
	return (maxi(1, floor_number) - 1) / maxi(1, stretch_floors) + 1


## True when [param floor_number] is the first floor of a stretch after the first (6, 11, 16, ...): going down to it
## charges another payday (AB9).
func starts_stretch(floor_number: int) -> bool:
	return floor_number > 1 and (floor_number - 1) % maxi(1, stretch_floors) == 0


## True when [param floor_number] is a stretch's last floor (5, 10, 15, ...): its stairs ask first (AB23).
func ends_stretch(floor_number: int) -> bool:
	return floor_number >= 1 and floor_number % maxi(1, stretch_floors) == 0


## The gold a landing on [param floor_number] puts into the purse (0 off a landing).
func landing_purse(floor_number: int) -> int:
	return maxi(0, landing_gold) * floor_number if is_landing(floor_number) else 0


## The one-time bounty of the landing [param floor_number] (0 off a landing).
func bounty_of(floor_number: int) -> int:
	return maxi(0, bounty_gold) * floor_number if is_landing(floor_number) else 0


## The first landing at or below [param floor_number] (that floor itself when it is one); 0 without landings.
func next_landing(floor_number: int) -> int:
	if landing_every <= 0:
		return 0
	@warning_ignore("integer_division")
	var steps := (maxi(1, floor_number) + landing_every - 1) / landing_every
	return steps * landing_every


## The landings deeper than [param from_floor] down to [param to_floor] (both floor numbers), shallowest first.
func landings_through(from_floor: int, to_floor: int) -> Array[int]:
	var out: Array[int] = []
	if landing_every <= 0:
		return out
	var landing := next_landing(maxi(0, from_floor) + 1)
	while landing <= to_floor:
		out.append(landing)
		landing += landing_every
	return out


# The default table the count range is read from: the first biome of the dungeon type (Basic Ruins' ruins).
func _base_table() -> SpawnTable:
	if run_config == null or run_config.biomes.is_empty():
		return null
	var entry := run_config.biomes[0]
	return entry.biome.spawn_table if entry != null and entry.biome != null else null
