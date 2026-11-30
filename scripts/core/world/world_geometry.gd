class_name WorldGeometry
extends RefCounted
## The island's shared geometry (GDD §10.1-10.3): bearings (0° = north, clockwise, on the y-down grid), Euclidean
## distances from the center, the smooth periodic value noise of the coast and the ring boundaries, discs and rings of
## cell offsets, and the multi-source distance fields the site rules read (distance to the sea, to a region's border).
## Every WorldBuilder step uses these, so a rule written twice can never disagree. Pure and static: never instantiated.

## A distance field's value for a cell no source ever reaches.
const FAR := 1 << 20


## The bearing of [param c] seen from [param center], in degrees: 0 = north (up, -y), clockwise, in [0, 360). The
## center itself has bearing 0.
static func bearing(center: Vector2i, c: Vector2i) -> float:
	var dx := float(c.x - center.x)
	var dy := float(c.y - center.y)
	if dx == 0.0 and dy == 0.0:
		return 0.0
	return fposmod(rad_to_deg(atan2(dx, -dy)), 360.0)


## The Euclidean distance between [param a] and [param b], in cells.
static func distance(a: Vector2i, b: Vector2i) -> float:
	return Vector2(b - a).length()


## The squared Euclidean distance between [param a] and [param b] (exact, for the spacing rules).
static func distance_sq(a: Vector2i, b: Vector2i) -> int:
	var d := b - a
	return d.x * d.x + d.y * d.y


## The smallest angle between bearings [param a] and [param b], in degrees (0-180).
static func angle_between(a: float, b: float) -> float:
	var diff := fposmod(a - b, 360.0)
	return minf(diff, 360.0 - diff)


## The cell at [param distance_cells] from [param center] along bearing [param bearing_deg], rounded to the grid.
static func cell_at_bearing(center: Vector2i, bearing_deg: float, distance_cells: float) -> Vector2i:
	var rad := deg_to_rad(bearing_deg)
	return center + Vector2i(roundi(sin(rad) * distance_cells), roundi(-cos(rad) * distance_cells))


## [param points] control values of a periodic value noise, each drawn uniformly in [-amplitude, amplitude] (one
## next_float per point, in order).
static func draw_noise(rng: SeededRng, points: int, amplitude: float) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(maxi(points, 0))
	for i in values.size():
		values[i] = (rng.next_float() * 2.0 - 1.0) * amplitude
	return values


## The smooth periodic noise of [param values] (control points spaced evenly over 360°) at bearing
## [param bearing_deg]: a cosine blend between the two control points around it. 0 for no control point.
static func sample_noise(values: PackedFloat32Array, bearing_deg: float) -> float:
	var n := values.size()
	if n == 0:
		return 0.0
	var t := fposmod(bearing_deg, 360.0) / 360.0 * float(n)
	var whole := floorf(t)
	var i0 := int(whole) % n
	var i1 := (i0 + 1) % n
	var f := t - whole
	var s := (1.0 - cos(f * PI)) * 0.5
	return lerpf(values[i0], values[i1], s)


## The offsets of the disc of [param radius] (dx² + dy² ≤ radius²), row-major (y, then x). Radius 0 is the cell.
static func disc(radius: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r := maxi(radius, 0)
	var limit := r * r
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= limit:
				out.append(Vector2i(dx, dy))
	return out


## The offsets of the ring between [param inner] (exclusive) and [param outer] (inclusive) radii:
## inner² < dx² + dy² ≤ outer², row-major.
static func ring(inner: int, outer: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r := maxi(outer, 0)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var d2 := dx * dx + dy * dy
			if d2 > inner * inner and d2 <= r * r:
				out.append(Vector2i(dx, dy))
	return out


## The offsets of the square of Chebyshev radius [param radius] (the cell and its rings), row-major.
static func square(radius: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			out.append(Vector2i(dx, dy))
	return out


## The offsets at Chebyshev distance [param from_dist] to [param to_dist] (inclusive), row-major.
static func chebyshev_band(from_dist: int, to_dist: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy in range(-to_dist, to_dist + 1):
		for dx in range(-to_dist, to_dist + 1):
			var d := maxi(absi(dx), absi(dy))
			if d >= from_dist and d <= to_dist:
				out.append(Vector2i(dx, dy))
	return out


## A Chebyshev (8-way) distance field over a [param width] × [param height] grid: 0 on every cell whose
## [param sources] byte is non-zero, then the king-move distance to the nearest source through any cell; cells
## outside the grid count as sources when [param edge_is_source] (the sea beyond the grid). [constant FAR] where no
## source is reachable, or beyond [param cap] (the spread stops there: the builder only reads short distances).
static func chebyshev_field(sources: PackedByteArray, width: int, height: int,
		edge_is_source: bool = false, cap: int = FAR) -> PackedInt32Array:
	var field := PackedInt32Array()
	field.resize(width * height)
	field.fill(FAR)
	var queue := PackedInt32Array()
	for i in width * height:
		if sources[i] != 0:
			field[i] = 0
			queue.append(i)
	if edge_is_source:
		for y in height:
			for x in width:
				if x == 0 or y == 0 or x == width - 1 or y == height - 1:
					var i := y * width + x
					if field[i] > 1:
						field[i] = 1
						queue.append(i)
	_spread(field, queue, width, height, PackedByteArray(), cap)
	return field


## The distance of every cell to the nearest cell whose [param labels] value differs from its own (a region's
## border), Chebyshev: 1 for a cell touching another label or the grid's edge, 2 one step further in, and so on up to
## [param cap] ([constant FAR] beyond it). A cell's own label decides; [param labels] is row-major.
static func border_field(labels: PackedByteArray, width: int, height: int, cap: int = FAR) -> PackedInt32Array:
	var field := PackedInt32Array()
	field.resize(width * height)
	field.fill(FAR)
	var queue := PackedInt32Array()
	# Each pair of neighbours is compared once (east, south-west, south, south-east); both ends of a differing pair
	# touch a border. The grid's edge touches one too.
	for y in height:
		for x in width:
			var i := y * width + x
			var own := labels[i]
			if x == 0 or y == 0 or x == width - 1 or y == height - 1:
				field[i] = 1
			if x + 1 < width and labels[i + 1] != own:
				field[i] = 1
				field[i + 1] = 1
			if y + 1 < height:
				var below := i + width
				if labels[below] != own:
					field[i] = 1
					field[below] = 1
				if x > 0 and labels[below - 1] != own:
					field[i] = 1
					field[below - 1] = 1
				if x + 1 < width and labels[below + 1] != own:
					field[i] = 1
					field[below + 1] = 1
	for i in width * height:
		if field[i] == 1:
			queue.append(i)
	# Spread only through cells of the same label: a cell's distance is to its own region's edge.
	_spread(field, queue, width, height, labels, cap)
	return field


# Breadth-first spread of a Chebyshev field from the queued cells (each at its field value), through any cell, or only
# between cells of the same [param labels] value when labels are given; a cell at [param cap] or beyond stops it.
static func _spread(field: PackedInt32Array, queue: PackedInt32Array, width: int, height: int,
		labels: PackedByteArray, cap: int) -> void:
	var by_label := not labels.is_empty()
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		if field[i] >= cap:
			continue
		var x := i % width
		@warning_ignore("integer_division")
		var y := i / width
		var next := field[i] + 1
		for d: Vector2i in Dir8.ALL8:
			var nx := x + d.x
			var ny := y + d.y
			if nx < 0 or ny < 0 or nx >= width or ny >= height:
				continue
			var j := ny * width + nx
			if field[j] > next and (not by_label or labels[j] == labels[i]):
				field[j] = next
				queue.append(j)
