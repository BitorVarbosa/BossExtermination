class_name BspGenerator
extends RefCounted
## The Unity BSP floor generator, algorithm for algorithm (dungeon_ai spec §3.2, §3.3; DECISIONS T1, T2, G29):
## split the area recursively, carve one room per leaf, connect sibling subtrees with L-shaped corridors in
## post-order. Its maps are Unity's maps cell for cell, read in y-down coordinates (row 0 is the top row, so a
## "horizontal" cut puts the part with the smaller y, now the upper one, first). The generator only shapes terrain:
## the stairs moved to FloorBuilder (the room farthest from the spawn, G29). Never instantiated.
##
## Draw order on the generation:<f> stream, all of it fixed by golden tests (tests/test_dungeon_gen.gd):
## 1. Split, depth-first, the first child (top or left) before the second (bottom or right). A node with
##    [code]depth < max_depth[/code] and a side of at least 2 x min_leaf is split: across its longer side when that
##    side is at least 1.25 times the other (no draw), otherwise by one [code]next_float() < 0.5[/code] coin flip
##    (true = a horizontal cut line). Then one [code]next_int(lo, hi)[/code] picks the cut, unless the chosen axis is
##    too short (hi <= lo): the node becomes a leaf, and a coin flip already drawn stays consumed (Q-G2, kept).
## 2. Every leaf carves its room with exactly four next_int draws: width, height, x offset, y offset.
## 3. Corridors draw nothing: from the first room carved in the first subtree to the first room carved in the
##    second, horizontal leg first, then vertical, cutting through anything in the way (Q-G8, kept).
## So a floor costs 4 x rooms + cuts + coin flips draws (46 for run seed 12345, floor 0). The 1-cell border of the map
## is never carved.

## A side at least this many times the other is always cut across. The ratio is computed in float64, which gives
## Unity's float32 answer for every side below a million cells: a ratio under 1.25 is at least 1 / (4 x side) under.
const ELONGATION := 1.25
## The coin flip threshold: below it the cut line is horizontal.
const COIN_FLIP := 0.5


# The state of one generate() call: the map being carved, the stream, the parameters and the rooms in carve order.
class _State extends RefCounted:
	var map: RawMap
	var rng: SeededRng
	var min_leaf: int = 1
	var min_room: int = 1
	var max_depth: int = 0
	var rooms: Array[Rect2i] = []


## Generates one floor with [param gen]'s parameters, drawing only from [param rng] (the floor's generation:<f>
## stream), and returns its RawMap: the cells, the rooms in carve order with their centres, the spawn (the centre of
## room 0) and the exit (the spawn's first floor neighbour in E, N, W, S order). [param _floor_index] and
## [param _floor_count] are kept for the signature: Unity used them to place the stairs, which FloorBuilder now does
## (G29). A null config or stream, or a map smaller than 3 x 3, is a programmer error (null). min_leaf and min_room
## below 1 count as 1 and a negative max_depth as 0 (Unity's inspector clamped them).
static func generate(gen: GeneratorConfig, rng: SeededRng, _floor_index: int, _floor_count: int) -> RawMap:
	if gen == null or rng == null:
		push_error("BspGenerator.generate: a generator config and a random stream are required")
		return null
	if gen.width < 3 or gen.height < 3:
		push_error("BspGenerator.generate: the map must be at least 3 x 3 cells (got %d x %d)" % [gen.width, gen.height])
		return null
	var state := _State.new()
	state.map = RawMap.new(gen.width, gen.height)
	state.rng = rng
	state.min_leaf = maxi(1, gen.min_leaf)
	state.min_room = maxi(1, gen.min_room)
	state.max_depth = maxi(0, gen.max_depth)
	_split(state, Rect2i(1, 1, gen.width - 2, gen.height - 2), 0)
	if state.rooms.is_empty():
		# Unreachable (dungeon_ai spec Q-G1): a split always ends in at least one leaf. Kept as a guard.
		_leaf(state, Rect2i(2, 2, gen.width - 4, gen.height - 4))
	var map := state.map
	map.rooms = state.rooms
	for room: Rect2i in state.rooms:
		map.room_centers.append(RawMap.room_center(room))
	map.spawn = map.room_centers[0]
	map.exit = _floor_neighbour(map, map.spawn)
	return map


# Splits [param area] (or makes it a leaf) and returns the centre of the first room carved in this subtree.
static func _split(state: _State, area: Rect2i, depth: int) -> Vector2i:
	var w := area.size.x
	var h := area.size.y
	var can_split := depth < state.max_depth and (w >= 2 * state.min_leaf or h >= 2 * state.min_leaf)
	if not can_split:
		return _leaf(state, area)
	var horizontal: bool
	if w > h and float(w) / float(h) >= ELONGATION:
		horizontal = false
	elif h > w and float(h) / float(w) >= ELONGATION:
		horizontal = true
	else:
		horizontal = state.rng.next_float() < COIN_FLIP
	var first: Vector2i
	var second: Vector2i
	if horizontal:
		# The cut line is horizontal: it divides the y extent.
		var lo := area.position.y + state.min_leaf
		var hi := area.end.y - state.min_leaf
		if hi <= lo:
			return _leaf(state, area)
		var cut := state.rng.next_int(lo, hi)
		first = _split(state, Rect2i(area.position.x, area.position.y, w, cut - area.position.y), depth + 1)
		second = _split(state, Rect2i(area.position.x, cut, w, area.end.y - cut), depth + 1)
	else:
		var lo := area.position.x + state.min_leaf
		var hi := area.end.x - state.min_leaf
		if hi <= lo:
			return _leaf(state, area)
		var cut := state.rng.next_int(lo, hi)
		first = _split(state, Rect2i(area.position.x, area.position.y, cut - area.position.x, h), depth + 1)
		second = _split(state, Rect2i(cut, area.position.y, area.end.x - cut, h), depth + 1)
	_carve_corridor(state.map, first, second)
	return first


# Carves the room of a leaf, records it and returns its centre.
static func _leaf(state: _State, area: Rect2i) -> Vector2i:
	var room := _carve_room(state, area)
	state.rooms.append(room)
	return RawMap.room_center(room)


# Carves one room inside [param area] with exactly four draws (width, height, x offset, y offset). The room may touch
# the leaf's edges, so rooms of neighbouring leaves can merge (dungeon_ai spec Q-G4, kept for the layouts).
static func _carve_room(state: _State, area: Rect2i) -> Rect2i:
	var max_w := maxi(state.min_room, area.size.x - 2)
	var max_h := maxi(state.min_room, area.size.y - 2)
	var w := mini(area.size.x, state.rng.next_int(state.min_room, max_w + 1))
	var h := mini(area.size.y, state.rng.next_int(state.min_room, max_h + 1))
	var x := area.position.x + state.rng.next_int(0, maxi(1, area.size.x - w + 1))
	var y := area.position.y + state.rng.next_int(0, maxi(1, area.size.y - h + 1))
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			state.map.set_cell(Vector2i(xx, yy), RawMap.FLOOR)
	return Rect2i(x, y, w, h)


# The L-shaped corridor from [param a] to [param b]: along the row of a to the column of b, then along that column.
# The start cell is not re-carved (it is a room centre, floor already).
static func _carve_corridor(map: RawMap, a: Vector2i, b: Vector2i) -> void:
	var x := a.x
	var y := a.y
	while x != b.x:
		x += signi(b.x - x)
		map.set_cell(Vector2i(x, y), RawMap.FLOOR)
	while y != b.y:
		y += signi(b.y - y)
		map.set_cell(Vector2i(x, y), RawMap.FLOOR)


# The first floor cell among [param c]'s neighbours in Dir8.CARDINAL4 order (E, N, W, S), else [param c] itself.
static func _floor_neighbour(map: RawMap, c: Vector2i) -> Vector2i:
	for d: Vector2i in Dir8.CARDINAL4:
		if map.is_floor(c + d):
			return c + d
	return c
