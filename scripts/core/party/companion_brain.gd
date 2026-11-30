class_name CompanionBrain
extends RefCounted
## The retreat step and the health fraction of DD's guild member brain (DECISIONS GU25; ARCHITECTURE §20.6). Pure, no
## randomness: ties break in Dir8 order, so a run replays exactly (GU31). Never instantiated.
##
## BE phase A3: kept as a lift for BE's creatures (GDD §18.4: [method step_away_from] becomes Flee, §11). DD's member
## AI (its orders, stances, requests, party awareness and fights) went with the party, so the step takes its floor, its
## mover and its haven as arguments instead of reading a member's state.

## Proposed: no cell.
const NO_CELL := Vector2i(-1, -1)


## A step for [param mover] on [param dfloor] to the neighbour that gets it out of reach of [param threats] (no longer
## adjacent to any of them, or at least farther), nearest [param haven] (DD: the hero or a Guardian); ties in Dir8
## order. Null when cornered.
static func step_away_from(dfloor: DungeonFloor, mover: Entity, threats: Array[Entity], haven: Vector2i) -> Action:
	if dfloor == null or mover == null or not mover.can_move or threats.is_empty():
		return null
	var now := _closest(mover.cell, threats)
	var best := NO_CELL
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
	return MoveAction.new(best) if best != NO_CELL else null


## The HP fraction of [param e]: 1 without stats, 0 when its maximum is <= 0.
static func fraction_of(e: Entity) -> float:
	if e == null or e.stats == null or e.stats.hp == null:
		return 1.0
	var top := e.stats.hp.maximum()
	if top <= 0.0:
		return 0.0
	return clampf(e.stats.hp.current / top, 0.0, 1.0)


# The smallest Chebyshev distance from [param cell] to [param threats] (a large number for none).
static func _closest(cell: Vector2i, threats: Array[Entity]) -> int:
	var gap := 1 << 30
	for e: Entity in threats:
		gap = mini(gap, Dir8.chebyshev(cell, e.cell))
	return gap
