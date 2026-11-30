class_name SidebarLog
extends Control
## The sidebar message log S17 (UI_DESIGN 4.14, 8.5): the MessageLog's lines in a RichTextLabel (escaped, coloured by
## tone, the latest round at full opacity and older ones at 65 %), appearing at the beat they describe; the wheel
## scrolls back, a NEW badge returns to the end and the "+" button opens the Messages window. It never fades.
##
## Layout: an InsetPanel well filling this control (content 4/3/4/3) and, inside it, a clipping window a whole number of
## 15-px lines tall, aligned to the bottom, so the newest line sits on the bottom edge and no line is ever cut in half;
## the LogPanel RichTextLabel inside it is as tall as its text (no scrollbar takes width from it). The view follows the
## end; the wheel scrolls back three lines at a time, and while scrolled back a BadgeNew "NEW" shows at the bottom-right
## (a click returns to the end) and new lines do not move the text. The 13×13 "+" IconButtonSmall sits at the top-right
## corner in a column of its own: the text wraps at 205 px ([constant PLUS_RESERVE] less than the well's 216), because
## the whole-line window leaves 0-14 px above the first line depending on the height, so a full-width first line would
## run under the "+" in most layouts. The sidebar sets this control's rect (S17: from Yl to H - 42) and hides it when it
## is shorter than 21 px. The view keeps the last [constant SHOWN_LINES] lines; the Messages window shows every line.
## It lays itself out when it is ready and when its theme changes, not only when it is resized: hud.tscn gives it the
## rect of a 540-px canvas with no hostile in view, set before it enters the tree (no NOTIFICATION_RESIZED there), so a
## run starting with no hostile in view would never resize it and the well, the window and the "+" stayed unplaced.
##
## Cost (lines arrive at replay beats): the text is edited in place, as the Messages window does. A new line is
## appended and, past [constant SHOWN_LINES], the oldest paragraph is removed from the top; a new round re-renders only
## the lines that turn to 65 % (the previous round's, at the end); a merge re-renders the tail from the merged line
## (always one of the last MessageLog.MERGE_WINDOW). Every paragraph ends with its own newline, so the label ends with
## an empty, zero-height paragraph and any line can be removed cleanly; only a bind or a cleared log rebuilds it all.

## Proposed: The "+" button was pressed (the HUD toggles the Messages window).
signal messages_requested

## Proposed addition: The lines the sidebar renders (the newest; the Messages window has every line).
const SHOWN_LINES := 150
## Proposed addition: The alpha of the lines of older rounds.
const OLDER_ALPHA := 0.65
## Proposed addition: The side of the "+" button.
const PLUS_SIZE := 13
## Proposed addition: The height of one log line (the body font's line box).
const LINE_HEIGHT := 15
## Proposed addition: Lines scrolled per wheel tick.
const WHEEL_LINES := 3
## Proposed addition: The width the text column leaves at its right for the "+" button (the 13-px button minus the
## well's 4-px right margin, plus a 2-px gap): the text wraps at 216 - 11 = 205 px.
const PLUS_RESERVE := 11

var _messages: MessageLog = null
var _well: Panel
var _clip: Control
var _text: RichTextLabel
var _plus: Button
var _new_badge: UiChip
var _rendered_round: int = -1
# The model's entries shown, oldest first (its own dictionaries), and whether each was drawn at full opacity.
var _shown: Array[Dictionary] = []
var _full: Array[bool] = []
var _renders: int = 0
var _offset: int = 0
var _content_height: int = 0
var _frame: Rect2 = Rect2()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	_well = Panel.new()
	_well.theme_type_variation = &"InsetPanel"
	_well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_well)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_STOP
	_clip.focus_mode = Control.FOCUS_NONE
	_clip.gui_input.connect(_on_clip_input)
	add_child(_clip)
	_text = RichTextLabel.new()
	_text.theme_type_variation = &"LogPanel"
	_text.bbcode_enabled = true
	_text.scroll_active = false
	_text.fit_content = true
	_text.selection_enabled = false
	_text.focus_mode = Control.FOCUS_NONE
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clip.add_child(_text)
	_plus = PixelButton.glyph_button(&"plus", &"IconButtonSmall", PLUS_SIZE)
	_plus.pressed.connect(_on_plus_pressed)
	add_child(_plus)
	_new_badge = UiChip.new("NEW", &"BadgeNew")
	_new_badge.mouse_filter = Control.MOUSE_FILTER_STOP
	_new_badge.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_new_badge.visible = false
	_new_badge.gui_input.connect(_on_badge_input)
	add_child(_new_badge)
	HudHover.attach(_plus, _plus_tip)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_READY or what == NOTIFICATION_THEME_CHANGED:
		_layout()


## Proposed: Shows [param messages] and follows its signals.
func bind(messages: MessageLog) -> void:
	if _messages != null:
		if _messages.line_added.is_connected(_on_line_added):
			_messages.line_added.disconnect(_on_line_added)
		if _messages.line_merged.is_connected(_on_line_merged):
			_messages.line_merged.disconnect(_on_line_merged)
		if _messages.cleared.is_connected(_rebuild):
			_messages.cleared.disconnect(_rebuild)
	_messages = messages
	if _messages != null:
		_messages.line_added.connect(_on_line_added)
		_messages.line_merged.connect(_on_line_merged)
		_messages.cleared.connect(_rebuild)
	_offset = 0
	_rebuild()


## Proposed: Returns to the latest line.
func scroll_to_end() -> void:
	_offset = 0
	_place_text()


## Proposed: Whether the player scrolled back (the NEW badge shows).
func is_scrolled_up() -> bool:
	return _offset > 0


## Proposed addition: Scrolls back (positive) or forward (negative) by [param lines] lines, within the text.
func scroll_lines(lines: int) -> void:
	_offset = clampi(_offset + lines * LINE_HEIGHT, 0, _max_offset())
	_place_text()


## Proposed addition: The sidebar's canvas rect, the frame of the "+" button's tooltip (set by the sidebar).
func set_tooltip_frame(frame: Rect2) -> void:
	_frame = frame


## Proposed addition: The text shown, without its BBCode (tests).
func rendered_text() -> String:
	return _text.get_parsed_text().trim_suffix("\n")


## Proposed addition: The number of entries rendered (a wrapped entry counts once).
func rendered_lines() -> int:
	return _shown.size()


## Addition: how many entries were turned into BBCode since this control was made (tests: a new line, a new round or
## a merge re-renders only the lines it changes, never the 150 shown).
func render_count() -> int:
	return _renders


## Addition: how many of the shown lines are drawn at the older rounds' 65 % (tests).
func dimmed_lines() -> int:
	return _full.count(false)


## Proposed addition: The number of whole 15-px lines the window shows (13 at 540, 7 at 450 without hostiles).
func visible_lines() -> int:
	return floori(_clip.size.y / LINE_HEIGHT)


## Proposed addition: The RichTextLabel (captures, tests).
func text_view() -> RichTextLabel:
	return _text


## Proposed addition: The clipping window of whole lines, in this control's coordinates (tests).
func text_window() -> Rect2:
	return Rect2(_clip.position, _clip.size)


## Proposed addition: The "+" button (tests).
func plus_button() -> Button:
	return _plus


## Proposed addition: The BBCode of one entry: its tone colour (65 % for an older round), escaped text and " ×N".
static func entry_bbcode(entry: Dictionary, latest_round: int) -> String:
	var tint := MessageLog.tone_color(entry.get("tone", &"info"))
	if int(entry.get("last_round", entry.get("round", 0))) < latest_round:
		tint.a *= OLDER_ALPHA
	return "[color=%s]%s[/color]" % [UiPalette.hex(tint), UiFormat.escape_bbcode(MessageLog.display_text(entry))]


func _rebuild() -> void:
	_text.clear()
	_shown.clear()
	_full.clear()
	_rendered_round = -1
	if _messages != null:
		var all := _messages.entries()
		var latest := _messages.latest_round()
		_text.append_text(_take(all.slice(maxi(0, all.size() - SHOWN_LINES)), latest))
		_rendered_round = latest
	_place_text()


# Records [param entries] as shown after the last one and returns their BBCode, each paragraph with its newline.
func _take(entries: Array[Dictionary], latest: int) -> String:
	var parts := PackedStringArray()
	for entry: Dictionary in entries:
		_shown.append(entry)
		_full.append(_is_full(entry, latest))
		parts.append(entry_bbcode(entry, latest) + "\n")
	_renders += entries.size()
	return "".join(parts)


# Whether [param entry] is drawn at full opacity: its latest merge is of the newest round (entry_bbcode's rule).
static func _is_full(entry: Dictionary, latest: int) -> bool:
	return int(entry.get("last_round", entry.get("round", 0))) >= latest


# The first shown line whose opacity [param latest] changes, or -1: only lines drawn at full opacity can dim, and only
# when the newest round moved on (a merge that brightens a line is re-rendered from its own index).
func _first_dimmed(latest: int) -> int:
	if latest == _rendered_round:
		return -1
	for i in _shown.size():
		if _full[i] and not _is_full(_shown[i], latest):
			return i
	return -1


# Re-renders the shown lines from [param index] to the end at [param latest] (their paragraphs are removed and appended
# again), then appends [param added]; past SHOWN_LINES the oldest paragraphs leave the top. Keeps a scrolled-back view on
# the lines it shows.
func _edit(index: int, latest: int, added: Array[Dictionary]) -> void:
	if index >= 0:
		var count := _shown.size() - index
		# The label ends with the empty paragraph after the last newline.
		var start := _text.get_paragraph_count() - 1 - count
		if start < 0 or start != index:
			_rebuild()
			return
		for _i in count:
			_text.remove_paragraph(start)
		var tail := _shown.slice(index)
		_shown.resize(index)
		_full.resize(index)
		tail.append_array(added)
		added = tail
	if not added.is_empty():
		_text.append_text(_take(added, latest))
	_rendered_round = latest
	var removed_above := 0.0
	if _shown.size() > SHOWN_LINES:
		var before := _text.get_content_height()
		while _shown.size() > SHOWN_LINES:
			_text.remove_paragraph(0)
			_shown.pop_front()
			_full.pop_front()
		removed_above = before - _text.get_content_height()
	_place_text(removed_above)


func _on_line_added(entry: Dictionary) -> void:
	if _messages == null:
		return
	var latest := _messages.latest_round()
	var added: Array[Dictionary] = [entry]
	_edit(_first_dimmed(latest), latest, added)


func _on_line_merged(entry: Dictionary) -> void:
	if _messages == null:
		return
	var latest := _messages.latest_round()
	var index := -1
	for i in range(_shown.size() - 1, -1, -1):
		if is_same(_shown[i], entry):
			index = i
			break
	if index < 0:
		_rebuild()
		return
	var dimmed := _first_dimmed(latest)
	var none: Array[Dictionary] = []
	_edit(index if dimmed < 0 else mini(index, dimmed), latest, none)


func _layout() -> void:
	_well.position = Vector2.ZERO
	_well.size = size
	var box := _well.get_theme_stylebox(&"panel")
	var left := box.get_margin(SIDE_LEFT) if box != null else 4.0
	var top := box.get_margin(SIDE_TOP) if box != null else 3.0
	var inner := size - (box.get_minimum_size() if box != null else Vector2(8, 6))
	var lines := maxi(floori(inner.y / LINE_HEIGHT), 0)
	var window := Vector2(maxf(inner.x - PLUS_RESERVE, 0.0), lines * LINE_HEIGHT)
	_clip.position = Vector2(left, top + inner.y - window.y).floor()
	_clip.size = window
	_text.size = Vector2(window.x, _text.size.y)
	_plus.position = Vector2(size.x - PLUS_SIZE, 0)
	_plus.size = Vector2(PLUS_SIZE, PLUS_SIZE)
	var badge_size := _new_badge.get_combined_minimum_size()
	_new_badge.size = badge_size
	_new_badge.position = Vector2(size.x - badge_size.x - 3, size.y - badge_size.y - 3).floor()
	_place_text()


# Puts the text so its last line sits on the window's bottom edge, moved down by the scroll-back offset; a text shorter
# than the window starts at its top. While scrolled back, the height that grew below the view (new lines, a merged line
# that wraps again) raises the offset, so the lines read stay in place; [param removed_above] is the height of the
# oldest lines just removed from the top, which moves nothing on screen.
func _place_text(removed_above: float = 0.0) -> void:
	var before := _content_height
	_text.size = Vector2(_clip.size.x, _text.size.y)
	_content_height = ceili(_text.get_content_height())
	var grown := _content_height + roundi(removed_above) - before
	if _offset > 0 and grown > 0:
		_offset += grown
	_offset = clampi(_offset, 0, _max_offset())
	_text.size = Vector2(_clip.size.x, maxf(_content_height, 1.0))
	var y := mini(0, int(_clip.size.y) - _content_height + _offset)
	_text.position = Vector2(0, y)
	_new_badge.visible = _offset > 0


func _max_offset() -> int:
	return maxi(0, _content_height - int(_clip.size.y))


func _on_clip_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_WHEEL_UP:
		scroll_lines(WHEEL_LINES)
		_clip.accept_event()
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		scroll_lines(-WHEEL_LINES)
		_clip.accept_event()


func _on_badge_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_new_badge.accept_event()
		scroll_to_end()


func _on_plus_pressed() -> void:
	messages_requested.emit()


func _plus_tip() -> TooltipContent:
	var key := UiFormat.action_text(&"toggle_messages")
	return TooltipContent.new().titled("Messages (%s)" % (key if not key.is_empty() else "P")) \
			.placed(TooltipContent.Placement.SIDEBAR, _frame)
