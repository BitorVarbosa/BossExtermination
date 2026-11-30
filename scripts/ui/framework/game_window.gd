class_name GameWindow
extends PanelContainer
## The base of every dungeon window (ARCHITECTURE §10.1; UI_DESIGN 3.8, 4.7, 6.1, 31.3): the WindowPanel frame (the
## 5-px carved frame of DECISIONS SK7) with a 16-px WindowTitleBar (title, key cap, optional counter, the 12×12 close
## button) or, with [member use_tabs], a 20-px WindowTabs bar whose close button sits at its right end, and the
## WindowBody (5-px margins, so the content keeps its place inside the thicker frame) holding [member content]: the
## area subclasses fill (window size minus 20 × 36, or 20 × 40 with tabs), whose bottom 11 px carry the key-hint footer.
## Children added to the window in a scene move into [member content].
##
## Behaviour:
## - Docking (UI_DESIGN 3.8): RIGHT (beside the sidebar) or LEFT, 8 px inside the bounds (the window's parent rect:
##   the map area in the dungeon). The window manager (M14) decides which dock shows which window (WindowDocks).
## - Dragging (4.7): the left button on the title bar, or the tab bar's empty area, moves the window by the motion's
##   relative offset in canvas units, kept entirely inside the bounds. A dragged window is undocked; its offset is
##   remembered per device and per canvas-size bucket (Settings.window_key(window_id, canvas)) and restored when it
##   opens again on that canvas. A double click on the bar docks it again and forgets the offset.
## - Raise: a left, right or middle press inside the window raises it (move_to_front) and emits
##   [signal focus_requested], which the InputRouter uses to give it the keyboard (6.1). Wheel ticks never do, and
##   neither do presses the Overlay takes first: a press while a modal is open (the scrim or the dialog takes it), while
##   the context menu is open (a menu row, or the dismissing press the menu catcher consumes) or during a drag.
## - Keyboard focus (4.7): [method set_keyboard_focused] shows the focused bar variations (the accent line) and
##   switches the footer from mouse hints to key hints.
## - Motion: open fades in over 0.06 s; close is instant. **Changed** (milestone 20 step 6; DECISIONS JU15;
##   ARCHITECTURE §39.7; UI_DESIGN 32.6): open fades in over 0.08 s while the drawing rises 4 px into place (QUAD
##   out); close hides the window at once (it takes no input, [signal closed] fires, the free rect changes) and its
##   picture fades out over 0.06 s while sinking 2 px (UiMotion.vanish). Both move the drawing only: the window's
##   position and rect are where they belong from the first frame. **Changed** (milestone 21 step 1; DECISIONS MJ6;
##   UI_DESIGN 33.2): the rise is a SNAP spring from 4 px (UiMotion.spring_in); Interface motion Off fades only.
##   **Changed** (milestone 21 step 2; DECISIONS MJ7; ARCHITECTURE §40.3; UI_DESIGN 33.3): a window whose
##   [method opening_sections] names its content opens in stages (UiOpening, the dungeon window's quicker cap: nothing
##   starts after 0.10 s, settled by 0.25 s): the frame as above, then those sections; one reopened within
##   [constant REOPEN_QUICK] s of its close opens with the frame only. Inspect and Messages keep the frame only.
## - Targeting (3.9, 7.10): [method suspend] hides an open window without closing it and [method resume] shows it
##   again as it was (with the 0.06 s fade after a cast's replay, at once after a cancel); a suspended window still
##   counts as open (the free rect does not change while aiming).
## - The title bar is exactly 16 px: its title row (title, key cap, counter) is an 11-px line, and the 13-px key cap
##   reaches 2 px below it, never past the bar's bottom rule.
## - Scenes that inherit or instance the window keep their unique names: children move into [member content] with
##   [method Node.reparent], which keeps their owner, so [code]%Name[/code] still finds them after [method _ready].
## Every control of the frame uses FOCUS_NONE: the router owns the keyboard in the dungeon (2.4).

## The window became visible.
signal opened
## The window was closed (the close button, Esc through the router, or close()).
signal closed
## A press landed inside the window (the router may give it the keyboard).
signal focus_requested
## The window was undocked by a drag ([param docked] false) or docked again (true).
signal docked_changed(docked: bool)

## Where a window docks.
enum Dock {
	## Not docked: placed at its remembered position, else centred.
	NONE,
	## The left side of the map area (Inspect, Messages).
	LEFT,
	## The right side of the map area, beside the sidebar (the Character window).
	RIGHT,
}

## The title bar's height.
const TITLE_HEIGHT := 16
## The tab bar's height.
const TABS_HEIGHT := 20
## The close button's side.
const CLOSE_SIZE := 12
## The footer's height (a micro line).
const FOOTER_HEIGHT := 11
## The height of the title bar's text row (a micro line; with the bar's content margins 6/1/4/4 the bar is 16 px).
const TITLE_LINE := 11
## Seconds of the open fade. **Changed** (milestone 20 step 6; UI_DESIGN 32.6): 0.06 → 0.08 (UiMotion.WINDOW_OPEN).
const OPEN_SECONDS := UiMotion.WINDOW_OPEN
## Addition (milestone 21 step 2; UI_DESIGN 33.3): a window opened again within this many seconds of its close opens
## with its frame only.
const REOPEN_QUICK := 1.5

# The Settings autoload's script, for its static window_key (a static call must name the type, not the instance).
const _SettingsScript := preload("res://scripts/game/settings.gd")

## The id positions are remembered under (Settings.window_key); "" = never remembered.
@export var window_id: StringName = &""
## The title (micro bold capitals).
@export var title: String = "":
	set(value):
		title = value
		if _title_label != null:
			_title_label.text = value
## The window's key, shown as a key cap after the title ("" = none).
@export var key_hint: String = "":
	set(value):
		key_hint = value
		if _key_cap != null:
			_key_cap.text = value
			_key_cap.visible = not value.is_empty()
## An optional counter after the key cap ("6/25").
@export var counter: String = "":
	set(value):
		counter = value
		if _counter_label != null:
			_counter_label.text = value
			_counter_label.visible = not value.is_empty()
## The dock the window uses until it is dragged.
@export var dock: Dock = Dock.RIGHT
## The window's size (UI_DESIGN 3.8: Character 396×412, Stash 484×412, Inspect 200×(H - 16), Messages 280×(H - 16)).
## A RIGHT-docked window keeps its right edge when it grows (the Stash tab grows to the left).
@export var window_size: Vector2 = Vector2(396, 412):
	set(value):
		window_size = value
		_apply_size()
## Whether a tab bar replaces the title bar (the Character window).
@export var use_tabs: bool = false:
	set(value):
		use_tabs = value
		_apply_bar()
## Whether the close button shows.
@export var closable: bool = true:
	set(value):
		closable = value
		if _close_button != null:
			_close_button.visible = value
## The footer while the window has the keyboard (key hints).
@export var footer_keys: String = "":
	set(value):
		footer_keys = value
		_apply_footer()
## The footer otherwise (mouse hints).
@export var footer_mouse: String = "":
	set(value):
		footer_mouse = value
		_apply_footer()

## The content area subclasses fill (children positioned in content coordinates).
var content: Control
## The tab bar (used when [member use_tabs]).
var tabs: TabBar
## Whether the window was dragged out of its dock.
var undocked: bool = false
## Whether the window has the keyboard.
var keyboard_focused: bool = false
## Addition (milestone 21 step 2): when the window last closed (UiMotion.now(); -INF: never), for the quick reopen.
var closed_at: float = -INF

var _column: VBoxContainer
var _bar_area: Control
var _title_bar: PanelContainer
var _title_label: Label
var _key_cap: KeyCap
var _counter_label: Label
var _close_button: Button
var _body: MarginContainer
var _footer: Label
var _dragging: bool = false
var _drag_moved: bool = false
var _suspended: bool = false
var _fade: Tween = null
var _bucket_size: Vector2i = Vector2i.ZERO


func _init() -> void:
	theme_type_variation = &"WindowPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_column = VBoxContainer.new()
	_column.theme_type_variation = &"StackColumn"
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_column, false, Node.INTERNAL_MODE_FRONT)
	_bar_area = Control.new()
	_bar_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(_bar_area)
	_title_bar = PanelContainer.new()
	_title_bar.theme_type_variation = &"WindowTitleBar"
	_title_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_title_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_bar.gui_input.connect(_on_bar_input)
	_bar_area.add_child(_title_bar)
	# The row sits in a plain Control one micro line tall, so the 13-px key cap overflows it by 2 px instead of raising
	# the PanelContainer's minimum height to 1 + 13 + 4 = 18 px (UI_DESIGN 4.7, 9.7: the bar is 16 px).
	var title_line := Control.new()
	title_line.custom_minimum_size = Vector2(0, TITLE_LINE)
	title_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_bar.add_child(title_line)
	var title_row := HBoxContainer.new()
	title_row.theme_type_variation = &"GapRow"
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_line.add_child(title_row)
	_title_label = Label.new()
	_title_label.theme_type_variation = &"WindowTitleLabel"
	_title_label.uppercase = true
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	title_row.add_child(_title_label)
	_key_cap = KeyCap.new()
	_key_cap.visible = false
	_key_cap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	title_row.add_child(_key_cap)
	_counter_label = Label.new()
	_counter_label.theme_type_variation = &"MicroLabel"
	_counter_label.visible = false
	_counter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	title_row.add_child(_counter_label)
	tabs = TabBar.new()
	tabs.theme_type_variation = &"WindowTabs"
	tabs.focus_mode = Control.FOCUS_NONE
	tabs.mouse_filter = Control.MOUSE_FILTER_STOP
	tabs.set_anchors_preset(Control.PRESET_FULL_RECT)
	tabs.clip_tabs = false
	tabs.visible = false
	tabs.gui_input.connect(_on_tabs_input)
	_bar_area.add_child(tabs)
	_close_button = Button.new()
	_close_button.theme_type_variation = &"WindowCloseButton"
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.custom_minimum_size = Vector2(CLOSE_SIZE, CLOSE_SIZE)
	_close_button.size = Vector2(CLOSE_SIZE, CLOSE_SIZE)
	_close_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_close_button.pressed.connect(close)
	_bar_area.add_child(_close_button)
	_body = MarginContainer.new()
	_body.theme_type_variation = &"WindowBody"
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_column.add_child(_body)
	content = Control.new()
	content.name = "Content"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.clip_contents = false
	_body.add_child(content)
	_footer = Label.new()
	_footer.theme_type_variation = &"MicroLabel"
	_footer.uppercase = true
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer.clip_text = true
	_footer.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	content.add_child(_footer)
	visible = false


func _ready() -> void:
	_adopt_children()
	_close_button.icon = get_theme_icon(&"icon", &"WindowCloseButton") \
			if has_theme_icon(&"icon", &"WindowCloseButton") else UiGlyphs.texture(&"cross")
	_title_label.text = title
	_key_cap.text = key_hint
	_key_cap.visible = not key_hint.is_empty()
	_counter_label.text = counter
	_counter_label.visible = not counter.is_empty()
	_close_button.visible = closable
	_apply_bar()
	_apply_size()
	_apply_footer()
	get_viewport().size_changed.connect(_on_bounds_changed)
	var parent := get_parent() as Control
	if parent != null:
		parent.resized.connect(_on_bounds_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_CHILD_ORDER_CHANGED and is_node_ready():
		_adopt_children.call_deferred()


## Moves children added to the window itself (in a scene or by code) into [member content], keeping the footer last.
## [method Node.reparent] keeps each child's owner (the window's scene root) and so its unique name; remove_child and
## add_child would clear the owner, and the window scene's [code]%Name[/code] lookups would fail.
func _adopt_children() -> void:
	if content == null:
		return
	var moved := false
	for child: Node in get_children():
		child.reparent(content, false)
		moved = true
	if moved or _footer.get_index() != content.get_child_count() - 1:
		content.move_child(_footer, -1)


## Shows the window (fading in over 0.08 s as it rises 4 px into place), places it (its remembered offset on this
## canvas, else its dock), raises it and emits [signal opened]. Opening an open window only raises it.
func open() -> void:
	if visible:
		move_to_front()
		return
	_suspended = false
	visible = true
	place()
	move_to_front()
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = UiMotion.fade_in(self, OPEN_SECONDS)
	# Milestone 21 step 1 (UI_DESIGN 33.2): the rise is SNAP from 4 px (4 2 0 −1 0, settled by 0.15 s); the fade stays.
	UiMotion.spring_in(self, Vector2(0, UiMotion.WINDOW_RISE))
	# Milestone 21 step 2 (UI_DESIGN 33.3): then its sections, unless it was closed a moment ago.
	if not is_quick_reopen():
		var sections := opening_sections()
		if not sections.is_empty():
			UiMotion.open_staged(self, [], sections, [], UiOpening.CAP_WINDOW, true)
	opened.emit()


## Addition (milestone 21 step 2; UI_DESIGN 33.3): the window's stage 2, in order (UiOpening's entries: its tab's
## sections, a grid's rows); empty (the default) opens with the frame only (Inspect, Messages).
func opening_sections() -> Array:
	return []


## Addition: whether an open now comes within [constant REOPEN_QUICK] s of the last close (the frame only then).
func is_quick_reopen() -> bool:
	return UiMotion.now() - closed_at < REOPEN_QUICK


## Addition: the window's staged opening while it runs, or null (tests, the captures).
func opening() -> UiOpening:
	return UiOpening.of(self)


## Hides the window at once and emits [signal closed] (also when it was suspended). Milestone 20 step 6: its picture
## then fades out over 0.06 s while sinking 2 px (UiMotion.vanish); the window already takes no input.
func close() -> void:
	if _suspended:
		_suspended = false
		closed.emit()
		return
	if not visible:
		return
	_dragging = false
	if _fade != null and _fade.is_valid():
		_fade.kill()
	# The picture of the window as it was last drawn fades out (UiMotion.vanish); the window itself is hidden now.
	var picture := UiMotion.ghost_of(self)
	visible = false
	modulate.a = 1.0
	# Milestone 21 step 2: a staged opening still running ends (the next open starts from rest).
	UiOpening.finish_of(self)
	closed_at = UiMotion.now()
	closed.emit()
	if not visible and is_inside_tree():
		UiMotion.vanish(self, Vector2(0, UiMotion.WINDOW_SINK), UiMotion.WINDOW_CLOSE, false, false, picture)
	elif picture != null:
		picture.free()


## Opens a closed window, closes an open (or suspended) one.
func toggle() -> void:
	if is_open():
		close()
	else:
		open()


## Whether the window is open (a suspended window counts as open).
func is_open() -> bool:
	return visible or _suspended


## Hides an open window without closing it (targeting hides every window, UI_DESIGN 3.9 and 7.10): no signal, no
## fade, and its position, dock state, tabs and content stay as they are for [method resume].
func suspend() -> void:
	if not visible or _suspended:
		return
	_suspended = true
	_dragging = false
	visible = false
	UiOpening.finish_of(self)


## Shows a suspended window again where it was (no signal); a canvas resized meanwhile places it again. With
## [param fade] it fades in over 0.06 s (UI_DESIGN 7.10: after the cast's replay ends); without, it is back at once
## (a cancelled aim).
func resume(fade: bool = false) -> void:
	if not _suspended:
		return
	_suspended = false
	visible = true
	_on_bounds_changed()
	if _fade != null and _fade.is_valid():
		_fade.kill()
	if fade:
		_fade = UiMotion.fade_in(self, OPEN_SECONDS)
	else:
		modulate.a = 1.0


## Whether the window is hidden by [method suspend].
func is_suspended() -> bool:
	return _suspended


## Shows or hides the keyboard-focus look (accent line, key hints in the footer).
func set_keyboard_focused(focused: bool) -> void:
	keyboard_focused = focused
	_title_bar.theme_type_variation = &"WindowTitleBarFocused" if focused else &"WindowTitleBar"
	_title_label.theme_type_variation = &"WindowTitleLabelFocused" if focused else &"WindowTitleLabel"
	tabs.theme_type_variation = &"WindowTabsFocused" if focused else &"WindowTabs"
	_apply_footer()


## Sets both footers at once.
func set_footer(keys_text: String, mouse_text: String) -> void:
	footer_keys = keys_text
	footer_mouse = mouse_text


## The footer as shown now.
func footer_text() -> String:
	return _footer.text


## Docks the window again (the double click on its bar) and forgets its remembered offset on this canvas.
func dock_again() -> void:
	var was_undocked := undocked
	undocked = false
	if not window_id.is_empty():
		Settings.set_value(StringName("%s/%s" % [Settings.WINDOWS_SECTION, _position_key()]), null)
	place()
	if was_undocked:
		docked_changed.emit(true)


## Puts the window at its remembered offset for this canvas size, else at its dock, inside the bounds.
func place() -> void:
	_bucket_size = canvas_size()
	var remembered := _remembered_position()
	if remembered.is_finite():
		undocked = true
		position = WindowDocks.clamp_position(remembered, window_size, bounds())
	else:
		undocked = false
		position = WindowDocks.clamp_position(WindowDocks.dock_position(dock, bounds(), window_size), window_size,
				bounds())


## Moves the window by [param offset] (a drag step), kept inside the bounds.
func move_by(offset: Vector2) -> void:
	position = WindowDocks.clamp_position(position + offset, window_size, bounds())


## The rect the window stays inside: its parent's rect (the map area in the dungeon), else the canvas.
func bounds() -> Rect2:
	var parent := get_parent() as Control
	if parent != null:
		return Rect2(Vector2.ZERO, parent.size)
	return get_viewport_rect() if is_inside_tree() else Rect2(Vector2.ZERO, window_size)


## The logical canvas size (the bucket of remembered positions).
func canvas_size() -> Vector2i:
	if not is_inside_tree():
		return Vector2i.ZERO
	var canvas := get_viewport_rect().size
	return Vector2i(int(canvas.x), int(canvas.y))


## The size of [member content] (window size minus the chrome).
func content_size() -> Vector2:
	var chrome := Vector2(20, 36 if not use_tabs else 40)
	return (window_size - chrome).max(Vector2.ZERO)


## Remembers the current position for this canvas size (after a drag).
func remember_position() -> void:
	if window_id.is_empty():
		return
	Settings.set_window_position(_position_key(), position)


func _position_key() -> StringName:
	return _SettingsScript.window_key(window_id, canvas_size())


func _remembered_position() -> Vector2:
	if window_id.is_empty() or not is_inside_tree():
		return Vector2(INF, INF)
	return Settings.window_position(_position_key(), Vector2(INF, INF))


func _input(event: InputEvent) -> void:
	if not visible or not is_inside_tree() or not (event is InputEventMouseButton):
		return
	var button := event as InputEventMouseButton
	if not button.pressed or not (button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]):
		return
	if _overlay_takes_presses():
		return
	if _canvas_rect().has_point(button.position) and _is_topmost_at(button.position):
		move_to_front()
		focus_requested.emit()


## Whether presses belong to the Overlay rather than to the windows: a modal is open (its scrim or its buttons take
## the press, UI_DESIGN 6.7 state 1), the context menu is open (a row, or the dismissing press its catcher consumes,
## 4.23 and state 2) or a drag is in progress (state 3). A window's _input runs before the GUI and before the
## Overlay's own _input, so it checks the Overlay's state while the menu is still open.
func _overlay_takes_presses() -> bool:
	if get_viewport().gui_is_dragging():
		return true
	var overlay := OverlayRef.get_overlay()
	return overlay != null and (overlay.has_modal() or overlay.is_context_menu_open())


func _canvas_rect() -> Rect2:
	var xform := get_global_transform_with_canvas()
	return Rect2(xform.origin, size * xform.get_scale())


## Whether no later visible sibling window covers [param point] (so only the window under the pointer raises).
func _is_topmost_at(point: Vector2) -> bool:
	var parent := get_parent()
	if parent == null:
		return true
	for i in range(parent.get_child_count() - 1, get_index(), -1):
		var other := parent.get_child(i) as GameWindow
		if other != null and other.visible and other._canvas_rect().has_point(point):
			return false
	return true


func _on_bar_input(event: InputEvent) -> void:
	_handle_drag(event)


func _on_tabs_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed and tabs.get_tab_idx_at_point(button.position) != -1:
			return
	_handle_drag(event)


func _handle_drag(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed and button.double_click:
			_dragging = false
			dock_again()
			return
		if button.pressed:
			_dragging = true
			_drag_moved = false
		elif _dragging:
			_dragging = false
			if _drag_moved:
				var was_docked := not undocked
				undocked = true
				remember_position()
				if was_docked:
					docked_changed.emit(false)
	elif event is InputEventMouseMotion and _dragging:
		var motion := event as InputEventMouseMotion
		if (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_dragging = false
			return
		var before := position
		move_by(motion.relative)
		if position != before:
			_drag_moved = true


## The canvas or the map area changed size: a new canvas bucket or a docked window is placed again (its dock moves
## with the area's edge), a dragged one is only kept inside.
func _on_bounds_changed() -> void:
	if not visible:
		return
	if canvas_size() != _bucket_size or not undocked:
		place()
	else:
		position = WindowDocks.clamp_position(position, window_size, bounds())


# The content's minimum goes down first: a container never takes a size below its children's minimum, so setting the
# frame's size while the content still asked for the old one kept a shrinking window at its old size (the Character
# window stayed 484 px wide after the Stash tab, over the sidebar).
func _apply_size() -> void:
	if _column == null:
		return
	var old_right := position.x + size.x
	content.custom_minimum_size = content_size()
	custom_minimum_size = window_size
	size = window_size
	if size != window_size:
		reset_size()
	if visible and dock == Dock.RIGHT and not undocked and old_right > 0.0:
		position.x = old_right - window_size.x
	_layout_footer()
	_layout_bar()


func _apply_bar() -> void:
	if _bar_area == null:
		return
	_bar_area.custom_minimum_size = Vector2(0, TABS_HEIGHT if use_tabs else TITLE_HEIGHT)
	_title_bar.visible = not use_tabs
	tabs.visible = use_tabs
	content.custom_minimum_size = content_size()
	_layout_bar()
	_layout_footer()


func _layout_bar() -> void:
	if _bar_area == null:
		return
	# The bar spans the frame's inside: the window minus WindowPanel's side margins (5 px each with Torchlit Stone).
	var frame := get_theme_stylebox(&"panel")
	var sides := frame.get_margin(SIDE_LEFT) + frame.get_margin(SIDE_RIGHT) if frame != null else 4.0
	var bar_width := window_size.x - sides
	var bar_height := TABS_HEIGHT if use_tabs else TITLE_HEIGHT
	_close_button.position = Vector2(bar_width - CLOSE_SIZE - 2.0, floorf((bar_height - CLOSE_SIZE) / 2.0))
	_close_button.size = Vector2(CLOSE_SIZE, CLOSE_SIZE)
	if use_tabs:
		tabs.offset_right = -(CLOSE_SIZE + 4.0)


func _layout_footer() -> void:
	if _footer == null:
		return
	var area := content_size()
	_footer.position = Vector2(0, area.y - FOOTER_HEIGHT)
	_footer.size = Vector2(area.x, FOOTER_HEIGHT)


func _apply_footer() -> void:
	if _footer == null:
		return
	var text := footer_keys if keyboard_focused and not footer_keys.is_empty() else footer_mouse
	if text.is_empty():
		text = footer_keys
	_footer.text = text
	_footer.visible = not text.is_empty()
