class_name UsableFacet
extends ItemFacet
## Makes an item usable from the bag (potions, scrolls, wands, food): using it casts [member use_skill] through the
## normal cast pipeline, paying the item's cost instead of the skill's and neither needing nor starting the skill's
## cooldown (DECISIONS G11; items spec §2.11). One copy is consumed from the stack that was used (G25).

## Skill cast on use; null makes the item unusable.
@export var use_skill: SkillDef
## True: one copy is removed after the cast (potions, scrolls); false: reusable (wands).
@export var consume_on_use: bool = true


## Tooltip line (UI_DESIGN 5.6.1): a pure self heal reads "Drink: heals 15 HP" or "Eat: heals 5 HP" (plus " · 5 MP"
## when the item costs mana); any other cast "Read: casts Fireball · uses up the scroll · no mana · no cooldown" or
## "Apply: casts Fireball · 5 MP · no cooldown". Every line shows the item's own cost, never the skill's (DECISIONS
## G11). The verb is ItemUse.verb of [param item]. Empty without a skill, and when this facet does not drive
## [param item]'s use (an equippable, a book or a respec potion wins: README G8).
func describe(item: ItemDef) -> PackedStringArray:
	var lines := PackedStringArray()
	if use_skill == null:
		return lines
	if item != null and (item.facet(UsableFacet) != self or not ItemUse.is_cast_kind(ItemUse.kind_of(item))):
		return lines
	var verb := ItemUse.verb(item) if item != null else "Use"
	var cost := ItemUse.mana_cost_of(item) if item != null else 0
	if ItemUse.is_pure_self_heal(use_skill):
		var heal_line := "%s: heals %s" % [verb, ItemUse.heal_text(use_skill)]
		if cost > 0:
			heal_line += " · %d MP" % cost
		lines.append(heal_line)
		return lines
	var parts := PackedStringArray(["casts " + _skill_name()])
	if consume_on_use:
		# A thrown stack names its own type ("uses up the tomahawk", DECISIONS CU59).
		var noun := item.type_name.to_lower() if verb == "Throw" and item != null else _noun_for(verb)
		parts.append("uses up the " + noun)
	parts.append("%d MP" % cost if cost > 0 else "no mana")
	parts.append("no cooldown")
	lines.append("%s: %s" % [verb, " · ".join(parts)])
	return lines


func _skill_name() -> String:
	return use_skill.display_name if not use_skill.display_name.is_empty() else String(use_skill.id)


static func _noun_for(verb: String) -> String:
	match verb:
		"Read":
			return "scroll"
		"Drink":
			return "potion"
		"Eat":
			return "food"
	return "item"
