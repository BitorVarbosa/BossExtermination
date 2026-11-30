extends RefCounted
## Builds the item properties of `properties.tsv` (DECISIONS CU24, CU50, CU51; ARCHITECTURE §35.7): one row a
## PropertyDef, saved as data/smith/props/<id>.tres, and for a passive property its passive template, saved as
## data/passives/passive_<name>.tres (a definition is never embedded: a template with amount 0 that the forge copies
## with the tier's numbers, PassiveDef.tiered). Each row joins the smith's rules' properties (a pool,
## CU17: after the nine of milestone 7, in table order), which is the roll order and the properties book's order.
## Built after the conditions, which a brand may apply. The columns and the effect syntax are documented in
## tools/content/tables/README.md.

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")
## The table reader (cells and compound cells).
const Reader := preload("res://tools/content/tables_reader.gd")
## The table this builder reads.
const TABLE := "properties.tsv"
## Words of the `affix` column.
const AFFIXES := {"prefix": PropertyDef.Affix.PREFIX, "suffix": PropertyDef.Affix.SUFFIX}
## Words of the `rolls_on` column (the Market categories, SM2).
const ROLLS_ON := {
	"weapons": Enums.ItemCategory.WEAPON, "armour": Enums.ItemCategory.ARMOUR,
	"jewellery": Enums.ItemCategory.JEWELLERY,
}
## Words of the `min_rarity` column (empty = common).
const RARITIES := {
	"common": Enums.Rarity.COMMON, "uncommon": Enums.Rarity.UNCOMMON, "rare": Enums.Rarity.RARE,
	"epic": Enums.Rarity.EPIC, "legendary": Enums.Rarity.LEGENDARY,
}


## Builds every row of the table into [param ctx], then registers each one's place in the smith's rules.
static func build(ctx: TablesContext) -> void:
	var rows := Reader.read(TABLE, ctx.errors)
	ctx.rows_read += rows.size()
	for row: Dictionary in rows:
		var prop := property_of(ctx, row)
		if prop != null:
			if prop.passive != null:
				ctx.add(prop.passive, "passives", TABLE, Reader.where(row))
			ctx.add(prop, "smith/props", TABLE, Reader.where(row))
			_join(ctx, prop)


## The property of one [param row] (a Dictionary as the reader returns it), or null when the row is unusable; its
## problems go to the context.
static func property_of(ctx: TablesContext, row: Dictionary) -> PropertyDef:
	var where := Reader.where(row)
	var prop := PropertyDef.new()
	prop.id = StringName(Reader.cell(row, "id"))
	prop.display_name = Reader.cell(row, "name")
	prop.description = Reader.cell(row, "description")
	prop.icon = ctx.tex(Reader.cell(row, "icon"), where)
	if prop.icon == null:
		ctx.errors.append("%s: %s needs an icon" % [where, prop.id])
	var affix := Reader.cell(row, "affix")
	if not AFFIXES.has(affix):
		ctx.errors.append("%s: affix must be prefix or suffix, not '%s'" % [where, affix])
		return null
	prop.affix = AFFIXES[affix]
	var categories := PackedInt32Array()
	for word: String in Reader.cell(row, "rolls_on").split(",", false):
		var key := word.strip_edges()
		if not ROLLS_ON.has(key):
			ctx.errors.append("%s: rolls_on takes weapons, armour and jewellery, not '%s'" % [where, key])
			continue
		categories.append(int(ROLLS_ON[key]))
	if categories.is_empty():
		ctx.errors.append("%s: %s rolls on nothing" % [where, prop.id])
	prop.categories = categories
	var rarity := Reader.cell(row, "min_rarity")
	if not rarity.is_empty() and not RARITIES.has(rarity):
		ctx.errors.append("%s: unknown rarity '%s'" % [where, rarity])
	prop.min_rarity = RARITIES.get(rarity, Enums.Rarity.COMMON)
	prop.weight = ctx.number(row, "weight", 10.0)
	prop.values = _values(ctx, Reader.cell(row, "values"), where, true)
	prop.values_2 = _values(ctx, Reader.cell(row, "values_2"), where, false)
	# Milestone 22 step 4 (DECISIONS LV19): a flat property's share of its basis by tier, in percent (`-`: none).
	prop.share_percent = _values(ctx, Reader.cell(row, "share"), where, false)
	var effects := Reader.parts(Reader.cell(row, "effect"))
	if effects.size() != 1:
		ctx.errors.append("%s: %s needs exactly one effect" % [where, prop.id])
		return null
	if not _effect(ctx, prop, effects[0], where):
		return null
	if prop.stat_2 != null and prop.values_2.is_empty():
		ctx.errors.append("%s: %s's second stat needs values_2" % [where, prop.id])
	return prop


# Fills the effect of [param prop] from one compound part: `stat:<stat>[:<stat_2>]`, `resist:<element>|all`,
# `brand:<element>` or `brand:cond=<condition>`, `guard`, `regen` (values_2: the rounds between heals), `factor`
# (values: the percent). False when the part is unusable.
static func _effect(ctx: TablesContext, prop: PropertyDef, part: Dictionary, where: String) -> bool:
	var args: PackedStringArray = part["args"]
	var named: Dictionary = part["named"]
	var word := String(part["name"])
	if word == "stat":
		if args.is_empty() or args.size() > 2:
			ctx.errors.append("%s: stat takes one or two stats (stat:attack:str)" % where)
			return false
		prop.effect = PropertyDef.Effect.STAT
		prop.stat = _stat(ctx, args[0], where)
		if args.size() == 2:
			prop.stat_2 = _stat(ctx, args[1], where)
		return true
	var passive: PassiveDef = null
	match word:
		"resist":
			var resist := ResistPassive.new()
			var short := args[0] if args.size() > 0 else ""
			if short != "all":
				resist.element = ctx.element(short, where)
			passive = resist
		"brand":
			var brand := BrandPassive.new()
			if args.size() > 0:
				brand.element = ctx.element(args[0], where)
			if named.has("cond"):
				brand.condition = ctx.def(StringName(String(named["cond"])), &"ConditionDef", where) as ConditionDef
			if brand.element == null and brand.condition == null:
				ctx.errors.append("%s: a brand needs an element or a condition (brand:fire, brand:cond=cond.burn)" % where)
			passive = brand
		"guard":
			passive = GuardPassive.new()
		"regen":
			passive = RegenPassive.new()
			if prop.values_2.is_empty():
				ctx.errors.append("%s: regen needs values_2 (the rounds between heals)" % where)
		"factor":
			var factor := DamageFactorPassive.new()
			factor.percent = 100
			passive = factor
		_:
			ctx.errors.append("%s: unknown property effect '%s'" % [where, word])
			return false
	passive.id = StringName("passive." + String(prop.id).trim_prefix("prop."))
	passive.display_name = prop.display_name
	passive.description = prop.description
	prop.effect = PropertyDef.Effect.PASSIVE
	prop.passive = passive
	return true


static func _stat(ctx: TablesContext, short: String, where: String) -> StatDef:
	return ctx.stat(short, where)


# The five tier values of a cell ("1, 2, 3, 4, 5"); empty for an empty cell that is not [param required].
static func _values(ctx: TablesContext, text: String, where: String, required: bool) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	if text.is_empty():
		if required:
			ctx.errors.append("%s: the five tier values are missing" % where)
		return out
	for bit: String in text.split(",", false):
		out.append(ctx.num(bit, where))
	if out.size() != PropertyDef.TIERS:
		ctx.errors.append("%s: %d tier values, not %d" % [where, out.size(), PropertyDef.TIERS])
	return out


# Registers the pool append of [param prop]: it joins the smith's rules' properties when missing (CU17).
static func _join(ctx: TablesContext, prop: PropertyDef) -> void:
	var has := func(res: Resource) -> bool:
		var rules := res as SmithRules
		return rules != null and rules.property(prop.id) != null
	var add := func(res: Resource) -> void:
		var rules := res as SmithRules
		if rules != null and rules.property(prop.id) == null:
			rules.properties.append(prop)
	ctx.pool(String(ctx.files.get(SmithRules.ID, "")), "the smith rolls %s" % prop.id, has, add)
