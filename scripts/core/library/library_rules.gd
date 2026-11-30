class_name LibraryRules
extends Definition
## The Library's numbers and lists (DECISIONS BC3, BC4, BC6 to BC8, BC13; ARCHITECTURE §27.2),
## data/library/library_rules.tres, referenced by GameConfig.library: the bestiary's enemies in book order, the chests
## whose loot pools make the items book, the steps of a bestiary page, the mastered bonus and the codex's rewards.
## Content: shared and never changed at run time; the books themselves live in the save (Codex).

## The rules' stable id.
const ID := &"library.rules"
## The three books' ids (the save's maps and the chapter ids' prefixes).
const BOOK_BEASTS := &"beasts"
const BOOK_ITEMS := &"items"
const BOOK_PROPS := &"props"
## The whole items book's and the whole properties book's chapter ids.
const ITEMS_BOOK_CHAPTER := "items.book"
const PROPS_BOOK_CHAPTER := "props.book"
## The two property chapters' ids.
const PREFIX_CHAPTER := "props.prefix"
const SUFFIX_CHAPTER := "props.suffix"
## Addition (DECISIONS CU18, X8): the items book's Legendary chapter, after Valuables.
const LEGENDARY_CHAPTER := "items.legendary"

## The bestiary's enemies, in book order (BC13: by XP reward, then by name).
@export var beasts: Array[EntityTemplate] = []
## The chests whose loot pools make the items book (BC6: the loose and shrine chest, the hoard).
@export var loot_sources: Array[EntityTemplate] = []
## The kills that open a page, learn its stats and master it (BC3: 1, 3, 10).
@export var steps: PackedInt32Array = PackedInt32Array([1, 3, 10])
## The damage factor against a mastered enemy (BC4: 1.1, 10 % more).
@export var mastery_factor: float = 1.1
## The gold an items chapter pays per page (BC8).
@export var gold_per_item_page: int = 15
## The gold the whole items book pays on top of its chapters (BC8).
@export var item_book_gold: int = 150
## The scrap a properties chapter pays per page (BC8).
@export var scrap_per_prop_page: int = 2
## The scrap the whole properties book pays on top of its chapters (BC8).
@export var prop_book_scrap: int = 10
## Addition (DECISIONS CU18, CU28; ARCHITECTURE §35.3): each chapter's page count at milestone 8 (schema version 8),
## what a claim saved before version 9 paid: a claim without "pages" reads its chapter's count here (Codex.paid_pages).
@export var claimed_pages_v8: Dictionary = {
	"items.weapon": 11, "items.armour": 11, "items.jewellery": 5, "items.arcana": 3, "items.supply": 5,
	"items.valuable": 1, "props.prefix": 5, "props.suffix": 4,
}
## Addition (DECISIONS CU18, X8; ARCHITECTURE §35.3): the Legendary items get a chapter of their own after Valuables
## (its label "Legendary", 15 gold a page like the others) instead of their Market category's; false = by category.
@export var legendary_chapter: bool = true


## The bestiary's enemy whose id is [param beast_id], or null.
func beast(beast_id: StringName) -> EntityTemplate:
	for template: EntityTemplate in beasts:
		if template != null and template.id == beast_id:
			return template
	return null


## Addition (DECISIONS CU33, CU67): the bestiary's pages in reading order, XP then name (BC13), whatever order
## [member beasts] was appended in (the content update appends in its table's order, CU17).
func bestiary() -> Array[EntityTemplate]:
	var out: Array[EntityTemplate] = []
	for template: EntityTemplate in beasts:
		if template != null:
			out.append(template)
	out.sort_custom(_beast_before)
	return out


## The step a page has reached with [param kills] (0: not met; 1: open; 2: stats known; 3: mastered).
func step_for(kills: int) -> int:
	var reached := 0
	for i: int in steps.size():
		if kills >= steps[i]:
			reached = i + 1
	return reached


## The kills a page needs to reach [param step] (1 to 3), or 0 for an unknown step.
func kills_for(step: int) -> int:
	return steps[step - 1] if step >= 1 and step <= steps.size() else 0


## The kills that master a page (the last step).
func mastery_kills() -> int:
	return steps[steps.size() - 1] if not steps.is_empty() else 0


## The items book's pages (BC6): the base items of [member loot_sources]' pools, each once, in chapter order (the
## Market's category, then rarity, value and name). Gold and uncategorized items have no page.
func item_pages() -> Array[ItemDef]:
	var pages: Array[ItemDef] = []
	var seen := {}
	for source: EntityTemplate in loot_sources:
		if source == null:
			continue
		for item: ItemDef in source.loot_pool:
			if item == null or item.category == Enums.ItemCategory.NONE or seen.has(item.id):
				continue
			seen[item.id] = true
			pages.append(item)
	var legendary_last := legendary_chapter
	pages.sort_custom(func(a: ItemDef, b: ItemDef) -> bool:
		if legendary_last and _legendary(a) != _legendary(b):
			return _legendary(b)
		return _item_before(a, b))
	return pages


## The items book's chapters (BC6, BC8): one per Market category with pages, in the category order:
## [code]{id: "items.<category key>", label, category, pages: Array[ItemDef], gold}[/code]. Addition (DECISIONS
## CU18, X8): with [member legendary_chapter], the Legendary items leave their categories for a last chapter,
## [constant LEGENDARY_CHAPTER] ("Legendary", category NONE, [code]legendary: true[/code]).
func item_chapters() -> Array[Dictionary]:
	var chapters: Array[Dictionary] = []
	var pages := item_pages()
	for category: int in range(Enums.ItemCategory.WEAPON, Enums.ItemCategory.VALUABLE + 1):
		var members: Array[ItemDef] = []
		for item: ItemDef in pages:
			if item.category == category and not (legendary_chapter and _legendary(item)):
				members.append(item)
		if members.is_empty():
			continue
		chapters.append({"id": "items.%s" % Enums.category_key(category), "label": Enums.category_name(category),
			"category": category, "pages": members, "gold": members.size() * gold_per_item_page})
	if legendary_chapter:
		var legends: Array[ItemDef] = []
		for item: ItemDef in pages:
			if _legendary(item):
				legends.append(item)
		if not legends.is_empty():
			chapters.append({"id": LEGENDARY_CHAPTER, "label": Enums.rarity_name(Enums.Rarity.LEGENDARY),
				"category": Enums.ItemCategory.NONE, "pages": legends, "gold": legends.size() * gold_per_item_page,
				"legendary": true})
	return chapters


## The properties book's chapters (BC7, BC8): Prefixes and Suffixes of [param smith]'s properties, in its order:
## [code]{id, label, pages: Array[PropertyDef], scrap}[/code]. Empty without the smith's rules.
func prop_chapters(smith: SmithRules) -> Array[Dictionary]:
	var chapters: Array[Dictionary] = []
	if smith == null:
		return chapters
	for affix: int in [PropertyDef.Affix.PREFIX, PropertyDef.Affix.SUFFIX]:
		var members: Array[PropertyDef] = []
		for prop: PropertyDef in smith.properties:
			if prop != null and prop.affix == affix:
				members.append(prop)
		if members.is_empty():
			continue
		var prefix := affix == PropertyDef.Affix.PREFIX
		chapters.append({"id": PREFIX_CHAPTER if prefix else SUFFIX_CHAPTER, "label": "Prefixes" if prefix
			else "Suffixes", "pages": members, "scrap": members.size() * scrap_per_prop_page})
	return chapters


static func _beast_before(a: EntityTemplate, b: EntityTemplate) -> bool:
	if a.xp_reward != b.xp_reward:
		return a.xp_reward < b.xp_reward
	if a.display_name != b.display_name:
		return a.display_name < b.display_name
	return String(a.id) < String(b.id)


static func _legendary(item: ItemDef) -> bool:
	return item.rarity == Enums.Rarity.LEGENDARY


static func _item_before(a: ItemDef, b: ItemDef) -> bool:
	if a.category != b.category:
		return a.category < b.category
	if a.rarity != b.rarity:
		return a.rarity < b.rarity
	if a.value != b.value:
		return a.value < b.value
	return a.display_name < b.display_name
