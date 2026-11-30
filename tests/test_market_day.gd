extends TestCase
## The Market's day (roadmap milestone 2, slice 4; DECISIONS MK7, MK11, MK12, MK18; ARCHITECTURE §21.4-§21.6): step 2
## switched on (the news moving the goods' prices and what the Market pays, the estate sale's ninth slot), reservations
## (the fee, the locked price, three market days, renewing on the last day, cancelling, buying at the locked price,
## the end and its notice, the slots) through MarketOps and SaveService, and the ledger's Market line.

## Thu 19 Nov 2026 (the mockups' Thursday): news caravan and fair.
const THURSDAY := 20261119

var _store: MemoryFileStore
var _service: SaveService
var _market: MarketRules
var _limits: InventoryLimits
var _weights: PackedFloat64Array


func before_each() -> void:
	_market = DB.config.market
	_limits = DB.config.limits
	_weights = DB.config.rules.rarity_weights
	_store = MemoryFileStore.new()
	_service = SaveService.new(_store)
	_service.def_resolver = DB.get_def
	_service.reload()
	var profile := PlayerProfile.create("Ana", "body.human_f", false, "2026-11-19")
	profile.gold = 1000
	assert_eq(_service.create_profile(profile), "")


func after_each() -> void:
	_service = null
	_store = null


func _stock(day: int) -> MarketStock:
	return MarketStock.roll(_market, _weights, day)


func _profile(gold: int, day: int = THURSDAY) -> PlayerProfile:
	var profile := PlayerProfile.create("Bo", "", false, "")
	profile.gold = gold
	profile.bag.clear()
	MarketState.settle(profile, day)
	return profile


# The first day from [param start] whose news holds [param news_id] (within a year).
func _day_with(news_id: StringName, start: int = 20270101) -> int:
	for i: int in 365:
		var day := MarketCalendar.add_days(start, i)
		for item: MarketNewsDef in _stock(day).news:
			if item.id == news_id:
				return day
	fail("no day with %s" % news_id)
	return start


func test_step_2_is_on() -> void:
	assert_eq(_market.step, 2, "the day's rules are built (MK1)")
	assert_true(_stock(THURSDAY).news_on)


func test_the_news_moves_prices_both_ways() -> void:
	var day := _day_with(&"news.strike")
	var stock := _stock(day)
	assert_eq(stock.news_percent(Enums.ItemCategory.WEAPON) >= 20, true, "a smiths' strike raises weapons")
	assert_eq(PriceBook.sell_price(DB.item(&"it.axe"), stock, _market), floori(105 * 40 * (100 +
			stock.news_percent(Enums.ItemCategory.WEAPON)) / 10000.0), "and what the Market pays")
	assert_eq(stock.news_percent(Enums.ItemCategory.SUPPLY), 0, "supplies ignore the news")
	assert_eq(PriceBook.sell_price(DB.item(&"it.gem"), stock, _market), 40, "valuables too")
	for good: MarketGood in stock.goods:
		assert_eq(good.news_percent, stock.news_percent(good.item.category))
	var caravan := _stock(THURSDAY)
	assert_eq(caravan.news_percent(Enums.ItemCategory.JEWELLERY), -20)
	assert_eq(caravan.news_percent(Enums.ItemCategory.ARMOUR), -15)


func test_the_estate_sale_adds_a_ninth_slot() -> void:
	var day := _day_with(&"news.estate")
	var stock := _stock(day)
	assert_eq(stock.goods.size(), 9)
	var estate := stock.goods[8]
	assert_true(estate.estate)
	assert_eq(estate.slot, 8)
	assert_true(int(estate.item.rarity) >= Enums.Rarity.RARE)
	var ids := {}
	for good: MarketGood in stock.goods:
		assert_false(ids.has(good.item.id), "no duplicates with the ninth slot either")
		ids[good.item.id] = true


func test_reserving_locks_the_price_for_three_days() -> void:
	var stock := _stock(THURSDAY)
	var good := stock.goods[0]
	var profile := _profile(500)
	var outcome := MarketOps.reserve(profile, stock, good.slot, _market)
	assert_eq(str(outcome["reason"]), "")
	var fee := PriceBook.fee(good.price, _market)
	assert_eq(int(outcome["gold"]), -fee)
	assert_eq(profile.gold, 500 - fee, "the fee is paid at once")
	assert_eq(MarketState.reserved(profile), [{"item": String(good.item.id), "price": good.price, "fee": fee,
		"since": "20261119", "until": "20261121"}] as Array[Dictionary], "until Sat 21 Nov (MK11)")
	assert_false(MarketState.on_shelf(profile, good, THURSDAY), "it leaves this profile's shelf today")
	assert_eq(MarketOps.buy_good(profile, [], stock, good.slot, DB.get_def, _limits)["reason"],
		MarketOps.RESERVED_TODAY_REASON)
	assert_eq(MarketOps.reserve(profile, stock, good.slot, _market)["reason"], MarketOps.ALREADY_RESERVED_REASON)
	# Saturday: still reserved, at the Thursday price, whatever Saturday's news says.
	MarketState.settle(profile, 20261121)
	assert_eq(MarketState.reserved(profile).size(), 1)
	var bought := MarketOps.buy_reserved(profile, [], good.item.id, DB.get_def, _limits)
	assert_eq(str(bought["reason"]), "")
	assert_eq(profile.gold, 500 - fee - good.price, "the locked price, the fee never taken off it (M1)")
	assert_eq(MarketState.reserved(profile), [] as Array[Dictionary])
	assert_eq(int(profile.market["purchases"]), fee + good.price)


func test_a_reservation_ends_after_its_last_day() -> void:
	var stock := _stock(THURSDAY)
	var profile := _profile(500)
	MarketOps.reserve(profile, stock, stock.goods[1].slot, _market)
	assert_eq(MarketState.settle(profile, 20261121), [] as Array[Dictionary], "Saturday: still there")
	var ended := MarketState.settle(profile, 20261122)
	assert_eq(ended.size(), 1, "Sunday: it ended, for the main menu's notice")
	assert_eq(ended[0]["item"], String(stock.goods[1].item.id))
	assert_eq(MarketState.reserved(profile), [] as Array[Dictionary])
	MarketOps.reserve(profile, _stock(20261122), _stock(20261122).goods[0].slot, _market)
	assert_eq(MarketState.settle(profile, 20261201).size(), 1, "a jump forward ends it early (MK4)")


func test_renewing_on_the_last_day_and_cancelling() -> void:
	var stock := _stock(THURSDAY)
	var good := stock.goods[2]
	var profile := _profile(500)
	MarketOps.reserve(profile, stock, good.slot, _market)
	var fee := PriceBook.fee(good.price, _market)
	assert_eq(MarketOps.renew(profile, good.item.id, 20261120, _market)["reason"], MarketOps.NOT_LAST_DAY_REASON)
	MarketState.settle(profile, 20261121)
	var renewed := MarketOps.renew(profile, good.item.id, 20261121, _market)
	assert_eq(str(renewed["reason"]), "")
	assert_eq(profile.gold, 500 - 2 * fee, "the same fee again")
	assert_eq(MarketState.reservation(profile, good.item.id)["until"], "20261124", "three more days")
	assert_eq(str(MarketOps.cancel(profile, good.item.id)["reason"]), "")
	assert_eq(profile.gold, 500 - 2 * fee, "a cancel refunds nothing")
	assert_eq(MarketOps.cancel(profile, good.item.id)["reason"], MarketOps.NOT_RESERVED_REASON)


func test_a_cancel_on_the_first_day_puts_the_good_back() -> void:
	var stock := _stock(THURSDAY)
	var good := stock.goods[3]
	var profile := _profile(500)
	MarketOps.reserve(profile, stock, good.slot, _market)
	MarketOps.cancel(profile, good.item.id)
	assert_true(MarketState.on_shelf(profile, good, THURSDAY), "MK18")
	assert_eq(str(MarketOps.buy_good(profile, [], stock, good.slot, DB.get_def, _limits)["reason"]), "")


func test_the_slots_and_the_fee_limit_reservations() -> void:
	var stock := _stock(THURSDAY)
	var profile := _profile(1000)
	for i: int in 3:
		assert_eq(str(MarketOps.reserve(profile, stock, stock.goods[i].slot, _market)["reason"]), "")
	assert_eq(MarketOps.reserve(profile, stock, stock.goods[3].slot, _market)["reason"],
		MarketOps.RESERVE_FULL_REASON % 3)
	var poor := _profile(0)
	var fee := PriceBook.fee(stock.goods[0].price, _market)
	assert_eq(MarketOps.reserve(poor, stock, stock.goods[0].slot, _market)["reason"],
		MarketOps.NOT_ENOUGH_GOLD % fee)
	assert_eq(poor.gold, 0)
	assert_eq(MarketState.reserved(poor), [] as Array[Dictionary])


func test_the_save_writes_reservations_at_once() -> void:
	var stock := _stock(THURSDAY)
	var good := stock.goods[0]
	assert_eq(str(_service.market_reserve("Ana", stock, good.slot, _market)["reason"]), "")
	var reloaded := SaveService.new(_store)
	reloaded.def_resolver = DB.get_def
	reloaded.reload()
	assert_eq(MarketState.reserved(reloaded.get_profile("Ana")).size(), 1, "written at once (MK14)")
	var saturday := _stock(20261121)
	assert_eq(str(_service.market_buy_reserved("Ana", saturday, good.item.id, _limits)["reason"]), "")
	assert_eq(_service.get_profile("Ana").gold, 1000 - PriceBook.fee(good.price, _market) - good.price)
	assert_eq(str(_service.market_reserve("Ana", saturday, saturday.goods[0].slot, _market)["reason"]), "")
	assert_eq(str(_service.market_cancel("Ana", saturday, saturday.goods[0].item.id)["reason"]), "")
	assert_eq(_service.market_renew("Ana", saturday, &"it.nothing", _market)["reason"], MarketOps.NOT_RESERVED_REASON)


func test_the_ledger_takes_the_markets_line() -> void:
	var profile := _profile(100)
	MarketState.add_sale(profile, 155)
	MarketState.add_purchase(profile, 24)
	var e := {"run": 1, "found": 10, "contracts": 0, "wages": 5, "bench": 2, "fees": 0}
	Ledger.append(profile, e)
	var added: Dictionary = profile.ledger[0]
	assert_eq(int(added["sales"]), 155, "MK12: sales are income")
	assert_eq(int(added["purchases"]), 24, "spending counts with the fees")
	assert_eq(Ledger.income(added), 165)
	assert_eq(Ledger.fees(added), 24)
	assert_eq(Ledger.net(added), 165 - 7 - 24)
	assert_eq(int(profile.market["sales"]), 0, "moved into the entry")
	assert_eq(int(profile.market["purchases"]), 0)
	Ledger.append(PlayerProfile.new(), e)
