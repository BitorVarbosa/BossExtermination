class_name VampiricPassive
extends PassiveDef
## Vampiric (DECISIONS SM7; [code]passive.vampiric[/code]): when its wearer's basic attack deals damage (more than 0
## HP removed), the wearer heals [member amount], shown as a heal number and a log line ("Your Vampiric Long Sword heals
## you 1."); nothing at full health. Spells, item casts, damage over time and reactions are not basic attacks, so they
## never heal. The content resource is a template with amount 0: ItemForge copies it per rolled weapon with its tier's
## amount and the weapon's name, so the content itself is never changed. It works from either hand, and two Vampiric
## weapons are two grants, so they heal twice.

## HP healed per basic hit (the property's tier value).
@export var amount: int = 0
## BE phase B2 (GDD §7.12 "Vampiric (extended)", §5.3 Bloodthirst): the share of the HP the basic hit removed that it
## also heals (0.15 = 15 %); with a share, a hit that removed HP heals at least 1.
@export var percent: float = 0.0
## The weapon's name for the log line ("Vampiric Long Sword"); empty = the passive's own name.
var item_name: String = ""


## Registers the DID_DEAL_DAMAGE observer on the host for the grant [param token], tagged with the token's source so
## the revoke removes exactly it. The handler holds the host only; the run comes with each hit (DamageContext.run).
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


# The observer: heals the host after its own basic hit removed HP.
func _on_did_deal(ctx_object: Object, host: Entity) -> void:
	var ctx := ctx_object as DamageContext
	if ctx == null or ctx.request == null or ctx.cancelled or (amount <= 0 and percent <= 0.0):
		return
	if ctx.attacker != host or not ctx.request.is_basic or ctx.request.is_dot or ctx.lost <= 0.0:
		return
	if host == null or not host.is_alive() or host.stats == null or host.stats.hp == null:
		return
	var gained := host.stats.hp.heal(heal_for(ctx.lost))
	if gained <= 0.0001 or ctx.run == null or ctx.run.recorder == null:
		return
	ctx.run.recorder.emit(VisualEvent.number(host.id, host.cell, gained, CombatText.COLOR_HEAL, &"", false, "+"))
	var label := item_name if not item_name.is_empty() else CombatText.def_name(self)
	ctx.run.recorder.emit(VisualEvent.log_line(CombatText.vampiric_line(host, label, gained, ctx.run),
			VisualEvent.TONE_COMBAT))


## BE phase B2 (GDD §7.12): the heal of a basic hit that removed [param lost] HP: [member amount] + [member percent] ×
## lost, at least 1 when a percent is set and the hit removed HP.
func heal_for(lost: float) -> float:
	var heal := float(amount) + percent * maxf(0.0, lost)
	if percent > 0.0 and lost > 0.0:
		heal = maxf(1.0, heal)
	return heal

