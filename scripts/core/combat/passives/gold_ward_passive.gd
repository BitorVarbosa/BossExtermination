class_name GoldWardPassive
extends PassiveDef
## Gold Fire Ward ([code]passive.goldward[/code], from the Fire Staff): when the host is about to take warded damage
## and its purse holds gold (Entity.purse, DECISIONS GU3: the gold it carries in this run; the treasury never pays),
## one coin is spent and the hit is cancelled by an INTERCEPT WILL_TAKE handler
## (before resistance, DoT ticks included, one gold per hit whatever the amount; combat_stats spec §2.32, README E4).
## The cancelled hit shows a "Warded" popup with a "-1 Gold" caption and a log line naming the gold (DECISIONS P6),
## where Unity showed nothing. The crit roll of a warded hit still happens, before the hooks (README E7).

## The coin's item ([code]item.gold[/code]): its name in the log line and the popup. The coin itself comes from the
## host's purse, never from a bag or the stash (DECISIONS GU3).
@export var gold_item: ItemDef
## The element warded; null wards every element, element-less damage included.
@export var warded_element: ElementDef


## Registers the ward's INTERCEPT handler on the host's hooks for the grant [param token], tagged with the token's
## source (PassivesComponent.source_for) so the revoke removes exactly it. The handler holds the host only (the log
## line tells the player from others by faction), so the registration keeps no reference to the run.
func grant(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null:
		return
	var source: Object = host.passives.source_for(token) if host.passives != null else null
	host.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.INTERCEPT, _on_will_take.bind(host), source)


## Removes the handler registered for [param token].
func revoke(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null or host.passives == null:
		return
	var source := host.passives.source_for(token)
	if source != null:
		host.hooks.remove_source(source)


## Proposed: true when an incoming hit of [param element] is warded (the same element, by identity or id; any
## element when [member warded_element] is null).
func wards(element: ElementDef) -> bool:
	if warded_element == null:
		return true
	if element == null:
		return false
	return element == warded_element or (element.id != &"" and element.id == warded_element.id)


# The INTERCEPT handler: spends one coin of the purse and cancels a warded hit.
func _on_will_take(ctx: Object, host: Entity) -> void:
	var damage := ctx as DamageContext
	if damage == null or damage.cancelled or damage.request == null:
		return
	if not wards(damage.request.element):
		return
	if gold_item == null or host == null or host.purse < 1:
		return
	host.purse -= 1
	damage.cancel("Warded", CombatText.ward_line(host, self, warded_element, gold_item, null),
			"-1 " + CombatText.def_name(gold_item), CombatText.COLOR_GOLD)
