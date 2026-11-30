class_name PartyHealEffect
extends HealEffect
## Sanctuary's heal (DECISIONS GU8's phase-3 note): every living party member within [member radius] cells
## (Chebyshev) of the caster, the caster included, gains [member HealEffect.amount] HP scaled by the caster's
## Intellect (GU29). Out of a party only the caster heals. HealEffect's [method HealEffect.check] refuses it when
## nobody in reach would gain HP.

## The reach around the caster, in cells.
@export var radius: int = 3


## The caster and the living party members within [member radius] of it, hero first, then slot order.
func heal_targets(ctx: EffectContext) -> Array[Entity]:
	var result: Array[Entity] = []
	var caster := ctx.caster
	if caster == null:
		return result
	var candidates: Array[Entity] = []
	if ctx.run != null and ctx.run.party != null and ctx.run.party.is_party(caster):
		candidates = ctx.run.party.everyone()
	else:
		candidates.append(caster)
	for e: Entity in candidates:
		if e.is_combatant() and e.stats.hp != null and Dir8.chebyshev(e.cell, caster.cell) <= radius:
			result.append(e)
	return result


## "Heals every party member within 3 cells 10 HP."
func describe() -> String:
	return "Heals every party member within %d cells %s HP." % [radius, SkillText.amount(amount)]


func describe_for(_skill: SkillDef, _caster: Entity) -> String:
	return describe()
