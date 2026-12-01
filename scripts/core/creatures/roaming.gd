class_name Roaming
extends RefCounted
## BE phase B3 (GDD §11.3 "Roaming, home, leash and evade"): how a calm creature roams around its home. The cycle is a
## pause of [member EntityTemplate.roam_pause] turns (2-6), a walk to a goal one step a round, then a pause again. A
## goal is a free walkable cell within [member Entity.roam_radius] of home, never within [constant KEEP_CLEAR] of a POI,
## a chest or a structure, never on a hazard, and never in R0 for a Hostile. Goals and pauses come from
## [method mix] (world seed, entity id, [member Entity.roam_counter]), so roaming draws from no stream and can never
## shift another draw (GDD §11.12 rule 10). A roam path is A* inside the box of (2 × roam radius + 4) cells around home
## with at most [constant PATH_EXPANSIONS] expansions; a blocked step re-paths next round and
## [constant FAILS_FOR_NEW_GOAL] failed steps in a row pick a new goal. A creature farther from home than its roam
## radius (after a chase or a flee) takes home as its goal, on a windowed path (Pathfinder.find_path_window). Roam and
## flee paths treat hazard cells as blocked. The roam state lives in the brain (EnemyBrain.roam_goal, roam_wait,
## roam_fails, roam_path) and the entity (roam_counter). Never instantiated.
## BE phase B7b (GDD §18.8): the path found is kept ([member EnemyBrain.roam_path]) and followed step by step while its
## next cell stays free ([method follow]); a search runs once per goal and again only when the walk is blocked.

## GDD §11.3: goal cells tried per pick (each advances the roam counter); none passes -> a pause, then a new pick.
const GOAL_TRIES := 8
## GDD §11.3: the expansion cap of a roam path.
const PATH_EXPANSIONS := 64
## GDD §11.3: failed roam steps in a row before a new goal.
const FAILS_FOR_NEW_GOAL := 3
## GDD §11.3: a goal is never within this many cells (Chebyshev) of a POI, a chest or a structure.
const KEEP_CLEAR := 2
## GDD §11.3: the roam box's margin around the roam radius ((2 × radius + 4) cells across).
const BOX_MARGIN := 2

# 32-bit mask of the hash.
const _MASK := 0xFFFFFFFF
# The FNV-1a offset basis and prime (32-bit; the prime keeps every product below 2^57, so no 64-bit overflow).
const _FNV_BASIS := 0x811C9DC5
const _FNV_PRIME := 0x01000193
# The salt of the pause hash, apart from the goals'.
const _PAUSE_SALT := 0x5BD1E995


## This turn's roam action of [param brain]'s creature (the class description): a Wait while it pauses or cannot
## move, a step toward its goal otherwise.
static func step(brain: EnemyBrain) -> Action:
	var e := brain.self_entity
	var dfloor := brain.world()
	if e == null or dfloor == null or not e.can_move or not e.is_alive():
		return brain.wait()
	var home := e.home if e.home != Entity.NO_CELL else e.cell
	var strayed := Dir8.chebyshev(e.cell, home) > maxi(0, e.roam_radius)
	if brain.roam_wait < 0:
		brain.roam_wait = 0 if strayed else pause_for(brain.world_seed(), e)
	if strayed:
		brain.roam_goal = home
	elif e.roam_radius <= 0:
		brain.roam_goal = Entity.NO_CELL
		return brain.wait()
	if brain.roam_goal == Entity.NO_CELL:
		if brain.roam_wait > 0:
			brain.roam_wait -= 1
			return brain.wait()
		brain.roam_goal = next_goal(dfloor, e, brain.world_seed())
		if brain.roam_goal == Entity.NO_CELL:
			brain.roam_wait = pause_for(brain.world_seed(), e)
			return brain.wait()
	if e.cell == brain.roam_goal:
		brain.roam_goal = Entity.NO_CELL
		brain.roam_fails = 0
		brain.roam_wait = maxi(0, pause_for(brain.world_seed(), e) - 1)
		return brain.wait()
	var move: Action = follow(brain, dfloor, e)
	if move == null:
		if strayed:
			move = brain.step_toward(brain.roam_goal, true)
		else:
			move = brain.step_toward(brain.roam_goal, true, box_of(dfloor, e), PATH_EXPANSIONS)
		brain.roam_path.clear()
		if move != null:
			brain.roam_path.assign(brain.route_rest)
	if move == null:
		brain.roam_fails += 1
		if brain.roam_fails >= FAILS_FOR_NEW_GOAL:
			brain.roam_fails = 0
			brain.roam_goal = Entity.NO_CELL
			brain.roam_wait = pause_for(brain.world_seed(), e)
		return brain.wait()
	brain.roam_fails = 0
	return move


## BE phase B7b (GDD §18.8): the next step of [param brain]'s cached roam walk ([member EnemyBrain.roam_path], toward
## its [member EnemyBrain.roam_goal]) while that cell is a neighbour it can step to and holds no hazard; null (and the
## cache dropped) otherwise, and the walk searches a path again. A roaming creature searches once per goal, not once
## per step.
static func follow(brain: EnemyBrain, dfloor: WorldMap, e: Entity) -> Action:
	var path := brain.roam_path
	if path.is_empty():
		return null
	var next := path[0]
	if path[path.size() - 1] != brain.roam_goal or Dir8.chebyshev(next, e.cell) != 1 \
			or not dfloor.can_step(e.cell, next, e) or is_hazard(dfloor, next):
		path.clear()
		return null
	path.remove_at(0)
	return MoveAction.new(next)


## The roam box of [param e] on [param dfloor]: (2 × roam radius + 4) cells around its home (the class description),
## clipped to the map.
static func box_of(dfloor: WorldMap, e: Entity) -> Rect2i:
	var home := e.home if e.home != Entity.NO_CELL else e.cell
	var half := maxi(0, e.roam_radius) + BOX_MARGIN
	var box := Rect2i(home - Vector2i(half, half), Vector2i(2 * half + 1, 2 * half + 1))
	return box.intersection(Rect2i(0, 0, dfloor.width, dfloor.height)) if dfloor != null else box


## The next roam goal of [param e] on [param dfloor] with world seed [param world_seed]: up to [constant GOAL_TRIES]
## hashed cells within its roam radius of home (each try advances [member Entity.roam_counter]), the first that
## [method is_goal_ok] accepts; [constant Entity.NO_CELL] when none does or it does not roam.
static func next_goal(dfloor: WorldMap, e: Entity, world_seed: int) -> Vector2i:
	if dfloor == null or e == null or e.roam_radius <= 0:
		return Entity.NO_CELL
	var home := e.home if e.home != Entity.NO_CELL else e.cell
	var side := 2 * e.roam_radius + 1
	for _i in GOAL_TRIES:
		var h := mix(world_seed, e.id, e.roam_counter)
		e.roam_counter += 1
		var offset := Vector2i(h % side - e.roam_radius, (h >> 16) % side - e.roam_radius)
		var c := home + offset
		if c != e.cell and is_goal_ok(dfloor, e, c):
			return c
	return Entity.NO_CELL


## True when [param c] may be [param e]'s roam goal on [param dfloor] (the class description): free walkable land
## within its roam radius of home, no hazard, no POI, chest or structure within [constant KEEP_CLEAR], never R0
## for a Hostile (a map without regions has no R0), and (BE phase E1, GDD §11.3) never in a ring other than its home's:
## a creature roams only in its own ring, so an R2 Ogre Brute never strolls into R1 and the danger of a ring stays
## where the map shows it.
static func is_goal_ok(dfloor: WorldMap, e: Entity, c: Vector2i) -> bool:
	# BE phase D1 (GDD §18.8): the cheap tests first (R0 rejects most goals of a Hostile near the camp) and the
	# keep-clear scan without a list (Occupancy.has_site_near); every test is pure, so the answer is unchanged.
	if dfloor == null or e == null or not dfloor.in_bounds(c):
		return false
	var home := e.home if e.home != Entity.NO_CELL else e.cell
	if Dir8.chebyshev(c, home) > e.roam_radius:
		return false
	var ring := dfloor.ring_of(c)
	if e.disposition == Enums.Disposition.HOSTILE and ring == 0:
		return false
	var home_ring := dfloor.ring_of(home)
	if home_ring >= 0 and ring != home_ring:
		return false
	if not dfloor.is_free(c, e) or is_hazard(dfloor, c):
		return false
	return not dfloor.occupancy.has_site_near(c, KEEP_CLEAR)


## The pause before [param e]'s next roam walk (its template's roam_pause range, hashed from [param world_seed], its
## id and its roam counter); 0 for a range below 1.
static func pause_for(world_seed: int, e: Entity) -> int:
	var low := 2
	var high := 6
	if e != null and e.template != null:
		low = maxi(0, e.template.roam_pause.x)
		high = maxi(low, e.template.roam_pause.y)
	if e == null:
		return low
	return low + mix(world_seed ^ _PAUSE_SALT, e.id, e.roam_counter) % (high - low + 1)


## True when a living hazard's prop (Entity.hazard) stands on [param c] of [param dfloor]: roam and flee paths avoid it.
static func is_hazard(dfloor: WorldMap, c: Vector2i) -> bool:
	if dfloor == null:
		return false
	return dfloor.occupancy.hazard_at(c) != null


## A deterministic 32-bit hash of [param a], [param b] and [param c] (FNV-1a over their 32-bit words, then an
## avalanche of xor-shifts and multiplies kept below 2^62): roaming's only source of variety (GDD §11.3). Never
## negative.
static func mix(a: int, b: int, c: int) -> int:
	# BE phase D1 (GDD §18.8): the three words unrolled (no array per call); the same arithmetic in the same order.
	var h := _FNV_BASIS
	h = ((h ^ (a & _MASK)) * _FNV_PRIME) & _MASK
	h = ((h ^ ((a >> 32) & _MASK)) * _FNV_PRIME) & _MASK
	h = ((h ^ (b & _MASK)) * _FNV_PRIME) & _MASK
	h = ((h ^ ((b >> 32) & _MASK)) * _FNV_PRIME) & _MASK
	h = ((h ^ (c & _MASK)) * _FNV_PRIME) & _MASK
	h = ((h ^ ((c >> 32) & _MASK)) * _FNV_PRIME) & _MASK
	h ^= h >> 15
	h = (h * 0x2C1B3C6D) & _MASK
	h ^= h >> 12
	h = (h * 0x297A2D39) & _MASK
	h ^= h >> 15
	return h
