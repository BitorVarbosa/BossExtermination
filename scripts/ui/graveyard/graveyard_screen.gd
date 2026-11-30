class_name GraveyardScreen
extends MenuScreen
## The Graveyard (UI_DESIGN 27.3; DECISIONS GY8, GY9, GY19): the save's stones as a list, newest first, and the chosen
## stone drawn large as a tombstone with its epitaph (here lies, the greyed body, the name and title, the level and
## body, the dates, how it ended, where, the run). Nothing here changes the save. Scene:
## scenes/ui/graveyard/graveyard_screen.tscn; the main menu's footer opens it (Y) once a stone stands.
##
## Keys: Up/Down choose a stone (Godot focus on the rows), Home/End the newest and the oldest, Page Up/Page Down a page
## of rows, Esc back. Mouse: a click on a row chooses it, the wheel scrolls the list, Back.

## Addition (DECISIONS JU6; UI_DESIGN 32.2): the bell that tolls as a stone is chosen (shown first, or another one).
const TOLL_CUE := &"toll"
## The stone panel's width, regular and compact (UI_DESIGN 27.3).
const STONE_WIDE := 310
const STONE_NARROW := 260
## The gap between the list and the stone.
const COLUMN_GAP := 8
## The list's padding and the gap between rows.
const LIST_PADDING := 4
const ROW_GAP := 2
## The stone's padding: sides, top (under the arch) and bottom (UI_DESIGN 27.6).
const STONE_SIDE := 16
const STONE_TOP := 22
const STONE_BOTTOM := 10
## The rule between the dates and the end.
const RULE_WIDTH := 180

var _icon: TextureRect
var _title: Label
var _subtitle: Label
var _count: Label
var _list_panel: Panel
var _scroll: PixelScroll
var _list: VBoxContainer
var _rows: Array[StoneRow] = []
var _group := ButtonGroup.new()
var _stone_panel: Panel
# The epitaph's lines top to bottom, centred (the place line sits apart, at the stone's foot).
var _content: VBoxContainer
var _doll_box: CenterContainer
var _rule_box: CenterContainer
var _content_room: float = 0.0
var _here: Label
var _doll: DollView
var _name: Label
var _stone_title: Label
var _level: Label
var _dates: Label
var _rule: HSeparator
var _end: Label
var _where: Label
var _run: Label
var _place: Label
var _hints: Label
var _back: PixelButton
var _stones: Array[Dictionary] = []
var _selected: int = 0
var _from: StringName = &"home"


func _init() -> void:
	super()
	_build()


func _ready() -> void:
	SaveManager.profiles_changed.connect(_on_profiles_changed)


## [param data]'s "from" (a MainMenu.SCREEN_*) is where Esc returns. The newest stone is chosen.
func on_shown(data: Dictionary) -> void:
	_from = StringName(str(data.get("from", MainMenu.SCREEN_HOME)))
	_selected = 0
	refresh()
	super(data)
	if not _rows.is_empty():
		Audio.play(TOLL_CUE)


func default_focus() -> Control:
	return (_rows[_selected] as Control) if _selected < _rows.size() else (_back as Control)


func handle_cancel() -> bool:
	go_back()
	return true


# Home, End, Page Up and Page Down move the choice here, before Godot's focus navigation (Up/Down are the rows' own
# focus neighbours).
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or not is_visible_in_tree() or Overlay.has_modal() or _rows.is_empty():
		return
	var target := -1
	match key.keycode:
		KEY_HOME:
			target = 0
		KEY_END:
			target = _rows.size() - 1
		KEY_PAGEUP:
			target = maxi(0, _selected - _page_rows())
		KEY_PAGEDOWN:
			target = mini(_rows.size() - 1, _selected + _page_rows())
	if target >= 0:
		select(target)
		get_viewport().set_input_as_handled()


# --- Public API (UI_DESIGN 27.3; tests) ----------------------------------------------------------------------------


## Back to the screen the Graveyard opened from (the main menu).
func go_back() -> void:
	if main_menu != null:
		main_menu.show_screen(_from)


## Rebuilds the rows from the save's stones (newest first) and shows the chosen one.
func refresh() -> void:
	_stones = Graveyard.newest_first(SaveManager.graveyard())
	for row: StoneRow in _rows:
		_list.remove_child(row)
		row.queue_free()
	_rows.clear()
	for i: int in _stones.size():
		var row := StoneRow.new()
		row.button_group = _group
		row.set_stone(_stones[i])
		row.focus_entered.connect(_on_row_focused.bind(row))
		row.pressed.connect(_on_row_pressed.bind(row))
		_list.add_child(row)
		_rows.append(row)
	var chain: Array[Control] = []
	for row: StoneRow in _rows:
		chain.append(row)
		row.focus_next = row.get_path_to(_back)
		row.focus_neighbor_left = row.get_path_to(row)
		row.focus_neighbor_right = row.get_path_to(row)
	MenuScreen.chain_focus(chain)
	if not _rows.is_empty():
		_rows[0].focus_neighbor_top = _rows[0].get_path_to(_rows[0])
		_rows[_rows.size() - 1].focus_neighbor_bottom = _rows[_rows.size() - 1].get_path_to(_back)
		_back.focus_neighbor_top = _back.get_path_to(_rows[0])
	_count.text = GraveyardText.count_text(_stones.size())
	_selected = clampi(_selected, 0, maxi(0, _stones.size() - 1))
	_show_selected()
	layout()


## Chooses the stone at [param index] of the list (newest first), shows it and focuses its row.
func select(index: int) -> void:
	if _rows.is_empty():
		return
	_selected = clampi(index, 0, _rows.size() - 1)
	_show_selected()
	var row := _rows[_selected]
	if is_visible_in_tree() and not Overlay.has_modal() and not row.has_focus():
		row.grab_focus()
	keep_in_view(_scroll, row)


## The chosen row's index (0 = the newest).
func selected_index() -> int:
	return _selected


## The number of stones listed.
func row_count() -> int:
	return _rows.size()


## The texts of the row at [param index]: its full name as shown and its subline.
func row_texts(index: int) -> PackedStringArray:
	return _rows[index].texts() if index >= 0 and index < _rows.size() else PackedStringArray()


## The chosen stone's lines as shown, top to bottom (the hidden ones left out).
func epitaph_texts() -> PackedStringArray:
	var lines := PackedStringArray()
	for label: Label in [_here, _name, _stone_title, _level, _dates, _end, _where, _run]:
		if label.visible and not label.text.is_empty():
			lines.append(label.text)
	return lines


## The header's texts: the title, the subtitle (when shown) and the count.
func header_texts() -> PackedStringArray:
	var texts := PackedStringArray([_title.text])
	if _subtitle.visible:
		texts.append(_subtitle.text)
	texts.append(_count.text)
	return texts


## The rect of a part (tests): &"list", &"stone", &"back", &"title", &"hints".
func part_rect(part: StringName) -> Rect2:
	var node: Control = null
	match part:
		&"list":
			node = _list_panel
		&"stone":
			node = _stone_panel
		&"back":
			node = _back
		&"title":
			node = _title
		&"hints":
			node = _hints
	return Rect2(node.position, node.size) if node != null else Rect2()


## The stone's shown lines as rects in the stone panel's coordinates, top to bottom, with their texts (tests: they
## stay inside the panel): [code]{text, rect}[/code].
func stone_line_rects() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for label: Label in [_here, _name, _stone_title, _level, _dates, _end, _where, _run, _place]:
		if label.visible and not label.text.is_empty():
			var at := label.get_global_rect().position - _stone_panel.get_global_rect().position
			out.append({"text": label.text, "rect": Rect2(at, label.size)})
	return out


func layout() -> void:
	if _title == null or size.x <= 0.0:
		return
	var block := content_block()
	var bx := block.x
	var bw := block.y
	var compact := is_compact()
	var h := int(size.y)
	MenuScreen.place(_icon, Vector2(bx, row_y(24, 12)), Vector2(32, 32))
	MenuScreen.place(_title, Vector2(bx + 42, row_y(20, 8)), _title.get_combined_minimum_size())
	_subtitle.visible = not compact
	MenuScreen.place(_subtitle, Vector2(bx, row_y(60, 60)), Vector2(bw - 120, 15))
	var count_size := _count.get_combined_minimum_size()
	MenuScreen.place(_count, Vector2(bx + bw - count_size.x, row_y(34, 22)), count_size)
	var top := row_y(82, 52)
	var bottom := h - 30 - 4
	var stone_w := STONE_NARROW if compact else STONE_WIDE
	var list_w := bw - stone_w - COLUMN_GAP
	MenuScreen.place(_list_panel, Vector2(bx, top), Vector2(list_w, bottom - top))
	MenuScreen.place(_scroll, Vector2(LIST_PADDING, LIST_PADDING),
			Vector2(list_w - 2 * LIST_PADDING, bottom - top - 2 * LIST_PADDING))
	_list.custom_minimum_size = Vector2(list_w - 2 * LIST_PADDING - 8, 0)
	MenuScreen.place(_stone_panel, Vector2(bx + bw - stone_w, top), Vector2(stone_w, bottom - top))
	_layout_stone(stone_w, bottom - top, compact)
	MenuScreen.place(_hints, Vector2(bx, h - 24), _hints.get_combined_minimum_size())
	var back_size := _back.get_combined_minimum_size()
	MenuScreen.place(_back, Vector2(bx + bw - back_size.x, h - 29), back_size)


func bottom_row_top() -> float:
	var row: Array[Control] = [_hints, _back]
	return row_top(row)


## Addition (milestone 21 step 2; UI_DESIGN 33.3): the staged opening's frame: the icon, the title and the count.
func opening_frame() -> Array:
	return [_icon, _title, _subtitle, _count]


## Addition (UI_DESIGN 33.3): stage 2: the stones' list (its rows in view after it), then the epitaph stone dropping in
## from 6 px above (BOUNCE).
func opening_sections() -> Array:
	return [_list_panel, UiOpening.bounce(_stone_panel)]


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_icon = TextureRect.new()
	_icon.texture = load(GraveyardText.ICON_PATH) as Texture2D
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	add_child(_icon)
	_title = MenuScreen.make_label(GraveyardText.TITLE, &"TitleLabel")
	add_child(_title)
	_subtitle = MenuScreen.make_label(GraveyardText.SUBTITLE, &"MutedLabel")
	_subtitle.clip_text = true
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_subtitle)
	_count = MenuScreen.make_label("", &"MicroLabel")
	add_child(_count)
	_list_panel = Panel.new()
	_list_panel.theme_type_variation = &"CardPanel"
	_list_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_list_panel)
	_scroll = PixelScroll.new()
	_list_panel.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", ROW_GAP)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_list)
	_stone_panel = Panel.new()
	_stone_panel.theme_type_variation = &"TombstonePanel"
	_stone_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stone_panel)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override(&"separation", 2)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stone_panel.add_child(_content)
	_content.minimum_size_changed.connect(_fit_run)
	_here = _stone_label(&"MicroDimLabel")
	_here.uppercase = true
	_doll_box = CenterContainer.new()
	_doll_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(_doll_box)
	_doll = StoneRow.ghost_doll(2)
	_doll_box.add_child(_doll)
	_name = _stone_label(&"TitleLabel")
	_name.autowrap_mode = TextServer.AUTOWRAP_OFF
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_stone_title = _stone_label(&"AccentLabel")
	_level = _stone_label(&"BodyLabel")
	_dates = _stone_label(&"MutedLabel")
	_rule_box = CenterContainer.new()
	_rule_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(_rule_box)
	_rule = HSeparator.new()
	_rule.custom_minimum_size = Vector2(RULE_WIDTH, 0)
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rule_box.add_child(_rule)
	_end = _stone_label(&"DangerLabel")
	_where = _stone_label(&"BodyLabel")
	_run = _stone_label(&"MutedLabel")
	_place = _stone_label(&"MicroDimLabel", _stone_panel)
	_place.uppercase = true
	_hints = MenuScreen.make_label(GraveyardText.HINTS, &"MicroLabel")
	add_child(_hints)
	_back = MenuScreen.make_button("Back", &"ActionButton", "Esc")
	_back.name = "BackButton"
	_back.confirmed.connect(go_back)
	add_child(_back)


# A centred, wrapping line of the stone, added to the epitaph's column (or to [param parent]).
func _stone_label(variation: StringName, parent: Control = null) -> Label:
	var label := MenuScreen.make_label("", variation)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(parent if parent != null else _content).add_child(label)
	return label


# --- The chosen stone ----------------------------------------------------------------------------------------------


func _show_selected() -> void:
	for i: int in _rows.size():
		_rows[i].set_pressed_no_signal(i == _selected)
	var stone: Dictionary = _stones[_selected] if _selected < _stones.size() else {}
	var has := not stone.is_empty()
	_stone_panel.visible = has
	if not has:
		return
	var body_id := str(stone.get(Graveyard.KEY_BODY, ""))
	_here.text = GraveyardText.HERE_LIES
	_doll.set_doll(GraveyardText.body_texture(body_id), [] as Array[Texture2D])
	_name.text = str(stone.get(Graveyard.KEY_NAME, ""))
	_stone_title.text = str(stone.get(Graveyard.KEY_TITLE, ""))
	_level.text = GraveyardText.level_line(stone, GraveyardText.body_name(body_id))
	_dates.text = GraveyardText.dates_line(stone)
	_end.text = GraveyardText.end_line(stone)
	_where.text = GraveyardText.where_line(stone)
	_run.text = GraveyardText.run_line(stone)
	_place.text = GraveyardText.place_text(_selected, _stones.size())
	layout()


# Places the stone's content centred in its panel ([param width] × [param height]): the lines top to bottom, the
# place line at the foot; on a compact canvas the body is drawn ×1 and the run line hides when the lines overflow.
func _layout_stone(width: int, height: int, compact: bool) -> void:
	var inner := width - 2 * STONE_SIDE
	_doll.pixel_scale = 1 if compact else 2
	_name.theme_type_variation = &"HeadingLabel" if compact else &"TitleLabel"
	var place_size := _place.get_combined_minimum_size()
	var foot := height - STONE_BOTTOM - place_size.y
	MenuScreen.place(_place, Vector2(STONE_SIDE, foot), Vector2(inner, place_size.y))
	_stone_title.visible = not _stone_title.text.is_empty()
	_dates.visible = not _dates.text.is_empty()
	_run.visible = not _run.text.is_empty()
	for child: Node in _content.get_children():
		var label := child as Label
		if label != null:
			label.custom_minimum_size = Vector2(inner, 0)
	_content_room = foot - 2 - STONE_TOP
	MenuScreen.place(_content, Vector2(STONE_SIDE, STONE_TOP), Vector2(inner, _content_room))
	_fit_run()


# UI_DESIGN 27.3.2: on a short stone the run's line gives way first. Called after each layout and whenever the
# column's wrapped lines settle (its minimum size changes once the labels know their width).
func _fit_run() -> void:
	if _run == null:
		return
	if _run.visible and _content.get_combined_minimum_size().y > _content_room:
		_run.visible = false


func _page_rows() -> int:
	return maxi(1, floori(_scroll.size.y / float(StoneRow.ROW_HEIGHT + ROW_GAP)))


func _on_row_focused(row: StoneRow) -> void:
	var index := _rows.find(row)
	if index >= 0 and index != _selected:
		_selected = index
		_show_selected()
		Audio.play(TOLL_CUE)
	keep_in_view(_scroll, row)


func _on_row_pressed(row: StoneRow) -> void:
	var index := _rows.find(row)
	if index < 0:
		return
	if index != _selected:
		Audio.play(TOLL_CUE)
	_selected = index
	_show_selected()
	if not row.has_focus():
		row.grab_focus()


func _on_profiles_changed() -> void:
	if is_visible_in_tree():
		refresh()
