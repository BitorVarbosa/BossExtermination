class_name HudText
extends Control
## One line of HUD text drawn in a data colour (UI_DESIGN 10.1): the predicted damage in its element's colour, a heal in
## the heal colour. The font and size come from a label variation of the theme ([member font_variation], BodyLabel by
## default), so the skin still decides the type; only the colour comes from content (ElementDef.number_color), which a
## Label could take only through a per-node override. Mouse-transparent; its minimum size is the text's.

## Proposed addition: The label variation whose font is used.
var font_variation: StringName = &"BodyLabel":
	set(value):
		font_variation = value
		update_minimum_size()
		queue_redraw()
## Proposed addition: The text.
var text: String = "":
	set(value):
		text = value
		update_minimum_size()
		queue_redraw()
## Proposed addition: The colour (a data colour or a palette token).
var ink: Color = Color.WHITE:
	set(value):
		ink = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


## Proposed addition: Sets the text and its colour.
func set_line(line_text: String, line_color: Color) -> void:
	text = line_text
	ink = line_color


func _get_minimum_size() -> Vector2:
	var font := get_theme_font(&"font", font_variation)
	if font == null:
		return Vector2.ZERO
	var font_size := get_theme_font_size(&"font_size", font_variation)
	return Vector2(ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x),
			ceilf(font.get_height(font_size)))


func _draw() -> void:
	var font := get_theme_font(&"font", font_variation)
	if font == null or text.is_empty():
		return
	var font_size := get_theme_font_size(&"font_size", font_variation)
	draw_string(font, Vector2(0, floorf(font.get_ascent(font_size))), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
			ink)
