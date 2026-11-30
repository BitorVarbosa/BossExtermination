class_name DragGhost
extends Control
## What follows the pointer during a drag (UI_DESIGN 2.4, 6.6): the dragged icon at 1:1 and 85 % alpha with its count
## chip, centred on the pointer, on the Overlay's Cursor layer. Godot's own drag preview is never used (it can draw
## under CanvasLayers): drag sources call set_drag_preview(Control.new()) and Overlay.begin_drag_ghost; the Overlay
## ends the ghost when the drag ends. The chip uses the ItemSlot variation's chip colours and font. Mouse-transparent.

## The ghost's alpha.
const ALPHA := 0.85
## The icon's side.
const ICON := 32

## The dragged icon.
var icon_texture: Texture2D = null
## The count chip's text ("" = none).
var count_text: String = ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	size = Vector2(ICON, ICON)
	visible = false


## Starts following the pointer with [param texture] and [param count] (a count chip; "" for none).
func begin(texture: Texture2D, count: String = "") -> void:
	icon_texture = texture
	count_text = count
	visible = texture != null
	_follow()
	_start_lift()
	queue_redraw()


## Stops and hides the ghost.
func end() -> void:
	visible = false
	icon_texture = null
	count_text = ""


## Whether the ghost is showing.
func is_active() -> bool:
	return visible


func _process(_delta: float) -> void:
	if visible:
		_follow()


func _follow() -> void:
	if not is_inside_tree():
		return
	position = (get_viewport().get_mouse_position() - Vector2(ICON, ICON) / 2.0).floor()


## Addition (milestone 20 step 6; DECISIONS JU15; UI_DESIGN 32.6 "Drag and drop"): the icon is drawn lifted
## [constant LIFT] px over a 1-px shadow (its silhouette 1 px down and right, at [constant SHADOW_ALPHA]); it rises
## over [constant LIFT_SECONDS] when the drag starts, a whole pixel at a time.
const LIFT := 2
const LIFT_SECONDS := 0.06
const SHADOW_ALPHA := 0.5

var _lift: int = 0
var _lift_tween: Tween = null


## Addition: how far the icon is lifted now, in pixels (tests).
func lift() -> int:
	return _lift


func _start_lift() -> void:
	if _lift_tween != null and _lift_tween.is_valid():
		_lift_tween.kill()
	_set_lift(0)
	# Milestone 21 step 1 (DECISIONS MJ11): Interface motion Off draws no lift (the shadow stays).
	if UiMotion.motion_off():
		return
	if not is_inside_tree():
		_set_lift(LIFT)
		return
	_lift_tween = create_tween()
	_lift_tween.tween_method(func(t: float) -> void: _set_lift(roundi(t * LIFT)), 0.0, 1.0, LIFT_SECONDS) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_lift(pixels: int) -> void:
	if pixels != _lift:
		_lift = pixels
		queue_redraw()


func _draw() -> void:
	if icon_texture == null:
		return
	var icon := Rect2(0, -_lift, ICON, ICON)
	draw_texture_rect(icon_texture, Rect2(icon.position + Vector2(1, 1), icon.size), false,
			Color(UiPalette.BORDER_LO, SHADOW_ALPHA))
	draw_texture_rect(icon_texture, icon, false, Color(1, 1, 1, ALPHA))
	if count_text.is_empty():
		return
	var font := get_theme_font(&"chip_font", &"ItemSlot")
	var font_size := get_theme_font_size(&"chip_font_size", &"ItemSlot")
	if font == null:
		return
	var width := ceilf(font.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var chip := Rect2(ICON - width - 2.0, ICON - 9.0 - _lift, width + 2.0, 9.0)
	draw_rect(chip, get_theme_color(&"letter_chip", &"ItemSlot"))
	font.draw_string(get_canvas_item(), Vector2(chip.position.x + 1.0, chip.position.y + 7.0), count_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, get_theme_color(&"count_color", &"ItemSlot"))
