class_name EquippableFacet
extends ItemFacet
## Makes an item wearable in the slots its [member category] allows (DECISIONS G23) and lists what it grants while
## equipped: skills (a basic attack only from the right hand or a two-hander), stat modifiers and passives, tracked
## per equipped item and revoked exactly (items spec §2.10, §3.9; fixing README F17). Equipment reads the grants from
## here; the category's slots are [method slots_for].

## Addition (UI_DESIGN 29.3): the stats of milestone 17 whose item line names the stat first ("Armor +2").
const NAME_FIRST_STATS: Array[StringName] = [&"stat.wil", &"stat.vit", &"stat.spell_power", &"stat.armor",
	&"stat.evasion", &"stat.crit", &"stat.crit_damage", &"stat.mana_regen", &"stat.hp_regen",
	&"stat.gold_find"]
## Addition (UI_DESIGN 29.3): the stats whose values are fractions shown as percents ("Evasion +3%").
const PERCENT_STATS: Array[StringName] = [&"stat.evasion", &"stat.crit", &"stat.crit_damage", &"stat.gold_find"]
## Addition (UI_DESIGN 29.3): the stats shown per 10 turns ("Mana Regen +1/10 turns").
const REGEN_STATS: Array[StringName] = [&"stat.mana_regen", &"stat.hp_regen"]
## Addition (UI_DESIGN 29.3): the order of an item's stat lines, after which any other stat follows in grant order.
const LINE_ORDER: Array[StringName] = [&"stat.attack", &"stat.str", &"stat.dex", &"stat.int", &"stat.wil",
	&"stat.vit", &"stat.maxhp", &"stat.maxmana", &"stat.spell_power", &"stat.armor", &"stat.evasion", &"stat.crit",
	&"stat.crit_damage", &"stat.mana_regen", &"stat.hp_regen", &"stat.gold_find"]

## Slot category: decides the legal equipment slots (G23).
@export var category: Enums.SlotCategory = Enums.SlotCategory.MAIN_HAND
## Skills available while equipped; an [code]is_basic[/code] one becomes the wearer's basic attack.
@export var granted_skills: Array[SkillDef] = []
## Stat modifiers applied while equipped.
@export var granted_stats: Array[StatGrant] = []
## Passives granted while equipped.
@export var granted_passives: Array[PassiveDef] = []
## Addition (DECISIONS AT6; ARCHITECTURE §36.3): the attribute this weapon's strikes and their combat skills scale with
## (Enums.Scaling: STRENGTH or DEXTERITY for weapons; AUTO otherwise). A weapon left at AUTO strikes with Strength
## (CombatFormulas.weapon_attribute). Set by hand on the port's weapons; the tables' generator writes it (step 2).
@export var attribute: int = Enums.Scaling.AUTO
## Addition (milestone 22 step 4, DECISIONS LV18; ARCHITECTURE §41.3): the attributes a weapon's strike scales with
## (Enums.Scaling: STRENGTH, DEXTERITY, INTELLECT), parallel to [member grades]; empty for anything that does not
## strike. The first is the requirement's attribute and [member attribute] mirrors it.
@export var grade_attributes: PackedInt32Array = PackedInt32Array()
## Addition (LV18): each of [member grade_attributes]' letter grade (Enums.Grade), the family's (LV18's table) or the
## items table's override; an Epic's or a Legendary's first is one letter better at the strike (Grades).
@export var grades: PackedInt32Array = PackedInt32Array()
## Addition (LV17): the attribute wearing it needs (Enums.Scaling: STRENGTH, DEXTERITY, INTELLECT; NONE for jewellery
## and ammunition, which need the level only).
@export var requirement_attribute: int = Enums.Scaling.NONE
## Addition (LV16; GearRules.Weight): a striking weapon's weight class (light, medium, heavy: its Attack's factor);
## NONE for anything else. Its first Attack grant is the quality's (ItemQuality.attack_for).
@export var weight_class: int = 0
## Addition (LV16, LV19): an armor piece's Max Health at Basic and Common (its type's), the basis its first Max Health
## grant grows from (ItemQuality.health_for); 0 for anything else.
@export var health_basis: float = 0.0
## Addition (milestone 22 step 5, DECISIONS LV22; ARCHITECTURE §41.3): true for a magic staff: its first Spell Power
## grant is its quality's Attack (ItemQuality.attack_for at a medium weight and its rarity: 3 at Basic, 42 at Exalted),
## as a weapon's Attack is. Robes', hats' and jewellery's Spell Power stay their base's (side stats, as armor's Attack).
@export var spell_power_main: bool = false
## BE phase B2 (GDD §9.5): the item level of a BE gear base (1 on the content item; a rolled item's forged facet holds
## its own, ItemLevel.forge). 0 = a DD item, whose numbers follow its quality (ItemQuality). Its Attack, Spell Power,
## Max Health, attribute grants, requirement and value follow the item level (ItemLevel).
@export var item_level: int = 0


## Tooltip lines (UI_DESIGN 5.6.1, "Effects"), in this order: each stat grant ("+4 Attack", "+20% Strength",
## "×1.2 Strength"), each basic attack ("Basic attack: Sword Strike" and an indented summary), each other skill
## ("Grants: Fireball" and an indented summary) and each passive ("Passive: Gold Fire Ward" and its description,
## indented). The slot rule is not a line: the tooltip subtitle shows [method slot_rule]. Empty when this is not
## [param item]'s first EquippableFacet (the only one Equipment reads).
func describe(item: ItemDef) -> PackedStringArray:
	var lines := PackedStringArray()
	if item != null and item.equippable() != self:
		return lines
	for grant: StatGrant in stat_grants():
		lines.append(stat_grant_text(grant))
	for skill: SkillDef in granted_skills:
		if skill == null:
			continue
		var label := "Basic attack: " if skill.is_basic else "Grants: "
		lines.append(label + _name_of(skill))
		var summary := skill_summary(skill)
		if not summary.is_empty():
			lines.append("  " + summary)
	for passive: PassiveDef in passives():
		lines.append("Passive: " + _name_of(passive))
		if not passive.description.is_empty():
			lines.append("  " + passive.description)
	return lines


## Addition: the human slot rule of [member category] (DECISIONS C4): "Right hand", "Left hand", "Either hand",
## "Both hands", "Either ring slot", "Head", "Chest", "Cape", "Necklace", "Gloves" or "Boots".
func slot_rule() -> String:
	return category_rule(category)


## Addition: the granted basic attack (the first non-null [code]is_basic[/code] skill), or null.
func basic_skill() -> SkillDef:
	for skill: SkillDef in granted_skills:
		if skill != null and skill.is_basic:
			return skill
	return null


## Addition: the granted skills that are not basic attacks, non-null, in order (the "Grants:" lines).
func active_skills() -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	for skill: SkillDef in granted_skills:
		if skill != null and not skill.is_basic:
			out.append(skill)
	return out


## Addition: the stat grants that name a stat, in order (entries without a stat are skipped, as by Equipment).
func stat_grants() -> Array[StatGrant]:
	var out: Array[StatGrant] = []
	for grant: StatGrant in granted_stats:
		if grant != null and grant.stat != null:
			out.append(grant)
	return out


## Addition: the non-null granted passives, in order.
func passives() -> Array[PassiveDef]:
	var out: Array[PassiveDef] = []
	for passive: PassiveDef in granted_passives:
		if passive != null:
			out.append(passive)
	return out


## Addition: the slots (Enums.EquipSlot values) an item of [param slot_category] may occupy, in preference order
## (DECISIONS G23): MAIN_HAND the right hand; OFF_HAND the left hand; EITHER_HAND and TWO_HANDED both hands (a
## two-hander is held in the right hand and blocks the left); RING either ring, left first; every other category its
## own slot. Empty for an unknown category.
static func slots_for(slot_category: int) -> Array[int]:
	var out: Array[int] = []
	match slot_category:
		Enums.SlotCategory.MAIN_HAND:
			out = [Enums.EquipSlot.RIGHT_HAND]
		Enums.SlotCategory.OFF_HAND:
			out = [Enums.EquipSlot.LEFT_HAND]
		Enums.SlotCategory.EITHER_HAND, Enums.SlotCategory.TWO_HANDED:
			out = [Enums.EquipSlot.RIGHT_HAND, Enums.EquipSlot.LEFT_HAND]
		Enums.SlotCategory.RING:
			out = [Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.RIGHT_RING]
		Enums.SlotCategory.HEAD:
			out = [Enums.EquipSlot.HEAD]
		Enums.SlotCategory.CHEST:
			out = [Enums.EquipSlot.CHEST]
		Enums.SlotCategory.CAPE:
			out = [Enums.EquipSlot.CAPE]
		Enums.SlotCategory.NECKLACE:
			out = [Enums.EquipSlot.NECKLACE]
		Enums.SlotCategory.GLOVES:
			out = [Enums.EquipSlot.GLOVES]
		Enums.SlotCategory.BOOTS:
			out = [Enums.EquipSlot.BOOTS]
	return out


## Addition: the human slot rule of [param slot_category] (see [method slot_rule]); "" for an unknown category.
static func category_rule(slot_category: int) -> String:
	match slot_category:
		Enums.SlotCategory.MAIN_HAND:
			return "Right hand"
		Enums.SlotCategory.OFF_HAND:
			return "Left hand"
		Enums.SlotCategory.EITHER_HAND:
			return "Either hand"
		Enums.SlotCategory.TWO_HANDED:
			return "Both hands"
		Enums.SlotCategory.RING:
			return "Either ring slot"
		Enums.SlotCategory.HEAD:
			return "Head"
		Enums.SlotCategory.CHEST:
			return "Chest"
		Enums.SlotCategory.CAPE:
			return "Cape"
		Enums.SlotCategory.NECKLACE:
			return "Necklace"
		Enums.SlotCategory.GLOVES:
			return "Gloves"
		Enums.SlotCategory.BOOTS:
			return "Boots"
	return ""


## Addition: one stat grant as tooltip text (UI_DESIGN 5.5): flat "+4 Attack" / "-1 Dexterity", additive percent
## "+20% Strength", multiplicative "×1.2 Strength" (the factor 1 + value); amended by UI_DESIGN 29.3: milestone 17's
## stats name the stat first ("Armor +2", "Evasion -3%", "Mana Regen +1/10 turns").
static func stat_grant_text(grant: StatGrant) -> String:
	if grant == null or grant.stat == null:
		return ""
	var stat_name := _name_of(grant.stat)
	# UI_DESIGN 29.3: milestone 17's stats name the stat first ("Armor +2", "Evasion +3%", "Mana Regen +1/10 turns").
	if NAME_FIRST_STATS.has(grant.stat.id):
		match grant.mod_type:
			Enums.StatModType.PERCENT_ADD:
				return "%s %s%%" % [stat_name, Num.fmt_signed(grant.value * 100.0, 1)]
			Enums.StatModType.PERCENT_MULT:
				return "%s ×%s" % [stat_name, Num.fmt(1.0 + grant.value, 2)]
		return "%s %s" % [stat_name, stat_value_text(grant.stat, grant.value, true)]
	match grant.mod_type:
		Enums.StatModType.PERCENT_ADD:
			return "%s%% %s" % [Num.fmt_signed(grant.value * 100.0, 1), stat_name]
		Enums.StatModType.PERCENT_MULT:
			return "×%s %s" % [Num.fmt(1.0 + grant.value, 2), stat_name]
	return "%s %s" % [Num.fmt_signed(grant.value, 1), stat_name]


## Addition (UI_DESIGN 29.3): [param value] of [param def] as an item line or a preview row shows it: a percent stat as
## a percent ("3%"), a regeneration per 10 turns ("1/10 turns"), anything else as a number (at most two decimals);
## [param with_sign] adds the sign ("+3%").
static func stat_value_text(def: StatDef, value: float, with_sign: bool = false) -> String:
	var id: StringName = def.id if def != null else &""
	if PERCENT_STATS.has(id):
		return (Num.fmt_signed(value * 100.0, 1) if with_sign else Num.fmt(value * 100.0, 1)) + "%"
	var text := Num.fmt_signed(value, 2) if with_sign else Num.fmt(value, 2)
	return text + "/10 turns" if REGEN_STATS.has(id) else text


## Addition: a one-line static summary of [param skill] from its data, for item tooltips (UI_DESIGN 5.6.1): the
## damage of each damage effect ("8 Fire"), healing ("heals 15 HP"), the blast ("in a 3×3 blast"), then for a basic
## attack its crit chance ("6 Slashing · crit 5%"), for any other skill the range of an aimed one and the mana cost
## ("8 Fire in a 3×3 blast · range 6 · 5 MP"), joined with " · ". Live numbers (Attack, Strength, Intellect,
## Dexterity) are the skill tooltip's job.
static func skill_summary(skill: SkillDef) -> String:
	if skill == null:
		return ""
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
			var text := "%s %s" % [Num.fmt(damage.base_damage, 1), element_name]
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
			var healed := "%s HP" % Num.fmt(heal.amount, 1)
			if heal.percent > 0.0:
				healed = "%s%% HP" % Num.fmt(heal.percent, 1)
			parts.append("heals " + healed)
	if not damage_shown and not area.is_empty():
		parts.append(area.strip_edges())
	if skill.is_basic:
		if skill.crit_chance > 0.0:
			parts.append("crit " + Num.fmt_pct(skill.crit_chance, 1))
		return " · ".join(parts)
	if skill.needs_aim():
		var first_step: TargetStep = skill.all_steps()[0]
		parts.append("range %d" % first_step.max_range)
	if skill.mana_cost > 0:
		parts.append("%d MP" % skill.mana_cost)
	return " · ".join(parts)


static func _name_of(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)
