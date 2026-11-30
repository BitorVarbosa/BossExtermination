class_name SwapAction
extends Action
## Swaps the actor with an adjacent living guild member (DECISIONS GU22; ARCHITECTURE §20.6): the hero's move into a
## member (RunQueries.bump_action), whatever the member's order, and a member's step through another member on its
## path (CompanionBrain). The corner rule of a step applies (G13); nothing else may stand in the way, and neither may
## be rooted ([member Entity.can_move]). Both MOVE events are recorded in the actor's turn, so the replay plays them in
## one wave; the hero's arrival then does what a step does (MoveAction.arrive: a pile, the stairs line, the stash).
## A member swapped out of its Hold cell walks back on its next turn.

## Proposed: the refusal when the other entity is not a living member of the party.
const NOT_MEMBER_REASON := "Only a member of your party can swap places."

## Proposed: the entity id of the member to swap with.
var member_id: int = 0


## Creates a swap with the member whose id is [param p_member_id].
func _init(p_member_id: int) -> void:
	member_id = p_member_id


## "" when the actor and the member can swap now, else the reason: not a living party member, not a neighbour, a
## corner squeeze, or one of them cannot move.
func validate(run: RunSession, actor: Entity) -> String:
	if actor == null or not actor.is_alive() or not actor.can_move:
		return MoveAction.STUCK_REASON
	var dfloor: DungeonFloor = run.current_floor if run != null else null
	var member := _member(run)
	if dfloor == null or member == null or member == actor:
		return NOT_MEMBER_REASON
	if not member.can_move:
		return MoveAction.BLOCKED_REASON
	if not Dir8.is_adjacent(actor.cell, member.cell):
		return MoveAction.FAR_REASON
	if not dfloor.corner_ok(actor.cell, member.cell):
		return MoveAction.CORNER_REASON
	return ""


## Moves the actor onto the member's cell and the member onto the actor's, records both MOVE events, then the actor's
## arrival (MoveAction.arrive).
func execute(run: RunSession, actor: Entity) -> void:
	var dfloor := run.current_floor
	var member := _member(run)
	var from_cell := actor.cell
	var to_cell := member.cell
	dfloor.occupancy.move(actor, to_cell)
	dfloor.occupancy.move(member, from_cell)
	run.recorder.emit(VisualEvent.move(actor.id, from_cell, to_cell))
	run.recorder.emit(VisualEvent.move(member.id, to_cell, from_cell))
	MoveAction.arrive(run, actor, to_cell)
	# DECISIONS FR10: a trap on either cell fires on its arrival.
	Traps.step_on(run, actor)
	Traps.step_on(run, member)


# The living party member [member member_id] names, or null.
func _member(run: RunSession) -> Entity:
	if run == null or run.party == null or run.registry == null:
		return null
	var member := run.registry.get_entity(member_id)
	if member == null or not member.is_alive() or not run.party.is_member(member):
		return null
	return member
