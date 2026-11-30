class_name ThornsPassive
extends PassiveDef
## Of Thorns (DECISIONS SM7; [code]passive.thorns[/code]): when an attacker standing next to the wearer (Chebyshev 1)
## removes HP from it with a basic attack, the attacker takes [member amount] damage back: element-less (no
## resistance), never a crit and never a basic attack, so it never triggers another Thorns. It is a reaction: the
## DID_TAKE_DAMAGE observer enqueues the request through DamageService.apply (the pipeline drains it after the hit),
## never changing HP itself; it can kill. The content resource is a template with amount 0: ItemForge copies it per
## rolled armour piece with its tier's amount. Two pieces are two grants, so they hurt twice.

## Damage sent back per hit (the property's tier value).
@export var amount: int = 0


## Registers the DID_TAKE_DAMAGE observer on the host for the grant [param token], tagged with the token's source.
func grant(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null:
		return
	var source: Object = host.passives.source_for(token) if host.passives != null else null
	host.hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, _on_did_take.bind(host), source)


## Removes the observer registered for [param token].
func revoke(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null or host.passives == null:
		return
	var source := host.passives.source_for(token)
	if source != null:
		host.hooks.remove_source(source)


# The observer: an adjacent attacker's basic hit that removed HP costs it [member amount], as an enqueued reaction.
func _on_did_take(ctx_object: Object, host: Entity) -> void:
	var ctx := ctx_object as DamageContext
	if ctx == null or ctx.request == null or ctx.cancelled or amount <= 0 or ctx.lost <= 0.0:
		return
	var attacker := ctx.attacker
	if attacker == null or attacker == host or not attacker.is_alive() or not ctx.request.is_basic:
		return
	if ctx.request.is_dot or ctx.request.source_passive != null or host == null:
		return
	if Dir8.chebyshev(attacker.cell, host.cell) != 1:
		return
	if ctx.run == null or ctx.run.damage == null:
		return
	var req := DamageRequest.make(host.id, attacker.id, float(amount), null)
	req.source_passive = self
	ctx.run.damage.apply(req)
