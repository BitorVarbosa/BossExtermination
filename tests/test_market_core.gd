extends TestCase
## The Market's core (roadmap milestone 2, slice 2; DECISIONS MK4-MK9, MK15; ARCHITECTURE §21.3, §21.4): the content,
## the calendar, a day's stock from the stream market:<day seed> (pinned for two days, the same on every roll, no
## duplicates, the odds over many days, the alchemist's days), the prices (no loop pays) and the date rule.

## The goods of two days, pinned (MarketStock's draw order; change only on purpose): [item id, jitter] per slot.
## Re-pinned for the content update's pools (2026-10-31, milestone 16 step 4, DECISIONS CU16, CU61): the goods pool grew
## from 30 to every weapon, armour piece, jewel and arcana of the tables but the legendaries, so the same draws (the
## same jitters, the same news) pick other goods; with the pool of the code before put back both days printed their old
## pins.
## Re-pinned for milestone 22's spells (2026-11-09, step 5, DECISIONS LV23, LV34, CU17, CU27): the ten manuals join the
## goods pool (appended), so the same draws (the same jitters, the same news) pick other goods; with develop's code and
## data before the step (72571eaa, a scratch export) both days printed their old pins.
const GOLDEN_STOCKS := {
	20261119: [["it.tome_of_vampiric_draining", 102], ["it.staff_of_cold", 92], ["it.quarterstaff", 90],
		["it.steel_hammer", 106], ["it.steel_cutlass", 97], ["it.dagger", 110], ["it.orcish_glaive", 96],
		["it.leather_cap", 94]],
	20261029: [["it.tome_of_freeze", 90], ["it.wand_of_slowing", 108], ["it.staff_of_air", 107], ["it.ringint", 103],
		["it.fine_hammer", 103], ["it.tome_of_searing_ray", 91], ["it.iron_mace", 95], ["it.hatchet", 105]],
}
## The news of the same two days, pinned (drawn from step 1 on, MK15).
const GOLDEN_NEWS := {
	20261119: ["news.caravan", "news.fair"],
	20261029: ["news.tower", "news.fair"],
}
## Days in the odds check.
const DAYS := 1200

var _market: MarketRules
var _weights: PackedFloat64Array


func before_each() -> void:
	_market = DB.config.market
	_weights = DB.config.rules.rarity_weights


func _ids(stock: MarketStock) -> Array:
	var out: Array = []
	for good: MarketGood in stock.goods:
		out.append([String(good.item.id), good.jitter])
	return out


func _news_ids(stock: MarketStock) -> Array:
	var out: Array = []
	for item: MarketNewsDef in stock.news:
		out.append(String(item.id))
	return out


func _step1() -> MarketRules:
	var rules := _market.duplicate() as MarketRules
	rules.step = 1
	return rules


func _step2() -> MarketRules:
	var rules := _market.duplicate() as MarketRules
	rules.step = 2
	return rules


func test_the_market_content_is_loaded() -> void:
	assert_not_null(_market)
	assert_eq(_market.goods_slots, 8)
	# The catalog's goods and the three bows (MK6), then milestone 16's weapons, armour, jewels and arcana in table
	# order, never a Legendary (DECISIONS CU16, CU61).
	assert_true(_market.goods_pool.size() > 30, "the pool grew")
	assert_eq(_market.goods_pool[29].id, &"item.elvenbow", "the port's thirty first")
	for def: ItemDef in _market.goods_pool:
		assert_true([Enums.ItemCategory.WEAPON, Enums.ItemCategory.ARMOUR, Enums.ItemCategory.JEWELLERY,
			Enums.ItemCategory.ARCANA].has(int(def.category)), "%s is a good" % def.id)
		assert_true(String(def.id).begins_with("it.") or def.id in [&"item.shortbow", &"item.longbow",
			&"item.elvenbow"], "%s: catalog, bows or the tables' bases" % def.id)
		assert_ne(def.rarity, Enums.Rarity.LEGENDARY, "%s: the Market never stocks a Legendary" % def.id)
	var rows := []
	for row: SupplyDef in _market.supplies:
		rows.append([String(row.item.id), row.price, row.stock, Array(row.weekdays)])
	assert_eq(rows, [["it.heal", 12, 6, []], ["it.bread", 3, 10, []], ["it.scrollfire", 18, 3, []],
		["it.scrollfrost", 18, 3, []], ["it.respec2", 60, 2, [1, 4]]], "MK5's rows")
	var news := {}
	for item: MarketNewsDef in _market.news:
		news[String(item.id)] = [item.weight, item.percent, Array(item.categories), item.extra_slot]
	assert_eq(news.size(), 8)
	assert_eq(news["news.quiet"], [30.0, 0, [], false])
	assert_eq(news["news.strike"], [10.0, 20, [Enums.ItemCategory.WEAPON], false])
	assert_eq(news["news.caravan"], [10.0, -20, [Enums.ItemCategory.JEWELLERY], false])
	assert_eq(news["news.fair"], [10.0, -15, [Enums.ItemCategory.ARMOUR], false])
	assert_eq(news["news.tower"], [10.0, 25, [Enums.ItemCategory.ARCANA], false])
	assert_eq(news["news.war"], [10.0, 15, [Enums.ItemCategory.WEAPON, Enums.ItemCategory.ARMOUR], false])
	assert_eq(news["news.bandits"], [10.0, 10, [Enums.ItemCategory.WEAPON, Enums.ItemCategory.ARMOUR,
		Enums.ItemCategory.JEWELLERY, Enums.ItemCategory.ARCANA], false])
	assert_eq(news["news.estate"], [10.0, 0, [], true])
	for item: MarketNewsDef in _market.news:
		assert_false(item.short_name.is_empty(), "%s has a short name" % item.id)
	assert_eq(_market.step, 2, "step 2: the day (slice 4)")


func test_the_calendar() -> void:
	assert_eq(MarketCalendar.day_number(19700101), 0)
	assert_eq(MarketCalendar.from_day_number(0), 19700101)
	assert_eq(MarketCalendar.add_days(20261119, 2), 20261121)
	assert_eq(MarketCalendar.add_days(20261230, 3), 20270102)
	assert_eq(MarketCalendar.add_days(20240228, 1), 20240229, "a leap day")
	assert_eq(MarketCalendar.add_days(20250228, 1), 20250301)
	assert_eq(MarketCalendar.add_days(20261101, -1), 20261031)
	assert_eq(MarketCalendar.weekday(20261119), 4, "Thu 19 Nov 2026")
	assert_eq(MarketCalendar.weekday(20261029), 4, "Thu 29 Oct 2026")
	assert_eq(MarketCalendar.weekday(20261123), 1, "Mon 23 Nov 2026")
	assert_eq(MarketCalendar.short_text(20261119), "Thu 19 Nov")
	assert_eq(MarketCalendar.weekday_name(1), "Monday")
	assert_eq(MarketCalendar.next_open(20261119, PackedInt32Array([1, 4])), 20261123, "Thu: back on Monday")
	assert_eq(MarketCalendar.next_open(20261123, PackedInt32Array([1, 4])), 20261126)
	assert_true(MarketCalendar.is_valid(20261119))
	assert_false(MarketCalendar.is_valid(20261131))
	assert_false(MarketCalendar.is_valid(0))
	for n: int in range(19000, 21000, 37):
		assert_eq(MarketCalendar.day_number(MarketCalendar.from_day_number(n)), n)


func test_two_days_are_pinned() -> void:
	for day: int in GOLDEN_STOCKS:
		var stock := MarketStock.roll(_market, _weights, day)
		assert_eq(_ids(stock), GOLDEN_STOCKS[day], "the goods of %d" % day)
		assert_eq(_news_ids(stock), GOLDEN_NEWS[day], "the news of %d" % day)
		assert_eq(stock.date_key, day)


func test_a_day_is_the_same_on_every_roll_and_has_no_duplicates() -> void:
	for day: int in [20261119, 20261120, 20270101, 20300615]:
		var first := MarketStock.roll(_step1(), _weights, day)
		assert_eq(_ids(MarketStock.roll(_step1(), _weights, day)), _ids(first))
		assert_eq(first.goods.size(), 8)
		var seen := {}
		for good: MarketGood in first.goods:
			assert_false(seen.has(good.item.id), "%d: %s once" % [day, good.item.id])
			seen[good.item.id] = true
			assert_true(good.jitter >= 90 and good.jitter <= 110)
			assert_eq(good.news_percent, 0, "step 1: a quiet day")
			assert_eq(good.price, PriceBook.goods_price(good.item.value, 0, good.jitter))
		assert_eq(first.news.size(), 2, "two news items are drawn from step 1 on")
		assert_ne(first.news[0], first.news[1], "without repeats")


func test_step_2_keeps_the_goods_and_adds_the_news() -> void:
	var rules := _step2()
	var estate_days := 0
	for day: int in range(20261101, 20261131):
		var quiet := MarketStock.roll(_step1(), _weights, day)
		var loud := MarketStock.roll(rules, _weights, day)
		var first_eight := _ids(loud).slice(0, 8)
		assert_eq(first_eight, _ids(quiet), "%d: the goods never change when step 2 lands" % day)
		assert_eq(_news_ids(loud), _news_ids(quiet))
		if loud.has_extra_slot():
			estate_days += 1
			assert_eq(loud.goods.size(), 9)
			var estate := loud.goods[8]
			assert_true(estate.estate and estate.slot == 8)
			assert_true(int(estate.item.rarity) >= Enums.Rarity.RARE, "the estate slot is Rare or better")
		for good: MarketGood in loud.goods:
			assert_eq(good.news_percent, loud.news_percent(good.item.category))
			assert_eq(good.price, PriceBook.goods_price(good.item.value, good.news_percent, good.jitter))
	assert_true(estate_days > 0, "some estate sales in a month")


func test_the_odds_over_many_days() -> void:
	var rare_days := 0
	var epic_days := 0
	var counts := [0, 0, 0, 0, 0]
	for i: int in DAYS:
		var stock := MarketStock.roll(_step1(), _weights, MarketCalendar.add_days(20270101, i))
		if stock.count_at_least(Enums.Rarity.RARE) > 0:
			rare_days += 1
		if stock.count_at_least(Enums.Rarity.EPIC) > 0:
			epic_days += 1
		for good: MarketGood in stock.goods:
			counts[int(good.item.rarity)] += 1
	assert_near(float(rare_days) / DAYS, 0.83, 0.04, "a Rare or better on about 5 days in 6 (MK6)")
	assert_near(float(epic_days) / DAYS, 0.22, 0.04, "an Epic on about 1 day in 5")
	assert_eq(counts[4], 0, "no Legendary yet")
	# The Commons run out (6 in the pool) on the odd day and step down... to nothing, then up (MK16).
	assert_true(counts[0] > counts[3])


func test_the_alchemist_comes_on_mondays_and_thursdays() -> void:
	var thursday := MarketStock.roll(_market, _weights, 20261119)
	var friday := MarketStock.roll(_market, _weights, 20261120)
	var monday := MarketStock.roll(_market, _weights, 20261123)
	assert_not_null(thursday.supply_of(&"it.respec2"))
	assert_null(friday.supply_of(&"it.respec2"))
	assert_eq(friday.closed.size(), 1)
	assert_eq(friday.supplies.size(), 4)
	assert_not_null(monday.supply_of(&"it.respec2"))
	assert_eq(thursday.supplies.size(), 5)


func test_prices() -> void:
	assert_eq(PriceBook.goods_price(115, -20, 104), 96, "the Ring of Wizardry of the mockups")
	assert_eq(PriceBook.goods_price(250, -20, 96), 192, "the Amulet of the Magi")
	assert_eq(PriceBook.goods_price(1, -20, 90), 1, "at least 1")
	assert_eq(PriceBook.goods_price(105, 20, 100), 126, "half up")
	assert_eq(PriceBook.fee(96, _market), 10)
	assert_eq(PriceBook.fee(192, _market), 20)
	assert_eq(PriceBook.fee(5, _market), 2, "at least 2")
	var quiet := MarketStock.new()
	assert_eq(PriceBook.sell_price(DB.item(&"it.axe"), quiet, _market), 42, "40 % of 105")
	assert_eq(PriceBook.sell_price(DB.item(&"it.boots"), quiet, _market), 5, "rounded down")
	assert_eq(PriceBook.sell_price(DB.item(&"it.bread"), quiet, _market), 1, "at least 1")
	assert_eq(PriceBook.sell_price(DB.item(&"it.gem"), quiet, _market), 40, "a valuable: its full value")
	assert_eq(PriceBook.sell_price(DB.item(&"item.gold"), quiet, _market), 0, "gold is not traded")
	assert_false(PriceBook.trades(DB.item(&"item.gold")))
	var strike := MarketStock.new()
	strike.news_on = true
	strike.news.append(DB.get_def(&"news.strike") as MarketNewsDef)
	assert_eq(PriceBook.sell_price(DB.item(&"it.axe"), strike, _market), 50, "105 × 40 % × 1.2")
	assert_eq(PriceBook.sell_price(DB.item(&"it.gem"), strike, _market), 40, "valuables ignore the news")


func test_no_buy_and_sell_loop_pays() -> void:
	var rules := _step2()
	for i: int in 200:
		var stock := MarketStock.roll(rules, _weights, MarketCalendar.add_days(20270101, i))
		var later := MarketStock.roll(rules, _weights, MarketCalendar.add_days(20270102, i))
		for good: MarketGood in stock.goods:
			var paid := PriceBook.sell_price(good.item, stock, rules)
			assert_true(paid < good.price, "%s sells for %d, costs %d" % [good.item.id, paid, good.price])
			assert_true(PriceBook.sell_price(good.item, later, rules) < good.price, "%s a day later" % good.item.id)
	for row: SupplyDef in _market.supplies:
		assert_true(PriceBook.sell_price(row.item, MarketStock.new(), _market) < row.price, String(row.item.id))


func test_the_date_never_goes_back() -> void:
	var profile := PlayerProfile.create("Ana", "body.human_f", false, "2026-11-19")
	assert_eq(MarketState.market_date(profile, 20261119), 20261119)
	assert_eq(MarketState.settle(profile, 20261119), [] as Array[Dictionary])
	assert_eq(MarketState.last_date(profile), 20261119)
	assert_eq(MarketState.market_date(profile, 20261117), 20261119, "a clock set back shows the last stock again")
	MarketState.settle(profile, 20261117)
	assert_eq(MarketState.last_date(profile), 20261119)
	(profile.market[MarketState.KEY_GOODS] as Array).append(3)
	MarketState.add_sold(profile, &"it.axe", 1, 42)
	MarketState.add_sale(profile, 42)
	MarketState.settle(profile, 20261125)
	assert_eq(MarketState.last_date(profile), 20261125, "a jump forward skips days")
	assert_eq(MarketState.goods_bought(profile), [] as Array[int])
	assert_eq(MarketState.sold_today(profile), [] as Array[Dictionary])
	assert_eq(int(profile.market[MarketState.KEY_SALES]), 42, "the ledger's totals stay")


func test_the_market_state_reads_back() -> void:
	var raw := {"date": "20261119", "goods_bought": [5, 2, 2, -1, "x"], "supplies_bought": {"it.heal": 2, "": 3,
		"it.bread": 0}, "sold_today": [{"item": "it.axe", "count": 1, "price": 42}, {"item": "", "count": 1},
		{"item": "it.boots", "count": 0, "price": 5}], "reserved": [{"item": "it.ringint", "price": 96, "fee": 10,
		"since": "20261118", "until": "20261120"}], "sales": 42, "purchases": -5, "junk": 1}
	var clean := MarketState.normalized(raw)
	assert_eq(clean["date"], "20261119")
	assert_eq(clean["goods_bought"], [2, 5])
	assert_eq(clean["supplies_bought"], {"it.heal": 2})
	assert_eq(clean["sold_today"], [{"item": "it.axe", "count": 1, "price": 42}])
	assert_eq(clean["reserved"], [{"item": "it.ringint", "price": 96, "fee": 10, "since": "20261118",
		"until": "20261120"}])
	assert_eq(clean["sales"], 42)
	assert_eq(clean["purchases"], 0)
	assert_false(clean.has("junk"))
	assert_eq(MarketState.normalized({}), {})
	var profile := PlayerProfile.from_dict({"name": "Ana", "market": raw})
	assert_eq(profile.market, clean)
	assert_eq(PlayerProfile.from_dict(profile.to_dict()).market, clean, "a round trip")


# --- Ten Markets a day by level (DECISIONS UL7, the user's item 7 of 2026-11-14) -------------------------------------


func test_the_level_bands() -> void:
	assert_eq(_market.level_bands, 10, "ten Markets a day")
	assert_eq(_market.band_of(1), 0)
	assert_eq(_market.band_of(10), 0, "level 10 or under: the first")
	assert_eq(_market.band_of(11), 1)
	assert_eq(_market.band_of(55), 5)
	assert_eq(_market.band_of(91), 9)
	assert_eq(_market.band_of(99), 9, "the last band takes every level above")
	assert_eq(_market.band_top(0), 10)
	assert_eq(_market.band_top(4), 50)
	assert_eq(_market.band_words(0), "1–10")
	assert_eq(_market.band_words(9), "91+")


func test_each_band_has_its_shelf_and_never_asks_for_a_higher_level() -> void:
	var smith := DB.config.smith
	var gear := smith.gear
	for day: int in [20261119, 20261029, 20261205]:
		var shelves := {}
		for band: int in _market.level_bands:
			var stock := MarketStock.roll(_market, _weights, day, smith, band)
			assert_eq(stock.band, band)
			assert_eq(_news_ids(stock), _news_ids(MarketStock.roll(_market, _weights, day, smith, 0)),
					"the day's news is every band's")
			for good: MarketGood in stock.goods:
				var level := ItemQuality.level_of(ItemQuality.of(good.item), gear)
				assert_true(level <= _market.band_top(band), "day %d band %d: %s asks for level %d" % [day, band,
						good.item.display_name, level])
			shelves[str(_ids(stock))] = true
		assert_true(shelves.size() >= 8, "the bands' shelves differ (%d of 10 on %d)" % [shelves.size(), day])
	# Band 0 keeps the day's picks of before the bands (its own stream is the day's): the pinned goods.
	for day: int in GOLDEN_STOCKS:
		var picks := []
		for good: MarketGood in MarketStock.roll(_step1(), _weights, day, null, 0).goods:
			picks.append(String(good.item.base().id))
		var pinned := []
		for pair: Array in GOLDEN_STOCKS[day]:
			pinned.append(pair[0])
		assert_eq(picks, pinned, "band 0's picks are the pinned day's")


func test_a_band_leans_to_its_top_quality() -> void:
	var smith := DB.config.smith
	var counts := {}
	for i: int in 200:
		var stock := MarketStock.roll(_market, _weights, 20270101 + i, smith, 4)
		for good: MarketGood in stock.goods:
			if SmithRules.is_gear(good.item):
				var q := ItemQuality.of(good.item)
				counts[q] = int(counts.get(q, 0)) + 1
	var cap := MarketStock.quality_cap(_market, 4, smith.gear)
	assert_eq(cap, 5, "levels 41 to 50: up to Mythic (level 50)")
	assert_false(counts.has(cap + 1), "never above")
	assert_true(int(counts.get(cap, 0)) > int(counts.get(cap - 1, 0)), "the top quality most often: %s" % str(counts))
	assert_true(int(counts.get(cap - 1, 0)) > int(counts.get(0, 0)), "then down from it")


func test_a_hero_keeps_the_shelf_it_traded_on_for_the_day() -> void:
	var profile := PlayerProfile.new()
	profile.name = "Aria"
	profile.level = 10
	var day := 20261119
	MarketState.settle(profile, day)
	assert_eq(MarketState.shelf_band(profile, _market, day), 0, "a level-10 hero: the first band")
	profile.level = 11
	assert_eq(MarketState.shelf_band(profile, _market, day), 1, "nothing bought yet: it follows the level")
	profile.level = 10
	var stock := MarketStock.roll(_market, _weights, day, DB.config.smith, 0)
	profile.gold = 100000
	var outcome := MarketOps.buy_good(profile, [], stock, stock.goods[0].slot, DB.get_def, SaveManager.limits())
	assert_eq(str(outcome["reason"]), "")
	profile.level = 11
	assert_eq(MarketState.shelf_band(profile, _market, day), 0, "bought from band 0: its shelf stays the hero's today")
	var read := MarketState.normalized(profile.market)
	assert_eq(int(read[MarketState.KEY_BAND]), 0, "the band is saved")
	MarketState.settle(profile, day + 1)
	assert_false(profile.market.has(MarketState.KEY_BAND), "a new day forgets it")
	assert_eq(MarketState.shelf_band(profile, _market, day + 1), 1, "and the hero's level picks the shelf again")
