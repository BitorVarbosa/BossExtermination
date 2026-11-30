class_name Flee
extends RefCounted
## BE phase B3 (GDD §11.5 "Flee step"; §18.4: lifted from DD's CompanionBrain.step_away_from, the guild member's
## retreat): the step a fleeing Timid or Skittish creature takes. Pure and deterministic: ties break by the distance
## to its home (its haven), then in Dir8.ALL8 order, so a run replays exactly. Never instantiated.
## 1. Among the neighbours it can step to (free, no corner cutting, never a hazard), the one with the greatest Chebyshev
##    distance to the threat, only when it beats the current distance; ties go to the cell nearest home, then ALL8.
## 2. When none gains distance, a sidestep that keeps it (the same tie-breaks), at most [constant MAX_SIDESTEPS] in a
##    row.
## 3. Otherwise it is cornered: [constant Entity.NO_CELL].
## DD's step_away_from (several threats, a haven) is kept as [method step_away_from]; CompanionBrain still holds DD's
## copy for the run summary's health fraction.

## GDD §11.5: the most sidesteps in a row.
const MAX_SIDESTEPS := 2


## The cell [param mover] steps to on [param dfloor] fleeing a threat on [param threat_cell], with [param home] as its
## haven and [param sidesteps_taken] sidesteps already taken in a row (class description); [constant Entity.NO_CELL]
## when it is cornered or cannot walk.
static func step(dfloor: WorldMap, mover: Entity, threat_cell: Vector2i, home: Vector2i,
		sidesteps_taken: int = 0) -> Vector2i:
	if dfloor == null or mover == null or not mover.can_move:
		return Entity.NO_CELL
	var now := Dir8.chebyshev(mover.cell, threat_cell)
	var best := Entity.NO_CELL
	var best_gap := now
	var best_home := 1 << 30
	var side := Entity.NO_CELL
	var side_home := 1 << 30
	for d: Vector2i in Dir8.ALL8:
		var c := mover.cell + d
		if not dfloor.can_step(mover.cell, c, mover) or Roaming.is_hazard(dfloor, c):
			continue
		var gap := Dir8.chebyshev(c, threat_cell)
		var to_home := Dir8.chebyshev(c, home)
		if gap > now:
			if gap > best_gap or (gap == best_gap and to_home < best_home):
				best = c
				best_gap = gap
				best_home = to_home
		elif gap == now and to_home < side_home:
			side = c
			side_home = to_home
	if best != Entity.NO_CELL:
		return best
	if side != Entity.NO_CELL and sidesteps_taken < MAX_SIDESTEPS:
		return side
	return Entity.NO_CELL


## DD's retreat (lifted from CompanionBrain.step_away_from): a step for [param mover] on [param dfloor] to the neighbour
## that gets it out of reach of [param threats] (farther from the nearest one), nearest [param haven]; ties in Dir8
## order. Null when cornered.
static func step_away_from(dfloor: WorldMap, mover: Entity, threats: Array[Entity], haven: Vector2i) -> Action:
	if dfloor == null or mover == null or not mover.can_move or threats.is_empty():
		return null
	var now := _closest(mover.cell, threats)
	var best := Entity.NO_CELL
	var best_gap := now
	var best_haven := 1 << 30
	for d: Vector2i in Dir8.ALL8:
		var c := mover.cell + d
		if not dfloor.can_step(mover.cell, c, mover):
			continue
		var gap := _closest(c, threats)
		if gap <= now:
			continue
		var to_haven := Dir8.chebyshev(c, haven)
		if gap > best_gap or (gap == best_gap and to_haven < best_haven):
			best = c
			best_gap = gap
			best_haven = to_haven
	return MoveAction.new(best) if best != Entity.NO_CELL else null


# The smallest Chebyshev distance from [param cell] to [param threats] (a large number for none).
static func _closest(cell: Vector2i, threats: Array[Entity]) -> int:
	var gap := 1 << 30
	for e: Entity in threats:
		gap = mini(gap, Dir8.chebyshev(cell, e.cell))
	return gap
