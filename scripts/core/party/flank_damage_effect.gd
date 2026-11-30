class_name FlankDamageEffect
extends DealDamageEffect
## Backstab's damage (DECISIONS GU8's phase-3 note): a DealDamageEffect whose hits are multiplied by
## [member flank_multiplier] against a target standing next to another living party member (the hero or a member other
## than the caster), so the Rogue is rewarded for striking what someone else is already fighting. Out of a party (an
## enemy or a solo hero casting it) nothing is ever flanked.

## The damage multiplier against a flanked target.
@export var flank_multiplier: float = 2.0


## [method DealDamageEffect.apply] with the multiplier on each hit against a flanked target (judged per hit, so a
## companion that falls between two hits no longer counts).
func apply(ctx: EffectContext) -> void:
	if ctx.caster == null:
		return
	var targets := ctx.step_targets(0)
	for _hit in maxi(hits, 1):
		for victim: Entity in targets:
			if not victim.is_combatant():
				continue
			# Milestone 22 step 5 (DECISIONS LV23): Backstab is a technique, its hit the weapon strike times its factor.
			var amount := hit_damage(ctx.caster, ctx.skill)
			if flanked(ctx.run, ctx.caster, victim):
				amount *= flank_multiplier
			ctx.apply_damage(ctx.make_damage(victim, amount, element, can_crit))


## True when [param victim] stands next to (Chebyshev 1) a living party member of [param run] other than
## [param caster].
static func flanked(run: RunSession, caster: Entity, victim: Entity) -> bool:
	if run == null or run.party == null or victim == null:
		return false
	for e: Entity in run.party.everyone():
		if e != caster and e.is_alive() and Dir8.chebyshev(e.cell, victim.cell) <= 1:
			return true
	return false


## "5 Slashing damage, doubled beside another party member."
func describe() -> String:
	return _flank_line(super.describe())


## The live line of [method DealDamageEffect.describe_for] with the flank rule.
func describe_for(skill: SkillDef, caster: Entity) -> String:
	return _flank_line(super.describe_for(skill, caster))


func _flank_line(base_line: String) -> String:
	var factor := "doubled" if is_equal_approx(flank_multiplier, 2.0) else "×%s" % SkillText.amount(flank_multiplier)
	return "%s, %s beside another party member." % [base_line.trim_suffix("."), factor]
