class_name MemberGearPage
extends CharacterTab
## A guild member's Gear page in the Character window (UI_DESIGN 37.3, amends 13.13; DECISIONS BG6 to BG8; ARCHITECTURE
## §44.5). The user found the old page, a list of names with the wearable bag items at the bottom of a scroll, hard to
## use (2026-11-12): this one is the Bag tab's layout for the member. Its ten slots with their icons stand around its 3×
## doll, the hero's 5×5 bag beside them (the source and the destination of every change, GU26), the caption, the
## member's stat strip with the equip preview, its belt (its own use) and, while it stands away, the warning.
##
## Every equip and take-off is still one of the hero's turns (G20) and needs the member next to the hero: a double
## click or Enter on a bag item equips it on the member (EquipAction with the member as wearer), on a worn slot takes it
## off into the bag (UnequipAction); a bag item dragged onto a slot equips it there, a worn item dragged onto a bag slot
## goes into that slot; a right click opens the item's menu. A refused change is toasted with its reason (a drag's
## target shows it while hovered). Moves inside the bag stay free, as on the Bag tab. Layout (content-relative, 376×372,
## the Bag tab's 4.9): the name and the bag count on top, the paperdoll columns at x 0 and 140 with the doll between
## them, the bag grid at (188, 25), the caption at y 221, the strip at y 257, the belt row at y 293, the warning box at
## y 333.

## The drag kind of the member's worn slots (a SlotPayload kind of its own: the hero's paperdoll rules never take it).
const KIND_MEMBER := &"member_equip"
## The belt row's top.
const BELT_Y := 293.0
## The belt's first slot's x (under the bag grid).
const BELT_X := 188.0
## The warning box shown while the member stands away.
const AWAY_RECT := Rect2(0, 333, 376, 39)
## The caption's second line when nothing is hovered or under the cursor ([code]%s[/code]: the member's name).
const IDLE_HINT := "Double-click a bag item to equip it on %s · 1 turn each."
## The refusal of a worn item dropped onto another of the member's slots.
const TAKE_OFF_FIRST := "Take it off first."

var _paperdoll: Dictionary = {}
var _grid: ItemGrid
var _doll: DollView
var _who_label: Label
var _bag_label: Label
var _caption_title: RichTextLabel
var _caption_summary: Label
var _strip_top: RichTextLabel
var _strip_bottom: RichTextLabel
var _belt_label: Label
var _belt: Array[SlotView] = []
var _away: PanelContainer
var _away_text: Label
var _away_hint: Label
var _member_id: int = 0
var _cursor: Vector2i = Vector2i(2, 0)
var _hover_kind: StringName = &""
var _hover_index: int = -1
var _drag: SlotPayload = null


func _init() -> void:
	super()
	_build()


## Binds the page to the run: the bag grid follows the hero's bag when the window refreshes.
func bind(context: DungeonContext) -> void:
	ctx = context
	var hero := hero_entity()
	if hero != null and hero.inventory != null:
		_grid.bind(hero.inventory, false)
	if ctx != null and ctx.run != null and ctx.run.game != null and ctx.run.game.rarity != null:
		_grid.rarity_colors = ctx.run.game.rarity.color_for


## Shows the member [param id] (its entity id).
func show_member(id: int) -> void:
	if id != _member_id:
		_hover_kind = &""
		_hover_index = -1
	_member_id = id
	var e := member()
	_doll.set_from_entity(e)
	refresh()


## The member shown, or null.
func member() -> Entity:
	var run := run_session()
	return run.party.member_by_id(_member_id) if run != null and run.party != null else null


## The member's entity id.
func member_id() -> int:
	return _member_id


func refresh() -> void:
	var e := member()
	var hero := hero_entity()
	if e == null or hero == null or hero.inventory == null:
		return
	var bag := hero.inventory
	_who_label.text = e.member_name.to_upper()
	_bag_label.text = "YOUR BAG %d/%d" % [bag.used_slots(), bag.capacity]
	_bag_label.theme_type_variation = &"ThreatChip" if bag.is_full() else &"MicroBoldLabel"
	_grid.refresh()
	var pips := bool(Settings.get_value(Settings.RARITY_PIPS))
	for i in _grid.slot_count():
		var stack := bag.stack_at(i)
		_grid.slot(i).rarity_pips = BagTab.rarity_pips(stack.def if stack != null else null, pips)
	for slot: int in _paperdoll:
		_refresh_slot(slot, e)
		(_paperdoll[slot] as SlotView).refresh_tooltip()
	_refresh_belt(e)
	var away := Dir8.chebyshev(hero.cell, e.cell)
	_away.visible = away > 1
	if _away.visible:
		_away_text.text = "%s is %s away. Gear changes need them next to you." % [e.member_name,
				UiFormat.count_noun(away, "cell")]
		_away_hint.text = "CALL THEM: O, THEN R (REGROUP) · EACH CHANGE THEN COSTS 1 TURN"
	_update_feedback()
	_apply_cursor(false)


func handle_input(event: InputEvent) -> bool:
	var action := DungeonWindow.action_of(event)
	if action == &"":
		return false
	var direction := DungeonWindow.direction_of(action)
	if direction != Vector2i.ZERO:
		set_cursor(_cursor + direction)
		return true
	match action:
		&"confirm":
			activate_cursor()
			return true
		&"item_menu":
			open_menu_at_cursor()
			return true
	return false


func footers() -> PackedStringArray:
	var e := member()
	var who := e.member_name.to_upper() if e != null else ""
	var keys := "%s EQUIP ON %s OR TAKE OFF · %s MORE · [ ] MEMBER" % [DungeonWindow.key_text(&"confirm", "ENTER"),
			who, DungeonWindow.key_text(&"item_menu", "SHIFT+ENTER")]
	return PackedStringArray([keys, "DOUBLE-CLICK OR DRAG: EQUIP OR TAKE OFF · 1 TURN EACH"])


func save_state() -> Dictionary:
	return {"cursor": _cursor}


func restore_state(state: Dictionary) -> void:
	if state.has("cursor"):
		_cursor = state["cursor"]
		_apply_cursor(false)


func on_focus_changed() -> void:
	_apply_cursor(false)
	_update_feedback()


func on_hidden() -> void:
	_hover_kind = &""
	_hover_index = -1
	_drag = null
	_update_feedback()


func opening_sections() -> Array:
	var top: Array = []
	var below: Array = []
	for child: Control in UiOpening.sorted_children(self):
		if child == _grid or not child.visible:
			continue
		if child.position.y < BagTab.CAPTION_RECT.position.y:
			top.append(child)
		else:
			below.append(child)
	return [UiOpening.whole(top), _grid, UiOpening.whole(below)]


# --- The commands (each one of the hero's turns) -------------------------------------------------------------------


## Equips one item of the hero's bag stack [param stack_uid] on the member in [param slot] (-1 = its first legal slot):
## an EquipAction with the member as wearer, submitted as the hero's turn. Returns "" or the refusal (toasted and
## logged; [param source] shakes).
func equip(stack_uid: int, slot: int = -1, source: Control = null) -> String:
	return _submit(EquipAction.new(stack_uid, slot, _member_id), source)


## Takes off what the member wears in [param slot] (a hand blocked by a two-hander stands for it) into the hero's bag
## slot [param to_slot] (-1 = the first room): an UnequipAction, one turn. Returns "" or the refusal.
func take_off(slot: int, to_slot: int = -1, source: Control = null) -> String:
	var e := member()
	var holder := e.equipment.holder_slot(slot) if e != null and e.equipment != null else slot
	return _submit(UnequipAction.new(holder, to_slot, _member_id), source)


## Enter: on a bag item, equip it on the member; on a worn slot, take it off.
func activate_cursor() -> void:
	var worn_slot := cursor_equip_slot()
	if worn_slot >= 0:
		var e := member()
		if e != null and e.equipment != null and e.equipment.item_in(e.equipment.holder_slot(worn_slot)) != null:
			take_off(worn_slot, -1, cursor_control())
		return
	var stack := _cursor_stack()
	if stack != null:
		equip(stack.uid, -1, cursor_control())


## Shift+Enter or the Menu key: the cursor's slot's menu, its default entry selected.
func open_menu_at_cursor() -> void:
	var control := cursor_control()
	var at := Vector2.ZERO
	if control != null and control.is_inside_tree():
		at = (control.get_global_transform_with_canvas() * Vector2(control.size.x, 0.0)).round()
	var worn_slot := cursor_equip_slot()
	var entries := worn_entries(worn_slot) if worn_slot >= 0 else bag_entries(cursor_bag_slot())
	if not entries.is_empty():
		Overlay.context_menu(at, entries, control, true)


## The menu of the hero's bag slot [param bag_slot] on this page: "Equip on Brannoc" (1 turn) for gear; empty for
## anything else (the Bag tab uses it).
func bag_entries(bag_slot: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var hero := hero_entity()
	var e := member()
	var stack := hero.inventory.stack_at(bag_slot) if hero != null and hero.inventory != null else null
	if stack == null or stack.def == null or stack.def.equippable() == null or e == null:
		return entries
	var uid := stack.uid
	var reason := EquipAction.new(uid, -1, _member_id).validate(run_session(), hero)
	entries.append({"text": "Equip on %s" % e.member_name,
			"hint": ItemCommands.HINT_TURN if reason.is_empty() else ItemCommands.short_hint(reason),
			"disabled": not reason.is_empty(), "default": true,
			"callback": func() -> void: equip(uid, -1, null)})
	return entries


## The menu of the member's worn slot [param slot]: "Take off" (1 turn).
func worn_entries(slot: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var e := member()
	if e == null or e.equipment == null or e.equipment.item_in(e.equipment.holder_slot(slot)) == null:
		return entries
	var holder := e.equipment.holder_slot(slot)
	var reason := UnequipAction.new(holder, -1, _member_id).validate(run_session(), hero_entity())
	entries.append({"text": "Take off",
			"hint": ItemCommands.HINT_TURN if reason.is_empty() else ItemCommands.short_hint(reason),
			"disabled": not reason.is_empty(), "default": true,
			"callback": func() -> void: take_off(holder, -1, null)})
	return entries


# --- Cursor --------------------------------------------------------------------------------------------------------


## Puts the keyboard cursor on cell [param cell] of the 7×5 grid (the two paperdoll columns, then the bag's five).
func set_cursor(cell: Vector2i) -> void:
	_cursor = Vector2i(clampi(cell.x, 0, BagTab.CURSOR_COLUMNS - 1), clampi(cell.y, 0, BagTab.CURSOR_ROWS - 1))
	_apply_cursor(true)
	_update_feedback()


## The keyboard cursor's cell.
func cursor() -> Vector2i:
	return _cursor


## The bag slot under the cursor, or -1 on the paperdoll.
func cursor_bag_slot() -> int:
	return -1 if _cursor.x < 2 else _cursor.y * 5 + (_cursor.x - 2)


## The member's slot under the cursor, or -1 on the bag.
func cursor_equip_slot() -> int:
	if _cursor.x == 0:
		return BagTab.LEFT_COLUMN[_cursor.y]
	if _cursor.x == 1:
		return BagTab.RIGHT_COLUMN[_cursor.y]
	return -1


## The slot control under the cursor.
func cursor_control() -> Control:
	var worn_slot := cursor_equip_slot()
	return _paperdoll[worn_slot] if worn_slot >= 0 else _grid.slot(cursor_bag_slot())


# --- Tests and captures --------------------------------------------------------------------------------------------


## The bag grid (the hero's bag).
func grid() -> ItemGrid:
	return _grid


## The member's slot view of [param slot] (an Enums.EquipSlot value).
func equip_slot(slot: int) -> SlotView:
	return _paperdoll.get(slot)


## The belt's slot views.
func belt_slots() -> Array[SlotView]:
	return _belt


## The doll.
func doll() -> DollView:
	return _doll


## Whether the warning box shows (the member stands away).
func away_shown() -> bool:
	return _away.visible


## The caption's two lines as plain text.
func caption_text() -> PackedStringArray:
	return PackedStringArray([_caption_title.get_parsed_text(), _caption_summary.text])


## The stat strip's two lines as plain text.
func strip_text() -> PackedStringArray:
	return PackedStringArray([StatIcons.plain(_strip_top.get_parsed_text()),
			StatIcons.plain(_strip_bottom.get_parsed_text())])


## Every label's text on the page, top to bottom (the headings, the belt line, the warning).
func texts() -> PackedStringArray:
	var out := PackedStringArray()
	for node: Node in find_children("*", "Label", true, false):
		var label := node as Label
		if label.visible:
			out.append(label.text)
	return out


## The hover the caption, the try-on and the strip follow (tests set it directly).
func set_hover(kind: StringName, index: int) -> void:
	_hover_kind = kind
	_hover_index = index
	_update_feedback()


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_who_label = _label("", &"SectionHeader", Rect2(0, 4, 176, 13))
	_who_label.clip_text = true
	_bag_label = _label("YOUR BAG 0/25", &"MicroBoldLabel", Rect2(BagTab.BAG_ORIGIN.x, 4, 188, 13))
	for column in 2:
		var slots: Array[int] = BagTab.LEFT_COLUMN if column == 0 else BagTab.RIGHT_COLUMN
		for row in slots.size():
			var slot: int = slots[row]
			var view := SlotView.new(&"EquipSlot")
			view.position = Vector2(BagTab.COLUMN_X[column], BagTab.GRID_Y + BagTab.PITCH * row)
			view.size = Vector2(36, 36)
			view.slot_index = slot
			view.drag_kind = KIND_MEMBER
			view.accepts_drops = true
			view.caption = ItemText.slot_caption(slot)
			view.drop_filter = _worn_filter.bind(slot)
			view.tooltip_provider = _worn_tooltip.bind(slot)
			view.hovered.connect(_on_worn_hovered.bind(slot))
			view.clicked.connect(func(_shift: bool) -> void: _click_cell(_worn_cell(slot)))
			view.double_clicked.connect(_on_worn_double_clicked.bind(slot, view))
			view.context_requested.connect(func(at: Vector2) -> void: _menu(at, worn_entries(slot), view))
			view.dropped.connect(_on_worn_dropped.bind(slot, view))
			view.drop_refused.connect(_on_refused)
			view.drag_started.connect(_on_drag_started)
			view.drag_ended.connect(_on_drag_ended)
			add_child(view)
			_paperdoll[slot] = view
	_doll = DollView.new()
	_doll.pixel_scale = 3
	_doll.position = BagTab.DOLL_RECT.position
	_doll.size = BagTab.DOLL_RECT.size
	add_child(_doll)
	_grid = ItemGrid.new()
	_grid.columns = 5
	_grid.drag_kind = SlotPayload.KIND_BAG
	_grid.show_letters = true
	_grid.position = BagTab.BAG_ORIGIN
	_grid.set_slot_count(25)
	_grid.drop_filter = _bag_filter
	_grid.tooltip_provider = _bag_tooltip
	_grid.slot_hovered.connect(_on_bag_hovered)
	_grid.slot_clicked.connect(func(index: int, _shift: bool) -> void:
		_click_cell(Vector2i(2 + index % 5, floori(index / 5.0))))
	_grid.slot_double_clicked.connect(_on_bag_double_clicked)
	_grid.slot_context_requested.connect(func(index: int, at: Vector2) -> void:
		_menu(at, bag_entries(index), _grid.slot(index)))
	_grid.slot_dropped.connect(_on_bag_dropped)
	_grid.slot_drop_refused.connect(func(_index: int, payload: SlotPayload, reason: String) -> void:
		_on_refused(payload, reason))
	_grid.slot_drag_started.connect(func(_index: int, payload: SlotPayload) -> void: _on_drag_started(payload))
	_grid.slot_drag_ended.connect(func(_index: int, payload: SlotPayload, ok: bool) -> void:
		_on_drag_ended(payload, ok))
	add_child(_grid)
	_caption_title = _rich(Rect2(BagTab.CAPTION_RECT.position, Vector2(BagTab.CAPTION_RECT.size.x, 15)))
	_caption_summary = _label("", &"MutedLabel", Rect2(BagTab.CAPTION_RECT.position + Vector2(0, 15),
			Vector2(BagTab.CAPTION_RECT.size.x, 15)))
	_caption_summary.clip_text = true
	_caption_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_strip_top = _rich(Rect2(BagTab.STRIP_RECT.position, Vector2(BagTab.STRIP_RECT.size.x, 15)))
	_strip_bottom = _rich(Rect2(BagTab.STRIP_RECT.position + Vector2(0, 15), Vector2(BagTab.STRIP_RECT.size.x, 15)))
	_belt_label = _label("BELT", &"MicroBoldLabel", Rect2(0, BELT_Y + 4, 180, 13))
	_belt_label.clip_text = true
	for i in 3:
		var view := SlotView.new(&"ItemSlot")
		view.position = Vector2(BELT_X + BagTab.PITCH * i, BELT_Y)
		view.size = Vector2(36, 36)
		view.slot_index = i
		view.tooltip_provider = _belt_tooltip.bind(i)
		add_child(view)
		_belt.append(view)
	_away = PanelContainer.new()
	_away.theme_type_variation = &"StripeBox"
	_away.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_away.position = AWAY_RECT.position
	_away.size = AWAY_RECT.size
	_away.visible = false
	var inner := VBoxContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_away.add_child(inner)
	_away_text = Label.new()
	_away_text.theme_type_variation = &"BodyLabel"
	_away_text.clip_text = true
	_away_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	inner.add_child(_away_text)
	_away_hint = Label.new()
	_away_hint.theme_type_variation = &"MicroLabel"
	_away_hint.clip_text = true
	inner.add_child(_away_hint)
	add_child(_away)


func _label(text: String, variation: StringName, rect: Rect2) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	label.position = rect.position
	label.size = rect.size
	add_child(label)
	return label


# --- Refreshing ----------------------------------------------------------------------------------------------------


func _refresh_slot(slot: int, e: Entity) -> void:
	var view: SlotView = _paperdoll[slot]
	var gear := e.equipment
	var def := gear.item_in(slot) if gear != null else null
	var blocked := gear != null and gear.blocked_by_two_hander(slot)
	view.blocking_icon = gear.item_in(Enums.EquipSlot.RIGHT_HAND).icon if blocked else null
	if def == null:
		view.clear_item()
		view.rarity_pips = 0
		var key := StringName("silhouette_" + String(Enums.slot_key(slot)))
		view.silhouette = view.get_theme_icon(key, &"EquipSlot") if view.has_theme_icon(key, &"EquipSlot") else null
		return
	view.item_icon = def.icon
	view.item_def = def
	view.item_uid = 0
	view.count = 1
	view.level = def.plus()
	view.rarity_pips = BagTab.rarity_pips(def, bool(Settings.get_value(Settings.RARITY_PIPS)))
	view.rarity_color = ItemText.rarity_color(def, _game())


func _refresh_belt(e: Entity) -> void:
	var belt := e.inventory
	var used := belt.used_slots() if belt != null else 0
	var threshold := e.companion.potion_threshold() if e.companion != null else 0.35
	_belt_label.text = "BELT %d/%d · DRINKS AT %d%% HP" % [used, belt.capacity if belt != null else 0,
			roundi(threshold * 100.0)]
	for i in _belt.size():
		var view := _belt[i]
		view.visible = belt != null and i < belt.capacity
		var stack := belt.stack_at(i) if belt != null and i < belt.capacity else null
		if stack == null or stack.def == null:
			view.clear_item()
			continue
		view.item_icon = stack.def.icon
		view.item_def = stack.def
		view.count = stack.count
		view.rarity_color = ItemText.rarity_color(stack.def, _game())
		view.refresh_tooltip()


func _apply_cursor(show_tip: bool) -> void:
	var focused := has_keyboard()
	var bag_slot := cursor_bag_slot() if focused else -1
	_grid.set_cursor(bag_slot, show_tip and bag_slot >= 0)
	var equip_at := cursor_equip_slot() if focused else -1
	for slot: int in _paperdoll:
		var view: SlotView = _paperdoll[slot]
		if view.selected and slot != equip_at:
			Overlay.hide_tooltip(view)
		view.selected = slot == equip_at
	if show_tip and equip_at >= 0:
		(_paperdoll[equip_at] as SlotView).show_tooltip(true)


# What the caption, the try-on and the strip follow: the hovered slot, else the keyboard cursor's.
func _focus_target() -> Dictionary:
	if _hover_kind != &"":
		return {"kind": _hover_kind, "index": _hover_index}
	if has_keyboard():
		var equip_at := cursor_equip_slot()
		if equip_at >= 0:
			return {"kind": KIND_MEMBER, "index": equip_at}
		return {"kind": SlotPayload.KIND_BAG, "index": cursor_bag_slot()}
	return {}


func _update_feedback() -> void:
	var e := member()
	var hero := hero_entity()
	if e == null or hero == null or hero.inventory == null or e.equipment == null:
		return
	_update_caption(e, hero)
	var preview := _preview_target(e, hero)
	var def: ItemDef = preview.get("def")
	var slot: int = preview.get("slot", -1)
	var dragging := _drag != null
	var legal: Array[int] = e.equipment.legal_slots(def) if def != null else ([] as Array[int])
	for equip_at: int in _paperdoll:
		var view: SlotView = _paperdoll[equip_at]
		view.drop_state = SlotView.DropState.VALID if def != null and not dragging and legal.has(equip_at) \
				else SlotView.DropState.NONE
		view.modulate.a = BagTab.DIM_ALPHA if dragging and def != null and not legal.has(equip_at) \
				and _drag.source != view else 1.0
	if def != null and def.doll_texture != null:
		_doll.set_try_on(def.doll_texture, slot if slot >= 0 else e.equipment.target_slot(def, -1),
				BagTab.TRY_ON_ALPHA)
	else:
		_doll.clear_try_on()
	var lines := GearPreviewText.lines(e, _game(), def, slot)
	_strip_top.text = lines[0]
	_strip_bottom.text = lines[1]


# The bag item the try-on and the strip preview: the dragged one (on the hovered slot when it takes it), else the
# hovered or the cursor's bag equippable.
func _preview_target(e: Entity, hero: Entity) -> Dictionary:
	if _drag != null:
		var dragged := _drag.def as ItemDef
		if _drag.kind != SlotPayload.KIND_BAG or dragged == null or dragged.equippable() == null:
			return {}
		var slot := -1
		if _hover_kind == KIND_MEMBER and e.equipment.can_equip(dragged, _hover_index).is_empty():
			slot = _hover_index
		return {"def": dragged, "slot": slot}
	var target := _focus_target()
	if target.get("kind", &"") != SlotPayload.KIND_BAG:
		return {}
	var stack := hero.inventory.stack_at(int(target["index"]))
	if stack == null or stack.def == null or stack.def.equippable() == null:
		return {}
	return {"def": stack.def, "slot": -1}


func _update_caption(e: Entity, hero: Entity) -> void:
	var target := _focus_target()
	var index: int = target.get("index", -1)
	var game := _game()
	match target.get("kind", &""):
		SlotPayload.KIND_BAG:
			var stack := hero.inventory.stack_at(index)
			if stack == null:
				_caption("Empty slot · %s" % ItemGrid.letter_for(index), "Drag one of %s's items here to take it off."
						% e.member_name)
				return
			var title := _colored(ItemText.item_name(stack.def), ItemText.rarity_color(stack.def, game))
			if stack.count > 1:
				title += _colored(" " + UiFormat.times(stack.count), UiPalette.TEXT_MUTED)
			_caption_title.text = title
			var refusal := EquipAction.check_on(e, hero.inventory, stack, -1) if stack.def.equippable() != null \
					else ""
			_caption_summary.text = refusal if not refusal.is_empty() \
					else ItemText.summary(stack.def, run_session(), stack.uid)
			_caption_summary.theme_type_variation = &"DangerLabel" if not refusal.is_empty() else &"MutedLabel"
		KIND_MEMBER:
			var def := e.equipment.item_in(e.equipment.holder_slot(index))
			if def == null:
				_caption("%s: empty" % ItemText.slot_name(index), ItemText.slot_hint(index))
				return
			_caption_title.text = UiFormat.escape_bbcode(ItemText.slot_name(index) + ": ") \
					+ _colored(ItemText.item_name(def), ItemText.rarity_color(def, game))
			_caption_summary.text = ItemText.summary(def, run_session())
			_caption_summary.theme_type_variation = &"MutedLabel"
		_:
			var record := run_session().party.record_of(e) if run_session().party != null else null
			var archetype := run_session().party.archetype_of(e) if run_session().party != null else null
			_caption("%s · Level %d%s" % [e.member_name, record.level if record != null else maxi(1, e.level),
					(" " + archetype.display_name) if archetype != null else ""], IDLE_HINT % e.member_name)


func _caption(title: String, summary: String) -> void:
	_caption_title.text = UiFormat.escape_bbcode(title)
	_caption_summary.text = summary
	_caption_summary.theme_type_variation = &"MutedLabel"


# --- Gestures ------------------------------------------------------------------------------------------------------


func _bag_tooltip(index: int) -> TooltipContent:
	var hero := hero_entity()
	var e := member()
	var stack := hero.inventory.stack_at(index) if hero != null and hero.inventory != null else null
	if stack == null or e == null:
		return null
	var tip := ItemTooltips.build(stack.def, run_session(), stack.count, ItemTooltips.CONTEXT_BAG, stack.uid, "",
			_wearer(e), e)
	var parts := PackedStringArray()
	if stack.def.equippable() != null and EquipAction.check_on(e, hero.inventory, stack, -1).is_empty():
		parts.append("DOUBLE-CLICK/%s: EQUIP ON %s (1 TURN)" % [DungeonWindow.key_text(&"confirm", "ENTER"),
				e.member_name.to_upper()])
	parts.append("DRAG ONTO A SLOT: EQUIP THERE")
	if tip.compare != null:
		parts.append("SHIFT: COMPARE")
	tip.with_footer(ItemTooltips.footer_lines(parts))
	return placed(tip)


func _worn_tooltip(slot: int) -> TooltipContent:
	var e := member()
	if e == null or e.equipment == null:
		return null
	var def := e.equipment.item_in(e.equipment.holder_slot(slot))
	if def == null:
		var empty := TooltipContent.new().titled("%s: empty" % ItemText.slot_name(slot))
		empty.section().row(ItemText.slot_hint(slot), UiPalette.TEXT_MUTED)
		return placed(empty)
	return placed(ItemTooltips.build(def, run_session(), 1, ItemTooltips.CONTEXT_EQUIPPED, 0, "", _wearer(e), e))


func _belt_tooltip(index: int) -> TooltipContent:
	var e := member()
	var stack := e.inventory.stack_at(index) if e != null and e.inventory != null else null
	if stack == null:
		return null
	var tip := ItemTooltips.build(stack.def, run_session(), stack.count, ItemTooltips.CONTEXT_COMPARE)
	tip.with_footer("ON %s'S BELT: ITS OWN USE" % e.member_name.to_upper())
	return placed(tip)


# Who an item's requirement lines measure: the member (its level and base attributes).
func _wearer(e: Entity) -> Dictionary:
	return {"attributes": Requirements.entity_attributes(e), "level": maxi(1, e.level), "name": e.member_name}


func _worn_filter(payload: SlotPayload, _target: SlotView, slot: int) -> String:
	if payload == null:
		return ItemCommands.NOT_THERE
	match payload.kind:
		SlotPayload.KIND_BAG:
			return EquipAction.new(payload.uid, slot, _member_id).validate(run_session(), hero_entity())
		KIND_MEMBER:
			return TAKE_OFF_FIRST
	return ItemCommands.NOT_THERE


func _bag_filter(payload: SlotPayload, index: int) -> String:
	if payload != null and payload.kind == KIND_MEMBER:
		return UnequipAction.new(payload.index, index, _member_id).validate(run_session(), hero_entity())
	if payload != null and payload.kind == SlotPayload.KIND_BAG:
		return ItemCommands.drag_refusal(ctx, payload, SlotPayload.KIND_BAG, index)
	return ItemCommands.NOT_THERE


func _on_worn_dropped(payload: SlotPayload, slot: int, view: SlotView) -> void:
	if payload.kind == SlotPayload.KIND_BAG:
		equip(payload.uid, slot, view)


func _on_bag_dropped(index: int, payload: SlotPayload) -> void:
	if payload.kind == KIND_MEMBER:
		take_off(payload.index, index, _grid.slot(index))
	elif payload.kind == SlotPayload.KIND_BAG:
		ItemCommands.perform_drop(ctx, payload, SlotPayload.KIND_BAG, index, _grid.slot(index))


func _on_bag_double_clicked(index: int) -> void:
	var hero := hero_entity()
	var stack := hero.inventory.stack_at(index) if hero != null and hero.inventory != null else null
	if stack != null:
		equip(stack.uid, -1, _grid.slot(index))


func _on_bag_hovered(index: int, inside: bool) -> void:
	if inside:
		set_hover(SlotPayload.KIND_BAG, index)
	elif _hover_kind == SlotPayload.KIND_BAG and _hover_index == index:
		set_hover(&"", -1)


func _on_worn_hovered(inside: bool, slot: int) -> void:
	if inside:
		set_hover(KIND_MEMBER, slot)
	elif _hover_kind == KIND_MEMBER and _hover_index == slot:
		set_hover(&"", -1)


func _on_refused(_payload: SlotPayload, reason: String) -> void:
	if ctx != null:
		ctx.reject(reason, null)


func _on_drag_started(payload: SlotPayload) -> void:
	_drag = payload
	_update_feedback()


func _on_drag_ended(_payload: SlotPayload, _successful: bool) -> void:
	_drag = null
	_update_feedback()


func _click_cell(cell: Vector2i) -> void:
	set_cursor(cell)
	var view := cursor_control() as SlotView
	if view != null:
		view.show_tooltip(true)


func _worn_cell(slot: int) -> Vector2i:
	if BagTab.LEFT_COLUMN.has(slot):
		return Vector2i(0, BagTab.LEFT_COLUMN.find(slot))
	return Vector2i(1, BagTab.RIGHT_COLUMN.find(slot))


func _menu(at: Vector2, entries: Array[Dictionary], owner_control: Control) -> void:
	if not entries.is_empty():
		Overlay.context_menu(at, entries, owner_control)


func _submit(action: Action, source: Control) -> String:
	if ctx == null or ctx.input == null:
		return ItemUse.CANT_ACT_REASON
	var reason := action.validate(run_session(), hero_entity())
	if not reason.is_empty():
		ctx.reject(reason, source)
		return reason
	ctx.input.request_action(action, source)
	return ""


func _cursor_stack() -> ItemStack:
	var hero := hero_entity()
	var slot := cursor_bag_slot()
	if hero == null or hero.inventory == null or slot < 0:
		return null
	return hero.inventory.stack_at(slot)


func _game() -> GameConfig:
	return ctx.run.game if ctx != null and ctx.run != null else null


func _colored(text: String, color: Color) -> String:
	return "[color=%s]%s[/color]" % [UiPalette.hex(color), UiFormat.escape_bbcode(text)]


func _on_worn_double_clicked(slot: int, view: SlotView) -> void:
	var e := member()
	if e != null and e.equipment != null and e.equipment.item_in(e.equipment.holder_slot(slot)) != null:
		take_off(slot, -1, view)
