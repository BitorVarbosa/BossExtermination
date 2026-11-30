class_name FogLayer
extends Node2D
## The fog of war (GDD §4.9, §18.8; §18.4 FogView → a shader quad on R8 masks; DD's DECISIONS G15): unexplored cells
## in the void, explored cells out of view dimmed by UiPalette.FOG_SEEN, from WorldMap.explored and visible. The
## simulation updates the field of view at the end of a round; the replay cross-fades the fog to it over 0.12 s from the
## batch's first beat, so the picture never shows the future early.
##
## One quad draws it (fog_layer.gdshader, multiply blending) over the grid and the sea beyond it. The WorldMap's explored
## and visible bytes are two R8 textures the size of the grid, uploaded as they are (no conversion loop); the state
## before the round and the state after it are two such pairs, swapped at each cross-fade, so a round uploads one pair
## (2 × 9 KB for the 96 × 96 island) and the shader mixes the two by the fade's progress. The node sits at z 10 in
## the world view, above every entity, so remembered corpses, piles and props are dimmed with the ground under them.
## The CPU keeps copies of the masks for the queries (is_shown_visible, the views' fog rule).

## The fog drawn beyond the grid on every side, in cells (the sea's margin: off the grid is unexplored).
const MARGIN := TerrainLayers.SEA_MARGIN
## A cell's state bytes in the R8 textures.
const STATE_UNEXPLORED := 0
const STATE_EXPLORED := 128
const STATE_VISIBLE := 255

const _SHADER := preload("res://scripts/view/fog_layer.gdshader")

var _floor: WorldMap = null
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
var _tint: Color = Color.WHITE
var _quad: Node2D = null
var _material: ShaderMaterial = null
var _tex_from: Array[ImageTexture] = []
var _tex_to: Array[ImageTexture] = []
# Bumped whenever the shown masks change (shown_version); counts the texture uploads too (tests).
var _version: int = 0
var _uploads: int = 0
var _void_material: Material = null


func _ready() -> void:
	_ensure_quad()


## Starts showing [param dfloor] (its current explored and visible cells).
func build(dfloor: WorldMap) -> void:
	_ensure_quad()
	_kill_fade()
	_floor = dfloor
	_width = dfloor.width if dfloor != null else 0
	_height = dfloor.height if dfloor != null else 0
	_tex_from.clear()
	_tex_to.clear()
	_copy_current()
	_exp_from = _exp_to.duplicate()
	_vis_from = _vis_to.duplicate()
	_t = 1.0
	_upload(true)
	_quad.queue_redraw()


## Shows the floor's current explored and visible cells at once.
func refresh() -> void:
	_kill_fade()
	_copy_current()
	_exp_from = _exp_to.duplicate()
	_vis_from = _vis_to.duplicate()
	_t = 1.0
	_upload(true)


## Cross-fades from what is shown to the floor's current cells over [param duration] (0: at once). A fade still running
## is finished first, so the new one starts from what the screen shows.
func fade_to_current(duration: float) -> void:
	if _floor == null:
		return
	_kill_fade()
	_exp_from = _exp_to.duplicate()
	_vis_from = _vis_to.duplicate()
	_copy_current()
	if _exp_from == _exp_to and _vis_from == _vis_to:
		_t = 1.0
		_set_progress(1.0)
		return
	_upload(false)
	if duration <= 0.0 or not is_inside_tree():
		_set_progress(1.0)
		return
	_set_progress(0.0)
	_fade_tween = create_tween()
	_fade_tween.tween_method(_set_progress, 0.0, 1.0, duration).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)


## Whether [param cell] is shown in view now: the state the fog shows or is fading to (the views hide and reveal from
## it).
func is_shown_visible(cell: Vector2i) -> bool:
	var i := _index(cell)
	return i >= 0 and i < _vis_to.size() and _vis_to[i] != 0


## Whether [param cell] is shown explored (remembered or in view).
func is_shown_explored(cell: Vector2i) -> bool:
	var i := _index(cell)
	return i >= 0 and i < _exp_to.size() and _exp_to[i] != 0


## Whether a cross-fade is running.
func is_fading() -> bool:
	return _fade_tween != null and _fade_tween.is_valid() and _fade_tween.is_running()


## The World's ambient tint (WorldView's CanvasModulate): the quad is drawn divided by it, so a remembered cell reaches
## the screen as tile × tint × fog_seen.
func set_tint_compensation(tint: Color) -> void:
	_tint = tint
	_ensure_quad()
	_material.set_shader_parameter(&"inv_tint", Color(_inv(tint.r), _inv(tint.g), _inv(tint.b), 1.0))


## The tint the fog compensates (white by default).
func tint_compensation() -> Color:
	return _tint


## The cells shown in view before the current cross-fade and after it, [code][from, to][/code], one byte per cell row
## by row (non-zero = in view).
func shown_masks() -> Array[PackedByteArray]:
	return [_vis_from, _vis_to]


## The cross-fade's progress (1 = the "to" state shown).
func shown_progress() -> float:
	return _t


## Grows whenever [method shown_masks] change (a build, a refresh, a cross-fade's start).
func shown_version() -> int:
	return _version


## The number of state uploads to the GPU so far (tests: one per round that changed the view).
func upload_count() -> int:
	return _uploads


## The textures the quad reads the state after the round from, [code][explored, visible][/code] (tests).
func state_textures() -> Array[ImageTexture]:
	return _tex_to.duplicate()


## The (void alpha, dim amount) the fog draws on [param cell] at the current progress: (1, 0) unexplored, (0, 1)
## explored out of view, (0, 0) in view (tests).
func shown_state(cell: Vector2i) -> Vector2:
	var i := _index(cell)
	if i < 0:
		return Vector2(1.0, 0.0)
	return Vector2(lerpf(_void_of(_exp_from, i), _void_of(_exp_to, i), _t),
			lerpf(_dim_of(_exp_from, _vis_from, i), _dim_of(_exp_to, _vis_to, i), _t))


## The state byte of [param cell] after the round (STATE_*; tests read what the GPU gets).
func state_byte(cell: Vector2i) -> int:
	var i := _index(cell)
	if i < 0:
		return STATE_UNEXPLORED
	return _byte_of(_exp_to, _vis_to, i)


## DD's boss-floor backdrop drew the unexplored cells with its own material; the island's void is black, so the
## material is only kept (BossBackdrop still sets and reads it).
func set_void_material(mat: Material) -> void:
	_void_material = mat


## The material set by [method set_void_material] (null: none).
func void_material() -> Material:
	return _void_material


## The quad's material (tests and captures).
func fog_material() -> ShaderMaterial:
	_ensure_quad()
	return _material


func _ensure_quad() -> void:
	if _quad != null:
		return
	_material = ShaderMaterial.new()
	_material.shader = _SHADER
	_material.set_shader_parameter(&"cell", float(Grid.CELL))
	_material.set_shader_parameter(&"seen", UiPalette.FOG_SEEN)
	_quad = Node2D.new()
	_quad.name = "Quad"
	_quad.material = _material
	add_child(_quad)
	_quad.draw.connect(_draw_quad)


func _draw_quad() -> void:
	if _width <= 0 or _height <= 0:
		return
	var m := float(MARGIN * Grid.CELL)
	_quad.draw_rect(Rect2(-m, -m, _width * Grid.CELL + 2.0 * m, _height * Grid.CELL + 2.0 * m), Color.WHITE)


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
	_version += 1


# Uploads the state after the round (the WorldMap's explored and visible bytes as they are); the pair shown before it
# becomes the "from" one. [param both]: both pairs get the state (a build, a refresh).
func _upload(both: bool) -> void:
	if _width <= 0 or _height <= 0:
		return
	var explored := Image.create_from_data(_width, _height, false, Image.FORMAT_R8, _exp_to)
	var seen := Image.create_from_data(_width, _height, false, Image.FORMAT_R8, _vis_to)
	if both or _tex_from.size() != 2 or _tex_to.size() != 2:
		_tex_from = [ImageTexture.create_from_image(explored), ImageTexture.create_from_image(seen)]
		_tex_to = [ImageTexture.create_from_image(explored), ImageTexture.create_from_image(seen)]
	else:
		var old_from := _tex_from
		_tex_from = _tex_to
		_tex_to = old_from
		_tex_to[0].update(explored)
		_tex_to[1].update(seen)
	_uploads += 1
	_material.set_shader_parameter(&"explored_from", _tex_from[0])
	_material.set_shader_parameter(&"visible_from", _tex_from[1])
	_material.set_shader_parameter(&"explored_to", _tex_to[0])
	_material.set_shader_parameter(&"visible_to", _tex_to[1])
	_material.set_shader_parameter(&"grid_size", Vector2(_width, _height))
	_quad.queue_redraw()


func _set_progress(value: float) -> void:
	_t = value
	if _material != null:
		_material.set_shader_parameter(&"progress", value)


func _kill_fade() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null


func _index(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= _width or cell.y >= _height:
		return -1
	return cell.y * _width + cell.x


static func _byte_of(explored: PackedByteArray, visible_cells: PackedByteArray, i: int) -> int:
	if i < visible_cells.size() and visible_cells[i] != 0:
		return STATE_VISIBLE
	if i < explored.size() and explored[i] != 0:
		return STATE_EXPLORED
	return STATE_UNEXPLORED


static func _void_of(explored: PackedByteArray, i: int) -> float:
	return 0.0 if i < explored.size() and explored[i] != 0 else 1.0


static func _dim_of(explored: PackedByteArray, visible_cells: PackedByteArray, i: int) -> float:
	if i >= explored.size() or explored[i] == 0:
		return 0.0
	return 0.0 if i < visible_cells.size() and visible_cells[i] != 0 else 1.0


static func _inv(value: float) -> float:
	return 1.0 / value if value > 0.001 else 1.0
