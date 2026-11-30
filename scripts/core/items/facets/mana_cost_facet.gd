class_name ManaCostFacet
extends ItemFacet
## The mana an item use costs (wands): the only mana an item cast pays, checked by UseItemAction before the cast
## (DECISIONS G11, fixing README F1). Without this facet an item cast is free. It applies to casts only: on an item
## whose use is not a cast it costs nothing.

## Mana spent per use (0 = free).
@export_range(0, 100, 1, "or_greater") var cost: int = 0


## No line of its own for an item: the cost belongs to the cast's use line ("Apply: casts Fireball · 5 MP · no
## cooldown", UsableFacet), and an item whose use is not a cast never pays it. Described alone (a null
## [param item]): "Costs 5 MP per use", or nothing when free.
func describe(item: ItemDef) -> PackedStringArray:
	var lines := PackedStringArray()
	if cost <= 0 or item != null:
		return lines
	lines.append("Costs %d MP per use" % cost)
	return lines
