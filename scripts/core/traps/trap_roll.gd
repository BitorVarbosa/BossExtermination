class_name TrapRoll
extends RefCounted
## Places a floor's traps (DECISIONS FR7, FR8, FR11, FR15; ARCHITECTURE §37.4): FloorBuilder's step 11, after the
## dressing, with the floor's fresh trap:<f> stream, so every other stream, entity and id of the floor is exactly as
## without traps. Each trap is a hidden prop (Entity.lurking, Entity.trap) on a lane cell, recorded in
## DungeonFloor.traps. Never instantiated.
##
## How many: [method count_for] (the default biome's BiomeDef.traps on a 40 x 40 floor, scaled by the floor's area and
## rounded up). Where (FR8): on a **lane** ([method lane_cells]) of a room other than room 0, at most one a room. The
## draws on trap:<f>, in this exact order (pinned by tests/test_traps_core.gd), for each trap while a lane cell is left:
## 1. one [code]next_int[/code] over the lane cells left (every room's lanes, in room order, each room's in row order);
##    the cell's room then leaves the pool;
## 2. one [code]Weighted.pick_entry[/code] over the rules' kinds;
## 3. for a teleport trap, one [code]next_int[/code] over its pair cells ([method pair_cells]); with none, that trap is
##    not placed (its draws are spent). A placed pair cell leaves the pool (no trap lies on a pair cell).
##
## A lane (FR8, FR15): a room's **entrances** are its doorways (Dressing.is_doorway) grouped where they touch (8-way),
## so a wide opening is one entrance. A lane cell lies on a shortest walk inside the room (8-way, without cutting wall
## corners, around fixed blockers) between two of its entrances, or, in a room with one entrance, between it and the
## room's centre (or the open cell nearest it). It is walkable, holds no entity, is no doorway, no reserved cell
## (Spawner.is_reserved), has no feature (an interactable) on it or beside it (8-way) and lies at least
## TrapRules.spawn_steps steps from the spawn.
##
## A placement reads the floor once ([method scan_floor]: what is open, taken, beside a feature, in which room), so its
## walks never ask the occupancy again; the floor does not change during it but for the traps' own props, which block
## nothing and whose cells DungeonFloor.traps names.

## "No cell".
const NO_CELL := Vector2i(-1, -1)


## A floor read once for a placement, cell by row-major index (DungeonFloor.cell_index).
class Scan extends RefCounted:
	## 1 where a creature can walk for the walks ([method TrapRoll.is_open]).
	var open: PackedByteArray = PackedByteArray()
	## 1 where any entity stands.
	var taken: PackedByteArray = PackedByteArray()
	## 1 on and beside (8-way) a living interactable (a feature).
	var near_feature: PackedByteArray = PackedByteArray()
	## The first room containing the cell (DungeonFloor.room_at), -1 outside every room.
	var room: PackedInt32Array = PackedInt32Array()


## The run's trap rules (GameConfig.traps), or null without them, in a bout or without a run (FR7).
static func rules_of(run: RunSession) -> TrapRules:
	if run == null or run.game == null or run.is_bout():
		return null
	return run.game.traps


## How many traps [param dfloor] takes (FR7): its default biome's BiomeDef.traps scaled by its area (TrapRules.count_for).
static func count_for(dfloor: DungeonFloor, rules: TrapRules) -> int:
	if dfloor == null or rules == null or dfloor.biomes.is_empty() or dfloor.biomes[0] == null:
		return 0
	return rules.count_for(dfloor.biomes[0].traps, dfloor.width * dfloor.height)


## Places the traps of [param dfloor] through run.factory, drawing on [param rng] (trap:<f>); returns them in placement
## order. Nothing without rules (or in a bout), a factory or a stream.
static func place(run: RunSession, dfloor: DungeonFloor, rng: SeededRng) -> Array[Trap]:
	var out: Array[Trap] = []
	var rules := rules_of(run)
	if rules == null or run.factory == null or dfloor == null or rng == null:
		return out
	var count := count_for(dfloor, rules)
	if count <= 0:
		return out
	var scan := scan_floor(dfloor)
	var from_spawn := walk_steps(dfloor, dfloor.spawn, Rect2i(), scan)
	var pool: Array[Vector2i] = []
	for i in range(1, dfloor.rooms.size()):
		pool.append_array(lane_cells(dfloor, i, rules, from_spawn, scan))
	while out.size() < count and not pool.is_empty():
		var cell := pool[rng.next_int(0, pool.size())]
		var room := scan.room[dfloor.cell_index(cell)]
		var rest: Array[Vector2i] = []
		for c: Vector2i in pool:
			if scan.room[dfloor.cell_index(c)] != room:
				rest.append(c)
		pool = rest
		var def := Weighted.pick_entry(rng, rules.kinds) as TrapDef
		if def == null or def.template == null:
			continue
		var pair := NO_CELL
		if def.effect == TrapDef.Effect.TELEPORT:
			var pairs := pair_cells(dfloor, cell, def.pair_steps, scan)
			if pairs.is_empty():
				continue
			pair = pairs[rng.next_int(0, pairs.size())]
			pool.erase(pair)
		var trap := put(run, dfloor, def, cell, pair)
		if trap != null:
			out.append(trap)
	return out


## Lays one trap of [param def] on [param cell] of [param dfloor] (its teleport [param pair]) through run.factory: its
## prop hidden (Entity.lurking) and linked (Entity.trap), the trap in DungeonFloor.traps. Draws nothing; [method place]
## and fixtures use it. Null without a template or a factory, or on a cell that already holds a trap.
static func put(run: RunSession, dfloor: DungeonFloor, def: TrapDef, cell: Vector2i,
		pair: Vector2i = NO_CELL) -> Trap:
	if run == null or run.factory == null or dfloor == null or def == null or def.template == null \
			or dfloor.traps.has_cell(cell):
		return null
	var prop := run.factory.spawn(def.template, cell, {"dfloor": dfloor})
	if prop == null:
		return null
	var trap := Trap.new()
	trap.def = def
	trap.cell = cell
	trap.room = dfloor.room_at(cell)
	trap.pair = pair
	trap.entity_id = prop.id
	# FR9: hidden until a sneaking party spots it; the player's side never perceives a lurking entity (CU9).
	prop.lurking = true
	prop.trap = trap
	dfloor.traps.add(trap)
	return trap


## Reads [param dfloor] once for a placement ([class Scan]).
static func scan_floor(dfloor: DungeonFloor) -> Scan:
	var scan := Scan.new()
	var n := dfloor.width * dfloor.height
	scan.open.resize(n)
	scan.taken.resize(n)
	scan.taken.fill(0)
	scan.near_feature.resize(n)
	scan.near_feature.fill(0)
	scan.room.resize(n)
	scan.room.fill(-1)
	for i in n:
		scan.open[i] = 1 if dfloor.terrain[i] == DungeonFloor.TERRAIN_FLOOR else 0
	for e: Entity in dfloor.occupancy.entities():
		var index := dfloor.cell_index(e.cell)
		if index < 0:
			continue
		scan.taken[index] = 1
		if scan.open[index] != 0 and not is_open(dfloor, e.cell):
			scan.open[index] = 0
		if e.is_alive() and e.interact != Enums.InteractKind.NONE:
			for d: Vector2i in [Vector2i.ZERO] + Dir8.ALL8:
				var near := dfloor.cell_index(e.cell + d)
				if near >= 0:
					scan.near_feature[near] = 1
	for r in dfloor.rooms.size():
		var rect := dfloor.rooms[r]
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var index := dfloor.cell_index(Vector2i(x, y))
				if index >= 0 and scan.room[index] < 0:
					scan.room[index] = r
	return scan


## The lane cells of room [param room_index] of [param dfloor] (the class description), in row order; empty for room
## 0. [param from_spawn] is [method walk_steps] from the spawn and [param scan] the floor's [method scan_floor] (each
## computed when not given).
static func lane_cells(dfloor: DungeonFloor, room_index: int, rules: TrapRules,
		from_spawn: PackedInt32Array = PackedInt32Array(), scan: Scan = null) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if dfloor == null or rules == null or room_index <= 0 or room_index >= dfloor.rooms.size():
		return out
	var read := scan if scan != null else scan_floor(dfloor)
	var room := dfloor.rooms[room_index]
	var steps := from_spawn if not from_spawn.is_empty() else walk_steps(dfloor, dfloor.spawn, Rect2i(), read)
	var entrances := entrances_of(dfloor, room)
	var walks: Array[PackedInt32Array] = []
	for entrance: Array[Vector2i] in entrances:
		walks.append(_walk_from(dfloor, entrance, room, read))
	# Each pair of walks whose ends meet: [walk a, walk b, their shortest length].
	var pairs: Array = []
	if entrances.size() == 1:
		var centre := _open_centre(dfloor, room, read)
		if centre != NO_CELL:
			var to_centre := walk_steps(dfloor, centre, room, read)
			var length := _at(dfloor, walks[0], centre)
			if length >= 0:
				pairs.append([walks[0], to_centre, length])
	else:
		for a in entrances.size():
			for b in range(a + 1, entrances.size()):
				var length := -1
				for c: Vector2i in entrances[b]:
					var d := _at(dfloor, walks[a], c)
					if d >= 0 and (length < 0 or d < length):
						length = d
				if length >= 0:
					pairs.append([walks[a], walks[b], length])
	if pairs.is_empty():
		return out
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var c := Vector2i(x, y)
			if not _trap_ok(dfloor, room, c, rules, steps, read):
				continue
			var index := dfloor.cell_index(c)
			for pair: Array in pairs:
				var da: int = (pair[0] as PackedInt32Array)[index]
				var db: int = (pair[1] as PackedInt32Array)[index]
				if da >= 0 and db >= 0 and da + db == int(pair[2]):
					out.append(c)
					break
	return out


## The entrances of [param room]: its doorways (Dressing.is_doorway) in row order, grouped where they touch (8-way),
## each group in row order, the groups by their first cell.
static func entrances_of(dfloor: DungeonFloor, room: Rect2i) -> Array:
	var doorways: Array[Vector2i] = []
	var is_doorway := {}
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var c := Vector2i(x, y)
			if dfloor.is_walkable(c) and Dressing.is_doorway(dfloor, room, c):
				doorways.append(c)
				is_doorway[c] = true
	var groups: Array = []
	var taken := {}
	for start: Vector2i in doorways:
		if taken.has(start):
			continue
		var group: Array[Vector2i] = []
		var queue: Array[Vector2i] = [start]
		taken[start] = true
		var head := 0
		while head < queue.size():
			var c := queue[head]
			head += 1
			group.append(c)
			for d: Vector2i in Dir8.ALL8:
				var n := c + d
				if not taken.has(n) and is_doorway.has(n):
					taken[n] = true
					queue.append(n)
		group.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return p.y < q.y or (p.y == q.y and p.x < q.x))
		groups.append(group)
	return groups


## The cells a teleport trap on [param trap_cell] may send its victim to (FR11), in row order: a cell of a room other
## than room 0, free (walkable, no entity at all), not reserved, no trap's, at least [param least_steps] steps away.
## [param scan] is the floor's [method scan_floor] (computed when not given; the traps laid since it was read are left
## out through DungeonFloor.traps).
static func pair_cells(dfloor: DungeonFloor, trap_cell: Vector2i, least_steps: int, scan: Scan = null) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var read := scan if scan != null else scan_floor(dfloor)
	var steps := walk_steps(dfloor, trap_cell, Rect2i(), read)
	for y in dfloor.height:
		for x in dfloor.width:
			var c := Vector2i(x, y)
			var index := dfloor.cell_index(c)
			if steps[index] < least_steps or read.room[index] <= 0 or read.taken[index] != 0 \
					or Spawner.is_reserved(dfloor, c) or dfloor.traps.has_cell(c) or c == trap_cell:
				continue
			out.append(c)
	return out


## Steps from [param origin] to every cell (-1 = unreachable): a breadth-first walk in Dir8.ALL8 order over open cells
## ([method is_open]), without cutting wall corners, kept inside [param inside] unless it is empty. [param scan] is the
## floor's [method scan_floor] (computed when not given).
static func walk_steps(dfloor: DungeonFloor, origin: Vector2i, inside: Rect2i, scan: Scan = null) -> PackedInt32Array:
	var origins: Array[Vector2i] = [origin]
	return _walk_from(dfloor, origins, inside, scan if scan != null else scan_floor(dfloor))


## True when a creature can walk [param c] for the lanes' and the pairs' walks: walkable, and free of fixed blockers
## (a blocker that never moves: a decoration, a chest, a plant; creatures that move do not block).
static func is_open(dfloor: DungeonFloor, c: Vector2i) -> bool:
	if not dfloor.is_walkable(c):
		return false
	var blocker := dfloor.occupancy.blocker_at(c)
	return blocker == null or blocker.can_move


# FR8's rules for one cell of [param room] (its lanes aside). A room cell is never a corridor cell.
static func _trap_ok(dfloor: DungeonFloor, room: Rect2i, c: Vector2i, rules: TrapRules,
		from_spawn: PackedInt32Array, scan: Scan) -> bool:
	var index := dfloor.cell_index(c)
	if index < 0 or dfloor.terrain[index] != DungeonFloor.TERRAIN_FLOOR or scan.taken[index] != 0 \
			or scan.near_feature[index] != 0 or Spawner.is_reserved(dfloor, c):
		return false
	if from_spawn[index] < rules.spawn_steps or Dressing.is_doorway(dfloor, room, c) or dfloor.traps.has_cell(c):
		return false
	return true


# A multi-source walk from [param origins] (open ones only), kept inside [param inside] unless it is empty. It works on
# row-major indices: a diagonal step needs both orthogonal side cells walkable (DungeonFloor.corner_ok's rule); the
# steps found do not depend on the order the neighbours are tried.
static func _walk_from(dfloor: DungeonFloor, origins: Array[Vector2i], inside: Rect2i, scan: Scan) -> PackedInt32Array:
	var w := dfloor.width
	var h := dfloor.height
	var terrain := dfloor.terrain
	var open := scan.open
	var steps := PackedInt32Array()
	steps.resize(w * h)
	steps.fill(-1)
	var x0 := 0
	var y0 := 0
	var x1 := w
	var y1 := h
	if inside.has_area():
		x0 = maxi(0, inside.position.x)
		y0 = maxi(0, inside.position.y)
		x1 = mini(w, inside.end.x)
		y1 = mini(h, inside.end.y)
	var queue := PackedInt32Array()
	for origin: Vector2i in origins:
		if origin.x < x0 or origin.y < y0 or origin.x >= x1 or origin.y >= y1:
			continue
		var index := origin.y * w + origin.x
		if steps[index] >= 0 or open[index] == 0:
			continue
		steps[index] = 0
		queue.append(index)
	var head := 0
	while head < queue.size():
		var index := queue[head]
		head += 1
		@warning_ignore("integer_division")
		var y := index / w
		var x := index - y * w
		var next_steps := steps[index] + 1
		for dy in range(-1, 2):
			var ny := y + dy
			if ny < y0 or ny >= y1:
				continue
			for dx in range(-1, 2):
				var nx := x + dx
				if (dx == 0 and dy == 0) or nx < x0 or nx >= x1:
					continue
				var next := ny * w + nx
				if steps[next] >= 0 or open[next] == 0:
					continue
				if dx != 0 and dy != 0 and (terrain[index + dx] != DungeonFloor.TERRAIN_FLOOR
						or terrain[index + dy * w] != DungeonFloor.TERRAIN_FLOOR):
					continue
				steps[next] = next_steps
				queue.append(next)
	return steps


# The room's centre when it is open, else the open cell of the room nearest it (Chebyshev; ties in row order);
# NO_CELL when the room has none.
static func _open_centre(dfloor: DungeonFloor, room: Rect2i, scan: Scan) -> Vector2i:
	var centre := RawMap.room_center(room)
	var at := dfloor.cell_index(centre)
	if at >= 0 and scan.open[at] != 0:
		return centre
	var best := NO_CELL
	var best_d := 1 << 30
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var c := Vector2i(x, y)
			var index := dfloor.cell_index(c)
			var d := Dir8.chebyshev(c, centre)
			if d < best_d and index >= 0 and scan.open[index] != 0:
				best_d = d
				best = c
	return best


# The steps of [param c] in [param steps] (-1 out of bounds or unreachable).
static func _at(dfloor: DungeonFloor, steps: PackedInt32Array, c: Vector2i) -> int:
	var index := dfloor.cell_index(c)
	return steps[index] if index >= 0 and index < steps.size() else -1
