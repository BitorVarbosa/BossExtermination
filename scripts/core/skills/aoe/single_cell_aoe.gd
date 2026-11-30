class_name SingleCellAoe
extends AoeShape
## The aim cell alone: single-target skills and melee basics ([code]aoe.single[/code], [code]aoe.b.single[/code];
## skills spec §2.12). An out-of-bounds aim yields no cell.


## [param aim] when it is in bounds on [param dfloor] (always without a floor), else nothing.
func cells(aim: Vector2i, dfloor: DungeonFloor) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if dfloor == null or dfloor.in_bounds(aim):
		result.append(aim)
	return result
