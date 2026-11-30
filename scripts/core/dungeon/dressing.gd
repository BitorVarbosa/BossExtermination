class_name Dressing
extends RefCounted
## The decoration props of a floor (DECISIONS CU26, CU30, CU31, CU69, FR2 to FR4; ARCHITECTURE §35.4, §37.3:
## FloorBuilder's step 10): statues, columns, trees, altars, fountains and vault furniture, placed after everything else
## on the floor's own dressing:<f> stream, so every other stream, entity and id of the floor is exactly as without
## them. A decoration is NEUTRAL, blocks movement, is never a target, never pushed and gives nothing (its template says
## so); a tall one (blocks_sight) is cover, a low one a funnel (FR5). Never instantiated.
##
## Each room but room 0 (the entrance), in room order, whose biome (the one at its centre) lists decorations and has a
## clutter share above 0, takes [method count_for] props (FR2): one [code]next_float[/code], the count's factor. Then
## its biome's layout (FR3) draws, in this order:
## - SCATTER: for each prop while the room has a placement cell, a cell ([method _draw_cell]), then one
##   [code]next_int[/code] over the biome's decorations.
## - CLUMPS: while the count is not reached and the room has a placement cell, a seed cell, one decoration draw, one
##   [code]next_int(CLUMP_LEAST, CLUMP_MOST + 1)[/code] (how many more), then for each one more (until the count) a cell
##   drawn among the placement cells orthogonally beside the clump (in the room's row order); the clump is all of the
##   seed's decoration.
## - COLONNADE: in a room at least [constant COLONNADE_SIDE] square whose biome has a tall decoration, one
##   [code]next_float[/code] (below [constant COLONNADE_CHANCE]: a colonnade) and, for a colonnade, one
##   [code]next_int[/code] over the tall decorations; the pillars ([method pillar_cells], row order, no draw) take the
##   placement cells they can; then the rest of the count (if any) is scattered as above. Any other room is scattered.
##
## A cell draw is one [code]next_int[/code] over the candidate cells; a drawn cell that would cut the room apart
## ([method keeps_room_open]) is dropped and another drawn, so a refusal costs a draw. A placement cell
## ([method placeable]) lies in a room, is walkable and holds no entity, and is neither a corridor cell, a doorway
## ([method is_doorway]), a reserved cell, nor beside (8-way) a feature (an entity something interacts with: the stairs,
## the exit, a chest, the stash, an encounter's prop, a door) or a creature that never moves (a plant: it stays
## reachable, and the connectivity counts it as a wall, so no path depends on killing it).

## The kind tag of a decoration's kind (kind.deco_<name>, written by tools/content/tables_decorations.gd).
const KIND_TAG := &"decoration"
## A room's least side for a colonnade (FR3).
const COLONNADE_SIDE := 5
## The chance that a room of a colonnade biome, large enough, gets its pillars (FR3: one room in two).
const COLONNADE_CHANCE := 0.5
## The fewest props a clump grows after its seed (FR3).
const CLUMP_LEAST := 1
## The most props a clump grows after its seed (FR3).
const CLUMP_MOST := 3
## "No cell".
const NO_CELL := Vector2i(-1, -1)


# The state of one room's dressing.
class _Room extends RefCounted:
	var run: RunSession
	var dfloor: DungeonFloor
	var room: Rect2i
	var biome: BiomeDef
	var rng: SeededRng
	var out: Array[Entity]
	# The room's placement cells left, in row order (placed and refused ones are removed).
	var cells: Array[Vector2i] = []
	# The connected parts of the open cells of the room and its ring now (keeps_room_open's count).
	var parts: int = 0


## Places the decorations of [param dfloor] through run.factory, drawing on [param rng] (dressing:<f>); returns them in
## placement order.
static func place(run: RunSession, dfloor: DungeonFloor, rng: SeededRng) -> Array[Entity]:
	var out: Array[Entity] = []
	if run == null or run.factory == null or dfloor == null or rng == null:
		return out
	for i in range(1, dfloor.rooms.size()):
		var room := dfloor.rooms[i]
		var biome := dfloor.biome_at(RawMap.room_center(room))
		if biome == null or biome.decorations.is_empty() or biome.clutter <= 0.0:
			continue
		var job := _Room.new()
		job.run = run
		job.dfloor = dfloor
		job.room = room
		job.biome = biome
		job.rng = rng
		job.out = out
		var count := count_for(room, biome, rng)
		job.cells = placement_cells(dfloor, room)
		job.parts = _open_parts(dfloor, room, NO_CELL)
		match biome.layout:
			BiomeDef.Layout.CLUMPS:
				_clumps(job, count)
			BiomeDef.Layout.COLONNADE:
				_colonnade(job, count)
			_:
				_scatter(job, count)
	return out


## How many props [param room] of [param biome] takes (FR2): its area x the biome's clutter x a factor between 0.5 and
## 1.5 (one [code]next_float[/code] on [param rng]), rounded.
static func count_for(room: Rect2i, biome: BiomeDef, rng: SeededRng) -> int:
	var factor := 0.5 + rng.next_float()
	return maxi(0, roundi(float(room.size.x * room.size.y) * biome.clutter * factor))


## The cells of [param room] a decoration may take now, in row order ([method placeable]).
static func placement_cells(dfloor: DungeonFloor, room: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var c := Vector2i(x, y)
			if placeable(dfloor, c):
				out.append(c)
	return out


## True when a decoration may stand on [param c] (the class description's placement cell; the room's connectivity is
## [method keeps_room_open]'s).
static func placeable(dfloor: DungeonFloor, c: Vector2i) -> bool:
	if not dfloor.is_walkable(c) or Spawner.is_reserved(dfloor, c) or not dfloor.occupancy.at(c).is_empty():
		return false
	var index := dfloor.room_at(c)
	if index < 0 or is_doorway(dfloor, dfloor.rooms[index], c):
		return false
	for d: Vector2i in Dir8.ALL8:
		if dfloor.occupancy.interactable_at(c + d) != null:
			return false
		var blocker := dfloor.occupancy.blocker_at(c + d)
		if blocker != null and not blocker.can_move and blocker.stats != null:
			return false
	return true


## True when [param c], a cell of [param room], is a doorway (FR4): orthogonally beside a walkable cell outside the
## room's rectangle.
static func is_doorway(dfloor: DungeonFloor, room: Rect2i, c: Vector2i) -> bool:
	for d: Vector2i in Dir8.CARDINAL4:
		var n := c + d
		if not room.has_point(n) and dfloor.is_walkable(n):
			return true
	return false


## True when a fixed blocker on [param c] would leave the open cells of [param room] and its one-cell ring as connected
## as they are now (FR4): no part of them is cut from another. Open: walkable and free of fixed blockers (living
## creatures do not block); moves are 8-way without cutting wall corners (DungeonFloor.corner_ok).
static func keeps_room_open(dfloor: DungeonFloor, room: Rect2i, c: Vector2i) -> bool:
	return _open_parts(dfloor, room, c) <= _open_parts(dfloor, room, NO_CELL)


## The pillar cells of a colonnade in [param room] (FR3), in row order: two rows along its longer sides (rows when it
## is at least as wide as tall), one step in from the walls, on every other cell from the second.
static func pillar_cells(room: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var wide := room.size.x >= room.size.y
	for y in range(room.position.y + 1, room.end.y - 1):
		for x in range(room.position.x + 1, room.end.x - 1):
			var along := x - room.position.x if wide else y - room.position.y
			var across := y - room.position.y if wide else x - room.position.x
			var across_last := (room.size.y if wide else room.size.x) - 2
			if along % 2 == 1 and (across == 1 or across == across_last):
				out.append(Vector2i(x, y))
	return out


## True when [param e] is a decoration prop (its kind's tag).
static func is_decoration(e: Entity) -> bool:
	return e != null and e.kind != null and e.kind.kind_tag == KIND_TAG


# SCATTER: [param count] props, each on a drawn cell, each a drawn decoration.
static func _scatter(job: _Room, count: int) -> void:
	for _prop in count:
		var cell := _draw_cell(job, job.cells)
		if cell == NO_CELL:
			return
		_put(job, job.biome.decorations[job.rng.next_int(0, job.biome.decorations.size())], cell)


# CLUMPS: seeds and their growth until [param count] props stand.
static func _clumps(job: _Room, count: int) -> void:
	var placed := 0
	while placed < count:
		var first := _draw_cell(job, job.cells)
		if first == NO_CELL:
			return
		var template := job.biome.decorations[job.rng.next_int(0, job.biome.decorations.size())]
		_put(job, template, first)
		placed += 1
		var clump: Array[Vector2i] = [first]
		var grow := job.rng.next_int(CLUMP_LEAST, CLUMP_MOST + 1)
		for _more in grow:
			if placed >= count:
				break
			var cell := _draw_cell(job, _beside(job, clump))
			if cell == NO_CELL:
				break
			_put(job, template, cell)
			clump.append(cell)
			placed += 1


# COLONNADE: the pillars (a room large enough, one room in two), then the rest of [param count] scattered.
static func _colonnade(job: _Room, count: int) -> void:
	var tall: Array[EntityTemplate] = []
	for template: EntityTemplate in job.biome.decorations:
		if template != null and template.blocks_sight:
			tall.append(template)
	var placed := 0
	if job.room.size.x >= COLONNADE_SIDE and job.room.size.y >= COLONNADE_SIDE and not tall.is_empty() \
			and job.rng.next_float() < COLONNADE_CHANCE:
		var pillar := tall[job.rng.next_int(0, tall.size())]
		for cell: Vector2i in pillar_cells(job.room):
			if not job.cells.has(cell):
				continue
			job.cells.erase(cell)
			var parts := _open_parts(job.dfloor, job.room, cell)
			if parts > job.parts:
				continue
			job.parts = parts
			_spawn(job, pillar, cell)
			placed += 1
	_scatter(job, count - placed)


# The room's placement cells left that lie orthogonally beside a cell of [param clump], in row order.
static func _beside(job: _Room, clump: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Vector2i in job.cells:
		for d: Vector2i in Dir8.CARDINAL4:
			if clump.has(c + d):
				out.append(c)
				break
	return out


# Draws a cell of [param pool] (a list of the room's placement cells): one next_int a try; a cell that would cut the
# room apart is dropped (from the pool and the room's cells) and another drawn. NO_CELL when none is left. The cell
# returned is removed from the room's cells, and the room's parts become those with it closed.
static func _draw_cell(job: _Room, pool: Array[Vector2i]) -> Vector2i:
	while not pool.is_empty():
		var index := job.rng.next_int(0, pool.size())
		var cell := pool[index]
		pool.remove_at(index)
		job.cells.erase(cell)
		var parts := _open_parts(job.dfloor, job.room, cell)
		if parts <= job.parts:
			job.parts = parts
			return cell
	return NO_CELL


# Places [param template] on [param cell] (already taken out of the room's cells, the parts already counted with it
# closed); a null entry of the biome's list places nothing, and the parts are counted again with the cell open.
static func _put(job: _Room, template: EntityTemplate, cell: Vector2i) -> void:
	if template != null:
		_spawn(job, template, cell)
	else:
		job.parts = _open_parts(job.dfloor, job.room, NO_CELL)


static func _spawn(job: _Room, template: EntityTemplate, cell: Vector2i) -> void:
	var prop := job.run.factory.spawn(template, cell, {"dfloor": job.dfloor})
	if prop != null:
		job.out.append(prop)


# The connected parts of the open cells of [param room] grown by one cell (in bounds), [param closed] counted as
# blocked (NO_CELL: none): open = [method _open]; 8-way moves without cutting wall corners.
static func _open_parts(dfloor: DungeonFloor, room: Rect2i, closed: Vector2i) -> int:
	var area := room.grow(1)
	var seen := {}
	var parts := 0
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var start := Vector2i(x, y)
			if seen.has(start) or not _open(dfloor, start, closed):
				continue
			parts += 1
			seen[start] = true
			var queue: Array[Vector2i] = [start]
			var head := 0
			while head < queue.size():
				var c := queue[head]
				head += 1
				for d: Vector2i in Dir8.ALL8:
					var n := c + d
					if seen.has(n) or not area.has_point(n) or not _open(dfloor, n, closed) \
							or not dfloor.corner_ok(c, n):
						continue
					seen[n] = true
					queue.append(n)
	return parts


# Open for the room's connectivity (FR4): walkable, not [param closed], and holding no blocker or one that moves. A
# creature that never moves (a plant) is a wall here, so no path depends on killing it; placeable keeps its
# neighbours clear, so it stays reachable.
static func _open(dfloor: DungeonFloor, c: Vector2i, closed: Vector2i) -> bool:
	if c == closed or not dfloor.is_walkable(c):
		return false
	var blocker := dfloor.occupancy.blocker_at(c)
	return blocker == null or blocker.can_move
