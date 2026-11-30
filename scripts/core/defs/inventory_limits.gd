class_name InventoryLimits
extends Resource
## The slot capacities of the bag and the hotbar (items spec §2.19), tunable as data. Inventories have fixed, stable
## slots in the port (ARCHITECTURE §5.3), so these are slot counts, never unbounded. (BE phase A3 removed the shared
## stash's slots, which only the guild's RosterOps still read after A2.)

## Player bag slots.
@export var bag_slots: int = 25
## Hotbar slots (keys 1-9, DECISIONS U4).
@export var hotbar_slots: int = 9
