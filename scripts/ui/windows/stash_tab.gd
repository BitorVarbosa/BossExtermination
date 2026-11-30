class_name StashTab
extends CharacterTab
## The Stash tab (UI_DESIGN 4.12; DECISIONS G24, G21): the shared stash (50 slots, 70 with the vault, which scrolls:
## UI_DESIGN 18.4) beside the bag during a stash session,
## whole-stack clicks, Shift for some, drags, Deposit all and sorting, all free and transactional RunSession commands
## (stash_deposit, stash_withdraw, stash_move, stash_deposit_all), with the permanent notice that stash changes are
## saved only by a first-visit leave.
##
## Layout (content-relative, 464×372; 4.12): the header on top, the 7-column stash grid at (0, 25), the bag at
## (276, 25) with the same letters as the Bag tab, the stash-mode strip at (276, 221) and the save notice at (276, 259).
## The keyboard cursor moves over both grids as one surface (right from stash column 6 enters bag column 0 at the
## nearest row). A refused transfer shakes the grid that could not take it (4.12 "Messages").

## The stash grid's columns.
const STASH_COLUMNS := 7
## The bag grid's columns.
const BAG_COLUMNS := 5
## The stash grid's origin.
const STASH_ORIGIN := Vector2(0, 25)
## The stash rows shown at once (UI_DESIGN 18.4): a larger stash (the vault's 70 slots, DECISIONS HL7) scrolls.
const STASH_ROWS := 8
## The bag grid's origin.
const BAG_ORIGIN := Vector2(276, 25)
## The slot pitch.
const PITCH := 38
## The footer while the window has the keyboard.
const FOOTER_KEYS := "ENTER MOVE · / SOME · SHIFT+ARROWS CARRY · CTRL+TAB TABS"
## The footer otherwise.
const FOOTER_MOUSE := "CLICK MOVE A STACK · SHIFT+CLICK SOME · DRAG TO A SLOT"
## The permanent save notice (G24).
const SAVE_NOTICE := "Stash changes are saved only when you leave by the exit door on a first visit."

var _stash_grid: ItemGrid
var _bag_grid: ItemGrid
var _stash_label: Label
var _bag_label: Label
var _deposit_all: PixelButton
## The stash grid's scroll area, made when the stash has more than [constant STASH_ROWS] rows (null until then).
var _stash_scroll: PixelScroll = null
## The cursor: which grid ("stash" or "bag") and the slot index in it.
var _cursor_grid: StringName = SlotPayload.KIND_STASH
var _cursor_index: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_build()


## Proposed: Binds the tab.
func bind(context: DungeonContext) -> void:
	ctx = context
	var run := _run()
	if run == null:
		return
	if run.stash != null:
		_stash_grid.bind(run.stash, false)
		_fit_stash(run.stash.capacity)
	if run.player != null and run.player.inventory != null:
		_bag_grid.bind(run.player.inventory, false)
	if run.game != null and run.game.rarity != null:
		_stash_grid.rarity_colors = run.game.rarity.color_for
		_bag_grid.rarity_colors = run.game.rarity.color_for
	refresh()


## Proposed: Rebuilds the tab from the run.
func refresh() -> void:
	var run := _run()
	if run == null or run.stash == null or run.player == null:
		return
	var stash := run.stash
	var bag := run.player.inventory
	_stash_label.text = "STASH %d/%d" % [stash.used_slots(), stash.capacity]
	_stash_label.theme_type_variation = &"ThreatChip" if stash.is_full() else &"MicroBoldLabel"
	_bag_label.text = "BAG %d/%d" % [bag.used_slots(), bag.capacity]
	_bag_label.theme_type_variation = &"ThreatChip" if bag.is_full() else &"MicroBoldLabel"
	_deposit_all.disabled = not run.stash_open or bag.used_slots() == 0
	_stash_grid.refresh()
	_bag_grid.refresh()
	var pips := bool(Settings.get_value(Settings.RARITY_PIPS))
	for pair: Array in [[_stash_grid, stash], [_bag_grid, bag]]:
		var grid: ItemGrid = pair[0]
		var inventory: Inventory = pair[1]
		for i in grid.slot_count():
			var stack := inventory.stack_at(i)
			grid.slot(i).rarity_pips = BagTab.rarity_pips(stack.def if stack != null else null, pips)
	_apply_cursor(false)


## Proposed: The tab's borrowed keys (6.4).
func handle_input(event: InputEvent) -> bool:
	var action := DungeonWindow.action_of(event)
	if action == &"":
		return false
	var direction := DungeonWindow.direction_of(action)
	if direction != Vector2i.ZERO:
		if DungeonWindow.shift_held(event):
			_carry(direction)
		else:
			move_cursor(direction)
		return true
	match action:
		&"confirm":
			move_whole(_cursor_grid, _cursor_index)
			return true
		&"slot_split":
			move_some(_cursor_grid, _cursor_index)
			return true
		&"item_menu":
			_open_menu(_cursor_grid, _cursor_index, Vector2.ZERO, true)
			return true
		&"list_sort":
			if _cursor_grid == SlotPayload.KIND_BAG:
				ItemCommands.sort_bag(ctx)
			elif not ItemCommands.sort_stash(ctx).is_empty():
				_stash_grid.shake_all()
			return true
	return false


## Addition: click or Enter: moves the whole stack of [param grid_kind]'s slot [param index] to the other grid (a merge
## into same-item stacks first, then the first empty slot; free and transactional).
func move_whole(grid_kind: StringName, index: int) -> void:
	var inventory := _inventory(grid_kind)
	var stack := inventory.stack_at(index) if inventory != null else null
	if stack == null:
		return
	_transfer(grid_kind, index, stack.count, -1)


## Addition: Shift+click or "/": the quantity picker, then the move of that many.
func move_some(grid_kind: StringName, index: int) -> void:
	var inventory := _inventory(grid_kind)
	var stack := inventory.stack_at(index) if inventory != null else null
	if stack == null:
		return
	if stack.count <= 1:
		_transfer(grid_kind, index, 1, -1)
		return
	var title := "Take how many?" if grid_kind == SlotPayload.KIND_STASH else "Deposit how many?"
	Overlay.quantity_picker(stack.count, func(count: int) -> void: _picked(grid_kind, index, count),
			{"title": title, "icon": stack.def.icon, "label": ItemText.name_with_count(stack.def, stack.count)})


## Addition: [Deposit all] (4.12) with its report.
func deposit_all() -> String:
	var report := ItemCommands.deposit_all(ctx, _deposit_all)
	refresh()
	return report


## Addition: moves the keyboard cursor one cell by [param direction] over the two grids.
func move_cursor(direction: Vector2i) -> void:
	var cell := _cell()
	var columns := STASH_COLUMNS if _cursor_grid == SlotPayload.KIND_STASH else BAG_COLUMNS
	var target := cell + direction
	if _cursor_grid == SlotPayload.KIND_STASH and target.x >= STASH_COLUMNS:
		_cursor_grid = SlotPayload.KIND_BAG
		target = Vector2i(0, mini(cell.y, _rows(SlotPayload.KIND_BAG) - 1))
	elif _cursor_grid == SlotPayload.KIND_BAG and target.x < 0:
		_cursor_grid = SlotPayload.KIND_STASH
		target = Vector2i(STASH_COLUMNS - 1, mini(cell.y, _rows(SlotPayload.KIND_STASH) - 1))
	else:
		target.x = clampi(target.x, 0, columns - 1)
		target.y = clampi(target.y, 0, _rows(_cursor_grid) - 1)
	set_cursor(_cursor_grid, _index_of(_cursor_grid, target))


## Addition: puts the cursor on slot [param index] of [param grid_kind] (KIND_STASH or KIND_BAG).
func set_cursor(grid_kind: StringName, index: int) -> void:
	_cursor_grid = grid_kind
	var count := _grid(grid_kind).slot_count()
	_cursor_index = clampi(index, 0, maxi(0, count - 1))
	_apply_cursor(true)


## Addition: the cursor ({grid, index}).
func cursor() -> Dictionary:
	return {"grid": _cursor_grid, "index": _cursor_index}


## Addition: the stash grid.
func stash_grid() -> ItemGrid:
	return _stash_grid


## Addition: the bag grid.
func bag_grid() -> ItemGrid:
	return _bag_grid


## Addition: the footer pair (keys, mouse); the key hints name the live bindings ([constant FOOTER_KEYS] with the
## default keys, UI_DESIGN 6.10).
func footers() -> PackedStringArray:
	var keys := "%s MOVE · %s SOME · SHIFT+%s CARRY · %s TABS" % [DungeonWindow.key_text(&"confirm", "ENTER"),
			DungeonWindow.key_text(&"slot_split", "/"), DungeonWindow.arrows_text(),
			DungeonWindow.key_text(&"next_tab", "CTRL+TAB")]
	return PackedStringArray([keys, FOOTER_MOUSE])


## Addition: the tab's state around targeting.
func save_state() -> Dictionary:
	return {"grid": _cursor_grid, "index": _cursor_index}


## Addition: restores [method save_state].
func restore_state(state: Dictionary) -> void:
	_cursor_grid = state.get("grid", _cursor_grid)
	_cursor_index = int(state.get("index", _cursor_index))
	_apply_cursor(false)


## Addition: the window gained or lost the keyboard.
func on_focus_changed() -> void:
	_apply_cursor(false)


## Addition: the tab was hidden.
func on_hidden() -> void:
	pass


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_stash_label = _label("STASH 0/50", &"MicroBoldLabel", Rect2(0, 4, 76, 13))
	_label("Shared by all your characters", &"MutedLabel", Rect2(80, 1, 190, 15))
	_bag_label = _label("BAG 0/25", &"MicroBoldLabel", Rect2(276, 4, 60, 13))
	_deposit_all = PixelButton.new("Deposit all", &"ActionButton")
	_deposit_all.position = Vector2(392, 0)
	_deposit_all.size = Vector2(72, 21)
	_deposit_all.custom_minimum_size = Vector2(72, 21)
	_deposit_all.confirmed.connect(func() -> void: deposit_all())
	add_child(_deposit_all)
	_stash_grid = _make_grid(STASH_COLUMNS, SlotPayload.KIND_STASH, false, STASH_ORIGIN)
	_stash_grid.set_slot_count(50)
	_bag_grid = _make_grid(BAG_COLUMNS, SlotPayload.KIND_BAG, true, BAG_ORIGIN)
	_bag_grid.set_slot_count(25)
	var strip := PanelContainer.new()
	strip.theme_type_variation = &"StashModeStrip"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.position = Vector2(276, 221)
	strip.size = Vector2(188, 30)
	strip.custom_minimum_size = Vector2(188, 30)
	var lines := VBoxContainer.new()
	lines.theme_type_variation = &"StackColumn"
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(lines)
	var mode := Label.new()
	# UI_DESIGN 4.12 draws it in micro bold accent; the theme has no such variation yet (requested from M4), so the
	# accent body label carries the colour.
	mode.theme_type_variation = &"AccentLabel"
	mode.text = "STASH MODE"
	mode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(mode)
	var hint := Label.new()
	hint.theme_type_variation = &"MicroLabel"
	hint.uppercase = true
	hint.text = "Click: move a stack · Shift: some"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(hint)
	add_child(strip)
	# The notice wraps inside a 188-px column: a container fixes the width (a free Label grows to its one-line width
	# when the theme arrives).
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.position = Vector2(276, 259)
	column.size = Vector2(188, 60)
	add_child(column)
	var notice := Label.new()
	notice.theme_type_variation = &"MutedLabel"
	notice.text = SAVE_NOTICE
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.custom_minimum_size = Vector2(188, 0)
	column.add_child(notice)


# UI_DESIGN 18.4 (DECISIONS HL7): a stash of more than [constant STASH_ROWS] rows (the vault's 70 slots) moves its grid
# into a PixelScroll of the 8-row grid's rect, the bar in the 8 px before the bag; a smaller stash keeps the plain grid.
func _fit_stash(capacity: int) -> void:
	if _stash_scroll != null or capacity <= STASH_COLUMNS * STASH_ROWS:
		return
	var pitch := _stash_grid.slot_size + _stash_grid.gap
	_stash_scroll = PixelScroll.new()
	_stash_scroll.position = STASH_ORIGIN
	_stash_scroll.size = Vector2(STASH_COLUMNS * pitch + 6, STASH_ROWS * pitch - _stash_grid.gap)
	remove_child(_stash_grid)
	_stash_grid.position = Vector2.ZERO
	_stash_scroll.add_child(_stash_grid)
	add_child(_stash_scroll)


## Addition (UI_DESIGN 18.4): the stash grid's scroll area, or null while the stash fits the grid.
func stash_scroll() -> PixelScroll:
	return _stash_scroll


func _make_grid(columns: int, kind: StringName, letters: bool, origin: Vector2) -> ItemGrid:
	var grid := ItemGrid.new()
	grid.columns = columns
	grid.drag_kind = kind
	grid.show_letters = letters
	grid.position = origin
	grid.drop_filter = _filter.bind(kind)
	grid.tooltip_provider = _tooltip.bind(kind)
	grid.slot_clicked.connect(_on_clicked.bind(kind))
	grid.slot_context_requested.connect(_on_context.bind(kind))
	grid.slot_dropped.connect(_on_dropped.bind(kind))
	grid.slot_drop_refused.connect(_on_refused.bind(kind))
	add_child(grid)
	return grid


func _label(text: String, variation: StringName, rect: Rect2) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = rect.position
	label.size = rect.size
	add_child(label)
	return label


# --- Behaviour -----------------------------------------------------------------------------------------------------


func _filter(payload: SlotPayload, index: int, kind: StringName) -> String:
	return ItemCommands.drag_refusal(ctx, payload, kind, index)


func _tooltip(index: int, kind: StringName) -> TooltipContent:
	var inventory := _inventory(kind)
	var stack := inventory.stack_at(index) if inventory != null else null
	if stack == null:
		return null
	var context := ItemTooltips.CONTEXT_STASH if kind == SlotPayload.KIND_STASH else ItemTooltips.CONTEXT_BAG_IN_STASH
	var content := ItemTooltips.build(stack.def, _run(), stack.count, context, stack.uid)
	return window.placed(content) if window != null else content


func _on_clicked(index: int, shift_held: bool, kind: StringName) -> void:
	set_cursor(kind, index)
	if shift_held:
		move_some(kind, index)
	else:
		move_whole(kind, index)


func _on_context(index: int, at: Vector2, kind: StringName) -> void:
	set_cursor(kind, index)
	_open_menu(kind, index, at, false)


func _open_menu(kind: StringName, index: int, at: Vector2, from_keys: bool) -> void:
	var entries := ItemCommands.stash_entries(ctx, index) if kind == SlotPayload.KIND_STASH \
			else ItemCommands.bag_in_stash_entries(ctx, index)
	if entries.is_empty():
		return
	var source := _grid(kind).slot(index)
	var anchor := at
	if from_keys and source != null and source.is_inside_tree():
		anchor = (source.get_global_transform_with_canvas() * Vector2(source.size.x, 0.0)).round()
	Overlay.context_menu(anchor, entries, source, from_keys)


func _on_dropped(index: int, payload: SlotPayload, kind: StringName) -> void:
	ItemCommands.perform_drop(ctx, payload, kind, index, _grid(kind).slot(index))
	refresh()


func _on_refused(_index: int, _payload: SlotPayload, reason: String, _kind: StringName) -> void:
	if ctx != null:
		ctx.reject(reason, null)


func _picked(kind: StringName, index: int, count: int) -> void:
	if count > 0:
		_transfer(kind, index, count, -1)


# One transfer across (free): deposit from the bag, take from the stash. A refusal shakes the grid that could not take
# it ("The stash is full (50/50).", "Your bag is full.").
func _transfer(from_kind: StringName, index: int, count: int, to_slot: int) -> void:
	var reason := ""
	if from_kind == SlotPayload.KIND_STASH:
		reason = ItemCommands.take(ctx, index, count, to_slot, null)
		if not reason.is_empty():
			_bag_grid.shake_all()
	else:
		reason = ItemCommands.deposit(ctx, index, count, to_slot, null)
		if not reason.is_empty():
			_stash_grid.shake_all()
	refresh()


# Shift + a direction carries the cursor's item inside its grid (a move or swap; free).
func _carry(direction: Vector2i) -> void:
	var cell := _cell()
	var target := cell + direction
	var columns := STASH_COLUMNS if _cursor_grid == SlotPayload.KIND_STASH else BAG_COLUMNS
	if target.x < 0 or target.x >= columns or target.y < 0 or target.y >= _rows(_cursor_grid):
		return
	var to := _index_of(_cursor_grid, target)
	if to >= _grid(_cursor_grid).slot_count():
		return
	var inventory := _inventory(_cursor_grid)
	if inventory.stack_at(_cursor_index) != null:
		var reason := ctx.run.stash_move(_cursor_index, to) if _cursor_grid == SlotPayload.KIND_STASH \
				else ctx.run.bag_move(_cursor_index, to)
		if not reason.is_empty():
			ctx.reject(reason, _grid(_cursor_grid).slot(_cursor_index))
			return
	_cursor_index = to
	if ctx.windows != null:
		ctx.windows.refresh_all()
	else:
		refresh()
	_apply_cursor(true)


func _apply_cursor(show_tip: bool) -> void:
	var focused := window != null and window.keyboard_focused and is_visible_in_tree()
	_stash_grid.set_cursor(_cursor_index if focused and _cursor_grid == SlotPayload.KIND_STASH else -1,
			show_tip and _cursor_grid == SlotPayload.KIND_STASH)
	if _stash_scroll != null and _cursor_grid == SlotPayload.KIND_STASH:
		_stash_scroll.keep_visible(_stash_grid.slot(_cursor_index))
	_bag_grid.set_cursor(_cursor_index if focused and _cursor_grid == SlotPayload.KIND_BAG else -1,
			show_tip and _cursor_grid == SlotPayload.KIND_BAG)


func _cell() -> Vector2i:
	var columns := STASH_COLUMNS if _cursor_grid == SlotPayload.KIND_STASH else BAG_COLUMNS
	return Vector2i(_cursor_index % columns, floori(float(_cursor_index) / columns))


func _index_of(kind: StringName, cell: Vector2i) -> int:
	var columns := STASH_COLUMNS if kind == SlotPayload.KIND_STASH else BAG_COLUMNS
	return mini(cell.y * columns + cell.x, _grid(kind).slot_count() - 1)


func _rows(kind: StringName) -> int:
	var columns := STASH_COLUMNS if kind == SlotPayload.KIND_STASH else BAG_COLUMNS
	return ceili(float(_grid(kind).slot_count()) / columns)


func _grid(kind: StringName) -> ItemGrid:
	return _stash_grid if kind == SlotPayload.KIND_STASH else _bag_grid


func _inventory(kind: StringName) -> Inventory:
	var run := _run()
	if run == null:
		return null
	if kind == SlotPayload.KIND_STASH:
		return run.stash
	return run.player.inventory if run.player != null else null


func _run() -> RunSession:
	return ctx.run if ctx != null else null
