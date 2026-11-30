class_name HuntRewards
extends RefCounted
## BE's kill-reward rules on the run's hooks (GDD §6.6, §7.13, §9.13; docs/build/CONTRACTS.md §3 "ENTITY_DYING"): an
## ENTITY_DYING MODIFY handler that sets what a creature's death pays before DeathService grants it. Summons and
## director spawns give half the kill XP (GDD §6.6: ×0.5; a summon still pays, unlike DD's G28, but drops nothing and
## gives no quest credit), an Illuminated creature ×1.5 (M3b). The product is rounded half to even here, because
## DeathContext.xp is whole (a documented deviation from §6.6's single rounding; Experience.grant rounds the hunt rate
## once more). The session calls [method install] once on its run-wide registry (RunSession.hooks); tests call it
## too. Never instantiated.

## XP factor of a summon (GDD §6.6).
const SUMMON_FACTOR := 0.5
## XP factor of a director spawn (GDD §6.6, §12.7).
const DIRECTOR_FACTOR := 0.5
## XP factor of an Illuminated creature (GDD §6.6, §11.9; M3b).
const ILLUMINATED_FACTOR := 1.5


## Registers the ENTITY_DYING handler on [param hooks] (MODIFY band); [param source] tags it for removal. Returns the
## handler's registry token.
static func install(hooks: HookRegistry, source: Object = null) -> int:
	if hooks == null:
		return 0
	return hooks.add(HookRegistry.ENTITY_DYING, HookRegistry.MODIFY, _on_dying, source)


## The kill XP of a death after BE's factors ([param base] × the victim's factors, rounded half to even, at least 1
## when [param base] was above 0): what the ENTITY_DYING handler writes into DeathContext.xp.
static func xp_after_factors(base: int, victim: Entity) -> int:
	if base <= 0 or victim == null:
		return maxi(0, base)
	var factor := 1.0
	if victim.is_summon:
		factor *= SUMMON_FACTOR
	if victim.director_spawn:
		factor *= DIRECTOR_FACTOR
	if victim.illuminated:
		factor *= ILLUMINATED_FACTOR
	if is_equal_approx(factor, 1.0):
		return base
	return maxi(1, Num.round_to_int(float(base) * factor))


# The ENTITY_DYING handler: BE's XP factors; a summon pays its half XP but drops nothing and gives no credit.
static func _on_dying(ctx_object: Object) -> void:
	var ctx := ctx_object as DeathContext
	if ctx == null or ctx.is_player or ctx.victim == null:
		return
	var victim := ctx.victim
	if victim.is_summon:
		ctx.pays_reward = true
		ctx.dd_drop = false
		ctx.quest_credit = false
	ctx.xp = xp_after_factors(ctx.xp, victim)
