class_name RespecFacet
extends ItemFacet
## Marker of a respec potion: using it refunds every allocated attribute point and consumes the potion; with nothing
## to refund the use is refused, so the potion is never wasted (items spec §2.15, Q4, Q7; DECISIONS G4).


## Tooltip line "Drink: refunds every allocated attribute point" (the live count, or "Nothing to refund.", comes from
## ItemUse.classify and SkillPoints.refundable). Empty when this facet does not drive [param item]'s use (an
## equippable or a book wins, README G8).
func describe(item: ItemDef) -> PackedStringArray:
	if item != null and (item.facet(RespecFacet) != self or ItemUse.kind_of(item) != Enums.ItemUseKind.RESPEC):
		return PackedStringArray()
	return PackedStringArray(["Drink: refunds every allocated attribute point"])
