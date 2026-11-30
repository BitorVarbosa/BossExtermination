class_name SupplyDef
extends Resource
## One supply row of the Market (DECISIONS MK5; ARCHITECTURE §21.3): an item at a fixed price that the news never
## moves, with a daily stock per profile, open every day or only on some weekdays (the alchemist's Potion of Respec).

## The item sold.
@export var item: ItemDef
## Its fixed price.
@export var price: int = 1
## How many a profile can buy a day.
@export var stock: int = 1
## The weekdays it is sold (0 = Sunday … 6 = Saturday); empty = every day.
@export var weekdays: PackedInt32Array = PackedInt32Array()
## The row's effect line ("Heals 15").
@export var effect: String = ""


## True when the row is open on [param weekday] (0 = Sunday).
func open_on(weekday: int) -> bool:
	return weekdays.is_empty() or weekdays.has(weekday)
