class_name PoiAction
extends Action
## The hero's 1-turn act at a POI (GDD §4.2, §13.1, §18.4: DD's EncounterAction became PoiAction): opening a trader's
## panel (which starts a trade session), drinking from a fountain, inspecting a clue site, accepting or turning in a
## quest. Opening any other POI window is free and is the UI's (PoiWorld.interact says which); refusals cost nothing.
## The checks are PoiWorld.act_reason's (reach first: Chebyshev 1, never across a wall corner), the act
## PoiWorld.do_act's, after a bump toward the prop. The action holds the PoiWorld it acts on, so it needs nothing of
## the session beyond the run's services. The POIs module (B5) owns it; B7's RunQueries builds it.

## The acts.
enum Act {
	## Open the trader's panel: 1 turn, starts the trade session (reopening while still adjacent is free).
	TRADE,
	## Drink from a fountain.
	DRINK,
	## Inspect a clue site (once).
	INSPECT,
	## Accept the giver's quest.
	ACCEPT,
	## Turn the giver's quest in ([member choice]: the chosen reward of a choice of three).
	COMPLETE,
}

## The POI run state the act works on.
var world: PoiWorld
## Proposed: the POI prop's entity id.
var target_id: int = 0
## Proposed: the act (an [enum Act] value).
var act: int = Act.TRADE
## Proposed: a choice of three's pick (0-2); -1 for none.
var choice: int = -1


## The act [param p_act] at the POI prop [param p_target_id] of [param p_world] (with [param p_choice] for a
## choice-of-three turn-in).
func _init(p_world: PoiWorld, p_target_id: int, p_act: int, p_choice: int = -1) -> void:
	world = p_world
	target_id = p_target_id
	act = p_act
	choice = p_choice


## "" when the hero can do the act now, else the refusal (PoiWorld.act_reason). Pure: no draw, no change.
func validate(run: RunSession, actor: Entity) -> String:
	if run == null or actor == null or actor != run.player:
		return InteractAction.UNABLE_REASON
	if world == null:
		return Pois.NOWHERE_REASON
	return world.act_reason(run, target_id, act, choice)


## Records a bump toward the prop, then does the act (PoiWorld.do_act).
func execute(run: RunSession, actor: Entity) -> void:
	var target := run.registry.get_entity(target_id) if run.registry != null else null
	if target == null:
		return
	run.recorder.emit(VisualEvent.bump(actor.id, actor.cell, target.cell, target.id))
	world.do_act(run, target_id, act, choice)
