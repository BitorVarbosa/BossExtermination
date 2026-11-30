class_name UseSkillAction
extends Action
## Casts a skill along a targeting plan (ARCHITECTURE §7.2, §7.6): CastValidator checks availability, mana, cooldown
## and every step (DECISIONS G18) and CastExecutor spends and runs the effects. One cast path for the player's
## casts, bump attacks and the AI, replacing Unity's two overloads (skills spec §2.24, §9).

## Proposed: the skill to cast.
var skill: SkillDef
## Proposed: one selection per step of [member skill] (CastPlan.single for one-step casts).
var plan: CastPlan


## Creates a cast of [param p_skill] along [param p_plan]. A null plan becomes a plan without selections (enough for a
## SELF skill, refused with "Needs a target." for an aimed one, G18); a plan without a skill is read as a plan of
## [param p_skill] (a copy: the caller's plan is never changed); a null skill is the plan's.
func _init(p_skill: SkillDef, p_plan: CastPlan) -> void:
	skill = p_skill
	plan = p_plan
	if plan == null and skill != null:
		plan = CastPlan.new()
		plan.skill = skill
	elif plan != null and plan.skill == null:
		var filled := CastPlan.new()
		filled.skill = skill
		filled.selections = p_plan.selections.duplicate()
		plan = filled
	if skill == null and plan != null:
		skill = plan.skill


## CastValidator.validate for [param actor] (not an item cast).
func validate(run: RunSession, actor: Entity) -> String:
	if plan == null or plan.skill == null:
		return SkillText.NOTHING_TO_CAST
	if skill != plan.skill:
		return "Invalid cast."
	return CastValidator.validate(run, actor, plan, false)


## CastExecutor.execute for [param actor] (not an item cast).
func execute(run: RunSession, actor: Entity) -> void:
	CastExecutor.execute(run, actor, plan, false)
