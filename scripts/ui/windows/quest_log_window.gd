class_name QuestLogWindow
extends DungeonWindow
## The Quest Log (GDD §15.4 "Quest Log", §13.5; mockup screen 9): a LEFT-docked window, "QUESTS · L" with "3 ACTIVE",
## holding THE HUNT block (compact: the boss's chip, name and gate chip, Lair Intel with its pips and the boss's
## counters, the Hunt objective, the "Next" line, the clue counts), then READY, ACTIVE and DONE (collapsed until
## opened). An entry shows its title, "GIVER · REGION", its task with a 60 × 4 progress bar and "2/3", its hint, its
## rewards as granted with a "+1 LAIR INTEL" badge for a clue quest, and [Show on map] on the selected entry. Hovering
## an entry shows its quest tooltip; a right click opens Show on map · Travel to the giver. Up/Down select, Enter shows
## the selection on the map. Everything is free. Scene: scenes/ui/windows/quest_log_window.tscn.
##
## An information panel (review change 3): it moves by offset and fade like every window, never by scale.

## The window's width (GDD §15.4: 240 × min(H − 16, 412)).
const WIDTH := 240
## The tallest the window grows.
const MAX_HEIGHT := 412
## The column the entries wrap at (the content minus the 6-px scrollbar).
const TEXT_WIDTH := 212
## The progress bar's size (GDD §15.4: 60 × 4).
const BAR_SIZE := Vector2(60, 4)
## Pixels per scroll line.
const LINE_PIXELS := 15

var _scroll: PixelScroll
var _list: VBoxContainer
var _hunt: HuntBlock
var _entries: Array[Dictionary] = []
var _selected_id: StringName = &""
var _done_open: bool = false
var _seen_revision: int = -1


func _init() -> void:
	super()
	window_id = &"quests"
	title = "QUESTS"
	key_hint = "L"
	dock = GameWindow.Dock.LEFT
	window_size = Vector2(WIDTH, MAX_HEIGHT)
	_scroll = PixelScroll.new()
	_scroll.name = "Scroll"
	_list = VBoxContainer.new()
	_list.theme_type_variation = &"GapColumn"
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_list.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
	_scroll.add_child(_list)
	content.add_child(_scroll)
	content.move_child(_scroll, 0)


func _ready() -> void:
	super()
	UiMotion.lock_scale(self)
	fit_canvas()
	refresh_key_texts()


## The key cap and footers name the live keys (toggle_quests, the cursor, confirm).
func refresh_key_texts() -> void:
	key_hint = DungeonWindow.key_text(&"toggle_quests", "L")
	footer_keys = "%s SELECT · %s MAP · %s CLOSE" % [DungeonWindow.pair_text(&"move_n", &"move_s"),
			DungeonWindow.key_text(&"confirm", "ENTER"), key_hint]
	footer_mouse = "HOVER: DETAILS · RIGHT-CLICK: MORE"


## Sizes the window to the canvas: min(H − 16, 412) tall.
func fit_canvas() -> void:
	if not is_inside_tree():
		return
	var height := mini(MAX_HEIGHT, int(get_viewport_rect().size.y) - 16)
	window_size = Vector2(WIDTH, maxi(height, 120))
	_scroll.position = Vector2.ZERO
	_scroll.size = content_size() - Vector2(0, GameWindow.FOOTER_HEIGHT + 2)


func refresh() -> void:
	_rebuild()


func handle_input(event: InputEvent) -> bool:
	var action := DungeonWindow.action_of(event)
	match action:
		&"move_n":
			_select_step(-1)
			return true
		&"move_s":
			_select_step(1)
			return true
		&"confirm":
			show_on_map(_selected_id)
			return true
	return false


func save_state() -> Dictionary:
	return {"selected": _selected_id, "scroll": _scroll.scroll_vertical, "done_open": _done_open}


func restore_state(state: Dictionary) -> void:
	_selected_id = state.get("selected", _selected_id)
	_done_open = bool(state.get("done_open", _done_open))
	_rebuild()
	_scroll.scroll_vertical = int(state.get("scroll", 0))


## The quests by section, as the window lists them: {&"ready": [...], &"active": [...], &"done": [...]}.
func sections() -> Dictionary:
	var book := _book()
	var out := {&"ready": [] as Array[QuestState], &"active": [] as Array[QuestState],
		&"done": [] as Array[QuestState]}
	if book == null:
		return out
	out[&"ready"] = book.in_state(Enums.QuestState.READY)
	out[&"active"] = book.tracked(99).filter(func(q: QuestState) -> bool: return q.state == Enums.QuestState.ACTIVE)
	out[&"done"] = book.in_state(Enums.QuestState.DONE)
	return out


## "3 ACTIVE": the open quests (ready ones included).
func active_count() -> int:
	var lists := sections()
	return (lists[&"ready"] as Array).size() + (lists[&"active"] as Array).size()


## The selected quest's id (&"" for none).
func selected_id() -> StringName:
	return _selected_id


## Selects the quest [param quest_id] (its entry scrolls into view).
func select(quest_id: StringName) -> void:
	_selected_id = quest_id
	_rebuild()
	var entry := _entry_of(quest_id)
	if not entry.is_empty():
		_scroll.ensure_control_visible.call_deferred(entry["panel"])


## Whether DONE is open.
func is_done_open() -> bool:
	return _done_open


## Opens or collapses DONE.
func toggle_done() -> void:
	_done_open = not _done_open
	_rebuild()


## The entries shown, top to bottom, as {"id", "title", "lines": PackedStringArray} (tests, captures).
func shown_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in _entries:
		out.append({"id": entry["id"], "title": entry["title"], "lines": entry["lines"]})
	return out


## The HUNT block.
func hunt_block() -> HuntBlock:
	return _hunt


## Shows [param quest_id]'s giver on the World Map (the map opens on it; free).
func show_on_map(quest_id: StringName) -> void:
	var quest := _quest(quest_id)
	if quest == null or ctx == null or ctx.windows == null:
		return
	var cell := _target_cell(quest)
	if cell.x < 0:
		return
	ctx.windows.open_map_at(cell)


## Travels to [param quest_id]'s giver (the arrival act opens its dialog, GDD §4.5).
func travel_to_giver(quest_id: StringName) -> void:
	var quest := _quest(quest_id)
	if quest == null or ctx == null or ctx.travel == null or ctx.run == null:
		return
	var giver := ctx.run.registry.get_entity(quest.giver_id)
	if giver != null:
		close()
		ctx.travel.travel_to(giver.cell, giver.id, true)


# --- Building ------------------------------------------------------------------------------------------------------


func _rebuild() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_entries.clear()
	var run := session()
	counter = "%d ACTIVE" % active_count() if HuntInfo.is_hunt(run) else ""
	_hunt = HuntBlock.new(true, TEXT_WIDTH)
	_list.add_child(_hunt)
	_hunt.refresh(run)
	var book := _book()
	if book == null:
		_list.add_child(_label("No quests on this run.", &"MutedLabel"))
		return
	var lists := sections()
	if _selected_id == &"" or _quest(_selected_id) == null:
		var first: Array = (lists[&"ready"] as Array) + (lists[&"active"] as Array)
		_selected_id = (first[0] as QuestState).def.id if not first.is_empty() else &""
	_section("? READY %d" % (lists[&"ready"] as Array).size(), lists[&"ready"], true)
	_section("ACTIVE %d" % (lists[&"active"] as Array).size(), lists[&"active"], true)
	var done: Array = lists[&"done"]
	var head := Button.new()
	head.theme_type_variation = &"QuestRow"
	head.focus_mode = Control.FOCUS_NONE
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.text = "DONE %d · %s" % [done.size(), "HIDE" if _done_open else "SHOW"]
	head.pressed.connect(toggle_done)
	_list.add_child(head)
	if _done_open:
		for quest: QuestState in done:
			_add_entry(quest, false)
	_seen_revision = book.revision


func _section(header: String, quests: Array, expanded: bool) -> void:
	var label := _label(header, &"SectionHeader")
	label.uppercase = true
	_list.add_child(label)
	if quests.is_empty():
		_list.add_child(_label("None.", &"DimLabel"))
		return
	for quest: QuestState in quests:
		_add_entry(quest, expanded)


func _add_entry(quest: QuestState, detailed: bool) -> void:
	var run := session()
	var book := _book()
	var quest_id := quest.def.id
	var selected := quest_id == _selected_id
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"WindowBody"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := Button.new()
	back.theme_type_variation = &"QuestRow"
	back.toggle_mode = true
	back.button_pressed = selected
	back.focus_mode = Control.FOCUS_NONE
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	back.gui_input.connect(_on_entry_input.bind(quest_id))
	back.mouse_entered.connect(_on_entry_hovered.bind(quest_id, back, true))
	back.mouse_exited.connect(_on_entry_hovered.bind(quest_id, back, false))
	panel.add_child(back)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 3)
	panel.add_child(margin)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", 1)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(lines)
	var texts := PackedStringArray()
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override(&"separation", 4)
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(title_row)
	var title_label := _label(QuestTooltips.title_text(quest), &"GoldLabel" if quest.state == Enums.QuestState.READY \
			else (&"DimLabel" if quest.state == Enums.QuestState.DONE else &"BodyLabel"))
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.clip_text = true
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_row.add_child(title_label)
	if quest.is_clue():
		var badge := UiChip.new("+1 LAIR INTEL", &"IntelBadge")
		badge.tint = HuntInfo.color(run)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title_row.add_child(badge)
		texts.append("+1 LAIR INTEL")
	var giver := _label(QuestTooltips.giver_line(quest), &"MicroDimLabel")
	giver.clip_text = true
	giver.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lines.add_child(giver)
	texts.append(giver.text)
	if quest.state != Enums.QuestState.DONE and book != null:
		var task_row := HBoxContainer.new()
		task_row.add_theme_constant_override(&"separation", 4)
		task_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.add_child(task_row)
		var task := _label(_task_noun(book.task_line(quest)), &"BodyLabel")
		task.clip_text = true
		task.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		task.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		task_row.add_child(task)
		var bar := ProgressBar.new()
		bar.theme_type_variation = &"XpBar" if quest.state != Enums.QuestState.READY else &"EnergyBar"
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.0
		bar.value = QuestTooltips.progress_fraction(quest)
		bar.custom_minimum_size = BAR_SIZE
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		task_row.add_child(bar)
		var count := _label("%d/%d" % [mini(quest.progress, quest.total), quest.total],
				&"SuccessLabel" if quest.state == Enums.QuestState.READY else &"BodyLabel")
		task_row.add_child(count)
		texts.append("%s %s" % [task.text, count.text])
		if detailed and selected:
			var hint := book.text_of(quest, quest.def.hint)
			if not hint.is_empty():
				var hint_label := _wrapped(hint, &"MutedLabel")
				lines.add_child(hint_label)
				texts.append(hint)
	if detailed:
		var reward_row := HBoxContainer.new()
		reward_row.add_theme_constant_override(&"separation", 4)
		reward_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.add_child(reward_row)
		var reward := _label(QuestTooltips.reward_text(quest, run), &"XpLabel")
		reward.clip_text = true
		reward.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		reward.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reward_row.add_child(reward)
		texts.append(reward.text)
		if selected:
			var map_button := PixelButton.new("Show on map", &"ActionButton")
			map_button.focus_mode = Control.FOCUS_NONE
			map_button.confirmed.connect(show_on_map.bind(quest_id))
			reward_row.add_child(map_button)
	_list.add_child(panel)
	_entries.append({"id": quest_id, "title": title_label.text, "lines": texts, "panel": panel, "back": back})


func _on_entry_input(event: InputEvent, quest_id: StringName) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_LEFT:
		if button.double_click:
			show_on_map(quest_id)
		else:
			select(quest_id)
	elif button.button_index == MOUSE_BUTTON_RIGHT:
		var entries: Array[Dictionary] = [
			{"text": "Show on map", "hint": ItemCommands.HINT_FREE, "default": true,
				"callback": show_on_map.bind(quest_id)},
			{"text": "Travel to the giver", "callback": travel_to_giver.bind(quest_id)},
		]
		Overlay.context_menu(button.global_position, entries, self)


func _on_entry_hovered(quest_id: StringName, owner_control: Control, inside: bool) -> void:
	if not inside:
		Overlay.hide_tooltip(owner_control)
		return
	var quest := _quest(quest_id)
	if quest != null:
		Overlay.show_tooltip(owner_control, placed(QuestTooltips.build(quest, session(), "DOUBLE-CLICK: SHOW ON MAP · "
				+ "RIGHT-CLICK: MORE")))


func _select_step(step: int) -> void:
	var ids: Array[StringName] = []
	for entry: Dictionary in _entries:
		ids.append(entry["id"])
	if ids.is_empty():
		return
	var index := ids.find(_selected_id)
	index = clampi(index + step, 0, ids.size() - 1) if index >= 0 else 0
	select(ids[index])
	var entry := _entry_of(ids[index])
	if not entry.is_empty():
		var quest := _quest(ids[index])
		if quest != null:
			Overlay.show_tooltip(entry["back"], placed(QuestTooltips.build(quest, session())), true)


func _entry_of(quest_id: StringName) -> Dictionary:
	for entry: Dictionary in _entries:
		if entry["id"] == quest_id:
			return entry
	return {}


func _quest(quest_id: StringName) -> QuestState:
	var book := _book()
	return book.of_id(quest_id) if book != null and quest_id != &"" else null


func _target_cell(quest: QuestState) -> Vector2i:
	var run := session()
	if run == null:
		return Vector2i(-1, -1)
	if quest.state == Enums.QuestState.ACTIVE and quest.site_cell.x >= 0:
		return quest.site_cell
	var giver := run.registry.get_entity(quest.giver_id) if run.registry != null else null
	return giver.cell if giver != null else Vector2i(-1, -1)


# "Owlbears slain 2/3" without its count (the count sits after the bar).
static func _task_noun(task: String) -> String:
	var space := task.rfind(" ")
	if space > 0 and task.substr(space + 1).contains("/"):
		return task.left(space)
	return task


func _book() -> QuestBook:
	var hunt := HuntInfo.session_of(session())
	return hunt.hunt.quests if hunt != null and hunt.hunt != null else null


func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _wrapped(text: String, variation: StringName) -> Label:
	var label := _label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(TEXT_WIDTH - 16, 0)
	return label
