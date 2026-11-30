class_name BagTab
extends CharacterTab
## The Bag tab (UI_DESIGN 4.9, 5.6.1, 6.6; DECISIONS G20-G23, G25, P4): the ten paperdoll slots around the 3× doll, the
## 5×5 bag with stable lettered slots, the caption (words before icons), the stat list with the equip preview and the
## try-on, every drag of 6.6, the context menus and the keyboard cursor over one 7×5 grid. Turn actions go through
## PlayerInput (ItemCommands); moves, splits and sorts are free RunSession commands.
##
## Layout (content-relative, 376×372; 4.9): "WORN" and the bag header on top, the paperdoll columns at x 0 and 140
## with the doll between them, the bag grid at (188, 25), the two-line caption at y 221, the stat list at y 257 (one
## stat a row in two columns, DECISIONS UL21), the stash-mode strip at y 323 during a stash session. The grid follows
## the bag only when the window refreshes (ItemGrid.bind(bag, false)), so a round's pickups appear when the replay
## shows them (contract 7).

## The paperdoll's left column, top to bottom (the character's right side: the doll faces the viewer).
const LEFT_COLUMN: Array[int] = [Enums.EquipSlot.HEAD, Enums.EquipSlot.CAPE, Enums.EquipSlot.RIGHT_HAND,
	Enums.EquipSlot.GLOVES, Enums.EquipSlot.RIGHT_RING]
## The paperdoll's right column, top to bottom.
const RIGHT_COLUMN: Array[int] = [Enums.EquipSlot.NECKLACE, Enums.EquipSlot.CHEST, Enums.EquipSlot.LEFT_HAND,
	Enums.EquipSlot.BOOTS, Enums.EquipSlot.LEFT_RING]
## The x of the two paperdoll columns.
const COLUMN_X: Array[int] = [0, 140]
## The slot pitch (36-px slots, 2-px gaps).
const PITCH := 38
## The y of the first paperdoll row and of the bag grid.
const GRID_Y := 25
## The bag grid's origin.
const BAG_ORIGIN := Vector2(188, 25)
## The doll (3× the 32-px paperdoll).
const DOLL_RECT := Rect2(40, 71, 96, 96)
## The caption's two lines.
const CAPTION_RECT := Rect2(0, 221, 376, 30)
## The stat list: one stat a row, in two columns (DECISIONS UL21, the user's third list of 2026-11-14: "the attributes
## should be displayed as a vertical list instead of 2 lines, kind of like we do it in the main menu gear screen").
const STRIP_RECT := Rect2(0, 257, 376, 60)
## The stat list's row pitch.
const STRIP_STEP := 15
## The stat list's rows a column holds: HP, MP, Attack, Crit in the first, STR, DEX, INT in the second.
const STRIP_ROWS := 4
## The x of the stat list's two columns (the second under the bag grid).
const STRIP_COLUMN_X: Array[int] = [0, 188]
## The stash-mode strip (during a stash session).
const STASH_STRIP_RECT := Rect2(0, 323, 376, 21)
## The keyboard grid: paperdoll column 0, paperdoll column 1, then bag columns 0-4 (4.9).
const CURSOR_COLUMNS := 7
## The keyboard grid's rows.
const CURSOR_ROWS := 5
## The try-on layer's alpha (4.9).
const TRY_ON_ALPHA := 0.6
## The alpha of the paperdoll slots an equippable cannot take while it is dragged (4.9).
const DIM_ALPHA := 0.4
## The footer while the window has the keyboard.
const FOOTER_KEYS := "ENTER USE · SHIFT+ENTER MORE · DEL DROP · CTRL+1-9 BAR"
## The footer otherwise.
const FOOTER_MOUSE := "DOUBLE-CLICK USE · RIGHT-CLICK MORE · DRAG TO MOVE"
## The caption's second line when nothing is hovered or under the cursor (4.9: the footer's mouse hints).
const IDLE_HINT := "Double-click: use · right-click: more · drag: move."
## The content's width (4.9: 376×372).
const CONTENT_WIDTH := 376.0
## The [Sort] button's size in 4.9's table (the 48-px button minimum of 9.7 widens it).
const SORT_SIZE := Vector2(41, 21)

var _paperdoll: Dictionary = {}
var _grid: ItemGrid
var _doll: DollView
var _bag_label: Label
var _gold_label: Label
var _sort_button: PixelButton
var _caption_cap: KeyCap
var _caption_title: RichTextLabel
var _caption_summary: Label
# The stat list's rows: HP, MP, Attack, Crit, STR, DEX, INT (DECISIONS UL21).
var _stat_rows: Array[RichTextLabel] = []
var _stash_strip: PanelContainer
var _stash_strip_label: Label
var _cursor: Vector2i = Vector2i(2, 0)
var _hover_kind: StringName = &""
var _hover_index: int = -1
var _drag: SlotPayload = null
var _known: Dictionary = {}
var _previewing: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_build()


func _notification(what: int) -> void:
	# The [Sort] button gets its themed minimum only in the tree (READY); a later theme change is followed once the
	# button has caught up.
	match what:
		NOTIFICATION_READY:
			_align_sort()
		NOTIFICATION_THEME_CHANGED:
			if is_node_ready():
				_align_sort.call_deferred()


## Proposed: Binds the tab.
func bind(context: DungeonContext) -> void:
	ctx = context
	var hero := _hero()
	if hero != null:
		_grid.bind(hero.inventory, false)
		if ctx.run.game != null and ctx.run.game.rarity != null:
			_grid.rarity_colors = ctx.run.game.rarity.color_for
		_doll.set_from_entity(hero)
	remember_items()
	refresh()


## Proposed: Rebuilds the tab from the run.
func refresh() -> void:
	var hero := _hero()
	if hero == null or hero.inventory == null:
		return
	var bag := hero.inventory
	_bag_label.text = "BAG %d/%d" % [bag.used_slots(), bag.capacity]
	_bag_label.theme_type_variation = &"ThreatChip" if bag.is_full() else &"MicroBoldLabel"
	_gold_label.text = "Gold %d" % _gold(hero)
	_grid.refresh()
	var pips := bool(Settings.get_value(Settings.RARITY_PIPS))
	for i in _grid.slot_count():
		var stack := bag.stack_at(i)
		_grid.slot(i).is_new = stack != null and not _known.has(stack.uid)
		_grid.slot(i).rarity_pips = rarity_pips(stack.def if stack != null else null, pips)
	for slot: int in _paperdoll:
		_refresh_paperdoll_slot(slot)
		# 5.4: a shown tooltip is rebuilt in place (the grid does it for the bag slots).
		(_paperdoll[slot] as SlotView).refresh_tooltip()
	_stash_strip.visible = ctx.run.stash_open
	if _stash_strip.visible:
		_stash_strip_label.text = stash_strip_text()
	_update_feedback()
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
			set_cursor(Vector2i(clampi(_cursor.x + direction.x, 0, CURSOR_COLUMNS - 1),
					clampi(_cursor.y + direction.y, 0, CURSOR_ROWS - 1)))
		return true
	var index := DungeonWindow.assign_index(action)
	if index >= 0:
		var stack := _cursor_stack()
		if stack != null:
			ItemCommands.put_on_hotbar(ctx, index, stack.def)
		return true
	match action:
		&"confirm":
			activate_cursor()
			return true
		&"item_menu":
			open_menu_at_cursor()
			return true
		&"slot_drop":
			var stack := _cursor_stack()
			if stack != null:
				ItemCommands.drop(ctx, stack.uid, true, cursor_control())
			return true
		&"slot_split":
			var bag_slot := cursor_bag_slot()
			if bag_slot >= 0 and _hero().inventory.stack_at(bag_slot) != null:
				ItemCommands.split(ctx, bag_slot, -1, cursor_control())
			return true
		&"list_sort":
			ItemCommands.sort_bag(ctx)
			return true
	return false


## Addition: puts the keyboard cursor on cell [param cell] of the 7×5 grid (shows that slot's tooltip at once while the
## window has the keyboard).
func set_cursor(cell: Vector2i) -> void:
	_cursor = Vector2i(clampi(cell.x, 0, CURSOR_COLUMNS - 1), clampi(cell.y, 0, CURSOR_ROWS - 1))
	var stack := _cursor_stack()
	if stack != null:
		_known[stack.uid] = true
		var view := cursor_control() as SlotView
		if view != null:
			view.is_new = false
	_apply_cursor(true)
	_update_feedback()


## Addition: the keyboard cursor's cell.
func cursor() -> Vector2i:
	return _cursor


## Addition: the bag slot under the cursor, or -1 on the paperdoll.
func cursor_bag_slot() -> int:
	if _cursor.x < 2:
		return -1
	return _cursor.y * 5 + (_cursor.x - 2)


## Addition: the equipment slot under the cursor, or -1 on the bag.
func cursor_equip_slot() -> int:
	if _cursor.x == 0:
		return LEFT_COLUMN[_cursor.y]
	if _cursor.x == 1:
		return RIGHT_COLUMN[_cursor.y]
	return -1


## Addition: the slot control under the cursor.
func cursor_control() -> Control:
	var equip := cursor_equip_slot()
	if equip >= 0:
		return _paperdoll[equip]
	return _grid.slot(cursor_bag_slot())


## Addition: Enter (4.9): the default action of the bag item under the cursor; on a paperdoll slot, take it off.
func activate_cursor() -> void:
	var equip := cursor_equip_slot()
	if equip >= 0:
		if _hero().equipment.item_in(_hero().equipment.holder_slot(equip)) != null:
			ItemCommands.unequip(ctx, _hero().equipment.holder_slot(equip), cursor_control())
		return
	var stack := _cursor_stack()
	if stack != null:
		ItemCommands.default_action(ctx, stack.uid, cursor_control())


## Addition: Shift+Enter or the Menu key: the context menu beside the cursor's slot, its default entry selected.
func open_menu_at_cursor() -> void:
	var control := cursor_control()
	var at := Vector2.ZERO
	if control != null and control.is_inside_tree():
		at = (control.get_global_transform_with_canvas() * Vector2(control.size.x, 0.0)).round()
	var equip := cursor_equip_slot()
	var entries := ItemCommands.equipped_entries(ctx, equip) if equip >= 0 \
			else ItemCommands.bag_entries(ctx, cursor_bag_slot())
	if not entries.is_empty():
		Overlay.context_menu(at, entries, control, true)


## Addition: the rarity pips of [param def] when the setting [param shown] is on (1-5, UI_DESIGN 3.5 "Rarity pips";
## colour never carries meaning alone, 9.2), else 0.
static func rarity_pips(def: ItemDef, shown: bool) -> int:
	return int(def.rarity) + 1 if shown and def != null else 0


## Addition: the bag grid.
func grid() -> ItemGrid:
	return _grid


## Addition: the paperdoll slot view of [param slot] (an Enums.EquipSlot value).
func equip_slot(slot: int) -> SlotView:
	return _paperdoll.get(slot)


## Addition: the doll.
func doll() -> DollView:
	return _doll


## Addition: the caption's two lines as plain text (tests, screenshots).
func caption_text() -> PackedStringArray:
	return PackedStringArray([_caption_title.get_parsed_text(), _caption_summary.text])


## Addition: the stat list as the two lines it once was, plain text: "HP 55/55 · MP 19/19 · Attack 7" and
## "STR 7.2 · DEX 6.6 · INT 9 · Crit 11.6%".
func strip_text() -> PackedStringArray:
	var rows := stat_rows_text()
	if rows.size() < 7:
		return PackedStringArray(["", ""])
	return PackedStringArray([UiFormat.SEPARATOR.join(rows.slice(0, 3)),
			UiFormat.SEPARATOR.join(PackedStringArray([rows[4], rows[5], rows[6], rows[3]]))])


## Addition (DECISIONS UL21; tests): the stat list's rows as shown, plain: HP, MP, Attack, Crit, STR, DEX, INT.
func stat_rows_text() -> PackedStringArray:
	var out := PackedStringArray()
	for row: RichTextLabel in _stat_rows:
		out.append(StatIcons.plain(row.get_parsed_text()))
	return out


## Addition: forgets the new-item dots: every item in the bag now counts as seen (the window closed, 4.9).
func remember_items() -> void:
	var hero := _hero()
	if hero == null or hero.inventory == null:
		return
	for stack: ItemStack in hero.inventory.stacks():
		_known[stack.uid] = true


## Addition: the hover the caption, the try-on and the stat strip follow (tests and screenshots set it directly).
func set_hover(kind: StringName, index: int) -> void:
	_hover_kind = kind
	_hover_index = index
	if kind == SlotPayload.KIND_BAG:
		var stack := _hero().inventory.stack_at(index) if _hero() != null else null
		if stack != null:
			_known[stack.uid] = true
	_update_feedback()


## Addition: the footer pair (keys, mouse) of this tab; the key hints name the live bindings ([constant FOOTER_KEYS]
## with the default keys, UI_DESIGN 6.10).
func footers() -> PackedStringArray:
	var keys := "%s USE · %s MORE · %s DROP · %s BAR" % [DungeonWindow.key_text(&"confirm", "ENTER"),
			DungeonWindow.key_text(&"item_menu", "SHIFT+ENTER"), DungeonWindow.key_text(&"slot_drop", "DEL"),
			DungeonWindow.assign_range_text()]
	return PackedStringArray([keys, FOOTER_MOUSE])


## Addition: the tab's state around targeting (7.10).
func save_state() -> Dictionary:
	return {"cursor": _cursor}


## Addition: restores [method save_state].
func restore_state(state: Dictionary) -> void:
	if state.has("cursor"):
		_cursor = state["cursor"]
		_apply_cursor(false)


## Addition: the window gained or lost the keyboard: the cursor shows only while it has it.
func on_focus_changed() -> void:
	_apply_cursor(false)
	_update_feedback()


## Addition: the tab is hidden or shown (a tab switch, the window closing): previews end.
func on_hidden() -> void:
	_hover_kind = &""
	_hover_index = -1
	_drag = null
	_update_feedback()


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	var worn := _label("WORN", &"SectionHeader", Rect2(0, 4, 120, 13))
	worn.uppercase = true
	# "BAG 6/25" then "Gold 37" 8 px after it (UI_DESIGN 4.9 places the gold at x 245 for "BAG 6/25"; a wider count
	# pushes it right instead of overlapping); centred lines put the capitals of both fonts on one baseline.
	var counts := HBoxContainer.new()
	counts.theme_type_variation = &"ButtonRow"
	counts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counts.position = Vector2(188, 2)
	counts.size = Vector2(140, 15)
	add_child(counts)
	_bag_label = Label.new()
	_bag_label.theme_type_variation = &"MicroBoldLabel"
	_bag_label.text = "BAG 0/25"
	_bag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	counts.add_child(_bag_label)
	_gold_label = Label.new()
	_gold_label.theme_type_variation = &"GoldLabel"
	_gold_label.text = "Gold 0"
	_gold_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gold_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# DECISIONS UL4 as amended (the user's second list): the purse behind the coin.
	var coin := StatIcons.rect(StatIcons.GOLD)
	if coin != null:
		coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		counts.add_child(coin)
	counts.add_child(_gold_label)
	_sort_button = PixelButton.new("Sort", &"ActionButton")
	_sort_button.custom_minimum_size = SORT_SIZE
	_sort_button.confirmed.connect(func() -> void: ItemCommands.sort_bag(ctx))
	add_child(_sort_button)
	_align_sort()
	for column in 2:
		var slots: Array[int] = LEFT_COLUMN if column == 0 else RIGHT_COLUMN
		for row in slots.size():
			var slot: int = slots[row]
			var view := SlotView.new(&"EquipSlot")
			view.position = Vector2(COLUMN_X[column], GRID_Y + PITCH * row)
			view.size = Vector2(36, 36)
			view.slot_index = slot
			view.drag_kind = SlotPayload.KIND_EQUIP
			view.accepts_drops = true
			view.caption = ItemText.slot_caption(slot)
			view.drop_filter = _equip_filter.bind(slot)
			view.tooltip_provider = _equip_tooltip.bind(slot)
			view.hovered.connect(_on_equip_hovered.bind(slot))
			view.clicked.connect(_on_equip_clicked.bind(slot))
			view.double_clicked.connect(_on_equip_double_clicked.bind(slot))
			view.context_requested.connect(_on_equip_context.bind(slot))
			view.dropped.connect(_on_equip_dropped.bind(slot))
			view.drop_refused.connect(_on_refused)
			view.drag_started.connect(_on_drag_started)
			view.drag_ended.connect(_on_drag_ended)
			add_child(view)
			_paperdoll[slot] = view
	_doll = DollView.new()
	_doll.pixel_scale = 3
	_doll.position = DOLL_RECT.position
	_doll.size = DOLL_RECT.size
	add_child(_doll)
	_grid = ItemGrid.new()
	_grid.columns = 5
	_grid.drag_kind = SlotPayload.KIND_BAG
	_grid.show_letters = true
	_grid.position = BAG_ORIGIN
	_grid.set_slot_count(25)
	_grid.drop_filter = _bag_filter
	_grid.tooltip_provider = _bag_tooltip
	_grid.slot_hovered.connect(_on_bag_hovered)
	_grid.slot_clicked.connect(_on_bag_clicked)
	_grid.slot_double_clicked.connect(_on_bag_double_clicked)
	_grid.slot_context_requested.connect(_on_bag_context)
	_grid.slot_dropped.connect(_on_bag_dropped)
	_grid.slot_drop_refused.connect(_on_bag_refused)
	_grid.slot_drag_started.connect(_on_bag_drag_started)
	_grid.slot_drag_ended.connect(_on_bag_drag_ended)
	add_child(_grid)
	var caption_row := HBoxContainer.new()
	caption_row.theme_type_variation = &"GapRow"
	caption_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_row.position = CAPTION_RECT.position
	caption_row.size = Vector2(CAPTION_RECT.size.x, 15)
	add_child(caption_row)
	_caption_cap = KeyCap.new()
	_caption_cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	caption_row.add_child(_caption_cap)
	_caption_title = _rich(Rect2())
	_caption_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_caption_title.custom_minimum_size = Vector2(0, 15)
	caption_row.add_child(_caption_title)
	_caption_summary = _label("", &"MutedLabel", Rect2(0, CAPTION_RECT.position.y + 15, CAPTION_RECT.size.x, 15))
	_caption_summary.clip_text = true
	_caption_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for i: int in 7:
		var column := 0 if i < STRIP_ROWS else 1
		var row_rect := Rect2(STRIP_COLUMN_X[column], STRIP_RECT.position.y + STRIP_STEP * (i % STRIP_ROWS),
				(float(STRIP_COLUMN_X[1]) if column == 0 else STRIP_RECT.size.x) - STRIP_COLUMN_X[column] - 4, STRIP_STEP)
		var row := _rich(row_rect)
		_stat_rows.append(row)
		add_child(row)
	_stash_strip = PanelContainer.new()
	_stash_strip.theme_type_variation = &"StashModeStrip"
	_stash_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stash_strip.position = STASH_STRIP_RECT.position
	_stash_strip.size = STASH_STRIP_RECT.size
	_stash_strip.visible = false
	_stash_strip_label = Label.new()
	_stash_strip_label.theme_type_variation = &"MicroBoldLabel"
	_stash_strip_label.uppercase = true
	_stash_strip_label.text = stash_strip_text()
	_stash_strip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stash_strip.add_child(_stash_strip_label)
	add_child(_stash_strip)


## Addition: the [Sort] button (layout checks).
## Addition (milestone 21 step 2; UI_DESIGN 33.3): the Bag tab's sections in the window's staged opening: the worn gear
## (the paperdoll and its doll) with the counts and Sort above the bag, the bag grid by rows, then the caption and the
## strips under them.
func opening_sections() -> Array:
	var top: Array = []
	var below: Array = []
	for child: Control in UiOpening.sorted_children(self):
		if child == _grid:
			continue
		if child.position.y < CAPTION_RECT.position.y:
			top.append(child)
		else:
			below.append(child)
	return [UiOpening.whole(top), _grid, UiOpening.whole(below)]


func sort_button() -> PixelButton:
	return _sort_button


# 4.9: [Sort] is right-aligned in the header, ending at the content's right edge (x 376) like the bag grid below it.
# The table's 41 px are below the buttons' 48-px minimum (9.7), so the button is as wide as its minimum allows.
func _align_sort() -> void:
	_sort_button.size = SORT_SIZE
	_sort_button.position = Vector2(CONTENT_WIDTH - _sort_button.size.x, 0)


## Addition: the stash-mode strip of 4.9 with the live key of next_tab ("Stash open: use the Stash tab (Ctrl+Tab) to
## move items."; 6.10).
static func stash_strip_text() -> String:
	return "Stash open: use the Stash tab (%s) to move items." % DungeonWindow.key_text(&"next_tab", "Ctrl+Tab")


func _label(text: String, variation: StringName, rect: Rect2) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if rect.size != Vector2.ZERO:
		label.position = rect.position
		label.size = rect.size
	add_child(label)
	return label


func _rich(rect: Rect2) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.scroll_active = false
	label.fit_content = false
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_contents = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.focus_mode = Control.FOCUS_NONE
	if rect.size != Vector2.ZERO:
		label.position = rect.position
		label.size = rect.size
	return label


# --- Refreshing ----------------------------------------------------------------------------------------------------


func _refresh_paperdoll_slot(slot: int) -> void:
	var view: SlotView = _paperdoll[slot]
	var hero := _hero()
	var def := hero.equipment.item_in(slot) if hero != null and hero.equipment != null else null
	var blocked := hero != null and hero.equipment != null and hero.equipment.blocked_by_two_hander(slot)
	view.blocking_icon = hero.equipment.item_in(Enums.EquipSlot.RIGHT_HAND).icon if blocked else null
	if def == null:
		view.clear_item()
		view.rarity_pips = 0
		var key := "silhouette_" + String(Enums.slot_key(slot))
		view.silhouette = view.get_theme_icon(StringName(key), &"EquipSlot") \
				if view.has_theme_icon(StringName(key), &"EquipSlot") else null
		return
	view.item_icon = def.icon
	view.item_def = def
	view.item_uid = 0
	view.count = 1
	view.level = def.plus()
	view.rarity_pips = rarity_pips(def, bool(Settings.get_value(Settings.RARITY_PIPS)))
	view.rarity_color = ItemText.rarity_color(def, ctx.run.game if ctx.run != null else null)


# The gold the hero carries: its purse (DECISIONS GU2), never a bag stack.
func _gold(hero: Entity) -> int:
	return hero.purse if hero != null else 0


# The cursor's frame on the bag grid or a paperdoll slot (none while the window lacks the keyboard). A paperdoll slot
# the cursor leaves hides its tooltip (UI_DESIGN 5.4, the rule ItemGrid.set_cursor follows for the bag slots): an
# empty bag slot, or the cursor going away with the keyboard, shows nothing that would replace it.
func _apply_cursor(show_tip: bool) -> void:
	var focused := window != null and window.keyboard_focused and is_visible_in_tree()
	var bag_slot := cursor_bag_slot() if focused else -1
	_grid.set_cursor(bag_slot, show_tip and bag_slot >= 0)
	var equip := cursor_equip_slot() if focused else -1
	for slot: int in _paperdoll:
		var view: SlotView = _paperdoll[slot]
		if view.selected and slot != equip:
			Overlay.hide_tooltip(view)
		view.selected = slot == equip
	if show_tip and equip >= 0:
		(_paperdoll[equip] as SlotView).show_tooltip(true)


# What the caption, the try-on and the stat strip follow: a drag, the hovered slot, else the keyboard cursor.
func _focus_target() -> Dictionary:
	if _hover_kind != &"":
		return {"kind": _hover_kind, "index": _hover_index}
	if window != null and window.keyboard_focused:
		var equip := cursor_equip_slot()
		if equip >= 0:
			return {"kind": SlotPayload.KIND_EQUIP, "index": equip}
		return {"kind": SlotPayload.KIND_BAG, "index": cursor_bag_slot()}
	return {}


func _update_feedback() -> void:
	var hero := _hero()
	if hero == null:
		return
	_update_caption(hero)
	var preview := _equip_preview_target(hero)
	var def: ItemDef = preview.get("def")
	var uid: int = preview.get("uid", 0)
	var slot: int = preview.get("slot", -1)
	var dragging := _drag != null
	var legal: Array[int] = hero.equipment.legal_slots(def) if def != null else ([] as Array[int])
	if _drag != null and _drag.kind == SlotPayload.KIND_EQUIP:
		legal = hero.equipment.legal_slots(_drag.def as ItemDef)
	for equip: int in _paperdoll:
		var view: SlotView = _paperdoll[equip]
		view.drop_state = SlotView.DropState.VALID if def != null and not dragging and legal.has(equip) \
				else SlotView.DropState.NONE
		view.modulate.a = DIM_ALPHA if dragging and not legal.has(equip) and _drag.source != view else 1.0
	if def != null and def.doll_texture != null:
		var target := slot if slot >= 0 else hero.equipment.target_slot(def, -1)
		_doll.set_try_on(def.doll_texture, target, TRY_ON_ALPHA)
	else:
		_doll.clear_try_on()
	_update_strip(hero, def, uid, slot)
	_update_hud_preview(hero)


# The equippable whose try-on and preview show: the dragged bag item (on the hovered paperdoll slot when legal), else
# the hovered or cursor's bag item.
func _equip_preview_target(hero: Entity) -> Dictionary:
	if _drag != null:
		if _drag.kind != SlotPayload.KIND_BAG:
			return {}
		var dragged := _drag.def as ItemDef
		if dragged == null or dragged.equippable() == null:
			return {}
		var slot := -1
		if _hover_kind == SlotPayload.KIND_EQUIP and hero.equipment.can_equip(dragged, _hover_index).is_empty():
			slot = _hover_index
		return {"def": dragged, "uid": _drag.uid, "slot": slot}
	var target := _focus_target()
	if target.get("kind", &"") != SlotPayload.KIND_BAG:
		return {}
	var stack := hero.inventory.stack_at(int(target["index"]))
	if stack == null or stack.def == null or stack.def.equippable() == null:
		return {}
	return {"def": stack.def, "uid": stack.uid, "slot": -1}


func _update_caption(hero: Entity) -> void:
	var target := _focus_target()
	var kind: StringName = target.get("kind", &"")
	var index: int = target.get("index", -1)
	var game: GameConfig = ctx.run.game if ctx.run != null else null
	_caption_cap.visible = false
	match kind:
		SlotPayload.KIND_BAG:
			var stack := hero.inventory.stack_at(index)
			if stack == null:
				_set_caption("Empty slot · %s" % ItemGrid.letter_for(index), "Drag an item here to move it.", false)
				return
			_caption_cap.text = ItemGrid.letter_for(index)
			_caption_cap.visible = true
			var title := _colored(ItemText.item_name(stack.def), ItemText.rarity_color(stack.def, game))
			if stack.count > 1:
				title += _colored(" " + UiFormat.times(stack.count), UiPalette.TEXT_MUTED)
			var refused := not str(ctx.queries.item_check(stack.uid).get("reason", "")).is_empty() \
					if ctx.queries != null and ItemUse.kind_of(stack.def) != Enums.ItemUseKind.NONE else false
			_caption_title.text = title
			_set_summary(ItemText.summary(stack.def, ctx.run, stack.uid), refused)
		SlotPayload.KIND_EQUIP:
			var holder := hero.equipment.holder_slot(index)
			var def := hero.equipment.item_in(holder)
			if def == null:
				_set_caption("%s: empty" % ItemText.slot_name(index), ItemText.slot_hint(index), false)
				return
			_caption_title.text = UiFormat.escape_bbcode(ItemText.slot_name(index) + ": ") \
					+ _colored(ItemText.item_name(def), ItemText.rarity_color(def, game))
			_set_summary(ItemText.summary(def, ctx.run), false)
		_:
			var bag := hero.inventory
			_caption_title.text = UiFormat.escape_bbcode("Bag %d/%d" % [bag.used_slots(), bag.capacity]) \
					+ UiFormat.escape_bbcode(UiFormat.SEPARATOR) + _colored("Gold %d" % _gold(hero), UiPalette.GOLD)
			_set_summary(IDLE_HINT, false)


func _set_caption(title: String, summary: String, dim: bool) -> void:
	_caption_title.text = UiFormat.escape_bbcode(title)
	_set_summary(summary, dim)


func _set_summary(summary: String, dim: bool) -> void:
	_caption_summary.text = summary
	_caption_summary.theme_type_variation = &"DimLabel" if dim else &"MutedLabel"


# The stat list (4.9 as amended by DECISIONS UL21): "HP 24/30", "MP 13/20", "Attack 4", "Crit 11.6%", "STR 7.2",
# "DEX 6.6", "INT 9", one a row behind its icon, each value an equip would change followed by "» new" in success or
# danger (RunQueries.equip_preview).
func _update_strip(hero: Entity, def: ItemDef, uid: int, slot: int) -> void:
	var game := ctx.run.game
	var changes := {}
	var basic_after: SkillDef = null
	if uid != 0 and ctx.queries != null:
		for row: Dictionary in ctx.queries.equip_preview(uid, slot):
			if row.get("kind", &"") == &"stat":
				changes[row["stat"]] = row
			elif row.get("kind", &"") == &"basic":
				basic_after = _basic_named(hero, def, str(row.get("after", "")))
	var stats := hero.stats
	var hp_text := _pool_text(stats.hp.current, stats.hp.maximum(), changes.get(game.stat_max_health), true)
	var mp_text := _pool_text(stats.mana.current, stats.mana.maximum(), changes.get(game.stat_max_mana), false)
	var attack_text := _value_text(game.stat_attack, changes)
	# DECISIONS UL3 as amended (the user's second list): each stat behind its icon.
	var texts := PackedStringArray([StatIcons.bbcode("max_health") + "HP " + hp_text,
			StatIcons.bbcode("max_mana") + "MP " + mp_text, StatIcons.bbcode("attack") + "Attack " + attack_text])
	var crit_now := StatTooltips.crit_chance(ctx.run)
	var crit_text := UiFormat.percent(crit_now)
	var dex_row: Dictionary = changes.get(game.stat_dexterity, {})
	if not dex_row.is_empty() or basic_after != null:
		var basic := basic_after if basic_after != null else StatTooltips.basic_skill(ctx.run)
		var dex_after: float = dex_row.get("after_value", hero.stats.value(game.stat_dexterity))
		var crit_after := clampf((basic.crit_chance if basic != null else 0.0) + dex_after * game.rules.dex_crit_pct,
				0.0, 1.0)
		if not is_equal_approx(crit_after, crit_now):
			crit_text += _becomes_tail(UiFormat.percent(crit_after), crit_after - crit_now)
	texts.append(StatIcons.bbcode("crit") + "Crit " + crit_text)
	texts.append(StatIcons.bbcode("strength") + "STR " + _value_text(game.stat_strength, changes))
	texts.append(StatIcons.bbcode("dexterity") + "DEX " + _value_text(game.stat_dexterity, changes))
	texts.append(StatIcons.bbcode("intellect") + "INT " + _value_text(game.stat_intellect, changes))
	for i: int in mini(texts.size(), _stat_rows.size()):
		_stat_rows[i].text = texts[i]


func _pool_text(current: float, maximum: float, row: Variant, is_health: bool) -> String:
	var text := UiFormat.escape_bbcode(UiFormat.pair(current, maximum, is_health))
	if row is Dictionary and not (row as Dictionary).is_empty():
		var entry: Dictionary = row
		var after_max := float(entry["after_value"])
		var after_current := maxf(1.0 if is_health else 0.0, current + float(entry.get("heal", 0.0)))
		text += _becomes_tail(UiFormat.pair(after_current, after_max, is_health), after_max - maximum)
	return text


func _value_text(def: StatDef, changes: Dictionary) -> String:
	var hero := _hero()
	var now := hero.stats.value(def) if def != null and hero.stats.has_stat(def) else 0.0
	var text := UiFormat.number(now)
	if changes.has(def):
		var row: Dictionary = changes[def]
		var after := float(row["after_value"])
		text += _becomes_tail(UiFormat.number(after), after - now)
	return text


func _becomes_tail(after_text: String, delta: float) -> String:
	return _colored(UiFormat.BECOMES + after_text, UiPalette.delta(delta))


# The basic attack the equip preview names [param skill_name]: the previewed item's own, else the default one.
func _basic_named(hero: Entity, def: ItemDef, skill_name: String) -> SkillDef:
	var equip := def.equippable() if def != null else null
	var basic := equip.basic_skill() if equip != null else null
	if basic != null and basic.display_name == skill_name:
		return basic
	var fallback: SkillDef = hero.skills.default_basic if hero.skills != null else null
	if fallback != null and fallback.display_name == skill_name:
		return fallback
	return basic


func _bag_filter(payload: SlotPayload, index: int) -> String:
	return ItemCommands.drag_refusal(ctx, payload, SlotPayload.KIND_BAG, index)


func _equip_filter(payload: SlotPayload, _target: SlotView, slot: int) -> String:
	return ItemCommands.drag_refusal(ctx, payload, SlotPayload.KIND_EQUIP, slot)


func _on_bag_refused(_index: int, payload: SlotPayload, reason: String) -> void:
	_on_refused(payload, reason)


func _on_bag_drag_started(_index: int, payload: SlotPayload) -> void:
	_on_drag_started(payload)


func _on_bag_drag_ended(_index: int, payload: SlotPayload, successful: bool) -> void:
	_on_drag_ended(payload, successful)


# The HUD's heal and cost ghosts while a usable bag item is hovered (S8, S9).
func _update_hud_preview(hero: Entity) -> void:
	if ctx == null or ctx.hud == null:
		return
	var target := _focus_target() if _hover_kind == SlotPayload.KIND_BAG else {}
	var stack := hero.inventory.stack_at(int(target.get("index", -1))) if not target.is_empty() else null
	if stack == null or not ItemUse.is_cast_kind(ItemUse.kind_of(stack.def)):
		if _previewing:
			ctx.hud.clear_previews()
			_previewing = false
		return
	var skill := ItemUse.use_skill_of(stack.def)
	if ItemUse.is_pure_self_heal(skill):
		ctx.hud.preview_heal(roundi(minf(ItemUse.heal_amount(skill, hero), HealEffect.missing_hp(hero))))
	elif ItemUse.mana_cost_of(stack.def) > 0:
		ctx.hud.preview_cost(skill, stack.uid)
	else:
		ctx.hud.clear_previews()
	_previewing = true


# --- Gestures ------------------------------------------------------------------------------------------------------


func _bag_tooltip(index: int) -> TooltipContent:
	var hero := _hero()
	var stack := hero.inventory.stack_at(index) if hero != null else null
	if stack == null:
		return null
	var context := ItemTooltips.CONTEXT_BAG
	return _placed(ItemTooltips.build(stack.def, ctx.run, stack.count, context, stack.uid))


func _equip_tooltip(slot: int) -> TooltipContent:
	var hero := _hero()
	if hero == null:
		return null
	var holder := hero.equipment.holder_slot(slot)
	var def := hero.equipment.item_in(holder)
	if def == null:
		var tip := TooltipContent.new().titled("%s: empty" % ItemText.slot_name(slot))
		tip.section().row(ItemText.slot_hint(slot), UiPalette.TEXT_MUTED)
		return _placed(tip)
	return _placed(ItemTooltips.build(def, ctx.run, 1, ItemTooltips.CONTEXT_EQUIPPED))


func _placed(tip: TooltipContent) -> TooltipContent:
	if window != null:
		return window.placed(tip)
	return tip


func _on_bag_hovered(index: int, inside: bool) -> void:
	if inside:
		set_hover(SlotPayload.KIND_BAG, index)
	elif _hover_kind == SlotPayload.KIND_BAG and _hover_index == index:
		set_hover(&"", -1)


func _on_equip_hovered(inside: bool, slot: int) -> void:
	if inside:
		set_hover(SlotPayload.KIND_EQUIP, slot)
	elif _hover_kind == SlotPayload.KIND_EQUIP and _hover_index == slot:
		set_hover(&"", -1)


func _on_bag_clicked(index: int, _shift: bool) -> void:
	set_cursor(Vector2i(2 + index % 5, floori(index / 5.0)))
	var view := _grid.slot(index)
	if view != null:
		view.show_tooltip(true)


func _on_equip_clicked(_shift: bool, slot: int) -> void:
	var column := 0 if LEFT_COLUMN.has(slot) else 1
	var row := LEFT_COLUMN.find(slot) if column == 0 else RIGHT_COLUMN.find(slot)
	set_cursor(Vector2i(column, row))
	(_paperdoll[slot] as SlotView).show_tooltip(true)


func _on_bag_double_clicked(index: int) -> void:
	var stack := _hero().inventory.stack_at(index)
	if stack != null:
		ItemCommands.default_action(ctx, stack.uid, _grid.slot(index))


func _on_equip_double_clicked(slot: int) -> void:
	var holder := _hero().equipment.holder_slot(slot)
	if _hero().equipment.item_in(holder) != null:
		ItemCommands.unequip(ctx, holder, _paperdoll[slot])


func _on_bag_context(index: int, at: Vector2) -> void:
	var entries := ItemCommands.bag_entries(ctx, index)
	if not entries.is_empty():
		Overlay.context_menu(at, entries, _grid.slot(index))


func _on_equip_context(at: Vector2, slot: int) -> void:
	var entries := ItemCommands.equipped_entries(ctx, slot)
	if not entries.is_empty():
		Overlay.context_menu(at, entries, _paperdoll[slot])


func _on_bag_dropped(index: int, payload: SlotPayload) -> void:
	ItemCommands.perform_drop(ctx, payload, SlotPayload.KIND_BAG, index, _grid.slot(index))


func _on_equip_dropped(payload: SlotPayload, slot: int) -> void:
	ItemCommands.perform_drop(ctx, payload, SlotPayload.KIND_EQUIP, slot, _paperdoll[slot])


# A drop the target slot refused: it already shook; the reason is toasted and logged (6.6, 6.12).
func _on_refused(_payload: SlotPayload, reason: String) -> void:
	if ctx != null:
		ctx.reject(reason, null)


func _on_drag_started(payload: SlotPayload) -> void:
	_drag = payload
	_update_feedback()


func _on_drag_ended(_payload: SlotPayload, _successful: bool) -> void:
	_drag = null
	_update_feedback()


# Shift + a direction carries the cursor's bag item one slot that way (a swap; free, 4.9). The paperdoll is not part
# of a carry: equipping costs a turn and has its own keys.
func _carry(direction: Vector2i) -> void:
	var from := cursor_bag_slot()
	var target := Vector2i(_cursor.x + direction.x, _cursor.y + direction.y)
	if from < 0 or target.x < 2 or target.x >= CURSOR_COLUMNS or target.y < 0 or target.y >= CURSOR_ROWS:
		return
	if _hero().inventory.stack_at(from) == null:
		set_cursor(target)
		return
	var to := target.y * 5 + (target.x - 2)
	var reason := ctx.run.bag_move(from, to)
	if not reason.is_empty():
		ctx.reject(reason, cursor_control())
		return
	_cursor = target
	if ctx.windows != null:
		ctx.windows.refresh_all()
	else:
		refresh()
	_apply_cursor(true)


func _cursor_stack() -> ItemStack:
	var hero := _hero()
	var slot := cursor_bag_slot()
	if hero == null or slot < 0:
		return null
	return hero.inventory.stack_at(slot)


func _hero() -> Entity:
	return ctx.run.player if ctx != null and ctx.run != null else null


func _colored(text: String, color: Color) -> String:
	return "[color=%s]%s[/color]" % [UiPalette.hex(color), UiFormat.escape_bbcode(text)]
