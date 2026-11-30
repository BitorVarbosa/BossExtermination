extends RefCounted
## Builds BE's item content of M3a (GDD §9; BE phase B2) from three tables of tools/content/tables/, as part of the
## items step (tables_items.gd calls [method build] after DD's bases):
## - `be_affixes.tsv`: the slice's 12 affixes (PropertyDef, data/affixes/affix_<name>.tres) and the passive templates
##   of the ones that work through a passive (data/passives/passive_affix_<name>.tres);
## - `be_gear.tsv`: the 10 gear types, each built as 4 bases, Common to Epic (gear.<type>, gear.<type>_uncommon,
##   _rare, _epic; data/items/), at item level 1 (GDD §9.5's formulas for the Attack, the Spell Power and the Max HP,
##   the row's type stats by rarity, the rarity's base value, an Epic's main grade one letter better);
## - `be_supplies.tsv`: the consumables, foods, valuables and quest items (data/items/), each casting its row's
##   item-use skill (spells.tsv's skill.use.* rows) or carrying its facet (a respec potion, a box of gold);
## then the rules [code]affix.rules[/code] (AffixRules, data/affixes/affix_rules.tres) listing the affixes, the strike
## affixes and every gear base. Items share one drawing per type, so they are registered with
## TablesContext.add_resource (DD's one-drawing-per-item claim does not hold for BE's rarity bases); the others with
## TablesContext.add. The columns are documented in docs/build/status/heroes.md (the tables' README is frozen).

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")
## The table reader.
const Reader := preload("res://tools/content/tables_reader.gd")
## The tables.
const AFFIXES := "be_affixes.tsv"
const GEAR := "be_gear.tsv"
const SUPPLIES := "be_supplies.tsv"
## Where the files go.
const ITEMS_DIR := "res://data/items/"
const AFFIX_RULES_PATH := "res://data/affixes/affix_rules.tres"
## The gear rules whose factors the item levels reuse.
const GEAR_RULES := "res://data/items/gear_rules.tres"
## The art folder of the item drawings.
const ART := "res://assets/sprites/items/"
## Rarity words (Enums.Rarity order) and the id suffix of each built base (Common keeps the type's id).
const RARITY_WORDS: Array[String] = ["common", "uncommon", "rare", "epic"]
const RARITY_SUFFIXES: Array[String] = ["", "_uncommon", "_rare", "_epic"]
## The base value of each rarity (GDD §9.4).
const BASE_VALUES: Array[int] = [20, 55, 115, 245, 500]
## Words of the `slot` column.
const SLOTS := {
	"main": Enums.SlotCategory.MAIN_HAND, "off": Enums.SlotCategory.OFF_HAND, "two": Enums.SlotCategory.TWO_HANDED,
	"head": Enums.SlotCategory.HEAD, "chest": Enums.SlotCategory.CHEST, "cape": Enums.SlotCategory.CAPE,
	"necklace": Enums.SlotCategory.NECKLACE, "ring": Enums.SlotCategory.RING, "gloves": Enums.SlotCategory.GLOVES,
	"boots": Enums.SlotCategory.BOOTS,
}
## Words of the `category` columns.
const CATEGORIES := {
	"weapon": Enums.ItemCategory.WEAPON, "armor": Enums.ItemCategory.ARMOR,
	"jewellery": Enums.ItemCategory.JEWELLERY, "supply": Enums.ItemCategory.SUPPLY,
	"valuable": Enums.ItemCategory.VALUABLE, "none": Enums.ItemCategory.NONE,
}
## Words of the `attribute` column (the attribute a weapon's strikes scale with).
const ATTRIBUTES := {"str": Enums.Scaling.STRENGTH, "dex": Enums.Scaling.DEXTERITY, "int": Enums.Scaling.INTELLECT}
## Words of the `weight` column.
const WEIGHTS := {"light": GearRules.Weight.LIGHT, "medium": GearRules.Weight.MEDIUM, "heavy": GearRules.Weight.HEAVY}
## Letter grades, S to E (Enums.Grade order).
const GRADES: Array[String] = ["S", "A", "B", "C", "D", "E"]
## Words of the affixes' `on` column.
const AFFIX_ON := {"weapon": Enums.ItemCategory.WEAPON, "armor": Enums.ItemCategory.ARMOR,
	"jewellery": Enums.ItemCategory.JEWELLERY}

# The items built this run, by id (the pools of tables_drops.gd and the rules read them back).
static var _items: Dictionary = {}


## Builds the three tables and the rules into [param ctx].
static func build(ctx: TablesContext) -> void:
	_items.clear()
	var gear := load(GEAR_RULES) as GearRules
	var rules := AffixRules.new()
	rules.id = AffixRules.ID
	rules.display_name = "Item Rolls"
	rules.description = "How many affixes each rarity rolls, at which tier, and which gear a roll picks from."
	rules.gear = gear
	_build_affixes(ctx, rules)
	_build_gear(ctx, rules, gear)
	_build_supplies(ctx)
	ctx.add(rules, "affixes", AFFIXES, AFFIX_RULES_PATH)


## The BE item built this run with [param id], or null.
static func item(id: StringName) -> ItemDef:
	return _items.get(id) as ItemDef


# --- affixes -----------------------------------------------------------------------------------------------

static func _build_affixes(ctx: TablesContext, rules: AffixRules) -> void:
	var rows := Reader.read(AFFIXES, ctx.errors)
	ctx.rows_read += rows.size()
	for row: Dictionary in rows:
		var where := Reader.where(row)
		var prop := PropertyDef.new()
		prop.id = StringName(Reader.cell(row, "id"))
		prop.display_name = Reader.cell(row, "name")
		prop.description = Reader.cell(row, "description")
		prop.affix = PropertyDef.Affix.SUFFIX if Reader.cell(row, "affix") == "suffix" else PropertyDef.Affix.PREFIX
		var categories := PackedInt32Array()
		for word: String in Reader.cell(row, "on").split(",", false):
			var key := word.strip_edges()
			if not AFFIX_ON.has(key):
				ctx.errors.append("%s: unknown category '%s'" % [where, key])
				continue
			categories.append(int(AFFIX_ON[key]))
		prop.categories = categories
		var min_word := Reader.cell(row, "min")
		if not min_word.is_empty():
			prop.min_rarity = RARITY_WORDS.find(min_word) as Enums.Rarity
		prop.weight = ctx.number(row, "weight", 10.0)
		prop.values = _floats(ctx, Reader.cell(row, "values"), where)
		var values_2 := Reader.cell(row, "values_2")
		if not values_2.is_empty():
			prop.values_2 = _floats(ctx, values_2, where)
		var share := Reader.cell(row, "share")
		if not share.is_empty():
			prop.share_percent = _floats(ctx, share, where)
		var part: Dictionary = Reader.parts(Reader.cell(row, "effect"))[0]
		var args: PackedStringArray = part["args"]
		var passive_id := StringName("passive.affix." + String(prop.id).trim_prefix("affix."))
		match String(part["name"]):
			"stat":
				prop.effect = PropertyDef.Effect.STAT
				prop.stat = ctx.stat(args[0] if args.size() > 0 else "", where)
				if args.size() > 1:
					prop.stat_2 = ctx.stat(args[1], where)
			"vampiric":
				prop.effect = PropertyDef.Effect.VAMPIRIC
				var vampiric := VampiricPassive.new()
				prop.passive = _passive(ctx, vampiric, passive_id, prop, where)
			"thorns":
				prop.effect = PropertyDef.Effect.THORNS
				var thorns := ThornsPassive.new()
				prop.passive = _passive(ctx, thorns, passive_id, prop, where)
			"resist":
				prop.effect = PropertyDef.Effect.PASSIVE
				var resist := ResistPassive.new()
				resist.element = ctx.element(args[0] if args.size() > 0 else "", where)
				prop.passive = _passive(ctx, resist, passive_id, prop, where)
			_:
				ctx.errors.append("%s: unknown affix effect '%s'" % [where, part["name"]])
				continue
		ctx.add(prop, "affixes", AFFIXES, where)
		rules.affixes.append(prop)
		if ctx.yes(row, "strike"):
			rules.strike_affixes.append(prop)


static func _passive(ctx: TablesContext, passive: PassiveDef, id: StringName, prop: PropertyDef,
		where: String) -> PassiveDef:
	passive.id = id
	passive.display_name = prop.display_name
	passive.description = prop.description
	ctx.add(passive, "passives", AFFIXES, where)
	return passive


# --- gear --------------------------------------------------------------------------------------------------

static func _build_gear(ctx: TablesContext, rules: AffixRules, gear: GearRules) -> void:
	var rows := Reader.read(GEAR, ctx.errors)
	ctx.rows_read += rows.size()
	for row: Dictionary in rows:
		var where := Reader.where(row)
		var type := Reader.cell(row, "type")
		for rarity: int in RARITY_WORDS.size():
			var base := _gear_base(ctx, row, type, rarity, gear, where)
			if base == null:
				continue
			_add_item(ctx, base, GEAR, where)
			rules.gear_bases.append(base)


static func _gear_base(ctx: TablesContext, row: Dictionary, type: String, rarity: int, gear: GearRules,
		where: String) -> ItemDef:
	var def := ItemDef.new()
	def.id = StringName("gear.%s%s" % [type, RARITY_SUFFIXES[rarity]])
	def.display_name = Reader.cell(row, "name")
	def.description = Reader.cell(row, "description")
	def.type_name = Reader.cell(row, "word")
	def.rarity = rarity as Enums.Rarity
	def.value = BASE_VALUES[rarity]
	def.icon = _art(ctx, Reader.cell(row, "icon"), where)
	var category_word := Reader.cell(row, "category")
	if not CATEGORIES.has(category_word):
		ctx.errors.append("%s: unknown category '%s'" % [where, category_word])
		return null
	def.category = CATEGORIES[category_word]
	var slot_word := Reader.cell(row, "slot")
	if not SLOTS.has(slot_word):
		ctx.errors.append("%s: unknown slot '%s'" % [where, slot_word])
		return null
	var facet := EquippableFacet.new()
	facet.category = SLOTS[slot_word]
	facet.item_level = 1
	facet.requirement_attribute = Enums.Scaling.NONE
	var attribute_word := Reader.cell(row, "attribute")
	if not attribute_word.is_empty():
		facet.attribute = ATTRIBUTES.get(attribute_word, Enums.Scaling.AUTO)
	var weight_word := Reader.cell(row, "weight")
	if not weight_word.is_empty():
		facet.weight_class = WEIGHTS.get(weight_word, GearRules.Weight.NONE)
	facet.health_basis = ctx.number(row, "health", 0.0)
	facet.spell_power_main = ctx.yes(row, "spell")
	_grades(ctx, facet, Reader.cell(row, "grades"), where)
	var skills: Array[SkillDef] = []
	for word: String in Reader.cell(row, "skills").split(",", false):
		var skill := ctx.def(StringName(word.strip_edges()), &"SkillDef", where) as SkillDef
		if skill != null:
			skills.append(skill)
	facet.granted_skills = skills
	var stats: Array[StatGrant] = []
	if facet.weight_class > 0:
		stats.append(_grant(ctx, "attack", float(ItemLevel.attack_for(1, facet.weight_class, rarity, gear)), where))
	if facet.spell_power_main:
		stats.append(_grant(ctx, "spell", float(ItemLevel.spell_power_for(1, rarity, gear)), where))
	if facet.health_basis > 0.0:
		stats.append(_grant(ctx, "maxhp", float(ItemLevel.health_for(1, facet.health_basis, rarity, gear)), where))
	for part: Dictionary in Reader.parts(Reader.cell(row, RARITY_WORDS[rarity])):
		var args: PackedStringArray = part["args"]
		if args.is_empty():
			ctx.errors.append("%s: a stat needs a value (%s)" % [where, part["name"]])
			continue
		var amount := ctx.num(args[0], where)
		if is_zero_approx(amount):
			continue
		stats.append(_grant(ctx, String(part["name"]), amount, where))
	facet.granted_stats = stats
	var facets: Array[ItemFacet] = [facet]
	def.facets = facets
	return def


# The row's grades ("str:B", "dex:A"). An Epic's main (first) grade is one letter better (GDD §9.7): the gear rules'
# grade step applies it at strike time (Grades.of), so every base keeps its type's letters.
static func _grades(ctx: TablesContext, facet: EquippableFacet, text: String, where: String) -> void:
	var attributes := PackedInt32Array()
	var grades := PackedInt32Array()
	for part: Dictionary in Reader.parts(text):
		var args: PackedStringArray = part["args"]
		var key := String(part["name"])
		if not ATTRIBUTES.has(key) or args.is_empty() or not GRADES.has(args[0]):
			ctx.errors.append("%s: bad grade '%s'" % [where, text])
			continue
		attributes.append(int(ATTRIBUTES[key]))
		grades.append(GRADES.find(args[0]))
	facet.grade_attributes = attributes
	facet.grades = grades


# --- supplies ----------------------------------------------------------------------------------------------

static func _build_supplies(ctx: TablesContext) -> void:
	var rows := Reader.read(SUPPLIES, ctx.errors)
	ctx.rows_read += rows.size()
	for row: Dictionary in rows:
		var where := Reader.where(row)
		var def := ItemDef.new()
		def.id = StringName(Reader.cell(row, "id"))
		def.display_name = Reader.cell(row, "name")
		def.description = Reader.cell(row, "description")
		def.type_name = Reader.cell(row, "word")
		def.icon = _art(ctx, Reader.cell(row, "icon"), where)
		var rarity_word := Reader.cell(row, "rarity")
		def.rarity = maxi(0, RARITY_WORDS.find(rarity_word)) as Enums.Rarity
		def.value = ctx.whole(row, "value", 0)
		var category_word := Reader.cell(row, "category")
		def.category = CATEGORIES.get(category_word, Enums.ItemCategory.NONE)
		var facets: Array[ItemFacet] = []
		var stack := StackableFacet.new()
		stack.max_stack = ctx.whole(row, "stack", 1)
		facets.append(stack)
		match Reader.cell(row, "use"):
			"cast":
				var usable := UsableFacet.new()
				usable.use_skill = ctx.def(StringName(Reader.cell(row, "skill")), &"SkillDef", where) as SkillDef
				facets.append(usable)
			"respec":
				facets.append(RespecFacet.new())
			"gold":
				var box := BoxFacet.new()
				box.items = 0
				box.gold = ctx.whole(row, "gold", 0)
				facets.append(box)
			"":
				pass
			_:
				ctx.errors.append("%s: unknown use '%s'" % [where, Reader.cell(row, "use")])
		def.facets = facets
		_add_item(ctx, def, SUPPLIES, where)


# --- helpers -----------------------------------------------------------------------------------------------

static func _add_item(ctx: TablesContext, def: ItemDef, table: String, where: String) -> void:
	if _items.has(def.id):
		ctx.errors.append("%s: duplicate id %s" % [where, def.id])
		return
	_items[def.id] = def
	ctx.index[def.id] = def
	ctx.add_resource(def, ITEMS_DIR + String(def.id).replace(".", "_") + ".tres", table, where)


static func _art(ctx: TablesContext, file: String, where: String) -> Texture2D:
	var path := file if file.begins_with("res://") else ART + file
	if not ResourceLoader.exists(path):
		ctx.errors.append("%s: missing drawing %s" % [where, path])
		return null
	return ResourceLoader.load(path) as Texture2D


static func _grant(ctx: TablesContext, short: String, amount: float, where: String) -> StatGrant:
	var grant := StatGrant.new()
	grant.stat = ctx.stat(short, where)
	grant.value = amount
	grant.mod_type = Enums.StatModType.FLAT
	return grant


static func _floats(ctx: TablesContext, text: String, where: String) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for bit: String in text.split(",", false):
		out.append(ctx.num(bit, where))
	return out
