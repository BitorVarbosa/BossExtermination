class_name EncounterAction
extends Action
## The hero's act at an encounter (DECISIONS EN7; ARCHITECTURE §32.4): one turn (G20), the noise of opening a chest
## (ST3, Stealth.note_action). The checks are Encounters.reason's, the act Encounters.act's; opening the window is the
## UI's and costs nothing.

## Proposed: the entity id of the encounter's prop.
var target_id: int = 0
## Proposed: the merchant's ware index (0 for the other kinds).
var choice: int = 0


## Creates the act at the prop whose id is [param p_target_id], choosing [param p_choice] (the merchant's ware).
func _init(p_target_id: int, p_choice: int = 0) -> void:
	target_id = p_target_id
	choice = p_choice


## "" when the actor (the hero) can do the act now, else Encounters' reason.
func validate(run: RunSession, actor: Entity) -> String:
	if run == null or actor == null or actor != run.player:
		return InteractAction.UNABLE_REASON
	return Encounters.reason(run, _target(run), choice)


## Records a bump toward the prop, then does the act (Encounters.act).
func execute(run: RunSession, actor: Entity) -> void:
	var target := _target(run)
	if target == null:
		return
	run.recorder.emit(VisualEvent.bump(actor.id, actor.cell, target.cell, target.id))
	Encounters.act(run, target, choice)


# The entity [member target_id] names, or null.
func _target(run: RunSession) -> Entity:
	if run == null or run.registry == null:
		return null
	return run.registry.get_entity(target_id)
