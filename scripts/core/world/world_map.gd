class_name WorldMap
extends RefCounted
## The map of a run: static terrain, biomes (and BE's regions), the entities standing on it (occupancy) and the
## player's memory and field of view (ARCHITECTURE §5.2; GDD §18.3). Every movement, sight and placement rule asks it,
## so the free-cell rule (DECISIONS G17) and the no-corner-cutting rule (G13) are written once, here, replacing Unity's
## two competing "free cell" notions (README D9) and its corner-cutting diagonals (A13). Its terrain never changes
## once played (BE phase A2 removed DD's one exception, a champion room carved when its door opened). Arrays are
## row-major: index = y * width + x (y-down, DECISIONS T2).
##
## BE phase B0 moved DD's DungeonFloor here as WorldMap (GDD §18.4). DD's FloorBuilder still builds it as one floor of
## the dungeon run until B7 retires that run; BE's WorldBuilder (B4) builds the island into the same class: the five
## terrain ids of Enums.Terrain (DD's wall and floor bytes are its ROCK and GROUND), the per-cell region and biome
## indexes, the regions and the 13 × 13 view box of GDD §18.8. B4 owns this file from then on.

## Proposed: the terrain byte of a wall cell (BE: Enums.Terrain.ROCK).
const TERRAIN_WALL := Enums.Terrain.ROCK
## Proposed: the terrain byte of a floor cell (BE: Enums.Terrain.GROUND).
const TERRAIN_FLOOR := Enums.Terrain.GROUND
## BE phase B0 (GDD §10.3): the region index of a cell outside every region (the sea, and every cell of DD's floors).
const NO_REGION := 255
## BE phase B0 (GDD §4.10, §18.8): the hero's field-of-view radius; the view box is (2 × radius + 1) cells square.
const VIEW_RADIUS := 6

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
## Addition (milestone 22 step 3, DECISIONS LV15; ARCHITECTURE §41.4): the floor's boss (its room, kept clear of the
## floor's other spawns: Spawner.is_reserved), or null for none (every floor but a weekend's floor 9).
var boss: BossRoom = null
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
## BE phase B0 (GDD §10.3): the region of each cell, an index into [member regions], or [constant NO_REGION] (the sea;
## every cell of DD's floors). The WorldBuilder's regions step writes it; the lair and structure patches relabel it.
var region_index: PackedByteArray = PackedByteArray()
## BE phase B0 (GDD §10.3): the island's regions in id order (R0 "The Heartland" first); empty on DD's floors.
var regions: Array[WorldRegion] = []
## BE phase B0 (GDD §10.1): the campfire's cell, the island's center (48, 48 on Standard).
var center: Vector2i = Vector2i.ZERO
## BE phase B0 (GDD §18.8): the cells the last [method apply_view_box] covered (the hero's 13 × 13 field-of-view
## box); an empty rect before the first one.
var view_box: Rect2i = Rect2i()
## B4 (GDD §4.9, §18.8): the static sight blockers that are not terrain, per cell (1 = blocks): the landmarks flagged
## blocks_sight (the Old Watchstone). Empty on DD's floors. The field of view reads it with the terrain bytes instead
## of scanning entities.
var sight_blockers: PackedByteArray = PackedByteArray()
## B4 (GDD §10.7): 1 on every cell of a site's footprint (the camp disc, the lair clearing and wall, a structure's
## disc, a POI's 3 × 3, a shrine's template and margin...); empty on DD's floors. The WorldDirector's seed cells avoid
## them (GDD §12.7).
var site_cells: PackedByteArray = PackedByteArray()
# BE phase D1 (GDD §18.8): 1 when this map is a plain WorldMap, so the hot cell questions (cell_index, terrain_at,
# is_walkable, is_free, can_step, corner_ok, is_visible) read the terrain bytes inline; 0 for a subclass (a test floor
# that overrides in_bounds or is_walkable keeps its overrides asked); -1 until first asked.
var _plain: int = -1


## Proposed: a [param w] x [param h] floor number [param idx]: all walls, biome index 0, nothing explored or visible.
## BE phase B0: every cell outside every region ([constant NO_REGION]).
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
	region_index.resize(cell_count)
	region_index.fill(NO_REGION)


## Proposed: a floor drawn as text, one String per row (row 0 is the top, DECISIONS T2): "#" is a wall, every other
## character is floor. The width is the longest row; shorter rows end in walls. Tests, tools and fixtures use it;
## the generator builds floors from a RawMap instead. (Not named from_rows: a test helper subclass already uses that
## name with another signature.)
static func from_text(rows: Array[String], idx: int = 0) -> WorldMap:
	var w := 0
	for row: String in rows:
		w = maxi(w, row.length())
	var dfloor := WorldMap.new(idx, w, rows.size())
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
	if _plain < 0:
		_plain = 1 if get_script() == WorldMap else 0
	if _plain == 1:
		if c.x < 0 or c.y < 0 or c.x >= width or c.y >= height:
			return -1
	elif not in_bounds(c):
		return -1
	return c.y * width + c.x


## Proposed: the cell of the row-major [param cell_idx] (the inverse of [method cell_index]); (-1, -1) when it is out
## of range.
func cell_at(cell_idx: int) -> Vector2i:
	if width <= 0 or cell_idx < 0 or cell_idx >= width * height:
		return Vector2i(-1, -1)
	@warning_ignore("integer_division")
	return Vector2i(cell_idx % width, cell_idx / width)


## Proposed: sets the terrain byte of [param c] (an Enums.Terrain value: DD's [constant TERRAIN_WALL] is ROCK, its
## [constant TERRAIN_FLOOR] GROUND); ignored out of bounds. Only the builder (and fixtures) may call it: terrain is
## immutable once the map is played.
func set_terrain(c: Vector2i, code: int) -> void:
	var i := cell_index(c)
	if i >= 0 and i < terrain.size():
		terrain[i] = code


## BE phase B0 (GDD §10.5): the terrain id (Enums.Terrain) of [param c]; ROCK out of bounds.
func terrain_at(c: Vector2i) -> int:
	var i := cell_index(c)
	if i < 0 or i >= terrain.size():
		return Enums.Terrain.ROCK
	return terrain[i]


## True when [param c] is in bounds and GROUND, the only walkable terrain (entities are ignored).
func is_walkable(c: Vector2i) -> bool:
	if _plain == 1:
		if c.x < 0 or c.y < 0 or c.x >= width or c.y >= height:
			return false
		var k := c.y * width + c.x
		return k < terrain.size() and terrain[k] == TERRAIN_FLOOR
	var i := cell_index(c)
	return i >= 0 and i < terrain.size() and terrain[i] == TERRAIN_FLOOR


## True when the terrain of [param c] blocks sight: ROCK and TREE (DD's walls are ROCK), and every out-of-bounds
## cell. BE phase B0 (GDD §10.5): BUSH and WATER never block sight.
func terrain_blocks_sight(c: Vector2i) -> bool:
	var t := terrain_at(c)
	return t == Enums.Terrain.ROCK or t == Enums.Terrain.TREE


## True when [param c] blocks sight: its terrain, or a living sight-blocking entity on it (pillars, the Cyclops). A
## dead blocker no longer blocks (entities spec §2.15). B4 (GDD §4.9): or a static sight blocker of the island (a
## landmark flagged blocks_sight, [method static_blocks_sight]).
func blocks_sight(c: Vector2i) -> bool:
	return static_blocks_sight(c) or occupancy.sight_blocker_at(c) != null


## True when [param c] is free for standing (DECISIONS G17): walkable terrain and no blocking entity other than
## [param ignore]. Blocking: living combatants, chests, pillars. Corpses, piles, the stairs and the exit door never
## block. Movement, blink landings, summons, structures, stash placement and drops all use it.
func is_free(c: Vector2i, ignore: Entity = null) -> bool:
	if _plain < 0:
		_plain = 1 if get_script() == WorldMap else 0
	if _plain == 1:
		# is_walkable, inline (D1).
		if c.x < 0 or c.y < 0 or c.x >= width or c.y >= height:
			return false
		var k := c.y * width + c.x
		if k >= terrain.size() or terrain[k] != TERRAIN_FLOOR:
			return false
		return occupancy.blocker_at(c, ignore) == null
	return is_walkable(c) and occupancy.blocker_at(c, ignore) == null


## True when [param mover] may step from [param from_cell] to [param to_cell]: adjacent, free (the mover itself
## ignored) and not cutting a corner (DECISIONS G13).
func can_step(from_cell: Vector2i, to_cell: Vector2i, mover: Entity) -> bool:
	if _plain < 0:
		_plain = 1 if get_script() == WorldMap else 0
	if _plain == 0:
		return Dir8.is_adjacent(from_cell, to_cell) and is_free(to_cell, mover) and corner_ok(from_cell, to_cell)
	# BE phase D1 (GDD §18.8): the three questions inline on the terrain bytes (the AI asks this for every neighbour).
	var dx := to_cell.x - from_cell.x
	var dy := to_cell.y - from_cell.y
	if dx < -1 or dx > 1 or dy < -1 or dy > 1 or (dx == 0 and dy == 0):
		return false
	var tx := to_cell.x
	var ty := to_cell.y
	if tx < 0 or ty < 0 or tx >= width or ty >= height:
		return false
	var n := terrain.size()
	var k := ty * width + tx
	if k >= n or terrain[k] != TERRAIN_FLOOR:
		return false
	if dx != 0 and dy != 0:
		# The side cells (to.x, from.y) and (from.x, to.y) must be walkable terrain (corner_ok).
		var fx := from_cell.x
		var fy := from_cell.y
		if fx < 0 or fy < 0 or fx >= width or fy >= height:
			return false
		var side_a := fy * width + tx
		var side_b := ty * width + fx
		if side_a >= n or terrain[side_a] != TERRAIN_FLOOR or side_b >= n or terrain[side_b] != TERRAIN_FLOOR:
			return false
	return occupancy.blocker_at(to_cell, mover) == null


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


# --- BE phase B0: regions, biomes and the view box (GDD §10.3, §18.6, §18.8). B4 owns them from here on. -----------

## BE phase B0 (GDD §10.1): true when [param c] is land: inside the grid and in a region (the sea and DD's floors have
## no region).
func is_land(c: Vector2i) -> bool:
	return region_index_at(c) != NO_REGION


## BE phase B0 (GDD §10.3): the index of [param c]'s region in [member regions], or [constant NO_REGION] for the sea,
## an out-of-bounds cell or any cell of a DD floor.
func region_index_at(c: Vector2i) -> int:
	var i := cell_index(c)
	if i < 0 or i >= region_index.size():
		return NO_REGION
	return region_index[i]


## BE phase B0 (GDD §10.3): the region of [param c], or null outside every region.
func region_of(c: Vector2i) -> WorldRegion:
	var r := region_index_at(c)
	if r < 0 or r >= regions.size():
		return null
	return regions[r]


## BE phase B0 (GDD §10.2): the ring of [param c] (0 = R0 the Heartland), or -1 outside every region. A lair or
## structure patch keeps the ring of the region its cells were relabelled to.
func ring_of(c: Vector2i) -> int:
	var region := region_of(c)
	return region.ring if region != null else -1


## BE phase B0 (GDD §10.3): the index of [param c]'s biome in [member biomes], or -1 out of bounds.
func biome_index_at(c: Vector2i) -> int:
	var i := cell_index(c)
	if i < 0 or i >= biome_index.size():
		return -1
	return biome_index[i]


## BE phase B0 (GDD §10.3, §18.6): the biome of [param c] (a structure patch's exclusive biome included), or null:
## [method biome_at] under the name the GDD gives it.
func biome_of(c: Vector2i) -> BiomeDef:
	return biome_at(c)


## BE phase B0 (GDD §18.8): the hero's field-of-view box around [param origin]: (2 × [param radius] + 1) cells square,
## clipped to the map. Fov.compute_box (B4) computes sight inside it only.
func view_box_around(origin: Vector2i, radius: int = VIEW_RADIUS) -> Rect2i:
	var box := Rect2i(origin - Vector2i(radius, radius), Vector2i(2 * radius + 1, 2 * radius + 1))
	return box.intersection(Rect2i(0, 0, width, height))


## BE phase B0 (GDD §18.3 step 8, §18.8): applies a field of view computed only inside [param box]: [param mask] holds
## box.size.x × box.size.y bytes in the box's own row-major order (1 = visible). Clears [member visible] in the
## previous [member view_box], writes the new box, ORs it into [member explored], marks the entities standing on its
## visible cells as seen (lurkers excepted, as [method apply_view]) and remembers the box. Returns the entities seen
## for the first time, in occupancy order within row-major cell order, for MapMarkers.note_seen and first-sight lines.
## A reference implementation written by B0; B4 owns it and may make it cheaper, keeping the contract.
func apply_view_box(box: Rect2i, mask: PackedByteArray) -> Array[Entity]:
	var first_seen: Array[Entity] = []
	if visible.size() != width * height:
		visible.resize(width * height)
		visible.fill(0)
	var old := view_box.intersection(Rect2i(0, 0, width, height))
	for y in range(old.position.y, old.end.y):
		for x in range(old.position.x, old.end.x):
			visible[y * width + x] = 0
	var clipped := box.intersection(Rect2i(0, 0, width, height))
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var k := (y - box.position.y) * box.size.x + (x - box.position.x)
			if k < 0 or k >= mask.size() or mask[k] == 0:
				continue
			var i := y * width + x
			visible[i] = 1
			explored[i] = 1
			var here := Vector2i(x, y)
			if occupancy.is_empty_at(here):
				continue
			for e: Entity in occupancy.at(here):
				if not e.seen and not e.lurking:
					e.seen = true
					first_seen.append(e)
	view_box = clipped
	return first_seen


# --- B4: the island's static sight blockers, site footprints and the view update (GDD §4.9, §10.7, §18.8). ------

## B4 (GDD §4.9): true when [param c] blocks sight through static data alone: TREE or ROCK terrain (every cell out of
## bounds), or a landmark flagged blocks_sight ([member sight_blockers]). Creatures, structures and every other POI
## never block sight; DD's sight-blocking entities (pillars) are [method blocks_sight]'s.
func static_blocks_sight(c: Vector2i) -> bool:
	if terrain_blocks_sight(c):
		return true
	var i := cell_index(c)
	return i >= 0 and i < sight_blockers.size() and sight_blockers[i] != 0


## B4 (GDD §4.9, §13.4): marks [param c] as a static sight blocker (a landmark flagged blocks_sight) or clears it.
## Only the builder calls it (terrain and landmarks never change once played).
func set_static_sight_blocker(c: Vector2i, blocks: bool) -> void:
	var i := cell_index(c)
	if i < 0:
		return
	if sight_blockers.size() != width * height:
		sight_blockers.resize(width * height)
		sight_blockers.fill(0)
	sight_blockers[i] = 1 if blocks else 0


## B4 (GDD §10.7, §12.7): true when [param c] lies in a site's footprint ([member site_cells]).
func in_site_footprint(c: Vector2i) -> bool:
	var i := cell_index(c)
	return i >= 0 and i < site_cells.size() and site_cells[i] != 0


## B4 (GDD §10.1): the bearing of [param c] seen from [member center], in degrees (0 = north, clockwise).
func bearing_of(c: Vector2i) -> float:
	return WorldGeometry.bearing(center, c)


## B4 (GDD §10.1): the Euclidean distance of [param c] from [member center], in cells.
func distance_from_center(c: Vector2i) -> float:
	return WorldGeometry.distance(center, c)


## B4 (GDD §4.9, §18.3 step 8, §18.8): the hero's field of view from [param origin]: Fov.compute_box inside the
## (2 × radius + 3)-cell box (the 13 × 13 view box grown by one for the edge reveal), applied with
## [method apply_view_box]. Returns the entities seen for the first time (for MapMarkers.note_seen). The session
## calls it at the end of every round and at the run's start.
func update_view(origin: Vector2i, radius: int = VIEW_RADIUS, reveal_walls: bool = true) -> Array[Entity]:
	var box := Fov.view_box(self, origin, radius, reveal_walls)
	return apply_view_box(box, Fov.compute_box(self, origin, radius, reveal_walls))
