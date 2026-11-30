class_name DamageFactorPassive
extends PassiveDef
## A champion's damage factor (DECISIONS CH8, CH9; ARCHITECTURE §33.3): every hit its host deals, basic or skill, is
## multiplied by [member percent] ÷ 100 in the WILL_DEAL_DAMAGE MODIFY band (before the victim's hooks, resistance and
## clamp). Its reactions (Thorny's) and its damage over time (Venomous's poison) keep the amounts its powers name. An enemy's Attack is 0 (its damage is its skill's base damage), so a percent
## on Attack would add nothing: this is how a champion hits harder (×1.25), and Mighty harder still (×1.5). It is
## deterministic, so DamageService's preview includes it. Stateless: the factor is the resource's, the hook is tagged
## with the grant token's source so the revoke removes exactly it.

## The factor in percent (125: a quarter more).
@export var percent: int = 100


## Registers the WILL_DEAL_DAMAGE modifier on the host for the grant [param token].
func grant(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null:
		return
	var source: Object = host.passives.source_for(token) if host.passives != null else null
	host.hooks.add(HookRegistry.WILL_DEAL_DAMAGE, HookRegistry.MODIFY, _on_will_deal.bind(host), source)


## Removes the modifier registered for [param token].
func revoke(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null or host.passives == null:
		return
	var source := host.passives.source_for(token)
	if source != null:
		host.hooks.remove_source(source)


## The factor as a multiplier (1.25 for 125).
func factor() -> float:
	return maxf(0.0, float(percent)) / 100.0


## Addition (DECISIONS CU24, of Slaying): "Deals 15% more damage" ("less" below 100); "" at 100.
func line() -> String:
	var change := percent - 100
	if change == 0:
		return ""
	return "Deals %d%% %s damage" % [absi(change), "more" if change > 0 else "less"]


## Addition: "+15%".
func short_text() -> String:
	return "%+d%%" % (percent - 100)


## The product of every DamageFactorPassive granted to [param e] (1 for none): the previews' share of the hook's work.
static func total_factor(e: Entity) -> float:
	var total := 1.0
	if e == null or e.passives == null:
		return total
	for def: PassiveDef in e.passives.granted():
		var own := def as DamageFactorPassive
		if own != null:
			total *= own.factor()
	return total


# The modifier: the host's outgoing hit times the factor.
func _on_will_deal(ctx_object: Object, host: Entity) -> void:
	var ctx := ctx_object as DamageContext
	if ctx == null or ctx.cancelled or ctx.attacker != host or ctx.request == null:
		return
	if ctx.request.is_dot or ctx.request.source_passive != null:
		return
	ctx.amount *= factor()
