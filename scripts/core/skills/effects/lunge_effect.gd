class_name LungeEffect
extends SkillEffect
## The melee bump of a basic attack: records a LUNGE event from the caster toward the step-0 aim and makes it the
## cast's impact carrier, so the hit feedback plays at the lunge's apex (skills spec §2.25.3, §3.9; DECISIONS P1).
## The caster's cell does not change.


## Records the LUNGE event at the top level of the cast and sets it as the recorder's carrier. Addition (DECISIONS
## JU5): it carries the skill's weapon class, the swing the replay plays.
func apply(ctx: EffectContext) -> void:
	if ctx.caster == null:
		return
	var ev := VisualEvent.lunge(ctx.caster.id, ctx.caster.cell, ctx.aim(0))
	ev.weapon_class = VisualFacts.weapon_class_of(ctx.skill)
	ctx.record_motion(ev)
