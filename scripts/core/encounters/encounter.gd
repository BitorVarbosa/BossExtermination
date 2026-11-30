class_name Encounter
extends RefCounted
## One floor's rolled encounter (DECISIONS EN2, EN5; ARCHITECTURE §32.4): which kind, where, and its offer, all drawn
## from the floor's encounter:<f> stream when the floor is built, so every player meets the same one. It is the run's
## state of the encounter (used, the wares sold, discovered); the content (EncounterDef) is never changed. BE phase A3
## removed the prisoner's and the altar's fields with those kinds.

## The kind's content.
var def: EncounterDef
## The floor it was rolled on (0-based).
var floor_index: int = 0
## The room it stands in (DungeonFloor.rooms index).
var room: int = -1
## The cell of its prop.
var cell: Vector2i = Vector2i(-1, -1)
## The merchant's wares (EN11), one item each with its properties rolled, in draw order.
var wares: Array[ItemStack] = []
## The price of each ware, in gold.
var prices: PackedInt32Array = PackedInt32Array()
## Which wares were sold.
var sold: Array[bool] = []
## True once its act was done (the fountain drunk); the merchant uses [member sold].
var used: bool = false
## True once its discovery line was logged (EN18).
var discovered: bool = false


## The kind of the encounter.
func kind() -> Enums.EncounterKind:
	return def.kind if def != null else Enums.EncounterKind.FOUNTAIN


## True when nothing is left to do here (EN2): the act done, or every ware sold.
func is_used() -> bool:
	if kind() == Enums.EncounterKind.MERCHANT:
		for flag: bool in sold:
			if not flag:
				return false
		return true
	return used


## The merchant's wares not sold yet.
func ware_count() -> int:
	var left := 0
	for flag: bool in sold:
		if not flag:
			left += 1
	return left
