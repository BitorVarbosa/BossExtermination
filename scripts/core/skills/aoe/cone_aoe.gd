class_name ConeAoe
extends AoeShape
## A spray or a breath (DECISIONS CU34; ARCHITECTURE §35.3): the walkable cells within Chebyshev [member radius] of the
## caster whose direction from the caster lies within 45° of the aim's (a quarter of the circle facing the aim), each
## in the caster's line of sight. The caster's own cell is never part of it. Without a caster (the plain
## [method cells]) it is the aim alone, so callers that know the caster go through [method AoeShape.cells_from].

## Half the cone's opening, in degrees: 45 makes the quarter facing the aim.
const HALF_ANGLE := 45.0
# A cell exactly on the cone's edge (a diagonal when aiming straight) belongs to it.
const _EDGE := 0.0001

## How far the cone reaches (Chebyshev).
@export_range(1, 8, 1, "or_greater") var radius: int = 3


## The aim alone: a cone needs its caster's cell ([method cells_from]).
func cells(aim: Vector2i, dfloor: DungeonFloor) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if dfloor == null or dfloor.in_bounds(aim):
		result.append(aim)
	return result


## The cone from [param caster_cell] towards [param aim], row by row; empty when the aim is the caster's own cell.
## With a floor, walls, cells out of bounds and cells the caster cannot see are left out.
func cells_from(caster_cell: Vector2i, aim: Vector2i, dfloor: DungeonFloor) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if aim == caster_cell or radius <= 0:
		return result
	var facing := Vector2(aim - caster_cell).normalized()
	var min_cos := cos(deg_to_rad(HALF_ANGLE)) - _EDGE
	for c: Vector2i in RadiusAoe.square(caster_cell, radius, dfloor):
		if c == caster_cell:
			continue
		if Vector2(c - caster_cell).normalized().dot(facing) < min_cos:
			continue
		if dfloor != null and (not dfloor.is_walkable(c) or not LineOfSight.visible(dfloor, caster_cell, c)):
			continue
		result.append(c)
	return result


## "cone of radius 3" (the damage line reads "to each enemy in a cone of radius 3").
func describe() -> String:
	return "cone of radius %d" % radius


## "Cone · radius 3" (UI_DESIGN 28.4).
func shape_line() -> String:
	return "Cone · radius %d" % radius
