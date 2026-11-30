class_name WaitAction
extends Action
## Passes the turn (DECISIONS G5; Unity had no way to wait, turns_run spec Q31). Always valid, and what an invalid
## or missing AI decision degrades to (ARCHITECTURE §6.1 step 5). It records nothing: the round itself is the
## feedback, and a log line per wait would flood the log while resting.
##
## BE phase B7a (GDD §4.6 "Rest rules"): the Rest mode's waits carry [member resting]; within Chebyshev 2 of the
## Hunter's Camp campfire such a round heals the hero 2 % of its Max HP through its HP regeneration store (the hunt's
## hero tick, TurnSystem). A plain wait there heals nothing.

## BE (GDD §4.6): true for a wait of the Rest mode (Shift+R): the campfire's rest heal applies to its round.
var resting: bool = false


## Creates a wait; [param p_resting] marks a wait of the Rest mode.
func _init(p_resting: bool = false) -> void:
	resting = p_resting


## Always valid.
func validate(_run: RunSession, _actor: Entity) -> String:
	return ""


## Does nothing: the round goes on.
func execute(_run: RunSession, _actor: Entity) -> void:
	pass
