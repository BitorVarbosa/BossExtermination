class_name Occupancy
extends RefCounted
## Which entities stand on each cell of one floor, in arrival order (dungeon_ai spec §2.14; ARCHITECTURE §5.2). A cell
## may hold several (a corpse, a pile, the stairs, a living enemy), and only living blockers occupy it (DECISIONS G17).
## [method move] is the only way an entity changes cell, so the entity's cell and this map never disagree (README
## D10, entities spec Q12): the map also remembers where it put each entity, and a cell changed behind its back is
## reported as a programmer error instead of leaving a ghost entry. Cell lists are only looked up, never iterated in
## key order, so dictionary order never feeds gameplay (ARCHITECTURE §6.4).

# Cell -> the Array[Entity] standing there, in arrival order. Empty lists are erased.
var _by_cell: Dictionary[Vector2i, Array] = {}
# Entity -> the cell it was placed on, in placement order (a move keeps an entity's position in this order).
var _cell_of: Dictionary[Entity, Vector2i] = {}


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


## Proposed: the first living sight-blocking entity on [param c] (Entity.sight_blocking), or null; what
## DungeonFloor.blocks_sight asks without copying the cell's list.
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
## DungeonFloor.apply_view marks the seen ones from it.
func entities() -> Array[Entity]:
	var out: Array[Entity] = []
	out.assign(_cell_of.keys())
	return out


# Appends [param e] to the list of [param c], creating it.
func _put_in(e: Entity, c: Vector2i) -> void:
	if not _by_cell.has(c):
		var fresh: Array[Entity] = []
		_by_cell[c] = fresh
	var list: Array = _by_cell[c]
	if not list.has(e):
		list.append(e)


# Takes [param e] out of the list of [param c], erasing the list when it empties.
func _take_out(e: Entity, c: Vector2i) -> void:
	if not _by_cell.has(c):
		return
	var list: Array = _by_cell[c]
	list.erase(e)
	if list.is_empty():
		_by_cell.erase(c)
