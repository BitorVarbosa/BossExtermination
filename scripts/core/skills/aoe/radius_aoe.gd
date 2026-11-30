class_name RadiusAoe
extends AoeShape
## A Chebyshev square of side 2r+1 around the aim: Fireball and the breaths ([code]aoe.blast3x3[/code]; skills spec
## §2.13, §3.5). Walls and line of sight from the centre are ignored, as in Unity (ARCHITECTURE §4.3; README F8 left
## it UNSURE and no decision changed it), so a blast reaches around a corner.

## Chebyshev radius: 0 = the aim cell only, 1 = the 3x3 block. A negative radius (code only) covers nothing.
@export_range(0, 5, 1, "or_greater") var radius: int = 1


## Every in-bounds cell within [member radius] of [param aim] on [param dfloor], row by row (y, then x).
func cells(aim: Vector2i, dfloor: DungeonFloor) -> Array[Vector2i]:
	return square(aim, radius, dfloor)


## Area text, e.g. "3×3 area"; "" for radius 0 (a single cell).
func describe() -> String:
	if radius <= 0:
		return ""
	var side := 2 * radius + 1
	return "%d×%d area" % [side, side]


## Proposed addition: the Chebyshev square of [param r] around [param center], row by row (y, then x), clipped to
## [param dfloor]'s bounds (no clipping without a floor). The corpse explosion shares it.
static func square(center: Vector2i, r: int, dfloor: DungeonFloor) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if r < 0:
		return result
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := Vector2i(center.x + dx, center.y + dy)
			if dfloor == null or dfloor.in_bounds(c):
				result.append(c)
	return result
