class_name SkillCircles
extends RefCounted
## What a skill's circle asks of whoever learns it from a book or a manual, or casts it from a wand (milestone 22 step
## 5, DECISIONS LV21, LV23; ARCHITECTURE §41.4, M7): circle 1 to 4 needs GameRules.circle_requirements' amount (8, 15,
## 25, 40) of its attribute (SkillDef.requirement_attribute: Intellect, Willpower for Holy and healing spells, Strength
## or Dexterity for a technique), read from the **base** attributes as an item's requirement is (Requirements: level,
## points, class and race; never gear or conditions). The refusal reads "Requires Intellect 15." (Requirements'
## wording). A class's starting skills are known whatever its attributes, so they never show or ask a requirement.
## A scroll needs none (it casts at its reader's Intellect), and a skill already known is never refused: only learning
## and a wand's cast ask. Static and pure.


## [code]{"attribute": Enums.Scaling, "amount": int}[/code]: what [param skill]'s circle needs under [param rules];
## the attribute NONE and the amount 0 when it needs nothing (no circle, no requirements in the rules).
static func need(skill: SkillDef, rules: GameRules) -> Dictionary:
	var out := {"attribute": Enums.Scaling.NONE, "amount": 0}
	if skill == null or rules == null or skill.circle <= 0:
		return out
	var amount := rules.circle_need(skill.circle)
	var attribute := skill.requirement_attribute()
	if amount <= 0 or attribute == Enums.Scaling.NONE:
		return out
	out["attribute"] = attribute
	out["amount"] = amount
	return out


## "" when base attributes [param attributes] ([code]{Enums.Scaling: float}[/code], Requirements.entity_attributes)
## meet [param skill]'s circle under [param rules], else "Requires Intellect 15.".
static func reason(attributes: Dictionary, skill: SkillDef, rules: GameRules) -> String:
	var wanted := need(skill, rules)
	var attribute := int(wanted["attribute"])
	if attribute == Enums.Scaling.NONE:
		return ""
	if float(attributes.get(attribute, 0.0)) + 0.0001 < float(wanted["amount"]):
		return Requirements.ATTRIBUTE_REASON % [Requirements.NAMES.get(attribute, "?"), int(wanted["amount"])]
	return ""


## [method reason] for [param e] (its base attributes); "" for an entity without stats or rules.
static func of_entity(e: Entity, skill: SkillDef) -> String:
	var rules := rules_of(e)
	if rules == null:
		return ""
	return reason(Requirements.entity_attributes(e), skill, rules)


## The refusal of [param actor] learning [param skill] from a book or a manual in [param run]: "" for one of the hero's
## class's starting skills (LV21: known whatever its attributes), else [method of_entity].
static func learn_reason(run: RunSession, actor: Entity, skill: SkillDef) -> String:
	if is_starting(run, actor, skill):
		return ""
	return of_entity(actor, skill)


## True when [param skill] is one of the starting skills of the class of [param run]'s hero, and [param actor] is the
## hero: the class's kit skills (HeroRules.kit_skills) and, as built, the skills its own starting books teach
## (HeroRules.kit_items: the Adventurer's Book of Heal), which are its starting spells too.
static func is_starting(run: RunSession, actor: Entity, skill: SkillDef) -> bool:
	if run == null or skill == null or run.game == null or (actor != null and actor != run.player):
		return false
	var hero_class := PlayerBuilder.class_of(run.game, run.profile)
	if HeroRules.kit_skills(run.game, hero_class).has(skill):
		return true
	for item: ItemDef in HeroRules.kit_items(run.game, hero_class):
		var teaches := item.facet(TeachesSkillFacet) as TeachesSkillFacet if item != null else null
		if teaches != null and teaches.skill == skill:
			return true
	return false


## The tooltip's requirement line of [param skill] (UI_DESIGN 34.8): [code]{"text": "Requires Intellect 15", "met":
## bool, "have": int}[/code], or [code]{}[/code] when it needs nothing; [code]met[/code] is true and [code]have[/code]
## -1 when [param attributes] is empty (nobody to measure).
static func line(skill: SkillDef, attributes: Dictionary, rules: GameRules) -> Dictionary:
	var wanted := need(skill, rules)
	var attribute := int(wanted["attribute"])
	if attribute == Enums.Scaling.NONE:
		return {}
	var nobody := attributes.is_empty()
	var have := int(floor(float(attributes.get(attribute, 0.0)) + 0.0001))
	return {"text": "Requires %s %d" % [Requirements.NAMES.get(attribute, "?"), int(wanted["amount"])],
		"met": nobody or have >= int(wanted["amount"]), "have": -1 if nobody else have}


## The circle's word for the tooltip and the Skills tab: "Circle 2 spell", "Circle 1 technique"; "" without a circle.
static func kind_text(skill: SkillDef) -> String:
	if skill == null or skill.circle <= 0:
		return ""
	return "Circle %d %s" % [skill.circle, "technique" if skill.technique else "spell"]


## The GameRules of [param e]'s config (null without stats, config or rules).
static func rules_of(e: Entity) -> GameRules:
	if e == null or e.stats == null or e.stats.game == null:
		return null
	return e.stats.game.rules
