class_name NourishEffect
extends SkillEffect
## Eating (GDD §7.11 "Nourished", §9.10; BE phase B2): puts the caster under [member condition] (cond.nourished) at its
## full stacks (5 turns: eating again restarts them) and adds [member percent] of the caster's Max HP at that moment to
## the instance's heal pool, which HealPoolConditionEffect spreads over the turns left. A caster at full HP is refused
## ("Already at full health."): food never wastes a turn. Food heals never scale with Willpower.

## The refusal at full health (ItemUse's wording).
const FULL_REASON := "Already at full health."

## The condition that carries the pool (cond.nourished).
@export var condition: ConditionDef
## The share of Max HP the food adds to the pool, in percent (Bread 10, Cheese 12, Raw Meat 15).
@export var percent: float = 0.0


## Puts the caster under the condition at its full stacks and adds the food's heal to its pool.
func apply(ctx: EffectContext) -> void:
	var caster := ctx.caster
	if caster == null or not caster.is_alive() or caster.conditions == null or condition == null:
		return
	nourish(caster, condition, heal_of(caster))


## [constant FULL_REASON] at full HP; "" otherwise.
func check(ctx: EffectContext) -> String:
	var caster := ctx.caster
	if caster == null or caster.stats == null or caster.stats.hp == null:
		return ""
	if caster.stats.hp.current >= caster.stats.hp.maximum():
		return FULL_REASON
	return ""


## The HP this food adds to [param caster]'s pool now: [member percent] % of its Max HP.
func heal_of(caster: Entity) -> float:
	if caster == null or caster.stats == null or caster.stats.hp == null:
		return 0.0
	return caster.stats.hp.maximum() * percent / 100.0


## Puts [param host] under [param def] at its full stacks and adds [param heal] to the instance's pool (GDD §7.11:
## eating again adds to what remains and restarts the turns). Returns the instance, or null when it was refused.
static func nourish(host: Entity, def: ConditionDef, heal: float) -> ConditionInstance:
	if host == null or host.conditions == null or def == null:
		return null
	var full := maxi(1, def.max_stacks)
	var existing := host.conditions.find(def)
	var have := existing.stacks if existing != null else 0
	if have < full:
		host.conditions.apply(def, full - have, host.id)
	var inst := host.conditions.find(def)
	if inst != null:
		inst.pool += maxf(0.0, heal)
	return inst


## "Heals 10% of your Max HP over 5 turns."
func describe() -> String:
	var turns := condition.max_stacks if condition != null else 5
	return "Heals %s%% of your Max HP over %d turns." % [Num.fmt(percent, 1), turns]


## [method describe] with the live amount for [param caster]: "Heals 7.3 HP over 5 turns."
func describe_for(_skill: SkillDef, caster: Entity) -> String:
	if caster == null or caster.stats == null:
		return describe()
	var turns := condition.max_stacks if condition != null else 5
	return "Heals %s HP over %d turns." % [Num.fmt(heal_of(caster), 1), turns]
