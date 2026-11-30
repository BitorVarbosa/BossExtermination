class_name RarityPick
extends RefCounted
## One item drawn by rarity (DECISIONS MK3, MK6, MK16; ARCHITECTURE §21.4): a rarity by the weights first, then an
## item of that rarity from a pool. Chest loot and the Market's goods share it, so rarity means the same thing in the
## dungeon and on the shelf. The draw count never depends on the pool: one pick_weighted over every weight, then one
## next_int when a candidate exists. Never instantiated.


## The item [param rng] draws from [param pool]: one [code]pick_weighted[/code] over [param weights] (index =
## Enums.Rarity), then, when the pool has no candidate of that rarity, the nearest rarity below with one, else the
## nearest above ([method fallback]); then one [code]next_int[/code] over that rarity's candidates in pool order.
## [param skip] holds the item ids already taken (the Market's shelf: no duplicates on one day). Null when nothing is
## left (the rarity draw is still made). Null pool entries are never candidates.
static func pick(rng: SeededRng, pool: Array[ItemDef], weights: PackedFloat64Array, skip: Dictionary = {}) -> ItemDef:
	if rng == null:
		push_error("RarityPick.pick: no random stream")
		return null
	var rolled := rng.pick_weighted(weights)
	var by_rarity := candidates(pool, skip)
	var available := PackedInt32Array()
	for rarity: int in by_rarity:
		available.append(rarity)
	var chosen := fallback(rolled, available)
	if chosen < 0:
		return null
	var items: Array = by_rarity[chosen]
	return items[rng.next_int(0, items.size())]


## The rarity a roll of [param rolled] falls to when only the rarities in [param available] have candidates (MK16):
## [param rolled] itself, else the nearest below, else the nearest above; -1 when none is available.
static func fallback(rolled: int, available: PackedInt32Array) -> int:
	if available.is_empty():
		return -1
	if available.has(rolled):
		return rolled
	for rarity in range(rolled - 1, -1, -1):
		if available.has(rarity):
			return rarity
	for rarity in range(rolled + 1, Enums.Rarity.size()):
		if available.has(rarity):
			return rarity
	return -1


## The candidates of [param pool] by rarity ([code]{rarity: Array[ItemDef]}[/code], pool order kept), leaving out null
## entries and the ids in [param skip].
static func candidates(pool: Array[ItemDef], skip: Dictionary = {}) -> Dictionary:
	var out := {}
	for def: ItemDef in pool:
		if def == null or skip.has(def.id):
			continue
		if not out.has(def.rarity):
			out[def.rarity] = []
		(out[def.rarity] as Array).append(def)
	return out
