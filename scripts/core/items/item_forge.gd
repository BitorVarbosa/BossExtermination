class_name ItemForge
extends RefCounted
## Builds a rolled or upgraded item's own definition and rolls an item's properties (DECISIONS SM2, SM3, SM5, SM11,
## SM15, SM16; ARCHITECTURE §26.3). Never instantiated.
##
## Content items are shared and never changed (CLAUDE.md rule 4), so an item with properties or a smith level is a new
## ItemDef made once, when it is rolled at spawn or read from its save record: it copies the base item (the same id,
## rarity, art, category and other facets), takes its own name and value, and replaces the base's EquippableFacet with
## one that grants the base's skills, stats and passives, then each property's stat or passive and the level's bonus.
## Everything that passes an ItemDef around (the bag, the equipment, piles, the Market's prices, tooltips) then sees the
## whole item; the save keeps the base id with ItemMods' record keys.
##
## Draws (SM5, on the floor's props:<f> stream, one gear item after another in spawn order): one [code]chance[/code]
## when the rarity's extra chance lies strictly between 0 and 1; then one [code]pick_weighted[/code] over every
## property allowed on the item for one property, or one over the allowed prefixes and one over the allowed suffixes
## for two. Addition (milestone 22 step 4, DECISIONS LV19): for three, a third [code]pick_weighted[/code] over every
## allowed property not taken yet. No draw for an item that is not gear, nor without rules or a stream.
##
## Addition (milestone 22 step 4, DECISIONS LV16 to LV19; ARCHITECTURE §41.4): with the smith's rules' GearRules, an
## item's numbers follow its quality (ItemMods.quality; the content item is its Basic form):
## - a striking weapon's first Attack grant becomes ItemQuality.attack_for at the quality, and an armor piece's first
##   Max Health grant ItemQuality.health_for (each keeps what its make or row added on top at Basic, as a flat extra);
## - every positive attribute grant (Strength, Dexterity, Intellect, Willpower, Vitality) of the base and of its
##   properties gains ItemQuality.attribute_bonus (a point every two qualities);
## - a flat property (its PropertyDef.share_percent: Sharp, Sturdy, Vampiric, Thorns, the element brands...) is a share
##   of its basis at the quality: the item's own Attack (Max Health) when it has one, else the quality's unit, at
##   least 1;
## - a Legendary's own powers (its element brand, vampiric heal, guard) grow to GearRules.legendary_share of their basis
##   (the guard a quarter of it), never below the base's own number;
## - the item's damage factors (its own and of Slaying's) add together, up to its rarity's cap, into one factor;
## - a smith level adds SmithRules.level_percent of the base stat at the quality (the item's Attack or Max Health);
## - from step 5 (LV22), a magic staff's first Spell Power grant (EquippableFacet.spell_power_main) is the quality's
##   Attack at a medium weight ([method spell_power_at]); a launcher's Attack grows as a weapon's (its type's weight);
## - everything else (armor points, Evasion, crits, resistances, regeneration, robes' and hats' Spell Power, every Max
##   Mana) stays as the base has it.
## Without GearRules every number is as before (multiplied factors, SM8's flat level bonus).

# The value percents when no rules are at hand (SM11's numbers), so a record read without the rules keeps a sane price.
const _TIER_PERCENT := 15
const _LEVEL_PERCENT := 10
## Addition (LV19): the attribute stats whose grants gain a point every two qualities.
const ATTRIBUTE_IDS: Array[StringName] = [&"stat.str", &"stat.dex", &"stat.int", &"stat.wil", &"stat.vit"]
## Addition (milestone 22 step 5, LV22): the Spell Power stat a magic staff's first grant grows (spell_power_main).
const SPELL_POWER_ID := &"stat.spell_power"
## Addition (LV19): a Legendary's guard grows to this share of [member GearRules.legendary_share] (a quarter): a hit
## taken loses a share of the item's Max Health basis, so a full share would make a wearer invincible at low levels.
const GUARD_SHARE := 0.25


## The item [param base] with [param mods]: [param base] itself (its content item) when [param mods] is null or plain;
## otherwise a new ItemDef (see the class description). [param rules] gives the value percents and the level's stat
## (null: SM11's percents and no level bonus) and, through SmithRules.gear, the quality's numbers.
static func forge(base: ItemDef, mods: ItemMods, rules: SmithRules) -> ItemDef:
	if base == null:
		return null
	var origin := base.base()
	if mods == null or mods.is_plain():
		return origin
	var item := ItemDef.new()
	item.id = origin.id
	item.display_name = name_for(origin, mods, rules)
	item.description = origin.description
	item.icon = origin.icon
	item.rarity = origin.rarity
	item.type_name = origin.type_name
	item.is_currency = origin.is_currency
	item.world_texture = origin.world_texture
	item.doll_texture = origin.doll_texture
	item.value = value_for(origin, mods, rules)
	item.category = origin.category
	item.base_item = origin
	item.mods = mods
	var base_facet := origin.equippable()
	var facets: Array[ItemFacet] = []
	for facet: ItemFacet in origin.facets:
		if facet != null and facet == base_facet:
			facets.append(_forged_facet(base_facet, origin, mods, rules, item.display_name))
		else:
			facets.append(facet)
	item.facets = facets
	return item


## Addition (LV16, LV20): [param def] at quality [param q], its properties and level kept ([param def] itself when it
## already is; the content item for a plain Basic one).
static func with_quality(def: ItemDef, q: int, rules: SmithRules) -> ItemDef:
	if def == null:
		return null
	if def.quality() == q:
		return def
	var mods := def.mods.with_quality(q) if def.mods != null else ItemMods.new().with_quality(q)
	return forge(def.base(), mods, rules)


## The item's name (SM16): "‹Prefix› ‹Base› ‹Suffix›" and " +N" for a level; an unknown property adds nothing.
## Addition (LV16, LV19; UI_DESIGN 34.7): the quality is the first word (never "Basic": "Superior Battleaxe"), and the
## name keeps one prefix and one suffix (the first of each; a third property is listed by the tooltip only).
static func name_for(base: ItemDef, mods: ItemMods, rules: SmithRules = null) -> String:
	if base == null:
		return ""
	var origin := base.base()
	var text := origin.display_name if not origin.display_name.is_empty() else String(origin.id)
	if mods == null:
		return text
	for prop: PropertyDef in mods.properties:
		if prop != null and prop.affix == PropertyDef.Affix.PREFIX:
			text = "%s %s" % [_name_of(prop), text]
			break
	for prop: PropertyDef in mods.properties:
		if prop != null and prop.affix == PropertyDef.Affix.SUFFIX:
			text = "%s %s" % [text, _name_of(prop)]
			break
	if mods.quality > 0:
		text = "%s %s" % [ItemQuality.name_of(mods.quality, _gear_of(rules)), text]
	if mods.plus > 0:
		text += " +%d" % mods.plus
	return text


## The item's value (SM11): round_half_up(base value × (100 + tier percent × its tiers + level percent × its level)
## / 100); the base value for a plain item. Addition (LV30): times its quality's factor (ItemQuality.value_factor).
static func value_for(base: ItemDef, mods: ItemMods, rules: SmithRules) -> int:
	if base == null:
		return 0
	var base_value := base.base().value
	if mods == null or mods.is_plain() or base_value <= 0:
		return base_value
	var tier_percent := rules.tier_value_percent if rules != null else _TIER_PERCENT
	var level_percent := rules.level_value_percent if rules != null else _LEVEL_PERCENT
	var percent := 100 + tier_percent * mods.tier_sum() + level_percent * mods.plus
	var factor := ItemQuality.value_factor(mods.quality, _gear_of(rules))
	return maxi(1, int(floor(float(base_value) * float(percent) / 100.0 * factor + 0.5)))


## Rolls [param def]'s properties on [param rng] (the class description's draws): the mods, or null when it rolled
## none, is not gear, or there are no rules or no stream (no draw then).
static func roll(def: ItemDef, rng: SeededRng, rules: SmithRules) -> ItemMods:
	if def == null or rng == null or rules == null or not SmithRules.is_gear(def) or def.is_rolled():
		return null
	var rarity := int(def.rarity)
	var count := rules.count_for(rarity)
	var extra := rules.extra_for(rarity)
	if extra > 0.0 and rng.chance(extra):
		count += 1
	# DECISIONS LV19: up to three (Epic and Legendary), one prefix and one suffix and any third.
	count = mini(count, 3)
	if count <= 0:
		return null
	var tier := rules.tier_for(rarity)
	var mods := ItemMods.new()
	if count == 1:
		mods.add(_pick(rules.allowed(def), rng), tier)
	else:
		mods.add(_pick(rules.allowed(def, PropertyDef.Affix.PREFIX), rng), tier)
		mods.add(_pick(rules.allowed(def, PropertyDef.Affix.SUFFIX), rng), tier)
		if count >= 3:
			var left: Array[PropertyDef] = []
			for prop: PropertyDef in rules.allowed(def):
				if not mods.properties.has(prop):
					left.append(prop)
			mods.add(_pick(left, rng), tier)
	return null if mods.is_plain() else mods


## Rolls every stack of [param stacks] in order (SM4): a gear stack's definition becomes its forged one when it rolled
## a property. No draw without [param rng] or [param rules].
static func roll_stacks(stacks: Array[ItemStack], rng: SeededRng, rules: SmithRules) -> void:
	if rng == null or rules == null:
		return
	for stack: ItemStack in stacks:
		if stack == null or stack.def == null:
			continue
		var mods := roll(stack.def, rng, rules)
		if mods != null:
			stack.def = forge(stack.def, mods, rules)


## The item a save record describes (SM13): its "item" resolved with [param resolve] ([code]func(id: StringName) ->
## Definition[/code]), its mods read from "props" and "plus" (ItemMods.from_record; "q" too, LV32) and the rules from
## [code]resolve.call(SmithRules.ID)[/code], then [method forge]. Null when the item id does not resolve to an ItemDef.
static func from_record(record: Dictionary, resolve: Callable) -> ItemDef:
	if record == null or not resolve.is_valid():
		return null
	var item_id := str(record.get("item", "")) if record.get("item") != null else ""
	if item_id.is_empty():
		return null
	var found: Variant = resolve.call(StringName(item_id))
	if not (found is ItemDef):
		return null
	var base: ItemDef = found
	var mods := ItemMods.from_record(record, resolve)
	if mods == null:
		return base
	var rules_found: Variant = resolve.call(SmithRules.ID)
	return forge(base, mods, rules_found as SmithRules if rules_found is SmithRules else null)


## The record keys of [param def] (ItemMods.to_record_keys), [code]{}[/code] for a plain item: what a save record adds
## to [code]{"item": id, ...}[/code].
static func record_keys(def: ItemDef) -> Dictionary:
	if def == null or def.mods == null or def.mods.is_plain():
		return {}
	return def.mods.to_record_keys()


## The tooltip's PROPERTIES lines of [param def] (UI_DESIGN 19.2): [code]{"name", "text", "special": bool, "level":
## false}[/code] per known property, then [code]{"name": "+2", "text": "+2 Attack", "level": true}[/code] for a smith
## level (the text names the level's bonus when [param rules] give one). Addition (DECISIONS UL3): a property's line
## carries its [code]"prop"[/code] (PropertyDef) and a level's its [code]"stat"[/code] (StatDef or null), so the UI
## colours each by what it does. Empty for a plain item. Addition (LV19;
## UI_DESIGN 34.7): the amounts are the item's at its quality, and a damage factor's text ends with its rarity's cap
## ("Deals 25% more damage (cap 40%)").
static func property_lines(def: ItemDef, rules: SmithRules = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if def == null or def.mods == null:
		return out
	# BE phase B2 (GDD §9.5): a BE item's affixes at its item level.
	if ItemLevel.is_leveled(def):
		return ItemLevel.property_lines(def, _gear_of(rules))
	var mods := def.mods
	var origin := def.base()
	var gear := _gear_of(rules)
	var bases := _bases(origin.equippable(), origin, mods.quality, gear)
	for i: int in mods.properties.size():
		var prop := mods.properties[i]
		if prop == null:
			continue
		var amounts := _prop_amounts(prop, mods.tier_at(i), mods.quality, gear, bases)
		var text := prop.line_at(amounts.x, amounts.y)
		if gear != null and _is_factor(prop):
			text += " (cap %d%%)" % int(round(gear.rarity_cap(int(origin.rarity)) * 100.0))
		out.append({"name": _name_of(prop), "text": text, "special": prop.effect != PropertyDef.Effect.STAT,
			"level": false, "prop": prop})
	if mods.plus > 0:
		var text := "+%d" % mods.plus
		var bonus := level_bonus(def, rules, mods.plus)
		var stat := bonus[0] as StatDef
		if stat != null:
			text = "%s %s" % [Num.fmt_signed(float(bonus[1]), 1), _name_of(stat)]
		out.append({"name": "+%d" % mods.plus, "text": text, "special": false, "level": true, "stat": bonus[0]})
	return out


## Addition (LV19; UI_DESIGN 34.7): the tooltip's LEGENDARY lines of [param def]: one text per own power of a Legendary
## base (its passives' lines at the item's quality: "Deals 15% more damage", "Hits taken -3"); empty for anything else.
static func legendary_lines(def: ItemDef, rules: SmithRules = null) -> PackedStringArray:
	var out := PackedStringArray()
	if def == null:
		return out
	var origin := def.base()
	var base_facet := origin.equippable()
	if base_facet == null or int(origin.rarity) != Enums.Rarity.LEGENDARY:
		return out
	var gear := _gear_of(rules)
	var q := def.quality()
	var bases := _bases(base_facet, origin, q, gear)
	for passive: PassiveDef in base_facet.passives():
		var scaled := _legendary_power(passive, bases, gear, "")
		var text := scaled.line() if scaled != null else ""
		if text.is_empty():
			text = CombatText.def_name(passive)
		out.append(text)
	return out


## Addition (LV16, LV19): [param def]'s base stat at its quality before the smith: [code][StatDef, float][/code], its
## Attack on a weapon, its Max Health on armor (its first grant of the stat the smith raises, SmithRules.level_bonus),
## else the quality's unit; [code][null, 0.0][/code] for an item the smith does not upgrade.
static func main_of(def: ItemDef, rules: SmithRules) -> Array:
	if def == null or rules == null or not SmithRules.upgradable(def):
		return [null, 0.0]
	var origin := def.base()
	var weapon := def.category == Enums.ItemCategory.WEAPON
	var stat := rules.weapon_stat if weapon else rules.armor_stat
	var bases := _bases(origin.equippable(), origin, def.quality(), _gear_of(rules))
	return [stat, bases.x if weapon else bases.y]


## Addition (LV19; amends SM8): the bonus [param level] smith levels give [param def]: [code][StatDef, float][/code].
## With SmithRules.level_percent, that percent of [method main_of] a level, to a tenth; without it, SM8's flat
## per-level bonus. [code][null, 0.0][/code] for an item the smith does not upgrade.
static func level_bonus(def: ItemDef, rules: SmithRules, level: int) -> Array:
	if def == null or rules == null or level <= 0:
		return [null, 0.0]
	if rules.level_percent > 0.0 and rules.gear != null:
		var main := main_of(def, rules)
		if main[0] == null:
			return [null, 0.0]
		return [main[0], snappedf(float(main[1]) * rules.level_percent / 100.0 * float(level), 0.1)]
	var flat := rules.level_bonus(def.base())
	return [flat[0], float(flat[1]) * float(level)]


# The forged item's EquippableFacet: the base's category and grants (scaled by the quality, LV16 to LV19), then each
# property's grant (a STAT property's StatGrant or two, a passive property's template copied with its numbers,
# PropertyDef.passive_at), the damage factors added up to the rarity's cap, and the level's StatGrant.
static func _forged_facet(base_facet: EquippableFacet, origin: ItemDef, mods: ItemMods, rules: SmithRules,
		item_name: String) -> EquippableFacet:
	var gear := _gear_of(rules)
	var q := mods.quality
	var rarity := int(origin.rarity)
	var facet := EquippableFacet.new()
	facet.category = base_facet.category
	facet.attribute = base_facet.attribute
	facet.grade_attributes = base_facet.grade_attributes.duplicate()
	facet.grades = base_facet.grades.duplicate()
	facet.requirement_attribute = base_facet.requirement_attribute
	facet.weight_class = base_facet.weight_class
	facet.health_basis = base_facet.health_basis
	facet.spell_power_main = base_facet.spell_power_main
	facet.granted_skills = base_facet.granted_skills.duplicate()
	var bases := _bases(base_facet, origin, q, gear)
	var stats: Array[StatGrant] = []
	var attack_done := false
	var health_done := false
	var power_done := false
	for grant: StatGrant in base_facet.granted_stats:
		if grant == null or grant.stat == null or gear == null or q <= 0 \
				or grant.mod_type != Enums.StatModType.FLAT:
			stats.append(grant)
			continue
		var value := grant.value
		if not attack_done and base_facet.weight_class > 0 and _is_stat(grant.stat, rules, true):
			value = bases.x
			attack_done = true
		elif not health_done and base_facet.health_basis > 0.0 and _is_stat(grant.stat, rules, false):
			value = bases.y
			health_done = true
		elif not power_done and base_facet.spell_power_main and grant.stat.id == SPELL_POWER_ID:
			# Milestone 22 step 5 (DECISIONS LV22): a staff's Spell Power is its quality's Attack.
			value = spell_power_at(grant.value, q, rarity, gear)
			power_done = true
		elif ATTRIBUTE_IDS.has(grant.stat.id) and grant.value > 0.0:
			value = grant.value + float(ItemQuality.attribute_bonus(q, gear))
		stats.append(grant if is_equal_approx(value, grant.value) else _grant_like(grant, value))
	var passives: Array[PassiveDef] = []
	for passive: PassiveDef in base_facet.granted_passives:
		if passive != null and gear != null and rarity == Enums.Rarity.LEGENDARY:
			passives.append(_legendary_power(passive, bases, gear, item_name))
		else:
			passives.append(passive)
	for i: int in mods.properties.size():
		var prop := mods.properties[i]
		if prop == null:
			continue
		var amounts := _prop_amounts(prop, mods.tier_at(i), q, gear, bases)
		match prop.effect:
			PropertyDef.Effect.STAT:
				if prop.stat != null:
					stats.append(_grant(prop.stat, amounts.x))
				# DECISIONS CU24: a two-stat property grants its second stat too.
				if prop.stat_2 != null:
					stats.append(_grant(prop.stat_2, amounts.y))
			_:
				var copy := prop.passive_at_amounts(amounts.x, amounts.y, item_name)
				if copy != null:
					passives.append(copy)
	if gear != null:
		passives = _capped_factors(passives, gear.rarity_cap(rarity))
	if mods.plus > 0 and rules != null:
		var bonus := level_bonus(_probe(origin, mods), rules, mods.plus)
		var stat := bonus[0] as StatDef
		if stat != null:
			stats.append(_grant(stat, float(bonus[1])))
	facet.granted_stats = stats
	facet.granted_passives = passives
	return facet


## Addition (milestone 22 step 5, DECISIONS LV22): a magic staff's Spell Power at quality [param q] from its Basic grant
## [param at_basic]: the quality's Attack at a medium weight and [param rarity] (ItemQuality.attack_for), plus what its
## row added on top of that at Basic (a flat extra, as a weapon's Attack keeps); [param at_basic] without rules.
static func spell_power_at(at_basic: float, q: int, rarity: int, gear: GearRules) -> float:
	if gear == null:
		return at_basic
	var basic := float(ItemQuality.attack_for(0, GearRules.Weight.MEDIUM, rarity, gear))
	return maxf(0.0, float(ItemQuality.attack_for(q, GearRules.Weight.MEDIUM, rarity, gear)) + (at_basic - basic))


# A bare item of [param origin] with [param mods] (for main_of's quality and category, before its facet exists).
static func _probe(origin: ItemDef, mods: ItemMods) -> ItemDef:
	var probe := ItemDef.new()
	probe.id = origin.id
	probe.rarity = origin.rarity
	probe.category = origin.category
	probe.facets = origin.facets
	probe.base_item = origin
	probe.mods = mods
	return probe


# The item's Attack and Max Health bases at quality [param q] (LV16, LV19): Vector2(attack, health). Its own Attack
# when it is a striking weapon (ItemQuality.attack_for plus what its make or row added at Basic), else the quality's
# Attack unit; its own Max Health when it is armor with a basis (ItemQuality.health_for plus the extra), else the
# quality's Max Health unit. Without rules: the base's own first grants (or 0).
static func _bases(base_facet: EquippableFacet, origin: ItemDef, q: int, gear: GearRules) -> Vector2:
	var attack := 0.0
	var health := 0.0
	var own_attack := _first_flat(base_facet, &"stat.attack")
	var own_health := _first_flat(base_facet, &"stat.maxhp")
	if gear == null:
		return Vector2(maxf(0.0, own_attack), maxf(0.0, own_health))
	var rarity := int(origin.rarity) if origin != null else 0
	if base_facet != null and base_facet.weight_class > 0 and own_attack > -INF:
		var at_basic := ItemQuality.attack_for(0, base_facet.weight_class, rarity, gear)
		attack = float(ItemQuality.attack_for(q, base_facet.weight_class, rarity, gear)) + (own_attack - at_basic)
	else:
		attack = ItemQuality.attack_unit(q, gear)
	if base_facet != null and base_facet.health_basis > 0.0 and own_health > -INF:
		var health_basic := ItemQuality.health_for(0, base_facet.health_basis, rarity, gear)
		health = float(ItemQuality.health_for(q, base_facet.health_basis, rarity, gear)) + (own_health - health_basic)
	else:
		health = ItemQuality.health_unit(q, gear)
	return Vector2(maxf(0.0, attack), maxf(0.0, health))


# The value of [param facet]'s first flat grant of [param stat_id], or -INF without one.
static func _first_flat(facet: EquippableFacet, stat_id: StringName) -> float:
	if facet == null:
		return -INF
	for grant: StatGrant in facet.granted_stats:
		if grant != null and grant.stat != null and grant.stat.id == stat_id \
				and grant.mod_type == Enums.StatModType.FLAT:
			return grant.value
	return -INF


# A property's amounts at quality [param q] (LV19): Vector2(amount, amount_2). Its tier's values; an attribute part
# gains a point every two qualities; a flat part (PropertyDef.share_percent) is its share of the item's basis for its
# stat (Attack or Max Health) or its kind (Vampiric and the element brands: Attack; Thorns: Max Health), at least 1.
static func _prop_amounts(prop: PropertyDef, tier: int, q: int, gear: GearRules, bases: Vector2) -> Vector2:
	var amount := prop.value_at(tier)
	var amount_2 := prop.value_2_at(tier)
	if gear == null:
		return Vector2(amount, amount_2)
	var share := prop.share_at(tier)
	match prop.effect:
		PropertyDef.Effect.STAT:
			amount = _stat_amount(prop.stat, amount, share, q, gear, bases)
			if prop.stat_2 != null:
				amount_2 = _stat_amount(prop.stat_2, amount_2, share, q, gear, bases)
		PropertyDef.Effect.VAMPIRIC:
			if share > 0.0:
				amount = maxf(1.0, round(share * bases.x))
		PropertyDef.Effect.THORNS:
			if share > 0.0:
				amount = maxf(1.0, round(share * bases.y))
		_:
			var brand := prop.passive as BrandPassive
			if share > 0.0 and brand != null and brand.element != null:
				amount = maxf(1.0, round(share * bases.x))
	return Vector2(amount, amount_2)


static func _stat_amount(stat: StatDef, amount: float, share: float, q: int, gear: GearRules, bases: Vector2) -> float:
	if stat == null:
		return amount
	if ATTRIBUTE_IDS.has(stat.id):
		return amount + float(ItemQuality.attribute_bonus(q, gear)) if amount > 0.0 else amount
	if share > 0.0 and stat.id == &"stat.attack":
		return maxf(1.0, round(share * bases.x))
	if share > 0.0 and stat.id == &"stat.maxhp":
		return maxf(1.0, round(share * bases.y))
	return amount


# A Legendary's own power at its quality (LV19): an element brand and a vampiric heal grow to the legendary share of
# its Attack basis, a guard to a quarter of that share of its Max Health basis, never below the base's own number;
# anything else (factors, resistances, frenzy, regeneration) is the base's own passive.
static func _legendary_power(passive: PassiveDef, bases: Vector2, gear: GearRules, item_name: String) -> PassiveDef:
	if passive == null or gear == null:
		return passive
	var share := gear.legendary_share / 100.0
	var brand := passive as BrandPassive
	if brand != null and brand.element != null:
		return passive.tiered(maxf(float(brand.amount), round(share * bases.x)), 0.0, item_name)
	var vampiric := passive as VampiricPassive
	if vampiric != null:
		return passive.tiered(maxf(float(vampiric.amount), round(share * bases.x)), 0.0, item_name)
	var guard := passive as GuardPassive
	if guard != null:
		return passive.tiered(maxf(float(guard.amount), round(share * GUARD_SHARE * bases.y)), 0.0, item_name)
	return passive


# DECISIONS LV19: an item's damage factors add together (no longer multiply) up to [param cap] (a fraction): one
# DamageFactorPassive in the first one's place; none when they sum to nothing; a lone factor under the cap as it is.
static func _capped_factors(passives: Array[PassiveDef], cap: float) -> Array[PassiveDef]:
	var total := 0
	var count := 0
	for passive: PassiveDef in passives:
		var factor := passive as DamageFactorPassive
		if factor != null:
			total += factor.percent - 100
			count += 1
	if count == 0:
		return passives
	var capped := mini(total, int(round(cap * 100.0))) if total > 0 else total
	var out: Array[PassiveDef] = []
	var placed := false
	for passive: PassiveDef in passives:
		var factor := passive as DamageFactorPassive
		if factor == null:
			out.append(passive)
			continue
		if placed:
			continue
		placed = true
		if count == 1 and capped == total:
			out.append(passive)
		elif capped != 0:
			out.append(factor.tiered(float(100 + capped)))
	return out


static func _is_factor(prop: PropertyDef) -> bool:
	return prop.effect == PropertyDef.Effect.PASSIVE and prop.passive is DamageFactorPassive


# True when [param stat] is the stat the smith raises on a weapon ([param weapon]: Attack) or on armor (Max Health),
# by the rules' stats or, without them, by id.
static func _is_stat(stat: StatDef, rules: SmithRules, weapon: bool) -> bool:
	var own: StatDef = null
	if rules != null:
		own = rules.weapon_stat if weapon else rules.armor_stat
	if own != null:
		return stat == own or stat.id == own.id
	return stat.id == (&"stat.attack" if weapon else &"stat.maxhp")


static func _gear_of(rules: SmithRules) -> GearRules:
	return rules.gear if rules != null else null


static func _grant(stat: StatDef, amount: float) -> StatGrant:
	var grant := StatGrant.new()
	grant.stat = stat
	grant.value = amount
	grant.mod_type = Enums.StatModType.FLAT
	return grant


static func _grant_like(grant: StatGrant, amount: float) -> StatGrant:
	var copy := StatGrant.new()
	copy.stat = grant.stat
	copy.value = amount
	copy.mod_type = grant.mod_type
	return copy


static func _pick(pool: Array[PropertyDef], rng: SeededRng) -> PropertyDef:
	if pool.is_empty():
		return null
	var weights := PackedFloat64Array()
	for prop: PropertyDef in pool:
		weights.append(maxf(0.0, prop.weight))
	var index := rng.pick_weighted(weights)
	return pool[index] if index >= 0 and index < pool.size() else null


static func _name_of(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)
