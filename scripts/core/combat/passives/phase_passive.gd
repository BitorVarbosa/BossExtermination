class_name PhasePassive
extends PassiveDef
## A boss's HP-threshold phases (GDD §12.2 "Phases", §18.5 "PhasePassive for HP-threshold rules"): the first damage
## commit that leaves its living host at or below a phase's share of Max HP (BossPhase.hp_at_or_below; DD
## FrenzyPassive's trigger) starts that phase. A DID_TAKE_DAMAGE observer; the phase applies from the host's next
## decision and never reverts. Entering it changes the boss's kit, stats and passives (BossState.enter_phase), records
## the phase's banner (an ANNOUNCE in the boss colour, with the roar and trauma left to the presentation) and log line,
## then dispatches BossPhaseContext.PHASE_ENTERED on the run's hooks for the rules that react elsewhere (Morvath's
## graveyards raising their dead: the WorldDirector). One hit that crosses two thresholds enters both, in order.
##
## The definition stays stateless: the phase reached lives in the host's BossState (Entity.passive_state). BossSpawn
## grants one made in code to a boss whose BossDef has phases ([member phases] empty: the host's BossDef.phases).
## The bosses module (B6) owns it; Glacius's Rime Shell (M3b) is its other planned user.

## The ANNOUNCE id of a phase banner (VisualEvent.tag).
const ANNOUNCE_ID := &"boss_phase"

## The phases after the first, in order; empty = the host's BossDef.phases.
@export var phases: Array[BossPhase] = []


## Registers the DID_TAKE_DAMAGE observer on the host for the grant [param token].
func grant(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null:
		return
	var source: Object = host.passives.source_for(token) if host.passives != null else null
	host.hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, _on_did_take.bind(host), source)


## Removes the observer registered for [param token].
func revoke(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null or host.passives == null:
		return
	var source := host.passives.source_for(token)
	if source != null:
		host.hooks.remove_source(source)


## The phases this passive runs for [param host]: its own list, else the host's BossDef phases.
func phases_of(host: Entity) -> Array[BossPhase]:
	if not phases.is_empty():
		return phases
	if host != null and host.boss_def != null:
		return host.boss_def.phases
	var none: Array[BossPhase] = []
	return none


## Enters every phase whose threshold [param host]'s HP now meets, in order, recording each one through
## [param run] (null: no visuals, no hook). Returns how many phases it entered. The observer calls it; a test may too.
func check(host: Entity, run: RunSession) -> int:
	var state := BossState.of(host)
	if state == null or host == null or not host.is_alive() or host.stats == null or host.stats.hp == null:
		return 0
	var current := host.stats.hp.current
	var top := host.stats.hp.maximum()
	if current <= 0.0 or top <= 0.0:
		return 0
	var list := phases_of(host)
	var entered := 0
	while state.phase - 1 < list.size():
		var next := list[state.phase - 1]
		if next == null or current > top * next.hp_at_or_below:
			break
		var index := state.phase + 1
		state.enter_phase(host, index)
		entered += 1
		_record(host, next, run)
		if run != null and run.hooks != null:
			var ctx := BossPhaseContext.new()
			ctx.run = run
			ctx.boss = host
			ctx.phase_index = index
			ctx.phase = next
			run.hooks.dispatch(BossPhaseContext.PHASE_ENTERED, ctx)
	return entered


# The observer: a committed hit that removed HP may start the next phase.
func _on_did_take(ctx_object: Object, host: Entity) -> void:
	var ctx := ctx_object as DamageContext
	if ctx == null or ctx.cancelled or ctx.lost <= 0.0:
		return
	check(host, ctx.run)


# The phase's banner (ANNOUNCE, in the boss's colour by its id) and its log line.
static func _record(host: Entity, phase: BossPhase, run: RunSession) -> void:
	if run == null or run.recorder == null:
		return
	if not phase.banner.is_empty():
		var banner := VisualEvent.announce(ANNOUNCE_ID, phase.banner)
		banner.entity_id = host.id
		banner.boss = true
		if host.boss_def != null:
			banner.color = host.boss_def.color
		run.recorder.emit(banner)
	if not phase.log_line.is_empty():
		var entry := VisualEvent.log_line(phase.log_line, VisualEvent.TONE_DANGER)
		entry.entity_id = host.id
		run.recorder.emit(entry)
