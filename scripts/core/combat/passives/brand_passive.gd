class_name BrandPassive
extends PassiveDef
## A weapon's brand (DECISIONS CU24, CU36; ARCHITECTURE §35.3): Flaming, Shocking, of Venom. When its host's basic hit
## removes HP from a living victim, it adds a reaction: a hit of [member element] for [member amount] (enqueued through
## DamageService.apply like Thorns, SM7: element-only, never a crit and never a basic attack, so it never triggers
## another brand), or, for a brand without an element, [member amount] stacks of [member condition] on the victim (a
## brand with both adds one stack and the hit). Two brands both fire. The reaction's request names this passive in
## [member DamageRequest.source_passive], so its log line reads "Your Flaming Long Sword burns the Goblin for 3."
## (CombatText.passive_brand_line). The content resource is a template with amount 0: ItemForge copies it per rolled
## weapon with its tier's amount and the weapon's name (PassiveDef.tiered).

## The element of the extra hit; null with a [member condition] adds only the condition.
@export var element: ElementDef
## The extra hit's damage; for a brand without an element, the stacks of [member condition] a hit adds.
@export var amount: int = 0
## The condition each hit adds, or null.
@export var condition: ConditionDef
## BE phase B2 (GDD §7.12): what triggers it (OnHitConditionPassive.TRIGGER_BASIC, DD's, or TRIGGER_ABILITY: the
## Emberheart Staff's Kindled).
@export var trigger: int = OnHitConditionPassive.TRIGGER_BASIC
## BE phase B2 (GDD §7.12): only hits of this element trigger it; null = any.
@export var element_filter: ElementDef
## The weapon's name for the log line ("Flaming Long Sword"); empty = the passive's own name.
var item_name: String = ""


## Registers the DID_DEAL_DAMAGE observer on the host for the grant [param token], tagged with the token's source.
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


## What the log line calls the brand: the weapon's name, else the passive's own.
func label() -> String:
	return item_name if not item_name.is_empty() else CombatText.def_name(self)


## The stacks of [member condition] each hit adds (one when the brand also hits).
func stacks() -> int:
	return 1 if element != null else maxi(1, amount)


## "Hits burn +3 Fire" / "Hits poison" (UI_DESIGN 28.4); a brand of several stacks reads "Hits poison x2".
func line() -> String:
	if element != null and amount > 0:
		return "Hits %s +%d %s" % [CombatText.brand_verb(element), amount, CombatText.def_name(element)]
	if condition != null:
		var many := stacks()
		return "Hits %s%s" % [CombatText.condition_verb(condition), " x%d" % many if many > 1 else ""]
	return ""


## "+3" for a hit, "x2" for the stacks of a condition.
func short_text() -> String:
	if element != null:
		return "+%d" % amount
	return "x%d" % stacks()


# The observer: the host's own basic hit that removed HP from a living victim adds the brand's reaction.
func _on_did_deal(ctx_object: Object, host: Entity) -> void:
	var ctx := ctx_object as DamageContext
	if ctx == null or ctx.request == null or ctx.cancelled or host == null:
		return
	if ctx.attacker != host or ctx.lost <= 0.0:
		return
	if not OnHitConditionPassive.triggers(ctx.request, trigger, element_filter):
		return
	var victim := ctx.victim
	if victim == null or not victim.is_alive():
		return
	# DECISIONS AT6: a brand is part of its strike: its condition and its hit scale with the strike's attribute.
	var strike := CombatFormulas.resolve(host, ctx.request.source_skill)
	if condition != null and victim.conditions != null:
		victim.conditions.apply(condition, stacks(), host.id, strike)
	if element == null or amount <= 0 or ctx.run == null or ctx.run.damage == null:
		return
	var hit := float(amount) * (1.0 + CombatFormulas.scaling(host, strike))
	var req := DamageRequest.make(host.id, victim.id, hit, element)
	req.source_passive = self
	ctx.run.damage.apply(req)
