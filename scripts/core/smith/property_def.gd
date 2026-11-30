class_name PropertyDef
extends Definition
## One item property (DECISIONS SM2; ARCHITECTURE §26.2), data/smith/props/prop_<name>.tres: a prefix ("Vampiric") or
## a suffix ("of the Bear") a chest's gear may roll, with one value per tier (the rarity sets the tier, SM3). Content:
## shared and never changed at run time; a rolled item holds the property by reference and its tier in ItemMods, and
## the forged item grants the tier's value (a stat grant, or a copy of [member passive] with the tier's amount).
## Additions of the content update (DECISIONS CU24; ARCHITECTURE §35.3): a least rarity, a second stat for the
## two-stat properties, the PASSIVE effect (any passive template) and the icon (Definition.icon, a misc/brands glyph)
## the Library shows.

## Where the property sits in the item's name, and which half of a two-property roll it fills (SM3).
enum Affix {
	## Before the base name ("Vampiric Long Sword").
	PREFIX,
	## After it ("Long Sword of the Bear").
	SUFFIX,
}

## What the property does.
enum Effect {
	## A flat grant of [member stat] by the tier's value.
	STAT,
	## Heals the wearer per basic hit (SM7, VampiricPassive).
	VAMPIRIC,
	## Hurts an adjacent attacker's basic hit back (SM7, ThornsPassive).
	THORNS,
	## Addition (DECISIONS CU24): any passive template, copied with the tier's amount (and [member values_2] as its
	## second number): ResistPassive, BrandPassive, GuardPassive, RegenPassive, DamageFactorPassive.
	PASSIVE,
}

## The tiers a property has (T1 to T5, SM2).
const TIERS := 5

## Prefix or suffix.
@export var affix: Affix = Affix.PREFIX
## The Enums.ItemCategory values it rolls on (WEAPON, ARMOUR, JEWELLERY).
@export var categories: PackedInt32Array = PackedInt32Array()
## What it does.
@export var effect: Effect = Effect.STAT
## The stat a STAT property grants; null otherwise.
@export var stat: StatDef
## The five tier values, T1 to T5 (a stat's flat amount, the HP healed, the damage sent back).
@export var values: PackedFloat64Array = PackedFloat64Array()
## The roll weight among the properties allowed on an item (SM2: 10, Vampiric and of Thorns 6).
@export var weight: float = 10.0
## VAMPIRIC, THORNS and PASSIVE: the passive template the forge copies with the tier's amount; null for STAT.
@export var passive: PassiveDef
## Addition (DECISIONS CU24): the least rarity (an Enums.Rarity value) of an item that may roll it (brands,
## Regenerating, Vampiric, of Slaying and of Resistance: Rare).
@export var min_rarity: Enums.Rarity = Enums.Rarity.COMMON
## Addition (DECISIONS CU24): a STAT property's second stat (Mighty: Attack and Strength); null for one stat.
@export var stat_2: StatDef
## Addition (DECISIONS CU24): the five tier values of [member stat_2]; for a PASSIVE property, its passive's second
## number (a RegenPassive's rounds between heals). Empty for none.
@export var values_2: PackedFloat64Array = PackedFloat64Array()
## Addition (milestone 22 step 4, DECISIONS LV19; ARCHITECTURE §41.3): a flat property's value as a share of its
## basis by tier, T1 to T5, in percent (Sharp's Attack, Sturdy's Max Health, Vampiric's heal, Thorns, the element
## brands: the item's own Attack or Max Health at its quality, else the quality's unit; ItemForge). Empty: its tier
## values stand (an attribute part gains a point every two qualities, a rate or a share stays).
@export var share_percent: PackedFloat64Array = PackedFloat64Array()


## The value of [param tier] (clamped to 1..5; 0 without values).
func value_at(tier: int) -> float:
	return _at(values, tier)


## Addition (LV19): the share of [param tier] as a fraction (0.3 for 30 %); 0 for a property without shares.
func share_at(tier: int) -> float:
	return _at(share_percent, tier) / 100.0


## Addition: the second value of [param tier] ([member values_2]; 0 without them).
func value_2_at(tier: int) -> float:
	return _at(values_2, tier)


## True when [param def] is in one of [member categories] (the caller checks it is gear, SmithRules.is_gear).
func allows(def: ItemDef) -> bool:
	return def != null and categories.has(int(def.category))


## Addition (DECISIONS CU24): true when an item of [param rarity] (an Enums.Rarity value) may roll it.
func allows_rarity(rarity: int) -> bool:
	return rarity >= int(min_rarity)


## The passive of [param tier]: [member passive] copied with the tier's numbers (PassiveDef.tiered) and
## [param item_name] for its log lines; null for a STAT property or without a passive.
func passive_at(tier: int, item_name: String = "") -> PassiveDef:
	if effect == Effect.STAT or passive == null:
		return null
	return passive.tiered(value_at(tier), value_2_at(tier), item_name)


## The effect text of [param tier] ("+3 Strength", "+2 Attack, +2 Strength", "heals 2 HP per basic hit", "2 damage
## to a melee attacker", "Resist Fire 20%"); milestone 17's stats read as their item lines ("Evasion +2%", "Mana
## Regen +0.5/10 turns", UI_DESIGN 29.3).
func line(tier: int) -> String:
	return line_at(value_at(tier), value_2_at(tier))


## Addition (LV19): [method line] at the amounts [param amount] and [param amount_2] (an item's at its quality).
func line_at(amount: float, amount_2: float) -> String:
	match effect:
		Effect.VAMPIRIC:
			return "heals %s HP per basic hit" % Num.fmt(amount, 1)
		Effect.THORNS:
			return "%s damage to a melee attacker" % Num.fmt(amount, 1)
		Effect.PASSIVE:
			var copy := passive_at_amounts(amount, amount_2)
			var own := copy.line() if copy != null else ""
			return own if not own.is_empty() else (CombatText.def_name(passive) if passive != null else "")
	var text := _stat_line(stat, amount)
	if stat_2 != null:
		text += ", " + _stat_line(stat_2, amount_2)
	return text


## Addition (LV19): [method passive_at] with the amounts [param amount] and [param amount_2] (an item's at its quality,
## ItemForge) instead of a tier's.
func passive_at_amounts(amount: float, amount_2: float, item_name: String = "") -> PassiveDef:
	if effect == Effect.STAT or passive == null:
		return null
	return passive.tiered(amount, amount_2, item_name)


## Addition (UI_DESIGN 28.2): the number of [param tier] as the properties book's tier row shows it: "3" (a stat or
## the port's two specials), "2/1" (two stats), the passive's own ("20%", "+3", "-2"); milestone 17's stats in their
## unit ("2%", "0.5/10 turns", UI_DESIGN 29.3).
func amount_text(tier: int) -> String:
	match effect:
		Effect.PASSIVE:
			var copy := passive_at(tier)
			var text := copy.short_text() if copy != null else ""
			return text if not text.is_empty() else Num.fmt(value_at(tier), 2)
		Effect.STAT:
			if stat_2 != null:
				return "%s/%s" % [_stat_amount(stat, value_at(tier)), _stat_amount(stat_2, value_2_at(tier))]
			return _stat_amount(stat, value_at(tier))
	return Num.fmt(value_at(tier), 1)


static func _at(list: PackedFloat64Array, tier: int) -> float:
	if list.is_empty():
		return 0.0
	return list[clampi(tier, 1, mini(TIERS, list.size())) - 1]


# One stat's part of a STAT line: "+3 Strength" for the older stats (UI_DESIGN 5.6.1), milestone 17's as their item
# lines read ("Evasion +2%", "Mana Regen +0.5/10 turns", UI_DESIGN 29.3).
static func _stat_line(def: StatDef, amount: float) -> String:
	if def != null and EquippableFacet.NAME_FIRST_STATS.has(def.id):
		return "%s %s" % [_stat_name(def), EquippableFacet.stat_value_text(def, amount, true)]
	return "%s %s" % [Num.fmt_signed(amount, 1), _stat_name(def)]


# One stat's tier amount in the properties book's tier row: "3", "2%", "0.5/10 turns" (UI_DESIGN 29.3).
static func _stat_amount(def: StatDef, amount: float) -> String:
	if def != null and EquippableFacet.NAME_FIRST_STATS.has(def.id):
		return EquippableFacet.stat_value_text(def, amount)
	return Num.fmt(amount, 1)


static func _stat_name(def: StatDef) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)
