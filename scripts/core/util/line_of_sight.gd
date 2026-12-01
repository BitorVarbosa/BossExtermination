class_name LineOfSight
extends RefCounted
## Symmetric Bresenham line of sight (DECISIONS G14, fixing README J9): A sees B when the line from A to B or the line
## from B to A is clear, so the player and an enemy always agree on who can target whom. Endpoints are never tested
## (adjacent cells always see each other) and diagonal gaps stay see-through (foundation spec §3.6). Skill targeting,
## the AI's perception (G26) and the field of view (G15) share it. Never instantiated.
##
## The one-way walk is Unity's all-octant Bresenham with the error term err = dx - dy: it takes exactly
## max(|dx|, |dy|) steps, and both axes may move in one step (a diagonal step). Unity's line was asymmetric (56 of the
## 168 offsets within 6 cells test different cells in each direction); the symmetric rule is the union of both
## directions, so it never hides what either direction would show.


## True when [param a] and [param b] see each other on [param dfloor]: both in bounds and [method trace] is clear in
## at least one direction. An intermediate cell blocks when WorldMap.blocks_sight is true (its terrain, or a
## living sight-blocking entity). A null floor sees nothing.
static func visible(dfloor: WorldMap, a: Vector2i, b: Vector2i) -> bool:
	if dfloor == null or not dfloor.in_bounds(a) or not dfloor.in_bounds(b):
		return false
	# BE phase D1 (GDD §18.8): a plain WorldMap's blockers are read inline ([method _trace_map]), no call per cell.
	if dfloor.get_script() == WorldMap and dfloor.terrain.size() == dfloor.width * dfloor.height:
		return _trace_map(dfloor, a, b) or _trace_map(dfloor, b, a)
	return visible_with(a, b, dfloor.blocks_sight)


## Proposed: Unity's one-way Bresenham trace (foundation spec §3.6 has the golden traces): true when no intermediate
## cell from [param from_cell] to [param to_cell] blocks sight; false when either end is out of bounds; true when
## both are the same cell.
static func trace(dfloor: WorldMap, from_cell: Vector2i, to_cell: Vector2i) -> bool:
	if dfloor == null or not dfloor.in_bounds(from_cell) or not dfloor.in_bounds(to_cell):
		return false
	return trace_with(from_cell, to_cell, dfloor.blocks_sight)


## Proposed: the symmetric rule of [method visible] with a custom blocking test [param blocks]
## ([code]func(cell: Vector2i) -> bool[/code], asked only about intermediate cells, which always lie in the bounding
## box of [param a] and [param b]). No bounds check. Fov uses it over a cached blocking mask; it also serves sight
## questions that ignore entities.
static func visible_with(a: Vector2i, b: Vector2i, blocks: Callable) -> bool:
	return trace_with(a, b, blocks) or trace_with(b, a, blocks)


## Proposed: the one-way trace of [method trace] with a custom blocking test [param blocks] (see
## [method visible_with]): true when no intermediate cell from [param from_cell] to [param to_cell] blocks, in walking
## order, stopping at the first blocker. No bounds check.
static func trace_with(from_cell: Vector2i, to_cell: Vector2i, blocks: Callable) -> bool:
	var dx := absi(to_cell.x - from_cell.x)
	var dy := absi(to_cell.y - from_cell.y)
	var sx := 1 if from_cell.x < to_cell.x else -1
	var sy := 1 if from_cell.y < to_cell.y else -1
	var err := dx - dy
	var x := from_cell.x
	var y := from_cell.y
	# max(dx, dy) steps reach to_cell; the cells before the last step are the intermediate ones.
	for _i in maxi(dx, dy) - 1:
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy
		if blocks.call(Vector2i(x, y)):
			return false
	return true


# BE phase D1 (GDD §18.8): [method trace_with] over a plain WorldMap with WorldMap.blocks_sight read inline: an
# intermediate cell (always in bounds: it lies in the bounding box of two cells in bounds) blocks when its terrain is
# ROCK or TREE, its landmark byte is set (WorldMap.sight_blockers) or a living sight-blocking entity stands on it
# (Occupancy.sight_blocker_at). The same answer as the Callable, without a call per cell.
static func _trace_map(dfloor: WorldMap, from_cell: Vector2i, to_cell: Vector2i) -> bool:
	var dx := absi(to_cell.x - from_cell.x)
	var dy := absi(to_cell.y - from_cell.y)
	var sx := 1 if from_cell.x < to_cell.x else -1
	var sy := 1 if from_cell.y < to_cell.y else -1
	var err := dx - dy
	var x := from_cell.x
	var y := from_cell.y
	var width := dfloor.width
	var terrain := dfloor.terrain
	var landmarks := dfloor.sight_blockers
	var landmark_count := landmarks.size()
	var occupancy := dfloor.occupancy
	for _i in maxi(dx, dy) - 1:
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy
		var i := y * width + x
		var t := terrain[i]
		if t == Enums.Terrain.ROCK or t == Enums.Terrain.TREE:
			return false
		if i < landmark_count and landmarks[i] != 0:
			return false
		if occupancy.sight_blocker_at(Vector2i(x, y)) != null:
			return false
	return true
