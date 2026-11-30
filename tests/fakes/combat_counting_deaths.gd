class_name CombatCountingDeaths
extends DeathService
## A DeathService for the combat tests that counts the lethal calls it receives (Unity's CountingDeathHandler of
## DamagePipelineTests) and then runs the real death handling, so the tests can assert "called exactly once".

## The number of on_lethal calls.
var fake_calls: int = 0
## The victim ids passed to on_lethal, in order.
var fake_victim_ids: Array[int] = []


## Counts the call, then handles the death as the real service does.
func on_lethal(victim: Entity, req: DamageRequest) -> void:
	fake_calls += 1
	fake_victim_ids.append(victim.id if victim != null else 0)
	super.on_lethal(victim, req)
