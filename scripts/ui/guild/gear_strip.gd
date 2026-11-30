class_name GearStrip
extends Panel
## The member sheet's bag and stash strip (UI_DESIGN 13.6, phase 3; DECISIONS GU26's phase-3 note): the hero's bag and
## the shared stash as two one-row ItemGrids that scroll sideways, each with its caption ("ARIA'S BAG" over "9/25",
## "STASH" over "34/50 · SHARED"). Its slots are the sources of drags onto the member's slots and belt; a click chooses
## a slot (the selection), a double click or the sheet's Enter asks to equip it. It shows copies built from the save's
## records and changes nothing itself: the Guild screen runs the command and refreshes it.

## The player asked to equip the item in [param source] ("bag" or "stash") slot [param index] on the shown member.
signal equip_requested(source: StringName, index: int)

## Proposed: the caption column's width.
const LABEL_WIDTH := 104
## Proposed: one row's height (the 36-px slots and the 6-px scroll bar).
const ROW_HEIGHT := 42
## The refusal of a drop onto the strip itself.
const DROP_HERE_REASON := "Drag it onto a slot or the belt."

var _bag: Inventory
var _stash: Inventory
var _captions: Dictionary = {}
var _counts: Dictionary = {}
var _scrolls: Dictionary = {}
var _grids: Dictionary = {}
var _selection: Dictionary = {"source": &"", "index": -1}
## Addition (milestone 22 step 4, UI_DESIGN 34.11): the member the strip's item tooltips are measured against
## (GuildScreen.member_wearer: its base attributes, level and name); {} for nobody.
var wearer: Dictionary = {}


func _init() -> void:
	theme_type_variation = &"InsetPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for source: StringName in [RosterOps.SOURCE_BAG, RosterOps.SOURCE_STASH]:
		_captions[source] = _label(&"MicroLabel")
		_counts[source] = _label(&"MicroDimLabel")
		var scroll := PixelScroll.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		add_child(scroll)
		_scrolls[source] = scroll
		var row := ItemGrid.new()
		row.drag_kind = SlotPayload.KIND_BAG if source == RosterOps.SOURCE_BAG else SlotPayload.KIND_STASH
		row.drop_filter = func(_payload: SlotPayload, _index: int) -> String: return DROP_HERE_REASON
		row.tooltip_provider = _tooltip.bind(source)
		row.slot_clicked.connect(func(index: int, _shift: bool) -> void: select(source, index))
		row.slot_double_clicked.connect(func(index: int) -> void:
			select(source, index)
			equip_selection())
		scroll.add_child(row)
		_grids[source] = row


## Shows [param bag_records] (the hero [param hero_name]'s bag) and [param stash_records] within [param limits]; a
## selection whose slot is now empty is dropped.
func show_items(hero_name: String, bag_records: Array, stash_records: Array, limits: InventoryLimits) -> void:
	var bag_slots := limits.bag_slots if limits != null else 25
	var stash_slots := limits.stash_slots if limits != null else 50
	_dispose_inventories()
	_bag = Inventory.new(bag_slots)
	_bag.from_records(bag_records, DB.get_def)
	_stash = Inventory.new(stash_slots)
	_stash.from_records(stash_records, DB.get_def)
	for source: StringName in [RosterOps.SOURCE_BAG, RosterOps.SOURCE_STASH]:
		var inventory := _inventory(source)
		var row := _grids[source] as ItemGrid
		row.columns = inventory.capacity
		row.bind(inventory, false)
	(_captions[RosterOps.SOURCE_BAG] as Label).text = "%s'S BAG" % hero_name.to_upper()
	(_counts[RosterOps.SOURCE_BAG] as Label).text = "%d/%d" % [_bag.used_slots(), bag_slots]
	(_captions[RosterOps.SOURCE_STASH] as Label).text = "STASH"
	(_counts[RosterOps.SOURCE_STASH] as Label).text = "%d/%d · SHARED" % [_stash.used_slots(), stash_slots]
	var chosen := _inventory(_selection["source"])
	if chosen == null or chosen.stack_at(int(_selection["index"])) == null:
		_selection = {"source": &"", "index": -1}
	_apply_selection()
	_layout()


## Chooses [param source] slot [param index] (an empty slot clears the selection).
func select(source: StringName, index: int) -> void:
	var inventory := _inventory(source)
	if inventory == null or inventory.stack_at(index) == null:
		_selection = {"source": &"", "index": -1}
	else:
		_selection = {"source": source, "index": index}
	_apply_selection()


## The selection: [code]{"source": StringName, "index": int}[/code] (index -1 = none).
func selection() -> Dictionary:
	return _selection.duplicate()


## Asks to equip the selection; false without one.
func equip_selection() -> bool:
	if int(_selection["index"]) < 0:
		return false
	equip_requested.emit(_selection["source"], int(_selection["index"]))
	return true


## The grid of [param source] (tests).
func grid(source: StringName) -> ItemGrid:
	return _grids.get(source) as ItemGrid


## The captions, bag then stash (tests): "ARIA'S BAG 9/25", "STASH 34/50 · SHARED".
func captions() -> PackedStringArray:
	var out := PackedStringArray()
	for source: StringName in [RosterOps.SOURCE_BAG, RosterOps.SOURCE_STASH]:
		out.append("%s %s" % [(_captions[source] as Label).text, (_counts[source] as Label).text])
	return out


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()
	elif what == NOTIFICATION_PREDELETE:
		_dispose_inventories()


func _layout() -> void:
	var y := 2.0
	for source: StringName in [RosterOps.SOURCE_BAG, RosterOps.SOURCE_STASH]:
		MenuScreen.place(_captions[source], Vector2(8, y + 6), Vector2(LABEL_WIDTH - 12, 11))
		MenuScreen.place(_counts[source], Vector2(8, y + 19), Vector2(LABEL_WIDTH - 12, 11))
		MenuScreen.place(_scrolls[source], Vector2(LABEL_WIDTH, y), Vector2(maxf(0.0, size.x - LABEL_WIDTH - 6),
				ROW_HEIGHT))
		y += ROW_HEIGHT + 2


func _apply_selection() -> void:
	for source: StringName in [RosterOps.SOURCE_BAG, RosterOps.SOURCE_STASH]:
		var row := _grids[source] as ItemGrid
		row.set_cursor(int(_selection["index"]) if _selection["source"] == source else -1, false)


func _inventory(source: StringName) -> Inventory:
	if source == RosterOps.SOURCE_BAG:
		return _bag
	if source == RosterOps.SOURCE_STASH:
		return _stash
	return null


func _tooltip(index: int, source: StringName) -> TooltipContent:
	var inventory := _inventory(source)
	var stack := inventory.stack_at(index) if inventory != null else null
	if stack == null or stack.def == null:
		return null
	return ItemTooltips.build(stack.def, null, stack.count, ItemTooltips.CONTEXT_KIT, 0, "", wearer)


func _label(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	add_child(label)
	return label


func _dispose_inventories() -> void:
	for inventory: Inventory in [_bag, _stash]:
		if inventory != null:
			inventory.dispose()
	_bag = null
	_stash = null
