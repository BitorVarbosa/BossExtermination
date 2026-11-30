class_name MenuHeadline
extends Control
## A one-line headline in a large theme font whose words take colours of other text variations (UI_DESIGN 4.2: the
## logo "DAILY" in accent and "DUNGEON" in text; 4.20: ESCAPED in success, YOU DIED in danger, RUN ABANDONED in
## text_muted, in the display font, or the title font when compact). The theme has no display-sized colour variants,
## and a Label takes one colour, so this control draws itself and reads every item through the theme (UI_DESIGN
## 10.1: custom-drawn controls use get_theme_font / get_theme_color): the font, size and outline of
## [member font_variation], and each segment's colour from the [code]font_color[/code] of its own Label variation. A
## pixel-art skin restyles it by restyling those variations. Mouse-transparent.

## The Label variation whose font, size and outline the headline uses (DisplayLabel, TitleLabel).
@export var font_variation: StringName = &"DisplayLabel":
	set(value):
		font_variation = value
		_refresh()
## Horizontal placement of the text in the control's rect.
@export var alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT:
	set(value):
		alignment = value
		queue_redraw()

var _segments: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_ENTER_TREE:
		_refresh()


## Shows [param text] in the colour of the Label variation [param color_variation] (BodyLabel = the text colour).
func set_text(text: String, color_variation: StringName = &"BodyLabel") -> void:
	set_segments([{"text": text, "color": color_variation}])


## Shows several runs of text side by side, each [code]{"text": String, "color": StringName}[/code] (a Label
## variation whose font colour it takes).
func set_segments(segments: Array[Dictionary]) -> void:
	_segments = segments.duplicate(true)
	_refresh()


## The whole text shown (tests, accessibility).
func shown_text() -> String:
	var parts := PackedStringArray()
	for segment: Dictionary in _segments:
		parts.append(str(segment.get("text", "")))
	return "".join(parts)


## The colour variation of segment [param index] ([code]&""[/code] when out of range).
func segment_color(index: int) -> StringName:
	if index < 0 or index >= _segments.size():
		return &""
	return StringName(_segments[index].get("color", &"BodyLabel"))


## The text's width in pixels with the current theme.
func text_width() -> float:
	var font := _font()
	if font == null:
		return 0.0
	return font.get_string_size(shown_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x


func _refresh() -> void:
	var font := _font()
	if font != null:
		custom_minimum_size = Vector2(ceilf(text_width()), font.get_height(_font_size()))
	queue_redraw()


func _font() -> Font:
	return get_theme_font(&"font", font_variation)


func _font_size() -> int:
	return get_theme_font_size(&"font_size", font_variation)


func _draw() -> void:
	var font := _font()
	if font == null or _segments.is_empty():
		return
	var font_size := _font_size()
	var width := text_width()
	var x := 0.0
	match alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x = floorf((size.x - width) / 2.0)
		HORIZONTAL_ALIGNMENT_RIGHT:
			x = floorf(size.x - width)
	var baseline := font.get_ascent(font_size)
	var outline := get_theme_constant(&"outline_size", font_variation)
	var outline_color := get_theme_color(&"font_outline_color", font_variation)
	for segment: Dictionary in _segments:
		var part := str(segment.get("text", ""))
		var ink := get_theme_color(&"font_color", StringName(segment.get("color", &"BodyLabel")))
		if outline > 0:
			font.draw_string_outline(get_canvas_item(), Vector2(x, baseline), part, HORIZONTAL_ALIGNMENT_LEFT, -1,
					font_size, outline, outline_color)
		font.draw_string(get_canvas_item(), Vector2(x, baseline), part, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
				ink)
		x += font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
