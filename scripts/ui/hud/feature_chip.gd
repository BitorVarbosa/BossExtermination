class_name FeatureChip
extends Button
## The feature chip (UI_DESIGN 3.4, 4.19, 6.9): what the context key does where the hero stands ("[>] Go down to floor
## 2", "[e] Open the chest"), clickable like the key; while travelling, running, resting or prompting for a direction it
## shows that status instead and is not clickable. The HUD computes the feature at idle; Travel and WorldInput (M15) set
## the status.
##
## Look: the FeatureChip button (21 px tall, content 4/3/8/3) holding the action's live KeyCap and the text, so it is
## key cap + text + 16 px wide; a status is plain muted text in the disabled look. The HUD places it centred in the
## free rect, its bottom edge at H - 8, and hides it while aiming or when the free rect is too narrow.

## Proposed: Clicked while showing a feature: [param action] is the InputMap action it stands for (the HUD calls
## WorldInput.perform).
signal activated(action: StringName)
## Proposed addition: What the chip shows changed (the HUD places it again: its width and whether it shows).
signal content_changed

## Proposed addition: The chip's height.
const CHIP_HEIGHT := 21
## Proposed addition: The content's left inset.
const LEFT := 4
## Proposed addition: The space between the key cap and the text.
const CAP_GAP := 4
## Proposed addition: The content's right inset.
const RIGHT := 8

var _cap: KeyCap
var _label: Label
var _feature_text: String = ""
var _action: StringName = &""
var _status: String = ""
# BE phase D4: what the chip was last laid out for ([status, feature text, action]).
var _shown_key: Array = [null]


func _init() -> void:
	theme_type_variation = &"FeatureChip"
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button_mask = MOUSE_BUTTON_MASK_LEFT
	visible = false
	_cap = KeyCap.new("", &"KeyCap")
	add_child(_cap)
	_label = Label.new()
	_label.theme_type_variation = &"BodyLabel"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	pressed.connect(_on_pressed)


func _ready() -> void:
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)


## Proposed: Shows a clickable feature for [param action] (descend, leave, pick_up, interact).
func show_feature(label_text: String, action: StringName) -> void:
	_feature_text = label_text
	_action = action
	_apply()


## Proposed: Shows a status instead ("Travelling · 4 steps · any key stops", "Interact: which direction? (Esc
## cancels)").
func show_status(status_text: String) -> void:
	_status = status_text
	_apply()


## Proposed: Removes the status (the feature, if any, shows again).
func clear_status() -> void:
	_status = ""
	_apply()


## Proposed: Removes the feature.
func clear_feature() -> void:
	_feature_text = ""
	_action = &""
	_apply()


## Proposed: Whether a status is shown.
func is_showing_status() -> bool:
	return not _status.is_empty()


## Proposed addition: Whether there is anything to show (a status or a feature).
func has_content() -> bool:
	return not _status.is_empty() or not _feature_text.is_empty()


## Proposed addition: The text shown (the status, else the feature's), the key cap's text and the action.
func shown() -> Dictionary:
	return {"text": _label.text, "key": _cap.text if _cap.visible else "", "action": _action if _status.is_empty() else &"",
			"status": not _status.is_empty()}


## Proposed addition: The chip's size for what it shows (key cap + text + 16, 21 tall).
func chip_size() -> Vector2:
	var width := LEFT + RIGHT + _text_width()
	if _cap.visible:
		width += int(_cap.get_combined_minimum_size().x) + CAP_GAP
	return Vector2(width, CHIP_HEIGHT)


func _apply() -> void:
	var status := not _status.is_empty()
	# BE phase D4: the HUD sets the feature every round; the chip is laid out (and the HUD re-places the map area's
	# elements) only when what it shows changed.
	var key := [_status, _feature_text, _action]
	if key == _shown_key:
		return
	_shown_key = key
	disabled = status
	mouse_default_cursor_shape = Control.CURSOR_ARROW if status else Control.CURSOR_POINTING_HAND
	_label.theme_type_variation = &"MutedLabel" if status else &"BodyLabel"
	_label.text = _status if status else _feature_text
	_cap.visible = not status and _action != &""
	if _cap.visible:
		_cap.action = _action
	var x := LEFT
	if _cap.visible:
		var cap_size := _cap.get_combined_minimum_size()
		_cap.position = Vector2(LEFT, floorf((CHIP_HEIGHT - cap_size.y) / 2.0))
		_cap.size = cap_size
		x += int(cap_size.x) + CAP_GAP
	_label.position = Vector2(x, 3)
	_label.size = Vector2(_text_width(), 15)
	custom_minimum_size = chip_size()
	size = chip_size()
	content_changed.emit()


func _text_width() -> int:
	var font := _label.get_theme_font(&"font")
	if font == null:
		return 0
	return ceili(font.get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			_label.get_theme_font_size(&"font_size")).x)


# A rebind changes the key cap (UI_DESIGN 6.10).
func _on_setting_changed(key: StringName) -> void:
	if String(key).begins_with(Settings.CONTROLS_SECTION) and _cap.visible:
		_cap.refresh()
		_shown_key = [null]
		_apply()


func _on_pressed() -> void:
	if _status.is_empty() and _action != &"":
		activated.emit(_action)
