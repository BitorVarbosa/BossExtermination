class_name ItemQuality
extends RefCounted
## An item's quality and what follows from it (DECISIONS LV16, LV17, LV19, LV20; ARCHITECTURE §41.4, M8): the name and
## level of each of the ten qualities, a weapon's Attack and an armour piece's Max Health at a quality, the attribute
## bonus of a quality, an item's requirement, its value factor, a drop's quality from a band or a level and the drop's
## draw. The quality itself lives on the item's ItemMods ([code]q[/code] in its save record, LV32); content items are
## Basic. Static and pure; every number comes from GearRules (null rules: everything Basic, no draw). Never
## instantiated.
##
## As built (step 4): a drop takes the quality of its band's lowest level (so every hero on the band meets its level):
## floor 2's 7–11 drops Basic, floor 3's 17–21 Fine, floor 4's 26–30 Superior. Its draw is one [code]next_float[/code]
## on the floor's quality:<f> stream (SeedService.QUALITY), right after the item's pick (LV33): under
## GearRules.step_down_chance a step lower, under that plus step_up_chance a step higher, clamped to Basic and Divine.

## The record key of the quality (LV32; ItemMods.KEY_QUALITY's value).
const KEY := "q"


## The qualities' names when no rules are at hand (GearRules.quality_names' defaults), so an item read without them is
## still named right.
const NAMES: Array[String] = ["Basic", "Fine", "Superior", "Masterwork", "Exalted", "Mythic", "Ancient", "Primal",
	"Celestial", "Divine"]


## The display name of quality [param q] ("Superior"); "Basic" out of range.
static func name_of(q: int, gear: GearRules) -> String:
	if gear != null and q >= 0 and q < gear.quality_names.size():
		return gear.quality_names[q]
	return NAMES[q] if q >= 0 and q < NAMES.size() else "Basic"


## The level of quality [param q] (LV16): 1 for Basic, then 10, 20 ... 90.
static func level_of(q: int, gear: GearRules) -> int:
	if q <= 0:
		return 1
	var step := gear.quality_step if gear != null else 10
	return q * step


## The quality whose level [param level] has reached (LV20): Basic below the first step, Fine from 10, Superior from 20
## ... Divine from 90.
static func for_level(level: int, gear: GearRules) -> int:
	if gear == null or level <= 0:
		return 0
	@warning_ignore("integer_division")
	return clampi(level / maxi(1, gear.quality_step), 0, gear.max_quality())


## The quality a drop of [param band] takes before its draw (As built: its lowest level's); Basic for no band.
static func for_band(band: Vector2i, gear: GearRules) -> int:
	if band == FloorBands.NONE:
		return 0
	return for_level(band.x, gear)


## The quality of [param def] (its ItemMods'; 0 for a content item or null).
static func of(def: ItemDef) -> int:
	if def == null or def.mods == null:
		return 0
	return def.mods.quality


## A striking weapon's Attack at quality [param q] (LV16, LV19): round((attack_base + the quality's level) × the
## weight's factor × the rarity's factor), half up. 3 for a medium Common Basic weapon, 52 for a Mythic one.
static func attack_for(q: int, weight: int, rarity: int, gear: GearRules) -> int:
	if gear == null:
		return 0
	var amount := (gear.attack_base + float(level_of(q, gear))) * gear.weight_factor(weight) * gear.rarity_factor(rarity)
	return int(floor(amount + 0.5))


## An armour piece's Max Health at quality [param q] from its Basic Common basis [param basis] (LV16, LV19):
## round(basis × the rarity's factor × [method health_growth]), half up.
static func health_for(q: int, basis: float, rarity: int, gear: GearRules) -> int:
	if gear == null or basis <= 0.0:
		return 0
	return int(floor(basis * gear.rarity_factor(rarity) * health_growth(q, gear) + 0.5))


## How much a Max Health has grown from Basic to quality [param q]: (health_base + level) ÷ (health_base + 1).
static func health_growth(q: int, gear: GearRules) -> float:
	if gear == null or q <= 0:
		return 1.0
	return (gear.health_base + float(level_of(q, gear))) / (gear.health_base + 1.0)


## The Attack basis of a quality (a medium Common weapon's Attack, LV16's table): what a property or a power on an item
## without Attack of its own is a share of.
static func attack_unit(q: int, gear: GearRules) -> float:
	if gear == null:
		return 0.0
	return gear.attack_base + float(level_of(q, gear))


## The Max Health basis of a quality (GearRules.health_unit grown): what a Max Health property or a power on an item
## without Max Health of its own is a share of.
static func health_unit(q: int, gear: GearRules) -> float:
	if gear == null:
		return 0.0
	return gear.health_unit * health_growth(q, gear)


## The points an attribute grant gains at quality [param q] (LV19: one every GearRules.attribute_affix_every).
static func attribute_bonus(q: int, gear: GearRules) -> int:
	if gear == null or q <= 0:
		return 0
	@warning_ignore("integer_division")
	return q / maxi(1, gear.attribute_affix_every)


## The attribute an item of quality [param q] and [param rarity] needs (LV17, LV19): round(requirement_base +
## requirement_per_level × 10 × q), half up, plus the rarity's extra. Basic Common: 5 (the attributes' base: "none").
static func attribute_need(q: int, rarity: int, gear: GearRules) -> int:
	if gear == null:
		return 0
	var step := float(maxi(0, q) * gear.quality_step)
	var amount := int(floor(float(gear.requirement_base) + gear.requirement_per_level * step + 0.5))
	return amount + gear.extra_for(rarity)


## What [param def] needs (LV17): [code]{"level": int, "attribute": Enums.Scaling, "amount": int}[/code]: the quality's
## level, and the item's requirement attribute (EquippableFacet.requirement_attribute) at [method attribute_need];
## the attribute is NONE (amount 0) for jewellery and ammunition and when the need is no more than the attributes'
## base. [code]{"level": 1, "attribute": NONE, "amount": 0}[/code] for an item that is not worn or without rules.
static func requirement(def: ItemDef, gear: GearRules) -> Dictionary:
	var out := {"level": 1, "attribute": Enums.Scaling.NONE, "amount": 0}
	var facet: EquippableFacet = def.equippable() if def != null else null
	if gear == null or facet == null:
		return out
	var q := of(def)
	out["level"] = level_of(q, gear)
	var attribute := facet.requirement_attribute
	if attribute == Enums.Scaling.STRENGTH or attribute == Enums.Scaling.DEXTERITY \
			or attribute == Enums.Scaling.INTELLECT or attribute == Enums.Scaling.WILLPOWER:
		var amount := attribute_need(q, int(def.base().rarity), gear)
		if amount > gear.requirement_base:
			out["attribute"] = attribute
			out["amount"] = amount
	return out


## The value factor of quality [param q] (LV30): (1 + value_growth) ^ (level − 1): Fine ×1.49, Mythic ×8.6.
static func value_factor(q: int, gear: GearRules) -> float:
	if gear == null or q <= 0:
		return 1.0
	return pow(1.0 + gear.value_growth, float(level_of(q, gear) - 1))


## The quality a drop takes (As built, LV20, LV33): one [code]next_float[/code] on [param rng] (the floor's
## quality:<f>): under step_down_chance a step below [param base], under that plus step_up_chance a step above, else
## [param base]; clamped to Basic and Divine. [param base] without rules or a stream (no draw then).
static func roll(rng: SeededRng, base: int, gear: GearRules) -> int:
	if rng == null or gear == null:
		return maxi(0, base)
	var r := rng.next_float()
	var q := base
	if r < gear.step_down_chance:
		q = base - 1
	elif r < gear.step_down_chance + gear.step_up_chance:
		q = base + 1
	return clampi(q, 0, gear.max_quality())


## Draws a quality for each gear stack of [param stacks] in order (LV20, LV33): [method roll] from [param base] on
## [param rng], then the stack becomes its item at that quality (ItemForge.with_quality). One draw per gear stack (an
## item SmithRules.is_gear accepts), none for anything else; nothing without [param rules]' gear or a stream.
static func roll_stacks(stacks: Array[ItemStack], rng: SeededRng, base: int, rules: SmithRules) -> void:
	var gear := rules.gear if rules != null else null
	if rng == null or gear == null:
		return
	for stack: ItemStack in stacks:
		if stack == null or stack.def == null or not SmithRules.is_gear(stack.def):
			continue
		var q := roll(rng, base, gear)
		if q != of(stack.def):
			stack.def = ItemForge.with_quality(stack.def, q, rules)


## Sets every gear stack of [param stacks] to quality [param q] without a draw (a boss's hoard at Mythic, LV15).
static func set_stacks(stacks: Array[ItemStack], q: int, rules: SmithRules) -> void:
	if rules == null or rules.gear == null:
		return
	for stack: ItemStack in stacks:
		if stack != null and stack.def != null and SmithRules.is_gear(stack.def) and of(stack.def) != q:
			stack.def = ItemForge.with_quality(stack.def, q, rules)
