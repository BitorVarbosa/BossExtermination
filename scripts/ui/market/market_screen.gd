class_name MarketScreen
extends MenuScreen
## The Market (UI_DESIGN 14.3-14.6; DECISIONS MK4-MK10, MK12, MK13): the selected character's day at the Market, the
## same stock for every player, between runs only. The Buy tab holds the fixed supplies, the day's goods and the
## details of the selection; the Sell tab lists every stack of the bag and the shared stash with what the Market pays,
## the sale being put together and the Sold today list to buy back from. Every command goes through SaveManager, which
## writes at once; a refusal is a toast and changes nothing. Scene: scenes/ui/market/market_screen.tscn.
##
## Addition (UI_DESIGN 19.3): a third tab, Smith (SmithTab), upgrades and salvages the hero's gear.
##
## Keys: Tab / Shift+Tab or Ctrl+Tab / Ctrl+Shift+Tab cycle Buy, Sell and Smith; on Buy the arrows move inside a shelf and
## between the supplies and the goods, Left/Right and +/- set a supply's amount, Enter buys; on Sell Up/Down move,
## Space marks, +/- or Left/Right set how many, Enter sells, B buys back, F cycles the filter; Esc goes back to where
## the Market opened. The date is the menu's clock (the S6 date), held at the profile's last market date (MK4).

## Tab index: buying.
const TAB_BUY := 0
## Tab index: selling.
const TAB_SELL := 1
## Addition (UI_DESIGN 19.3): the smith.
const TAB_SMITH := 2
## The Buy tab's shelves.
const SHELF_SUPPLIES := 0
const SHELF_GOODS := 1
## Addition (step 2): the Reserved shelf.
const SHELF_RESERVED := 2
## The Sell list's filters.
const FILTER_ALL := 0
const FILTER_BAG := 1
const FILTER_STASH := 2
## The screen's and the main menu button's icon (UI_DESIGN 14.2, 14.3).
const ICON_PATH := "res://assets/dcss/dungeon/shops/shop_general.png"
## Where a DCSS shop sign is drawn in its 32×32 tile (the bottom-left 16×16: the sign hangs in a shop tile's corner).
const SHOP_SIGN_REGION := Rect2(0, 16, 16, 16)
## Addition (DECISIONS UL13 as amended): the transparent rows above and below a tab's icon.
const TAB_ICON_PAD := 3
const HINTS: Array[String] = [
	"ARROWS MOVE · ENTER BUY · +/- AMOUNT · TAB SELL",
	"UP/DOWN MOVE · SPACE MARK · +/- AMOUNT · ENTER SELL · B BUY BACK · TAB SMITH",
	"UP/DOWN CHOOSE · ENTER UPGRADE · X SALVAGE · F FILTER · TAB BUY",
]
## The Buy tab's hints once reservations exist (step 2, UI_DESIGN 14.4).
const HINTS_DAY := "ARROWS MOVE · ENTER BUY · R RESERVE · N RENEW · DEL CANCEL · TAB SELL"
## The reservation icon (UI_DESIGN 14.4: the reserved slot left behind, the locked prices).
const KEY_ICON_PATH := "res://assets/dcss/item/misc/key.png"
const RESERVED_ROW := 35
const SELL_SUBTITLE := "The Market buys from your bag and the shared stash, at 40% of today's price."
## Layout (UI_DESIGN 14.4, 14.6).
const SUPPLY_ROW := 36
const SELL_ROW := 32
const SOLD_ROW := 34
const TILE_GAP := 6
const GOODS_WIDTH := 320

var _icon: TextureRect
var _title: Label
var _subtitle: Label
var _treasury: Label
var _note: Label
# DECISIONS UL4: the gold coin before the treasury, the scrap cog before the Smith tab's note.
var _treasury_coin: TextureRect
var _note_cog: TextureRect
var _tabs: TabBar
var _hints: Label
var _back: PixelButton
# Buy.
var _buy: Control
var _supplies: Panel
var _supplies_head: Control
var _supply_box: VBoxContainer
var _supply_rows: Array[GuildRow] = []
var _supplies_foot: Label
var _odds: Panel
var _odds_bar: _OddsBar
var _odds_lines: VBoxContainer
var _explainer: Label
var _goods: Panel
var _goods_head: Control
var _goods_title: Label
var _goods_note: Label
var _goods_scroll: PixelScroll
var _goods_grid: GridContainer
var _tiles: Array[GoodsTile] = []
var _details: Panel
var _details_scroll: PixelScroll
var _details_box: VBoxContainer
var _buy_button: PixelButton
var _second_button: PixelButton
# The day (step 2).
var _news_row: HBoxContainer
var _reserved: Panel
var _reserved_head: Control
var _reserved_title: Label
var _reserved_scroll: PixelScroll
var _reserved_box: VBoxContainer
var _reserved_rows: Array[GuildRow] = []
# Sell.
var _sell: Control
var _smith: SmithTab
var _list: Panel
var _filters: Array[PixelButton] = []
var _sort_note: Label
var _list_head: Control
var _list_scroll: PixelScroll
var _list_box: VBoxContainer
var _sell_rows: Array[GuildRow] = []
var _footnote: Label
var _empty: Label
var _sale: Panel
var _sale_scroll: PixelScroll
var _sale_box: VBoxContainer
var _sale_note: Label
var _sell_button: PixelButton

var _from: StringName = &"home"
var _from_data: Dictionary = {}
var _tab: int = TAB_BUY
var _shelf: int = SHELF_GOODS
var _supply_index: int = 0
var _good_slot: int = 0
var _reserved_index: int = 0
var _amount: int = 1
var _row: int = 0
var _marks: Dictionary = {}
var _filter: int = FILTER_ALL
var _sold_index: int = -1
var _stock: MarketStock
var _rows: Array[Dictionary] = []
var _all_rows: Array[Dictionary] = []
var _timer: Timer
var _list_width: int = 552
var _sale_width: int = 296
# fix/menu-open-stall: the tabs whose pages the last refresh left to build when they show (TAB_* -> true), and what
# the news chips were built for ([stock, selling]).
var _stale: Dictionary = {}
var _news_key: Array = []
# fix/menu-open-stall: what the odds lines were built for ([weights, width]).
var _odds_key: Array = []


func _init() -> void:
	super()
	_build()


func _ready() -> void:
	SaveManager.profiles_changed.connect(_on_profiles_changed)
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_tick)
	add_child(_timer)


## Opens on Buy; [param data]'s "from" (a MainMenu.SCREEN_*) is where Esc returns, with its "from_data".
func on_shown(data: Dictionary) -> void:
	_from = StringName(str(data.get("from", MainMenu.SCREEN_HOME)))
	_from_data = data.get("from_data", {}) as Dictionary
	_tab = int(data.get("tab", TAB_BUY))
	# fix/menu-open-stall: the marks, the Sell row, the Sold today line and the supply's amount start over on every show;
	# when they were already at their start, the rows built last time still show them.
	var reset := not _marks.is_empty() or _row != 0 or _sold_index != -1 or _amount != 1
	_marks.clear()
	_row = 0
	_sold_index = -1
	_amount = 1
	var profile := _profile()
	if profile != null:
		SaveManager.market_settle(profile.name, today_key())
	# Shown again with nothing it reads changed (the settling above moves the save's revision when it writes, so the
	# profile read before it is still the stored one), the pages stay as built; only the view (the tab, the note and its
	# countdown) follows, and a page the last refresh left to build is built as it shows. Else the screen refreshes. The
	# layout is MenuScreen's (super).
	if is_built() and not reset:
		_apply_view(profile)
		if not has_focus_inside():
			focus_default()
	else:
		refresh()
	if _timer != null:
		_timer.start()
	super(data)


func on_hidden() -> void:
	if _timer != null:
		_timer.stop()


func default_focus() -> Control:
	_ensure_page(_tab)
	if _tab == TAB_SMITH:
		var target := _smith.focus_target()
		return target if target != null else _back
	if _tab == TAB_SELL:
		if _row < _sell_rows.size():
			return _sell_rows[_row]
		return _back
	if _shelf == SHELF_SUPPLIES and _supply_index < _supply_rows.size():
		return _supply_rows[_supply_index]
	if _shelf == SHELF_RESERVED and _reserved_index < _reserved_rows.size():
		return _reserved_rows[_reserved_index]
	var tile: Control = _tile(_good_slot)
	return tile if tile != null else _back


## Esc goes back to where the Market opened.
func handle_cancel() -> bool:
	go_back()
	return true


## Proposed: back to the screen the Market opened from (UI_DESIGN 14.3).
func go_back() -> void:
	if main_menu != null:
		main_menu.show_screen(_from, _from_data)


# Tab switches tabs and the arrows move the selection here, before Godot's focus navigation takes them.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or not is_visible_in_tree() or Overlay.has_modal():
		return
	var handled := false
	var plain_tab := key.keycode == KEY_TAB and not key.ctrl_pressed and not key.alt_pressed
	if not key.echo and (plain_tab or key.is_action_pressed(&"next_tab", false, true)
			or key.is_action_pressed(&"prev_tab", false, true)):
		var back := key.shift_pressed or key.is_action_pressed(&"prev_tab", false, true)
		show_tab((_tab + (2 if back else 1)) % 3)
		Audio.play(&"ui_tab")
		handled = true
	elif key.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		handled = _arrow(key.keycode)
	if handled:
		get_viewport().set_input_as_handled()


func handle_key(event: InputEventKey) -> bool:
	if not event.pressed:
		return false
	var plus := event.keycode in [KEY_PLUS, KEY_EQUAL, KEY_KP_ADD]
	var minus := event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]
	if plus or minus:
		_step_amount(1 if plus else -1)
		return true
	if event.echo:
		return false
	if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		if _tab == TAB_BUY:
			buy_selected()
		elif _tab == TAB_SELL:
			sell_marked()
		else:
			upgrade_selected()
		return true
	if _tab == TAB_SMITH and MenuScreen.is_letter(event, KEY_X):
		salvage_selected()
		return true
	if _tab == TAB_SMITH and MenuScreen.is_letter(event, KEY_F):
		_smith.next_filter()
		return true
	if _tab == TAB_BUY and MenuScreen.is_letter(event, KEY_R):
		reserve_selected()
		return true
	if _tab == TAB_BUY and MenuScreen.is_letter(event, KEY_N):
		renew_selected()
		return true
	if _tab == TAB_BUY and (event.keycode == KEY_DELETE or event.is_action_pressed(&"slot_drop")):
		cancel_selected()
		return true
	if _tab == TAB_SELL and event.keycode == KEY_SPACE:
		toggle_mark(_row)
		return true
	if _tab == TAB_SELL and MenuScreen.is_letter(event, KEY_B):
		buy_back_selected()
		return true
	if _tab == TAB_SELL and MenuScreen.is_letter(event, KEY_F):
		set_filter((_filter + 1) % 3)
		return true
	return false


# --- Public API (UI_DESIGN 14; tests) ------------------------------------------------------------------------------


## Addition: the shop sign at [param path] cut to its drawn 16×16 (SHOP_SIGN_REGION), so the Market's title, its main
## menu button and the Smith tab show it centred instead of in the tile's corner.
## Addition (2026-11-14, DECISIONS UL13 as amended, the user's third list): [param icon] padded 3 px above and below, so
## a tab draws it between its frame's top and bottom borders, level with its text (the tab's content box starts on its
## frame: a bare 14-px icon touched the selected tab's top border). Null without an icon.
static func tab_icon(icon: Texture2D) -> Texture2D:
	if icon == null:
		return null
	var padded := AtlasTexture.new()
	padded.atlas = icon
	padded.region = Rect2(Vector2.ZERO, icon.get_size())
	padded.margin = Rect2(0, TAB_ICON_PAD, 0, TAB_ICON_PAD * 2)
	return padded


static func shop_sign(path: String) -> Texture2D:
	var sign_texture := AtlasTexture.new()
	sign_texture.atlas = load(path) as Texture2D
	sign_texture.region = SHOP_SIGN_REGION
	return sign_texture


## Proposed: rebuilds everything from the save (the profile's market day, its treasury, bag and stash). **Changed**
## (fix/menu-open-stall): the Buy page at once, and the Sell and Smith pages when they show (or are read:
## [method _ensure_page]); the note and the news once, by the view ([method _apply_view]); the key of what was built is
## recorded ([method MenuScreen.mark_built]).
func refresh() -> void:
	var profile := _profile()
	_stock = SaveManager.profile_market_stock(profile.name, today_key()) if profile != null else null
	_treasury.text = "Treasury %d" % (profile.gold if profile != null else 0)
	_refresh_supplies(profile)
	_refresh_goods(profile)
	_refresh_reserved(profile)
	_refresh_details(profile)
	_stale = {TAB_SELL: true, TAB_SMITH: true}
	_apply_view(profile)
	layout()
	layout.call_deferred()
	if not has_focus_inside():
		focus_default()
	mark_built()


## Proposed: shows the tab [param tab] (TAB_BUY, TAB_SELL, TAB_SMITH) and gives it the focus.
func show_tab(tab: int) -> void:
	var previous := _tab
	_tab = clampi(tab, TAB_BUY, TAB_SMITH)
	_apply_view()
	_refresh_details(_profile())
	_refresh_sale(_profile())
	layout()
	layout.call_deferred()
	# Milestone 20 step 6 (UI_DESIGN 32.6 "Tabs"): the new page slides 6 px in from the chosen tab's side.
	slide_tab_page(_tabs, signi(_tab - previous))
	var focus := default_focus()
	if focus != null and is_visible_in_tree():
		focus.grab_focus()


## Proposed: the shown tab.
func current_tab() -> int:
	return _tab


## The trusted date as yyyymmdd (the menu's clock).
func today_key() -> int:
	return DailySeed.from_dict(_date())


## The day's stock this screen shows (the profile's market date).
func stock() -> MarketStock:
	return _stock


## Proposed: selects the good in [param slot] on the goods shelf.
func select_good(slot: int) -> void:
	_shelf = SHELF_GOODS
	_good_slot = slot
	_after_select()


## Proposed: selects the supply row [param index] (the open rows first, then the closed ones), amount 1.
func select_supply(index: int) -> void:
	_shelf = SHELF_SUPPLIES
	_supply_index = clampi(index, 0, maxi(0, _supply_rows.size() - 1))
	_amount = 1
	_after_select()


## Proposed: sets the selected supply's amount, or the selected marked stack's count (1 to its limit).
func set_amount(n: int) -> void:
	if _tab == TAB_SELL:
		var row := _selected_row()
		if row.is_empty():
			return
		_marks[_mark_key(row)] = clampi(n, 1, int(row["count"]))
		_refresh_sell(_profile())
		return
	_amount = clampi(n, 1, maxi(1, _supply_left()))
	_after_select()


## Proposed: the amount of the selected supply.
func amount() -> int:
	return _amount


## Proposed: buys the selection (a good or the chosen amount of a supply). "" or the refusal (also toasted).
func buy_selected() -> String:
	var profile := _profile()
	if profile == null or _stock == null:
		return _refuse(SaveService.MARKET_CLOSED_REASON)
	var outcome: Dictionary
	var def: ItemDef = null
	var count := 1
	if _shelf == SHELF_SUPPLIES:
		var row := _supply()
		if row == null:
			return _refuse(MarketOps.NOT_ON_SHELF_REASON)
		def = row.item
		count = _amount
		outcome = SaveManager.market_buy_supply(profile.name, today_key(), row.item.id, count)
	elif _shelf == SHELF_RESERVED:
		var held := _reservation()
		if held.is_empty():
			return _refuse(MarketOps.NOT_RESERVED_REASON)
		def = DB.item(StringName(str(held["item"])))
		outcome = SaveManager.market_buy_reserved(profile.name, today_key(), StringName(str(held["item"])))
	else:
		var good := _stock.good_at(_good_slot)
		if good == null:
			return _refuse(MarketOps.NOT_ON_SHELF_REASON)
		def = good.item
		outcome = SaveManager.market_buy_good(profile.name, today_key(), _good_slot)
	var reason := str(outcome.get("reason", ""))
	if not reason.is_empty():
		return _refuse(reason, MenuText.TONE_DANGER if reason.begins_with("Not enough gold") else MenuText.TONE_WARNING)
	UiSounds.payment(int(outcome.get("gold", 0)))
	Overlay.toast(MarketText.bought(def, count, -int(outcome["gold"])), MenuText.TONE_SUCCESS)
	if int(outcome.get("stashed", 0)) > 0:
		Overlay.toast(MarketText.STASHED, MenuText.TONE_WARNING)
	_amount = 1
	if _shelf == SHELF_RESERVED:
		_reserved_index = 0
		if MarketState.reserved(_profile()).is_empty():
			_shelf = SHELF_GOODS
	_after_select()
	return ""


## Proposed (step 2): R: the Reserve dialog of the selected good (UI_DESIGN 14.5); the dialog, or null after a
## refusal toast (no good selected, before step 2, already reserved or bought, the slots full).
func reserve_selected() -> GameDialog:
	var profile := _profile()
	var market := DB.config.market if DB.config != null else null
	var good := _stock.good_at(_good_slot) if _stock != null and _shelf == SHELF_GOODS else null
	if profile == null or good == null:
		_refuse("Select a good to reserve first.")
		return null
	if market == null or not market.has_step(2):
		_refuse(MarketOps.NOT_YET_REASON)
		return null
	if MarketState.goods_bought(profile).has(good.slot):
		_refuse(MarketOps.BOUGHT_REASON)
		return null
	if MarketState.is_reserved(profile, good.item.id):
		_refuse(MarketOps.ALREADY_RESERVED_REASON)
		return null
	if MarketState.reserved(profile).size() >= market.reserve_slots:
		_refuse(MarketOps.RESERVE_FULL_REASON % market.reserve_slots)
		return null
	return MarketDialogs.open_reserve(self, profile, good, _stock, market)


## Proposed (step 2): reserves the good in [param slot] now (the Reserve dialog's confirm). "" or the refusal (also
## toasted on a refusal outside the dialog's error line).
func reserve_good(slot: int) -> String:
	var profile := _profile()
	var good := _stock.good_at(slot) if _stock != null else null
	if profile == null or good == null:
		return MarketOps.NOT_ON_SHELF_REASON
	var outcome := SaveManager.market_reserve(profile.name, today_key(), slot)
	var reason := str(outcome.get("reason", ""))
	if not reason.is_empty():
		return reason
	UiSounds.payment(int(outcome.get("gold", 0)))
	var held := MarketState.reservation(SaveManager.get_profile(profile.name), good.item.id)
	Overlay.toast(MarketText.reserved(good.item, str(held.get("until", "")), -int(outcome["gold"])),
			MenuText.TONE_SUCCESS)
	# The dialog was open when the save changed: show the reservation once it has closed.
	refresh.call_deferred()
	return ""


## Proposed (step 2): N: renews the selected reservation on its last day. "" or the refusal (also toasted).
func renew_selected() -> String:
	var profile := _profile()
	var held := _reservation() if _shelf == SHELF_RESERVED else {}
	if profile == null or held.is_empty():
		return _refuse("Select a reservation to renew first.")
	var item_id := StringName(str(held["item"]))
	var outcome := SaveManager.market_renew(profile.name, today_key(), item_id)
	var reason := str(outcome.get("reason", ""))
	if not reason.is_empty():
		return _refuse(reason)
	UiSounds.payment(int(outcome.get("gold", 0)))
	var renewed := MarketState.reservation(SaveManager.get_profile(profile.name), item_id)
	Overlay.toast(MarketText.reserved(DB.item(item_id), str(renewed.get("until", "")), -int(outcome["gold"])),
			MenuText.TONE_SUCCESS)
	return ""


## Proposed (step 2): Del: cancels the selected reservation (the fee is lost). "" or the refusal (also toasted).
func cancel_selected() -> String:
	var profile := _profile()
	var held := _reservation() if _shelf == SHELF_RESERVED else {}
	if profile == null or held.is_empty():
		return _refuse("Select a reservation to cancel first.")
	var item_id := StringName(str(held["item"]))
	var outcome := SaveManager.market_cancel(profile.name, today_key(), item_id)
	var reason := str(outcome.get("reason", ""))
	if not reason.is_empty():
		return _refuse(reason)
	Overlay.toast(MarketText.cancelled(DB.item(item_id), int(held.get("fee", 0))), MenuText.TONE_WARNING)
	_reserved_index = 0
	if MarketState.reserved(SaveManager.get_profile(profile.name)).is_empty():
		_shelf = SHELF_GOODS
	_after_select()
	return ""


## Proposed (step 2): selects the reservation [param index] on the Reserved shelf.
func select_reserved(index: int) -> void:
	if MarketState.reserved(_profile()).is_empty():
		return
	_shelf = SHELF_RESERVED
	_reserved_index = clampi(index, 0, MarketState.reserved(_profile()).size() - 1)
	_after_select()


## Proposed (step 2): the Reserved shelf's rows (tests).
func reserved_rows() -> Array[GuildRow]:
	return _reserved_rows


## Proposed (step 2): the news chips' texts (tests).
func news_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in _news_row.get_children():
		if child is Label:
			out.append((child as Label).text)
		elif child is HBoxContainer:
			for part: Node in child.get_children():
				if part is Label:
					out.append((part as Label).text)
	return out


## Proposed: the Sell list's rows as shown (the filter applied, most paid first).
func sell_rows() -> Array[Dictionary]:
	_ensure_page(TAB_SELL)
	return _rows


## Proposed: marks the row [param index] of the list with [param count] (0 or less = the whole stack), or unmarks it
## with a count of -1.
func mark(index: int, count: int = 0) -> void:
	_ensure_page(TAB_SELL)
	if index < 0 or index >= _rows.size():
		return
	_row = index
	var row := _rows[index]
	if count < 0:
		_marks.erase(_mark_key(row))
	else:
		_marks[_mark_key(row)] = int(row["count"]) if count == 0 else clampi(count, 1, int(row["count"]))
	_refresh_sell(_profile())


## Proposed: Space: marks the row [param index] (the whole stack) or unmarks it.
func toggle_mark(index: int) -> void:
	_ensure_page(TAB_SELL)
	if index < 0 or index >= _rows.size():
		return
	mark(index, -1 if _marks.has(_mark_key(_rows[index])) else 0)


## Proposed: the marked stacks as sale lines ({source, slot, count}).
func marked_lines() -> Array[Dictionary]:
	_ensure_page(TAB_SELL)
	var lines: Array[Dictionary] = []
	for row: Dictionary in _all_rows:
		var key := _mark_key(row)
		if _marks.has(key):
			lines.append({"source": String(row["source"]), "slot": int(row["slot"]), "count": int(_marks[key])})
	return lines


## Proposed: sells everything marked. "" or the refusal (also toasted).
func sell_marked() -> String:
	_ensure_page(TAB_SELL)
	var profile := _profile()
	var lines := marked_lines()
	if profile == null or lines.is_empty():
		return _refuse(MarketOps.NOTHING_MARKED_REASON)
	var sold: Array[Dictionary] = []
	for row: Dictionary in _all_rows:
		if _marks.has(_mark_key(row)):
			sold.append({"def": row["def"], "count": int(_marks[_mark_key(row)])})
	var outcome := SaveManager.market_sell(profile.name, today_key(), lines)
	var reason := str(outcome.get("reason", ""))
	if not reason.is_empty():
		return _refuse(reason)
	_marks.clear()
	_row = 0
	UiSounds.payment(int(outcome.get("gold", 0)), true)
	Overlay.toast(MarketText.sold(sold, int(outcome["gold"])), MenuText.TONE_SUCCESS)
	return ""


## Proposed: the Sold today line [param index] chosen for B.
func select_sold(index: int) -> void:
	_ensure_page(TAB_SELL)
	_sold_index = index
	_refresh_sale(_profile())


## Proposed: buys back the chosen Sold today line (the first one when none is chosen). "" or the refusal.
func buy_back_selected() -> String:
	_ensure_page(TAB_SELL)
	var profile := _profile()
	var lines := MarketState.sold_today(profile)
	if profile == null or lines.is_empty():
		return _refuse(MarketOps.NO_SALE_REASON)
	var index := clampi(_sold_index, 0, lines.size() - 1)
	var line := lines[index]
	var def := DB.item(StringName(str(line["item"])))
	var outcome := SaveManager.market_buy_back(profile.name, today_key(), index, 0)
	var reason := str(outcome.get("reason", ""))
	if not reason.is_empty():
		return _refuse(reason, MenuText.TONE_DANGER if reason.begins_with("Not enough gold") else MenuText.TONE_WARNING)
	_sold_index = -1
	UiSounds.payment(int(outcome.get("gold", 0)))
	Overlay.toast(MarketText.bought_back(def, int(line["count"]), -int(outcome["gold"])), MenuText.TONE_SUCCESS)
	if int(outcome.get("stashed", 0)) > 0:
		Overlay.toast(MarketText.STASHED, MenuText.TONE_WARNING)
	return ""


## Proposed: sets the Sell list's filter (FILTER_ALL, FILTER_BAG, FILTER_STASH).
func set_filter(filter: int) -> void:
	_ensure_page(TAB_SELL)
	_filter = clampi(filter, FILTER_ALL, FILTER_STASH)
	_row = 0
	_refresh_sell(_profile())


## Proposed: the header's texts (tests): the title, the subtitle, the treasury and its note.
func header_texts() -> PackedStringArray:
	return PackedStringArray([_title.text, _subtitle.text, _treasury.text, _note.text])


## Proposed: the Details panel's lines (tests), "label: value" for a row.
func detail_texts() -> PackedStringArray:
	return MarketScreen._box_texts(_details_box)


## Proposed: the This sale panel's lines (tests).
func sale_texts() -> PackedStringArray:
	_ensure_page(TAB_SELL)
	return MarketScreen._box_texts(_sale_box)


## Proposed: the goods tiles in slot order.
func tiles() -> Array[GoodsTile]:
	return _tiles


## Proposed: the supply rows in row order.
func supply_rows() -> Array[GuildRow]:
	return _supply_rows


## Proposed: the slot of the goods tile that has the focus, or -1 (tests).
func focus_owner_slot() -> int:
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return (focused as GoodsTile).slot if focused is GoodsTile else -1


## Proposed: the tabs' panels (tests: the layout stays inside the canvas).
func panels() -> Array[Control]:
	return [_supplies, _odds, _goods, _details, _list, _sale] as Array[Control]


## Proposed: the Buy tab's main button.
func buy_button() -> PixelButton:
	return _buy_button


## Proposed: the Sell tab's main button.
func sell_button() -> PixelButton:
	_ensure_page(TAB_SELL)
	return _sell_button


## Addition (UI_DESIGN 19.3): the Smith tab.
func smith_tab() -> SmithTab:
	_ensure_page(TAB_SMITH)
	return _smith


## Addition (UI_DESIGN 19.3, DECISIONS SM18): Enter on the Smith tab: the tab asks to upgrade its chosen item, which
## opens the +4 and +5 confirmation or runs the upgrade at once; "" or the refusal (toasted).
func upgrade_selected() -> String:
	_ensure_page(TAB_SMITH)
	var reason := _smith.request_upgrade()
	return _refuse(reason) if not reason.is_empty() else ""


## Addition (UI_DESIGN 19.4): X on the Smith tab: the salvage dialog for the chosen item; "" or the refusal (worn
## gear, toasted).
func salvage_selected() -> String:
	_ensure_page(TAB_SMITH)
	var reason := _smith.request_salvage()
	return _refuse(reason) if not reason.is_empty() else ""


## Addition (DECISIONS SM8, SM9; UI_DESIGN 19.1): upgrades the item at [param source] / [param slot] now, with the
## toast of its outcome (a failed try is not a refusal); "" or the refusal (toasted).
func smith_upgrade(source: StringName, slot: int) -> String:
	var profile := _profile()
	if profile == null:
		return _refuse(SmithOps.NOTHING_THERE_REASON)
	var outcome := SaveManager.smith_upgrade(profile.name, today_key(), source, slot)
	var reason := str(outcome["reason"])
	if not reason.is_empty():
		var tone := MenuText.TONE_DANGER if reason.begins_with("Could not save") else MenuText.TONE_WARNING
		return _refuse(reason, tone)
	var def := outcome["def"] as ItemDef
	var gold := -int(outcome["gold"])
	var scrap := -int(outcome["scrap"])
	UiSounds.payment(gold)
	if bool(outcome["success"]):
		Overlay.toast(MarketText.upgraded(def, int(outcome["level"]), gold, scrap), MenuText.TONE_SUCCESS)
	else:
		Overlay.toast(MarketText.failed(def, int(outcome["level"]), gold, scrap), MenuText.TONE_WARNING)
	refresh()
	return ""


## Addition (DECISIONS SM10; UI_DESIGN 19.1): salvages the item at [param source] / [param slot] now, with its toast;
## "" or the refusal (toasted).
func smith_salvage(source: StringName, slot: int) -> String:
	var profile := _profile()
	if profile == null:
		return _refuse(SmithOps.NOTHING_THERE_REASON)
	var outcome := SaveManager.smith_salvage(profile.name, source, slot)
	var reason := str(outcome["reason"])
	if not reason.is_empty():
		var tone := MenuText.TONE_DANGER if reason.begins_with("Could not save") else MenuText.TONE_WARNING
		return _refuse(reason, tone)
	Overlay.toast(MarketText.salvaged(outcome["def"] as ItemDef, int(outcome["scrap"])), MenuText.TONE_SUCCESS)
	refresh()
	return ""


func layout() -> void:
	if _title == null or size.x <= 0.0:
		return
	var block := content_block()
	var bx := block.x
	var bw := block.y
	var compact := is_compact()
	var top := 8 if compact else 20
	MenuScreen.place(_icon, Vector2(bx, top + 4), Vector2(32, 32))
	MenuScreen.place(_title, Vector2(bx + 42, top), _title.get_combined_minimum_size())
	_subtitle.visible = not compact
	MenuScreen.place(_subtitle, Vector2(bx, 60), Vector2(bw - 240, 15))
	var treasury := _treasury.get_combined_minimum_size()
	MenuScreen.place(_treasury, Vector2(bx + bw - treasury.x, top + 4), treasury)
	var note := _note.get_combined_minimum_size()
	MenuScreen.place(_note, Vector2(bx + bw - note.x, top + 4 + treasury.y), note)
	# DECISIONS UL4 (UI_DESIGN 40.4): the coin 2 px before the treasury, the cog before the Smith tab's scrap.
	var side := float(StatIcons.SIZE)
	if _treasury_coin != null:
		MenuScreen.place(_treasury_coin, Vector2(_treasury.position.x - side - 2,
				top + 4 + floorf((treasury.y - side) / 2.0)), Vector2(side, side))
	if _note_cog != null:
		_note_cog.visible = _tab == TAB_SMITH and _note.text.begins_with("SCRAP")
		MenuScreen.place(_note_cog, Vector2(_note.position.x - side - 2, _note.position.y
				+ floorf((note.y - side) / 2.0)), Vector2(side, side))
	MenuScreen.place(_tabs, Vector2(bx, 50 if compact else 82), Vector2(_tabs.get_combined_minimum_size().x, 20))
	var news := _news_row.get_combined_minimum_size()
	MenuScreen.place(_news_row, Vector2(bx + bw - news.x, 53 if compact else 85), news)
	var content_top := 72 if compact else 106
	var area := Rect2(bx, content_top, bw, maxi(120, int(size.y) - 46 - content_top))
	MenuScreen.place(_buy, area.position, area.size)
	MenuScreen.place(_sell, area.position, area.size)
	MenuScreen.place(_smith, area.position, area.size)
	_layout_buy(area.size, compact, bw)
	_layout_sell(area.size, compact, bw)
	_smith.layout_in(area.size, compact, bw)
	MenuScreen.place(_hints, Vector2(bx, size.y - 24), _hints.get_combined_minimum_size())
	var back := _back.get_combined_minimum_size()
	MenuScreen.place(_back, Vector2(bx + bw - back.x, size.y - 29), Vector2(back.x, 21))


## The key hints and Back row: toasts stay above it.
func bottom_row_top() -> float:
	var row: Array[Control] = [_hints, _back]
	return row_top(row)


## Addition (milestone 21 step 2; UI_DESIGN 33.3): the staged opening's frame: the sign, the title, the treasury, the
## tab bar and the news line beside it. Stage 2 is the shown page's (MenuScreen's default: Buy's goods grid by rows and
## its side panels, Sell's list and sale panel, the Smith's), then the bottom row.
func opening_frame() -> Array:
	return [_icon, _title, _subtitle, _treasury, _note, _tabs, _news_row]


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_icon = TextureRect.new()
	_icon.texture = shop_sign(ICON_PATH)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	add_child(_icon)
	_title = MenuScreen.make_label("MARKET", &"TitleLabel")
	add_child(_title)
	_subtitle = MenuScreen.make_label("", &"MutedLabel")
	_subtitle.clip_text = true
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_subtitle)
	_treasury = MenuScreen.make_label("Treasury 0", &"GoldHeadingLabel")
	add_child(_treasury)
	_note = MenuScreen.make_label("", &"MicroLabel")
	add_child(_note)
	_treasury_coin = StatIcons.rect(StatIcons.GOLD)
	if _treasury_coin != null:
		add_child(_treasury_coin)
	_note_cog = StatIcons.rect(StatIcons.SCRAP)
	if _note_cog != null:
		_note_cog.visible = false
		add_child(_note_cog)
	_tabs = TabBar.new()
	_tabs.theme_type_variation = &"SettingsTabs"
	_tabs.focus_mode = Control.FOCUS_NONE
	_tabs.clip_tabs = false
	_tabs.add_tab("Buy")
	_tabs.add_tab("Sell")
	# 2026-11-14 (DECISIONS UL13, the user's word): the 16-px shop sign overflowed the tab's 15-px content onto its
	# frame; the 14-px scrap cog (StatIcons, the smith's trade) sits inside it.
	var smith_icon := tab_icon(StatIcons.texture(StatIcons.SCRAP))
	_tabs.add_tab("Smith", smith_icon if smith_icon != null else shop_sign(SmithTab.ICON_PATH))
	_tabs.set_tab_icon_max_width(TAB_SMITH, StatIcons.SIZE)
	_tabs.tab_changed.connect(func(index: int) -> void:
		if index != _tab:
			show_tab(index)
			Audio.play(&"ui_tab"))
	add_child(_tabs)
	_news_row = HBoxContainer.new()
	_news_row.add_theme_constant_override(&"separation", 6)
	_news_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_news_row)
	_build_buy()
	_build_sell()
	_build_smith()
	_hints = MenuScreen.make_label("", &"MicroLabel")
	add_child(_hints)
	_back = MenuScreen.make_button("Back", &"ActionButton", "Esc")
	_back.confirmed.connect(func() -> void: handle_cancel())
	add_child(_back)


func _build_buy() -> void:
	_buy = _area()
	_supplies = _panel(_buy)
	_supplies_head = _head(_supplies, "SUPPLIES", "FIXED PRICES · EVERY DAY")
	_supply_box = VBoxContainer.new()
	_supply_box.add_theme_constant_override(&"separation", 0)
	_supply_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_supplies.add_child(_supply_box)
	_supplies_foot = MenuScreen.make_label("RESTOCKED WITH EVERY DAILY", &"MicroLabel")
	_supplies.add_child(_supplies_foot)
	_odds = _panel(_buy)
	_odds_lines = VBoxContainer.new()
	_odds_lines.add_theme_constant_override(&"separation", 0)
	_odds_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_odds.add_child(_odds_lines)
	_odds_lines.add_child(MenuScreen.make_label("EACH GOODS SLOT ROLLS", &"MicroBoldLabel"))
	_odds_bar = _OddsBar.new()
	_odds_bar.custom_minimum_size = Vector2(0, 8)
	_odds_lines.add_child(_odds_bar)
	_explainer = MenuScreen.make_label("Supplies never change. The goods change with every daily, and nothing rare is "
			+ "guaranteed.", &"MutedLabel")
	_explainer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_buy.add_child(_explainer)
	_goods = _panel(_buy)
	_goods_head = _head(_goods, "TODAY'S GOODS · 8", "GONE WHEN THE STOCK CHANGES")
	_goods_title = _goods_head.get_child(0) as Label
	_goods_note = _goods_head.get_child(1) as Label
	_goods_scroll = PixelScroll.new()
	_goods.add_child(_goods_scroll)
	_goods_grid = GridContainer.new()
	_goods_grid.columns = 4
	_goods_grid.add_theme_constant_override(&"h_separation", TILE_GAP)
	_goods_grid.add_theme_constant_override(&"v_separation", TILE_GAP)
	_goods_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goods_scroll.add_child(_goods_grid)
	_details = _panel(_buy)
	_details_scroll = PixelScroll.new()
	_details.add_child(_details_scroll)
	_details_box = VBoxContainer.new()
	_details_box.add_theme_constant_override(&"separation", 2)
	_details_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_details_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_scroll.add_child(_details_box)
	_buy_button = MenuScreen.make_button("Buy", &"PrimaryButton", "Enter")
	_buy_button.confirmed.connect(func() -> void: buy_selected())
	_details.add_child(_buy_button)
	_second_button = MenuScreen.make_button("Reserve", &"ActionButton", "R")
	_second_button.confirmed.connect(func() -> void:
		if _shelf == SHELF_RESERVED:
			cancel_selected()
		else:
			reserve_selected())
	_details.add_child(_second_button)
	_reserved = _panel(_buy)
	_reserved_head = _head(_reserved, "RESERVED · 0 OF 3", "PRICE LOCKED · 3 MARKET DAYS")
	_reserved_title = _reserved_head.get_child(0) as Label
	_reserved_scroll = PixelScroll.new()
	_reserved.add_child(_reserved_scroll)
	_reserved_box = VBoxContainer.new()
	_reserved_box.add_theme_constant_override(&"separation", 0)
	_reserved_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reserved_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reserved_scroll.add_child(_reserved_box)


func _build_sell() -> void:
	_sell = _area()
	_list = _panel(_sell)
	for i: int in 3:
		var chip := MenuScreen.make_button("", &"ActionButton")
		chip.confirmed.connect(set_filter.bind(i))
		_list.add_child(chip)
		_filters.append(chip)
	_sort_note = MenuScreen.make_label("SORTED BY PRICE", &"MicroLabel")
	_list.add_child(_sort_note)
	_list_head = Control.new()
	_list_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(_list_head)
	for column: Array in [["ITEM", 56], ["FROM", 206], ["AMOUNT", 252], ["EACH", 322], ["NOTE", 354]]:
		var label := MenuScreen.make_label(str(column[0]), &"MicroLabel")
		label.position = Vector2(int(column[1]), 1)
		_list_head.add_child(label)
	_list_scroll = PixelScroll.new()
	_list.add_child(_list_scroll)
	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override(&"separation", 0)
	_list_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.add_child(_list_box)
	_footnote = MenuScreen.make_label("", &"MicroLabel")
	_footnote.clip_text = true
	_list.add_child(_footnote)
	_empty = MenuScreen.make_label("", &"MutedLabel")
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(_empty)
	_sale = _panel(_sell)
	_sale_scroll = PixelScroll.new()
	_sale.add_child(_sale_scroll)
	_sale_box = VBoxContainer.new()
	_sale_box.add_theme_constant_override(&"separation", 2)
	_sale_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sale_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sale_scroll.add_child(_sale_box)
	_sale_note = MenuScreen.make_label("No confirmation: a wrong sale is undone with Buy back, until the stock changes.",
			&"MutedLabel")
	_sale_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sale.add_child(_sale_note)
	_sell_button = MenuScreen.make_button("Sell", &"PrimaryButton", "Enter")
	_sell_button.confirmed.connect(func() -> void: sell_marked())
	_sale.add_child(_sell_button)


func _build_smith() -> void:
	_smith = SmithTab.new()
	add_child(_smith)
	_smith.upgrade_requested.connect(_on_upgrade_requested)
	_smith.salvage_requested.connect(_on_salvage_requested)


# SM18: +4 and +5 ask first; the lower levels run at once.
func _on_upgrade_requested(source: StringName, slot: int) -> void:
	var def := _smith.selected().get("def") as ItemDef
	var offer := SmithOps.quote(def, SaveManager.smith_rules(), _profile())
	if float(offer["chance"]) < 1.0:
		MarketDialogs.open_chancy(self, def, offer, source, slot)
	else:
		smith_upgrade(source, slot)


# SM10: salvage always asks.
func _on_salvage_requested(source: StringName, slot: int) -> void:
	var def := _smith.selected().get("def") as ItemDef
	var gain := SmithOps.salvage_preview(def, SaveManager.smith_rules())
	MarketDialogs.open_salvage(self, def, SmithState.scrap(_profile()), gain, source, slot)


func _area() -> Control:
	var area := Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(area)
	return area


func _panel(parent: Control) -> Panel:
	var panel := Panel.new()
	panel.theme_type_variation = &"CardPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.clip_contents = true
	parent.add_child(panel)
	return panel


# A panel's title row: a bold title at the left, a micro note at the right, a 1-px underline (UI_DESIGN 14.4).
func _head(panel: Panel, title: String, note: String) -> Control:
	var head := Control.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(head)
	head.add_child(MenuScreen.make_label(title, &"MicroBoldLabel"))
	var right := MenuScreen.make_label(note, &"MicroLabel")
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(right)
	var rule := HSeparator.new()
	rule.theme_type_variation = &"MenuSeparator"
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(rule)
	return head


# --- Refreshing ----------------------------------------------------------------------------------------------------


func _refresh_note(profile: PlayerProfile) -> void:
	var payroll := SaveManager.market_payroll(profile.name) if profile != null else -1
	var has_party := profile != null and not profile.party_last.is_empty()
	var held := profile != null and _stock != null and _stock.date_key > today_key()
	var seconds := _seconds_left()
	_note.text = MarketText.header_note(payroll, has_party, seconds, held)
	if _tab == TAB_SMITH and profile != null:
		_note.text = "SCRAP %d · %s" % [SmithState.scrap(profile), _note.text]
	var day := MarketCalendar.short_text(_stock.date_key) if _stock != null else ""
	if held:
		_subtitle.text = "The Market is still on %s." % day
	elif _tab == TAB_SELL:
		_subtitle.text = SELL_SUBTITLE
	elif _tab == TAB_SMITH:
		_subtitle.text = SmithTab.SUBTITLE
	else:
		# DECISIONS UL7: one shelf a level band, the same for every hero of the band.
		var rules: MarketRules = DB.config.market if DB.config != null else null
		var levels := rules.band_words(_stock.band) if rules != null and _stock != null and rules.level_bands > 1 else ""
		_subtitle.text = ("%s · the same stock for every player today." if levels.is_empty()
				else "%s · the same stock for every hero of levels " + levels + " today.") % MarketText.long_date(
				_stock.date_key if _stock != null else today_key())


# UI_DESIGN 19.3: the hero's gear from the save, the capacities for the filter chips.
func _refresh_smith(profile: PlayerProfile) -> void:
	var targets: Array[Dictionary] = []
	if profile != null:
		targets = SaveManager.smith_targets(profile.name)
	var slot_limits := SaveManager.limits()
	_smith.bind(profile, targets, SaveManager.smith_rules(), slot_limits.bag_slots, slot_limits.stash_slots)


func _refresh_supplies(profile: PlayerProfile) -> void:
	for row: GuildRow in _supply_rows:
		MarketScreen._drop(row)
	_supply_rows.clear()
	if _stock == null:
		return
	var rows: Array[SupplyDef] = []
	rows.append_array(_stock.supplies)
	rows.append_array(_stock.closed)
	_supply_index = clampi(_supply_index, 0, maxi(0, rows.size() - 1))
	for i: int in rows.size():
		var supply := rows[i]
		var open := _stock.supplies.has(supply)
		var left := MarketState.supplies_left(profile, supply) if open else 0
		var selected := _shelf == SHELF_SUPPLIES and i == _supply_index
		var row := GuildRow.new(&"MarketRow", Vector2(0, SUPPLY_ROW))
		row.key = str(i)
		row.button_pressed = selected
		row.put(GoodsTile.well(supply.item, DB.config, Vector2(34, 34)), Vector2(4, 1), Vector2(34, 34))
		var name_label := MenuScreen.make_label(supply.item.display_name, &"BodyLabel")
		name_label.add_theme_color_override(&"font_color", ItemText.rarity_color(supply.item, DB.config))
		name_label.clip_text = true
		var micro := MenuScreen.make_label(MarketText.supply_line(supply, left) if open
				else MarketText.closed_line(supply, _stock.date_key), &"MicroLabel")
		micro.clip_text = true
		if open and left == 1:
			micro.theme_type_variation = &"MicroWarningLabel"
		elif open and not supply.weekdays.is_empty() and left > 1:
			micro.theme_type_variation = &"MicroInfoLabel"
		var dim := not open or left <= 0
		var price_text := str(supply.price)
		var stock_text := ("×%d" % left) if open and left > 0 else "—"
		if selected and open and left > 0:
			price_text = "‹ %d ›" % _amount
			stock_text = str(supply.price * _amount)
		var price := MenuScreen.make_label(price_text, &"GoldLabel")
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var stock_label := MenuScreen.make_label(stock_text, &"MicroGoldLabel" if selected and open and left > 0
				else &"MicroLabel")
		stock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.put(name_label, Vector2(44, 4), Vector2(120, 15))
		row.put(micro, Vector2(44, 20), Vector2(120, 11))
		row.put(price, Vector2(0, 4), Vector2(0, 15))
		row.put(stock_label, Vector2(0, 20), Vector2(0, 11))
		row.set_meta(&"right", [price, stock_label])
		row.set_meta(&"middle", [name_label, micro])
		# DECISIONS UL4 as amended (the user's third list): a supply's price behind the coin too.
		var coin := StatIcons.rect(StatIcons.GOLD)
		if coin != null:
			row.put(coin, Vector2(0, 4), Vector2(StatIcons.SIZE, StatIcons.SIZE))
			row.set_meta(&"coin", [coin, price])
		if dim:
			for part: Control in [name_label, micro, price, stock_label]:
				part.modulate.a = 0.5
		row.pressed.connect(func() -> void: select_supply(i))
		row.activated.connect(func() -> void:
			select_supply(i)
			buy_selected())
		MarketScreen._on_accept(row, buy_selected)
		_supply_box.add_child(row)
		_supply_rows.append(row)


func _refresh_goods(profile: PlayerProfile) -> void:
	for tile: GoodsTile in _tiles:
		MarketScreen._drop(tile)
	_tiles.clear()
	if _stock == null:
		return
	_goods_title.text = "TODAY'S GOODS · %d" % _stock.goods.size()
	# DECISIONS UL7 (UI_DESIGN 40.7): the shelf of the hero's level band, "TODAY'S GOODS · 8 · LV 1–10".
	var rules: MarketRules = DB.config.market if DB.config != null else null
	if rules != null and rules.level_bands > 1:
		_goods_title.text += " · LV " + rules.band_words(_stock.band)
	_goods_note.text = "+1 SLOT: ESTATE SALE" if _stock.has_extra_slot() and _stock.news_on \
			else "GONE WHEN THE STOCK CHANGES"
	if _stock.good_at(_good_slot) == null and not _stock.goods.is_empty():
		_good_slot = _stock.goods[0].slot
	var bought := MarketState.goods_bought(profile)
	for good: MarketGood in _stock.goods:
		var tile := GoodsTile.new()
		var sold := bought.has(good.slot)
		var short := maxi(0, good.price - profile.gold) if profile != null and not sold else 0
		if profile != null and not MarketState.on_shelf(profile, good, _stock.date_key) and not sold:
			tile.show_reserved(good)
		else:
			# Milestone 22 step 4 (UI_DESIGN 34.7): a good the selected hero can't wear says what it lacks.
			var note := MarketText.wear_note(good.item, profile, DB.config) if profile != null else ""
			tile.show_good(good, DB.config, sold, short, _stock.news_on, note, MarketText.news_note(_stock, good))
		tile.button_pressed = _shelf == SHELF_GOODS and good.slot == _good_slot
		tile.pressed.connect(func() -> void: select_good(good.slot))
		tile.activated.connect(func() -> void:
			select_good(good.slot)
			buy_selected())
		MarketScreen._on_accept(tile, buy_selected)
		_goods_grid.add_child(tile)
		_tiles.append(tile)


func _refresh_details(profile: PlayerProfile) -> void:
	MarketScreen._clear(_details_box)
	if _stock == null or profile == null:
		_buy_button.disabled = true
		return
	var def: ItemDef = null
	var price := 0
	var count := 1
	var reason := ""
	var good: MarketGood = null
	var supply: SupplyDef = null
	var held := {}
	if _shelf == SHELF_SUPPLIES:
		supply = _supply()
		if supply != null:
			def = supply.item
			count = _amount
			price = supply.price * count
			if not _stock.supplies.has(supply):
				reason = "Closed"
			elif MarketState.supplies_left(profile, supply) <= 0:
				reason = "Sold out"
	elif _shelf == SHELF_RESERVED:
		held = _reservation()
		if not held.is_empty():
			def = DB.item(StringName(str(held["item"])))
			price = int(held.get("price", 0))
	else:
		good = _stock.good_at(_good_slot)
		if good != null:
			def = good.item
			price = good.price
			if MarketState.goods_bought(profile).has(good.slot):
				reason = "Sold out"
			elif not MarketState.on_shelf(profile, good, _stock.date_key):
				reason = "Reserved"
	_refresh_second_button(profile, good, held)
	if def == null:
		_buy_button.disabled = true
		return
	_details_box.add_child(_details_head(def, not held.is_empty()))
	_details_section("IF EQUIPPED" if def.equippable() != null else "USE")
	for line: Array in MarketText.compare_lines(def, profile, DB.config):
		_line(_details_box, str(line[0]), str(line[1]), StringName(line[2]))
	if not held.is_empty():
		_details_section("YOUR RESERVATION")
		for line: Array in MarketText.reservation_lines(held, def, _stock):
			_line(_details_box, str(line[0]), str(line[1]), StringName(line[2]),
					&"MutedLabel" if StringName(line[2]) == &"MutedLabel" else &"BodyLabel")
	else:
		_details_section("PRICE")
		if good != null:
			_line(_details_box, MarketText.price_line(good, _stock), str(good.price), &"GoldLabel", &"BodyLabel", true)
			# Milestone 22 step 4 (UI_DESIGN 34.7): "Can't wear: Requires level 20" under its price; buying is allowed.
			var cant := MarketText.cant_wear_line(def, profile, DB.config)
			if not cant.is_empty():
				var wear := MenuScreen.make_label(cant, &"RequirementUnmetLabel")
				wear.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				_details_box.add_child(wear)
		else:
			_line(_details_box, "Fixed price · %d left today" % MarketState.supplies_left(profile, supply)
					if _stock.supplies.has(supply) else "Fixed price", str(supply.price), &"GoldLabel", &"BodyLabel", true)
		_line(_details_box, "The Market pays for one today", str(PriceBook.sell_price(def, _stock, DB.config.market)),
				&"MutedLabel", &"MutedLabel", true)
	_details_section("YOUR GOLD")
	_line(_details_box, "Treasury", str(profile.gold), &"GoldLabel", &"BodyLabel", true)
	var left := profile.gold - price
	var payroll := SaveManager.market_payroll(profile.name)
	if left < 0:
		_line(_details_box, "To buy it now", "%d short" % -left, &"DangerLabel", &"BodyLabel", true)
		if reason.is_empty():
			reason = "Need %d more" % -left
	else:
		_line(_details_box, "Left after buying", str(left), &"WarningLabel" if payroll >= 0 and left < payroll
				else &"SuccessLabel", &"BodyLabel", true)
	if payroll >= 0:
		_line(_details_box, "Next payroll · the last party", str(payroll), &"WarningLabel", &"BodyLabel", true)
		if left >= 0 and left < payroll:
			var warn := MenuScreen.make_label("Buying now leaves %d: not enough for the last party's next run (%d)."
					% [left, payroll], &"WarningLabel")
			warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_details_box.add_child(warn)
	if good != null and left < 0 and reason.is_empty() and _stock.news_on:
		var fee := PriceBook.fee(good.price, DB.config.market)
		var until := MarketCalendar.add_days(_stock.date_key, maxi(1, DB.config.market.reserve_days) - 1)
		var note := MenuScreen.make_label("Reserve it for %d: it stays yours at %d until %s, while you sell loot and pay "
				% [fee, good.price, MarketCalendar.short_text(until)] + "the guild.", &"MutedLabel")
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_details_box.add_child(note)
	if reason.is_empty():
		var room := MarketOps.room_for(profile, SaveManager.stash_records(), def, count, DB.get_def,
				SaveManager.limits())
		if not bool(room["fits"]):
			reason = "No room"
	_buy_button.disabled = not reason.is_empty()
	if reason.is_empty():
		_buy_button.text = ("Buy %d · %d" % [count, price]) if supply != null and count > 1 else "Buy · %d" % price
	else:
		_buy_button.text = reason
	_buy_button.refresh_size()


# The header's news chips (UI_DESIGN 14.7, step 2): "TODAY'S NEWS" and the day's two items; the Sell tab swaps the
# colours, because a rise is then good news. fix/menu-open-stall: they read only the day's stock and the tab, so they
# are rebuilt only when either changed.
func _refresh_news() -> void:
	var key: Array = [_stock, _tab == TAB_SELL]
	if key == _news_key:
		return
	_news_key = key
	MarketScreen._clear(_news_row)
	_news_row.visible = _stock != null and _stock.news_on
	if not _news_row.visible:
		return
	_news_row.add_child(MenuScreen.make_label("TODAY'S NEWS", &"MicroLabel"))
	for item: MarketNewsDef in _stock.news:
		_news_row.add_child(MarketScreen._news_chip(item, _tab == TAB_SELL))


# One news chip: the arrow glyph (none for a quiet day, "+" for the estate sale) and "SHORT NAME · EFFECT".
static func _news_chip(item: MarketNewsDef, selling: bool) -> HBoxContainer:
	var chip := HBoxContainer.new()
	chip.add_theme_constant_override(&"separation", 2)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var variation := &"BadgeQuiet"
	var text := item.short_name.to_upper()
	if item.extra_slot:
		variation = &"BadgeRandom"
		text = "+ %s · %s" % [text, item.effect.to_upper()]
	elif item.percent != 0:
		var good_news := (item.percent > 0) == selling
		variation = &"BadgeOnline" if good_news else &"BadgePractice"
		# DECISIONS UL4 as amended (the user's third list: "I am unsure of what that percentage is referring to"): the
		# chip says what moves, and its tooltip says it whole.
		text = "%s · %s" % [text, MarketText.news_effect(item, selling).to_upper()]
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		chip.tooltip_text = MarketText.news_sentence(item)
		var glyph := TextureRect.new()
		glyph.texture = UiGlyphs.texture(&"tri_up" if item.percent > 0 else &"tri_down")
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		glyph.custom_minimum_size = Vector2(8, 13)
		glyph.modulate = UiPalette.SUCCESS if good_news else UiPalette.WARNING
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(glyph)
	chip.add_child(MenuScreen.make_label(text, variation))
	return chip


# The Reserved shelf (UI_DESIGN 14.4, step 2): one row per reservation, then the empty slots.
func _refresh_reserved(profile: PlayerProfile) -> void:
	for row: GuildRow in _reserved_rows:
		MarketScreen._drop(row)
	_reserved_rows.clear()
	MarketScreen._clear(_reserved_box)
	var market := DB.config.market if DB.config != null else null
	_reserved.visible = _stock != null and _stock.news_on and market != null
	if not _reserved.visible or profile == null:
		return
	var held := MarketState.reserved(profile)
	_reserved_index = clampi(_reserved_index, 0, maxi(0, held.size() - 1))
	_reserved_title.text = "RESERVED · %d OF %d" % [held.size(), market.reserve_slots]
	for i: int in held.size():
		var row := _reserved_row(held[i], i)
		_reserved_box.add_child(row)
		_reserved_rows.append(row)
	for i: int in maxi(0, market.reserve_slots - held.size()):
		var slot := MenuScreen.make_label("Empty · select a good, then press R" if i == 0 else "Empty", &"DimLabel")
		slot.custom_minimum_size = Vector2(0, 30)
		slot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_reserved_box.add_child(slot)


func _reserved_row(held: Dictionary, index: int) -> GuildRow:
	var def := DB.item(StringName(str(held["item"])))
	var row := GuildRow.new(&"MarketRow", Vector2(0, RESERVED_ROW))
	row.key = str(held["item"])
	row.button_pressed = _shelf == SHELF_RESERVED and index == _reserved_index
	var texts: Array[Control] = []
	if def != null:
		row.put(GoodsTile.well(def, DB.config, Vector2(34, 34)), Vector2(4, 0), Vector2(34, 34))
		var item_name := MenuScreen.make_label(def.display_name, &"BodyLabel")
		item_name.add_theme_color_override(&"font_color", ItemText.rarity_color(def, DB.config))
		item_name.clip_text = true
		item_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.put(item_name, Vector2(44, 3), Vector2(150, 15))
		texts.append(item_name)
	var last_day := int(str(held.get("until", "0"))) == _stock.date_key
	var sub := MenuScreen.make_label(MarketText.reserved_line(held, _stock.date_key),
			&"MicroWarningLabel" if last_day else &"MicroLabel")
	sub.clip_text = true
	row.put(sub, Vector2(44, 20), Vector2(150, 11))
	texts.append(sub)
	var key := TextureRect.new()
	key.texture = load(KEY_ICON_PATH) as Texture2D
	key.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	key.stretch_mode = TextureRect.STRETCH_SCALE
	var price := MenuScreen.make_label(str(int(held.get("price", 0))), &"GoldLabel")
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var fee := MenuScreen.make_label("FEE PAID %d" % int(held.get("fee", 0)), &"MicroLabel")
	fee.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.put(key, Vector2(0, 3), Vector2(16, 16))
	row.put(price, Vector2(0, 3), Vector2(36, 15))
	row.put(fee, Vector2(0, 20), Vector2(60, 11))
	# On the last day the Renew button takes the space: the row shows the price only (board 12).
	fee.visible = not last_day
	row.set_meta(&"right", [key, price, fee])
	row.set_meta(&"texts", texts)
	if last_day:
		var renew := MenuScreen.make_button("Renew · %d" % int(held.get("fee", 0)), &"ActionButton", "N")
		renew.confirmed.connect(func() -> void:
			select_reserved(index)
			renew_selected())
		row.put(renew, Vector2(0, 7), renew.get_combined_minimum_size())
		renew.mouse_filter = Control.MOUSE_FILTER_STOP
		row.set_meta(&"renew", renew)
	row.pressed.connect(func() -> void: select_reserved(index))
	row.activated.connect(func() -> void:
		select_reserved(index)
		buy_selected())
	MarketScreen._on_accept(row, buy_selected)
	return row


# The Details' second button: [Reserve · fee R] on a good (step 2), [Cancel Del] on a reservation, hidden otherwise.
func _refresh_second_button(profile: PlayerProfile, good: MarketGood, held: Dictionary) -> void:
	var market := DB.config.market if DB.config != null else null
	_second_button.visible = false
	if profile == null or market == null or not market.has_step(2):
		return
	if not held.is_empty():
		_second_button.visible = true
		_second_button.disabled = false
		_second_button.text = "Cancel"
		_second_button.key_hint = "Del"
		_second_button.theme_type_variation = &"ActionButton"
	elif good != null:
		_second_button.visible = true
		var fee := PriceBook.fee(good.price, market)
		var why := ""
		if MarketState.goods_bought(profile).has(good.slot):
			why = "Sold out"
		elif MarketState.is_reserved(profile, good.item.id):
			why = "Reserved"
		elif MarketState.reserved(profile).size() >= market.reserve_slots:
			why = "%d of %d reserved" % [market.reserve_slots, market.reserve_slots]
		_second_button.disabled = not why.is_empty()
		_second_button.text = why if not why.is_empty() else "Reserve · %d" % fee
		_second_button.key_hint = "" if not why.is_empty() else "R"
		_second_button.theme_type_variation = &"PrimaryButton" if why.is_empty() and good.price > profile.gold \
				else &"ActionButton"
	_second_button.refresh_size()


func _refresh_sell(profile: PlayerProfile) -> void:
	_all_rows.clear()
	if profile != null:
		_all_rows = SaveManager.market_sellable(profile.name, today_key())
	var keys := {}
	for row: Dictionary in _all_rows:
		keys[_mark_key(row)] = true
	for key: Variant in _marks.keys():
		if not keys.has(key):
			_marks.erase(key)
	var bag_used := 0
	var stash_used := 0
	if profile != null:
		bag_used = profile.bag.size()
		stash_used = SaveManager.stash_records().size()
	_rows.clear()
	for row: Dictionary in _all_rows:
		if _filter == FILTER_ALL or (_filter == FILTER_BAG) == (row["source"] == MarketOps.SOURCE_BAG):
			_rows.append(row)
	_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["each"]) != int(b["each"]):
			return int(a["each"]) > int(b["each"])
		return (a["def"] as ItemDef).display_name < (b["def"] as ItemDef).display_name)
	_row = clampi(_row, 0, maxi(0, _rows.size() - 1))
	# DECISIONS HL16: the save's stash capacity, the vault's slots included.
	var slot_limits := SaveManager.limits()
	var labels := ["All %d" % _all_rows.size(), "Bag %d/%d" % [bag_used, slot_limits.bag_slots],
		"Stash %d/%d · shared" % [stash_used, slot_limits.stash_slots]]
	for i: int in 3:
		_filters[i].text = labels[i]
		_filters[i].theme_type_variation = &"PrimaryButton" if i == _filter else &"ActionButton"
		_filters[i].refresh_size()
	for row: GuildRow in _sell_rows:
		MarketScreen._drop(row)
	_sell_rows.clear()
	var hero := profile.name if profile != null else ""
	for i: int in _rows.size():
		_sell_rows.append(_sell_row(_rows[i], i, hero))
	_empty.visible = _rows.is_empty()
	_empty.text = MarketText.empty_sell(_filter)
	_size_sell_rows()
	_refresh_sale(profile)


func _sell_row(data: Dictionary, index: int, hero: String) -> GuildRow:
	var def := data["def"] as ItemDef
	var key := _mark_key(data)
	var marked := _marks.has(key)
	var row := GuildRow.new(&"MarketRow", Vector2(0, SELL_ROW))
	row.key = key
	row.button_pressed = index == _row
	var box := TextureRect.new()
	box.texture = UiGlyphs.texture(&"checkbox_on" if marked else &"checkbox_off")
	box.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	if marked:
		box.modulate = UiPalette.ACCENT
	row.put(box, Vector2(4, 10), Vector2(11, 11))
	var icon := TextureRect.new()
	icon.texture = def.icon
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.put(icon, Vector2(18, 0), Vector2(32, 32))
	var item_name := MenuScreen.make_label(def.display_name, &"BodyLabel")
	item_name.add_theme_color_override(&"font_color", ItemText.rarity_color(def, DB.config))
	item_name.clip_text = true
	row.put(item_name, Vector2(56, 2), Vector2(146, 15))
	var sub := MenuScreen.make_label("%s · %s%s" % [Enums.rarity_name(int(def.rarity)).to_upper(),
			MarketText.category_word(def), MarketText.props_subline(def)], &"MicroLabel")
	sub.clip_text = true
	row.put(sub, Vector2(56, 18), Vector2(146, 11))
	row.put(MenuScreen.make_label(String(data["source"]), &"MutedLabel"), Vector2(206, 8), Vector2(40, 15))
	var count := int(data["count"])
	var amount_text := str(count)
	if marked and count > 1 and index == _row:
		amount_text = "‹ %d of %d ›" % [int(_marks[key]), count]
	elif marked and int(_marks[key]) < count:
		amount_text = "%d of %d" % [int(_marks[key]), count]
	row.put(MenuScreen.make_label(amount_text, &"BodyLabel"), Vector2(252, 8), Vector2(62, 15))
	var each := MenuScreen.make_label(str(int(data["each"])), &"GoldLabel")
	each.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.put(each, Vector2(316, 8), Vector2(32, 15))
	# DECISIONS UL4 as amended: the price behind the coin, 2 px before its digits.
	var coin := StatIcons.rect(StatIcons.GOLD)
	if coin != null:
		var digits := each.get_theme_font(&"font").get_string_size(each.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				each.get_theme_font_size(&"font_size")).x
		row.put(coin, Vector2(348.0 - ceilf(digits) - 2.0 - StatIcons.SIZE, 8), Vector2(StatIcons.SIZE, StatIcons.SIZE))
	var note := MarketText.sell_note(data, _stock, hero)
	if not note[0].is_empty():
		var label := MenuScreen.make_label(note[0], StringName(note[1]))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.set_meta(&"note", true)
		row.put(label, Vector2(354, 8), Vector2(0, 15))
	row.pressed.connect(func() -> void:
		_row = index
		_apply_row_selection())
	row.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and click.position.x < 18:
			row.accept_event()
			toggle_mark(index))
	MarketScreen._on_accept(row, sell_marked)
	_list_box.add_child(row)
	return row


func _refresh_sale(profile: PlayerProfile) -> void:
	MarketScreen._clear(_sale_box)
	if profile == null:
		_sell_button.disabled = true
		return
	var count := 0
	var total := 0
	var lines: Array[Array] = []
	for row: Dictionary in _all_rows:
		var key := _mark_key(row)
		if not _marks.has(key):
			continue
		var n := int(_marks[key])
		count += n
		total += n * int(row["each"])
		var def := row["def"] as ItemDef
		lines.append(["%s ×%d" % [def.display_name, n] if n > 1 else def.display_name, str(n * int(row["each"]))])
	_section(_sale_box, "THIS SALE · %d ITEM%s" % [count, "" if count == 1 else "S"])
	for line: Array in lines:
		_line(_sale_box, str(line[0]), str(line[1]), &"GoldLabel", &"BodyLabel", true)
	_line(_sale_box, "Total", "+%d" % total, &"SuccessLabel", &"BodyLabel", true)
	_section(_sale_box, "YOUR GOLD")
	_line(_sale_box, "Treasury", "%d » %d" % [profile.gold, profile.gold + total], &"GoldLabel", &"BodyLabel", true)
	var payroll := SaveManager.market_payroll(profile.name)
	if payroll >= 0:
		_line(_sale_box, "Next payroll · the last party", str(payroll), &"WarningLabel", &"BodyLabel", true)
		var after := profile.gold + total - payroll
		_line(_sale_box, "Left after the payroll", str(after) if after >= 0 else "short by %d" % -after,
				&"SuccessLabel" if after >= 0 else &"DangerLabel", &"BodyLabel", true)
		# Step 2: the first reservation the sale still leaves out of reach after the payroll (UI_DESIGN 14.6).
		for held: Dictionary in MarketState.reserved(profile):
			var price := int(held.get("price", 0))
			if maxi(0, after) >= price:
				continue
			var def := DB.item(StringName(str(held.get("item", ""))))
			var item_name := def.display_name if def != null else "?"
			_line(_sale_box, "%s · reserved" % item_name, str(price), &"GoldLabel", &"BodyLabel", true)
			_sale_box.add_child(MenuScreen.make_label("%d SHORT OF THE %s AFTER THE PAYROLL" % [price - maxi(0, after),
					item_name.to_upper()], &"MicroWarningLabel"))
			break
	_section(_sale_box, "SOLD TODAY · BUY BACK AT THE PRICE YOU GOT" if _sale_width >= 296 else "SOLD TODAY · BUY BACK")
	var sold := MarketState.sold_today(profile)
	if sold.is_empty():
		_sale_box.add_child(MenuScreen.make_label("Nothing sold today.", &"MutedLabel"))
	else:
		var chosen := clampi(_sold_index, 0, sold.size() - 1)
		for i: int in sold.size():
			_sale_box.add_child(_sold_row(sold[i], i, i == chosen))
		_sale_box.add_child(MenuScreen.make_label("GONE WHEN THE STOCK CHANGES", &"MicroLabel"))
	_sell_button.disabled = count == 0
	_sell_button.text = "Sell %d · +%d" % [count, total] if count > 0 else "Mark something to sell"
	_sell_button.refresh_size()
	_size_sold_rows()


func _sold_row(line: Dictionary, index: int, chosen: bool) -> GuildRow:
	var def := DB.item(StringName(str(line["item"])))
	var row := GuildRow.new(&"MarketRow", Vector2(0, SOLD_ROW))
	row.key = str(index)
	row.button_pressed = chosen and _sold_index >= 0
	row.focus_mode = Control.FOCUS_NONE
	var texts: Array[Control] = []
	if def != null:
		row.put(GoodsTile.well(def, DB.config, Vector2(34, 34)), Vector2(0, 0), Vector2(34, 34))
		var item_name := MenuScreen.make_label(def.display_name, &"BodyLabel")
		item_name.add_theme_color_override(&"font_color", ItemText.rarity_color(def, DB.config))
		item_name.clip_text = true
		item_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.put(item_name, Vector2(40, 2), Vector2(130, 15))
		texts.append(item_name)
	var count := int(line["count"])
	var sub := ("SOLD FOR %d" % int(line["price"])) if count == 1 else ("%d SOLD FOR %d EACH" % [count,
			int(line["price"])])
	var sub_label := MenuScreen.make_label(sub, &"MicroLabel")
	sub_label.clip_text = true
	row.put(sub_label, Vector2(40, 19), Vector2(130, 11))
	texts.append(sub_label)
	row.set_meta(&"texts", texts)
	var button := MenuScreen.make_button("Buy back · %d" % (count * int(line["price"])), &"ActionButton",
			"B" if chosen else "")
	button.confirmed.connect(func() -> void:
		_sold_index = index
		buy_back_selected())
	row.put(button, Vector2(0, 6), button.get_combined_minimum_size())
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	row.set_meta(&"button", button)
	row.pressed.connect(func() -> void: select_sold(index))
	return row


# --- Layout --------------------------------------------------------------------------------------------------------


func _layout_buy(area: Vector2, compact: bool, bw: int) -> void:
	var side := 232 if bw >= MenuScreen.MENU_BLOCK_WIDTH else 200
	var goods_x := side + 8
	var details_x := goods_x + GOODS_WIDTH + 8
	var supplies_height := 216 if compact else 252
	MenuScreen.place(_supplies, Vector2.ZERO, Vector2(side, supplies_height))
	_layout_head(_supplies_head, side)
	MenuScreen.place(_supply_box, Vector2(6, 23), Vector2(side - 12, SUPPLY_ROW * _supply_rows.size()))
	for row: GuildRow in _supply_rows:
		row.custom_minimum_size = Vector2(side - 12, SUPPLY_ROW)
		for part: Control in row.get_meta(&"right", []):
			MenuScreen.place(part, Vector2(side - 12 - 4 - 40, part.position.y), Vector2(40, part.size.y))
		var coin_parts: Array = row.get_meta(&"coin", [])
		if coin_parts.size() == 2:
			var price_label := coin_parts[1] as Label
			var digits := ceilf(price_label.get_theme_font(&"font").get_string_size(price_label.text,
					HORIZONTAL_ALIGNMENT_LEFT, -1, price_label.get_theme_font_size(&"font_size")).x)
			MenuScreen.place(coin_parts[0] as Control, Vector2(side - 12 - 4 - digits - 2 - StatIcons.SIZE, 5),
					Vector2(StatIcons.SIZE, StatIcons.SIZE))
		for part: Control in row.get_meta(&"middle", []):
			part.size.x = side - 12 - 44 - 44
	_supplies_foot.visible = not compact
	MenuScreen.place(_supplies_foot, Vector2(6, 23 + SUPPLY_ROW * _supply_rows.size() + 4), Vector2(side - 12, 11))
	_odds.visible = not compact
	_explainer.visible = not compact
	MenuScreen.place(_odds, Vector2(0, 258), Vector2(side, 68))
	MenuScreen.place(_odds_lines, Vector2(6, 6), Vector2(side - 12, 56))
	_refresh_odds_lines(side - 12)
	MenuScreen.place(_explainer, Vector2(0, 334), Vector2(side, 45))
	# Step 2: the goods keep two rows (252) and the Reserved shelf takes the rest of the column (UI_DESIGN 14.4).
	var goods_height := 252.0 if _reserved.visible else area.y
	MenuScreen.place(_goods, Vector2(goods_x, 0), Vector2(GOODS_WIDTH, goods_height))
	_layout_head(_goods_head, GOODS_WIDTH)
	MenuScreen.place(_goods_scroll, Vector2(7, 23), Vector2(GOODS_WIDTH - 14, goods_height - 29))
	var reserved_height := area.y - goods_height - 6
	MenuScreen.place(_reserved, Vector2(goods_x, goods_height + 6), Vector2(GOODS_WIDTH, maxf(0.0, reserved_height)))
	_layout_head(_reserved_head, GOODS_WIDTH)
	var shelf := maxf(0.0, reserved_height - 29)
	# A shelf too short for two rows (the compact canvas) shows one whole row and scrolls, never a row cut in half.
	if shelf >= RESERVED_ROW and shelf < 2 * RESERVED_ROW:
		shelf = RESERVED_ROW
	MenuScreen.place(_reserved_scroll, Vector2(7, 23), Vector2(GOODS_WIDTH - 14, shelf))
	_reserved_box.custom_minimum_size = Vector2(GOODS_WIDTH - 14 - 8, 0)
	var row_width := GOODS_WIDTH - 14 - 8
	for row: GuildRow in _reserved_rows:
		row.custom_minimum_size = Vector2(row_width, RESERVED_ROW)
		var right := row_width - 4
		var parts: Array = row.get_meta(&"right", [])
		if parts.size() == 3:
			var price := parts[1] as Label
			var price_width := price.get_combined_minimum_size().x
			MenuScreen.place(price, Vector2(right - price_width, 3), Vector2(price_width, 15))
			MenuScreen.place(parts[0] as Control, Vector2(right - price_width - 18, 2), Vector2(16, 16))
			MenuScreen.place(parts[2] as Control, Vector2(right - 70, 20), Vector2(70, 11))
			right -= int(price_width) + 22
		if row.has_meta(&"renew"):
			var renew := row.get_meta(&"renew") as PixelButton
			var renew_size := renew.get_combined_minimum_size()
			MenuScreen.place(renew, Vector2(right - renew_size.x, 7), Vector2(renew_size.x, 19))
			right -= int(renew_size.x) + 4
		for part: Control in row.get_meta(&"texts", []):
			part.size.x = maxf(24.0, right - 44)
	var details_width := maxi(160, int(area.x) - details_x)
	MenuScreen.place(_details, Vector2(details_x, 0), Vector2(details_width, area.y))
	var button := _buy_button.get_combined_minimum_size()
	MenuScreen.place(_buy_button, Vector2(details_width - 10 - button.x, area.y - 8 - 21), Vector2(button.x, 21))
	var second := _second_button.get_combined_minimum_size()
	var buttons_height := 21.0
	# Side by side when both fit the panel, else the second button above the first (the compact Details, 200 wide).
	if not _second_button.visible or button.x + 6 + second.x <= details_width - 20:
		MenuScreen.place(_second_button, Vector2(details_width - 10 - button.x - 6 - second.x, area.y - 8 - 21),
				Vector2(second.x, 21))
	else:
		MenuScreen.place(_second_button, Vector2(details_width - 10 - second.x, area.y - 8 - 21 - 25),
				Vector2(second.x, 21))
		buttons_height += 25
	MenuScreen.place(_details_scroll, Vector2(10, 8), Vector2(details_width - 20, area.y - 8 - buttons_height - 8 - 6))
	_details_box.custom_minimum_size = Vector2(details_width - 20 - 8, 0)


func _layout_sell(area: Vector2, compact: bool, bw: int) -> void:
	var sale_width := 296 if bw >= MenuScreen.MENU_BLOCK_WIDTH else 240
	var list_width := int(area.x) - sale_width - 8
	MenuScreen.place(_list, Vector2.ZERO, Vector2(list_width, area.y))
	var x := 7.0
	for chip: PixelButton in _filters:
		var chip_size := chip.get_combined_minimum_size()
		MenuScreen.place(chip, Vector2(x, 6), Vector2(chip_size.x, 17))
		x += chip_size.x + 3
	var sort_size := _sort_note.get_combined_minimum_size()
	_sort_note.visible = x + 8 + sort_size.x < list_width - 7
	MenuScreen.place(_sort_note, Vector2(list_width - 7 - sort_size.x, 9), sort_size)
	MenuScreen.place(_list_head, Vector2(7, 27), Vector2(list_width - 14, 15))
	for label: Node in _list_head.get_children():
		var header := label as Label
		if header.text == "NOTE":
			header.position.x = list_width - 14 - 4 - header.get_combined_minimum_size().x
		elif header.text == "EACH":
			header.position.x = 348 - header.get_combined_minimum_size().x
	var foot := 0 if compact else 15
	_footnote.text = "WORN GEAR ISN'T LISTED." if compact else \
			"WORN GEAR ISN'T LISTED: UNEQUIP IT FIRST, ON A MEMBER'S SHEET OR IN THE CHARACTER WINDOW."
	MenuScreen.place(_footnote, Vector2(7, area.y - 6 - 11), Vector2(list_width - 14, 11))
	MenuScreen.place(_list_scroll, Vector2(7, 44), Vector2(list_width - 14, area.y - 44 - 6 - foot - 11))
	_list_width = list_width
	_sale_width = sale_width
	_size_sell_rows()
	MenuScreen.place(_empty, Vector2(7, 44), Vector2(list_width - 14, area.y - 70))
	MenuScreen.place(_sale, Vector2(list_width + 8, 0), Vector2(sale_width, area.y))
	var button := _sell_button.get_combined_minimum_size()
	MenuScreen.place(_sell_button, Vector2(sale_width - 10 - button.x, area.y - 8 - 21), Vector2(button.x, 21))
	var note_height := 0 if compact else 30
	_sale_note.visible = not compact
	MenuScreen.place(_sale_note, Vector2(10, area.y - 8 - 21 - 6 - note_height), Vector2(sale_width - 20, note_height))
	MenuScreen.place(_sale_scroll, Vector2(10, 8), Vector2(sale_width - 20, area.y - 8 - 21 - 6 - note_height - 14))
	_sale_box.custom_minimum_size = Vector2(sale_width - 20 - 8, 0)
	_size_sold_rows()


# The Sell list's rows across the list's width, their notes filling the space after the price (UI_DESIGN 14.6); run
# after every rebuild, which happens on each mark, not only on a layout.
func _size_sell_rows() -> void:
	for row: GuildRow in _sell_rows:
		row.custom_minimum_size = Vector2(_list_width - 14 - 8, SELL_ROW)
		for child: Node in row.get_children():
			if child.has_meta(&"note"):
				MenuScreen.place(child as Control, Vector2(354, 8), Vector2(maxi(0, _list_width - 14 - 8 - 4 - 354), 15))


# The Sold today rows: the Buy back button at the right, the name and its line clipped before it.
func _size_sold_rows() -> void:
	for child: Node in _sale_box.get_children():
		var row := child as GuildRow
		if row == null or not row.has_meta(&"button"):
			continue
		row.custom_minimum_size = Vector2(_sale_width - 28, SOLD_ROW)
		var button_node := row.get_meta(&"button") as PixelButton
		var bs := button_node.get_combined_minimum_size()
		var button_x := _sale_width - 28 - int(bs.x)
		MenuScreen.place(button_node, Vector2(button_x, 6), Vector2(bs.x, 21))
		for part: Control in row.get_meta(&"texts", []):
			part.size.x = maxi(24, button_x - 44)


func _layout_head(head: Control, width: int) -> void:
	MenuScreen.place(head, Vector2(6, 6), Vector2(width - 12, 13))
	var title := head.get_child(0) as Label
	var note := head.get_child(1) as Label
	MenuScreen.place(title, Vector2.ZERO, title.get_combined_minimum_size())
	var note_size := note.get_combined_minimum_size()
	note.visible = title.get_combined_minimum_size().x + 8 + note_size.x <= width - 12
	MenuScreen.place(note, Vector2(width - 12 - note_size.x, 1), note_size)
	MenuScreen.place(head.get_child(2) as Control, Vector2(0, 12), Vector2(width - 12, 1))


func _refresh_odds_lines(width: int) -> void:
	# fix/menu-open-stall: every layout asks; the lines read only the rarity weights and the width.
	var key: Array = [DB.config.rules.rarity_weights, width]
	if key == _odds_key:
		return
	_odds_key = key
	while _odds_lines.get_child_count() > 2:
		var child := _odds_lines.get_child(2)
		_odds_lines.remove_child(child)
		child.queue_free()
	var weights := DB.config.rules.rarity_weights
	_odds_bar.weights = weights
	_odds_bar.custom_minimum_size = Vector2(width, 8)
	var total := 0.0
	for w: float in weights:
		total += w
	var parts: Array[Array] = []
	for r: int in weights.size():
		var percent := roundi(100.0 * weights[r] / total) if total > 0.0 else 0
		parts.append([Enums.rarity_name(r) + (" none yet" if percent == 0 else " %d%%" % percent), r, percent == 0])
	for split: Array in [parts.slice(0, 2), parts.slice(2)]:
		var line := HBoxContainer.new()
		line.add_theme_constant_override(&"separation", 0)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i: int in split.size():
			if i > 0:
				line.add_child(MenuScreen.make_label(" · ", &"MutedLabel"))
			var part: Array = split[i]
			var label := MenuScreen.make_label(str(part[0]), &"DimLabel" if bool(part[2]) else &"BodyLabel")
			if not bool(part[2]):
				label.add_theme_color_override(&"font_color", DB.config.rarity.color_for(int(part[1])))
			line.add_child(label)
		_odds_lines.add_child(line)


# --- Selection -----------------------------------------------------------------------------------------------------


func _arrow(keycode: Key) -> bool:
	if _tab == TAB_SMITH:
		if keycode == KEY_UP or keycode == KEY_DOWN:
			_smith.move(1 if keycode == KEY_DOWN else -1)
		return true
	if _tab == TAB_SELL:
		if keycode == KEY_UP or keycode == KEY_DOWN:
			if _rows.is_empty():
				return true
			_row = clampi(_row + (1 if keycode == KEY_DOWN else -1), 0, _rows.size() - 1)
			_apply_row_selection()
			return true
		var row := _selected_row()
		if not row.is_empty() and _marks.has(_mark_key(row)):
			_step_amount(1 if keycode == KEY_RIGHT else -1)
		return true
	if _shelf == SHELF_SUPPLIES:
		match keycode:
			KEY_UP:
				select_supply(maxi(0, _supply_index - 1))
			KEY_DOWN:
				select_supply(mini(_supply_rows.size() - 1, _supply_index + 1))
			KEY_LEFT:
				_step_amount(-1)
			KEY_RIGHT:
				if _amount < _supply_left():
					_step_amount(1)
				else:
					_move_to_goods()
		return true
	if _shelf == SHELF_RESERVED:
		match keycode:
			KEY_UP:
				if _reserved_index > 0:
					select_reserved(_reserved_index - 1)
				else:
					_move_to_goods()
			KEY_DOWN:
				select_reserved(_reserved_index + 1)
			KEY_LEFT:
				select_supply(_supply_index)
		return true
	if _stock == null or _stock.goods.is_empty():
		return true
	var index := _good_index()
	var columns := _goods_grid.columns
	if keycode == KEY_DOWN and index + columns >= _stock.goods.size() and not _reserved_rows.is_empty():
		select_reserved(0)
		return true
	match keycode:
		KEY_LEFT:
			if index % columns == 0:
				select_supply(_supply_index)
			else:
				select_good(_stock.goods[index - 1].slot)
		KEY_RIGHT:
			if index + 1 < _stock.goods.size() and (index + 1) % columns != 0:
				select_good(_stock.goods[index + 1].slot)
		KEY_UP:
			if index - columns >= 0:
				select_good(_stock.goods[index - columns].slot)
		KEY_DOWN:
			if index + columns < _stock.goods.size():
				select_good(_stock.goods[index + columns].slot)
	return true


func _move_to_goods() -> void:
	if _stock != null and not _stock.goods.is_empty():
		select_good(_stock.goods[0].slot if _stock.good_at(_good_slot) == null else _good_slot)


func _good_index() -> int:
	if _stock == null:
		return 0
	for i: int in _stock.goods.size():
		if _stock.goods[i].slot == _good_slot:
			return i
	return 0


func _step_amount(delta: int) -> void:
	if _tab == TAB_SELL:
		var row := _selected_row()
		if row.is_empty():
			return
		var key := _mark_key(row)
		var current := int(_marks.get(key, 0))
		if current == 0:
			_marks[key] = 1 if delta > 0 else int(row["count"])
		else:
			_marks[key] = clampi(current + delta, 1, int(row["count"]))
		_refresh_sell(_profile())
		return
	if _shelf == SHELF_SUPPLIES:
		set_amount(_amount + delta)


func _after_select() -> void:
	var profile := _profile()
	for tile: GoodsTile in _tiles:
		tile.set_pressed_no_signal(_shelf == SHELF_GOODS and tile.slot == _good_slot)
	_refresh_supplies(profile)
	_refresh_reserved(profile)
	_refresh_details(profile)
	layout()
	var focus := default_focus()
	if focus != null and is_visible_in_tree():
		focus.grab_focus()
		if focus is GoodsTile:
			keep_in_view(_goods_scroll, focus)
		elif _reserved_rows.has(focus):
			keep_in_view(_reserved_scroll, focus)


func _apply_row_selection() -> void:
	_refresh_sell(_profile())
	layout()
	if _row < _sell_rows.size() and is_visible_in_tree():
		_sell_rows[_row].grab_focus()
		keep_in_view(_list_scroll, _sell_rows[_row])


# The shown tab (its page built if the last refresh left it), its hints, the header's note and the news chips;
# [param profile] is the selected character as just read (null reads it).
func _apply_view(profile: PlayerProfile = null) -> void:
	var read := profile if profile != null else _profile()
	if _stale.has(_tab):
		_build_page(_tab, read)
	_buy.visible = _tab == TAB_BUY
	_sell.visible = _tab == TAB_SELL
	_smith.visible = _tab == TAB_SMITH
	if _tabs.current_tab != _tab:
		_tabs.set_current_tab(_tab)
	_hints.text = HINTS_DAY if _tab == TAB_BUY and _stock != null and _stock.news_on else HINTS[_tab]
	_refresh_note(read)
	_refresh_news()


# fix/menu-open-stall: builds tab [param tab]'s page (Sell's list and sale, the Smith's list) from [param profile] (the
# save as just read); Buy's is built by every refresh.
func _build_page(tab: int, profile: PlayerProfile) -> void:
	_stale.erase(tab)
	if tab == TAB_SELL:
		_refresh_sell(profile)
	elif tab == TAB_SMITH:
		_refresh_smith(profile)


# fix/menu-open-stall: builds tab [param tab]'s page when the last refresh left it to build, before it is read.
func _ensure_page(tab: int) -> void:
	if _stale.has(tab):
		_build_page(tab, _profile())


# The selected reservation, or an empty dictionary.
func _reservation() -> Dictionary:
	var held := MarketState.reserved(_profile())
	return held[_reserved_index] if _reserved_index >= 0 and _reserved_index < held.size() else {}


func _selected_row() -> Dictionary:
	return _rows[_row] if _row >= 0 and _row < _rows.size() else {}


func _supply() -> SupplyDef:
	if _stock == null:
		return null
	var rows: Array[SupplyDef] = []
	rows.append_array(_stock.supplies)
	rows.append_array(_stock.closed)
	return rows[_supply_index] if _supply_index >= 0 and _supply_index < rows.size() else null


func _supply_left() -> int:
	var supply := _supply()
	if supply == null or _stock == null or not _stock.supplies.has(supply):
		return 0
	return MarketState.supplies_left(_profile(), supply)


func _tile(slot: int) -> GoodsTile:
	for tile: GoodsTile in _tiles:
		if tile.slot == slot:
			return tile
	return null


static func _mark_key(row: Dictionary) -> String:
	return "%s:%d" % [row.get("source", ""), int(row.get("slot", -1))]


# --- Helpers -------------------------------------------------------------------------------------------------------


func _details_head(def: ItemDef, reserved: bool = false) -> Control:
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(GoodsTile.well(def, DB.config, Vector2(68, 68)))
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 1)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := MenuScreen.make_label(def.display_name, &"HeadingLabel")
	title.add_theme_color_override(&"font_color", ItemText.rarity_color(def, DB.config))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title)
	var kind := MenuScreen.make_label(ItemTooltips.subtitle(def), &"MicroLabel")
	kind.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(kind)
	var summary := MenuScreen.make_label(ItemText.summary(def), &"BodyLabel")
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(summary)
	var chip: Label = null
	if reserved:
		chip = MenuScreen.make_label("RESERVED · PRICE LOCKED", &"BadgeDaily")
	elif int(def.rarity) >= Enums.Rarity.EPIC:
		chip = MenuScreen.make_label("AN EPIC: ABOUT 1 DAY IN 5", &"BadgeEpic")
	head.add_child(column)
	if chip == null:
		return head
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	# A narrow Details panel (BW below 864) has no room for the chip beside the 68-px well: it goes under the head.
	if content_block().y >= MenuScreen.MENU_BLOCK_WIDTH:
		column.add_child(chip)
		return head
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override(&"separation", 2)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(head)
	stack.add_child(chip)
	return stack


func _details_section(title: String) -> void:
	_section(_details_box, title)


func _section(box: VBoxContainer, title: String) -> void:
	var header := MenuScreen.make_label(title, &"SectionHeader")
	header.clip_text = true
	box.add_child(header)


## Amended (2026-11-14, DECISIONS UL4 as amended, the user's second list): with [param coin] the value is a gold amount
## and stands behind the gold coin.
func _line(box: VBoxContainer, label: String, value: String, value_variation: StringName,
		label_variation: StringName = &"BodyLabel", coin: bool = false) -> void:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left := MenuScreen.make_label(label, label_variation)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.clip_text = true
	left.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(left)
	if not value.is_empty():
		var shown := MenuScreen.make_label(value, value_variation)
		if coin:
			var picture := StatIcons.rect(StatIcons.GOLD)
			if picture != null:
				picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				line.add_child(picture)
		line.add_child(shown)
	box.add_child(line)


func _profile() -> PlayerProfile:
	if main_menu == null:
		return null
	var profile_name := main_menu.selected_profile_name()
	return SaveManager.get_profile(profile_name) if not profile_name.is_empty() else null


func _date() -> Dictionary:
	if main_menu != null and main_menu.clock != null:
		return main_menu.clock.current_date()
	return Time.get_date_dict_from_system(true)


func _seconds_left() -> int:
	return main_menu.clock.seconds_to_next_daily() if main_menu != null and main_menu.clock != null else 0


func _refuse(reason: String, tone: StringName = MenuText.TONE_WARNING) -> String:
	Overlay.toast(reason, tone)
	Audio.play(&"ui_error")
	return reason


func _tick() -> void:
	if not is_visible_in_tree():
		return
	if _stock != null and today_key() > _stock.date_key:
		var profile := _profile()
		if profile != null:
			SaveManager.market_settle(profile.name, today_key())
		refresh()
		return
	_refresh_note(_profile())
	layout()


## Addition (DECISIONS UL3, UL4; UI_DESIGN 40.3, 40.4): [param label] behind icon [param icon_name] (StatIcons: a stat's,
## an element's, the gold coin, the scrap cog) in a row of the GapRow variation, the label filling the rest; the label
## alone without an icon. For the panels' plain lines (the smith's NOW lines, the prices, the treasury and the scrap).
static func with_icon(label: Label, icon_name: String) -> Control:
	var picture := StatIcons.rect(icon_name)
	if picture == null:
		return label
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(picture)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


# Takes [param node] out of its parent at once (a rebuilt list must not lay out its old rows for a frame), then frees it.
static func _drop(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.queue_free()


# Enter on a focused tile or row runs [param action] instead of the button's own press (UI_DESIGN 14.4, 14.6).
static func _on_accept(control: Control, action: Callable) -> void:
	control.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventKey and event.is_action_pressed(&"ui_accept", false, true):
			control.accept_event()
			action.call())


static func _clear(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


static func _box_texts(box: Container) -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in box.get_children():
		if child is Label:
			out.append((child as Label).text)
		elif child is HBoxContainer:
			var parts := PackedStringArray()
			for part: Node in child.get_children():
				if part is Label:
					parts.append((part as Label).text)
				elif part is RichTextLabel:
					parts.append(StatIcons.plain((part as RichTextLabel).get_parsed_text()))
			out.append(": ".join(parts))
		elif child is GuildRow:
			var parts := PackedStringArray()
			for part: Node in child.get_children():
				if part is Label:
					parts.append((part as Label).text)
			out.append(" · ".join(parts))
	return out


func _on_profiles_changed() -> void:
	if is_inside_tree() and is_visible_in_tree() and not Overlay.has_modal():
		refresh()


# The odds bar (UI_DESIGN 14.4): the rarity weights as one 8-px stacked bar in the rarity colours (data colours).
class _OddsBar extends Control:
	var weights: PackedFloat64Array = PackedFloat64Array():
		set(value):
			weights = value
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var total := 0.0
		for w: float in weights:
			total += maxf(0.0, w)
		if total <= 0.0:
			return
		var x := 0.0
		for r: int in weights.size():
			var w := size.x * maxf(0.0, weights[r]) / total
			if w > 0.0:
				draw_rect(Rect2(floorf(x), 0, ceilf(w), size.y), DB.config.rarity.color_for(r))
			x += w
