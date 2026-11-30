class_name TradeSession
extends RefCounted
## The trade session (GDD §4.2, §13.6 "Panel rules", §18.5 "Traders"; DD's stash rule): opening a trader's panel is the
## trader's 1-turn act (PoiAction.Act.TRADE through [method begin]) and starts a session; inside it buying, selling,
## buying back and the rumor are free commands ([method buy_ware], [method buy_supply], [method sell],
## [method buy_back], [method buy_rumor]); Esc closes only the window ([method close_window]) and reopening it while
## still adjacent is free ([method reopen]); the session ends when a round ends with the hero not adjacent to the
## trader ([method end_if_away], WorldSession's step 8), and its "Sold this visit" strip clears with it. Turn actions
## (equip, drink, eat) stay legal while it is open. Every ware's item level is re-evaluated each time the panel opens.
##
## The commands return "" or the player-facing refusal (no state changes on a refusal) and record their log lines,
## and a rumor's Intel gain, in run.recorder; WorldSession flushes them to the log after a free command. One session
## per run. Run state, never saved. The POIs module (B5) owns it.

## Refusal: a command without an open session.
const NO_SESSION_REASON := "Open a trader's stall first."
## Refusal: the purse is short; "%d" is the gold missing (DD's Market words).
const NO_GOLD_REASON := "Not enough gold: you need %d more."
## Refusal: the bag cannot take the item.
const NO_ROOM_REASON := "Make room in your bag first."
## Refusal: a sold ware or an empty supply row.
const SOLD_OUT_REASON := "Sold out."
## Refusal: an item the trader does not trade (gold, quest items); "%s" is the trader's name.
const REFUSED_REASON := "%s won't take that."
## Refusal: an empty slot or row.
const NOTHING_REASON := "There is nothing there."
## Refusal: the trader's one rumor was bought; "%s" is its name.
const NO_RUMOR_REASON := "%s has no more rumors."
## Refusal: reopening the panel away from the trader.
const AWAY_REASON := "Stand next to the trader first."
## Sale warning (never a refusal): the last healing item in the bag.
const LAST_HEAL_WARNING := "Your last healing item."
## Sale warning (never a refusal): an item bound to the hotbar; "%d" is its key.
const HOTBAR_WARNING := "On your hotbar (key %d)."
## Log line of a purchase: the item, the price.
const BOUGHT_LINE := "You buy %s for %d gold."
## Log line of a sale: the items, the gold received.
const SOLD_LINE := "You sell %s for %d gold."
## Log line of a buyback: the items, the price.
const BOUGHT_BACK_LINE := "You buy back %s for %d gold."
## Log line of a rumor: the trader's name, the rumor line.
const RUMOR_LINE := "%s leans in: \"%s\""

## The trader of the open session (null: none).
var trader: TraderState
## True while the panel's window is open (Esc closes the window, not the session).
var window_open: bool = false
## This visit's sales, newest first, at most TraderDef.buyback_size: [code]{def: ItemDef, count: int, price: int}[/code]
## (price = what the trader paid for the whole entry).
var sold_this_visit: Array[Dictionary] = []
## The hero level the wares were last shown at.
var shown_level: int = 0
## Lair Intel (the rumor; null: none).
var intel: LairIntel
## The map memory (the trader's "new wares" dot; null: none).
var markers: MapMarkers
## B2's gear roll (TraderStock's roller signature; invalid: the base as it is).
var gear_roller: Callable = Callable()
## The hotbar key of an item ([code]func(def: ItemDef) -> int[/code], -1 for none; invalid: no hotbar warning).
var hotbar_key_of: Callable = Callable()
## Bumped on every change (the panel redraws).
var revision: int = 0


## True while a session is open (window or not).
func is_active() -> bool:
	return trader != null


## True while a session is open with the trader prop [param entity_id].
func is_with(entity_id: int) -> bool:
	return trader != null and trader.entity_id == entity_id


## Starts a session with [param state] (the trader's 1-turn act): the panel opens, the wares are shown at the hero's
## level, the strip is empty, the trader's "new wares" dot clears, and its opening line is logged ("Marta spreads out
## her wares.").
func begin(run: RunSession, state: TraderState) -> void:
	trader = state
	window_open = true
	sold_this_visit.clear()
	_refresh(run)
	if markers != null and markers.has_marker(state.entity_id):
		markers.set_new_wares(state.entity_id, false)
	var line := state.trader.open_line if state.trader != null else ""
	if not line.is_empty() and run != null and run.recorder != null:
		run.recorder.emit(VisualEvent.log_line(HuntText.format(line, state.tokens()), VisualEvent.TONE_INFO))
	revision += 1


## Free: reopens the window of the running session while the hero still stands next to its trader (the wares are
## re-evaluated at the hero's level); "" or a reason.
func reopen(run: RunSession) -> String:
	if trader == null:
		return NO_SESSION_REASON
	if not _adjacent(run):
		return AWAY_REASON
	window_open = true
	_refresh(run)
	if markers != null and markers.has_marker(trader.entity_id):
		markers.set_new_wares(trader.entity_id, false)
	revision += 1
	return ""


## Free: Esc closes the window; the session goes on.
func close_window() -> void:
	if window_open:
		window_open = false
		revision += 1


## Ends the session (window and strip); idempotent.
func end() -> void:
	if trader == null and not window_open:
		return
	trader = null
	window_open = false
	sold_this_visit.clear()
	revision += 1


## Step 8 of a round: ends the session when the hero is no longer next to its trader (walking away closes it). True
## when it ended now (the UI closes the panel).
func end_if_away(run: RunSession) -> bool:
	if trader == null:
		return false
	if _adjacent(run):
		return false
	end()
	return true


## Free: buys the ware in [param slot] at its shown price; "" or a refusal ("Not enough gold: you need 3 more.",
## "Make room in your bag first.", "Sold out.").
func buy_ware(run: RunSession, slot: int) -> String:
	var reason := ware_reason(run, slot)
	if not reason.is_empty():
		return reason
	var ware := trader.stock.ware_at(slot)
	run.player.purse -= ware.price
	run.player.inventory.add(ware.item, 1)
	ware.sold = true
	_log(run, BOUGHT_LINE % [ItemPiles.item_name(ware.item), ware.price], VisualEvent.TONE_LOOT)
	revision += 1
	return ""


## Why the ware in [param slot] cannot be bought now; "".
func ware_reason(run: RunSession, slot: int) -> String:
	var reason := _session_reason(run)
	if not reason.is_empty():
		return reason
	var ware := trader.stock.ware_at(slot) if trader.stock != null else null
	if ware == null or ware.item == null:
		return NOTHING_REASON
	if ware.sold:
		return SOLD_OUT_REASON
	if run.player.purse < ware.price:
		return NO_GOLD_REASON % (ware.price - run.player.purse)
	if run.player.inventory.room_for(ware.item) < 1:
		return NO_ROOM_REASON
	return ""


## Free: buys one of supply row [param row] at its fixed price; "" or a refusal.
func buy_supply(run: RunSession, row: int) -> String:
	var reason := supply_reason(run, row)
	if not reason.is_empty():
		return reason
	var supply := trader.stock.supply_at(row)
	run.player.purse -= supply.price
	trader.stock.supply_left[row] -= 1
	run.player.inventory.add(supply.item, 1)
	_log(run, BOUGHT_LINE % [ItemPiles.item_name(supply.item), supply.price], VisualEvent.TONE_LOOT)
	revision += 1
	return ""


## Why one of supply row [param row] cannot be bought now; "".
func supply_reason(run: RunSession, row: int) -> String:
	var reason := _session_reason(run)
	if not reason.is_empty():
		return reason
	var supply := trader.stock.supply_at(row) if trader.stock != null else null
	if supply == null or supply.item == null:
		return NOTHING_REASON
	if trader.stock.supply_count(row) <= 0:
		return SOLD_OUT_REASON
	if run.player.purse < supply.price:
		return NO_GOLD_REASON % (supply.price - run.player.purse)
	if run.player.inventory.room_for(supply.item) < 1:
		return NO_ROOM_REASON
	return ""


## Free: sells [param count] of the bag stack in [param bag_slot] (all of it when [param count] < 1) for
## PriceBook.trader_sell_price each; the sale enters "Sold this visit"; "" or a refusal ("Marta won't take that." for
## gold and quest items). The warnings of [method sale_warnings] never refuse.
func sell(run: RunSession, bag_slot: int, count: int = 1) -> String:
	var reason := sell_reason(run, bag_slot)
	if not reason.is_empty():
		return reason
	var bag := run.player.inventory
	var stack := bag.stack_at(bag_slot)
	var amount := stack.count if count < 1 else mini(count, stack.count)
	var def := stack.def
	var each := PriceBook.trader_sell_price(def, trader.trader)
	bag.remove_from(bag_slot, amount)
	var paid := each * amount
	run.player.purse += paid
	sold_this_visit.push_front({"def": def, "count": amount, "price": paid})
	var cap := trader.trader.buyback_size if trader.trader != null else 10
	while sold_this_visit.size() > maxi(1, cap):
		sold_this_visit.pop_back()
	var what := ItemPiles.entry_text(def, amount)
	_log(run, SOLD_LINE % [what, paid], VisualEvent.TONE_LOOT)
	revision += 1
	return ""


## Why the bag stack in [param bag_slot] cannot be sold now; "".
func sell_reason(run: RunSession, bag_slot: int) -> String:
	var reason := _session_reason(run)
	if not reason.is_empty():
		return reason
	var stack := run.player.inventory.stack_at(bag_slot)
	if stack == null or stack.def == null:
		return NOTHING_REASON
	if PriceBook.trader_sell_price(stack.def, trader.trader) <= 0:
		return REFUSED_REASON % trader.trader_name
	return ""


## The warnings of selling the bag stack in [param bag_slot] (they never refuse): "On your hotbar (key 9)." for an item
## bound to the hotbar, else "Your last healing item." for the last healing item in the bag.
func sale_warnings(run: RunSession, bag_slot: int) -> PackedStringArray:
	var out := PackedStringArray()
	if run == null or run.player == null or run.player.inventory == null:
		return out
	var stack := run.player.inventory.stack_at(bag_slot)
	if stack == null or stack.def == null:
		return out
	var key := int(hotbar_key_of.call(stack.def)) if hotbar_key_of.is_valid() else -1
	if key >= 0:
		out.append(HOTBAR_WARNING % key)
	elif is_healing(stack.def):
		var heals := 0
		for other: ItemStack in run.player.inventory.stacks():
			if is_healing(other.def):
				heals += other.count
		if heals <= stack.count:
			out.append(LAST_HEAL_WARNING)
	return out


## Free: buys back "Sold this visit" entry [param index] at the price received; "" or a refusal.
func buy_back(run: RunSession, index: int) -> String:
	var reason := _session_reason(run)
	if not reason.is_empty():
		return reason
	if index < 0 or index >= sold_this_visit.size():
		return NOTHING_REASON
	var entry := sold_this_visit[index]
	var def: ItemDef = entry["def"]
	var count: int = entry["count"]
	var price: int = entry["price"]
	if run.player.purse < price:
		return NO_GOLD_REASON % (price - run.player.purse)
	if run.player.inventory.room_for(def) < count:
		return NO_ROOM_REASON
	run.player.purse -= price
	run.player.inventory.add(def, count)
	sold_this_visit.remove_at(index)
	_log(run, BOUGHT_BACK_LINE % [ItemPiles.entry_text(def, count), price], VisualEvent.TONE_LOOT)
	revision += 1
	return ""


## Free: buys the trader's rumor (TraderDef.rumor_price, +1 Lair Intel, the trader speaks the line of the new level);
## "" or a refusal. Not sold at Intel 3, once per trader.
func buy_rumor(run: RunSession) -> String:
	var reason := rumor_reason(run)
	if not reason.is_empty():
		return reason
	var price := trader.trader.rumor_price if trader.trader != null else 40
	run.player.purse -= price
	trader.stock.rumor_sold = true
	var round_index := run.turns.round_index if run.turns != null else 0
	if intel != null:
		intel.gain(run, LairIntel.SOURCE_RUMOR, round_index)
		var line := intel.rumor_line(run.current_floor, trader.cell)
		if not line.is_empty():
			_log(run, RUMOR_LINE % [trader.trader_name, line], VisualEvent.TONE_INFO)
	revision += 1
	return ""


## Why the rumor cannot be bought now: sold already, Intel 3 (the row reads TraderDef.rumor_done_line), the purse; "".
func rumor_reason(run: RunSession) -> String:
	var reason := _session_reason(run)
	if not reason.is_empty():
		return reason
	if trader.stock == null or trader.stock.rumor_sold:
		return NO_RUMOR_REASON % trader.trader_name
	if intel != null and intel.level >= LairIntel.MAX_LEVEL:
		var done := trader.trader.rumor_done_line if trader.trader != null else ""
		return done if not done.is_empty() else NO_RUMOR_REASON % trader.trader_name
	var price := trader.trader.rumor_price if trader.trader != null else 40
	if run.player.purse < price:
		return NO_GOLD_REASON % (price - run.player.purse)
	return ""


## The panel's data (GDD §13.6, §15): [code]{title, name, purse, wares: Array[{slot, item, price, level, sold, favored,
## reason}], supplies: Array[{row, item, price, left, reason}], rumor: {price, available, text, reason}, sold:
## sold_this_visit}[/code]; empty without a session.
func view(run: RunSession) -> Dictionary:
	if trader == null or trader.stock == null:
		return {}
	var wares: Array[Dictionary] = []
	for ware: TraderWare in trader.stock.wares:
		wares.append({"slot": ware.slot, "item": ware.item, "price": ware.price, "level": ware.shown_level,
			"sold": ware.sold, "favored": ware.favored, "reason": ware_reason(run, ware.slot)})
	var supplies: Array[Dictionary] = []
	for row: int in trader.stock.supply_left.size():
		var supply := trader.stock.supply_at(row)
		supplies.append({"row": row, "item": supply.item if supply != null else null,
			"price": supply.price if supply != null else 0, "left": trader.stock.supply_count(row),
			"reason": supply_reason(run, row)})
	var at_max := intel != null and intel.level >= LairIntel.MAX_LEVEL
	var rumor := {"price": trader.trader.rumor_price if trader.trader != null else 40,
		"available": not trader.stock.rumor_sold and not at_max,
		"text": trader.trader.rumor_done_line if at_max and trader.trader != null else "",
		"reason": rumor_reason(run)}
	return {"title": trader.window_title(), "name": trader.trader_name,
		"purse": run.player.purse if run != null and run.player != null else 0, "wares": wares,
		"supplies": supplies, "rumor": rumor, "sold": sold_this_visit.duplicate()}


## True when [param def] is a healing item (DD's market_ops.is_healing: its use is a pure self-heal that restores HP).
static func is_healing(def: ItemDef) -> bool:
	if def == null:
		return false
	var skill := ItemUse.use_skill_of(def)
	return skill != null and ItemUse.is_pure_self_heal(skill) and ItemUse.restores_health(skill)


func _refresh(run: RunSession) -> void:
	if trader == null or trader.stock == null:
		return
	shown_level = maxi(1, run.player.level) if run != null and run.player != null else 1
	trader.stock.refresh(shown_level, gear_roller)


func _session_reason(run: RunSession) -> String:
	if trader == null:
		return NO_SESSION_REASON
	if run == null or run.player == null or run.player.inventory == null:
		return NO_SESSION_REASON
	return ""


func _adjacent(run: RunSession) -> bool:
	return trader != null and run != null and run.player != null and run.player.is_alive() \
			and Dir8.chebyshev(run.player.cell, trader.cell) <= 1


func _log(run: RunSession, line: String, tone: StringName) -> void:
	if run != null and run.recorder != null:
		run.recorder.emit(VisualEvent.log_line(line, tone))
