class_name PartyPlacement
extends RefCounted
## Where the members arrive on a floor (DECISIONS GU22; ARCHITECTURE §20.6): the free cells nearest the hero, its
## neighbours in Dir8 order first, then each ring outward in reading order (y, then x). Pure and deterministic; the
## stairs and the exit door are left free while other cells remain, so the hero can still leave or go down.

## Proposed: the farthest ring searched (a floor with no free cell this close has no room for the party).
const MAX_RING := 8


## Up to [param count] free cells (DungeonFloor.is_free) around [param around] on [param dfloor], nearest first: the
## eight neighbours in Dir8.ALL8 order, then the rings at Chebyshev distance 2, 3, … in reading order. Cells holding
## a feature (the stairs, the exit door) come only after every other free cell of the search. Fewer when the floor
## has no more room.
static func arrival_cells(dfloor: DungeonFloor, around: Vector2i, count: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if dfloor == null or count <= 0:
		return out
	var featured: Array[Vector2i] = []
	for c: Vector2i in _candidates(around):
		if out.size() >= count:
			break
		if not dfloor.is_free(c):
			continue
		if dfloor.occupancy.feature_at(c) != null:
			featured.append(c)
			continue
		out.append(c)
	for c: Vector2i in featured:
		if out.size() >= count:
			break
		out.append(c)
	return out


# The search order: Dir8 neighbours, then each ring in reading order.
static func _candidates(around: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for d: Vector2i in Dir8.ALL8:
		cells.append(around + d)
	for ring: int in range(2, MAX_RING + 1):
		for dy: int in range(-ring, ring + 1):
			for dx: int in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) == ring:
					cells.append(around + Vector2i(dx, dy))
	return cells
