class_name QuestDrop
extends Resource
## Where a quest-only COLLECT item drops (GDD §13.3 "Quest items", `quest_drop {item, sources, chance, min_ring}`):
## an extra DropTable entry rolled on the victim's `drops` stream while the quest is ACTIVE and the bag holds fewer
## than N. Created by BE phase B0 as data only; the POIs module (B5) owns it.

## The quest item (Grave Dust).
@export var item: ItemDef
## The kinds it drops from; empty = any Hostile creature that is not a summon (Proof of the Shadow).
@export var sources: Array[EntityTemplate] = []
## The chance per qualifying kill (0.35).
@export var chance: float = 0.35
## Kills only count in this ring or deeper (2 = R2).
@export var min_ring: int = 0
