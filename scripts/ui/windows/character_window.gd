class_name CharacterWindow
extends DungeonWindow
## The Character window (GDD §15.4; UI_DESIGN 4.8-4.12; DECISIONS U7): one RIGHT-docked window whose tab bar is its
## title bar, with the BAG (the worn slots and the 30-slot bag), STATS (attributes, Auto-assign and the derived stats)
## and SKILLS (the kit, locked abilities last) tabs, 396 × 412; a trader's opening act adds the TRADE tab ("TRADE ·
## MARTA") and the window grows to 490 × 412 to the left (GDD §15.4 "Trader panel = the TRADE tab"). Scene:
## scenes/ui/windows/character_window.tscn (the tabs are %BagTab, %StatsTab, %SkillsTab and %TradeTab; GameWindow moves
## them into its content with reparent(), which keeps their unique names, so %Name lookups work after _ready).
##
## The tab texts are "BAG · I", "STATS · C" ("STATS · C (2)" while points are unspent and Auto-assign is off), "SKILLS
## · S" and "TRADE · MARTA" (micro capitals, C1's request); each tab gives its own key and mouse footers. Ctrl+Tab and
## Ctrl+Shift+Tab switch tabs while the window has the keyboard; the other borrowed keys go to the shown tab. An
## information panel (review change 3): it opens and closes by offset and fade, never by scale.

## Proposed: The shown tab changed (WindowManager.TAB_*).
signal tab_changed(tab: StringName)

## The tabs in tab-bar order (the TRADE tab joins at the end while a trade session is open).
const TAB_ORDER: Array[StringName] = [&"bag", &"stats", &"skills"]
## BE phase C4: the Trade tab's id.
const TAB_TRADE := &"trade"
## The window on the Bag, Stats and Skills tabs (UI_DESIGN 3.8).
const NORMAL_SIZE := Vector2(396, 412)
## BE phase C4 (GDD §15.4): the window with the TRADE tab (content 470 × 372), grown to the left.
const TRADE_SIZE := Vector2(490, 412)

var _current: StringName = &"bag"
var _syncing: bool = false
var _trading: bool = false


func _ready() -> void:
	super()
	dock = GameWindow.Dock.RIGHT
	UiMotion.lock_scale(self)
	_rebuild_tabs()
	tabs.tab_changed.connect(_on_tab_bar_changed)
	for tab: CharacterTab in _tab_controls():
		tab.window = self
	var trade := trade_tab()
	if trade != null:
		trade.window = self
		trade.visible = false
	_show(&"bag", false)


## Proposed: Shows [param tab].
func show_tab(tab: StringName) -> void:
	if not tab_order().has(tab):
		return
	_show(tab, true)


## Proposed: The shown tab.
func current_tab() -> StringName:
	return _current


## BE phase C4: the tabs shown, in tab-bar order (TRADE last while trading).
func tab_order() -> Array[StringName]:
	var out := TAB_ORDER.duplicate()
	if _trading:
		out.append(TAB_TRADE)
	return out


## Proposed: The Bag tab.
func bag_tab() -> BagTab:
	return get_node_or_null("%BagTab") as BagTab


## Proposed: The Stats tab.
func stats_tab() -> StatsTab:
	return get_node_or_null("%StatsTab") as StatsTab


## Proposed: The Skills tab.
func skills_tab() -> SkillsTab:
	return get_node_or_null("%SkillsTab") as SkillsTab


## BE phase C4: the Trade tab.
func trade_tab() -> TradeTab:
	return get_node_or_null("%TradeTab") as TradeTab


## BE phase C4: whether the TRADE tab is in the window.
func is_trading() -> bool:
	return _trading


## BE phase C4: adds the TRADE tab (a trade session opened) and shows it; [param focus_tab] false only adds it.
func begin_trade(focus_tab: bool = true) -> void:
	if not _trading:
		_trading = true
		_rebuild_tabs()
	if focus_tab:
		_show(TAB_TRADE, true)


## BE phase C4: removes the TRADE tab (the session ended: the hero walked away). The window falls back to the Bag tab
## when it showed the Trade tab.
func end_trade() -> void:
	if not _trading:
		return
	var was_shown := _current == TAB_TRADE
	_trading = false
	var trade := trade_tab()
	if trade != null:
		trade.on_hidden()
		trade.visible = false
	_rebuild_tabs()
	if was_shown:
		_show(&"bag", true)
	else:
		_show(_current, false)


func bind(context: WorldContext) -> void:
	super(context)
	for tab: CharacterTab in _tab_controls():
		tab.bind(context)
	var trade := trade_tab()
	if trade != null:
		trade.bind(context)
	_refresh_titles()


## Addition (milestone 21 step 2; UI_DESIGN 33.3): the window's stage 2: the shown tab's sections.
func opening_sections() -> Array:
	var out: Array = []
	var shown := _tab_control(_current)
	if shown != null:
		out.append_array(shown.opening_sections())
	return out


func refresh() -> void:
	_refresh_titles()
	var tab := _tab_control(_current)
	if tab != null:
		tab.refresh()


func handle_input(event: InputEvent) -> bool:
	var action := DungeonWindow.action_of(event, false)
	if action == &"next_tab" or action == &"prev_tab":
		cycle_tab(action == &"prev_tab")
		return true
	var tab := _tab_control(_current)
	if tab != null and tab.handle_input(event):
		return true
	return false


## Addition: Ctrl+Tab / Ctrl+Shift+Tab: the next or previous tab, wrapping.
func cycle_tab(backwards: bool = false) -> void:
	var order := tab_order()
	var index := order.find(_current)
	index = posmod(index + (-1 if backwards else 1), order.size())
	if order[index] != _current:
		Audio.play(&"ui_tab")
	_show(order[index], true)


func save_state() -> Dictionary:
	var tab := _tab_control(_current)
	return {"tab": _current, "tab_state": tab.save_state() if tab != null else {}}


func restore_state(state: Dictionary) -> void:
	var tab_name: StringName = state.get("tab", _current)
	if tab_name != _current:
		show_tab(tab_name)
	var tab := _tab_control(_current)
	if tab != null:
		tab.restore_state(state.get("tab_state", {}))


func set_keyboard_focused(focused: bool) -> void:
	super(focused)
	for tab: CharacterTab in _all_tabs():
		if tab.visible:
			tab.on_focus_changed()


# --- Internals -----------------------------------------------------------------------------------------------------


func _rebuild_tabs() -> void:
	if tabs == null:
		return
	_syncing = true
	tabs.clear_tabs()
	for tab: StringName in tab_order():
		tabs.add_tab(String(tab).to_upper())
	tabs.current_tab = maxi(0, tab_order().find(_current))
	_syncing = false
	_refresh_titles()


func _show(tab: StringName, emit: bool) -> void:
	var previous := _current
	if not tab_order().has(tab):
		tab = &"bag"
	_current = tab
	for control: CharacterTab in _all_tabs():
		var shown := control == _tab_control(tab)
		if control.visible and not shown:
			control.on_hidden()
		control.visible = shown
	window_size = TRADE_SIZE if _trading else NORMAL_SIZE
	for control: CharacterTab in _all_tabs():
		control.position = Vector2.ZERO
		control.size = content_size()
	_syncing = true
	tabs.current_tab = tab_order().find(tab)
	_syncing = false
	var shown_tab := _tab_control(tab)
	if shown_tab != null:
		var pair := shown_tab.footers()
		set_footer(pair[0], pair[1])
		if ctx != null:
			shown_tab.refresh()
	_refresh_titles()
	# Milestone 20 step 6 (UI_DESIGN 32.6 "Tabs"): a tab switch slides the new page 6 px in from the tab's side.
	# Milestone 21 step 2 (UI_DESIGN 33.3): its sections replay stage 2 from that side (the window's quicker cap).
	var order := tab_order()
	if shown_tab != null and previous != tab and is_visible_in_tree() and order.has(previous):
		UiMotion.stage_page(self, shown_tab.opening_sections(), signi(order.find(tab) - order.find(previous)),
				UiOpening.CAP_WINDOW)
	if emit and previous != tab:
		tab_changed.emit(tab)


func _on_tab_bar_changed(index: int) -> void:
	var order := tab_order()
	if _syncing or index < 0 or index >= order.size():
		return
	var tab: StringName = order[index]
	if tab != _current:
		Audio.play(&"ui_tab")
	_show(tab, true)


## Addition: the tab titles and the shown tab's footers name the live keys (toggle_bag, toggle_character,
## toggle_skills and the borrowed keys; 6.10), re-read after a rebind.
func refresh_key_texts() -> void:
	_refresh_titles()
	var shown_tab := _tab_control(_current)
	if shown_tab != null:
		var pair := shown_tab.footers()
		set_footer(pair[0], pair[1])
	# The tabs' own key texts (the Skills tab's hotbar key caps) are read on refresh.
	if ctx != null:
		for tab: CharacterTab in _tab_controls():
			tab.refresh()


## BE phase C4: the tab bar's titles as shown ("BAG · I", "STATS · C (2)", ...), in order (tests, captures).
func tab_titles() -> PackedStringArray:
	var out := PackedStringArray()
	if tabs == null:
		return out
	for i in tabs.tab_count:
		out.append(tabs.get_tab_title(i))
	return out


# "BAG · I", "STATS · C" ("STATS · C (2)" with points to spend by hand), "SKILLS · S", "TRADE · MARTA", with the live
# keys of the window keys.
func _refresh_titles() -> void:
	var order := tab_order()
	if tabs == null or tabs.tab_count < order.size():
		return
	var points := 0
	if ctx != null and ctx.run != null and ctx.run.points != null:
		points = ctx.run.points.available()
	var hunt_run := HuntInfo.session_of(ctx.run if ctx != null else null)
	if hunt_run != null and hunt_run.hero_state != null and hunt_run.hero_state.auto_allocate:
		points = 0
	tabs.set_tab_title(order.find(&"bag"), "BAG · %s" % DungeonWindow.key_text(&"toggle_bag", "I"))
	var stats := "STATS · %s" % DungeonWindow.key_text(&"toggle_character", "C")
	tabs.set_tab_title(order.find(&"stats"), "%s (%d)" % [stats, points] if points > 0 else stats)
	tabs.set_tab_title(order.find(&"skills"), "SKILLS · %s" % DungeonWindow.key_text(&"toggle_skills", "S"))
	if _trading:
		var trade := trade_tab()
		var trader := trade.trader_name() if trade != null else ""
		tabs.set_tab_title(order.find(TAB_TRADE), ("TRADE · %s" % trader).to_upper() if not trader.is_empty() \
				else "TRADE")


func _tab_control(tab: StringName) -> CharacterTab:
	match tab:
		&"bag":
			return bag_tab()
		&"stats":
			return stats_tab()
		&"skills":
			return skills_tab()
		TAB_TRADE:
			return trade_tab() if _trading else null
	return null


# The Bag, Stats and Skills tabs.
func _tab_controls() -> Array[CharacterTab]:
	var out: Array[CharacterTab] = []
	for tab: StringName in TAB_ORDER:
		var control := _tab_control(tab)
		if control != null:
			out.append(control)
	return out


# Every tab control, the Trade tab included.
func _all_tabs() -> Array[CharacterTab]:
	var out := _tab_controls()
	var trade := trade_tab()
	if trade != null:
		out.append(trade)
	return out
