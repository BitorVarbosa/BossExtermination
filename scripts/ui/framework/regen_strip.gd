class_name RegenStrip
extends Control
## The mana regeneration strip under the MP bar (UI_DESIGN 3.3 S10, 10.4, 11.2): one segment per round of the
## regeneration interval, 2-px gaps and a 1-px inset at each end (224 px and an interval of 4 give four 54×2
## segments), the first [member lit] segments drawn with the RegenStrip variation's [code]lit[/code] stylebox and the
## rest with [code]unlit[/code] (a pixel-art skin's 4×2 tiles stretch to each segment; the placeholder's are flat
## boxes). A theme without those styleboxes falls back to the colours of the same names. With
## [member shown] false (no regeneration, or mana is full) it draws nothing but keeps its space, so the rows under it
## never move. The HUD feeds it (rounds since the last regenerated point, DECISIONS G9); it knows no game rules.

## Space between two segments.
const GAP := 2
## Empty pixels at each end of the strip.
const INSET := 1

## The number of segments (the regeneration interval in rounds; 0 draws nothing).
var segments: int = 4:
	set(value):
		segments = maxi(0, value)
		queue_redraw()
## How many segments are lit (rounds since the last regenerated point).
var lit: int = 0:
	set(value):
		lit = maxi(0, value)
		queue_redraw()
## Whether the strip is drawn (its space is kept either way).
var shown: bool = true:
	set(value):
		shown = value
		queue_redraw()


func _init() -> void:
	theme_type_variation = &"RegenStrip"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(224, 2)


## Sets the segment count and the lit count at once.
func set_progress(lit_segments: int, segment_count: int) -> void:
	segments = segment_count
	lit = lit_segments


## The rect of segment [param index] (0-based) inside the strip: whole pixels, the leftover of an uneven division
## going to the last segment so the strip always ends [constant INSET] px from its right edge.
func segment_rect(index: int) -> Rect2:
	if segments <= 0 or index < 0 or index >= segments:
		return Rect2()
	var usable := int(size.x) - INSET * 2 - GAP * (segments - 1)
	var width := floori(float(usable) / segments)
	var x := INSET + index * (width + GAP)
	if index == segments - 1:
		width = int(size.x) - INSET - x
	return Rect2(x, 0, maxi(width, 0), size.y)


func _draw() -> void:
	if not shown or segments <= 0:
		return
	var lit_box := get_theme_stylebox(&"lit") if has_theme_stylebox(&"lit") else null
	var unlit_box := get_theme_stylebox(&"unlit") if has_theme_stylebox(&"unlit") else null
	var lit_color := get_theme_color(&"lit")
	var unlit_color := get_theme_color(&"unlit")
	for i in segments:
		var box := lit_box if i < lit else unlit_box
		if box != null:
			draw_style_box(box, segment_rect(i))
		else:
			draw_rect(segment_rect(i), lit_color if i < lit else unlit_color)
