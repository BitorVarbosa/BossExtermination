class_name ToastView
extends PanelContainer
## One toast (UI_DESIGN 4.21): a ToastPanel (ToastInfo, ToastSuccess, ToastWarning, ToastDanger or ToastTip) with
## wrapping body text, a 3-px stripe at the left in the kind's [code]stripe[/code] theme colour, and a right-aligned
## muted "×N" once identical toasts merged. Mouse-transparent and never focusable. Its timing lives in ToastStack.

## The width of the kind stripe drawn over the panel's left border.
const STRIPE := 3

## The toast's text.
var message: String = ""
## The toast's tone ([code]&"info"[/code], [code]&"success"[/code], [code]&"warning"[/code], [code]&"danger"[/code],
## [code]&"tip"[/code], [code]&"system"[/code]).
var tone: StringName = &"info"
## How many identical toasts merged into this one.
var count: int = 1
## Seconds of visible time left (ToastStack counts it down).
var remaining: float = 0.0
## Whether it is fading out.
var leaving: bool = false
## The entry motion (a rise and fade-in), killed when the stack moves the toast before it ended.
var entry_tween: Tween = null

var _text: Label
var _count: Label


func _init(text: String = "", toast_tone: StringName = &"info") -> void:
	message = text
	tone = toast_tone
	theme_type_variation = variation_for(toast_tone)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_text = Label.new()
	_text.text = text
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_text)
	_count = Label.new()
	_count.theme_type_variation = &"MutedLabel"
	_count.visible = false
	_count.size_flags_vertical = Control.SIZE_SHRINK_END
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_count)


## The panel variation of a tone (system notes use the info look).
static func variation_for(toast_tone: StringName) -> StringName:
	match toast_tone:
		&"success":
			return &"ToastSuccess"
		&"warning":
			return &"ToastWarning"
		&"danger":
			return &"ToastDanger"
		&"tip":
			return &"ToastTip"
	return &"ToastInfo"


## Shows the merge count ("×2"); 1 hides it.
func set_count(merged: int) -> void:
	count = maxi(1, merged)
	_count.text = UiFormat.TIMES + str(count)
	_count.visible = count > 1


## Fits the toast to [param max_width] (and at least [param min_width]): as wide as its text, wrapping beyond.
func fit_width(min_width: float, max_width: float) -> void:
	var box := get_theme_stylebox(&"panel")
	var margins := 18.0 if box == null else box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
	var font := _text.get_theme_font(&"font")
	var font_size := _text.get_theme_font_size(&"font_size")
	var text_width := font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font else 0.0
	var count_width := 0.0
	if _count.visible:
		count_width = _count.get_combined_minimum_size().x + 4.0
	var width := clampf(ceilf(text_width + margins + count_width), min_width, maxf(min_width, max_width))
	var wrap_width := maxf(1.0, width - margins - count_width)
	# The wrapped height comes from the font at the final width: an autowrap Label reports its height for the width
	# it had at the last layout, which is not known yet.
	var block := font.get_multiline_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, wrap_width, font_size) if font \
			else Vector2.ZERO
	# The label is given its final width first: an autowrap Label computes its minimum height for its current width,
	# and at the width 0 of a new label that is one word per line (a 276-px toast the panel then never shrinks from).
	_text.size = Vector2(wrap_width, ceilf(block.y))
	_text.custom_minimum_size = Vector2(wrap_width, ceilf(block.y))
	custom_minimum_size = Vector2(width, 0)
	reset_size()


## The text label (for tests).
func text_label() -> Label:
	return _text


## The merge count label ("×2", muted, right-aligned; hidden at 1).
func count_label() -> Label:
	return _count


func _draw() -> void:
	draw_rect(Rect2(0, 0, STRIPE, size.y), get_theme_color(&"stripe"))
