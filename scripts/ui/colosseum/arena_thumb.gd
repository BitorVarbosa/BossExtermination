class_name ArenaThumb
extends Control
## An arena drawn small for its bout card (UI_DESIGN 15.1, 15.3.1): walls, sand, columns and raised cells, the gates,
## the enemies' cells and the hero's, from the arena's ArenaLayout, in the theme's arena tokens. Code-drawn, never an
## image, so the pixel-art skin only changes the palette. It never takes the mouse.

## Pixels per cell (8 regular, 7 compact).
var cell_size: int = 8:
	set(value):
		cell_size = maxi(1, value)
		_resize()

var _layout: ArenaLayout = null
var _enemies: Array[Vector2i] = []
# The wall cells not joined to the ring through walls (the low walls, the dais): drawn raised.
var _raised: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


## Shows [param card]'s arena with its enemies' cells; [param dimmed] draws it at half strength (a bout won today).
func show_card(card: BoutCard, dimmed: bool = false) -> void:
	_layout = ArenaLayout.parse(card.arena if card != null else null)
	_enemies.clear()
	if card != null:
		_enemies.assign(card.cells)
	_raised = _inner_walls(_layout)
	modulate = Color(1, 1, 1, 0.5) if dimmed else Color.WHITE
	_resize()
	queue_redraw()


## The drawn size in pixels (the layout's cells times [member cell_size]).
func drawn_size() -> Vector2:
	return Vector2(_layout.size * cell_size) if _layout != null else Vector2.ZERO


func _resize() -> void:
	custom_minimum_size = drawn_size()
	size = custom_minimum_size
	queue_redraw()


func _draw() -> void:
	if _layout == null or _layout.size == Vector2i.ZERO:
		return
	var step := float(cell_size)
	draw_rect(Rect2(Vector2.ZERO, drawn_size()), UiPalette.ARENA_WALL)
	for y: int in _layout.size.y:
		for x: int in _layout.size.x:
			var c := Vector2i(x, y)
			var at := Vector2(x, y) * step
			if _layout.gate.has(c):
				draw_rect(Rect2(at, Vector2(step, step)), UiPalette.BORDER_HI)
			elif not _layout.is_wall(c):
				draw_rect(Rect2(at, Vector2(step, step)), UiPalette.ARENA_SAND)
			elif _raised.has(c):
				draw_rect(Rect2(at, Vector2(step, step)), UiPalette.ARENA_RAISED)
	for c: Vector2i in _layout.columns:
		draw_rect(Rect2(Vector2(c) * step, Vector2(step, step)), UiPalette.ARENA_RAISED)
	var mark := maxf(2.0, step - 2.0)
	var inset := (step - mark) / 2.0
	for c: Vector2i in _enemies:
		draw_rect(Rect2(Vector2(c) * step + Vector2(inset, inset), Vector2(mark, mark)), UiPalette.DANGER)
	if _layout.hero != ArenaLayout.NO_CELL:
		draw_rect(Rect2(Vector2(_layout.hero) * step + Vector2(inset, inset), Vector2(mark, mark)), UiPalette.TEXT)


# The wall cells of [param layout] that no chain of walls joins to its edge (the low walls, the dais), as a set.
static func _inner_walls(layout: ArenaLayout) -> Dictionary:
	var outer := {}
	var queue: Array[Vector2i] = []
	for y: int in layout.size.y:
		for x: int in layout.size.x:
			var c := Vector2i(x, y)
			var edge := x == 0 or y == 0 or x == layout.size.x - 1 or y == layout.size.y - 1
			if edge and layout.is_wall(c):
				outer[c] = true
				queue.append(c)
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d: Vector2i in Dir8.ALL8:
			var next := c + d
			if next.x < 0 or next.y < 0 or next.x >= layout.size.x or next.y >= layout.size.y:
				continue
			if layout.is_wall(next) and not outer.has(next):
				outer[next] = true
				queue.append(next)
	var inner := {}
	for y: int in layout.size.y:
		for x: int in layout.size.x:
			var c := Vector2i(x, y)
			if layout.is_wall(c) and not outer.has(c) and not layout.gate.has(c):
				inner[c] = true
	return inner
