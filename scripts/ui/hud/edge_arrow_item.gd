class_name EdgeArrowItem
extends Control
## One edge arrow (UI_DESIGN 3.4, 10.5 EdgeArrow): a 10×10 UiGlyphs arrow (the EdgeArrow variation, modulated with its
## danger or warning colour) and, when the enemy threatens the hero, its threat number in a 13-px ThreatChip on the
## side toward the free rect's inside. The item takes the mouse over the arrow and the chip only: hover shows the
## enemy's tooltip, a click looks at it; while aiming it is passive and lets the mouse through to the map ([method
## set_passive]). EdgeArrows places and fills it.

## Proposed addition: The arrow was clicked.
signal clicked_arrow(entity_id: int)

## Proposed addition: The threat chip's height (a 13-px ThreatChip).
const CHIP_HEIGHT := 13

## Proposed addition: The enemy pointed at.
var entity_id: int = 0
## Proposed addition: The UiGlyphs arrow drawn (&"arrow_ne"...).
var glyph: StringName = &""
## Proposed addition: Whether it threatens the hero (danger colour).
var danger: bool = false
## Proposed addition: [code]func(item: EdgeArrowItem) -> TooltipContent[/code].
var tooltip_provider: Callable = Callable()

var _arrow: TextureRect
var _chip: UiChip


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_arrow = TextureRect.new()
	_arrow.theme_type_variation = &"EdgeArrow"
	_arrow.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.size = Vector2(EdgeArrows.ARROW_SIZE, EdgeArrows.ARROW_SIZE)
	add_child(_arrow)
	_chip = UiChip.new("", &"ThreatChip")
	_chip.visible = false
	add_child(_chip)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


## Proposed addition: Shows the arrow [param arrow_glyph] for entity [param id], in danger or warning (in the hunt's
## colour for the boss, [param hunt]), with the threat
## [param number] ("" = no chip).
func show_arrow(id: int, arrow_glyph: StringName, is_danger: bool, number: String, hunt: bool = false) -> void:
	if id != entity_id:
		Overlay.hide_tooltip(self)
	entity_id = id
	danger = is_danger
	if arrow_glyph != glyph:
		glyph = arrow_glyph
		_arrow.texture = UiGlyphs.texture(arrow_glyph)
	_arrow.self_modulate = get_theme_color(&"danger" if is_danger else &"warning", &"EdgeArrow")
	# BE phase C3 (GDD §4.11, §15.3): the boss's arrow is drawn in the hunt's colour.
	if hunt:
		_arrow.self_modulate = UiPalette.hunt()
	_chip.visible = not number.is_empty()
	if _chip.visible:
		_chip.text = number
		_chip.size = _chip.get_combined_minimum_size()
	visible = true


## Proposed addition: Places the arrow's top-left at [param arrow_spot] (canvas coordinates), the chip on
## [param chip_side] (SIDE_LEFT or SIDE_RIGHT), kept inside [param bounds].
func place(arrow_spot: Vector2, chip_side: int, bounds: Rect2) -> void:
	var chip_size := _chip.size if _chip.visible else Vector2.ZERO
	var arrow_rect := Rect2(arrow_spot, Vector2(EdgeArrows.ARROW_SIZE, EdgeArrows.ARROW_SIZE))
	var chip_rect := Rect2()
	if _chip.visible:
		var chip_y := arrow_rect.position.y + floorf((arrow_rect.size.y - chip_size.y) / 2.0)
		if chip_side == SIDE_LEFT:
			chip_rect = Rect2(arrow_rect.position.x - EdgeArrows.CHIP_GAP - chip_size.x, chip_y, chip_size.x, chip_size.y)
		else:
			chip_rect = Rect2(arrow_rect.end.x + EdgeArrows.CHIP_GAP, chip_y, chip_size.x, chip_size.y)
		chip_rect.position.y = clampf(chip_rect.position.y, bounds.position.y, bounds.end.y - chip_size.y)
	var whole := arrow_rect.merge(chip_rect) if _chip.visible else arrow_rect
	position = whole.position
	size = whole.size
	_arrow.position = arrow_rect.position - whole.position
	_arrow.size = arrow_rect.size
	if _chip.visible:
		_chip.position = chip_rect.position - whole.position


## Addition: [param passive] lets the mouse through to the map under the arrow (while aiming: EdgeArrows.set_aiming),
## hiding its tooltip; false takes the mouse again.
func set_passive(passive: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE if passive else Control.MOUSE_FILTER_STOP
	if passive:
		Overlay.hide_tooltip(self)


## Addition: whether it lets the mouse through.
func is_passive() -> bool:
	return mouse_filter == Control.MOUSE_FILTER_IGNORE


## Proposed addition: Hides it.
func hide_arrow() -> void:
	Overlay.hide_tooltip(self)
	visible = false
	entity_id = 0


## Proposed addition: The threat number shown ("" when none).
func number_text() -> String:
	return _chip.text if _chip.visible else ""


## Proposed addition: The threat chip's width (0 when no chip shows).
func chip_width() -> float:
	return _chip.size.x if _chip.visible else 0.0


## Proposed addition: The arrow's offset inside the item.
func arrow_offset() -> Vector2:
	return _arrow.position


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT and entity_id != 0 \
			and not is_passive():
		accept_event()
		clicked_arrow.emit(entity_id)


func _on_mouse_entered() -> void:
	if not tooltip_provider.is_valid() or entity_id == 0 or is_passive():
		return
	var content: Variant = tooltip_provider.call(self)
	if content is TooltipContent:
		Overlay.show_tooltip(self, content as TooltipContent)


func _on_mouse_exited() -> void:
	Overlay.hide_tooltip(self)
