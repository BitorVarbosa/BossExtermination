class_name AffixRules
extends Definition
## BE's item-roll rules (GDD §9.4-9.6, §9.12; the smith's affix data moved out of the smith, GDD §18.4): the affixes and
## how many a rarity rolls at which tier, the strike affixes the Magic Staff never rolls, the gear bases a roll picks
## from, the rarity weight sets of the loot sources, the base values and the value's growth by item level.
## data/affixes/affix_rules.tres, id [constant ID]; ItemRolls reads it (the chests' LootPlacer, the drops, the traders
## and the quest rewards). Content: shared, never changed at run time. Built by the content tables (tables_be_items.gd)
## from tools/content/tables/be_affixes.tsv and be_gear.tsv.

## The rules' stable id.
const ID := &"affix.rules"
## The names of the weight sets (GDD §9.12), in [member weight_table] order.
const SETS: Array[StringName] = [&"chest", &"big", &"guarded", &"elite", &"hoard", &"choice"]
## The rarities a weight set spans (Common to Legendary).
const RARITIES := 5

## Every affix, in roll order (the order of a pick's weights, so the draws depend on it).
@export var affixes: Array[PropertyDef] = []
## The affixes that only work through basic attacks (GDD §9.6 "(s)"): a weapon without a basic strike of its own (the
## Magic Staff) never rolls them.
@export var strike_affixes: Array[PropertyDef] = []
## The affixes every item of a rarity rolls, Common to Legendary (GDD §9.4: 0, 1, 2, 3, 3).
@export var rarity_counts: PackedInt32Array = PackedInt32Array([0, 1, 2, 3, 3])
## The chance of one more affix, Common to Legendary (GDD §9.4: a Common's 25 %).
@export var rarity_extra: PackedFloat64Array = PackedFloat64Array([0.25, 0.0, 0.0, 0.0, 0.0])
## The affix tier of a rarity, Common to Legendary (T1 to T5).
@export var rarity_tiers: PackedInt32Array = PackedInt32Array([1, 2, 3, 4, 5])
## The value an affix adds per tier, in percent of the base value (GDD §9.5: 15).
@export var tier_value_percent: int = 15
## The value's growth a level of item level (GDD §9.5: 1.045^(IL − 1)).
@export var value_growth: float = 0.045
## The base value of a rarity, Common to Legendary (GDD §9.4: 20, 55, 115, 245, 500).
@export var base_values: PackedInt32Array = PackedInt32Array([20, 55, 115, 245, 500])
## The gear bases a random roll picks from (every type × rarity row of the slice; no Legendary in M3a, so a Legendary
## pick falls back to Epic, RarityPick).
@export var gear_bases: Array[ItemDef] = []
## The weight sets (GDD §9.12), [constant RARITIES] weights each, in [constant SETS] order: CHEST, BIG, GUARDED,
## ELITE, HOARD, CHOICE.
@export var weight_table: PackedFloat64Array = PackedFloat64Array([
	45.0, 35.0, 17.0, 3.0, 0.0,
	45.0, 35.0, 17.0, 3.0, 1.0,
	0.0, 35.0, 48.0, 15.0, 2.0,
	0.0, 0.0, 70.0, 25.0, 5.0,
	0.0, 0.0, 60.0, 30.0, 10.0,
	0.0, 0.0, 85.0, 15.0, 0.0,
])
## The gear numbers (rarity factors, weight factors, grades): DD's gear rules, whose formulas item levels reuse.
@export var gear: GearRules


## The weights of the set [param weight_set] (Common to Legendary); empty for an unknown set.
func weights(weight_set: StringName) -> PackedFloat64Array:
	var index := SETS.find(weight_set)
	var out := PackedFloat64Array()
	if index < 0 or weight_table.size() < (index + 1) * RARITIES:
		return out
	for i: int in RARITIES:
		out.append(weight_table[index * RARITIES + i])
	return out


## The affixes [param def] (a BE gear item) may roll, in roll order: those of its category, its rarity or below, and
## not a strike affix on a weapon without its own basic strike; only the prefixes or the suffixes with [param side]
## (a PropertyDef.Affix; -1 = both). Empty for an item that is not gear.
func allowed(def: ItemDef, side: int = -1) -> Array[PropertyDef]:
	var out: Array[PropertyDef] = []
	if not SmithRules.is_gear(def):
		return out
	var no_strike := not has_strike(def)
	for prop: PropertyDef in affixes:
		if prop == null or not prop.allows(def) or not prop.allows_rarity(int(def.rarity)):
			continue
		if side >= 0 and int(prop.affix) != side:
			continue
		if no_strike and strike_affixes.has(prop):
			continue
		out.append(prop)
	return out


## True when [param def] strikes with a basic attack of its own (a sword, a mace, a bow): only those roll strike
## affixes. Armor never does; the Magic Staff's bump is Fists, so it does not either.
static func has_strike(def: ItemDef) -> bool:
	var facet := def.equippable() if def != null else null
	if facet == null or def.category != Enums.ItemCategory.WEAPON:
		return false
	return facet.weight_class > 0


## The sure affixes of [param rarity].
func count_for(rarity: int) -> int:
	return rarity_counts[rarity] if rarity >= 0 and rarity < rarity_counts.size() else 0


## The chance of one more affix for [param rarity].
func extra_for(rarity: int) -> float:
	return rarity_extra[rarity] if rarity >= 0 and rarity < rarity_extra.size() else 0.0


## The tier of [param rarity]'s affixes (1..5).
func tier_for(rarity: int) -> int:
	var tier := rarity_tiers[rarity] if rarity >= 0 and rarity < rarity_tiers.size() else 1
	return clampi(tier, 1, PropertyDef.TIERS)


## The base value of [param rarity] (GDD §9.4).
func base_value(rarity: int) -> int:
	return base_values[rarity] if rarity >= 0 and rarity < base_values.size() else 0


## The affix whose id is [param affix_id], or null.
func affix(affix_id: StringName) -> PropertyDef:
	for prop: PropertyDef in affixes:
		if prop != null and prop.id == affix_id:
			return prop
	return null
