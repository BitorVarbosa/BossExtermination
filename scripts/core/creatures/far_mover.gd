class_name FarMover
extends RefCounted
## BE phase B3 (GDD §4.10 "far-mover step", §12.5, §18.8): the cheap step of a director hunter far from the hero (a
## Morvath hunting undead; Pyraxis raiding or Wrathful in M3b). Outside the activity bubble, the world phase moves
## each such hunter one greedy step toward the hero per round ([method advance]: no pathfinding, no attack, no cast;
## blocked means no move); inside the bubble, a hunter farther than EnemyBrain.far_step_beyond (7) takes the same step
## as its chase (EnemyBrain.chase_step). Pure and deterministic; never instantiated.
## The greedy step: of the neighbours it can step to (free, no corner cutting), the one with the smallest Chebyshev
## distance to the target, only when it is closer than now; ties go to the smallest straight-line (squared Euclidean)
## distance, then Dir8.ALL8 order.


## The greedy step of [param mover] on [param dfloor] toward [param target] (the class description), or
## [constant Entity.NO_CELL] when no neighbour gets closer or it cannot walk.
static func next_cell(dfloor: WorldMap, mover: Entity, target: Vector2i) -> Vector2i:
	if dfloor == null or mover == null or not mover.can_move or not mover.is_alive():
		return Entity.NO_CELL
	var best := Entity.NO_CELL
	var best_gap := Dir8.chebyshev(mover.cell, target)
	var best_line := 1 << 30
	for d: Vector2i in Dir8.ALL8:
		var c := mover.cell + d
		if not dfloor.can_step(mover.cell, c, mover):
			continue
		var gap := Dir8.chebyshev(c, target)
		var line := (c - target).length_squared()
		if gap < best_gap or (gap == best_gap and best != Entity.NO_CELL and line < best_line):
			best = c
			best_gap = gap
			best_line = line
	return best


## The world phase's far-mover step (GDD §4.10): each living mover of [param movers] (the director's hunters outside
## the bubble, in the director's order) takes one greedy step toward [param run]'s hero, as a MoveAction (its MOVE is
## recorded; unseen, the replay skips it). Returns how many moved. B6's WorldDirector calls it at step 6.
static func advance(run: RunSession, movers: Array[Entity]) -> int:
	if run == null or run.current_floor == null or run.player == null or not run.player.is_alive():
		return 0
	var moved := 0
	for e: Entity in movers:
		if e == null or not e.is_alive():
			continue
		var c := next_cell(run.current_floor, e, run.player.cell)
		if c == Entity.NO_CELL:
			continue
		var step := MoveAction.new(c)
		if step.validate(run, e).is_empty():
			step.execute(run, e)
			moved += 1
	return moved
