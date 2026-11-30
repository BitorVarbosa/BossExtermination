class_name LootPoolEntry
extends Resource
## One row of a LootPool (GDD §9.12-9.13 `{item, weight, min, max}`). Created by BE phase B0 as data only; the heroes
## module (B2) owns it.

## The item.
@export var item: ItemDef
## Its relative weight (negative counts as 0).
@export var weight: float = 1.0
## The least count, drawn uniformly up to [member max_count].
@export var min_count: int = 1
## The most count.
@export var max_count: int = 1
