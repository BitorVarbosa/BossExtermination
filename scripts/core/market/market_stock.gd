class_name MarketStock
extends RefCounted
## A day's Market (DECISIONS MK5-MK8, MK15; ARCHITECTURE §21.4): the two news items, the goods shelf and the supply
## rows open that day, rolled from the named stream market:<day seed> of the day's daily seed, so every player sees
## the same Market on the same day. Pure and deterministic; rolled again whenever it is needed, never saved.
##
## Draw order (pinned by tests/test_market_core.gd; change only on purpose): [code]news_per_day[/code] ×
## pick_weighted over the weights of the news not drawn yet (table order); then for each of the
## [code]goods_slots[/code] slots RarityPick.pick (a rarity, then an item not on the shelf yet) and
## [code]next_int(jitter_min, jitter_max + 1)[/code]; then, when a drawn news item adds a slot and step 2 is built, the
## estate sale's slot the same way with the rarities below [code]estate_min_rarity[/code] weighing 0. The news is
## drawn from step 1 on, so the goods never change when step 2 lands; before it the news has no effect.

## The stream name's prefix: "market:<day seed>".
const STREAM_PREFIX := "market:"
## Addition (2026-11-14, DECISIONS UL7): a level band's own stream suffix, "market:<day seed>:band3" (band 0, levels 1 to
## 10, keeps the day's streams, so its picks are the Market of before the bands); its qualities add
## [constant QUALITY_SUFFIX] to it.
const BAND_SUFFIX := ":band%d"
## Addition (milestone 22 step 4, DECISIONS LV20, LV33): the goods' qualities are drawn after the shelf, on their own
## stream "market:<day seed>:quality" (one pick_weighted over GearRules.market_weights a good, in slot order), so the
## goods' picks and jitters are exactly as before. Only gear draws (SmithRules.is_gear: weapons, armour, jewellery).
const QUALITY_SUFFIX := ":quality"

## The market date (yyyymmdd, the day's daily seed).
var date_key: int = 0
## Addition (DECISIONS UL7): the level band this shelf is for (MarketRules.band_of; 0: levels 1 to 10).
var band: int = 0
## The day's news items in draw order (drawn from step 1 on; with no effect before step 2).
var news: Array[MarketNewsDef] = []
## The goods shelf in slot order.
var goods: Array[MarketGood] = []
## The supply rows open today, in row order.
var supplies: Array[SupplyDef] = []
## The supply rows closed today (the alchemist's on its other days).
var closed: Array[SupplyDef] = []
## True when the news moves prices (step 2).
var news_on: bool = false


## The stream name of [param day_seed]: "market:20261119".
static func stream_name(day_seed: int) -> String:
	return "%s%d" % [STREAM_PREFIX, day_seed]


## Addition (DECISIONS UL7): the goods' stream of level band [param level_band] on [param day_seed]: the day's for
## band 0, "market:20261119:band3" for band 3.
static func band_stream(day_seed: int, level_band: int) -> String:
	return stream_name(day_seed) + (BAND_SUFFIX % level_band if level_band > 0 else "")


## The stock of the market date [param day_seed] (yyyymmdd) under [param market], with the rarity weights
## [param weights] (GameRules.rarity_weights). An empty stock without rules. Addition (milestone 22 step 4, LV20): with
## [param smith]'s gear rules each good then draws its quality ([constant QUALITY_SUFFIX]) and is priced at it.
## Addition (2026-11-14, DECISIONS UL7): the shelf of level band [param level_band] (MarketRules.band_of): the day's news is
## every band's, drawn first on the day's stream; band 0's goods follow on it, another band's on its own stream
## ([constant BAND_SUFFIX]); its qualities never pass the band's top level.
static func roll(market: MarketRules, weights: PackedFloat64Array, day_seed: int,
		smith: SmithRules = null, level_band: int = 0) -> MarketStock:
	var stock := MarketStock.new()
	stock.date_key = day_seed
	if market == null:
		return stock
	stock.band = clampi(level_band, 0, maxi(0, market.level_bands - 1))
	stock.news_on = market.has_step(2)
	var day_rng := SeedService.new(day_seed).stream(stream_name(day_seed))
	stock._roll_news(market, day_rng)
	var rng := day_rng if stock.band == 0 else SeedService.new(day_seed).stream(band_stream(day_seed, stock.band))
	var taken := {}
	for slot: int in maxi(0, market.goods_slots):
		stock._roll_slot(market, rng, weights, taken, slot, false)
	if stock.news_on and stock.has_extra_slot():
		var estate := PackedFloat64Array(weights)
		for rarity: int in mini(estate.size(), int(market.estate_min_rarity)):
			estate[rarity] = 0.0
		stock._roll_slot(market, rng, estate, taken, maxi(0, market.goods_slots), true)
	stock._roll_qualities(day_seed, smith, market)
	var weekday := MarketCalendar.weekday(day_seed)
	for row: SupplyDef in market.supplies:
		if row == null or row.item == null:
			continue
		if row.open_on(weekday):
			stock.supplies.append(row)
		else:
			stock.closed.append(row)
	return stock


## The news percent the day adds to [param category] (the drawn items' percents summed; 0 before step 2).
func news_percent(category: int) -> int:
	if not news_on:
		return 0
	var total := 0
	for item: MarketNewsDef in news:
		total += item.percent_for(category)
	return total


## True when a drawn news item adds the estate sale's slot.
func has_extra_slot() -> bool:
	for item: MarketNewsDef in news:
		if item.extra_slot:
			return true
	return false


## The good in slot [param slot], or null.
func good_at(slot: int) -> MarketGood:
	for good: MarketGood in goods:
		if good.slot == slot:
			return good
	return null


## The good of item [param item_id] on today's shelf, or null.
func good_of(item_id: StringName) -> MarketGood:
	for good: MarketGood in goods:
		if good.item != null and good.item.id == item_id:
			return good
	return null


## The best rarity on the shelf (-1 when empty).
func best_rarity() -> int:
	var best := -1
	for good: MarketGood in goods:
		best = maxi(best, int(good.item.rarity))
	return best


## How many goods are [param rarity] or better.
func count_at_least(rarity: int) -> int:
	var count := 0
	for good: MarketGood in goods:
		if int(good.item.rarity) >= rarity:
			count += 1
	return count


## The supply row of [param item_id] open today, or null.
func supply_of(item_id: StringName) -> SupplyDef:
	for row: SupplyDef in supplies:
		if row.item.id == item_id:
			return row
	return null


# DECISIONS LV20: each good's quality on the day's quality stream, weighted toward the lower ones; the good becomes its
# item at that quality and its price follows the item's value. Amended (2026-11-14, DECISIONS UL7): on the band's own
# quality stream, at most the quality of the band's top level ([method quality_cap]) and weighted down from it: the
# weights read from the cap down (the first weight the cap's, the next one quality below...).
func _roll_qualities(day_seed: int, smith: SmithRules, market: MarketRules = null) -> void:
	if smith == null or smith.gear == null or goods.is_empty():
		return
	var rng := SeedService.new(day_seed).stream(band_stream(day_seed, band) + QUALITY_SUFFIX)
	var cap := quality_cap(market, band, smith.gear)
	var weights := PackedFloat64Array()
	for k: int in cap + 1:
		weights.append(smith.gear.market_weights[k] if k < smith.gear.market_weights.size() else 0.0)
	for good: MarketGood in goods:
		# Gear only: a tome, a wand or a rod has no quality (SmithRules.is_gear), and draws nothing.
		if not SmithRules.is_gear(good.item):
			continue
		var q := clampi(cap - rng.pick_weighted(weights), 0, smith.gear.max_quality())
		good.quality = q
		good.item = ItemForge.with_quality(good.item, q, smith)
		good.price = PriceBook.goods_price(good.item.value, good.news_percent, good.jitter)


## Addition (DECISIONS UL7): the highest quality a good of [param level_band] may take: the quality of the band's top
## level (ItemQuality.for_level: Fine for levels 1 to 10, Superior for 11 to 20 ... Divine); every quality without rules.
static func quality_cap(market: MarketRules, level_band: int, gear: GearRules) -> int:
	if gear == null:
		return 0
	if market == null:
		return gear.max_quality()
	return ItemQuality.for_level(market.band_top(level_band), gear)


func _roll_news(market: MarketRules, rng: SeededRng) -> void:
	var left: Array[MarketNewsDef] = []
	for item: MarketNewsDef in market.news:
		if item != null:
			left.append(item)
	for _i: int in mini(maxi(0, market.news_per_day), left.size()):
		var weights := PackedFloat64Array()
		for item: MarketNewsDef in left:
			weights.append(item.weight)
		var index := rng.pick_weighted(weights)
		news.append(left[index])
		left.remove_at(index)


func _roll_slot(market: MarketRules, rng: SeededRng, weights: PackedFloat64Array, taken: Dictionary, slot: int,
		estate: bool) -> void:
	var item := RarityPick.pick(rng, market.goods_pool, weights, taken)
	var jitter := rng.next_int(market.jitter_min, market.jitter_max + 1)
	if item == null:
		return
	taken[item.id] = true
	var good := MarketGood.new()
	good.slot = slot
	good.item = item
	good.jitter = jitter
	good.estate = estate
	good.news_percent = news_percent(item.category)
	good.price = PriceBook.goods_price(item.value, good.news_percent, jitter)
	goods.append(good)
