class_name CreatureSpawns
extends RefCounted
## BE phase B3 (GDD §10.10, §11.7, §11.8, §6.10): the creature rules the WorldBuilder's creature step (B4) applies when
## it places the island's creatures, as pure helpers over a spawn table and a stream it passes in (the `spawn` stream:
## every draw below is documented, so the stream's alignment never depends on the caller). Never instantiated.
## - [method pick]: the kind of a cell (step 2): one weighted draw among the entries whose level range meets the cell's
##   ring band, whose [member SpawnEntry.min_ring] the ring reaches, and, in R0, only the non-hostile ones.
## - [method depth_level]: its level (step 3): round(lerp(band low, band high, t)) plus a jitter of -1, 0 or +1 (one
##   draw), clamped to the band and the kind's range; [method top_level] for fixed guardians and SLAY champions.
## - [method may_be_champion] and the champion roll (step 4): Hostile, roaming, non-Minion kinds; the chance is the
##   ring's (WorldConfig.champion_chances), drawn by B4; Champions.promote applies the layer.
## - [method group_size], [method follower_count], [method follower_cells], [method join_group]: the groups (step 5).

## GDD §10.10: followers stand within this Chebyshev distance of their leader.
const FOLLOWER_RADIUS := 2


## The entries of [param table] a cell of ring [param ring] with level band [param band] may draw (the class
## description), in the table's order; empty without a table.
static func candidates(table: SpawnTable, band: Vector2i, ring: int) -> Array[SpawnEntry]:
	var out: Array[SpawnEntry] = []
	if table == null:
		return out
	for entry: SpawnEntry in table.enemies:
		if entry == null or entry.template == null or entry.min_ring > ring:
			continue
		if not Levels.fits(entry.template, band):
			continue
		if ring == 0 and _hostile(entry.template):
			continue
		out.append(entry)
	return out


## The entry a cell draws (GDD §10.10 step 2): one weighted pick on [param rng] among [method candidates] (their
## authored weights), or null without a draw when none qualifies.
static func pick(rng: SeededRng, table: SpawnTable, band: Vector2i, ring: int) -> SpawnEntry:
	var pool := candidates(table, band, ring)
	if pool.is_empty() or rng == null:
		return null
	return Weighted.pick_entry(rng, pool) as SpawnEntry


## The depth of a cell at [param distance] from the island's centre in a ring from [param inner] to [param outer]
## (GDD §6.10 step 1): (distance - inner) / (outer - inner), clamped to 0..1.
static func depth_t(distance: float, inner: float, outer: float) -> float:
	if outer <= inner:
		return 0.0
	return clampf((distance - inner) / (outer - inner), 0.0, 1.0)


## The level of a [param template] creature at depth [param t] of a ring with level band [param band] (GDD §6.10,
## §10.10 step 3): round(lerp(band low, band high, t)) plus a jitter of -1, 0 or +1 (always one draw on [param rng]),
## clamped to the band and then to the kind's level range (FloorBands.overlap). The band's own clamp without a range.
static func depth_level(rng: SeededRng, band: Vector2i, t: float, template: EntityTemplate) -> int:
	var jitter := rng.next_int(-1, 2) if rng != null else 0
	var level := roundi(lerpf(float(band.x), float(band.y), clampf(t, 0.0, 1.0))) + jitter
	level = clampi(level, band.x, band.y)
	var fit := FloorBands.overlap(template, band)
	if fit != FloorBands.NONE:
		level = clampi(level, fit.x, fit.y)
	return maxi(1, level)


## The level of a fixed guardian or a SLAY champion (GDD §6.10): the ring band's top, clamped to the kind's range. No
## draw.
static func top_level(band: Vector2i, template: EntityTemplate) -> int:
	var fit := FloorBands.overlap(template, band)
	if fit != FloorBands.NONE:
		return fit.y
	if template != null and template.level_max > 0:
		return clampi(band.y, template.level_min, template.level_max)
	return maxi(1, band.y)


## True when a [param template] creature placed by the spawn step may roll Champion (GDD §11.8): Hostile, able to
## move and not a Minion. Fixed creatures, summons, director spawns and
## Illuminated creatures never roll; B4 never asks for them.
static func may_be_champion(template: EntityTemplate) -> bool:
	if template == null or not template.can_move or template.rank == Enums.Rank.MINION:
		return false
	return _hostile(template)


## The size of [param entry]'s group, its leader included (GDD §11.7): group_min..group_max, one draw on [param rng]
## only when they differ.
static func group_size(rng: SeededRng, entry: SpawnEntry) -> int:
	if entry == null:
		return 0
	var low := maxi(1, entry.group_min)
	var high := maxi(low, entry.group_max)
	if high == low or rng == null:
		return low
	return rng.next_int(low, high + 1)


## How many [member SpawnEntry.followers] join [param entry]'s group (GDD §11.7): followers_min..followers_max, one
## draw on [param rng] only when they differ; 0 without a follower kind.
static func follower_count(rng: SeededRng, entry: SpawnEntry) -> int:
	if entry == null or entry.followers == null:
		return 0
	var low := maxi(0, entry.followers_min)
	var high := maxi(low, entry.followers_max)
	if high == low or rng == null:
		return low
	return rng.next_int(low, high + 1)


## Up to [param count] cells around [param leader_cell] of [param dfloor] where followers stand (GDD §10.10 step 5):
## free cells within Chebyshev [constant FOLLOWER_RADIUS], ring 1 in Dir8.ALL8 order, then ring 2 in row-major
## order; [param allowed] ([code]func(cell: Vector2i) -> bool[/code], optional) may refuse a cell (a reserved site
## cell). No draw.
static func follower_cells(dfloor: WorldMap, leader_cell: Vector2i, count: int,
		allowed: Callable = Callable()) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if dfloor == null or count <= 0:
		return out
	var ring_cells: Array[Vector2i] = []
	for d: Vector2i in Dir8.ALL8:
		ring_cells.append(leader_cell + d)
	for dy in range(-FOLLOWER_RADIUS, FOLLOWER_RADIUS + 1):
		for dx in range(-FOLLOWER_RADIUS, FOLLOWER_RADIUS + 1):
			if maxi(absi(dx), absi(dy)) == FOLLOWER_RADIUS:
				ring_cells.append(leader_cell + Vector2i(dx, dy))
	for c: Vector2i in ring_cells:
		if out.size() >= count:
			break
		if not dfloor.in_bounds(c) or not dfloor.is_free(c):
			continue
		if allowed.is_valid() and not allowed.call(c):
			continue
		out.append(c)
	return out


## Makes [param leader] and [param members] one group (GDD §11.1): every one's group_id is the leader's entity id.
static func join_group(leader: Entity, members: Array[Entity]) -> void:
	if leader == null:
		return
	leader.group_id = leader.id
	for e: Entity in members:
		if e != null:
			e.group_id = leader.id


# True when [param template]'s behaviour hunts on sight (a Hostile; a template without a behaviour is not a creature).
static func _hostile(template: EntityTemplate) -> bool:
	return template != null and template.behavior != null and template.behavior.hostile_on_sight()
