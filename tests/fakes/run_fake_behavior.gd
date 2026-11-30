class_name RunFakeBehavior
extends EnemyBehavior
## A scripted EnemyBehavior for the turn tests (M10): [method decide] asks [member decider], a
## [code]func(brain: EnemyBrain) -> Action[/code] (null decides nothing), and counts its calls, so a test controls
## exactly what an actor tries to do. Deciders must not capture entities: the behaviour sits on a template the entity
## holds, and a captured entity would make a reference cycle.

## What decide() asks; an invalid Callable decides nothing (null).
var decider: Callable
## How many times decide() ran.
var calls: int = 0


## Counts the call and returns what [member decider] decides for [param brain].
func decide(brain: EnemyBrain) -> Action:
	calls += 1
	if not decider.is_valid():
		return null
	return decider.call(brain) as Action
