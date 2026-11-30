class_name OnHitConditionPassive
extends PassiveDef
## Venomous (DECISIONS CH9; ARCHITECTURE §33.3; [code]power.venomous[/code]'s passive): when its host's basic attack
## removes HP from a living victim, the victim gains [member stacks] of [member condition] (Poisoned). Spells, damage
## over time and reactions are not basic attacks, so they never add it. Stateless: the hook holds the host only and is
## tagged with the grant token's source.

## The condition added to the victim (cond.poisoned).
@export var condition: ConditionDef
## The stacks added per hit.
@export var stacks: int = 1


## Registers the DID_DEAL_DAMAGE observer on the host for the grant [param token].
func grant(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null:
		return
	var source: Object = host.passives.source_for(token) if host.passives != null else null
	host.hooks.add(HookRegistry.DID_DEAL_DAMAGE, HookRegistry.OBSERVE, _on_did_deal.bind(host), source)


## Removes the observer registered for [param token].
func revoke(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null or host.passives == null:
		return
	var source := host.passives.source_for(token)
	if source != null:
		host.hooks.remove_source(source)


# The observer: the host's own basic hit that removed HP adds the condition to its living victim.
func _on_did_deal(ctx_object: Object, host: Entity) -> void:
	var ctx := ctx_object as DamageContext
	if ctx == null or ctx.request == null or ctx.cancelled or condition == null or stacks <= 0:
		return
	if ctx.attacker != host or not ctx.request.is_basic or ctx.request.is_dot or ctx.lost <= 0.0:
		return
	var victim := ctx.victim
	if victim == null or not victim.is_alive() or victim.conditions == null or host == null:
		return
	victim.conditions.apply(condition, stacks, host.id, CombatFormulas.resolve(host, ctx.request.source_skill))
