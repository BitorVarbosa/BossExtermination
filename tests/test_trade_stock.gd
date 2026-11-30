extends TestCase
## A trader's stock and prices (BE phase B5; GDD §13.6, §18.4: DD's MarketStock._roll_slot and PriceBook lifted into
## pois/trade): the draw order of a ware on `trade:<i>:<stage>` (rarity, base, highest level, jitter, affix seed),
## favored slots, no base twice, the ring band, the restock (sold slots first, then the cheapest), the supply rows,
## the effective item level min(max, hero + 2), and the prices (value × 125 % × jitter, half up; sales 40 % floored).

const STREAM := "trade:0:0"


func _trader() -> TraderDef:
	return DB.get_def(&"trader.standard") as TraderDef


func _favored() -> Array[ItemDef]:
	var out: Array[ItemDef] = [DB.item(&"it.longsword"), DB.item(&"it.dagger")]
	return out


func _roll(stream: String = STREAM, band: Vector2i = Vector2i(1, 5)) -> TraderStock:
	return TraderStock.roll(_trader(), band, SeedService.new(PoisFixture.SEED).stream(stream), _favored(),
			PoisFixture.gear_bases())


func test_the_draw_order_of_a_ware_is_pinned() -> void:
	var stock := _roll()
	var rng := SeedService.new(PoisFixture.SEED).stream(STREAM)
	var weights := PackedFloat64Array([45.0, 35.0, 17.0, 3.0, 0.0])
	var taken := {}
	var pool := PoisFixture.gear_bases()
	for slot: int in 6:
		var ware := stock.wares[slot]
		assert_eq(ware.rarity, rng.pick_weighted(weights), "slot %d rarity" % slot)
		var source: Array[ItemDef] = _favored() if slot < 2 else pool
		var candidates: Array[ItemDef] = []
		for item: ItemDef in source:
			if not taken.has(item.id):
				candidates.append(item)
		assert_eq(ware.base, candidates[rng.next_int(0, candidates.size())], "slot %d base" % slot)
		taken[ware.base.id] = true
		assert_eq(ware.max_level, rng.next_int(1, 6), "slot %d highest level" % slot)
		assert_eq(ware.jitter, rng.next_int(90, 111), "slot %d jitter" % slot)
		assert_eq(ware.affix_seed, rng.next_u32(), "slot %d affix seed" % slot)
		assert_eq(ware.favored, slot < 2)
		assert_eq(ware.stage, 0)


func test_wares_never_repeat_a_base_and_stay_in_the_band() -> void:
	for i: int in 12:
		var stock := _roll("trade:%d:0" % i, Vector2i(5, 9))
		var bases := {}
		for ware: TraderWare in stock.wares:
			assert_false(bases.has(ware.base.id), "no base twice: %s" % ware.base.id)
			bases[ware.base.id] = true
			assert_true(ware.max_level >= 5 and ware.max_level <= 9, "inside the ring band: %d" % ware.max_level)
			assert_true(ware.jitter >= 90 and ware.jitter <= 110)
			assert_true(ware.rarity != Enums.Rarity.LEGENDARY, "the chest weights never draw a Legendary")
		assert_true(_favored().has(stock.wares[0].base) and _favored().has(stock.wares[1].base),
				"slots 1-2 from the favored types")
	var again := _roll()
	var first := _roll()
	for slot: int in 6:
		assert_eq(again.wares[slot].base, first.wares[slot].base, "the same stream rolls the same stock")
		assert_eq(again.wares[slot].affix_seed, first.wares[slot].affix_seed)


func test_supplies_start_full_and_the_rumor_is_unsold() -> void:
	var trader := _trader().duplicate() as TraderDef
	var potion := TraderSupply.new()
	potion.item = DB.item(&"item.healthpotion")
	potion.stock = 5
	potion.price = 12
	var bread := TraderSupply.new()
	bread.item = DB.item(&"it.bread")
	bread.stock = 10
	bread.price = 3
	trader.supplies.assign([potion, bread])
	var stock := TraderStock.roll(trader, Vector2i(1, 5), SeedService.new(1).stream(STREAM), _favored(),
			PoisFixture.gear_bases())
	assert_eq(stock.supply_left, PackedInt32Array([5, 10]))
	assert_false(stock.rumor_sold)
	stock.supply_left[0] = 1
	stock.rumor_sold = true
	stock.restock(SeedService.new(1).stream("trade:0:2"), 2, _favored(), PoisFixture.gear_bases())
	assert_eq(stock.supply_left, PackedInt32Array([5, 10]), "a restock refills the supplies")
	assert_true(stock.rumor_sold, "the rumor never restocks")


func test_a_restock_rerolls_sold_slots_first_then_the_cheapest() -> void:
	var stock := _roll()
	stock.wares[4].sold = true
	var keep: Array[ItemDef] = []
	for ware: TraderWare in stock.wares:
		keep.append(ware.base)
	var prices: Array[int] = []
	for ware: TraderWare in stock.wares:
		var probe := TraderWare.new()
		probe.base = ware.base
		probe.jitter = ware.jitter
		stock.materialize(probe, ware.max_level)
		prices.append(probe.price)
	var cheapest := -1
	for slot: int in 6:
		if slot != 4 and (cheapest < 0 or prices[slot] < prices[cheapest]):
			cheapest = slot
	var rerolled := stock.restock(SeedService.new(PoisFixture.SEED).stream("trade:0:2"), 2, _favored(),
			PoisFixture.gear_bases())
	var expected := PackedInt32Array([mini(4, cheapest), maxi(4, cheapest)])
	assert_eq(rerolled, expected, "the sold slot, then the cheapest unsold one (prices %s)" % [prices])
	for slot: int in 6:
		var ware := stock.wares[slot]
		if rerolled.has(slot):
			assert_eq(ware.stage, 2)
			assert_false(ware.sold)
		else:
			assert_eq(ware.base, keep[slot], "slot %d kept" % slot)
	assert_eq(stock.wares[0].favored, true, "favored slots stay favored")
	var bases := {}
	for ware: TraderWare in stock.wares:
		assert_false(bases.has(ware.base.id), "still no base twice after a restock")
		bases[ware.base.id] = true


func test_the_item_level_shown_follows_the_hero() -> void:
	var stock := _roll("trade:3:0", Vector2i(5, 9))
	var roller := PoisFixture.roller()
	stock.refresh(1, roller)
	for ware: TraderWare in stock.wares:
		assert_eq(ware.shown_level, mini(ware.max_level, 3), "min(max, hero level + 2)")
		assert_eq(ware.price, PriceBook.ware_price(ware.item.value, 25, ware.jitter))
		assert_true(ware.item.display_name.contains("L%d" % ware.shown_level))
	stock.wares[0].sold = true
	var bought := stock.wares[0].item
	stock.refresh(20, roller)
	assert_eq(stock.wares[0].item, bought, "a bought ware keeps the level it was bought at")
	for slot: int in range(1, 6):
		assert_eq(stock.wares[slot].shown_level, stock.wares[slot].max_level, "a high hero sees the highest level")
	var same := _roll("trade:3:0", Vector2i(5, 9))
	same.refresh(20, roller)
	assert_eq(same.wares[3].item.display_name, stock.wares[3].item.display_name,
			"the affixes roll from the ware's own seed")


func test_prices() -> void:
	assert_eq(PriceBook.ware_price(24, 25, 104), 31, "GDD §13.6: 24 × 1.25 × 1.04 = 31.2")
	assert_eq(PriceBook.ware_price(10, 25, 90), 11, "11.25")
	assert_eq(PriceBook.ware_price(20, 25, 110), 28, "27.5, half up")
	var trader := _trader()
	var sword := ItemDef.new()
	sword.id = &"gear.test_sword"
	sword.category = Enums.ItemCategory.WEAPON
	sword.value = 24
	assert_eq(PriceBook.trader_sell_price(sword, trader), 9, "floor(24 × 0.4)")
	sword.value = 1
	assert_eq(PriceBook.trader_sell_price(sword, trader), 1, "at least 1")
	var shard := ItemDef.new()
	shard.category = Enums.ItemCategory.VALUABLE
	shard.value = 40
	assert_eq(PriceBook.trader_sell_price(shard, trader), 40, "a valuable sells at 100 %")
	var dust := ItemDef.new()
	dust.category = Enums.ItemCategory.VALUABLE
	dust.value = 0
	assert_eq(PriceBook.trader_sell_price(dust, trader), 0, "quest items have no value and are not traded")
	assert_eq(PriceBook.trader_sell_price(DB.item(&"item.gold"), trader), 0, "gold is never sold")
	assert_eq(PriceBook.goods_price(105, 20, 100), 126, "DD's Market prices are unchanged")


func test_trader_names_are_drawn_without_repeats() -> void:
	var pf := PoisFixture.make()
	for i: int in 6:
		pf.add_poi(&"poi.trader", Vector2i(3 + i * 2, 2), Enums.SiteKind.TRADER, i)
	var hunt := pf.build()
	var names := {}
	var traders := hunt.pois.traders()
	assert_eq(traders.size(), 6)
	var def := _trader()
	for trader: TraderState in traders:
		assert_false(names.has(trader.trader_name), "no name twice: %s" % trader.trader_name)
		names[trader.trader_name] = true
		var at := def.names.find(trader.trader_name)
		assert_true(at >= 0)
		assert_eq(trader.possessive, def.possessives[at])
		assert_eq(trader.display_name, trader.trader_name)
		assert_eq(trader.stock.wares.size(), 6)
	var first := traders[0]
	var rng := SeedService.new(PoisFixture.SEED).stream("trade:0:0")
	assert_eq(first.trader_name, def.names[rng.next_int(0, 6)], "the name is the first draw of trade:0:0")
	var stock := TraderStock.roll(def, Vector2i(1, 5), rng, pf.setup.favored_types, pf.setup.gear_bases)
	assert_eq(first.stock.wares[0].affix_seed, stock.wares[0].affix_seed, "the stock follows on the same stream")
	assert_eq(first.window_title(), "%s'S STALL" % first.trader_name.to_upper())
	pf.dispose()
