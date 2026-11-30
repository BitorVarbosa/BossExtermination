class_name TraderSupply
extends Resource
## One fixed-price supply row of a TraderDef (GDD §13.6 "Stock"): the item, its stock and its price (no markup, no
## jitter). The stock refills at each stage change. Created by BE phase B0 as data only; the POIs module (B5) owns it.

## The item (Health Potion, the Energy Tonic, Bread, the Scroll of Recall, the Respec Potion).
@export var item: ItemDef
## Its stock (5, 3, 10, 2, 1).
@export var stock: int = 1
## Its price in gold (12, 14, 3, 18, 60).
@export var price: int = 1
