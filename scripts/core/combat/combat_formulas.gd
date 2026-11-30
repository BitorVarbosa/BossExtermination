class_name CombatFormulas
extends RefCounted
## The damage formula in one place (DECISIONS G7, amended by AT6, AT7 and AT10): outgoing = (base + Attack for basic
## attacks + Spell Power for skills that scale with Intellect) x (1 + the attribute x its percent), crit chance = the
## skill's chance + Dexterity x 1 % + Crit Chance, and the crit multiplier = the skill's + Crit Damage. What a skill
## scales with is its SkillDef.scaling, AUTO resolving at the cast ([method resolve]): a basic attack to its weapon's
## attribute (EquippableFacet.attribute; Strength with nothing in hand), any other skill to Intellect for its damage and
## Willpower for its healing. The element no longer chooses the attribute. The coefficients come from GameRules;
## enemies have no attributes, so their damage stays as tuned (AT15). Static and pure: no RNG, no hooks.
##
## Milestone 22 (DECISIONS LV18, LV22, LV23): a weapon strike (a basic attack, from step 5 a launcher's shot too) scales
## by its weapon's grades and adds Attack; spells 5 % a point of Intellect and heals 5 % of Willpower (GameRules' data);
## an area spell deals GameRules.area_percent of its damage to each target; a technique's damage is the caster's weapon
## strike times its factor ([method effect_damage], which every damage effect and preview reads).
##
## The attacker's stat roles and the rules come from the GameConfig its StatsComponent was built with; an attacker
## without stats or without that config deals the plain base. A hit never goes below 0 (the Attack bonus may be
## negative, Weakened).

# GameRules defaults, used when the attacker's config has no rules resource.
static var _fallback_rules: GameRules = null


## Changed (DECISIONS AT6, AT7; ARCHITECTURE §36.4): the outgoing damage of a [param base] hit by [param attacker]
## before the crit, the victim's hooks, Armour, resistance and clamp. [param skill_or_scaling] is the skill whose
## effect deals it (its attribute resolved by [method resolve]) or an already resolved Enums.Scaling value (an
## int; AUTO reads as a spell's Intellect); null scales with nothing. [param is_basic] adds the Attack bonus
## (attack_to_basic x Attack, which may be negative); [param is_spell] lets Spell Power add to the base when the
## attribute is Intellect (false for damage that is no effect of a cast). Never below 0.
static func outgoing(attacker: Entity, base: float, skill_or_scaling: Variant, is_basic: bool,
		is_spell: bool = true) -> float:
	var game := _game_of(attacker)
	if game == null:
		return maxf(0.0, base)
	var rules := _rules_of(game)
	var stats := attacker.stats
	var attribute := attribute_of(attacker, skill_or_scaling)
	var amount := base
	# Milestone 22 step 4 (DECISIONS LV18, amends AT7): a weapon strike scales by its weapon's grades; step 5 (LV22):
	# a launcher's shot is a weapon strike too, so it adds the Attack a basic attack adds.
	var graded := graded_weapon(attacker, skill_or_scaling)
	if (is_basic or graded != null) and game.stat_attack != null:
		amount += stats.value(game.stat_attack) * rules.attack_to_basic
	if is_spell and attribute == Enums.Scaling.INTELLECT and game.stat_spell_power != null:
		amount += stats.value(game.stat_spell_power)
	if graded != null:
		return maxf(0.0, amount * (1.0 + Grades.bonus(attacker, graded, game.gear)))
	return maxf(0.0, amount * (1.0 + scaling(attacker, attribute)))


## Addition (milestone 22 step 5, DECISIONS LV22, LV23; ARCHITECTURE §41.4): the damage of one hit of a damage effect of
## base [param base] when [param skill] is cast by [param attacker], before the crit, the victim's hooks, Armour and
## resistance: a technique's is the attacker's weapon strike ([method strike_damage]) times its
## SkillDef.technique_factor; an area spell's is [method outgoing] times its share (GameRules.area_percent, [method
## area_factor]); anything else [method outgoing] (Attack for a basic attack). A technique cast by someone without a
## strike (no stats, no basic attack) deals its own base as before.
static func effect_damage(attacker: Entity, base: float, skill: SkillDef) -> float:
	if skill != null and skill.technique:
		var strike := strike_damage(attacker)
		if strike >= 0.0:
			return strike * maxf(0.0, skill.technique_factor)
	var amount := outgoing(attacker, base, skill, skill != null and skill.is_basic)
	return amount * area_factor(attacker, skill)


## Addition (LV22): the share of its damage [param skill] deals to each target when [param attacker] casts it:
## GameRules.area_percent / 100 for an area spell (SkillDef.is_area_spell), else 1; 1 without the attacker's rules.
static func area_factor(attacker: Entity, skill: SkillDef) -> float:
	if skill == null or not skill.is_area_spell():
		return 1.0
	var game := _game_of(attacker)
	if game == null:
		return 1.0
	return maxf(0.0, _rules_of(game).area_percent) / 100.0


## Addition (LV22, LV23): the skill [param attacker]'s weapon strikes with: its right-hand weapon's ([method
## strike_of]: a basic attack, a launcher's shot), else its basic attack (SkillsComponent.basic_attack: Fists, an
## enemy's bite); null without either.
static func weapon_strike(attacker: Entity) -> SkillDef:
	if attacker == null:
		return null
	if attacker.equipment != null:
		var item := attacker.equipment.item_in(Enums.EquipSlot.RIGHT_HAND)
		var strike := strike_of(item.equippable() if item != null else null)
		if strike != null:
			return strike
	return attacker.skills.basic_attack() if attacker.skills != null else null


## Addition (LV22): the strike of a weapon's [param facet]: its basic attack, else (a launcher) its first granted skill
## that deals damage, its shot; null for anything else.
static func strike_of(facet: EquippableFacet) -> SkillDef:
	if facet == null:
		return null
	var basic := facet.basic_skill()
	if basic != null:
		return basic
	for skill: SkillDef in facet.granted_skills:
		if skill != null and skill.circle <= 0 and not skill.technique and first_damage_base(skill) >= 0.0:
			return skill
	return null


## Addition (LV23): the damage of one plain hit of [param attacker]'s weapon strike ([method weapon_strike]: its first
## damage effect's base, plus Attack, by its weapon's grades or its attribute); -1 without a strike or stats.
static func strike_damage(attacker: Entity) -> float:
	if _game_of(attacker) == null:
		return -1.0
	var strike := weapon_strike(attacker)
	if strike == null:
		return -1.0
	var base := first_damage_base(strike)
	if base < 0.0:
		return -1.0
	return outgoing(attacker, base, strike, strike.is_basic)


## Addition: the base damage of [param skill]'s first DealDamageEffect, or -1 without one.
static func first_damage_base(skill: SkillDef) -> float:
	if skill == null:
		return -1.0
	for effect: SkillEffect in skill.effects:
		var deal := effect as DealDamageEffect
		if deal != null:
			return deal.base_damage
	return -1.0


## Addition (milestone 22 step 4, DECISIONS LV18; ARCHITECTURE §41.4): the weapon whose grades scale
## [param skill_or_scaling] cast by [param attacker], or null: with GameConfig.gear, a strike of the right hand's graded
## weapon: its basic attack resolved through the weapon (SkillDef.scaling AUTO) or, from step 5 (LV22), a launcher's
## shot ([method strike_of]: launchers are weapons, their shots weapon strikes). A weapon without grades keeps AT7's
## percent.
static func graded_weapon(attacker: Entity, skill_or_scaling: Variant) -> ItemDef:
	var game := _game_of(attacker)
	if game == null or game.gear == null or attacker.equipment == null or not (skill_or_scaling is SkillDef):
		return null
	var skill: SkillDef = skill_or_scaling
	if skill.is_basic and skill.scaling != Enums.Scaling.AUTO:
		return null
	var item := attacker.equipment.item_in(Enums.EquipSlot.RIGHT_HAND)
	var facet: EquippableFacet = item.equippable() if item != null else null
	if facet == null or facet.grades.is_empty() or not facet.granted_skills.has(skill):
		return null
	if not skill.is_basic and strike_of(facet) != skill:
		return null
	return item


## Changed (AT6): the bonus of [param attacker] for [param attribute] (an Enums.Scaling value) as a fraction (0.24 =
## +24 %): the attribute's final value x its percent (GameRules.pct_of: str_pct, dex_pct, int_pct, wil_heal_pct); 0
## for AUTO, NONE, an attacker without stats or without that attribute (an enemy).
static func scaling(attacker: Entity, attribute: int) -> float:
	var game := _game_of(attacker)
	if game == null:
		return 0.0
	var def := attribute_stat(game, attribute)
	if def == null:
		return 0.0
	return attacker.stats.value(def) * _rules_of(game).pct_of(attribute)


## Addition (AT6; ARCHITECTURE §36.4): the attribute [param skill] cast by [param attacker] scales with: the skill's
## own [member SkillDef.scaling] when it names one, else for a basic attack its weapon's ([method weapon_attribute])
## and for any other skill Intellect, or Willpower when [param healing]. NONE for no skill.
static func resolve(attacker: Entity, skill: SkillDef, healing: bool = false) -> int:
	if skill == null:
		return Enums.Scaling.NONE
	if skill.scaling != Enums.Scaling.AUTO:
		return skill.scaling
	if skill.is_basic:
		return weapon_attribute(attacker)
	return Enums.Scaling.WILLPOWER if healing else Enums.Scaling.INTELLECT


## Addition (AT6): the attribute of the weapon in [param attacker]'s right hand (EquippableFacet.attribute), Strength
## when the hand is empty, the attacker has no equipment, or the weapon names none (AUTO: the tables' column comes in
## milestone 17's step 2).
static func weapon_attribute(attacker: Entity) -> int:
	if attacker == null or attacker.equipment == null:
		return Enums.Scaling.STRENGTH
	var item := attacker.equipment.item_in(Enums.EquipSlot.RIGHT_HAND)
	var facet: EquippableFacet = item.equippable() if item != null else null
	if facet == null or facet.attribute == Enums.Scaling.AUTO:
		return Enums.Scaling.STRENGTH
	return facet.attribute


## Addition (AT6): the resolved attribute of [param skill_or_scaling] for [param attacker]: a SkillDef through
## [method resolve], an int as it is (AUTO reads as Intellect, a spell's), anything else NONE.
static func attribute_of(attacker: Entity, skill_or_scaling: Variant) -> int:
	if skill_or_scaling is SkillDef:
		return resolve(attacker, skill_or_scaling)
	if skill_or_scaling is int:
		var value: int = skill_or_scaling
		return Enums.Scaling.INTELLECT if value == Enums.Scaling.AUTO else value
	return Enums.Scaling.NONE


## Addition (AT6): the StatDef of [param attribute] in [param game] (stat_strength, stat_dexterity, stat_intellect,
## stat_willpower), or null for AUTO, NONE and a missing role.
static func attribute_stat(game: GameConfig, attribute: int) -> StatDef:
	if game == null:
		return null
	match attribute:
		Enums.Scaling.STRENGTH:
			return game.stat_strength
		Enums.Scaling.DEXTERITY:
			return game.stat_dexterity
		Enums.Scaling.INTELLECT:
			return game.stat_intellect
		Enums.Scaling.WILLPOWER:
			return game.stat_willpower
	return null


## Changed (AT10): the crit chance of [param skill] cast by [param attacker]: the skill's chance plus Dexterity x
## dex_crit_pct plus Crit Chance, clamped to 0..1 (a chance of 1 always crits without drawing).
static func crit_chance(attacker: Entity, skill: SkillDef) -> float:
	if skill == null:
		return 0.0
	var chance := skill.crit_chance
	var game := _game_of(attacker)
	if game != null:
		if game.stat_dexterity != null:
			chance += attacker.stats.value(game.stat_dexterity) * _rules_of(game).dex_crit_pct
		if game.stat_crit != null:
			chance += attacker.stats.value(game.stat_crit)
	return clampf(chance, 0.0, 1.0)


## Addition (AT10; ARCHITECTURE §36.4): the crit multiplier of [param skill] cast by [param attacker]: the skill's
## crit_multiplier plus the attacker's Crit Damage, at least 1 (2 without a skill).
static func crit_multiplier(attacker: Entity, skill: SkillDef) -> float:
	var multiplier := skill.crit_multiplier if skill != null else 2.0
	var game := _game_of(attacker)
	if game != null and game.stat_crit_damage != null:
		multiplier += attacker.stats.value(game.stat_crit_damage)
	return maxf(1.0, multiplier)


## Addition (AT9): the chance [param target] dodges a dodgeable skill: its Evasion (the stat's max_value caps it), 0
## without stats or the stat.
static func evasion(target: Entity) -> float:
	var game := _game_of(target)
	if game == null or game.stat_evasion == null:
		return 0.0
	return clampf(target.stats.value(game.stat_evasion), 0.0, 1.0)


## Addition (AT8): the Armour of [param victim] (0 without stats or the stat).
static func armour(victim: Entity) -> float:
	var game := _game_of(victim)
	if game == null or game.stat_armour == null:
		return 0.0
	return maxf(0.0, victim.stats.value(game.stat_armour))


## Addition (AT8, as tuned by milestone 17 step 4): the share of a physical hit [param victim]'s Armour takes: its
## Armour x GameRules.armour_pct, at most GameRules.armour_cap (0 without stats, the stat or Armour).
static func armour_cut(victim: Entity) -> float:
	var game := _game_of(victim)
	if game == null:
		return 0.0
	var rules := _rules_of(game)
	return clampf(armour(victim) * rules.armour_pct, 0.0, maxf(0.0, rules.armour_cap))


## Addition (AT8, as tuned by milestone 17 step 4): [param amount] after an Armour cut of [param cut] (a share, from
## [method armour_cut]) on a physical hit: a hit of at least 1 loses that share of itself but keeps at least 1; a
## smaller hit is untouched.
static func after_armour(amount: float, cut: float) -> float:
	if cut <= 0.0 or amount < 1.0:
		return amount
	return amount - minf(amount * cut, amount - 1.0)


# The content the attacker's stats were built with, or null (no attacker, no stats, no config).
static func _game_of(attacker: Entity) -> GameConfig:
	if attacker == null or attacker.stats == null:
		return null
	return attacker.stats.game


static func _rules_of(game: GameConfig) -> GameRules:
	if game.rules != null:
		return game.rules
	if _fallback_rules == null:
		_fallback_rules = GameRules.new()
	return _fallback_rules
