class_name StatTooltips
extends RefCounted
## Stat tooltips (UI_DESIGN 5.6.5, 29.1; DECISIONS G7-G10, AT2-AT14): every attribute's breakdown (base, allocated, one
## line per modifier source, the rule, the effect now) and the formulas of the derived values, so every number of the
## Stats tab and the stat strip says where it comes from; pending allocations preview their effect. Never instantiated.
##
## The rules are never hard-coded: each attribute's percent comes from GameRules (pct_of) and what it raises from
## GameRules.derivations, so the balance step moves the numbers in data and the texts follow. The numbers are computed
## for any entity ([method effect_parts_of], [method derived_text_of]; DD's guild member sheet read them too); the hero's
## planned values (a pending allocation) come from a scratch Stat with the planned base and copies of the live
## modifiers, so the run is never touched. The Stats tab shows the same helpers' numbers, so the tab and its tooltips
## always agree.

## Proposed: Strength (attribute).
const STAT_STRENGTH := &"strength"
## Proposed: Dexterity (attribute).
const STAT_DEXTERITY := &"dexterity"
## Proposed: Intellect (attribute).
const STAT_INTELLECT := &"intellect"
## Addition (DECISIONS AT2): Willpower (attribute).
const STAT_WILLPOWER := &"willpower"
## Addition (AT2): Vitality (attribute).
const STAT_VITALITY := &"vitality"

## Proposed: Max Health.
const DERIVED_MAX_HEALTH := &"max_health"
## Proposed: Max Mana.
const DERIVED_MAX_MANA := &"max_mana"
## Proposed: Mana Regen (AT11).
const DERIVED_MANA_REGEN := &"mana_regen"
## Addition (AT11): Health Regen.
const DERIVED_HP_REGEN := &"hp_regen"
## Addition (AT8): Armor.
const DERIVED_ARMOR := &"armor"
## Addition (AT9): Evasion.
const DERIVED_EVASION := &"evasion"
## Proposed: Guard (G8).
const DERIVED_GUARD := &"guard"
## Proposed: Attack (basic attacks only, G7).
const DERIVED_ATTACK := &"attack"
## Addition (AT7): Spell Power.
const DERIVED_SPELL_POWER := &"spell_power"
## Proposed: The current basic attack on an unresisting target.
const DERIVED_BASIC_HIT := &"basic_hit"
## Proposed: Crit chance of the basic attack (AT10: + Crit Chance).
const DERIVED_CRIT := &"crit"
## Addition (AT10): the basic attack's crit multiplier (+ Crit Damage).
const DERIVED_CRIT_DAMAGE := &"crit_damage"
## Addition (AT13): Gold Find.
const DERIVED_GOLD_FIND := &"gold_find"
## BE phase D4 (GDD §15.4, §6.9): the highest item level the hero may wear (it replaced DD's Sneak Damage).
const DERIVED_ITEM_LEVEL := &"item_level"
## Proposed: Resistances (AT14: all seven).
const DERIVED_RESISTS := &"resists"

## Addition: the five attributes in the Stats tab's order (UI_DESIGN 29.1).
const ATTRIBUTES: Array[StringName] = [STAT_STRENGTH, STAT_DEXTERITY, STAT_INTELLECT, STAT_WILLPOWER, STAT_VITALITY]
## Addition (UI_DESIGN 29.1): the DERIVED left column, top to bottom.
const LEFT_DERIVED: Array[StringName] = [DERIVED_MAX_HEALTH, DERIVED_MAX_MANA, DERIVED_MANA_REGEN, DERIVED_HP_REGEN,
	DERIVED_ARMOR, DERIVED_EVASION, DERIVED_GUARD]
## Addition (UI_DESIGN 29.1): the DERIVED right column, top to bottom.
const RIGHT_DERIVED: Array[StringName] = [DERIVED_ATTACK, DERIVED_SPELL_POWER, DERIVED_BASIC_HIT, DERIVED_CRIT,
	DERIVED_CRIT_DAMAGE, DERIVED_GOLD_FIND, DERIVED_ITEM_LEVEL]
## Addition (AT14, UI_DESIGN 29.1): the RESISTS line's elements in order, with their short names.
const RESIST_ORDER: Array = [[&"element.slashing", "Phys"], [&"element.fire", "Fire"], [&"element.cold", "Cold"],
	[&"element.lightning", "Ltng"], [&"element.poison", "Pois"], [&"element.shadow", "Shad"], [&"element.holy", "Holy"]]
## Addition: the class of a hero made before milestone 17 (AT19), until step 3 brings the classes' definitions.
const ADVENTURER_NAME := "Adventurer"


## Proposed: The tooltip of [param stat_key] (STAT_* or DERIVED_*); [param pending] is the planned allocation
## ({&"strength": n...}).
static func build(stat_key: StringName, run: RunSession, pending: Dictionary = {}) -> TooltipContent:
	var tip := TooltipContent.new()
	tip.placement = TooltipContent.Placement.RIGHT_DOCK
	var hero: Entity = run.player if run != null else null
	if hero == null or hero.stats == null:
		return tip
	if stat_key in ATTRIBUTES:
		_attribute(tip, stat_key, run, pending)
		return tip
	_derived(tip, stat_key, run, pending)
	return tip


## Addition: the attribute's display name ("Strength").
static func attribute_name(run: RunSession, attribute: StringName) -> String:
	var def := attribute_def(run, attribute)
	return _name_of(def) if def != null else String(attribute).capitalize()


## Addition: the StatDef of [param attribute] (GameConfig.stat_strength...), or null.
static func attribute_def(run: RunSession, attribute: StringName) -> StatDef:
	return attribute_def_in(run.game if run != null else null, attribute)


## Addition: [method attribute_def] in [param game].
static func attribute_def_in(game: GameConfig, attribute: StringName) -> StatDef:
	if game == null:
		return null
	match attribute:
		STAT_STRENGTH:
			return game.stat_strength
		STAT_DEXTERITY:
			return game.stat_dexterity
		STAT_INTELLECT:
			return game.stat_intellect
		STAT_WILLPOWER:
			return game.stat_willpower
		STAT_VITALITY:
			return game.stat_vitality
	return null


## Addition (DECISIONS AT6): the Enums.Scaling value of [param attribute] (NONE for Vitality: no percent).
static func scaling_of(attribute: StringName) -> int:
	match attribute:
		STAT_STRENGTH:
			return Enums.Scaling.STRENGTH
		STAT_DEXTERITY:
			return Enums.Scaling.DEXTERITY
		STAT_INTELLECT:
			return Enums.Scaling.INTELLECT
		STAT_WILLPOWER:
			return Enums.Scaling.WILLPOWER
	return Enums.Scaling.NONE


## Addition: the attribute key of an Enums.Scaling value (&"" for AUTO and NONE).
static func attribute_of(scaling: int) -> StringName:
	match scaling:
		Enums.Scaling.STRENGTH:
			return STAT_STRENGTH
		Enums.Scaling.DEXTERITY:
			return STAT_DEXTERITY
		Enums.Scaling.INTELLECT:
			return STAT_INTELLECT
		Enums.Scaling.WILLPOWER:
			return STAT_WILLPOWER
	return &""


## Addition: the hero's [param attribute] with [param extra] more points in its base (0: the live value), computed on a
## scratch Stat: the run is never touched.
static func attribute_value(run: RunSession, attribute: StringName, extra: int = 0) -> float:
	return value_of(_hero(run), attribute_def(run, attribute), extra)


## Addition: the hero's [param def] with [param extra] added to its base (StatsComponent.value's clamp applies).
static func planned_value(run: RunSession, def: StatDef, extra: float = 0.0) -> float:
	return value_of(_hero(run), def, extra)


## Addition: [param e]'s [param def] with [param extra] added to its base, on a scratch Stat (0 extra: the live value,
## StatsComponent.value; a stat [param e] lacks reads 0, or the clamped extra).
static func value_of(e: Entity, def: StatDef, extra: float = 0.0) -> float:
	if e == null or e.stats == null or def == null:
		return 0.0
	if extra == 0.0 or not e.stats.has_stat(def):
		return e.stats.value(def) if e.stats.has_stat(def) else clampf(extra, def.min_value, def.max_value)
	var live := e.stats.stat(def)
	var scratch := Stat.new(live.base_value + extra, live.round_digits)
	for modifier: StatModifier in live.modifiers():
		var copy := StatModifier.new(modifier.value, modifier.type)
		copy.order = modifier.order
		scratch.add_modifier(copy)
	return clampf(scratch.value, def.min_value, def.max_value)


## Addition (DECISIONS AT4): what one point of [param attribute] adds to [param target] in [param game] (the
## derivations' rates).
static func rate(game: GameConfig, attribute: StringName, target: StatDef) -> float:
	var source := attribute_def_in(game, attribute)
	var total := 0.0
	if source == null or target == null:
		return total
	for rule: StatDerivation in _rules_in(game).derivations:
		if rule != null and rule.source == source and rule.target == target:
			total += rule.per_point
	return total


## Addition (AT4): [param e]'s [param target] with the planned points of [param pending]: the live value plus what each
## planned attribute's rise derives (the attribute's own modifiers, a +20 % for instance, count).
static func planned_stat_of(e: Entity, target: StatDef, pending: Dictionary = {}) -> float:
	var value := value_of(e, target)
	var game := _game_of(e)
	for attribute: StringName in ATTRIBUTES:
		var extra := _pending(pending, attribute)
		var per := rate(game, attribute, target)
		if extra > 0 and per != 0.0:
			var def := attribute_def_in(game, attribute)
			value += (value_of(e, def, extra) - value_of(e, def)) * per
	return value


## Addition (AT6): [param e]'s bonus for [param attribute] as a fraction (+STR × 4 %...), with [param extra] planned
## points; 0 for Vitality.
static func bonus_of(e: Entity, attribute: StringName, extra: int = 0) -> float:
	var kind := scaling_of(attribute)
	var game := _game_of(e)
	if kind == Enums.Scaling.NONE or game == null:
		return 0.0
	return value_of(e, attribute_def_in(game, attribute), extra) * _rules_in(game).pct_of(kind)


## Addition (AT6): the hero's bonus for [param attribute] with the planned points of [param pending].
static func attribute_bonus(run: RunSession, attribute: StringName, pending: Dictionary = {}) -> float:
	return bonus_of(_hero(run), attribute, _pending(pending, attribute))


## Addition: the hero's current basic attack (the weapon's, else the default one), or null.
static func basic_skill(run: RunSession) -> SkillDef:
	return _basic_of(_hero(run))


## Addition (AT6): the attribute key the hero's basic attack scales with now (its weapon's; &"" for none).
static func basic_attribute(run: RunSession) -> StringName:
	var hero := _hero(run)
	return attribute_of(CombatFormulas.resolve(hero, _basic_of(hero))) if hero != null else &""


## Addition: the crit chance of the hero's basic attack (its chance + DEX × 1 % + Crit Chance, AT10), with the planned
## points.
static func crit_chance(run: RunSession, pending: Dictionary = {}) -> float:
	return _crit_chance_of(_hero(run), _pending(pending, STAT_DEXTERITY))


## Addition (AT10): the hero's basic attack's crit multiplier (CombatFormulas.crit_multiplier).
static func crit_multiplier(run: RunSession) -> float:
	var hero := _hero(run)
	return CombatFormulas.crit_multiplier(hero, _basic_of(hero)) if hero != null else 2.0


## Addition: the hero's attack bonus (Attack × attack_to_basic, G7), added to basic attacks only.
static func attack_bonus(run: RunSession) -> float:
	var hero := _hero(run)
	var game := _game_of(hero)
	if game == null or game.stat_attack == null:
		return 0.0
	return hero.stats.value(game.stat_attack) * _rules_in(game).attack_to_basic


## Addition: the hero's basic attack's damage on an unresisting target before a crit (the "Basic hit" of 29.1: (base +
## Attack) × (1 + its attribute's bonus), CombatFormulas.outgoing's rule), with the planned points of [param pending].
static func basic_hit(run: RunSession, pending: Dictionary = {}) -> float:
	return _basic_hit_of(_hero(run), pending)


## Addition (UI_DESIGN 29.1 "Effects"): the parts of [param e]'s attribute row [param attribute], totals of the
## attribute's final value: [code][{"now": String, "planned": String}][/code] ("+44%" and "+11 HP" for Strength 11);
## "planned" is "" unless [param extra] planned points change that part. Gate C: [param pool] names the Max Mana part
## ("Energy" in a Warden's hunt; DD's "MP" by default).
static func effect_parts_of(e: Entity, attribute: StringName, extra: int = 0, pool: String = "MP") -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	var game := _game_of(e)
	if game == null:
		return parts
	var planned := extra > 0
	var now := UiFormat.signed_percent(bonus_of(e, attribute))
	var then := UiFormat.signed_percent(bonus_of(e, attribute, extra))
	var def := attribute_def_in(game, attribute)
	match attribute:
		STAT_STRENGTH:
			parts.append(_part(now, then, planned))
		STAT_DEXTERITY:
			parts.append(_part(now, then, planned))
			var pct := _rules_in(game).dex_crit_pct
			parts.append(_part("crit " + UiFormat.signed_percent(value_of(e, def) * pct),
					"crit " + UiFormat.signed_percent(value_of(e, def, extra) * pct), planned))
		STAT_INTELLECT:
			parts.append(_part(now + " spells", then + " spells", planned))
		STAT_WILLPOWER:
			parts.append(_part(now + " heals", then + " heals", planned))
	for rule: StatDerivation in _rules_in(game).derivations:
		if rule == null or rule.source != def or rule.target == null:
			continue
		parts.append(_part(_derived_word(game, rule.target, value_of(e, def) * rule.per_point, pool),
				_derived_word(game, rule.target, value_of(e, def, extra) * rule.per_point, pool), planned))
	return parts


## Addition: the hero's [method effect_parts_of] with the planned points of [param pending].
static func attribute_effect_parts(run: RunSession, attribute: StringName, pending: Dictionary = {}) -> Array[Dictionary]:
	return effect_parts_of(_hero(run), attribute, _pending(pending, attribute), HuntInfo.pool_word(run))


## Addition: [method attribute_effect_parts] as one plain line: "+44% · +11 HP" (planned values after "»").
static func attribute_effect(run: RunSession, attribute: StringName, pending: Dictionary = {}) -> String:
	return effect_text(attribute_effect_parts(run, attribute, pending))


## Addition: effect parts as one plain line, joined with " · ", a planned value after "»".
static func effect_text(parts: Array[Dictionary]) -> String:
	var texts := PackedStringArray()
	for part: Dictionary in parts:
		var text := str(part["now"])
		if not str(part["planned"]).is_empty():
			text = UiFormat.becomes(text, str(part["planned"]))
		texts.append(text)
	return UiFormat.join(texts)


## Addition (UI_DESIGN 29.1 "Rules"): the rule of [param attribute], from GameRules (one line, the row's tooltip):
## "Each point: +4% damage with swords, axes, maces, spears and other Strength weapons, and +1 Max Health.".
static func rule_text(run: RunSession, attribute: StringName) -> String:
	var game: GameConfig = run.game if run != null else null
	var rules := _rules_in(game)
	var pct := UiFormat.signed_percent(rules.pct_of(scaling_of(attribute)))
	var gains := PackedStringArray()
	for rule: StatDerivation in rules.derivations:
		if rule != null and rule.source == attribute_def_in(game, attribute) and rule.target != null:
			gains.append("%s %s" % [UiFormat.signed(rule.per_point, 2), _name_of(rule.target)])
	var tail := " and ".join(gains)
	match attribute:
		STAT_STRENGTH:
			return "Each point: %s damage with swords, axes, maces, spears and other Strength weapons%s." % [pct,
					", and " + tail if not tail.is_empty() else ""]
		STAT_DEXTERITY:
			var crit := "%s crit chance" % UiFormat.signed_percent(rules.dex_crit_pct)
			return "Each point: %s damage with daggers, bows and other Dexterity weapons, and %s%s." % [pct, crit,
					", and " + tail if not tail.is_empty() else ""]
		STAT_INTELLECT:
			return "Each point: %s spell damage%s." % [pct, " and " + tail if not tail.is_empty() else ""]
		STAT_WILLPOWER:
			return "Each point: %s healing%s." % [pct, " and " + tail if not tail.is_empty() else ""]
		STAT_VITALITY:
			return "Each point: %s." % (tail if not tail.is_empty() else "nothing yet")
	return ""


## Addition (UI_DESIGN 29.1 DERIVED): the hero's shown value of derived value [param key] ([method derived_text_of]).
static func derived_text(run: RunSession, key: StringName, pending: Dictionary = {}) -> String:
	return derived_text_of(run, _hero(run), key, pending)


## Addition (UI_DESIGN 29.1 DERIVED): [param e]'s shown value of derived value [param key]: "49", "4/10 turns", "8%",
## "17.3", "×2.5"; "-" for a zero (the tab mutes it); [param pending] plans attribute points (the hero's).
static func derived_text_of(_run: RunSession, e: Entity, key: StringName, pending: Dictionary = {}) -> String:
	var game := _game_of(e)
	if game == null:
		return ""
	match key:
		DERIVED_MAX_HEALTH:
			return UiFormat.number(planned_stat_of(e, game.stat_max_health, pending), 0)
		DERIVED_MAX_MANA:
			return UiFormat.number(planned_stat_of(e, game.stat_max_mana, pending), 0)
		DERIVED_MANA_REGEN:
			return _regen_text(planned_stat_of(e, game.stat_mana_regen, pending))
		DERIVED_HP_REGEN:
			return _regen_text(planned_stat_of(e, game.stat_hp_regen, pending))
		DERIVED_ARMOR:
			var armor := CombatFormulas.armor(e)
			return _or_dash(armor, UiFormat.number(armor))
		DERIVED_EVASION:
			var evasion := CombatFormulas.evasion(e)
			return _or_dash(evasion, UiFormat.percent(evasion))
		DERIVED_GUARD:
			var guard := DamageService.guard_reduction(e)
			return _or_dash(guard, "-%s per hit" % UiFormat.number(guard))
		DERIVED_ATTACK:
			var attack := value_of(e, game.stat_attack)
			return _or_dash(attack, UiFormat.number(attack))
		DERIVED_SPELL_POWER:
			var power := value_of(e, game.stat_spell_power)
			return _or_dash(power, UiFormat.number(power))
		DERIVED_BASIC_HIT:
			return UiFormat.number(_basic_hit_of(e, pending))
		DERIVED_CRIT:
			return UiFormat.percent(_crit_chance_of(e, _pending(pending, STAT_DEXTERITY)))
		DERIVED_CRIT_DAMAGE:
			return UiFormat.TIMES + UiFormat.number(CombatFormulas.crit_multiplier(e, _basic_of(e)), 2)
		DERIVED_GOLD_FIND:
			var find := maxf(0.0, value_of(e, game.stat_gold_find))
			return _or_dash(find, UiFormat.percent(find))
		DERIVED_ITEM_LEVEL:
			return "item level %d" % max_item_level(_run, e)
	return ""


## BE phase D4 (GDD §6.9, §15.4): the highest item level [param e] may wear now: its level + 2 (an item of item level
## IL needs level max(1, IL − 2), ItemLevel.requirement). The hunt's level is HeroProgress's.
static func max_item_level(run: RunSession, e: Entity) -> int:
	var level := HeroProgress.level(run) if run != null and HeroProgress.has_hero(run) else (e.level if e != null else 1)
	return maxi(1, level) + ItemLevel.REQUIREMENT_GAP


## Addition (UI_DESIGN 29.1): the display name of derived value [param key] ("Max Health", "Mana Regen").
static func derived_name(key: StringName) -> String:
	match key:
		DERIVED_MAX_HEALTH:
			return "Max Health"
		DERIVED_MAX_MANA:
			return "Max Mana"
		DERIVED_MANA_REGEN:
			return "Mana Regen"
		DERIVED_HP_REGEN:
			return "Health Regen"
		DERIVED_ARMOR:
			return "Armor"
		DERIVED_EVASION:
			return "Evasion"
		DERIVED_GUARD:
			return "Guard"
		DERIVED_ATTACK:
			return "Attack"
		DERIVED_SPELL_POWER:
			return "Spell Power"
		DERIVED_BASIC_HIT:
			return "Basic hit"
		DERIVED_CRIT:
			return "Crit Chance"
		DERIVED_CRIT_DAMAGE:
			return "Crit Damage"
		DERIVED_GOLD_FIND:
			return "Gold Find"
		DERIVED_ITEM_LEVEL:
			return "Equips up to"
		DERIVED_RESISTS:
			return "Resists"
	return ""


## Addition (UI_DESIGN 29.1 RESISTS): the seven resistances of [param e] in order: [code][{"element": ElementDef,
## "short": String, "value": float}][/code] (an element the content lacks is left out).
static func resist_line(e: Entity) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if e == null or e.stats == null:
		return out
	for pair: Array in RESIST_ORDER:
		var element := DB.get_def(pair[0]) as ElementDef
		if element != null:
			out.append({"element": element, "short": str(pair[1]), "value": e.stats.resistance(element)})
	return out


## Addition (UI_DESIGN 29.1 RESISTS): [method resist_line] as plain text: "Phys 0 · Fire 20% · ... · Holy 0".
static func resist_text(e: Entity) -> String:
	var parts := PackedStringArray()
	for entry: Dictionary in resist_line(e):
		parts.append("%s %s" % [entry["short"], resist_value_text(float(entry["value"]))])
	return UiFormat.join(parts)


## Addition: a resistance's value on the RESISTS line: "0", "20%", "-25%".
static func resist_value_text(value: float) -> String:
	return "0" if is_zero_approx(value) else UiFormat.percent(value)


## Addition: the hero's class name (AT18, AT19): its class definition's name (HeroRules.class_of: "" or an unknown id
## reads as the Adventurer); "Adventurer" in a config without classes.
static func class_name_of(run: RunSession) -> String:
	var game: GameConfig = run.game if run != null else null
	var hero_class := HeroRules.class_of(game, run.profile.hero_class if run != null and run.profile != null else "")
	return hero_class.display_name if hero_class != null else ADVENTURER_NAME


## Addition (UI_DESIGN 29.1; DECISIONS AT17): the Stats tab header's race and class: "Dwarf Warrior", "Human
## Adventurer"; the class alone for a hero without a race.
static func hero_title(run: RunSession) -> String:
	var race := PlayerBuilder.race_of(run.game, run.profile) if run != null else null
	var hero_class := class_name_of(run)
	return hero_class if race == null else "%s %s" % [race.display_name, hero_class]


## Addition (DECISIONS AT17, AT18; proposal §8: "they show as part of the base"): the parts of the hero's base value of
## [param def] that its race and its class add, in that order: [{"label": "Dwarf", "amount": 2.0}, {"label": "Warrior",
## "amount": 3.0}] for an attribute or a race's or class's stat (AT28: the Warrior's Attack); the class's growth on Max Health and Max Mana is labelled
## "Warrior levels". Empty when neither adds anything.
static func base_parts(run: RunSession, def: StatDef) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	if run == null or run.game == null or run.profile == null or def == null:
		return parts
	var race := PlayerBuilder.race_of(run.game, run.profile)
	if race != null:
		var amount := _entries_amount(race.attributes, def) + _entries_amount(race.stats, def)
		if not is_zero_approx(amount):
			parts.append({"label": race.display_name, "amount": amount})
	var hero_class := PlayerBuilder.class_of(run.game, run.profile)
	if hero_class != null:
		var amount := _entries_amount(hero_class.attributes, def) + _entries_amount(hero_class.stats, def)
		if not is_zero_approx(amount):
			parts.append({"label": hero_class.display_name, "amount": amount})
		var growth := 0.0
		if def == run.game.stat_max_health:
			growth = HeroRules.growth(hero_class.hp_per_level, run.profile.level)
		elif def == run.game.stat_max_mana:
			growth = HeroRules.growth(hero_class.mp_per_level, run.profile.level)
		if not is_zero_approx(growth):
			parts.append({"label": "%s levels" % hero_class.display_name, "amount": growth})
	return parts


# The sum of [param entries]' values for [param def].
static func _entries_amount(entries: Array[StatEntry], def: StatDef) -> float:
	var total := 0.0
	for entry: StatEntry in entries:
		if entry != null and entry.stat == def:
			total += entry.value
	return total


# " +2 Dwarf +3 Warrior" ([param with_from]: " +2 from Dwarf"), in the stat's units, for [method base_parts].
static func _parts_text(parts: Array[Dictionary], def: StatDef, with_from: bool) -> String:
	var text := ""
	for part: Dictionary in parts:
		var amount := EquippableFacet.stat_value_text(def, float(part["amount"]), true).trim_suffix("/10 turns")
		text += " %s %s%s" % [amount, "from " if with_from else "", part["label"]]
	return text


# The sum of [method base_parts]' amounts.
static func _parts_total(parts: Array[Dictionary]) -> float:
	var total := 0.0
	for part: Dictionary in parts:
		total += float(part["amount"])
	return total


## Addition: whether [param pending] plans points that change the hero's basic hit (the attribute it scales with).
static func basic_hit_planned(run: RunSession, pending: Dictionary) -> bool:
	var attribute := basic_attribute(run)
	return not attribute.is_empty() and _pending(pending, attribute) > 0


## Addition: "(6 Sword Strike + 4 Attack) × (1 + 20% Strength) = 12" (5.6.5 Basic hit), with the planned points.
static func basic_formula(run: RunSession, pending: Dictionary) -> String:
	var basic := basic_skill(run)
	var damage := SkillTooltips.first_damage(basic)
	if damage == null:
		return "No basic attack."
	var attack := attack_bonus(run)
	var text := "(%s %s %s %s Attack)" % [UiFormat.number(damage.base_damage), _name_of(basic),
			"-" if attack < 0.0 else "+", UiFormat.number(absf(attack))]
	var attribute := basic_attribute(run)
	if not attribute.is_empty():
		text += " × (1 + %s %s)" % [UiFormat.percent(attribute_bonus(run, attribute, pending)),
				attribute_name(run, attribute)]
	return "%s = %s" % [text, UiFormat.number(basic_hit(run, pending))]


## Addition: "5% Sword Strike + 5% Dexterity + 4% Crit Chance = 14%" (5.6.5 Crit chance), with the planned points.
static func crit_formula(run: RunSession, pending: Dictionary) -> String:
	var basic := basic_skill(run)
	var dex := attribute_value(run, STAT_DEXTERITY, _pending(pending, STAT_DEXTERITY)) * _rules(run).dex_crit_pct
	var text := "%s %s + %s Dexterity" % [UiFormat.percent(basic.crit_chance if basic != null else 0.0),
			_name_of(basic), UiFormat.percent(dex)]
	var extra := value_of(_hero(run), run.game.stat_crit)
	if not is_zero_approx(extra):
		text += " + %s Crit Chance" % UiFormat.percent(extra)
	return "%s = %s" % [text, UiFormat.percent(crit_chance(run, pending))]


## Addition: the non-zero resistances of [param e], one {element, value} per element in content order (the elements of
## its stat block and of the shipped elements met in its modifiers); the Inspect window's line uses it.
static func resist_entries(e: Entity) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if e == null or e.stats == null:
		return out
	for element: ElementDef in _known_elements(e):
		var amount := e.stats.resistance(element)
		if absf(amount) > 0.0001:
			out.append({"element": element, "value": amount})
	return out


# --- Attributes ----------------------------------------------------------------------------------------------------


static func _attribute(tip: TooltipContent, attribute: StringName, run: RunSession, pending: Dictionary) -> void:
	var def := attribute_def(run, attribute)
	var value := attribute_value(run, attribute)
	tip.titled("%s %s" % [attribute_name(run, attribute), UiFormat.number(value)], TooltipContent.DEFAULT_COLOR,
			"Attribute")
	tip.section()
	var allocated := run.points.allocated(attribute) if run.points != null else 0
	var live: Stat = run.player.stats.stat(def) if def != null and run.player.stats.has_stat(def) else null
	var base := live.base_value if live != null else 0.0
	# DECISIONS AT17, AT18: the race's and the class's bonuses show as part of the base ("5 base +2 Dwarf +3 Warrior +
	# 2 allocated = 12").
	var parts := base_parts(run, def)
	tip.row("%s base%s + %d allocated = %s" % [UiFormat.number(base - allocated - _parts_total(parts)),
			_parts_text(parts, def, false), allocated, UiFormat.number(base)])
	if live != null:
		for line: String in _modifier_lines(run, live, def):
			tip.row(line, UiPalette.TIP_STAT)
	var planned := _pending(pending, attribute)
	if planned > 0:
		tip.row_parts([{"text": "Planned: "}, {"text": UiFormat.becomes(UiFormat.number(value),
				UiFormat.number(attribute_value(run, attribute, planned))), "color": UiPalette.SUCCESS}])
	tip.section()
	tip.row(rule_text(run, attribute), UiPalette.TEXT_MUTED)
	tip.row("Now: %s." % attribute_effect(run, attribute))
	if planned > 0:
		var after := PackedStringArray()
		for part: Dictionary in attribute_effect_parts(run, attribute, pending):
			after.append(str(part["planned"]) if not str(part["planned"]).is_empty() else str(part["now"]))
		tip.row("Planned: %s." % UiFormat.join(after), UiPalette.SUCCESS)
	tip.with_footer("%s: PLAN" % DungeonWindow.pair_text(&"move_w", &"move_e") + UiFormat.SEPARATOR
			+ "%s: APPLY" % DungeonWindow.key_text(&"confirm", "ENTER"))


## Addition: one line per modifier of [param live] in modifier order, named after its source (5.6.5): "+20% from
## Ironweave Vest", "+3 from Fire Staff", "-1 from Weakened", "+5 from Strength" (a derivation, AT4), "+1.25 from
## Willpower"; a flat modifier of a percent stat ([param def], UI_DESIGN 29.3) reads as a percent: "+8% from Elven Cloak".
static func _modifier_lines(run: RunSession, live: Stat, def: StatDef = null) -> PackedStringArray:
	var lines := PackedStringArray()
	for modifier: StatModifier in live.modifiers():
		var amount := UiFormat.modifier(modifier.value, modifier.type, "")
		if modifier.type == Enums.StatModType.FLAT:
			amount = EquippableFacet.stat_value_text(def, modifier.value, true).trim_suffix("/10 turns")
		lines.append("%s from %s" % [amount, _source_name(run, modifier)])
	return lines


static func _source_name(run: RunSession, modifier: StatModifier) -> String:
	# DECISIONS AT4: a derivation's modifier names the attribute it comes from.
	if modifier.source is StatDerivation:
		return _name_of((modifier.source as StatDerivation).source)
	var hero := run.player
	if hero.equipment != null:
		for slot: int in hero.equipment.equipped_slots():
			var grants := hero.equipment.granted_by(slot)
			var mods: Array = grants.get("stats", [])
			if mods.has(modifier):
				return _name_of(grants.get("item"))
	if hero.conditions != null:
		for inst: ConditionInstance in hero.conditions.instances():
			if inst.def == null:
				continue
			for effect: ConditionEffect in inst.def.effects:
				if inst.source_for(effect) == modifier.source:
					return _name_of(inst.def)
	return "other effects"


# --- Derived values ------------------------------------------------------------------------------------------------


static func _derived(tip: TooltipContent, key: StringName, run: RunSession, pending: Dictionary) -> void:
	var hero := run.player
	var game := run.game
	match key:
		DERIVED_ITEM_LEVEL:
			# BE phase D4 (GDD §6.9): the level rule in words.
			var top := max_item_level(run, hero)
			tip.titled("Equips up to item level %d" % top, TooltipContent.DEFAULT_COLOR, "Derived")
			tip.section()
			tip.row("Your level %d + %d = %d." % [top - ItemLevel.REQUIREMENT_GAP, ItemLevel.REQUIREMENT_GAP, top])
			tip.row("Gear of item level N needs level N - %d. Gaining a level raises it by 1." % ItemLevel.REQUIREMENT_GAP,
					UiPalette.TEXT_MUTED)
			return
		DERIVED_MAX_HEALTH, DERIVED_MAX_MANA, DERIVED_MANA_REGEN, DERIVED_HP_REGEN, DERIVED_ARMOR, DERIVED_SPELL_POWER, \
				DERIVED_ATTACK, DERIVED_GOLD_FIND, DERIVED_EVASION:
			var def := _def_of(game, key)
			tip.titled("%s %s" % [derived_name(key), derived_text(run, key)], TooltipContent.DEFAULT_COLOR, "Derived")
			tip.section()
			tip.row(_sum_line(run, def))
			var planned := derived_text(run, key, pending)
			if planned != derived_text(run, key):
				tip.row_parts([{"text": "Planned: "}, {"text": planned, "color": UiPalette.SUCCESS}])
			tip.row(_rule_of(run, key), UiPalette.TEXT_MUTED)
		DERIVED_RESISTS:
			tip.titled("Resists", TooltipContent.DEFAULT_COLOR, "Derived")
			tip.section()
			for entry: Dictionary in resist_line(hero):
				var element: ElementDef = entry["element"]
				var amount := float(entry["value"])
				var text := "Immune to %s" % _name_of(element) if amount >= 1.0 \
						else "%s %s" % [_name_of(element), resist_value_text(amount)]
				var sources := _resist_sources(run, element)
				if not sources.is_empty():
					text += " (%s)" % ", ".join(sources)
				tip.row(text, UiPalette.TEXT_MUTED if is_zero_approx(amount) else (UiPalette.DANGER if amount < 0.0
						else element.number_color))
			tip.row("Gear, races and conditions grant them.", UiPalette.TEXT_MUTED)
		DERIVED_GUARD:
			tip.titled("Guard", TooltipContent.DEFAULT_COLOR, "Derived")
			tip.section()
			var guard := DamageService.guard_reduction(hero)
			if guard > 0.0:
				tip.row("Guarded: each hit you take -%s." % UiFormat.number(guard))
			else:
				tip.row("Not guarded. Guarded reduces each hit you take by 1 per stack.", UiPalette.TEXT_MUTED)
		DERIVED_BASIC_HIT:
			var basic := basic_skill(run)
			tip.titled("Basic hit %s" % UiFormat.number(basic_hit(run)), TooltipContent.DEFAULT_COLOR, "Derived")
			tip.section()
			tip.row(basic_formula(run, {}))
			if basic_hit_planned(run, pending):
				tip.row("Planned: " + basic_formula(run, pending), UiPalette.SUCCESS)
			tip.row("%s on a target that resists nothing, before a crit." % _name_of(basic), UiPalette.TEXT_MUTED)
		DERIVED_CRIT:
			tip.titled("Crit Chance %s" % UiFormat.percent(crit_chance(run)), TooltipContent.DEFAULT_COLOR, "Derived")
			tip.section()
			tip.row(crit_formula(run, {}))
			if _pending(pending, STAT_DEXTERITY) > 0:
				tip.row("Planned: " + crit_formula(run, pending), UiPalette.SUCCESS)
			tip.row("Crits deal %s." % derived_text(run, DERIVED_CRIT_DAMAGE), UiPalette.TEXT_MUTED)
		DERIVED_CRIT_DAMAGE:
			var basic := basic_skill(run)
			tip.titled("Crit Damage %s" % derived_text(run, key), TooltipContent.DEFAULT_COLOR, "Derived")
			tip.section()
			tip.row("%s%s %s + %s Crit Damage = %s" % [UiFormat.TIMES, UiFormat.number(
					basic.crit_multiplier if basic != null else 2.0, 2), _name_of(basic),
					UiFormat.number(value_of(hero, game.stat_crit_damage), 2), derived_text(run, key)])
			for line: String in _lines_of(run, game.stat_crit_damage):
				tip.row(line, UiPalette.TIP_STAT)
			tip.row("What a critical hit multiplies.", UiPalette.TEXT_MUTED)


static func _known_elements(e: Entity) -> Array[ElementDef]:
	var out: Array[ElementDef] = []
	var block: StatBlockDef = e.template.stat_block if e.template != null else null
	if block != null:
		for entry: ResistanceEntry in block.resistances:
			if entry != null and entry.element != null and not out.has(entry.element):
				out.append(entry.element)
	var game := e.stats.game
	if game != null and game.element_physical != null and not out.has(game.element_physical):
		out.append(game.element_physical)
	# Gear and conditions can grant a resistance to any shipped element (the content's ElementDefs, by id).
	for value: Variant in DB.all(&"ElementDef"):
		var element := value as ElementDef
		if element != null and not out.has(element):
			out.append(element)
	return out


# The StatDef behind derived value [param key], or null.
static func _def_of(game: GameConfig, key: StringName) -> StatDef:
	match key:
		DERIVED_MAX_HEALTH:
			return game.stat_max_health
		DERIVED_MAX_MANA:
			return game.stat_max_mana
		DERIVED_MANA_REGEN:
			return game.stat_mana_regen
		DERIVED_HP_REGEN:
			return game.stat_hp_regen
		DERIVED_ARMOR:
			return game.stat_armor
		DERIVED_EVASION:
			return game.stat_evasion
		DERIVED_SPELL_POWER:
			return game.stat_spell_power
		DERIVED_ATTACK:
			return game.stat_attack
		DERIVED_GOLD_FIND:
			return game.stat_gold_find
	return null


# A derived value's breakdown in one line (5.6.5): "5 base +15 from Vitality +6 from Strength = 26", "2.5 base +1.25
# from Willpower = 3.75 per 10 turns", "4 = 4 base." without modifiers; "None: nothing grants it yet." for a stat the
# hero does not have.
static func _sum_line(run: RunSession, def: StatDef) -> String:
	var hero := run.player
	if def == null or not hero.stats.has_stat(def):
		return "None: nothing grants it yet."
	var live := hero.stats.stat(def)
	var regen := EquippableFacet.REGEN_STATS.has(def.id)
	var shown := EquippableFacet.stat_value_text(def, value_of(hero, def)).trim_suffix("/10 turns")
	if regen:
		shown += " per 10 turns"
	# DECISIONS AT17, AT18: the race's bonus and the class's growth are parts of the base ("5 base +16 from Warrior
	# levels +15 from Vitality = 36", "0 base +1 from Dwarf = 1").
	var parts := base_parts(run, def)
	var base := EquippableFacet.stat_value_text(def, live.base_value - _parts_total(parts)).trim_suffix("/10 turns")
	var lines := _modifier_lines(run, live, def)
	if lines.is_empty() and parts.is_empty():
		return "%s = %s base." % [shown, base]
	return "%s base%s%s = %s" % [base, _parts_text(parts, def, true), (" " + " ".join(lines)) if not lines.is_empty()
			else "", shown]


static func _lines_of(run: RunSession, def: StatDef) -> PackedStringArray:
	var hero := run.player
	if def == null or not hero.stats.has_stat(def):
		return PackedStringArray()
	return _modifier_lines(run, hero.stats.stat(def), def)


# The muted rule line under a derived value's breakdown.
static func _rule_of(run: RunSession, key: StringName) -> String:
	match key:
		DERIVED_MAX_HEALTH:
			return "Strength and Vitality raise it; gear that raises it heals you by as much."
		DERIVED_MAX_MANA:
			return "Intellect raises it; gear that raises it fills your mana by as much."
		DERIVED_MANA_REGEN:
			var next := SkillTooltips.regen_turns(run)
			return "Mana regained every 10 turns%s" % (": next point in %s." % UiFormat.turns(next) if next > 0
					else ".")
		DERIVED_HP_REGEN:
			return "Health regained every 10 turns; resting waits for it."
		DERIVED_ARMOR:
			var armor := CombatFormulas.armor(run.player)
			return "Each physical hit you take: -%s (never below 1)." % UiFormat.number(armor) if armor > 0.0 \
					else "Takes points off every physical hit; armor and shields grant it."
		DERIVED_EVASION:
			return "The chance to avoid an attack or spell aimed at you alone (at most %s); areas always land." % \
					UiFormat.percent(run.game.stat_evasion.max_value if run.game.stat_evasion != null else 0.5)
		DERIVED_SPELL_POWER:
			return "Added to each damage effect of your spells, before Intellect's bonus."
		DERIVED_ATTACK:
			return "Added to basic attacks only."
		DERIVED_GOLD_FIND:
			return "Gold you find is worth more: pickups, chests, piles and hoards."
	return ""


# The names of what grants [param element]'s resistance (gear, conditions): "Ring of Fire", "Resist Fire".
static func _resist_sources(run: RunSession, element: ElementDef) -> PackedStringArray:
	var out := PackedStringArray()
	for modifier: StatModifier in run.player.stats.resistance_modifiers(element):
		var source := _source_name(run, modifier)
		if not out.has(source):
			out.append(source)
	return out


static func _basic_of(e: Entity) -> SkillDef:
	if e == null or e.skills == null:
		return null
	return e.skills.basic_attack()


static func _crit_chance_of(e: Entity, extra_dex: int) -> float:
	var game := _game_of(e)
	var basic := _basic_of(e)
	var chance := basic.crit_chance if basic != null else 0.0
	if game == null:
		return clampf(chance, 0.0, 1.0)
	chance += value_of(e, game.stat_dexterity, extra_dex) * _rules_in(game).dex_crit_pct
	chance += value_of(e, game.stat_crit)
	return clampf(chance, 0.0, 1.0)



static func _basic_hit_of(e: Entity, pending: Dictionary) -> float:
	var basic := _basic_of(e)
	var damage := SkillTooltips.first_damage(basic)
	var game := _game_of(e)
	if damage == null or game == null:
		return 0.0
	if pending.is_empty():
		return CombatFormulas.outgoing(e, damage.base_damage, basic, true)
	var attribute := attribute_of(CombatFormulas.resolve(e, basic))
	var base := damage.base_damage + value_of(e, game.stat_attack) * _rules_in(game).attack_to_basic
	if attribute == STAT_INTELLECT:
		base += value_of(e, game.stat_spell_power)
	return maxf(0.0, base * (1.0 + bonus_of(e, attribute, _pending(pending, attribute))))


static func _regen_text(amount: float) -> String:
	return "%s/10 turns" % UiFormat.number(amount, 1) if amount > 0.0 else "-"


static func _or_dash(amount: float, text: String) -> String:
	return text if not is_zero_approx(amount) else "-"


# A derived total of an attribute row: "+11 HP", "+10 MP", "+1.5 regen", else "+N <short name>".
static func _derived_word(game: GameConfig, target: StatDef, amount: float, pool: String = "MP") -> String:
	var value := UiFormat.signed(amount, 2)
	if target == game.stat_max_health:
		return value + " HP"
	if target == game.stat_max_mana:
		return value + " " + pool
	if target == game.stat_mana_regen:
		return value + " regen"
	if target == game.stat_hp_regen:
		return value + " HP regen"
	return "%s %s" % [value, target.short_name if not target.short_name.is_empty() else _name_of(target)]


static func _part(now: String, then: String, planned: bool) -> Dictionary:
	return {"now": now, "planned": then if planned and then != now else ""}


static func _pending(pending: Dictionary, attribute: StringName) -> int:
	if pending.has(attribute):
		return int(pending[attribute])
	return int(pending.get(String(attribute), 0))


static func _hero(run: RunSession) -> Entity:
	return run.player if run != null else null


static func _game_of(e: Entity) -> GameConfig:
	return e.stats.game if e != null and e.stats != null else null


static func _rules(run: RunSession) -> GameRules:
	return _rules_in(run.game if run != null else null)


static func _rules_in(game: GameConfig) -> GameRules:
	if game != null and game.rules != null:
		return game.rules
	return GameRules.new()


static func _name_of(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)
