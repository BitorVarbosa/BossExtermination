class_name WorldMapWindow
extends PanelContainer
## The World Map (GDD §14.2-14.5, §15.4; mockup screen 8; DD's map overlay rebuilt): an exclusive window over the map
## area only (the sidebar stays readable), inset 8 px, titled "WORLD MAP · M" with the zoom step; the map viewport
## (WorldMapView) on the left, the 148-px legend column on the right (the HUNT block, the six categories with their
## counts, keys and toggles, the zoom row), the key hints at the bottom. Opening is free and skips the replay first;
## it opens on the hero at the last zoom step used this run; the map unrolls from the hero's cell (DD's Bayer wipe,
## 0.25 s; Calm and Off: none). Markers tooltips, the path preview, travel by click or Enter (a marker's arrival act;
## Shift: travel only), pan by drag, zoom by wheel, the jump keys H Q T F C R (Shift: toggle a category), Tab through
## markers, Space back to the hero. Recall mode (the Scroll of Recall): "RECALL · CHOOSE A DESTINATION", only the camp
## and the discovered unscorched fountains are selectable; Enter or a click reads the scroll (1 turn); Esc cancels
## free.
##
## It sits on the Overlay's modal stack (all input, as GDD §15.1 asks of exclusive windows) and lifts the tooltip layer
## over it while open, so its markers keep their tooltips. An information panel (review change 3): it rises with the
## windows' offset-and-fade, never scales.

## Enter or a click chose to travel to [param cell] (the map closes first; the window manager starts the travel).
signal travel_chosen(cell: Vector2i)
## The map closed.
signal closed

## The legend column's width (DD LEGEND_WIDTH).
const LEGEND_WIDTH := 148
## The inset from the map area's edges.
const INSET := 8
## The drag distance that turns a press into a pan.
const DRAG_PIXELS := 4.0
## The unroll's length (DD's map overlay).
const UNROLL_SECONDS := 0.25
## The legend: [category, name, jump key, icon].
const LEGEND := [
	[Enums.MapCategory.HUNT, "The Hunt", KEY_H, &"rumored"],
	[Enums.MapCategory.QUESTS, "Quests", KEY_Q, &"quest_offered"],
	[Enums.MapCategory.TRADERS, "Traders", KEY_T, &"trader"],
	[Enums.MapCategory.FOUNTAINS, "Fountains", KEY_F, &"fountain_ready"],
	[Enums.MapCategory.CHESTS, "Chests & loot", KEY_C, &"chest"],
	[Enums.MapCategory.REGIONS, "Regions", KEY_R, &""],
]
## The footer's key hints.
const FOOTER := "ARROWS MOVE · + − ZOOM · TAB NEXT · H Q T F C R JUMP · SHIFT+KEY FILTER · ENTER TRAVEL · M CLOSE"
## Recall mode's footer.
const RECALL_FOOTER := "ARROWS OR TAB CHOOSE · ENTER RECALL (1 TURN) · ESC CANCEL (FREE)"

## The zoom step used last this run (the map reopens at it).
static var last_zoom: int = WorldMapView.Zoom.ISLAND
## The legend's choice for the run.
static var shown_categories: Dictionary = {}
## BE phase D4 (GDD §14.2 "Markers added since the map was last open ping once"): the marker ids the map showed when
## it was last open, and the run they belong to (the instance id of its session; another run starts afresh, without
## pings on its first opening).
static var seen_markers: Dictionary[int, bool] = {}
static var seen_run: int = 0

var _ctx: WorldContext = null
var _view: WorldMapView
var _title: Label
var _zoom_label: Label
var _hunt: HuntBlock
var _legend_rows: Dictionary = {}
var _zoom_buttons: Array[Button] = []
var _footer: Label
var _recall_uid: int = 0
var _press_at: Vector2 = Vector2(-1, -1)
var _dragging: bool = false
var _hover_key: String = ""
var _jump_index: Dictionary = {}
var _closing: bool = false
var _unroll: ShaderMaterial = null
var _cover: ColorRect = null
var _menu: PanelContainer = null


## Opens the map on the Overlay's modal stack over the map area (inset 8); [param recall_uid] non-zero opens Recall
## mode for that Scroll of Recall's stack.
static func open_modal(ctx: WorldContext, recall_uid: int = 0) -> WorldMapWindow:
	var window := WorldMapWindow.new()
	var area := ctx.map_area_rect() if ctx != null else Rect2(0, 0, 720, 540)
	Overlay.push_modal(window, &"ModalScrimDark", false, area)
	window.bind(ctx, recall_uid)
	window.layout(area)
	return window


func _init() -> void:
	theme_type_variation = &"WindowPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func _ready() -> void:
	UiMotion.lock_scale(self)
	TooltipPresenter.lift_over_modal(self, true)


func _exit_tree() -> void:
	TooltipPresenter.lift_over_modal(self, false)
	_hide_tip()


func _input(event: InputEvent) -> void:
	# The InputRouter routes the top modal's keys here (Overlay.handle_input); without one (menus, tests) the map reads
	# them itself, like the framework's dialogs. The viewport first: a key that closes the map pops it out of the tree.
	if _closing or Overlay.top_modal() != self or not is_visible_in_tree() or not (event is InputEventKey):
		return
	var viewport := get_viewport()
	if handle_input(event):
		viewport.set_input_as_handled()


## Binds the run (and Recall mode for [param recall_uid]).
func bind(ctx: WorldContext, recall_uid: int = 0) -> void:
	_ctx = ctx
	_recall_uid = recall_uid
	if shown_categories.is_empty():
		shown_categories = _view.shown.duplicate()
	_view.shown = shown_categories
	_view.bind(ctx.run if ctx != null else null)
	if ctx != null and ctx.windows != null:
		_view.flag = ctx.windows.map_flag()
	if is_recall():
		var session := HuntInfo.session_of(ctx.run)
		_view.recall_cells = session.recall_destinations() if session != null else ([] as Array[Vector2i])
		_title.text = "RECALL · CHOOSE A DESTINATION"
		_footer.text = RECALL_FOOTER
		if not _view.recall_cells.is_empty():
			_view.set_cursor(_nearest(_view.recall_cells), true)
	refresh()
	_ping_new_markers()


## BE phase D4 (GDD §14.2): the markers added since the map was last open ping once; the markers shown now are
## remembered for the next opening. The first opening of a run pings nothing.
func _ping_new_markers() -> void:
	var session := HuntInfo.session_of(_ctx.run if _ctx != null else null)
	if session == null or session.hunt == null or session.hunt.markers == null:
		return
	var run_id := session.get_instance_id()
	var first := run_id != seen_run
	if first:
		seen_run = run_id
		seen_markers.clear()
	var fresh: Array[int] = []
	for marker: MapMarker in session.hunt.markers.all():
		if not seen_markers.has(marker.id):
			seen_markers[marker.id] = true
			if not first and marker.kind != MapMarker.Kind.OUTLINE:
				fresh.append(marker.id)
	if not fresh.is_empty():
		_view.ping(fresh)


## Sizes the window to the map area inset 8 px.
func layout(area: Rect2) -> void:
	var rect := area.grow(-INSET)
	position = rect.position
	size = rect.size
	custom_minimum_size = rect.size
	_view.custom_minimum_size = Vector2(120, 120)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_view.set_zoom(last_zoom)
	_view.center_on(_view.cursor())
	_refresh_zoom()
	play_opening()


## The staged opening: the map unrolls from the hero's cell (Full motion only).
func play_opening() -> void:
	if UiMotion.motion_level() != Settings.MOTION_FULL or not is_inside_tree():
		return
	var shader := load("res://scripts/view/fx/screen_wipe.gdshader") as Shader
	if shader == null:
		return
	# A cover in the frame's colour over the map, wiped away from the hero's cell (the wipe's reveal: the void leaves
	# the origin first), so the map unrolls from where the hero stands.
	_unroll = ShaderMaterial.new()
	_unroll.shader = shader
	var hero := _ctx.run.player.cell if _ctx != null and _ctx.run != null and _ctx.run.player != null \
			else _view.cursor()
	var room := _view.size if _view.size.x > 0.0 else _view.custom_minimum_size
	_unroll.set_shader_parameter(&"rect_size", room)
	_unroll.set_shader_parameter(&"origin", _view.cell_center(hero))
	_unroll.set_shader_parameter(&"radius", room.length())
	_unroll.set_shader_parameter(&"spread", 1.0)
	_unroll.set_shader_parameter(&"reveal", true)
	_unroll.set_shader_parameter(&"mask", false)
	_cover = ColorRect.new()
	_cover.name = "Unroll"
	_cover.color = UiPalette.INSET
	_cover.material = _unroll
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.add_child(_cover)
	var tween := _cover.create_tween()
	tween.tween_interval(UiOpening.FIRST_SECTION)
	tween.tween_property(_cover, "modulate:a", 0.0, UNROLL_SECONDS).from(1.0).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(end_unroll)


## Ends the unroll at once (the first key, click or wheel tick).
func end_unroll() -> void:
	_unroll = null
	if _cover != null and is_instance_valid(_cover):
		_cover.queue_free()
	_cover = null


## The unroll's material while it runs, or null (tests read its origin).
func unroll_material() -> ShaderMaterial:
	return _unroll


## The footer and the key caps name the live keys (after a rebind).
func refresh_key_texts() -> void:
	_footer.text = RECALL_FOOTER if is_recall() else FOOTER


## Whether the map is in Recall mode.
func is_recall() -> bool:
	return _recall_uid != 0


## The map viewport.
func view() -> WorldMapView:
	return _view


## The HUNT block.
func hunt_block() -> HuntBlock:
	return _hunt


## The legend's rows' texts, top to bottom ("The Hunt 6"), for tests and captures.
func legend_text() -> PackedStringArray:
	var out := PackedStringArray()
	for entry: Array in LEGEND:
		var row: Dictionary = _legend_rows[entry[0]]
		out.append("%s %s" % [entry[1], (row["count"] as Label).text])
	return out


## The title ("WORLD MAP" or Recall mode's).
func title_text() -> String:
	return _title.text


## The legend's count of [param category] as shown ("2/3").
func count_text(category: int) -> String:
	return legend_count(category)


## Re-reads the island and the markers.
func refresh() -> void:
	_view.refresh()
	_hunt.refresh(_ctx.run if _ctx != null else null)
	for entry: Array in LEGEND:
		var category: int = entry[0]
		var row: Dictionary = _legend_rows[category]
		(row["count"] as Label).text = legend_count(category)
		(row["check"] as CheckBox).set_pressed_no_signal(bool(_view.shown.get(category, true)))
	_refresh_zoom()


## The count of a legend row (GDD §14.2's table).
func legend_count(category: int) -> String:
	var session := HuntInfo.session_of(_ctx.run if _ctx != null else null)
	if session == null or session.hunt == null:
		return ""
	var markers := session.hunt.markers
	match category:
		Enums.MapCategory.HUNT:
			return str(markers.in_category(category).size())
		Enums.MapCategory.QUESTS:
			var open := 0
			for marker: MapMarker in markers.of_kind(MapMarker.Kind.QUEST_GIVER):
				if marker.state in [MapMarker.STATE_OFFERED, MapMarker.STATE_TURN_IN]:
					open += 1
			return str(open)
		Enums.MapCategory.TRADERS:
			return str(markers.of_kind(MapMarker.Kind.TRADER).size())
		Enums.MapCategory.FOUNTAINS:
			var known := markers.of_kind(MapMarker.Kind.FOUNTAIN)
			var ready_count := 0
			for marker: MapMarker in known:
				if marker.state == MapMarker.STATE_READY or marker.state == MapMarker.STATE_NONE:
					ready_count += 1
			return "%d/%d" % [ready_count, known.size()]
		Enums.MapCategory.CHESTS:
			var unopened := 0
			for marker: MapMarker in markers.in_category(category):
				if marker.state != MapMarker.STATE_OPENED:
					unopened += 1
			return str(unopened)
		Enums.MapCategory.REGIONS:
			var map := session.current_floor
			var found := 0
			for region: WorldRegion in map.regions:
				if region.discovered:
					found += 1
			return "%d/%d" % [found, map.regions.size()]
	return ""


## Toggles legend category [param category].
func toggle_category(category: int) -> void:
	_view.shown[category] = not bool(_view.shown.get(category, true))
	shown_categories = _view.shown
	refresh()


## Moves the cursor to the nearest marker of [param category] (again: the next nearest).
func jump_to(category: int) -> void:
	var targets := _jump_targets(category)
	if targets.is_empty():
		return
	var index := (int(_jump_index.get(category, -1)) + 1) % targets.size()
	_jump_index[category] = index
	_focus_cell(targets[index].cell)


## Tab / Shift+Tab: the next or previous marker among the shown categories, nearest to the hero first.
func cycle_marker(backwards: bool) -> void:
	if is_recall():
		var cells := _sorted_cells(_view.recall_cells)
		if cells.is_empty():
			return
		var at := cells.find(_view.cursor())
		at = posmod(at + (-1 if backwards else 1), cells.size()) if at >= 0 else 0
		_focus_cell(cells[at])
		return
	var targets := _jump_targets(-1)
	if targets.is_empty():
		return
	var index := int(_jump_index.get(-1, -1))
	index = posmod(index + (-1 if backwards else 1), targets.size())
	_jump_index[-1] = index
	_focus_cell(targets[index].cell)


## Travel (or recall) to the cursor; [param act] false: travel only.
func confirm(act: bool = true) -> void:
	choose_cell(_view.cursor(), act)


## Travels to [param cell] (a marker there gets its arrival act unless [param act] is false); in Recall mode reads the
## scroll toward it when it is a destination.
func choose_cell(cell: Vector2i, act: bool = true) -> void:
	if _ctx == null or _ctx.run == null:
		return
	if is_recall():
		if not _view.recall_cells.has(cell):
			if _ctx != null:
				_ctx.reject(RecallEffect.NOT_A_DESTINATION)
			return
		var uid := _recall_uid
		var bag := _ctx.run.player.inventory if _ctx.run.player != null else null
		var stack := bag.stack_at(bag.find_uid(uid)) if bag != null else null
		var skill := ItemUse.use_skill_of(stack.def) if stack != null else null
		var input := _ctx.input
		close_map()
		if skill != null and input != null:
			input.request_action(UseItemAction.new(uid, CastPlan.single(skill, cell)))
		return
	# BE phase D4 (GDD §4.5 "The travel flag"): a place in unexplored ground gets the flag; travel walks to the edge of
	# the known map toward it, then stops ("You reach the edge of the known map.") and keeps the flag for `>`.
	var map := _ctx.run.current_floor
	if _ctx.travel != null and map != null and map.in_bounds(cell) and not map.is_explored(cell) \
			and _markers_on(cell).is_empty():
		var mover := _ctx.travel
		close_map()
		travel_chosen.emit(cell)
		mover.place_flag(cell)
		mover.resume_flag()
		return
	var goal := _view.travel_goal(cell)
	if goal.x < 0:
		_ctx.reject(RunQueries.NO_PATH_REASON)
		return
	var target := 0
	if act:
		for marker: MapMarker in _markers_on(cell):
			if marker.entity_id != 0:
				target = marker.entity_id
				break
	var travel := _ctx.travel
	var windows := _ctx.windows
	if goal != cell or not act:
		if windows != null:
			windows.set_map_flag(cell)
	close_map()
	travel_chosen.emit(goal)
	if travel != null:
		travel.travel_to(goal if target == 0 else cell, target, act)


## Places the travel flag on [param cell] (Delete clears it).
func place_flag(cell: Vector2i) -> void:
	_view.flag = cell
	if _ctx != null and _ctx.windows != null:
		_ctx.windows.set_map_flag(cell)
	_view.refresh()


## Closes the map (M, Esc, a travel).
func close_map() -> void:
	if _closing:
		return
	_closing = true
	last_zoom = _view.zoom_step()
	_hide_tip()
	TooltipPresenter.lift_over_modal(self, false)
	Overlay.pop_modal(self)
	closed.emit()
	queue_free()


## The modal's keys (GDD §14.2 "Keyboard"). Every key is consumed.
func handle_input(event: InputEvent) -> bool:
	if _closing:
		return true
	var key := event as InputEventKey
	if key == null:
		return false
	if not key.pressed:
		return true
	end_unroll()
	if is_menu_open():
		if InputRouter.matches(event, &"cancel"):
			close_menu()
			return true
		close_menu()
	if InputRouter.matches(event, &"cancel") or (InputRouter.matches(event, &"toggle_map") and not is_recall()):
		close_map()
		return true
	var shift := key.shift_pressed
	var code := DungeonWindow.logical_keycode(key)
	if not key.ctrl_pressed and not key.alt_pressed:
		for entry: Array in LEGEND:
			if code == entry[2] and not is_recall():
				if shift:
					toggle_category(entry[0])
				else:
					jump_to(entry[0])
				return true
		match code:
			KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
				_view.zoom_by(1, _view.cell_rect(_view.cursor()).get_center())
				_refresh_zoom()
				return true
			KEY_MINUS, KEY_KP_SUBTRACT:
				_view.zoom_by(-1, _view.cell_rect(_view.cursor()).get_center())
				_refresh_zoom()
				return true
			KEY_SPACE:
				if _ctx != null and _ctx.run != null and _ctx.run.player != null:
					_view.center_on(_ctx.run.player.cell)
					_focus_cell(_ctx.run.player.cell)
				return true
			KEY_DELETE:
				place_flag(Vector2i(-1, -1))
				return true
			KEY_TAB:
				cycle_marker(shift)
				return true
	var action := DungeonWindow.action_of(event)
	var direction := DungeonWindow.direction_of(action)
	if direction != Vector2i.ZERO:
		_focus_cell(_view.cursor() + direction * (WorldMapView.FAST_STEP if shift else 1))
		return true
	if action == &"confirm" or (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER):
		confirm(not shift)
		return true
	if action == &"cycle_target" or action == &"cycle_target_back":
		cycle_marker(action == &"cycle_target_back")
		return true
	return true


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	var bar := PanelContainer.new()
	bar.theme_type_variation = &"WindowTitleBarFocused"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(bar)
	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override(&"separation", 6)
	bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(bar_row)
	_title = _label("WORLD MAP", &"WindowTitleLabelFocused")
	bar_row.add_child(_title)
	var cap := KeyCap.new()
	cap.text = DungeonWindow.key_text(&"toggle_map", "M")
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_row.add_child(cap)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_row.add_child(spacer)
	_zoom_label = _label("", &"MicroDimLabel")
	bar_row.add_child(_zoom_label)
	var close_button := Button.new()
	close_button.theme_type_variation = &"WindowCloseButton"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(12, 12)
	close_button.pressed.connect(close_map)
	bar_row.add_child(close_button)
	var body := HBoxContainer.new()
	body.add_theme_constant_override(&"separation", 8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(body)
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"InsetPanel"
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(frame)
	_view = WorldMapView.new()
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.gui_input.connect(_on_view_input)
	_view.mouse_exited.connect(_hide_tip)
	_view.view_changed.connect(_refresh_zoom)
	frame.add_child(_view)
	var legend := VBoxContainer.new()
	legend.add_theme_constant_override(&"separation", 3)
	legend.custom_minimum_size = Vector2(LEGEND_WIDTH, 0)
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(legend)
	_hunt = HuntBlock.new(false, LEGEND_WIDTH)
	legend.add_child(_hunt)
	var head := _label("LEGEND", &"SectionHeader")
	legend.add_child(head)
	for entry: Array in LEGEND:
		legend.add_child(_legend_row(entry))
	var always := _label("ALWAYS SHOWN: YOU, THE FLAG, CREATURES IN VIEW", &"MicroDimLabel")
	always.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	always.custom_minimum_size = Vector2(LEGEND_WIDTH, 0)
	legend.add_child(always)
	legend.add_child(_label("ZOOM · WHEEL, + −", &"SectionHeader"))
	var zooms := HBoxContainer.new()
	zooms.add_theme_constant_override(&"separation", 2)
	zooms.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.add_child(zooms)
	for i in 3:
		var button := Button.new()
		button.theme_type_variation = &"ActionButton"
		button.text = ["Island", "Region", "Local"][i]
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void:
			_view.set_zoom(i)
			_refresh_zoom())
		zooms.add_child(button)
		_zoom_buttons.append(button)
	_footer = _label(FOOTER, &"KeyHintLabel")
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_footer.clip_text = true
	_footer.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(_footer)


func _legend_row(entry: Array) -> Control:
	var category: int = entry[0]
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var check := CheckBox.new()
	check.theme_type_variation = &"PixelCheckBox"
	check.button_pressed = true
	check.focus_mode = Control.FOCUS_NONE
	check.toggled.connect(func(_on: bool) -> void: toggle_category(category))
	row.add_child(check)
	var icon_name: StringName = entry[3]
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(12, 12)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if icon_name != &"":
		icon.texture = WorldMapView.ICONS[icon_name]
	if category == Enums.MapCategory.HUNT:
		icon.self_modulate = UiPalette.hunt()
	row.add_child(icon)
	var name_label := _label(str(entry[1]), &"BodyLabel")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	row.add_child(name_label)
	var count := _label("", &"BodyLabel")
	row.add_child(count)
	var cap := KeyCap.new()
	cap.text = OS.get_keycode_string(entry[2])
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cap)
	_legend_rows[category] = {"check": check, "count": count, "name": name_label}
	return row


func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _refresh_zoom() -> void:
	_zoom_label.text = "ZOOM %s · ×%d" % [_view.zoom_name(), 1 << _view.zoom_step()]
	for i in _zoom_buttons.size():
		_zoom_buttons[i].set_pressed_no_signal(i == _view.zoom_step())


# --- Mouse -------------------------------------------------------------------------------------------------------


func _on_view_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _press_at.x >= 0.0 and (motion.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_MIDDLE)) != 0:
			if _dragging or motion.position.distance_to(_press_at) >= DRAG_PIXELS:
				_dragging = true
				_hide_tip()
				_view.pan_by(motion.relative)
				return
		_hover(motion.position)
		return
	var button := event as InputEventMouseButton
	if button == null:
		return
	if button.pressed and is_menu_open():
		close_menu()
		_view.accept_event()
		return
	end_unroll()
	match button.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if button.pressed:
				_view.zoom_by(1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else -1, button.position)
				_refresh_zoom()
				_hover(button.position)
			_view.accept_event()
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
			_view.accept_event()
			if button.pressed:
				_press_at = button.position
				_dragging = false
			else:
				var was_drag := _dragging
				_press_at = Vector2(-1, -1)
				_dragging = false
				if not was_drag and button.button_index == MOUSE_BUTTON_LEFT:
					choose_cell(_view.cell_at(button.position), not button.shift_pressed)
		MOUSE_BUTTON_RIGHT:
			_view.accept_event()
			if button.pressed:
				_context_menu(_view.cell_at(button.position), button.global_position)


func _hover(point: Vector2) -> void:
	var cell := _view.cell_at(point)
	if _ctx == null or _ctx.run == null or _ctx.run.current_floor == null:
		return
	if bool(Settings.get_value(Settings.PATH_PREVIEW)):
		_view.preview_path(cell)
	var markers := _view.markers_at(point)
	var key := "worldmap:%d,%d" % [cell.x, cell.y]
	if key == _hover_key:
		return
	_hide_tip()
	_hover_key = key
	var steps := _view.shown_path().size() if not _view.shown_path().is_empty() else -1
	var tip := MapTooltips.build(_ctx.run, cell, markers, steps, is_recall())
	var anchor := _view.icon_rect(cell) if not markers.is_empty() else _view.cell_rect(cell)
	var xform := _view.get_global_transform_with_canvas()
	tip.anchor_rect = Rect2(xform * anchor.position, anchor.size * xform.get_scale())
	Overlay.tooltips().request(key, tip)


func _hide_tip() -> void:
	if not _hover_key.is_empty():
		Overlay.hide_tooltip(_hover_key)
	_hover_key = ""


func _context_menu(cell: Vector2i, at: Vector2) -> void:
	var entries: Array[Dictionary] = []
	var markers := _markers_on(cell)
	if is_recall():
		entries.append({"text": "Recall here", "hint": ItemCommands.HINT_TURN, "default": true,
				"disabled": not _view.recall_cells.has(cell), "callback": choose_cell.bind(cell, true)})
	elif not markers.is_empty() and markers[0].entity_id != 0:
		entries.append({"text": "Travel and %s" % _verb_of(markers[0]), "default": true,
				"callback": choose_cell.bind(cell, true)})
		entries.append({"text": "Travel only", "callback": choose_cell.bind(cell, false)})
		entries.append({"text": "Place flag", "hint": ItemCommands.HINT_FREE, "callback": place_flag.bind(cell)})
	elif cell == _view.flag:
		entries.append({"text": "Travel to the flag", "default": true, "callback": choose_cell.bind(cell, false)})
		entries.append({"text": "Clear flag", "hint": ItemCommands.HINT_FREE,
				"callback": place_flag.bind(Vector2i(-1, -1))})
	else:
		entries.append({"text": "Travel here", "default": true, "callback": choose_cell.bind(cell, false)})
		entries.append({"text": "Place flag", "hint": ItemCommands.HINT_FREE, "callback": place_flag.bind(cell)})
	_hide_tip()
	_open_menu(entries, at)


## Whether the map's own right-click menu is open (the Overlay's context menus wait under a modal, so the map draws its
## menu itself: Travel and ‹verb› · Travel only · Place flag; Travel here · Place flag; Travel to the flag · Clear flag).
func is_menu_open() -> bool:
	return _menu != null and is_instance_valid(_menu)


## The texts of the open menu's entries (tests).
func menu_texts() -> PackedStringArray:
	var out := PackedStringArray()
	if not is_menu_open():
		return out
	for node: Node in _menu.find_children("*", "Button", true, false):
		out.append((node as Button).text)
	return out


## Closes the map's menu.
func close_menu() -> void:
	if is_menu_open():
		_menu.queue_free()
	_menu = null


func _open_menu(entries: Array[Dictionary], at: Vector2) -> void:
	close_menu()
	_menu = PanelContainer.new()
	_menu.theme_type_variation = &"MenuPanel"
	_menu.top_level = true
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 0)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(rows)
	for entry: Dictionary in entries:
		var button := Button.new()
		button.theme_type_variation = &"MenuRow"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var hint := str(entry.get("hint", ""))
		button.text = str(entry.get("text", "")) + ("   " + hint if not hint.is_empty() else "")
		button.disabled = bool(entry.get("disabled", false))
		button.focus_mode = Control.FOCUS_NONE
		var callback: Callable = entry.get("callback", Callable())
		button.pressed.connect(func() -> void:
			close_menu()
			if callback.is_valid():
				callback.call())
		rows.add_child(button)
	add_child(_menu)
	_menu.reset_size()
	var canvas := get_viewport_rect().size if is_inside_tree() else Vector2(960, 540)
	var menu_size := _menu.get_combined_minimum_size()
	_menu.position = Vector2(clampf(at.x, 0.0, canvas.x - menu_size.x), clampf(at.y, 0.0, canvas.y - menu_size.y))
	_menu.size = menu_size


static func _verb_of(marker: MapMarker) -> String:
	match marker.kind:
		MapMarker.Kind.TRADER, MapMarker.Kind.CAMP:
			return "trade"
		MapMarker.Kind.QUEST_GIVER:
			return "talk"
		MapMarker.Kind.FOUNTAIN:
			return "drink"
		MapMarker.Kind.CLUE_SITE:
			return "inspect"
		MapMarker.Kind.CHEST, MapMarker.Kind.BIG_CHEST, MapMarker.Kind.SHRINE:
			return "open"
	return "use"


# --- Keyboard helpers ----------------------------------------------------------------------------------------------


func _focus_cell(cell: Vector2i) -> void:
	_view.set_cursor(cell, true)
	var markers := _markers_on(_view.cursor())
	var key := "worldmap:%d,%d" % [_view.cursor().x, _view.cursor().y]
	_hide_tip()
	_hover_key = key
	var steps := _view.shown_path().size() if not _view.shown_path().is_empty() else -1
	var tip := MapTooltips.build(_ctx.run, _view.cursor(), markers, steps, is_recall())
	var anchor := _view.icon_rect(_view.cursor())
	var xform := _view.get_global_transform_with_canvas()
	tip.anchor_rect = Rect2(xform * anchor.position, anchor.size * xform.get_scale())
	Overlay.tooltips().request(key, tip, true)


func _markers_on(cell: Vector2i) -> Array[MapMarker]:
	var out: Array[MapMarker] = []
	for marker: MapMarker in _view.visible_markers():
		if marker.cell == cell and not marker.is_circle() and marker.kind != MapMarker.Kind.OUTLINE:
			out.append(marker)
	out.reverse()
	return out


func _jump_targets(category: int) -> Array[MapMarker]:
	var out: Array[MapMarker] = []
	for marker: MapMarker in _view.visible_markers():
		if marker.kind == MapMarker.Kind.OUTLINE:
			continue
		if category >= 0 and marker.category != category:
			continue
		out.append(marker)
	var hero := _ctx.run.player.cell if _ctx != null and _ctx.run != null and _ctx.run.player != null \
			else Vector2i.ZERO
	out.sort_custom(func(a: MapMarker, b: MapMarker) -> bool:
		if a.hunt != b.hunt:
			return a.hunt
		return Vector2(a.cell - hero).length_squared() < Vector2(b.cell - hero).length_squared())
	return out


func _sorted_cells(cells: Array[Vector2i]) -> Array[Vector2i]:
	var hero := _ctx.run.player.cell if _ctx != null and _ctx.run != null and _ctx.run.player != null \
			else Vector2i.ZERO
	var out := cells.duplicate()
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a - hero).length_squared() < Vector2(b - hero).length_squared())
	return out


func _nearest(cells: Array[Vector2i]) -> Vector2i:
	var sorted := _sorted_cells(cells)
	return sorted[0] if not sorted.is_empty() else Vector2i.ZERO
