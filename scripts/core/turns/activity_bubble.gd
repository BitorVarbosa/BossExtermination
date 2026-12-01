class_name ActivityBubble
extends RefCounted
## BE phase B3 (GDD §4.10 "Activity bubble", §11.4, §18.5, §18.8): picks the actors of each round. At the round's
## snapshot (GDD §4.1 step 3) the members are the turn takers within Chebyshev [member radius] (24) of the hero's
## cell, found through Occupancy's 8 × 8 buckets (the 49 × 49 box, then a Chebyshev filter: about 40-50 actors instead
## of every creature of the island), in Scheduler order (initiative descending, then spawn order). The others are
## frozen: no tick, no decision, no regeneration; cooldowns are absolute rounds and simply expire.
##
## Settling (GDD §11.4): a creature that was a member at the previous snapshot and is not one now, and that is engaged,
## fleeing or evading, settles where it stands (Leash.settle: unprovoked, unaware, evade ended, harmful conditions
## cleared, HP full); it is then at least 25 cells from the hero, so this is never seen. Bosses, director hunters and
## structures never settle. A creature only engages inside the bubble, so the previous members are the only candidates.
##
## WorldSession owns one bubble per run and calls [method snapshot] at step 3 instead of Scheduler.ordered; the far-
## mover step of the director hunters outside it is FarMover.advance (the world phase). Run state only.

## GDD §4.10: the bubble's radius (WorldConfig.bubble_radius).
const RADIUS := 24

# The packed sort key's ranges (BE phase B7b): initiatives within ±2^19, spawn sequences and ids below 2^21.
const _INITIATIVE_SPAN := 1 << 19
const _FIELD_SPAN := 1 << 21

## The bubble's radius (Chebyshev, from the hero's cell); WorldSession sets it from WorldConfig.bubble_radius.
var radius: int = RADIUS

# The members of the last snapshot, in their order (the settling candidates of the next one).
var _members: Array[Entity] = []
# The same members as a set, for [method is_inside].
var _inside: Dictionary[Entity, bool] = {}


## Proposed: a bubble of [param bubble_radius].
func _init(bubble_radius: int = RADIUS) -> void:
	radius = bubble_radius


## The round's actors (the class description): the members of [param scheduler] on [param dfloor] within
## [member radius] of [param hero_cell], in Scheduler order; the previous members that left it settle first. The hero
## is never a member (it is no turn taker).
func snapshot(dfloor: WorldMap, scheduler: Scheduler, hero_cell: Vector2i) -> Array[Entity]:
	var found := _members_unsorted(dfloor, scheduler, hero_cell, radius)
	# BE phase D1 (GDD §18.8): the same members as the last snapshot (most rounds) keep its order: the order is a pure
	# function of the set (initiative, spawn sequence, id never change), so the sort is skipped.
	if found.size() == _members.size():
		var same := true
		for e: Entity in found:
			if not _inside.has(e):
				same = false
				break
		if same:
			return _members
	var actors := _sorted(found)
	var now: Dictionary[Entity, bool] = {}
	for e: Entity in actors:
		now[e] = true
	for e: Entity in _members:
		if not now.has(e) and e.is_alive():
			Leash.settle(e)
	_members = actors
	_inside = now
	return actors


## True when [param e] was a member at the last snapshot.
func is_inside(e: Entity) -> bool:
	return e != null and _inside.has(e)


## The members of the last snapshot, in order (a new array).
func members() -> Array[Entity]:
	var out: Array[Entity] = []
	out.assign(_members)
	return out


## Forgets the last snapshot (a new map, the end of the run): nobody settles at the next one.
func clear() -> void:
	_members.clear()
	_inside.clear()


## The turn takers of [param scheduler] (a brain, or a boss structure: B7a, its aura ticks on its turn) standing on
## [param dfloor] within Chebyshev [param bubble_radius] of
## [param center], living, in Scheduler order (initiative descending, then spawn sequence, then id). Pure.
## BE phase D1 (GDD §18.8): read from the scheduler's own list (a couple of hundred takers on the island, against every
## prop, pile and creature of the box's 49 buckets): the takers within the box that stand on [param dfloor]
## (Occupancy.has), the same set as Occupancy.within's filtered, then sorted as before, so the order is unchanged.
static func members_of(dfloor: WorldMap, scheduler: Scheduler, center: Vector2i, bubble_radius: int) -> Array[Entity]:
	return _sorted(_members_unsorted(dfloor, scheduler, center, bubble_radius))


# BE phase D1: [method members_of]'s members in the scheduler's registration order (not sorted yet).
static func _members_unsorted(dfloor: WorldMap, scheduler: Scheduler, center: Vector2i,
		bubble_radius: int) -> Array[Entity]:
	var out: Array[Entity] = []
	if dfloor == null or scheduler == null or bubble_radius < 0:
		return out
	var occupancy := dfloor.occupancy
	for e: Entity in scheduler.takers():
		if e == null:
			continue
		var c := e.cell
		if absi(c.x - center.x) > bubble_radius or absi(c.y - center.y) > bubble_radius:
			continue
		if e.is_alive() and (e.brain != null or e.is_structure()) and occupancy.has(e):
			out.append(e)
	return out


# BE phase B7b (GDD §18.8): [param actors] in [method _before]'s order. Each member's order is packed into one
# integer key (initiative descending, then spawn sequence, then id) and the keys are sorted natively, a few times
# faster than a scripted comparator over a hundred members; the comparator sorts when a value does not fit the key.
static func _sorted(actors: Array[Entity]) -> Array[Entity]:
	var keys := PackedInt64Array()
	var by_key: Dictionary[int, Entity] = {}
	for e: Entity in actors:
		# Scheduler.initiative_of, inline (D1).
		var initiative := e.template.initiative if e.template != null else 0
		if absi(initiative) >= _INITIATIVE_SPAN or e.spawn_seq < 0 or e.spawn_seq >= _FIELD_SPAN or e.id < 0 \
				or e.id >= _FIELD_SPAN:
			actors.sort_custom(_before)
			return actors
		var key := ((_INITIATIVE_SPAN - initiative) << 42) | (e.spawn_seq << 21) | e.id
		keys.append(key)
		by_key[key] = e
	keys.sort()
	var out: Array[Entity] = []
	for key: int in keys:
		out.append(by_key[key])
	return out


# The Scheduler's order: higher initiative first, then lower spawn sequence, then lower id.
static func _before(a: Entity, b: Entity) -> bool:
	var initiative_a := Scheduler.initiative_of(a)
	var initiative_b := Scheduler.initiative_of(b)
	if initiative_a != initiative_b:
		return initiative_a > initiative_b
	if a.spawn_seq != b.spawn_seq:
		return a.spawn_seq < b.spawn_seq
	return a.id < b.id
