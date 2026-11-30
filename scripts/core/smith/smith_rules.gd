class_name SmithRules
extends Definition
## The smith's and the item properties' numbers (DECISIONS SM2, SM3, SM8, SM10, SM11, SM20; ARCHITECTURE §26.2),
## data/smith/smith_rules.tres, referenced by GameConfig.smith. A Definition with the fixed id [constant ID], so any
## code that rebuilds an item from its save record finds it through the same id resolver as the item and its
## properties (ItemForge.from_record). Content: shared and never changed at run time.

## The rules' stable id ([code]resolve.call(SmithRules.ID)[/code]).
const ID := &"smith.rules"

## Every property, in roll order (the order of a pick's weights, so the draws depend on it).
@export var properties: Array[PropertyDef] = []
## The properties every item of a rarity gets, Common to Legendary (SM3).
@export var rarity_counts: PackedInt32Array = PackedInt32Array([0, 1, 1, 2, 2])
## The chance of one more property, Common to Legendary (SM3: Common 1 in 4, Rare 1 in 2).
@export var rarity_extra: PackedFloat64Array = PackedFloat64Array([0.25, 0.0, 0.5, 0.0, 0.0])
## The tier of a rarity's properties, Common to Legendary (SM3).
@export var rarity_tiers: PackedInt32Array = PackedInt32Array([1, 2, 3, 4, 5])
## The value a property adds per tier, in percent of the base value (SM11).
@export var tier_value_percent: int = 15
## The value a smith level adds, in percent of the base value (SM11).
@export var level_value_percent: int = 10
## The highest smith level (SM8).
@export var max_level: int = 5
## The gold of each level, +1 to +5, in percent of the base value (SM8).
@export var level_gold_percent: PackedInt32Array = PackedInt32Array([20, 40, 60, 80, 100])
## The least gold a level costs, times the level (SM8: 5).
@export var level_gold_min: int = 5
## The chance each level works, +1 to +5 (SM8).
@export var level_chance: PackedFloat64Array = PackedFloat64Array([1.0, 1.0, 1.0, 0.7, 0.5])
## The stat a weapon's level raises (Attack).
@export var weapon_stat: StatDef
## A weapon's bonus per level (SM8: +1 Attack).
@export var weapon_per_level: float = 1.0
## The stat an armour piece's level raises (Max Health).
@export var armour_stat: StatDef
## An armour piece's bonus per level (SM8: +2 Max Health).
@export var armour_per_level: float = 2.0
## Salvage's scrap by rarity, Common to Legendary (SM10).
@export var salvage: PackedInt32Array = PackedInt32Array([1, 2, 3, 5, 8])
## Addition (milestone 22 step 4, DECISIONS LV19; ARCHITECTURE §41.3, **changed**): a smith level's bonus in percent
## of the item's base stat at its quality (its Attack on a weapon, its Max Health on armour: ItemForge.main_of), +4 %
## a level (+20 % at +5). 0 keeps SM8's flat [member weapon_per_level] and [member armour_per_level] (a test's small rules).
@export var level_percent: float = 0.0
## Addition (LV16 to LV19): the gear's numbers (GameConfig.gear's resource), so ItemForge, handed these rules, scales an
## item by its quality, rarity and grades; null = no qualities (every number as before).
@export var gear: GearRules


## The property whose id is [param property_id], or null.
func property(property_id: StringName) -> PropertyDef:
	for def: PropertyDef in properties:
		if def != null and def.id == property_id:
			return def
	return null


## True for gear (SM2): an item with an EquippableFacet whose category is weapon, armour or jewellery. Only gear rolls
## properties and can be salvaged.
static func is_gear(def: ItemDef) -> bool:
	if def == null or def.equippable() == null:
		return false
	return def.category == Enums.ItemCategory.WEAPON or def.category == Enums.ItemCategory.ARMOUR \
			or def.category == Enums.ItemCategory.JEWELLERY


## True for gear the smith upgrades (SM8): a weapon or an armour piece (shields are armour), never jewellery.
static func upgradable(def: ItemDef) -> bool:
	return is_gear(def) and def.category != Enums.ItemCategory.JEWELLERY


## The properties [param def] may roll, in roll order: every one allowed on its category and its rarity (DECISIONS
## CU24: a property's least rarity at most the item's), or only the prefixes or the suffixes ([param affix] a
## PropertyDef.Affix; -1 = both). Empty for an item that is not gear.
func allowed(def: ItemDef, affix: int = -1) -> Array[PropertyDef]:
	var out: Array[PropertyDef] = []
	if not is_gear(def):
		return out
	for prop: PropertyDef in properties:
		if prop == null or not prop.allows(def) or not prop.allows_rarity(int(def.rarity)):
			continue
		if affix >= 0 and int(prop.affix) != affix:
			continue
		out.append(prop)
	return out


## The sure properties of [param rarity] (an Enums.Rarity value).
func count_for(rarity: int) -> int:
	return maxi(0, _at_int(rarity_counts, rarity, 0))


## The chance of one more property for [param rarity].
func extra_for(rarity: int) -> float:
	if rarity < 0 or rarity >= rarity_extra.size():
		return 0.0
	return rarity_extra[rarity]


## The tier of [param rarity]'s properties (1..5).
func tier_for(rarity: int) -> int:
	return clampi(_at_int(rarity_tiers, rarity, 1), 1, PropertyDef.TIERS)


## The gold the smith asks to take [param def] to [param level] (SM8): ceil(base value × the level's percent / 100),
## at least [member level_gold_min] × the level; 0 for a level out of 1..max_level.
func gold_for(def: ItemDef, level: int) -> int:
	if def == null or level < 1 or level > max_level:
		return 0
	var percent := _at_int(level_gold_percent, level - 1, 100)
	# Milestone 22 step 4 (DECISIONS LV30): the base value at the item's quality.
	var base_value := maxi(0, int(round(float(def.base().value) * ItemQuality.value_factor(def.quality(), gear))))
	@warning_ignore("integer_division")
	var gold := (base_value * percent + 99) / 100
	return maxi(gold, level_gold_min * level)


## The chance a try at [param level] works (SM8); 0 out of range.
func chance_for(level: int) -> float:
	if level < 1 or level > max_level or level - 1 >= level_chance.size():
		return 0.0
	return clampf(level_chance[level - 1], 0.0, 1.0)


## The scrap salvaging [param def] gives (SM10): its rarity's, plus one per property, plus its level; 0 for an item
## that is not gear.
func salvage_for(def: ItemDef) -> int:
	if not is_gear(def):
		return 0
	var scrap := _at_int(salvage, int(def.rarity), 1)
	if def.mods != null:
		scrap += def.mods.properties.size() + def.mods.unknown.size() + def.mods.plus
	return scrap


## The stat and per-level bonus of [param def]'s smith levels: [code][StatDef, float][/code], or [code][null, 0][/code]
## for an item the smith does not upgrade.
func level_bonus(def: ItemDef) -> Array:
	if not upgradable(def):
		return [null, 0.0]
	if def.category == Enums.ItemCategory.WEAPON:
		return [weapon_stat, weapon_per_level]
	return [armour_stat, armour_per_level]


static func _at_int(list: PackedInt32Array, index: int, fallback: int) -> int:
	if index < 0 or index >= list.size():
		return fallback
	return list[index]
