class_name Action
extends RefCounted
## Base of every turn action: one player or AI decision that costs a turn (ARCHITECTURE §7.2, DECISIONS G20).
## The turn system validates exhaustively before it executes, so a validated action never fails and a rejection
## costs nothing and returns a short player-facing reason (DECISIONS G4; Unity wasted turns on failed executes,
## turns_run spec Q2). Actions mutate state at once and record VisualEvents; they never wait for the view.
##
## The turn system calls [method validate] and [method execute] back to back for the same actor, so nothing can
## change in between (Unity ran the player's start-of-turn tick between the two, turns_run spec Q1). An AI decision
## that fails [method validate] becomes a WaitAction (ARCHITECTURE §6.1 step 5).


## Virtual: "" when [param _actor] may perform this action now in [param _run], else a short player-facing reason
## ("Not enough mana"). Pure: no state change, no RNG draw. The base action is always valid.
func validate(_run: RunSession, _actor: Entity) -> String:
	return ""


## Virtual: performs the action for [param _actor] in [param _run], recording its visuals through
## [code]run.recorder[/code]. Only called right after [method validate] returned "", so it never fails. The base
## action does nothing.
func execute(_run: RunSession, _actor: Entity) -> void:
	pass


## Virtual: true only for DescendAction, which ends the round at once (DECISIONS G6, ARCHITECTURE §6.1 step 4).
func ends_round() -> bool:
	return false
