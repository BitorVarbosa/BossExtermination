class_name MessagesWindow
extends DungeonWindow
## The Messages window (UI_DESIGN 4.14): every line of the run's MessageLog (up to 500) with a "- Turn N -" separator
## before each round, in the LEFT dock at full height; the page keys and the diagonal keys scroll by page, Up and Down
## by line, P or Esc closes it. Scene: scenes/ui/windows/messages_window.tscn.
##
## Lines are plain text from the core and the UI (escaped here), coloured by tone (UI_DESIGN 8.5 rule 7); a merged line
## shows " ×N". While the view is scrolled up, new lines and merges raise a NEW badge at the bottom right and the view
## stays where it is; a click on the badge returns to the end.
##
## Cost (log lines arrive at replay beats, during enemy movement): while the window is closed a change only marks the
## text stale, and opening it rebuilds once. While it is open the text is edited in place: a new line is appended, the
## model's oldest line past its 500-line cap is removed from the top, and a merge re-renders only the last few lines
## (a merge always hits one of the last MessageLog.MERGE_WINDOW lines). Every paragraph (a separator or a line) ends
## with its own newline, so the label always ends with an empty, zero-height paragraph and any real paragraph can be
## removed cleanly (RichTextLabel.remove_paragraph).

## The window's width.
const WIDTH := 280
## Pixels per scroll line.
const LINE_PIXELS := 15
## The footer while the window has the keyboard (the page keys are raw keys, Esc is reserved).
const FOOTER_KEYS := "PGUP/PGDN SCROLL · ESC CLOSE"
## The footer otherwise (with the default key of toggle_messages).
const FOOTER_MOUSE := "WHEEL SCROLLS · P CLOSES"

var _log: RichTextLabel
var _new_badge: HBoxContainer
var _model: MessageLog = null
## The model's entries shown, oldest first (the model's own dictionaries).
var _shown: Array[Dictionary] = []
## Whether a "- Turn N -" paragraph precedes each shown entry.
var _separated: Array[bool] = []
## The text lags the model (changes while the window was closed).
var _dirty: bool = false
var _rebuilds: int = 0


func _init() -> void:
	super()
	window_id = &"messages"
	title = "MESSAGES"
	key_hint = "P"
	dock = GameWindow.Dock.LEFT
	window_size = Vector2(WIDTH, 524)
	footer_keys = FOOTER_KEYS
	footer_mouse = FOOTER_MOUSE
	_log = RichTextLabel.new()
	_log.name = "Log"
	_log.bbcode_enabled = true
	_log.scroll_active = true
	_log.scroll_following = true
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log.focus_mode = Control.FOCUS_NONE
	_log.mouse_filter = Control.MOUSE_FILTER_STOP
	_log.selection_enabled = false
	content.add_child(_log)
	content.move_child(_log, 0)
	_new_badge = HBoxContainer.new()
	_new_badge.theme_type_variation = &"StackRow"
	_new_badge.mouse_filter = Control.MOUSE_FILTER_STOP
	_new_badge.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_new_badge.visible = false
	_new_badge.gui_input.connect(_on_badge_input)
	var badge := UiChip.new("New", &"BadgeNew")
	_new_badge.add_child(badge)
	var arrow := TextureRect.new()
	arrow.texture = UiGlyphs.texture(&"arrow_s")
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	arrow.custom_minimum_size = Vector2(10, 13)
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_new_badge.add_child(arrow)
	content.add_child(_new_badge)


func _ready() -> void:
	super()
	UiMotion.lock_scale(self)
	_log.get_v_scroll_bar().theme_type_variation = &"ListScrollBar"
	_log.get_v_scroll_bar().value_changed.connect(_on_scrolled)
	fit_canvas()
	refresh_key_texts()


func bind(context: WorldContext) -> void:
	super(context)
	if _model != null and _model.line_added.is_connected(_on_line_added):
		_model.line_added.disconnect(_on_line_added)
		_model.line_merged.disconnect(_on_line_merged)
		_model.cleared.disconnect(_on_cleared)
	_model = ctx.messages if ctx != null else null
	if _model != null:
		_model.line_added.connect(_on_line_added)
		_model.line_merged.connect(_on_line_merged)
		_model.cleared.connect(_on_cleared)
	rebuild()


## Proposed: Scrolls to the newest line.
func scroll_to_end() -> void:
	_log.scroll_to_line(maxi(0, _log.get_line_count() - 1))
	_log.scroll_following = true
	_new_badge.visible = false


## Addition: rebuilds the text from the MessageLog (every kept line with its turn separators) in one append.
func rebuild() -> void:
	_log.clear()
	_shown.clear()
	_separated.clear()
	_dirty = false
	_rebuilds += 1
	if _model == null:
		return
	var parts := PackedStringArray()
	for entry: Dictionary in _model.entries():
		parts.append(_take(entry))
	_log.append_text("".join(parts))


## Addition: how many times the whole text was rebuilt (tests: changes while open edit it in place).
func rebuild_count() -> int:
	return _rebuilds


## Addition: whether the text waits for a rebuild (changes arrived while the window was closed).
func is_stale() -> bool:
	return _dirty


## Addition: the shown text, plain (tests, screenshots).
func shown_text() -> String:
	return _log.get_parsed_text().trim_suffix("\n")


## Addition: whether the view is scrolled up from the newest line.
func is_scrolled_up() -> bool:
	var bar := _log.get_v_scroll_bar()
	return bar.value < bar.max_value - bar.page - 1.0


## Addition: whether the NEW badge shows.
func shows_new_badge() -> bool:
	return _new_badge.visible


## Addition: the height follows the canvas: H − 16 (3.8).
func fit_canvas() -> void:
	if not is_inside_tree():
		return
	window_size = Vector2(WIDTH, maxi(120, int(get_viewport_rect().size.y) - 16))
	var area := content_size()
	_log.position = Vector2.ZERO
	_log.size = Vector2(area.x, area.y - GameWindow.FOOTER_HEIGHT - 2)
	_new_badge.reset_size()
	_new_badge.position = Vector2(area.x - _new_badge.get_combined_minimum_size().x - 8, area.y - GameWindow.FOOTER_HEIGHT - 17)


## The text catches up with the model when it is stale (the window opened after changes made while it was closed).
func refresh() -> void:
	if _dirty:
		rebuild()


## Addition: the key cap and the mouse footer name the live key of toggle_messages (6.10).
func refresh_key_texts() -> void:
	var key := DungeonWindow.key_text(&"toggle_messages", "P")
	key_hint = key
	footer_mouse = "WHEEL SCROLLS · %s CLOSES" % key


func handle_input(event: InputEvent) -> bool:
	if DungeonWindow.is_key(event, KEY_PAGEUP):
		_scroll_by(-_page())
		return true
	if DungeonWindow.is_key(event, KEY_PAGEDOWN):
		_scroll_by(_page())
		return true
	var action := DungeonWindow.action_of(event)
	match action:
		&"move_n":
			_scroll_by(-LINE_PIXELS)
			return true
		&"move_s":
			_scroll_by(LINE_PIXELS)
			return true
		&"move_ne", &"move_nw":
			_scroll_by(-_page())
			return true
		&"move_se", &"move_sw":
			_scroll_by(_page())
			return true
	return false


func save_state() -> Dictionary:
	return {"scroll": _log.get_v_scroll_bar().value}


func restore_state(state: Dictionary) -> void:
	if state.has("scroll"):
		_log.get_v_scroll_bar().value = float(state["scroll"])


# --- Internals -----------------------------------------------------------------------------------------------------


# Records [param entry] as shown (after the current last one) and returns its BBCode: a "- Turn N -" paragraph when its
# round differs from the previous line's, then the line; each paragraph ends with its newline.
func _take(entry: Dictionary) -> String:
	var round_index := int(entry.get("round", 0))
	var separated := true
	if not _shown.is_empty():
		var last: Dictionary = _shown.back()
		separated = round_index != int(last.get("round", 0))
	_shown.append(entry)
	_separated.append(separated)
	var text := ""
	if separated:
		text = "[color=%s]- Turn %d -[/color]\n" % [UiPalette.hex(UiPalette.TEXT_DIM), round_index]
	return text + _line_bbcode(entry) + "\n"


func _line_bbcode(entry: Dictionary) -> String:
	var tone: StringName = StringName(str(entry.get("tone", &"combat")))
	var text := UiFormat.escape_bbcode(str(entry.get("text", "")))
	var count := int(entry.get("count", 1))
	var line := "[color=%s]%s[/color]" % [UiPalette.hex(UiPalette.tone(tone)), text]
	if count > 1:
		line += "[color=%s] %s[/color]" % [UiPalette.hex(UiPalette.TEXT_MUTED), UiFormat.times(count)]
	return line


# The paragraphs the shown entries from [param from] to the end take (their lines and separators).
func _paragraphs_from(from: int) -> int:
	var count := 0
	for i in range(from, _shown.size()):
		count += 2 if _separated[i] else 1
	return count


# Removes the oldest shown entry from the top. When the next entry is of the same round, the separator stays and
# becomes its own.
func _drop_front() -> void:
	if _shown.size() > 1 and _separated[0] and not _separated[1]:
		_log.remove_paragraph(1, true)
		_separated[1] = true
	else:
		for _i in (2 if _separated[0] else 1):
			_log.remove_paragraph(0, true)
	_shown.pop_front()
	_separated.pop_front()


# Brings the text in line with the model: drops what the model dropped (its oldest lines past MAX_LINES) and appends
# what it added. Anything else (a cleared or replaced model) rebuilds.
func _sync() -> void:
	var entries := _model.entries()
	var first := -1
	if not entries.is_empty():
		for i in _shown.size():
			if is_same(_shown[i], entries[0]):
				first = i
				break
	if first < 0 and not _shown.is_empty():
		rebuild()
		return
	var removed_above := 0.0
	if first > 0:
		var before := _log.get_content_height()
		for _i in first:
			_drop_front()
		removed_above = before - _log.get_content_height()
	if _shown.size() > entries.size() \
			or (not _shown.is_empty() and not is_same(_shown[_shown.size() - 1], entries[_shown.size() - 1])):
		rebuild()
		return
	var parts := PackedStringArray()
	for i in range(_shown.size(), entries.size()):
		parts.append(_take(entries[i]))
	if not parts.is_empty():
		_log.append_text("".join(parts))
	if removed_above > 0.0 and not _log.scroll_following:
		var bar := _log.get_v_scroll_bar()
		bar.value = maxf(bar.min_value, bar.value - removed_above)


# Re-renders the shown entries from [param index] to the end (a merge changed one of them).
func _rerender_from(index: int) -> void:
	var count := _paragraphs_from(index)
	var start := _log.get_paragraph_count() - 1 - count
	if start < 0:
		rebuild()
		return
	for _i in count:
		_log.remove_paragraph(start, true)
	var tail := _shown.slice(index)
	_shown.resize(index)
	_separated.resize(index)
	var parts := PackedStringArray()
	for entry: Dictionary in tail:
		parts.append(_take(entry))
	_log.append_text("".join(parts))


# Runs [param edit] keeping a scrolled-up view where it is (with the NEW badge), or following the end.
func _edit(edit: Callable) -> void:
	var was_up := is_scrolled_up()
	var bar := _log.get_v_scroll_bar()
	var value := bar.value
	edit.call()
	if was_up:
		_log.scroll_following = false
		# Lay the new lines out first, so the scroll bar's range includes them before the value is put back.
		_log.get_content_height()
		if bar.value > value:
			bar.value = value
		_new_badge.visible = true


func _on_line_added(_entry: Dictionary) -> void:
	if _model == null:
		return
	if not is_open():
		_dirty = true
		return
	_edit(_sync)


func _on_line_merged(entry: Dictionary) -> void:
	if _model == null:
		return
	if not is_open():
		_dirty = true
		return
	var index := -1
	for i in range(_shown.size() - 1, -1, -1):
		if is_same(_shown[i], entry):
			index = i
			break
	if index < 0:
		_edit(_sync)
		return
	_edit(_rerender_from.bind(index))


func _on_cleared() -> void:
	if not is_open():
		_dirty = true
		return
	rebuild()
	_new_badge.visible = false


func _on_badge_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		scroll_to_end()
		_new_badge.accept_event()


func _on_scrolled(_value: float) -> void:
	if not is_scrolled_up():
		_new_badge.visible = false
		_log.scroll_following = true
	else:
		_log.scroll_following = false


func _scroll_by(pixels: int) -> void:
	var bar := _log.get_v_scroll_bar()
	bar.value = clampf(bar.value + pixels, bar.min_value, bar.max_value)


func _page() -> int:
	return maxi(LINE_PIXELS, int(_log.size.y) - LINE_PIXELS)
