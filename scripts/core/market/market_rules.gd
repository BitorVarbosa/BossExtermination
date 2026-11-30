class_name MarketRules
extends Resource
## The Market's numbers and tables (DECISIONS MK1-MK11; ARCHITECTURE §21.3), data/market/market_rules.tres: the build
## step, the goods slots and pool, the supplies, the news, the jitter, the sell and fee rates and the reservations.
## Content: shared and never changed at run time. The rarity weights live in GameRules (one table for chest loot and
## the goods, MK3).

## The build step (MK1): 1 = trade (quiet days, no reservations), 2 = the day (news and reservations).
@export var step: int = 1
## Goods slots a day (the estate sale adds one, MK7).
@export var goods_slots: int = 8
## The goods pool in a fixed order (the draw order depends on it): the catalog's weapons, armour, jewellery and arcana
## and the three bows (MK6).
@export var goods_pool: Array[ItemDef] = []
## The supply rows in display order (MK5).
@export var supplies: Array[SupplyDef] = []
## The news table in table order (MK7).
@export var news: Array[MarketNewsDef] = []
## News items drawn a day, without repeats.
@export var news_per_day: int = 2
## The lowest jitter of a good's price, a whole percent (MK8).
@export var jitter_min: int = 90
## The highest jitter, a whole percent.
@export var jitter_max: int = 110
## What the Market pays, in percent of value with the news (MK9).
@export var sell_percent: int = 40
## A reservation's fee in percent of the price, rounded up (MK11).
@export var fee_percent: int = 10
## The smallest fee.
@export var fee_min: int = 2
## Market days a reservation lasts, the day it is made included.
@export var reserve_days: int = 3
## Reservations a profile may hold at a time.
@export var reserve_slots: int = 3
## The estate sale's slot draws this rarity or better.
@export var estate_min_rarity: Enums.Rarity = Enums.Rarity.RARE


## True once step [param n] is built (MK1).
## Addition (2026-11-14, DECISIONS UL7): the Market's level bands: [member level_bands] shelves a day, each for the
## heroes of [member band_levels] levels (1 to 10, 11 to 20 ... the last band takes every level above it), whose goods
## never ask for a level above the band's top ([method band_top]).
@export var level_bands: int = 10
## Addition (DECISIONS UL7): the levels of a band.
@export var band_levels: int = 10


## Addition (DECISIONS UL7): the band of a hero of [param level] (0 for levels 1 to 10, then one a [member band_levels]
## levels, the last band from its first level up); 0 without bands.
func band_of(level: int) -> int:
	if level_bands <= 1 or band_levels <= 0:
		return 0
	@warning_ignore("integer_division")
	return clampi((maxi(1, level) - 1) / band_levels, 0, level_bands - 1)


## Addition (DECISIONS UL7): the highest level a good of [param band] may ask for: 10, 20 ... 100.
func band_top(band: int) -> int:
	return (clampi(band, 0, maxi(0, level_bands - 1)) + 1) * maxi(1, band_levels)


## Addition (DECISIONS UL7): the band's levels as the Market writes them: "1–10", "91+" for the last band.
func band_words(band: int) -> String:
	var first := clampi(band, 0, maxi(0, level_bands - 1)) * maxi(1, band_levels) + 1
	if band >= level_bands - 1 and level_bands > 1:
		return "%d+" % first
	return "%d–%d" % [first, band_top(band)]


func has_step(n: int) -> bool:
	return step >= n


## The supply row selling [param item_id], or null.
func supply(item_id: StringName) -> SupplyDef:
	for row: SupplyDef in supplies:
		if row != null and row.item != null and row.item.id == item_id:
			return row
	return null


## True when [param def] can be stocked as a good (MK6).
func in_pool(def: ItemDef) -> bool:
	return def != null and goods_pool.has(def)
