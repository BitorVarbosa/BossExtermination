class_name HintChip
extends PanelContainer
## The cursor hint chip (UI_DESIGN 3.4, 12.2) on the Overlay's Cursor layer: what a left click does on the hovered
## cell ("TRAVEL 7", "ATTACK · KILL", "NO PATH"), in micro bold capitals at the pointer + (12, 12), flipping to the
## left or above the pointer when it would leave its bounds (the map area). The play module decides the text;
## Overlay.show_hint / hide_hint drive it. Mouse-transparent.

## The chip's offset from the pointer.
const OFFSET := Vector2(12, 12)

## The area the chip stays inside (empty = the canvas).
var bounds: Rect2 = Rect2()

var _label: Label


func _init() -> void:
	theme_type_variation = &"HintChip"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	visible = false
	_label = Label.new()
	_label.theme_type_variation = &"MicroBoldLabel"
	_label.uppercase = true
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


## Shows [param text] beside the pointer, kept inside [param area] (empty = the canvas); "" hides the chip.
func show_text(text: String, area: Rect2 = Rect2()) -> void:
	if text.is_empty():
		visible = false
		return
	bounds = area
	_label.text = text
	visible = true
	reset_size()
	if is_inside_tree():
		place_at(get_viewport().get_mouse_position())


## The chip's text ("" while hidden).
func hint_text() -> String:
	return _label.text if visible else ""


## Puts the chip beside [param pointer] (canvas coordinates), flipping near the bounds' edges.
func place_at(pointer: Vector2) -> void:
	var area := bounds
	if not area.has_area():
		area = get_viewport_rect() if is_inside_tree() else Rect2(Vector2.ZERO, Vector2(960, 540))
	var chip := get_combined_minimum_size()
	size = chip
	var spot := pointer + OFFSET
	if spot.x + chip.x > area.end.x:
		spot.x = pointer.x - OFFSET.x - chip.x
	if spot.y + chip.y > area.end.y:
		spot.y = pointer.y - OFFSET.y - chip.y
	spot.x = clampf(spot.x, area.position.x, maxf(area.position.x, area.end.x - chip.x))
	spot.y = clampf(spot.y, area.position.y, maxf(area.position.y, area.end.y - chip.y))
	position = spot.floor()


func _process(_delta: float) -> void:
	if visible:
		place_at(get_viewport().get_mouse_position())
