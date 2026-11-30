class_name MarketGood
extends RefCounted
## One slot of a day's goods shelf (DECISIONS MK6, MK8; ARCHITECTURE §21.4): the item, its seeded jitter and its
## price with the day's news. Rolled again with the stock, never saved.

## The slot index on the shelf (0-7; 8 for the estate sale's slot).
var slot: int = 0
## The item stocked.
var item: ItemDef
## The slot's jitter, a whole percent (90-110).
var jitter: int = 100
## True for the estate sale's ninth slot.
var estate: bool = false
## The day's news percent for the item's category (0 before step 2).
var news_percent: int = 0
## The price: PriceBook.goods_price(value, news_percent, jitter).
var price: int = 1
## Addition (milestone 22 step 4, DECISIONS LV20): the good's quality (0 Basic to 9 Divine); [member item] is the
## item at it.
var quality: int = 0
