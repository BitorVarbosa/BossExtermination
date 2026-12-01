class_name TradeTab
extends CharacterTab
## The Trade tab (GDD §15.4 "Trader panel = the TRADE tab", §13.6, §4.2; mockup screen 11; rebuilt from DD's stash tab
## and market tiles): the trader's 1-turn opening act adds and focuses this tab in the Character window (490 × 412,
## grown to the left), and BAG, STATS and SKILLS stay one click away. Every transaction is free and immediate: the
## session's trade commands (WorldSession.trade_*) do the work, their lines reach the log. Esc closes the window, not
## the session: reopening it while still adjacent is free; the tab leaves when a round ends away from the trader.
##
## Layout (content-relative, 470 × 372): the header "MARTA'S STALL" and "BAG 21/30 · YOU CARRY 137 GOLD"; the six wares
## at (0, 19) with their price chips (SOLD, danger above the purse); the supplies at (0, 72) with their stock; the
## rumor at (0, 125); the selected ware's details at (0, 166) with [Buy · Enter] naming its blocker; the bag grid at
## (242, 19); the sell box at (242, 214) with [Sell · Enter]; the sales of this visit at (0, 322), newest first.
## Click selects; a double-click, Enter or a drag across buys or sells; Shift+click sells a whole stack.

## The content's size.
const CONTENT := Vector2(470, 372)
## The slot pitch (36-px slots, 2-px gaps).
const PITCH := 38
## The wares' row.
const WARES_ORIGIN := Vector2(0, 19)
## The supplies' row.
const SUPPLIES_ORIGIN := Vector2(0, 72)
## The rumor's row.
const RUMOR_RECT := Rect2(0, 125, 228, 36)
## The details box.
const DETAILS_RECT := Rect2(0, 166, 228, 142)
## The bag grid's origin.
const BAG_ORIGIN := Vector2(242, 19)
## The sell box.
const SELL_RECT := Rect2(242, 214, 228, 94)
## The sales of this visit.
const SOLD_ORIGIN := Vector2(0, 323)
## The buyback slots shown at most.
const SOLD_SLOTS := 10
## Selection kinds.
const PICK_WARE := &"ware"
const PICK_SUPPLY := &"supply"
const PICK_RUMOR := &"rumor"
const PICK_BAG := &"bag"
const PICK_SOLD := &"sold"

var _header: Label
var _purse: Label
var _bag_count: Label
var _wares: Array[SlotView] = []
var _supplies: Array[SlotView] = []
var _rumor_slot: SlotView
var _rumor_text: Label
var _rumor_sub: Label
var _grid: ItemGrid
var _sold: Array[SlotView] = []
var _details: VBoxContainer
var _detail_title: Label
var _detail_sub: Label
var _detail_lines: VBoxContainer
var _detail_price: Label
var _buy_button: PixelButton
var _sell_title: Label
var _sell_sub: Label
var _sell_price: Label
var _sell_warnings: Label
var _sell_button: PixelButton
var _pick_kind: StringName = PICK_WARE
var _pick_index: int = 0
var _bag_pick: int = -1
var _view: Dictionary = {}
# BE phase D4: the purse's count-up.
var _purse_tween: Tween = null

## BE phase D4 (GDD §16.6): a traded item's flight, its icon and the purse's count.
const FLIGHT_SECONDS := 0.25
const FLIGHT_ICON := 32
const PURSE_SECONDS := 0.3


func _init() -> void:
	super()
	_build()


## Binds the tab.
func bind(context: WorldContext) -> void:
	ctx = context
	var hero := hero_entity()
	if hero != null and hero.inventory != null:
		_grid.bind(hero.inventory, false)
		if ctx.run.game != null and ctx.run.game.rarity != null:
			_grid.rarity_colors = ctx.run.game.rarity.color_for


## True while a trade session is open with its window (the tab belongs in the Character window).
func is_trading() -> bool:
	var trade := _trade()
	return trade != null and trade.is_active()


## The trader's name ("Marta"), or "".
func trader_name() -> String:
	var trade := _trade()
	return trade.trader.trader_name if trade != null and trade.trader != null else ""


## Rebuilds the tab from the trade session's view.
func refresh() -> void:
	var trade := _trade()
	var run := run_session()
	if trade == null or not trade.is_active() or run == null:
		_view = {}
		_header.text = "NO TRADER"
		return
	_view = trade.view(run)
	_header.text = str(_view.get("title", "%s'S STALL" % trader_name())).to_upper()
	var hero := hero_entity()
	_purse.text = "YOU CARRY %d GOLD" % int(_view.get("purse", 0))
	if hero != null and hero.inventory != null:
		_bag_count.text = "BAG %d/%d" % [hero.inventory.used_slots(), hero.inventory.capacity]
		_bag_count.theme_type_variation = &"MicroDangerLabel" if hero.inventory.is_full() else &"MicroBoldLabel"
	var game: GameConfig = run.game
	var wares: Array = _view.get("wares", [])
	for i in _wares.size():
		var slot := _wares[i]
		var ware: Dictionary = wares[i] if i < wares.size() else {}
		_fill(slot, ware.get("item"), game)
		if ware.is_empty():
			continue
		var sold := bool(ware.get("sold", false))
		slot.cost_text = "SOLD" if sold else str(int(ware.get("price", 0)))
		slot.no_mana = not sold and int(ware.get("price", 0)) > int(_view.get("purse", 0))
		slot.unavailable = sold
		slot.selected = _pick_kind == PICK_WARE and _pick_index == i
	var supplies: Array = _view.get("supplies", [])
	for i in _supplies.size():
		var slot := _supplies[i]
		var row: Dictionary = supplies[i] if i < supplies.size() else {}
		_fill(slot, row.get("item"), game)
		slot.visible = not row.is_empty()
		if row.is_empty():
			continue
		slot.count = int(row.get("left", 0))
		slot.cost_text = str(int(row.get("price", 0)))
		slot.no_mana = int(row.get("price", 0)) > int(_view.get("purse", 0))
		slot.unavailable = int(row.get("left", 0)) <= 0
		slot.selected = _pick_kind == PICK_SUPPLY and _pick_index == i
	var rumor: Dictionary = _view.get("rumor", {})
	var intel := HuntInfo.intel_level(run)
	if bool(rumor.get("available", false)):
		_rumor_text.text = "Rumor · %d g · +1 Lair Intel" % int(rumor.get("price", 40))
		_rumor_sub.text = "LAIR INTEL %d » %d · DOUBLE-CLICK: BUY" % [intel, mini(intel + 1, LairIntel.MAX_LEVEL)]
	else:
		var said := str(rumor.get("text", ""))
		_rumor_text.text = said if not said.is_empty() else "No more rumors here."
		_rumor_sub.text = ""
	_rumor_text.self_modulate = HuntInfo.color(run)
	_rumor_slot.selected = _pick_kind == PICK_RUMOR
	_rumor_slot.unavailable = not bool(rumor.get("available", false))
	_grid.refresh()
	for i in _grid.slot_count():
		_grid.slot(i).selected = _bag_pick == i
	var sold_list: Array = _view.get("sold", [])
	for i in _sold.size():
		var entry: Dictionary = sold_list[i] if i < sold_list.size() else {}
		_fill(_sold[i], entry.get("def"), game)
		if not entry.is_empty():
			_sold[i].count = int(entry.get("count", 1))
			_sold[i].cost_text = str(int(entry.get("price", 0)))
			_sold[i].no_mana = int(entry.get("price", 0)) > int(_view.get("purse", 0))
			_sold[i].selected = _pick_kind == PICK_SOLD and _pick_index == i
	_refresh_details()
	_refresh_sell()


## Buys the selected ware, supply, rumor or buyback (free); refusals show. BE phase D4 (GDD §16.6 "Trade", §16.14
## tier 1 "flights and count-ups"): a bought item's icon flies from its slot to its bag slot (0.25 s) and the purse
## counts down.
func buy_selected() -> void:
	var run := HuntInfo.session_of(run_session())
	if run == null:
		return
	var flight := _flight_source()
	var purse_before := _purse_now()
	var reason := ""
	match _pick_kind:
		PICK_WARE:
			reason = run.trade_buy_ware(_pick_index)
		PICK_SUPPLY:
			reason = run.trade_buy_supply(_pick_index)
		PICK_RUMOR:
			reason = run.trade_buy_rumor()
		PICK_SOLD:
			reason = run.trade_buy_back(_pick_index)
		_:
			return
	# Gate D (GDD §16.13, D2's request): a rumor bought sounds rumor_buy.
	_after(reason, _buy_button, &"rumor_buy" if _pick_kind == PICK_RUMOR else &"ui_buy")
	if reason.is_empty() and not flight.is_empty():
		var def: ItemDef = flight["def"]
		var to := _bag_slot_of(def)
		if to != null:
			fly_icon(def.icon, flight["from"], to.get_global_rect().get_center())
		_count_purse(purse_before, _purse_now())


## Sells the selected bag item ([param whole] the whole stack; free). BE phase D4 (GDD §16.6): its icon flies from the
## bag slot to the sales of this visit and the purse counts up.
func sell_selected(whole: bool = false) -> void:
	var run := HuntInfo.session_of(run_session())
	if run == null or _bag_pick < 0:
		return
	var from := _grid.slot(_bag_pick).get_global_rect().get_center() if _bag_pick < _grid.slot_count() else Vector2.ZERO
	var stack := hero_entity().inventory.stack_at(_bag_pick) if hero_entity() != null else null
	var def: ItemDef = stack.def if stack != null else null
	var purse_before := _purse_now()
	var reason := run.trade_sell(_bag_pick, 0 if whole else 1)
	_after(reason, _sell_button, &"ui_sell")
	if reason.is_empty() and def != null and not _sold.is_empty():
		fly_icon(def.icon, from, _sold[0].get_global_rect().get_center())
		_count_purse(purse_before, _purse_now())


## BE phase D4 (GDD §16.6): flies [param icon] (32 px) from [param from] to [param to] (canvas points, its centre) over
## the tab in [constant FLIGHT_SECONDS] (QUAD in-out), then frees it; nothing at Interface motion Off. Returns the
## flying icon (null when none flies).
func fly_icon(icon: Texture2D, from: Vector2, to: Vector2) -> TextureRect:
	if icon == null or UiMotion.motion_off() or not is_inside_tree() or from == Vector2.ZERO:
		return null
	var rect := TextureRect.new()
	rect.texture = icon
	rect.top_level = true
	rect.z_index = 10
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Vector2(FLIGHT_ICON, FLIGHT_ICON)
	rect.position = (from - rect.size / 2.0).round()
	add_child(rect)
	var tween := rect.create_tween()
	tween.tween_property(rect, "position", (to - rect.size / 2.0).round(), FLIGHT_SECONDS) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(rect.queue_free)
	return rect


# BE phase D4: the slot the pick flies from and its item ({from, def}), {} for the rumor or nothing.
func _flight_source() -> Dictionary:
	var slot: SlotView = null
	var def: ItemDef = null
	match _pick_kind:
		PICK_WARE:
			var wares: Array = _view.get("wares", [])
			if _pick_index < _wares.size() and _pick_index < wares.size():
				slot = _wares[_pick_index]
				def = (wares[_pick_index] as Dictionary).get("item")
		PICK_SUPPLY:
			var supplies: Array = _view.get("supplies", [])
			if _pick_index < _supplies.size() and _pick_index < supplies.size():
				slot = _supplies[_pick_index]
				def = (supplies[_pick_index] as Dictionary).get("item")
		PICK_SOLD:
			var sold: Array = _view.get("sold", [])
			if _pick_index < _sold.size() and _pick_index < sold.size():
				slot = _sold[_pick_index]
				def = (sold[_pick_index] as Dictionary).get("def")
	if slot == null or def == null or not slot.is_inside_tree():
		return {}
	return {"from": slot.get_global_rect().get_center(), "def": def}


# BE phase D4: the bag grid's slot that holds [param def] now (the last one), or null.
func _bag_slot_of(def: ItemDef) -> SlotView:
	var hero := hero_entity()
	if hero == null or hero.inventory == null or def == null:
		return null
	var found := -1
	for i in hero.inventory.capacity:
		var stack := hero.inventory.stack_at(i)
		if stack != null and stack.def != null and stack.def.id == def.id:
			found = i
	return _grid.slot(found) if found >= 0 and found < _grid.slot_count() else null


func _purse_now() -> int:
	var hero := hero_entity()
	return hero.purse if hero != null else 0


# BE phase D4 (GDD §16.6, §16.11 "Counters"): the purse counts from [param before] to [param after] (0.3 s, QUAD out).
func _count_purse(before: int, after: int) -> void:
	if before == after or UiMotion.motion_off() or _purse == null:
		return
	if _purse_tween != null and _purse_tween.is_valid():
		_purse_tween.kill()
	_purse_tween = _purse.create_tween()
	_purse_tween.tween_method(func(value: float) -> void:
		if is_instance_valid(_purse):
			_purse.text = "YOU CARRY %d GOLD" % roundi(value), float(before), float(after), PURSE_SECONDS) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Selects [param kind] [param index] (PICK_*); a bag pick selects the sell box.
func select(kind: StringName, index: int) -> void:
	if kind == PICK_BAG:
		_bag_pick = index
	else:
		_pick_kind = kind
		_pick_index = index
	refresh()


## The current trader-side pick ({kind, index}) and the bag pick (tests).
func selection() -> Dictionary:
	return {"kind": _pick_kind, "index": _pick_index, "bag": _bag_pick}


## The details box's lines as plain text (tests, captures).
func details_text() -> PackedStringArray:
	var out := PackedStringArray([_detail_title.text, _detail_sub.text])
	for child: Node in _detail_lines.get_children():
		if child is Label:
			out.append((child as Label).text)
	out.append(_detail_price.text)
	out.append(_buy_button.text)
	return out


## The sell box's lines (tests, captures).
func sell_text() -> PackedStringArray:
	return PackedStringArray([_sell_title.text, _sell_sub.text, _sell_price.text, _sell_warnings.text,
			_sell_button.text])


## The ware slots.
func ware_slots() -> Array[SlotView]:
	return _wares.duplicate()


## The bag grid.
func grid() -> ItemGrid:
	return _grid


func footers() -> PackedStringArray:
	var enter := DungeonWindow.key_text(&"confirm", "ENTER")
	return PackedStringArray(["%s BUY OR SELL · %s MOVE · ESC CLOSE (KEEPS THE STALL OPEN)" % [enter,
			DungeonWindow.arrows_text()], "CLICK SELECTS · DOUBLE-CLICK BUYS OR SELLS · SHIFT+CLICK SELLS ALL"])


## The tab's keys: the arrows move the pick over the wares and supplies (Shift: over the bag), Enter buys or sells.
func handle_input(event: InputEvent) -> bool:
	var action := DungeonWindow.action_of(event)
	var direction := DungeonWindow.direction_of(action)
	if direction != Vector2i.ZERO:
		if DungeonWindow.shift_held(event):
			var count := _grid.slot_count()
			if count > 0:
				var at := _bag_pick if _bag_pick >= 0 else 0
				at = clampi(at + direction.x + direction.y * _grid.columns, 0, count - 1)
				select(PICK_BAG, at)
		else:
			_move_pick(direction)
		return true
	if action == &"confirm":
		if DungeonWindow.shift_held(event) and _bag_pick >= 0:
			sell_selected(false)
		elif _pick_kind == PICK_BAG or (_bag_pick >= 0 and _pick_kind == &""):
			sell_selected(false)
		else:
			buy_selected()
		return true
	if action == &"slot_drop" and _bag_pick >= 0:
		sell_selected(false)
		return true
	return false


func save_state() -> Dictionary:
	return {"kind": _pick_kind, "index": _pick_index, "bag": _bag_pick}


func restore_state(state: Dictionary) -> void:
	_pick_kind = state.get("kind", _pick_kind)
	_pick_index = int(state.get("index", _pick_index))
	_bag_pick = int(state.get("bag", _bag_pick))


func on_hidden() -> void:
	for slot: SlotView in _wares + _supplies + _sold + [_rumor_slot]:
		Overlay.hide_tooltip(slot)


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_header = _label("", &"SectionHeader", Rect2(0, 2, 228, 13))
	_header.uppercase = true
	_bag_count = _label("BAG 0/30", &"MicroBoldLabel", Rect2(242, 2, 80, 13))
	_purse = _label("", &"MicroBoldLabel", Rect2(330, 2, 140, 13))
	_purse.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in 6:
		var slot := _slot(WARES_ORIGIN + Vector2(PITCH * i, 0), _ware_tooltip.bind(i))
		slot.clicked.connect(func(_shift: bool) -> void: select(PICK_WARE, i))
		slot.double_clicked.connect(func() -> void:
			select(PICK_WARE, i)
			buy_selected())
		_wares.append(slot)
	for i in 6:
		var slot := _slot(SUPPLIES_ORIGIN + Vector2(PITCH * i, 0), _supply_tooltip.bind(i))
		slot.clicked.connect(func(_shift: bool) -> void: select(PICK_SUPPLY, i))
		slot.double_clicked.connect(func() -> void:
			select(PICK_SUPPLY, i)
			buy_selected())
		_supplies.append(slot)
	_rumor_slot = _slot(RUMOR_RECT.position, _rumor_tooltip)
	_rumor_slot.item_icon = HuntInfo.PIP_LIT
	_rumor_slot.clicked.connect(func(_shift: bool) -> void: select(PICK_RUMOR, 0))
	_rumor_slot.double_clicked.connect(func() -> void:
		select(PICK_RUMOR, 0)
		buy_selected())
	var rumor_icon := load("res://assets/icons/glyphs/rumor_note.png") as Texture2D
	if rumor_icon != null:
		_rumor_slot.item_icon = rumor_icon
	_rumor_text = _label("", &"HuntLabel", Rect2(42, 125, 186, 15))
	_rumor_text.clip_text = true
	_rumor_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_rumor_sub = _label("", &"MicroDimLabel", Rect2(42, 143, 186, 13))
	var details := PanelContainer.new()
	details.theme_type_variation = &"InsetPanel"
	details.position = DETAILS_RECT.position
	details.size = DETAILS_RECT.size
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.clip_contents = true
	add_child(details)
	_details = VBoxContainer.new()
	_details.add_theme_constant_override(&"separation", 1)
	_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_child(_details)
	_detail_title = _inline("", &"HeadingLabel", _details)
	_detail_sub = _inline("", &"MicroDimLabel", _details)
	_detail_lines = VBoxContainer.new()
	_detail_lines.add_theme_constant_override(&"separation", 0)
	_detail_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_lines.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details.add_child(_detail_lines)
	_detail_price = _inline("", &"BodyLabel", _details)
	_buy_button = PixelButton.new("Buy", &"PrimaryButton", DungeonWindow.key_text(&"confirm", "ENTER"))
	_buy_button.focus_mode = Control.FOCUS_NONE
	_buy_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_buy_button.confirmed.connect(buy_selected)
	_details.add_child(_buy_button)
	_grid = ItemGrid.new()
	_grid.columns = 6
	_grid.drag_kind = SlotPayload.KIND_BAG
	_grid.position = BAG_ORIGIN
	_grid.set_slot_count(30)
	_grid.tooltip_provider = _bag_tooltip
	_grid.slot_clicked.connect(_on_bag_clicked)
	_grid.slot_double_clicked.connect(func(index: int) -> void:
		select(PICK_BAG, index)
		sell_selected(false))
	add_child(_grid)
	var sell := PanelContainer.new()
	sell.theme_type_variation = &"InsetPanel"
	sell.position = SELL_RECT.position
	sell.size = SELL_RECT.size
	sell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sell.clip_contents = true
	add_child(sell)
	var sell_column := VBoxContainer.new()
	sell_column.add_theme_constant_override(&"separation", 1)
	sell_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sell.add_child(sell_column)
	_sell_title = _inline("", &"BodyLabel", sell_column)
	_sell_sub = _inline("", &"MicroDimLabel", sell_column)
	_sell_price = _inline("", &"GoldLabel", sell_column)
	_sell_warnings = _inline("", &"WarningLabel", sell_column)
	_sell_warnings.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sell_button = PixelButton.new("Sell", &"ActionButton", DungeonWindow.key_text(&"confirm", "ENTER"))
	_sell_button.focus_mode = Control.FOCUS_NONE
	_sell_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_sell_button.confirmed.connect(func() -> void: sell_selected(false))
	sell_column.add_child(_sell_button)
	var sold_head := _label("SOLD THIS VISIT", &"SectionHeader", Rect2(0, 309, 228, 13))
	sold_head.uppercase = true
	_label("CLICK: BUY BACK · CLEARED WHEN YOU LEAVE", &"MicroDimLabel", Rect2(230, 309, 240, 13)) \
			.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in SOLD_SLOTS:
		var slot := _slot(SOLD_ORIGIN + Vector2(PITCH * i, 0), _sold_tooltip.bind(i))
		slot.clicked.connect(func(_shift: bool) -> void: select(PICK_SOLD, i))
		slot.double_clicked.connect(func() -> void:
			select(PICK_SOLD, i)
			buy_selected())
		_sold.append(slot)


func _slot(at: Vector2, provider: Callable) -> SlotView:
	var slot := SlotView.new(&"ItemSlot")
	slot.position = at
	slot.size = Vector2(36, 36)
	slot.tooltip_provider = provider
	add_child(slot)
	return slot


func _fill(slot: SlotView, def: Variant, game: GameConfig) -> void:
	slot.cost_text = ""
	slot.no_mana = false
	slot.unavailable = false
	slot.selected = false
	if def == null or not (def is ItemDef):
		slot.clear_item()
		return
	var item := def as ItemDef
	slot.item_icon = item.icon
	slot.item_def = item
	slot.count = 1
	slot.rarity_color = ItemText.rarity_color(item, game)


func _label(text: String, variation: StringName, rect: Rect2) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = rect.position
	label.size = rect.size
	add_child(label)
	return label


func _inline(text: String, variation: StringName, parent: Control) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(label)
	return label


# --- Refreshing ----------------------------------------------------------------------------------------------------


func _refresh_details() -> void:
	for child: Node in _detail_lines.get_children():
		_detail_lines.remove_child(child)
		child.queue_free()
	var run := run_session()
	var purse := int(_view.get("purse", 0))
	var def: ItemDef = null
	var price := 0
	var reason := ""
	match _pick_kind:
		PICK_WARE:
			var wares: Array = _view.get("wares", [])
			if _pick_index < wares.size():
				var ware: Dictionary = wares[_pick_index]
				def = ware.get("item")
				price = int(ware.get("price", 0))
				reason = str(ware.get("reason", ""))
		PICK_SUPPLY:
			var supplies: Array = _view.get("supplies", [])
			if _pick_index < supplies.size():
				var row: Dictionary = supplies[_pick_index]
				def = row.get("item")
				price = int(row.get("price", 0))
				reason = str(row.get("reason", ""))
		PICK_SOLD:
			var sold: Array = _view.get("sold", [])
			if _pick_index < sold.size():
				var entry: Dictionary = sold[_pick_index]
				def = entry.get("def")
				price = int(entry.get("price", 0))
				reason = "Not enough gold: you need %d more." % (price - purse) if price > purse else ""
		PICK_RUMOR:
			var rumor: Dictionary = _view.get("rumor", {})
			_detail_title.text = "A rumor"
			_detail_title.remove_theme_color_override(&"font_color")
			_detail_sub.text = "+1 LAIR INTEL"
			_line("Traders hear where the boss hides.", &"MutedLabel")
			price = int(rumor.get("price", 40))
			reason = str(rumor.get("reason", ""))
			_detail_price.text = "PRICE %d · YOU HAVE %d" % [price, purse]
			_set_buy(reason, price, purse)
			return
	if def == null:
		_detail_title.text = "Choose a ware"
		_detail_sub.text = ""
		_detail_price.text = ""
		_buy_button.disabled = true
		_buy_button.text = "Buy"
		return
	_detail_title.text = ItemText.item_name(def)
	_detail_title.add_theme_color_override(&"font_color", ItemText.rarity_color(def, run.game if run != null else null))
	_detail_sub.text = ItemTooltips.subtitle(def)
	var hero := hero_entity()
	if def.equippable() != null and hero != null and run != null:
		var rows := ItemTooltips.preview_rows(def, run)
		if not rows.is_empty():
			_line("IF EQUIPPED", &"SectionHeader")
		for i in mini(rows.size(), 4):
			_line(str(rows[i]["text"]), &"SuccessLabel" if float(rows[i].get("delta", 0.0)) >= 0.0 else &"DangerLabel")
	else:
		var summary := ItemText.summary(def, run)
		if not summary.is_empty():
			_line(summary, &"MutedLabel")
	_detail_price.text = "PRICE %d · YOU HAVE %d" % [price, purse]
	_detail_price.theme_type_variation = &"DangerLabel" if price > purse else &"BodyLabel"
	_set_buy(reason, price, purse)


func _set_buy(reason: String, price: int, purse: int) -> void:
	_buy_button.disabled = not reason.is_empty()
	if reason.is_empty():
		_buy_button.text = "Buy"
	elif price > purse:
		_buy_button.text = "Need %d more" % (price - purse)
	elif reason == TradeSession.NO_ROOM_REASON:
		_buy_button.text = "No room"
	elif reason == TradeSession.SOLD_OUT_REASON:
		_buy_button.text = "Sold out"
	else:
		_buy_button.text = ItemCommands.short_hint(reason).capitalize() if reason.length() > 18 else reason.trim_suffix(".")
	_buy_button.key_hint = DungeonWindow.key_text(&"confirm", "ENTER") if reason.is_empty() else ""


func _refresh_sell() -> void:
	var hero := hero_entity()
	var trade := _trade()
	var run := run_session()
	var stack := hero.inventory.stack_at(_bag_pick) if hero != null and hero.inventory != null and _bag_pick >= 0 \
			else null
	if stack == null or trade == null or run == null:
		_sell_title.text = "Choose an item in your bag"
		_sell_title.remove_theme_color_override(&"font_color")
		_sell_sub.text = ""
		_sell_price.text = ""
		_sell_warnings.text = ""
		_sell_button.disabled = true
		return
	_sell_title.text = ItemText.name_with_count(stack.def, stack.count)
	_sell_title.add_theme_color_override(&"font_color", ItemText.rarity_color(stack.def, run.game))
	_sell_sub.text = ItemTooltips.subtitle(stack.def, stack.count)
	var reason := trade.sell_reason(run, _bag_pick)
	if reason.is_empty():
		_sell_price.text = "SELLS FOR %d" % PriceBook.trader_sell_price(stack.def, trade.trader.trader)
		_sell_warnings.text = "\n".join(trade.sale_warnings(run, _bag_pick))
		_sell_warnings.theme_type_variation = &"WarningLabel"
	else:
		_sell_price.text = ""
		_sell_warnings.text = reason
		_sell_warnings.theme_type_variation = &"DangerLabel"
	_sell_button.disabled = not reason.is_empty()


func _line(text: String, variation: StringName) -> void:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_detail_lines.add_child(label)


func _move_pick(direction: Vector2i) -> void:
	var rows: Array[Array] = [_wares, _supplies, [_rumor_slot]]
	var row := 0
	match _pick_kind:
		PICK_SUPPLY:
			row = 1
		PICK_RUMOR:
			row = 2
		PICK_SOLD:
			row = 3
	if row == 3:
		row = 2
	var column := _pick_index if _pick_kind != PICK_RUMOR else 0
	row = clampi(row + direction.y, 0, 2)
	var visible_count := 0
	for slot: SlotView in rows[row]:
		if (slot as SlotView).visible:
			visible_count += 1
	column = clampi(column + direction.x, 0, maxi(0, visible_count - 1))
	select([PICK_WARE, PICK_SUPPLY, PICK_RUMOR][row], column)
	var shown: SlotView = rows[row][column]
	shown.show_tooltip(true)


func _after(reason: String, source: Control, cue: StringName) -> void:
	if not reason.is_empty():
		if ctx != null:
			ctx.reject(reason, source)
		return
	var cue_def := Audio.cue_def(cue)
	Audio.play(cue if cue_def != null and not cue_def.is_silent() else &"ui_drop")
	if ctx != null and ctx.windows != null:
		ctx.windows.refresh_all()
	else:
		refresh()


func _on_bag_clicked(index: int, shift: bool) -> void:
	if shift:
		select(PICK_BAG, index)
		sell_selected(true)
		return
	select(PICK_BAG, index)


func _trade() -> TradeSession:
	var session := HuntInfo.session_of(run_session())
	return session.hunt.trade if session != null and session.hunt != null else null


# --- Tooltips ------------------------------------------------------------------------------------------------------


func _ware_tooltip(index: int) -> TooltipContent:
	var wares: Array = _view.get("wares", [])
	if index >= wares.size() or wares[index].get("item") == null:
		return null
	var ware: Dictionary = wares[index]
	var tip := ItemTooltips.build(ware["item"], run_session(), 1, ItemTooltips.CONTEXT_WARE)
	tip.section()
	if bool(ware.get("sold", false)):
		tip.row("SOLD", UiPalette.TEXT_MUTED)
	else:
		var price := int(ware.get("price", 0))
		tip.row("PRICE %d · you carry %d" % [price, int(_view.get("purse", 0))],
				UiPalette.DANGER if price > int(_view.get("purse", 0)) else UiPalette.GOLD)
	return placed(tip)


func _supply_tooltip(index: int) -> TooltipContent:
	var supplies: Array = _view.get("supplies", [])
	if index >= supplies.size() or supplies[index].get("item") == null:
		return null
	var row: Dictionary = supplies[index]
	var tip := ItemTooltips.build(row["item"], run_session(), 1, ItemTooltips.CONTEXT_WARE)
	tip.section()
	tip.row("PRICE %d · you carry %d · %d left" % [int(row.get("price", 0)), int(_view.get("purse", 0)),
			int(row.get("left", 0))], UiPalette.GOLD)
	return placed(tip)


func _rumor_tooltip() -> TooltipContent:
	var rumor: Dictionary = _view.get("rumor", {})
	var tip := TooltipContent.new().titled("Rumor", HuntInfo.color(run_session()), "+1 LAIR INTEL")
	tip.section()
	if bool(rumor.get("available", false)):
		tip.row("%s tells you what the traders have heard of %s's lair." % [trader_name(),
				HuntInfo.boss_name(run_session())])
		tip.row("PRICE %d · you carry %d" % [int(rumor.get("price", 40)), int(_view.get("purse", 0))], UiPalette.GOLD)
		tip.with_footer("DOUBLE-CLICK: BUY (FREE)")
	else:
		tip.row(str(rumor.get("text", "Nothing you don't already know.")), UiPalette.TEXT_MUTED)
	return placed(tip)


func _sold_tooltip(index: int) -> TooltipContent:
	var sold: Array = _view.get("sold", [])
	if index >= sold.size():
		return null
	var entry: Dictionary = sold[index]
	var tip := ItemTooltips.build(entry["def"], run_session(), int(entry.get("count", 1)), ItemTooltips.CONTEXT_WARE)
	tip.section()
	tip.row("BUY BACK FOR %d" % int(entry.get("price", 0)), UiPalette.GOLD)
	tip.with_footer("DOUBLE-CLICK: BUY BACK (FREE)")
	return placed(tip)


func _bag_tooltip(index: int) -> TooltipContent:
	var hero := hero_entity()
	var stack := hero.inventory.stack_at(index) if hero != null and hero.inventory != null else null
	var trade := _trade()
	if stack == null:
		return null
	var tip := ItemTooltips.build(stack.def, run_session(), stack.count, ItemTooltips.CONTEXT_BAG, stack.uid)
	if trade != null and trade.trader != null:
		var reason := trade.sell_reason(run_session(), index)
		tip.section()
		if reason.is_empty():
			tip.row("SELLS FOR %d" % PriceBook.trader_sell_price(stack.def, trade.trader.trader), UiPalette.GOLD)
		else:
			tip.row(reason, UiPalette.DANGER)
		tip.with_footer("DOUBLE-CLICK: SELL (FREE) · SHIFT+CLICK: SELL ALL")
	return placed(tip)
