class_name PetRules
extends Definition
## The numbers and lists of pets (DECISIONS PE3 to PE9, PE17; ARCHITECTURE §31.2), data/pets/pets_rules.tres,
## referenced by GameConfig.pets: the kinds that can be tamed, how many pets the hero keeps, the share of a member's XP
## a pet gains and its level cap, the foods that tame and feed a pet, and the names a tamed pet takes. Content: shared
## and never changed at run time; a pet's own state lives in its PetRecord.

## The rules' stable id.
const ID := &"pets.rules"
## Addition (DECISIONS CU66): the most kinds [method tameable_text] names one by one.
const LISTED_KINDS := 3

## The kinds of pets, in display order (PE3).
@export var species: Array[PetSpeciesDef] = []
## The pets the hero keeps at most (PE7).
@export var keep: int = 3
## The percent of a member's XP gain a pet gains (PE9).
@export var xp_percent: int = 50
## The highest level a pet reaches (PE9).
@export var max_level: int = 10
## The items that tame an animal and make a pet's meal (PE4, PE8), in preference order.
@export var foods: Array[ItemDef] = []
## The names a tamed pet takes (PE17), in table order.
@export var names: PackedStringArray = PackedStringArray()
## Addition (DECISIONS AT5, AT11): the Mana Regen every pet gets at build (per 10 turns; its form shares an enemy's
## block, which lists none), so a pet keeps regaining mana at the old pace of 1 every 4 turns (G9).
@export var mana_regen: float = 2.5


## The kind whose id is [param species_id], or null.
func species_def(species_id: StringName) -> PetSpeciesDef:
	for kind: PetSpeciesDef in species:
		if kind != null and kind.id == species_id:
			return kind
	return null


## The kind tamed from the enemy template whose id is [param template_id], or null (PE2).
func species_for(template_id: StringName) -> PetSpeciesDef:
	if template_id.is_empty():
		return null
	for kind: PetSpeciesDef in species:
		if kind != null and kind.tamed_from != null and kind.tamed_from.id == template_id:
			return kind
	return null


## True when the item whose id is [param item_id] is a food (PE4, PE8).
func is_food(item_id: StringName) -> bool:
	if item_id.is_empty():
		return false
	for food: ItemDef in foods:
		if food != null and food.id == item_id:
			return true
	return false


## The first food's display name ("Stale Bread"), for the reasons and the lines; "food" without one.
func food_name() -> String:
	for food: ItemDef in foods:
		if food != null and not food.display_name.is_empty():
			return food.display_name
	return "food"


## The tameable kinds' names joined for a sentence: "a Giant Rat, a Giant Bat or an Adder"; past [constant LISTED_KINDS]
## kinds, the first two and how many more.
func tameable_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for kind: PetSpeciesDef in species:
		if kind != null and kind.tamed_from != null:
			parts.append(article(kind.tamed_from.display_name))
	if parts.is_empty():
		return "an animal"
	if parts.size() == 1:
		return parts[0]
	# DECISIONS CU66: past three kinds, the first two and a count ("a Giant Rat, a Giant Bat or 10 other animals").
	if parts.size() > LISTED_KINDS:
		return "%s, %s or %d other animals" % [parts[0], parts[1], parts.size() - 2]
	var head := parts.slice(0, parts.size() - 1)
	return "%s or %s" % [", ".join(head), parts[parts.size() - 1]]


## [param noun] with "a" or "an" before it ("an Adder").
static func article(noun: String) -> String:
	if noun.is_empty():
		return noun
	return ("an " if "AEIOUaeiou".contains(noun.left(1)) else "a ") + noun
