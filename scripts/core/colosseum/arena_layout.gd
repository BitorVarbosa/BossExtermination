class_name ArenaLayout
extends RefCounted
## An arena's rows read once (DECISIONS CO4; ARCHITECTURE §22.4): which cells are walls, where the columns, the gate,
## the hero and the enemies' marks are. ArenaBuilder builds a bout's floor from it, the day's stream picks the enemies'
## cells from [member enemy_cells], and the Colosseum screen draws its thumbnails from it, so the legend of ArenaDef is
## read in one place.

## The width every arena has (17 cells of sand inside the wall ring).
const WIDTH := 19
## The height every arena has (13 cells of sand inside the wall ring).
const HEIGHT := 15
## The fewest enemy cells an arena needs: the largest roster (CO2's most enemies).
const MIN_ENEMY_CELLS := 5
## "No cell", for a layout without a hero mark.
const NO_CELL := Vector2i(-1, -1)

## The layout's size in cells.
var size: Vector2i = Vector2i.ZERO
## One byte per cell, row-major: 1 = wall (the ring, a low wall, the dais, the gate), 0 = sand (columns stand on sand).
var walls: PackedByteArray = PackedByteArray()
## The column cells, row-major.
var columns: Array[Vector2i] = []
## The gate's cells, row-major (each run of three in a row is drawn left, middle, right).
var gate: Array[Vector2i] = []
## The hero's cell ([constant NO_CELL] when the rows have none).
var hero: Vector2i = NO_CELL
## The enemies' cells, row-major: the order the day's stream picks from (CO17).
var enemy_cells: Array[Vector2i] = []


## The layout of [param arena]'s rows; an empty layout (size zero) for a null arena. Characters outside the legend
## read as sand.
static func parse(arena: ArenaDef) -> ArenaLayout:
	var layout := ArenaLayout.new()
	if arena == null:
		return layout
	var height := arena.rows.size()
	var width := 0
	for row: String in arena.rows:
		width = maxi(width, row.length())
	layout.size = Vector2i(width, height)
	layout.walls.resize(width * height)
	layout.walls.fill(1)
	for y: int in height:
		var row := arena.rows[y]
		for x: int in row.length():
			var c := Vector2i(x, y)
			var mark := row[x]
			if mark == "#":
				continue
			if mark == "=":
				layout.gate.append(c)
				continue
			layout.walls[y * width + x] = 0
			if mark == "o":
				layout.columns.append(c)
			elif mark == "@":
				layout.hero = c
			elif mark == "e":
				layout.enemy_cells.append(c)
	return layout


## True when the layout is 19 x 15, has a hero cell, a south gate of three and at least
## [constant MIN_ENEMY_CELLS] enemy cells.
func is_valid() -> bool:
	return size == Vector2i(WIDTH, HEIGHT) and hero != NO_CELL and south_gate().size() == 3 \
			and enemy_cells.size() >= MIN_ENEMY_CELLS


## True when [param c] is a wall (outside the layout counts as a wall).
func is_wall(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
		return true
	return walls[c.y * size.x + c.x] != 0


## The gate cells of the bottom row (the party's gate), left to right.
func south_gate() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Vector2i in gate:
		if c.y == size.y - 1:
			out.append(c)
	return out


## Which gate tile [param c] takes: 0 left, 1 middle, 2 right (by its place in its row's run of gate cells); -1 when
## it is no gate cell.
func gate_part(c: Vector2i) -> int:
	if not gate.has(c):
		return -1
	var left := gate.has(c + Vector2i.LEFT)
	var right := gate.has(c + Vector2i.RIGHT)
	if left and right:
		return 1
	if right:
		return 0
	if left:
		return 2
	return 1
