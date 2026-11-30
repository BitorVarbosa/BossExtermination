class_name DealDamageEffect
extends SkillEffect
## Direct damage through the damage pipeline: [member hits] passes (outer loop) over the living step-0 targets in
## resolution order (inner loop), so the crit draw order is fixed (skills spec §2.25.1, §3.7). The amount is
## CombatFormulas.outgoing() of [member base_damage] (Attack on basic attacks, Spell Power on spells, the scaling of
## the skill's attribute: DECISIONS G7, AT6, AT7); a target killed by an earlier hit is skipped by the later ones.
## Crit is rolled per hit by DamageService from the cast's stamped chance, and the damage numbers, shakes and log lines
## are DamageService's.

## Damage per hit per target, before the attacker's scaling (G7), crit, hooks and resistance.
@export var base_damage: float = 0.0
## Damage element (resistance, number colour); null means no resistance applies.
@export var element: ElementDef
## Whether the hits may crit (chance: the skill's crit chance plus the attacker's Dexterity, G7).
@export var can_crit: bool = true
## Hits per target, at least 1 (skills spec S-51).
@export_range(1, 10, 1, "or_greater") var hits: int = 1
## Addition (DECISIONS CU19; ARCHITECTURE §35.3): the share of the HP its hits remove that heals the caster (draining:
## Vampiric Draining, Bolt of Draining); 0 = none. The heal shows as a heal (G12).
@export_range(0.0, 1.0, 0.01) var heal_fraction: float = 0.0
## Addition (DECISIONS CU19): > 0 makes each hit this share of the target's current HP (Agony), before resistance and
## without the attacker's scaling; [member base_damage] is then unused.
@export_range(0.0, 1.0, 0.01) var percent_of_health: float = 0.0


## Submits one DamageRequest per hit and living step-0 target to the run's DamageService; each request resolves
## before the next one, so later hits see earlier deaths. The targets are resolved once, at the effect's start.
func apply(ctx: EffectContext) -> void:
	if ctx.caster == null:
		return
	var targets := ctx.step_targets(0)
	var drained := 0.0
	for _hit in maxi(hits, 1):
		for victim: Entity in targets:
			if not victim.is_combatant():
				continue
			var amount := hit_damage(ctx.caster, ctx.skill)
			if percent_of_health > 0.0:
				amount = victim.stats.hp.current * percent_of_health
			var before := victim.stats.hp.current
			ctx.apply_damage(ctx.make_damage(victim, amount, element, can_crit))
			# DECISIONS CU67: a victim the hit disposed (Entity.dispose drops its stats) gave all it had.
			var after := victim.stats.hp.current if victim.stats != null else 0.0
			drained += maxf(before - after, 0.0)
	if heal_fraction > 0.0 and drained > 0.0 and ctx.caster.is_alive():
		HealEffect.heal_entity(ctx, ctx.caster, drained * heal_fraction, HealEffect.DEFAULT_COLOR)


## True: this effect damages its targets.
func is_offensive() -> bool:
	return true


## Addition (milestone 22 step 5, DECISIONS LV22, LV23): one hit's damage when [param caster] casts [param skill]
## (CombatFormulas.effect_damage: a technique's weapon strike times its factor, an area spell's share, else the
## outgoing of [member base_damage]); the cast, the preview and the tooltips read it.
func hit_damage(caster: Entity, skill: SkillDef) -> float:
	return CombatFormulas.effect_damage(caster, base_damage, skill)


## Tooltip line with the base damage: "8 Fire damage.", "3 hits of 5 Slashing damage."; a technique's "Weapon strike
## ×1.5 · Slashing" (UI_DESIGN 34.8).
func describe() -> String:
	return _line(base_damage, "")


## Tooltip line with the live damage of [param skill] cast by [param caster] (G7) and its area: "10 Fire to each
## enemy in a 3×3 area."; a technique's "Weapon strike ×1.5 · 18 Slashing" (milestone 22 step 5, UI_DESIGN 34.8).
func describe_for(skill: SkillDef, caster: Entity) -> String:
	var amount := hit_damage(caster, skill) if caster != null else base_damage
	var first := TargetResolver.step_of(skill, 0)
	var area := first.aoe.describe() if first != null and first.aoe != null else ""
	if skill != null and skill.technique:
		return technique_line(skill, amount if caster != null else -1.0, area)
	return _line(amount, area)


## Addition (UI_DESIGN 34.8): a technique's damage line: "Weapon strike ×1.5 · 18 Slashing", with its area ("... to each
## enemy in a 3×3 area") and its hits ("3 hits of ..."); without an [param amount] (below 0: no caster) the element
## alone ("Weapon strike ×1.5 · Slashing").
func technique_line(skill: SkillDef, amount: float, area: String) -> String:
	var element_text := SkillText.element_name(element)
	var damage_text := element_text if not element_text.is_empty() else "damage"
	if amount >= 0.0:
		damage_text = SkillText.amount(amount) + " " + damage_text
	var text := "Weapon strike ×%s · %s" % [Num.fmt(skill.technique_factor, 2), damage_text]
	if not area.is_empty():
		text += " to each enemy in a " + area
	if hits > 1:
		text = "%d hits of %s" % [hits, text]
	return text


# Additions (UI_DESIGN 28.4): a share of the target's health ("A third of its health as Shadow damage.") and the
# drain ("Heals you for half the damage.").
# "N Element damage." or, with an area, "N Element to each enemy in a WxH area."; hits > 1 prefixes "K hits of".
func _line(amount: float, area: String) -> String:
	var element_text := SkillText.element_name(element)
	var value_text := SkillText.amount(amount)
	if percent_of_health > 0.0:
		var share := share_text(percent_of_health)
		value_text = share.left(1).to_upper() + share.substr(1) + " of its health as"
	var head := value_text + " damage" if element_text.is_empty() else value_text + " " + element_text
	var text := head + " damage" if area.is_empty() and not element_text.is_empty() else head
	if not area.is_empty():
		text = "%s to each enemy in a %s" % [head, area]
	if hits > 1:
		text = "%d hits of %s" % [hits, text]
	text += "."
	if heal_fraction > 0.0:
		var drain := share_text(heal_fraction)
		text += " Heals you for %s %s." % [drain, "the damage" if drain in ["half", "all"] else "of the damage"]
	return text


## Addition: a share in words for tooltips: "half", "a third", "a quarter", "three quarters", "all", else "25%".
static func share_text(fraction: float) -> String:
	var words := {0.5: "half", 0.25: "a quarter", 0.75: "three quarters", 1.0: "all"}
	for value: float in words:
		if is_equal_approx(fraction, value):
			return words[value]
	if absf(fraction - 1.0 / 3.0) < 0.01:
		return "a third"
	return Num.fmt_pct(fraction, 1)
