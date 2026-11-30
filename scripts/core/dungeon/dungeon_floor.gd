class_name DungeonFloor
extends RefCounted
## One generated floor: static terrain, biomes, rooms and landmarks, the entities standing on it (occupancy) and the
## player's memory and field of view (ARCHITECTURE §5.2). Every movement, sight and placement rule asks it, so the
## free-cell rule (DECISIONS G17) and the no-corner-cutting rule (G13) are written once, here, replacing Unity's two
## competing "free cell" notions (README D9) and its corner-cutting diagonals (A13). FloorBuilder builds it; its
## terrain never changes afterwards, but for one exception: opening a champion room's door carves its room
## ([method carve], DECISIONS CH11). Arrays are row-major: index = y * width + x (y-down, DECISIONS T2).

## Proposed: the terrain byte of a wall cell.
const TERRAIN_WALL := 0
## Proposed: the terrain byte of a floor cell.
const TERRAIN_FLOOR := 1

## Floor number, 0-based.
var index: int = 0
## Width in cells.
var width: int = 0
## Height in cells.
var height: int = 0
## Terrain per cell: [constant TERRAIN_WALL] or [constant TERRAIN_FLOOR].
var terrain: PackedByteArray = PackedByteArray()
## Index into [member biomes] per cell.
var biome_index: PackedInt32Array = PackedInt32Array()
## The biomes used on this floor (the default one first); [member biome_index] points into it.
var biomes: Array[BiomeDef] = []
## The rooms in generation order; room 0 holds the spawn (the entrance room).
var rooms: Array[Rect2i] = []
## Where the player arrives.
var spawn: Vector2i = Vector2i.ZERO
## The exit door's cell, beside the spawn (DECISIONS G30).
var exit: Vector2i = Vector2i.ZERO
## The stairs' cell; meaningful only when [member has_stairs].
var stairs: Vector2i = Vector2i.ZERO
## False on the final floor.
var has_stairs: bool = false
## The hoard chest's cell on the final floor (DECISIONS G30); (-1, -1) when there is none.
var hoard_cell: Vector2i = Vector2i(-1, -1)
## Proposed: true when [member hoard_cell] holds the hoard chest.
var has_hoard: bool = false
## Addition (DECISIONS EN5, EN6; ARCHITECTURE §32.5): the floor's rolled encounter (its prop stands on its cell), or
## null for none.
var encounter: Encounter = null
## Addition (DECISIONS CH2, CH6; ARCHITECTURE §33.5): the floor's champion room (its door stands in a wall), or null for
## none.
var champion: ChampionRoom = null
## Addition (milestone 22 step 3, DECISIONS LV15; ARCHITECTURE §41.4): the floor's boss (its room, kept clear of the
## floor's other spawns: Spawner.is_reserved), or null for none (every floor but a weekend's floor 9).
var boss: BossRoom = null
## Addition (DECISIONS FR7 to FR12; ARCHITECTURE §37.4): the floor's traps still lying here (TrapRoll places them,
## Traps fires and finds them); empty without trap rules.
var traps: FloorTraps = FloorTraps.new()
## Who stands where.
var occupancy: Occupancy = Occupancy.new()
## Player memory per cell: 1 = seen at least once.
var explored: PackedByteArray = PackedByteArray()
## Field of view per cell: 1 = visible now (Fov.compute, ARCHITECTURE §7.11).
var visible: PackedByteArray = PackedByteArray()
## Addition (DECISIONS CO4, ARCHITECTURE §22.4): cell -> the tile drawn there instead of its biome's variant (an
## arena's gate). Picture only: no gameplay rule reads it.
var tile_overrides: Dictionary[Vector2i, Texture2D] = {}
## Addition (milestone 22 step 4, DECISIONS LV20, LV33): the floor's quality:<f> stream, made on its first use
## (Spawner.quality_stream) and shared in order by every gear drop rolled for the floor (its chests, the boss's
## hoard, the encounter, the champion's hoard). Run state: never saved.
var quality_rng: SeededRng = null


## Proposed: a [param w] x [param h] floor number [param idx]: all walls, biome index 0, nothing explored or visible.
func _init(idx: int = 0, w: int = 0, h: int = 0) -> void:
	index = idx
	width = maxi(w, 0)
	height = maxi(h, 0)
	var cell_count := width * height
	terrain.resize(cell_count)
	terrain.fill(TERRAIN_WALL)
	biome_index.resize(cell_count)
	biome_index.fill(0)
	explored.resize(cell_count)
	explored.fill(0)
	visible.resize(cell_count)
	visible.fill(0)


## Proposed: a floor drawn as text, one String per row (row 0 is the top, DECISIONS T2): "#" is a wall, every other
## character is floor. The width is the longest row; shorter rows end in walls. Tests, tools and fixtures use it;
## the generator builds floors from a RawMap instead. (Not named from_rows: a test helper subclass already uses that
## name with another signature.)
static func from_text(rows: Array[String], idx: int = 0) -> DungeonFloor:
	var w := 0
	for row: String in rows:
		w = maxi(w, row.length())
	var dfloor := DungeonFloor.new(idx, w, rows.size())
	for y in rows.size():
		var row := rows[y]
		for x in row.length():
			if row[x] != "#":
				dfloor.terrain[y * w + x] = TERRAIN_FLOOR
	return dfloor


## True when [param c] lies on the floor.
func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


## Proposed: the row-major index of [param c] (y * width + x), or -1 when it is out of bounds.
func cell_index(c: Vector2i) -> int:
	if not in_bounds(c):
		return -1
	return c.y * width + c.x


## Proposed: the cell of the row-major [param cell_idx] (the inverse of [method cell_index]); (-1, -1) when it is out
## of range.
func cell_at(cell_idx: int) -> Vector2i:
	if width <= 0 or cell_idx < 0 or cell_idx >= width * height:
		return Vector2i(-1, -1)
	@warning_ignore("integer_division")
	return Vector2i(cell_idx % width, cell_idx / width)


## Proposed: sets the terrain byte of [param c] ([constant TERRAIN_WALL] or [constant TERRAIN_FLOOR]); ignored out of
## bounds. Only the floor's builder (and fixtures) may call it: terrain is immutable once the floor is played.
func set_terrain(c: Vector2i, code: int) -> void:
	var i := cell_index(c)
	if i >= 0 and i < terrain.size():
		terrain[i] = code


## Addition (DECISIONS CH11; ARCHITECTURE §33.5): turns every in-bounds cell of [param cells] into floor terrain: the
## one change of terrain after a floor is built, when a champion room's door opens (Champions.open; FloorBuilder and
## fixtures may call it too). The view redraws on the TERRAIN visual event.
func carve(cells: Array[Vector2i]) -> void:
	for c: Vector2i in cells:
		set_terrain(c, TERRAIN_FLOOR)


## True when [param c] is in bounds and floor terrain (entities are ignored).
func is_walkable(c: Vector2i) -> bool:
	var i := cell_index(c)
	return i >= 0 and i < terrain.size() and terrain[i] == TERRAIN_FLOOR


## True when the terrain of [param c] blocks sight: walls, and every out-of-bounds cell.
func terrain_blocks_sight(c: Vector2i) -> bool:
	return not is_walkable(c)


## True when [param c] blocks sight: its terrain, or a living sight-blocking entity on it (pillars, the Cyclops). A
## dead blocker no longer blocks (entities spec §2.15).
func blocks_sight(c: Vector2i) -> bool:
	return terrain_blocks_sight(c) or occupancy.sight_blocker_at(c) != null


## True when [param c] is free for standing (DECISIONS G17): walkable terrain and no blocking entity other than
## [param ignore]. Blocking: living combatants, chests, pillars. Corpses, piles, the stairs and the exit door never
## block. Movement, blink landings, summons, structures, stash placement and drops all use it.
func is_free(c: Vector2i, ignore: Entity = null) -> bool:
	return is_walkable(c) and occupancy.blocker_at(c, ignore) == null


## True when [param mover] may step from [param from_cell] to [param to_cell]: adjacent, free (the mover itself
## ignored) and not cutting a corner (DECISIONS G13).
func can_step(from_cell: Vector2i, to_cell: Vector2i, mover: Entity) -> bool:
	return Dir8.is_adjacent(from_cell, to_cell) and is_free(to_cell, mover) and corner_ok(from_cell, to_cell)


## True unless the step from [param from_cell] to [param to_cell] is diagonal and one of its two orthogonal side
## cells is not walkable terrain; entities never matter (DECISIONS G13). Steps, pushes, flee, wander, paths, diagonal
## melee, interaction bumps and the highlights all use it.
func corner_ok(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	if from_cell.x == to_cell.x or from_cell.y == to_cell.y:
		return true
	return is_walkable(Vector2i(to_cell.x, from_cell.y)) and is_walkable(Vector2i(from_cell.x, to_cell.y))


## The biome of [param c], or null when it is out of bounds or its index has no biome.
func biome_at(c: Vector2i) -> BiomeDef:
	var i := cell_index(c)
	if i < 0 or i >= biome_index.size():
		return null
	var b := biome_index[i]
	if b < 0 or b >= biomes.size():
		return null
	return biomes[b]


## The index of the first room (in [member rooms] order) that contains [param c], or -1 outside every room.
func room_at(c: Vector2i) -> int:
	for i in rooms.size():
		if rooms[i].has_point(c):
			return i
	return -1


## True for a cell of a one-cell-wide passage: walkable, outside every room, and not part of any fully walkable 2x2
## square. That covers straight runs, bends, forks, crossings and dead ends of the BSP corridors, and leaves out
## open ground (a corridor running along a room's edge, two corridors side by side), where a blocker can be walked
## round. Blocking props never land on these cells (DECISIONS G29), and "run" stops at their forks (UI_DESIGN 6.9).
## A count of walkable neighbours alone would call a fork open ground and let a chest block it.
func is_corridor(c: Vector2i) -> bool:
	if not is_walkable(c) or room_at(c) != -1:
		return false
	for corner: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		var top_left := c + corner
		if is_walkable(top_left) and is_walkable(top_left + Vector2i(1, 0)) \
				and is_walkable(top_left + Vector2i(0, 1)) and is_walkable(top_left + Vector2i(1, 1)):
			return false
	return true


## Proposed: the first living entity whose interact is [param kind] on [param c] or one of its eight neighbours
## (own cell first, then Dir8.ALL8 order), or null. "Is the stash chest within reach" (DECISIONS G24) and similar
## questions.
func find_near(c: Vector2i, kind: Enums.InteractKind) -> Entity:
	for e: Entity in occupancy.at(c):
		if e.is_alive() and e.interact == kind:
			return e
	for d: Vector2i in Dir8.ALL8:
		for e: Entity in occupancy.at(c + d):
			if e.is_alive() and e.interact == kind:
				return e
	return null


## True when the player sees [param c] now.
func is_visible(c: Vector2i) -> bool:
	var i := cell_index(c)
	return i >= 0 and i < visible.size() and visible[i] != 0


## True when the player has seen [param c] at least once.
func is_explored(c: Vector2i) -> bool:
	var i := cell_index(c)
	return i >= 0 and i < explored.size() and explored[i] != 0


## Proposed: stores [param mask] (from Fov.compute) as [member visible], ORs it into [member explored] and marks every
## entity standing on a visible cell as [member Entity.seen] (ARCHITECTURE §7.11, §16). The run calls it at the end
## of every round and after every floor build. A lurker waiting unseen (Entity.lurking, DECISIONS CU9) is not marked.
func apply_view(mask: PackedByteArray) -> void:
	visible = mask
	for i in mini(mask.size(), explored.size()):
		if mask[i] != 0:
			explored[i] = 1
	for e: Entity in occupancy.entities():
		if not e.seen and is_visible(e.cell) and not e.lurking:
			e.seen = true
