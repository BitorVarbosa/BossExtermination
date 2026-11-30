class_name OnHitConditionPassive
extends PassiveDef
## Venomous (DECISIONS CH9; ARCHITECTURE §33.3; [code]power.venomous[/code]'s passive): when its host's basic attack
## removes HP from a living victim, the victim gains [member stacks] of [member condition] (Poisoned). Spells, damage
## over time and reactions are not basic attacks, so they never add it. Stateless: the hook holds the host only and is
## tagged with the grant token's source.
##
## BE phase B2 (GDD §7.12 "On-hit condition (generalised)"): [member trigger] and [member element_filter] pick the hits
## that add it (OnHitConditionPassive.triggers, shared with BrandPassive).

## [member trigger]: the host's basic hit (DD's).
const TRIGGER_BASIC := 0
## [member trigger]: a direct hit of the host's own ability cast.
const TRIGGER_ABILITY := 1

## The condition added to the victim (cond.poisoned).
@export var condition: ConditionDef
## The stacks added per hit.
@export var stacks: int = 1
## BE phase B2 (GDD §7.12): what triggers it: [constant TRIGGER_BASIC] (DD: the host's basic hit) or
## [constant TRIGGER_ABILITY] (a direct hit of one of the host's own non-basic skills: Kindling).
@export var trigger: int = TRIGGER_BASIC
## BE phase B2 (GDD §7.12): only hits of this element trigger it; null = any element.
@export var element_filter: ElementDef
## BE phase B2 (GDD §7.12): the cap on the victim's resistance of [member element_filter] for the host's damage
## (Kindling 0.5); negative = none. Data only until the damage pipeline reads it (a gate request: DamageService is
## frozen).
@export var resist_cap: float = -1.0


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
	if ctx.attacker != host or not triggers(ctx.request, trigger, element_filter) or ctx.lost <= 0.0:
		return
	var victim := ctx.victim
	if victim == null or not victim.is_alive() or victim.conditions == null or host == null:
		return
	victim.conditions.apply(condition, stacks, host.id, CombatFormulas.resolve(host, ctx.request.source_skill))


## BE phase B2 (GDD §7.12): true when [param req] is a hit that fires a passive of [param trigger_kind]
## ([constant TRIGGER_BASIC]: a basic hit; [constant TRIGGER_ABILITY]: a direct hit of a non-basic skill) and, with
## [param element], of that element. Damage over time, reactions (a passive's or a condition's) and pushes never fire.
static func triggers(req: DamageRequest, trigger_kind: int, element: ElementDef = null) -> bool:
	if req == null or req.is_dot or req.is_push or req.source_passive != null or req.source_condition != null:
		return false
	if element != null and req.element != element:
		return false
	if trigger_kind == TRIGGER_ABILITY:
		return req.source_skill != null and not req.is_basic
	return req.is_basic
