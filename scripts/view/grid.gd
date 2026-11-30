class_name Grid
extends RefCounted
## The world's scale in one place (GDD §17.1, §15.1, §18.1 "World scale"): a cell is 128 world pixels, the world camera
## draws it at zoom 0.5 (64 canvas pixels; one texel per physical pixel at UI factor ×2), and the world overlays (cell
## marks, bars, floating texts, the overlay particles) are drawn in canvas pixels that follow the camera's position but
## not its zoom, so their cell is 64. Every view reads these constants instead of a literal; never instantiated.
##
## Two drawing spaces (GDD §15.1): the World layer is in world pixels (a cell of [constant CELL]); the World-overlays
## layer is in overlay pixels, which are world pixels times [constant ZOOM] (a cell of [constant OVERLAY_CELL]) offset
## by the camera's canvas origin (WorldView keeps that layer's offset on the camera every frame).

## World pixels per cell: every 128-px sprite fills one.
const CELL := 128
## Half a cell, in world pixels.
const HALF := 64
## The world camera's fixed zoom (GDD §4.11).
const ZOOM := 0.5
## Overlay (canvas) pixels per cell: CELL × ZOOM.
const OVERLAY_CELL := 64
## The cell's foot line, in texels from its top (GDD §16.3: the spring pivot, texel (64, 112)).
const FOOT_Y := 112


## The world position of [param c]'s centre.
static func cell_center(c: Vector2i) -> Vector2:
	return Vector2(c.x * CELL + HALF, c.y * CELL + HALF)


## The cell containing world position [param p].
static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


## The world rect of [param c].
static func cell_rect(c: Vector2i) -> Rect2:
	return Rect2(c.x * CELL, c.y * CELL, CELL, CELL)


## The overlay position of world point [param p] (world pixels × ZOOM).
static func to_overlay(p: Vector2) -> Vector2:
	return p * ZOOM


## The overlay position of [param c]'s centre.
static func overlay_center(c: Vector2i) -> Vector2:
	@warning_ignore("integer_division")
	return Vector2(c.x * OVERLAY_CELL + OVERLAY_CELL / 2, c.y * OVERLAY_CELL + OVERLAY_CELL / 2)


## The overlay rect of [param c].
static func overlay_rect(c: Vector2i) -> Rect2:
	return Rect2(c.x * OVERLAY_CELL, c.y * OVERLAY_CELL, OVERLAY_CELL, OVERLAY_CELL)


## The Chebyshev distance between two cells.
static func chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))
