class_name ContextMenu
extends Control
## The game's context menu (UI_DESIGN 4.23, DECISIONS U7): a custom menu rather than a PopupMenu, so rows carry any
## hint ("1 TURN", "FREE", "DEL", a disabled reason such as "BAG FULL") and the dismissing click is always consumed.
## This control is itself the full-rect MenuCatcher (mouse STOP) of the Overlay's Context-menu layer: a press
## anywhere outside the menu panels closes the menu and goes no further, so it never moves the hero. The panels
## (MenuPanel) hold 19-px MenuRow buttons: the label at the left (the default entry in the accent colour, disabled
## entries dimmed), the hint at the right on the label's baseline, and a UiGlyphs triangle for submenus, which open
## to the right on hover or Right.
##
## Entries are dictionaries: [code]{text: String, hint: String, callback: Callable, disabled: bool,
## submenu: Array[Dictionary], default: bool, separator: bool}[/code]; every key is optional except text (a separator
## needs only [code]separator = true[/code]). The default entry is the one marked [code]default[/code], else the
## first enabled one. Running an entry closes the menu first, then calls its callback. Keys (when open): Up/Down,
## Enter, Right/Left for submenus, Esc closes. A menu opened from the keyboard starts on its default entry
## ([code]select_default[/code]), so Enter runs it; one opened by the pointer starts with nothing selected. The menu
## also closes when its owner (a window, a slot) is freed or hidden, and the Overlay closes it when the canvas
## changes size.
##
## The press that dismisses the menu is consumed, and so is its release: the menu hides on the press, so the release
## would otherwise find no control and reach the world's _unhandled_input. Wheel events are swallowed without closing.
## Enabled rows show the hand cursor (UI_DESIGN 12.1).

## Emitted after the menu closed (an entry ran, Esc, an outside press, the owner went away).
signal closed

## Height of a row.
const ROW_HEIGHT := 19
## Narrowest menu.
const MIN_WIDTH := 140
## Widest menu.
const MAX_WIDTH := 260
## Distance kept from the canvas edges.
const EDGE := 4.0
## Space between a row's label and its hint.
const HINT_GAP := 16
## Space taken by a submenu triangle at the row's right.
const ARROW_SPACE := 12

var _levels: Array[Dictionary] = []
var _owner_ref: WeakRef = null
var _open: bool = false
var _swallow_release: MouseButton = MOUSE_BUTTON_NONE


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	# A STOP control lets wheel events it does not accept through to _unhandled_input by default.
	mouse_force_pass_scroll_events = false
	focus_mode = Control.FOCUS_NONE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


## Opens a menu of [param entries] at [param at] (canvas coordinates: the pointer, or beside a slot); it flips left
## or up when it would leave the canvas and stays [constant EDGE] px inside it. [param menu_owner] closes it when that
## object is freed or hidden. With [param select_default] (a keyboard opener) the default entry starts selected. An
## open menu is replaced.
func open(at: Vector2, entries: Array[Dictionary], menu_owner: Object = null, select_default: bool = false) -> void:
	if _open:
		close()
	_owner_ref = weakref(menu_owner) if menu_owner != null else null
	_open = true
	visible = true
	_open_level(0, entries, Rect2(at, Vector2.ZERO), false)
	if select_default:
		var row := _row_of_entry(entries, _default_index(entries))
		if row >= 0:
			_select(0, row)


## Closes the menu (and its submenu). Emits [signal closed] when it was open.
func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	_close_from(0)
	_owner_ref = null
	closed.emit()


## Whether the menu is open.
func is_open() -> bool:
	return _open


## The open panels, root first (for tests and the gallery).
func panels() -> Array[PanelContainer]:
	var out: Array[PanelContainer] = []
	for level: Dictionary in _levels:
		out.append(level["panel"])
	return out


## The row buttons of [param level] (0 = the root menu; separators are not rows).
func row_buttons(level: int = 0) -> Array[Button]:
	var out: Array[Button] = []
	if level < 0 or level >= _levels.size():
		return out
	for row: Dictionary in _levels[level]["rows"]:
		out.append(row["button"])
	return out


## The keyboard-selected row index of [param level] (-1 when none).
func selected_index(level: int = 0) -> int:
	if level < 0 or level >= _levels.size():
		return -1
	return int(_levels[level]["selected"])


## Handles a key while the menu is open (Up/Down, Enter, Right/Left, Esc); returns true when it consumed it. Mouse
## events are the catcher's.
func handle_input(event: InputEvent) -> bool:
	if not _open or not (event is InputEventKey) or not event.is_pressed():
		return false
	var level := _levels.size() - 1
	if _is(event, [&"ui_cancel", &"cancel"], false):
		close()
		return true
	if _is(event, [&"ui_down", &"move_s"], true):
		_step(level, 1)
		return true
	if _is(event, [&"ui_up", &"move_n"], true):
		_step(level, -1)
		return true
	if _is(event, [&"ui_right", &"move_e"], false):
		_open_selected_submenu(level)
		return true
	if _is(event, [&"ui_left", &"move_w"], false):
		if level > 0:
			_close_from(level)
		return true
	if _is(event, [&"ui_accept", &"confirm"], false):
		var index := int(_levels[level]["selected"])
		if index >= 0:
			_activate(level, index)
		return true
	return false


## Runs the entry at [param index] of the root menu as if it was clicked (tests and keyboard paths).
func activate(index: int, level: int = 0) -> void:
	if level < _levels.size():
		_activate(level, index)


## Highlights row [param index] of [param level] as the pointer would (a submenu entry opens its submenu).
func select_row(index: int, level: int = 0) -> void:
	if level < 0 or level >= _levels.size():
		return
	var rows: Array = _levels[level]["rows"]
	if index >= 0 and index < rows.size():
		_hover(level, index)


func _input(event: InputEvent) -> void:
	var viewport := get_viewport()
	if _swallows(event):
		if viewport != null:
			viewport.set_input_as_handled()
		return
	if handle_input(event) and viewport != null:
		viewport.set_input_as_handled()


## Whether [param event] is the release of the press that dismissed the menu (consumed with it, UI_DESIGN 4.23).
func _swallows(event: InputEvent) -> bool:
	if _swallow_release == MOUSE_BUTTON_NONE or not (event is InputEventMouseButton):
		return false
	var button := event as InputEventMouseButton
	if button.pressed:
		_swallow_release = MOUSE_BUTTON_NONE
		return false
	if button.button_index != _swallow_release:
		return false
	_swallow_release = MOUSE_BUTTON_NONE
	return true


func _gui_input(event: InputEvent) -> void:
	# The catcher: a press outside every panel closes the menu and is consumed (UI_DESIGN 4.23), its release too;
	# wheel ticks (a press and a release each) are consumed without closing it (decision 6).
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed and button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			close()
			_swallow_release = button.button_index
		accept_event()


func _process(_delta: float) -> void:
	if not _open or _owner_ref == null:
		return
	var menu_owner: Object = _owner_ref.get_ref()
	if menu_owner == null or (menu_owner is CanvasItem and not (menu_owner as CanvasItem).is_visible_in_tree()):
		close()


# --- Building ------------------------------------------------------------------------------------------------------


func _open_level(level: int, entries: Array[Dictionary], from: Rect2, as_submenu: bool) -> void:
	_close_from(level)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"MenuPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	add_child(panel)
	var width := _menu_width(entries, panel)
	var rows: Array[Dictionary] = []
	var default_index := _default_index(entries)
	var style := {
		"arrow_color": panel.get_theme_color(&"arrow_color", &"MenuHint"),
		"margins": _content_margins(panel.get_theme_stylebox(&"normal", &"MenuRow")),
	}
	for i in entries.size():
		var entry := entries[i]
		if bool(entry.get("separator", false)):
			var rule := HSeparator.new()
			rule.theme_type_variation = &"MenuSeparator"
			rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
			column.add_child(rule)
			continue
		var button := _row(entry, width, i == default_index, style)
		column.add_child(button)
		var row_index := rows.size()
		button.pressed.connect(_activate.bind(level, row_index))
		button.mouse_entered.connect(_hover.bind(level, row_index))
		rows.append({"button": button, "entry": entry})
	_levels.append({"panel": panel, "rows": rows, "selected": -1})
	panel.reset_size()
	var panel_size := panel.get_combined_minimum_size()
	panel.size = panel_size
	panel.position = _position_for(panel_size, from, as_submenu)
	if as_submenu:
		_step(level, 1)


## One row button; [param style] carries the theme values read through the panel ("arrow_color", "margins").
func _row(entry: Dictionary, width: int, is_default: bool, style: Dictionary) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"MenuRow"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(width, ROW_HEIGHT)
	button.disabled = bool(entry.get("disabled", false))
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
	var margins: Vector4 = style["margins"]
	var line := HBoxContainer.new()
	line.theme_type_variation = &"GapRow"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.offset_left = margins.x
	line.offset_top = margins.y
	line.offset_right = -margins.z
	line.offset_bottom = -margins.w
	button.add_child(line)
	var label := Label.new()
	label.text = str(entry.get("text", ""))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	if button.disabled:
		label.theme_type_variation = &"DimLabel"
	elif is_default:
		label.theme_type_variation = &"AccentLabel"
	else:
		label.theme_type_variation = &"BodyLabel"
	line.add_child(label)
	var hint := str(entry.get("hint", ""))
	if not hint.is_empty():
		var hint_label := Label.new()
		hint_label.theme_type_variation = &"MenuHint"
		hint_label.text = hint
		hint_label.uppercase = true
		hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(hint_label)
	if _submenu_of(entry).size() > 0:
		var arrow := TextureRect.new()
		arrow.texture = UiGlyphs.texture(&"tri_right")
		arrow.custom_minimum_size = Vector2(8, 8)
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		arrow.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		arrow.self_modulate = style["arrow_color"]
		line.add_child(arrow)
	return button


## A stylebox's content margins as (left, top, right, bottom); the placeholder MenuRow's 8/2/8/2 when absent.
static func _content_margins(box: StyleBox) -> Vector4:
	if box == null:
		return Vector4(8, 2, 8, 2)
	return Vector4(box.get_margin(SIDE_LEFT), box.get_margin(SIDE_TOP), box.get_margin(SIDE_RIGHT),
			box.get_margin(SIDE_BOTTOM))


func _menu_width(entries: Array[Dictionary], panel: Control) -> int:
	var body := panel.get_theme_font(&"font", &"BodyLabel")
	var body_size := panel.get_theme_font_size(&"font_size", &"BodyLabel")
	var micro := panel.get_theme_font(&"font", &"MenuHint")
	var micro_size := panel.get_theme_font_size(&"font_size", &"MenuHint")
	var widest := 0.0
	for entry: Dictionary in entries:
		if bool(entry.get("separator", false)):
			continue
		var width := 16.0
		if body != null:
			width += body.get_string_size(str(entry.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, body_size).x
		var hint := str(entry.get("hint", "")).to_upper()
		if not hint.is_empty() and micro != null:
			width += HINT_GAP + micro.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, micro_size).x
		if _submenu_of(entry).size() > 0:
			width += ARROW_SPACE
		widest = maxf(widest, width)
	var box := panel.get_theme_stylebox(&"panel", &"MenuPanel")
	var margins := 0.0 if box == null else box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
	return clampi(ceili(widest), MIN_WIDTH - int(margins), MAX_WIDTH - int(margins))


func _position_for(panel_size: Vector2, from: Rect2, as_submenu: bool) -> Vector2:
	var view_rect := get_viewport_rect() if is_inside_tree() else Rect2(Vector2.ZERO, size)
	var canvas := view_rect.grow(-EDGE)
	var spot := Vector2.ZERO
	if as_submenu:
		spot = Vector2(from.end.x, from.position.y)
		if spot.x + panel_size.x > canvas.end.x:
			spot.x = from.position.x - panel_size.x
	else:
		spot = from.position
		if spot.x + panel_size.x > canvas.end.x:
			spot.x -= panel_size.x
		if spot.y + panel_size.y > canvas.end.y:
			spot.y -= panel_size.y
	spot.x = clampf(spot.x, canvas.position.x, maxf(canvas.position.x, canvas.end.x - panel_size.x))
	spot.y = clampf(spot.y, canvas.position.y, maxf(canvas.position.y, canvas.end.y - panel_size.y))
	return spot.floor()


func _default_index(entries: Array[Dictionary]) -> int:
	var first := -1
	for i in entries.size():
		var entry := entries[i]
		if bool(entry.get("separator", false)) or bool(entry.get("disabled", false)):
			continue
		if bool(entry.get("default", false)):
			return i
		if first < 0 and entry.get("default", true):
			first = i
	return first


## The row index (separators are not rows) of the entry at [param entry_index], or -1.
static func _row_of_entry(entries: Array[Dictionary], entry_index: int) -> int:
	if entry_index < 0 or entry_index >= entries.size():
		return -1
	var row := 0
	for i in entry_index:
		if not bool(entries[i].get("separator", false)):
			row += 1
	return row


func _submenu_of(entry: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw: Variant = entry.get("submenu", [])
	if raw is Array:
		for item: Variant in raw:
			if item is Dictionary:
				out.append(item)
	return out


# --- Interaction ---------------------------------------------------------------------------------------------------


func _activate(level: int, index: int) -> void:
	if level >= _levels.size():
		return
	var rows: Array = _levels[level]["rows"]
	if index < 0 or index >= rows.size():
		return
	var entry: Dictionary = rows[index]["entry"]
	if bool(entry.get("disabled", false)):
		return
	var submenu := _submenu_of(entry)
	if not submenu.is_empty() and not (entry.get("callback") is Callable and (entry["callback"] as Callable).is_valid()):
		_select(level, index)
		_open_selected_submenu(level)
		return
	var callback: Variant = entry.get("callback")
	close()
	if callback is Callable and (callback as Callable).is_valid():
		(callback as Callable).call()


func _hover(level: int, index: int) -> void:
	if level >= _levels.size():
		return
	var rows: Array = _levels[level]["rows"]
	var entry: Dictionary = rows[index]["entry"]
	if bool(entry.get("disabled", false)):
		if level + 1 < _levels.size():
			_close_from(level + 1)
		return
	var opened_here := level + 1 < _levels.size() and int(_levels[level]["selected"]) == index
	_select(level, index)
	if not _submenu_of(entry).is_empty():
		if not opened_here:
			_close_from(level + 1)
			_open_selected_submenu(level)
	elif level + 1 < _levels.size():
		_close_from(level + 1)


func _step(level: int, direction: int) -> void:
	var rows: Array = _levels[level]["rows"]
	if rows.is_empty():
		return
	var index := int(_levels[level]["selected"])
	for _attempt in rows.size():
		index = posmod(index + direction, rows.size()) if index >= 0 else (0 if direction > 0 else rows.size() - 1)
		var entry: Dictionary = rows[index]["entry"]
		if not bool(entry.get("disabled", false)):
			_select(level, index)
			return


func _select(level: int, index: int) -> void:
	var rows: Array = _levels[level]["rows"]
	_levels[level]["selected"] = index
	for i in rows.size():
		var button: Button = rows[i]["button"]
		button.theme_type_variation = &"MenuRowSelected" if i == index else &"MenuRow"


func _open_selected_submenu(level: int) -> void:
	var index := int(_levels[level]["selected"])
	if index < 0:
		return
	var rows: Array = _levels[level]["rows"]
	var entry: Dictionary = rows[index]["entry"]
	var submenu := _submenu_of(entry)
	if submenu.is_empty() or bool(entry.get("disabled", false)):
		return
	if level + 1 < _levels.size():
		return
	var panel: PanelContainer = _levels[level]["panel"]
	var from := Rect2(Vector2(panel.position.x, _row_top(level, index) - 2.0), Vector2(panel.size.x, ROW_HEIGHT))
	_open_level(level + 1, submenu, from, true)


## The top of row [param index] of [param level] (in this control's coordinates), summed from the heights of the rows
## and separators above it: the panel's container may not have placed its children yet when a submenu opens in the
## frame its menu opened (the keyboard, the gallery).
func _row_top(level: int, index: int) -> float:
	var panel: PanelContainer = _levels[level]["panel"]
	var box := panel.get_theme_stylebox(&"panel")
	var top := panel.position.y + (box.get_margin(SIDE_TOP) if box != null else 0.0)
	var target: Button = _levels[level]["rows"][index]["button"]
	var column := target.get_parent() as Container
	var separation := column.get_theme_constant(&"separation")
	for child: Node in column.get_children():
		if child == target:
			break
		top += (child as Control).get_combined_minimum_size().y + separation
	return top


func _close_from(level: int) -> void:
	while _levels.size() > level:
		var top: Dictionary = _levels.pop_back()
		var panel: PanelContainer = top["panel"]
		remove_child(panel)
		panel.queue_free()


static func _is(event: InputEvent, actions: Array[StringName], allow_echo: bool) -> bool:
	for action: StringName in actions:
		if InputMap.has_action(action) and event.is_action_pressed(action, allow_echo, true):
			return true
	return false
