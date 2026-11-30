class_name Dir8
extends RefCounted
## The eight grid directions and the grid-distance helpers of every deterministic scan (ARCHITECTURE §6.4). The grid
## is y-down, North = (0, -1) (DECISIONS T2), and [constant ALL8] keeps Unity's All8 order E, NE, N, NW, W, SW, S, SE
## mapped to y-down: A*, flee, wander, blink landings, summons and highlights iterate it, so their tie-breaks depend on
## it and it must never be reordered (foundation spec §2.18, §7.2). Never instantiated.

## East (1, 0).
const E := Vector2i(1, 0)
## North-east (1, -1).
const NE := Vector2i(1, -1)
## North (0, -1): up on screen.
const N := Vector2i(0, -1)
## North-west (-1, -1).
const NW := Vector2i(-1, -1)
## West (-1, 0).
const W := Vector2i(-1, 0)
## South-west (-1, 1).
const SW := Vector2i(-1, 1)
## South (0, 1): down on screen.
const S := Vector2i(0, 1)
## South-east (1, 1).
const SE := Vector2i(1, 1)

## The eight neighbour offsets in the load-bearing scan order E, NE, N, NW, W, SW, S, SE.
const ALL8: Array[Vector2i] = [E, NE, N, NW, W, SW, S, SE]
## The four orthogonal offsets in the order E, N, W, S (4-way scans, the BSP floor-neighbour search).
const CARDINAL4: Array[Vector2i] = [E, N, W, S]


## Chebyshev (king-move) distance between two cells: the range metric of skills, the AI and blink.
static func chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## True when [param b] is one of the eight neighbours of [param a] (a cell is not adjacent to itself).
static func is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return a != b and chebyshev(a, b) == 1


## The per-axis sign of [param v]: (5, -1) gives (1, -1) and (0, 0) gives (0, 0). The direction of a push is the sign
## of the offset from the caster, not the nearest angle (DECISIONS G19, foundation spec §3.7).
static func sign_dir(v: Vector2i) -> Vector2i:
	return Vector2i(signi(v.x), signi(v.y))


## Proposed: true when the offset [param d] moves along both axes (NE, NW, SW, SE); the corner rule (DECISIONS G13)
## and the diagonal step cost apply to these.
static func is_diagonal(d: Vector2i) -> bool:
	return d.x != 0 and d.y != 0
