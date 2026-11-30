class_name ProjectileTravelEffect
extends SkillEffect
## The missile of a ranged skill: records a PROJECTILE event from the caster to the step-0 aim and makes it the
## cast's impact carrier, so the damage, popups and deaths recorded after it replay on arrival (skills spec
## §2.25.2, §3.9; DECISIONS P1). Purely visual: no state change, no path. Each skill shows its own sprite, rotated
## along the flight (DECISIONS C2, fixing README K3).

## Tag of the PROJECTILE event, for the view (e.g. [code]&"fireball"[/code], [code]&"bolt"[/code]).
@export var projectile_tag: StringName = &""
## Projectile sprite; null falls back to the skill's [member SkillDef.projectile].
@export var texture: Texture2D


## Records the PROJECTILE event at the top level of the cast and sets it as the recorder's carrier (a later motion
## effect of the same cast replaces it, skills spec S-49). Addition (DECISIONS JU5): it carries the shot's weapon
## class (a bow, a thrown supply, none for a spell's missile), the release the replay plays.
func apply(ctx: EffectContext) -> void:
	if ctx.caster == null:
		return
	var ev := VisualEvent.projectile(ctx.caster.id, ctx.caster.cell, ctx.aim(0), sprite_for(ctx.skill), projectile_tag)
	ev.weapon_class = VisualFacts.weapon_class_of(ctx.skill, projectile_tag, true)
	ctx.record_motion(ev)


## Proposed addition: the sprite this effect flies for [param skill]: [member texture], else the skill's projectile.
func sprite_for(skill: SkillDef) -> Texture2D:
	if texture != null:
		return texture
	return skill.projectile if skill != null else null
