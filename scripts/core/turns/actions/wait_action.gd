class_name WaitAction
extends Action
## Passes the turn (DECISIONS G5; Unity had no way to wait, turns_run spec Q31). Always valid, and what an invalid
## or missing AI decision degrades to (ARCHITECTURE §6.1 step 5). It records nothing: the round itself is the
## feedback, and a log line per wait would flood the log while resting.


## Creates a wait.
func _init() -> void:
	pass


## Always valid.
func validate(_run: RunSession, _actor: Entity) -> String:
	return ""


## Does nothing: the round goes on.
func execute(_run: RunSession, _actor: Entity) -> void:
	pass
