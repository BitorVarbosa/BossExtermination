class_name DescendAction
extends Action
## Takes the stairs down (ARCHITECTURE §7.2, §7.10): valid when the actor stands on the stairs and the run can
## descend. It ends the round at once (DECISIONS G6): execute only sets [code]run.pending_descend[/code], and the turn
## system builds the next floor after the action, so neither floor's enemies act on that round (turns_run spec Q3).
## Unity descended from inside InteractAction, in the middle of the round (entities spec Q23).

## The refusal away from the stairs (UI_DESIGN 6.12).
const NO_STAIRS_REASON := "There are no stairs here."
## The refusal when the run cannot descend (it ended, or the final floor).
const CANNOT_REASON := "You can't go down from here."


## Creates a descend.
func _init() -> void:
	pass


## "" when [param actor] stands on the stairs (a stairs entity on its cell, or the floor's stairs cell) and
## [code]run.can_descend()[/code], else a reason. Pure.
func validate(run: RunSession, actor: Entity) -> String:
	if run == null or actor == null or not actor.is_alive() or not on_stairs(run.current_floor, actor):
		return NO_STAIRS_REASON
	if not run.can_descend():
		return CANNOT_REASON
	return ""


## Sets [code]run.pending_descend[/code]; RunSession.descend() does the floor change after the action.
func execute(run: RunSession, _actor: Entity) -> void:
	run.pending_descend = true


## Always true: a descend skips the other actors of the old floor (G6).
func ends_round() -> bool:
	return true


## Proposed: true when [param actor] stands on the stairs of [param dfloor]: a living stairs entity on its cell, or
## the floor's stairs cell when it has one.
static func on_stairs(dfloor: DungeonFloor, actor: Entity) -> bool:
	if dfloor == null or actor == null:
		return false
	var feature := dfloor.occupancy.feature_at(actor.cell)
	if feature != null and feature.interact == Enums.InteractKind.STAIRS_DOWN:
		return true
	return dfloor.has_stairs and dfloor.stairs == actor.cell
