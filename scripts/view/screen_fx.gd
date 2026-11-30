class_name ScreenFx
extends CanvasLayer
## The screen effects over the map (milestone 20 step 3; DECISIONS JU9; ARCHITECTURE §39.4; UI_DESIGN 32.4): the hero's
## damage band, a few dithered `danger` pixels on the map's edges facing the blow for 0.25 s, and the low-health
## vignette, dithered red edges that breathe with the heartbeat under a quarter of the hero's health. One rect over the
## map area (the canvas minus the sidebar) draws both through vignette.gdshader, so nothing is blended and every pixel
## is a whole canvas pixel. A CanvasLayer of dungeon_view.tscn (%ScreenFx, layer 1 after the overlays, under the void
## curtain and the HUD).
##
## Who drives it: the replay asks for the band on a hit on the hero (ReplayStage.damage_band); the HUD's HeartbeatLoop
## starts, paces and stops the vignette (Hud.bind connects HeartbeatLoop.rate_changed and beat_played). It changes no
## game state. Reduce flashing (EntityView.reduce_flashing) holds both still: a static band for its time, a static
## vignette while the health is low; the heartbeat still sounds.
## Addition (milestone 20 step 5; DECISIONS JU13; UI_DESIGN 32.7): the map's edge shade, a still darkening of the map
## area's edges ([method set_edge_shade]: 12 % at the Full light, 6 % at Soft, none when the light is off), drawn by
## the same rect under the band and the vignette.

## The vignette's strength right after a beat.
const VIGNETTE_PEAK := 1.0
## The strength it breathes down to before the next beat.
const VIGNETTE_REST := 0.5
## The strength held still under Reduce flashing.
const VIGNETTE_STILL := 0.75
## The band's strength held still under Reduce flashing.
const BAND_STILL := 0.75
## A blow's direction counts toward an edge past this (sin 22.5°): a diagonal blow lights two edges, a corner.
const EDGE_LEAN := 0.38
## Addition (milestone 20 step 5): how deep the edge shade reaches, in canvas pixels, and its dithered steps.
const SHADE_DEPTH := 64.0
const SHADE_STEP := 0.04

const _SHADER := preload("res://scripts/view/fx/vignette.gdshader")

var _timings: VisualTimings = VisualTimings.defaults()
var _rect: ColorRect = null
var _material: ShaderMaterial = null
var _band: float = 0.0
var _band_time: float = 0.0
var _band_duration: float = 0.0
var _band_edges: Vector4 = Vector4.ZERO
var _interval: float = 0.0
var _since_beat: float = 0.0
var _vignette: float = 0.0
var _shade: float = 0.0


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = _SHADER
	_rect = ColorRect.new()
	_rect.name = "Effects"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.color = Color.WHITE
	_rect.material = _material
	_rect.visible = false
	add_child(_rect)
	if not get_viewport().size_changed.is_connected(_layout):
		get_viewport().size_changed.connect(_layout)
	_layout()
	_apply()
	set_process(false)


## The depths of the band and the vignette (DungeonView passes the replay's resource).
func set_timings(visual_timings: VisualTimings) -> void:
	if visual_timings != null:
		_timings = visual_timings
		_apply()


## The hit on the hero came from [param toward] (the direction from the hero to its attacker; zero: no side, every
## edge): a band on the edges facing it for [param duration] seconds (the replay's scaled damage_band), fading by
## dither, or held still under Reduce flashing. A duration of 0 (the Instant speed) shows nothing.
func damage_band(toward: Vector2, duration: float) -> void:
	if duration <= 0.0:
		return
	_band_edges = edges_toward(toward)
	_band_duration = duration
	_band_time = 0.0
	_band = BAND_STILL if _still() else 1.0
	_wake()


## The edges facing [param toward] as (left, top, right, bottom), 1 for an edge the band is drawn on; every edge for
## no direction.
static func edges_toward(toward: Vector2) -> Vector4:
	if toward == Vector2.ZERO:
		return Vector4(1.0, 1.0, 1.0, 1.0)
	var d := toward.normalized()
	return Vector4(1.0 if d.x < -EDGE_LEAN else 0.0, 1.0 if d.y < -EDGE_LEAN else 0.0,
			1.0 if d.x > EDGE_LEAN else 0.0, 1.0 if d.y > EDGE_LEAN else 0.0)


## The heartbeat's pace changed (HeartbeatLoop.rate_changed): the vignette shows while [param interval] is above 0,
## breathing once per beat; 0 hides it.
func set_low_health(interval: float) -> void:
	var was := _interval
	_interval = maxf(interval, 0.0)
	if _interval > 0.0 and was <= 0.0:
		# Until the first beat (it comes on the next frame) the vignette rests.
		_since_beat = _interval
	_wake()


## A heartbeat played (HeartbeatLoop.beat_played): the vignette swells and breathes back down over the beat.
func breathe(_interval_now: float = 0.0) -> void:
	if _interval <= 0.0:
		return
	_since_beat = 0.0
	_wake()


## Addition (tests): the band's strength now (0 when none shows).
func band_amount() -> float:
	return _band


## Addition (tests): the edges the band is drawn on (left, top, right, bottom).
func band_edges() -> Vector4:
	return _band_edges


## Addition (tests): the vignette's strength now (0 when none shows).
func vignette_amount() -> float:
	return _vignette


## Addition (tests): whether the band or the low-health vignette shows (the edge shade is [method edge_shade]).
func is_showing() -> bool:
	return _band > 0.0 or _vignette > 0.0


## Addition (milestone 20 step 5): the map's edge shade, its darkening at the very edge (0 = none; DungeonView sets it
## from the Light setting). Still: Reduce flashing has nothing to hold.
func set_edge_shade(amount: float) -> void:
	_shade = clampf(amount, 0.0, 1.0)
	_apply()


## Addition (tests): the edge shade in use.
func edge_shade() -> float:
	return _shade


## Addition (tests): whether the rect draws (the shade, the band or the vignette).
func is_drawing() -> bool:
	return _rect != null and _rect.visible


## Addition: advances the band and the vignette by [param delta] seconds (_process; tests step it by hand).
func advance(delta: float) -> void:
	var still := _still()
	if _band_duration > 0.0:
		_band_time += maxf(delta, 0.0)
		if _band_time >= _band_duration:
			_band = 0.0
			_band_duration = 0.0
		else:
			_band = BAND_STILL if still else 1.0 - _band_time / _band_duration
	if _interval > 0.0:
		if still:
			_vignette = VIGNETTE_STILL
		else:
			_since_beat += maxf(delta, 0.0)
			var t := clampf(_since_beat / _interval, 0.0, 1.0)
			_vignette = lerpf(VIGNETTE_PEAK, VIGNETTE_REST, 1.0 - (1.0 - t) * (1.0 - t))
	else:
		_vignette = 0.0
	_apply()


func _process(delta: float) -> void:
	advance(delta)
	if _band_duration <= 0.0 and _interval <= 0.0:
		set_process(false)


func _wake() -> void:
	advance(0.0)
	if is_inside_tree():
		set_process(true)


func _still() -> bool:
	return EntityView.reduce_flashing


func _layout() -> void:
	if _rect == null or not is_inside_tree():
		return
	var area := CameraRig.map_area_of(get_viewport().get_visible_rect().size)
	_rect.position = area.position
	_rect.size = area.size
	if _material != null:
		_material.set_shader_parameter(&"rect_size", area.size)


func _apply() -> void:
	if _material == null:
		return
	_material.set_shader_parameter(&"tint", UiPalette.DANGER)
	_material.set_shader_parameter(&"vignette", _vignette)
	_material.set_shader_parameter(&"vignette_depth", _timings.vignette_depth)
	_material.set_shader_parameter(&"band", _band)
	_material.set_shader_parameter(&"band_depth", _timings.damage_band_depth)
	_material.set_shader_parameter(&"band_edges", _band_edges)
	_material.set_shader_parameter(&"shade", _shade)
	_material.set_shader_parameter(&"shade_depth", SHADE_DEPTH)
	_material.set_shader_parameter(&"shade_step", SHADE_STEP)
	_material.set_shader_parameter(&"shade_color", UiPalette.VOID)
	_rect.visible = _band > 0.0 or _vignette > 0.0 or _shade > 0.0
