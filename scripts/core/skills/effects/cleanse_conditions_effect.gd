class_name CleanseConditionsEffect
extends SkillEffect
## Cures conditions (DECISIONS CU19; ARCHITECTURE §35.3: Cure Poison, the remove-curse spells): takes
## [member condition] off, or with none every harmful condition, from the caster of a SELF skill, else from each living
## step-0 target. ConditionsComponent records the "no longer ..." lines. Its [method check] refuses a skill whose only
## effect it is when nobody carries anything it would cure, so a cast is never wasted (as G12's heal).

## The refusal when nothing would be cured.
const NOTHING_TO_CURE := "Nothing to cure."

## The condition cured; null cures every harmful condition.
@export var condition: ConditionDef


## Cures each target.
func apply(ctx: EffectContext) -> void:
	for target: Entity in targets(ctx):
		if condition != null:
			target.conditions.remove(condition)
		else:
			target.conditions.cleanse(true)


## [constant NOTHING_TO_CURE] when this is the skill's only effect and no target carries what it cures.
func check(ctx: EffectContext) -> String:
	if ctx.skill == null:
		return ""
	for effect: SkillEffect in ctx.skill.effects:
		if effect != null and effect != self:
			return ""
	var chosen := targets(ctx)
	if chosen.is_empty():
		return ""
	for target: Entity in chosen:
		if carries(target):
			return ""
	return NOTHING_TO_CURE


## True when [param e] carries what this effect cures.
func carries(e: Entity) -> bool:
	if e == null or e.conditions == null:
		return false
	if condition != null:
		return e.conditions.stacks_of(condition) > 0
	for inst: ConditionInstance in e.conditions.instances():
		if inst.def != null and inst.def.is_harmful:
			return true
	return false


## Who it cures: the caster of a SELF skill, else the living step-0 targets (with conditions).
func targets(ctx: EffectContext) -> Array[Entity]:
	var out: Array[Entity] = []
	var first := TargetResolver.step_of(ctx.skill, 0)
	var candidates: Array[Entity] = []
	if first != null and first.mode == Enums.TargetMode.SELF:
		if ctx.caster != null:
			candidates.append(ctx.caster)
	else:
		candidates = ctx.step_targets(0)
	for e: Entity in candidates:
		if e.is_alive() and e.conditions != null:
			out.append(e)
	return out


## "Cures every harmful condition." / "Cures Poisoned." (UI_DESIGN 28.4).
func describe() -> String:
	if condition == null:
		return "Cures every harmful condition."
	return "Cures %s." % CombatText.def_name(condition)
