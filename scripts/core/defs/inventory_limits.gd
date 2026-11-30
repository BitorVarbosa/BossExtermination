class_name InventoryLimits
extends Resource
## The slot capacities of the bag, the shared stash and the hotbar (items spec §2.19), tunable as data. Inventories
## have fixed, stable slots in the port (ARCHITECTURE §5.3), so these are slot counts, never unbounded.

## Player bag slots.
@export var bag_slots: int = 25
## Shared stash slots.
@export var stash_slots: int = 50
## Hotbar slots (keys 1-9, DECISIONS U4).
@export var hotbar_slots: int = 9
