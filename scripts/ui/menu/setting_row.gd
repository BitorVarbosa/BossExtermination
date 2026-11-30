class_name SettingRow
extends Button
## One row of the settings screen (UI_DESIGN 4.6): a 21-px ListRowCompact button with the setting's label (left
## column), its value and a note in text_muted. The row itself takes the focus (Up/Down move between rows); Left and
## Right change a choice, Enter toggles a switch or steps a choice, or runs an action row ([Reset positions]). The
## mouse does the same: a click on a choice's left arrow steps back, anywhere else steps forward; a click toggles a
## switch. Values that cannot be chosen now are skipped and their reason is part of the note (modal content shows no
## tooltips, 2.4). A slider (the volumes, UI_DESIGN 32.8) shows a track: Left and Right move it one increment, a click
## or a drag on the track sets it, and letting go reports [signal value_committed]. The row only reports changes
## ([signal value_changed], [signal activated], [signal value_committed]); the screen writes Settings.

## The user changed the value to [param new_value].
signal value_changed(new_value: Variant)
## An action row (or its button) was activated.
signal activated
## Addition (milestone 20): the user let go of a slider after moving it (a mouse release, or the arrow key's release);
## the screen plays the bus's test cue (ARCHITECTURE §39.2).
signal value_committed

## Row kind: one value of a list (< Maximised >).
const KIND_CHOICE := &"choice"
## Row kind: on or off.
const KIND_TOGGLE := &"toggle"
## Row kind: a button ([Reset positions]).
const KIND_ACTION := &"action"
## Addition (milestone 20, UI_DESIGN 32.8): row kind: a number on a scale, a volume (< [track] 70 % >). Left and Right
## move it one increment, a click or a drag on the track sets it, the arrows step it.
const KIND_SLIDER := &"slider"
## Addition: a slider track's width (the ProgressBar theme type draws it).
const TRACK_WIDTH := 100
## Addition: a slider track's height.
const TRACK_HEIGHT := 7
## The row's height (UI_DESIGN 9.7: settings rows 21).
const ROW_HEIGHT := 21
## The smallest label column (UI_DESIGN 4.6: label 220 px); the screen widens it to its longest label.
const LABEL_WIDTH := 220
## The value column's width.
const VALUE_WIDTH := 180
## The clickable width of a choice's left arrow.
const ARROW_HIT := 20

## The Settings key this row edits ([code]&""[/code] for an action row).
var key: StringName = &""
## KIND_*.
var kind: StringName = KIND_TOGGLE
## A choice's options: [code]{"value": Variant, "text": String, "disabled": String}[/code] (a non-empty
## [code]disabled[/code] is the reason the option is skipped).
var options: Array[Dictionary] = []
## The label column's width (the screen aligns every row of a tab).
var label_width: int = LABEL_WIDTH:
	set(width):
		label_width = width
		_layout()
## Proposed addition: the value column's width (the Guild sheet's narrow Behaviour steppers, UI_DESIGN 13.6).
var value_width: int = VALUE_WIDTH:
	set(width):
		value_width = width
		_layout()

## Addition: a slider's lowest value.
var slider_min: int = 0
## Addition: a slider's highest value.
var slider_max: int = 100
## Addition: how far one press of Left or Right moves a slider (values snap to it).
var slider_increment: int = 10

var _value: Variant = null
var _dragging: bool = false
var _press_value: int = 0
var _key_moved: bool = false
var _label: Label
var _left: TextureRect
var _right: TextureRect
var _check: TextureRect
var _value_label: Label
var _note: Label
var _button: PixelButton


func _init() -> void:
	theme_type_variation = &"ListRowCompact"
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(0, ROW_HEIGHT)
	_label = _text(&"BodyLabel")
	_left = _glyph(&"tri_left")
	_right = _glyph(&"tri_right")
	_check = _glyph(&"checkbox_off")
	_value_label = _text(&"BodyLabel")
	_note = _text(&"MutedLabel")
	_note.clip_text = true
	_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_THEME_CHANGED:
		_layout()


## A choice row for [param setting_key] with [param choices] ({value, text, disabled}).
func setup_choice(setting_key: StringName, label_text: String, choices: Array[Dictionary]) -> SettingRow:
	key = setting_key
	kind = KIND_CHOICE
	options = choices.duplicate(true)
	_label.text = label_text
	_refresh()
	return self


## An on/off row for [param setting_key].
func setup_toggle(setting_key: StringName, label_text: String) -> SettingRow:
	key = setting_key
	kind = KIND_TOGGLE
	_label.text = label_text
	_refresh()
	return self


## Addition: a slider row for [param setting_key], from [param minimum] to [param maximum] in steps of
## [param increment] (the volumes: 0 to 100 %, steps of 10).
func setup_slider(setting_key: StringName, label_text: String, minimum: int = 0, maximum: int = 100,
		increment: int = 10) -> SettingRow:
	key = setting_key
	kind = KIND_SLIDER
	slider_min = minimum
	slider_max = maxi(minimum, maximum)
	slider_increment = maxi(1, increment)
	_label.text = label_text
	_refresh()
	return self


## An action row: [param button_text] on a button in the value column; Enter or a click runs it.
func setup_action(label_text: String, button_text: String) -> SettingRow:
	kind = KIND_ACTION
	_label.text = label_text
	_button = PixelButton.new(button_text, &"ActionButton")
	_button.confirmed.connect(_activate)
	add_child(_button)
	_refresh()
	return self


## Shows [param new_value] (no signal).
func set_value(new_value: Variant) -> void:
	_value = new_value
	_refresh()


## The value shown.
func value() -> Variant:
	return _value


## Replaces a choice's options (the UI scale's disabled factors change with the window).
func set_options(choices: Array[Dictionary]) -> void:
	options = choices.duplicate(true)
	_refresh()


## Sets the note (text_muted, after the value).
func set_note(note_text: String) -> void:
	_note.text = note_text


## The note shown.
func note() -> String:
	return _note.text


## The label shown.
func shown_label() -> String:
	return _label.text


## The value as shown ("Maximised", "On", "Reset positions").
func value_text() -> String:
	if kind == KIND_ACTION:
		return _button.text if _button != null else ""
	return _value_label.text


## The option index of the shown value (-1 when it is not one of the options).
func option_index() -> int:
	for i in options.size():
		if _same(options[i].get("value"), _value):
			return i
	return -1


## Moves a choice [param direction] options along (skipping disabled ones, stopping at the ends), or flips a toggle;
## emits [signal value_changed] when the value changed. Returns whether it changed.
func step(direction: int) -> bool:
	if kind == KIND_TOGGLE:
		return toggle()
	if kind == KIND_SLIDER:
		return set_slider(slider_value() + signi(direction) * slider_increment)
	if kind != KIND_CHOICE or options.is_empty() or direction == 0:
		return false
	var index := option_index()
	var i := index
	while true:
		i += signi(direction)
		if i < 0 or i >= options.size():
			return false
		if str(options[i].get("disabled", "")).is_empty():
			break
	_value = options[i].get("value")
	_refresh()
	value_changed.emit(_value)
	return true


## Flips a toggle row and emits [signal value_changed].
func toggle() -> bool:
	if kind != KIND_TOGGLE:
		return false
	_value = not _is_on()
	_refresh()
	value_changed.emit(_value)
	return true


## The row's button (an action row; null otherwise).
func action_button() -> PixelButton:
	return _button


## Addition: a slider's value (its lowest before one is set).
func slider_value() -> int:
	if _value is int or _value is float:
		return int(_value)
	return slider_min


## Addition: sets a slider to [param new_value], snapped to its increment and clamped to its range, and emits
## [signal value_changed] when that changed it. Returns whether it changed.
func set_slider(new_value: int) -> bool:
	if kind != KIND_SLIDER:
		return false
	var snapped_value := slider_min + roundi(float(new_value - slider_min) / slider_increment) * slider_increment
	snapped_value = clampi(snapped_value, slider_min, slider_max)
	if snapped_value == slider_value() and (_value is int or _value is float):
		return false
	_value = snapped_value
	_refresh()
	value_changed.emit(_value)
	return true


## Addition: the slider value under the canvas-local [param x] of this row (the track's ends are the range's ends).
func slider_value_at(x: float) -> int:
	var track := _track_rect()
	var fraction := clampf((x - track.position.x) / track.size.x, 0.0, 1.0)
	return slider_min + roundi(fraction * (slider_max - slider_min) / slider_increment) * slider_increment


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _dragging:
		accept_event()
		set_slider(slider_value_at((event as InputEventMouseMotion).position.x))
		return
	if event is InputEventMouseButton:
		var press := event as InputEventMouseButton
		if press.button_index != MOUSE_BUTTON_LEFT:
			return
		if not press.pressed:
			if _dragging:
				accept_event()
				_dragging = false
				if slider_value() != _press_value:
					value_committed.emit()
			return
		accept_event()
		if focus_mode != Control.FOCUS_NONE and not has_focus():
			grab_focus()
		match kind:
			KIND_CHOICE:
				var left_edge := _value_x()
				step(-1 if press.position.x >= left_edge and press.position.x < left_edge + ARROW_HIT else 1)
			KIND_SLIDER:
				_slider_press(press.position.x)
			KIND_TOGGLE:
				toggle()
			KIND_ACTION:
				_activate()
		return
	if kind == KIND_SLIDER and event is InputEventKey and not event.is_pressed():
		if (event.is_action_released(&"ui_left", true) or event.is_action_released(&"ui_right", true)) and _key_moved:
			_key_moved = false
			value_committed.emit()
		return
	if not (event is InputEventKey) or not event.is_pressed():
		return
	if event.is_action_pressed(&"ui_left", true, true):
		accept_event()
		if kind == KIND_CHOICE:
			step(-1)
		elif kind == KIND_SLIDER:
			_key_moved = step(-1) or _key_moved
		elif kind == KIND_TOGGLE and not event.is_echo() and _is_on():
			toggle()
	elif event.is_action_pressed(&"ui_right", true, true):
		accept_event()
		if kind == KIND_CHOICE:
			step(1)
		elif kind == KIND_SLIDER:
			_key_moved = step(1) or _key_moved
		elif kind == KIND_TOGGLE and not event.is_echo() and not _is_on():
			toggle()
	elif event.is_action_pressed(&"ui_accept", false, true):
		accept_event()
		match kind:
			KIND_CHOICE:
				if not step(1):
					_wrap_to_first()
			KIND_TOGGLE:
				toggle()
			KIND_ACTION:
				_activate()


func _activate() -> void:
	activated.emit()


## Enter on the last option goes back to the first enabled one (Enter "steps" a choice).
func _wrap_to_first() -> void:
	for i in options.size():
		if str(options[i].get("disabled", "")).is_empty():
			if i != option_index():
				_value = options[i].get("value")
				_refresh()
				value_changed.emit(_value)
			return


func _refresh() -> void:
	if _label == null:
		return
	_left.visible = kind == KIND_CHOICE or kind == KIND_SLIDER
	_right.visible = kind == KIND_CHOICE or kind == KIND_SLIDER
	_check.visible = kind == KIND_TOGGLE
	_value_label.visible = kind != KIND_ACTION
	match kind:
		KIND_CHOICE:
			var index := option_index()
			_value_label.text = str(options[index].get("text", "")) if index >= 0 else str(_value)
			_left.modulate.a = 1.0 if _has_enabled(index, -1) else 0.3
			_right.modulate.a = 1.0 if _has_enabled(index, 1) else 0.3
		KIND_SLIDER:
			var current := slider_value()
			_value_label.text = "%d %%" % current
			_left.modulate.a = 1.0 if current > slider_min else 0.3
			_right.modulate.a = 1.0 if current < slider_max else 0.3
		KIND_TOGGLE:
			var on := _is_on()
			_check.texture = UiGlyphs.texture(&"checkbox_on" if on else &"checkbox_off")
			_value_label.text = "On" if on else "Off"
	_layout()
	queue_redraw()


func _draw() -> void:
	if kind != KIND_SLIDER:
		return
	var track := _track_rect()
	var back := get_theme_stylebox(&"background", &"ProgressBar")
	if back != null:
		draw_style_box(back, track)
	var fill := get_theme_stylebox(&"fill", &"ProgressBar")
	var span := slider_max - slider_min
	var inner := track.grow(-1.0)
	var width := floorf(inner.size.x * float(slider_value() - slider_min) / span) if span > 0 else 0.0
	if fill != null and width > 0.0:
		draw_style_box(fill, Rect2(inner.position, Vector2(width, inner.size.y)))


## A press at [param x] on a slider: the arrows step it, the track sets it; a drag follows until the release.
func _slider_press(x: float) -> void:
	_press_value = slider_value()
	_dragging = true
	var left_edge := _value_x()
	if x >= left_edge and x < left_edge + ARROW_HIT:
		step(-1)
	elif x >= left_edge + value_width - ARROW_HIT and x < left_edge + value_width:
		step(1)
	elif x >= left_edge + ARROW_HIT and x < left_edge + value_width - ARROW_HIT:
		set_slider(slider_value_at(x))
	else:
		_dragging = false


## The slider's track, in the row's coordinates.
func _track_rect() -> Rect2:
	return Rect2(_value_x() + 12, floorf((size.y - TRACK_HEIGHT) / 2.0), TRACK_WIDTH, TRACK_HEIGHT)


func _has_enabled(from: int, direction: int) -> bool:
	var i := from + direction
	while i >= 0 and i < options.size():
		if str(options[i].get("disabled", "")).is_empty():
			return true
		i += direction
	return false


func _layout() -> void:
	if _label == null:
		return
	var box := get_theme_stylebox(&"normal")
	var left := int(box.get_margin(SIDE_LEFT)) if box != null else 6
	var line_y := floorf((size.y - 15.0) / 2.0)
	_label.position = Vector2(left, line_y)
	_label.size = Vector2(label_width - left - 6, 15)
	var x := _value_x()
	match kind:
		KIND_CHOICE:
			_left.position = Vector2(x, floorf((size.y - 8.0) / 2.0))
			_value_label.position = Vector2(x + 12, line_y)
			_value_label.size = Vector2(value_width - 24, 15)
			_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_right.position = Vector2(x + value_width - 8, floorf((size.y - 8.0) / 2.0))
		KIND_SLIDER:
			_left.position = Vector2(x, floorf((size.y - 8.0) / 2.0))
			var text_x := x + 12 + TRACK_WIDTH + 6
			_value_label.position = Vector2(text_x, line_y)
			_value_label.size = Vector2(maxi(0, x + value_width - 12 - text_x), 15)
			_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_right.position = Vector2(x + value_width - 8, floorf((size.y - 8.0) / 2.0))
		KIND_TOGGLE:
			_check.position = Vector2(x, floorf((size.y - 11.0) / 2.0))
			_value_label.position = Vector2(x + 17, line_y)
			_value_label.size = Vector2(value_width - 17, 15)
			_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		KIND_ACTION:
			if _button != null:
				var button_size := _button.get_combined_minimum_size()
				_button.position = Vector2(x, 0)
				_button.size = Vector2(button_size.x, ROW_HEIGHT)
	var note_x := x + value_width + 12
	_note.position = Vector2(note_x, line_y)
	_note.size = Vector2(maxf(0.0, size.x - note_x - 6), 15)


func _value_x() -> int:
	return label_width


func _text(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	add_child(label)
	return label


func _glyph(glyph: StringName) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = UiGlyphs.texture(glyph)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.stretch_mode = TextureRect.STRETCH_KEEP
	add_child(picture)
	return picture


static func _same(a: Variant, b: Variant) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b))
	if a is bool and b is bool:
		return a == b
	return typeof(a) == typeof(b) and a == b


## Whether a toggle row shows "on" (a value not set yet reads as off).
func _is_on() -> bool:
	return _value is bool and bool(_value)
