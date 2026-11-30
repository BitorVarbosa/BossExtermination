class_name BrandConditionEffect
extends ConditionEffect
## A brand (DECISIONS CU22, CU36; ARCHITECTURE §35.3): Fire Brand, Freezing Aura, Poison Brand, Excruciating Wounds.
## While it lasts, each basic hit of its host that removes HP from a living victim adds a reaction: a hit of
## [member element] for [member amount_per_stack] × stacks (enqueued through DamageService.apply like Thorns, SM7:
## element-only, never a crit and never a basic attack, so it never triggers another brand), or, with
## [member condition], one stack of that condition on the victim. Two brands both fire. The observer is tagged with
## the instance's source, so the expiry removes exactly it. The reaction's request names the brand in
## [member DamageRequest.source_condition] (not a damage over time), so its log line reads "Your Fire Brand burns the
## Goblin for 3." (CombatText.brand_line).

## The element of the extra hit; null with a [member condition] adds only the condition.
@export var element: ElementDef
## Damage of the extra hit per stack.
@export var amount_per_stack: float = 0.0
## The condition each hit adds (one stack), or null.
@export var condition: ConditionDef


## Registers this instance's DID_DEAL_DAMAGE observer on the host.
func on_apply(inst: ConditionInstance, host: Entity, _run: RunSession) -> void:
	if inst == null or host == null or host.hooks == null:
		return
	host.hooks.add(HookRegistry.DID_DEAL_DAMAGE, HookRegistry.OBSERVE, _on_did_deal.bind(inst, host),
		inst.source_for(self))


## Removes this instance's observer.
func on_expire(inst: ConditionInstance, host: Entity, _run: RunSession) -> void:
	if inst == null or host == null or host.hooks == null:
		return
	host.hooks.remove_source(inst.source_for(self))


## "Your hits burn +1 Fire per stack" / "Your hits poison" (with [param stacks]: the total now).
func describe(stacks: int) -> String:
	if element != null and amount_per_stack > 0.0:
		var amount := amount_per_stack * float(stacks) if stacks > 0 else amount_per_stack
		return "Your hits %s +%s %s%s" % [CombatText.brand_verb(element), Num.fmt(amount), CombatText.def_name(element),
			" per stack" if stacks <= 0 else ""]
	if condition != null:
		return "Your hits %s" % CombatText.condition_verb(condition)
	return ""


## "Your hits burn +3 Fire · 8 turns" / "Your hits poison · 8 turns" (UI_DESIGN 28.4).
func applied_line(def: ConditionDef, stacks: int) -> String:
	var line := describe(maxi(stacks, 1))
	return "" if line.is_empty() else line + ConditionEffect.turns_suffix(def, stacks)


# The observer: the host's own basic hit that removed HP from a living victim adds the brand's reaction.
func _on_did_deal(ctx_object: Object, inst: ConditionInstance, host: Entity) -> void:
	var ctx := ctx_object as DamageContext
	if ctx == null or ctx.request == null or ctx.cancelled or inst == null or inst.stacks <= 0:
		return
	if ctx.attacker != host or not ctx.request.is_basic or ctx.request.is_dot or ctx.lost <= 0.0:
		return
	if ctx.request.source_passive != null or ctx.request.source_condition != null:
		return
	var victim := ctx.victim
	if victim == null or not victim.is_alive() or host == null:
		return
	# DECISIONS AT6: a brand is part of its strike: its condition and its hit scale with the strike's attribute.
	var strike := CombatFormulas.resolve(host, ctx.request.source_skill)
	if condition != null and victim.conditions != null:
		victim.conditions.apply(condition, 1, host.id, strike)
	if element == null or amount_per_stack <= 0.0 or ctx.run == null or ctx.run.damage == null:
		return
	var hit := amount_per_stack * float(inst.stacks) * (1.0 + CombatFormulas.scaling(host, strike))
	var req := DamageRequest.make(host.id, victim.id, hit, element)
	req.source_condition = inst.def
	ctx.run.damage.apply(req)
