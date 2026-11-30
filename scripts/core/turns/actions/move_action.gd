class_name MoveAction
extends Action
## Steps to an adjacent free cell, 8-way with no corner cutting (ARCHITECTURE §7.2; DECISIONS G13, G17), then, for the
## player, picks up the pile lying there as part of the move (G22): everything that fits goes to the bag, the rest
## stays on the floor. The only way an actor walks: Occupancy.move changes the cell and a MOVE visual is recorded.
## Unity allowed diagonal steps between wall corners (turns_run spec Q28) and never picked anything up on a step
## (entities spec §3.10, Q25).
##
## The player's step also tells it about the feature it arrives on (UI_DESIGN 8.5 "Floors") and ends the stash
## session when it walks out of reach of the stash chest (DECISIONS G24; UI_DESIGN 4.12).

## The refusal of a diagonal step between two wall corners (UI_DESIGN 6.12).
const CORNER_REASON := "You can't squeeze between the walls."
## The refusal of a step onto a blocked cell (UI_DESIGN 6.12).
const BLOCKED_REASON := "Something is in the way."
## The refusal of a step into a wall.
const WALL_REASON := "There is a wall in the way."
## The refusal of a step to a cell that is not a neighbour.
const FAR_REASON := "You can only step to a neighbouring cell."
## The refusal for an actor that cannot walk (dead, or a prop).
const STUCK_REASON := "You can't move."
## The log line of stepping onto the stairs (UI_DESIGN 8.5).
const STAIRS_LINE := "There are stairs down here (>)."
## The log line of stepping onto the exit door (UI_DESIGN 8.5).
const EXIT_LINE := "The exit is here (<): you can leave the dungeon."

## Proposed: the destination cell (adjacent to the actor).
var to: Vector2i = Vector2i.ZERO


## Creates a move to [param p_to].
func _init(p_to: Vector2i) -> void:
	to = p_to


## "" when [code]run.current_floor.can_step(actor.cell, to, actor)[/code], else the reason: not a neighbour, a wall,
## a corner squeeze ([constant CORNER_REASON]) or a blocking entity ([constant BLOCKED_REASON]). Pure.
func validate(run: RunSession, actor: Entity) -> String:
	if actor == null or not actor.is_alive() or not actor.can_move:
		return STUCK_REASON
	var dfloor: DungeonFloor = run.current_floor if run != null else null
	if dfloor == null:
		return STUCK_REASON
	if not Dir8.is_adjacent(actor.cell, to):
		return FAR_REASON
	if not dfloor.is_walkable(to):
		return WALL_REASON
	if not dfloor.corner_ok(actor.cell, to):
		return CORNER_REASON
	if not dfloor.is_free(to, actor):
		return BLOCKED_REASON
	return ""


## Moves the actor (Occupancy.move) and records MOVE. For the run's player it then picks up the pile on
## [member to] (ItemPiles.pick_up: PICKUP, LOG, DESPAWN of an emptied pile), logs the stairs or the exit door it
## stands on, and closes the stash when no stash chest is within reach any more. Addition (DECISIONS FR10): then a
## trap on [member to] fires on the actor, unless it is of the party and the trap is found (Traps.step_on).
func execute(run: RunSession, actor: Entity) -> void:
	var dfloor := run.current_floor
	var from_cell := actor.cell
	dfloor.occupancy.move(actor, to)
	run.recorder.emit(VisualEvent.move(actor.id, from_cell, to))
	arrive(run, actor, to)
	# DECISIONS FR10: a trap on the cell fires on the arrival (Traps.step_on).
	Traps.step_on(run, actor)


## Proposed addition (DECISIONS GU22): what the run's player's arrival on [param cell] does after the step was made
## and recorded (a move, or a swap with a guild member, SwapAction): the pile there is picked up, the stairs or the exit
## door are logged, the stash closes out of reach. Nothing for any other actor.
static func arrive(run: RunSession, actor: Entity, cell: Vector2i) -> void:
	if actor != run.player:
		return
	var dfloor := run.current_floor
	var pile_entity := dfloor.occupancy.pile_at(cell)
	if pile_entity != null:
		ItemPiles.pick_up(run, actor, pile_entity)
	var feature := dfloor.occupancy.feature_at(cell)
	if feature != null:
		var line := STAIRS_LINE if feature.interact == Enums.InteractKind.STAIRS_DOWN else EXIT_LINE
		run.recorder.emit(VisualEvent.log_line(line, VisualEvent.TONE_INFO))
	if run.stash_open and dfloor.find_near(cell, Enums.InteractKind.STASH) == null:
		run.close_stash()
