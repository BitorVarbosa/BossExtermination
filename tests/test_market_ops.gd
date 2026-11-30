extends TestCase
## The Market's commands (roadmap milestone 2, slice 2; DECISIONS MK5, MK8-MK10, MK14, MK17; ARCHITECTURE §21.4,
## §21.5): buying a good and supplies from the treasury into the bag then the stash, the refusals (gold, room, sold out,
## the alchemist away), selling from the bag and the stash with Sold today, buyback at the price got, the sellable
## list and its warnings, and SaveService writing each command at once, never during a run, nothing changed on a
## refusal.

## The Market's day in these tests (a Thursday: the alchemist is in).
const DAY := 20261119

var _store: MemoryFileStore
var _service: SaveService
var _market: MarketRules
var _limits: InventoryLimits
var _stock: MarketStock


func before_each() -> void:
	_market = DB.config.market
	_limits = DB.config.limits
	_stock = MarketStock.roll(_market, DB.config.rules.rarity_weights, DAY)
	_store = MemoryFileStore.new()
	_service = SaveService.new(_store)
	_service.def_resolver = DB.get_def
	_service.reload()
	var profile := PlayerProfile.create("Ana", "body.human_f", false, "2026-11-19")
	profile.gold = 500
	assert_eq(_service.create_profile(profile), "")


func after_each() -> void:
	_service = null
	_store = null


func _profile(gold: int, bag: Array = []) -> PlayerProfile:
	var profile := PlayerProfile.create("Bo", "", false, "")
	profile.gold = gold
	profile.bag.assign(bag)
	MarketState.settle(profile, DAY)
	return profile


static func _count(records: Array, item_id: String) -> int:
	var total := 0
	for record: Variant in records:
		if typeof(record) == TYPE_DICTIONARY and str((record as Dictionary).get("item", "")) == item_id:
			total += int((record as Dictionary).get("count", 1))
	return total


static func _full(item_id: String, slots: int) -> Array:
	var records: Array = []
	for i: int in slots:
		records.append({"slot": i, "item": item_id, "count": 1})
	return records


func test_buying_a_good() -> void:
	var good := _stock.goods[0]
	var profile := _profile(good.price + 5)
	var outcome := MarketOps.buy_good(profile, [], _stock, good.slot, DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(profile.gold, 5)
	assert_eq(int(outcome["gold"]), -good.price)
	assert_eq(_count(profile.bag, String(good.item.id)), 1, "into the bag")
	assert_eq(int(outcome["stashed"]), 0)
	assert_eq(MarketState.goods_bought(profile), [good.slot] as Array[int], "SOLD for this profile")
	assert_eq(int(profile.market["purchases"]), good.price, "the ledger's spending")
	var again := MarketOps.buy_good(profile, [], _stock, good.slot, DB.get_def, _limits)
	assert_eq(str(again["reason"]), MarketOps.BOUGHT_REASON, "one copy each")


func test_a_good_too_dear_or_without_room_is_refused() -> void:
	var good := _stock.goods[1]
	var poor := _profile(good.price - 3)
	var outcome := MarketOps.buy_good(poor, [], _stock, good.slot, DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "Not enough gold: you need 3 more.")
	assert_eq(poor.gold, good.price - 3, "nothing changed")
	assert_eq(MarketState.goods_bought(poor), [] as Array[int])
	var full := _profile(999, _full("it.dagger", _limits.bag_slots))
	var stash := _full("it.helm", _limits.stash_slots)
	outcome = MarketOps.buy_good(full, stash, _stock, good.slot, DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), MarketOps.NO_ROOM_REASON)
	assert_eq(full.gold, 999)
	var stash_room := _full("it.helm", _limits.stash_slots - 1)
	outcome = MarketOps.buy_good(full, stash_room, _stock, good.slot, DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(int(outcome["stashed"]), 1, "the bag is full: it went to the stash")
	assert_eq(_count(outcome["stash"], String(good.item.id)), 1)
	assert_eq(MarketOps.buy_good(full, [], _stock, 42, DB.get_def, _limits)["reason"], MarketOps.NOT_ON_SHELF_REASON)


func test_buying_supplies_up_to_the_days_stock() -> void:
	var profile := _profile(200)
	var outcome := MarketOps.buy_supply(profile, [], _stock, &"it.heal", 4, DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(profile.gold, 200 - 48)
	assert_eq(_count(profile.bag, "it.heal"), 4)
	var row := _stock.supply_of(&"it.heal")
	assert_eq(MarketState.supplies_left(profile, row), 2)
	assert_eq(MarketOps.buy_supply(profile, [], _stock, &"it.heal", 3, DB.get_def, _limits)["reason"],
		"Only 2 left today.")
	assert_eq(str(MarketOps.buy_supply(profile, [], _stock, &"it.heal", 2, DB.get_def, _limits)["reason"]), "")
	assert_eq(MarketOps.buy_supply(profile, [], _stock, &"it.heal", 1, DB.get_def, _limits)["reason"],
		MarketOps.SOLD_OUT_REASON)
	assert_eq(MarketOps.buy_supply(profile, [], _stock, &"it.heal", 0, DB.get_def, _limits)["reason"],
		MarketOps.AMOUNT_REASON)
	assert_eq(str(MarketOps.buy_supply(profile, [], _stock, &"it.respec2", 1, DB.get_def, _limits)["reason"]), "",
		"the alchemist is in on Thursdays")
	var friday := MarketStock.roll(_market, DB.config.rules.rarity_weights, 20261120)
	var other := _profile(200)
	MarketState.settle(other, 20261120)
	assert_eq(MarketOps.buy_supply(other, [], friday, &"it.respec2", 1, DB.get_def, _limits)["reason"],
		"The alchemist is back on Monday.")


func test_selling_from_the_bag_and_the_stash() -> void:
	var profile := _profile(10, [{"slot": 0, "item": "it.axe", "count": 1}, {"slot": 1, "item": "it.gem", "count": 3},
		{"slot": 2, "item": "item.gold", "count": 5}])
	var stash := [{"slot": 0, "item": "it.boots", "count": 1}]
	var lines := [{"source": "bag", "slot": 0, "count": 0}, {"source": "bag", "slot": 1, "count": 2},
		{"source": "stash", "slot": 0, "count": 1}]
	var outcome := MarketOps.sell(profile, stash, _stock, lines, DB.get_def, _limits, _market)
	assert_eq(str(outcome["reason"]), "")
	var boots := PriceBook.sell_price(DB.item(&"it.boots"), _stock, _market)
	assert_eq(boots, 4, "40 % of 14 on an armourers' fair day (-15 %)")
	assert_eq(int(outcome["gold"]), 42 + 80 + boots, "40 % of 105, the Gemstone's full value twice, the boots")
	assert_eq(profile.gold, 10 + 122 + boots)
	assert_eq(_count(profile.bag, "it.axe"), 0)
	assert_eq(_count(profile.bag, "it.gem"), 1, "part of a stack")
	assert_eq(_count(outcome["stash"], "it.boots"), 0, "the shared stash pays the profile that sells")
	assert_eq(MarketState.sold_today(profile), [{"item": "it.axe", "count": 1, "price": 42},
		{"item": "it.gem", "count": 2, "price": 40},
		{"item": "it.boots", "count": 1, "price": boots}] as Array[Dictionary])
	assert_eq(int(profile.market["sales"]), 122 + boots)
	var gold := MarketOps.sell(profile, [], _stock, [{"source": "bag", "slot": 2, "count": 1}], DB.get_def, _limits,
		_market)
	assert_eq(str(gold["reason"]), MarketOps.NOT_TRADED_REASON, "gold is not traded")
	var twice := MarketOps.sell(profile, [], _stock, [{"source": "bag", "slot": 1, "count": 1},
		{"source": "bag", "slot": 1, "count": 1}], DB.get_def, _limits, _market)
	assert_eq(str(twice["reason"]), MarketOps.NOTHING_THERE_REASON)
	assert_eq(_count(profile.bag, "it.gem"), 1, "nothing changed on a refusal")
	assert_eq(MarketOps.sell(profile, [], _stock, [], DB.get_def, _limits, _market)["reason"],
		MarketOps.NOTHING_MARKED_REASON)


func test_same_sales_share_a_line_and_buy_back_undoes_them() -> void:
	var profile := _profile(0, [{"slot": 0, "item": "it.bread", "count": 4}, {"slot": 1, "item": "it.bread", "count": 3}])
	MarketOps.sell(profile, [], _stock, [{"source": "bag", "slot": 0, "count": 0}], DB.get_def, _limits, _market)
	MarketOps.sell(profile, [], _stock, [{"source": "bag", "slot": 1, "count": 2}], DB.get_def, _limits, _market)
	assert_eq(MarketState.sold_today(profile), [{"item": "it.bread", "count": 6, "price": 1}] as Array[Dictionary])
	assert_eq(profile.gold, 6)
	var outcome := MarketOps.buy_back(profile, [], 0, 2, DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(profile.gold, 4, "at the price it was sold for")
	assert_eq(_count(profile.bag, "it.bread"), 3)
	assert_eq(int(MarketState.sold_today(profile)[0]["count"]), 4)
	assert_eq(str(MarketOps.buy_back(profile, [], 0, 0, DB.get_def, _limits)["reason"]), "", "the whole line")
	assert_eq(MarketState.sold_today(profile), [] as Array[Dictionary])
	assert_eq(profile.gold, 0)
	assert_eq(int(profile.market["purchases"]), 6, "a buyback counts as spending")
	assert_eq(MarketOps.buy_back(profile, [], 0, 1, DB.get_def, _limits)["reason"], MarketOps.NO_SALE_REASON)


func test_the_sellable_list_and_its_warnings() -> void:
	var profile := _profile(0, [{"slot": 0, "item": "it.heal", "count": 2}, {"slot": 3, "item": "it.longsword",
		"count": 1}, {"slot": 4, "item": "item.gold", "count": 9}, {"slot": 5, "item": "it.scrollfire", "count": 1}])
	profile.equipment.assign([{"slot": "right_hand", "item": "item.sword"}])
	profile.prefs = {"hotbar": [null, null, {"kind": "item", "id": "it.scrollfire"}]}
	var stash := [{"slot": 7, "item": "it.gem", "count": 1}]
	var rows := MarketOps.sellable(profile, stash, _stock, DB.get_def, _limits, _market)
	var seen: Array = []
	for row: Dictionary in rows:
		seen.append([String(row["source"]), int(row["slot"]), String((row["def"] as ItemDef).id), int(row["count"]),
			int(row["each"]), str(row["warning"])])
	assert_eq(seen, [["bag", 0, "it.heal", 2, 4, "last_heal"], ["bag", 3, "it.longsword", 1, 19, ""],
		["bag", 5, "it.scrollfire", 1, 7, "hotbar:2"], ["stash", 7, "it.gem", 1, 40, ""]],
		"bag first; gold and worn gear left out; the warnings (MK10)")


func test_the_save_writes_each_command_at_once() -> void:
	var good := _stock.goods[2]
	var outcome := _service.market_buy_good("Ana", _stock, good.slot, _limits)
	assert_eq(str(outcome["reason"]), "")
	var stored := _service.get_profile("Ana")
	assert_eq(stored.gold, 500 - good.price)
	assert_eq(MarketState.goods_bought(stored), [good.slot] as Array[int])
	var reloaded := SaveService.new(_store)
	reloaded.def_resolver = DB.get_def
	reloaded.reload()
	assert_eq(reloaded.get_profile("Ana").gold, 500 - good.price, "written at once (MK14)")
	assert_eq(reloaded.get_profile("Ana").market["date"], "20261119")
	var refused := _service.market_buy_good("Ana", _stock, good.slot, _limits)
	assert_eq(str(refused["reason"]), MarketOps.BOUGHT_REASON)
	assert_eq(_service.get_profile("Ana").gold, 500 - good.price, "nothing changed on a refusal")
	var sale := _service.market_sell("Ana", _stock, [{"source": "bag", "slot": 0, "count": 1}], _limits, _market)
	assert_eq(str(sale["reason"]), "")
	assert_eq(_service.market_buy_back("Ana", _stock, 0, 0, _limits)["reason"], "")
	assert_eq(_service.market_buy_supply("Ana", _stock, &"it.bread", 2, _limits)["reason"], "")
	var held_back := MarketStock.roll(_market, DB.config.rules.rarity_weights, 20261118)
	assert_eq(_service.market_buy_good("Ana", held_back, 0, _limits)["reason"], SaveService.MARKET_MOVED_REASON,
		"a stock of another date than the profile's")
	assert_eq(_service.begin_run_marker("Ana", false, "daily"), "")
	assert_eq(_service.market_buy_supply("Ana", _stock, &"it.bread", 1, _limits)["reason"],
		SaveService.IN_RUN_REASON, "never during a run")
	_service.end_run_marker()


func test_settling_writes_only_when_the_date_moves() -> void:
	assert_eq(_service.market_settle("Ana", DAY), [] as Array[Dictionary])
	assert_eq(_service.get_profile("Ana").market["date"], "20261119", "the first date is written")
	_service.market_buy_supply("Ana", _stock, &"it.bread", 1, _limits)
	assert_eq(_service.market_settle("Ana", DAY - 2), [] as Array[Dictionary], "a clock set back moves nothing")
	assert_false((_service.get_profile("Ana").market["supplies_bought"] as Dictionary).is_empty())
	_service.market_settle("Ana", 20261120)
	assert_true((_service.get_profile("Ana").market["supplies_bought"] as Dictionary).is_empty(), "a new day")
	assert_eq(_service.get_profile("Ana").market["date"], "20261120")
