class_name RestoreManaEffect
extends SkillEffect
## Restores mana to the caster (DECISIONS CU19; ARCHITECTURE §35.3): a NUMBER "+N" in the mana colour and a log line
## show the mana actually gained; the MANA event is the run's (the pool's changed signal). Its [method check] refuses
## a skill whose only effect it is when the caster's mana is already full, so a cast is never wasted (as G12's heal).
##
## Addition (milestone 22 step 6, DECISIONS LV29; ARCHITECTURE §41.4, M8): [member percent] restores a share of the
## caster's Max Mana on top of [member amount] (the mana potions), so a potion keeps its worth as Max Mana grows.

## The number colour of restored mana.
const MANA_COLOR := Color(0.4, 0.62, 1.0)
## The refusal at full mana.
const FULL_MANA := "Mana already full."
# Gains below this are float noise.
const _EPSILON := 0.0001

## Mana restored.
@export var amount: float = 0.0
## Addition (step 6, LV29): the share of the caster's Max Mana restored too, in percent (0 = none).
@export var percent: float = 0.0


## Restores the caster's mana and records the gain.
func apply(ctx: EffectContext) -> void:
	var caster := ctx.caster
	if caster == null or not caster.is_combatant() or caster.stats.mana == null or not restores():
		return
	var gained := caster.stats.mana.heal(amount_for(caster))
	if gained <= _EPSILON:
		return
	ctx.record(VisualEvent.number(caster.id, caster.cell, gained, MANA_COLOR, &"", false, "+"))
	var verb := "recover" if SkillText.is_player(ctx.run, caster) else "recovers"
	ctx.record(VisualEvent.log_line("%s %s %s mana." % [SkillText.subject(ctx.run, caster), verb,
		SkillText.amount(gained)], VisualEvent.TONE_COMBAT))


## Addition (step 6, LV29): true when this effect restores anything (an amount or a share).
func restores() -> bool:
	return amount > 0.0 or percent > 0.0


## Addition (step 6, LV29): the mana restored to [param caster] before the cap: [member amount] plus [member percent]
## of its Max Mana (the amount alone without a caster or a mana pool).
func amount_for(caster: Entity) -> float:
	if percent <= 0.0 or caster == null or caster.stats == null or caster.stats.mana == null:
		return amount
	return amount + caster.stats.mana.maximum() * percent / 100.0


## [constant FULL_MANA] when this is the skill's only effect and the caster lacks no mana.
func check(ctx: EffectContext) -> String:
	if ctx.skill == null or ctx.caster == null or ctx.caster.stats == null or ctx.caster.stats.mana == null:
		return ""
	for effect: SkillEffect in ctx.skill.effects:
		if effect != null and effect != self:
			return ""
	var mana := ctx.caster.stats.mana
	return FULL_MANA if mana.maximum() - mana.current <= _EPSILON else ""


## "Restores 10 mana." (UI_DESIGN 28.4); step 6 (LV29): "Restores 30% of Max Mana.".
func describe() -> String:
	var share := "%s%% of Max Mana" % Num.fmt(percent, 1)
	if percent > 0.0 and amount > 0.0:
		return "Restores %s mana and %s." % [SkillText.amount(amount), share]
	if percent > 0.0:
		return "Restores %s." % share
	return "Restores %s mana." % SkillText.amount(amount)
