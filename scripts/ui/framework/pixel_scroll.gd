class_name PixelScroll
extends ScrollContainer
## A scroll area of the pixel skin (UI_DESIGN 4.7, 9.7, 10.4): the PixelScroll variation with ListScrollBar
## scrollbars (6 px wide, a grabber at least 16 tall, shown only when needed), and [method keep_visible] to keep a
## keyboard cursor in view. Lists, the log history and long panels use it. Horizontal scrolling is off by default.
##
## Its bars draw their grabber on whole canvas pixels ([method snap_grabber], wave 5): Godot's grabber is page / range
## of the track long, so its end usually fell on a fractional canvas pixel, half a physical pixel at ×2 (UI_DESIGN 2.1,
## the Settings Controls list and the help overlay).

## The variation of a vertical bar whose grabber [method snap_grabber] draws (the ListScrollBar look, an empty grabber).
const BAR_V := &"PixelScrollBar"
## The variation of a horizontal bar whose grabber [method snap_grabber] draws.
const BAR_H := &"PixelScrollBarH"
## The variation whose grabber styles a vertical snapped bar draws.
const GRABBER_V := &"ListScrollBar"
## The variation whose grabber styles a horizontal snapped bar draws.
const GRABBER_H := &"ListScrollBarH"

const _SNAPPED := &"pixel_scroll_snapped"


func _init() -> void:
	theme_type_variation = &"PixelScroll"
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	focus_mode = Control.FOCUS_NONE


func _ready() -> void:
	snap_grabber(get_v_scroll_bar())
	snap_grabber(get_h_scroll_bar())
	get_v_scroll_bar().focus_mode = Control.FOCUS_NONE
	get_h_scroll_bar().focus_mode = Control.FOCUS_NONE


## Scrolls the least amount that shows [param control] (a descendant) entirely.
func keep_visible(control: Control) -> void:
	if control == null or not is_ancestor_of(control):
		return
	ensure_control_visible(control)


## Makes [param bar] draw its grabber with both ends on whole canvas pixels: the bar takes the [constant BAR_V] (or
## [constant BAR_H]) variation, whose grabber styles draw nothing but keep the grabber's minimum size, and draws the
## ListScrollBar grabber of its state (normal, hovered, dragged) at [method grabber_rect]. Godot's geometry, scrolling
## and hit testing are untouched. PixelScroll does it for its bars; another scroll area (a RichTextLabel's bar) may call
## it. Calling it again does nothing.
static func snap_grabber(bar: ScrollBar) -> void:
	if bar == null or bar.has_meta(_SNAPPED):
		return
	var state := {"hover": false, "drag": false}
	bar.set_meta(_SNAPPED, state)
	bar.theme_type_variation = BAR_V if bar is VScrollBar else BAR_H
	bar.draw.connect(func() -> void: _draw_grabber(bar))
	bar.gui_input.connect(func(event: InputEvent) -> void: _on_bar_input(bar, state, event))
	bar.mouse_entered.connect(func() -> void: _set_state(bar, state, "hover", true))
	bar.mouse_exited.connect(func() -> void: _set_state(bar, state, "hover", false))


## Whether [method snap_grabber] draws the grabber of [param bar].
static func is_snapped(bar: ScrollBar) -> bool:
	return bar != null and bar.has_meta(_SNAPPED)


## The grabber style a snapped [param bar] draws now: [code]&"grabber_pressed"[/code] while its grabber is dragged,
## [code]&"grabber_highlight"[/code] while the pointer is over the bar, else [code]&"grabber"[/code] (as Godot's
## ScrollBar picks it). [code]&""[/code] for a bar that is not snapped.
static func grabber_item(bar: ScrollBar) -> StringName:
	if not is_snapped(bar):
		return &""
	var state: Dictionary = bar.get_meta(_SNAPPED)
	if bool(state["drag"]):
		return &"grabber_pressed"
	if bool(state["hover"]):
		return &"grabber_highlight"
	return &"grabber"


## The grabber of [param bar] as [method snap_grabber] draws it, in the bar's coordinates: Godot's own grabber
## ([method exact_grabber_rect]) with both ends rounded to whole canvas pixels, at least as long as the grabber's
## minimum length. Empty when the bar has nothing to scroll.
static func grabber_rect(bar: ScrollBar) -> Rect2:
	var exact := exact_grabber_rect(bar)
	if not exact.has_area():
		return Rect2()
	var axis := 1 if bar is VScrollBar else 0
	var origin: float = bar.get_global_transform().origin[axis]
	var start: float = roundf(origin + exact.position[axis]) - origin
	var end: float = roundf(origin + exact.end[axis]) - origin
	end = maxf(end, start + roundf(_grabber_min_length(bar, axis)))
	if axis == 1:
		return Rect2(exact.position.x, start, exact.size.x, end - start)
	return Rect2(start, exact.position.y, end - start, exact.size.y)


## Godot's grabber of [param bar] (ScrollBar, 4.x), in the bar's coordinates: the track (the bar less its scroll
## style's minimum size, its arrow icons and the grabber's minimum length) times page / range, plus that minimum
## length, at the track times the bar's ratio past the decrement icon and the scroll style's leading margin. Empty when
## the bar has nothing to scroll.
static func exact_grabber_rect(bar: ScrollBar) -> Rect2:
	if bar == null or bar.max_value - bar.min_value <= 0.0:
		return Rect2()
	var span := bar.max_value - bar.min_value
	var axis := 1 if bar is VScrollBar else 0
	var track := bar.get_theme_stylebox(&"scroll")
	var increment := bar.get_theme_icon(&"increment")
	var decrement := bar.get_theme_icon(&"decrement")
	var decrement_length: float = decrement.get_size()[axis] if decrement != null else 0.0
	var increment_length: float = increment.get_size()[axis] if increment != null else 0.0
	var min_length := _grabber_min_length(bar, axis)
	var bar_length: float = bar.size[axis]
	var track_min: float = track.get_minimum_size()[axis]
	var area := bar_length - track_min - decrement_length - increment_length - min_length
	var length := maxf(bar.page, 0.0) / span * area + min_length
	var lead := track.get_margin(SIDE_TOP if axis == 1 else SIDE_LEFT)
	var offset := area * bar.get_as_ratio() + decrement_length + lead
	if axis == 1:
		return Rect2(0.0, offset, bar.size.x, length)
	return Rect2(offset, 0.0, length, bar.size.y)


static func _grabber_min_length(bar: ScrollBar, axis: int) -> float:
	var min_size := bar.get_theme_stylebox(&"grabber").get_minimum_size()
	return min_size.y if axis == 1 else min_size.x


static func _draw_grabber(bar: ScrollBar) -> void:
	var rect := grabber_rect(bar)
	if not rect.has_area():
		return
	var style := bar.get_theme_stylebox(grabber_item(bar), GRABBER_V if bar is VScrollBar else GRABBER_H)
	if style != null:
		bar.draw_style_box(style, rect)


# The pressed look follows Godot's drag: a left press on the grabber starts it, the release ends it.
static func _on_bar_input(bar: ScrollBar, state: Dictionary, event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	var dragging := button.pressed and exact_grabber_rect(bar).has_point(button.position)
	_set_state(bar, state, "drag", dragging)


static func _set_state(bar: ScrollBar, state: Dictionary, key: String, value: bool) -> void:
	if bool(state[key]) == value:
		return
	state[key] = value
	bar.queue_redraw()
