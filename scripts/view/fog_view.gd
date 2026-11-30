class_name FogView
extends Node2D
## The fog of war (DECISIONS G15; ARCHITECTURE §7.11, §9; UI_DESIGN 8.1 step 5, 9.3): unexplored cells in void, explored
## cells out of view dimmed by fog_seen, from DungeonFloor.explored and visible. The simulation updates the field of
## view at the end of a round; the replay cross-fades the fog to it over 0.12 s from the batch's first beat, so the
## picture never shows the future early.
##
## Two child canvas items draw it: the dimming in multiply blending (fog_seen is a modulate, so the remembered map
## keeps its texture), the void above it in normal blending. Rows are drawn as runs of equal cells, and nothing is
## redrawn outside a build, a refresh or a cross-fade. Both are divided by the biome tint, because the World's
## CanvasModulate also multiplies the fog's own colours: the void is then exactly the clear colour around the map, and a
## remembered cell is tile × tint × fog_seen (UI_DESIGN 9.3), not tile × tint² × fog_seen (DECISIONS G31). The dim
## colour may exceed 1 before the modulate (a vertex colour is not clamped; the shader's output is fog_seen ≤ 1).
## The node sits at z 10 in dungeon_view.tscn, above every EntityView layer (z 0-6), so remembered corpses, piles and
## chests are dimmed with the floor under them.

## Pixels per cell.
const CELL := 32

var _floor: DungeonFloor = null
var _width: int = 0
var _height: int = 0
# The state shown before and after the current cross-fade (copies of explored / visible).
var _exp_from := PackedByteArray()
var _vis_from := PackedByteArray()
var _exp_to := PackedByteArray()
var _vis_to := PackedByteArray()
# Cross-fade progress: 1 = the "to" state.
var _t: float = 1.0
var _fade_tween: Tween = null
var _void_color: Color = UiPalette.VOID
var _tint: Color = Color.WHITE
var _dim_layer: Node2D = null
var _void_layer: Node2D = null
# Milestone 20 step 5: bumped whenever the shown masks change (shown_version).
var _version: int = 0


func _ready() -> void:
	_ensure_layers()


## Proposed: Starts showing [param dfloor] (its current explored and visible cells).
func build(dfloor: DungeonFloor) -> void:
	_ensure_layers()
	_kill_fade()
	_floor = dfloor
	_width = dfloor.width if dfloor != null else 0
	_height = dfloor.height if dfloor != null else 0
	_copy_current()
	_exp_from = _exp_to.duplicate()
	_vis_from = _vis_to.duplicate()
	_t = 1.0
	_redraw()


## Proposed: Shows the floor's current explored and visible cells at once.
func refresh() -> void:
	_kill_fade()
	_copy_current()
	_exp_from = _exp_to.duplicate()
	_vis_from = _vis_to.duplicate()
	_t = 1.0
	_redraw()


## Proposed: Cross-fades from what is shown to the floor's current cells over [param duration] (0: at once). A fade
## still running is finished first, so the new one starts from what the screen shows.
func fade_to_current(duration: float) -> void:
	if _floor == null:
		return
	_kill_fade()
	_exp_from = _exp_to.duplicate()
	_vis_from = _vis_to.duplicate()
	_copy_current()
	if _exp_from == _exp_to and _vis_from == _vis_to:
		_t = 1.0
		return
	if duration <= 0.0 or not is_inside_tree():
		_t = 1.0
		_redraw()
		return
	_t = 0.0
	_redraw()
	_fade_tween = create_tween()
	_fade_tween.tween_method(_set_progress, 0.0, 1.0, duration).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)


## Proposed: Whether [param cell] is shown in view now: the state the fog shows or is fading to (the replay hides and
## reveals entity views from it).
func is_shown_visible(cell: Vector2i) -> bool:
	var i := _index(cell)
	return i >= 0 and i < _vis_to.size() and _vis_to[i] != 0


## Addition: whether [param cell] is shown explored (remembered or in view).
func is_shown_explored(cell: Vector2i) -> bool:
	var i := _index(cell)
	return i >= 0 and i < _exp_to.size() and _exp_to[i] != 0


## Addition: whether a cross-fade is running.
func is_fading() -> bool:
	return _fade_tween != null and _fade_tween.is_valid() and _fade_tween.is_running()


## Addition: the World's ambient tint (DungeonView.apply_biome_tint): the void and the dimming are drawn divided by it,
## so the void reaches the screen as the clear colour and a remembered cell as tile × tint × fog_seen.
func set_tint_compensation(tint: Color) -> void:
	var c := UiPalette.VOID
	_tint = tint
	_void_color = Color(_div(c.r, tint.r), _div(c.g, tint.g), _div(c.b, tint.b), 1.0)
	_redraw()


## Addition: the tint the fog compensates (white by default).
func tint_compensation() -> Color:
	return _tint


## Addition: the colour the multiply layer draws for a dim [param amount] (0 = in view, 1 = remembered) under the
## World tint [param tint]: lerp(1, fog_seen, amount) / tint, so that after the CanvasModulate the floor is multiplied by
## exactly lerp(1, fog_seen, amount). Not clamped to 1 (see the class notes).
static func dim_color(amount: float, tint: Color) -> Color:
	var fog := UiPalette.FOG_SEEN
	return Color(_div_free(lerpf(1.0, fog.r, amount), tint.r), _div_free(lerpf(1.0, fog.g, amount), tint.g),
			_div_free(lerpf(1.0, fog.b, amount), tint.b), 1.0)


## Addition (milestone 20 step 5; DECISIONS JU12): the cells shown in view before the current cross-fade and after it,
## [code][from, to][/code], one byte per cell row by row (non-zero = in view): the light (WorldLight.set_shown) shades
## only these, with [method shown_progress] between them, so the fog stays the authority on what is seen.
func shown_masks() -> Array[PackedByteArray]:
	return [_vis_from, _vis_to]


## Addition: the cross-fade's progress (1 = the "to" state shown).
func shown_progress() -> float:
	return _t


## Addition: grows whenever [method shown_masks] change (a build, a refresh, a cross-fade's start), so the light
## uploads the masks only then.
func shown_version() -> int:
	return _version


## Addition: the (void alpha, dim amount) the fog draws on [param cell] at the current progress: (1, 0) unexplored,
## (0, 1) explored out of view, (0, 0) in view (tests).
func shown_state(cell: Vector2i) -> Vector2:
	var i := _index(cell)
	if i < 0:
		return Vector2(1.0, 0.0)
	return Vector2(lerpf(_void_of(_exp_from, i), _void_of(_exp_to, i), _t),
			lerpf(_dim_of(_exp_from, _vis_from, i), _dim_of(_exp_to, _vis_to, i), _t))


## Addition (roadmap milestone 24; DECISIONS TB4; UI_DESIGN 36.2): draws the unexplored cells with [param mat] (a boss
## floor's backdrop, BossBackdrop) instead of the plain void colour; null restores the plain void. The cells stay
## opaque and their cross-fade is kept (the shader keeps the drawn alpha).
func set_void_material(mat: Material) -> void:
	_ensure_layers()
	_void_layer.material = mat
	_void_layer.queue_redraw()


## Addition (milestone 24, tests): the material the unexplored cells are drawn with (null: the plain void).
func void_material() -> Material:
	return _void_layer.material if _void_layer != null else null


func _ensure_layers() -> void:
	if _dim_layer != null:
		return
	_dim_layer = Node2D.new()
	_dim_layer.name = "Dim"
	var multiply := CanvasItemMaterial.new()
	multiply.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_dim_layer.material = multiply
	add_child(_dim_layer)
	_dim_layer.draw.connect(_draw_dim)
	_void_layer = Node2D.new()
	_void_layer.name = "Void"
	add_child(_void_layer)
	_void_layer.draw.connect(_draw_void)


func _copy_current() -> void:
	var n := _width * _height
	if _floor != null and _floor.explored.size() == n:
		_exp_to = _floor.explored.duplicate()
	else:
		_exp_to = PackedByteArray()
		_exp_to.resize(n)
	if _floor != null and _floor.visible.size() == n:
		_vis_to = _floor.visible.duplicate()
	else:
		_vis_to = PackedByteArray()
		_vis_to.resize(n)
	# Every caller sets the "from" masks in the same call, so the light reads both after it.
	_version += 1


func _set_progress(value: float) -> void:
	_t = value
	_redraw()


func _kill_fade() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null


func _redraw() -> void:
	if _dim_layer != null:
		_dim_layer.queue_redraw()
		_void_layer.queue_redraw()


func _index(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= _width or cell.y >= _height:
		return -1
	return cell.y * _width + cell.x


static func _void_of(explored: PackedByteArray, i: int) -> float:
	return 0.0 if i < explored.size() and explored[i] != 0 else 1.0


static func _dim_of(explored: PackedByteArray, visible_cells: PackedByteArray, i: int) -> float:
	if i >= explored.size() or explored[i] == 0:
		return 0.0
	return 0.0 if i < visible_cells.size() and visible_cells[i] != 0 else 1.0


static func _div(value: float, by: float) -> float:
	if by <= 0.001:
		return value
	return clampf(value / by, 0.0, 1.0)


# [param value] / [param by] without the clamp to 1 (at most 1000: a black tint channel shows nothing anyway).
static func _div_free(value: float, by: float) -> float:
	if by <= 0.001:
		return value
	return minf(value / by, 1000.0)


# The multiply layer: explored cells out of view, as runs of equal dimming per row.
func _draw_dim() -> void:
	for y in _height:
		var run_start := 0
		var run_value := -1.0
		for x in _width + 1:
			var value := -1.0
			if x < _width:
				var i := y * _width + x
				value = lerpf(_dim_of(_exp_from, _vis_from, i), _dim_of(_exp_to, _vis_to, i), _t)
			if value != run_value:
				if run_value > 0.0:
					_dim_layer.draw_rect(Rect2(run_start * CELL, y * CELL, (x - run_start) * CELL, CELL),
							dim_color(run_value, _tint))
				run_start = x
				run_value = value


# The void layer: unexplored cells, as runs of equal alpha per row.
func _draw_void() -> void:
	for y in _height:
		var run_start := 0
		var run_value := -1.0
		for x in _width + 1:
			var value := -1.0
			if x < _width:
				var i := y * _width + x
				value = lerpf(_void_of(_exp_from, i), _void_of(_exp_to, i), _t)
			if value != run_value:
				if run_value > 0.0:
					var c := _void_color
					c.a = run_value
					_void_layer.draw_rect(Rect2(run_start * CELL, y * CELL, (x - run_start) * CELL, CELL), c)
				run_start = x
				run_value = value
