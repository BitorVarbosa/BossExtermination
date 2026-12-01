class_name ItemTooltips
extends RefCounted
## Item tooltips (UI_DESIGN 5.6.1; DECISIONS U6, G10, G11, G12, P14): the header with rarity, type and slot rule, one
## line per facet with live numbers, the IF EQUIPPED section from RunQueries.equip_preview, the description, the footer
## of the surface it shows on, and the comparison panel of the item worn there (shown while Shift is held). Works
## without a run (character creation's kit). Never instantiated.
##
## Colours follow 5.6.1: stat grants tip_stat (negative ones danger), skills tip_skill, passives tip_passive, uses
## tip_use, refusals danger, detail lines text_muted; the title takes the rarity colour from content. Texts come from
## the facets' accessors and ItemUse (the core's wording); numbers go through UiFormat.

## Proposed: A bag slot (footer: the default action, more, compare).
const CONTEXT_BAG := &"bag"

## Proposed: A paperdoll slot (footer: take off, drag).
const CONTEXT_EQUIPPED := &"equipped"


## Proposed: A hotbar slot (footer: its key, drag off to remove).
const CONTEXT_HOTBAR := &"hotbar"

## Proposed: Character creation's kit card (no footer, no comparison).
const CONTEXT_KIT := &"kit"

## Proposed: A line of an item pile's tooltip.
const CONTEXT_PILE := &"pile"

## Addition: the comparison panel itself (no IF EQUIPPED, no footer, no comparison of its own).
const CONTEXT_COMPARE := &"compare"
## BE phase C4 (GDD §15.4): a trader's ware, supply or buyback (IF EQUIPPED from the def, Shift compares).
const CONTEXT_WARE := &"ware"
## BE phase C4 (GDD §15.4): a quest reward's well (IF EQUIPPED from the def, Shift compares).
const CONTEXT_REWARD := &"reward"
## Addition (milestone 22 step 5, UI_DESIGN 34.8): a book's, a manual's or a wand's unmet circle, in danger in place of
## its learn line: "Requires Intellect 15. (you have 9)".
const REFUSED_LINE := "%s. (you have %d)"
## Addition (UI_DESIGN 34.8; DECISIONS LV21): a scroll's line: anyone may read it, at the reader's Intellect.
const SCROLL_LINE := "Anyone can read this: it casts at your Intellect."


## Proposed: The tooltip of [param def] on [param context] (the footer and the IF EQUIPPED section depend on it); [param
## stack_uid] lets the use line test the real stack (G12, G25). Addition: [param key_text] names the hotbar key of a
## hotbar slot ("9: DRINK (1 TURN)").
## Addition (DECISIONS BG7; UI_DESIGN 37.2, 37.3): [param compare_with], when given, is the entity whose worn item the
## comparison panel shows (a guild member on its Gear page, the menu's hero), and the IF EQUIPPED section is left out:
## those pages show the equip's change in their stat strip, and the run's preview is the hero's.
static func build(def: ItemDef, run: RunSession = null, count: int = 1, context: StringName = CONTEXT_BAG,
		stack_uid: int = 0, key_text: String = "", wearer: Dictionary = {},
		compare_with: Entity = null) -> TooltipContent:
	var tip := TooltipContent.new()
	if def == null:
		return tip
	var game: GameConfig = run.game if run != null else null
	tip.titled(ItemText.item_name(def), ItemText.rarity_color(def, game), subtitle(def, count), def.icon)
	# Milestone 22 step 4 (UI_DESIGN 34.7): the quality's numeral boxed at the right of the title (none for Basic).
	# BE phase C4 (GDD §15.6): a leveled item shows its item level in the subtitle and no quality pip.
	if not ItemLevel.is_leveled(def):
		tip.with_quality_pip(def.quality())
	if count > 1:
		tip.with_title_suffix(" " + UiFormat.times(count))
	tip.placement = placement_for(context)
	var hero: Entity = compare_with if compare_with != null else (run.player if run != null else null)
	var stack: ItemStack = null
	if run != null and compare_with == null and context in [CONTEXT_BAG, CONTEXT_HOTBAR]:
		stack = ItemText.bag_stack(run, def, stack_uid)
	var who := wearer_of(run, wearer)
	_effects(tip, def, run, hero, stack, who)
	# Milestone 22 step 4 (UI_DESIGN 34.7): an item its wearer can't meet replaces IF EQUIPPED with CAN'T EQUIP.
	var refused := cant_equip(def, run, who)
	# BE phase C4 (GDD §15.6): a level the hero lacks is said once, by its requirement row ("Requires level 9 (you
	# are 7)" in danger): no CAN'T EQUIP line repeats it, and no IF EQUIPPED section shows an equip that cannot happen.
	var level_only := refused.begins_with("Requires level")
	var says_cant := not refused.is_empty() and not level_only and not (context in [CONTEXT_EQUIPPED, CONTEXT_COMPARE]) \
			and (context != CONTEXT_KIT or not wearer.is_empty())
	if says_cant:
		tip.section()
		tip.row("CAN'T EQUIP: " + refused, UiPalette.DANGER)
	elif refused.is_empty() and def.equippable() != null and stack != null and context in [CONTEXT_BAG, CONTEXT_HOTBAR]:
		_if_equipped(tip, def, run, hero, stack)
	elif refused.is_empty() and def.equippable() != null and hero != null \
			and context in [CONTEXT_WARE, CONTEXT_REWARD, CONTEXT_PILE]:
		_if_equipped_def(tip, def, run, hero)
	if not def.description.is_empty():
		tip.described(def.description)
	var compared := false
	if not (context in [CONTEXT_KIT, CONTEXT_EQUIPPED, CONTEXT_COMPARE]):
		compared = _compare(tip, def, run, hero)
	tip.with_footer(footer(def, context, compared, key_text, not refused.is_empty()))
	return tip


## BE phase C4 (GDD §15.4 the Trade tab's details, §15.6): what equipping [param def] (not in the bag: a ware, a quest
## reward, a pile's item) would change for the hero of [param run], one row per stat:
## [code]{text: "Max Health 108 » 120 +12", label, before, after, delta, stat}[/code]; empty when nothing changes.
static func preview_rows(def: ItemDef, run: RunSession) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var hero: Entity = run.player if run != null else null
	if def == null or def.equippable() == null or hero == null or hero.equipment == null:
		return rows
	var preview := hero.equipment.preview(def, -1)
	for value: Variant in preview.get("stats", []):
		var entry: Dictionary = value
		var stat_def: StatDef = entry["stat"]
		var before: float = entry["before"]
		var after: float = entry["after"]
		var delta := after - before
		var label := CombatText.def_name(stat_def)
		var before_text := EquippableFacet.stat_value_text(stat_def, before)
		var after_text := EquippableFacet.stat_value_text(stat_def, after)
		rows.append({"text": "%s %s %s" % [label, UiFormat.becomes(before_text, after_text),
				EquippableFacet.stat_value_text(stat_def, delta, true)], "label": label, "before": before_text,
				"after": after_text, "delta": delta, "stat": stat_def, "kind": &"stat", "before_value": before,
				"after_value": after})
	return rows


# BE phase C4: the IF EQUIPPED section of an item outside the bag (a ware, a reward, a pile's best item), from the
# equipment's preview of the def.
static func _if_equipped_def(tip: TooltipContent, def: ItemDef, run: RunSession, hero: Entity) -> void:
	var header := if_equipped_header(def, hero)
	if header.is_empty():
		return
	var rows := preview_rows(def, run)
	tip.section(header)
	if rows.is_empty():
		tip.row("No change.", UiPalette.TEXT_MUTED)
		return
	for entry: Dictionary in rows:
		_preview_row(tip, entry)


## Addition (milestone 22 step 4, DECISIONS LV17; UI_DESIGN 34.7, 34.11): who an item's requirement lines measure:
## [param wearer] when given ([code]{"attributes": {Enums.Scaling: float}, "level": int, "name": String}[/code]: DD's
## guild member sheet, the menu's hero), else the run's hero ([code]"name"[/code] empty), else nobody ([code]{}[/code]).
static func wearer_of(run: RunSession, wearer: Dictionary = {}) -> Dictionary:
	if not wearer.is_empty():
		return wearer
	var hero: Entity = run.player if run != null else null
	if hero == null or hero.stats == null:
		return {}
	return {"attributes": Requirements.entity_attributes(hero), "level": maxi(1, hero.level), "name": ""}


## Addition (step 4, UI_DESIGN 34.7): why [param who] ([method wearer_of]) can't wear [param def] ("Requires Strength
## 27."; a member's "Brannoc requires Strength 27."), or "" (nobody to measure, met, no gear rules).
static func cant_equip(def: ItemDef, run: RunSession, who: Dictionary) -> String:
	if def == null or def.equippable() == null or who.is_empty():
		return ""
	var need := Requirements.reason(who.get("attributes", {}), int(who.get("level", 1)), def, _gear(run))
	return named_need(str(who.get("name", "")), need)


## Addition (milestone 22 step 4, UI_DESIGN 34.7): a named wearer's refusal of [param need] (Requirements.reason):
## "Brannoc requires Strength 27."; [param need] itself without a name. (DD's EquipAction.member_need, moved here in BE
## phase A3 when the guild members' equips went.)
static func named_need(wearer_name: String, need: String) -> String:
	if wearer_name.is_empty() or need.is_empty():
		return need
	return "%s %s" % [wearer_name, need.substr(0, 1).to_lower() + need.substr(1)]


static func _gear(run: RunSession) -> GearRules:
	var game: GameConfig = run.game if run != null and run.game != null else DB.config
	return game.gear if game != null else null


## Proposed: The comparison panel's content (no IF EQUIPPED, no footer) for [param def] worn in [param slot]; its header
## strip is "EQUIPPED · RIGHT HAND" (set by [method build] through TooltipContent.compared_with).
static func equipped_panel(def: ItemDef, _slot: int, run: RunSession = null) -> TooltipContent:
	var tip := build(def, run, 1, CONTEXT_COMPARE)
	tip.footer = ""
	return tip


## Addition: the header strip of the comparison panel for an item worn in [param slot]: "EQUIPPED · RIGHT HAND".
static func compare_header(slot: int) -> String:
	return ("EQUIPPED" + UiFormat.SEPARATOR + ItemText.slot_name(slot)).to_upper()


## Addition: the subtitle "UNCOMMON SWORD · RIGHT HAND", "RARE STAFF · EITHER HAND", "COMMON POTION · STACK 2/3" (the
## view upper-cases it).
static func subtitle(def: ItemDef, count: int = 1) -> String:
	if def == null:
		return ""
	var parts := PackedStringArray(["%s %s" % [Enums.rarity_name(int(def.rarity)), ItemText.type_word(def)]])
	var equip := def.equippable()
	if equip != null:
		parts.append(equip.slot_rule())
		# BE phase C4 (GDD §15.6): "RARE SHORT BOW · RIGHT HAND · ITEM LEVEL 7".
		if ItemLevel.is_leveled(def):
			parts.append("item level %d" % ItemLevel.of(def))
	elif def.max_stack() > 1:
		parts.append("stack %d/%d" % [maxi(count, 1), def.max_stack()])
	return UiFormat.join(parts).to_upper()


## Addition: the footer of [param context] (UI_DESIGN 5.6.1): the bag's "DOUBLE-CLICK/ENTER: EQUIP (1 TURN) ·
## RIGHT-CLICK: MORE · SHIFT: COMPARE" (the verb follows the default action; COMPARE only when [param compared]), the
## paperdoll's "DOUBLE-CLICK/ENTER: TAKE OFF (1 TURN) · DRAG: MOVE", the hotbar's "9: DRINK (1 TURN) ·
## DRAG OFF THE BAR: REMOVE"; none for the kit, a pile line and the comparison panel.
static func footer(def: ItemDef, context: StringName, compared: bool = false, key_text: String = "",
		refused: bool = false) -> String:
	# Milestone 22 step 4 (UI_DESIGN 34.7): an item its wearer can't meet drops its equip line ([param refused]).
	var verb := "" if refused else ItemUse.verb(def).to_upper()
	var parts := PackedStringArray()
	var enter := DungeonWindow.key_text(&"confirm", "ENTER")
	match context:
		CONTEXT_BAG:
			if not verb.is_empty():
				parts.append("DOUBLE-CLICK/%s: %s (1 TURN)" % [enter, verb])
			parts.append("RIGHT-CLICK: MORE")
			if compared:
				parts.append("SHIFT: COMPARE")
		CONTEXT_EQUIPPED:
			parts.append("DOUBLE-CLICK/%s: TAKE OFF (1 TURN)" % enter)
			parts.append("DRAG: MOVE")
		CONTEXT_HOTBAR:
			var key := key_text.to_upper() if not key_text.is_empty() else "CLICK"
			if not verb.is_empty():
				parts.append("%s: %s (1 TURN)" % [key, verb])
			parts.append("DRAG OFF THE BAR: REMOVE")
			if compared:
				parts.append("SHIFT: COMPARE")
		CONTEXT_WARE:
			parts.append("DOUBLE-CLICK/%s: BUY (FREE)" % enter)
			if compared:
				parts.append("SHIFT: COMPARE")
		CONTEXT_REWARD:
			parts.append("CLICK: CHOOSE THIS REWARD")
			if compared:
				parts.append("SHIFT: COMPARE")
		_:
			if compared and context == CONTEXT_PILE:
				parts.append("SHIFT: COMPARE")
	return footer_lines(parts)


## Addition: footer parts as tooltip lines: the first part (the click or key that acts) on line 1, the others joined
## with " · " on line 2, so a footer never wraps inside a word such as RIGHT-CLICK (UI_DESIGN 5.6 mockups).
static func footer_lines(parts: PackedStringArray) -> String:
	if parts.size() <= 1:
		return UiFormat.join(parts)
	return parts[0] + "\n" + UiFormat.join(parts.slice(1))


## Addition: the placement kind of [param context] (UI_DESIGN 5.3): the Character window's slots are in the RIGHT dock,
## the hotbar has its own, the kit card is a menu control, a pile line is a world tooltip. The owner adds the frame.
static func placement_for(context: StringName) -> TooltipContent.Placement:
	match context:
		CONTEXT_HOTBAR:
			return TooltipContent.Placement.HOTBAR
		CONTEXT_KIT:
			return TooltipContent.Placement.MENU
		CONTEXT_PILE:
			return TooltipContent.Placement.WORLD
	return TooltipContent.Placement.RIGHT_DOCK


## Addition (UI_DESIGN 29.3; DECISIONS AT6): "Strength weapon" / "Dexterity weapon" for a weapon (an item that grants
## a basic attack, or names its attribute: a bow); a weapon left at AUTO strikes with Strength. "" for anything else.
static func weapon_line(equip: EquippableFacet) -> String:
	if equip == null:
		return ""
	var attribute := equip.attribute
	if attribute == Enums.Scaling.AUTO:
		if equip.basic_skill() == null:
			return ""
		attribute = Enums.Scaling.STRENGTH
	match attribute:
		Enums.Scaling.STRENGTH:
			return "Strength weapon"
		Enums.Scaling.DEXTERITY:
			return "Dexterity weapon"
		Enums.Scaling.INTELLECT:
			return "Intellect weapon"
		Enums.Scaling.WILLPOWER:
			return "Willpower weapon"
	return ""


## Addition (UI_DESIGN 29.3): [param equip]'s stat grants in the 29.3 order (EquippableFacet.LINE_ORDER: Attack, the
## five attributes, Max Health, Max Mana, then milestone 17's stats), any other stat after them, each group in grant
## order (a stable order).
static func ordered_grants(equip: EquippableFacet) -> Array[StatGrant]:
	var grants := equip.stat_grants()
	var keyed: Array[Array] = []
	for i in grants.size():
		var rank := EquippableFacet.LINE_ORDER.find(grants[i].stat.id)
		keyed.append([rank if rank >= 0 else EquippableFacet.LINE_ORDER.size(), i, grants[i]])
	keyed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var out: Array[StatGrant] = []
	for entry: Array in keyed:
		out.append(entry[2])
	return out


## Addition: the IF EQUIPPED header (UI_DESIGN 5.6.1 as amended by DECISIONS UL21): "IF EQUIPPED"; "" when
## [param def] cannot be equipped by the hero.
static func if_equipped_header(def: ItemDef, hero: Entity) -> String:
	if def == null or hero == null or hero.equipment == null:
		return ""
	if hero.equipment.target_slot(def, -1) < 0:
		return ""
	# DECISIONS UL21 (the user's third list of 2026-11-14): the header alone; "(replaces Sword)" repeated the comparison
	# panel and was what stretched the tooltip's width.
	return "IF EQUIPPED"


# --- Building ------------------------------------------------------------------------------------------------------


# One line per facet, in facet order (5.6.1 "Effects").
static func _effects(tip: TooltipContent, def: ItemDef, run: RunSession, hero: Entity, stack: ItemStack,
		who: Dictionary = {}) -> void:
	# UI_DESIGN 19.2: a rolled item lists its base item's own lines, then its PROPERTIES block.
	var equip := def.base().equippable()
	if equip != null:
		var started := false
		var gear := _gear(run)
		# UI_DESIGN 29.3: a weapon says what it scales with, muted, under the type line; milestone 22 step 4 (34.7): a
		# weapon whose strike follows its grades says "Scaling: STR A" under its stat lines instead.
		# BE phase D4 (GDD §9, §15.6): BE gear follows GearRules and its item level only: no DD grade or "Scaling:" line,
		# its weapon line ("Dexterity weapon") instead.
		var graded := gear != null and equip.weight_class > 0 and not equip.grades.is_empty() \
				and not ItemLevel.is_leveled(def)
		var weapon := "" if graded else weapon_line(equip)
		if not weapon.is_empty():
			tip.section()
			started = true
			tip.row(weapon, UiPalette.TEXT_MUTED)
		# Milestone 22 step 4 (DECISIONS LV16): the base's own lines at the item's quality.
		for grant: StatGrant in own_grants(def):
			if not started:
				tip.section()
				started = true
			# DECISIONS UL3 (UI_DESIGN 40.3): the stat's colour and icon; a loss stays in danger, with its icon.
			tip.styled_row(EquippableFacet.stat_grant_text(grant), _grant_style(grant))
		if graded:
			if not started:
				tip.section()
				started = true
			_scaling_row(tip, def, gear)
		for line: Dictionary in Requirements.lines(def, who.get("attributes", {}), int(who.get("level", 0)), gear):
			if not started:
				tip.section()
				started = true
			_requirement_row(tip, line, str(who.get("name", "")))
		var basic := equip.basic_skill()
		if basic != null:
			if not started:
				tip.section()
				started = true
			tip.row("Basic attack: " + _name_of(basic), UiPalette.TIP_SKILL)
			_detail(tip, EquippableFacet.skill_summary(basic), TipStyle.of_skill(basic, UiPalette.TEXT_MUTED))
		for skill: SkillDef in equip.active_skills():
			if not started:
				tip.section()
				started = true
			tip.row("Grants: " + _name_of(skill), UiPalette.TIP_SKILL)
			_detail(tip, granted_skill_line(skill, hero), TipStyle.of_skill(skill, UiPalette.TEXT_MUTED))
		var legendary := gear != null and int(def.base().rarity) == Enums.Rarity.LEGENDARY
		for passive: PassiveDef in equip.passives():
			# Milestone 22 step 4 (UI_DESIGN 34.7): a Legendary's own powers follow under LEGENDARY, at its quality.
			if legendary:
				continue
			if not started:
				tip.section()
				started = true
			# UI_DESIGN 28.4: a passive with a line of its own ("Resist Fire 20%") shows it; the port's show their name.
			var own := passive.line()
			if not own.is_empty():
				# DECISIONS UL3: "Resist Fire 20%" in fire's red with its flame.
				tip.styled_row(own, TipStyle.of_passive(passive))
				continue
			tip.row("Passive: " + _name_of(passive), UiPalette.TIP_PASSIVE)
			_detail(tip, passive.description)
		_properties(tip, def, run)
		if legendary:
			_legendary(tip, def, run)
		return
	tip.section()
	var kind := ItemUse.kind_of(def)
	var check := ItemUse.classify(run, hero, stack) if stack != null else {}
	var reason := str(check.get("reason", ""))
	match kind:
		Enums.ItemUseKind.LEARN:
			var taught := (def.facet(TeachesSkillFacet) as TeachesSkillFacet).skill
			if hero != null and hero.skills != null and hero.skills.knows(taught):
				tip.row("You already know %s." % _name_of(taught), UiPalette.DANGER)
			else:
				# Milestone 22 step 5 (UI_DESIGN 34.8): a book or a manual the hero can't learn says why in place of
				# its learn line ("Requires Intellect 15. (you have 9)"); its circle and need follow its lines.
				var need := _circle_need(taught, run, hero)
				if not need.is_empty() and not bool(need["met"]):
					tip.row(REFUSED_LINE % [str(need["text"]), int(need["have"])], UiPalette.DANGER, false,
							StatIcons.of_stat(StatIcons.stat_named_in(str(need["text"]))))
				else:
					tip.row("Read: teaches " + _name_of(taught), UiPalette.TIP_USE)
				_skill_lines(tip, taught, hero)
				_circle_row(tip, taught, need)
		Enums.ItemUseKind.OPEN:
			# DECISIONS UL20: what the box holds, then why it can't open now (no room, outside a dungeon).
			for line: String in ItemUse.describe_item(def):
				tip.row(line, UiPalette.TIP_USE)
			if not reason.is_empty() and run != null:
				tip.row(reason, UiPalette.DANGER)
		Enums.ItemUseKind.RESPEC:
			if run == null or run.points == null:
				tip.row("Drink: refunds every allocated attribute point", UiPalette.TIP_USE)
			elif run.points.refundable() > 0:
				tip.row("Drink: refunds your %s" % UiFormat.count_noun(run.points.refundable(), "allocated point"),
						UiPalette.TIP_USE)
			else:
				tip.row("Nothing to refund.", UiPalette.DANGER)
		Enums.ItemUseKind.CAST_SELF, Enums.ItemUseKind.EAT, Enums.ItemUseKind.CAST_AIMED:
			var skill := ItemUse.use_skill_of(def)
			var use_line := _first_line(def)
			if ItemUse.is_pure_self_heal(skill) and hero != null and hero.stats != null and reason.is_empty():
				var amount := ItemUse.heal_amount(skill, hero)
				var gain := minf(amount, HealEffect.missing_hp(hero))
				if gain > 0.0 and gain < amount:
					use_line += " (you would gain %s)" % UiFormat.amount(gain)
			tip.row(use_line, UiPalette.TIP_USE)
			if not ItemUse.is_pure_self_heal(skill):
				_skill_lines(tip, skill, hero)
			# Milestone 22 step 5 (UI_DESIGN 34.8): a wand shows its spell's circle and need, a scroll that anyone
			# may read it.
			var need := {}
			if ItemUse.is_wand(def):
				need = _circle_need(skill, run, hero)
				if not need.is_empty() and not bool(need["met"]):
					tip.row(REFUSED_LINE % [str(need["text"]), int(need["have"])], UiPalette.DANGER, false,
							StatIcons.of_stat(StatIcons.stat_named_in(str(need["text"]))))
				_circle_row(tip, skill, need)
			elif ItemUse.is_scroll(def):
				tip.row(SCROLL_LINE, UiPalette.TEXT_MUTED)
			if not reason.is_empty() and not (not need.is_empty() and not bool(need["met"])):
				tip.row(reason, UiPalette.DANGER)
		_:
			for line: String in ItemUse.describe_item(def):
				tip.row(line, UiPalette.TIP_USE)


# The effect lines of the skill an item casts or teaches, live for the hero (muted, indented).
static func _skill_lines(tip: TooltipContent, skill: SkillDef, hero: Entity) -> void:
	if skill == null:
		return
	for effect: SkillEffect in skill.effects:
		if effect == null:
			continue
		# DECISIONS UL3 as amended (the user's second list): "7 Fire to each enemy..." in fire's red with its flame,
		# "Applies Burn ×2." in the condition's colour.
		_detail(tip, SkillTooltips.effect_line(effect, skill, hero), SkillTooltips.effect_style(effect))


# Milestone 22 step 5 (DECISIONS LV21, LV23): the circle's requirement of [param skill] for the hero (SkillCircles.line:
# {text, met, have}), measured on its base attributes, or nobody's without a hero (the Library); {} without a circle's
# need, and for the hero's class's starting skills (known whatever their attributes).
static func _circle_need(skill: SkillDef, run: RunSession, hero: Entity) -> Dictionary:
	if skill == null or skill.circle <= 0 or SkillCircles.is_starting(run, hero, skill):
		return {}
	var game: GameConfig = run.game if run != null and run.game != null else DB.config
	var rules: GameRules = game.rules if game != null else null
	return SkillCircles.line(skill, Requirements.entity_attributes(hero) if hero != null else {}, rules)


# Milestone 22 step 5 (UI_DESIGN 34.8): the muted circle row of a book, a manual or a wand: "Circle 2 spell · Requires
# Intellect 15" (the need left out when it is unmet: the danger row above says it).
static func _circle_row(tip: TooltipContent, skill: SkillDef, need: Dictionary) -> void:
	var kind := SkillCircles.kind_text(skill)
	if kind.is_empty():
		return
	if not need.is_empty() and bool(need["met"]):
		kind += UiFormat.SEPARATOR + str(need["text"])
	tip.row(kind, UiPalette.TEXT_MUTED)


## Amended (DECISIONS UL3): with a [param style] (TipStyle) the detail line takes its colour and icon ("8 Slashing" in
## steel with the blade, "28 Shadow in a line..." in violet with the orb); muted without one.
static func _detail(tip: TooltipContent, text: String, style: Dictionary = {}) -> void:
	if text.strip_edges().is_empty():
		return
	if style.is_empty() or str(style.get("icon", "")).is_empty():
		tip.row("  " + text.strip_edges(), style.get("color", UiPalette.TEXT_MUTED))
		return
	tip.styled_row(text.strip_edges(), style)


## Addition (DECISIONS UL3): the style of a stat grant's line: its stat's colour and icon, the danger colour for a loss.
static func _grant_style(grant: StatGrant) -> Dictionary:
	var style := TipStyle.of_stat(grant.stat if grant != null else null)
	if grant != null and grant.value < 0.0:
		style["color"] = UiPalette.DANGER
	return style


# The use line of a cast item from its UsableFacet ("Drink: heals 15 HP", "Read: casts Fireball · ...").
static func _first_line(def: ItemDef) -> String:
	var lines := ItemUse.describe_item(def)
	return lines[0] if not lines.is_empty() else ItemUse.verb(def)


# The IF EQUIPPED section from RunQueries.equip_preview (5.6.1).
static func _if_equipped(tip: TooltipContent, def: ItemDef, run: RunSession, hero: Entity, stack: ItemStack) -> void:
	var header := if_equipped_header(def, hero)
	if header.is_empty() or run.queries == null:
		return
	tip.section(header)
	var rows := run.queries.equip_preview(stack.uid, -1)
	if rows.is_empty():
		tip.row("No change.", UiPalette.TEXT_MUTED)
		return
	# Order: the stat rows, the basic attack's name, the resulting Basic hit (the number a weapon comparison is about),
	# then the skills and passives gained or lost.
	for entry: Dictionary in rows:
		if entry.get("kind", &"") == &"stat":
			_preview_row(tip, entry)
	for entry: Dictionary in rows:
		if entry.get("kind", &"") == &"basic":
			_preview_row(tip, entry)
	var hit := basic_hit_change(def, run, rows)
	if not hit.is_empty():
		var delta := float(hit["delta"])
		tip.row_parts([
			{"text": "Basic hit  %s  " % UiFormat.becomes(UiFormat.amount(hit["before"]), UiFormat.amount(hit["after"]))},
			{"text": UiFormat.signed(delta), "color": UiPalette.delta(delta)},
		])
	for entry: Dictionary in rows:
		if not (entry.get("kind", &"") in [&"stat", &"basic"]):
			_preview_row(tip, entry)


static func _preview_row(tip: TooltipContent, entry: Dictionary) -> void:
	var kind: StringName = entry.get("kind", &"")
	var label := str(entry.get("label", ""))
	match kind:
		&"stat":
			var delta := float(entry.get("delta", 0.0))
			# UI_DESIGN 29.3: the change in the stat's own units ("+3%", "+1/10 turns").
			var delta_text := EquippableFacet.stat_value_text(entry.get("stat") as StatDef, delta, true) \
					if entry.get("stat") is StatDef else UiFormat.signed(delta)
			# DECISIONS UL3: the stat's icon before its name.
			var stat_icon := StatIcons.of_stat((entry.get("stat") as StatDef).id) if entry.get("stat") is StatDef else ""
			var parts: Array[Dictionary] = [
				{"text": "%s  %s  " % [label, UiFormat.becomes(str(entry.get("before", "")),
						str(entry.get("after", "")))], "icon": stat_icon},
				{"text": delta_text, "color": UiPalette.delta(delta)},
			]
			var heal := float(entry.get("heal", 0.0))
			if heal > 0.0:
				parts.append({"text": "  (heals %s)" % UiFormat.amount(heal), "color": UiPalette.SUCCESS})
			elif heal < 0.0:
				parts.append({"text": "  (loses %s)" % UiFormat.amount(-heal), "color": UiPalette.DANGER})
			tip.row_parts(parts)
		&"skill_gained", &"passive_gained":
			tip.row("%s: gained" % label, UiPalette.SUCCESS)
		&"skill_lost", &"passive_lost":
			tip.row("%s: lost" % label, UiPalette.DANGER)
		&"basic":
			tip.row("%s: %s" % [label, UiFormat.becomes(str(entry.get("before", "")), str(entry.get("after", "")))])
		_:
			tip.row(label)


## Addition: the IF EQUIPPED "Basic hit 12 » 17 +5" row of 5.6.1 for equipping [param def] (default slot) with the
## core's preview [param rows] (RunQueries.equip_preview): [code]{before, after, delta}[/code], the basic attack's hit
## on an unresisting target before a crit now and after the equip (the Stats tab's Basic hit rule: (base + Attack) ×
## (1 + the bonus of the attribute it scales with), DECISIONS AT6), with [code]delta[/code] the change of the shown,
## rounded values. {} when the equip changes nothing the hit depends on (Attack, the five attributes, the basic attack
## or the weapon in hand) or the shown value.
static func basic_hit_change(def: ItemDef, run: RunSession, rows: Array[Dictionary]) -> Dictionary:
	var hero: Entity = run.player if run != null else null
	if def == null or hero == null or hero.stats == null or hero.equipment == null or hero.skills == null \
			or run.game == null:
		return {}
	var preview := hero.equipment.preview(def, -1)
	if preview.is_empty():
		return {}
	var game := run.game
	var after_basic: SkillDef = preview.get("basic_after")
	if after_basic == null:
		after_basic = hero.skills.default_basic
	var after_values := {}
	for entry: Dictionary in rows:
		if entry.get("kind", &"") == &"stat" and entry.get("stat") != null:
			after_values[entry["stat"]] = float(entry.get("after_value", 0.0))
	# AT6: the attribute the basic attack scales with after the equip (the weapon then in the right hand).
	var attribute := _attribute_after(hero, def, int(preview.get("slot", -1)), preview, after_basic)
	var changes := after_basic != hero.skills.basic_attack() \
			or attribute != CombatFormulas.resolve(hero, hero.skills.basic_attack())
	for stat: StatDef in [game.stat_attack, CombatFormulas.attribute_stat(game, attribute)]:
		if stat != null and after_values.has(stat):
			changes = true
	if not changes:
		return {}
	var before := StatTooltips.basic_hit(run)
	var after := _basic_hit_with(run, after_basic, after_values, attribute)
	var delta := floorf(after + 0.5) - floorf(before + 0.5)
	if is_zero_approx(delta):
		return {}
	return {"before": before, "after": after, "delta": delta}


# AT6: the attribute [param skill] scales with once [param def] is worn at [param slot]: its own when it names one,
# else the attribute of the weapon in the right hand after the equip (the new item there, else the current one unless
# the equip displaces it; Strength for an empty hand).
static func _attribute_after(hero: Entity, def: ItemDef, slot: int, preview: Dictionary, skill: SkillDef) -> int:
	if skill != null and skill.scaling != Enums.Scaling.AUTO:
		return skill.scaling
	var right: ItemDef = hero.equipment.item_in(Enums.EquipSlot.RIGHT_HAND)
	if slot == Enums.EquipSlot.RIGHT_HAND:
		right = def
	elif (preview.get("displaced", []) as Array).has(right):
		right = null
	var facet: EquippableFacet = right.equippable() if right != null else null
	if facet == null or facet.attribute == Enums.Scaling.AUTO:
		return Enums.Scaling.STRENGTH
	return facet.attribute


# The basic hit of [param skill] with the stat values of [param after_values] (StatDef -> value) in place of the live
# ones: CombatFormulas.outgoing's rule for a basic attack scaling with [param attribute].
static func _basic_hit_with(run: RunSession, skill: SkillDef, after_values: Dictionary, attribute: int) -> float:
	var damage := SkillTooltips.first_damage(skill)
	if damage == null:
		return 0.0
	var game := run.game
	var rules: GameRules = game.rules if game.rules != null else GameRules.new()
	var stats := run.player.stats
	var amount := damage.base_damage
	if game.stat_attack != null:
		amount += _stat_value(stats, game.stat_attack, after_values) * rules.attack_to_basic
	var bonus := 0.0
	var attribute_def := CombatFormulas.attribute_stat(game, attribute)
	if attribute_def != null:
		bonus = _stat_value(stats, attribute_def, after_values) * rules.pct_of(attribute)
	return maxf(0.0, amount * (1.0 + bonus))


static func _stat_value(stats: StatsComponent, def: StatDef, after_values: Dictionary) -> float:
	if after_values.has(def):
		return float(after_values[def])
	return stats.value(def) if stats.has_stat(def) else 0.0


## Addition: the detail line under "Grants: Fireball" (5.6.1): "10 Fire in a 3×3 blast · range 6 · 5 MP" with the
## hero's live damage (G7, the number the skill's own tooltip and the target card show); without a hero (character
## creation's kit) and for basic attacks, the item's base numbers (EquippableFacet.skill_summary).
static func granted_skill_line(skill: SkillDef, hero: Entity) -> String:
	if skill == null:
		return ""
	if hero == null or hero.stats == null or skill.is_basic:
		return EquippableFacet.skill_summary(skill)
	var parts := PackedStringArray()
	var area := ""
	var radius_aoe := skill.aoe as RadiusAoe
	if radius_aoe != null and radius_aoe.radius > 0:
		var side := radius_aoe.radius * 2 + 1
		area = " in a %d×%d blast" % [side, side]
	elif skill.aoe != null and not skill.aoe.shape_line().is_empty():
		area = " in a " + skill.aoe.describe()
	var damage_shown := false
	for effect: SkillEffect in skill.effects:
		var damage := effect as DealDamageEffect
		if damage != null:
			var element_name := _name_of(damage.element) if damage.element != null else "damage"
			# Milestone 22 step 5 (DECISIONS LV22, LV23): the hit the cast deals (an area spell's share, a technique's strike).
			var amount := damage.hit_damage(hero, skill)
			var text := "%s %s" % [UiFormat.amount(amount), element_name]
			if damage.hits > 1:
				text += " ×%d" % damage.hits
			if not damage_shown:
				text += area
			parts.append(text)
			damage_shown = true
			continue
		var heal := effect as HealEffect
		if heal != null:
			# Milestone 22 step 6 (DECISIONS LV29): a share of Max Health reads "heals 30% HP".
			var healed := "%s HP" % UiFormat.amount(heal.amount)
			if heal.percent > 0.0:
				healed = "%s%% HP" % Num.fmt(heal.percent, 1)
			parts.append("heals " + healed)
	if not damage_shown and not area.is_empty():
		parts.append(area.strip_edges())
	if skill.needs_aim():
		var first_step: TargetStep = skill.all_steps()[0]
		parts.append("range %d" % first_step.max_range)
	if skill.mana_cost > 0:
		parts.append("%d MP" % skill.mana_cost)
	return UiFormat.join(parts)


# The comparison panel of the item an equip of [param def] would replace (5.6.1: rings and either-hand items compare
# with the item the default equip would replace); true when one was attached.
static func _compare(tip: TooltipContent, def: ItemDef, run: RunSession, hero: Entity) -> bool:
	if def.equippable() == null or hero == null or hero.equipment == null:
		return false
	var slots := hero.equipment.displaced_by(def, -1)
	if slots.is_empty():
		return false
	var worn_slot: int = slots[0]
	var worn := hero.equipment.item_in(worn_slot)
	if worn == null:
		return false
	tip.compared_with(equipped_panel(worn, worn_slot, run), compare_header(worn_slot))
	return true


static func _name_of(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)


## Addition (milestone 22 step 4, DECISIONS LV16): [param def]'s own stat grants at its quality, in the 29.3 order: the
## base's grants as its forged facet scaled them (the first ones, before its properties' and the smith's), or the
## content item's for a plain one.
static func own_grants(def: ItemDef) -> Array[StatGrant]:
	var base := def.base().equippable() if def != null else null
	if base == null:
		var none: Array[StatGrant] = []
		return none
	var forged := def.equippable()
	if not def.is_rolled() or forged == null or forged == base:
		return ordered_grants(base)
	var own := EquippableFacet.new()
	own.granted_stats = forged.granted_stats.slice(0, base.granted_stats.size())
	return ordered_grants(own)


# Milestone 22 step 4 (UI_DESIGN 34.7): "Scaling: STR A · DEX D" in text_muted, an Epic's or a Legendary's better
# main letter in the accent.
static func _scaling_row(tip: TooltipContent, def: ItemDef, gear: GearRules) -> void:
	var pairs := Grades.of(def, gear)
	if pairs.is_empty():
		return
	var better := Grades.is_better(def, gear)
	var parts: Array[Dictionary] = [{"text": "Scaling: ", "color": UiPalette.TEXT_MUTED}]
	for i: int in pairs.size():
		var text := "%s %s" % [Grades.SHORT.get(pairs[i].x, "?"), Enums.grade_letter(pairs[i].y)]
		if i > 0:
			parts.append({"text": UiFormat.SEPARATOR, "color": UiPalette.TEXT_MUTED})
		parts.append({"text": text, "color": UiPalette.ACCENT if better and i == 0 else UiPalette.TEXT_MUTED})
	tip.row_parts(parts)


# Milestone 22 step 4 (UI_DESIGN 34.7): "Requires level 20" / "Requires Strength 27" in text_muted when met, in danger
# with "(you have 22)" (a member's "(Brannoc has 22)") when not.
static func _requirement_row(tip: TooltipContent, line: Dictionary, wearer_name: String) -> void:
	# DECISIONS UL3 as amended: an attribute's requirement behind its icon.
	var icon := StatIcons.of_stat(StatIcons.stat_named_in(str(line["text"])))
	if bool(line["met"]):
		tip.row(str(line["text"]), UiPalette.TEXT_MUTED, false, icon)
		return
	var have := int(line["have"])
	var note := "  (you have %d)" % have if wearer_name.is_empty() else "  (%s has %d)" % [wearer_name, have]
	# BE phase C4 (GDD §15.6): a level is "(you are 4)".
	if str(line["text"]).begins_with("Requires level") and wearer_name.is_empty():
		note = " (you are %d)" % have
	tip.row(str(line["text"]) + note, UiPalette.DANGER, false, icon)


# Milestone 22 step 4 (UI_DESIGN 34.7): a Legendary's own powers under LEGENDARY (gold), at its quality.
static func _legendary(tip: TooltipContent, def: ItemDef, run: RunSession) -> void:
	var game: GameConfig = run.game if run != null and run.game != null else DB.config
	var lines := ItemForge.legendary_lines(def, game.smith if game != null else null)
	if lines.is_empty():
		return
	tip.section("LEGENDARY")
	for line: String in lines:
		tip.row(line, UiPalette.GOLD)


# The PROPERTIES block of a rolled or upgraded item (UI_DESIGN 19.2, DECISIONS SM2, SM8): "Sharp · +3 Attack" per
# property (the name in tip_stat, Vampiric and of Thorns in tip_passive), then "+2 from the smith · +2 Attack" in the
# accent. Nothing for a plain item.
static func _properties(tip: TooltipContent, def: ItemDef, run: RunSession) -> void:
	if not def.is_rolled():
		return
	var game: GameConfig = run.game if run != null and run.game != null else DB.config
	var lines := ItemForge.property_lines(def, game.smith if game != null else null)
	if lines.is_empty():
		return
	tip.section("PROPERTIES")
	for line: Dictionary in lines:
		if bool(line["level"]):
			tip.row("%s from the smith · %s" % [line["name"], line["text"]], UiPalette.ACCENT, false,
					StatIcons.of_stat((line["stat"] as StatDef).id) if line.get("stat") is StatDef else "")
			continue
		var color := UiPalette.TIP_PASSIVE if bool(line["special"]) else UiPalette.TIP_STAT
		# DECISIONS UL3 (UI_DESIGN 40.3): the icon of what the property does first, its effect in that colour.
		var style := TipStyle.of_property(line.get("prop") as PropertyDef)
		var parts: Array[Dictionary] = [{"text": str(line["name"]), "color": color, "icon": style["icon"]},
			{"text": ": "}, {"text": str(line["text"]), "color": style["color"]}]
		tip.row_parts(parts)
