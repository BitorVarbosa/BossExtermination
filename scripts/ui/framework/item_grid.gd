class_name ItemGrid
extends Control
## A grid of SlotViews bound to an Inventory (ARCHITECTURE §10.1; UI_DESIGN 4.9, 4.12): the bag (5 columns, 25
## slots with the letters a..y) and the stash (7 columns, 50 slots). Slot i sits at (pitch × (i mod columns), pitch ×
## floor(i / columns)) with a 38-px pitch (36-px slots, 2-px gaps); the slot count comes from the inventory's capacity,
## never a constant. The grid refreshes from [signal Inventory.changed], or only when its owner calls
## [method refresh] (bind with follow_changes false: the dungeon windows wait for the replay); positions are stable (an
## item stays where the player put it). It forwards every slot gesture with its index, so the window module decides
## what a click, a drop or a context menu does. Drop rules come from [member drop_filter]; the grid itself knows no
## game rules.

## A slot was left-clicked.
signal slot_clicked(index: int, shift_held: bool)
## A slot was double-clicked.
signal slot_double_clicked(index: int)
## A slot was right-clicked at [param at] (canvas coordinates).
signal slot_context_requested(index: int, at: Vector2)
## The pointer entered or left a slot.
signal slot_hovered(index: int, inside: bool)
## A payload was dropped on a slot (accepted by the filter).
signal slot_dropped(index: int, payload: SlotPayload)
## A payload was released over a slot and refused.
signal slot_drop_refused(index: int, payload: SlotPayload, reason: String)
## A drag started from a slot.
signal slot_drag_started(index: int, payload: SlotPayload)
## A drag from a slot ended.
signal slot_drag_ended(index: int, payload: SlotPayload, successful: bool)

## Slots per row.
@export var columns: int = 5:
	set(value):
		columns = maxi(1, value)
		_layout()
## The slot variation (ItemSlot; EquipSlot for a paperdoll-like grid).
@export var slot_style: StringName = &"ItemSlot"
## The slot side in pixels.
@export var slot_size: int = 36
## The gap between slots.
@export var gap: int = 2
## The payload kind of drags from this grid (SlotPayload.KIND_BAG, KIND_STASH).
@export var drag_kind: StringName = SlotPayload.KIND_BAG
## Whether occupied slots show their letter chip (a + index; the bag's keyboard letters).
@export var show_letters: bool = false

## The bound inventory (null = an empty grid of [method slot_count] slots).
var inventory: Inventory = null
## [code]func(payload: SlotPayload, index: int) -> String[/code]: "" accepts a drop on slot [param index].
var drop_filter: Callable = Callable()
## [code]func(index: int) -> TooltipContent[/code]: a slot's tooltip.
var tooltip_provider: Callable = Callable()
## [code]func(rarity: int) -> Color[/code]: a rarity's frame colour (default: the UiPalette defaults; the window module
## passes GameConfig.rarity.color_for).
var rarity_colors: Callable = Callable()

var _slots: Array[SlotView] = []
var _fallback_count: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


## Binds the grid to [param target] (one slot per capacity) and shows it; null unbinds. With [param follow_changes]
## the grid refreshes on every [signal Inventory.changed]; without, it keeps the inventory and shows it only when the
## owner calls [method refresh]: the windows do this, so a round's pickups and drinks appear when the replay shows
## them (at the batch's end) rather than when the simulation resolved them (FILE_MANIFEST contract 7, UI_DESIGN P1).
func bind(target: Inventory, follow_changes: bool = true) -> void:
	if inventory != null and inventory.changed.is_connected(refresh):
		inventory.changed.disconnect(refresh)
	inventory = target
	if inventory != null and follow_changes:
		inventory.changed.connect(refresh)
	_rebuild(inventory.capacity if inventory != null else _fallback_count)
	refresh()


## Whether the grid refreshes by itself on [signal Inventory.changed] (see [method bind]).
func follows_changes() -> bool:
	return inventory != null and inventory.changed.is_connected(refresh)


## Shows [param count] empty slots without an inventory (character creation previews, the gallery).
func set_slot_count(count: int) -> void:
	_fallback_count = maxi(0, count)
	if inventory == null:
		_rebuild(_fallback_count)


## The number of slots.
func slot_count() -> int:
	return _slots.size()


## The slot at [param index] (null out of range).
func slot(index: int) -> SlotView:
	return _slots[index] if index >= 0 and index < _slots.size() else null


## Every slot, in index order.
func slots() -> Array[SlotView]:
	return _slots.duplicate()


## The letter of slot [param index] ("a" for 0; UI_DESIGN 4.9: a letter is a slot).
static func letter_for(index: int) -> String:
	return String.chr(97 + index) if index >= 0 and index < 26 else ""


## The top-left of slot [param index] inside the grid.
func slot_position(index: int) -> Vector2:
	var pitch := slot_size + gap
	return Vector2(pitch * (index % columns), pitch * floori(float(index) / columns))


## Re-reads every slot from the inventory.
func refresh() -> void:
	for i in _slots.size():
		var view := _slots[i]
		var stack: ItemStack = inventory.stack_at(i) if inventory != null else null
		if stack == null or stack.def == null:
			view.clear_item()
			view.key_text = ""
			continue
		view.item_icon = stack.def.icon
		view.count = stack.count
		view.level = stack.def.plus()
		view.item_uid = stack.uid
		view.item_def = stack.def
		view.rarity_color = _rarity(int(stack.def.rarity))
		view.key_text = letter_for(i) if show_letters else ""
	_refresh_tooltip_owner()


## Moves the keyboard cursor to [param index] (-1 = none) and shows that slot's tooltip at once. The slot the cursor
## leaves hides its tooltip (UI_DESIGN 5.4), so an empty slot under the cursor, which has none to show, never sits
## beside the old item's tooltip.
func set_cursor(index: int, show_tip: bool = true) -> void:
	var overlay := OverlayRef.get_overlay()
	for i in _slots.size():
		var view := _slots[i]
		if view.selected and i != index and overlay != null:
			overlay.hide_tooltip(view)
		view.selected = i == index
	if show_tip and index >= 0 and index < _slots.size():
		_slots[index].show_tooltip(true)


## The keyboard cursor's slot (-1 = none).
func cursor_index() -> int:
	for i in _slots.size():
		if _slots[i].selected:
			return i
	return -1


## Shakes every slot (a refused transfer into this grid, UI_DESIGN 4.12).
func shake_all() -> void:
	for view: SlotView in _slots:
		view.shake()


func _rebuild(count: int) -> void:
	if count == _slots.size():
		return
	for view: SlotView in _slots:
		remove_child(view)
		view.queue_free()
	_slots.clear()
	for i in count:
		var view := SlotView.new(slot_style)
		view.slot_index = i
		view.drag_kind = drag_kind
		view.accepts_drops = true
		view.custom_minimum_size = Vector2(slot_size, slot_size)
		view.size = Vector2(slot_size, slot_size)
		view.drop_filter = _filter_for.bind(i)
		view.tooltip_provider = _tooltip_for.bind(i)
		view.clicked.connect(_on_clicked.bind(i))
		view.double_clicked.connect(_on_double_clicked.bind(i))
		view.context_requested.connect(_on_context.bind(i))
		view.hovered.connect(_on_hovered.bind(i))
		view.dropped.connect(_on_dropped.bind(i))
		view.drop_refused.connect(_on_refused.bind(i))
		view.drag_started.connect(_on_drag_started.bind(i))
		view.drag_ended.connect(_on_drag_ended.bind(i))
		add_child(view)
		_slots.append(view)
	_layout()


func _layout() -> void:
	var rows := ceili(float(_slots.size()) / columns) if not _slots.is_empty() else 0
	var pitch := slot_size + gap
	custom_minimum_size = Vector2(maxi(0, columns * pitch - gap), maxi(0, rows * pitch - gap))
	for i in _slots.size():
		_slots[i].position = slot_position(i)
		_slots[i].size = Vector2(slot_size, slot_size)


func _rarity(rarity: int) -> Color:
	if rarity_colors.is_valid():
		return rarity_colors.call(rarity)
	return UiPalette.rarity(rarity)


func _filter_for(payload: SlotPayload, _target: SlotView, index: int) -> String:
	if not drop_filter.is_valid():
		return ""
	return str(drop_filter.call(payload, index))


func _tooltip_for(index: int) -> Variant:
	if not tooltip_provider.is_valid():
		return null
	return tooltip_provider.call(index)


## Refreshes the tooltip of the slot that shows or awaits one (SlotView.refresh_tooltip builds nothing for the others).
func _refresh_tooltip_owner() -> void:
	for view: SlotView in _slots:
		view.refresh_tooltip()


func _on_clicked(shift_held: bool, index: int) -> void:
	slot_clicked.emit(index, shift_held)


func _on_double_clicked(index: int) -> void:
	slot_double_clicked.emit(index)


func _on_context(at: Vector2, index: int) -> void:
	slot_context_requested.emit(index, at)


func _on_hovered(inside: bool, index: int) -> void:
	slot_hovered.emit(index, inside)


func _on_dropped(payload: SlotPayload, index: int) -> void:
	slot_dropped.emit(index, payload)


func _on_refused(payload: SlotPayload, reason: String, index: int) -> void:
	slot_drop_refused.emit(index, payload, reason)


func _on_drag_started(payload: SlotPayload, index: int) -> void:
	slot_drag_started.emit(index, payload)


func _on_drag_ended(payload: SlotPayload, successful: bool, index: int) -> void:
	slot_drag_ended.emit(index, payload, successful)
