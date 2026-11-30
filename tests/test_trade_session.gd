extends TestCase
## The trade session in a real run (BE phase B5; GDD §4.2, §13.6, §18.5): opening the panel is the trader's 1-turn act;
## buying, selling, buying back and the rumor are free and refuse with DD's words; Esc closes only the window and
## reopening it next to the trader is free; a round that ends with the hero away ends the session and clears the
## "Sold this visit" strip.

var _pf: PoisFixture
var _trader: Entity
var _hunt: PoiWorld


func after_each() -> void:
	if _pf != null:
		_pf.dispose()
	_pf = null
	_trader = null
	_hunt = null


# The fixture with a trader on (6, 6) next to the hero on (5, 6), selling five Health Potions at 12 and ten Bread at
# 3, its gear rolled by the fake roller; the hero carries [param purse] gold and an empty bag.
func _stage(purse: int = 200) -> void:
	_pf = PoisFixture.make(Vector2i(5, 6))
	var trader := (DB.get_def(&"trader.standard") as TraderDef).duplicate() as TraderDef
	trader.supplies.assign([_supply(&"item.healthpotion", 5, 12), _supply(&"it.bread", 10, 3)])
	_pf.setup.trader = trader
	_pf.setup.gear_roller = PoisFixture.roller()
	_trader = _pf.add_poi(&"poi.trader", Vector2i(6, 6), Enums.SiteKind.TRADER)
	_hunt = _pf.build()
	_pf.run.player.purse = purse
	_pf.run.player.inventory.clear()


static func _supply(item_id: StringName, stock: int, price: int) -> TraderSupply:
	var row := TraderSupply.new()
	row.item = DB.item(item_id)
	row.stock = stock
	row.price = price
	return row


func _state() -> TraderState:
	return _hunt.pois.state_of(_trader.id) as TraderState


# Opens the panel (the 1-turn act) and returns the round it cost.
func _open() -> void:
	var how := _hunt.interact(_pf.run, _trader)
	var result := _pf.fx.submit(how["action"] as PoiAction)
	assert_true(result.accepted, "opening the panel: %s" % result.reason)


func test_opening_the_panel_is_one_turn_and_trading_is_free() -> void:
	_stage()
	var how := _hunt.interact(_pf.run, _trader)
	assert_eq(how["window"], &"trade")
	assert_false(how["free"], "opening a trader's panel costs a turn")
	assert_true(how["action"] is PoiAction)
	var before := _pf.round_index()
	_open()
	assert_eq(_pf.round_index(), before + 1, "1 turn")
	assert_true(_hunt.trade.is_with(_trader.id))
	assert_true(_hunt.trade.window_open)
	var trader_name := _state().trader_name
	var possessive := _state().possessive
	var lines := RunFixture.log_lines(_pf.fx.last_batch())
	assert_true(lines.has("%s spreads out %s wares." % [trader_name, possessive]), str(lines))
	var after_open := _pf.round_index()
	var ware := _state().stock.wares[2]
	var price := ware.price
	assert_true(price > 0)
	assert_eq(ware.shown_level, ware.level_for(_pf.run.player.level), "the wares show the hero's level")
	assert_eq(_hunt.trade.buy_ware(_pf.run, 2), "")
	assert_eq(_pf.run.player.purse, 200 - price)
	assert_true(ware.sold)
	assert_eq(_pf.run.player.inventory.count_of(ware.item), 1)
	assert_eq(_hunt.trade.buy_ware(_pf.run, 2), TradeSession.SOLD_OUT_REASON)
	assert_eq(_hunt.trade.buy_supply(_pf.run, 0), "")
	assert_eq(_state().stock.supply_count(0), 4)
	assert_eq(_pf.run.player.inventory.count_of(DB.item(&"item.healthpotion")), 1)
	assert_eq(_pf.round_index(), after_open, "trading is free: no round")
	var bought := _pf.take_lines()
	assert_true(bought.has("You buy %s for %d gold." % [ItemPiles.item_name(ware.item), price]), str(bought))
	var how_again := _hunt.interact(_pf.run, _trader)
	assert_true(how_again["free"], "reopening while the session lasts is free")
	assert_null(how_again["action"])
	assert_eq(_hunt.act_reason(_pf.run, _trader.id, PoiAction.Act.TRADE), PoiWorld.TRADING_REASON % trader_name)


func test_refusals_use_dd_words() -> void:
	_stage(5)
	assert_eq(_hunt.trade.buy_supply(_pf.run, 0), TradeSession.NO_SESSION_REASON, "no session yet")
	_open()
	assert_eq(_hunt.trade.buy_supply(_pf.run, 0), "Not enough gold: you need 7 more.")
	_pf.run.player.purse = 1000
	var bag := _pf.run.player.inventory
	var dagger := DB.item(&"it.dagger")
	while not bag.is_full():
		bag.add(dagger, 1)
	assert_eq(_hunt.trade.buy_ware(_pf.run, 0), TradeSession.NO_ROOM_REASON)
	assert_eq(_hunt.trade.buy_ware(_pf.run, 9), TradeSession.NOTHING_REASON)
	assert_eq(_hunt.trade.buy_supply(_pf.run, 5), TradeSession.NOTHING_REASON)
	bag.clear()
	var dust := ItemDef.new()
	dust.id = &"questitem.test_dust"
	dust.display_name = "Test Dust"
	dust.category = Enums.ItemCategory.VALUABLE
	bag.add(dust, 1)
	assert_eq(_hunt.trade.sell(_pf.run, 0), "%s won't take that." % _state().trader_name, "quest items are refused")
	assert_eq(_hunt.trade.sell(_pf.run, 7), TradeSession.NOTHING_REASON)
	assert_eq(_pf.run.player.purse, 1000, "refusals change nothing")


func test_selling_and_buying_back() -> void:
	_stage(0)
	_open()
	var bag := _pf.run.player.inventory
	var sword := DB.item(&"it.longsword")
	bag.add(sword, 1)
	var each := PriceBook.trader_sell_price(sword, _state().trader)
	assert_eq(each, maxi(1, floori(float(sword.value) * 0.4)))
	assert_eq(_hunt.trade.sell(_pf.run, 0), "")
	assert_eq(_pf.run.player.purse, each)
	assert_eq(bag.count_of(sword), 0)
	assert_eq(_hunt.trade.sold_this_visit.size(), 1)
	assert_eq(_hunt.trade.sold_this_visit[0], {"def": sword, "count": 1, "price": each})
	var bread := DB.item(&"it.bread")
	bag.add(bread, 3)
	assert_eq(_hunt.trade.sell(_pf.run, 0, 0), "", "count 0 sells the whole stack")
	assert_eq(bag.count_of(bread), 0)
	assert_eq(_hunt.trade.sold_this_visit[0]["count"], 3, "newest first")
	assert_eq(_hunt.trade.buy_back(_pf.run, 1), "", "the sword back at the price received")
	assert_eq(bag.count_of(sword), 1)
	assert_eq(_hunt.trade.sold_this_visit.size(), 1)
	assert_eq(_hunt.trade.buy_back(_pf.run, 4), TradeSession.NOTHING_REASON)
	_pf.run.player.purse = 0
	assert_true(_hunt.trade.buy_back(_pf.run, 0).begins_with("Not enough gold"))


func test_the_strip_keeps_the_last_ten_sales() -> void:
	_stage(0)
	_open()
	var bag := _pf.run.player.inventory
	for i: int in 12:
		bag.add(DB.item(&"it.bread"), 1)
		_hunt.trade.sell(_pf.run, 0)
	assert_eq(_hunt.trade.sold_this_visit.size(), 10, "TraderDef.buyback_size")


func test_sale_warnings_never_refuse() -> void:
	_stage(0)
	_open()
	var bag := _pf.run.player.inventory
	var potion := DB.item(&"item.healthpotion")
	bag.add(potion, 1)
	assert_true(TradeSession.is_healing(potion))
	assert_eq(_hunt.trade.sale_warnings(_pf.run, 0), PackedStringArray([TradeSession.LAST_HEAL_WARNING]))
	bag.add(potion, 1)
	assert_eq(_hunt.trade.sale_warnings(_pf.run, 0), PackedStringArray([TradeSession.LAST_HEAL_WARNING]),
			"the last stack of healing items")
	_hunt.trade.hotbar_key_of = func(def: ItemDef) -> int: return 9 if def == potion else -1
	assert_eq(_hunt.trade.sale_warnings(_pf.run, 0), PackedStringArray(["On your hotbar (key 9)."]))
	assert_eq(_hunt.trade.sell(_pf.run, 0), "", "a warning never refuses the sale")


func test_the_rumor_raises_intel_once_and_speaks() -> void:
	_stage(100)
	_open()
	_pf.take_lines()
	assert_eq(_hunt.trade.buy_rumor(_pf.run), "")
	assert_eq(_pf.run.player.purse, 60, "40 gold")
	assert_eq(_hunt.intel.level, 1)
	var lines := _pf.take_lines()
	assert_true(lines.has("%s leans in: \"The dead walk out of the Necropolis, east of here, past Elmbrook Meadow.\""
			% _state().trader_name), str(lines))
	assert_eq(_hunt.trade.buy_rumor(_pf.run), "%s has no more rumors." % _state().trader_name, "one per trader")
	var view := _hunt.trade.view(_pf.run)
	assert_false(view["rumor"]["available"])


func test_no_rumor_at_intel_three() -> void:
	_stage(100)
	_open()
	for i: int in 3:
		_hunt.intel.gain(_pf.run, LairIntel.SOURCE_CLUE_SITE, i)
	assert_eq(_hunt.trade.buy_rumor(_pf.run), "Nothing you don't already know.")
	assert_eq(_pf.run.player.purse, 100)
	assert_eq(_hunt.trade.view(_pf.run)["rumor"]["text"], "Nothing you don't already know.")


func test_esc_closes_the_window_and_walking_away_ends_the_session() -> void:
	_stage()
	_open()
	_pf.run.player.inventory.add(DB.item(&"it.bread"), 1)
	_hunt.trade.sell(_pf.run, 0)
	_hunt.trade.close_window()
	assert_false(_hunt.trade.window_open)
	assert_true(_hunt.trade.is_active(), "Esc closes the window, not the session")
	var before := _pf.round_index()
	assert_eq(_hunt.trade.reopen(_pf.run), "", "reopening next to the trader is free")
	assert_eq(_pf.round_index(), before)
	assert_true(_hunt.trade.window_open)
	assert_eq(_hunt.trade.sold_this_visit.size(), 1, "the strip lasts the session")
	_hunt.close_round(_pf.run, [] as Array[Entity])
	assert_true(_hunt.trade.is_active(), "a round that ends next to the trader keeps it")
	_pf.move_hero(Vector2i(5, 9))
	assert_eq(_hunt.trade.reopen(_pf.run), TradeSession.AWAY_REASON)
	_hunt.close_round(_pf.run, [] as Array[Entity])
	assert_false(_hunt.trade.is_active(), "a round that ends away ends it")
	assert_false(_hunt.trade.window_open)
	assert_true(_hunt.trade.sold_this_visit.is_empty(), "the strip clears with the session")
	assert_eq(_hunt.trade.reopen(_pf.run), TradeSession.NO_SESSION_REASON)


func test_the_act_needs_reach() -> void:
	_stage()
	_pf.move_hero(Vector2i(3, 6))
	var how := _hunt.interact(_pf.run, _trader)
	assert_eq(how["reason"], Pois.NOT_ADJACENT_REASON)
	var result := _pf.fx.submit(PoiAction.new(_hunt, _trader.id, PoiAction.Act.TRADE))
	assert_false(result.accepted)
	assert_eq(result.reason, "Stand next to it first.")
	assert_false(_hunt.trade.is_active())


func test_the_view_lists_wares_supplies_and_the_rumor() -> void:
	_stage(30)
	_open()
	var view := _hunt.trade.view(_pf.run)
	assert_eq(view["name"], _state().trader_name)
	assert_eq(view["title"], _state().window_title())
	assert_eq((view["wares"] as Array).size(), 6)
	assert_eq((view["supplies"] as Array).size(), 2)
	assert_eq(view["supplies"][1]["price"], 3)
	assert_eq(view["rumor"]["price"], 40)
	assert_eq(view["rumor"]["reason"], "Not enough gold: you need 10 more.")
	assert_eq(view["purse"], 30)
