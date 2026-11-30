class_name LineAoe
extends AoeShape
## A beam or a piercing bolt (DECISIONS CU34; ARCHITECTURE §35.3): the Bresenham cells from the caster's neighbour
## towards the aim, continued past the aim with the same steps up to [member length] cells, stopping before the first
## cell whose terrain blocks sight (a wall, or the floor's edge). Entities do not stop it, and the caster's own cell is
## never part of it. Without a caster (the plain [method cells]) it is the aim alone, so callers that know the caster
## go through [method AoeShape.cells_from], as TargetResolver does.

## The most cells the line covers.
@export_range(1, 12, 1, "or_greater") var length: int = 6


## The aim alone: a line needs its caster's cell ([method cells_from]).
func cells(aim: Vector2i, dfloor: DungeonFloor) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if dfloor == null or dfloor.in_bounds(aim):
		result.append(aim)
	return result


## The line from [param caster_cell] through [param aim], in walking order (TargetResolver sorts them); empty when
## the aim is the caster's own cell.
func cells_from(caster_cell: Vector2i, aim: Vector2i, dfloor: DungeonFloor) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if aim == caster_cell or length <= 0:
		return result
	var steps := walk(caster_cell, aim)
	var period := aim - caster_cell
	var offset := Vector2i.ZERO
	var k := 0
	while result.size() < length:
		var c := caster_cell + offset + steps[k]
		if dfloor != null and (not dfloor.in_bounds(c) or dfloor.terrain_blocks_sight(c)):
			break
		result.append(c)
		k += 1
		if k == steps.size():
			k = 0
			offset += period
	return result


## "line of 6 cells" (the damage line reads "to each enemy in a line of 6 cells").
func describe() -> String:
	return "line of %d cells" % length


## "Line · 6 cells" (UI_DESIGN 28.4).
func shape_line() -> String:
	return "Line · %d cells" % length


## The offsets of the one-way Bresenham walk from [param from_cell] to [param to_cell] (LineOfSight's steps, the end
## included): max(|dx|, |dy|) cells, the last one [code]to_cell - from_cell[/code].
static func walk(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dx := absi(to_cell.x - from_cell.x)
	var dy := absi(to_cell.y - from_cell.y)
	var sx := 1 if from_cell.x < to_cell.x else -1
	var sy := 1 if from_cell.y < to_cell.y else -1
	var err := dx - dy
	var x := 0
	var y := 0
	for _i in maxi(dx, dy):
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy
		out.append(Vector2i(x, y))
	return out
