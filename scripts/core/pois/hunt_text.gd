class_name HuntText
extends RefCounted
## The small text rules of the POIs, quests and rumors (GDD §12.4, §13.3, §13.6): the 8-way compass words, the
## bearings between cells, the cells of a line, and the {token} substitution of their lines ({giver}, {boss},
## {exclusive}, {direction}, {region}, {relic}, {name}, {possessive}, {n}, {N}). Pure and deterministic. Never
## instantiated. The POIs module (B5) owns it.

## The compass words clockwise from north (bearing 0 = north, grid y down).
const COMPASS: Array[String] = ["north", "north-east", "east", "south-east", "south", "south-west", "west",
	"north-west"]


## The compass word of [param bearing] degrees (0 = north, clockwise): the nearest of the eight.
static func compass(bearing: float) -> String:
	var index := posmod(roundi(fposmod(bearing, 360.0) / 45.0), 8)
	return COMPASS[index]


## The bearing in degrees (0 = north, clockwise, in [0, 360)) from [param from_cell] to [param to_cell]; 0 for the
## same cell.
static func bearing_between(from_cell: Vector2i, to_cell: Vector2i) -> float:
	var d := to_cell - from_cell
	if d == Vector2i.ZERO:
		return 0.0
	return fposmod(rad_to_deg(atan2(float(d.x), float(-d.y))), 360.0)


## The compass word from [param from_cell] toward [param to_cell] ("north-east").
static func compass_toward(from_cell: Vector2i, to_cell: Vector2i) -> String:
	return compass(bearing_between(from_cell, to_cell))


## The cells of the Bresenham line from [param from_cell] to [param to_cell], both ends included, in walking order.
static func line_cells(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var dx := absi(to_cell.x - from_cell.x)
	var dy := absi(to_cell.y - from_cell.y)
	var sx := 1 if from_cell.x < to_cell.x else -1
	var sy := 1 if from_cell.y < to_cell.y else -1
	var err := dx - dy
	var c := from_cell
	cells.append(c)
	while c != to_cell:
		var e2 := err * 2
		if e2 > -dy:
			err -= dy
			c.x += sx
		if e2 < dx:
			err += dx
			c.y += sy
		cells.append(c)
	return cells


## [param text] with every "{key}" of [param tokens] replaced by its value (unknown tokens stay as written).
static func format(text: String, tokens: Dictionary) -> String:
	var out := text
	for key: Variant in tokens:
		out = out.replace("{%s}" % str(key), str(tokens[key]))
	return out


## [param text] with its first letter upper-cased (a line that starts with a token).
static func capitalized(text: String) -> String:
	if text.is_empty():
		return text
	return text.left(1).to_upper() + text.substr(1)
