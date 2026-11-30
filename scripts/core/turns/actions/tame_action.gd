class_name TameAction
extends Action
## The hero tames an adjacent animal with a food from its bag (DECISIONS PE4; ARCHITECTURE §31.4): one turn (G20). The
## checks are Taming.reason's, the taming Taming.perform's. It makes no noise of its own: the hero is only there (ST3).

## Proposed: the entity id of the animal to tame.
var target_id: int = 0


## Creates the taming of the animal whose id is [param p_target_id].
func _init(p_target_id: int) -> void:
	target_id = p_target_id


## "" when the actor (the hero) can tame the animal now, else Taming's reason.
func validate(run: RunSession, actor: Entity) -> String:
	if run == null or actor == null or actor != run.player:
		return Taming.NOWHERE_REASON
	return Taming.reason(run, _target(run))


## Feeds the animal and builds the run's pet in its place (Taming.perform).
func execute(run: RunSession, _actor: Entity) -> void:
	Taming.perform(run, _target(run))


# The entity [member target_id] names, or null.
func _target(run: RunSession) -> Entity:
	if run == null or run.registry == null:
		return null
	return run.registry.get_entity(target_id)
