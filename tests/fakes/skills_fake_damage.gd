class_name SkillsFakeDamage
extends DamageService
## A DamageService for the skill tests: it records every request in arrival order and resolves it at once with a
## plain pipeline (victim check, the crit roll from the run's combat stream with one draw only when 0 < p < 1, no
## hooks, no resistance), recording NUMBER and SHAKE, then DEATH and a corpse at 0 HP, through the run's recorder.
## It stands in for M6's pipeline, so the tests check what the skill system sends and where the feedback nests.

## Every request received, in order.
var requests: Array[DamageRequest] = []
## Whether each resolved request crit, index-aligned with [member resolved].
var crits: Array[bool] = []
## The requests that reached a living combatant, in order.
var resolved: Array[DamageRequest] = []
## Ids of victims that die from their next resolved request whatever its amount, so a test can kill a target
## without depending on the damage formula's state (CombatFormulas belongs to M6).
var lethal_ids: Array[int] = []
# The run, weakly (the run holds this service).
var _run_ref: WeakRef


## Proposed (test helper): the fake pipeline of [param run].
static func make(run: RunSession) -> SkillsFakeDamage:
	var service := SkillsFakeDamage.new()
	service._run_ref = weakref(run)
	return service


func apply(req: DamageRequest) -> void:
	requests.append(req)
	var run := _run_ref.get_ref() as RunSession if _run_ref != null else null
	if run == null or run.registry == null:
		return
	var victim := run.registry.get_entity(req.victim_id)
	if victim == null or not victim.is_combatant():
		return
	var amount := req.amount
	var crit := false
	if req.can_crit and not req.true_damage and run.combat_rng != null and run.combat_rng.chance(req.crit_chance):
		crit = true
		amount *= maxf(1.0, req.crit_multiplier)
	amount = maxf(amount, 0.0)
	resolved.append(req)
	crits.append(crit)
	victim.stats.hp.damage(amount)
	run.recorder.emit(VisualEvent.number(victim.id, victim.cell, amount, Color.WHITE,
		req.element.id if req.element != null else &"", crit))
	run.recorder.emit(VisualEvent.shake(victim.id))
	if lethal_ids.has(victim.id):
		lethal_ids.erase(victim.id)
		victim.stats.hp.damage(victim.stats.hp.current)
	if victim.stats.hp.current <= 0.0:
		victim.life = Enums.LifeState.CORPSE
		run.recorder.emit(VisualEvent.death(victim.id, true))


## The ids of the victims of every request, in order.
func victim_ids() -> Array[int]:
	var out: Array[int] = []
	for req: DamageRequest in requests:
		out.append(req.victim_id)
	return out
