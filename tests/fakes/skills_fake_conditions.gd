class_name SkillsFakeConditions
extends ConditionsComponent
## A ConditionsComponent for the skill tests: it records every apply() call and, like the real component, records a
## POPUP with the condition's name over its host at that moment (ARCHITECTURE §7.4), so the tests can check where the
## popup lands in the cast's visual tree. Stacks add up to max_stacks.

## One entry per apply() call: [code]{"def": ConditionDef, "stacks": int, "source_id": int, "total": int}[/code].
var applied: Array[Dictionary] = []
## The recorder the popups go to (null = none).
var recorder: VisualRecorder
# The host, weakly (the host holds this component).
var _host_ref: WeakRef
var _stack_counts: Dictionary[ConditionDef, int] = {}


## Proposed (test helper): the fake conditions of [param host], recording popups into [param p_recorder].
static func make(host: Entity, p_recorder: VisualRecorder) -> SkillsFakeConditions:
	var conditions := SkillsFakeConditions.new()
	conditions._host_ref = weakref(host)
	conditions.recorder = p_recorder
	return conditions


func apply(def: ConditionDef, stacks: int = 1, source_id: int = 0, _scaling: int = Enums.Scaling.NONE) -> int:
	if def == null or stacks <= 0:
		return 0
	var before: int = _stack_counts.get(def, 0)
	var total := mini(before + stacks, maxi(def.max_stacks, 1))
	_stack_counts[def] = total
	applied.append({"def": def, "stacks": stacks, "source_id": source_id, "total": total})
	var host := _host_ref.get_ref() as Entity if _host_ref != null else null
	if recorder != null and host != null:
		recorder.emit(VisualEvent.popup(host.id, host.cell, "%s ×%d" % [def.display_name, total], def.color))
	changed.emit()
	return total


func stacks_of(def: ConditionDef) -> int:
	return _stack_counts.get(def, 0)


func dispose() -> void:
	_stack_counts.clear()
	applied.clear()
	recorder = null
