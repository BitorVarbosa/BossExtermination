class_name HealEffect
extends SkillEffect
## Restores HP to the caster or to each living step-0 target (Heal, Potion Heal, Eat, Mend Ally; skills spec
## §2.25.5). Overheal is lost and the number shows the HP actually restored, with "+" (DECISIONS G12, fixing README
## F13); a heal that restores nothing records nothing. A skill whose step 0 is SELF always heals the caster, since
## the caster is never one of its own targets (fixing skills spec S-15). Its [method check] refuses a pure heal when
## nobody would gain HP ("Already at full health.", G12), so a potion or a heal is never wasted at full health.
##
## Addition (milestone 22 step 6, DECISIONS LV29; ARCHITECTURE §41.4, M8): [member percent] heals a share of each
## target's Max Health on top of [member amount] (the potions: Healing 30 %, Greater Healing 50 %), so a potion keeps
## its worth at any level. A share is never scaled by the caster (an item's heal never is).

## The default heal number colour (also the corpse heal's).
const DEFAULT_COLOR := Color(0.4, 1.0, 0.4)
# Gains below this are float noise: nothing is shown and the target counts as full.
const _EPSILON := 0.0001

## HP restored per target, before the cap at max HP.
@export var amount: float = 0.0
## Addition (step 6, LV29): the share of each target's Max Health restored too, in percent (0 = none).
@export var percent: float = 0.0
## True: heal the caster and ignore the targets; false: heal each living target (a SELF skill heals the caster anyway).
@export var heal_caster: bool = true
## Colour of the heal number.
@export var number_color: Color = Color(0.4, 1.0, 0.4)


## Heals the caster or each living target and records a NUMBER (text "+") and a log line with the HP actually gained.
func apply(ctx: EffectContext) -> void:
	if not restores():
		return
	var healed := scaled_amount(ctx, amount)
	for target: Entity in heal_targets(ctx):
		heal_entity(ctx, target, healed + share_of(target), number_color)


## Addition (step 6, LV29): true when this effect heals at all (an amount or a share).
func restores() -> bool:
	return amount > 0.0 or percent > 0.0


## Addition (step 6, LV29): the HP [member percent] restores to [param target]: its share of the target's Max Health
## (0 without a share or HP).
func share_of(target: Entity) -> float:
	if percent <= 0.0 or target == null or target.stats == null or target.stats.hp == null:
		return 0.0
	return target.stats.hp.maximum() * percent / 100.0


## Addition (step 6, LV29): the HP this effect would restore to [param target] before the cap, unscaled ([member amount]
## plus [method share_of]); its amount alone for no target.
func amount_for(target: Entity) -> float:
	return amount + share_of(target)


## Refuses a pure heal (every effect of the skill heals) when no target of its heals would gain HP (G12). Only the
## skill's first heal effect answers, for all of them; a skill that also does something else is never refused.
func check(ctx: EffectContext) -> String:
	if ctx.skill == null:
		return ""
	var first: HealEffect = null
	for effect: SkillEffect in ctx.skill.effects:
		if effect == null:
			continue
		if not (effect is HealEffect):
			return ""
		if first == null:
			first = effect as HealEffect
	if first != self:
		return ""
	var any_target := false
	for effect: SkillEffect in ctx.skill.effects:
		var heal := effect as HealEffect
		if heal == null or not heal.restores():
			continue
		for target: Entity in heal.heal_targets(ctx):
			any_target = true
			if missing_hp(target) > _EPSILON:
				return ""
	return SkillText.FULL_HEALTH if any_target else ""


## Proposed addition (DECISIONS GU29, changed by AT6): [param base] scaled by the caster's bonus for the skill's heal
## attribute (CombatFormulas.resolve with healing: Willpower × GameRules.wil_heal_pct for AUTO) for a skill cast (an
## item use, a potion or food, does not scale). Never below the base.
static func scaled_amount(ctx: EffectContext, base: float) -> float:
	if ctx == null or ctx.from_item or ctx.caster == null or ctx.caster.stats == null:
		return base
	return base * (1.0 + heal_bonus(ctx.caster, ctx.skill))


## Addition (DECISIONS AT6): the heal bonus of [param caster] casting [param skill] as a fraction (0.2 = +20 %): its
## bonus for the skill's heal attribute (Willpower for AUTO and without a skill), never below 0. Tooltips show it.
static func heal_bonus(caster: Entity, skill: SkillDef) -> float:
	var attribute: int = CombatFormulas.resolve(caster, skill, true) if skill != null else Enums.Scaling.WILLPOWER
	return maxf(0.0, CombatFormulas.scaling(caster, attribute))


## Proposed addition: who this effect heals in [param ctx]: the caster when [member heal_caster] or when step 0 is
## SELF, else the living step-0 targets; only living entities with HP.
func heal_targets(ctx: EffectContext) -> Array[Entity]:
	var result: Array[Entity] = []
	if ctx.caster == null:
		return result
	var first := TargetResolver.step_of(ctx.skill, 0)
	var on_caster := heal_caster or (first != null and first.mode == Enums.TargetMode.SELF)
	var candidates: Array[Entity] = []
	if on_caster:
		candidates.append(ctx.caster)
	else:
		candidates = ctx.step_targets(0)
	for e: Entity in candidates:
		if e.is_combatant() and e.stats.hp != null:
			result.append(e)
	return result


## Proposed addition: heals [param target] by up to [param heal_amount] and, when HP was gained, records the NUMBER
## "+N" in [param color] and the log line ("You heal 15." / "The Goblin heals 8."; UI_DESIGN 8.5). Returns the gain.
## The HP event itself is the run's (the BoundedValue's changed signal). Shared by the corpse heal.
static func heal_entity(ctx: EffectContext, target: Entity, heal_amount: float, color: Color) -> float:
	if target == null or not target.is_combatant() or target.stats.hp == null or heal_amount <= 0.0:
		return 0.0
	var gained := target.stats.hp.heal(heal_amount)
	if gained <= _EPSILON:
		return gained
	ctx.record(VisualEvent.number(target.id, target.cell, gained, color, &"", false, "+"))
	var verb := "heal" if SkillText.is_player(ctx.run, target) else "heals"
	ctx.record(VisualEvent.log_line("%s %s %s." % [SkillText.subject(ctx.run, target), verb, SkillText.amount(gained)],
		VisualEvent.TONE_COMBAT))
	return gained


## Proposed addition: the HP [param e] lacks (0 without HP).
static func missing_hp(e: Entity) -> float:
	if e == null or e.stats == null or e.stats.hp == null:
		return 0.0
	return maxf(e.stats.hp.maximum() - e.stats.hp.current, 0.0)


## Tooltip line with the base amount, e.g. "Heals 15 HP." or "Heals an ally 8 HP."; step 6 (LV29): a share reads
## "Heals 30% of Max Health." ("Heals an ally 30% of its Max Health.").
func describe() -> String:
	if heal_caster:
		return "Heals %s." % _what("")
	return "Heals an ally %s." % _what("its ")


## Tooltip line for [param skill] cast by [param caster]: "Heals you 15 HP (you would gain 6)." for the player. Step 6
## (LV29): a share reads "Heals you 30% of your Max Health: 45 HP (you would gain 6).".
func describe_for(skill: SkillDef, caster: Entity) -> String:
	var first := TargetResolver.step_of(skill, 0)
	var on_caster := heal_caster or (first != null and first.mode == Enums.TargetMode.SELF)
	if not on_caster:
		return "Heals an ally %s." % _what("its ")
	if caster == null or caster.faction != Enums.Faction.PLAYER:
		return "Heals itself %s." % _what("its ")
	var total := amount_for(caster)
	var text := "Heals you %s" % _what("your ")
	if percent > 0.0 and caster.stats != null and caster.stats.hp != null:
		text += ": %s HP" % SkillText.amount(total)
	var gain := minf(missing_hp(caster), total)
	if gain > _EPSILON and gain < total:
		text += " (you would gain %s)" % SkillText.amount(gain)
	return text + "."


# "15 HP", "30% of Max Health" ([param whose] "your ", "its "), "15 HP and 30% of Max Health".
func _what(whose: String) -> String:
	var share := "%s%% of %sMax Health" % [Num.fmt(percent, 1), whose]
	if percent > 0.0 and amount > 0.0:
		return "%s HP and %s" % [SkillText.amount(amount), share]
	if percent > 0.0:
		return share
	return "%s HP" % SkillText.amount(amount)
