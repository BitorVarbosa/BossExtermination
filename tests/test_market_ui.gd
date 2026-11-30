extends MenusTestCase
## The Market's screen (roadmap milestone 2, slice 3; UI_DESIGN 14.2-14.6, 14.8; DECISIONS MK5-MK10, MK13): the main
## menu's Market button and M, the Buy tab (a good and supplies with an amount, a good too dear, the Details), the Sell
## tab (marking, amounts, selling, Sold today and buyback), Esc back to where it opened, party select's Market button,
## and the layout at 960×540 and 800×450. The real menu scene with a memory save and the fake clock (Fri 23 Oct 2026).


func _market() -> MarketScreen:
	return menu.screen_node(MainMenu.SCREEN_MARKET) as MarketScreen


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


# A character with [param gold] in the treasury and [param bag] as its bag.
func _rich(gold: int, bag: Array = []) -> PlayerProfile:
	var profile := make_profile("Aria")
	profile.gold = gold
	profile.bag.assign(bag)
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	return SaveManager.get_profile("Aria")


func _open_market() -> MarketScreen:
	await open_menu()
	await press_key(KEY_M)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_MARKET)
	await wait_frames(2)
	return _market()


func test_the_market_button_sits_after_the_guild_and_m_opens_it() -> void:
	_rich(100)
	await open_menu()
	assert_eq(HomeScreen.BUTTON_ORDER.find(HomeScreen.BUTTON_MARKET), 3, "Daily, Random, Guild, Market (14.2)")
	var market_button := home().button(HomeScreen.BUTTON_MARKET)
	assert_false(market_button.disabled)
	assert_eq(market_button.position.y, home().button(HomeScreen.BUTTON_GUILD).position.y + HomeScreen.BUTTON_STEP)
	await press_key(KEY_M)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_MARKET)
	var market := _market()
	assert_eq(market.current_tab(), MarketScreen.TAB_BUY)
	var header := market.header_texts()
	assert_eq(header[0], "MARKET")
	# DECISIONS UL7: one shelf a level band (a level-1 hero's: levels 1 to 10).
	assert_eq(header[1], "Fri 23 Oct 2026 · the same stock for every hero of levels 1–10 today.")
	assert_eq(header[2], "Treasury 100")
	assert_true(header[3].begins_with("NEW STOCK IN "), "no roster: the countdown alone")
	assert_eq(SaveManager.get_profile("Aria").market["date"], "20261023", "the visit writes the market date (MK4)")
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)


func test_the_market_waits_for_a_character() -> void:
	await open_menu()
	assert_true(home().button(HomeScreen.BUTTON_MARKET).disabled)
	await press_key(KEY_M)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)


func test_buying_a_good_with_the_keyboard() -> void:
	_rich(500)
	var market := await _open_market()
	var good := market.stock().goods[1]
	market.select_good(good.slot)
	await wait_frames(1)
	assert_eq(market.buy_button().text, "Buy · %d" % good.price)
	assert_true(market.detail_texts().has("Treasury: 500"))
	await press_key(KEY_ENTER)
	assert_true(_toasts().has("Bought %s (-%d)." % [good.item.display_name, good.price]))
	assert_eq(SaveManager.get_profile("Aria").gold, 500 - good.price)
	var tile: GoodsTile = null
	for candidate: GoodsTile in market.tiles():
		if candidate.slot == good.slot:
			tile = candidate
	assert_true(tile.texts().has("SOLD"), "SOLD for this profile")
	assert_eq(market.buy_button().text, "Sold out")
	assert_true(market.buy_button().disabled)


func test_the_arrows_move_between_the_shelves() -> void:
	_rich(500)
	var market := await _open_market()
	market.select_good(market.stock().goods[0].slot)
	await press_key(KEY_RIGHT)
	assert_eq(market.focus_owner_slot(), market.stock().goods[1].slot)
	await press_key(KEY_DOWN)
	assert_eq(market.focus_owner_slot(), market.stock().goods[5].slot)
	await press_key(KEY_LEFT)
	await press_key(KEY_LEFT)
	assert_true(focus_owner() in market.supply_rows(), "Left from the first column goes to the supplies")


func test_buying_supplies_with_an_amount() -> void:
	_rich(100)
	var market := await _open_market()
	market.select_supply(0)
	await press_key(KEY_EQUAL)
	assert_eq(market.amount(), 2)
	await press_key(KEY_RIGHT)
	assert_eq(market.amount(), 3)
	await press_key(KEY_LEFT)
	assert_eq(market.buy_button().text, "Buy 2 · 24")
	await press_key(KEY_ENTER)
	assert_true(_toasts().has("Bought 2 Potions of Healing (-24)."))
	assert_eq(SaveManager.get_profile("Aria").gold, 76)
	var heal := 0
	for record: Dictionary in SaveManager.get_profile("Aria").bag:
		if record["item"] == "it.heal":
			heal += int(record["count"])
	assert_eq(heal, 2)
	assert_eq(MarketState.supplies_left(SaveManager.get_profile("Aria"), market.stock().supply_of(&"it.heal")), 4)


func test_the_alchemist_is_away_on_a_friday() -> void:
	_rich(100)
	var market := await _open_market()
	var rows := market.supply_rows()
	assert_eq(rows.size(), 5, "the closed row stays, last")
	market.select_supply(4)
	assert_true(market.buy_button().disabled)
	assert_eq(market.buy_button().text, "Closed")
	assert_eq(market.buy_selected(), "The alchemist is back on Monday.")


func test_a_good_too_dear_says_why() -> void:
	_rich(3)
	var market := await _open_market()
	var good := market.stock().goods[0]
	market.select_good(good.slot)
	assert_true(market.buy_button().disabled)
	assert_eq(market.buy_button().text, "Need %d more" % (good.price - 3))
	# DECISIONS UL4 (the user's item 4, 2026-11-14): the tile shows the price alone behind the gold coin, in danger; no
	# "NEED" note (a large price pushed it out of the tile). The details panel and the button still say how short.
	var tile := market.tiles()[0]
	assert_false(" ".join(tile.texts()).contains("NEED"), str(tile.texts()))
	assert_true(tile.texts().has(str(good.price)))
	assert_true(tile.has_coin(), "the gold coin before the price")
	assert_true(tile.price_end() <= GoodsTile.SIZE.x - 4, "a price fits inside the tile")
	assert_true(market.detail_texts().has("To buy it now: %d short" % (good.price - 3)))
	assert_eq(market.buy_selected(), "Not enough gold: you need %d more." % (good.price - 3))


func test_selling_marked_stacks_and_buying_back() -> void:
	_rich(10, [{"slot": 0, "item": "it.axe", "count": 1}, {"slot": 1, "item": "it.bread", "count": 4}])
	var market := await _open_market()
	await press_key(KEY_TAB)
	assert_eq(market.current_tab(), MarketScreen.TAB_SELL)
	var rows := market.sell_rows()
	assert_eq(rows.size(), 2, "the kit is worn: the axe and the bread")
	assert_eq((rows[0]["def"] as ItemDef).id, &"it.axe", "most paid first")
	await press_key(KEY_SPACE)
	await press_key(KEY_DOWN)
	var bread := -1
	for i: int in rows.size():
		if (rows[i]["def"] as ItemDef).id == &"it.bread":
			bread = i
	market.mark(bread, 3)
	var axe := PriceBook.sell_price(DB.item(&"it.axe"), market.stock(), DB.config.market)
	assert_eq(market.sell_button().text, "Sell 4 · +%d" % (axe + 3))
	await press_key(KEY_ENTER)
	assert_true(_toasts().has("Sold 4 items for %d." % (axe + 3)))
	var profile := SaveManager.get_profile("Aria")
	assert_eq(profile.gold, 10 + axe + 3)
	assert_eq(MarketState.sold_today(profile).size(), 2)
	assert_true(market.sale_texts().size() > 4)
	market.select_sold(0)
	await press_key(KEY_B)
	assert_true(_toasts().has("Bought back Battle Axe (-%d)." % axe))
	assert_eq(SaveManager.get_profile("Aria").gold, 13)


func test_party_select_opens_the_market_and_comes_back() -> void:
	_rich(200)
	await open_menu()
	var profile := SaveManager.get_profile("Aria")
	profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 1, "m1"))
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	await press_key(KEY_D)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_PARTY)
	await press_key(KEY_M)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_MARKET)
	assert_true(_market().header_texts()[3].begins_with("NO PARTY YET"), "a roster without a last party")
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_PARTY, "back to party select")


func test_the_layout_holds_at_both_sizes() -> void:
	_rich(500, [{"slot": 0, "item": "it.axe", "count": 1}])
	for canvas: Vector2i in [Vector2i(960, 540), Vector2i(800, 450)]:
		await open_menu(canvas)
		await press_key(KEY_M)
		await wait_frames(2)
		var market := _market()
		for tab: int in [MarketScreen.TAB_BUY, MarketScreen.TAB_SELL]:
			market.show_tab(tab)
			await wait_frames(2)
			var bounds := Rect2(Vector2.ZERO, Vector2(canvas))
			for panel: Control in market.panels():
				if panel.is_visible_in_tree():
					var rect := panel.get_global_rect()
					assert_true(bounds.encloses(rect), "%s %s inside %s" % [panel.name, rect, canvas])
					assert_true(rect.end.y <= market.bottom_row_top(), "%s above the key hints" % panel.name)
		menu.queue_free()
		await wait_frames(1)
