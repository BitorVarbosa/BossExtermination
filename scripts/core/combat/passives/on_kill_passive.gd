class_name OnKillPassive
extends PassiveDef
## A reward for each kill (GDD §7.12, §9.8: the Bloodlust Talisman's Bloodlust and Trophies, DH's Vampiric Ring and
## Bloodlust Talisman): on DID_KILL, dispatched on the killer's own hooks right after a creature it killed died
## (DeathService, docs/build/CONTRACTS.md §3), the host heals [member heal_percent] of its Max HP and gains
## [member max_hp_per_kill] Max HP up to [member max_hp_cap] in all. The kill count lives in the host's
## Entity.passive_state under this passive's id (the definition stays stateless content); its Max HP rides on one
## FLAT modifier tagged with the grant token's source, so the revoke takes it off. BE phase B2; M3b's Legendary uses it
## (M3a has no user).

## The share of the host's Max HP each kill heals (Bloodlust 0.05).
@export var heal_percent: float = 0.0
## The Max HP each kill adds (Trophies 1).
@export var max_hp_per_kill: float = 0.0
## The most Max HP the kills add in all (Trophies 30; 0 = no cap).
@export var max_hp_cap: float = 0.0


## Registers the DID_KILL observer on the host for the grant [param token], and restores the Max HP of the kills
## already counted.
func grant(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null or host.passives == null:
		return
	var source := host.passives.source_for(token)
	host.hooks.add(HookRegistry.DID_KILL, HookRegistry.OBSERVE, _on_did_kill.bind(host, token), source)
	_refresh_bonus(host, token)


## Removes the observer and the Max HP bonus of [param token].
func revoke(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.passives == null:
		return
	var source := host.passives.source_for(token)
	if host.hooks != null:
		host.hooks.remove_source(source)
	var max_hp := _max_hp_stat(host)
	if max_hp != null:
		max_hp.remove_all_from_source(source)


## The kills counted on [param host] for this passive.
func kills_of(host: Entity) -> int:
	if host == null:
		return 0
	return int(host.passive_state.get(id, 0))


## The Max HP the counted kills give now (capped).
func bonus_for(kills: int) -> float:
	var bonus := max_hp_per_kill * float(maxi(0, kills))
	return minf(bonus, max_hp_cap) if max_hp_cap > 0.0 else bonus


# The observer: count the kill, refresh the Max HP bonus, heal the share of Max HP.
func _on_did_kill(ctx_object: Object, host: Entity, token: int) -> void:
	var ctx := ctx_object as DeathContext
	if ctx == null or host == null or not host.is_alive() or ctx.victim == host:
		return
	host.passive_state[id] = kills_of(host) + 1
	_refresh_bonus(host, token)
	if heal_percent <= 0.0 or host.stats == null or host.stats.hp == null:
		return
	var gained := host.stats.hp.heal(host.stats.hp.maximum() * heal_percent)
	if gained > 0.0001 and ctx.run != null and ctx.run.recorder != null:
		ctx.run.recorder.emit(VisualEvent.number(host.id, host.cell, gained, CombatText.COLOR_HEAL, &"", false, "+"))


# Replaces the Max HP modifier of [param token] with the bonus of the counted kills.
func _refresh_bonus(host: Entity, token: int) -> void:
	if max_hp_per_kill <= 0.0 or host.passives == null:
		return
	var max_hp := _max_hp_stat(host)
	if max_hp == null:
		return
	var source := host.passives.source_for(token)
	max_hp.remove_all_from_source(source)
	var bonus := bonus_for(kills_of(host))
	if bonus > 0.0:
		max_hp.add_modifier(StatModifier.new(bonus, Enums.StatModType.FLAT, source))


static func _max_hp_stat(host: Entity) -> Stat:
	if host == null or host.stats == null or host.stats.game == null or host.stats.game.stat_max_health == null:
		return null
	return host.stats.stat(host.stats.game.stat_max_health)
