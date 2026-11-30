class_name GearScreen
extends MenuScreen
## The hero's gear between runs (UI_DESIGN 37.2; DECISIONS BG1 to BG5; ARCHITECTURE §44.3), opened from the main menu's
## character card ([Gear I], or I on the home screen). Before it, changing the hero's gear or reaching the stash with
## it took a random dungeon's first floor and a leave (the user's report of 2026-11-12). It is the Bag tab's layout with
## the shared stash beside it: the ten paperdoll slots around the 3× doll, the 5×5 bag with its letters, the stash's
## grid (10 columns, 8 on a narrow canvas, scrolling past 5 rows), the caption, and the stat strip with the equip
## preview of the hovered or chosen item. Every change is free and saved at once (SaveManager.hero_*), by the run's
## rules: the hero's slots and requirements, what an equip displaces goes back where the new item came from, nothing is
## ever destroyed, gold taken from the stash goes to the treasury. Scene: scenes/menu/gear_screen.tscn.
##
## Mouse: a double click does the slot's default (a worn item: take off into the bag; gear in the bag or the stash:
## equip it; anything else: across to the other grid), a right click opens the slot's menu (Equip, Take off, To the
## stash, Take, Move to the other hand or ring), a drag moves an item anywhere it may go (onto a paperdoll slot: equip
## there; between and inside the grids: move, merge or swap). Keys: the arrows move the cursor over one grid (the two
## paperdoll columns, the bag's five, the stash's), Tab jumps to the next of the three, Enter does the default, Shift+
## Enter opens the menu, Shift+S sorts the grid under the cursor, Esc goes back. The screen keeps the keyboard focus
## itself (its buttons are mouse targets), so the arrows never wander to a button.

## The worn area of the cursor.
const AREA_WORN := &"worn"
## The bag area of the cursor.
const AREA_BAG := SlotPayload.KIND_BAG
## The stash area of the cursor.
const AREA_STASH := SlotPayload.KIND_STASH
## The bag grid's x in the content block (the Bag tab's 4.9).
const BAG_X := 188
## The stash grid's x in the content block.
const STASH_X := 400
## The slot pitch.
const PITCH := BagTab.PITCH
## The rows of slots shown (the paperdoll's and the bag's; the stash scrolls past them).
const ROWS := 5
## The most stash columns, and the fewest.
const STASH_COLUMNS_MAX := 10
const STASH_COLUMNS_MIN := 5
## The stash scroll bar's width beside its grid.
const SCROLL_BAR := 8
## The caption's and the strip's top below the grids' top.
const CAPTION_DY := 196
const STRIP_DY := 232
## Addition (2026-11-14, DECISIONS UL8; UI_DESIGN 40.8): the stats' column below the doll: its top (under the
## paperdoll's last row), a row's step and the column's width (the paperdoll's, short of the bag grid).
const STATS_DY := 196
const STAT_STEP := 15
## Addition (DECISIONS UL8): the stats listed (GearPreviewText.entries: HP, MP, Attack, STR, DEX, INT, Crit).
const STAT_COUNT := 7
const STATS_WIDTH := 176
## The caption's second line when nothing is hovered or chosen.
const IDLE_HINT := "Double-click: equip or move · right-click: more · drag: move. Changes are free and saved at once."
## The key hints line.
const HINTS := "ARROWS CHOOSE · TAB NEXT GRID · ENTER EQUIP OR MOVE · SHIFT+ENTER MORE · SHIFT+S SORT"
## The refusal of a drop that goes nowhere.
const NOT_THERE := "That doesn't go there."

var _title: Label
var _worn_label: Label
var _bag_label: Label
var _gold_label: Label
var _stash_label: Label
var _bag_sort: PixelButton
var _stash_sort: PixelButton
var _paperdoll: Dictionary = {}
var _doll: DollView
var _bag_grid: ItemGrid
var _stash_scroll: PixelScroll
var _stash_grid: ItemGrid
var _caption_title: RichTextLabel
var _caption_summary: Label
# DECISIONS UL8: the stats below the doll, one a row (its icon and its rich text).
var _stat_icons: Array[TextureRect] = []
var _stat_rows: Array[RichTextLabel] = []
var _hints: Label
var _back: PixelButton

var _profile: PlayerProfile = null
var _hero: Entity = null
var _bag: Inventory = null
var _stash: Inventory = null
var _stash_columns: int = STASH_COLUMNS_MAX
var _area: StringName = AREA_BAG
var _cell: Vector2i = Vector2i.ZERO
var _hover_area: StringName = &""
var _hover_index: int = -1
var _drag: SlotPayload = null
var _back_to: StringName = MainMenu.SCREEN_HOME


func _init() -> void:
	super()
	focus_mode = Control.FOCUS_ALL
	_build()


func _ready() -> void:
	SaveManager.profiles_changed.connect(_on_profiles_changed)


# (MenuScreen's own _notification still lays the screen out on a resize: Godot calls each script's in the chain.)
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PREDELETE:
			_dispose()
		NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT:
			# The cursor shows only while the screen has the keyboard.
			if _hero != null:
				_apply_cursor(false)
				_update_feedback()


func on_shown(data: Dictionary) -> void:
	_back_to = data.get("from", MainMenu.SCREEN_HOME)
	_hover_area = &""
	_hover_index = -1
	refresh()
	super(data)


func on_hidden() -> void:
	super()
	_hover_area = &""
	_hover_index = -1
	_drag = null


func default_focus() -> Control:
	return self


func handle_cancel() -> bool:
	go_back()
	return true


func handle_key(event: InputEventKey) -> bool:
	return _key(event)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventKey and _key(event as InputEventKey):
		accept_event()


## Rebuilds the screen from the save: the selected character's bag and gear, the shared stash, the hero built outside
## the run for the stat strip. With no character selected it goes back.
func refresh() -> void:
	var profile_name := main_menu.selected_profile_name() if main_menu != null else ""
	_profile = SaveManager.get_profile(profile_name) if not profile_name.is_empty() else null
	_dispose()
	if _profile == null:
		if is_visible_in_tree() and main_menu != null:
			go_back.call_deferred()
		return
	var limits := SaveManager.limits()
	_bag = Inventory.new(limits.bag_slots)
	_bag.from_records(_profile.bag, DB.get_def)
	_stash = Inventory.new(limits.stash_slots)
	_stash.from_records(SaveManager.stash_records(), DB.get_def)
	_hero = PlayerBuilder.build_detached(_profile, DB.config, DB.get_def)
	_title.text = "%s'S GEAR" % _profile.name.to_upper()
	_bag_label.text = "BAG %d/%d" % [_bag.used_slots(), _bag.capacity]
	_bag_label.theme_type_variation = &"ThreatChip" if _bag.is_full() else &"MicroBoldLabel"
	_gold_label.text = "Treasury %s" % UiFormat.number(_profile.gold)
	_stash_label.text = "STASH %d/%d · SHARED" % [_stash.used_slots(), _stash.capacity]
	_bag_grid.bind(_bag, false)
	_stash_grid.bind(_stash, false)
	var pips := bool(Settings.get_value(Settings.RARITY_PIPS))
	for grid: ItemGrid in [_bag_grid, _stash_grid]:
		for i in grid.slot_count():
			var stack := grid.inventory.stack_at(i)
			grid.slot(i).rarity_pips = BagTab.rarity_pips(stack.def if stack != null else null, pips)
			grid.slot(i).refresh_tooltip()
	for slot: int in _paperdoll:
		_refresh_slot(slot)
		(_paperdoll[slot] as SlotView).refresh_tooltip()
	_doll.set_from_profile(_profile, DB.config, DB.get_def)
	layout()
	_clamp_cursor()
	_update_feedback()
	_apply_cursor(false)


## Back to the screen it came from (the home screen).
func go_back() -> void:
	if main_menu != null:
		main_menu.show_screen(_back_to)


func layout() -> void:
	if _title == null or size.x <= 0.0:
		return
	var block := content_block()
	var bx := block.x
	_stash_columns = clampi(floori(float(block.y - STASH_X - SCROLL_BAR + 2) / PITCH), STASH_COLUMNS_MIN,
			STASH_COLUMNS_MAX)
	if _stash_grid.columns != _stash_columns:
		_stash_grid.columns = _stash_columns
	MenuScreen.place(_title, Vector2(bx, row_y(24, 16)), _title.get_combined_minimum_size())
	var head := row_y(64, 52)
	var top := head + 21
	MenuScreen.place(_worn_label, Vector2(bx, head + 2), Vector2(176, 15))
	MenuScreen.place(_bag_label, Vector2(bx + BAG_X, head + 2), _bag_label.get_combined_minimum_size())
	MenuScreen.place(_gold_label, Vector2(bx + BAG_X + _bag_label.size.x + 8, head + 2),
			_gold_label.get_combined_minimum_size())
	var sort_box := _bag_sort.get_combined_minimum_size()
	MenuScreen.place(_bag_sort, Vector2(bx + BAG_X + 5 * PITCH - 2 - sort_box.x, head - 3), Vector2(sort_box.x, 21))
	var stash_width := _stash_columns * PITCH - 2
	MenuScreen.place(_stash_label, Vector2(bx + STASH_X, head + 2), _stash_label.get_combined_minimum_size())
	sort_box = _stash_sort.get_combined_minimum_size()
	MenuScreen.place(_stash_sort, Vector2(bx + STASH_X + stash_width - sort_box.x, head - 3), Vector2(sort_box.x, 21))
	for slot: int in _paperdoll:
		var cell := _worn_cell(slot)
		MenuScreen.place(_paperdoll[slot], Vector2(bx + BagTab.COLUMN_X[cell.x], top + PITCH * cell.y), Vector2(36, 36))
	MenuScreen.place(_doll, Vector2(bx, top) + BagTab.DOLL_RECT.position - Vector2(0, BagTab.GRID_Y),
			BagTab.DOLL_RECT.size)
	MenuScreen.place(_bag_grid, Vector2(bx + BAG_X, top))
	MenuScreen.place(_stash_scroll, Vector2(bx + STASH_X, top), Vector2(stash_width + SCROLL_BAR, ROWS * PITCH - 2))
	# DECISIONS UL8 (the user's word, 2026-11-14): the stats one a row in the column below the doll, so an item's
	# tooltip over the grids never hides them; the caption (the item under the cursor) moves under the grids.
	MenuScreen.place(_caption_title, Vector2(bx + BAG_X, top + CAPTION_DY), Vector2(block.y - BAG_X, 15))
	MenuScreen.place(_caption_summary, Vector2(bx + BAG_X, top + CAPTION_DY + 15), Vector2(block.y - BAG_X, 15))
	var side := float(StatIcons.SIZE)
	for i: int in _stat_rows.size():
		var stat_y := top + STATS_DY + STAT_STEP * i
		MenuScreen.place(_stat_icons[i], Vector2(bx, stat_y), Vector2(side, side))
		MenuScreen.place(_stat_rows[i], Vector2(bx + side + 4, stat_y), Vector2(STATS_WIDTH - side - 4, STAT_STEP))
	var y := size.y - 45
	var back := _back.get_combined_minimum_size()
	MenuScreen.place(_back, Vector2(bx + block.y - back.x, y), Vector2(back.x, 21))
	MenuScreen.place(_hints, Vector2(bx, y + 4), Vector2(maxf(0.0, block.y - back.x - 12), 13))


## The bottom row (the key hints and Back): toasts stay above it.
func bottom_row_top() -> float:
	var row: Array[Control] = [_hints, _back]
	return row_top(row) - 4.0


## The staged opening's frame (UI_DESIGN 33.3): the title.
func opening_frame() -> Array:
	return [_title]


# --- The commands (free, saved at once) ----------------------------------------------------------------------------


## Equips the item in [param source] (bag or stash) slot [param index] on the hero, in [param slot] (-1 = its first
## legal one). Returns "" or the refusal (toasted; [param from] shakes).
func equip(source: StringName, index: int, slot: int = -1, from: Control = null) -> String:
	if _profile == null:
		return ""
	var outcome := SaveManager.hero_equip(_profile.name, source, index, slot)
	return _report(outcome, from, &"ui_equip")


## Takes off what the hero wears in [param slot] into [param target] slot [param target_slot] (-1 = the first room;
## else the other grid).
func take_off(slot: int, target: StringName = AREA_BAG, target_slot: int = -1, from: Control = null) -> String:
	if _profile == null:
		return ""
	var outcome := SaveManager.hero_unequip(_profile.name, slot, target, target_slot)
	return _report(outcome, from, &"ui_equip")


## Moves the stack in [param from_area] slot [param from_index] to [param to_area] slot [param to_index] (-1 =
## anywhere): inside a grid a move, a merge or a swap; across, a transfer (what does not fit stays; a toast says so).
func move(from_area: StringName, from_index: int, to_area: StringName, to_index: int = -1,
		from: Control = null) -> String:
	if _profile == null:
		return ""
	var outcome := SaveManager.hero_move(_profile.name, from_area, from_index, to_area, to_index)
	var reason := _report(outcome, from, &"ui_drop")
	if reason.is_empty() and int(outcome.get("gold", 0)) > 0:
		Overlay.toast("%s gold went to the treasury." % UiFormat.number(int(outcome["gold"])), MenuText.TONE_SUCCESS)
	elif reason.is_empty() and not str(outcome.get("note", "")).is_empty():
		Overlay.toast(str(outcome["note"]), MenuText.TONE_WARNING)
	return reason


## Moves the worn item in [param from_slot] to the other hand or ring [param to_slot].
func move_worn(from_slot: int, to_slot: int, from: Control = null) -> String:
	if _profile == null:
		return ""
	return _report(SaveManager.hero_move_worn(_profile.name, from_slot, to_slot), from, &"ui_equip")


## Sorts the bag or the stash ([param area]).
func sort_area(area: StringName) -> String:
	if _profile == null or area == AREA_WORN:
		return ""
	return _report(SaveManager.hero_sort(_profile.name, area), null, &"ui_drop")


## The default action of [param area] slot [param index] (a double click, Enter): a worn item comes off into the bag;
## gear in the bag or the stash is equipped; anything else goes across to the other grid. "" or the refusal.
func default_action(area: StringName, index: int, from: Control = null) -> String:
	match area:
		AREA_WORN:
			if _hero == null or _hero.equipment.item_in(_hero.equipment.holder_slot(index)) == null:
				return ""
			return take_off(index, AREA_BAG, -1, from)
		AREA_BAG, AREA_STASH:
			var stack := _inventory(area).stack_at(index) if _inventory(area) != null else null
			if stack == null or stack.def == null:
				return ""
			if stack.def.equippable() != null:
				return equip(area, index, -1, from)
			return move(area, index, _other(area), -1, from)
	return ""


## The menu of [param area] slot [param index] (UI_DESIGN 37.2): its default first, every entry free.
func entries(area: StringName, index: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _hero == null:
		return out
	if area == AREA_WORN:
		var holder := _hero.equipment.holder_slot(index)
		var def := _hero.equipment.item_in(holder)
		if def == null:
			return out
		out.append(_entry("Take off", true, func() -> void: take_off(holder, AREA_BAG)))
		out.append(_entry("Take off to the stash", false, func() -> void: take_off(holder, AREA_STASH)))
		for other: int in _hero.equipment.legal_slots(def):
			if other == holder or def.equippable().category == Enums.SlotCategory.TWO_HANDED:
				continue
			var reason := _hero.equipment.can_move(holder, other)
			if reason == "It is already there.":
				continue
			var noun := "ring" if def.equippable().category == Enums.SlotCategory.RING else "hand"
			var entry := _entry("Move to the other %s" % noun, false, func() -> void: move_worn(holder, other))
			if not reason.is_empty():
				entry["disabled"] = true
				entry["hint"] = ItemCommands.short_hint(reason)
			out.append(entry)
		return out
	var stack := _inventory(area).stack_at(index) if _inventory(area) != null else null
	if stack == null or stack.def == null:
		return out
	var gear := stack.def.equippable() != null
	if gear:
		var entry := _entry("Equip", true, func() -> void: equip(area, index))
		var refusal := HeroGearOps.need(_profile, stack.def, DB.config)
		if not refusal.is_empty():
			entry["disabled"] = true
			entry["hint"] = ItemCommands.short_hint(refusal)
		out.append(entry)
	var across := "To the stash" if area == AREA_BAG else "Take into the bag"
	out.append(_entry(across, not gear, func() -> void: move(area, index, _other(area))))
	if area == AREA_BAG or area == AREA_STASH:
		out.append(_entry("Sort the %s" % ("bag" if area == AREA_BAG else "stash"), false,
				func() -> void: sort_area(area)))
	return out


# --- Cursor --------------------------------------------------------------------------------------------------------


## Puts the cursor on [param area]'s cell [param cell] (column, row inside that area) and shows its tooltip.
func set_cursor(area: StringName, cell: Vector2i) -> void:
	_area = area
	_cell = cell
	_clamp_cursor()
	_apply_cursor(true)
	_update_feedback()


## The cursor's area (worn, bag or stash).
func cursor_area() -> StringName:
	return _area


## The cursor's index: an Enums.EquipSlot on the paperdoll, else a bag or stash slot.
func cursor_index() -> int:
	match _area:
		AREA_WORN:
			return (BagTab.LEFT_COLUMN if _cell.x == 0 else BagTab.RIGHT_COLUMN)[_cell.y]
		AREA_BAG:
			return _cell.y * 5 + _cell.x
	return _cell.y * _stash_columns + _cell.x


## The slot control under the cursor.
func cursor_control() -> SlotView:
	match _area:
		AREA_WORN:
			return _paperdoll[cursor_index()]
		AREA_BAG:
			return _bag_grid.slot(cursor_index())
	return _stash_grid.slot(cursor_index())


# --- Tests and captures --------------------------------------------------------------------------------------------


## The paperdoll slot view of [param slot].
func equip_slot(slot: int) -> SlotView:
	return _paperdoll.get(slot)


## The bag grid.
func bag_grid() -> ItemGrid:
	return _bag_grid


## The stash grid.
func stash_grid() -> ItemGrid:
	return _stash_grid


## The doll.
func doll() -> DollView:
	return _doll


## The hero built outside the run (its stats and gear as the save holds them), or null.
func hero() -> Entity:
	return _hero


## The title, the counts and the treasury, as shown.
func header_texts() -> PackedStringArray:
	return PackedStringArray([_title.text, _bag_label.text, _gold_label.text, _stash_label.text])


## The caption's two lines as plain text.
func caption_text() -> PackedStringArray:
	return PackedStringArray([_caption_title.get_parsed_text(), _caption_summary.text])


## The stat strip's two lines as plain text.
func strip_text() -> PackedStringArray:
	var top := PackedStringArray()
	var bottom := PackedStringArray()
	for i: int in _stat_rows.size():
		(top if i < 3 else bottom).append(_stat_rows[i].get_parsed_text())
	return PackedStringArray([UiFormat.SEPARATOR.join(top), UiFormat.SEPARATOR.join(bottom)])


## Addition (DECISIONS UL8; tests): the stats' rows below the doll as shown ("HP 30/30", "STR 7 » 9"...).
func stat_rows_text() -> PackedStringArray:
	var out := PackedStringArray()
	for row: RichTextLabel in _stat_rows:
		out.append(row.get_parsed_text())
	return out


## Addition (DECISIONS UL8; tests): the rectangle of every stat row, in the screen's pixels.
func stat_rows_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for row: RichTextLabel in _stat_rows:
		out.append(Rect2(row.position, row.size))
	return out


## The Back button.
func back_button() -> PixelButton:
	return _back


## The Sort button of [param area] (bag or stash).
func sort_button(area: StringName) -> PixelButton:
	return _bag_sort if area == AREA_BAG else _stash_sort


## The hover the caption, the try-on and the strip follow (tests set it directly).
func set_hover(area: StringName, index: int) -> void:
	_hover_area = area
	_hover_index = index
	_update_feedback()


## Why [param payload] may not land on [param area] slot [param index] ("" when it may).
func drop_reason(payload: SlotPayload, area: StringName, index: int) -> String:
	if payload == null or _hero == null:
		return NOT_THERE
	var from := payload.kind
	if area == AREA_WORN:
		if from == AREA_BAG or from == AREA_STASH:
			var def := payload.def as ItemDef
			var reason := _hero.equipment.can_equip(def, index)
			return reason if not reason.is_empty() else HeroGearOps.need(_profile, def, DB.config)
		if from == SlotPayload.KIND_EQUIP:
			return _hero.equipment.can_move(payload.index, index)
		return NOT_THERE
	if from == AREA_BAG or from == AREA_STASH or from == SlotPayload.KIND_EQUIP:
		var def := payload.def as ItemDef
		if area == AREA_STASH and from != AREA_STASH and def != null and def.is_currency:
			return HeroGearOps.GOLD_REASON
		return ""
	return NOT_THERE


## Runs the drop of [param payload] on [param area] slot [param index] (UI_DESIGN 37.2's drags).
func perform_drop(payload: SlotPayload, area: StringName, index: int, target: Control = null) -> String:
	if payload == null:
		return NOT_THERE
	var from := payload.kind
	if area == AREA_WORN:
		if from == SlotPayload.KIND_EQUIP:
			return move_worn(payload.index, index, target)
		return equip(from, payload.index, index, target)
	if from == SlotPayload.KIND_EQUIP:
		return take_off(payload.index, area, index, target)
	return move(from, payload.index, area, index, target)


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_title = MenuScreen.make_label("GEAR", &"TitleLabel")
	add_child(_title)
	_worn_label = MenuScreen.make_label("WORN", &"SectionHeader")
	_worn_label.uppercase = true
	add_child(_worn_label)
	_bag_label = MenuScreen.make_label("BAG 0/25", &"MicroBoldLabel")
	add_child(_bag_label)
	_gold_label = MenuScreen.make_label("Treasury 0", &"GoldLabel")
	add_child(_gold_label)
	_stash_label = MenuScreen.make_label("STASH 0/50 · SHARED", &"MicroBoldLabel")
	add_child(_stash_label)
	_bag_sort = PixelButton.new("Sort", &"ActionButton")
	_bag_sort.confirmed.connect(func() -> void: sort_area(AREA_BAG))
	add_child(_bag_sort)
	_stash_sort = PixelButton.new("Sort", &"ActionButton")
	_stash_sort.confirmed.connect(func() -> void: sort_area(AREA_STASH))
	add_child(_stash_sort)
	for column in 2:
		var slots: Array[int] = BagTab.LEFT_COLUMN if column == 0 else BagTab.RIGHT_COLUMN
		for slot: int in slots:
			var view := SlotView.new(&"EquipSlot")
			view.size = Vector2(36, 36)
			view.slot_index = slot
			view.drag_kind = SlotPayload.KIND_EQUIP
			view.accepts_drops = true
			view.caption = ItemText.slot_caption(slot)
			view.drop_filter = func(payload: SlotPayload, _target: SlotView) -> String:
				return drop_reason(payload, AREA_WORN, slot)
			view.tooltip_provider = _worn_tooltip.bind(slot)
			view.hovered.connect(_on_hovered.bind(AREA_WORN, slot))
			view.clicked.connect(func(_shift: bool) -> void: _click(AREA_WORN, slot))
			view.double_clicked.connect(func() -> void: default_action(AREA_WORN, slot, view))
			view.context_requested.connect(func(at: Vector2) -> void: _menu(at, entries(AREA_WORN, slot), view))
			view.dropped.connect(func(payload: SlotPayload) -> void: perform_drop(payload, AREA_WORN, slot, view))
			view.drop_refused.connect(_on_refused)
			view.drag_started.connect(_on_drag_started)
			view.drag_ended.connect(_on_drag_ended)
			add_child(view)
			_paperdoll[slot] = view
	_doll = DollView.new()
	_doll.pixel_scale = 3
	add_child(_doll)
	_bag_grid = _make_grid(AREA_BAG, 5)
	_bag_grid.show_letters = true
	add_child(_bag_grid)
	_stash_scroll = PixelScroll.new()
	_stash_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_stash_scroll)
	_stash_grid = _make_grid(AREA_STASH, STASH_COLUMNS_MAX)
	_stash_scroll.add_child(_stash_grid)
	_caption_title = _rich()
	_caption_summary = MenuScreen.make_label("", &"MutedLabel")
	_caption_summary.clip_text = true
	_caption_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_caption_summary)
	for i: int in STAT_COUNT:
		var icon := TextureRect.new()
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)
		_stat_icons.append(icon)
		_stat_rows.append(_rich())
	_hints = MenuScreen.make_label(HINTS, &"MicroLabel")
	_hints.clip_text = true
	_hints.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_hints)
	_back = PixelButton.new("Back", &"ActionButton", "Esc")
	_back.confirmed.connect(go_back)
	add_child(_back)
	# The screen keeps the keyboard (its own cursor); its buttons are mouse targets with their keys.
	for button: PixelButton in [_bag_sort, _stash_sort, _back]:
		button.focus_mode = Control.FOCUS_NONE


func _make_grid(area: StringName, columns: int) -> ItemGrid:
	var grid := ItemGrid.new()
	grid.columns = columns
	grid.drag_kind = area
	if DB.config != null and DB.config.rarity != null:
		grid.rarity_colors = DB.config.rarity.color_for
	grid.set_slot_count(25 if area == AREA_BAG else 50)
	grid.drop_filter = func(payload: SlotPayload, index: int) -> String: return drop_reason(payload, area, index)
	grid.tooltip_provider = _grid_tooltip.bind(area)
	grid.slot_hovered.connect(func(index: int, inside: bool) -> void: _on_hovered(inside, area, index))
	grid.slot_clicked.connect(func(index: int, _shift: bool) -> void: _click(area, index))
	grid.slot_double_clicked.connect(func(index: int) -> void: default_action(area, index, grid.slot(index)))
	grid.slot_context_requested.connect(func(index: int, at: Vector2) -> void:
		_menu(at, entries(area, index), grid.slot(index)))
	grid.slot_dropped.connect(func(index: int, payload: SlotPayload) -> void:
		perform_drop(payload, area, index, grid.slot(index)))
	grid.slot_drop_refused.connect(func(_index: int, payload: SlotPayload, reason: String) -> void:
		_on_refused(payload, reason))
	grid.slot_drag_started.connect(func(_index: int, payload: SlotPayload) -> void: _on_drag_started(payload))
	grid.slot_drag_ended.connect(func(_index: int, payload: SlotPayload, ok: bool) -> void:
		_on_drag_ended(payload, ok))
	return grid


func _rich() -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.scroll_active = false
	label.fit_content = false
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_contents = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.focus_mode = Control.FOCUS_NONE
	add_child(label)
	return label


# --- Refreshing ----------------------------------------------------------------------------------------------------


func _refresh_slot(slot: int) -> void:
	var view: SlotView = _paperdoll[slot]
	var gear := _hero.equipment if _hero != null else null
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
	view.rarity_color = ItemText.rarity_color(def, DB.config)


func _clamp_cursor() -> void:
	var columns := _area_columns(_area)
	var rows := _area_rows(_area)
	_cell = Vector2i(clampi(_cell.x, 0, columns - 1), clampi(_cell.y, 0, maxi(0, rows - 1)))


func _apply_cursor(show_tip: bool) -> void:
	var focused := has_focus() and is_visible_in_tree()
	var index := cursor_index()
	_bag_grid.set_cursor(index if focused and _area == AREA_BAG else -1, show_tip and focused and _area == AREA_BAG)
	_stash_grid.set_cursor(index if focused and _area == AREA_STASH else -1,
			show_tip and focused and _area == AREA_STASH)
	for slot: int in _paperdoll:
		var view: SlotView = _paperdoll[slot]
		var chosen := focused and _area == AREA_WORN and slot == index
		if view.selected and not chosen:
			Overlay.hide_tooltip(view)
		view.selected = chosen
		if chosen and show_tip:
			view.show_tooltip(true)
	if focused and _area == AREA_STASH and _stash_grid.slot(index) != null:
		keep_in_view(_stash_scroll, _stash_grid.slot(index))


# What the caption, the try-on and the strip follow: the hovered slot, else the cursor's.
func _focus_target() -> Dictionary:
	if _hover_area != &"":
		return {"area": _hover_area, "index": _hover_index}
	if has_focus():
		return {"area": _area, "index": cursor_index()}
	return {}


func _update_feedback() -> void:
	if _hero == null:
		return
	_update_caption()
	var preview := _preview_target()
	var def: ItemDef = preview.get("def")
	var slot: int = preview.get("slot", -1)
	var dragging := _drag != null
	var legal: Array[int] = _hero.equipment.legal_slots(def) if def != null else ([] as Array[int])
	if dragging and _drag.kind == SlotPayload.KIND_EQUIP:
		legal = _hero.equipment.legal_slots(_drag.def as ItemDef)
	for equip_at: int in _paperdoll:
		var view: SlotView = _paperdoll[equip_at]
		view.drop_state = SlotView.DropState.VALID if def != null and not dragging and legal.has(equip_at) \
				else SlotView.DropState.NONE
		view.modulate.a = BagTab.DIM_ALPHA if dragging and not legal.has(equip_at) and _drag.source != view \
				and (def != null or _drag.kind == SlotPayload.KIND_EQUIP) else 1.0
	if def != null and def.doll_texture != null:
		_doll.set_try_on(def.doll_texture, slot if slot >= 0 else _hero.equipment.target_slot(def, -1),
				BagTab.TRY_ON_ALPHA)
	else:
		_doll.clear_try_on()
	var stat_entries := GearPreviewText.entries(_hero, DB.config, def, slot)
	for i: int in _stat_rows.size():
		var entry: Dictionary = stat_entries[i] if i < stat_entries.size() else {}
		_stat_rows[i].text = "%s %s" % [entry.get("label", ""), entry.get("value", "")] if not entry.is_empty() else ""
		_stat_icons[i].texture = StatIcons.texture(str(entry.get("icon", "")))


# The equippable whose try-on and preview show: the dragged one (on the hovered paperdoll slot when it takes it), else
# the hovered or the cursor's gear in the bag or the stash.
func _preview_target() -> Dictionary:
	if _drag != null:
		var dragged := _drag.def as ItemDef
		if _drag.kind == SlotPayload.KIND_EQUIP or dragged == null or dragged.equippable() == null:
			return {}
		var slot := -1
		if _hover_area == AREA_WORN and _hero.equipment.can_equip(dragged, _hover_index).is_empty():
			slot = _hover_index
		return {"def": dragged, "slot": slot}
	var target := _focus_target()
	var area: StringName = target.get("area", &"")
	if area != AREA_BAG and area != AREA_STASH:
		return {}
	var stack := _inventory(area).stack_at(int(target["index"]))
	if stack == null or stack.def == null or stack.def.equippable() == null:
		return {}
	return {"def": stack.def, "slot": -1}


func _update_caption() -> void:
	var target := _focus_target()
	var area: StringName = target.get("area", &"")
	var index: int = target.get("index", -1)
	match area:
		AREA_BAG, AREA_STASH:
			var stack := _inventory(area).stack_at(index)
			var where := "Bag" if area == AREA_BAG else "Stash"
			if stack == null:
				_caption("%s · empty slot" % where, "Drag an item here to move it.")
				return
			var title := _colored(ItemText.item_name(stack.def), ItemText.rarity_color(stack.def, DB.config))
			if stack.count > 1:
				title += _colored(" " + UiFormat.times(stack.count), UiPalette.TEXT_MUTED)
			_caption_title.text = UiFormat.escape_bbcode(where + ": ") + title
			var refusal := HeroGearOps.need(_profile, stack.def, DB.config) if stack.def.equippable() != null else ""
			_caption_summary.text = refusal if not refusal.is_empty() else ItemText.summary(stack.def, null)
			_caption_summary.theme_type_variation = &"DangerLabel" if not refusal.is_empty() else &"MutedLabel"
		AREA_WORN:
			var def := _hero.equipment.item_in(_hero.equipment.holder_slot(index))
			if def == null:
				_caption("%s: empty" % ItemText.slot_name(index), ItemText.slot_hint(index))
				return
			_caption_title.text = UiFormat.escape_bbcode(ItemText.slot_name(index) + ": ") \
					+ _colored(ItemText.item_name(def), ItemText.rarity_color(def, DB.config))
			_caption_summary.text = ItemText.summary(def, null)
			_caption_summary.theme_type_variation = &"MutedLabel"
		_:
			_caption("%s · %s" % [_profile.name, MenuText.level_line(_profile, DB.config)], IDLE_HINT)


func _caption(title: String, summary: String) -> void:
	_caption_title.text = UiFormat.escape_bbcode(title)
	_caption_summary.text = summary
	_caption_summary.theme_type_variation = &"MutedLabel"


# --- Gestures ------------------------------------------------------------------------------------------------------


func _key(event: InputEventKey) -> bool:
	if not event.pressed or Overlay.has_modal() or _profile == null:
		return false
	if not event.echo and event.keycode == KEY_TAB and not event.ctrl_pressed and not event.alt_pressed:
		var order: Array[StringName] = [AREA_WORN, AREA_BAG, AREA_STASH]
		var next := order[posmod(order.find(_area) + (-1 if event.shift_pressed else 1), order.size())]
		set_cursor(next, Vector2i(0, _cell.y))
		return true
	if not event.echo and event.is_action_pressed(&"list_sort", false, true):
		sort_area(_area)
		return true
	var action := DungeonWindow.action_of(event)
	var direction := DungeonWindow.direction_of(action)
	if direction != Vector2i.ZERO:
		_step(direction)
		return true
	match action:
		&"confirm":
			default_action(_area, cursor_index(), cursor_control())
			return true
		&"item_menu":
			var control := cursor_control()
			var at := Vector2.ZERO
			if control != null and control.is_inside_tree():
				at = (control.get_global_transform_with_canvas() * Vector2(control.size.x, 0.0)).round()
			var list := entries(_area, cursor_index())
			if not list.is_empty():
				Overlay.context_menu(at, list, control, true)
			return true
	return false


# Moves the cursor one cell; the left and right edges of an area lead into the next area (the paperdoll, the bag, the
# stash, left to right), keeping the row where it can.
func _step(direction: Vector2i) -> void:
	var cell := _cell + direction
	var area := _area
	if cell.x < 0 and _area != AREA_WORN:
		area = AREA_WORN if _area == AREA_BAG else AREA_BAG
		cell.x = _area_columns(area) - 1
	elif cell.x >= _area_columns(_area) and _area != AREA_STASH:
		area = AREA_BAG if _area == AREA_WORN else AREA_STASH
		cell.x = 0
	cell.y = clampi(cell.y, 0, maxi(0, _area_rows(area) - 1))
	set_cursor(area, cell)


func _area_columns(area: StringName) -> int:
	match area:
		AREA_WORN:
			return 2
		AREA_BAG:
			return 5
	return _stash_columns


func _area_rows(area: StringName) -> int:
	if area == AREA_STASH and _stash != null:
		return ceili(float(_stash.capacity) / _stash_columns)
	return ROWS


func _click(area: StringName, index: int) -> void:
	if not has_focus():
		grab_focus()
	match area:
		AREA_WORN:
			set_cursor(AREA_WORN, _worn_cell(index))
		AREA_BAG:
			set_cursor(AREA_BAG, Vector2i(index % 5, floori(index / 5.0)))
		_:
			set_cursor(AREA_STASH, Vector2i(index % _stash_columns, floori(float(index) / _stash_columns)))


func _worn_cell(slot: int) -> Vector2i:
	if BagTab.LEFT_COLUMN.has(slot):
		return Vector2i(0, BagTab.LEFT_COLUMN.find(slot))
	return Vector2i(1, BagTab.RIGHT_COLUMN.find(slot))


func _grid_tooltip(index: int, area: StringName) -> TooltipContent:
	var stack := _inventory(area).stack_at(index) if _inventory(area) != null else null
	if stack == null or stack.def == null:
		return null
	var context := ItemTooltips.CONTEXT_BAG if area == AREA_BAG else ItemTooltips.CONTEXT_STASH
	var tip := ItemTooltips.build(stack.def, null, stack.count, context, 0, "", _wearer(), _hero)
	tip.placement = TooltipContent.Placement.MENU
	var gear := stack.def.equippable() != null
	var parts := PackedStringArray()
	var enter := DungeonWindow.key_text(&"confirm", "ENTER")
	if gear and HeroGearOps.need(_profile, stack.def, DB.config).is_empty():
		parts.append("DOUBLE-CLICK/%s: EQUIP (FREE)" % enter)
	elif not gear:
		parts.append("DOUBLE-CLICK/%s: %s (FREE)" % [enter, "TO THE STASH" if area == AREA_BAG else "TAKE"])
	parts.append("RIGHT-CLICK: MORE")
	parts.append("DRAG: MOVE")
	if tip.compare != null:
		parts.append("SHIFT: COMPARE")
	tip.with_footer(ItemTooltips.footer_lines(parts))
	return tip


func _worn_tooltip(slot: int) -> TooltipContent:
	if _hero == null:
		return null
	var def := _hero.equipment.item_in(_hero.equipment.holder_slot(slot))
	var tip: TooltipContent
	if def == null:
		tip = TooltipContent.new().titled("%s: empty" % ItemText.slot_name(slot))
		tip.section().row(ItemText.slot_hint(slot), UiPalette.TEXT_MUTED)
	else:
		tip = ItemTooltips.build(def, null, 1, ItemTooltips.CONTEXT_EQUIPPED, 0, "", _wearer(), _hero)
		tip.with_footer(ItemTooltips.footer_lines(PackedStringArray(["DOUBLE-CLICK/%s: TAKE OFF (FREE)"
				% DungeonWindow.key_text(&"confirm", "ENTER"), "RIGHT-CLICK: MORE", "DRAG: MOVE"])))
	tip.placement = TooltipContent.Placement.MENU
	return tip


# Who an item's requirement lines measure: the hero (its level and base attributes between runs).
func _wearer() -> Dictionary:
	if _profile == null:
		return {}
	return {"attributes": Requirements.hero_attributes(_profile, DB.config), "level": maxi(1, _profile.level),
		"name": ""}


func _on_hovered(inside: bool, area: StringName, index: int) -> void:
	if inside:
		set_hover(area, index)
	elif _hover_area == area and _hover_index == index:
		set_hover(&"", -1)


func _on_refused(_payload: SlotPayload, reason: String) -> void:
	if not reason.is_empty():
		Overlay.toast(reason, MenuText.TONE_WARNING)
		Audio.play(&"ui_error")


func _on_drag_started(payload: SlotPayload) -> void:
	_drag = payload
	_update_feedback()


func _on_drag_ended(_payload: SlotPayload, _successful: bool) -> void:
	_drag = null
	_update_feedback()


func _menu(at: Vector2, list: Array[Dictionary], owner_control: Control) -> void:
	if not list.is_empty():
		Overlay.context_menu(at, list, owner_control)


func _entry(text: String, is_default: bool, callback: Callable) -> Dictionary:
	return {"text": text, "hint": ItemCommands.HINT_FREE, "disabled": false, "default": is_default,
		"callback": callback}


# Shows a command's outcome: a refusal is toasted and [param from] shakes; a success plays [param cue] (the save's
# profiles_changed already rebuilt the screen).
func _report(outcome: Dictionary, from: Control, cue: StringName) -> String:
	var reason := str(outcome.get("reason", ""))
	if not reason.is_empty():
		Overlay.toast(reason, MenuText.TONE_WARNING)
		Audio.play(&"ui_error")
		var slot := from as SlotView
		if slot != null and is_instance_valid(slot):
			slot.shake()
		return reason
	Audio.play(cue)
	return ""


func _on_profiles_changed() -> void:
	if is_visible_in_tree():
		refresh()


func _inventory(area: StringName) -> Inventory:
	if area == AREA_BAG:
		return _bag
	if area == AREA_STASH:
		return _stash
	return null


static func _other(area: StringName) -> StringName:
	return AREA_STASH if area == AREA_BAG else AREA_BAG


func _dispose() -> void:
	if _hero != null:
		_doll.clear_try_on()
		_hero.dispose()
		_hero = null
	for inventory: Inventory in [_bag, _stash]:
		if inventory != null:
			inventory.dispose()
	_bag = null
	_stash = null


func _colored(text: String, color: Color) -> String:
	return "[color=%s]%s[/color]" % [UiPalette.hex(color), UiFormat.escape_bbcode(text)]
