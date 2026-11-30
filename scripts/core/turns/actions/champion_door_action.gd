class_name ChampionDoorAction
extends Action
## The hero opening a champion room's door (DECISIONS CH11, CH20; ARCHITECTURE §33.4): one turn (G20), the noise of
## opening a chest (ST3, Stealth.note_action). The checks are Champions.reason's, the opening Champions.open's; opening
## the door's window is the UI's and costs nothing.

## Proposed: the entity id of the door.
var target_id: int = 0


## Creates the opening of the door whose id is [param p_target_id].
func _init(p_target_id: int) -> void:
	target_id = p_target_id


## "" when the actor (the hero) can open the door now, else Champions' reason.
func validate(run: RunSession, actor: Entity) -> String:
	if run == null or actor == null or actor != run.player:
		return InteractAction.UNABLE_REASON
	return Champions.reason(run, _target(run))


## Records a bump toward the door, then opens it (Champions.open).
func execute(run: RunSession, actor: Entity) -> void:
	var target := _target(run)
	if target == null:
		return
	run.recorder.emit(VisualEvent.bump(actor.id, actor.cell, target.cell, target.id))
	Champions.open(run, target)


# The entity [member target_id] names, or null.
func _target(run: RunSession) -> Entity:
	if run == null or run.registry == null:
		return null
	return run.registry.get_entity(target_id)
