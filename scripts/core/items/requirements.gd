class_name Requirements
extends RefCounted
## What wearing an item needs, and the refusals (DECISIONS LV17, LV19, LV28; ARCHITECTURE §41.4, M8): the quality's
## level and its attribute (ItemQuality.requirement), read against the wearer's **base** attributes: its level, points,
## class and race, never its gear or conditions, so an item can't unlock itself. The same rules hold in a run (the
## entity's base values) and between runs (the profile's; BE phase A3 removed the guild member records'). An item the
## wearer can't meet can be carried, stashed and sold, never equipped: every place that equips asks
## [method of_entity] or [method reason] first and changes nothing on a refusal. Static and pure.
##
## As built (step 4): a worn item whose requirement its wearer stops meeting (a migrated Basic Legendary on a hero with
## Strength 12, a respec) stays worn and keeps working; taken off, it can't be put back on until the need is met
## (the tooltip draws the unmet line). Nothing is ever unequipped by a rule.

## The attributes' names in a refusal ("Requires Strength 20."), by Enums.Scaling.
const NAMES := {Enums.Scaling.STRENGTH: "Strength", Enums.Scaling.DEXTERITY: "Dexterity",
	Enums.Scaling.INTELLECT: "Intellect", Enums.Scaling.WILLPOWER: "Willpower"}
## The level refusal (UI_DESIGN 34.1).
const LEVEL_REASON := "Requires level %d."
## The attribute refusal.
const ATTRIBUTE_REASON := "Requires %s %d."


## "" when a wearer of level [param level] with base attributes [param attributes] ([code]{Enums.Scaling: float}[/code])
## may wear [param def], else the first unmet need: "Requires level 20." before "Requires Strength 27.". "" without
## [param gear] or for an item that is not worn.
static func reason(attributes: Dictionary, level: int, def: ItemDef, gear: GearRules) -> String:
	# BE phase B2 (GDD §6.9, §9.2): a BE item needs the level only, max(1, item level − 2).
	if ItemLevel.is_leveled(def):
		return ItemLevel.reason(def, level)
	if gear == null or def == null or def.equippable() == null:
		return ""
	var need := ItemQuality.requirement(def, gear)
	if level < int(need["level"]):
		return LEVEL_REASON % int(need["level"])
	var attribute := int(need["attribute"])
	if attribute != Enums.Scaling.NONE and float(attributes.get(attribute, 0.0)) + 0.0001 < float(need["amount"]):
		return ATTRIBUTE_REASON % [NAMES.get(attribute, "?"), int(need["amount"])]
	return ""


## [method reason] for [param wearer] (its level and its base attributes, [method entity_attributes]); "" for a wearer
## without stats or a config without gear rules.
static func of_entity(wearer: Entity, def: ItemDef) -> String:
	if wearer != null and ItemLevel.is_leveled(def):
		return ItemLevel.reason(def, maxi(1, wearer.level))
	if wearer == null or wearer.stats == null or wearer.stats.game == null:
		return ""
	var gear := wearer.stats.game.gear
	if gear == null:
		return ""
	return reason(entity_attributes(wearer), maxi(1, wearer.level), def, gear)


## The tooltip's requirement lines of [param def] (UI_DESIGN 34.7): [code]{"text": "Requires level 20", "met": bool,
## "have": int}[/code] for the level (left out for a Basic item) and for the attribute (left out when it needs none);
## [code]met[/code] is true and [code]have[/code] -1 when [param attributes] is empty (nobody to measure).
static func lines(def: ItemDef, attributes: Dictionary, level: int, gear: GearRules) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	# BE phase B2 (GDD §6.9): a BE item shows its level need only from item level 4 on (max(1, IL − 2) > 1).
	if ItemLevel.is_leveled(def):
		var level_need := ItemLevel.requirement(ItemLevel.of(def))
		var anybody := attributes.is_empty() and level <= 0
		if level_need > 1:
			out.append({"text": "Requires level %d" % level_need, "met": anybody or level >= level_need,
				"have": -1 if anybody else level})
		return out
	if gear == null or def == null or def.equippable() == null:
		return out
	var need := ItemQuality.requirement(def, gear)
	var nobody := attributes.is_empty() and level <= 0
	if int(need["level"]) > 1:
		out.append({"text": "Requires level %d" % int(need["level"]), "met": nobody or level >= int(need["level"]),
			"have": -1 if nobody else level})
	var attribute := int(need["attribute"])
	if attribute != Enums.Scaling.NONE:
		var have := int(floor(float(attributes.get(attribute, 0.0)) + 0.0001))
		out.append({"text": "Requires %s %d" % [NAMES.get(attribute, "?"), int(need["amount"])],
			"met": nobody or have >= int(need["amount"]), "have": -1 if nobody else have})
	return out


## The base attributes of [param e] ([code]{Enums.Scaling: float}[/code]): each attribute stat's base value (its
## block, race, class and points; gear and conditions are modifiers, never base). Empty without stats.
static func entity_attributes(e: Entity) -> Dictionary:
	var out := {}
	if e == null or e.stats == null or e.stats.game == null:
		return out
	for attribute: int in NAMES:
		var def := CombatFormulas.attribute_stat(e.stats.game, attribute)
		var stat := e.stats.stat(def) if def != null and e.stats.has_stat(def) else null
		out[attribute] = stat.base_value if stat != null else 0.0
	return out


## The hero's base attributes between runs (PlayerBuilder's: the loadout's block, the race, the class and the points
## of [param profile]).
static func hero_attributes(profile: PlayerProfile, game: GameConfig) -> Dictionary:
	var out := {}
	if profile == null or game == null or game.loadout == null:
		return out
	var block := game.loadout.base_stats
	if block == null and game.loadout.player_template != null:
		block = game.loadout.player_template.stat_block
	var stats := StatsComponent.new()
	if block != null:
		stats.build_from(block, game)
	HeroRules.add_race(stats, PlayerBuilder.race_of(game, profile))
	HeroRules.add_class(stats, PlayerBuilder.class_of(game, profile), profile.level, game)
	var points := {Enums.Scaling.STRENGTH: profile.strength, Enums.Scaling.DEXTERITY: profile.dexterity,
		Enums.Scaling.INTELLECT: profile.intellect, Enums.Scaling.WILLPOWER: profile.willpower}
	for attribute: int in NAMES:
		var def := CombatFormulas.attribute_stat(game, attribute)
		var base := stats.stat(def).base_value if def != null and stats.has_stat(def) else 0.0
		out[attribute] = base + float(points[attribute])
	stats.dispose()
	return out
