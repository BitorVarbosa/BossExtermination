class_name Fov
extends RefCounted
## The player's field of view (DECISIONS G15; ARCHITECTURE §7.11): the cells within the radius that pass LineOfSight
## from the player. The run stores it in DungeonFloor.visible after every round and floor build and ORs it into
## DungeonFloor.explored, which drives the fog of war, the minimap and which entities the view shows. It is
## presentation input: the AI's perception uses LineOfSight directly (G26). Never instantiated.
##
## The radius is a disc: dx^2 + dy^2 <= r * (r + 1), which rounds the edge (radius 8 reaches 8 cells along the axes
## and 6 along the diagonals). Every cell of the disc is tested with the symmetric LineOfSight rule, so the field of
## view always agrees with targeting and with what enemies can see. DungeonFloor.blocks_sight is asked once per cell
## of the disc's bounding box and cached (a plain DungeonFloor's answers are read from its terrain bytes and its
## entities in one pass), then the lines are traced over that cache without a Callable per cell (wave 5: the field of
## view runs after every round).
##
## Centre-to-centre lines miss wall cells seen at a shallow angle: along a straight corridor only the nearest few wall
## cells pass, and a room's far walls can stay dark while the floor in front of them is lit. The optional
## [code]reveal_walls[/code] pass fixes that for the picture. It also marks every terrain wall that borders an "open
## sight" cell, a cell that line of sight made visible and that does not block sight. A wall borders such a cell when
## it is an orthogonal neighbour, or a diagonal one whose two side cells (the cells that touch both) are each a
## terrain wall or visible. So a room's corner closes its outline, but a wall seen only past an unseen open cell (the
## far side of a corridor bend, a corridor's side walls beyond the last lit floor cell) stays dark.
##
## The pass asks only the open-sight cells, never the radius: a wall one step outside the disc that borders a lit cell
## at the disc's edge is revealed too. That is what closes the corners of a room seen whole from off its centre (in a
## 14x11 arena with the hero at (6, 5), the corner (13, 0) lies at 7^2 + 5^2 = 74 > 72 while the floor (12, 1) beside
## it is lit) and a dead end just past the radius, so the outline of what the player sees has no notches. Like line
## of sight and the disc, the pass is unchanged by the grid's mirrors and its diagonal flip, so the revealed set is
## symmetric. It only ever adds terrain walls, where no entity can stand, so entity visibility and every gameplay rule
## stay those of LineOfSight.


## A mask of [param dfloor]'s size (row-major, index y * width + x): 1 for every cell seen from [param origin] within
## [param radius] cells, 0 elsewhere. The origin is always visible, and a wall is visible when a line reaches it
## (line-of-sight endpoints are never tested), so walls seen at a shallow angle can stay dark unless
## [param reveal_walls] is set. A negative radius counts as 0 (the origin alone). An out-of-bounds
## origin sees nothing; a null floor gives an empty mask. Proposed addition: with [param reveal_walls], every terrain
## wall (DungeonFloor.terrain_blocks_sight) that borders a cell made visible by line of sight, when that cell does not
## block sight, is visible too, even one step outside the radius (at radius 0, the walls around the origin); see the
## class description for "borders".
static func compute(dfloor: DungeonFloor, origin: Vector2i, radius: int,
		reveal_walls: bool = false) -> PackedByteArray:
	var mask := PackedByteArray()
	if dfloor == null:
		return mask
	var width := dfloor.width
	var height := dfloor.height
	mask.resize(width * height)
	mask.fill(0)
	if not dfloor.in_bounds(origin):
		return mask
	var r := maxi(radius, 0)
	var limit := r * (r + 1)
	var box := Rect2i(Vector2i(maxi(origin.x - r, 0), maxi(origin.y - r, 0)), Vector2i.ZERO)
	box.end = Vector2i(mini(origin.x + r, width - 1), mini(origin.y + r, height - 1)) + Vector2i.ONE

	# blocks_sight of every cell of the box, asked once (lines between two cells of the box stay inside it).
	var blocking := _sight_cache(dfloor, box)
	var blocks := func(c: Vector2i) -> bool:
		return blocking[(c.y - box.position.y) * box.size.x + (c.x - box.position.x)] != 0

	for y in range(box.position.y, box.end.y):
		var dy := y - origin.y
		for x in range(box.position.x, box.end.x):
			var dx := x - origin.x
			if dx * dx + dy * dy > limit or not dfloor.in_bounds(Vector2i(x, y)):
				continue
			# LineOfSight.visible_with(origin, cell, blocks), traced over the cache without a Callable per cell.
			if _clear(blocking, box, origin.x, origin.y, x, y) or _clear(blocking, box, x, y, origin.x, origin.y):
				mask[y * width + x] = 1

	if reveal_walls:
		_reveal_bordering_walls(dfloor, box, mask, blocks)
	return mask


# DungeonFloor.blocks_sight of every cell of [param box] (row-major over the box: 1 blocks, 0 does not). A plain
# DungeonFloor's answer is its terrain (is_walkable compares the byte with TERRAIN_FLOOR) or a living sight-blocking
# entity on the cell (Occupancy.sight_blocker_at), so it is read from the terrain bytes and the floor's entities in one
# pass (wave 5: asking 289 cells one call at a time was half the cost of the field of view). A floor that overrides
# its queries (a test floor) is asked cell by cell.
static func _sight_cache(dfloor: DungeonFloor, box: Rect2i) -> PackedByteArray:
	var blocking := PackedByteArray()
	blocking.resize(box.size.x * box.size.y)
	var width := dfloor.width
	if dfloor.get_script() == DungeonFloor and dfloor.terrain.size() == width * dfloor.height:
		var terrain := dfloor.terrain
		var i := 0
		for y in range(box.position.y, box.end.y):
			var row := y * width
			for x in range(box.position.x, box.end.x):
				blocking[i] = 0 if terrain[row + x] == DungeonFloor.TERRAIN_FLOOR else 1
				i += 1
		for e: Entity in dfloor.occupancy.entities():
			if e.sight_blocking() and box.has_point(e.cell):
				blocking[(e.cell.y - box.position.y) * box.size.x + (e.cell.x - box.position.x)] = 1
		return blocking
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var cached := 1 if dfloor.blocks_sight(Vector2i(x, y)) else 0
			blocking[(y - box.position.y) * box.size.x + (x - box.position.x)] = cached
	return blocking


# LineOfSight.trace_with from ([param from_x], [param from_y]) to ([param to_x], [param to_y]) over [param blocking],
# the blocks_sight cache of [param box] (both ends lie in the box, so every intermediate cell does too): the same
# all-octant Bresenham walk, stopping at the first blocking intermediate cell. Wave 5: tracing through a Callable per
# cell made the field of view cost 2-10 ms per round on real floors.
static func _clear(blocking: PackedByteArray, box: Rect2i, from_x: int, from_y: int, to_x: int, to_y: int) -> bool:
	var dx := absi(to_x - from_x)
	var dy := absi(to_y - from_y)
	var sx := 1 if from_x < to_x else -1
	var sy := 1 if from_y < to_y else -1
	var err := dx - dy
	var x := from_x
	var y := from_y
	var left := box.position.x
	var top := box.position.y
	var stride := box.size.x
	for _i in maxi(dx, dy) - 1:
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy
		if blocking[(y - top) * stride + (x - left)] != 0:
			return false
	return true


# The reveal_walls pass (see the class description). A bordering wall lies at most one step from a cell of the disc,
# so the candidates are the cells of the disc's box grown by one (clipped to the floor). The walls are collected first
# and marked afterwards: every test reads the line-of-sight result alone, so the scan order never matters and a
# revealed wall never reveals another.
static func _reveal_bordering_walls(dfloor: DungeonFloor, box: Rect2i, mask: PackedByteArray,
		blocks: Callable) -> void:
	var width := dfloor.width
	var grown := box.grow(1).intersection(Rect2i(0, 0, width, dfloor.height))
	var revealed: Array[Vector2i] = []
	for y in range(grown.position.y, grown.end.y):
		for x in range(grown.position.x, grown.end.x):
			var cell := Vector2i(x, y)
			if mask[y * width + x] != 0 or not dfloor.terrain_blocks_sight(cell):
				continue
			if _borders_open_sight(dfloor, cell, mask, blocks):
				revealed.append(cell)
	for cell in revealed:
		mask[cell.y * width + cell.x] = 1


# True when [param cell] borders an open-sight cell: a neighbour visible in [param mask] (the line-of-sight pass) that
# does not block sight, orthogonal, or diagonal with both side cells shown (see [method _side_shown]). A visible
# neighbour lies in the disc, so [param blocks] (the box cache) covers it; a side cell is asked only its terrain.
static func _borders_open_sight(dfloor: DungeonFloor, cell: Vector2i, mask: PackedByteArray,
		blocks: Callable) -> bool:
	var width := dfloor.width
	for d: Vector2i in Dir8.ALL8:
		var n := cell + d
		if n.x < 0 or n.y < 0 or n.x >= width or n.y >= dfloor.height:
			continue
		if mask[n.y * width + n.x] == 0 or blocks.call(n):
			continue
		if d.x == 0 or d.y == 0:
			return true
		if _side_shown(dfloor, Vector2i(n.x, cell.y), mask) and _side_shown(dfloor, Vector2i(cell.x, n.y), mask):
			return true
	return false


# True when the side cell [param side] of a diagonal contact does not hide the wall behind it: a terrain wall (the
# contact is a room's corner) or a cell line of sight made visible. An unseen open cell hides it. [param side] is
# always in bounds: its coordinates come from two in-bounds cells.
static func _side_shown(dfloor: DungeonFloor, side: Vector2i, mask: PackedByteArray) -> bool:
	return mask[side.y * dfloor.width + side.x] != 0 or dfloor.terrain_blocks_sight(side)
