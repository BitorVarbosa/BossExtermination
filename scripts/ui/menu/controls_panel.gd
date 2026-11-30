class_name ControlsPanel
extends Control
## The Controls tab (UI_DESIGN 4.6 Controls, 6.10; DECISIONS U1): three key cells per InputMap action grouped like the
## Help overlay, capture with Esc to cancel and Backspace to clear, per-context conflict detection with a swap, the
## vi-keys checkbox and Reset all; bindings stored by the Settings autoload (its controls section) and shown with the
## current layout's key labels.
##
## Keys: the arrows move between the cells column by column (Up from the first row reaches the settings screen's tab
## bar; Down from the last row reaches the vi checkbox, then Reset all, then the screen's footer: [method link_ends]);
## a focused control asks to be scrolled into view ([signal wants_in_view]).
##
## Enter or a click on a cell starts the capture: the cell reads PRESS A KEY (ListRowCapture, blinking) and a line
## under the row says what the keys do. Bindings stay packed from KEY 1, so a capture started on an empty cell right of
## another empty one starts on the first empty cell, where the key will land. The next key binds the cell; Backspace
## clears it; Esc or a mouse press cancels;
## Esc and F1 can never be bound (F1 of Help is a locked cell), and a lone Shift, Ctrl or Alt waits for the real key.
## A key used by another action read in a shared context (InputCatalog: World, Targeting and look, Windows) is not
## bound at once: the line says "Already used by Wait a turn. Press it again to swap, Esc to cancel.", and the same
## key again swaps the two bindings. While capturing, the panel takes every key and press first (its own _input, or
## [method handle_input] called by the settings screen when it is the top modal of a run).

## A capture started on [param action]'s cell [param index].
signal capture_started(action: StringName, index: int)
## The capture ended (bound, cleared, swapped or cancelled).
signal capture_ended
## Addition: [param control] should be scrolled into view: a cell, the vi checkbox or Reset all took the focus, or a
## row's capture line just showed (the settings screen scrolls its list).
signal wants_in_view(control: Control)

## A key cell's width.
const CELL_WIDTH := 120
## The gap between key cells.
const CELL_GAP := 4
## The capture cell's text.
const CAPTURE_TEXT := "PRESS A KEY"
## The capture line's hint.
const CAPTURE_HINT := "Press a key to bind it · Backspace clears · Esc cancels"
## The text of an empty cell.
const EMPTY_TEXT := "-"
## Blink period of the capture cell (accent, UI_DESIGN 4.6).
const BLINK_PERIOD := 0.6

## The Settings script (the autoload has no class_name).
const SettingsScript := preload("res://scripts/game/settings.gd")

## The settings bindings are written through (the Settings autoload; a test may give its own instance).
var settings: SettingsScript = null
## The label column's width.
var label_width: int = SettingRow.LABEL_WIDTH

var _column: VBoxContainer
var _head: Control
var _order: Array[StringName] = []
var _above: Control = null
var _below: Control = null
var _rows: Dictionary = {}
var _cells: Dictionary = {}
var _lines: Dictionary = {}
var _vi_box: CheckBox
var _reset: PixelButton
var _status: Label
var _capture: Dictionary = {}
var _pending: Dictionary = {}
var _reveal_frames: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func _ready() -> void:
	if settings == null:
		settings = Settings
	set_process(false)
	refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree() and is_capturing():
		cancel_capture()


## Proposed: Rebuilds the rows from the live InputMap.
func refresh() -> void:
	for action: StringName in _cells:
		var events := InputCatalog.key_events(action)
		var cells: Array = _cells[action]
		for i in cells.size():
			var cell := cells[i] as Button
			var event: InputEventKey = events[i] if i < events.size() else null
			var locked := InputCatalog.is_locked(action, event)
			cell.theme_type_variation = &"ListRowCompact"
			cell.self_modulate.a = 1.0
			cell.text = InputCatalog.label_of(event) if event != null else EMPTY_TEXT
			cell.disabled = locked
			cell.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
			cell.tooltip_text = ""
	for action: StringName in _lines:
		(_lines[action] as Label).visible = false
	_vi_box.set_pressed_no_signal(vi_enabled())
	_link_cells()
	if is_capturing():
		_show_capture()


## Proposed: Whether a cell waits for a key.
func is_capturing() -> bool:
	return not _capture.is_empty()


## Addition: starts the capture on [param action]'s cell [param index] (Enter or a click on the cell). The bindings are
## packed from KEY 1 (the InputMap keeps no gaps), so an index past the first empty cell starts on that cell: the
## blinking cell is where the key lands.
func begin_capture(action: StringName, index: int) -> void:
	if not _cells.has(action) or index < 0 or index >= InputCatalog.MAX_KEYS:
		return
	var events := InputCatalog.key_events(action)
	index = mini(index, events.size())
	if index < events.size() and InputCatalog.is_locked(action, events[index]):
		return
	if is_capturing():
		cancel_capture()
	_capture = {"action": action, "index": index}
	_pending = {}
	set_process(true)
	_show_capture()
	Overlay.hide_all_tooltips()
	var node := _cell(action, index)
	if node != null and node.is_visible_in_tree() and node.focus_mode != Control.FOCUS_NONE and not node.has_focus():
		node.grab_focus()
	if node != null:
		wants_in_view.emit(node)
	# The row with its capture line comes into view once the line has its width (a wrapping label is very tall
	# before its first layout): _process asks two frames later.
	_reveal_frames = 2
	capture_started.emit(action, index)


## Addition: ends the capture without a change (Esc, a mouse press).
func cancel_capture() -> void:
	if not is_capturing():
		return
	var cell := _cell(_capture["action"], int(_capture["index"]))
	_end_capture()
	if cell != null and cell.is_visible_in_tree():
		cell.grab_focus()


## Proposed: The capture's key, while capturing: a key binds (or offers the swap), Backspace clears, Esc cancels, a
## mouse press cancels; every key and press is taken while capturing. False when not capturing.
func handle_input(event: InputEvent) -> bool:
	if not is_capturing():
		return false
	if event is InputEventMouseButton:
		if (event as InputEventMouseButton).pressed:
			cancel_capture()
		return true
	if not (event is InputEventKey):
		return false
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return true
	var code := InputCatalog.key_of(key_event)
	if code == KEY_ESCAPE:
		cancel_capture()
		return true
	if code == KEY_BACKSPACE and not (key_event.shift_pressed or key_event.ctrl_pressed or key_event.alt_pressed):
		clear_cell(_capture["action"], int(_capture["index"]))
		return true
	if InputCatalog.is_modifier(code):
		return true
	var refusal := InputCatalog.refusal(key_event)
	if not refusal.is_empty():
		_say(refusal, &"DangerLabel")
		return true
	offer(InputCatalog.binding_from(key_event))
	return true


## Addition: offers [param binding] to the cell being captured (what a pressed key does): binds it when free, swaps
## inside the action, asks first when another action uses it in a shared context, and swaps when the same key is
## offered again.
func offer(binding: InputEventKey) -> void:
	if not is_capturing():
		return
	var action: StringName = _capture["action"]
	var index := int(_capture["index"])
	var events := InputCatalog.key_events(action)
	var current: InputEventKey = events[index] if index < events.size() else null
	if current != null and InputCatalog.same_key(current, binding):
		_finish()
		return
	for j in events.size():
		if j != index and InputCatalog.same_key(events[j], binding):
			if index < events.size():
				var moved := events[index]
				events[index] = events[j]
				events[j] = moved
			_write(action, events)
			_finish()
			return
	var table := InputCatalog.live_table()
	var hit := InputCatalog.find_conflict(action, binding, table)
	if hit.is_empty():
		_put(events, index, binding)
		_write(action, events)
		_finish()
		return
	if not _pending.is_empty() and InputCatalog.same_key(_pending["binding"] as InputEventKey, binding):
		var other: StringName = hit["action"]
		var other_events := InputCatalog.key_events(other)
		var other_index := int(hit["index"])
		if current != null:
			other_events[other_index] = current
		else:
			other_events.remove_at(other_index)
		_write(other, other_events)
		_put(events, index, binding)
		_write(action, events)
		_finish()
		return
	_pending = {"binding": binding, "conflict": hit}
	_say("Already used by %s. Press it again to swap, Esc to cancel." % InputCatalog.name_of(hit["action"]),
			&"WarningLabel")


## Addition: removes the binding of [param action]'s cell [param index] (Backspace during a capture).
func clear_cell(action: StringName, index: int) -> void:
	var events := InputCatalog.key_events(action)
	if index < events.size() and not InputCatalog.is_locked(action, events[index]):
		events.remove_at(index)
		_write(action, events)
	if is_capturing():
		_finish()


## Addition: whether every move action holds its vi key (the checkbox's state).
func vi_enabled() -> bool:
	for action: StringName in InputCatalog.VI_KEYS:
		var found := false
		for event: InputEventKey in InputCatalog.key_events(action):
			if InputCatalog.same_key(event, InputCatalog.vi_event(action)):
				found = true
		if not found:
			return false
	return true


## BE phase C5 (GDD §4.7 "Vi keys preset"): the Quest log's L becomes O when the vi keys come on ([param vi]), and O
## becomes L again when they go; nothing when the Quest log is not bound (the project does not define it yet) or the
## key it would take is in use.
func _move_quest_key(vi: bool) -> void:
	const QUESTS := &"toggle_quests"
	if not InputMap.has_action(QUESTS):
		return
	var from := InputCatalog.make_key(KEY_L if vi else KEY_O)
	var to := InputCatalog.make_key(KEY_O if vi else KEY_L)
	var events := InputCatalog.key_events(QUESTS)
	for i in events.size():
		if not InputCatalog.same_key(events[i], from):
			continue
		var table := InputCatalog.live_table()
		table[QUESTS] = []
		if not InputCatalog.find_conflict(QUESTS, to, table).is_empty():
			return
		events[i] = to
		_write(QUESTS, events)
		return


## Addition: fills ([param on]) or clears the KEY 3 column of the eight move actions with the vi keys; a vi key another
## action uses in a shared context is left out and named on the status line.
func set_vi_keys(on: bool) -> void:
	var skipped := PackedStringArray()
	# BE phase C5 (GDD §4.7): the vi preset moves the Quest log from L to O, so l can move east (and back when it ends).
	_move_quest_key(on)
	for action: StringName in InputCatalog.VI_KEYS:
		var vi := InputCatalog.vi_event(action)
		var events := InputCatalog.key_events(action)
		var at := -1
		for i in events.size():
			if InputCatalog.same_key(events[i], vi):
				at = i
		if on:
			if at >= 0:
				continue
			var hit := InputCatalog.find_conflict(action, vi, InputCatalog.live_table())
			if not hit.is_empty():
				skipped.append("%s (used by %s)" % [InputCatalog.label_of(vi), InputCatalog.name_of(hit["action"])])
				continue
			_put(events, InputCatalog.VI_COLUMN, vi)
		elif at >= 0:
			events.remove_at(at)
		else:
			continue
		_write(action, events)
	refresh()
	if skipped.is_empty():
		_status.visible = false
	else:
		_status.text = "Not bound: " + ", ".join(skipped) + "."
		_status.visible = true


## Addition: restores every binding of UI_DESIGN 6.3 (Settings.reset_controls).
func reset_all() -> void:
	if is_capturing():
		_end_capture()
	settings.reset_controls()
	_status.visible = false
	refresh()


## Addition: the key cell of [param action] at [param index] (tests, focus links).
func key_cell(action: StringName, index: int) -> Button:
	return _cell(action, index)


## Addition: the texts of [param action]'s three cells (tests).
func cell_texts(action: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	for node: Button in _cells.get(action, []):
		out.append(node.text)
	return out


## Addition: the capture line of [param action] as shown ("" when hidden).
func line_text(action: StringName) -> String:
	var line := _lines.get(action) as Label
	return line.text if line != null and line.visible else ""


## Addition: the vi-keys checkbox (tests).
func vi_box() -> CheckBox:
	return _vi_box


## Addition: the Reset all button.
func reset_button() -> PixelButton:
	return _reset


## Addition: the focusable controls top to bottom: every cell row by row, the vi checkbox, Reset all (the settings
## screen links its tab bar and footer to the ends).
func focus_order() -> Array[Control]:
	var out: Array[Control] = []
	for action: StringName in InputCatalog.all_actions():
		for node: Button in _cells.get(action, []):
			if node.focus_mode != Control.FOCUS_NONE:
				out.append(node)
	out.append(_vi_box)
	out.append(_reset)
	return out


## Addition: the first cell (Down from the tab bar lands here).
func first_focus() -> Control:
	var order := focus_order()
	return order[0] if not order.is_empty() else null


## Addition: links the panel's ends to the settings screen: Up from the first row goes to [param above] (the tab bar),
## Down from Reset all to [param below] (the footer's first button).
func link_ends(above: Control, below: Control) -> void:
	_above = above
	_below = below
	_link_cells()


func _input(event: InputEvent) -> void:
	if not is_capturing() or not is_visible_in_tree():
		return
	var top := Overlay.top_modal()
	if top != null and not top.is_ancestor_of(self):
		return
	var viewport := get_viewport()
	if handle_input(event):
		viewport.set_input_as_handled()


func _process(_delta: float) -> void:
	if not is_capturing():
		set_process(false)
		return
	var node := _cell(_capture["action"], int(_capture["index"]))
	if node != null:
		node.self_modulate.a = 1.0 if UiMotion.blink(UiMotion.now(), BLINK_PERIOD * 2.0) else 0.55
	if _reveal_frames > 0:
		_reveal_frames -= 1
		if _reveal_frames == 0 and _rows.has(_capture["action"]):
			wants_in_view.emit(_rows[_capture["action"]] as Control)


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_column = VBoxContainer.new()
	_column.theme_type_variation = &"StackColumn"
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.set_anchors_preset(Control.PRESET_TOP_WIDE)
	add_child(_column)
	var head := HBoxContainer.new()
	head.theme_type_variation = &"GapRow"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var action_head := MenuScreen.make_label("Action", &"MicroLabel")
	action_head.custom_minimum_size = Vector2(label_width - CELL_GAP, 13)
	head.add_child(action_head)
	for i in InputCatalog.MAX_KEYS:
		var cap := MenuScreen.make_label("Key %d" % (i + 1), &"MicroLabel")
		cap.custom_minimum_size = Vector2(CELL_WIDTH, 13)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_child(cap)
	_column.add_child(head)
	_head = head
	for group: Dictionary in InputCatalog.GROUPS:
		var header := MenuScreen.make_label(str(group["title"]).to_upper(), &"SectionHeader")
		_column.add_child(_spacer(6))
		_column.add_child(header)
		for action: StringName in InputCatalog.group_actions(group):
			if InputMap.has_action(action):
				_add_row(action)
	_column.add_child(_spacer(8))
	var bottom := HBoxContainer.new()
	bottom.theme_type_variation = &"GapRow"
	_column.add_child(bottom)
	_vi_box = CheckBox.new()
	_vi_box.theme_type_variation = &"PixelCheckBox"
	_vi_box.text = "vi keys for movement (h j k l y u b n)"
	_vi_box.focus_mode = Control.FOCUS_ALL
	_vi_box.toggled.connect(set_vi_keys)
	_vi_box.focus_entered.connect(_on_control_focused.bind(_vi_box))
	bottom.add_child(_vi_box)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(fill)
	_reset = MenuScreen.make_button("Reset all to defaults", &"ActionButton")
	_reset.confirmed.connect(reset_all)
	_reset.focus_entered.connect(_on_control_focused.bind(_reset))
	bottom.add_child(_reset)
	_status = MenuScreen.make_label("", &"WarningLabel")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.visible = false
	_column.add_child(_status)
	_column.minimum_size_changed.connect(_fit)
	_fit()


func _add_row(action: StringName) -> void:
	var block := VBoxContainer.new()
	block.theme_type_variation = &"StackColumn"
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(block)
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(row)
	var label := MenuScreen.make_label(InputCatalog.name_of(action), &"BodyLabel")
	label.custom_minimum_size = Vector2(label_width - CELL_GAP, SettingRow.ROW_HEIGHT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(label)
	var cells: Array[Button] = []
	for i in InputCatalog.MAX_KEYS:
		var node := Button.new()
		node.theme_type_variation = &"ListRowCompact"
		node.custom_minimum_size = Vector2(CELL_WIDTH, SettingRow.ROW_HEIGHT)
		node.focus_mode = Control.FOCUS_ALL
		node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		node.clip_text = true
		node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		node.pressed.connect(begin_capture.bind(action, i))
		node.focus_entered.connect(_on_control_focused.bind(node))
		row.add_child(node)
		cells.append(node)
	var line := MenuScreen.make_label("", &"MutedLabel")
	line.visible = false
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	block.add_child(line)
	_order.append(action)
	_rows[action] = block
	_cells[action] = cells
	_lines[action] = line


func _spacer(height: int) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


## The panel is as tall as its column, so the settings screen's scroll area scrolls it.
func _fit() -> void:
	custom_minimum_size = Vector2(0, _column.get_combined_minimum_size().y)


## Explicit arrow neighbours (Godot's geometric guess leaves the scrolled-out rows and jumps to the footer): Up/Down
## follow the cell's column through the rows (locked cells are skipped), the last row goes down to the vi checkbox,
## then Reset all, then the screen's footer; Left/Right stay inside the row. Re-run on every refresh.
func _link_cells() -> void:
	var grid: Array = []
	for action: StringName in _order:
		var focusable: Array = []
		for node: Button in _cells.get(action, []):
			focusable.append(node if node.focus_mode != Control.FOCUS_NONE else null)
		grid.append(focusable)
	var last_in_column: Array[Control] = []
	last_in_column.resize(InputCatalog.MAX_KEYS)
	for r in grid.size():
		var cells_of_row: Array = grid[r]
		for c in cells_of_row.size():
			var node := cells_of_row[c] as Button
			if node == null:
				continue
			node.focus_neighbor_left = node.get_path_to(_row_neighbour(cells_of_row, c, -1))
			node.focus_neighbor_right = node.get_path_to(_row_neighbour(cells_of_row, c, 1))
			var up: Control = last_in_column[c]
			if up == null:
				up = _above if _above != null else node
			node.focus_neighbor_top = node.get_path_to(up)
			node.focus_neighbor_bottom = node.get_path_to(_column_below(grid, r, c))
			last_in_column[c] = node
	var last_cell: Control = null
	for c in last_in_column.size():
		if last_cell == null and last_in_column[c] != null:
			last_cell = last_in_column[c]
	_vi_box.focus_neighbor_top = _vi_box.get_path_to(last_cell if last_cell != null \
			else (_above if _above != null else _vi_box))
	_vi_box.focus_neighbor_bottom = _vi_box.get_path_to(_reset)
	_vi_box.focus_neighbor_left = _vi_box.get_path_to(_vi_box)
	_vi_box.focus_neighbor_right = _vi_box.get_path_to(_reset)
	_reset.focus_neighbor_top = _reset.get_path_to(_vi_box)
	_reset.focus_neighbor_bottom = _reset.get_path_to(_below if _below != null else _reset)
	_reset.focus_neighbor_left = _reset.get_path_to(_vi_box)
	_reset.focus_neighbor_right = _reset.get_path_to(_reset)


## The nearest focusable cell of [param row] from column [param c] in [param direction] (the cell itself at the end).
static func _row_neighbour(row: Array, c: int, direction: int) -> Control:
	var i := c + direction
	while i >= 0 and i < row.size():
		if row[i] != null:
			return row[i] as Control
		i += direction
	return row[c] as Control


## The cell below row [param r] in column [param c] (the next focusable one), or the vi checkbox after the last row.
func _column_below(grid: Array, r: int, c: int) -> Control:
	for below in range(r + 1, grid.size()):
		var node := (grid[below] as Array)[c] as Control
		if node != null:
			return node
	return _vi_box


## A focused control asks to be in view; a cell of the first row asks for the column headers instead, so the list
## scrolls back to its top (the headers and the first group's title show again).
func _on_control_focused(control: Control) -> void:
	if not _order.is_empty() and (_cells.get(_order[0], []) as Array).has(control):
		wants_in_view.emit(_head)
	else:
		wants_in_view.emit(control)


# --- Capture -------------------------------------------------------------------------------------------------------


func _cell(action: StringName, index: int) -> Button:
	var cells: Array = _cells.get(action, [])
	return cells[index] as Button if index >= 0 and index < cells.size() else null


func _show_capture() -> void:
	var action: StringName = _capture["action"]
	var node := _cell(action, int(_capture["index"]))
	if node != null:
		node.theme_type_variation = &"ListRowCapture"
		node.text = CAPTURE_TEXT
	if _pending.is_empty():
		_say(CAPTURE_HINT, &"MutedLabel")


func _say(text: String, variation: StringName) -> void:
	if not is_capturing():
		return
	var line := _lines.get(_capture["action"]) as Label
	if line == null:
		return
	line.text = text
	line.theme_type_variation = variation
	line.visible = true


func _finish() -> void:
	var cell_node := _cell(_capture["action"], int(_capture["index"]))
	_end_capture()
	refresh()
	if cell_node != null and cell_node.is_visible_in_tree():
		cell_node.grab_focus()


func _end_capture() -> void:
	_capture = {}
	_pending = {}
	_reveal_frames = 0
	set_process(false)
	refresh()
	capture_ended.emit()


## Puts [param binding] in cell [param index] of [param events] (appended when the cell was empty).
static func _put(events: Array[InputEventKey], index: int, binding: InputEventKey) -> void:
	if index < events.size():
		events[index] = binding
	else:
		events.append(binding)


## Writes [param action]'s key cells (and keeps its other events) through Settings.
func _write(action: StringName, keys: Array[InputEventKey]) -> void:
	var events: Array[InputEvent] = []
	for event: InputEventKey in keys:
		if event != null:
			events.append(event)
	if InputMap.has_action(action):
		for event: InputEvent in InputMap.action_get_events(action):
			if not (event is InputEventKey):
				events.append(event)
	settings.set_value(StringName("controls/%s" % action), events)
