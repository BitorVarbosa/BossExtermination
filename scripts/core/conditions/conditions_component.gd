class_name ConditionsComponent
extends RefCounted
## The conditions on a combatant, in application order (combat_stats spec §2.24, §3.8; ARCHITECTURE §7.4). Stacks add
## up to the cap; a tick runs the instances newest first (tick effects, then decay, expiry at 0), and every change
## emits [signal changed], from which the run records the CONDITIONS visual (ARCHITECTURE §6.2). Applying records a
## POPUP with the display name in the condition's colour and the resulting stacks plus a log line (README E15), and an
## expiry logs "no longer ..."; both lines name a host other than the player (G15: the log hides them while it is out
## of view). Unity had no way to remove a condition: remove, cleanse and clear (on death, README
## D6) are new, and every removal runs the effects' on_expire, so modifiers, hooks and auras never outlive it.
##
## Semantics kept from Unity (README E11): stacking is additive up to max_stacks (at least 1) with no refresh mode,
## the source is the first applier's, on_tick runs before decay (N stacks of a flat DoT deal f x N(N+1)/2), and a
## condition first ticks at its host's next tick. Effects may change the list while it runs (a DoT tick that kills
## the host clears it): the tick walks a snapshot and skips instances that are gone.

## Emitted after any change to the list or to a stack count (notify-only).
signal changed

var _host: Entity
var _run: RunSession
var _instances: Array[ConditionInstance] = []


## Proposed: the conditions of [param host] in [param session] (the effects receive both).
func _init(host: Entity = null, session: RunSession = null) -> void:
	_host = host
	_run = session


## Adds [param stacks] of [param def] applied by the entity [param source_id] (0 = none): a new instance runs its
## effects' on_apply first, the stacks are capped at max_stacks, then on_stacks_changed runs. Returns the resulting
## stacks (0 for a null def, stacks <= 0 or a host that is no longer alive). Addition (DECISIONS AT6):
## [param scaling] is the attribute (Enums.Scaling) of the skill or strike that applied it, kept by a new instance for
## its damage over time (NONE: never scaled); a later application changes neither the applier nor it.
func apply(def: ConditionDef, stacks: int = 1, source_id: int = 0, scaling: int = Enums.Scaling.NONE) -> int:
	if def == null or stacks <= 0 or (_host != null and not _host.is_alive()):
		return 0
	var refused := refusal_of(def)
	if not refused.is_empty():
		_record_refused(refused)
		return 0
	var inst := find(def)
	if inst == null:
		inst = ConditionInstance.new(def, 0, source_id)
		inst.scaling = scaling
		_instances.append(inst)
		for effect: ConditionEffect in def.effects:
			if effect != null:
				effect.on_apply(inst, _host, _run)
	var old_stacks := inst.stacks
	inst.stacks = mini(maxi(1, def.max_stacks), old_stacks + stacks)
	if inst.stacks != old_stacks:
		_stacks_changed(inst, old_stacks)
	_record_applied(inst)
	changed.emit()
	return inst.stacks


## The host's start-of-turn tick (ARCHITECTURE §6.1): newest first, on_tick effects, then decay (-1 stack for
## LOSE_PER_TURN; on_expire and removal at 0). It goes on if the host dies mid-tick (the death cleared the list, so
## nothing is left to run). Wave 5: the first tick of a new instance whose def sets skip_first_decay takes no stack
## (ConditionDef.skip_first_decay: one Weakened stack an enemy applies lasts through the player's next action).
func tick() -> void:
	if _instances.is_empty():
		return
	var any_change := false
	var snapshot := _instances.duplicate()
	for i in range(snapshot.size() - 1, -1, -1):
		var inst: ConditionInstance = snapshot[i]
		if not _instances.has(inst):
			continue
		for effect: ConditionEffect in inst.def.effects:
			if effect != null:
				effect.on_tick(inst, _host, _run)
		if not _instances.has(inst):
			continue
		var spared := inst.fresh and inst.def.skip_first_decay
		inst.fresh = false
		if spared:
			continue
		if inst.def.decay == Enums.DecayMode.LOSE_PER_TURN:
			any_change = true
			var old_stacks := inst.stacks
			inst.stacks -= 1
			if inst.stacks <= 0:
				_expire(inst, false)
			else:
				_stacks_changed(inst, old_stacks)
	if any_change:
		changed.emit()


## Removes [param def] (its on_expire runs); true when it was present.
func remove(def: ConditionDef) -> bool:
	var inst := find(def)
	if inst == null:
		return false
	_expire(inst, false)
	changed.emit()
	return true


## Removes every harmful condition, or every condition when [param harmful_only] is false, newest first; returns how
## many went.
func cleanse(harmful_only: bool = true) -> int:
	var removed := 0
	for inst: ConditionInstance in _newest_first():
		if not _instances.has(inst):
			continue
		if harmful_only and not inst.def.is_harmful:
			continue
		_expire(inst, false)
		removed += 1
	if removed > 0:
		changed.emit()
	return removed


## Removes every condition, newest first (on_expire runs, so auras detach): death and the end of the run. Proposed:
## [param quiet] skips the "no longer ..." log lines (DeathService: a dead host's conditions just vanish).
func clear(quiet: bool = false) -> void:
	if _instances.is_empty():
		return
	for inst: ConditionInstance in _newest_first():
		if _instances.has(inst):
			_expire(inst, quiet)
	changed.emit()


## Addition (DECISIONS CU35): the first refusal an effect of [param def] gives for the host ("Unaffected": a stun on
## the party), or "" when it may be applied. [method apply] checks it before anything happens.
func refusal_of(def: ConditionDef) -> String:
	if def == null:
		return ""
	for effect: ConditionEffect in def.effects:
		if effect != null:
			var refused := effect.refusal(_host, _run)
			if not refused.is_empty():
				return refused
	return ""


## The current stacks of [param def] (0 when absent).
func stacks_of(def: ConditionDef) -> int:
	var inst := find(def)
	return inst.stacks if inst != null else 0


## Proposed: the active instance of [param def] (the same object or the same id), or null.
func find(def: ConditionDef) -> ConditionInstance:
	if def == null:
		return null
	for inst: ConditionInstance in _instances:
		if inst.def == def or (def.id != &"" and inst.def != null and inst.def.id == def.id):
			return inst
	return null


## The active instances in application order (a new array).
func instances() -> Array[ConditionInstance]:
	return _instances.duplicate()


## BE phase D1 (GDD §18.8): true when it holds no condition (every turn's checks ask it before copying
## [method instances]).
func is_empty() -> bool:
	return _instances.is_empty()


## Drops the instances and the host and run references (Entity.dispose()); no effect runs.
func dispose() -> void:
	_instances.clear()
	_host = null
	_run = null


# Removes [param inst] first (so an effect reacting to the expiry sees it gone and cannot expire it twice), then runs
# its effects' on_expire and logs the end unless [param quiet].
func _expire(inst: ConditionInstance, quiet: bool) -> void:
	var index := _instances.find(inst)
	if index < 0:
		return
	_instances.remove_at(index)
	for effect: ConditionEffect in inst.def.effects:
		if effect != null:
			effect.on_expire(inst, _host, _run)
	if not quiet and _host != null:
		_emit(_host_line(CombatText.condition_off_line(_host, inst.def, _run), VisualEvent.TONE_COMBAT))


func _stacks_changed(inst: ConditionInstance, old_stacks: int) -> void:
	for effect: ConditionEffect in inst.def.effects:
		if effect != null:
			effect.on_stacks_changed(inst, _host, _run, old_stacks)


# A refused application pops its reason over the host in the immune popup's style (CU35, P6); nothing is logged.
func _record_refused(text: String) -> void:
	if _host == null:
		return
	var ev := VisualEvent.popup(_host.id, _host.cell, text, CombatText.COLOR_MUTED)
	ev.tag = CombatText.POPUP_WORD
	_emit(ev)


# The popup ("Burn ×2" in the condition's colour) and the log line of an application.
func _record_applied(inst: ConditionInstance) -> void:
	if _host == null:
		return
	var ev := VisualEvent.popup(_host.id, _host.cell, CombatText.condition_popup(inst.def, inst.stacks), inst.def.color)
	ev.tag = CombatText.POPUP_CONDITION
	# DECISIONS JU5: the replay's buff, debuff or shield sound follows the condition.
	ev.def_id = inst.def.id
	_emit(ev)
	var danger := inst.def.is_harmful and CombatText.is_player(_host, _run)
	_emit(_host_line(CombatText.condition_on_line(_host, inst.def, inst.stacks, _run),
			VisualEvent.TONE_DANGER if danger else VisualEvent.TONE_COMBAT))


# The LOG event of [param line] about the host. A host other than the player is named by the event's entity_id (G15,
# wave-4 integration): the log drops the line, like an alert's or a burn tick's (DamageService._log_outcome), when the
# player does not see that host during the batch (ReplayPlayer.shows_alert_of), so a condition starting or ending in
# the fog stays unseen. The player's own lines keep 0 and are always shown.
func _host_line(line: String, tone: StringName) -> VisualEvent:
	var ev := VisualEvent.log_line(line, tone)
	if _host != null and not CombatText.is_player(_host, _run):
		ev.entity_id = _host.id
	return ev


func _newest_first() -> Array[ConditionInstance]:
	var out := _instances.duplicate()
	out.reverse()
	return out


func _emit(ev: VisualEvent) -> void:
	if _run != null and _run.recorder != null:
		_run.recorder.emit(ev)
