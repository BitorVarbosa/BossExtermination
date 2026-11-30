class_name BossBackdrop
extends Node2D
## A boss floor's backdrop (roadmap milestone 24; DECISIONS TB4; UI_DESIGN 36.2): while the floor shown holds a boss
## whose kind names a backdrop (EntityTemplate.backdrop: the Unspeakable's &"giygas", Ereshkigal's &"cosmos"), its
## animated shader fills the place, as the user chose ("behind and faintly over"):
## [br]- behind the map: a full-screen layer under the world (canvas layer [constant BACK_LAYER]) where nothing is drawn;
## [br]- the unexplored cells: the fog's void layer draws with the same shader (FogView.set_void_material), opaque, its
##   cross-fade kept, so the void is the backdrop and still hides the map;
## [br]- over the floor: a faint veil ([constant VEIL_STRENGTH]) drawn in the world above the fog and the light, under
##   the bars and texts of the overlays layer.
## [br]The shaders read screen coordinates, so the three show one continuous pattern; it stays on the floor for its
## whole stay (the place's feel, not the fight's). Presentation only: no draw, nothing reaches the run. DungeonView owns
## it (a child of the world, beside BossStorm) and gives it itself ([method bind]).

## The canvas layer of the full backdrop, under the world (layer 0).
const BACK_LAYER := -1
## The veil's opacity over the floor (the user's "low opacity").
const VEIL_STRENGTH := 0.12
## The veil's z in the world: above the fog (10), under the boss storm's bolt (200).
const VEIL_Z := 150
## How far past the floor's edges the veil reaches, in pixels (the camera may show beyond the map).
const VEIL_MARGIN := 4096.0
## The shaders by backdrop key.
const SHADERS := {
	&"giygas": preload("res://scripts/view/fx/giygas_backdrop.gdshader"),
	&"cosmos": preload("res://scripts/view/fx/cosmos_backdrop.gdshader"),
}

var _view: DungeonView = null
var _key: StringName = &""
var _layer: CanvasLayer = null
var _back: ColorRect = null
var _veil: ShaderMaterial = null
var _void: ShaderMaterial = null


func _init() -> void:
	z_index = VEIL_Z


## Binds the backdrop to [param view] (its floor and fog) and builds the layer behind the world.
func bind(view: DungeonView) -> void:
	_view = view
	if _layer != null:
		return
	_layer = CanvasLayer.new()
	_layer.name = "BackdropLayer"
	_layer.layer = BACK_LAYER
	add_child(_layer)
	_back = ColorRect.new()
	_back.name = "Backdrop"
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back.color = Color.WHITE
	_back.visible = false
	_layer.add_child(_back)


## The key of the backdrop shown (&"" for none; tests and the debug cheat).
func shown_key() -> StringName:
	return _key


## The backdrop [param dfloor] calls for: its boss's kind's key, or &"" (no floor, no boss, no backdrop, or a key with
## no shader).
static func key_of(dfloor: DungeonFloor) -> StringName:
	if dfloor == null or dfloor.boss == null or dfloor.boss.template == null:
		return &""
	var key := dfloor.boss.template.backdrop
	return key if SHADERS.has(key) else &""


## The material of [param key]'s shader at [param strength] ([param keep_alpha] for the fog's void); null for no key.
static func material_for(key: StringName, strength: float, keep_alpha: bool = false) -> ShaderMaterial:
	if not SHADERS.has(key):
		return null
	var mat := ShaderMaterial.new()
	mat.shader = SHADERS[key]
	mat.set_shader_parameter(&"strength", strength)
	mat.set_shader_parameter(&"keep_alpha", keep_alpha)
	return mat


func _process(_delta: float) -> void:
	refresh()


## Shows the backdrop the floor shown calls for (or none), at once; called every frame, it only acts on a change.
func refresh() -> void:
	var key := key_of(_view.current_floor()) if _view != null else &""
	if key == _key:
		return
	_key = key
	var fog := _view.fog() if _view != null else null
	if key == &"":
		_veil = null
		_void = null
		material = null
		if _back != null:
			_back.visible = false
			_back.material = null
		if fog != null:
			fog.set_void_material(null)
		queue_redraw()
		return
	var pixel := _pixel_size()
	var back := material_for(key, 1.0)
	_veil = material_for(key, VEIL_STRENGTH)
	_void = material_for(key, 1.0, true)
	for mat: ShaderMaterial in [back, _veil, _void]:
		mat.set_shader_parameter(&"pixel", pixel)
	if _back != null:
		_back.material = back
		_back.visible = true
	material = _veil
	if fog != null:
		fog.set_void_material(_void)
	queue_redraw()


func _draw() -> void:
	if _veil == null or _view == null or _view.current_floor() == null:
		return
	var dfloor := _view.current_floor()
	var size := Vector2(dfloor.width, dfloor.height) * DungeonView.CELL_SIZE
	draw_rect(Rect2(-Vector2.ONE * VEIL_MARGIN, size + Vector2.ONE * VEIL_MARGIN * 2.0), Color.WHITE)


# Screen pixels per art pixel (the window's stretch over the canvas, at least 1), so the pattern's blocks match the
# tiles' pixels.
func _pixel_size() -> float:
	if not is_inside_tree():
		return 2.0
	var scale_x := get_viewport().get_final_transform().get_scale().x
	return maxf(1.0, roundf(scale_x))
