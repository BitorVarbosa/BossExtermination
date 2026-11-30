class_name KeyCap
extends Label
## A key hint (UI_DESIGN 10.5 KeyCap, KeyCapAccent, KeyCapDim): micro capitals in a 13-px framed chip. Bound to an
## InputMap [member action], it shows that action's live key (UI_DESIGN 6.10: key caps read the current bindings,
## also after a rebind); otherwise it shows its text. Never takes the mouse or focus. A cap given
## [member uniform_keys] is as wide as the widest of those keys, so a column of caps (the letters of a list's rows)
## keeps the columns after it aligned whatever key each row shows.

## The single keys a uniform cap is sized for: the letters (as the cap's capitals) and the digits.
const KEYS_ALPHANUMERIC := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"

## The InputMap action whose first key is shown ([code]&""[/code] = show [member Label.text] as set).
@export var action: StringName = &"":
	set(value):
		action = value
		refresh()
## When set, the cap is at least as wide as the widest single key of this text, in its own font and frame, and its
## text is centred ("" = sized by its text; clearing it gives the minimum width back). A longer text still widens it.
@export var uniform_keys: String = "":
	set(value):
		uniform_keys = value
		if not value.is_empty():
			horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_size_to_keys()

var _uniform_applied: bool = false


func _init(key_text: String = "", variation: StringName = &"KeyCap") -> void:
	text = key_text
	theme_type_variation = variation
	uppercase = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


func _ready() -> void:
	refresh()


# The theme gives the font and the frame; the script's handler runs after the Control's own, so the theme reads are
# fresh (also when the variation changes, KeyCap to KeyCapDim, and when the cap enters the tree).
func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_size_to_keys()


## Re-reads the bound action's key (call after a rebind; Settings.changed carries the key).
func refresh() -> void:
	if action == &"":
		return
	var label := UiFormat.action_text(action)
	text = label if not label.is_empty() else "-"


## The width [member uniform_keys] gives this cap now (0 when unset or outside the tree).
func uniform_width() -> float:
	if uniform_keys.is_empty() or not is_inside_tree():
		return 0.0
	var font := get_theme_font(&"font")
	if font == null:
		return 0.0
	var font_size := get_theme_font_size(&"font_size")
	var widest := 0.0
	for i in uniform_keys.length():
		widest = maxf(widest, font.get_string_size(uniform_keys[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var box := get_theme_stylebox(&"normal")
	var frame := box.get_minimum_size() if box != null else Vector2.ZERO
	# Phase C1: Handjet's capitals are narrow, so a single-key cap is never narrower than it is tall (a whole cap).
	return ceilf(maxf(widest + frame.x, font.get_height(font_size) + frame.y))


# Only a cap that uses (or used) uniform_keys touches its minimum width: other caps keep whatever their owner set.
func _size_to_keys() -> void:
	if uniform_keys.is_empty() and not _uniform_applied:
		return
	_uniform_applied = not uniform_keys.is_empty()
	custom_minimum_size.x = uniform_width()
