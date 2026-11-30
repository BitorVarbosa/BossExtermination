class_name ConditionEffect
extends Resource
## One behaviour of a [ConditionDef] (tick damage, stat modifier, aura, damage reduction), called by the host's
## ConditionsComponent at each lifecycle step of a [ConditionInstance] (combat_stats spec §2.22, §3.8). Shared by
## every instance on every entity, so it keeps no state of its own: per-instance data lives on the instance
## (ARCHITECTURE §4), and whatever an effect adds to the host is tagged with [code]inst.source_for(self)[/code]. The
## lifecycle: on_apply (stacks 0) then on_stacks_changed when a condition is created; on_stacks_changed on every later
## stack change; on_tick at each of the host's ticks before the decay; on_expire exactly once when it ends. The base
## methods do nothing (their parameters are the instance, the host entity, the run and, for on_stacks_changed, the
## stack count before the change).


## Virtual: the condition was just created on the host; [method on_stacks_changed] follows (old stacks 0) once its
## stacks are set (combat_stats spec §3.8).
func on_apply(_inst: ConditionInstance, _host: Entity, _run: RunSession) -> void:
	pass


## Virtual: the instance's stack count changed from the old count (application, re-application, decay).
func on_stacks_changed(_inst: ConditionInstance, _host: Entity, _run: RunSession, _old_stacks: int) -> void:
	pass


## Virtual: the host's start-of-turn tick, before this condition decays (newest condition first, ARCHITECTURE §7.4).
func on_tick(_inst: ConditionInstance, _host: Entity, _run: RunSession) -> void:
	pass


## Virtual: the condition ended (decayed to 0 stacks, or removed by remove, cleanse or clear): undo every lasting
## change it made (stat modifiers, hook handlers, auras).
func on_expire(_inst: ConditionInstance, _host: Entity, _run: RunSession) -> void:
	pass


## Virtual: one tooltip line for the given stack count (e.g. "4 Fire damage per turn"), or "" when there is nothing
## to show.
func describe(_stacks: int) -> String:
	return ""


## Virtual (DECISIONS CU35): a refusal of the condition on [param _host], or "" to accept it. ConditionsComponent.apply
## asks every effect before anything happens: a refused condition is not applied and pops the refusal (a stun on the
## party: "Unaffected").
func refusal(_host: Entity, _run: RunSession) -> String:
	return ""


## Virtual (UI_DESIGN 28.4): the whole line a skill's tooltip shows for [param _stacks] of [param _def] put on someone
## ("Resist Fire 25% · 5 turns", "Frozen 2 turns (monsters only)"), or "" to keep ApplyConditionEffect's own line. Used
## only when every effect of the condition gives one.
func applied_line(_def: ConditionDef, _stacks: int) -> String:
	return ""


## " · 5 turns" when [param def] loses a stack a turn and [param stacks] > 0 (how long [param stacks] last), else "".
static func turns_suffix(def: ConditionDef, stacks: int) -> String:
	if def == null or def.decay != Enums.DecayMode.LOSE_PER_TURN or stacks <= 0:
		return ""
	return " · " + SkillText.turns(stacks)
