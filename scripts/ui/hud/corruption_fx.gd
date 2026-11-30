class_name CorruptionFx
extends ColorRect
## BE phase C3 (GDD §16.8 "World"): the corruption's moments over the map area, in the hunt's colour. A stage change
## or the 75 % warning sends a dark ripple from the map area's edges (the vignette's depth 0 → 48 → 0 canvas px over
## 0.8 s); from the 90 % warning the **corruption vignette** stays: 48 canvas px deep, alpha 0.15 ↔ 0.35 on a 1.2-s sine,
## Bayer-dithered (DD's vignette.gdshader, so it stays pixel art at every UI scale). Reduce flashing holds the vignette
## at 0.25 and shows no ripple. Mouse-transparent, behind every other map-area part of the HUD (layer 10 under the
## tracker, the banners and the chips; GDD §15.1 puts screen effects on layer 1, which the world view owns: drawn here
## it still sits over the world and under the HUD).

## The shader (DD's vignette: Bayer-dithered edges in canvas px of this rect).
const SHADER := preload("res://scripts/view/fx/vignette.gdshader")
## The ripple: its deepest reach and its time.
const RIPPLE_DEPTH := 48.0
const RIPPLE_SECONDS := 0.8
## The vignette: its depth, its alpha range and period, its held alpha with Reduce flashing.
const VIGNETTE_DEPTH := 48.0
const VIGNETTE_LOW := 0.15
const VIGNETTE_HIGH := 0.35
const VIGNETTE_PERIOD := 1.2
const VIGNETTE_HELD := 0.25

var _material: ShaderMaterial
var _ripple_started: float = -1.0
var _vignette_on: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	color = Color.WHITE
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	material = _material
	_material.set_shader_parameter(&"vignette", 0.0)
	_material.set_shader_parameter(&"band", 0.0)
	_material.set_shader_parameter(&"shade", 0.0)
	visible = false
	set_process(false)
	resized.connect(_on_resized)


## A stage change or the 75 % warning: the dark ripple from the edges (none with Reduce flashing).
func ripple() -> void:
	if UiMotion.reduce_flashing():
		return
	_ripple_started = UiMotion.now()
	_update()


## The corruption vignette from the 90 % warning (on stays on; off for a new hunt).
func set_vignette(on: bool) -> void:
	_vignette_on = on
	_update()


## Whether the vignette is on (tests).
func is_vignette_on() -> bool:
	return _vignette_on


## Whether the ripple plays (tests).
func is_rippling() -> bool:
	return _ripple_started >= 0.0


## The vignette's depth and alpha drawn now ([code]{depth, alpha}[/code], tests).
func drawn() -> Dictionary:
	return {"depth": float(_material.get_shader_parameter(&"vignette_depth")),
		"alpha": float(_material.get_shader_parameter(&"vignette_alpha")),
		"on": float(_material.get_shader_parameter(&"vignette")) > 0.0}


func _process(_delta: float) -> void:
	_update()


func _update() -> void:
	var now := UiMotion.now()
	var depth := 0.0
	var alpha := 0.0
	if _ripple_started >= 0.0:
		var t := (now - _ripple_started) / RIPPLE_SECONDS
		if t >= 1.0:
			_ripple_started = -1.0
		else:
			depth = RIPPLE_DEPTH * sin(PI * t)
			alpha = 0.5
	if _vignette_on:
		var pulse := VIGNETTE_HELD
		if not UiMotion.reduce_flashing():
			pulse = lerpf(VIGNETTE_LOW, VIGNETTE_HIGH, 0.5 - 0.5 * cos(TAU * now / VIGNETTE_PERIOD))
		depth = maxf(depth, VIGNETTE_DEPTH)
		alpha = maxf(alpha, pulse)
	var drawing := depth >= 1.0 and alpha > 0.0
	visible = drawing
	set_process(_ripple_started >= 0.0 or _vignette_on)
	if not drawing:
		_material.set_shader_parameter(&"vignette", 0.0)
		return
	_material.set_shader_parameter(&"tint", UiPalette.hunt())
	_material.set_shader_parameter(&"rect_size", size)
	_material.set_shader_parameter(&"vignette", 1.0)
	_material.set_shader_parameter(&"vignette_depth", depth)
	_material.set_shader_parameter(&"vignette_alpha", alpha)


func _on_resized() -> void:
	_material.set_shader_parameter(&"rect_size", size)
