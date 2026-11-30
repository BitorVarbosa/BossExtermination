class_name ConsumeCorpseHealEffect
extends SkillEffect
## Consumes every corpse among the step-0 targets and heals the caster [member heal_per_corpse] for each one
## (skills spec §2.25.10). Its step needs a [CorpsePredicate], which Unity's step 0 could not carry (fixing S-01).
## Each corpse is removed with EntityFactory.despawn() (DESPAWN), and the heal number shows the HP actually
## restored (DECISIONS G12); [method check] refuses a cast that would consume no corpse.

## HP restored to the caster per consumed corpse.
@export var heal_per_corpse: float = 20.0


## Despawns each targeted corpse, then heals the caster once per corpse (one number per corpse that restored HP).
func apply(ctx: EffectContext) -> void:
	var caster := ctx.caster
	if caster == null:
		return
	for corpse: Entity in corpses_of(ctx):
		if ctx.run.factory != null:
			ctx.run.factory.despawn(corpse)
		HealEffect.heal_entity(ctx, caster, heal_per_corpse, HealEffect.DEFAULT_COLOR)


## "Needs a corpse." when no step-0 target is a corpse.
func check(ctx: EffectContext) -> String:
	return "Needs a corpse." if corpses_of(ctx).is_empty() else ""


## Proposed addition: the corpses among the step-0 targets of [param ctx], in resolution order (shared with the
## corpse explosion).
static func corpses_of(ctx: EffectContext) -> Array[Entity]:
	var result: Array[Entity] = []
	for e: Entity in ctx.step_targets(0):
		if e.is_corpse():
			result.append(e)
	return result


## Tooltip line, e.g. "Consumes corpses: +20 HP each."
func describe() -> String:
	return "Consumes corpses: +%s HP each." % SkillText.amount(heal_per_corpse)
