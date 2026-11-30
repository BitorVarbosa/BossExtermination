class_name CleanseEffect
extends SkillEffect
## Purify's effect (DECISIONS GU8's phase-3 note): takes each of [member conditions] off every living step-0 target.
## ConditionsComponent.remove records the "no longer ..." lines. Its [method check] refuses the cast when no target
## carries any of them, so a cleanse is never wasted (as a heal at full health is not, G12).

## The refusal when nobody carries a condition to remove.
const NOTHING_TO_CLEANSE := "Nothing to purify."

## The conditions it removes.
@export var conditions: Array[ConditionDef] = []


## Removes the listed conditions from each living target.
func apply(ctx: EffectContext) -> void:
	for target: Entity in ctx.step_targets(0):
		if not target.is_alive() or target.conditions == null:
			continue
		for def: ConditionDef in conditions:
			if def != null:
				target.conditions.remove(def)


## [constant NOTHING_TO_CLEANSE] when targets were chosen and none of them carries a listed condition.
func check(ctx: EffectContext) -> String:
	var targets := ctx.step_targets(0)
	if targets.is_empty():
		return ""
	for target: Entity in targets:
		if carries_any(target):
			return ""
	return NOTHING_TO_CLEANSE


## True when [param e] carries one of the listed conditions.
func carries_any(e: Entity) -> bool:
	if e == null or e.conditions == null:
		return false
	for def: ConditionDef in conditions:
		if def != null and e.conditions.stacks_of(def) > 0:
			return true
	return false


## "Removes Burn, Poisoned and Weakened from an ally."
func describe() -> String:
	var names := PackedStringArray()
	for def: ConditionDef in conditions:
		if def != null:
			names.append(def.display_name if not def.display_name.is_empty() else String(def.id))
	if names.is_empty():
		return ""
	var listed := names[0]
	if names.size() > 1:
		listed = "%s and %s" % [", ".join(names.slice(0, names.size() - 1)), names[names.size() - 1]]
	return "Removes %s from an ally." % listed


func describe_for(_skill: SkillDef, _caster: Entity) -> String:
	return describe()
