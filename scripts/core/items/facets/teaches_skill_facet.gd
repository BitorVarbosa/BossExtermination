class_name TeachesSkillFacet
extends ItemFacet
## A book or tome: reading it learns [member skill] for good (saved with the profile) and consumes the book; reading
## one whose skill is already known is refused, not wasted (items spec §2.13, Q5, Q6; DECISIONS G4). A null skill
## makes the item no book at all (the use falls through to its other facets).

## The skill learned.
@export var skill: SkillDef


## Tooltip line "Read: teaches Heal" (UI_DESIGN 5.6.1; "You already know Heal." is the live refusal of
## ItemUse.classify). Empty without a skill, and when this facet does not drive [param item]'s use (an equippable
## wins, README G8).
func describe(item: ItemDef) -> PackedStringArray:
	var lines := PackedStringArray()
	if skill == null:
		return lines
	if item != null and (item.facet(TeachesSkillFacet) != self or ItemUse.kind_of(item) != Enums.ItemUseKind.LEARN):
		return lines
	lines.append("Read: teaches " + (skill.display_name if not skill.display_name.is_empty() else String(skill.id)))
	return lines
