class_name PriceBook
extends RefCounted
## The Market's prices (DECISIONS MK8, MK9, MK11; ARCHITECTURE §21.4), in integers only so every player and every
## platform gets the same number: a good's price with the news and its jitter, what the Market pays, and a
## reservation's fee. No loop pays: the Market pays at most 54 % of a value and a good costs at least 72 %. Never
## instantiated.
##
## BE phase B5 lifted it from scripts/core/market/ into the traders (GDD §13.6, §18.4: git mv, the class name kept, so
## DD's Market and its tests keep finding it) and added the traders' prices: a ware costs [method ware_price] (value ×
## (100 + markup) % × jitter %, rounded half up: goods_price with the markup in the news' place), a sale pays
## [method trader_sell_price] (40 % of value floored, at least 1; a valuable 100 %), and gold and quest items are never
## traded ([method trades]).


## A good's price (MK8): value × (100 + news) × jitter / 10000, rounded half up, at least 1.
static func goods_price(value: int, news_percent: int, jitter: int) -> int:
	var scaled := maxi(0, value) * maxi(0, 100 + news_percent) * maxi(0, jitter)
	@warning_ignore("integer_division")
	return maxi(1, (scaled + 5000) / 10000)


## What the Market pays for one [param def] today (MK9): [code]sell_percent[/code] of value × (100 + the news for its
## category) / 100, rounded down, at least 1; a valuable its full value; 0 for an item the Market does not trade.
static func sell_price(def: ItemDef, stock: MarketStock, market: MarketRules) -> int:
	if not trades(def):
		return 0
	if def.category == Enums.ItemCategory.VALUABLE:
		return def.value
	var news := stock.news_percent(def.category) if stock != null else 0
	var rate := market.sell_percent if market != null else 40
	@warning_ignore("integer_division")
	return maxi(1, def.value * rate * maxi(0, 100 + news) / 10000)


## A reservation's fee for [param price] (MK11): [code]fee_percent[/code] of it rounded up, at least
## [code]fee_min[/code].
static func fee(price: int, market: MarketRules) -> int:
	var rate := market.fee_percent if market != null else 10
	var least := market.fee_min if market != null else 2
	@warning_ignore("integer_division")
	return maxi(least, (maxi(0, price) * rate + 99) / 100)


## True when the Market buys and sells [param def]: a category and a value above 0 (gold has neither, MK10).
static func trades(def: ItemDef) -> bool:
	return def != null and not def.is_currency and def.category != Enums.ItemCategory.NONE and def.value > 0


## BE (GDD §13.6): a trader's gear ware price: [param value] × (100 + [param markup]) % × [param jitter] %, rounded
## half up, at least 1. A Common Sword of value 24 with jitter 104 % at markup 25 costs 31.
static func ware_price(value: int, markup: int, jitter: int) -> int:
	return goods_price(value, markup, jitter)


## BE (GDD §13.6): what [param trader] pays for one [param def]: floor(value × TraderDef.sell_rate), at least 1; a
## valuable (Radiant Shard) floor(value × valuable_sell_rate); 0 for gold, quest items and anything else
## [method trades] refuses. The rates are read as whole percents so the result never depends on float rounding.
static func trader_sell_price(def: ItemDef, trader: TraderDef) -> int:
	if not trades(def):
		return 0
	var rate := trader.sell_rate if trader != null else 0.4
	if def.category == Enums.ItemCategory.VALUABLE:
		rate = trader.valuable_sell_rate if trader != null else 1.0
	var percent := maxi(0, roundi(rate * 100.0))
	@warning_ignore("integer_division")
	return maxi(1, def.value * percent / 100)
