class_name TipStyle
extends RefCounted
## The colour and the icon of a line by what it does (DECISIONS UL3; UI_DESIGN 40.3): the user asked for item and skill
## descriptions "color coded for us to read what it does faster, for example: fire resistance needs to be written in
## red". A line about a stat takes that stat's colour and icon (UiPalette.STATS, StatIcons.STATS), a line about an
## element (a resistance, a brand, a skill's damage) that element's text colour and icon, a passive the colour and
## icon of what it touches. Each style is [code]{"color": Color, "icon": String}[/code] (icon "" for none). A falling
## stat keeps the danger colour (UI_DESIGN 5.5): the caller decides that. Never instantiated.


## The style of a line about [param stat] ([param fallback] without a colour of its own).
static func of_stat(stat: StatDef, fallback: Color = UiPalette.TIP_STAT) -> Dictionary:
	if stat == null:
		return {"color": fallback, "icon": ""}
	return {"color": UiPalette.stat(stat.id, fallback), "icon": StatIcons.of_stat(stat.id)}


## The style of a line about [param element] (null: every element, a resistance to all).
static func of_element(element: ElementDef, fallback: Color = UiPalette.TIP_PASSIVE) -> Dictionary:
	if element == null:
		return {"color": UiPalette.RESIST_ALL, "icon": StatIcons.RESIST_ALL}
	return {"color": UiPalette.element_text(element.id, fallback), "icon": StatIcons.of_element(element.id)}


## The style of a line about [param passive]: a resistance or a brand by its element, a regeneration, Vampiric, Thorns,
## a guard or a ward by what it restores or protects, a damage factor by Attack, a condition on hit by its colour;
## anything else in tip_passive without an icon.
static func of_passive(passive: PassiveDef) -> Dictionary:
	var plain := {"color": UiPalette.TIP_PASSIVE, "icon": ""}
	if passive == null:
		return plain
	if passive is ResistPassive:
		return of_element((passive as ResistPassive).element)
	if passive is BrandPassive:
		return of_element((passive as BrandPassive).element)
	if passive is RegenPassive:
		return {"color": UiPalette.stat(&"stat.hp_regen"), "icon": StatIcons.of_stat(&"stat.hp_regen")}
	if passive is VampiricPassive:
		return {"color": UiPalette.stat(&"stat.maxhp"), "icon": StatIcons.of_stat(&"stat.maxhp")}
	if passive is ThornsPassive or passive is GuardPassive:
		return {"color": UiPalette.stat(&"stat.armour"), "icon": StatIcons.of_stat(&"stat.armour")}
	if passive is GoldWardPassive:
		return {"color": UiPalette.GOLD, "icon": StatIcons.GOLD}
	if passive is DamageFactorPassive or passive is FrenzyPassive:
		return {"color": UiPalette.stat(&"stat.attack"), "icon": StatIcons.of_stat(&"stat.attack")}
	if passive is OnHitConditionPassive:
		var condition := (passive as OnHitConditionPassive).condition
		if condition != null:
			return {"color": condition.color, "icon": ""}
	return plain


## The style of an item property's line ([param prop]): its stat's, or its passive's ([method of_passive]).
static func of_property(prop: PropertyDef) -> Dictionary:
	if prop == null:
		return {"color": UiPalette.TIP_STAT, "icon": ""}
	if prop.effect == PropertyDef.Effect.STAT:
		return of_stat(prop.stat)
	return of_passive(prop.passive)


## The style of a line about [param skill]'s damage: its first damage effect's element; a heal's Max Health; else
## [param fallback] without an icon.
static func of_skill(skill: SkillDef, fallback: Color = UiPalette.TIP_SKILL) -> Dictionary:
	if skill == null:
		return {"color": fallback, "icon": ""}
	for effect: SkillEffect in skill.effects:
		var damage := effect as DealDamageEffect
		if damage != null and damage.element != null:
			return of_element(damage.element, fallback)
		if effect is HealEffect:
			return {"color": UiPalette.HEAL, "icon": StatIcons.of_stat(&"stat.maxhp")}
	return {"color": fallback, "icon": ""}
