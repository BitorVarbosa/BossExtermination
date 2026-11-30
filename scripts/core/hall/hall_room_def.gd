class_name HallRoomDef
extends Definition
## One room of the guild hall (DECISIONS HL4, HL12; ARCHITECTURE §25.2), data/hall/room_<name>.tres: what it costs once
## and what it does for good. A room adds no upkeep (HL3), so its only number besides the cost is its effect's
## [member amount]. Content: shared and never changed at run time; whether a profile built it lives in the save.

## What a built room does (HL5 to HL8).
enum Effect {
	## Each dungeon run starts with the hero's bag topped up to [member amount] of [member item].
	KITCHEN,
	## Recovery costs [member amount] % of its fee, and a wound heals by sitting out a bout.
	INFIRMARY,
	## The save's shared stash gains [member amount] slots.
	VAULT,
	## A member at home gains [member amount] % of a level at each run's payday.
	YARD,
}

## The treasury gold it costs, once (HL3).
@export var cost: int = 100
## What it does once built.
@export var effect: Effect = Effect.KITCHEN
## The effect's number: the kitchen's bread count, the infirmary's fee percent, the vault's slots, the yard's percent of
## a level.
@export var amount: int = 1
## The kitchen's food (Stale Bread); null for the other rooms.
@export var item: ItemDef
## True when the room belongs to the save, not to a profile (the vault, HL7): built once, it serves every profile.
@export var shared: bool = false
