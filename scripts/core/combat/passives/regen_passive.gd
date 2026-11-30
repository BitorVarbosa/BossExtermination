class_name RegenPassive
extends PassiveDef
## Regeneration from gear (DECISIONS CU24; ARCHITECTURE §35.3): Regenerating. While granted, its host heals
## [member amount] at its start-of-turn tick every [member every] rounds (after rounds every - 1, 2 x every - 1, ...:
## the round count of TurnSystem, as G9's mana regeneration), through a TURN_STARTED observer tagged with the grant
## token's source. Stateless and draw-free: the round number decides, so a reload or a second wearer changes nothing.
## A NUMBER "+N" shows the HP actually gained; a heal at full health records nothing. The content resource is a
## template with amount 0: ItemForge copies it per rolled item with its tier's amount and interval (PassiveDef.tiered).

## HP healed each time.
@export var amount: int = 0
## Rounds between two heals (1 = every round).
@export var every: int = 4
# Gains below this are float noise.
const _EPSILON := 0.0001


## Registers the TURN_STARTED observer on the host for the grant [param token].
func grant(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null:
		return
	var source: Object = host.passives.source_for(token) if host.passives != null else null
	host.hooks.add(HookRegistry.TURN_STARTED, HookRegistry.OBSERVE, _on_turn_started.bind(host), source)


## Removes the observer registered for [param token].
func revoke(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null or host.passives == null:
		return
	var source := host.passives.source_for(token)
	if source != null:
		host.hooks.remove_source(source)


## True when a heal falls due at the tick of the round [param round_index] (rounds every - 1, 2 x every - 1, ...).
func due(round_index: int) -> bool:
	return every > 0 and (round_index + 1) % every == 0


## "Regenerates 1 every 4 turns" (UI_DESIGN 28.4); "Regenerates 1 a turn" every round.
func line() -> String:
	if amount <= 0 or every <= 0:
		return ""
	if every == 1:
		return "Regenerates %d a turn" % amount
	return "Regenerates %d every %d turns" % [amount, every]


## "1/4" (the HP and the rounds between two heals).
func short_text() -> String:
	return "%d/%d" % [amount, every]


# The observer: the context is the run; heals when the round's heal falls due.
func _on_turn_started(ctx_object: Object, host: Entity) -> void:
	var run := ctx_object as RunSession
	if run == null or run.turns == null or amount <= 0 or not due(run.turns.round_index):
		return
	if host == null or not host.is_alive() or host.stats == null or host.stats.hp == null:
		return
	var gained := host.stats.hp.heal(float(amount))
	if gained > _EPSILON and run.recorder != null:
		run.recorder.emit(VisualEvent.number(host.id, host.cell, gained, HealEffect.DEFAULT_COLOR, &"", false, "+"))
