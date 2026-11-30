class_name DropEntry
extends Resource
## One entry of a DropTable (GDD §9.13): exactly one of an item or a loot pool, a chance draw, a count draw and, for a
## pool, a pick. Within a [member group], only the first success drops. Created by BE phase B0 as data only; the heroes
## module (B2) owns it.

## The item (Raw Meat); null when [member pool] is set.
@export var item: ItemDef
## The weighted pool (pool.rations); null when [member item] is set.
@export var pool: LootPool
## The chance draw (1.0 = always).
@export var chance: float = 1.0
## The least count, drawn uniformly up to [member max_count].
@export var min_count: int = 1
## The most count.
@export var max_count: int = 1
## Its group; within a group only the first success drops (&"" = none).
@export var group: StringName = &""


## True when exactly one of [member item] and [member pool] is set.
func is_valid() -> bool:
	return (item == null) != (pool == null)
