class_name Fov
extends RefCounted
## The player's field of view (DECISIONS G15; ARCHITECTURE §7.11): the cells within the radius that pass LineOfSight
## from the player. The run stores it in WorldMap.visible after every round and floor build and ORs it into
## WorldMap.explored, which drives the fog of war, the minimap and which entities the view shows. It is
## presentation input: the AI's perception uses LineOfSight directly (G26). Never instantiated.
##
## The radius is a disc: dx^2 + dy^2 <= r * (r + 1), which rounds the edge (radius 8 reaches 8 cells along the axes
## and 6 along the diagonals). Every cell of the disc is tested with the symmetric LineOfSight rule, so the field of
## view always agrees with targeting and with what enemies can see. WorldMap.blocks_sight is asked once per cell
## of the disc's bounding box and cached (a plain WorldMap's answers are read from its terrain bytes and its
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
## wall (WorldMap.terrain_blocks_sight) that borders a cell made visible by line of sight, when that cell does not
## block sight, is visible too, even one step outside the radius (at radius 0, the walls around the origin); see the
## class description for "borders".
static func compute(dfloor: WorldMap, origin: Vector2i, radius: int,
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


## B4 (GDD §18.8): the box [method compute_box] works in around [param origin]: the (2 × [param radius] + 1)-cell view
## box, grown by one cell when [param reveal_walls] is set (a revealed wall may lie one step outside the disc),
## clipped to the map. WorldMap.update_view applies the mask over exactly this box.
static func view_box(map: WorldMap, origin: Vector2i, radius: int = WorldMap.VIEW_RADIUS,
		reveal_walls: bool = true) -> Rect2i:
	return map.view_box_around(origin, maxi(radius, 0) + (1 if reveal_walls else 0))


## B4 (GDD §4.9, §18.8): the field of view of [param origin] computed only inside its box ([method view_box]): a
## mask of box.size.x × box.size.y bytes in the box's own row-major order (1 = visible), for
## WorldMap.apply_view_box. The rules are [method compute]'s (the disc dx² + dy² ≤ r(r + 1), the symmetric line of
## sight, the optional wall reveal), but sight blockers are read by cell from static data alone
## (WorldMap.static_blocks_sight: TREE and ROCK, plus landmarks flagged blocks_sight), never by scanning entities, and
## nothing outside the box is touched, so a round's field of view costs the same on any map size. An origin out of
## bounds sees nothing.
static func compute_box(map: WorldMap, origin: Vector2i, radius: int = WorldMap.VIEW_RADIUS,
		reveal_walls: bool = true) -> PackedByteArray:
	var mask := PackedByteArray()
	if map == null:
		return mask
	var box := view_box(map, origin, radius, reveal_walls)
	mask.resize(box.size.x * box.size.y)
	mask.fill(0)
	if not map.in_bounds(origin) or box.size.x <= 0 or box.size.y <= 0:
		return mask
	var r := maxi(radius, 0)
	var stride := box.size.x
	var left := box.position.x
	var top := box.position.y
	# Static sight blockers of every cell of the box (terrain bytes, then the landmark bytes), and the terrain walls
	# the reveal pass may light.
	var blocking := PackedByteArray()
	blocking.resize(box.size.x * box.size.y)
	var walls := PackedByteArray()
	walls.resize(box.size.x * box.size.y)
	var width := map.width
	var terrain := map.terrain
	var landmarks := map.sight_blockers
	var has_landmarks := landmarks.size() == width * map.height
	var k := 0
	for y in range(top, box.end.y):
		var row := y * width
		for x in range(left, box.end.x):
			var t := terrain[row + x]
			var wall := 1 if t == Enums.Terrain.ROCK or t == Enums.Terrain.TREE else 0
			walls[k] = wall
			blocking[k] = 1 if wall != 0 or (has_landmarks and landmarks[row + x] != 0) else 0
			k += 1
	# D1 (GDD §18.8): the disc's two traces per cell come precomputed as index deltas in the box ([method _disc_table]);
	# the cells, the lines and their order of blocking tests are [method _clear]'s, so the mask is unchanged.
	var table := _disc_table(r, stride)
	var origin_index := (origin.y - top) * stride + (origin.x - left)
	var right := box.end.x
	var bottom := box.end.y
	var at := 0
	var table_size := table.size()
	while at < table_size:
		var tx := origin.x + table[at]
		var ty := origin.y + table[at + 1]
		var forward := table[at + 2]
		at += 3
		var back_at := at + forward
		var backward := table[back_at]
		var next_entry := back_at + 1 + backward
		if tx < left or ty < top or tx >= right or ty >= bottom:
			at = next_entry
			continue
		var clear := true
		for j in range(at, back_at):
			if blocking[origin_index + table[j]] != 0:
				clear = false
				break
		if not clear:
			clear = true
			for j in range(back_at + 1, next_entry):
				if blocking[origin_index + table[j]] != 0:
					clear = false
					break
		if clear:
			mask[(ty - top) * stride + (tx - left)] = 1
		at = next_entry
	if reveal_walls:
		_reveal_box_walls(box, mask, blocking, walls)
	return mask


# BE phase D1 (GDD §18.8): the disc of [param r] traced in a box [param stride] cells wide, built once per (radius,
# stride) and kept: for each cell of the disc (dx² + dy² ≤ r(r + 1), rows then columns), dx, dy, the count and the box
# index deltas (from the origin) of the intermediate cells of the trace origin → cell, then the count and the deltas of
# the trace cell → origin, each in [method _clear]'s walking order. Bresenham's walk depends only on the two cells'
# difference, so the deltas hold wherever the origin stands in the box.
static var _disc_tables: Dictionary = {}


static func _disc_table(r: int, stride: int) -> PackedInt32Array:
	var key := Vector2i(r, stride)
	var found: Variant = _disc_tables.get(key)
	if found != null:
		return found
	var table := PackedInt32Array()
	var limit := r * (r + 1)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy > limit:
				continue
			table.append(dx)
			table.append(dy)
			for leg in 2:
				var steps := _trace_deltas(0, 0, dx, dy) if leg == 0 else _trace_deltas(dx, dy, 0, 0)
				table.append(steps.size() >> 1)
				for i in range(0, steps.size(), 2):
					table.append(steps[i + 1] * stride + steps[i])
	_disc_tables[key] = table
	return table


# BE phase D1: the intermediate cells of [method _clear]'s walk from ([param from_x], [param from_y]) to ([param to_x],
# [param to_y]), as flat x, y pairs in walking order.
static func _trace_deltas(from_x: int, from_y: int, to_x: int, to_y: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var dx := absi(to_x - from_x)
	var dy := absi(to_y - from_y)
	var sx := 1 if from_x < to_x else -1
	var sy := 1 if from_y < to_y else -1
	var err := dx - dy
	var x := from_x
	var y := from_y
	for _i in maxi(dx, dy) - 1:
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy
		out.append(x)
		out.append(y)
	return out


# compute_box's wall reveal (the class description's "borders", over the box's own arrays): every terrain wall of
# the box not yet visible that borders an open-sight cell (visible and not blocking), orthogonally, or diagonally with
# both side cells shown (a terrain wall or visible). Collected first and marked afterwards, as
# [method _reveal_bordering_walls].
static func _reveal_box_walls(box: Rect2i, mask: PackedByteArray, blocking: PackedByteArray,
		walls: PackedByteArray) -> void:
	var w := box.size.x
	var h := box.size.y
	var revealed := PackedInt32Array()
	for by in h:
		for bx in w:
			var i := by * w + bx
			if mask[i] != 0 or walls[i] == 0:
				continue
			for d: Vector2i in Dir8.ALL8:
				var nx := bx + d.x
				var ny := by + d.y
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				var n := ny * w + nx
				if mask[n] == 0 or blocking[n] != 0:
					continue
				if d.x == 0 or d.y == 0:
					revealed.append(i)
					break
				var side_a := by * w + nx
				var side_b := ny * w + bx
				if (mask[side_a] != 0 or walls[side_a] != 0) and (mask[side_b] != 0 or walls[side_b] != 0):
					revealed.append(i)
					break
	for i in revealed:
		mask[i] = 1


# WorldMap.blocks_sight of every cell of [param box] (row-major over the box: 1 blocks, 0 does not). A plain
# WorldMap's answer is its terrain (is_walkable compares the byte with TERRAIN_FLOOR) or a living sight-blocking
# entity on the cell (Occupancy.sight_blocker_at), so it is read from the terrain bytes and the floor's entities in one
# pass (wave 5: asking 289 cells one call at a time was half the cost of the field of view). A floor that overrides
# its queries (a test floor) is asked cell by cell.
static func _sight_cache(dfloor: WorldMap, box: Rect2i) -> PackedByteArray:
	var blocking := PackedByteArray()
	blocking.resize(box.size.x * box.size.y)
	var width := dfloor.width
	if dfloor.get_script() == WorldMap and dfloor.terrain.size() == width * dfloor.height:
		var terrain := dfloor.terrain
		var i := 0
		for y in range(box.position.y, box.end.y):
			var row := y * width
			for x in range(box.position.x, box.end.x):
				# B4 (GDD §4.9): ROCK and TREE block sight; GROUND, BUSH and WATER never do (DD's floors hold only ROCK
				# and GROUND, so their answers are unchanged).
				var t := terrain[row + x]
				blocking[i] = 1 if t == Enums.Terrain.ROCK or t == Enums.Terrain.TREE else 0
				if dfloor.sight_blockers.size() == terrain.size() and dfloor.sight_blockers[row + x] != 0:
					blocking[i] = 1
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
static func _reveal_bordering_walls(dfloor: WorldMap, box: Rect2i, mask: PackedByteArray,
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
static func _borders_open_sight(dfloor: WorldMap, cell: Vector2i, mask: PackedByteArray,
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
static func _side_shown(dfloor: WorldMap, side: Vector2i, mask: PackedByteArray) -> bool:
	return mask[side.y * dfloor.width + side.x] != 0 or dfloor.terrain_blocks_sight(side)
