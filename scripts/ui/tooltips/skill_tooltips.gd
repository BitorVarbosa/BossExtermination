class_name SkillTooltips
extends RefCounted
## Skill tooltips and skill lines (UI_DESIGN 5.6.2, 4.11, 3.3 S15; DECISIONS G3, G7, G11, U5): the element, targeting
## and source, the effects with live numbers and the Shift formula line, the cost and range, the live readiness and the
## footer of the hotbar or the Skills tab; and the summary lines of the skill book and the hotbar caption. Item casts
## show the item's own cost. Never instantiated.
##
## The effect lines are the core's SkillEffect.describe_for (live for the hero, G7); the crit and formula lines use
## CombatFormulas, so the tooltip shows exactly what a cast would do. Without a run (character creation's kit) the
## base numbers show and the readiness line is left out.

## Proposed: A hotbar slot.
const CONTEXT_HOTBAR := &"hotbar"

## Proposed: A Skills-tab row.
const CONTEXT_SKILLS := &"skills"

## Proposed: Character creation's kit card.
const CONTEXT_KIT := &"kit"

## Proposed: An enemy's attack in Inspect.
const CONTEXT_INSPECT := &"inspect"

## Addition (DECISIONS MS2): a row of a guild member's skill book, in a run or on the Guild's member sheet
## ([method build_member]).
const CONTEXT_MEMBER := &"member"

## Addition: state chip key: READY.
const STATE_READY := &"ready"
## Addition: state chip key: READY IN N.
const STATE_COOLDOWN := &"cooldown"
## Addition: state chip key: NO MANA.
const STATE_NO_MANA := &"no_mana"
## Addition: state chip key: UNAVAILABLE.
const STATE_UNAVAILABLE := &"unavailable"
## Addition: state chip key: a self skill the core would refuse now for another reason (the hotbar's Blocked state,
## UI_DESIGN 3.5: a heal at full health, G12). Its chip names the reason ("FULL HEALTH", else "BLOCKED").
const STATE_BLOCKED := &"blocked"


## Proposed: The tooltip of [param skill] on [param context]; [param item] is the scroll or wand that casts it (its cost
## replaces the skill's, G11). Addition: [param key_text] names the hotbar key ("1 OR CLICK: AIM"). Addition (DECISIONS
## MS2): [param caster] is whose numbers and readiness it shows (default: the hero; a guild member in
## [constant CONTEXT_MEMBER], whose run may be null outside a run: no readiness then). Gate C: [param pool] names the
## pool outside a run ("Energy" for the menus' kit): the cost line uses it and, as in a hunt, DD's circle is dropped.
static func build(skill: SkillDef, run: RunSession = null, context: StringName = CONTEXT_HOTBAR, item: ItemDef = null,
		key_text: String = "", caster: Entity = null, pool: String = "") -> TooltipContent:
	var tip := TooltipContent.new()
	if skill == null:
		return tip
	var hero: Entity = caster if caster != null else (run.player if run != null and context != CONTEXT_INSPECT
			else null)
	var damage := first_damage(skill)
	var color := damage.element.number_color if damage != null and damage.element != null else TooltipContent.DEFAULT_COLOR
	# Gate C (GDD §8.1: BE has no circles): a hunt's tooltip, or one naming its pool (the menus' kit), drops DD's circle.
	var be := not pool.is_empty() or HuntInfo.is_hunt(run)
	var pool_name := pool if not pool.is_empty() else (HuntInfo.pool_word(run) if HuntInfo.is_hunt(run) else "MP")
	tip.titled(_name_of(skill), color, _subtitle(skill, run, item, context, "", be), skill.icon)
	match context:
		CONTEXT_HOTBAR:
			tip.placement = TooltipContent.Placement.HOTBAR
		CONTEXT_KIT:
			tip.placement = TooltipContent.Placement.MENU
		CONTEXT_INSPECT:
			tip.placement = TooltipContent.Placement.LEFT_DOCK
		_:
			tip.placement = TooltipContent.Placement.RIGHT_DOCK
	tip.section()
	# UI_DESIGN 28.4: a line or a cone names its shape first ("Line · 6 cells", "Cone · radius 3").
	var shape_step := TargetResolver.step_of(skill, 0)
	if shape_step != null and shape_step.aoe != null and not shape_step.aoe.shape_line().is_empty():
		tip.row(shape_step.aoe.shape_line())
	for effect: SkillEffect in skill.effects:
		if effect == null:
			continue
		var line := effect_line(effect, skill, hero)
		if not line.strip_edges().is_empty():
			# DECISIONS UL3 (UI_DESIGN 40.3): a damage line in its element's colour with its icon, a heal in the heal
			# colour with the heart, a condition in its colour; other effects in the body colour.
			tip.styled_row(line.strip_edges(), effect_style(effect))
	var scales := scales_line(skill, hero, item)
	if not scales.is_empty():
		tip.row(scales, UiPalette.TEXT_MUTED)
	var crit := crit_line(skill, hero)
	if not crit.is_empty():
		tip.row(crit)
	var formula := formula_line(skill, hero)
	if not formula.is_empty():
		tip.row(formula, UiPalette.TEXT_DIM, true)
	tip.section()
	tip.row(cost_line(skill, item, pool_name), UiPalette.TEXT_MUTED)
	# Milestone 22 step 5 (UI_DESIGN 34.8): "Requires Intellect 15", muted when met, in danger with "(you have 9)".
	var need := requirement_line(skill, run, context, item)
	if not need.is_empty():
		tip.row(str(need["text"]), need["color"])
	var first := TargetResolver.step_of(skill, 0)
	if first != null and first.requires_los and first.mode != Enums.TargetMode.SELF:
		tip.row("Needs line of sight.", UiPalette.TEXT_MUTED)
	# MS2: a member's readiness only in a run and for a skill it has (the book words a locked one itself).
	var member_ready := context != CONTEXT_MEMBER or (run != null and hero != null and hero.skills != null
			and hero.skills.is_available(skill))
	if hero != null and item == null and not skill.is_basic and context != CONTEXT_KIT and member_ready:
		var ready := readiness(skill, run, hero)
		tip.row(str(ready["text"]), ready["color"])
	if not skill.description.is_empty():
		tip.described(skill.description)
	tip.with_footer(_footer(skill, context, key_text))
	return tip


## Addition (DECISIONS MS2, MS3): the tooltip of [param skill] in the skill book of [param member], a guild member of
## [param archetype] at [param level]: [method build] with the member as the caster (its numbers; its readiness when
## [param run] is not null), its source ("LEVEL 3", or the item that grants it), no circle requirement and, for a skill
## it has not learned yet, "Learned at level 13." with the levels to go; [param footer] closes it ("" for none). BE
## phase A3: kept for BE's locked abilities (GDD §18.4: the member-book pattern); DD's "On its own" line went with the
## guild members' behaviours.
static func build_member(skill: SkillDef, run: RunSession, member: Entity, archetype: CompanionArchetypeDef,
		level: int, footer: String = "") -> TooltipContent:
	var tip := build(skill, run, CONTEXT_MEMBER, null, "", member)
	if skill == null:
		return tip
	var unlock := MemberSkills.unlock_level(archetype, skill)
	var source := "level %d" % unlock if unlock > 0 else ("" if skill.is_basic else member_source(skill, member))
	tip.subtitle = _subtitle(skill, null, null, CONTEXT_MEMBER, source)
	if unlock > level:
		var left := unlock - level
		tip.row("Learned at level %d (%d %s to go)." % [unlock, left, "level" if left == 1 else "levels"],
				UiPalette.TEXT_DIM)
	tip.with_footer(footer)
	return tip


## Addition (MS2): "from Longbow" for a skill [param member]'s gear grants (the basic attack "from Mace (right
## hand)"), "unarmed" for a bare-handed basic attack, "" otherwise.
static func member_source(skill: SkillDef, member: Entity) -> String:
	if skill == null or member == null:
		return ""
	if member.equipment != null:
		for slot: int in member.equipment.equipped_slots():
			var grants := member.equipment.granted_by(slot)
			var skills: Array = grants.get("skills", [])
			if skills.has(skill):
				var item: ItemDef = grants.get("item")
				if skill.is_basic:
					return "from %s (%s)" % [_name_of(item), ItemText.slot_name(slot).to_lower()]
				return "from " + _name_of(item)
	return "unarmed" if skill.is_basic else ""


## Proposed: "5 MP · cooldown 2 · range 6 · from Fire Staff" (4.11 line 2); "3 MP · cooldown 4 · self · starting
## skill"; "4 MP · cooldown 3 · self · learned".
## Addition (UI_DESIGN 28.4): a spell with a school names it first ("Fire · 5 MP · cooldown 2 · range 6 · learned").
static func summary_line(skill: SkillDef, run: RunSession = null) -> String:
	if skill == null:
		return ""
	var parts := PackedStringArray()
	# BE phase C4 (GDD §15.4 SKILLS line 2): "3 Energy · cooldown 4 · range 1-4" on a hunt (no school, no circle, no
	# source: the tab adds "learned at level N").
	if HuntInfo.is_hunt(run):
		parts.append("%d %s" % [skill.mana_cost, HuntInfo.pool_word(run)] if skill.mana_cost > 0 else "no cost")
		if skill.cooldown_turns > 0:
			parts.append("cooldown %d" % skill.cooldown_turns)
		parts.append(range_text(skill))
		return UiFormat.join(parts)
	if not skill.school.is_empty():
		parts.append(skill.school)
	# Milestone 22 step 5 (UI_DESIGN 34.8): the circle before the cost ("C2").
	if skill.circle > 0:
		parts.append(circle_chip(skill))
	parts.append("%d MP" % skill.mana_cost if skill.mana_cost > 0 else "no mana")
	if skill.cooldown_turns > 0:
		parts.append("cooldown %d" % skill.cooldown_turns)
	parts.append(range_text(skill))
	if run != null:
		var source := source_text(skill, run)
		if source.is_empty():
			source = unavailable_hint(skill, run)
		parts.append(source)
	return UiFormat.join(parts)


## Addition: what makes an unavailable [param skill] available again, from the core's refusal ("equip the Fire Staff"
## for a staff in the bag); "" when the hero has it or the core names nothing (the item is not in the bag).
## Addition (MS2): [param caster] in place of the hero.
static func unavailable_hint(skill: SkillDef, run: RunSession, caster: Entity = null) -> String:
	var hero: Entity = caster if caster != null else (run.player if run != null else null)
	if skill == null or hero == null or hero.skills == null or hero.skills.is_available(skill):
		return ""
	var reason := CastValidator.check_ready(run, hero, skill)
	return reason.get_slice(": ", 1).trim_suffix(".") if reason.contains(": ") else ""


## Addition: line 2 of the Skills tab's basic attack (4.11): "12 Slashing · crit 11.6% · from Sword (right hand)",
## live for the hero (G7).
static func basic_line(skill: SkillDef, run: RunSession, caster: Entity = null) -> String:
	if skill == null:
		return ""
	# Addition (MS2): [param caster] in place of the hero (a member's book; its source is the book's own).
	var hero: Entity = caster if caster != null else (run.player if run != null else null)
	var parts := PackedStringArray()
	var damage := first_damage(skill)
	if damage != null:
		var amount := CombatFormulas.outgoing(hero, damage.base_damage, skill, true) if hero != null \
				else damage.base_damage
		var element_name := SkillText.element_name(damage.element)
		# 5.5: damage values round half up to integers ("12 Slashing"); only the Stats tab's Basic hit shows a decimal.
		parts.append("%s %s" % [UiFormat.amount(amount), element_name if not element_name.is_empty() else "damage"])
		var chance := CombatFormulas.crit_chance(hero, skill) if hero != null else skill.crit_chance
		if damage.can_crit and chance > 0.0:
			parts.append("crit " + UiFormat.percent(chance))
	if caster != null:
		parts.append(member_source(skill, caster))
	elif run != null:
		parts.append(source_text(skill, run))
	return UiFormat.join(parts)


## Proposed: The hotbar caption: "1 · Fireball · 5 MP · CD 2 · R6" (S15).
static func caption(skill: SkillDef, run: RunSession, key_text: String) -> String:
	if skill == null:
		return ""
	var parts := PackedStringArray()
	if not key_text.is_empty():
		parts.append(key_text)
	parts.append(_name_of(skill))
	if skill.mana_cost > 0:
		parts.append("%d MP" % skill.mana_cost)
	if skill.cooldown_turns > 0:
		parts.append("CD %d" % skill.cooldown_turns)
	var first := TargetResolver.step_of(skill, 0)
	if first != null and first.mode != Enums.TargetMode.SELF:
		parts.append("R%d" % first.max_range)
	if run != null and run.player != null:
		var state := state_chip(skill, run)
		if state.get("state", STATE_READY) != STATE_READY:
			parts.append(str(state["text"]).to_lower())
	return UiFormat.join(parts)


## Proposed: "from Fire Staff", "starting skill" or "learned"; a basic attack from a weapon "from Sword (right hand)",
## the bare-handed one "unarmed".
static func source_text(skill: SkillDef, run: RunSession) -> String:
	var hero: Entity = run.player if run != null else null
	if skill == null or hero == null:
		return ""
	if hero.equipment != null:
		for slot: int in hero.equipment.equipped_slots():
			var grants := hero.equipment.granted_by(slot)
			var skills: Array = grants.get("skills", [])
			if skills.has(skill):
				var item: ItemDef = grants.get("item")
				if skill.is_basic:
					return "from %s (%s)" % [_name_of(item), ItemText.slot_name(slot).to_lower()]
				return "from " + _name_of(item)
	if skill.is_basic:
		return "unarmed"
	# DECISIONS AT18: the starting skills are the hero's class's.
	if run.game != null and HeroRules.kit_skills(run.game, PlayerBuilder.class_of(run.game, run.profile)).has(skill):
		return "starting skill"
	if hero.skills != null and hero.skills.knows(skill):
		return "learned"
	return ""


## Proposed: {text, tone}: READY (success), READY IN 2 (warning), NO MANA (danger), UNAVAILABLE (text_dim) (4.11).
## Additions: [code]state[/code] (STATE_*), [code]color[/code] (the palette colour) and [code]variation[/code] (the
## Label variation of that tone, for ListRowView.trailing_variation); a self skill the core would refuse now for
## another reason (a heal at full health, G12) is STATE_BLOCKED in danger, its text the short reason ("FULL HEALTH")
## and [code]reason[/code] the core's own words, so the skill book never says READY where the hotbar shows Blocked
## (3.5) and the cast is refused.
static func state_chip(skill: SkillDef, run: RunSession, caster: Entity = null) -> Dictionary:
	# Addition (MS2): [param caster] in place of the hero.
	var hero: Entity = caster if caster != null else (run.player if run != null else null)
	if skill == null or hero == null or hero.skills == null or not hero.skills.is_available(skill):
		return _chip(STATE_UNAVAILABLE, "UNAVAILABLE", &"dim", UiPalette.TEXT_DIM, &"DimLabel")
	var left := hero.skills.cooldown_left(skill, CastValidator.round_of(run))
	if left > 0:
		return _chip(STATE_COOLDOWN, "READY IN %d" % left, &"warning", UiPalette.WARNING, &"WarningLabel")
	if skill.mana_cost > 0 and _mana(hero) < float(skill.mana_cost):
		return _chip(STATE_NO_MANA, no_pool_text(run), &"danger", UiPalette.DANGER,
				&"DangerLabel")
	var reason := blocked_reason(skill, run, caster)
	if not reason.is_empty():
		var chip := _chip(STATE_BLOCKED, blocked_word(reason), &"danger", UiPalette.DANGER, &"DangerLabel")
		chip["reason"] = reason
		return chip
	return _chip(STATE_READY, "READY", &"success", UiPalette.SUCCESS, &"SuccessLabel")


## Addition: why the core would refuse [param skill] now although it is available, off cooldown and affordable: a self
## skill is validated whole on the hero's cell (RunQueries.validate_plan, the hotbar's Blocked pre-check of 3.5: "Already
## at full health.", G12); "" for an aimed skill (its aim is checked while targeting), a dead hero or no run.
static func blocked_reason(skill: SkillDef, run: RunSession, caster: Entity = null) -> String:
	if caster != null:
		# Addition (MS2): a member's self skill, validated on its own cell by the same core rules.
		var own := TargetResolver.step_of(skill, 0) if skill != null else null
		if run == null or not caster.is_alive() or own == null or own.mode != Enums.TargetMode.SELF:
			return ""
		return CastValidator.validate(run, caster, CastPlan.single(skill, caster.cell), false)
	if skill == null or run == null or run.queries == null or run.player == null or not run.player.is_alive():
		return ""
	var first := TargetResolver.step_of(skill, 0)
	if first == null or first.mode != Enums.TargetMode.SELF:
		return ""
	return run.queries.validate_plan(CastPlan.single(skill, run.player.cell), false)


## Addition: the chip word of a blocked self skill's [param reason]: "FULL HEALTH" for a heal at full health (G12),
## else "BLOCKED".
static func blocked_word(reason: String) -> String:
	return "FULL HEALTH" if reason.to_lower().contains("full health") else "BLOCKED"


## Addition: the 7.1 pre-check as the Skills tab and the hotbar show it: RunQueries.skill_ready (availability, mana,
## cooldown), then [method blocked_reason] for a self skill; "" = a cast would start now.
static func precheck(skill: SkillDef, run: RunSession) -> String:
	if run == null or run.queries == null:
		return ""
	var reason := run.queries.skill_ready(skill)
	return reason if not reason.is_empty() else blocked_reason(skill, run)


## Addition: the live readiness line of 5.6.2: {text, color}: "Ready." (success), "Cooldown: 1 turn left." (warning),
## "Not enough mana: 3 of 5 (+1 in 2 turns)." (danger), "Unavailable: equip the Fire Staff." (text_dim); a blocked
## self skill shows the core's reason in danger ("Already at full health.").
static func readiness(skill: SkillDef, run: RunSession, caster: Entity = null) -> Dictionary:
	# Addition (MS2): [param caster] in place of the hero.
	var chip := state_chip(skill, run, caster)
	var hero: Entity = caster if caster != null else (run.player if run != null else null)
	match chip["state"]:
		STATE_BLOCKED:
			return {"text": str(chip.get("reason", "")), "color": UiPalette.DANGER}
		STATE_UNAVAILABLE:
			var hint := unavailable_hint(skill, run, caster)
			var text := "Unavailable: %s." % hint if not hint.is_empty() else "Unavailable."
			return {"text": text, "color": UiPalette.TEXT_DIM}
		STATE_COOLDOWN:
			var left := hero.skills.cooldown_left(skill, CastValidator.round_of(run))
			return {"text": "Cooldown: %s left." % UiFormat.turns(left), "color": UiPalette.WARNING}
		STATE_NO_MANA:
			var text := "Not enough mana: %s of %d" % [UiFormat.number(floorf(_mana(hero) * 10.0) / 10.0),
					skill.mana_cost]
			var next := regen_turns(run, caster)
			if next > 0:
				text += " (+1 in %s)" % UiFormat.turns(next)
			return {"text": text + ".", "color": UiPalette.DANGER}
	return {"text": "Ready.", "color": UiPalette.SUCCESS}


## Addition: the turns until the hero's next regenerated mana point (changed by DECISIONS AT11: what its Mana Regen
## still needs to fill its store, a tenth of the stat a turn); 0 when mana does not regenerate or is full.
static func regen_turns(run: RunSession, caster: Entity = null) -> int:
	# Addition (MS2): [param caster] in place of the hero.
	var who: Entity = caster if caster != null else (run.player if run != null else null)
	if run == null or who == null or who.stats == null or who.stats.mana == null \
			or run.game == null or run.game.stat_mana_regen == null or run.turns == null:
		return 0
	var rate := who.stats.value(run.game.stat_mana_regen)
	if rate <= 0.0 or who.stats.mana.current >= who.stats.mana.maximum():
		return 0
	var missing := 1.0 - run.turns.regen_store(who)
	return maxi(1, ceili(missing / (rate / 10.0) - 0.000001))


## Addition: "5 MP · cooldown 2 turns · range 6" (5.6.2); for a basic attack "No mana · no cooldown · melee"; an item
## cast pays the item's cost (G11): "Uses up 1 scroll · no mana · no cooldown · range 6", "5 MP (the wand's cost) · no
## cooldown · range 6".
static func cost_line(skill: SkillDef, item: ItemDef = null, pool: String = "MP") -> String:
	var parts := PackedStringArray()
	if item != null:
		var cost := ItemUse.mana_cost_of(item)
		if ItemUse.consumes(item):
			parts.append("Uses up 1 %s" % ItemText.type_word(item).to_lower())
		if cost > 0:
			parts.append("%d MP (the %s's cost)" % [cost, ItemText.type_word(item).to_lower()])
		else:
			parts.append("no mana")
		parts.append("no cooldown")
	else:
		parts.append("%d %s" % [skill.mana_cost, pool] if skill.mana_cost > 0 else ("No mana" if pool == "MP" else "No cost"))
		parts.append("cooldown %s" % UiFormat.turns(skill.cooldown_turns) if skill.cooldown_turns > 0 else "no cooldown")
	parts.append(range_text(skill))
	var text := UiFormat.join(parts)
	return text.left(1).to_upper() + text.substr(1)


## Addition: "range 6", "self" or "melee" for step 0 of [param skill].
static func range_text(skill: SkillDef) -> String:
	var first := TargetResolver.step_of(skill, 0)
	if first == null or first.mode == Enums.TargetMode.SELF:
		return "self"
	if first.max_range <= 1 and (first.aoe == null or first.aoe.describe().is_empty()):
		return "melee"
	return "range %d" % first.max_range


## Addition: "SELF", "MELEE", "AIMED BLAST" or "AIMED TARGET" (5.6.2 subtitle).
static func targeting_word(skill: SkillDef) -> String:
	var first := TargetResolver.step_of(skill, 0)
	if first == null or first.mode == Enums.TargetMode.SELF:
		return "Self"
	if first.aoe != null and not first.aoe.describe().is_empty():
		return "Aimed blast"
	if skill.is_basic or first.max_range <= 1:
		return "Melee"
	return "Aimed target"


## Addition: "Crit 16.6%: 20." for the hero's first damaging effect that can crit (5.6.2); "" when it cannot crit.
static func crit_line(skill: SkillDef, hero: Entity) -> String:
	var damage := first_damage(skill)
	if damage == null or not damage.can_crit:
		return ""
	var chance := CombatFormulas.crit_chance(hero, skill) if hero != null else skill.crit_chance
	if chance <= 0.0:
		return ""
	var amount := damage.hit_damage(hero, skill) if hero != null else damage.base_damage
	var multiplier := CombatFormulas.crit_multiplier(hero, skill) if hero != null else maxf(1.0, skill.crit_multiplier)
	return "Crit %s: %s." % [UiFormat.percent(chance), UiFormat.amount(amount * multiplier)]


## Addition: the Shift formula line of 5.6.2: "8 base × (1 + 24% Intellect) = 9.9 · crit 10% + 5% Dexterity";
## basic attacks "(6 base + 4 Attack) × (1 + 20% Strength) = 12"; a spell with Spell Power "(8 base + 2 Spell Power)"
## (DECISIONS AT6, AT7: the attribute the skill resolves to); "" without a hero or a damaging effect.
static func formula_line(skill: SkillDef, hero: Entity) -> String:
	var damage := first_damage(skill)
	if damage == null or hero == null or hero.stats == null or hero.stats.game == null:
		return ""
	var game := hero.stats.game
	var rules: GameRules = game.rules if game.rules != null else GameRules.new()
	# Milestone 22 step 5 (DECISIONS LV23): a technique's formula is its weapon strike's, times its factor.
	var strike := CombatFormulas.weapon_strike(hero) if skill.technique else skill
	var strike_damage := first_damage(strike) if skill.technique else damage
	if strike_damage == null:
		return ""
	var attribute := CombatFormulas.resolve(hero, strike)
	var graded := CombatFormulas.graded_weapon(hero, strike)
	var base := UiFormat.number(strike_damage.base_damage, 1) + " base"
	if (strike.is_basic or graded != null) and game.stat_attack != null:
		var attack := hero.stats.value(game.stat_attack) * rules.attack_to_basic
		base = "(%s %s %s Attack)" % [base, "-" if attack < 0.0 else "+", UiFormat.number(absf(attack), 1)]
	elif attribute == Enums.Scaling.INTELLECT and game.stat_spell_power != null:
		var power := hero.stats.value(game.stat_spell_power)
		if not is_zero_approx(power):
			base = "(%s %s %s Spell Power)" % [base, "-" if power < 0.0 else "+", UiFormat.number(absf(power), 1)]
	var text := base
	var attribute_def := CombatFormulas.attribute_stat(game, attribute)
	if graded != null:
		# A weapon of one grade names its attribute ("20% Strength"), of two its grades ("STR C · DEX C").
		var pairs := Grades.of(graded, game.gear)
		var grade_def := CombatFormulas.attribute_stat(game, pairs[0].x) if pairs.size() == 1 else null
		text += " × (1 + %s %s)" % [UiFormat.percent(Grades.bonus(hero, graded, game.gear)),
				_name_of(grade_def) if grade_def != null else Grades.text(graded, game.gear)]
	elif attribute_def != null:
		text += " × (1 + %s %s)" % [UiFormat.percent(CombatFormulas.scaling(hero, attribute)), _name_of(attribute_def)]
	if skill.technique:
		text += " × %s" % Num.fmt(skill.technique_factor, 2)
	elif skill.is_area_spell() and not is_equal_approx(CombatFormulas.area_factor(hero, skill), 1.0):
		text += " × %s area" % UiFormat.percent(CombatFormulas.area_factor(hero, skill))
	text += " = " + UiFormat.number(damage.hit_damage(hero, skill), 1)
	if damage.can_crit and game.stat_dexterity != null:
		var dex := hero.stats.value(game.stat_dexterity) * rules.dex_crit_pct
		if skill.crit_chance > 0.0 or dex > 0.0:
			text += UiFormat.SEPARATOR + "crit %s + %s Dexterity" % [UiFormat.percent(skill.crit_chance),
					UiFormat.percent(dex)]
	return text


## Addition (UI_DESIGN 29.3; DECISIONS AT6): "Scales with Dexterity (+22%)" for [param hero]'s [param skill], a heal
## "Scales with Willpower (+20%)"; "" without a hero, for a skill that neither damages nor heals, for an item's heal
## (item uses never scale, GU29) and for one that scales with nothing.
static func scales_line(skill: SkillDef, hero: Entity, item: ItemDef = null) -> String:
	if skill == null or hero == null or hero.stats == null:
		return ""
	var damages := first_damage(skill) != null
	var heals := not damages and _heals(skill)
	if (not damages and not heals) or (heals and item != null):
		return ""
	# Milestone 22 step 5 (DECISIONS LV23): a technique scales as its weapon strike does.
	var strike := CombatFormulas.weapon_strike(hero) if skill.technique and damages else skill
	if strike == null:
		return ""
	var graded := CombatFormulas.graded_weapon(hero, strike)
	if graded != null and hero.stats.game != null:
		var pairs := Grades.of(graded, hero.stats.game.gear)
		var grade_def := CombatFormulas.attribute_stat(hero.stats.game, pairs[0].x) if pairs.size() == 1 else null
		return "Scales with %s (%s)" % [_name_of(grade_def) if grade_def != null else Grades.text(graded,
				hero.stats.game.gear), UiFormat.signed_percent(Grades.bonus(hero, graded, hero.stats.game.gear))]
	var attribute := CombatFormulas.resolve(hero, strike, heals)
	var def := CombatFormulas.attribute_stat(hero.stats.game, attribute)
	if def == null:
		return ""
	return "Scales with %s (%s)" % [_name_of(def), UiFormat.signed_percent(CombatFormulas.scaling(hero, attribute))]


static func _heals(skill: SkillDef) -> bool:
	for effect: SkillEffect in skill.effects:
		if effect is HealEffect:
			return true
	return false


## Addition: the first DealDamageEffect of [param skill], or null.
static func first_damage(skill: SkillDef) -> DealDamageEffect:
	if skill == null:
		return null
	for effect: SkillEffect in skill.effects:
		var damage := effect as DealDamageEffect
		if damage != null:
			return damage
	return null


## Addition (DECISIONS UL3; UI_DESIGN 40.3): the style (TipStyle) of [param effect]'s line: a damage effect's element,
## a heal's Max Health, a restore's Max Mana, a condition's own colour; the body colour without an icon otherwise.
static func effect_style(effect: SkillEffect) -> Dictionary:
	if effect is DealDamageEffect and (effect as DealDamageEffect).element != null:
		return TipStyle.of_element((effect as DealDamageEffect).element, TooltipContent.DEFAULT_COLOR)
	if effect is HealEffect or effect is ConsumeCorpseHealEffect:
		return {"color": UiPalette.HEAL, "icon": StatIcons.of_stat(&"stat.maxhp")}
	if effect is RestoreManaEffect or effect is HealthToManaEffect:
		return {"color": UiPalette.stat(&"stat.maxmana"), "icon": StatIcons.of_stat(&"stat.maxmana")}
	if effect is ApplyConditionEffect and (effect as ApplyConditionEffect).condition != null:
		return {"color": (effect as ApplyConditionEffect).condition.color, "icon": ""}
	return {"color": TooltipContent.DEFAULT_COLOR, "icon": ""}


## Addition (milestone 22 step 5, UI_DESIGN 34.8): [param effect]'s tooltip line for [param skill], live for
## [param hero] (SkillEffect.describe_for), else its base line; a technique's damage without a hero still reads "Weapon
## strike ×1.5 · Slashing".
static func effect_line(effect: SkillEffect, skill: SkillDef, hero: Entity) -> String:
	if effect == null:
		return ""
	if hero != null:
		return effect.describe_for(skill, hero)
	var damage := effect as DealDamageEffect
	if damage != null and skill != null and skill.technique:
		var first := TargetResolver.step_of(skill, 0)
		return damage.technique_line(skill, -1.0, first.aoe.describe() if first != null and first.aoe != null else "")
	return effect.describe()


## Addition (milestone 22 step 5, UI_DESIGN 34.8): the skill tooltip's requirement line of [param skill]:
## [code]{"text", "color"}[/code]: "Requires Intellect 15" in text_muted when the hero's base attributes meet it (or
## nobody is measured), "Requires Intellect 15  (you have 9)" in danger when not; [code]{}[/code] without a circle's
## requirement, for an enemy's skill (Inspect), the creation kit and the hero's class's starting skills (known whatever
## their attributes, DECISIONS LV21), and for a scroll's cast (anyone may read one).
static func requirement_line(skill: SkillDef, run: RunSession, context: StringName, item: ItemDef = null) -> Dictionary:
	# DECISIONS MS2: a member learns its skills by level, never from books: no requirement line.
	if skill == null or skill.circle <= 0 or context == CONTEXT_INSPECT or context == CONTEXT_KIT \
			or context == CONTEXT_MEMBER:
		return {}
	if item != null and not ItemUse.is_wand(item):
		return {}
	var hero: Entity = run.player if run != null else null
	if SkillCircles.is_starting(run, hero, skill):
		return {}
	var game: GameConfig = run.game if run != null and run.game != null else DB.config
	var rules: GameRules = game.rules if game != null else null
	var attributes := Requirements.entity_attributes(hero) if hero != null else {}
	var line := SkillCircles.line(skill, attributes, rules)
	if line.is_empty():
		return {}
	if bool(line["met"]):
		return {"text": str(line["text"]), "color": UiPalette.TEXT_MUTED}
	return {"text": "%s  (you have %d)" % [str(line["text"]), int(line["have"])], "color": UiPalette.DANGER}


## Addition (milestone 22 step 5, UI_DESIGN 34.8): the Skills tab's circle before the cost: "C2"; "" without one.
static func circle_chip(skill: SkillDef) -> String:
	return "C%d" % skill.circle if skill != null and skill.circle > 0 else ""


static func _subtitle(skill: SkillDef, run: RunSession, item: ItemDef, context: StringName,
		member_source_text: String = "", no_circle: bool = false) -> String:
	var parts := PackedStringArray()
	# Milestone 22 step 5 (UI_DESIGN 34.8): "CIRCLE 2 SPELL · FIRE · ...", "CIRCLE 1 TECHNIQUE · ...".
	var circle := "" if no_circle else SkillCircles.kind_text(skill)
	if not circle.is_empty():
		parts.append(circle)
	# UI_DESIGN 28.4: the school first, then the element when it is another word ("NECROMANCY · HOLY · ...").
	if not skill.school.is_empty():
		parts.append(skill.school)
	var damage := first_damage(skill)
	if damage != null and damage.element != null and SkillText.element_name(damage.element) != skill.school:
		parts.append(SkillText.element_name(damage.element))
	parts.append(targeting_word(skill))
	if item != null:
		parts.append(ItemText.item_name(item))
	elif context == CONTEXT_MEMBER and not member_source_text.is_empty():
		# MS2: "LEVEL 3" (an archetype's skill, the Rogue's Venom Sting too), or the item that grants it.
		parts.append(member_source_text.trim_prefix("from "))
	elif skill.is_basic:
		parts.append("Basic attack")
	elif context == CONTEXT_KIT:
		parts.append("Starting")
	elif run != null and context != CONTEXT_INSPECT:
		var source := source_text(skill, run)
		if source.begins_with("from "):
			parts.append(source.substr(5))
		elif source == "starting skill":
			parts.append("Starting")
		elif not source.is_empty():
			parts.append(source)
	return UiFormat.join(parts).to_upper()


static func _footer(skill: SkillDef, context: StringName, key_text: String) -> String:
	var key := key_text.to_upper() if not key_text.is_empty() else ""
	var opener := ("%s OR CLICK" % key) if not key.is_empty() else "CLICK"
	match context:
		CONTEXT_HOTBAR:
			if skill.needs_aim():
				return "%s: AIM · AGAIN: CAST\nDRAG: MOVE ON THE BAR" % opener
			return "%s: CAST (1 TURN)\nDRAG: MOVE ON THE BAR" % opener
		CONTEXT_SKILLS:
			if skill.is_basic:
				return "BUMP OR CLICK AN ENEMY TO ATTACK (1 TURN)"
			return "DOUBLE-CLICK/%s: CAST\n%s: PUT ON BAR" % [DungeonWindow.key_text(&"confirm", "ENTER"),
					DungeonWindow.assign_range_text()]
	return ""


static func _chip(state: StringName, text: String, tone: StringName, color: Color, variation: StringName) -> Dictionary:
	return {"state": state, "text": text, "tone": tone, "color": color, "variation": variation}


static func _mana(hero: Entity) -> float:
	if hero == null or hero.stats == null or hero.stats.mana == null:
		return 0.0
	return hero.stats.mana.current


static func _name_of(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)


## BE phase C4 (GDD §15.4 "SKILLS tab"): the refusal of a passive dragged or cast ("Passive abilities work on their
## own.").
const PASSIVE_REFUSAL := "Passive abilities work on their own."


## BE phase C4 (GDD §15.4): "NO ENERGY" or "NO MANA" by the hunt's pool (DD's "NO MANA" off a hunt).
static func no_pool_text(run: RunSession) -> String:
	if not HuntInfo.is_hunt(run):
		return "NO MANA"
	return "NO %s" % HuntInfo.pool_word(run).to_upper()


## BE phase C4 (GDD §15.6 "Ability", §8.11; the member-book pattern): the tooltip of one AbilityBook.book entry for a
## hero at [param hero_level]: an active's own tooltip, or a passive's (its name, PASSIVE, its line and description);
## a locked one dims its header and ends with "Unlocks at level 9 — 2 levels to go." in the accent.
static func build_book_entry(entry: Dictionary, run: RunSession, hero_level: int) -> TooltipContent:
	var skill: SkillDef = entry.get("skill")
	var passive: PassiveDef = entry.get("passive")
	var known := bool(entry.get("known", true))
	var level := int(entry.get("level", 1))
	var tip: TooltipContent
	if skill != null:
		tip = build(skill, run, CONTEXT_SKILLS)
	else:
		tip = TooltipContent.new()
		tip.placement = TooltipContent.Placement.RIGHT_DOCK
		var word := "PASSIVE"
		if known and passive is DeathWardPassive and run != null and run.player != null:
			word = "PASSIVE · " + ("SPENT" if DeathWardPassive.spent_count(run.player) > 0 else "READY")
		tip.titled(_name_of(passive), TooltipContent.DEFAULT_COLOR, word, passive.icon if passive != null else null)
		if passive != null:
			tip.section()
			if not passive.line().is_empty():
				tip.row(passive.line(), UiPalette.TIP_PASSIVE)
			if not passive.description.is_empty():
				tip.described(passive.description)
		tip.with_footer("WORKS ON ITS OWN")
	if not known:
		tip.title_color = UiPalette.TEXT_DIM
		tip.section()
		var to_go := maxi(1, level - hero_level)
		tip.row("Unlocks at level %d — %s to go." % [level, UiFormat.count_noun(to_go, "level")], UiPalette.ACCENT)
		tip.footer = ""
	elif level > 1:
		tip.section()
		tip.row("Learned at level %d." % level, UiPalette.TEXT_MUTED)
	return tip
