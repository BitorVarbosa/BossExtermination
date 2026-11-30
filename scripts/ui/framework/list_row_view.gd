class_name ListRowView
extends Button
## One row of a list (UI_DESIGN 4.11, 4.19, 9.7, 10.3): a 34-px ListRow (the verb prompts, the Skills tab, the
## random-dungeon list) or a 21-px ListRowCompact (settings rows), laid out from left to right as an optional letter
## KeyCap ("a", the verb prompt's choice key), an optional 32×32 icon, then two lines: the title with an optional
## inline KeyCap (the hotbar slot "1", or "-") and a right-aligned trailing text (a state such as READY or a hint), and
## an optional summary in the muted colour ("5 MP · cooldown 2 · range 6"). Compact rows have one line and no icon.
##
## The look comes from the theme: the variation's styles give normal, hover, selected ([member selected], the
## [code]pressed[/code] style: an accent_bg fill and a 2-px accent bar), disabled and focus. A refused row
## ([member refused]) is disabled, dimmed and says why on line 2 (G4: it cannot be chosen). Left clicks, double
## clicks and right clicks are reported, never acted on: the owner decides (the row knows no game rules). A row with a
## [member drag_kind] and an icon can be dragged like a slot (a Skills row onto the hotbar: SlotPayload, the
## Overlay's DragGhost, never Godot's own preview). In the dungeon rows use FOCUS_NONE (the window draws its own
## cursor through [member selected]); menu screens may give them FOCUS_ALL. The pointer shows the hand cursor over a
## row that can be chosen, the arrow over a refused one (UI_DESIGN 12.1).

## A left click (released over the row); [param shift_held] for "Shift+click".
signal clicked(shift_held: bool)
## A left double-click.
signal double_clicked
## A right click; [param at] is the pointer in canvas coordinates (where the context menu opens).
signal context_requested(at: Vector2)
## The pointer entered ([param inside] true) or left the row.
signal hovered(inside: bool)
## A drag started from this row.
signal drag_started(payload: SlotPayload)
## The drag that started here ended; [param successful] when a target accepted it. Emitted last, also after a cancel
## ([member SlotPayload.cancelled]; see [method SlotPayload.released_outside]).
signal drag_ended(payload: SlotPayload, successful: bool)
## The drag that started here was cancelled (Esc, a right click, a modal, targeting): emitted just before
## [signal drag_ended].
signal drag_cancelled(payload: SlotPayload)

## The height of a ListRow (two lines and a 32-px icon).
const ROW_HEIGHT := 34
## The height of a ListRowCompact (one line).
const COMPACT_HEIGHT := 21
## The icon side.
const ICON_SIZE := 32
## The icon's alpha on a refused row (dimmed like a blocked slot).
const REFUSED_ICON_ALPHA := 0.45

## The theme variation (ListRow, ListRowCompact, ListRowCapture); the height follows it.
@export var row_style: StringName = &"ListRow":
	set(value):
		row_style = value
		theme_type_variation = value
		custom_minimum_size.y = COMPACT_HEIGHT if value != &"ListRow" else ROW_HEIGHT
		_refresh()
## The leading key cap ("a"; "" = none).
@export var letter: String = "":
	set(value):
		letter = value
		_refresh()
## The title on line 1.
@export var title: String = "":
	set(value):
		title = value
		_refresh()
## Line 2 (muted; "" = a single line).
@export var summary: String = "":
	set(value):
		summary = value
		_refresh()
## The key cap after the title ("1", "-"; "" = none).
@export var key_text: String = "":
	set(value):
		key_text = value
		_refresh()
## The right-aligned text on line 1 ("READY", "1 TURN"; "" = none).
@export var trailing: String = "":
	set(value):
		trailing = value
		_refresh()
## The Label variation of [member trailing] (MicroBoldLabel by default; a tone such as SuccessLabel, WarningLabel).
@export var trailing_variation: StringName = &"MicroBoldLabel":
	set(value):
		trailing_variation = value
		_refresh()

## The icon (null = none; compact rows never show one).
var row_icon: Texture2D = null:
	set(value):
		row_icon = value
		_refresh()
## The row is the list's selection or keyboard cursor (the pressed look).
var selected: bool = false:
	set(value):
		selected = value
		set_pressed_no_signal(value)
## The row cannot be chosen: disabled, dimmed, and [member summary] says why.
var refused: bool = false:
	set(value):
		refused = value
		disabled = value
		_refresh()

## The payload kind of drags from this row ([code]&""[/code] = not draggable; SlotPayload.KIND_SKILL for skills).
var drag_kind: StringName = &""
## SlotPayload.index of a drag (the row's index in its list).
var drag_index: int = -1
## SlotPayload.uid of a drag (an item stack's uid; 0 for skills).
var drag_uid: int = 0
## SlotPayload.def of a drag (the SkillDef or ItemDef shown).
var drag_def: Resource = null
## [code]func() -> TooltipContent[/code]: the row's tooltip (shown on hover through the Overlay).
var tooltip_provider: Callable = Callable()

var _line: HBoxContainer
var _letter_cap: KeyCap
var _picture: TextureRect
var _title_label: Label
var _key_cap: KeyCap
var _trailing_label: Label
var _summary_label: Label
var _drag_payload: SlotPayload = null


func _init() -> void:
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button_mask = MOUSE_BUTTON_MASK_LEFT
	theme_type_variation = row_style
	custom_minimum_size = Vector2(0, ROW_HEIGHT)
	toggled.connect(_on_toggled)
	pressed.connect(_on_pressed)
	_line = HBoxContainer.new()
	_line.theme_type_variation = &"GapRow"
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_line, false, Node.INTERNAL_MODE_FRONT)
	_letter_cap = KeyCap.new()
	_letter_cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# As wide as the widest letter's cap, so the icon and text columns line up across rows whatever the letter (an "I"
	# row sat 3 px left of the others: wave-4 integration).
	_letter_cap.uniform_keys = KeyCap.KEYS_ALPHANUMERIC
	_line.add_child(_letter_cap)
	_picture = TextureRect.new()
	_picture.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.add_child(_picture)
	var lines := VBoxContainer.new()
	lines.theme_type_variation = &"StackColumn"
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_line.add_child(lines)
	var first := HBoxContainer.new()
	first.theme_type_variation = &"GapRow"
	first.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(first)
	_title_label = _text_label(&"BodyLabel")
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	first.add_child(_title_label)
	_key_cap = KeyCap.new()
	_key_cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	first.add_child(_key_cap)
	_trailing_label = _text_label(trailing_variation)
	# Never clipped: its full width is reserved, and the title gives way (ellipsis) instead.
	_trailing_label.clip_text = false
	_trailing_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_trailing_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_trailing_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	first.add_child(_trailing_label)
	_summary_label = _text_label(&"MutedLabel")
	lines.add_child(_summary_label)
	_refresh()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_THEME_CHANGED, NOTIFICATION_READY:
			_apply_margins()
		NOTIFICATION_MOUSE_ENTER:
			hovered.emit(true)
			if not get_viewport().gui_is_dragging():
				show_tooltip()
		NOTIFICATION_MOUSE_EXIT:
			hovered.emit(false)
			_hide_tooltip()
		NOTIFICATION_VISIBILITY_CHANGED:
			if not is_visible_in_tree():
				_hide_tooltip()
		NOTIFICATION_DRAG_END:
			_on_drag_end()


## The title label (tests, owners that need its font).
func title_label() -> Label:
	return _title_label


## The summary label.
func summary_label() -> Label:
	return _summary_label


## The trailing label.
func trailing_label() -> Label:
	return _trailing_label


## The leading letter cap (tests: its width is the same for every letter).
func letter_cap() -> KeyCap:
	return _letter_cap


## Shows this row's tooltip at once (the keyboard cursor moved here), or after the delay.
func show_tooltip(immediate: bool = false) -> void:
	var overlay := OverlayRef.get_overlay()
	if overlay == null or not tooltip_provider.is_valid():
		return
	var content: Variant = tooltip_provider.call()
	if content is TooltipContent:
		overlay.show_tooltip(self, content, immediate)


## Rebuilds this row's tooltip when it is shown or waits for its delay (the row's model changed, a round passed);
## otherwise the provider is not called. A provider with nothing left to say hides the tooltip. The same as
## SlotView.refresh_tooltip.
func refresh_tooltip() -> void:
	var overlay := OverlayRef.get_overlay()
	if overlay == null or not tooltip_provider.is_valid() or not overlay.is_tooltip_owner(self):
		return
	var content: Variant = tooltip_provider.call()
	if content is TooltipContent:
		overlay.refresh_tooltip(self, content)
	else:
		overlay.hide_tooltip(self)


## Whether a drag from this row is in progress.
func is_drag_source() -> bool:
	return _drag_payload != null


func _get_drag_data(_at_position: Vector2) -> Variant:
	if drag_kind == &"" or row_icon == null or disabled:
		return null
	var overlay := OverlayRef.get_overlay()
	if overlay != null and not overlay.drags_allowed():
		return null
	var payload := SlotPayload.new(drag_kind, drag_index, drag_uid, drag_def)
	payload.source = self
	payload.texture = row_icon
	payload.split = Input.is_key_pressed(KEY_SHIFT)
	if is_inside_tree() and get_viewport().gui_is_dragging():
		# Godot's preview can draw under CanvasLayers: an empty one, and the Overlay's ghost (UI_DESIGN 2.4).
		set_drag_preview(Control.new())
	if overlay != null:
		overlay.hide_tooltip(self)
		overlay.begin_drag_ghost(row_icon)
	_drag_payload = payload
	# UI_DESIGN 8.6: the drag cue, as SlotView.
	Audio.play(&"ui_drag")
	drag_started.emit(payload)
	return payload


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var button := event as InputEventMouseButton
	if not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_RIGHT:
		context_requested.emit(get_global_transform_with_canvas() * button.position)
		accept_event()
	elif button.button_index == MOUSE_BUTTON_LEFT and button.double_click and not disabled:
		double_clicked.emit()


func _on_pressed() -> void:
	clicked.emit(Input.is_key_pressed(KEY_SHIFT))


## A click must not change the selection by itself (the owner sets [member selected]): undo the toggle.
func _on_toggled(_on: bool) -> void:
	set_pressed_no_signal(selected)


func _on_drag_end() -> void:
	if _drag_payload == null:
		return
	var payload := _drag_payload
	_drag_payload = null
	var overlay := OverlayRef.get_overlay()
	if overlay != null:
		overlay.end_drag_ghost()
		if overlay.drag_was_cancelled():
			payload.cancelled = true
	if payload.cancelled:
		drag_cancelled.emit(payload)
	drag_ended.emit(payload, is_drag_successful() and not payload.cancelled)


func _hide_tooltip() -> void:
	var overlay := OverlayRef.get_overlay()
	if overlay != null:
		overlay.hide_tooltip(self)


func _text_label(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label


func _refresh() -> void:
	if _line == null:
		return
	var compact := row_style != &"ListRow"
	mouse_default_cursor_shape = Control.CURSOR_ARROW if refused else Control.CURSOR_POINTING_HAND
	_letter_cap.text = letter
	_letter_cap.visible = not letter.is_empty()
	_letter_cap.theme_type_variation = &"KeyCapDim" if refused else &"KeyCap"
	_picture.texture = row_icon
	_picture.visible = row_icon != null and not compact
	_picture.self_modulate.a = REFUSED_ICON_ALPHA if refused else 1.0
	_title_label.text = title
	_title_label.theme_type_variation = &"DimLabel" if refused else &"BodyLabel"
	_key_cap.text = key_text
	_key_cap.visible = not key_text.is_empty()
	_key_cap.theme_type_variation = &"KeyCapDim" if refused else &"KeyCap"
	_trailing_label.text = trailing
	_trailing_label.visible = not trailing.is_empty()
	_trailing_label.theme_type_variation = &"MicroDimLabel" if refused else trailing_variation
	_summary_label.text = summary
	_summary_label.visible = not summary.is_empty() and not compact
	_summary_label.theme_type_variation = &"DimLabel" if refused else &"MutedLabel"


## Lays the content inside the variation's content margins (the 2-px selection bar stays clear).
func _apply_margins() -> void:
	var box := get_theme_stylebox(&"normal")
	var margins := Vector4(4, 0, 4, 0)
	if box != null:
		margins = Vector4(box.get_margin(SIDE_LEFT), box.get_margin(SIDE_TOP), box.get_margin(SIDE_RIGHT),
				box.get_margin(SIDE_BOTTOM))
	_line.offset_left = margins.x
	_line.offset_top = margins.y
	_line.offset_right = -margins.z
	_line.offset_bottom = -margins.w
