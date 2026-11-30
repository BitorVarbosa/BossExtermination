class_name ExplodeCorpseEffect
extends SkillEffect
## Detonates every corpse among the step-0 targets (its step needs a [CorpsePredicate], fixing skills spec S-01):
## the corpse is despawned, then every living combatant within the Chebyshev [member radius] that is not of the
## caster's faction takes [member damage], crit-capable (skills spec §2.25.11, S-28; DECISIONS G16: the blast spares
## the caster and its allies). Every occupant of a blast cell counts, not only the first living one (fixing S-27).
## Corpses explode one after the other in target order, so a combatant near two corpses is hit twice.

## Damage dealt to each combatant in a blast, before the caster's scaling (DECISIONS G7).
@export var damage: float = 12.0
## Chebyshev radius of the blast around each corpse.
@export_range(1, 5, 1, "or_greater") var radius: int = 1
## Blast element; null means no resistance applies.
@export var element: ElementDef


## Despawns each targeted corpse and damages the combatants around it, corpse by corpse in target order.
func apply(ctx: EffectContext) -> void:
	var caster := ctx.caster
	var dfloor := ctx.dungeon_floor()
	if caster == null or dfloor == null:
		return
	for corpse: Entity in ConsumeCorpseHealEffect.corpses_of(ctx):
		var center := corpse.cell
		if ctx.run.factory != null:
			ctx.run.factory.despawn(corpse)
		for c: Vector2i in RadiusAoe.square(center, maxi(radius, 0), dfloor):
			for victim: Entity in dfloor.occupancy.at(c):
				if victim == caster or not victim.is_combatant() or victim.faction == caster.faction:
					continue
				var amount := CombatFormulas.outgoing(caster, damage, ctx.skill, false)
				ctx.apply_damage(ctx.make_damage(victim, amount, element, true))


## "Needs a corpse." when no step-0 target is a corpse.
func check(ctx: EffectContext) -> String:
	return "Needs a corpse." if ConsumeCorpseHealEffect.corpses_of(ctx).is_empty() else ""


## True: the blast damages combatants, so the AI may pick it (fixing skills spec S-10).
func is_offensive() -> bool:
	return true


## Tooltip line, e.g. "Corpses explode: 12 Fire damage in a 3×3 area."
func describe() -> String:
	return _line(damage)


## Tooltip line with the live damage of [param caster] (G7).
func describe_for(skill: SkillDef, caster: Entity) -> String:
	if caster == null:
		return describe()
	return _line(CombatFormulas.outgoing(caster, damage, skill, false))


func _line(amount: float) -> String:
	var side := 2 * maxi(radius, 0) + 1
	var element_text := SkillText.element_name(element)
	var what := SkillText.amount(amount) + (" " + element_text if not element_text.is_empty() else "")
	return "Corpses explode: %s damage in a %d×%d area." % [what, side, side]
