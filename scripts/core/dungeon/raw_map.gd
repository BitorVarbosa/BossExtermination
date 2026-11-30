class_name RawMap
extends RefCounted
## Art-free output of the generator for one floor (ARCHITECTURE §7.9, dungeon_ai spec §2.3): a terrain code per cell
## (row-major, y-down per DECISIONS T2), the rooms in carve order (room 0 is the entrance) with their centres, the
## spawn and the exit door cell beside it. FloorBuilder turns it into a DungeonFloor and picks the stairs cell
## there (DECISIONS G29), so the generator no longer does. Unity's per-room doorway lists had no reader and are not
## kept (dungeon_ai spec Q-G7).

## Proposed: cell code of walls.
const WALL := 0
## Proposed: cell code of floors.
const FLOOR := 1

## Width in cells.
var width: int = 0
## Height in cells.
var height: int = 0
## One [constant WALL] or [constant FLOOR] code per cell, index [code]y * width + x[/code].
var cells: PackedByteArray = PackedByteArray()
## Room rectangles in carve order; room 0 is the entrance (spawn) room.
var rooms: Array[Rect2i] = []
## Centre of each room, index-aligned with [member rooms] ([method room_center]).
var room_centers: Array[Vector2i] = []
## The player's arrival cell (the centre of room 0).
var spawn: Vector2i = Vector2i.ZERO
## The exit door cell: the first floor neighbour of [member spawn] in E, N, W, S order (dungeon_ai spec §3.3), or
## the spawn itself when it has none (unreachable: rooms are at least 3 cells wide).
var exit: Vector2i = Vector2i.ZERO


## Proposed: creates an all-wall map of [param p_width] x [param p_height] cells.
func _init(p_width: int = 0, p_height: int = 0) -> void:
	width = maxi(p_width, 0)
	height = maxi(p_height, 0)
	cells.resize(width * height)
	cells.fill(WALL)


## Proposed: true when [param c] lies inside the map.
func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


## Proposed: the index of [param c] in [member cells], or -1 when out of bounds.
func index_of(c: Vector2i) -> int:
	return c.y * width + c.x if in_bounds(c) else -1


## Proposed: true when [param c] is in bounds and floor.
func is_floor(c: Vector2i) -> bool:
	return in_bounds(c) and cells[c.y * width + c.x] == FLOOR


## Proposed: sets the code of [param c] (ignored when out of bounds).
func set_cell(c: Vector2i, code: int) -> void:
	if in_bounds(c):
		cells[c.y * width + c.x] = code


## Proposed: the centre of [param room], [code](x + w / 2, y + h / 2)[/code] with integer division, exactly as Unity's
## generator computes it (dungeon_ai spec §2.2). Spawn, stairs, hoard and structure lookups all use it.
static func room_center(room: Rect2i) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(room.position.x + room.size.x / 2, room.position.y + room.size.y / 2)
