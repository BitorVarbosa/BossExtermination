class_name LootPool
extends Definition
## A weighted list of items picked with one draw (GDD §9.12-9.13): pool.supplies (chest supply rolls), pool.potions
## (the Pixie Flask), pool.rations (the Coin Goblin). Content: data/drops/pool_<name>.tres (id
## [code]pool.<name>[/code]). Created by BE phase B0 as data only; the heroes module (B2) owns it.

## The rows, picked in list order with a cumulative weight walk (DD's Weighted).
@export var rows: Array[LootPoolEntry] = []
