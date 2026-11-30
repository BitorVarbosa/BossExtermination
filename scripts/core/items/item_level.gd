class_name ItemLevel
extends RefCounted
## BE's item level (GDD §9.5, §6.9; it replaces DD's ten qualities for BE's gear, GDD §18.4): one integer that drives
## every number of a gear item: a weapon's Attack, the Magic Staff's Spell Power, an armor piece's Max HP, the
## attribute grants' bonus, the requirement (level only) and the value; plus the forge that makes a BE item at an item
## level with its affixes (a per-item ItemDef, as DD's ItemForge makes one, CLAUDE.md rule 4). A BE gear base carries
## item level 1 on its EquippableFacet ([member EquippableFacet.item_level]); a DD item has none (0) and keeps
## ItemQuality's rules. Static and pure. Never instantiated.
##
## Formulas (round = half up): Attack round((2 + IL) × weight × rarity factor); Spell Power round((2 + IL) × rarity
## factor); Max HP round(basis × rarity factor × (5 + IL) / 6); attribute grants + floor(IL / 20); a share affix
## max(1, round(share × basis)), its basis the item's own Attack or Max HP, else the unit (Attack 2 + IL, Max HP
## 4 × (5 + IL) / 6); requirement max(1, IL − 2); value max(1, round(base value × (100 + 15 × Σ tiers) / 100 ×
## 1.045^(IL − 1))).

## The Attack a level of item level adds to (GDD §9.5: 2 + IL).
const ATTACK_BASE := 2.0
## The Max HP growth's base (GDD §9.5: (5 + IL) / 6).
const HEALTH_BASE := 5.0
## The Max HP unit's basis (GDD §9.5: 4).
const HEALTH_UNIT := 4.0
## Attribute grants gain a point every this many item levels (GDD §9.5: floor(IL / 20)).
const ATTRIBUTE_EVERY := 20
## A requirement is this many levels below the item level (GDD §6.9).
const REQUIREMENT_GAP := 2
## The attribute stats whose grants gain the item level's bonus.
const ATTRIBUTE_IDS: Array[StringName] = [&"stat.str", &"stat.dex", &"stat.int", &"stat.wil", &"stat.vit"]
## The stat ids the forge reads.
const ATTACK_ID := &"stat.attack"
const HEALTH_ID := &"stat.maxhp"
const SPELL_POWER_ID := &"stat.spell_power"
## The refusal of an unmet requirement (GDD §6.9).
const LEVEL_REASON := "Requires level %d: you are level %d."


## The item level of [param def]: its rolled level, else its EquippableFacet's (1 on a BE base); 0 for a DD item and
## anything that is not worn.
static func of(def: ItemDef) -> int:
	if def == null:
		return 0
	if def.mods != null and def.mods.item_level > 0:
		return def.mods.item_level
	var facet := def.equippable()
	return facet.item_level if facet != null else 0


## True for a BE gear item (one with an item level).
static func is_leveled(def: ItemDef) -> bool:
	return of(def) > 0


## The hero level an item of item level [param il] needs (GDD §6.9: max(1, IL − 2)).
static func requirement(il: int) -> int:
	return maxi(1, il - REQUIREMENT_GAP)


## "" when a hero of [param level] may wear [param def], else "Requires level 9: you are level 7." (GDD §6.9); "" for an
## item without an item level.
static func reason(def: ItemDef, level: int) -> String:
	var il := of(def)
	if il <= 0:
		return ""
	var need := requirement(il)
	return "" if level >= need else LEVEL_REASON % [need, level]


## A weapon's Attack at [param il] (GDD §9.5).
static func attack_for(il: int, weight: int, rarity: int, gear: GearRules) -> int:
	var weight_factor := gear.weight_factor(weight) if gear != null else 1.0
	var rarity_factor := gear.rarity_factor(rarity) if gear != null else 1.0
	return int(floor((ATTACK_BASE + float(il)) * weight_factor * rarity_factor + 0.5))


## The Magic Staff's Spell Power at [param il] (GDD §9.5).
static func spell_power_for(il: int, rarity: int, gear: GearRules) -> int:
	var rarity_factor := gear.rarity_factor(rarity) if gear != null else 1.0
	return int(floor((ATTACK_BASE + float(il)) * rarity_factor + 0.5))


## An armor piece's Max HP at [param il] from its basis [param basis] (GDD §9.5).
static func health_for(il: int, basis: float, rarity: int, gear: GearRules) -> int:
	if basis <= 0.0:
		return 0
	var rarity_factor := gear.rarity_factor(rarity) if gear != null else 1.0
	return int(floor(basis * rarity_factor * (HEALTH_BASE + float(il)) / (HEALTH_BASE + 1.0) + 0.5))


## The Attack unit at [param il] (the basis of an Attack share on an item without Attack: 2 + IL).
static func attack_unit(il: int) -> float:
	return ATTACK_BASE + float(il)


## The Max HP unit at [param il] (the basis of a Max HP share on an item without Max HP: 4 × (5 + IL) / 6).
static func health_unit(il: int) -> float:
	return HEALTH_UNIT * (HEALTH_BASE + float(il)) / (HEALTH_BASE + 1.0)


## The points an attribute grant gains at [param il] (GDD §9.5: +1 only from item level 20).
static func attribute_bonus(il: int) -> int:
	@warning_ignore("integer_division")
	return maxi(0, il) / ATTRIBUTE_EVERY


## The value of a BE item of [param rarity] at [param il] with affix tiers summing to [param tier_sum] (GDD §9.5).
static func value_for(rarity: int, il: int, tier_sum: int, rules: AffixRules) -> int:
	var base_value := rules.base_value(rarity) if rules != null else 0
	var tier_percent := rules.tier_value_percent if rules != null else 15
	var growth := rules.value_growth if rules != null else 0.045
	var amount := float(base_value) * float(100 + tier_percent * tier_sum) / 100.0 * pow(1.0 + growth, float(il - 1))
	return maxi(1, int(floor(amount + 0.5)))


## The item [param base] (a BE gear base) at item level [param il] with [param affixes] at [param tiers]: [param base]
## itself when it is plain (level 1, no affix); otherwise a new ItemDef with the base's id, art and facets, its own
## name (first prefix + base + first suffix), value and EquippableFacet (the class description's numbers; each affix's
## stat grant, or its passive template copied with its amount). Null for a null base.
static func forge(base: ItemDef, il: int, affixes: Array[PropertyDef], tiers: PackedInt32Array,
		rules: AffixRules) -> ItemDef:
	if base == null:
		return null
	var origin := base.base()
	var mods := ItemMods.new()
	mods.item_level = maxi(1, il)
	for i: int in affixes.size():
		mods.add(affixes[i], tiers[i] if i < tiers.size() else 1)
	if mods.is_plain():
		return origin
	var item := ItemDef.new()
	item.id = origin.id
	item.display_name = ItemForge.name_for(origin, mods)
	item.description = origin.description
	item.icon = origin.icon
	item.rarity = origin.rarity
	item.type_name = origin.type_name
	item.is_currency = origin.is_currency
	item.world_texture = origin.world_texture
	item.doll_texture = origin.doll_texture
	item.value = value_for(int(origin.rarity), mods.item_level, mods.tier_sum(), rules)
	item.category = origin.category
	item.base_item = origin
	item.mods = mods
	var base_facet := origin.equippable()
	var facets: Array[ItemFacet] = []
	for facet: ItemFacet in origin.facets:
		if facet != null and facet == base_facet:
			facets.append(forged_facet(base_facet, origin, mods, rules, item.display_name))
		else:
			facets.append(facet)
	item.facets = facets
	return item


## The EquippableFacet of [param origin] at [param mods]' item level with its affixes (see [method forge]).
static func forged_facet(base_facet: EquippableFacet, origin: ItemDef, mods: ItemMods, rules: AffixRules,
		item_name: String = "") -> EquippableFacet:
	var gear := rules.gear if rules != null else null
	var il := maxi(1, mods.item_level)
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
	facet.item_level = il
	facet.granted_skills = base_facet.granted_skills.duplicate()
	var bases := bases_of(base_facet, rarity, il, gear)
	var stats: Array[StatGrant] = []
	var attack_done := false
	var health_done := false
	var power_done := false
	for grant: StatGrant in base_facet.granted_stats:
		if grant == null or grant.stat == null or grant.mod_type != Enums.StatModType.FLAT:
			stats.append(grant)
			continue
		var value := grant.value
		if not attack_done and base_facet.weight_class > 0 and grant.stat.id == ATTACK_ID:
			value = bases.x
			attack_done = true
		elif not health_done and base_facet.health_basis > 0.0 and grant.stat.id == HEALTH_ID:
			value = bases.y
			health_done = true
		elif not power_done and base_facet.spell_power_main and grant.stat.id == SPELL_POWER_ID:
			value = float(spell_power_for(il, rarity, gear))
			power_done = true
		elif ATTRIBUTE_IDS.has(grant.stat.id) and grant.value > 0.0:
			value = grant.value + float(attribute_bonus(il))
		stats.append(grant if is_equal_approx(value, grant.value) else _grant(grant.stat, value, grant.mod_type))
	var passives: Array[PassiveDef] = base_facet.granted_passives.duplicate()
	for i: int in mods.properties.size():
		var prop := mods.properties[i]
		if prop == null:
			continue
		var amounts := affix_amounts(prop, mods.tier_at(i), il, bases)
		if prop.effect == PropertyDef.Effect.STAT:
			if prop.stat != null:
				stats.append(_grant(prop.stat, amounts.x, Enums.StatModType.FLAT))
			if prop.stat_2 != null:
				stats.append(_grant(prop.stat_2, amounts.y, Enums.StatModType.FLAT))
		else:
			var copy := prop.passive_at_amounts(amounts.x, amounts.y, item_name)
			if copy != null:
				passives.append(copy)
	facet.granted_stats = stats
	facet.granted_passives = passives
	return facet


## The item's Attack and Max HP bases at [param il] (Vector2(attack, health)): its own when it is a striking weapon
## (Attack) or armor with a basis (Max HP), else the units (GDD §9.5).
static func bases_of(facet: EquippableFacet, rarity: int, il: int, gear: GearRules) -> Vector2:
	var attack := attack_unit(il)
	var health := health_unit(il)
	if facet != null and facet.weight_class > 0:
		attack = float(attack_for(il, facet.weight_class, rarity, gear))
	if facet != null and facet.health_basis > 0.0:
		health = float(health_for(il, facet.health_basis, rarity, gear))
	return Vector2(attack, health)


## An affix's amounts at [param tier] and [param il] (Vector2(amount, amount_2)): a share affix is max(1, round(share ×
## basis)), its basis the Attack for an Attack grant, Vampiric and the brands, the Max HP for a Max HP grant and
## Thorns; an attribute part gains [method attribute_bonus]; anything else is its tier's value.
static func affix_amounts(prop: PropertyDef, tier: int, il: int, bases: Vector2) -> Vector2:
	var amount := prop.value_at(tier)
	var amount_2 := prop.value_2_at(tier)
	var share := prop.share_at(tier)
	match prop.effect:
		PropertyDef.Effect.STAT:
			amount = _stat_amount(prop.stat, amount, share, il, bases)
			if prop.stat_2 != null:
				amount_2 = _stat_amount(prop.stat_2, amount_2, share, il, bases)
		PropertyDef.Effect.VAMPIRIC:
			if share > 0.0:
				amount = maxf(1.0, _round(share * bases.x))
		PropertyDef.Effect.THORNS:
			if share > 0.0:
				amount = maxf(1.0, _round(share * bases.y))
		_:
			var brand := prop.passive as BrandPassive
			if share > 0.0 and brand != null and brand.element != null:
				amount = maxf(1.0, _round(share * bases.x))
	return Vector2(amount, amount_2)


## The tooltip's affix lines of a BE item [param def] (ItemForge.property_lines' shape): [code]{"name", "text",
## "special", "level": false, "prop"}[/code] per affix, at its item level ([param gear]: the rarity factors). Empty
## for a plain item.
static func property_lines(def: ItemDef, gear: GearRules = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if def == null or def.mods == null:
		return out
	var origin := def.base()
	var il := of(def)
	var bases := bases_of(origin.equippable(), int(origin.rarity), il, gear)
	for i: int in def.mods.properties.size():
		var prop := def.mods.properties[i]
		if prop == null:
			continue
		var amounts := affix_amounts(prop, def.mods.tier_at(i), il, bases)
		out.append({"name": prop.display_name, "text": prop.line_at(amounts.x, amounts.y),
			"special": prop.effect != PropertyDef.Effect.STAT, "level": false, "prop": prop})
	return out


static func _stat_amount(stat: StatDef, amount: float, share: float, il: int, bases: Vector2) -> float:
	if stat == null:
		return amount
	if ATTRIBUTE_IDS.has(stat.id):
		return amount + float(attribute_bonus(il)) if amount > 0.0 else amount
	if share > 0.0 and stat.id == ATTACK_ID:
		return maxf(1.0, _round(share * bases.x))
	if share > 0.0 and stat.id == HEALTH_ID:
		return maxf(1.0, _round(share * bases.y))
	return amount


# Half up (GDD §9.5 "round = half up").
static func _round(x: float) -> float:
	return floor(x + 0.5)


static func _grant(stat: StatDef, amount: float, mod_type: int) -> StatGrant:
	var grant := StatGrant.new()
	grant.stat = stat
	grant.value = amount
	grant.mod_type = mod_type as Enums.StatModType
	return grant
