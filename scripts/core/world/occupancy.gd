class_name Occupancy
extends RefCounted
## Which entities stand on each cell of one floor, in arrival order (dungeon_ai spec §2.14; ARCHITECTURE §5.2). A cell
## may hold several (a corpse, a pile, the stairs, a living enemy), and only living blockers occupy it (DECISIONS G17).
## [method move] is the only way an entity changes cell, so the entity's cell and this map never disagree (README
## D10, entities spec Q12): the map also remembers where it put each entity, and a cell changed behind its back is
## reported as a programmer error instead of leaving a ghost entry. Cell lists are only looked up, never iterated in
## key order, so dictionary order never feeds gameplay (ARCHITECTURE §6.4).
##
## BE phase B3 (GDD §18.5, §18.8): it also keeps every entity in an 8 × 8-cell spatial bucket, so the activity bubble
## (ActivityBubble) and the creature rules that look around a cell (group alerts, roam goals) read the buckets that
## overlap a box instead of scanning the whole island. [method in_box] walks the buckets in row-major order and each
## bucket in arrival order, so its result never depends on dictionary order either.

## BE phase B3: the side of a spatial bucket, in cells (GDD §18.8).
const BUCKET := 8
# BE phase B3: the shift that turns a cell coordinate into its bucket's (BUCKET = 1 << 3; an arithmetic shift, so
# negative cells floor correctly).
const _BUCKET_SHIFT := 3

# Cell -> the Array[Entity] standing there, in arrival order. Empty lists are erased.
var _by_cell: Dictionary[Vector2i, Array] = {}
# Entity -> the cell it was placed on, in placement order (a move keeps an entity's position in this order).
var _cell_of: Dictionary[Entity, Vector2i] = {}
# BE phase B3: bucket coordinate -> the Array[Entity] whose cell lies in it, in arrival order. Empty lists are erased.
var _buckets: Dictionary[Vector2i, Array] = {}


## Adds [param e] at its current cell, after the entities already there. Already on that cell: ignored. Already on
## another cell (its cell was changed without [method move]): a programmer error, and it is moved to its cell.
func add(e: Entity) -> void:
	if e == null:
		return
	if _cell_of.has(e):
		var placed: Vector2i = _cell_of[e]
		if placed == e.cell:
			return
		push_error("Occupancy.add: entity #%d is listed on %s but its cell is %s (use Occupancy.move)"
				% [e.id, placed, e.cell])
		_take_out(e, placed)
	_put_in(e, e.cell)
	_cell_of[e] = e.cell


## Removes [param e] from the cell it was placed on (a no-op when it is not on this floor). A cell changed without
## [method move] is reported (programmer error); the entry is removed anyway.
func remove(e: Entity) -> void:
	if e == null or not _cell_of.has(e):
		return
	var placed: Vector2i = _cell_of[e]
	if placed != e.cell:
		push_error("Occupancy.remove: entity #%d is listed on %s but its cell is %s (use Occupancy.move)"
				% [e.id, placed, e.cell])
	_take_out(e, placed)
	_cell_of.erase(e)


## Moves [param e] to [param to_cell]: it leaves the cell it was placed on, [member Entity.cell] is set and it arrives
## last on the new cell. The only way an entity changes cell on a floor. An entity not on this floor is placed at
## [param to_cell] (a floor arrival).
func move(e: Entity, to_cell: Vector2i) -> void:
	if e == null:
		return
	if _cell_of.has(e):
		var placed: Vector2i = _cell_of[e]
		if placed == to_cell:
			e.cell = to_cell
			return
		_take_out(e, placed)
	e.cell = to_cell
	_put_in(e, to_cell)
	_cell_of[e] = to_cell


## Every entity on [param c] (corpses, piles and features included), in arrival order; a new array.
func at(c: Vector2i) -> Array[Entity]:
	var out: Array[Entity] = []
	if _by_cell.has(c):
		out.assign(_by_cell[c])
	return out


## BE phase D1 (GDD §18.8): true when no entity stands on [param c] (no copy of a list: the view's pass over its box
## asks it for every visible cell).
func is_empty_at(c: Vector2i) -> bool:
	return not _by_cell.has(c)


## The first living entity on [param c] that blocks it (Entity.blocks_cell), skipping [param ignore]; null when the
## cell is not blocked. Corpses, piles, the stairs and the exit door never block (G17).
func blocker_at(c: Vector2i, ignore: Entity = null) -> Entity:
	if not _by_cell.has(c):
		return null
	for e: Entity in _by_cell[c]:
		if e != ignore and e.blocks_cell():
			return e
	return null


## The first living combatant on [param c] (Entity.is_combatant), or null.
func combatant_at(c: Vector2i) -> Entity:
	if not _by_cell.has(c):
		return null
	for e: Entity in _by_cell[c]:
		if e.is_combatant():
			return e
	return null


## The first corpse on [param c], or null.
func corpse_at(c: Vector2i) -> Entity:
	if not _by_cell.has(c):
		return null
	for e: Entity in _by_cell[c]:
		if e.is_corpse():
			return e
	return null


## The living item pile on [param c] (Entity.is_pile; ItemPiles keeps at most one per cell), or null.
func pile_at(c: Vector2i) -> Entity:
	if not _by_cell.has(c):
		return null
	for e: Entity in _by_cell[c]:
		if e.is_pile():
			return e
	return null


## The stairs or the exit door on [param c] (Entity.is_feature), or null.
func feature_at(c: Vector2i) -> Entity:
	if not _by_cell.has(c):
		return null
	for e: Entity in _by_cell[c]:
		if e.is_feature():
			return e
	return null


## The first living interactable on [param c] (interact other than NONE: a chest, the stash, the stairs, the exit
## door), or null.
func interactable_at(c: Vector2i) -> Entity:
	if not _by_cell.has(c):
		return null
	for e: Entity in _by_cell[c]:
		if e.is_alive() and e.interact != Enums.InteractKind.NONE:
			return e
	return null


## BE phase B7b (GDD §18.8): the first living hazard on [param c] (Entity.hazard), or null, without copying the cell's
## list (Hazards.at and the roam paths ask it for every actor and step).
func hazard_at(c: Vector2i) -> Entity:
	if not _by_cell.has(c):
		return null
	for e: Entity in _by_cell[c]:
		if e != null and e.hazard != null and e.is_alive():
			return e
	return null


## Proposed: the first living sight-blocking entity on [param c] (Entity.sight_blocking), or null; what
## WorldMap.blocks_sight asks without copying the cell's list.
func sight_blocker_at(c: Vector2i) -> Entity:
	if not _by_cell.has(c):
		return null
	for e: Entity in _by_cell[c]:
		if e.sight_blocking():
			return e
	return null


## Proposed: true when [param e] stands on this floor.
func has(e: Entity) -> bool:
	return e != null and _cell_of.has(e)


## Proposed: the number of entities on this floor (every life state).
func count() -> int:
	return _cell_of.size()


## Proposed: every entity on this floor in placement order (a move keeps an entity's place); a new array.
## WorldMap.apply_view marks the seen ones from it.
func entities() -> Array[Entity]:
	var out: Array[Entity] = []
	out.assign(_cell_of.keys())
	return out


## BE phase B3 (GDD §18.8): the bucket coordinate of [param c] (its cell divided by [constant BUCKET], floored).
static func bucket_of(c: Vector2i) -> Vector2i:
	return Vector2i(c.x >> _BUCKET_SHIFT, c.y >> _BUCKET_SHIFT)


## BE phase B3 (GDD §18.8): every entity (any life state) whose cell lies inside [param box], from the buckets that
## overlap it: the buckets in row-major order, each in arrival order. A new array; empty for an empty box.
func in_box(box: Rect2i) -> Array[Entity]:
	var out: Array[Entity] = []
	if box.size.x <= 0 or box.size.y <= 0:
		return out
	var first := bucket_of(box.position)
	var last := bucket_of(box.end - Vector2i.ONE)
	for by in range(first.y, last.y + 1):
		for bx in range(first.x, last.x + 1):
			var key := Vector2i(bx, by)
			if not _buckets.has(key):
				continue
			for e: Entity in _buckets[key]:
				if box.has_point(e.cell):
					out.append(e)
	return out


## BE phase B3 (GDD §4.10, §11.1): every entity within Chebyshev [param radius] of [param center] ([method in_box] of
## the (2 × radius + 1)-cell square, in its order).
func within(center: Vector2i, radius: int) -> Array[Entity]:
	if radius < 0:
		var none: Array[Entity] = []
		return none
	return in_box(Rect2i(center - Vector2i(radius, radius), Vector2i(2 * radius + 1, 2 * radius + 1)))


## BE phase D1 (GDD §18.8): the dynamic blockers of [param window] as Pathfinder reads them (Pathfinder.mask_of: one
## byte per window cell, row-major, 1 blocked, 2 free), written straight from the buckets that overlap it: the cells of
## the living blocking entities (Entity.blocks_cell) other than [param ignore] and, with [param with_hazards], of the
## living hazards (Entity.hazard). The bytes Pathfinder.mask_of gives for the same cells, without the cell list.
func blocker_mask(window: Rect2i, ignore: Entity = null, with_hazards: bool = false) -> PackedByteArray:
	var mask := PackedByteArray()
	if window.size.x <= 0 or window.size.y <= 0:
		return mask
	mask.resize(window.size.x * window.size.y)
	mask.fill(2)
	var first := bucket_of(window.position)
	var last := bucket_of(window.end - Vector2i.ONE)
	var wx := window.position.x
	var wy := window.position.y
	var ww := window.size.x
	var end_x := window.end.x
	var end_y := window.end.y
	for by in range(first.y, last.y + 1):
		for bx in range(first.x, last.x + 1):
			var found: Variant = _buckets.get(Vector2i(bx, by))
			if found == null:
				continue
			for e: Entity in found:
				var c := e.cell
				if c.x < wx or c.y < wy or c.x >= end_x or c.y >= end_y or e == ignore:
					continue
				# Entity.blocks_cell and Entity.is_alive, inline.
				if e.life != Enums.LifeState.ALIVE:
					continue
				if e.blocks_movement or (with_hazards and e.hazard != null):
					mask[(c.y - wy) * ww + c.x - wx] = 1
	return mask


## BE phase D1 (GDD §18.8, §11.3): true when a living POI prop (Entity.is_poi), structure (Entity.is_structure) or chest
## (Enums.InteractKind.CHEST) stands within Chebyshev [param radius] of [param center]: the keep-clear rule of a roam
## goal (Roaming.is_goal_ok), read from the buckets without the list [method within] builds.
func has_site_near(center: Vector2i, radius: int) -> bool:
	if radius < 0:
		return false
	var x0 := center.x - radius
	var y0 := center.y - radius
	var x1 := center.x + radius
	var y1 := center.y + radius
	for by in range(y0 >> _BUCKET_SHIFT, (y1 >> _BUCKET_SHIFT) + 1):
		for bx in range(x0 >> _BUCKET_SHIFT, (x1 >> _BUCKET_SHIFT) + 1):
			var found: Variant = _buckets.get(Vector2i(bx, by))
			if found == null:
				continue
			for e: Entity in found:
				var c := e.cell
				if c.x < x0 or c.y < y0 or c.x > x1 or c.y > y1 or e.life != Enums.LifeState.ALIVE:
					continue
				if e.poi_def != null or e.structure_def != null or e.interact == Enums.InteractKind.CHEST:
					return true
	return false


## BE phase B3: the number of non-empty buckets (tests).
func bucket_count() -> int:
	return _buckets.size()


# Appends [param e] to the list of [param c], creating it, and to [param c]'s bucket (BE phase B3).
# BE phase D1 (GDD §18.8): without a membership scan: [method add] and [method move] call it only for an entity that
# is on no list (never placed, or just taken out by [method _take_out]).
func _put_in(e: Entity, c: Vector2i) -> void:
	var list: Variant = _by_cell.get(c)
	if list == null:
		var fresh: Array[Entity] = [e]
		_by_cell[c] = fresh
	else:
		(list as Array).append(e)
	var key := Vector2i(c.x >> _BUCKET_SHIFT, c.y >> _BUCKET_SHIFT)
	var members: Variant = _buckets.get(key)
	if members == null:
		var bucket: Array[Entity] = [e]
		_buckets[key] = bucket
	else:
		(members as Array).append(e)


# Takes [param e] out of the list of [param c], erasing the list when it empties, and out of [param c]'s bucket.
# BE phase D1 (GDD §18.8): one lookup per dictionary (get), the bucket key inline.
func _take_out(e: Entity, c: Vector2i) -> void:
	var key := Vector2i(c.x >> _BUCKET_SHIFT, c.y >> _BUCKET_SHIFT)
	var members: Variant = _buckets.get(key)
	if members != null:
		var bucket: Array = members
		bucket.erase(e)
		if bucket.is_empty():
			_buckets.erase(key)
	var found: Variant = _by_cell.get(c)
	if found == null:
		return
	var list: Array = found
	list.erase(e)
	if list.is_empty():
		_by_cell.erase(c)
