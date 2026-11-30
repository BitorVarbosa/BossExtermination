class_name RingBands
extends RefCounted
## BE phase B3 (GDD §6.10 "Ring bands", §10.2): the island's level bands, which replace DD's floor bands (FloorBands
## keeps DD's ladder and its weighted picks for DD's run). A ring's band is WorldConfig.level_bands[ring] (Standard R0
## 1-2, R1 1-5, R2 5-9, R3 9-13; Expert adds R4 15-19); a cell's depth in its ring is (d - inner) / (outer - inner),
## the ring's inner and outer distances being WorldConfig.ring_bounds (the last ring ends at the coast radius). The
## spawn level itself is CreatureSpawns.depth_level (lerp, jitter, clamps). Pure; never instantiated.


## The level band of ring [param ring] in [param config] ((low, high)); FloorBands.NONE for a ring the config has no
## band for or without a config.
static func band_of(config: WorldConfig, ring: int) -> Vector2i:
	if config == null or ring < 0 or ring >= config.level_bands.size():
		return FloorBands.NONE
	return config.level_bands[ring]


## The inner distance of ring [param ring] in [param config] (0 for R0, else the boundary below it).
static func inner_of(config: WorldConfig, ring: int) -> float:
	if config == null or ring <= 0 or config.ring_bounds.is_empty():
		return 0.0
	return float(config.ring_bounds[mini(ring - 1, config.ring_bounds.size() - 1)])


## The outer distance of ring [param ring] in [param config] (its boundary; the coast radius for the last ring).
static func outer_of(config: WorldConfig, ring: int) -> float:
	if config == null:
		return 0.0
	if ring >= 0 and ring < config.ring_bounds.size():
		return float(config.ring_bounds[ring])
	return config.coast_radius


## The depth of a cell at distance [param distance] from the island's centre in ring [param ring] of [param config]
## (GDD §6.10 step 1), clamped to 0..1 (the noisy boundaries can put a cell a little outside its nominal ring).
static func depth(config: WorldConfig, ring: int, distance: float) -> float:
	return CreatureSpawns.depth_t(distance, inner_of(config, ring), outer_of(config, ring))


## The spawn level of a [param template] creature at [param distance] in ring [param ring] of [param config] (GDD
## §6.10, §10.10 step 3): CreatureSpawns.depth_level over the ring's band (one jitter draw on [param rng]).
static func spawn_level(rng: SeededRng, config: WorldConfig, ring: int, distance: float,
		template: EntityTemplate) -> int:
	return CreatureSpawns.depth_level(rng, band_of(config, ring), depth(config, ring, distance), template)
