class_name RunFakeAction
extends Action
## A scripted turn Action for the turn tests (M10): [method validate] returns [member reason], [method execute] counts
## the call and runs [member on_execute] ([code]func(run: RunSession, actor: Entity) -> void[/code]). It lets a test do
## something in the middle of a round (spawn a summon, submit again) through the real TurnSystem. (BE phase B7b removed
## its round-ending flag with the descend.)

## What validate() returns ("" = valid).
var reason: String = ""
## Called by execute() with the run and the actor; may be invalid (does nothing).
var on_execute: Callable
## How many times execute() ran.
var executed: int = 0


## Returns [member reason].
func validate(_run: RunSession, _actor: Entity) -> String:
	return reason


## Counts the call and runs [member on_execute].
func execute(run: RunSession, actor: Entity) -> void:
	executed += 1
	if on_execute.is_valid():
		on_execute.call(run, actor)
