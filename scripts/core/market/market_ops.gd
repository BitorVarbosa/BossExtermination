class_name MarketOps
extends RefCounted
## The Market's commands (DECISIONS MK5-MK11, MK17; ARCHITECTURE §21.4), pure over a profile and the shared stash's
## records, like RosterOps: buying goods and supplies into the hero's bag then the stash, selling stacks from either,
## buying a sale back, and the list of what can be sold. SaveService runs them on a copy of the document and writes
## the profile and the stash in one write, so a refusal or a failed write changes nothing.
##
## Every command returns [code]{"reason": String, "stash": Array, "gold": int, "stashed": int}[/code]: the refusal ("" on
## success, nothing changed on a refusal), the stash records to write, the treasury's change (negative for spending)
## and how many items went to the stash because the bag was full. The caller settles the profile to the stock's date
## first (MarketState.settle). Never instantiated.

## The bag and the stash as sources of a sale (RosterOps' keys).
const SOURCE_BAG := &"bag"
const SOURCE_STASH := &"stash"

const NOT_ENOUGH_GOLD := "Not enough gold: you need %d more."
const NO_ROOM_REASON := "Make room in the bag or the stash first."
const SOLD_OUT_REASON := "Sold out today: back tomorrow."
const NOT_ON_SHELF_REASON := "That is not on the shelf today."
const BOUGHT_REASON := "You already bought that today."
const RESERVED_TODAY_REASON := "You reserved that: buy it from the Reserved shelf."
const CLOSED_REASON := "The alchemist is back on %s."
const ONLY_LEFT_REASON := "Only %d left today."
const AMOUNT_REASON := "Choose how many first."
const NOTHING_MARKED_REASON := "Mark something to sell first."
const NOTHING_THERE_REASON := "There is nothing there."
const NOT_TRADED_REASON := "The Market doesn't trade that."
const NO_SALE_REASON := "There is nothing to buy back."
const UNKNOWN_ITEM_REASON := "That item no longer exists."
const NOT_YET_REASON := "Reservations come with the Market's next step."
const ALREADY_RESERVED_REASON := "You already reserved that."
const RESERVE_FULL_REASON := "All %d reservations are taken: buy or cancel one first."
const NOT_RESERVED_REASON := "That is not reserved."
const NOT_LAST_DAY_REASON := "A reservation is renewed on its last day."


## Buys the good in [param slot] of [param stock] for [param profile] (MK6, MK8): one copy into the bag, else the stash.
static func buy_good(profile: PlayerProfile, stash_records: Array, stock: MarketStock, slot: int, resolve: Callable,
		limits: InventoryLimits) -> Dictionary:
	var outcome := _outcome(stash_records)
	var good := stock.good_at(slot) if stock != null else null
	if profile == null or good == null:
		outcome["reason"] = NOT_ON_SHELF_REASON
		return outcome
	if MarketState.goods_bought(profile).has(slot):
		outcome["reason"] = BOUGHT_REASON
		return outcome
	if not MarketState.on_shelf(profile, good, stock.date_key):
		outcome["reason"] = RESERVED_TODAY_REASON
		return outcome
	var reason := _receive(profile, outcome, good.item, 1, good.price, resolve, limits)
	if reason.is_empty():
		var market := MarketState.ensure(profile)
		(market[MarketState.KEY_GOODS] as Array).append(slot)
		(market[MarketState.KEY_GOODS] as Array).sort()
		# DECISIONS UL7: the shelf traded on stays the profile's for the day.
		market[MarketState.KEY_BAND] = stock.band
	outcome["reason"] = reason
	return outcome


## Buys [param count] of the supply [param item_id] open in [param stock] (MK5, MK17): up to the stock left today for
## [param profile], into the bag then the stash, all or nothing.
static func buy_supply(profile: PlayerProfile, stash_records: Array, stock: MarketStock, item_id: StringName,
		count: int, resolve: Callable, limits: InventoryLimits) -> Dictionary:
	var outcome := _outcome(stash_records)
	var row := stock.supply_of(item_id) if stock != null else null
	if profile == null or row == null:
		outcome["reason"] = _closed_reason(stock, item_id)
		return outcome
	if count <= 0:
		outcome["reason"] = AMOUNT_REASON
		return outcome
	var left := MarketState.supplies_left(profile, row)
	if left <= 0:
		outcome["reason"] = SOLD_OUT_REASON
		return outcome
	if count > left:
		outcome["reason"] = ONLY_LEFT_REASON % left
		return outcome
	var reason := _receive(profile, outcome, row.item, count, row.price * count, resolve, limits)
	if reason.is_empty():
		var bought: Dictionary = MarketState.ensure(profile)[MarketState.KEY_SUPPLIES]
		bought[String(item_id)] = int(bought.get(String(item_id), 0)) + count
	outcome["reason"] = reason
	return outcome


## Sells [param lines] (each [code]{"source": "bag" | "stash", "slot": int, "count": int}[/code]; a count of 0 or
## less sells the whole stack, more than the stack sells the stack) at today's prices (MK9): the treasury gains the
## total, each line joins Sold today (MK17), and the sales total grows (MK12). All or nothing.
static func sell(profile: PlayerProfile, stash_records: Array, stock: MarketStock, lines: Array, resolve: Callable,
		limits: InventoryLimits, market: MarketRules) -> Dictionary:
	var outcome := _outcome(stash_records)
	if profile == null or lines.is_empty():
		outcome["reason"] = NOTHING_MARKED_REASON
		return outcome
	var room := _rooms(profile, stash_records, resolve, limits)
	var sold: Array[Dictionary] = []
	var total := 0
	var seen := {}
	for value: Variant in lines:
		var line := value as Dictionary
		var source := StringName(str(line.get("source", SOURCE_BAG)))
		var slot := int(line.get("slot", -1))
		var key := "%s:%d" % [source, slot]
		if (source != SOURCE_BAG and source != SOURCE_STASH) or seen.has(key):
			outcome["reason"] = NOTHING_THERE_REASON
			break
		seen[key] = true
		var from: Inventory = room[source]
		var stack := from.stack_at(slot) if slot >= 0 and slot < from.capacity else null
		if stack == null or stack.def == null:
			outcome["reason"] = NOTHING_THERE_REASON
			break
		if not PriceBook.trades(stack.def):
			outcome["reason"] = NOT_TRADED_REASON
			break
		var count := int(line.get("count", 0))
		count = stack.count if count <= 0 else mini(count, stack.count)
		var each := PriceBook.sell_price(stack.def, stock, market)
		sold.append({"item": stack.def.id, "count": count, "price": each, "keys": ItemForge.record_keys(stack.def)})
		total += each * count
		from.remove_from(slot, count)
	if str(outcome["reason"]).is_empty():
		profile.bag.assign(_records_of(room, SOURCE_BAG))
		outcome["stash"] = _records_of(room, SOURCE_STASH)
		profile.gold += total
		outcome["gold"] = total
		for entry: Dictionary in sold:
			MarketState.add_sold(profile, entry["item"], entry["count"], entry["price"], entry["keys"])
		MarketState.add_sale(profile, total)
	_dispose_rooms(room)
	return outcome


## Buys back [param count] of the Sold today line [param index] (0 or less = all of it) at the price it was sold for
## (MK9, MK17), into the bag then the stash, all or nothing; the spending counts as the ledger's purchases (MK12).
static func buy_back(profile: PlayerProfile, stash_records: Array, index: int, count: int, resolve: Callable,
		limits: InventoryLimits) -> Dictionary:
	var outcome := _outcome(stash_records)
	var lines := MarketState.sold_today(profile)
	if profile == null or index < 0 or index >= lines.size():
		outcome["reason"] = NO_SALE_REASON
		return outcome
	var line := lines[index]
	# SM14: the line keeps the sold item's record keys, so the same rolled item comes back.
	var def: ItemDef = ItemForge.from_record(line, resolve)
	if def == null:
		outcome["reason"] = UNKNOWN_ITEM_REASON
		return outcome
	var amount := int(line["count"]) if count <= 0 else mini(count, int(line["count"]))
	var reason := _receive(profile, outcome, def, amount, int(line["price"]) * amount, resolve, limits)
	if reason.is_empty():
		var stored: Array = MarketState.ensure(profile)[MarketState.KEY_SOLD]
		var left := int(line["count"]) - amount
		if left <= 0:
			stored.remove_at(index)
		else:
			(stored[index] as Dictionary)["count"] = left
	outcome["reason"] = reason
	return outcome


## Reserves the good in [param slot] of [param stock] for [param profile] (MK11, MK18): the fee (10 % of its price,
## rounded up, at least 2) is paid at once and never refunded; the good keeps that price for [code]reserve_days[/code]
## market days counting this one and leaves this profile's shelf today. Refused before step 2, for a good bought or
## already reserved, with every reservation slot taken, or without the fee.
static func reserve(profile: PlayerProfile, stock: MarketStock, slot: int, market: MarketRules) -> Dictionary:
	var outcome := _outcome([])
	var good := stock.good_at(slot) if stock != null else null
	if market == null or not market.has_step(2):
		outcome["reason"] = NOT_YET_REASON
		return outcome
	if profile == null or good == null:
		outcome["reason"] = NOT_ON_SHELF_REASON
		return outcome
	if MarketState.goods_bought(profile).has(slot):
		outcome["reason"] = BOUGHT_REASON
		return outcome
	if MarketState.is_reserved(profile, good.item.id):
		outcome["reason"] = ALREADY_RESERVED_REASON
		return outcome
	if MarketState.reserved(profile).size() >= market.reserve_slots:
		outcome["reason"] = RESERVE_FULL_REASON % market.reserve_slots
		return outcome
	var fee := PriceBook.fee(good.price, market)
	if profile.gold < fee:
		outcome["reason"] = NOT_ENOUGH_GOLD % (fee - profile.gold)
		return outcome
	profile.gold -= fee
	MarketState.add_purchase(profile, fee)
	var until := MarketCalendar.add_days(stock.date_key, maxi(1, market.reserve_days) - 1)
	var reservation := {"item": String(good.item.id), "price": good.price, "fee": fee,
		"since": "%08d" % stock.date_key, "until": "%08d" % until}
	# Milestone 22 step 4 (DECISIONS LV32): the reserved good keeps its quality.
	if good.quality > 0:
		reservation[ItemMods.KEY_QUALITY] = good.quality
	(MarketState.ensure(profile)[MarketState.KEY_RESERVED] as Array).append(reservation)
	MarketState.ensure(profile)[MarketState.KEY_BAND] = stock.band
	outcome["gold"] = -fee
	return outcome


## Renews the reservation of [param item_id] on its last day ([param date_key] = its until, MK11, MK18): the same fee
## again, three more days.
static func renew(profile: PlayerProfile, item_id: StringName, date_key: int, market: MarketRules) -> Dictionary:
	var outcome := _outcome([])
	var index := _reservation_index(profile, item_id)
	if index < 0:
		outcome["reason"] = NOT_RESERVED_REASON
		return outcome
	var record: Dictionary = (profile.market[MarketState.KEY_RESERVED] as Array)[index]
	if int(str(record.get("until", "0"))) != date_key:
		outcome["reason"] = NOT_LAST_DAY_REASON
		return outcome
	var fee := int(record.get("fee", 0))
	if profile.gold < fee:
		outcome["reason"] = NOT_ENOUGH_GOLD % (fee - profile.gold)
		return outcome
	profile.gold -= fee
	MarketState.add_purchase(profile, fee)
	record["until"] = "%08d" % MarketCalendar.add_days(date_key, maxi(1, market.reserve_days if market != null else 3))
	outcome["gold"] = -fee
	return outcome


## Cancels the reservation of [param item_id] (MK11): the fee is lost; on the day it was made the good goes back on
## today's shelf (MK18).
static func cancel(profile: PlayerProfile, item_id: StringName) -> Dictionary:
	var outcome := _outcome([])
	var index := _reservation_index(profile, item_id)
	if index < 0:
		outcome["reason"] = NOT_RESERVED_REASON
		return outcome
	(profile.market[MarketState.KEY_RESERVED] as Array).remove_at(index)
	return outcome


## Buys the reserved [param item_id] at its locked price (MK11), into the bag then the stash; the reservation ends.
static func buy_reserved(profile: PlayerProfile, stash_records: Array, item_id: StringName, resolve: Callable,
		limits: InventoryLimits) -> Dictionary:
	var outcome := _outcome(stash_records)
	var index := _reservation_index(profile, item_id)
	if index < 0:
		outcome["reason"] = NOT_RESERVED_REASON
		return outcome
	var record: Dictionary = (profile.market[MarketState.KEY_RESERVED] as Array)[index]
	# Milestone 22 step 4 (DECISIONS LV32): the reserved item at its quality ("q"; absent: Basic).
	var def: ItemDef = ItemForge.from_record({"item": String(item_id), ItemMods.KEY_QUALITY: record.get(
			ItemMods.KEY_QUALITY, 0)}, resolve)
	if def == null:
		outcome["reason"] = UNKNOWN_ITEM_REASON
		return outcome
	var reason := _receive(profile, outcome, def, 1, int(record.get("price", 0)), resolve, limits)
	if reason.is_empty():
		(profile.market[MarketState.KEY_RESERVED] as Array).remove_at(index)
	outcome["reason"] = reason
	return outcome


static func _reservation_index(profile: PlayerProfile, item_id: StringName) -> int:
	if profile == null:
		return -1
	var records: Array = profile.market.get(MarketState.KEY_RESERVED, [])
	for i: int in records.size():
		if str((records[i] as Dictionary).get("item", "")) == String(item_id):
			return i
	return -1


## What [param profile] can sell (MK10): one row per stack of the bag, then of the stash, with
## [code]{"source", "slot", "def", "count", "each", "warning"}[/code] ("each" = what the Market pays for one today;
## "warning" = "hotbar:<key>", "last_heal" or ""); gold and untraded items are left out; worn and belt items are not
## in either.
static func sellable(profile: PlayerProfile, stash_records: Array, stock: MarketStock, resolve: Callable,
		limits: InventoryLimits, market: MarketRules) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if profile == null:
		return rows
	var room := _rooms(profile, stash_records, resolve, limits)
	var heals := 0
	for key: StringName in [SOURCE_BAG, SOURCE_STASH]:
		for stack: ItemStack in (room[key] as Inventory).stacks():
			if stack != null and is_healing(stack.def):
				heals += stack.count
	var bound := hotbar_items(profile)
	for key: StringName in [SOURCE_BAG, SOURCE_STASH]:
		var inventory: Inventory = room[key]
		for slot: int in inventory.capacity:
			var stack := inventory.stack_at(slot)
			if stack == null or not PriceBook.trades(stack.def):
				continue
			var warning := ""
			if bound.has(String(stack.def.id)):
				warning = "hotbar:%d" % int(bound[String(stack.def.id)])
			elif is_healing(stack.def) and heals <= stack.count:
				warning = "last_heal"
			rows.append({"source": key, "slot": slot, "def": stack.def, "count": stack.count,
				"each": PriceBook.sell_price(stack.def, stock, market), "warning": warning})
	_dispose_rooms(room)
	return rows


## Where [param count] of [param def] would go: [code]{"bag": int, "stash": int, "fits": bool}[/code].
## Addition (milestone 22 step 4, DECISIONS LV17, LV20; UI_DESIGN 34.7): why the selected hero of [param profile]
## can't wear [param def] ("Requires level 20."), or "": the hero's level and base attributes between runs
## (Requirements.hero_attributes) against the item's need; "" for an item that is not worn or without gear rules. Buying
## it is allowed.
static func can_wear(profile: PlayerProfile, def: ItemDef, game: GameConfig) -> String:
	if profile == null or def == null or def.equippable() == null or game == null or game.gear == null:
		return ""
	return Requirements.reason(Requirements.hero_attributes(profile, game), maxi(1, profile.level), def, game.gear)


static func room_for(profile: PlayerProfile, stash_records: Array, def: ItemDef, count: int, resolve: Callable,
		limits: InventoryLimits) -> Dictionary:
	var room := _rooms(profile, stash_records, resolve, limits)
	var to_bag := mini(count, (room[SOURCE_BAG] as Inventory).room_for(def))
	var to_stash := mini(count - to_bag, (room[SOURCE_STASH] as Inventory).room_for(def))
	_dispose_rooms(room)
	return {"bag": to_bag, "stash": to_stash, "fits": to_bag + to_stash >= count}


## True when [param def] is a healing consumable (a pure self heal that heals: the potions, the bread).
static func is_healing(def: ItemDef) -> bool:
	var skill := ItemUse.use_skill_of(def)
	return skill != null and ItemUse.is_pure_self_heal(skill) and ItemUse.restores_health(skill)


## The items bound on [param profile]'s hotbar: [code]{item_id: hotbar index}[/code] (the first binding of each).
static func hotbar_items(profile: PlayerProfile) -> Dictionary:
	var out := {}
	var bar: Variant = profile.prefs.get("hotbar", []) if profile != null else []
	if not (bar is Array):
		return out
	for i: int in (bar as Array).size():
		var entry: Variant = bar[i]
		if entry is Dictionary and str((entry as Dictionary).get("kind", "")) == "item":
			var id := str((entry as Dictionary).get("id", ""))
			if not id.is_empty() and not out.has(id):
				out[id] = i
	return out


# Pays [param price] and puts [param count] of [param def] in the bag, then the stash, all or nothing; "" or the
# reason. On success the profile's bag, the outcome's stash, gold and stashed are set and the purchase counted.
static func _receive(profile: PlayerProfile, outcome: Dictionary, def: ItemDef, count: int, price: int,
		resolve: Callable, limits: InventoryLimits) -> String:
	if def == null:
		return UNKNOWN_ITEM_REASON
	if profile.gold < price:
		return NOT_ENOUGH_GOLD % (price - profile.gold)
	var room := _rooms(profile, outcome["stash"], resolve, limits)
	var bag: Inventory = room[SOURCE_BAG]
	var stash: Inventory = room[SOURCE_STASH]
	var to_bag := mini(count, bag.room_for(def))
	if to_bag + stash.room_for(def) < count:
		_dispose_rooms(room)
		return NO_ROOM_REASON
	bag.add(def, to_bag)
	stash.add(def, count - to_bag)
	profile.bag.assign(_records_of(room, SOURCE_BAG))
	outcome["stash"] = _records_of(room, SOURCE_STASH)
	outcome["stashed"] = count - to_bag
	outcome["gold"] = -price
	profile.gold -= price
	MarketState.add_purchase(profile, price)
	_dispose_rooms(room)
	return ""


static func _outcome(stash_records: Array) -> Dictionary:
	return {"reason": "", "stash": stash_records, "gold": 0, "stashed": 0}


static func _closed_reason(stock: MarketStock, item_id: StringName) -> String:
	if stock != null:
		for row: SupplyDef in stock.closed:
			if row.item != null and row.item.id == item_id:
				var next := MarketCalendar.next_open(stock.date_key, row.weekdays)
				return CLOSED_REASON % MarketCalendar.weekday_name(MarketCalendar.weekday(next))
	return NOT_ON_SHELF_REASON


# Scratch inventories of the hero's bag and the stash (RosterOps' shape): unplaced records kept after the placed ones.
static func _rooms(profile: PlayerProfile, stash_records: Array, resolve: Callable, limits: InventoryLimits) -> Dictionary:
	var bag := Inventory.new(limits.bag_slots if limits != null else 25)
	var stash := Inventory.new(limits.stash_slots if limits != null else 50)
	return {SOURCE_BAG: bag, SOURCE_STASH: stash, &"bag_unplaced": bag.from_records(profile.bag, resolve),
		&"stash_unplaced": stash.from_records(stash_records, resolve)}


static func _records_of(room: Dictionary, key: StringName) -> Array[Dictionary]:
	var records := (room[key] as Inventory).to_records()
	records.append_array(room[StringName(String(key) + "_unplaced")])
	return records


static func _dispose_rooms(room: Dictionary) -> void:
	(room[SOURCE_BAG] as Inventory).dispose()
	(room[SOURCE_STASH] as Inventory).dispose()
