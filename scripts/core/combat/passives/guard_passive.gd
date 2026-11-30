class_name GuardPassive
extends PassiveDef
## A guard from gear (DECISIONS CU24; ARCHITECTURE §35.3): Guarding, of Protection. While granted, every hit its host
## takes loses [member amount], through a WILL_TAKE handler in the MODIFY band (before resistance; a hit never goes
## below 0), as G8's Guarded does: what it removes adds to DamageContext.absorbed (the "Guard -N" caption, "Blocked"
## and the log line). It is deterministic, so DamageService.guard_reduction (the previews) includes it. The handler is
## tagged with the grant token's source. The content resource is a template with amount 0: ItemForge copies it per
## rolled item with its tier's amount (PassiveDef.tiered).

## Damage removed from each incoming hit.
@export var amount: int = 0


## Registers the WILL_TAKE_DAMAGE modifier on the host for the grant [param token].
func grant(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null:
		return
	var source: Object = host.passives.source_for(token) if host.passives != null else null
	host.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.MODIFY, _on_will_take, source)


## Removes the modifier registered for [param token].
func revoke(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null or host.passives == null:
		return
	var source := host.passives.source_for(token)
	if source != null:
		host.hooks.remove_source(source)


## "Hits taken -2" (UI_DESIGN 28.4).
func line() -> String:
	return "Hits taken -%d" % amount if amount > 0 else ""


## "-2".
func short_text() -> String:
	return "-%d" % amount


## The damage it removes from one hit (the preview's share, DamageService.guard_reduction).
func reduction() -> float:
	return maxf(0.0, float(amount))


# The MODIFY handler: cuts the incoming amount, never below 0.
func _on_will_take(ctx_object: Object) -> void:
	var ctx := ctx_object as DamageContext
	if ctx == null or ctx.cancelled or not (ctx.amount > 0.0):
		return
	var cut := minf(ctx.amount, reduction())
	if cut <= 0.0:
		return
	ctx.amount -= cut
	ctx.absorbed += cut
