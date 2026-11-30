class_name BossWardPassive
extends PassiveDef
## The gate's ward of an INVULNERABLE_UNTIL boss (GDD §7.12 "BossWardPassive", §12.3 "Gates"; Glacius, M3b): while it
## is granted, every hit on its host, damage over time included, is cancelled by an INTERCEPT WILL_TAKE_DAMAGE handler
## with the "WARDED" popup in the boss colour, and the first cancel of each cast logs one line ("The Frost Obelisks
## shield Glacius (2 left)."). Built on DD's GoldWardPassive pattern. BossGate grants it while a gate structure stands
## and revokes it when the last one falls, so the passive itself keeps no count: [member standing] (a Callable the gate
## supplies) reads the structures left for the log line. Refusing harmful conditions needs a condition hook the
## conditions module owns (see the bosses status file). Morvath has no gate, so M3a never grants it; the bosses module
## (B6) owns it.

## The popup over the warded boss.
const WARDED_TEXT := "WARDED"

## The log line of a warded cast: "%s" the structures' plural name, "%s" the boss, "%d" how many stand.
@export var log_format: String = "The %s shield %s (%d left)."
## The structures' plural name in the log line ("Frost Obelisks").
@export var structures_name: String = ""
## Returns how many gate structures stand (func() -> int), supplied by BossGate; an empty Callable logs no count.
var standing: Callable = Callable()


## Registers the INTERCEPT handler on the host for the grant [param token].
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


## "Immune to damage while its gate stands" (UI_DESIGN 28.4).
func line() -> String:
	return "Immune to damage while its gate stands"


# The INTERCEPT handler: cancels the hit with WARDED; the log line names the structures still standing.
func _on_will_take(ctx_object: Object, host: Entity) -> void:
	var ctx := ctx_object as DamageContext
	if ctx == null or ctx.cancelled or host == null:
		return
	var color := host.boss_def.color if host.boss_def != null else CombatText.COLOR_MUTED
	var left := int(standing.call()) if standing.is_valid() else -1
	var log_text := ""
	if not structures_name.is_empty() and left >= 0:
		log_text = log_format % [structures_name, host.display_name(), left]
	ctx.cancel(WARDED_TEXT, log_text, "", color)
