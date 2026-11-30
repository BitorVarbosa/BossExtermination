class_name ItemRolls
extends RefCounted
## BE's loot rolls (GDD §9.4, §9.6, §9.12): a gear roll picks a rarity by a source's weight set, then a base of that
## rarity uniformly (DD's RarityPick: a rarity without a base falls to the nearest below, so M3a's Legendary picks fall
## back to Epic), then its affixes (the rarity's count and tier: one weighted pick over every allowed affix for one, a
## prefix and a suffix for two, plus one more over the rest for three; never the same affix twice), then forges it at
## its item level (ItemLevel.forge); a pool roll picks one weighted row of a LootPool and its count. The callers name
## the streams (GDD §18.3): the chests' LootPlacer passes `loot` (rarity and base) and `props` (affixes), a creature's
## drop its own `drops:<uid>` for both (Drops). Draw order per gear roll: one pick_weighted (rarity), one next_int
## (base), then one chance for a Common's extra affix (only when its chance lies strictly between 0 and 1) and one
## pick_weighted per affix. Static and pure. Never instantiated.


## One gear item rolled from [param rules]' bases with the weight set [param set_name] at item level [param il]: the
## rarity and the base on [param rng], the affixes on [param props_rng] (the same stream when null). Null when the set
## or the bases are empty (the rarity draw is still made).
static func roll_gear(rng: SeededRng, rules: AffixRules, set_name: StringName, il: int,
		props_rng: SeededRng = null) -> ItemDef:
	if rng == null or rules == null:
		return null
	var weights := rules.weights(set_name)
	if weights.is_empty():
		weights = rules.weights(&"chest")
	var base := RarityPick.pick(rng, rules.gear_bases, weights)
	if base == null:
		return null
	return at_level(base, il, props_rng if props_rng != null else rng, rules)


## [param base] at item level [param il] with its affixes rolled on [param props_rng] ([method roll_affixes]).
static func at_level(base: ItemDef, il: int, props_rng: SeededRng, rules: AffixRules) -> ItemDef:
	var rolled := roll_affixes(base, props_rng, rules)
	var affixes: Array[PropertyDef] = []
	affixes.assign(rolled["affixes"])
	return ItemLevel.forge(base, il, affixes, rolled["tiers"], rules)


## The affixes [param def] rolls on [param rng] under [param rules]: [code]{"affixes": Array[PropertyDef], "tiers":
## PackedInt32Array}[/code] (empty when it rolls none, is not gear, or without rules or a stream: no draw then).
static func roll_affixes(def: ItemDef, rng: SeededRng, rules: AffixRules) -> Dictionary:
	var affixes: Array[PropertyDef] = []
	var tiers := PackedInt32Array()
	var out := {"affixes": affixes, "tiers": tiers}
	if def == null or rng == null or rules == null or not SmithRules.is_gear(def):
		return out
	var rarity := int(def.rarity)
	var count := rules.count_for(rarity)
	var extra := rules.extra_for(rarity)
	if extra > 0.0 and extra < 1.0 and rng.chance(extra):
		count += 1
	elif extra >= 1.0:
		count += 1
	count = mini(count, 3)
	if count <= 0:
		return out
	var tier := rules.tier_for(rarity)
	var picks: Array[PropertyDef] = []
	if count == 1:
		picks.append(_pick(rules.allowed(def), rng))
	else:
		picks.append(_pick(rules.allowed(def, PropertyDef.Affix.PREFIX), rng))
		picks.append(_pick(rules.allowed(def, PropertyDef.Affix.SUFFIX), rng))
		if count >= 3:
			var left: Array[PropertyDef] = []
			for prop: PropertyDef in rules.allowed(def):
				if not picks.has(prop):
					left.append(prop)
			picks.append(_pick(left, rng))
	for prop: PropertyDef in picks:
		if prop != null and not affixes.has(prop):
			affixes.append(prop)
			tiers.append(tier)
	out["tiers"] = tiers
	return out


## One row of [param pool] picked on [param rng] (one pick_weighted over its weights, then one next_int for its count
## when its range is wider than one): a new ItemStack, or null for an empty pool.
static func roll_pool(rng: SeededRng, pool: LootPool) -> ItemStack:
	if rng == null or pool == null or pool.rows.is_empty():
		return null
	var weights := PackedFloat64Array()
	for row: LootPoolEntry in pool.rows:
		weights.append(maxf(0.0, row.weight) if row != null and row.item != null else 0.0)
	var index := rng.pick_weighted(weights)
	if index < 0 or index >= pool.rows.size():
		return null
	var row := pool.rows[index]
	if row == null or row.item == null:
		return null
	return ItemStack.new(row.item, count_between(rng, row.min_count, row.max_count))


## A count from [param low] to [param high] (inclusive): one next_int when the range is wider than one, else [param low]
## with no draw (at least 1).
static func count_between(rng: SeededRng, low: int, high: int) -> int:
	var lo := maxi(1, low)
	var hi := maxi(lo, high)
	if hi == lo or rng == null:
		return lo
	return rng.next_int(lo, hi + 1)


static func _pick(pool: Array[PropertyDef], rng: SeededRng) -> PropertyDef:
	if pool.is_empty():
		return null
	var weights := PackedFloat64Array()
	for prop: PropertyDef in pool:
		weights.append(maxf(0.0, prop.weight))
	var index := rng.pick_weighted(weights)
	return pool[index] if index >= 0 and index < pool.size() else null
