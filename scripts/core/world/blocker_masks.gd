class_name BlockerMasks
extends RefCounted
## The island's blockers as byte masks (GDD §10.6, §18.8): which cells hold any blocker, a never-moving blocker (a
## prop, a chest, a structure) or an interactable, read once from the occupancy and kept up to date as the builder
## adds fixed blockers. The placement test, DD's Spawner.is_choke and _access_cells, and the validator's flood fills
## answer from these bytes and the terrain bytes instead of asking the occupancy cell by cell, with exactly the same
## results. Lives only during a build. The world module (B4) owns it.

## 1 where a living blocker stands (a creature, a prop, a chest, a structure).
var occupied: PackedByteArray = PackedByteArray()
## 1 where a never-moving blocker stands (a prop, a chest, a structure): not passable.
var fixed: PackedByteArray = PackedByteArray()
## 1 where an interactable stands (a POI prop, a chest, a structure; ObstaclePlacer.is_interactable).
var interactable: PackedByteArray = PackedByteArray()

var _map: WorldMap
var _width: int = 0
var _height: int = 0


## The masks of [param state]'s map and registry as they stand.
func _init(state: WorldBuildState = null) -> void:
	if state == null:
		return
	_map = state.map
	_width = state.width
	_height = state.height
	var cells := _width * _height
	occupied.resize(cells)
	occupied.fill(0)
	fixed.resize(cells)
	fixed.fill(0)
	interactable.resize(cells)
	interactable.fill(0)
	for e: Entity in state.registry.live():
		var i := _index(e.cell)
		if i < 0 or not e.blocks_cell():
			continue
		occupied[i] = 1
		if not e.can_move:
			fixed[i] = 1
		if ObstaclePlacer.is_interactable(e):
			interactable[i] = 1


## Records a new never-moving blocker on [param c] (an interactable when [param interacts]).
func add_fixed(c: Vector2i, interacts: bool) -> void:
	var i := _index(c)
	if i < 0:
		return
	occupied[i] = 1
	fixed[i] = 1
	if interacts:
		interactable[i] = 1


## True when [param c] is walkable terrain without a never-moving blocker (Spawner._passable).
func passable(c: Vector2i) -> bool:
	var i := _index(c)
	return i >= 0 and _map.terrain[i] == Enums.Terrain.GROUND and fixed[i] == 0


## Spawner.is_choke from the masks: the passable cells among the 8 neighbours of [param c], round the ring in
## Dir8.ALL8 order, form more than one run.
func is_choke(c: Vector2i) -> bool:
	var runs := 0
	var previous := passable(c + Dir8.ALL8[Dir8.ALL8.size() - 1])
	for d: Vector2i in Dir8.ALL8:
		var open := passable(c + d)
		if open and not previous:
			runs += 1
		previous = open
	return runs > 1


## True when [param c] is the only access cell of the never-moving blocker on [param blocker_cell] (Spawner's
## _access_cells: a passable neighbour that reaches it without cutting a corner).
func is_last_access(blocker_cell: Vector2i, c: Vector2i) -> bool:
	var count := 0
	var only := Vector2i(-1, -1)
	for d: Vector2i in Dir8.ALL8:
		var a := blocker_cell + d
		if passable(a) and _map.corner_ok(a, blocker_cell):
			count += 1
			only = a
			if count > 1:
				return false
	return count == 1 and only == c


## The placement test (GDD §10.6) for a never-moving blocker on [param c]: land GROUND (a region), no blocker on it, no
## interactable among its 8 neighbours, not the last access cell of a never-moving blocker beside it, not a choke.
## (Reservations are the caller's.)
func can_block(c: Vector2i) -> bool:
	var i := _index(c)
	if i < 0 or _map.terrain[i] != Enums.Terrain.GROUND or _map.region_index[i] == WorldMap.NO_REGION:
		return false
	if occupied[i] != 0:
		return false
	for d: Vector2i in Dir8.ALL8:
		var n := c + d
		var j := _index(n)
		if j < 0:
			continue
		if interactable[j] != 0:
			return false
		if fixed[j] != 0 and is_last_access(n, c):
			return false
	return not is_choke(c)


func _index(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= _width or c.y >= _height:
		return -1
	return c.y * _width + c.x
