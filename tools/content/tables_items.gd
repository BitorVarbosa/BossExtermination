extends RefCounted
## Builds the item bases of `items.tsv` (DECISIONS CU13, CU16, CU25, CU53; ARCHITECTURE §35.7): one row an ItemDef,
## saved as data/items/<id>.tres, and, for a base with passives of its own, each passive as a file of its own in
## data/passives/ (a definition is never embedded). A row names its type, a row of `slots.tsv` that gives the type
## word, the slot, the Market category, the granted skills (a basic attack or a launcher's shot) and the stats every
## base of the type grants at each rarity; a make of `makes.tsv` (orcish, elven, dwarven) adds its twist and the row's
## own `stats` add to both. A base's value, when its row leaves it empty, is placed in its rarity's band of
## `bands.tsv` by its power (the proposal's §10.2): the stat the type's band measures, times 0.8 for a two-handed base.
## Every base joins its pools (step 4, CU61: the chest, the hoard, the Market). The columns and syntax are documented in
## tools/content/tables/README.md.
##
## Step 4 (CU57): a type whose `slot` is a use word instead of an equipment slot makes an item that is not worn: a
## tome teaches the row's `skill`, a wand or a curio casts it for mana and is never used up, a potion, a scroll, a
## throwing stack or a food casts it and is used up, a valuable only sells. A worn base's `skill` is granted beside its
## type's skills (a staff's or a rod's spell). The `spell` band measures such an item by its spell's mana cost.
##
## Milestone 17 step 2 (DECISIONS AT16, ARCHITECTURE §36.7): a weapon type names the attribute its strikes scale with
## (`attribute`, EquippableFacet.attribute); the stat cells take milestone 17's keys (TablesContext.STAT_KEYS); a band
## may measure several stats with weights (`maxhp; armor:2`, [method band_power]).

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")
## The table reader (cells and compound cells).
const Reader := preload("res://tools/content/tables_reader.gd")
## BE phase B2: BE's gear, supplies and affixes (built after DD's bases, in this step).
const BeItems := preload("res://tools/content/tables_be_items.gd")
## The table this builder reads.
const TABLE := "items.tsv"
## The item types: slot, word, category, skills and stats by rarity.
const SLOTS := "slots.tsv"
## The value band and the power bands by rarity (the proposal's §10.2).
const BANDS := "bands.tsv"
## The racial makes' twists (CU13).
const MAKES := "makes.tsv"
## The rarity words, in Enums.Rarity order (also the rarity columns of slots.tsv and bands.tsv).
const RARITY_WORDS: Array[String] = ["common", "uncommon", "rare", "epic", "legendary"]
## Words of the `slot` column of slots.tsv.
const SLOT_WORDS := {
	"main": Enums.SlotCategory.MAIN_HAND, "off": Enums.SlotCategory.OFF_HAND,
	"either": Enums.SlotCategory.EITHER_HAND, "two": Enums.SlotCategory.TWO_HANDED, "head": Enums.SlotCategory.HEAD,
	"chest": Enums.SlotCategory.CHEST, "cape": Enums.SlotCategory.CAPE, "necklace": Enums.SlotCategory.NECKLACE,
	"ring": Enums.SlotCategory.RING, "gloves": Enums.SlotCategory.GLOVES, "boots": Enums.SlotCategory.BOOTS,
}
## The player doll folder of each slot (DECISIONS P4): a wearable's layer comes from it; jewellery has none.
const DOLL_FOLDERS := {
	Enums.SlotCategory.MAIN_HAND: "player/hand_right/", Enums.SlotCategory.EITHER_HAND: "player/hand_right/",
	Enums.SlotCategory.TWO_HANDED: "player/hand_right/", Enums.SlotCategory.OFF_HAND: "player/hand_left/",
	Enums.SlotCategory.HEAD: "player/head/", Enums.SlotCategory.CHEST: "player/body/",
	Enums.SlotCategory.CAPE: "player/cloak/", Enums.SlotCategory.GLOVES: "player/gloves/",
	Enums.SlotCategory.BOOTS: "player/boots/",
}
## Words of the `slot` column of slots.tsv for items that are not worn (CU57): how the item is used.
## Addition (2026-11-14, DECISIONS UL20): "box", an item that opens in the bag into the items it holds (BoxFacet).
const USE_WORDS: Array[String] = ["book", "wand", "potion", "scroll", "throw", "food", "valuable", "box"]
## The use words whose items stack (a tome and a wand are one item each, like the port's).
const STACKING_USES: Array[String] = ["potion", "scroll", "throw", "food", "valuable", "box"]
## Words of the `category` column of slots.tsv (the Market categories, MK2).
const CATEGORIES := {
	"weapon": Enums.ItemCategory.WEAPON, "armor": Enums.ItemCategory.ARMOR,
	"jewellery": Enums.ItemCategory.JEWELLERY, "arcana": Enums.ItemCategory.ARCANA,
	"supply": Enums.ItemCategory.SUPPLY, "valuable": Enums.ItemCategory.VALUABLE,
}
## Modifier words of a stat part (`dex:0.1:pct`).
const MOD_TYPES := {
	"flat": Enums.StatModType.FLAT, "pct": Enums.StatModType.PERCENT_ADD, "mult": Enums.StatModType.PERCENT_MULT,
}
## Addition (milestone 17 step 2, DECISIONS AT6, AT16): words of the `attribute` column of slots.tsv, the attribute a
## weapon type's strikes scale with (EquippableFacet.attribute); `-` (AUTO) for every type that is no worn weapon.
const ATTRIBUTES := {"str": Enums.Scaling.STRENGTH, "dex": Enums.Scaling.DEXTERITY}
## Addition (milestone 22 step 4, DECISIONS LV16; ARCHITECTURE §41.7): words of the `weight` column of slots.tsv, a
## striking weapon type's weight class (EquippableFacet.weight_class, GearRules.Weight).
const WEIGHTS := {"light": GearRules.Weight.LIGHT, "medium": GearRules.Weight.MEDIUM, "heavy": GearRules.Weight.HEAVY}
## Addition (LV17): words of the `requires` column, the attribute a worn type needs
## (EquippableFacet.requirement_attribute; `-` for jewellery, which needs the level only). A weapon's is its first
## grade's.
const REQUIRES := {"str": Enums.Scaling.STRENGTH, "dex": Enums.Scaling.DEXTERITY, "int": Enums.Scaling.INTELLECT}
## Addition (LV18): the attribute words of a `grades` cell (`str:A`, `str:C; dex:C`).
const GRADE_ATTRIBUTES := {"str": Enums.Scaling.STRENGTH, "dex": Enums.Scaling.DEXTERITY,
	"int": Enums.Scaling.INTELLECT}
## Addition (LV16): the gear's rules, read for a base's Basic Attack and Max Health.
const GEAR_RULES := "res://data/items/gear_rules.tres"
## A two-handed base counts this share of its power when its value is placed (the proposal's §10.2).
const TWO_HANDED_POWER := 0.8
## The band row that holds the values.
const VALUE_BAND := "value"
## The band that measures an item by its spell's mana cost (a tome's, a wand's, a curio's; CU57).
const SPELL_BAND := "spell"
## The pools the bases join (step 4, CU17, CU61): the loose chest (the biomes', the shrine's), the hoard chest and the
## Market's goods.
const CHEST_POOL := "res://data/entities/prop_chest.tres"
const HOARD_POOL := "res://data/entities/prop_hoard.tres"
const GOODS_POOL := "res://data/market/market_rules.tres"


## Builds every row of the table into [param ctx], then joins every base to its pools (step 4, CU17, CU61).
static func build(ctx: TablesContext) -> void:
	var setup := read_setup(ctx)
	var rows := Reader.read(TABLE, ctx.errors)
	ctx.rows_read += rows.size()
	var built: Array[ItemDef] = []
	for row: Dictionary in rows:
		var item := item_of(ctx, row, setup)
		if item == null:
			continue
		var where := Reader.where(row)
		# The row's own passives are built here (no file yet); a `passive:<id>` one is content already.
		if item.equippable() != null:
			for passive: PassiveDef in item.equippable().granted_passives:
				if passive.resource_path.is_empty():
					ctx.add(passive, "passives", TABLE, where)
		ctx.add(item, "items", TABLE, where)
		built.append(item)
	# The ids each pool holds, by the pool array's owner, read once (a pool has hundreds of entries).
	var ids := {}
	for item: ItemDef in built:
		_join_pools(ctx, item, ids)
	# BE phase B2 (GDD §9): BE's item content of M3a.
	BeItems.build(ctx)


## Whether [param item] joins the loose chest's pool (and so the shrine's and the altars' gear): every base but a
## Legendary (CU15, CU17).
static func in_chest_pool(item: ItemDef) -> bool:
	return item.rarity != Enums.Rarity.LEGENDARY


## Whether [param item] joins the hoard chest's pool: every base of Uncommon and better, Legendary included (G30, MK3).
static func in_hoard_pool(item: ItemDef) -> bool:
	return item.rarity >= Enums.Rarity.UNCOMMON


## Whether [param item] joins the Market's goods pool: weapons, armor, jewels and arcana, never a Legendary; supplies
## keep the Market's five supply rows and valuables are only sold (CU16, X7).
static func in_goods_pool(item: ItemDef) -> bool:
	return item.rarity != Enums.Rarity.LEGENDARY and item.category in [Enums.ItemCategory.WEAPON,
		Enums.ItemCategory.ARMOR, Enums.ItemCategory.JEWELLERY, Enums.ItemCategory.ARCANA]


# Registers [param item]'s pool appends (CU17: after the entries already there, in table order, never a reorder).
# [param ids] caches each pool's ids by its resource's instance id.
static func _join_pools(ctx: TablesContext, item: ItemDef, ids: Dictionary) -> void:
	var listed := func(res: Resource, pool: Array) -> bool:
		var key := res.get_instance_id()
		if not ids.has(key):
			var held := {}
			for d: ItemDef in pool:
				if d != null:
					held[d.id] = true
			ids[key] = held
		return (ids[key] as Dictionary).has(item.id)
	if in_chest_pool(item):
		ctx.pool(CHEST_POOL, "the chest holds %s" % item.id,
			func(res: Resource) -> bool: return listed.call(res, (res as EntityTemplate).loot_pool),
			func(res: Resource) -> void: (res as EntityTemplate).loot_pool.append(item))
	if in_hoard_pool(item):
		ctx.pool(HOARD_POOL, "the hoard holds %s" % item.id,
			func(res: Resource) -> bool: return listed.call(res, (res as EntityTemplate).loot_pool),
			func(res: Resource) -> void: (res as EntityTemplate).loot_pool.append(item))
	if in_goods_pool(item):
		ctx.pool(GOODS_POOL, "the Market sells %s" % item.id,
			func(res: Resource) -> bool: return listed.call(res, (res as MarketRules).goods_pool),
			func(res: Resource) -> void: (res as MarketRules).goods_pool.append(item))


## The three small tables every row reads: [code]{"types": {type: Dictionary}, "makes": {make: Array[Dictionary]},
## "bands": {band: {"stat": StatDef or null, "weights": Array, "ranges": Array[Vector2]}}, "dolls": {path: item
## id}}[/code]; a band's "stat" is the first stat it measures and "weights" every [code][StatDef, weight][/code]
## pair (milestone 17 step 2: `maxhp; armor:2`); the dolls are the hand-owned items' layers, which the bases never
## wear (CU53).
static func read_setup(ctx: TablesContext) -> Dictionary:
	var bands := {}
	for row: Dictionary in Reader.read(BANDS, ctx.errors):
		ctx.rows_read += 1
		var where := Reader.where(row)
		var weights := _band_stats(ctx, Reader.cell(row, "stat"), where)
		var ranges: Array[Vector2] = []
		for word: String in RARITY_WORDS:
			ranges.append(_range(ctx, Reader.cell(row, word), where))
		bands[Reader.cell(row, "band")] = {"stat": null if weights.is_empty() else weights[0][0],
			"weights": weights, "ranges": ranges}
	if not bands.has(VALUE_BAND):
		ctx.errors.append("%s: no '%s' row" % [BANDS, VALUE_BAND])
	var makes := {}
	for row: Dictionary in Reader.read(MAKES, ctx.errors):
		ctx.rows_read += 1
		makes[Reader.cell(row, "make")] = stats_of(ctx, Reader.cell(row, "stats"), Reader.where(row))
	var types := {}
	for row: Dictionary in Reader.read(SLOTS, ctx.errors):
		ctx.rows_read += 1
		var type := _type_of(ctx, row, bands)
		if not type.is_empty():
			types[Reader.cell(row, "type")] = type
	var dolls := {}
	for id: StringName in ctx.index:
		var item := ctx.index[id] as ItemDef
		if item != null and item.doll_texture != null and ctx.files.has(id) \
				and not TablesContext._is_generated_file(String(ctx.files[id])):
			dolls[item.doll_texture.resource_path] = id
	var gear := load(GEAR_RULES) as GearRules
	if gear == null:
		ctx.errors.append("%s: the gear rules are missing" % GEAR_RULES)
	return {"types": types, "makes": makes, "bands": bands, "dolls": dolls, "gear": gear}


## The item of one [param row] (a Dictionary as the reader returns it) with [param setup] from [method read_setup],
## or null when the row is unusable; its problems go to the context.
static func item_of(ctx: TablesContext, row: Dictionary, setup: Dictionary) -> ItemDef:
	var where := Reader.where(row)
	var type_key := Reader.cell(row, "type")
	if not (setup["types"] as Dictionary).has(type_key):
		ctx.errors.append("%s: unknown type '%s' (slots.tsv)" % [where, type_key])
		return null
	var type: Dictionary = setup["types"][type_key]
	var rarity := RARITY_WORDS.find(Reader.cell(row, "rarity"))
	if rarity < 0:
		ctx.errors.append("%s: rarity must be one of %s" % [where, ", ".join(RARITY_WORDS)])
		return null
	var item := ItemDef.new()
	item.id = StringName(Reader.cell(row, "id"))
	item.display_name = Reader.cell(row, "name")
	item.description = Reader.cell(row, "description")
	item.icon = ctx.tex(Reader.cell(row, "icon"), where)
	if item.icon == null:
		ctx.errors.append("%s: %s needs an icon" % [where, item.id])
	item.rarity = rarity as Enums.Rarity
	item.type_name = String(type["word"])
	item.category = type["category"]
	var skill_id := Reader.cell(row, "skill")
	var skill: SkillDef = null
	if not skill_id.is_empty():
		skill = ctx.def(StringName(skill_id), &"SkillDef", where) as SkillDef
	if not String(type["use"]).is_empty():
		_use_item(ctx, row, item, type, skill, where)
		var value_cell := Reader.cell(row, "value")
		item.value = ctx.whole(row, "value", 0) if not value_cell.is_empty() \
			else value_of(item, type, setup["bands"])
		return item
	if not Reader.cell(row, "mana").is_empty():
		ctx.errors.append("%s: %s is worn: its spell keeps its own mana cost" % [where, item.id])
	var equip := EquippableFacet.new()
	equip.category = type["slot"]
	equip.attribute = int(type["attribute"])
	var skills: Array[SkillDef] = []
	skills.assign(type["skills"])
	if skill != null:
		skills.append(skill)
	equip.granted_skills = skills
	var parts: Array[Dictionary] = []
	parts.append_array((type["stats"] as Array)[rarity])
	var make := Reader.cell(row, "make")
	if not make.is_empty():
		if not (setup["makes"] as Dictionary).has(make):
			ctx.errors.append("%s: unknown make '%s' (makes.tsv)" % [where, make])
		else:
			parts.append_array(setup["makes"][make])
	parts.append_array(stats_of(ctx, Reader.cell(row, "stats"), where))
	equip.granted_stats = _grants(parts)
	equip.granted_passives = _passives(ctx, Reader.cell(row, "passives"), item, where)
	var facets: Array[ItemFacet] = [equip]
	item.facets = facets
	_doll(ctx, row, item, equip.category, setup["dolls"], where)
	var value_text := Reader.cell(row, "value")
	item.value = ctx.whole(row, "value", 0) if not value_text.is_empty() \
		else value_of(item, type, setup["bands"])
	# Milestone 22 step 4 (DECISIONS LV16 to LV19): the quality's fields, then the Basic numbers (the value above keeps
	# reading the type's rarity cells, so no price moves).
	_gear_fields(ctx, row, equip, type, where)
	equip.granted_stats = _grants(basic_parts(parts, type, rarity, setup.get("gear") as GearRules))
	return item


## Addition (milestone 22 step 4, DECISIONS LV16, LV19; ARCHITECTURE §41.7): [param parts] with the type's main part
## replaced by its Basic number, first: a striking weapon type's Attack part by ItemQuality.attack_for at Basic (its
## weight's and the rarity's factors: light 2 or 3, medium 3 or 4, heavy 4 or 5), an armor type's Max Health part by
## ItemQuality.health_for of its `health` basis (the type's former Uncommon number, the step-1 reference gear) and the
## rarity's factor. A make's or a row's own part of the stat stays on top as a flat extra (summed into the same grant).
## The type's rarity cells still place the value ([method value_of]), so prices are unchanged. Step 5 (LV22): a
## launcher's Attack is a striking weapon's, and a magic staff's (`spell`) Spell Power the medium weight's Attack.
static func basic_parts(parts: Array[Dictionary], type: Dictionary, rarity: int, gear: GearRules) -> Array[Dictionary]:
	if gear == null:
		return parts
	var type_parts: Array = (type["stats"] as Array)[rarity]
	var main_stat := ""
	var main_value := 0.0
	if int(type.get("weight", 0)) > 0:
		main_stat = "stat.attack"
		main_value = float(ItemQuality.attack_for(0, int(type["weight"]), rarity, gear))
	elif bool(type.get("spell", false)):
		# Milestone 22 step 5 (DECISIONS LV22): a staff's Spell Power is its quality's Attack (a medium weight's).
		main_stat = "stat.spell_power"
		main_value = float(ItemQuality.attack_for(0, GearRules.Weight.MEDIUM, rarity, gear))
	elif float(type.get("health", 0.0)) > 0.0:
		main_stat = "stat.maxhp"
		main_value = float(ItemQuality.health_for(0, float(type["health"]), rarity, gear))
	if main_stat.is_empty():
		return parts
	var out: Array[Dictionary] = []
	var stat: StatDef = null
	var dropped := false
	for part: Dictionary in parts:
		var own := String((part["stat"] as StatDef).id) == main_stat and int(part["mode"]) == Enums.StatModType.FLAT
		if own:
			stat = part["stat"]
		if own and not dropped and type_parts.has(part):
			dropped = true
			continue
		out.append(part)
	if stat == null:
		stat = load("res://data/stats/%s.tres" % main_stat.replace(".", "_")) as StatDef
	out.push_front({"stat": stat, "value": main_value, "mode": Enums.StatModType.FLAT})
	return out


# Milestone 22 step 4 (DECISIONS LV16 to LV18): a worn base's weight class, requirement, grades (the row's `grades`
# cell overrides its type's) and Max Health basis; a graded weapon's AT6 attribute mirrors its first grade.
static func _gear_fields(ctx: TablesContext, row: Dictionary, equip: EquippableFacet, type: Dictionary,
		where: String) -> void:
	equip.weight_class = int(type.get("weight", 0))
	equip.health_basis = float(type.get("health", 0.0))
	equip.spell_power_main = bool(type.get("spell", false))
	var pairs: Array = type.get("grades", [])
	var own := Reader.cell(row, "grades")
	if not own.is_empty():
		pairs = _grades_of(ctx, own, where)
	var attributes := PackedInt32Array()
	var letters := PackedInt32Array()
	for pair: Vector2i in pairs:
		attributes.append(pair.x)
		letters.append(pair.y)
	equip.grade_attributes = attributes
	equip.grades = letters
	equip.requirement_attribute = int(type.get("requires", Enums.Scaling.NONE))
	if not attributes.is_empty():
		equip.requirement_attribute = attributes[0]
		if equip.attribute != Enums.Scaling.AUTO and equip.attribute != attributes[0]:
			ctx.errors.append("%s: the first grade's attribute must be the type's attribute" % where)


# Milestone 22 step 4 (DECISIONS LV18): the pairs of a `grades` cell (`str:A; dex:D`): Vector2i(Enums.Scaling,
# Enums.Grade) each; empty for `-`.
static func _grades_of(ctx: TablesContext, text: String, where: String) -> Array:
	var out: Array = []
	for part: Dictionary in Reader.parts(text):
		var args: PackedStringArray = part["args"]
		var word := String(part["name"])
		var grade := Enums.grade_from_letter(args[0]) if args.size() == 1 else -1
		if not GRADE_ATTRIBUTES.has(word) or grade < 0:
			ctx.errors.append("%s: a grade reads str|dex|int:<S to E>, not '%s'" % [where, word])
			continue
		out.append(Vector2i(int(GRADE_ATTRIBUTES[word]), grade))
	if out.size() > 2:
		ctx.errors.append("%s: a weapon has one or two grades" % where)
	return out


## The value of [param item] placed in its rarity's band by its power: the stats [param type]'s band measures (its
## flat grants times each stat's weight, [method band_power]), times [constant TWO_HANDED_POWER] for a two-handed
## base, against the band's range for the rarity (the proposal's §10.2); the band's low value when the type has no
## band or the range is a point.
static func value_of(item: ItemDef, type: Dictionary, bands: Dictionary) -> int:
	var rarity := int(item.rarity)
	var values: Vector2 = (bands[VALUE_BAND]["ranges"] as Array)[rarity] if bands.has(VALUE_BAND) else Vector2.ZERO
	var band_key := String(type.get("band", ""))
	var by_spell := band_key == SPELL_BAND and bands.has(band_key)
	if not by_spell and (not bands.has(band_key) or bands[band_key]["stat"] == null):
		return roundi(values.x)
	var span: Vector2 = (bands[band_key]["ranges"] as Array)[rarity]
	var power := spell_power_of(item) if by_spell else band_power(item, bands[band_key])
	var t := 0.0
	if span.y > span.x:
		t = clampf((power - span.x) / (span.y - span.x), 0.0, 1.0)
	return roundi(values.x + (values.y - values.x) * t)


## The power of an item measured by the `spell` band (CU57): the mana cost of the spell it teaches or casts; 0
## without one.
static func spell_power_of(item: ItemDef) -> float:
	var spell := spell_of(item)
	return float(spell.mana_cost) if spell != null else 0.0


## The spell [param item] teaches (a tome) or casts (a wand, a curio, a consumable), or the last skill it grants when
## worn (a staff's or a rod's spell); null when none.
static func spell_of(item: ItemDef) -> SkillDef:
	if item == null:
		return null
	var teaches := item.facet(TeachesSkillFacet) as TeachesSkillFacet
	if teaches != null:
		return teaches.skill
	var usable := item.facet(UsableFacet) as UsableFacet
	if usable != null:
		return usable.use_skill
	var equip := item.equippable()
	if equip != null and not equip.granted_skills.is_empty():
		return equip.granted_skills[equip.granted_skills.size() - 1]
	return null


## The power of [param item] measured by [param stat]: the sum of its flat grants of the stat, times
## [constant TWO_HANDED_POWER] when it takes both hands.
static func power_of(item: ItemDef, stat: StatDef) -> float:
	var equip := item.equippable()
	if equip == null or stat == null:
		return 0.0
	var power := _flat_sum(equip, stat)
	if equip.category == Enums.SlotCategory.TWO_HANDED:
		power *= TWO_HANDED_POWER
	return power


## Addition (milestone 17 step 2, ARCHITECTURE §36.7): the power of [param item] by [param band] (a band of
## [method read_setup]): the sum of its flat grants of each stat the band measures times that stat's weight (a
## chest piece's Max Health plus 2 a point of Armor), times [constant TWO_HANDED_POWER] when it takes both hands.
static func band_power(item: ItemDef, band: Dictionary) -> float:
	var equip := item.equippable() if item != null else null
	if equip == null:
		return 0.0
	var power := 0.0
	for pair: Array in band.get("weights", []):
		power += _flat_sum(equip, pair[0] as StatDef) * float(pair[1])
	if equip.category == Enums.SlotCategory.TWO_HANDED:
		power *= TWO_HANDED_POWER
	return power


# The sum of [param equip]'s flat grants of [param stat].
static func _flat_sum(equip: EquippableFacet, stat: StatDef) -> float:
	var total := 0.0
	if stat == null:
		return total
	for grant: StatGrant in equip.granted_stats:
		if grant.stat == stat and grant.mod_type == Enums.StatModType.FLAT:
			total += grant.value
	return total


## The stat parts of a compound cell ("attack:2; dex:-1; str:0.1:pct"): [code]{"stat": StatDef, "value": float,
## "mode": Enums.StatModType}[/code] each, in order.
static func stats_of(ctx: TablesContext, text: String, where: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for part: Dictionary in Reader.parts(text):
		var args: PackedStringArray = part["args"]
		if args.is_empty() or args.size() > 2:
			ctx.errors.append("%s: a stat reads <stat>:<value>[:pct|mult], not '%s'" % [where, part["name"]])
			continue
		var mode_word := args[1] if args.size() > 1 else "flat"
		if not MOD_TYPES.has(mode_word):
			ctx.errors.append("%s: unknown stat modifier kind '%s'" % [where, mode_word])
			continue
		var stat := _stat(ctx, String(part["name"]), where)
		if stat != null:
			out.append({"stat": stat, "value": ctx.num(args[0], where), "mode": MOD_TYPES[mode_word]})
	return out


# The stat grants of [param parts]: one per stat and modifier kind (summed, in first-seen order), none that sums to 0.
static func _grants(parts: Array[Dictionary]) -> Array[StatGrant]:
	var order: Array[String] = []
	var sums := {}
	var first := {}
	for part: Dictionary in parts:
		var key := "%s|%d" % [(part["stat"] as StatDef).id, int(part["mode"])]
		if not sums.has(key):
			order.append(key)
			sums[key] = 0.0
			first[key] = part
		sums[key] = float(sums[key]) + float(part["value"])
	var out: Array[StatGrant] = []
	for key: String in order:
		if is_zero_approx(float(sums[key])):
			continue
		var grant := StatGrant.new()
		grant.stat = first[key]["stat"]
		grant.value = sums[key]
		grant.mod_type = first[key]["mode"]
		out.append(grant)
	return out


# The passives of a `passives` cell, each a definition of its own named after [param item] (passive.<item stem>,
# then _2, _3...): `brand:<element>:<amount>`, `brand:cond=<condition>:<stacks>`, `resist:<element>|all:<fraction>`,
# `guard:<amount>`, `regen:<amount>:<every>`, `factor:<percent>`, `frenzy:<condition>:<stacks>`, `vampiric:<amount>`,
# `thorns:<amount>` (step 4, CU60); or `passive:<id>`,
# an existing passive granted as it is.
static func _passives(ctx: TablesContext, text: String, item: ItemDef, where: String) -> Array[PassiveDef]:
	var out: Array[PassiveDef] = []
	for part: Dictionary in Reader.parts(text):
		var args: PackedStringArray = part["args"]
		var named: Dictionary = part["named"]
		var word := String(part["name"])
		if word == "passive":
			var existing := ctx.def(StringName(args[0] if args.size() > 0 else ""), &"PassiveDef", where) as PassiveDef
			if existing != null:
				out.append(existing)
			continue
		var passive: PassiveDef = null
		match word:
			"brand":
				var brand := BrandPassive.new()
				if named.has("cond"):
					brand.condition = ctx.def(StringName(String(named["cond"])), &"ConditionDef", where) as ConditionDef
				elif args.size() > 0:
					brand.element = ctx.element(args[0], where)
				var amount_at := 0 if named.has("cond") else 1
				brand.amount = int(ctx.num(args[amount_at] if args.size() > amount_at else "", where))
				passive = brand
			"resist":
				var resist := ResistPassive.new()
				var short := args[0] if args.size() > 0 else ""
				if short != "all":
					resist.element = ctx.element(short, where)
				resist.amount = ctx.num(args[1] if args.size() > 1 else "", where)
				passive = resist
			"guard":
				var guard := GuardPassive.new()
				guard.amount = int(ctx.num(args[0] if args.size() > 0 else "", where))
				passive = guard
			"regen":
				var regen := RegenPassive.new()
				regen.amount = int(ctx.num(args[0] if args.size() > 0 else "", where))
				regen.every = int(ctx.num(args[1] if args.size() > 1 else "", where))
				passive = regen
			"factor":
				var factor := DamageFactorPassive.new()
				factor.percent = int(ctx.num(args[0] if args.size() > 0 else "", where))
				passive = factor
			"frenzy":
				var frenzy := FrenzyPassive.new()
				frenzy.condition = ctx.def(StringName(args[0] if args.size() > 0 else ""), &"ConditionDef",
					where) as ConditionDef
				frenzy.stacks = int(ctx.num(args[1] if args.size() > 1 else "1", where))
				passive = frenzy
			"vampiric":
				var vampiric := VampiricPassive.new()
				vampiric.amount = int(ctx.num(args[0] if args.size() > 0 else "", where))
				passive = vampiric
			"thorns":
				var thorns := ThornsPassive.new()
				thorns.amount = int(ctx.num(args[0] if args.size() > 0 else "", where))
				passive = thorns
			_:
				ctx.errors.append("%s: unknown passive '%s'" % [where, word])
				continue
		var stem := "passive." + String(item.id).replace(".", "_")
		passive.id = StringName(stem if out.is_empty() else "%s_%d" % [stem, out.size() + 1])
		passive.display_name = item.display_name
		passive.description = item.description
		out.append(passive)
	return out


# The facets of an item that is not worn (CU57), by its type's use word: a tome teaches [param skill]; a wand (or a
# curio) casts it for the row's `mana` (empty: the spell's own cost) and is never used up; a potion, a scroll, a
# throwing stack or a food stacks to the type's `stack` and is used up by its cast; a valuable only stacks. A row
# that is not worn has no make, stats, passives or doll layer.
static func _use_item(ctx: TablesContext, row: Dictionary, item: ItemDef, type: Dictionary, skill: SkillDef,
		where: String) -> void:
	var use := String(type["use"])
	for column: String in ["make", "doll", "stats", "passives"]:
		if not Reader.cell(row, column).is_empty():
			ctx.errors.append("%s: %s is not worn: no %s" % [where, item.id, column])
	if use != "valuable" and use != "box" and skill == null:
		ctx.errors.append("%s: %s needs a skill to %s" % [where, item.id, "teach" if use == "book" else "cast"])
	if (use == "valuable" or use == "box") and skill != null:
		ctx.errors.append("%s: %s is a %s: it casts nothing" % [where, item.id, use])
	if use != "wand" and not Reader.cell(row, "mana").is_empty():
		ctx.errors.append("%s: only a wand or a curio has a mana cost" % where)
	var facets: Array[ItemFacet] = []
	if STACKING_USES.has(use):
		var stack := StackableFacet.new()
		stack.max_stack = int(type["stack"])
		facets.append(stack)
	match use:
		"book":
			var teaches := TeachesSkillFacet.new()
			teaches.skill = skill
			facets.append(teaches)
		"wand":
			var wand := UsableFacet.new()
			wand.use_skill = skill
			wand.consume_on_use = false
			facets.append(wand)
			var cost := ManaCostFacet.new()
			cost.cost = ctx.whole(row, "mana", skill.mana_cost if skill != null else 0)
			facets.append(cost)
		"potion", "scroll", "throw", "food":
			var usable := UsableFacet.new()
			usable.use_skill = skill
			facets.append(usable)
		"box":
			# DECISIONS UL20: a box holds one item (its count is the facet's; boxes of more come later).
			facets.append(BoxFacet.new())
	item.facets = facets


# Sets the doll layer of [param item] from the row's `doll` cell: required for every wearable but jewellery, from its
# slot's doll folder (P4), and never a hand-owned item's layer (CU53).
static func _doll(ctx: TablesContext, row: Dictionary, item: ItemDef, slot: Enums.SlotCategory, dolls: Dictionary,
		where: String) -> void:
	var rel := Reader.cell(row, "doll")
	if not DOLL_FOLDERS.has(slot):
		if not rel.is_empty():
			ctx.errors.append("%s: %s is jewellery: DCSS draws no doll layer for it" % [where, item.id])
		return
	if rel.is_empty():
		ctx.errors.append("%s: %s needs a doll layer (P4)" % [where, item.id])
		return
	if not rel.begins_with(String(DOLL_FOLDERS[slot])):
		ctx.errors.append("%s: %s's doll layer must come from %s" % [where, item.id, DOLL_FOLDERS[slot]])
	item.doll_texture = ctx.tex(rel, where)
	if item.doll_texture != null and dolls.has(item.doll_texture.resource_path):
		ctx.errors.append("%s: the doll layer %s is %s's (CU53)" % [where, rel, dolls[item.doll_texture.resource_path]])


static func _type_of(ctx: TablesContext, row: Dictionary, bands: Dictionary) -> Dictionary:
	var where := Reader.where(row)
	var slot_word := Reader.cell(row, "slot")
	var category_word := Reader.cell(row, "category")
	if not SLOT_WORDS.has(slot_word) and not USE_WORDS.has(slot_word):
		ctx.errors.append("%s: unknown slot '%s'" % [where, slot_word])
		return {}
	if not CATEGORIES.has(category_word):
		ctx.errors.append("%s: category must be one of %s, not '%s'" % [where, ", ".join(CATEGORIES.keys()),
			category_word])
		return {}
	var use := slot_word if USE_WORDS.has(slot_word) else ""
	var stack := ctx.whole(row, "stack", 1)
	if not use.is_empty() and STACKING_USES.has(use) == Reader.cell(row, "stack").is_empty():
		ctx.errors.append("%s: a %s %s a stack size" % [where, use, "needs" if STACKING_USES.has(use) else "has no"])
	var band := Reader.cell(row, "band")
	if not band.is_empty() and not bands.has(band):
		ctx.errors.append("%s: unknown band '%s' (bands.tsv)" % [where, band])
	var skills: Array[SkillDef] = []
	for id: String in Reader.cell(row, "skills").split(",", false):
		var skill := ctx.def(StringName(id.strip_edges()), &"SkillDef", where) as SkillDef
		if skill != null:
			skills.append(skill)
	var stats: Array = []
	for word: String in RARITY_WORDS:
		stats.append(stats_of(ctx, Reader.cell(row, word), where))
	if not use.is_empty() and (not skills.is_empty() or stats.any(func(s: Array) -> bool: return not s.is_empty())):
		ctx.errors.append("%s: a %s type is not worn: no skills or stats" % [where, use])
	# Milestone 17 step 2 (AT6, AT16): a worn weapon type with a strike or a shot (its skills) names the attribute they
	# scale with; nothing else does (a magic staff strikes with nothing of its own: its holder strikes with Strength).
	var attribute_word := Reader.cell(row, "attribute")
	var striker: bool = use.is_empty() and int(CATEGORIES[category_word]) == Enums.ItemCategory.WEAPON \
		and not skills.is_empty()
	if not attribute_word.is_empty() and not ATTRIBUTES.has(attribute_word):
		ctx.errors.append("%s: attribute must be str, dex or -, not '%s'" % [where, attribute_word])
	elif striker and attribute_word.is_empty():
		ctx.errors.append("%s: a weapon type with a strike or a shot needs its attribute (str or dex)" % where)
	elif not striker and not attribute_word.is_empty():
		ctx.errors.append("%s: only a weapon type with a strike or a shot has an attribute" % where)
	# Milestone 22 step 4 (DECISIONS LV16 to LV18): the weight of a weapon with a strike (step 5, LV22: a launcher's shot
	# too, launchers being weapons), the attribute a worn type needs, a weapon's grades and an armor type's Max Health
	# basis.
	var weight_word := Reader.cell(row, "weight")
	if not weight_word.is_empty() and not WEIGHTS.has(weight_word):
		ctx.errors.append("%s: weight must be light, medium, heavy or -, not '%s'" % [where, weight_word])
	elif striker and weight_word.is_empty():
		ctx.errors.append("%s: a weapon type with a strike or a shot needs its weight" % where)
	elif not striker and not weight_word.is_empty():
		ctx.errors.append("%s: only a weapon type with a strike or a shot has a weight" % where)
	# Milestone 22 step 5 (LV22): `spell` yes, a magic staff, whose first Spell Power is its quality's Attack.
	var spell_main := ctx.yes(row, "spell")
	if spell_main and (striker or int(CATEGORIES[category_word]) != Enums.ItemCategory.WEAPON):
		ctx.errors.append("%s: only a weapon type without a strike (a magic staff) has its Spell Power by quality" % where)
	var requires_word := Reader.cell(row, "requires")
	if not requires_word.is_empty() and not REQUIRES.has(requires_word):
		ctx.errors.append("%s: requires must be str, dex, int or -, not '%s'" % [where, requires_word])
	var grades := _grades_of(ctx, Reader.cell(row, "grades"), where)
	if striker and grades.is_empty():
		ctx.errors.append("%s: a weapon type with a strike or a shot needs its grades" % where)
	elif not striker and not grades.is_empty():
		ctx.errors.append("%s: only a weapon type with a strike or a shot has grades" % where)
	var health_text := Reader.cell(row, "health")
	var health := ctx.num(health_text, where) if not health_text.is_empty() else 0.0
	if health > 0.0 and int(CATEGORIES[category_word]) != Enums.ItemCategory.ARMOR:
		ctx.errors.append("%s: only an armor type has a Max Health basis" % where)
	return {"word": Reader.cell(row, "word"), "slot": SLOT_WORDS.get(slot_word, -1), "use": use,
		"category": CATEGORIES[category_word], "band": band, "skills": skills, "stats": stats, "stack": stack,
		"attribute": ATTRIBUTES.get(attribute_word, Enums.Scaling.AUTO), "weight": int(WEIGHTS.get(weight_word, 0)),
		"requires": int(REQUIRES.get(requires_word, Enums.Scaling.NONE)), "grades": grades, "health": health,
		"spell": spell_main}


# Milestone 17 step 2 (ARCHITECTURE §36.7): the stats a band's `stat` cell measures, `<stat>[:<weight>]` parts
# separated by `;` (a weight of 1 when left out): [code][StatDef, weight][/code] pairs, in order; empty for `-`.
static func _band_stats(ctx: TablesContext, text: String, where: String) -> Array:
	var out: Array = []
	for part: Dictionary in Reader.parts(text):
		var args: PackedStringArray = part["args"]
		if args.size() > 1:
			ctx.errors.append("%s: a band stat reads <stat>[:<weight>], not '%s'" % [where, part["name"]])
			continue
		var stat := _stat(ctx, String(part["name"]), where)
		if stat != null:
			out.append([stat, ctx.num(args[0], where) if args.size() == 1 else 1.0])
	return out


static func _stat(ctx: TablesContext, short: String, where: String) -> StatDef:
	return ctx.stat(short, where)


# "14..24" -> Vector2(14, 24); a single number is a point; empty is (0, 0).
static func _range(ctx: TablesContext, text: String, where: String) -> Vector2:
	if text.is_empty():
		return Vector2.ZERO
	var bits := text.split("..")
	if bits.size() == 1:
		var point := ctx.num(bits[0], where)
		return Vector2(point, point)
	if bits.size() != 2:
		ctx.errors.append("%s: a range reads <low>..<high>, not '%s'" % [where, text])
		return Vector2.ZERO
	return Vector2(ctx.num(bits[0], where), ctx.num(bits[1], where))
