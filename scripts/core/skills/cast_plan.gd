class_name CastPlan
extends RefCounted
## A fully targeted cast: the skill and one TargetSelection per step of [code]skill.all_steps()[/code] (ARCHITECTURE
## §7.2). Every caster builds one (the targeting UI, bump attacks and the AI through [method single]), so a single
## cast path and one validator own every rule (skills spec §9; Unity had a legacy single-aim path, S-05). A SELF step
## needs no selection: its aim is always the caster's cell.

## The skill being cast.
var skill: SkillDef
## One selection per step, index-aligned with [code]skill.all_steps()[/code].
var selections: Array[TargetSelection] = []


## A one-step plan of [param p_skill] aimed at [param aim] with no chosen entity (bump attacks, SELF skills, the AI).
static func single(p_skill: SkillDef, aim: Vector2i) -> CastPlan:
	var plan := CastPlan.new()
	plan.skill = p_skill
	plan.selections.append(TargetSelection.make(aim))
	return plan


## Proposed addition: a one-step plan of [param p_skill] aimed at [param target]'s cell with [param target] as the
## chosen entity, so the validator refuses the cast when that entity is no longer there (the targeting UI's pick).
static func at_entity(p_skill: SkillDef, target: Entity) -> CastPlan:
	var plan := CastPlan.new()
	plan.skill = p_skill
	if target != null:
		plan.selections.append(TargetSelection.make(target.cell, PackedInt32Array([target.id])))
	return plan
