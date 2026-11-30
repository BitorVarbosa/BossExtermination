class_name FloorTraps
extends RefCounted
## The traps of one floor (DECISIONS FR7 to FR12; ARCHITECTURE §37.4), DungeonFloor.traps: the ones still lying there,
## in placement order, with a lookup by cell. The turn system, the enemy brain, the view and the queries ask it; only
## TrapRoll (placement) and Traps (firing) change it. Lists are iterated in placement order, never in dictionary order
## (ARCHITECTURE §6.4).

var _traps: Array[Trap] = []
var _by_cell: Dictionary[Vector2i, Trap] = {}


## Adds [param trap] on its cell (a second trap on a taken cell is a programmer error and is not added).
func add(trap: Trap) -> void:
	if trap == null:
		return
	if _by_cell.has(trap.cell):
		push_error("FloorTraps.add: %s already holds a trap" % trap.cell)
		return
	_traps.append(trap)
	_by_cell[trap.cell] = trap


## Removes [param trap] (a no-op when it is not on this floor).
func remove(trap: Trap) -> void:
	if trap == null or not _by_cell.has(trap.cell) or _by_cell[trap.cell] != trap:
		return
	_by_cell.erase(trap.cell)
	_traps.erase(trap)


## The trap on [param c], or null.
func at(c: Vector2i) -> Trap:
	return _by_cell.get(c, null)


## True when a trap lies on [param c], found or not.
func has_cell(c: Vector2i) -> bool:
	return _by_cell.has(c)


## The found trap on [param c], or null (a hidden one is never told: UI_DESIGN 30.2).
func found_at(c: Vector2i) -> Trap:
	var trap := at(c)
	return trap if trap != null and trap.found else null


## Every trap still lying here, in placement order; a new array.
func all() -> Array[Trap]:
	return _traps.duplicate()


## The traps the party has not found, in placement order; a new array.
func hidden() -> Array[Trap]:
	var out: Array[Trap] = []
	for trap: Trap in _traps:
		if not trap.found:
			out.append(trap)
	return out


## The traps the party has found, in placement order; a new array.
func found() -> Array[Trap]:
	var out: Array[Trap] = []
	for trap: Trap in _traps:
		if trap.found:
			out.append(trap)
	return out


## How many traps lie here.
func size() -> int:
	return _traps.size()


## True when no trap lies here.
func is_empty() -> bool:
	return _traps.is_empty()
