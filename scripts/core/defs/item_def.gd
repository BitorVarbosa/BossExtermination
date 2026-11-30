class_name ItemDef
extends Definition
## An item: rarity, art and an ordered list of ItemFacet capabilities (stackable, equippable, usable, teaches...), so
## new behaviour is a new facet, never an item subclass (items spec §2.7-2.8). Facets are looked up by type and the
## first match wins. The definition is immutable; per-run state lives in ItemStack.

## Cosmetic tier: slot frame and tooltip title colour (RarityPalette).
@export var rarity: Enums.Rarity = Enums.Rarity.COMMON
## Optional type word of the tooltip subtitle and the bag caption ("Sword", "Staff", "Potion"; UI_DESIGN 4.9,
## 5.6.1), so a Long Sword reads "UNCOMMON SWORD · RIGHT HAND"; empty = the UI derives a word from the facets.
@export var type_name: String = ""
## True for money (Gold).
@export var is_currency: bool = false
## Sprite of the item lying on the map; null = [member Definition.icon].
@export var world_texture: Texture2D
## Paperdoll layer drawn while it is equipped (DECISIONS P4); may be null.
@export var doll_texture: Texture2D
## The base price (DECISIONS MK2): what the Market's prices start from; valuables such as the Gemstone sell for it
## (C3, MK9). 0 = not traded.
@export var value: int = 0
## Addition (MK2): what the item is to the Market (the news moves a category's prices); NONE is never traded.
@export var category: Enums.ItemCategory = Enums.ItemCategory.NONE
## Capability facets in authoring order; null entries never match.
@export var facets: Array[ItemFacet] = []

## Addition (DECISIONS SM15), runtime only: the content item a rolled or upgraded item was forged from (ItemForge);
## null on every content definition. Never exported: a content .tres never holds it.
var base_item: ItemDef
## Addition (DECISIONS SM13, SM15), runtime only: the rolled item's properties and smith level; null on content.
var mods: ItemMods


## The first facet whose script is [param script] or inherits from it, or null
## ([code]item.facet(UsableFacet) as UsableFacet[/code]).
func facet(script: Script) -> ItemFacet:
	if script == null:
		return null
	for candidate: ItemFacet in facets:
		if candidate != null and is_instance_of(candidate, script):
			return candidate
	return null


## Items per stack: the StackableFacet's max_stack (at least 1), or 1 without one (all equipment).
func max_stack() -> int:
	var stackable := facet(StackableFacet) as StackableFacet
	if stackable == null:
		return 1
	return maxi(1, stackable.max_stack)


## The item's EquippableFacet, or null when it cannot be equipped.
func equippable() -> EquippableFacet:
	return facet(EquippableFacet) as EquippableFacet


## Proposed: the texture to draw the item on the map with: [member world_texture], else [member Definition.icon].
func world_texture_or_icon() -> Texture2D:
	return world_texture if world_texture != null else icon


## Addition (SM15): the content item behind this one: [member base_item] for a rolled item, else this definition.
func base() -> ItemDef:
	return base_item if base_item != null else self


## Addition (SM8): the smith level, 0 to 5 (0 for a plain item).
func plus() -> int:
	return mods.plus if mods != null else 0


## Addition (milestone 22 step 4, DECISIONS LV16): the quality, 0 (Basic) to 9 (Divine); 0 for a content item.
func quality() -> int:
	return mods.quality if mods != null else 0


## Addition (SM15): true for a rolled or upgraded item (one ItemForge built), false for a content definition.
func is_rolled() -> bool:
	return base_item != null
