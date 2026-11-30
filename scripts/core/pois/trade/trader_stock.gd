class_name TraderStock
extends RefCounted
## One trader's stock (GDD §13.6 "Stock", "Restock"): 6 gear wares, the supply rows' counts and the rumor. The wares
## roll on the trader's own stream, `trade:<i>:0` at generation (right after its name) and `trade:<i>:<stage>` at each
## restock, so the stock never depends on what the player does elsewhere. Lifted from DD's MarketStock._roll_slot
## (BE phase B5: a rarity draw, then a base, then the price jitter), reshaped for BE's gear: a ware's base type and
## rarity are separate draws, it draws the highest item level it shows inside the trader's ring band and a seed for
## its affixes, and the item itself is rolled by the gear roller (B2's item rolls, injected) at the level the hero
## sees. Run state, never saved.
##
## Draws per ware, in slot order (pinned by tests/test_trade_stock.gd; change only on purpose):
## 1. [code]pick_weighted(TraderDef.gear_weights)[/code]: its rarity;
## 2. [code]next_int(0, n)[/code] over the candidate bases in pool order: the favored types for a favored slot, every
##    base of the pool otherwise, minus the bases the trader already stocks (no base type twice; when none is left,
##    the whole list);
## 3. [code]next_int(band.x, band.y + 1)[/code]: its highest item level;
## 4. [code]next_int(jitter.x, jitter.y + 1)[/code]: its jitter;
## 5. [code]next_u32()[/code]: its affix seed.
## A restock re-rolls [member TraderDef.restock_count] slots (sold ones first, lowest index first, then the cheapest
## unsold ones at their highest level, ties by index) in slot order, each the same way; its supply rows refill; the
## rumor never restocks.

## The gear roller's signature: [code]func(base: ItemDef, rarity: int, item_level: int, rng: SeededRng) -> ItemDef[/code]
## (B2's item roll: the base at that rarity and item level with its affixes drawn on [param rng]). Without one the
## base is shown as it is ([method plain_roll]).
const ROLLER_DOC := "func(base: ItemDef, rarity: int, item_level: int, rng: SeededRng) -> ItemDef"

## The trader's rules.
var def: TraderDef
## The ring band its wares' highest levels are drawn from (the camp trader uses R1's).
var band: Vector2i = Vector2i(1, 5)
## The gear wares in slot order.
var wares: Array[TraderWare] = []
## Each supply row's count left (TraderDef.supplies order).
var supply_left: PackedInt32Array = PackedInt32Array()
## True once its rumor was bought (one per trader, never restocked).
var rumor_sold: bool = false
## Restocks done.
var restocks: int = 0


## Rolls a trader's first stock from [param rng] (its `trade:<i>:0` stream, after the name draw): [param band] the
## ring band, [param favored] the character's favored types, [param pool] the gear bases. Its supply rows start full.
static func roll(trader: TraderDef, ring_band: Vector2i, rng: SeededRng, favored: Array[ItemDef],
		pool: Array[ItemDef]) -> TraderStock:
	var stock := TraderStock.new()
	stock.def = trader
	stock.band = Vector2i(maxi(1, ring_band.x), maxi(maxi(1, ring_band.x), ring_band.y))
	if trader == null:
		return stock
	stock._refill_supplies()
	for slot: int in maxi(0, trader.ware_slots):
		stock.wares.append(stock._roll_ware(slot, rng, favored, pool, 0))
	return stock


## The base roller: [param base] as it is (no affixes, no level scaling). B7 injects B2's roll instead.
static func plain_roll(base: ItemDef, _rarity: int, _item_level: int, _rng: SeededRng) -> ItemDef:
	return base


## Re-rolls the restock's slots from [param rng] (the `trade:<i>:<stage>` stream) for stage [param stage]: sold slots
## first, then the cheapest unsold ones; refills the supply rows. [param roller] prices the unsold wares at their
## highest level to find the cheapest. Returns the slots re-rolled, in slot order.
func restock(rng: SeededRng, stage: int, favored: Array[ItemDef], pool: Array[ItemDef],
		roller: Callable = Callable()) -> PackedInt32Array:
	restocks += 1
	_refill_supplies()
	var count := def.restock_count if def != null else 2
	var chosen := _restock_slots(count, roller)
	for slot: int in chosen:
		wares[slot] = _roll_ware(slot, rng, favored, pool, stage, slot)
	return chosen


## Rolls each unsold ware's item at the level a hero of [param hero_level] sees and prices it (the panel opening).
func refresh(hero_level: int, roller: Callable = Callable()) -> void:
	for ware: TraderWare in wares:
		if ware.sold:
			continue
		materialize(ware, ware.level_for(hero_level), roller)


## Rolls [param ware]'s item at [param item_level] with [param roller] (from its affix seed) and prices it.
func materialize(ware: TraderWare, item_level: int, roller: Callable = Callable()) -> void:
	if ware == null or ware.base == null:
		return
	var rolled: ItemDef = null
	if roller.is_valid():
		rolled = roller.call(ware.base, ware.rarity, item_level, SeededRng.new(ware.affix_seed))
	if rolled == null:
		rolled = plain_roll(ware.base, ware.rarity, item_level, null)
	ware.item = rolled
	ware.shown_level = item_level
	var markup := def.markup if def != null else 25
	ware.price = PriceBook.ware_price(rolled.value, markup, ware.jitter)


## The ware in [param slot], or null.
func ware_at(slot: int) -> TraderWare:
	return wares[slot] if slot >= 0 and slot < wares.size() else null


## The supply row [param row] (TraderDef.supplies), or null.
func supply_at(row: int) -> TraderSupply:
	if def == null or row < 0 or row >= def.supplies.size():
		return null
	return def.supplies[row]


## The count left of supply row [param row] (0 out of range).
func supply_count(row: int) -> int:
	return supply_left[row] if row >= 0 and row < supply_left.size() else 0


## The wares not sold yet.
func unsold_count() -> int:
	var left := 0
	for ware: TraderWare in wares:
		if not ware.sold:
			left += 1
	return left


func _refill_supplies() -> void:
	supply_left = PackedInt32Array()
	if def == null:
		return
	for row: TraderSupply in def.supplies:
		supply_left.append(maxi(0, row.stock) if row != null else 0)


# GDD §13.6 "Restock": the sold slots (lowest index first), then the cheapest unsold ones at their highest level (ties
# by index), [param count] in all, returned in slot order.
func _restock_slots(count: int, roller: Callable) -> PackedInt32Array:
	var picked: Array[int] = []
	for ware: TraderWare in wares:
		if picked.size() >= count:
			break
		if ware.sold:
			picked.append(ware.slot)
	if picked.size() < count:
		var unsold: Array[Dictionary] = []
		for ware: TraderWare in wares:
			if not ware.sold:
				unsold.append({"slot": ware.slot, "price": _top_price(ware, roller)})
		unsold.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a["price"] < b["price"] or (a["price"] == b["price"] and a["slot"] < b["slot"]))
		for entry: Dictionary in unsold:
			if picked.size() >= count:
				break
			picked.append(int(entry["slot"]))
	picked.sort()
	return PackedInt32Array(picked)


# The price of [param ware] at its highest level (independent of the hero).
func _top_price(ware: TraderWare, roller: Callable) -> int:
	var probe := TraderWare.new()
	probe.base = ware.base
	probe.rarity = ware.rarity
	probe.jitter = ware.jitter
	probe.affix_seed = ware.affix_seed
	materialize(probe, ware.max_level, roller)
	return probe.price


# One ware for [param slot] (the class doc's draws); [param replacing] is the slot being re-rolled (its old base may
# come back), -1 at generation.
func _roll_ware(slot: int, rng: SeededRng, favored: Array[ItemDef], pool: Array[ItemDef], stage: int,
		replacing: int = -1) -> TraderWare:
	var ware := TraderWare.new()
	ware.slot = slot
	ware.stage = stage
	ware.favored = def != null and slot < def.favored_slots
	var weights := PackedFloat64Array()
	if def != null:
		for w: float in def.gear_weights:
			weights.append(w)
	ware.rarity = maxi(0, rng.pick_weighted(weights))
	var taken := {}
	for other: TraderWare in wares:
		if other != null and other.slot != replacing and other.base != null:
			taken[other.base.id] = true
	var candidates := _candidates(favored if ware.favored else pool, taken)
	if candidates.is_empty() and ware.favored:
		candidates = _candidates(pool, taken)
	if candidates.is_empty():
		candidates = _candidates(pool if not pool.is_empty() else favored, {})
	if not candidates.is_empty():
		ware.base = candidates[rng.next_int(0, candidates.size())]
	ware.max_level = rng.next_int(band.x, band.y + 1)
	var jitter_range := def.jitter if def != null else Vector2i(90, 110)
	ware.jitter = rng.next_int(jitter_range.x, jitter_range.y + 1)
	ware.affix_seed = rng.next_u32()
	return ware


static func _candidates(list: Array[ItemDef], taken: Dictionary) -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	for item: ItemDef in list:
		if item != null and not taken.has(item.id) and not out.has(item):
			out.append(item)
	return out
