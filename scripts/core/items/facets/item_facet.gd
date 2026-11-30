class_name ItemFacet
extends Resource
## One capability of an [ItemDef] (stacks, equips, casts, costs mana, teaches a skill, respecs). Items gain behaviour
## by composing facets, never by subclassing the item (items spec §2.8); [method ItemDef.facet] finds the first facet
## of a type. Facets are content: shared, stateless and never mutated at runtime.


## The tooltip lines this facet contributes for the item that holds it, in display order (UI_DESIGN 5.6.1: one line
## per facet, in facet order, plus indented detail lines). Plain text: the tooltip builders colour them. Live parts
## (what the player would gain now, a refusal) come from ItemUse.classify, not from here. Base: none.
func describe(_item: ItemDef) -> PackedStringArray:
	return PackedStringArray()
