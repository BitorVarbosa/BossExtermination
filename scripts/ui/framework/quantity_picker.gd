class_name QuantityPicker
extends PanelContainer
## The quantity picker (UI_DESIGN 4.19, 6.4): a 240-px QuantityPanel on the Modal layer for dropping, splitting,
## depositing or taking part of a stack. Title ("DROP HOW MANY?"), the item (icon, "Health Potion ×5"), [-] a
## 48×21 QuantityField [+] "of 5", and [All End] [OK Enter]. Digits type into the field; Up/Down change it by 1, the
## diagonal keys (Page Up / Page Down) by 10, Home sets the minimum, End the maximum, Enter confirms, Esc cancels.
## Like every modal, confirm inputs are ignored for 0.25 s after it opens. Shown by Overlay.quantity_picker, which
## pops it when [signal finished] fires.
##
## A picker that cannot take the whole stack (a split leaves at least one: the [code]total[/code] option) says so: the
## count line reads "max 2 (1 stays)" and the End button "Max", never "of 2" and "All" under "Stale Bread ×3" (wave 5).

## The picker closed: [param count] chosen, or -1 when cancelled.
signal finished(count: int)

## The panel width (UI_DESIGN 4.19).
const WIDTH := 240
## Seconds after opening during which confirm inputs are ignored (UI_DESIGN 4.25).
const CONFIRM_GRACE := 0.25

## The largest count (the stack).
var max_count: int = 1
## The smallest count.
var min_count: int = 1
## The current count.
var value: int = 1
## The whole stack when it is more than [member max_count] (a split), else 0 (the picker can take it all).
var total_count: int = 0

var _field: LineEdit
var _of_label: Label
var _end_button: PixelButton
var _opened_ms: int = 0
var _done: bool = false


## [param options]: [code]title[/code] (default "HOW MANY?"), [code]initial[/code] (default the maximum),
## [code]min[/code] (default 1), [code]icon[/code] (Texture2D), [code]label[/code] (the item and its count),
## [code]total[/code] (the whole stack when [param maximum] is less: a split; default 0).
func _init(maximum: int = 1, options: Dictionary = {}) -> void:
	theme_type_variation = &"QuantityPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(WIDTH, 0)
	max_count = maxi(1, maximum)
	min_count = clampi(int(options.get("min", 1)), 1, max_count)
	value = clampi(int(options.get("initial", max_count)), min_count, max_count)
	var total := int(options.get("total", 0))
	total_count = total if total > max_count else 0
	_build(str(options.get("title", "How many?")), options.get("icon") as Texture2D, str(options.get("label", "")))


func _ready() -> void:
	_opened_ms = Time.get_ticks_msec()
	_field.grab_focus.call_deferred()
	_field.select_all.call_deferred()


## Sets the count (clamped to [min_count, max_count]) and shows it.
func set_value(count: int) -> void:
	value = clampi(count, min_count, max_count)
	if _field.text != str(value):
		_field.text = str(value)
	_field.caret_column = _field.text.length()


## Confirms the current count (ignored during the grace).
func confirm() -> void:
	if _done or in_grace():
		return
	_commit_text()
	_finish(value)


## Cancels the picker.
func cancel() -> void:
	_finish(-1)


## Whether confirm inputs are still ignored.
func in_grace() -> bool:
	return Time.get_ticks_msec() - _opened_ms < int(CONFIRM_GRACE * 1000.0)


## Handles a key while the picker is the top modal; returns true when consumed (digits are left to the field).
func handle_input(event: InputEvent) -> bool:
	if _done or not (event is InputEventKey) or not event.is_pressed():
		return false
	var key := event as InputEventKey
	if event.is_action_pressed(&"ui_cancel", false, true):
		cancel()
		return true
	if event.is_action_pressed(&"ui_accept", false, true):
		if not in_grace():
			confirm()
		return true
	match key.keycode:
		KEY_HOME:
			set_value(min_count)
			return true
		KEY_END:
			set_value(max_count)
			return true
		KEY_PAGEUP:
			_step(10)
			return true
		KEY_PAGEDOWN:
			_step(-10)
			return true
		KEY_UP:
			_step(1)
			return true
		KEY_DOWN:
			_step(-1)
			return true
	return false


func _input(event: InputEvent) -> void:
	if not _is_top() or not is_visible_in_tree():
		return
	# Taken first: a handled key may close the picker, which then leaves the tree.
	var viewport := get_viewport()
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and in_grace():
		viewport.set_input_as_handled()
		return
	if handle_input(event):
		viewport.set_input_as_handled()


func _build(title: String, icon: Texture2D, item_label: String) -> void:
	var column := VBoxContainer.new()
	column.theme_type_variation = &"DialogColumn"
	add_child(column)
	var heading := Label.new()
	heading.theme_type_variation = &"HeadingLabel"
	heading.text = title
	column.add_child(heading)
	if icon != null or not item_label.is_empty():
		var item_row := HBoxContainer.new()
		item_row.theme_type_variation = &"GapRow"
		column.add_child(item_row)
		if icon != null:
			var picture := TextureRect.new()
			picture.texture = icon
			picture.custom_minimum_size = Vector2(32, 32)
			picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			item_row.add_child(picture)
		var name_label := Label.new()
		name_label.text = item_label
		name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_row.add_child(name_label)
	var stepper := HBoxContainer.new()
	stepper.theme_type_variation = &"GapRow"
	column.add_child(stepper)
	var minus := _stepper_button(&"minus")
	minus.pressed.connect(_step.bind(-1))
	stepper.add_child(minus)
	_field = LineEdit.new()
	_field.theme_type_variation = &"QuantityField"
	_field.custom_minimum_size = Vector2(48, 21)
	_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field.max_length = 6
	_field.text = str(value)
	_field.context_menu_enabled = false
	# UI_DESIGN 8.4: the caret blinks (a LineEdit property, off by default; not a theme item).
	_field.caret_blink = true
	_field.caret_blink_interval = UiMotion.CARET_BLINK
	_field.text_changed.connect(_on_text_changed)
	stepper.add_child(_field)
	var plus := _stepper_button(&"plus")
	plus.pressed.connect(_step.bind(1))
	stepper.add_child(plus)
	_of_label = Label.new()
	_of_label.theme_type_variation = &"MutedLabel"
	_of_label.text = count_text()
	_of_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stepper.add_child(_of_label)
	var buttons := HBoxContainer.new()
	buttons.theme_type_variation = &"ButtonRow"
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)
	_end_button = PixelButton.new("Max" if total_count > 0 else "All", &"ActionButton", "End")
	_end_button.focus_mode = Control.FOCUS_NONE
	_end_button.confirmed.connect(set_value.bind(max_count))
	buttons.add_child(_end_button)
	var ok := PixelButton.new("OK", &"PrimaryButton", "Enter")
	ok.focus_mode = Control.FOCUS_NONE
	ok.confirmed.connect(confirm)
	buttons.add_child(ok)


func _stepper_button(glyph: StringName) -> Button:
	return PixelButton.glyph_button(glyph, &"StepperButton", 16)


func _step(amount: int) -> void:
	_commit_text()
	set_value(value + amount)


func _on_text_changed(new_text: String) -> void:
	var digits := ""
	for character: String in new_text:
		if character >= "0" and character <= "9":
			digits += character
	if digits != new_text:
		_field.text = digits
		_field.caret_column = digits.length()
	if digits.is_empty():
		return
	var typed := int(digits)
	if typed > max_count:
		set_value(max_count)
	elif typed >= min_count:
		value = typed


func _commit_text() -> void:
	if _field.text.is_empty():
		set_value(value)
		return
	set_value(int(_field.text))


func _finish(count: int) -> void:
	if _done:
		return
	_done = true
	finished.emit(count)


## Whether this picker is the top modal (the Overlay's stack; outside it, the last child of its parent).
func _is_top() -> bool:
	var overlay := OverlayRef.get_overlay()
	if overlay != null and overlay.modals().has(self):
		return overlay.top_modal() == self
	var parent := get_parent()
	return parent != null and parent.get_child(parent.get_child_count() - 1) == self


## The count field (tests, the gallery).
func field() -> LineEdit:
	return _field


## The line beside the stepper: "of 5" when the picker can take the whole stack, "max 2 (1 stays)" when it cannot
## ([member total_count]).
func count_text() -> String:
	if total_count <= 0:
		return "of %d" % max_count
	var left := total_count - max_count
	return "max %d (%d %s)" % [max_count, left, "stays" if left == 1 else "stay"]


## The End button: "All", or "Max" when the picker cannot take the whole stack (tests, the gallery).
func end_button() -> PixelButton:
	return _end_button
