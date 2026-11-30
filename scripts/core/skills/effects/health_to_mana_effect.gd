class_name HealthToManaEffect
extends SkillEffect
## Sublimation of Blood (DECISIONS CU19; ARCHITECTURE §35.3): the caster gives [member health] HP for [member mana]
## mana. The HP is taken straight from the pool (no damage pipeline: no guard, resistance or hooks, and it cannot
## kill); a red NUMBER "-N" and a blue "+N" show the trade and one log line names it. Its [method check] refuses the
## cast when the caster has no more than [member health] HP or its mana is already full.

## The refusal when the cast would leave the caster at 0 HP or less.
const TOO_HURT := "Too hurt to give blood."
## The colour of the HP spent.
const BLOOD_COLOR := Color(0.85, 0.25, 0.25)
# Amounts below this are float noise.
const _EPSILON := 0.0001

## HP spent.
@export var health: float = 0.0
## Mana gained.
@export var mana: float = 0.0


## Trades the caster's HP for mana and records both numbers and the log line.
func apply(ctx: EffectContext) -> void:
	var caster := ctx.caster
	if caster == null or not caster.is_combatant() or caster.stats.hp == null or caster.stats.mana == null:
		return
	if caster.stats.hp.current <= health:
		return
	var lost := caster.stats.hp.damage(health)
	var gained := caster.stats.mana.heal(mana)
	if lost > _EPSILON:
		ctx.record(VisualEvent.number(caster.id, caster.cell, lost, BLOOD_COLOR, &"", false, "-"))
	if gained > _EPSILON:
		ctx.record(VisualEvent.number(caster.id, caster.cell, gained, RestoreManaEffect.MANA_COLOR, &"", false, "+"))
	var player := SkillText.is_player(ctx.run, caster)
	ctx.record(VisualEvent.log_line("%s %s %s health into %s mana." % [SkillText.subject(ctx.run, caster),
		"turn" if player else "turns", SkillText.amount(lost), SkillText.amount(gained)], VisualEvent.TONE_COMBAT))


## [constant TOO_HURT] when the caster has no more HP than it would give; [constant RestoreManaEffect.FULL_MANA] when
## its mana is full.
func check(ctx: EffectContext) -> String:
	var caster := ctx.caster
	if caster == null or caster.stats == null or caster.stats.hp == null or caster.stats.mana == null:
		return ""
	if caster.stats.hp.current <= health:
		return TOO_HURT
	if caster.stats.mana.maximum() - caster.stats.mana.current <= _EPSILON:
		return RestoreManaEffect.FULL_MANA
	return ""


## "Turns 8 health into 6 mana." (UI_DESIGN 28.4).
func describe() -> String:
	return "Turns %s health into %s mana." % [SkillText.amount(health), SkillText.amount(mana)]
