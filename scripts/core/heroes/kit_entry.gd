class_name KitEntry
extends Resource
## One starting item of a CharacterDef (GDD §5, §18.6 `starting_items`): the item, how many, and whether it starts
## worn. HeroBuilder (B2) equips the worn ones directly and puts the rest in the bag. Created by BE phase B0; owned by
## B2.

## The item.
@export var item: ItemDef
## How many (a worn item counts 1).
@export var count: int = 1
## True when it starts equipped.
@export var equip: bool = false
