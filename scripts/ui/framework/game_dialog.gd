class_name GameDialog
extends PanelContainer
## A modal dialog built from a DialogSpec (UI_DESIGN 4.25), shown by Overlay.dialog on the Modal layer: DialogPanel
## (or DialogPanelDanger) > title, body lines wrapped at the dialog's inner width, optional extra content, an inline
## error line, the busy row ("Saving…" and a spinner) and the buttons, right-aligned with an 8-px gap (or, with
## [member DialogSpec.vertical], stacked full width with a 4-px gap: the escape menu of 4.16).
##
## Keys: Esc activates the cancel button, Enter the focused button (Godot focus; Left, Right and Tab move it, or Up and
## Down when stacked; Space does nothing because it is not ui_accept), and a button's shortcut keys activate it
## directly ([method DialogSpec.shortcut]). Confirm inputs, Enter, shortcuts and mouse presses, are ignored for the
## spec's grace after opening. While busy every button is disabled, Esc does nothing, the spinner shows and the pointer
## shows the busy cursor; [method set_error] shows a reason inline and the dialog stays open. A button with
## [code]close = true[/code] closes the dialog and then runs its callback; [signal closed] reports the id (the Overlay
## pops and frees the dialog). A dialog covered by another modal neither takes the focus nor acts on its buttons.

## The dialog closed with the button [param result] (its id).
signal closed(result: StringName)
## A button was activated (before its callback runs; the dialog may stay open).
signal button_activated(id: StringName)

## The spec this dialog shows.
var spec: DialogSpec

var _buttons: Dictionary = {}
var _opened_ms: int = 0
var _busy: bool = false
var _closing: bool = false
var _busy_focus: WeakRef = null
var _column: VBoxContainer
var _lines_box: VBoxContainer
var _error: Label
var _busy_row: HBoxContainer
var _busy_label: Label
var _button_row: BoxContainer
var _wrapped: Array[Control] = []
var _picture: TextureRect = null
var _title_label: Label = null


func _init(dialog_spec: DialogSpec = null) -> void:
	spec = dialog_spec if dialog_spec != null else DialogSpec.new()
	theme_type_variation = &"DialogPanelDanger" if spec.danger else &"DialogPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(spec.width, 0)
	_build()


func _ready() -> void:
	_opened_ms = Time.get_ticks_msec()
	_apply_widths()
	_focus_initial.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_inside_tree():
		_apply_widths()


## Whether confirm inputs are still ignored (the grace after opening).
func in_grace() -> bool:
	return Time.get_ticks_msec() - _opened_ms < int(spec.confirm_grace * 1000.0)


## Shows or hides the busy state: buttons disabled, Esc ignored, the spinner, [param text] and the busy cursor shown.
## Ending it gives the focus back to the control of the dialog that had it when it started (a name field), else to
## the initial focus.
func set_busy(busy: bool, text: String = "Saving…") -> void:
	if busy and not _busy and is_inside_tree():
		var focus := get_viewport().gui_get_focus_owner()
		_busy_focus = weakref(focus) if focus != null and is_ancestor_of(focus) else null
	_busy = busy
	_busy_label.text = text
	_busy_row.visible = busy
	mouse_default_cursor_shape = Control.CURSOR_BUSY if busy else Control.CURSOR_ARROW
	for id: StringName in _buttons:
		var node := _buttons[id] as PixelButton
		node.disabled = busy
		node.mouse_default_cursor_shape = Control.CURSOR_BUSY if busy else Control.CURSOR_POINTING_HAND
	if busy:
		return
	var previous: Control = null
	if _busy_focus != null:
		previous = _busy_focus.get_ref() as Control
	_busy_focus = null
	if previous != null and is_ancestor_of(previous) and previous.is_visible_in_tree() and _is_top():
		previous.grab_focus()
	else:
		_focus_initial()


## Whether the dialog is busy.
func is_busy() -> bool:
	return _busy


## Shows [param text] as an inline error (danger); "" hides it.
func set_error(text: String) -> void:
	_error.text = text
	_error.visible = not text.is_empty()


## Replaces the body lines ([code]{"text", "tone"}[/code] each).
func set_lines(new_lines: Array[Dictionary]) -> void:
	spec.lines = new_lines
	_fill_lines()


## Replaces the buttons (the spec's button format) and focuses [param focus_id] (or the last one).
func set_buttons(new_buttons: Array[Dictionary], focus_id: StringName = &"", cancel_id: StringName = &"") -> void:
	spec.buttons = new_buttons
	spec.focus_id = focus_id
	if cancel_id != &"":
		spec.cancel_id = cancel_id
	_fill_buttons()
	_focus_initial()


## The button with [param id] (null when there is none).
func button_node(id: StringName) -> PixelButton:
	return _buttons.get(id) as PixelButton


## Addition (milestone 21 step 2): the buttons in their row's order (the escape menu's cascade).
func button_nodes() -> Array:
	return _button_row.get_children().filter(func(node: Node) -> bool: return node is PixelButton)


## Addition (milestone 21 step 2; UI_DESIGN 33.3): the dialog's stage 2 in a staged opening (the encounter and champion
## door windows; the dialog itself pops as the frame): its picture dropping in from 6 px above (BOUNCE), the title, the
## text (the lines, then the extra content), then the buttons [constant UiOpening.ROW_GAP] s apart.
func opening_sections() -> Array:
	var out: Array = []
	if _picture != null:
		out.append(UiOpening.bounce(_picture))
	out.append(_title_label)
	out.append(_lines_box)
	if spec.extra != null and is_instance_valid(spec.extra):
		out.append(UiOpening.whole(spec.extra))
	out.append(UiOpening.each(button_nodes(), UiOpening.ROW_GAP))
	return out


## Activates the button [param id] as if it was pressed (ignored while busy or when it is disabled). Code may call it
## directly (a name field submits through it); clicks and Enter reach it only while the dialog is the top modal.
func press(id: StringName) -> void:
	var entry := spec.button_with(id)
	if entry.is_empty() or _busy or _closing:
		return
	var node := button_node(id)
	if node != null and node.disabled:
		return
	button_activated.emit(id)
	var callback: Callable = entry.get("callback", Callable())
	if bool(entry.get("close", true)):
		close(id)
	if callback.is_valid():
		callback.call()


## Closes the dialog with [param result] (emits [signal closed] once).
func close(result: StringName = &"") -> void:
	if _closing:
		return
	_closing = true
	if spec.on_close.is_valid():
		spec.on_close.call(result)
	closed.emit(result)


## Handles a key or press while this dialog is the top modal; returns true when consumed (the Overlay and the
## InputRouter call it; [method _input] calls it too). Enter on the focused button is left to Godot's GUI focus.
func handle_input(event: InputEvent) -> bool:
	if _closing:
		return false
	var shortcut_id := _shortcut_for(event)
	if in_grace() and (_is_confirm(event) or shortcut_id != &""):
		return true
	if event is InputEventKey and event.is_pressed() and event.is_action_pressed(&"ui_cancel", false, true):
		if not _busy and spec.cancel_id != &"":
			press(spec.cancel_id)
		return true
	if shortcut_id != &"":
		press(shortcut_id)
		return true
	return false


func _input(event: InputEvent) -> void:
	if not _is_top() or not is_visible_in_tree():
		return
	# Taken first: a handled key may close the dialog, which then leaves the tree.
	var viewport := get_viewport()
	if handle_input(event):
		viewport.set_input_as_handled()


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_column = VBoxContainer.new()
	_column.theme_type_variation = &"DialogColumn"
	add_child(_column)
	var head := HBoxContainer.new()
	head.theme_type_variation = &"GapRow"
	_column.add_child(head)
	if spec.icon != null:
		var picture := TextureRect.new()
		picture.texture = spec.icon
		picture.custom_minimum_size = Vector2(32, 32)
		picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(picture)
		_picture = picture
	var title_label := Label.new()
	title_label.theme_type_variation = spec.title_variation if not spec.title_variation.is_empty() else &"HeadingLabel"
	title_label.text = spec.title
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title_label)
	_title_label = title_label
	head.visible = not spec.title.is_empty() or spec.icon != null
	_lines_box = VBoxContainer.new()
	_lines_box.theme_type_variation = &"StackColumn"
	_column.add_child(_lines_box)
	_fill_lines()
	if spec.extra != null:
		if spec.extra.get_parent() != null:
			spec.extra.get_parent().remove_child(spec.extra)
		_column.add_child(spec.extra)
	_error = _text_label("", &"DangerLabel")
	_error.visible = false
	_column.add_child(_error)
	_busy_row = HBoxContainer.new()
	_busy_row.theme_type_variation = &"GapRow"
	_busy_row.visible = false
	_busy_label = Label.new()
	_busy_label.theme_type_variation = &"MutedLabel"
	_busy_row.add_child(_busy_label)
	_busy_row.add_child(UiSpinner.new())
	_column.add_child(_busy_row)
	if spec.vertical:
		var stack := VBoxContainer.new()
		stack.theme_type_variation = &"GapColumn"
		_button_row = stack
	else:
		var row := HBoxContainer.new()
		row.theme_type_variation = &"ButtonRow"
		row.alignment = BoxContainer.ALIGNMENT_END
		_button_row = row
	_column.add_child(_button_row)
	_fill_buttons()


func _fill_lines() -> void:
	for child: Node in _lines_box.get_children():
		_lines_box.remove_child(child)
		child.queue_free()
	for entry: Dictionary in spec.lines:
		if bool(entry.get("rich", false)):
			_lines_box.add_child(_rich_label(str(entry.get("text", ""))))
		else:
			_lines_box.add_child(_text_label(str(entry.get("text", "")), _tone_variation(entry.get("tone", &""))))
	_lines_box.visible = not spec.lines.is_empty()


func _fill_buttons() -> void:
	for child: Node in _button_row.get_children():
		_button_row.remove_child(child)
		child.queue_free()
	_buttons.clear()
	for entry: Dictionary in spec.buttons:
		var id: StringName = entry.get("id", &"")
		var style: StringName = entry.get("style", DialogSpec.STYLE_ACTION)
		var node := PixelButton.new(str(entry.get("text", "")), _style_variation(style), str(entry.get("key", "")))
		node.focus_mode = Control.FOCUS_ALL
		if style == DialogSpec.STYLE_HOLD:
			node.hold_seconds = spec.hold_seconds
		node.confirmed.connect(_on_button_confirmed.bind(id))
		_button_row.add_child(node)
		_buttons[id] = node
	var nodes := _button_row.get_children()
	for i in nodes.size():
		var node := nodes[i] as Control
		var previous := node.get_path_to(nodes[i - 1]) if i > 0 else NodePath("")
		var next := node.get_path_to(nodes[i + 1]) if i + 1 < nodes.size() else NodePath("")
		if spec.vertical:
			node.focus_neighbor_top = previous
			node.focus_neighbor_bottom = next
		else:
			node.focus_neighbor_left = previous
			node.focus_neighbor_right = next


func _text_label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wrapped.append(label)
	if is_inside_tree():
		label.custom_minimum_size = Vector2(_inner_width(), 0)
	return label


# Addition (milestone 22 step 2; UI_DESIGN 34.3): a body line of BBCode (DialogSpec.rich_line: its colours are
# UiPalette tokens, as the tooltips' are), wrapped at the inner width like a plain line.
func _rich_label(text: String) -> RichTextLabel:
	var rich := RichTextLabel.new()
	rich.bbcode_enabled = true
	rich.fit_content = true
	rich.scroll_active = false
	rich.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rich.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rich.focus_mode = Control.FOCUS_NONE
	rich.text = text
	_wrapped.append(rich)
	if is_inside_tree():
		rich.custom_minimum_size = Vector2(_inner_width(), 0)
	return rich


## Body text wraps at the dialog's inner width (UI_DESIGN 4.25: 296 px in a 320-px dialog), read from the panel's
## margins once the theme resolves.
func _apply_widths() -> void:
	var width := _inner_width()
	var kept: Array[Control] = []
	for label: Control in _wrapped:
		if is_instance_valid(label):
			label.custom_minimum_size = Vector2(width, 0)
			kept.append(label)
	_wrapped = kept


func _inner_width() -> int:
	var box := get_theme_stylebox(&"panel", theme_type_variation)
	var margins := 24.0 if box == null else box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
	return maxi(1, spec.width - int(margins))


## Gives the focus to [member DialogSpec.focus_control] (a text field, all selected), else to the
## [member DialogSpec.focus_id] button, else to the last button; never while another modal covers this dialog.
func _focus_initial() -> void:
	if not is_inside_tree() or not _is_top():
		return
	var field := spec.focus_control
	if field != null and is_instance_valid(field) and is_ancestor_of(field) and field.is_visible_in_tree():
		field.grab_focus()
		if field is LineEdit:
			(field as LineEdit).select_all()
		return
	if _buttons.is_empty():
		return
	var target: PixelButton = _buttons.get(spec.focus_id) as PixelButton
	if target == null:
		var nodes := _button_row.get_children()
		target = nodes[nodes.size() - 1] as PixelButton
	if target != null and target.is_visible_in_tree():
		target.grab_focus()


## A button was clicked, held or activated by Enter: it acts only while this dialog is the top modal.
func _on_button_confirmed(id: StringName) -> void:
	if _is_top():
		press(id)


## Whether this dialog is the top modal (the Overlay's stack; outside it, the last child of its parent).
func _is_top() -> bool:
	var overlay := OverlayRef.get_overlay()
	if overlay != null and overlay.modals().has(self):
		return overlay.top_modal() == self
	var parent := get_parent()
	return parent != null and parent.get_child(parent.get_child_count() - 1) == self


## The id of the button whose shortcut [param event] is ([code]&""[/code] for none): a key pressed without modifiers,
## or an action matched exactly; never while a text field of this dialog has the focus (typing must reach it).
func _shortcut_for(event: InputEvent) -> StringName:
	if not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return &""
	if is_inside_tree():
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null and (focus is LineEdit or focus is TextEdit) and is_ancestor_of(focus):
			return &""
	var key_event := event as InputEventKey
	var plain := not (key_event.shift_pressed or key_event.ctrl_pressed or key_event.alt_pressed
			or key_event.meta_pressed)
	for entry: Dictionary in spec.buttons:
		var id: StringName = entry.get("id", &"")
		if plain:
			for key_code: Variant in entry.get("shortcut_keys", []):
				if int(key_code) == key_event.physical_keycode or int(key_code) == key_event.keycode:
					return id
		for action: Variant in entry.get("shortcut_actions", []):
			var action_name := StringName(str(action))
			if InputMap.has_action(action_name) and event.is_action_pressed(action_name, false, true):
				return id
	return &""


static func _is_confirm(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	return event is InputEventKey and event.is_pressed() and event.is_action_pressed(&"ui_accept", false, true)


static func _style_variation(style: StringName) -> StringName:
	match style:
		DialogSpec.STYLE_PRIMARY:
			return &"PrimaryButton"
		DialogSpec.STYLE_DANGER:
			return &"DangerButton"
		DialogSpec.STYLE_HOLD:
			return &"HoldButton"
	return &"ActionButton"


static func _tone_variation(tone: StringName) -> StringName:
	match tone:
		&"muted":
			return &"MutedLabel"
		&"dim":
			return &"DimLabel"
		&"success":
			return &"SuccessLabel"
		&"warning":
			return &"WarningLabel"
		&"danger":
			return &"DangerLabel"
		&"accent":
			return &"AccentLabel"
		&"gold":
			return &"GoldLabel"
		&"xp":
			return &"XpLabel"
	return &"BodyLabel"
