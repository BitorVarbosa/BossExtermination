class_name MarketNewsDef
extends Definition
## One news item of the Market's table (DECISIONS MK7; ARCHITECTURE §21.3), data/market/news/news_*.tres: two a day
## move the price of a category of goods, and what the Market pays for it, by a signed percent; the estate sale adds
## a ninth goods slot instead. Supplies and valuables ignore the news.

## The short name of the chips and the main menu's card ("Caravan"); the display name is the full one.
@export var short_name: String = ""
## The news item's weight in the day's draw.
@export var weight: float = 10.0
## The signed percent it adds to its categories' prices (20 = +20 %).
@export var percent: int = 0
## The categories it moves (Enums.ItemCategory).
@export var categories: PackedInt32Array = PackedInt32Array()
## True for the estate sale: a ninth goods slot, Rare or better.
@export var extra_slot: bool = false
## The effect line ("weapons +20 %").
@export var effect: String = ""


## The percent this news adds to [param category] (0 when it does not touch it).
func percent_for(category: int) -> int:
	return percent if categories.has(category) else 0
