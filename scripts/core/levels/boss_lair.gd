class_name BossLair
extends RefCounted
## A boss floor's layout (the user's requests of 2026-11-14; DECISIONS BL1, BL2; ARCHITECTURE §46): the boss's lair, a
## safe room, a corridor, then a Colosseum-sized arena, in place of the generator's rooms. Why: the user asked that a
## floor boss's floor start with the boss alone and that its room be "larger, like the colosseum arena", chose a floor
## that is only that arena behind a room of its own, then asked that the party arrive in a "safe" room "followed by a
## corridor which takes the player to the bigger boss room". Nothing here draws: every lair has the same shape, so a
## boss floor's streams hold only the boss's draws. Pure and static; FloorBuilder calls it. Never instantiated.
##
## The floor is [constant WIDTH] × [constant HEIGHT] cells (row 0 the top):
## [codeblock]
## ###################   row 0
## #........>........#   row 2: the stairs (an Abyss boss floor only), behind the boss
## #........B........#   row 7: the boss on the arena's centre (17 x 13 cells, rows 1 to 13)
## #########.#########   row 14: the gate
## #########.#           rows 15 and 16: the corridor, down from the gate,
## #########.....#       row 17: then east,
## #############.#       row 18: then down into the safe room
##           #..@E#      rows 19 to 22: the safe room (5 x 4), the spawn on its centre, the exit door east of it
## [/codeblock]
## The corridor bends twice, so neither the safe room nor its doorway sees into the arena: the boss's first sight (its
## entrance) comes as the party steps through the gate. Room 0 is the safe room (G29: the spawn's), room 1 the arena;
## the corridor is no room.

## The floor's size: the Colosseum arena's width (ArenaLayout.WIDTH) and its 15 rows, plus the corridor and the safe
## room.
const WIDTH := 19
const HEIGHT := 24
## The arena's interior (17 × 13, as a Colosseum arena's sand inside its walls).
const ARENA := Rect2i(1, 1, 17, 13)
## The safe room's interior (5 × 4): the spawn on its centre.
const ENTRY := Rect2i(11, 19, 5, 4)
## The gate in the arena's south wall.
const GATE := Vector2i(9, 14)
## The corridor from the gate to the safe room's doorway, in order: down, east, down.
const CORRIDOR: Array[Vector2i] = [Vector2i(9, 15), Vector2i(9, 16), Vector2i(9, 17), Vector2i(10, 17),
		Vector2i(11, 17), Vector2i(12, 17), Vector2i(13, 17), Vector2i(13, 18)]
## The stairs' cell on a floor that has them (the Abyss's): the arena's north end, behind the boss.
const STAIRS := Vector2i(9, 2)


## A new lair floor numbered [param floor_index] (0-based): its terrain, its two rooms (the safe room, then the arena),
## the gate and the corridor, its spawn (the safe room's centre) and its exit (the spawn's first floor neighbour east,
## north, west or south, as the generator places it: the cell east of the spawn). Every cell on biome index 0; no
## biome set yet (FloorBuilder adds it).
static func make_floor(floor_index: int) -> DungeonFloor:
	var dfloor := DungeonFloor.new(floor_index, WIDTH, HEIGHT)
	for room: Rect2i in [ENTRY, ARENA]:
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				dfloor.set_terrain(Vector2i(x, y), DungeonFloor.TERRAIN_FLOOR)
	dfloor.set_terrain(GATE, DungeonFloor.TERRAIN_FLOOR)
	for c: Vector2i in CORRIDOR:
		dfloor.set_terrain(c, DungeonFloor.TERRAIN_FLOOR)
	dfloor.rooms.append(ENTRY)
	dfloor.rooms.append(ARENA)
	dfloor.spawn = RawMap.room_center(ENTRY)
	dfloor.exit = dfloor.spawn + Vector2i.RIGHT
	return dfloor


## Addition (the user's word of 2026-11-14; DECISIONS BL6): marks [param dfloor]'s whole map explored at its boss's
## first sight: every floor cell and every wall that borders one (8-way), as sight reveals walls
## (RunSession.REVEAL_WALLS); the solid rock between stays unexplored, so the map shows the rooms and the corridor, not a
## block of walls.
static func reveal(dfloor: DungeonFloor) -> void:
	if dfloor == null:
		return
	for y in dfloor.height:
		for x in dfloor.width:
			var c := Vector2i(x, y)
			if dfloor.is_walkable(c) or _borders_floor(dfloor, c):
				dfloor.explored[dfloor.cell_index(c)] = 1


## True when [param dfloor] is laid out as a lair (its size and its two rooms are the lair's).
static func is_lair(dfloor: DungeonFloor) -> bool:
	return dfloor != null and dfloor.width == WIDTH and dfloor.height == HEIGHT and dfloor.rooms.size() == 2 \
			and dfloor.rooms[0] == ENTRY and dfloor.rooms[1] == ARENA


# True when a cell 8-way beside [param c] is walkable.
static func _borders_floor(dfloor: DungeonFloor, c: Vector2i) -> bool:
	for d: Vector2i in Dir8.ALL8:
		if dfloor.is_walkable(c + d):
			return true
	return false
